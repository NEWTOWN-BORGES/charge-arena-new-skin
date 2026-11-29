extends SceneTree
## Castle Siege, mapa CASTELO (Castle Kit do Kenney): monta-se com os modelos juntos em
## poucas malhas, os castelos ficam nas pontas, há caminho de base a base e os bots andam lá.
const Config = preload("res://scripts/castle_siege/siege_config.gd")
const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")
const SiegeKeep = preload("res://scripts/castle_siege/siege_keep.gd")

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
	var cs = CastleSiege.new()
	cs.map_id = "castelo"
	cs.team_size = 2
	cs.open_shop_at_start = false
	cs.map = SiegeKeep
	root.add_child(cs)
	cs.controls.process_mode = Node.PROCESS_MODE_DISABLED
	check(cs.map == SiegeKeep and cs.world.model_count > 300, "o castelo monta-se com os modelos do Kenney (%d)" % cs.world.model_count)
	check(cs.world.mesh_count() < 60, "juntos em poucas malhas (%d)" % cs.world.mesh_count())
	check(absf(cs.castles[Config.TEAM_RED].center.x - SiegeKeep.CASTLE_X) < 0.01 and absf(cs.castles[Config.TEAM_BLUE].center.x + SiegeKeep.CASTLE_X) < 0.01, "os castelos de tijolos ficam nas pontas do vale")
	var route := PackedVector3Array()
	for k in 120:
		route = cs.nav.path(cs.player.global_position, cs.castles[Config.TEAM_RED].center + Vector3(-12, 0, 0))
		if route.size() > 2:
			break
		await physics_frame
	var length := 0.0
	for k in range(1, route.size()):
		length += route[k - 1].distance_to(route[k])
	check(route.size() > 2 and length > 100.0, "há caminho de base a base (%.0f m)" % length)
	var start: Dictionary = {}
	for b in cs.bots:
		start[b] = b.player.global_position
	await frames(900)
	var moved := 0
	for b in cs.bots:
		if b.player.global_position.distance_to(start[b]) > 15.0 or b.player.deaths > 0:
			moved += 1
	check(moved == cs.bots.size(), "os bots saem da base e andam pelo vale (%d)" % moved)
	print("CASTLE SIEGE CASTELO OK: modelos ", cs.world.model_count, ", malhas ", cs.world.mesh_count(), ", caminho ", int(length), " m")
	quit(failures)
