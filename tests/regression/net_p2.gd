extends SceneTree
## O P2 do teste do PvP na rede (test_castle_siege_net.gd lança-o noutro processo): liga-se à
## sala do anfitrião em 127.0.0.1, entra na partida e faz a sua parte (andar, disparar contra o
## castelo azul, lançar uma abilidade), e escreve o que viu em user://net_test_p2.json.

const SiegeNet = preload("res://scripts/castle_siege/siege_net.gd")
const Config = preload("res://scripts/castle_siege/siege_config.gd")

var out := {}
var net
var cs

func _initialize() -> void:
	call_deferred("run")

func secs(t: float) -> void:
	await create_timer(t).timeout

## Com NET_SHOTS=<pasta> (e ecrã), guarda fotos do que o P2 vê.
func shot(name: String) -> void:
	var dir := OS.get_environment("NET_SHOTS")
	if dir == "" or DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	root.get_viewport().get_texture().get_image().save_jpg(dir.path_join(name + ".jpg"), 0.9)

func save() -> void:
	var f := FileAccess.open("user://net_test_p2.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out))
	f.close()

func run() -> void:
	net = SiegeNet.ensure(self)
	var t := 0.0
	while not net.connected and t < 20.0:
		if not net.is_on():
			net.join("127.0.0.1")
		await secs(0.5)
		t += 0.5
	out["connected"] = net.connected
	if not net.connected:
		save()
		quit(1)
		return
	cs = load("res://scenes/castle_siege/castle_siege.tscn").instantiate()
	root.add_child(cs)
	await secs(0.5)
	net.set_pick(3, ["blast", "air"], true)
	t = 0.0
	while (cs.player == null or cs.loading != null) and t < 90.0:
		await secs(0.2)
		t += 0.2
	out["started"] = cs.player != null and cs.loading == null
	out["map"] = cs.map_id
	out["robots"] = cs.robots.size()
	out["my_team"] = int(cs.player.team) if cs.player != null else -1
	out["puppets"] = cs.robots.filter(func(r): return bool(r.remote)).size()
	out["bots_here"] = cs.bots.size()
	if not out.started:
		save()
		quit(1)
		return
	cs.controls.feed = false
	var me = cs.player
	# SOBRECARGA (o objetivo por omissão da sala): a Carga chega do anfitrião.
	var ov = cs.get("overload")
	out["overload"] = ov != null
	out["overload_remote"] = ov != null and bool(ov.remote)
	out["ov_events"] = []
	out["ov_carried_seen"] = false
	if ov != null:
		ov.event.connect(func(kind: String, _team: int, _who) -> void:
			(out["ov_events"] as Array).append(kind))
		var watch := Timer.new()
		watch.wait_time = 0.1
		watch.autostart = true
		root.add_child(watch)
		watch.timeout.connect(func() -> void:
			if is_instance_valid(cs) and ov.carrier != null:
				out["ov_carried_seen"] = true)
	await secs(0.4)
	await shot("p2-1-inicio")
	# 1) Andar: o movimento é meu (o anfitrião segue-o).
	var p0: Vector3 = me.global_position
	me.intent.move = Vector2(0, 1)
	await secs(1.5)
	me.intent.move = Vector2.ZERO
	out["walked"] = me.global_position.distance_to(p0)
	await secs(0.6)
	# 2) Disparar contra a frente do castelo azul (o anfitrião parte os tijolos; eu vejo-os partir).
	var blue = cs.castles[Config.TEAM_BLUE]
	var bricks0: int = int(blue.alive_count)
	out["blue_bricks_start"] = bricks0
	var front: Vector3 = blue.front_point()
	var spot: Vector3 = front + Vector3(14.0, 0.0, 0.0)
	spot.y = 0.1
	me.teleport(spot, PI * 0.5)
	me.pitch = 0.05
	await secs(0.5)
	for k in 14:
		me.weapon.fire()
		if k == 9:
			await shot("p2-2-a-disparar")
		await secs(0.22)
	await secs(1.2)
	out["blue_bricks_after"] = int(blue.alive_count)
	out["blue_lives_lost"] = _lives_lost(blue)
	out["coins_after_shots"] = int(me.kit.coins)
	# 3) Uma abilidade: pede-se ao anfitrião, que a lança e a manda de volta para se ver.
	var seen := [0]
	cs.abilities.cast_done.connect(func(c, _id, _t) -> void:
		if c == me:
			seen[0] += 1)
	var used: bool = me.kit.use(0, {})
	out["cast_asked"] = used
	await secs(1.5)
	out["cast_seen"] = seen[0]
	# 3b) O arsenal na rede: compra a rajada, atira uma granada e escolhe a carta que o anfitrião dá.
	out["bought"] = me.kit.buy_weapon("rajada")
	await secs(0.5)
	var thrown := [0]
	cs.gear.spawned.connect(func(c, _k, _t, _id) -> void:
		if c == me:
			thrown[0] += 1)
	out["gear_used"] = me.kit.use_gear({})
	await secs(1.0)
	out["gear_seen"] = thrown[0]
	var t_card := 0.0
	while (me.kit.card_offer as Array).is_empty() and t_card < 6.0:
		await secs(0.1)
		t_card += 0.1
	out["offer"] = (me.kit.card_offer as Array).size()
	if not (me.kit.card_offer as Array).is_empty():
		out["picked"] = String(me.kit.card_offer[0])
		me.kit.pick_card(String(me.kit.card_offer[0]))
	await secs(0.8)
	out["cards_after"] = (me.kit.cards as Array).size()
	# 4) O anfitrião destrói-me: a morte vem dele (e quem foi), e depois renasço.
	var t_dead := 0.0
	while bool(me.alive) and t_dead < 8.0:
		await secs(0.1)
		t_dead += 0.1
	out["died"] = not bool(me.alive)
	await secs(0.6)
	await shot("p2-3-destruido-pelo-p1")
	out["killer"] = String(me.killer.name) if me.killer != null and is_instance_valid(me.killer) else ""
	var t_back := 0.0
	while not bool(me.alive) and t_back < 10.0:
		await secs(0.1)
		t_back += 0.1
	out["respawned"] = bool(me.alive)
	out["health_after_respawn"] = float(me.health)
	# 5) O tempo da partida é o do anfitrião; o fim chega daqui a pouco.
	out["time_left"] = float(cs.time_left)
	var t_end := 0.0
	while int(cs.winner) < 0 and t_end < 15.0:
		await secs(0.1)
		t_end += 0.1
	out["winner"] = int(cs.winner)
	await secs(1.2)
	await shot("p2-4-fim")
	out["blue_bricks_end"] = int(blue.alive_count)
	save()
	await secs(0.5)
	quit(0)

func _lives_lost(field) -> int:
	var lost := 0
	for i in field.count():
		lost += Config.BRICK_LIVES - int(field.lives[i])
	return lost
