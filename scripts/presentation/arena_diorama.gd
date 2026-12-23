extends RefCounted
## Ilha Jardim: the grass diorama modelled in Blender (tools/blender/bake_world.py) with the
## Cycles lighting baked into its vertex colours: soft sun, sky fill, the shade in every
## corner. It is drawn unshaded, so it looks like the render and costs less than a lit map:
## one mesh, one material, nothing moving.
const WORLD = "res://art/worlds/jardim.glb"

const ArtStyle = preload("res://scripts/presentation/art_style.gd")
const PcLook = preload("res://scripts/presentation/pc_look.gd")
static var baked_material: ShaderMaterial

static func material() -> ShaderMaterial:
	# glTF colours are linear, and so is the light Cycles baked into them.
	if baked_material == null:
		baked_material = ShaderMaterial.new()
		baked_material.shader = preload("res://shaders/baked_world.gdshader")
		ArtStyle.baked(baked_material)
	return baked_material

static func baked_path(map_id: String) -> String:
	# The worlds baked for a map, by its id ("torre", "torre_terra"…).
	return "res://art/worlds/%s.glb" % map_id

## An arena of the story in its boss's world (tools/blender/arenas.py): the Cycles light in one picture, as in the
## hangar's scenes. The solid pieces show only the side they face (the glass wall behind the camera never hides the
## court); the leaves show both and sway.
const ARENAS := "res://art/arenas/"

static func stage(view, id: String, theme: Dictionary) -> void:
	var scene: PackedScene = load(ARENAS + id + ".glb")
	if scene == null:
		return
	var world: Node3D = scene.instantiate()
	world.name = "BakedWorld"
	view.add_child(world)
	var leaves := ShaderMaterial.new()
	leaves.shader = preload("res://shaders/cenario.gdshader")
	leaves.set_shader_parameter("luz", load(ARENAS + id + ".jpg"))
	if theme.has("corrupted"):
		var neon: Color = (theme.corrupted as Color).srgb_to_linear()
		leaves.set_shader_parameter("corrompido", 1.0)
		leaves.set_shader_parameter("neon", Vector3(neon.r, neon.g, neon.b))
		# (An arena that is dark by day gives up less light: "corrupted_gain" makes up for it.)
		leaves.set_shader_parameter("ganho", float(theme.get("corrupted_gain", 1.9)))
		leaves.set_shader_parameter("proprio", 0.80)
	elif preload("res://scripts/presentation/arena_finish.gd").raw:
		leaves.shader = preload("res://shaders/cenario_leve.gdshader")
	if PcLook.on():
		leaves.shader = load(PcLook.SCENERY)
	var solid: ShaderMaterial = leaves.duplicate()
	solid.shader = Shader.new()
	solid.shader.code = leaves.shader.code.replace("cull_disabled", "cull_back")
	for node in world.find_children("*", "MeshInstance3D", true, false):
		node.material_override = leaves if String(node.name).begins_with("folhas") else solid
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		PcLook.scenery(node)

## The light that reaches its court, for the court's own shader: x, z, width and depth of the picture in the arena.
const COURT_BOX := Vector4(-8.0, -12.0, 16.0, 24.0)

static func court(mat: ShaderMaterial, id: String, theme: Dictionary) -> void:
	mat.set_shader_parameter("own", 1.0)
	mat.set_shader_parameter("inlay", theme.inlay)
	mat.set_shader_parameter("shade", load(ARENAS + id + "_chao.jpg"))
	mat.set_shader_parameter("shade_box", COURT_BOX)

## The field of the Galaxy A15 (tools/a15/cozer_campo.gd): its plates, veins and marks already painted in one picture, instead
## of worked out for every pixel sixty times a second. Null where there is none (the other builds do not carry them).
const FIELDS := "res://art/arenas/leve/"

static func field(id: String, neon: String = "") -> ShaderMaterial:
	var name := id + ("_" + neon if neon != "" else "")
	if not ResourceLoader.exists(FIELDS + name + ".webp"):
		return null
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/court_leve.gdshader")
	mat.set_shader_parameter("campo", load(FIELDS + name + ".webp"))
	mat.set_shader_parameter("shade", load(ARENAS + id + "_chao.jpg"))
	mat.set_shader_parameter("shade_box", COURT_BOX)
	var tuned: Dictionary = load(FIELDS + "campo.json").data.get(name, {})
	if not tuned.is_empty():
		mat.set_shader_parameter("ganho", Vector3(tuned.k[0], tuned.k[1], tuned.k[2]))
		for i in 3:
			mat.set_shader_parameter(["brilho", "brilho_1", "brilho_2"][i], Vector3(tuned.c[i][0], tuned.c[i][1], tuned.c[i][2]))
	return mat

static func build(view, _theme: Dictionary, path: String = WORLD) -> void:
	var scene: PackedScene = load(path)
	if scene == null:
		return
	var world: Node3D = scene.instantiate()
	world.name = "BakedWorld"
	view.add_child(world)
	for node in world.find_children("*", "MeshInstance3D", true, false):
		node.material_override = material()
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
