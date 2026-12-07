extends SceneTree
# O MATA-MATA com mais PvE: os ERRANTES e os PONTOS DE VIDA.
# - 8 bichos errantes (4 tipos) andam pelo mapa, atacam quem passa perto e dão moedas a quem os
#   destrói; renascem noutro sítio, longe dos robôs;
# - 12 pontos de vida (em espelho): com a vida incompleta, passar por cima cura e a caixa some até
#   voltar; com a vida cheia, não se gasta;
# - um bot com pouca vida vai ao ponto de vida mais perto.
const Brawl = preload("res://scripts/brawl/brawl.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
	else:
		print("PASS: ", message)

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func run() -> void:
	root.size = Vector2i(1600, 720)
	var game = Brawl.new()
	game.intro = false
	root.add_child(game)
	var t0 := Time.get_ticks_msec()
	while (game.pad == null or game.mobs == null) and Time.get_ticks_msec() - t0 < 120000:
		await process_frame
	for i in 240:
		if NavigationServer3D.map_get_iteration_id(game.nav.map) > 1:
			break
		await physics_frame
	for b in game.bots:
		b.active = false
	var me = game.player
	me.shield = 999.0
	var far: Vector3 = -game.spawn_points[0]
	for r in game.robots:
		if r != me:
			r.global_position = far + Vector3(randf_range(-2, 2), 0.3, randf_range(-2, 2))

	# Os errantes.
	var roamers: Array = game.monsters.filter(func(m): return m.roamer)
	var kinds := {}
	for m in roamers:
		kinds[m.kind] = true
	check(roamers.size() == 8 and kinds.size() == 4 and String(roamers[0].display_name).ends_with("ERRANTE"), "8 bichos errantes de 4 tipos andam pelo mapa")
	var mob = roamers[0]
	me.global_position = mob.global_position + Vector3(12, 0.3, 0)
	var start: Vector3 = mob.global_position
	await frames(240)
	check(mob.global_position.distance_to(start) > 1.0 or mob.target == me, "o errante passeia (não fica parado num covil)")
	me.global_position = mob.global_position + Vector3(3, 0.3, 0)
	var chased := false
	for i in 60:
		await physics_frame
		if mob.target == me:
			chased = true
			break
	check(chased, "o errante ataca quem passa perto")
	var coins0: int = int(me.kit.coins)
	var died_at: Vector3 = mob.global_position
	mob.take_damage(99999.0, me.global_position, me)
	check(not bool(mob.alive) and int(me.kit.coins) > coins0, "destruir um errante dá moedas para a loja")
	mob.respawn_left = 0.05
	await frames(6)
	check(bool(mob.alive) and mob.global_position.distance_to(me.global_position) > 10.0, "o errante renasce noutro sítio, longe de ti")

	# Os pontos de vida.
	var spots: Array = game.heal_spots.spots
	var pairs_ok := true
	for i in range(0, spots.size(), 2):
		var a: Vector3 = spots[i].pos
		var b: Vector3 = spots[i + 1].pos
		pairs_ok = pairs_ok and absf(a.x - b.z) < 0.01 and absf(a.z - b.x) < 0.01
	check(spots.size() == 12 and pairs_ok, "12 pontos de vida espalhados, em espelho")
	var spot: Dictionary = spots[0]
	me.health = me.max_health() * 0.3
	me.global_position = spot.pos + Vector3(0, 0.3, 0)
	await frames(4)
	check(float(me.health) > float(me.max_health()) * 0.7 and not bool(spot.ready), "passar por cima com pouca vida cura e a caixa some")
	me.global_position = spot.pos + Vector3(6, 0.3, 0)
	spot.left = 0.05
	await frames(6)
	check(bool(spot.ready), "a caixa volta passado um bocado")
	me.health = me.max_health()
	me.global_position = spot.pos + Vector3(0, 0.3, 0)
	await frames(4)
	check(bool(spot.ready), "com a vida cheia, a caixa não se gasta")

	# Um bot com pouca vida vai ao ponto de vida mais perto.
	var bot_robot = game.robots[3]
	var bot = game.bots.filter(func(x): return x.player == bot_robot)[0]
	bot_robot.global_position = spots[2].pos + Vector3(8, 0.3, 0)
	bot_robot.health = bot_robot.max_health() * 0.25
	bot.target = null
	var goal: Vector3 = bot._goal_point()
	var want = game.heal_spots.nearest_ready(bot_robot.global_position, 40.0)
	check(want != null and goal.distance_to(want) < 0.01, "um bot com pouca vida vai ao ponto de vida mais perto")
	print("BRAWL_ROAM_RESULT failures=%d" % failures)
	game.queue_free()
	for i in 3:
		await process_frame
	await create_timer(0.3).timeout
	quit(failures)
