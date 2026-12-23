extends SceneTree
# Exporta as peças do mapa 3D de Voltara (tools/blender/voltara_mapa.py), tal como o jogo as
# constrói: as arenas do jogo original e os robôs dos rivais, cada um numa malha só, com a cor
# de cada material nas cores dos vértices (sRGB) e o acabamento no alfa (1 = luz, 0,75 metal,
# 0,5 escuro, 0,45 borracha, o resto pintura), como tools/export_world.gd. Headless serve.
#   godot --headless --path . -s tools/export_voltara_pieces.gd -- mundos aurora terra oceano orbita cidade
#   godot --headless --path . -s tools/export_voltara_pieces.gd -- robos 0 1 2 109 106
#   godot --headless --path . -s tools/export_voltara_pieces.gd -- robos_novos 0 1 2 … 23   (os redesenhados: <pele>_novo.glb)
# Escreve em .qa/voltara/mundos/<id>.glb e .qa/voltara/robos/<pele>.glb (.qa fica fora do git
# e do Godot). As peças das arenas do Castle Siege e do MATA-MATA já estão em art/worlds/.
const View = preload("res://scripts/presentation/arena_view.gd")
const Rules = preload("res://scripts/gameplay/arena_rules.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const Motion = preload("res://scripts/presentation/robot_motion.gd")
const OUT = "res://.qa/voltara/"
const PAINTED = 0.25
# A cor da equipa de cada robô no mapa: a dos cartões do hangar; o AGENTE e o VOLTZ têm a sua.
const TEAM = {109: "3b6fe0", 106: "a45cff"}

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		push_error("uso: -- mundos <ids…> | -- robos <peles…>")
		quit(1)
		return
	var kind: String = args[0]
	if kind == "robos_novos":
		Robots.force_new = Robots.NEW_ROBOTS.values()
	var view = View.new()
	view.bake_export = true
	view.quality_level = 2
	root.add_child(view)
	for item in args.slice(1):
		var holder: Node3D
		var name: String
		if kind == "mundos":
			var fresh = View.new()
			fresh.bake_export = true
			root.add_child(fresh)
			var layout = Rules.tower_map().merged({"id": "torre_" + String(item), "world": String(item)}, true)
			fresh.build(layout)
			# A construção junta o cenário por material e esconde as peças originais: lê-as na mesma.
			holder = merged(fresh.world_nodes, fresh, false)
			name = "mundos/" + String(item)
			fresh.queue_free()
		else:
			var skin := int(item)
			var stage = Node3D.new()
			root.add_child(stage)
			var pilot: Node3D = view.build_player(Color(TEAM.get(skin, "72ddc6")), 0, skin, stage)
			pilot.position = Vector3.ZERO
			for node in pilot.get_children():
				if node.name != "Body":
					node.queue_free()
			var body: Node3D = pilot.get_node("Body")
			# A arma na mão, como nos cartões: o braço que se transforma em canhão.
			var tracks: Array = body.get_meta("rig_tracks", [])
			if tracks.has("deploy"):
				body.set_meta("deploy", 1.0)
				Robots.pose_rig(body, 1.0)
			elif tracks.has("anchor"):
				body.set_meta("anchor", 0.0)
				Robots.pose_rig(body, 1.0)
			var gun: Node3D = body.get_node_or_null("Gun")
			if gun != null:
				gun.set_meta("kick", 0.0)
				var flash: Node3D = gun.get_node_or_null("Flash")
				if flash != null:
					flash.hide()
			Robots.carry_gun(body)
			await process_frame
			Robots.carry_gun(body)
			var mover = Motion.of(body)
			if mover != null:
				# Em pé, na pose de descanso do jogo.
				for i in 20:
					mover.update(0.05, Vector3.ZERO, true, 0.0, false, 0.0)
			holder = merged([body], stage, true)
			name = "robos/%d" % skin + ("_novo" if kind == "robos_novos" else "")
			stage.queue_free()
		var doc = GLTFDocument.new()
		var state = GLTFState.new()
		doc.append_from_scene(holder, state)
		var path = OUT + name + ".glb"
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
		print("PECA ", name, " ", doc.write_to_filesystem(state, path))
		holder.free()
		await process_frame
	quit()

func merged(nodes: Array, origin: Node3D, visible_only: bool) -> Node3D:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for node in nodes:
		collect(node, origin, st, visible_only)
	st.index()
	var holder = Node3D.new()
	var instance = MeshInstance3D.new()
	instance.name = "peca"
	instance.mesh = st.commit()
	holder.add_child(instance)
	return holder

func collect(node: Node, origin: Node3D, st: SurfaceTool, visible_only: bool) -> void:
	if node is MeshInstance3D and node.mesh != null and (not visible_only or (node as MeshInstance3D).is_visible_in_tree()):
		add_mesh(node, origin, st)
	for child in node.get_children():
		collect(child, origin, st, visible_only)

func add_mesh(node: MeshInstance3D, origin: Node3D, st: SurfaceTool) -> void:
	var mat = node.material_override
	var flat := Color.WHITE
	var finish := PAINTED
	var painted = false
	if mat == null and node.mesh.get_surface_count() > 0:
		mat = node.mesh.surface_get_material(0)
	if mat is StandardMaterial3D:
		if mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			return
		flat = mat.albedo_color
		finish = 1.0 if mat.get_meta("always_unshaded", false) else PAINTED
	elif mat is ShaderMaterial and mat.get_meta("robot_paint", false):
		painted = true
	elif mat is ShaderMaterial:
		# O ecrã da cara (o shader das emoções): vidro escuro.
		flat = Color(0.04, 0.045, 0.05)
		finish = 0.5
	else:
		return
	var xf: Transform3D = origin.global_transform.affine_inverse() * node.global_transform
	for s in range(node.mesh.get_surface_count()):
		var arrays = node.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var normals = arrays[Mesh.ARRAY_NORMAL]
		var colors = arrays[Mesh.ARRAY_COLOR]
		var index = arrays[Mesh.ARRAY_INDEX]
		var order: PackedInt32Array = index if index != null and index.size() > 0 else PackedInt32Array(range(verts.size()))
		for i in order:
			var c: Color = flat
			if painted and colors != null and colors.size() > i:
				var linear: Color = colors[i]
				c = Color(linear.r, linear.g, linear.b).linear_to_srgb()
				c.a = linear.a
			else:
				c.a = finish
			st.set_color(c)
			if normals != null and normals.size() > i:
				st.set_normal((xf.basis * normals[i]).normalized())
			st.add_vertex(xf * verts[i])
