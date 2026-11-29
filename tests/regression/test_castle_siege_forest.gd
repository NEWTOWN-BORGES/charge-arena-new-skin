extends SceneTree
## Castle Siege, mapa FLORESTA (feito no Blender com as árvores do jogo): monta-se, os castelos
## assentam nas clareiras planas, há caminho pelos trilhos de um castelo ao outro, o rio
## passa-se (pela ponte e a vau), a guarda das bordas trava os robôs e os bots avançam.
const Config = preload("res://scripts/castle_siege/siege_config.gd")
const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")

var failures := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: ", description)

func frames(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame

func run() -> void:
	seed(20261129)
	var cs = CastleSiege.new()
	cs.team_size = 2
	cs.map_id = "floresta"
	cs.open_shop_at_start = false
	root.add_child(cs)
	cs.controls.process_mode = Node.PROCESS_MODE_DISABLED
	for b in cs.bots:
		b.active = false
	var p = cs.player
	var blue = cs.castles[Config.TEAM_BLUE]
	var red = cs.castles[Config.TEAM_RED]
	check(String(cs.map.NAME) == "FLORESTA" and cs.world.get_node_or_null("Floresta") != null, "joga-se na floresta feita no Blender")
	await frames(2)
	for c in [blue, red]:
		for dz in [-8.0, 0.0, 8.0]:
			var g: float = cs.combat.ground(Vector3(c.center.x + 13.0 * float(c.front.x), 12.0, dz), 30.0)
			check(absf(g) < 0.25, "a clareira à frente do castelo é plana (y=%.2f)" % g)
	var route := PackedVector3Array()
	for k in 240:
		route = cs.nav.path(p.global_position, red.center) if cs.nav != null else PackedVector3Array()
		if route.size() > 2:
			break
		await physics_frame
	check(route.size() > 2 and route[route.size() - 1].distance_to(red.center) < 14.0, "há caminho pelos trilhos até ao castelo vermelho")
	# Pela ponte do meio e a vau, a andar.
	for z in [0.0, 12.0]:
		p.teleport(Vector3(-12.0, 1.0, z), -PI * 0.5)
		await frames(20)
		p.intent.move = Vector2(0, 1)
		await frames(300)
		p.intent.move = Vector2.ZERO
		check(p.global_position.x > 9.0, "atravessa-se o rio %s (x=%.1f)" % ["pela ponte" if z == 0.0 else "a vau", p.global_position.x])
	# A guarda das bordas.
	p.teleport(Vector3(-30.0, 3.0, -35.0), 0.0)
	await frames(20)
	p.intent.move = Vector2(0, 1)
	p.intent.sprint = true
	await frames(240)
	p.intent.move = Vector2.ZERO
	p.intent.sprint = false
	check(p.global_position.z > -40.5, "a guarda das bordas trava (z=%.1f)" % p.global_position.z)
	# Os bots jogam um bocado e avançam pelos trilhos.
	var start: Dictionary = {}
	for b in cs.bots:
		b.active = true
		start[b] = b.player.global_position
	await frames(1500)
	var moved := 0
	for b in cs.bots:
		if b.player.global_position.distance_to(start[b]) > 15.0 or int(b.player.deaths) > 0:
			moved += 1
	check(moved >= 2, "os bots avançam pelos trilhos (%d de %d)" % [moved, cs.bots.size()])
	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
