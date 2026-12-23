extends SceneTree
## Os caminhos e os esconderijos do rival, a partir do que é sólido na DOCA 7 (art/fps/doca.json):
##   godot --headless --path . -s tools/fps/caminhos.gd
## Escreve art/fps/doca_nav.res e art/fps/doca_sitios.json (cada sítio com os lados de onde fica tapado, agachado e em pé).
const Map = preload("res://scripts/fps/fps_map.gd")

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
	ResourceSaver.save(mesh, Map.NAV)
	map.nav = mesh
	if not map._region.is_valid():
		map._region = NavigationServer3D.region_create()
		NavigationServer3D.region_set_map(map._region, map.get_world_3d().navigation_map)
		NavigationServer3D.map_set_cell_size(map.get_world_3d().navigation_map, mesh.cell_size)
		NavigationServer3D.map_set_cell_height(map.get_world_3d().navigation_map, mesh.cell_height)
	NavigationServer3D.region_set_navigation_mesh(map._region, mesh)
	var field: RID = map.get_world_3d().navigation_map
	NavigationServer3D.map_set_active(field, true)
	NavigationServer3D.map_force_update(field)
	for k in 30:
		await physics_frame
	print("mapa ", NavigationServer3D.map_get_iteration_id(field), " regiões ", NavigationServer3D.map_get_regions(field).size(), " perto ", map.near(Vector3(-21, 0, 0)))
	var home: Vector3 = map.start_of(0).origin
	var there: Vector3 = map.start_of(1).origin
	var way: PackedVector3Array = map.path(home, there)
	print("de casa a casa: ", way.size(), " pontos, acaba a ", snappedf(way[-1].distance_to(there), 0.01) if way.size() > 0 else -1.0, " m")
	var out := []
	for level in [-1.5, 0.0, 3.2]:
		for i in range(-26, 27):
			for j in range(-19, 20):
				var at := Vector3(i * 0.88, level + 0.1, j * 0.88)
				var on: Vector3 = map.near(at)
				if Vector2(on.x - at.x, on.z - at.z).length() > 0.3 or absf(on.y - level) > 0.35:
					continue
				var route: PackedVector3Array = map.path(home, on)
				if route.is_empty() or route[-1].distance_to(on) > 0.4:
					continue
				var low := 0
				var high := 0
				for side in 16:
					var a := side / 16.0 * TAU
					var dir := Vector3(sin(a), 0, cos(a))
					if not map.ray(on + Vector3(0, 0.62, 0), on + Vector3(0, 0.62, 0) + dir * 1.35).is_empty():
						low |= 1 << side
						if not map.ray(on + Vector3(0, 1.5, 0), on + Vector3(0, 1.5, 0) + dir * 1.45).is_empty():
							high |= 1 << side
				if low != 0:
					out.append([snappedf(on.x, 0.01), snappedf(on.y, 0.01), snappedf(on.z, 0.01), low, high])
	var file := FileAccess.open(Map.SPOTS, FileAccess.WRITE)
	file.store_string(JSON.stringify(out))
	file.close()
	print("esconderijos: ", out.size())
	quit()
