extends SceneTree
# O TÁTICO em rede local (scripts/fps/tactic_net.gd): um anfitrião e um convidado no mesmo processo, cada um no seu mundo e com
# a sua ligação, a falar pela rede a sério (sala encontrada sozinha, lugares, rondas, andar, comprar, tiros, abilidades, saída).
const Map = preload("res://scripts/fps/tactic_map.gd")
const Rules = preload("res://scripts/fps/tactic_rules.gd")
var failures := 0
var host
var guest

func check(ok: bool, description: String) -> void:
	if ok:
		print("PASS: ", description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	call_deferred("run")

func until(done: Callable, seconds: float) -> bool:
	for k in int(seconds * 60.0):
		if done.call():
			return true
		await physics_frame
	return done.call()

func ticks(n: int) -> void:
	for k in n:
		await physics_frame

func phone(tag: String) -> Node:
	var view := SubViewport.new()
	view.name = tag
	view.own_world_3d = true
	view.size = Vector2i(640, 360)
	root.add_child(view)
	set_multiplayer(MultiplayerAPI.create_default_interface(), view.get_path())
	var d = load("res://scenes/fps_tactic.tscn").instantiate()
	view.add_child(d)
	return d

func run() -> void:
	host = phone("Anfitriao")
	guest = phone("Convidado")
	await ticks(6)
	host.hud._drop(host.hud._menu)
	host.hud._menu = null
	guest.hud._drop(guest.hud._menu)
	guest.hud._menu = null
	# A sala encontra-se sozinha.
	check(host.net.host(0), "The host opens a room")
	guest.net.seek()
	guest.net.finder.also.append("127.0.0.1")
	check(await until(func(): return not guest.net.finder.matches.is_empty(), 8.0), "The guest finds it on the network")
	var room: Dictionary = guest.net.finder.matches[0]
	check(guest.net.join("127.0.0.1", room.port, 7), "And joins")
	check(await until(func(): return guest.net.inside and host.net.seats.size() == 2, 8.0), "Two people in the room")
	guest.net.choose(7, 0)
	check(await until(func(): return host.net.seats[1].team == 0 and host.net.seats[1].skin == 7, 4.0), "The guest picks a robot and the host's team")
	# Começa: os lugares vazios são bots, só no anfitrião.
	host.net.begin(1)
	check(await until(func(): return guest.phase == "conta" and guest.round_no == 1, 8.0), "Both start the first buy phase")
	var mine: int = guest.my_id
	check(host.pilots.size() == 10 and guest.pilots.size() == 10 and mine != host.my_id, "Ten robots on both phones")
	check(host.pilots[mine].puppet and host.info[mine].bot == null and guest.info.all(func(i): return i.bot == null), "The guest's robot follows the guest; bots live on the host")
	check(guest.team_of(mine).has(host.my_id) and guest.spike.carrier == host.spike.carrier, "Same teams and the same core carrier")
	# Comprar.
	host.info[mine].credits = 4000
	await ticks(20)
	check(guest.buy(mine, "fuzil"), "The guest buys a rifle")
	check(await until(func(): return host.info[mine].weapon == "fuzil" and host.info[mine].credits == 1100, 3.0), "The host takes the money")
	check(guest.buy_extra(mine, "adrenalina") and await until(func(): return host.info[mine].extra == "adrenalina" and host.info[mine].credits == 800, 3.0), "And for the ability of the round")
	guest.order("dividir")
	check(await until(func(): return host.brains[host.my_team].play == "dividir", 3.0), "The guest can choose the team's play")
	# Andar.
	for k in host.pilots.size():
		if host.info[k].bot != null:
			host.info[k].bot.set_physics_process(false)
			host.pilots[k].wish.clear()
	host.clock = 0.0
	check(await until(func(): return guest.phase == "joga" and not guest.frozen, 4.0), "The fight starts on both")
	var start: Vector3 = guest.me.global_position
	guest.me.wish.move = Vector2(0, 1)
	await ticks(40)
	guest.me.wish.move = Vector2.ZERO
	await ticks(30)
	check(guest.me.global_position.distance_to(start) > 1.5 and host.pilots[mine].global_position.distance_to(guest.me.global_position) < 0.6, "The host sees the guest walk")
	check(guest.pilots[host.my_id].global_position.distance_to(host.me.global_position) < 0.6, "And the guest sees the host")
	# Um tiro do convidado magoa um rival no anfitrião, e volta a notícia.
	var foe: int = host.team_of_side(host.info[mine].team != host.attack)[0]
	var at: Vector3 = guest.me.global_position + guest.me.ahead() * 4.0
	host.pilots[foe].place(Transform3D(Basis.IDENTITY, at))
	await ticks(20)
	var target = guest.pilots[foe]
	guest.fire(guest.me, guest.me.eye(), (target.chest() - guest.me.eye()).normalized())
	check(await until(func(): return host.pilots[foe].health < 100.0, 3.0), "The guest's shot lands on the host (%.0f left)" % host.pilots[foe].health)
	check(await until(func(): return guest.pilots[foe].health < 100.0, 3.0) and host.pilots[foe].health == guest.pilots[foe].health, "And the guest sees the damage")
	# Abilidades: a do convidado gasta no anfitrião; a do anfitrião vê-se no convidado.
	guest.abilities.cast(mine, "q")
	check(guest.info[mine].q == 0 and await until(func(): return host.info[mine].q == 0, 3.0), "The guest's ability is spent on the host")
	check(guest.abilities.cast(mine, "c") and await until(func(): return host.info[mine].rush > 0.0 and host.info[mine].extra == "", 3.0), "So is the bought one")
	host.info[mine].ult = Rules.ULT_COST
	check(await until(func(): return guest.info[mine].ult == Rules.ULT_COST, 3.0) and guest.abilities.cast(mine, "x"), "The guest winds up the ultimate")
	check(await until(func(): return host.abilities.casting.has(mine), 2.0) and await until(func(): return not host.abilities.casting.has(mine) and not guest.abilities.casting.has(mine), 4.0), "It goes off on both phones")
	check(guest.info[mine].ult == 0 and host.info[mine].ult == 0, "And it is spent")
	var clouds: int = guest.map.smokes.size()
	var caster: int = host.team_of(mine).filter(func(k): return host.info[k].bot != null)[0]
	var smoke_at: Vector3 = host.pilots[caster].global_position + Vector3(3, 0, 0)
	host.abilities._do(caster, host.pilots[caster], "fumo", smoke_at)
	host.net.others("replay", [caster, "fumo", smoke_at, 7], -1)
	check(await until(func(): return guest.map.smokes.size() > clouds, 3.0), "The host's smoke shows on the guest")
	# O convidado planta: é o telemóvel dele que diz que está a usar.
	host.spike.carrier = mine
	check(await until(func(): return guest.spike.carrier == mine, 3.0), "The guest is handed the core")
	guest.me.place(Transform3D(Basis.IDENTITY, Map.level(Map.PLANTS.A[0]) + Vector3(0, 0.05, 0)))
	await ticks(20)
	guest.info[mine].using = true
	check(await until(func(): return host.spike.planted and guest.spike.planted and guest.spike.site == "A", 8.0), "The guest plants the core on A")
	guest.info[mine].using = false
	# Acaba a ronda: a nova chega aos dois, com o marcador.
	host._end_round(host.attack, "DEFENSORES ELIMINADOS")
	host.clock = 0.0
	check(await until(func(): return guest.round_no == 2 and guest.phase == "conta" and guest.score == [1, 0], 5.0), "The next round reaches the guest with the score")
	await ticks(20)
	check(guest.me.alive and not guest.spike.planted and guest.me.global_position.distance_to(host.pilots[mine].global_position) < 0.6, "Both put the guest back at the start")
	# A meio trocam de lado.
	host.round_no = Rules.HALF
	guest.round_no = Rules.HALF
	host.next_round()
	check(await until(func(): return guest.round_no == Rules.HALF + 1 and guest.attack == 1 and host.attack == 1, 5.0), "The sides swap at half time")
	host.clock = 0.0
	check(await until(func(): return guest.phase == "joga" and not guest.frozen, 4.0), "And the fight starts again")
	# Cair no anfitrião vê-se no convidado.
	host.pilots[mine].hurt(999.0, at, host.pilots[foe], "body")
	check(await until(func(): return not guest.me.alive and guest.info[mine].deaths == 1, 3.0), "The guest goes down when the host says so")
	check(guest.feed.size() > 0, "And the kill shows in the feed")
	# O convidado sai: um bot fica no lugar.
	guest.back_to_menu()
	check(await until(func(): return host.info[mine].bot != null and not host.pilots[mine].puppet, 6.0), "A bot takes the empty seat")
	host.back_to_menu()
	await ticks(10)
	host.get_parent().queue_free()
	guest.get_parent().queue_free()
	host = null
	guest = null
	await create_timer(1.0).timeout
	if failures == 0:
		print("PASS TACTIC NET: room found, lobby, round, buy, movement, shot, abilities, ultimate, plant, next round, half time, death, leaving")
	quit(1 if failures > 0 else 0)
