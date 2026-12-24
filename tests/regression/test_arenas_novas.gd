extends SceneTree
## As arenas no mundo do rival (tools/blender/arenas.py) e os tijolos novos (tools/blender/tijolos.py): cada rival joga em casa,
## na sua arena, com a luz do sítio, à volta do contorno do jogo e sem pesar; na temporada 2, a mesma arena corrompida, no néon
## dele; os aceleradores estão desenhados onde as regras os têm; cada robô tem o seu tijolo, leve.
const View = preload("res://scripts/presentation/arena_view.gd")
const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
const Campaign = preload("res://scripts/progression/campaign.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const Rules = preload("res://scripts/gameplay/arena_rules.gd")
const Story = preload("res://scripts/story/story_script.gd")
var failed := 0

func check(ok: bool, what: String) -> void:
	if ok: print("ok  ", what)
	else:
		failed += 1
		push_error("FAIL: " + what)

func triangles(node: Node) -> int:
	var n := 0
	for m in node.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			n += m.mesh.surface_get_array_index_len(s) / 3
	return n

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var homes := {}
	for boss in [Story.BIT] + Story.ORDER: homes[Campaign.home_of(boss)] = true
	check(homes.size() == 12, "cada um dos doze robôs tem a sua arena (%d)" % homes.size())
	for index in homes:
		var level: Dictionary = Campaign.LEVELS[index]
		var id := String(level.map.id)
		var theme: Dictionary = ArenaTheme.for_map(level.map)
		check(ArenaTheme.baked(id) and theme.has("inlay") and ResourceLoader.exists(ArenaTheme.WORLD_PICTURE % ArenaTheme.id_for(level.map)), "%s: é uma arena cozida, com o seu campo e a sua imagem" % id)
		check(id in ArenaTheme.WORLDS and Campaign.quick_map(id).outline == level.map.outline, "%s: também se escolhe na partida rápida, no mesmo ringue" % id)
		var view = View.new()
		root.add_child(view)
		view.build(level.map.duplicate(true))
		await process_frame
		var world: Node3D = view.get_node("BakedWorld")
		check(world.get_child_count() >= 1 and triangles(world) < 110000, "%s: %d triângulos à volta do campo" % [id, triangles(world)])
		# (Nos perfis leves o chão é outro sombreador, court_leve, que só tem a luz do sítio.)
		var light_floor: bool = view.court_material.shader.resource_path.ends_with("court_leve.gdshader")
		check((light_floor or view.court_material.get_shader_parameter("own") == 1.0) and view.court_material.get_shader_parameter("shade") != null, "%s: o chão leva a luz do sítio" % id)
		# Nada da arena entra no campo acima do chão, onde a bola anda.
		var inside := 0
		var pit := PackedVector2Array()
		for p in Geometry2D.offset_polygon(PackedVector2Array(view.walls), -0.45)[0]: pit.append(p)
		for m in world.find_children("*", "MeshInstance3D", true, false):
			for v in (m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var q: Vector3 = m.position + v
				if q.y > 0.05 and Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), pit): inside += 1
		check(inside < 60, "%s: o campo está livre (%d pontos de folhas por cima da borda)" % [id, inside])
		# Os aceleradores: um por cada das regras, virado para o campo.
		var pads: Array = Rules.booster_pads(level.map)
		var right: bool = view.booster_nodes.size() == pads.size()
		for i in mini(pads.size(), view.booster_nodes.size()):
			var node: Node3D = view.booster_nodes[i]
			right = right and Vector2(node.position.x, node.position.z).distance_to(pads[i].p) < 0.01 and node.basis.z.dot(-node.position) > 0.0
		check(right, "%s: %d aceleradores no sítio, virados para o campo" % [id, pads.size()])
		if not pads.is_empty():
			view.boost_hit(pads[0].p + pads[0].n * 0.4)
			check(view.boost_glow[0] == 1.0 and view.boost_glow[1] == 0.0, "%s: só o acelerador em que a bola bate é que acende" % id)
			view.fade_boosters(1.0)
			check(view.boost_glow[0] == 0.0, "%s: e apaga-se" % id)
		view.free()
	# A temporada 2: a mesma arena, às escuras e no néon do rival, e outra vez à luz quando se volta à primeira.
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	for boss in Story.ORDER_HARD:
		var day: Dictionary = game.story_map(boss, false)
		var night: Dictionary = game.story_map(boss, true)
		check(ArenaTheme.baked(String(night.id)) and night.has("corrupted") and not day.has("corrupted"), "temporada 2, rival %d: %s corrompida, em #%s" % [boss, night.id, night.get("corrupted", "")])
	game.use_map(game.story_map(Story.GANCHO, false))
	check(not game.arena.theme.has("corrupted"), "o recife de dia")
	game.use_map(game.story_map(Story.GANCHO, true))
	check(game.arena.theme.has("corrupted") and game.arena.theme.accent == Color("35f0d0"), "o recife corrompido, no néon do GANCHO NEGRO")
	game.use_map(game.story_map(Story.GANCHO, false))
	check(not game.arena.theme.has("corrupted"), "e outra vez de dia")
	game.use_map(game.story_map(Story.FAISCA, true))
	game.use_map(game.story_map(Story.MAGNUS, true))
	check(game.rules.map.bricks == game.story_map(Story.MAGNUS, true).bricks and game.arena.map.bricks == game.rules.map.bricks, "o MAGNUS joga no telhado do FAÍSCA com a sua própria muralha")
	game.queue_free()
	await process_frame
	for skin in Robots.NEW_ROBOTS:
		var name: String = Robots.brick_part(int(skin))
		var n := 0
		for item in Robots.part(name): n += item[0].surface_get_array_index_len(0) / 3
		check(name.begins_with("tijolo_") and n > 100 and n < 1200, "%s: tijolo %s, %d triângulos" % [Robots.cast()[skin].name, name, n])
	print("TEST PASSED" if failed == 0 else "TEST FAILED")
	quit(1 if failed > 0 else 0)
