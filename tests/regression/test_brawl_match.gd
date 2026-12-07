extends SceneTree
# O MATA-MATA:
# - 10 robôs, cada um na sua equipa e com o seu robô; o teu visto de cima (sem a câmara de 1.ª
#   pessoa) e os bots só com abilidades que servem sem castelos;
# - a navmesh liga os nascimentos de um lado ao outro;
# - um abate conta, dá moedas e o robô destruído renasce num nascimento;
# - os arbustos escondem quem lá está (de longe), não de perto;
# - o joystick da direita aponta (ao largar fica virado para lá, sem disparar) e o centro dele dispara;
# - os bots lutam sozinhos uns segundos sem erros;
# - o fim do tempo mostra o pódio pelos abates.
const Brawl = preload("res://scripts/brawl/brawl.gd")
const BrawlMap = preload("res://scripts/brawl/brawl_map.gd")
const BrawlBot = preload("res://scripts/brawl/brawl_bot.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
	else:
		print("PASS: ", message)

func _initialize() -> void:
	call_deferred("run")

func touch(index: int, pos: Vector2, pressed: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = index
	ev.position = pos
	ev.pressed = pressed
	root.push_input(ev)

func drag(index: int, pos: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = index
	ev.position = pos
	root.push_input(ev)

func run() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	var game = Brawl.new()
	game.intro = false
	root.add_child(game)
	var t0 := Time.get_ticks_msec()
	while (game.pad == null or game.nav == null or not game.nav.done) and Time.get_ticks_msec() - t0 < 120000:
		await process_frame
	check(game.pad != null and game.nav != null and game.nav.done, "a partida monta-se (mapa, robôs, câmara de cima, controlos, navmesh)")
	var teams := {}
	var chars := {}
	for r in game.robots:
		teams[int(r.team)] = true
		chars[SiegePowers.character_of(int(r.skin))] = true
	check(game.robots.size() == 10 and teams.size() == 10 and chars.size() == 10, "10 robôs, cada um na sua equipa, todos diferentes")
	var me = game.player
	check(me != null and bool(me.top_down) and not me.camera.current and game.top_cam.current, "o teu robô visto de cima (sem a câmara de 1.ª pessoa)")
	var open := true
	for e in game.lineup:
		for id in (e.abilities as Array):
			open = open and BrawlBot.OPEN_FIELD.has(String(id))
	check(open, "as abilidades da partida servem sem castelos")

	# A navmesh liga os nascimentos de um lado ao outro.
	# (o servidor junta a malha ao mapa numa thread: uns frames depois)
	for i in 240:
		if NavigationServer3D.map_get_iteration_id(game.nav.map) > 1:
			break
		await physics_frame
	var linked := true
	var spots: Array = game.spawn_points
	for i in spots.size():
		var a: Vector3 = game.nav.closest(spots[i])
		var b: Vector3 = game.nav.closest(spots[(i + 5) % spots.size()])
		var path: PackedVector3Array = game.nav.path(a, b)
		linked = linked and path.size() >= 2 and path[path.size() - 1].distance_to(b) < 1.5
	check(linked, "a navmesh liga cada nascimento ao do outro lado")

	# Um abate: conta, dá moedas, sai na lista e o destruído renasce num nascimento.
	for b in game.bots:
		b.active = false
	me.shield = 999.0
	var victim = game.robots[1]
	victim.shield = 0.0
	var coins0: int = int(me.kit.coins)
	victim.take_damage(9999.0, me.global_position, me)
	check(not bool(victim.alive) and int(game.kills.get(me, 0)) == 1 and int(me.kit.coins) > coins0, "o abate conta e dá moedas")
	check(not game.pad._feed.is_empty(), "o abate aparece na lista dos abates")
	t0 = Time.get_ticks_msec()
	while not bool(victim.alive) and Time.get_ticks_msec() - t0 < 15000:
		await process_frame
	var near := spots.any(func(p): return (p as Vector3).distance_to(victim.global_position) < 2.5)
	check(bool(victim.alive) and near, "o destruído renasce num nascimento")

	# Os arbustos escondem (de longe), não de perto.
	var bush := Vector3.INF
	var rows: Array = BrawlMap.layout().get("bushes", [])
	for j in rows.size():
		for i in String(rows[j]).length():
			var p := Vector3((i + 0.5) * BrawlMap.TILE - BrawlMap.HALF.x, 0.3, (j + 0.5) * BrawlMap.TILE - BrawlMap.HALF.y)
			if String(rows[j])[i] == "B" and p.distance_to(me.global_position) > 12.0 and bush == Vector3.INF:
				bush = p
	var hider = game.robots[2]
	hider.global_position = bush
	for i in 3:
		await physics_frame
	await process_frame
	check(game.hidden_from(me, hider) and not hider.visible, "num arbusto, de longe, não se vê")
	me.global_position = bush + Vector3(2.5, 0, 0)
	await process_frame
	await process_frame
	check(not game.hidden_from(me, hider) and hider.visible, "de perto, vê-se quem está no arbusto")
	me.global_position = spots[0]

	# O joystick da direita: arrasta para a direita (aponta a leste) e larga (só aponta); o centro dispara.
	for i in 10:
		await physics_frame
	var s: Vector2 = game.pad.panel.size
	var home: Vector2 = game.pad._home_aim(s)
	var shots0: int = int(me.weapon.shots)
	touch(3, home, true)
	for k in 12:
		drag(3, home + Vector2(18.0 * k, 0))
		await process_frame
	var east := Vector3(-sin(float(me.yaw)), 0, -cos(float(me.yaw)))
	check(east.x > 0.9 and game.pad._line.visible, "o joystick da direita aponta (a linha no chão mostra para onde)")
	touch(3, home + Vector2(200, 0), false)
	for i in 20:
		await physics_frame
	east = Vector3(-sin(float(me.yaw)), 0, -cos(float(me.yaw)))
	check(int(me.weapon.shots) == shots0 and east.x > 0.9, "ao largar, fica virado para onde se apontou (sem disparar)")
	touch(3, home, true)
	touch(3, home, false)
	t0 = Time.get_ticks_msec()
	while int(me.weapon.shots) == shots0 and Time.get_ticks_msec() - t0 < 2500:
		await process_frame
	check(int(me.weapon.shots) > shots0, "um toque no centro dispara para onde se apontou")

	# Os bots lutam sozinhos (sem erros).
	for b in game.bots:
		b.active = true
	me.shield = 0.0
	Engine.time_scale = 2.0
	t0 = Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 9000:
		await process_frame
	Engine.time_scale = 1.0
	var moved: int = game.robots.filter(func(r): return r != me and (r as Node3D).global_position.distance_to(game.spawn_points[int(r.team) % 10]) > 3.0).size()
	check(moved >= 5, "os bots andam pelo mapa (%d de 9 longe do nascimento)" % moved)

	# O fim do tempo: o pódio pelos abates.
	game.time_left = 0.0
	for i in 5:
		await process_frame
	var order: Array = game.board.order
	var sorted := true
	for i in range(1, order.size()):
		sorted = sorted and int(game.kills.get(order[i - 1], 0)) >= int(game.kills.get(order[i], 0))
	check(game.board.visible and order.size() == 10 and sorted and game.winner >= 0, "o fim do tempo mostra o pódio pelos abates")
	print("BRAWL_MATCH_RESULT failures=%d" % failures)
	Engine.time_scale = 1.0
	game.queue_free()
	for i in 3:
		await process_frame
	await create_timer(0.3).timeout
	quit(failures)
