extends SceneTree
## Os caminhos e os esconderijos dos bots do TÁTICO, a partir do que é sólido na ESTUFA VIVA (art/fps/estufa/estufa.json):
##   godot --headless --path . -s tools/fps/caminhos_estufa.gd
## Escreve nav.res e sitios.json (cada sítio com os lados de onde fica tapado, agachado e em pé).
const Map = preload("res://scripts/fps/tactic_map.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var map = Map.new()
	root.add_child(map)
	map.build(false)
	await physics_frame
	await physics_frame
	var mesh: NavigationMesh = map.bake_paths()
	print("caminhos: ", mesh.get_polygon_count(), " polígonos, ", mesh.vertices.size(), " vértices")
	map.nav = mesh
	var field: RID = map.get_world_3d().navigation_map
	if not map._region.is_valid():
		map._region = NavigationServer3D.region_create()
		NavigationServer3D.region_set_map(map._region, field)
	NavigationServer3D.map_set_cell_size(field, mesh.cell_size)
	NavigationServer3D.map_set_cell_height(field, mesh.cell_height)
	NavigationServer3D.region_set_navigation_mesh(map._region, mesh)
	NavigationServer3D.map_set_active(field, true)
	NavigationServer3D.map_force_update(field)
	for k in 20:
		await physics_frame
	var home: Vector3 = Map.spawn(true, 2).origin
	# O que não se alcança (o meio dos canteiros) sai: senão "o sítio mais perto" podia ficar atrás de uma sebe.
	var kept := NavigationMesh.new()
	for what in ["cell_size", "cell_height", "agent_radius", "agent_height", "agent_max_climb", "agent_max_slope"]:
		kept.set(what, mesh.get(what))
	var corners := PackedVector3Array()
	var known := {}
	for k in mesh.get_polygon_count():
		var poly: PackedInt32Array = mesh.get_polygon(k)
		var mid := Vector3.ZERO
		for v in poly:
			mid += mesh.vertices[v] / poly.size()
		var way: PackedVector3Array = map.path(home, mid)
		if way.is_empty() or way[-1].distance_to(mid) > 0.45:
			continue
		var again := PackedInt32Array()
		for v in poly:
			if not known.has(v):
				known[v] = corners.size()
				corners.append(mesh.vertices[v])
			again.append(known[v])
		kept.add_polygon(again)
	kept.vertices = corners
	print("alcançam-se: ", kept.get_polygon_count(), " polígonos")
	ResourceSaver.save(kept, Map.NAV_FILE)
	map.nav = kept
	NavigationServer3D.region_set_navigation_mesh(map._region, kept)
	NavigationServer3D.map_force_update(field)
	for k in 20:
		await physics_frame
	var north: Vector3 = Map.spawn(false, 2).origin
	var walk := func(from: Vector3, to: Vector3) -> String:
		var way: PackedVector3Array = map.path(from, to)
		var length := 0.0
		for k in range(1, way.size()):
			length += way[k].distance_to(way[k - 1])
		var miss := way[-1].distance_to(to) if way.size() > 0 else 99.0
		return "%5.1f m%s" % [length, "" if miss < 0.8 else "  FALHA por %.1f m" % miss]
	for letter in Map.SITES:
		for group in [["planta", Map.PLANTS], ["guarda", Map.HOLDS], ["posto", Map.POSTS]]:
			for at in group[1][letter]:
				print(letter, " ", group[0], " ", at, "  atacantes ", walk.call(home, Map.level(at)), "  defensores ", walk.call(north, Map.level(at)))
	for house in Map.HOUSES:
		print(house, "  ", walk.call(home, Map.level(Map.HOUSES[house][1])))
	var out := []
	var i := -Map.HALF + 1.0
	while i < Map.HALF - 1.0:
		var j := -Map.HALF + 1.0
		while j < Map.HALF - 1.0:
			var at := Vector3(i, 0, j)
			j += 1.1
			if not Map.walkable(at.x, at.z):
				continue
			at = Map.level(at)
			var on: Vector3 = map.near(at)
			if Vector2(on.x - at.x, on.z - at.z).length() > 0.35 or absf(on.y - at.y) > 0.4:
				continue
			var low := 0
			var high := 0
			for side in 16:
				var a := side / 16.0 * TAU
				var dir := Vector3(sin(a), 0, cos(a))
				if not map.ray(on + Vector3(0, 0.75, 0), on + Vector3(0, 0.75, 0) + dir * 1.5).is_empty():
					low |= 1 << side
					if not map.ray(on + Vector3(0, 1.55, 0), on + Vector3(0, 1.55, 0) + dir * 1.6).is_empty():
						high |= 1 << side
			if low == 0:
				continue
			var route: PackedVector3Array = map.path(home, on)
			if route.is_empty() or route[-1].distance_to(on) > 0.5:
				continue
			out.append([snappedf(on.x, 0.01), snappedf(on.y, 0.01), snappedf(on.z, 0.01), low, high])
		i += 1.1
	var file := FileAccess.open(Map.SPOTS_FILE, FileAccess.WRITE)
	file.store_string(JSON.stringify(out))
	file.close()
	print("esconderijos: ", out.size())
	quit()
