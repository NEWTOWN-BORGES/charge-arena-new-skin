extends SceneTree
# The room of a Wi-Fi duel, on two phones: each one picks its robot and its two abilities without the other knowing, both are then
# shown, the host picks the arena and the guest sees which; after the match the room opens again. And the two mixed cases, with a
# phone of the version before the room (which says who it is as it arrives and waits): the duel is played all the same.
const Skins = preload("res://scripts/progression/skins.gd")
const TMP = "user://duel-room-%s.tmp"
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
	# DUEL_PC=host ou client: esse lado é a versão para PC (a câmara, o rato e a sala em ecrã largo são outros; o duelo é o mesmo).
	if OS.get_environment("DUEL_PC") == role:
		load("res://scripts/presentation/pc_look.gd").force = 1
		root.size = Vector2i(1280, 720)
	elif OS.has_environment("DUEL_PC"):
		root.size = Vector2i(540, 1170)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.power_shop.config_path = TMP % "p"
	game.skins.config_path = TMP % "s"
	game.skins.unlock_all = true
	for id in ["laser", "blast", "freeze", "ghost", "mirror", "walls"]:
		if not game.power_shop.is_owned(id): game.power_shop.owned.append(id)
	if role == "host":
		await as_host()
	else:
		await as_guest()
	print("DUEL_ROOM_RESULT role=", role, " failures=", failures)
	game.queue_free()
	await process_frame
	quit(failures)

func duel_is_on() -> bool:
	return game.connected and not game.duel_mounting and game.match_intro == null and game.rules.phase in ["countdown", "play"] and not game.hud.in_room()

func pick(skin: int, kit: Array) -> void:
	var room = game.hud.room()
	room.robot_tiles[skin].pressed.emit()
	room.go("poderes")
	room.kit = ["", ""]
	for id in kit:
		room.toggle(id)
	check(room.kit == kit and not room.power_ready.disabled, "Two abilities are picked (%s)" % str(room.kit))
	room.power_ready.pressed.emit()

func as_host() -> void:
	game.force_duel_room = true
	game.skins.selected = 0
	game.hud.open_pvp()
	game.hud.host_requested.emit()
	check(await until(func(): return game.connected, 40.0), "The guest comes in")
	check(game.hud.in_room() and game.hud.room().step == "robo" and game.hud.room().host, "The room opens on the robots")
	check(await until(func(): return game.rival_has_room, 8.0), "The guest says that it has the room too")
	await create_timer(1.0).timeout
	check(not game.rival_known, "What the guest has not decided is not known here")
	pick(3, ["laser", "blast"])
	check(game.hud.room().step == "duelo" and game.hud.room().rival.is_empty(), "Done choosing, the rival is still a question mark")
	check(await until(func(): return not game.hud.room().rival.is_empty(), 15.0), "The guest is done: the two are shown")
	check(int(game.hud.room().rival.skin) == 6 and game.hud.room().rival.kit == ["freeze", "ghost"], "With its robot and its abilities")
	var clash = game.hud.room().clash
	check(clash != null and clash.get_script() == load("res://scripts/ui/versus_card.gd") and int(clash.info.you) == 3 and int(clash.info.rival) == 6, "They clash on the same VS card as in every other match")
	check(await until(func(): return game.hud.room().clash == null, 8.0) and game.hud.room().step == "duelo" and game.hud.room().met(), "It opens on the two side by side")
	check(await until(func(): return game.hud.room().step == "mapa", 8.0), "And then the map")
	check(not game.duel_open, "Nothing starts before the host says where")
	game.hud.room().map_tiles[3].pressed.emit()
	var place: String = game.hud.room().place
	check(place == String(game.Campaign.ARENAS[3]), "The host touches a map (%s)" % place)
	await create_timer(0.5).timeout
	game.hud.room().map_go.pressed.emit()
	check(await until(duel_is_on, 25.0), "The duel starts")
	check(String(game.rules.map.id) == place, "In the arena that was picked")
	check(int(game.arena.unit_skins[0]) == 3 and int(game.arena.unit_skins[1]) == 6, "With the two robots")
	check(game.rules.loadouts[1].slice(0, 2) == ["freeze", "ghost"] and game.rules.loadouts[0].slice(0, 2) == ["laser", "blast"], "And the abilities of each")
	await create_timer(1.0).timeout      # (a slow guest has to see the match before it ends)
	game.rules.scores[0] = game.Rules.WIN_SCORE
	game.rules.winner = 0
	game.rules.phase = "finished"
	await create_timer(0.2).timeout
	check(game.duel_wins == [1, 0] and game.hud.duel_score == [1, 0], "The duel counts for the host")
	check(game.hud.replay.visible and game.hud.levels_button.visible and game.hud.home_button.visible, "Three ways out: again, other robots, home")
	check(await until(func(): return game.hud.in_room(), 12.0), "The guest wants a rematch")
	check(game.hud.room().step == "mapa" and int(game.hud.room().rival.skin) == 6 and game.hud.room().score == [1, 0], "Straight to the map, with the same two and the count on show")
	await create_timer(1.0).timeout      # (and has to see the room before it closes)
	game.hud.room().map_go.pressed.emit()
	check(await until(duel_is_on, 25.0), "And it starts")
	check(int(game.arena.unit_skins[0]) == 3 and int(game.arena.unit_skins[1]) == 6 and game.rules.loadouts[1].slice(0, 2) == ["freeze", "ghost"], "With the same robots and abilities")
	await create_timer(1.0).timeout
	game.rules.scores[1] = game.Rules.WIN_SCORE
	game.rules.winner = 1
	game.rules.phase = "finished"
	await create_timer(0.3).timeout
	check(game.duel_wins == [1, 1], "One each")
	check(await until(func(): return game.hud.in_room(), 12.0) and game.hud.room().step == "robo", "The guest wants other robots: back to the first window")
	pick(4, ["mirror", "walls"])
	check(await until(func(): return game.hud.room().step == "mapa", 20.0), "Both choose again")
	check(int(game.hud.room().rival.skin) == 7 and game.hud.room().score == [1, 1], "The guest came with another robot, and the count goes on")
	game.hud.room().map_go.pressed.emit()
	check(await until(duel_is_on, 25.0), "And play again")
	check(await until(func(): return game.mode == "menu", 15.0), "The guest leaves")
	# 2. A guest from before the room.
	game.hud.open_pvp()
	game.hud.host_requested.emit()
	check(await until(func(): return game.connected, 40.0), "An older guest comes in")
	check(await until(func(): return game.rival_known, 5.0) and not game.rival_has_room, "It says at once who it is")
	check(game.duel_wins == [0, 0], "With another rival the count starts over")
	pick(1, ["laser", "blast"])
	check(await until(func(): return game.hud.room().step == "mapa", 8.0), "The host chooses as ever")
	game.hud.room().map_go.pressed.emit()
	check(await until(duel_is_on, 25.0), "And the duel starts")
	check(int(game.arena.unit_skins[1]) == 6, "Against its robot")
	check(await until(func(): return game.mode == "menu", 15.0), "The older guest leaves")
	# 3. This side is the older one.
	game.force_duel_room = false
	game.hud.open_pvp()
	game.hud.host_requested.emit()
	check(await until(func(): return game.connected, 40.0), "To an older host comes a guest of today")
	check(not game.hud.in_room(), "No room here")
	check(await until(duel_is_on, 25.0), "The duel starts by itself")
	check(await until(func(): return game.mode == "menu", 15.0), "Until the guest leaves")

func join() -> void:
	game.lan_finder().also.append("127.0.0.1")
	game.hud.open_pvp()
	check(await until(func(): return not game.lan.matches.is_empty(), 40.0), "The match shows in the list")
	var found: Dictionary = game.lan.matches[0]
	game.hud.lan_list.chosen.emit(found)
	check(await until(func(): return game.connected, 15.0), "In")

func as_guest() -> void:
	game.force_duel_room = true
	game.skins.selected = 6
	await join()
	check(await until(func(): return game.hud.in_room(), 8.0), "The host opens the room here too")
	check(not game.hud.room().host and not game.hud.room().map_grid.visible, "The map is not for the guest to pick")
	await until(func(): return game.rival_known, 15.0)
	check(game.hud.room().rival.is_empty(), "The host is done, but the guest is not told what it chose")
	pick(6, ["freeze", "ghost"])
	check(await until(func(): return not game.hud.room().rival.is_empty(), 5.0) and int(game.hud.room().rival.skin) == 3, "Both done: there is the host's robot")
	check(game.hud.room().rival.get("kit", []) == ["laser", "blast"], "And its abilities")
	check(await until(func(): return game.hud.room().place == String(game.Campaign.ARENAS[3]), 12.0), "The guest sees the map the host is looking at")
	check(await until(duel_is_on, 25.0), "The duel starts")
	check(String(game.rules.map.id) == String(game.Campaign.ARENAS[3]), "In that arena")
	check(game.rules.loadouts[0].slice(0, 2) == ["laser", "blast"] and game.rules.loadouts[1].slice(0, 2) == ["freeze", "ghost"], "With the abilities of each")
	check(await until(func(): return game.rules.phase == "finished", 20.0), "It ends")
	await create_timer(0.5).timeout
	check(game.duel_wins == [1, 0] and game.hud.duel_score == [0, 1], "The guest's phone counts it for the rival")
	game.hud.replay.pressed.emit()
	check(await until(func(): return game.hud.in_room(), 10.0) and game.hud.room().step == "mapa", "A rematch: the room, at the map")
	check(await until(duel_is_on, 40.0), "The same two again")
	check(await until(func(): return game.rules.phase == "finished", 20.0), "This one is the guest's")
	await create_timer(0.5).timeout
	check(game.hud.duel_score == [1, 1], "One each")
	game.hud.levels_button.pressed.emit()
	check(await until(func(): return game.hud.in_room(), 10.0) and game.hud.room().step == "robo", "Other robots: the room, from the start")
	pick(7, ["laser", "freeze"])
	check(await until(duel_is_on, 40.0), "And another duel")
	await create_timer(1.0).timeout
	game.hud.home_button.pressed.emit()
	# 2. As a phone from before the room.
	game.force_duel_room = false
	game.skins.selected = 6
	await create_timer(1.0).timeout
	await join()
	check(await until(func(): return game.rules.phase == "play", 45.0), "The older phone waits and plays")
	await create_timer(1.0).timeout
	game.return_to_menu()
	# 3. To an older host.
	game.force_duel_room = true
	await create_timer(1.0).timeout
	await join()
	check(await until(duel_is_on, 25.0), "With an older host the duel starts as it always did")
	check(not game.hud.in_room(), "Without the room")
	await create_timer(1.0).timeout
	game.return_to_menu()
