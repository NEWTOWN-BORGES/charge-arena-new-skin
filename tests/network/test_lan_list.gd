extends SceneTree
# A duel between two phones on the same Wi-Fi, from the menu to the rematch, without anybody typing an address: one side
# creates the match, the other finds it in the list, taps it and walks into the same arena; both see the VS card and the same
# countdown; the guest asks for another match, which is played in another arena; it leaves, and the host is told.
const LanFinder = preload("res://scripts/network/lan_finder.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const TMP = "user://lan-list-%s.tmp"
var game
var role := ""
var failures := 0

func check(ok: bool, description: String) -> void:
	if ok:
		print("PASS: ", description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	call_deferred("run")

func until(ready: Callable, seconds: float) -> bool:
	var limit := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < limit:
		if ready.call():
			return true
		await create_timer(0.03).timeout
	return ready.call()

func run() -> void:
	role = "host" if OS.get_cmdline_user_args().has("--host") else "client"
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.power_shop.config_path = TMP % "p"
	game.skins.config_path = TMP % "s"
	game.skins.unlock_all = true
	game.skins.selected = 3 if role == "host" else 6
	game.force_match_intro = true
	if role == "host":
		await as_host()
	else:
		await as_guest()
	print("LAN_LIST_RESULT role=", role, " failures=", failures)
	game.queue_free()
	await process_frame
	quit(failures)

func duel_is_on() -> bool:
	return game.connected and not game.duel_mounting and game.match_intro == null and game.rules.phase == "play"

func as_host() -> void:
	game.hud.open_pvp()
	game.hud.host_requested.emit()
	check(game.mode == "host" and game.Campaign.ARENAS.has(game.duel_arena), "The match is created in one of the twelve arenas (%s)" % game.duel_arena)
	check(game.lan != null and not game.lan.announcing.is_empty(), "It is announced on the network")
	check(not game.hud.pvp_overlay.visible and game.network_status == game.WAITING_FOR_RIVAL, "The host waits in the arena")
	check(await until(func(): return game.connected, 40.0), "The guest comes in")
	check(game.lan.announcing.is_empty(), "With both in, the match leaves the list")
	check(await until(func(): return game.match_intro != null, 10.0), "The VS card shows")
	check(game.match_intro != null and int(game.match_intro.info.rival) == 6 and int(game.match_intro.info.you) == 3, "It has the two robots")
	var before: float = game.rules.timer
	await create_timer(0.4).timeout
	check(game.rules.phase == "countdown" and is_equal_approx(game.rules.timer, before), "The countdown does not run behind the card")
	check(await until(duel_is_on, 25.0), "The duel starts")
	check(int(game.arena.unit_skins[1]) == 6 and game.rules.power_id(1, 2) == String(Skins.CATALOG[6].ultimate), "The rival is the guest's robot with its ultimate")
	var first: String = game.duel_arena
	check(await until(func(): return game.rules.balls.any(func(b): return int(b.owner) == 1), 10.0), "The guest's shot is fired here")
	game.rules.scores[0] = game.Rules.WIN_SCORE
	game.rules.winner = 0
	game.rules.phase = "finished"
	check(await until(func(): return game.duel_mounting, 12.0), "The guest asks for another match")
	check(await until(duel_is_on, 25.0), "And it starts")
	check(game.duel_arena != first and String(game.rules.map.id) == game.duel_arena, "In another arena (%s)" % game.duel_arena)
	check(int(game.arena.unit_skins[1]) == 6 and game.rules.scores[0] == 0, "With the same rival, from zero")
	check(await until(func(): return game.mode == "menu", 15.0), "The guest leaves: the host is back in the menu")

func as_guest() -> void:
	game.lan_finder().also.append("127.0.0.1")
	game.hud.open_pvp()
	check(game.lan.seeking, "The PvP page looks for matches as soon as it opens")
	check(await until(func(): return not game.hud.lan_list.cards.is_empty(), 30.0), "The host's match shows in the list")
	if game.hud.lan_list.cards.is_empty():
		return
	var card: Button = game.hud.lan_list.cards.values()[0]
	var found: Dictionary = card.get_meta("found")
	check(int(found.skin) == 3 and game.Campaign.ARENAS.has(String(found.arena)), "It says who created it and where (%s)" % found.arena)
	card.pressed.emit()
	check(game.mode == "client" and String(game.rules.map.id) == String(found.arena), "One tap, and the guest is in that arena")
	check(not game.lan.seeking and not game.hud.pvp_overlay.visible, "The search stops")
	check(await until(func(): return game.match_intro != null, 15.0), "The VS card shows")
	check(game.match_intro != null and int(game.match_intro.info.rival) == 3 and int(game.match_intro.info.you) == 6, "It has the two robots, each on its own side")
	check(await until(duel_is_on, 25.0), "The duel starts")
	check(game.arena.view_team == 1 and int(game.arena.unit_skins[0]) == 3 and int(game.arena.unit_skins[1]) == 6, "The guest plays from its own side")
	game.hud.fire_taps = 1
	var first: String = game.duel_arena
	check(await until(func(): return game.rules.phase == "finished", 14.0), "The end of the match arrives")
	await create_timer(0.3).timeout
	check(game.hud.replay.visible, "The guest has the key to play again")
	game.replay()
	check(await until(func(): return game.duel_arena != first, 10.0), "Another arena is drawn")
	check(await until(duel_is_on, 25.0), "And another duel starts")
	check(String(game.rules.map.id) == game.duel_arena, "In that arena (%s)" % game.duel_arena)
	await create_timer(1.0).timeout
	check(game.packets_received > 20, "The match keeps arriving")
	game.return_to_menu()
	check(game.mode == "menu", "The guest leaves")
	await create_timer(0.5).timeout
