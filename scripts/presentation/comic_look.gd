extends RefCounted
## The "bd" look (ArtStyle) on everything in the game, not only on the robots:
## - every 3D world gets the ink pass (comic_ink.gdshader): one full-screen quad per world that
##   inks the silhouettes and folds of all it sees (maps, props, bricks, effects);
## - every standard material (the maps' and props' StandardMaterial3D, the Kenney models) is
##   shaded in flat tones (Godot's toon diffuse and specular) with a matte finish.
## The robots' paint, their ink hulls, the baked worlds and the painted nature switch through
## ArtStyle itself. install() follows the scene as it grows (node_added); uninstall() puts every
## material back as it was, so turning the look off leaves nothing behind.
const ArtStyle = preload("res://scripts/presentation/art_style.gd")
const INK = preload("res://shaders/comic_ink.gdshader")
const META = "comic_original"

# The materials changed so far (weak), to put them back.
static var _changed: Array = []
# The ink quad of each world (World3D instance id → weakref).
static var _inks: Dictionary = {}
static var _installed := false

static func refresh(tree: SceneTree) -> void:
	if ArtStyle.ink():
		install(tree)
	else:
		uninstall(tree)

static func install(tree: SceneTree) -> void:
	if not _installed:
		_installed = true
		tree.node_added.connect(_on_node_added)
	_walk(tree.root)

static func uninstall(tree: SceneTree) -> void:
	if _installed:
		_installed = false
		if tree.node_added.is_connected(_on_node_added):
			tree.node_added.disconnect(_on_node_added)
	for ref in _changed:
		var mat = ref.get_ref()
		if mat != null and mat.has_meta(META):
			var saved: Dictionary = mat.get_meta(META)
			for key in saved:
				mat.set(key, saved[key])
			mat.remove_meta(META)
	_changed.clear()
	for key in _inks:
		var quad = _inks[key].get_ref()
		if quad != null and is_instance_valid(quad):
			quad.queue_free()
	_inks.clear()

static func _walk(node: Node) -> void:
	_on_node_added(node)
	for child in node.get_children():
		_walk(child)

static func _on_node_added(node: Node) -> void:
	if node is Camera3D:
		_ensure_ink.call_deferred(node)
	elif node is GeometryInstance3D:
		# Materials are often set just after the node joins the tree: look at the end of the frame.
		_toon_instance.call_deferred(node)

static func _ensure_ink(camera) -> void:
	# (untyped: a deferred call may arrive after the node is gone)
	if not is_instance_valid(camera) or not camera is Camera3D or not camera.is_inside_tree() or not ArtStyle.ink():
		return
	var world = camera.get_world_3d()
	if world == null:
		return
	var key = world.get_instance_id()
	if _inks.has(key):
		var held = _inks[key].get_ref()
		if held != null and is_instance_valid(held) and held.is_inside_tree():
			return
	var quad = MeshInstance3D.new()
	quad.name = "ComicInk"
	var mesh = QuadMesh.new()
	mesh.size = Vector2.ONE
	quad.mesh = mesh
	var mat = ShaderMaterial.new()
	mat.shader = INK
	mat.render_priority = Material.RENDER_PRIORITY_MAX
	quad.material_override = mat
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Never culled: it is drawn over the whole screen wherever it stands.
	quad.extra_cull_margin = 16384.0
	quad.sorting_offset = 1000.0
	# Under the viewport that owns the world (a 3D node under a hidden camera or panel would be
	# hidden with it, and sub-viewports usually share the main world).
	_world_owner(camera).add_child(quad)
	_inks[key] = weakref(quad)

static func _world_owner(camera: Node) -> Node:
	var view: Viewport = camera.get_viewport()
	while view != null and view != camera.get_tree().root and not view.own_world_3d and view.world_3d == null:
		var parent = view.get_parent()
		view = parent.get_viewport() if parent != null else null
	return view if view != null else camera.get_tree().root

static func _toon_instance(node) -> void:
	if not is_instance_valid(node) or not node is GeometryInstance3D or not ArtStyle.ink():
		return
	if node.name == "ComicInk":
		return
	_toon(node.material_override)
	if node is MeshInstance3D:
		var mesh: Mesh = node.mesh
		for i in range(node.get_surface_override_material_count()):
			_toon(node.get_surface_override_material(i))
			if mesh != null and i < mesh.get_surface_count():
				_toon(mesh.surface_get_material(i))
	elif node is MultiMeshInstance3D and node.multimesh != null and node.multimesh.mesh != null:
		var multi: Mesh = node.multimesh.mesh
		for i in range(multi.get_surface_count()):
			_toon(multi.surface_get_material(i))

static func _toon(mat: Material) -> void:
	# Lit standard materials only: unshaded ones (lights, effects) and shaders stay as they are.
	if not mat is BaseMaterial3D or mat.has_meta(META):
		return
	var base: BaseMaterial3D = mat
	if base.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED:
		return
	base.set_meta(META, {"diffuse_mode": base.diffuse_mode, "specular_mode": base.specular_mode,
		"roughness": base.roughness, "metallic_specular": base.metallic_specular})
	base.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	base.specular_mode = BaseMaterial3D.SPECULAR_TOON
	# Toon diffuse draws the edge between light and shade by the roughness: low is a hard edge.
	base.roughness = 0.12
	base.metallic_specular = 0.25
	_changed.append(weakref(base))
