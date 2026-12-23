extends SceneTree
## As peças dos robôs e dos tijolos com menos triângulos, para a versão do A15 (art/robots/leve/<kit>.res, lidas por
## robots.gd, merged): numa partida um robô tem um dedo de altura e desenhava 85 mil triângulos. Corre dentro da cópia que se
## exporta, depois de importada:  godot --headless --path <cópia> -s tools/a15/aligeirar.gd
func _initialize() -> void:
	var Robots = load("res://scripts/presentation/robots.gd")
	DirAccess.make_dir_recursive_absolute("res://art/robots/leve")
	var full := 0
	var least := 0
	var done: Dictionary = {}
	for kit in Robots.NEW_KITS.values():
		if done.has(kit) or not ResourceLoader.exists("res://art/robots/%s.glb" % kit):
			continue
		done[kit] = true
		var scene: Node = load("res://art/robots/%s.glb" % kit).instantiate()
		var pieces: Dictionary = {}
		for part in scene.get_children():
			var items: Array = []
			for node in part.get_children():
				if not node is MeshInstance3D:
					continue
				var arrays: Array = node.mesh.surface_get_arrays(0)
				var maker := ImporterMesh.new()
				maker.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
				maker.generate_lods(180.0, 180.0, [])
				var options: Array = []
				# Só o melhor de cada degrau que o jogo usa.
				for step in Robots.LIGHT_STEPS:
					var best := -1
					for k in maker.get_surface_lod_count(0):
						if maker.get_surface_lod_size(0, k) <= step:
							best = k
					if best >= 0:
						options.append([step, maker.get_surface_lod_indices(0, best)])
				var count: int = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				full += count
				least += count if options.is_empty() else (options[-1][1] as PackedInt32Array).size() / 3
				items.append([(arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size(), options])
			pieces[String(part.name)] = items
		scene.free()
		var file := Resource.new()
		file.set_meta("pieces", pieces)
		var error := ResourceSaver.save(file, "res://art/robots/leve/%s.res" % kit, ResourceSaver.FLAG_COMPRESS)
		assert(error == OK)
	print("LEVE %d kits: %d mil triângulos, %d mil ao longe" % [done.size(), full / 1000, least / 1000])
	quit()
