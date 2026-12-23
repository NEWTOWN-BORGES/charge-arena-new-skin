extends SceneTree
## As arenas no mundo do chefe (tools/blender/arenas.py) e os tijolos novos (tools/blender/tijolos.py): cada arena traz o seu
## campo e a sua luz, cabe à volta do contorno do jogo e não pesa; cada robô tem o seu tijolo, leve.
const View = preload("res://scripts/presentation/arena_view.gd")
const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
const Campaign = preload("res://scripts/progression/campaign.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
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
	var made := 0
	for level in Campaign.LEVELS:
		var id := String(level.map.id)
		var theme: Dictionary = ArenaTheme.for_map(level.map)
		if String(theme.get("dressing", "")) != "cozida":
			continue
		made += 1
		check(theme.has("inlay") and ResourceLoader.exists("res://art/ui/maps/%s.png" % ArenaTheme.id_for(level.map)), "%s: tem o seu campo e a sua imagem" % id)
		var view = View.new()
		root.add_child(view)
		view.build(level.map.duplicate(true))
		await process_frame
		var world: Node3D = view.get_node("BakedWorld")
		check(world.get_child_count() >= 2 and triangles(world) < 110000, "%s: %d triângulos à volta do campo" % [id, triangles(world)])
		check(float(view.court_material.get_shader_parameter("own")) == 1.0 and view.court_material.get_shader_parameter("shade") != null, "%s: o chão leva a luz do sítio" % id)
		# Nada da arena entra no campo acima do chão, onde se joga.
		var inside := 0
		var pit := PackedVector2Array()
		for p in view.walls: pit.append(p * 0.985)
		for m in world.find_children("*", "MeshInstance3D", true, false):
			for v in (m.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
				var q: Vector3 = m.position + v
				if q.y > 0.05 and Geometry2D.is_point_in_polygon(Vector2(q.x, q.z), pit): inside += 1
		check(inside < 400, "%s: o campo está livre (%d pontos de folhas por cima da borda)" % [id, inside])
		view.free()
	check(made >= 1, "há %d arenas novas na história" % made)
	for skin in Robots.NEW_ROBOTS:
		var name: String = Robots.brick_part(int(skin))
		var n := 0
		for item in Robots.part(name): n += item[0].surface_get_array_index_len(0) / 3
		check(name.begins_with("tijolo_") and n > 100 and n < 1000, "%s: tijolo %s, %d triângulos" % [Robots.cast()[skin].name, name, n])
	print("TEST PASSED" if failed == 0 else "TEST FAILED")
	quit(1 if failed > 0 else 0)
