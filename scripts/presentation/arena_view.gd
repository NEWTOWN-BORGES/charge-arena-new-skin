extends Node3D
## Stylized floating stadium. Beveled reusable meshes, soft decals and bounded VFX.
const CYAN = Color("00caff")
const CORAL = Color("ff2a4b")
const LIME = Color("00f084")
const CREAM = Color("f0f5fa")
const DARK = Color("141d28")
const GOLD = Color("ffb703")
# Accents of the boss skins (their main colours live in Skins.CATALOG).
const COPPER = Color("c07a45")
const WOOD = Color("6e4a2e")
const STORM_YELLOW = Color("e0b84a")
const Rules = preload("res://scripts/gameplay/arena_rules.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const Powers = preload("res://scripts/gameplay/powers.gd")
const SOFT_DISC = preload("res://shaders/soft_disc.gdshader")
const GameFeel = preload("res://scripts/settings/game_feel.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const Motion = preload("res://scripts/presentation/robot_motion.gd")
const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
const ArenaDressing = preload("res://scripts/presentation/arena_dressing.gd")
const ArenaStadium = preload("res://scripts/presentation/arena_stadium.gd")
const ArenaSky = preload("res://scripts/presentation/arena_sky.gd")
const ArenaGround = preload("res://scripts/presentation/arena_ground.gd")
const ArenaSea = preload("res://scripts/presentation/arena_sea.gd")
const ArenaSpace = preload("res://scripts/presentation/arena_space.gd")
const ArenaCity = preload("res://scripts/presentation/arena_city.gd")
const ArenaDiorama = preload("res://scripts/presentation/arena_diorama.gd")
const ArenaLife = preload("res://scripts/presentation/arena_life.gd")
const Fx = preload("res://scripts/presentation/fx.gd")
const LaserBolts = preload("res://scripts/presentation/laser_bolts.gd")
const ShotForms = preload("res://scripts/presentation/shot_forms.gd")
const Light = preload("res://scripts/presentation/light_shapes.gd")
const CombatFinish = preload("res://scripts/presentation/combat_finish.gd")
const AnchorShot = preload("res://scripts/presentation/anchor_shot.gd")
const StarChart = preload("res://scripts/presentation/star_chart.gd")
const Floater = preload("res://scripts/presentation/floater.gd")
const Wings = preload("res://scripts/presentation/wings.gd")
const Shards = preload("res://scripts/presentation/shards.gd")
const PowerLooks = preload("res://scripts/presentation/power_looks.gd")
const VOID_WAVE = preload("res://shaders/void_wave.gdshader")
const ArenaFinish = preload("res://scripts/presentation/arena_finish.gd")
const ArtStyle = preload("res://scripts/presentation/art_style.gd")
const PcLook = preload("res://scripts/presentation/pc_look.gd")
const GRASS = preload("res://shaders/grass_painted.gdshader")
const GLASS = preload("res://shaders/glass.gdshader")
const GUIDE_DOTS = 74
# How much light each kind of shot throws around it (its shape is in laser_bolts.gd): plain, blast, machine gun, fan, marksman,
# cluster shell, ricochet, shard.
const POWER_SHOT_LIGHT = [1.0, 1.4, 0.8, 0.8, 1.2, 1.5, 1.0, 0.6]
# A closer gameplay framing makes the bevels, pilots and particles easier to
# read while the enlarged walls still remain fully visible.
const LANDSCAPE_SIZE = 17.0 * Rules.MAP_SCALE
var units: Array = []
# Which robot cast each team's running power (see Rules.caster): its effects come from it.
var casters: Array = [0, 1]
var crafting_pilot = false
var brick_nodes: Array = []
var goals: Array = []
# The laser bolts of every shot in the air (laser_bolts.gd), and the lamp that flies with each.
var lasers: Node3D
var looks = PowerLooks.new(self)                # the drone, the acid, the echo, the adrenaline and the combos
var projectiles: Dictionary = {}
var sentries: Dictionary = {}
var effects: Array = []
var presentation_environment: Environment
# The scenery the dressing built (exported to be baked), and whether this build is for that.
var world_nodes: Array = []
# Pivots of the moving scenery (clouds, fish schools, asteroids) and their turn per second.
var drifters: Array = []
var bake_export = false
var court_material: ShaderMaterial
## The field wears its picture (court_leve.gdshader), which no lamp lights: apply_mood tells it how bright the room is.
var court_painted := false
# The arena environment (colours of floor, sky, blocks and stadium); see arena_theme.gd.
var theme: Dictionary = {}
# GPU particle batches (sparks, glows, smoke, rings, debris); see fx.gd.
var fx: Node3D
# Shot lamps waiting to be reused.
var lamp_pool: Array[Node3D] = []
var camera: Camera3D
var aim_line: Node3D
var materials: Dictionary = {}
var shapes: Dictionary = {}
var phase_before = ""
var stuns_before: Array = [0.0, 0.0]
# The run along the rail: a step cycle per pilot, how fast it is going (smoothed) and to
# which side of its own body it is heading.
var gait_phase: Array = [0.0, 0.0]
var gait_speed: Array = [0.0, 0.0]
var gait_side: Array = [0.0, 0.0]
var clock = 0.0
var ball_previous: Dictionary = {}
var trail_timer = 0.0
var booster_nodes: Array = []
var obstacle_nodes: Array = []
# True while the two walls are crossing over, so they are put back down exactly once.
var carrying = false
# Whether each side's wall is currently showing its crystal plating.
var plated: Array = [false, false]
# The running total of damage each side is taking from the power landing right now. One
# number that climbs answers the only question worth asking - how much did that take off
# in all - where forty little ones only buried the field in digits.
var tally: Array = [{}, {}]
const TALLY_HOLD = 1.0
const TALLY_FADE = 0.35
var effect_limit = 112
# Floating numbers draw on top of that budget instead of competing with it. They are text,
# they cost almost nothing, and they were the first thing dropped in a crowded frame -
# which is the frame where the player most needs to know what just happened.
const NUMBER_ALLOWANCE = 30
# How high above the floor the storm and the meteors come from.
const SKY_TOP = 8.4
# And how tall the bolt itself is drawn.
const BOLT_TOP = 5.4
var trail_interval = 0.035
var brick_instances: Array = []
var brick_batches: Array = []
var static_batch_count = 0
var previous_motion: Dictionary = {}
var view_bounds = Rect2()
# The layout this stadium was built for (see Rules.default_map).
var map: Dictionary = {}
var walls: Array = []
var unit_skins: Array = [0, 0]
# Which pilots glare: season two's corrupted friends (the story sets it).
var angry: Array = [false, false]
# Cape, goal curtain and repulsor rings, one set per team.
var power_nodes: Array = []
# Campaign bosses wear their team's red until beaten (see Skins.colors).
var unit_tints: Array = [false, false]
# A colour that replaces the team's on the pilot itself, for opponents with no palette.
var unit_hues: Array = ["", ""]
var shot_colors: Array = [CYAN, CORAL]
# OFICINA looks per side: palette overrides and a shot colour ("" the skin's own, a hex
# colour, or "rainbow").
var unit_paints: Array = [{}, {}]
var unit_shots: Array = ["", ""]
var unit_looks: Array = ["", ""]
# The OFICINA brick style each side's wall is built in ("" = the robot's own brick).
var unit_bricks: Array = ["", ""]
var showroom_paint: Dictionary = {}
var aim_guide: Node3D
var guide_dots: MultiMeshInstance3D
# How many guide dots the current prediction shows.
var guide_shown = 0
var guide_marker: MeshInstance3D
var guide_enabled = true
var guide_timer = 0.0
var guide_angle = INF
var soft_disc_nodes: Array = []
var secondary_light: DirectionalLight3D
var quality_level = 0
# The marks of light on the floor: an option of the player's (OPÇÕES, imagem).
var floor_marks = true
# Camera shake: a strength that decays, added to the camera's resting place.
var camera_home = Vector3(0, 21.8, 18.3)
# Shared tuning for everything the player feels; main.gd hands in the same object.
var feel = GameFeel.new()
# Layered, directional camera shakes: {strength, age, life, hz, dir, seed}.
var shakes: Array = []
# Visual hit-stop and time dilation: the effects' own clock, which can hold still or slow
# down for a beat while the match itself runs on untouched.
var fx_clock = 0.0
# Shader warm-up: invisible samples of every kind of effect material, drawn for a few frames
# while nothing is happening yet, so no effect compiles its shader in the middle of a match.
var warm_root: Node3D
var warm_frames = 0
var hitstop_left = 0.0
var dilation_left = 0.0
var dilation_rate = 1.0
var shake_scale = 0.55
var shot_age = [1.0, 1.0]
# What each round in the air is (shot_forms.gd) and from which side the blade that threw it came: id -> [form, side].
var projectile_form: Dictionary = {}
# Os dois cortes dos lados do leque da katana: só se veem, o que acerta é a flecha do meio.
var fan_cuts: Array = []
var fan_serial := 0
var twin_side: Dictionary = {}      # quem tem dois canhões (BROTO) dispara ora um ora outro: 1 = direito, -1 = esquerdo
const FAN_ANGLE := 0.30
const FAN_SPEED := 17.0
const FAN_LIFE := 0.30
var cut_side: Dictionary = {}
var feedback_pool: Array[Node3D] = []
var feedback_allocated = 0
const FEEDBACK_POOL_LIMIT = 80
var brick_reactions: Dictionary = {}
# Effects waiting for their moment: {"time": seconds, "call": Callable}.
var pending: Array = []
# Reuse lamps instead of creating/destroying them during ultimates; particles live in the
# fixed GPU batches of fx.gd.
const LIGHT_POOL_LIMIT = 8
var light_pool: Array[OmniLight3D] = []
var active_lights = 0
# Ultimate mood: from the first spark of a windup to the last blow of the ultimate, the sky
# and the room dim a little, so what the ultimate throws out is the brightest thing in the
# arena. Big blasts light the whole field for a moment through the key light itself (free on
# a phone, unlike a lamp), and the sun ray keeps it lit warm for as long as it burns.
const MOOD_DARK = 0.34
const MOOD_SKY_DARK = 0.42
var key_light: DirectionalLight3D
var backdrop_mat: ShaderMaterial
var mood_base: Dictionary = {}
var mood = 0.0
var mood_hold = 0.0
var sun_glow = 0.0
var laser_glow = 0.0
var field_light = 0.0
var field_decay = 1.0
var field_tint = Color.WHITE
# Two lamps per side that follow the laser and the sun ray: one halfway down the beam,
# one where it lands. Always part of the scene (warmed with the shaders), dark when idle.
var beam_lamps: Array = []

func prepare_fx_pool() -> void:
	for i in range(LIGHT_POOL_LIMIT):
		var lamp = OmniLight3D.new()
		lamp.shadow_enabled = false
		lamp.hide()
		add_child(lamp)
		light_pool.append(lamp)
	beam_lamps.clear()
	for team in range(2):
		var pair: Array = []
		for i in range(2):
			var lamp = OmniLight3D.new()
			lamp.shadow_enabled = false
			lamp.light_energy = 0.0
			lamp.omni_range = 0.1
			lamp.position = Vector3(0, -50, 0)
			add_child(lamp)
			pair.append(lamp)
		beam_lamps.append(pair)

func material(color: Color, luminous: bool = false) -> Material:
	var key = str(color) + str(luminous)
	if materials.has(key):
		return materials[key]
	var mat = StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.52
	mat.metallic = 0.12
	if color == CREAM:
		mat.roughness = 0.48
		mat.clearcoat_enabled = true
		mat.clearcoat = 0.22
		mat.clearcoat_roughness = 0.42
	elif color == GOLD:
		mat.metallic = 0.72
		mat.roughness = 0.32
	elif color == DARK:
		mat.roughness = 0.76
	if luminous:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.set_meta("always_unshaded", luminous)
	if color.a < 1:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ArenaFinish.surface(mat, quality_level)
	if ArtStyle.painted_nature() and not luminous and String(mat.get_meta("surface_finish", "")) == "grass":
		# The meadow, painted and combed by the wind.
		var meadow = ShaderMaterial.new()
		meadow.shader = GRASS
		meadow.set_shader_parameter("grass", color)
		materials[key] = meadow
		return meadow
	materials[key] = mat
	return mat

func mesh(parent: Node3D, shape: Mesh, pos: Vector3, color: Color, luminous: bool = false) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = shape
	node.material_override = material(color, luminous)
	node.position = pos
	# Soft contact decals avoid expensive shadow maps and shadow acne on phones.
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func triangle(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	st.set_normal((c - a).cross(b - a).normalized())
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)

func beveled_shape(dim: Vector3, bevel: float) -> ArrayMesh:
	var key = str(dim) + str(bevel)
	if shapes.has(key):
		return shapes[key]
	if bevel <= 0.0 and ArenaFinish.raw:
		var plain := BoxMesh.new()
		plain.size = dim
		var tool := SurfaceTool.new()
		tool.create_from(plain, 0)
		shapes[key] = tool.commit()
		return shapes[key]
	var half = dim * 0.5
	var b = minf(bevel, minf(half.x, minf(half.y, half.z)) * 0.8)
	var rings: Array = []
	for layer in range(4):
		var inset = b if layer == 0 or layer == 3 else 0.0
		var x = half.x - inset
		var z = half.z - inset
		var y = [-half.y, -half.y + b, half.y - b, half.y][layer]
		var cut = minf(b, minf(x, z) * 0.5)
		rings.append([Vector3(-x + cut, y, -z), Vector3(x - cut, y, -z), Vector3(x, y, -z + cut), Vector3(x, y, z - cut), Vector3(x - cut, y, z), Vector3(-x + cut, y, z), Vector3(-x, y, z - cut), Vector3(-x, y, -z + cut)])
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(8):
		var j = (i + 1) % 8
		triangle(st, Vector3(0, half.y, 0), rings[3][i], rings[3][j])
		triangle(st, Vector3(0, -half.y, 0), rings[0][j], rings[0][i])
		for layer in range(3):
			triangle(st, rings[layer][i], rings[layer][j], rings[layer + 1][j])
			triangle(st, rings[layer][i], rings[layer + 1][j], rings[layer + 1][i])
	var shape = st.commit()
	shapes[key] = shape
	return shape

func box(parent: Node3D, pos: Vector3, dimensions: Vector3, color: Color, luminous: bool = false, bevel: float = 0.06) -> MeshInstance3D:
	if crafting_pilot and not luminous and dimensions.x * dimensions.y * dimensions.z > 0.004 and minf(dimensions.x, minf(dimensions.y, dimensions.z)) > 0.07:
		return mesh(parent, rounded_pilot_shape(dimensions, maxf(bevel, 0.07)), pos, color, luminous)
	return mesh(parent, beveled_shape(dimensions, bevel), pos, color, luminous)

func rounded_pilot_shape(dim: Vector3, radius: float) -> ArrayMesh:
	var r = minf(radius, minf(dim.x, minf(dim.y, dim.z)) * 0.45)
	var key = "pilot_round" + str(dim) + str(r)
	if shapes.has(key): return shapes[key]
	var half = dim * 0.5
	var inner = half - Vector3.ONE * r
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Six rounded patches with analytic normals: smooth enamel, flat central panels.
	for axis in range(3):
		var u = (axis + 1) % 3
		var v = (axis + 2) % 3
		var us = [-half[u], -half[u] + r * 0.3, -inner[u], inner[u], half[u] - r * 0.3, half[u]]
		var vs = [-half[v], -half[v] + r * 0.3, -inner[v], inner[v], half[v] - r * 0.3, half[v]]
		for sign_value in [-1.0, 1.0]:
			for x in range(5):
				for y in range(5):
					var order = [Vector2i(x,y), Vector2i(x,y+1), Vector2i(x+1,y+1), Vector2i(x,y), Vector2i(x+1,y+1), Vector2i(x+1,y)]
					if sign_value < 0: order.reverse()
					for at in order:
						var point = Vector3.ZERO
						point[axis] = half[axis] * sign_value
						point[u] = us[at.x]
						point[v] = vs[at.y]
						var core = point.clamp(-inner, inner)
						var normal = (point - core).normalized()
						st.set_normal(normal)
						st.add_vertex(core + normal * r)
	var shape = st.commit()
	shapes[key] = shape
	return shape

func cylinder(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color, luminous: bool = false, segments: int = 48) -> MeshInstance3D:
	var key = "c" + str(radius) + str(height) + str(segments)
	if not shapes.has(key):
		var shape = CylinderMesh.new()
		shape.top_radius = radius
		shape.bottom_radius = radius
		shape.height = height
		shape.radial_segments = segments
		shapes[key] = shape
	return mesh(parent, shapes[key], pos, color, luminous)

func cone(parent: Node3D, pos: Vector3, radius: float, height: float, color: Color, luminous: bool = false, segments: int = 24) -> MeshInstance3D:
	var key = "cone" + str(radius) + str(height) + str(segments)
	if not shapes.has(key):
		var shape = CylinderMesh.new()
		shape.top_radius = 0.0
		shape.bottom_radius = radius
		shape.height = height
		shape.radial_segments = segments
		shapes[key] = shape
	return mesh(parent, shapes[key], pos, color, luminous)

func sphere(parent: Node3D, pos: Vector3, scale_value: Vector3, color: Color, luminous: bool = false) -> MeshInstance3D:
	# Spend geometry on helmet silhouettes, not on sparks only a few pixels wide.
	var diameter = maxf(scale_value.x, maxf(scale_value.y, scale_value.z))
	var detail = 40 if diameter >= 0.65 else (24 if diameter >= 0.3 else 12)
	var key = "sphere" + str(detail)
	if not shapes.has(key):
		var shape = SphereMesh.new()
		shape.radius = 0.5
		shape.height = 1.0
		shape.radial_segments = detail
		shape.rings = detail / 2
		shapes[key] = shape
	var node = mesh(parent, shapes[key], pos, color, luminous)
	node.scale = scale_value
	return node

func torus(parent: Node3D, pos: Vector3, radius: float, thickness: float, color: Color, luminous: bool = true) -> MeshInstance3D:
	var key = "r" + str(radius) + str(thickness)
	if not shapes.has(key):
		var shape = TorusMesh.new()
		shape.inner_radius = radius - thickness
		shape.outer_radius = radius + thickness
		shape.rings = 64
		shape.ring_segments = 8
		shapes[key] = shape
	return mesh(parent, shapes[key], pos, color, luminous)

func segment(parent: Node3D, a: Vector3, b: Vector3, width: float, height: float, color: Color, luminous: bool = false) -> MeshInstance3D:
	var node = box(parent, (a + b) * 0.5, Vector3(a.distance_to(b), height, width), color, luminous)
	node.rotation.y = -atan2(b.z - a.z, b.x - a.x)
	return node

func soft_disc(parent: Node3D, pos: Vector3, size_value: Vector2, color: Color) -> MeshInstance3D:
	var shape_key = "plane" + str(size_value)
	if not shapes.has(shape_key):
		var shape = PlaneMesh.new()
		shape.size = size_value
		shapes[shape_key] = shape
	var node = mesh(parent, shapes[shape_key], pos, color, true)
	node.material_override = soft_disc_material(color)
	soft_disc_nodes.append(node)
	node.visible = quality_level > 0
	return node

func light_pool_material(color: Color) -> ShaderMaterial:
	# The pool of light a lit round throws on the court: the soft disc, added to the floor
	# instead of laid over it, so it brightens even the dark stone.
	var key = "pool" + str(color)
	if not materials.has(key):
		if not materials.has("pool:shader"):
			var shader = Shader.new()
			shader.code = SOFT_DISC.code.replace("render_mode unshaded,", "render_mode blend_add, unshaded,")
			materials["pool:shader"] = shader
		var mat = ShaderMaterial.new()
		mat.shader = materials["pool:shader"]
		mat.set_shader_parameter("tint", color)
		mat.set_shader_parameter("falloff", 2.4)
		materials[key] = mat
	return materials[key]

func soft_disc_material(color: Color) -> ShaderMaterial:
	var key = "disc" + str(color)
	if not materials.has(key):
		var mat = ShaderMaterial.new()
		mat.shader = SOFT_DISC
		mat.set_shader_parameter("tint", color)
		materials[key] = mat
	return materials[key]

func set_shadows(on: bool) -> void:
	# Options switched real shadows on or off: the sun is set up again from the world's light.
	if ArtStyle.real_shadows == on:
		return
	ArtStyle.real_shadows = on
	if not is_instance_valid(key_light):
		return
	key_light.light_color = theme.get("key", theme.get("sun", Color("fff3e6")))
	key_light.light_energy = float(theme.get("key_energy", 1.1))
	key_light.rotation_degrees = Vector3(-52, -35, 0)
	ArtStyle.key_light(key_light, quality_level)
	capture_mood_base()

func set_quality(level: int) -> void:
	quality_level = clampi(level, 0, 2)
	if presentation_environment != null:
		settle_mood()
		ArenaFinish.environment(presentation_environment, quality_level)
		world_ambient()
	capture_mood_base()
	renew_sky()
	if court_material != null: court_material.set_shader_parameter("finish_quality", float(quality_level))
	Robots.set_quality(self, quality_level)
	if fx != null: fx.quality = quality_level
	# Persistent beams and shells follow profile changes too, without rebuilding their nodes.
	for power_root in power_nodes:
		for part in power_root.find_children("*", "MeshInstance3D", true, false):
			var energy = part.material_override
			if energy is ShaderMaterial and energy.shader == ENERGY:
				energy.set_shader_parameter("detail_quality", 0.0 if quality_level == 0 else 1.0)
	# Transparent contact decals are the largest group of separate draw calls.
	# Keep them in the two prettier profiles and remove them entirely on Leve.
	for node in soft_disc_nodes:
		if is_instance_valid(node):
			node.visible = quality_level > 0 and not PcLook.on()
	show_home(lobby_view)
	for mat in materials.values():
		if mat is StandardMaterial3D:
			# Leve lights per vertex: the studio's soft volume without per-pixel light.
			ArenaFinish.surface(mat, quality_level)

## Takes the marks of light off the floor, or brings them back. The half that a slow field covers stays drawn: it is the
## power itself, and not a mark it leaves.
func set_floor_marks(on: bool) -> void:
	floor_marks = on
	for power_root in power_nodes:
		for path in ["Windup/Ground", "Immune/Ground"]:
			var seal = power_root.get_node_or_null(path)
			if seal != null:
				seal.visible = on
	if on:
		return
	for effect in effects:
		if effect.has("mark"):
			effect.ttl = 0.0

## The season-two worlds bring their own night light (dawn, dusk or midnight).
func world_ambient() -> void:
	if not theme.has("ambient"):
		return
	presentation_environment.ambient_light_color = theme.ambient
	presentation_environment.ambient_light_energy *= float(theme.get("ambient_energy", 1.0))
	# No bright studio dome in the reflections: the night stays dark.
	presentation_environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED

## Puts the lights back to the world's own before anything measures them: an ultimate dims the room, and a quality changed in
## the middle of one (from the pause) took the dimmed light for the real one and kept it for good.
func settle_mood() -> void:
	if mood_base.is_empty() or not is_instance_valid(key_light):
		return
	key_light.light_energy = mood_base.key
	key_light.light_color = mood_base.key_color
	if is_instance_valid(secondary_light):
		secondary_light.light_energy = mood_base.fill

## The studio dome baked again once the screen has its new buffers (see ArenaFinish.bake_sky), here and in the pilot's own
## world: a few frames later, and once more in case the phone was still changing over.
func renew_sky() -> void:
	if not is_inside_tree() or presentation_environment == null:
		return
	for wait in [0.12, 0.7]:
		get_tree().create_timer(wait).timeout.connect(func() -> void:
			if presentation_environment == null:
				return
			ArenaFinish.bake_sky()
			presentation_environment.sky = ArenaFinish.studio_sky
			if is_instance_valid(home) and home.env != null:
				home.env.sky = ArenaFinish.studio_sky
			sky_renewed.emit())

func world_label(text: String, pos: Vector3, color: Color, font_size: int = 48, horizontal: bool = true) -> Label3D:
	var label = Label3D.new()
	label.text = text
	label.font_size = font_size
	label.pixel_size = 0.008
	label.modulate = color
	label.outline_size = 0
	label.no_depth_test = false
	label.position = pos
	if horizontal:
		label.rotation_degrees.x = -90
	add_child(label)
	return label

func platform(outline: Array, height: float, depth: float, color: Color) -> MeshInstance3D:
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# The cap fans from the outline's own middle: a pad off to the side fanned from the world
	# origin ran its triangles under the field (seen through the glass floor in space).
	var middle := Vector2.ZERO
	for p in outline:
		middle += p
	middle /= maxf(outline.size(), 1)
	for i in range(outline.size()):
		var a = Vector3(outline[i].x, height, outline[i].y)
		var b = Vector3(outline[(i + 1) % outline.size()].x, height, outline[(i + 1) % outline.size()].y)
		triangle(st, Vector3(middle.x, height, middle.y), a, b)
		triangle(st, a, a - Vector3.UP * depth, b - Vector3.UP * depth)
		triangle(st, a, b - Vector3.UP * depth, b)
	return mesh(self, st.commit(), Vector3.ZERO, color)

## The paint of the field: its plates, seams and marks, in the colours of its world.
func court_paint(dressing: String) -> ShaderMaterial:
	var court_mat = ShaderMaterial.new()
	court_mat.shader = preload("res://shaders/court.gdshader")
	if theme.get("glass_floor", false):
		# Space: plates of glass, seams and paint solid, the stars showing through.
		var glass = Shader.new()
		# Only the faces towards the camera: seen through the top, the slab's own underside
		# and inner sides made a pale band across the field.
		glass.code = court_mat.shader.code.replace("	SPECULAR = 0.45;", "	SPECULAR = 0.45;\n	ALPHA = mix(0.82, 1.0, max(seam, paint));").replace("cull_disabled", "cull_back")
		court_mat.shader = glass
		# Glass is drawn with the other see-through things, sorted by distance: a shot, a beam
		# or an ultimate over the field could fall behind it and vanish under the floor. The
		# floor is always the first of them, so everything on it draws on top.
		court_mat.render_priority = Material.RENDER_PRIORITY_MIN
	court_mat.set_shader_parameter("surface_grain", ArenaFinish.SURFACES.graphite[0])
	court_mat.set_shader_parameter("floor_color", theme.floor)
	court_mat.set_shader_parameter("floor_alt", theme.floor_alt)
	court_mat.set_shader_parameter("seam_color", theme.seam)
	court_mat.set_shader_parameter("line_color", theme.line)
	court_mat.set_shader_parameter("team_near", CYAN)
	court_mat.set_shader_parameter("team_far", CORAL)
	ArtStyle.court(court_mat)
	if dressing == "cozida":
		ArenaDiorama.court(court_mat, ArenaTheme.id_for(map), theme)
	return court_mat

func build(new_map: Dictionary = {}) -> void:
	prepare_fx_pool()
	map = new_map if not new_map.is_empty() else Rules.default_map()
	Rules.apply_stretch(map)
	walls = Rules.map_outline(map)
	var higher: bool = PcLook.build() and not bake_export and not map.get("squad", false)
	stand = PcLook.STAND if higher else 0.0
	tall = PcLook.TALL if higher else 1.0
	ring_tall = PcLook.RING if higher else 1.0
	flight = PcLook.FLIGHT if higher else SHOT_HEIGHT
	theme = ArenaTheme.for_map(map)
	var environment = WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_CANVAS
	environment.environment.background_canvas_max_layer = -1
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("b0c6c5")
	presentation_environment = environment.environment
	air_node = environment
	ArenaFinish.environment(presentation_environment, quality_level)
	ArenaFinish.fog(presentation_environment, theme.get("fog", {}))
	world_ambient()
	add_child(environment)
	var background_layer = CanvasLayer.new()
	background_layer.layer = -1
	add_child(background_layer)
	var background = ColorRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_mat = ShaderMaterial.new()
	bg_mat.shader = preload("res://shaders/backdrop.gdshader")
	for key in ["sky_top", "sky_mid", "sky_low"]:
		bg_mat.set_shader_parameter(key, theme[key])
	bg_mat.set_shader_parameter("stars", theme.get("stars", 0.0))
	# A day sky gets its sun and high clouds; night, space and the sea keep their own.
	bg_mat.set_shader_parameter("daylight", 1.0 if ArtStyle.day_sky(theme) else 0.0)
	background.material = bg_mat
	backdrop_mat = bg_mat
	background_layer.add_child(background)
	backdrop_rect = background
	# Studio light: a large warm key from the upper left and a cool, gentle fill from behind
	# on the right. The grey dome of the environment does the rest.
	var light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-52, -35, 0)
	light.light_color = theme.get("key", theme.get("sun", Color("fff3e6")))
	light.light_energy = float(theme.get("key_energy", 1.1))
	light.shadow_enabled = false
	ArtStyle.key_light(light, quality_level)
	add_child(light)
	key_light = light
	secondary_light = DirectionalLight3D.new()
	secondary_light.rotation_degrees = Vector3(-30, 145, 0)
	secondary_light.light_color = theme.get("fill", Color("e4ecf6"))
	secondary_light.light_energy = float(theme.get("fill_energy", 0.35))
	PcLook.fill(secondary_light)
	add_child(secondary_light)
	ArtStyle.floodlights(self)
	capture_mood_base()
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = LANDSCAPE_SIZE
	camera.position = Vector3(0, 21.8, 18.3)
	add_child(camera)
	camera.look_at(Vector3(0, -0.15, 0))
	camera.current = true
	if theme.has("neon"):
		build_neon_rim()
	# Each world builds its own ground around the field (arena_theme.gd names it); a theme
	# without one falls back to the studio plinth and stands.
	# A bare map (the test arena) is just the floor: no plinth, no world around it.
	var dressing = "bare" if map.get("bare", false) else String(theme.get("dressing", ""))
	var outer: Array = []
	for p in walls:
		outer.append(p * Vector2(1.16, 1.07))
	# The plinth the arena floats on: a mid grey of the theme's frame, so the platform reads as
	# a soft studio object and not a dark hole around the field.
	if dressing == "":
		platform(outer, -0.28, 0.75, theme.frame.lerp(theme.stand, 0.55))
		var under: Array = []
		for p in outer:
			under.append(p * 0.97)
		platform(under, -0.98, 0.22, theme.frame.lerp(theme.stand, 0.3))
	# Floating plinth silhouette and a painted hexagon floor without coplanar seams.
	var court = platform(walls, 0.0, 0.28, Color.WHITE)
	# On the Galaxy A15 its paint comes ready in a picture (ArenaDiorama.field).
	court_material = ArenaDiorama.field(ArenaTheme.id_for(map), String(map.get("corrupted", ""))) if dressing == "cozida" and not PcLook.on() else null
	court_painted = court_material != null
	if not court_painted:
		court_material = court_paint(dressing)
	court.material_override = court_material
	# A world whose light was baked in Blender for this map (tools/export_world.gd, then
	# tools/blender/bake_scene.py) replaces the lit dressing; the pieces the dressing adds are
	# kept in `world_nodes` so they can be exported to be baked.
	var first_world_node = get_child_count()
	var baked_world = ArenaDiorama.baked_path(String(map.get("id", "")))
	if not dressing in ["", "diorama", "bare", "cozida"] and not bake_export and ResourceLoader.exists(baked_world):
		dressing = "baked"
	match dressing:
		"bare":
			build_wall_segments()
			if map.get("squad", false) and not bake_export:
				# The 3 v 3 arena plays in a stadium: stands all round, boards, screens, a crowd.
				ArenaStadium.build(self, quality_level)
		"baked":
			ArenaDiorama.build(self, theme, baked_world)
		"cozida":
			ArenaDiorama.stage(self, ArenaTheme.id_for(map), theme)
			if PcLook.on() and has_node("BakedWorld"):
				far_sky = PcLook.world_around(get_node("BakedWorld"), ArenaTheme.id_for(map), theme, key_light.basis.z)
				PcLook.raise_ring(get_node("BakedWorld"), walls, ring_tall)
		"sky":
			# The floating sky arena: deck, hull, armoured walls and deck furniture from the kit.
			ArenaSky.build(self, theme)
		"ground":
			ArenaGround.build(self, theme)
		"sea":
			ArenaSea.build(self, theme)
		"space":
			ArenaSpace.build(self, theme)
		"city":
			ArenaCity.build(self, theme)
		"diorama":
			# The baked island brings its own teal tiled floor; the neutral court is laid a hair
			# above it, so shots and powers read on grey here too.
			court.position.y = 0.014
			ArenaDiorama.build(self, theme)
		_:
			soft_disc(self, Vector3(0, -1.32, 0.3), Vector2(19, 23), Color(0.005, 0.015, 0.025, 0.7))
			ArenaDressing.perimeter(self, theme)
			ArenaDressing.stadium(self, theme, quality_level)
	# Life on top of the world: trees, flowers, mountains on the horizon, drifting clouds.
	if not bake_export and not map.get("squad", false) and dressing != "cozida":
		ArenaLife.build(self, theme, String(theme.get("dressing", "")))
	# Decorative curb and service markers stay outside the collision outline; all opaque
	# pieces are merged with the architecture below, with no physics or per-frame work.
	if not dressing in ["bare", "cozida"]:
		ArenaSky.finish_perimeter(self, theme)
	world_nodes = get_children().slice(first_world_node)
	world_label("C H A R G E", Vector3(0, 0.024, 1.34), theme.line, 30)
	for team in range(2):
		build_goal(team)
		units.append(build_player(CYAN if team == 0 else CORAL, team))
	if map.get("squad", false):
		# 3 contra 3: two wingmen a side, each on its flank rail, each a robot of its own.
		for index in range(2, 6):
			var wing = build_player(CYAN if index % 2 == 0 else CORAL, index % 2, SQUAD_SKINS[index - 2])
			var at: Vector2 = Rules.pilot_spot(map, index, 0.0)
			wing.position = Vector3(at.x, 0, at.y)
			lighten_wing(wing)
			units.append(wing)
		while stuns_before.size() < units.size():
			stuns_before.append(0.0)
			gait_phase.append(0.0)
			gait_speed.append(0.0)
			gait_side.append(0.0)
			shot_age.append(1.0)
	build_bricks()
	build_stands()
	build_boosters()
	build_obstacles()
	build_barriers()
	build_power_effects()
	# The short aim line and the dotted shot guide are one MultiMesh each: a draw apiece
	# instead of one per dot.
	aim_line = Node3D.new()
	add_child(aim_line)
	var line_dots = dot_batch(aim_line, 8, 0.031)
	for i in range(8):
		var width = 1.0 if i < 5 else 0.022 / 0.031
		line_dots.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3(width, 1, width)), Vector3(0, 0, -0.9 - i * 0.24)))
		line_dots.multimesh.set_instance_color(i, Color(CREAM, 0.55 - i * 0.045))
	aim_guide = Node3D.new()
	add_child(aim_guide)
	guide_dots = dot_batch(aim_guide, GUIDE_DOTS, 0.045)
	guide_dots.multimesh.visible_instance_count = 0
	guide_marker = torus(aim_guide, Vector3.ZERO, 0.42, 0.024, LIME)
	aim_guide.hide()
	fx = Fx.new()
	fx.name = "Fx"
	fx.quality = quality_level
	add_child(fx)
	lasers = LaserBolts.new()
	add_child(lasers)
	CombatFinish.prepare(self)
	batch_bricks()
	batch_static_geometry()
	# A rebuilt arena brings its floor words back facing the first player.
	orient_labels()

# How far from the centre things cast real shadows (the court, its walls and the robots).
const SHADOW_REACH = 18.0

func batch_static_geometry() -> void:
	# Merge opaque architecture by material, leaving animated models independent.
	var groups: Dictionary = {}
	collect_static(self, groups)
	for group in groups.values():
		var st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in group:
			st.append_from(part.mesh, 0, global_transform.affine_inverse() * part.global_transform)
			part.hide()
		var merged = MeshInstance3D.new()
		merged.mesh = st.commit()
		merged.material_override = group[0].material_override
		var near = Vector2(group[0].global_position.x, group[0].global_position.z).length() < SHADOW_REACH
		merged.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if ArtStyle.shadows() and near else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(merged)
		static_batch_count += 1

func collect_static(parent: Node, groups: Dictionary) -> void:
	for child in parent.get_children():
		if child in units or child in brick_nodes or child in obstacle_nodes or child in wall_segments or child in power_nodes or child == aim_line or child == aim_guide:
			continue
		var opaque = child is MeshInstance3D and child.material_override is StandardMaterial3D and child.material_override.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED
		# Robot-painted props (goal posts) merge too; their ink outlines stay separate so the
		# Leve profile can still hide them.
		var painted = child is MeshInstance3D and child.material_override is ShaderMaterial and child.material_override.get_meta("robot_paint", false)
		if opaque or painted:
			# Separate attribute layouts so SurfaceTool never mixes UV and non-UV formats.
			var arrays: Array = child.mesh.surface_get_arrays(0)
			var has_uv = arrays[Mesh.ARRAY_TEX_UV] != null and arrays[Mesh.ARRAY_TEX_UV].size() > 0
			# Only what stands by the court casts a shadow: the scenery round it would draw the
			# whole world a second time into the shadow map.
			var near = Vector2(child.global_position.x, child.global_position.z).length() < SHADOW_REACH
			var key = str(child.material_override.get_instance_id()) + str(has_uv) + ("near" if near else "")
			if not groups.has(key):
				groups[key] = []
			groups[key].append(child)
		collect_static(child, groups)

func batch_bricks() -> void:
	var groups: Dictionary = {}
	for brick in brick_nodes:
		var bindings: Array = []
		var parts: Array = brick.get_children()
		var frame: Node = brick.get_node_or_null("Plate")
		if frame != null and not frame is MeshInstance3D:
			parts.append_array(frame.get_children())      # new_plating: a node of several meshes
		for part in parts:
			if not part is MeshInstance3D:
				continue
			var key = str(part.mesh.get_instance_id()) + ":" + str(part.material_override.get_instance_id())
			if not groups.has(key):
				groups[key] = []
			var binding = {"part": part, "slot": groups[key].size()}
			groups[key].append(binding)
			bindings.append(binding)
			part.layers = 0
		brick_instances.append(bindings)
	for group in groups.values():
		var batch = MultiMeshInstance3D.new()
		batch.multimesh = MultiMesh.new()
		batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		batch.multimesh.mesh = group[0].part.mesh
		batch.multimesh.instance_count = group.size()
		batch.material_override = group[0].part.material_override
		# The walls keep their soft contact shade: hundreds of bricks in the shadow map cost
		# more than their shadows show.
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if PcLook.on() else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
		brick_batches.append(batch)
		if group[0].part.get_parent().name == "Plate":
			batch.visible = plated.has(true)
			plate_batches.append(batch)
		for binding in group:
			binding["batch"] = batch.multimesh
	for i in range(brick_nodes.size()):
		update_brick_batch(i)

func update_brick_batch(index: int) -> void:
	for binding in brick_instances[index]:
		var pose: Transform3D = global_transform.affine_inverse() * binding.part.global_transform
		if not binding.part.is_visible_in_tree():
			# Collapsed where it stands, not parked a hundred units under the floor: the
			# batch's bounding box is what the menu camera frames the stadium by, and a
			# single hidden piece down there shrank the whole preview to a stamp.
			pose = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 0.000001), pose.origin)
		binding.batch.set_instance_transform(binding.slot, pose)

func capture_motion(rules) -> void:
	previous_motion = {"phase": rules.phase, "players": rules.players.duplicate(true), "obstacles": rules.obstacles.duplicate(true), "balls": {}}
	for ball in rules.balls:
		previous_motion.balls[ball.id] = {"p": ball.p, "bounces": ball.bounces}

func arc_points(center: Vector2, radius: float, limit: float, team: int, height: float, samples: int = 64) -> Array:
	var result: Array = []
	for i in range(samples + 1):
		# The rail follows the same ellipse the rules walk the pilot along.
		var angle = lerpf(-limit, limit, float(i) / samples)
		var p = center + Vector2(sin(angle) * Rules.TRACK_WIDTH, -cos(angle) * radius * (1 if team == 0 else -1))
		result.append(Vector3(p.x, height, p.y))
	return result

func arc_ribbon(parent: Node3D, points: Array, width: float, height: float, color: Color, luminous: bool = true) -> void:
	# A continuous strip avoids the scalloped joins of dozens of small boxes.
	var sides: Array = []
	for i in range(points.size()):
		var tangent: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		sides.append(Vector3(-tangent.z, 0, tangent.x) * width * 0.5)
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(points.size() - 1):
		var a: Vector3 = points[i] + Vector3.UP * height * 0.5
		var b: Vector3 = points[i + 1] + Vector3.UP * height * 0.5
		var al: Vector3 = a + sides[i]
		var ar: Vector3 = a - sides[i]
		var bl: Vector3 = b + sides[i + 1]
		var br: Vector3 = b - sides[i + 1]
		triangle(st, al, br, bl)
		triangle(st, al, ar, br)
		var down = Vector3.DOWN * height
		triangle(st, al, bl, bl + down)
		triangle(st, al, bl + down, al + down)
		triangle(st, ar, br + down, br)
		triangle(st, ar, ar + down, br + down)
	mesh(parent, st.commit(), Vector3.ZERO, color, luminous)

const BEAM = preload("res://shaders/light_beam.gdshader")
# The light show over each goal: four searchlights that wake when its wall falls, sweep the sky
# while it stands open and go wild when a goal goes in. Unlit cards, added: no lamps.
var goal_shows: Array = []
var goal_open: Array = [false, false]
var goal_open_age: Array = [9.0, 9.0]
# A goal's fireworks: [seconds to wait, where, colour].
var fireworks: Array = []
var emote_phase = ""
var emote_age = 0.0

func build_goal_show(team: int, center: Vector2, color: Color) -> void:
	var rig = Node3D.new()
	add_child(rig)
	rig.position = Vector3(center.x, 0.15, center.y)
	var mat = ShaderMaterial.new()
	mat.shader = BEAM
	mat.set_shader_parameter("tint", color.lerp(GOLD, 0.6))
	var beams: Array = []
	for k in range(4):
		var beam = Node3D.new()
		rig.add_child(beam)
		beam.position = Vector3((k - 1.5) * 0.85, 0, 0)
		for turn in [0.0, PI * 0.5]:
			var card = MeshInstance3D.new()
			var quad = QuadMesh.new()
			quad.size = Vector2(0.7, 12.0)
			quad.center_offset = Vector3(0, 6.0, 0)
			card.mesh = quad
			card.material_override = mat
			card.rotation.y = turn
			card.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			beam.add_child(card)
		beams.append(beam)
	rig.visible = false
	goal_shows.append({"rig": rig, "beams": beams, "mat": mat, "out": signf(center.y)})

func emote(team: int, rules, body: Node3D, legs: Array, head: Node3D, arm: Node3D, gun: Node3D) -> void:
	# The robots react, on top of their stance: the scorer jumps with its gun up (and spins
	# and dances at the end of the match); the other hangs its head, shakes it, and at the end
	# drops to one knee. Before the whistle they warm up: a look round and a flex of the gun.
	var t: float = emote_age
	if rules.phase == "goal" or rules.phase == "finished":
		var final = rules.phase == "finished"
		if rules.winner == team:
			var hop = absf(sin(t * (6.5 if final else 7.5)))
			body.position.y += hop * (0.3 if final else 0.24)
			if final:
				body.rotation.y += t * 4.5
				body.rotation.z = sin(t * 6.0) * 0.12
			else:
				body.rotation.y += sin(t * 6.0) * 0.3
			# Gun up: the arms raise it (the barrel rides in the forearm) and it pumps.
			gun.set_meta("kick", absf(sin(t * 13.0)) * 0.06)
			if arm != null:
				arm.rotation.x = 1.25 + sin(t * 13.0 + 1.0) * 0.18
				arm.rotation.z = 0.2
			if head != null:
				head.rotation.x = -0.28
			for i in range(legs.size()):
				var knee: Node3D = legs[i].get_node_or_null("Knee")
				if knee != null:
					knee.rotation.x = -0.5 * (1.0 - hop)
			Robots.set_mood(body, 1)
		else:
			var sag = minf(t * 2.5, 1.0)
			body.rotation.x = 0.28 * sag
			body.position.y -= 0.06 * sag
			# The arms hang and the gun droops with them.
			if arm != null:
				arm.rotation.x = -0.5 * sag
			if head != null:
				head.rotation.x = 0.45 * sag
				head.rotation.y = sin(t * 3.0) * 0.28 * sag
			if final:
				# Down on one knee.
				var kneel = minf(t * 1.6, 1.0)
				body.position.y -= 0.22 * kneel
				for i in range(legs.size()):
					var leg: Node3D = legs[i]
					var knee: Node3D = leg.get_node_or_null("Knee")
					leg.rotation.x = (0.9 if i == 0 else -0.25) * kneel
					if knee != null:
						knee.rotation.x = (-1.3 if i == 0 else -1.6) * kneel
					Robots.level_foot(body, leg)
	elif rules.phase == "countdown":
		var warm = maxf(0.0, 1.0 - t / 3.0)
		if head != null:
			head.rotation.y += sin(t * 2.4 + team) * 0.5 * warm
		# A flex of the gun: the arms lift it and the barrel pumps.
		if arm != null:
			arm.rotation.x += maxf(0.0, sin(t * 3.2)) * 0.45 * warm
		gun.set_meta("kick", float(gun.get_meta("kick", 0.0)) + maxf(0.0, sin(t * 3.2)) * 0.05 * warm)
		body.position.y += absf(sin(t * 5.0)) * 0.05 * warm

func goal_opened(team: int) -> void:
	# The last brick of a wall is down: the gate flares, a ring runs across the floor, sparks
	# go up and the searchlights come on.
	goal_open_age[team] = 0.0
	var center = Rules.goal_center(team)
	var at = Vector3(center.x, 0.2, center.y)
	if fx != null:
		fx.ring(at, GOLD, 3.2, 0.7)
		fx.sparks(at + Vector3(0, 0.3, 0), GOLD.lightened(0.2), 34 if quality_level > 0 else 18, 7.0, 0.14, 0.9, Vector3.UP, 70.0)
		fx.glow(at + Vector3(0, 0.8, 0), Color(1, 0.92, 0.6), 2.4, 0.45)
	light_field(GOLD, 0.55, 0.7)
	shake(0.08)

func update_goal_shows(rules, dt: float) -> void:
	var celebrating = rules.phase == "goal" or rules.phase == "finished"
	for team in range(mini(2, goal_shows.size())):
		var open = rules.brick_count(team) == 0
		if open and not goal_open[team] and rules.phase == "play":
			goal_opened(team)
		goal_open[team] = open
		goal_open_age[team] += dt
		var show: Dictionary = goal_shows[team]
		# The goal that was just scored in is the one that celebrates.
		var scored = celebrating and rules.winner == 1 - team
		show.rig.visible = open or scored
		if not show.rig.visible:
			goals[team].material_override.set_shader_parameter("burst", 0.0)
			continue
		var age: float = goal_open_age[team]
		var wake = exp(-age * 2.2)
		var intensity = 1.0 if scored else 0.45 + 0.55 * wake
		var speed = 3.2 if scored else 0.9
		show.mat.set_shader_parameter("intensity", intensity * (0.85 + 0.15 * sin(clock * 9.0)) if scored else intensity)
		var beams: Array = show.beams
		for k in range(beams.size()):
			var beam: Node3D = beams[k]
			beam.rotation.x = float(show.out) * (0.28 + 0.14 * sin(clock * 0.7 + k))
			beam.rotation.z = sin(clock * speed + k * 1.4) * 0.5
		var flare = wake if not scored else 0.6 + 0.4 * sin(clock * 14.0)
		goals[team].material_override.set_shader_parameter("burst", flare)
	for i in range(fireworks.size() - 1, -1, -1):
		var shell: Array = fireworks[i]
		shell[0] -= dt
		if shell[0] > 0.0:
			continue
		fireworks.remove_at(i)
		if fx != null:
			fx.sparks(shell[1], shell[2], 60 if quality_level > 0 else 30, 8.0, 0.24, 1.3, Vector3.UP, 180.0, -2.5)
			fx.embers(shell[1], shell[2].lightened(0.3), 24 if quality_level > 0 else 12, 3.0, 0.26, 1.8, Vector3.UP, 180.0, -1.0)
			fx.glow(shell[1], shell[2].lightened(0.2), 3.4, 0.45)

func build_goal(team: int) -> void:
	var color = CYAN if team == 0 else CORAL
	var center = Rules.goal_center(team)
	var points = arc_points(center, Rules.GOAL_RADIUS, PI / 3, team, 0.04)
	var floor_st = SurfaceTool.new()
	floor_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(points.size() - 1):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		if team == 0:
			triangle(floor_st, Vector3(center.x, 0.04, center.y), b, a)
		else:
			triangle(floor_st, Vector3(center.x, 0.04, center.y), a, b)
	arc_ribbon(self, points, 0.09, 0.06, color)
	mesh(self, floor_st.commit(), Vector3.ZERO, color.darkened(0.6), true)
	var shield = SurfaceTool.new()
	shield.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(points.size() - 1):
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var verts = [a, b, b + Vector3.UP * 0.75, a, b + Vector3.UP * 0.75, a + Vector3.UP * 0.75]
		var divisions = float(points.size() - 1)
		var uv = [Vector2(i / divisions, 0), Vector2((i + 1) / divisions, 0), Vector2((i + 1) / divisions, 1), Vector2(i / divisions, 0), Vector2((i + 1) / divisions, 1), Vector2(i / divisions, 1)]
		for n in range(6):
			shield.set_uv(uv[n])
			shield.set_normal(Vector3.UP)
			shield.add_vertex(verts[n])
	var gate = mesh(self, shield.commit(), Vector3.ZERO, color, true)
	var shader = ShaderMaterial.new()
	shader.shader = preload("res://shaders/energy_gate.gdshader")
	shader.set_shader_parameter("tint", color)
	gate.material_override = shader
	gate.scale.y = ring_tall
	goals.append(gate)
	build_goal_show(team, center, color)
	for endpoint in [points.front(), points.back()]:
		var post = Node3D.new()
		add_child(post)
		post.position = endpoint
		post.scale.y = ring_tall
		Robots.prop(self, post, "goal_post", ["goal_post"], {"shell": theme.block_alt, "trim": theme.block, "dark": theme.frame, "metal": Color("9aa7b5"), "glow": color, "team": color})
	# (The arch over each goal is gone: seen from behind the pilot it filled the view.)
	world_label("01" if team == 0 else "02", Vector3(0, 0.05, center.y * 0.89), color, 49)
	var track = arc_points(center, Rules.TRACK_RADIUS, Rules.track_limit_for(map), team, 0.023)
	arc_ribbon(self, track, 0.045, 0.015, color.darkened(0.2))
	for p in [track.front(), track.back()]:
		cylinder(self, p, 0.1, 0.018, color, true, 16)
	if map.get("squad", false):
		# 3 contra 3: the wingmen's flank rails, drawn like the arc.
		for lane in range(map.get("lanes", []).size()):
			var rail: Array = []
			for step in range(33):
				var at: Vector2 = Rules.lane_point(map, team, lane, lerpf(-1.0, 1.0, step / 32.0))
				rail.append(Vector3(at.x, 0.023, at.y))
			arc_ribbon(self, rail, 0.045, 0.015, color.darkened(0.2))
			for p in [rail.front(), rail.back()]:
				cylinder(self, p, 0.1, 0.018, color, true, 16)

func build_bricks() -> void:
	for data in Rules.map_bricks(map):
		brick_nodes.append(make_brick(self, data, 0))

## The block under each brick, on a computer: one draw for all of them. A block goes down into the floor when its brick is gone, and
## comes back up with it.
var stands: MultiMesh
var stand_up: PackedFloat32Array = []

func build_stands() -> void:
	stands = null
	if stand <= 0.0:
		return
	var steel := ShaderMaterial.new()
	steel.shader = load("res://shaders/pc/bloco.gdshader")
	steel.set_shader_parameter("alto", stand)
	stands = MultiMesh.new()
	stands.transform_format = MultiMesh.TRANSFORM_3D
	stands.use_colors = true
	stands.mesh = beveled_shape(Vector3(Rules.BRICK_EXTENT.x * 2.0 + 0.05, stand, Rules.BRICK_EXTENT.y * 2.0 + 0.06), 0.03)
	stands.instance_count = brick_nodes.size()
	stand_up.resize(brick_nodes.size())
	var node := MultiMeshInstance3D.new()
	node.name = "Stands"
	node.multimesh = stands
	node.material_override = steel
	add_child(node)
	var layout: Array = Rules.map_bricks(map)
	for i in brick_nodes.size():
		stands.set_instance_color(i, CYAN if int(layout[i].team) == 0 else CORAL)
		stand_up[i] = 1.0
		place_stand(i)

func place_stand(index: int) -> void:
	var brick: Node3D = brick_nodes[index]
	var up: float = maxf(stand_up[index], 0.001)
	var turned := Basis(Vector3.UP, brick.rotation.y).scaled_local(Vector3(Rules.narrow_of(map), up, 1.0))
	stands.set_instance_transform(index, Transform3D(turned, Vector3(brick.position.x, stand * up * 0.5, brick.position.z)))

func move_stands(rules, dt: float) -> void:
	if stands == null:
		return
	var crossing: bool = rules.plunder_progress() > 0.0
	for i in mini(rules.bricks.size(), stand_up.size()):
		var goal: float = 1.0 if rules.bricks[i].alive and not crossing else 0.0
		if stand_up[i] != goal or crossing:
			stand_up[i] = move_toward(stand_up[i], goal, dt * (5.0 if goal > 0.0 else 7.0))
			place_stand(i)

func brick_skin(skin: int) -> int:
	# The 3 v 3 arena's six hundred bricks are always the light soft brick: the themed ones
	# carry up to two thousand triangles each.
	return -1 if map.get("squad", false) else skin

func make_brick(parent: Node3D, data: Dictionary, skin: int, tint: bool = false, style = null) -> Node3D:
	# Every theme keeps the same footprint, the soft shadow and a team-coloured light for each life.
	var team_color = CYAN if data.team == 0 else CORAL
	var brick = Node3D.new()
	parent.add_child(brick)
	brick.position = Vector3(data.p.x, stand if parent == self else 0.0, data.p.y)
	brick.rotation.y = -data.rotation
	# A tall map pulls its sides in and the bricks come in with it, exactly as the collision
	# box does. Left at full width a bank would read as one solid bar.
	brick.scale = Vector3(Rules.narrow_of(map), 1.0, 1.0)
	# A shell around the whole brick rather than a lid on top of it: at this camera angle a
	# flat plate all but disappears, and the brick has to look encased.
	# BIGORNA's plating: a hexagonal shell of yard steel with a hazard band round its top.
	if steel_plating():
		new_plating(brick, team_color)
	else:
		var plate = cylinder(brick, Vector3(0, 0.3, 0), 0.42, 0.7, Color(Rules.power_color("plating"), 0.3), true, 6)
		plate.scale = Vector3(1.0, 1.0, 0.62)
		plate.name = "Plate"
		var band = torus(plate, Vector3(0, 0.33, 0), 0.4, 0.014, Color("2b2f36", 0.45), true)
		band.scale = Vector3(1.05, 1.0, 1.05)
		plate.hide()
	brick.set_meta("hp", int(map.get("lives", Rules.BRICK_LIVES)))
	brick.set_meta("skin", skin)
	soft_disc(brick, Vector3(0.035, 0.018, 0.06), Vector2(0.92, 0.58), Color(0.006, 0.015, 0.022, 0.70))
	# Its side's OFICINA style unless the caller names one (the hangar previews them).
	var worn_style: String = String(style) if style != null else (String(unit_bricks[data.team]) if int(data.team) < unit_bricks.size() else "")
	if Robots.brick(self, brick, brick_skin(skin), team_color, tint, worn_style):
		# A themed brick is tall and busy on top: its life lights sit on the plinth, front and
		# back, where they are always in sight.
		for i in range(Rules.BRICK_LIVES):
			for face in [-1, 1]:
				# (On the Galaxy A15 plain: six hundred lights a side, two pixels each, with rounded edges.)
				var pip = box(brick, Vector3((i - (Rules.BRICK_LIVES - 1) * 0.5) * 0.066, 0.05, face * 0.151), Vector3(0.044, 0.035, 0.008), team_color.lightened(0.2), true, 0.0 if ArenaFinish.raw else 0.004)
				pip.name = "HP" + str(i) + ("b" if face > 0 else "")
	else:
		for i in range(Rules.BRICK_LIVES):
			var pip = box(brick, Vector3((i - (Rules.BRICK_LIVES - 1) * 0.5) * 0.084, 0.426, 0), Vector3(0.056, 0.012, 0.095), team_color.darkened(0.45), true, 0.006)
			pip.name = "HP" + str(i)
	return brick

## The new BIGORNA's plating (tools/blender/bigorna_novo.py, the kit's bigornan_plate): a frame of yard
## steel with hazard bands and panes of crystal, craned down over each brick on a cable.
const BIGORNA_SKIN := 4
const PLATE_TIME := 0.85        # the whole wall, from its middle out
const PLATE_DROP := 0.45        # each frame's share of it
const PLATE_HIGH := 2.6
const PLATE_SCALE := Vector3(0.68, 0.92, 0.66)      # to a brick's footprint: neighbours stay apart
var plate_tweens: Array = [null, null]
var plate_batches: Array = []       # their shared draws, only shown while a side wears them

## Not on the 3 v 3 arena, whose six hundred bricks keep the light shell.
func steel_plating() -> bool:
	return Robots.use_new("bigorna_novo") and brick_skin(BIGORNA_SKIN) == BIGORNA_SKIN

func new_plating(brick: Node3D, team_color: Color) -> void:
	var plate := Node3D.new()
	plate.name = "Plate"
	plate.scale = PLATE_SCALE
	brick.add_child(plate)
	Robots.prop(self, plate, "bigornan_plate", ["bigornan_plate"], Robots.colors(BIGORNA_SKIN, team_color))
	box(plate, Vector3(0, 0.3, 0), Vector3(0.78, 0.5, 0.44), Color(Rules.power_color("plating"), 0.26), true, 0.0)
	cylinder(plate, Vector3(0, 0.72 + PLATE_HIGH * 0.5, 0), 0.011, PLATE_HIGH, Color("22252b"), false, 5).name = "Cable"
	plate.hide()

## Lowers a side's plating, brick by brick from the middle of its wall, or hoists it off again.
func crane_plating(team: int, down: bool) -> void:
	var half: int = brick_nodes.size() / 2
	var first: int = 0 if team == 0 else half
	var reach := 0.01
	for i in range(first, first + half):
		reach = maxf(reach, absf(brick_nodes[i].position.x))
	if plate_tweens[team] != null:
		(plate_tweens[team] as Tween).kill()
	var landed: Dictionary = {}
	var pose := func(at: float) -> void:
		for i in range(first, mini(first + half, brick_nodes.size())):
			var plate: Node3D = brick_nodes[i].get_node_or_null("Plate")
			if plate == null:
				continue
			var k := clampf((at - (1.0 - PLATE_DROP) * absf(brick_nodes[i].position.x) / reach) / (PLATE_DROP - 0.01), 0.0, 1.0)
			if down:
				plate.visible = k > 0.0
				plate.position.y = PLATE_HIGH * pow(1.0 - k, 2.0) if k < 1.0 else 0.0
				plate.get_node("Cable").visible = k < 1.0
				if k >= 1.0 and not landed.has(i):
					landed[i] = true
					if brick_nodes[i].visible and landed.size() % 3 == 1:
						emitter(brick_nodes[i].position + Vector3(0, 0.12, 0), Color("ffc04a"), 9, 0.45, 2.6, 70.0, 0.1, -7.0)
			else:
				plate.visible = k < 1.0
				plate.position.y = PLATE_HIGH * k * k
				plate.get_node("Cable").visible = true
			update_brick_batch(i)
	for batch in plate_batches:
		batch.visible = true
	pose.call(0.0)
	var tween := create_tween()
	plate_tweens[team] = tween
	tween.tween_method(pose, 0.0, 1.0, PLATE_TIME)
	if not down:
		tween.tween_callback(func() -> void:
			for batch in plate_batches:
				batch.visible = plated.has(true))

func set_brick_theme(team: int, skin: int, tint: bool = false) -> void:
	# Rebuild that team's bricks, then regroup every brick part into shared draws.
	var layout = Rules.map_bricks(map)
	for i in range(layout.size()):
		if layout[i].team == team:
			brick_nodes[i].queue_free()
			brick_nodes[i] = make_brick(self, layout[i], skin, tint)
	for batch in brick_batches:
		batch.queue_free()
	brick_batches.clear()
	plate_batches.clear()
	brick_instances.clear()
	batch_bricks()

const BOOST_ARROWS = preload("res://shaders/acelerador.gdshader")
const BOOST_GOLD := Color("ffbe2e")
var boost_arrows: MultiMesh = null
var boost_glow := PackedFloat32Array()

func build_boosters() -> void:
	# The accelerators: a lit block set in the wall, and arrows running from it into the court.
	# The same gold in every arena, so they read as the thing to aim at. The arrows are one
	# draw for all of them, and the one a ball hits lights up (boost_hit).
	var pads: Array = Rules.booster_pads(map)
	boost_glow.resize(pads.size())
	boost_glow.fill(0.0)
	if pads.is_empty():
		return
	var plane := PlaneMesh.new()
	plane.size = Vector2(Rules.BOOST_HALF * 1.9, 1.7)
	boost_arrows = MultiMesh.new()
	boost_arrows.transform_format = MultiMesh.TRANSFORM_3D
	boost_arrows.use_custom_data = true
	boost_arrows.mesh = plane
	boost_arrows.instance_count = pads.size()
	var paint = {"shell": Color("cfd8e4"), "trim": BOOST_GOLD, "dark": Color("262b3a"), "metal": Color("8e9cb0"), "glow": BOOST_GOLD, "team": BOOST_GOLD, "wear": 0.2}
	for i in range(pads.size()):
		var pad: Dictionary = pads[i]
		# X runs along the wall and Z into the court.
		var turned := Basis(Vector3(pad.along.x, 0, pad.along.y), Vector3.UP, Vector3(pad.n.x, 0, pad.n.y))
		var root = Node3D.new()
		add_child(root)
		root.transform = Transform3D(turned.scaled_local(Vector3(1.0, ring_tall, 1.0)), Vector3(pad.p.x, 0, pad.p.y))
		Robots.prop(self, root, "tijolo_acelerador", ["tijolo_acelerador"], paint.duplicate())
		booster_nodes.append(root)
		boost_arrows.set_instance_transform(i, Transform3D(turned, Vector3(pad.p.x, 0.026, pad.p.y) + turned.z * (Rules.PERIMETER_RADIUS + 0.85)))
		boost_arrows.set_instance_custom_data(i, Color(0, 0, 0, 0))
	var arrows := MultiMeshInstance3D.new()
	arrows.name = "BoostArrows"
	arrows.multimesh = boost_arrows
	arrows.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := ShaderMaterial.new()
	light.shader = BOOST_ARROWS
	light.set_shader_parameter("cor", BOOST_GOLD)
	arrows.material_override = light
	add_child(arrows)

func boost_hit(at: Vector2) -> void:
	# The accelerator that took this ball flares.
	var nearest := -1
	var closest := 2.2
	for i in range(booster_nodes.size()):
		var gap: float = Vector2(booster_nodes[i].position.x, booster_nodes[i].position.z).distance_to(at)
		if gap < closest:
			closest = gap
			nearest = i
	if nearest >= 0:
		boost_glow[nearest] = 1.0

func fade_boosters(dt: float) -> void:
	for i in range(boost_glow.size()):
		if boost_glow[i] > 0.0:
			boost_glow[i] = maxf(0.0, boost_glow[i] - dt * 2.6)
			boost_arrows.set_instance_custom_data(i, Color(boost_glow[i], 0, 0, 0))

func build_neon_rim() -> void:
	# Season two: a neon tube round the court, on the floor at the foot of the walls, and a
	# second, in the other neon, a little outside it.
	for ring in [[1.0, theme.neon, 0.035], [1.06, theme.get("neon_alt", theme.neon), 0.025]]:
		var points: Array = walls
		for i in range(points.size()):
			var a: Vector2 = points[i] * float(ring[0])
			var b: Vector2 = points[(i + 1) % points.size()] * float(ring[0])
			var mid = (a + b) * 0.5
			var tube = box(self, Vector3(mid.x, 0.04, mid.y), Vector3(a.distance_to(b) + 0.05, 0.05, float(ring[2]) * 2.0), ring[1], true, 0.0)
			tube.rotation.y = -atan2(b.y - a.y, b.x - a.x)

# The walls of a bare map, one block per edge of the outline; on a map with serpent walls
# they follow the ripple every frame (Rules.snake_walls).
var wall_segments: Array = []

func build_wall_segments() -> void:
	for i in range(walls.size()):
		var segment = box(self, Vector3.ZERO, Vector3(1.0, 0.6, 0.3), theme.frame.lerp(Color.WHITE, 0.3), false, 0.03)
		box(segment, Vector3(0, 0.32, 0), Vector3(1.0, 0.06, 0.34), GOLD, true, 0.01)
		wall_segments.append(segment)
	place_wall_segments(walls)

func place_wall_segments(points: Array) -> void:
	for i in range(mini(points.size(), wall_segments.size())):
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % points.size()]
		var mid = (a + b) * 0.5
		var segment: MeshInstance3D = wall_segments[i]
		segment.position = Vector3(mid.x, 0.3, mid.y)
		segment.rotation.y = -atan2(b.y - a.y, b.x - a.x)
		segment.scale.x = a.distance_to(b) + 0.14

func build_obstacles() -> void:
	# Painted guides are opaque, pre-blended with the floor, so they merge with the static
	# geometry instead of costing a transparent draw each.
	var color = theme.line
	# The same specs the rules use: narrowed on a tall map, so the painted guides and the base
	# of a fixed pillar sit where the pillar really is.
	for spec in Rules.map_obstacles(map):
		var kind: String = spec.get("kind", "fixed")
		var radius: float = spec.get("radius", Rules.OBSTACLE_RADIUS)
		var center: Vector2 = spec.get("center", Vector2.ZERO)
		var travel: float = spec.get("travel", 0.0)
		# Painted guides show where a bumper will go; they have no collision.
		if kind == "slide":
			var axis: Vector2 = spec.get("axis", Vector2.RIGHT)
			for n in range(-10, 11):
				var at = center + axis * travel * n / 10.0
				var tick = box(self, Vector3(at.x, 0.017, at.y), Vector3(0.10, 0.012, 0.025), color.lerp(theme.floor, 0.7), true)
				tick.rotation.y = -axis.angle()
			for end in [-1, 1]:
				var cap = center + axis * travel * end
				cylinder(self, Vector3(cap.x, 0.021, cap.y), 0.085, 0.015, color.lerp(theme.floor, 0.5), true, 12)
		elif kind == "orbit":
			var dots = maxi(24, int(TAU * travel / 0.32))
			for n in range(dots):
				var angle = TAU * n / dots
				var at = center + Vector2(cos(angle), sin(angle)) * travel
				var tick = box(self, Vector3(at.x, 0.017, at.y), Vector3(0.10, 0.012, 0.025), color.lerp(theme.floor, 0.72), true)
				tick.rotation.y = -(angle + PI * 0.5)
		else:
			cylinder(self, Vector3(center.x, 0.02, center.y), radius + 0.14, 0.03, DARK, false, 32)
		var pos = Rules.spec_position(spec, 0)
		var node = Node3D.new()
		add_child(node)
		node.position = Vector3(pos.x, 0, pos.y)
		node.scale.y = tall
		var size = radius / Rules.OBSTACLE_RADIUS
		soft_disc(node, Vector3(0.06, 0.025, 0.09), Vector2(1.9, 1.6) * size, Color(0.005, 0.018, 0.024, 0.8))
		# An industrial hex pylon from the kit; fixed pillars wear the accent colour, moving
		# bumpers the theme's block colour. Its three-armed cap (Core) turns while it runs.
		var paint = {"shell": theme.block_alt, "trim": theme.accent if kind == "fixed" else theme.block, "dark": theme.frame, "metal": Color("9aa7b5"), "glow": theme.line, "team": theme.line}
		if spec.get("boost", false):
			# A boost bumper: gold and lit, with bright rings on the floor, so it reads as the
			# thing to aim at, not one more thing in the way.
			paint = {"shell": GOLD, "trim": Color("fff1a8"), "dark": theme.frame, "metal": Color("ffd23f"), "glow": Color("fff4c2"), "team": GOLD}
			torus(self, Vector3(center.x, 0.03, center.y), radius + 0.22, 0.035, Color("ffd23f"), true)
			torus(self, Vector3(center.x, 0.03, center.y), radius + 0.38, 0.02, Color("ffe98a"), true)
		var shell = Node3D.new()
		node.add_child(shell)
		shell.scale = Vector3(radius / 0.44, 1.0, radius / 0.44)
		Robots.prop(self, shell, "tijolo_pino", ["tijolo_pino"], paint)
		var core = Node3D.new()
		core.name = "Core"
		core.scale = shell.scale
		node.add_child(core)
		Robots.prop(self, core, "tijolo_pino_roda", ["tijolo_pino_roda"], paint.duplicate())
		# Stars for the shock pulse, hidden until the bumper seizes up.
		var dazed = Node3D.new()
		dazed.name = "Stun"
		node.add_child(dazed)
		torus(dazed, Vector3(0, 0.95, 0), radius * 0.72, 0.022, GOLD)
		for i in range(3):
			var angle = i * TAU / 3
			var star = box(dazed, Vector3(cos(angle) * radius * 0.7, 0.98, sin(angle) * radius * 0.7), Vector3(0.11, 0.11, 0.11), LIME, true)
			star.rotation_degrees.z = 45
		dazed.hide()
		obstacle_nodes.append(node)

func build_barriers() -> void:
	# Low ceramic walls with a gold rail; their rounded ends match the collision capsule.
	var thickness = Rules.BARRIER_RADIUS * 2
	for barrier in map.get("barriers", []):
		var a = Vector3(barrier.a.x, 0.0, barrier.a.y)
		var b = Vector3(barrier.b.x, 0.0, barrier.b.y)
		segment(self, a + Vector3.UP * 0.2, b + Vector3.UP * 0.2, thickness, 0.4, theme.block)
		segment(self, a + Vector3.UP * 0.42, b + Vector3.UP * 0.42, thickness * 0.6, 0.05, theme.frame)
		segment(self, a + Vector3.UP * 0.46, b + Vector3.UP * 0.46, 0.05, 0.02, theme.line, true)
		for end in [a, b]:
			cylinder(self, end + Vector3.UP * 0.2, Rules.BARRIER_RADIUS, 0.4, theme.block_alt, false, 16)
			cylinder(self, end + Vector3.UP * 0.43, Rules.BARRIER_RADIUS * 0.7, 0.06, theme.accent, false, 12)

func build_player(color: Color, team: int, skin: int = 0, parent: Node3D = null, tint: bool = false, paint: Dictionary = {}) -> Node3D:
	# `parent` lets the skins viewer build the same model inside its own 3D world.
	var root = Node3D.new()
	(parent if parent != null else self).add_child(root)
	root.position.z = Rules.track_position(team, 0).y
	# Soft contact shadow under the pilot, a little towards the back right, away from the key.
	soft_disc(root, Vector3(0.12, 0.024, 0.14), Vector2(1.8, 1.45), Color(0.07, 0.08, 0.1, 0.55))
	torus(root, Vector3(0, 0.043, 0), 0.53, 0.018, Color(color, 0.72)).name = "TeamRing"
	var body = Node3D.new()
	body.name = "Body"
	root.add_child(body)
	# Robots come from the Blender kit; each provides LegL, LegR, Gun and Gun/Flash for
	# the shared animation code.
	Robots.build(self, body, skin, color, tint, paint)
	if parent == null and body.has_meta("rig_sheath"):
		body.set_meta("deploy", 0.0)      # começa de catana embainhada: puxa-a das costas quando a partida abre
	# Frost: a block of ice around the pilot with crystals standing off it, and a ring of
	# spikes grown out of the floor. It is the heaviest of the worn effects on purpose -
	# being frozen is the worst thing that happens to you in a match.
	var frost = Node3D.new()
	frost.name = "Frost"
	root.add_child(frost)
	var ice = Rules.power_color("freeze")
	box(frost, Vector3(0, 0.62, 0), Vector3(1.08, 1.44, 0.98), Color(ice, 0.5), true, 0.16)
	box(frost, Vector3(0, 0.62, 0), Vector3(0.92, 1.58, 0.84), Color("dff4ff", 0.34), true, 0.22)
	# A bright edge around the middle of the block, so it reads as ice and not as haze.
	for band in [0.26, 0.62, 0.98]:
		torus(frost, Vector3(0, band, 0), 0.6, 0.038, Color("f2fdff", 0.95))
	for i in range(7):
		var shard_angle = i * TAU / 7.0
		var shard = cone(frost, Vector3(cos(shard_angle) * 0.6, 0.3 + (i % 3) * 0.26, sin(shard_angle) * 0.6), 0.14, 0.62 + (i % 3) * 0.2, Color("f2fdff", 0.95), true, 6)
		shard.rotation_degrees = Vector3(cos(shard_angle) * 32, 0, -sin(shard_angle) * 32)
	for i in range(9):
		var spike_angle = i * TAU / 9.0 + 0.3
		cone(frost, Vector3(cos(spike_angle) * 0.96, 0.12, sin(spike_angle) * 0.96), 0.1, 0.46, Color("dff4ff", 0.95), true, 6)
	torus(frost, Vector3(0, 0.03, 0), 1.02, 0.05, Color("f2fdff", 0.95))
	frost.hide()
	# The magnet: a field ring turning on its side around the pilot, with two poles.
	var pull = Node3D.new()
	pull.name = "Magnet"
	root.add_child(pull)
	var lode = Rules.power_color("magnet")
	for lift in [0.35, 0.75, 1.15]:
		torus(pull, Vector3(0, lift, 0), 0.82 - absf(lift - 0.75) * 0.5, 0.028, Color(lode, 0.8))
	for side in [-1, 1]:
		box(pull, Vector3(side * 0.82, 0.75, 0), Vector3(0.16, 0.3, 0.16), Color(lode, 0.95), true, 0.03)
	pull.hide()
	# Armour piercing: a drill bit of light riding over the gun.
	var drill = Node3D.new()
	drill.name = "Pierce"
	root.add_child(drill)
	var bite = Rules.power_color("pierce")
	cone(drill, Vector3(0, 0.95, -0.95), 0.13, 0.46, Color(bite, 0.9), true, 8).rotation_degrees.x = -90
	for i in range(3):
		torus(drill, Vector3(0, 0.95, -0.6 + i * 0.22), 0.16, 0.022, Color(bite, 0.75))
	drill.hide()
	var surge = Node3D.new()
	surge.name = "Surge"
	root.add_child(surge)
	if Robots.use_new("batida_novo"):
		heart_aura(surge)
	else:
		torus(surge, Vector3(0, 0.06, 0), 0.72, 0.03, Color(GOLD, 0.9))
		torus(surge, Vector3(0, 0.5, 0), 0.46, 0.022, Color(GOLD, 0.6))
		for i in range(6):
			var spark_angle = i * TAU / 6.0
			sphere(surge, Vector3(cos(spark_angle) * 0.66, 0.2 + 0.08 * (i % 3), sin(spark_angle) * 0.66), Vector3.ONE * (0.1 + 0.04 * (i % 2)), GOLD, true)
	surge.hide()
	var stun = Node3D.new()
	stun.name = "Stun"
	root.add_child(stun)
	torus(stun, Vector3(0, 1.95, 0), 0.54, 0.025, GOLD)
	for i in range(3):
		var angle = i * TAU / 3
		var star = box(stun, Vector3(cos(angle) * 0.53, 1.98, sin(angle) * 0.53), Vector3(0.13, 0.13, 0.13), LIME, true)
		star.rotation_degrees.z = 45
	stun.hide()
	root.set_meta("last_cooldown", 0.0)
	return root

func refresh_ultimate_colors() -> void:
	# The ultimates of the skins in the match take their skin's ultimate colour, if it has one.
	Rules.color_overrides.clear()
	for team in range(unit_skins.size()):
		var skin = int(unit_skins[team])
		var paint = Skins.ultimate_color(skin)
		if paint != "" and not bool(unit_tints[team]):
			Rules.color_overrides[String(Skins.CATALOG[skin].ultimate)] = Color(paint)
		if skin == Robots.ECLIPSE and Robots.use_new("eclipse_novo"):
			Rules.color_overrides["singularity"] = Color(Shards.VOID)

func lighten_wing(root: Node) -> void:
	# The 3 v 3 wingmen, four more robots on a phone: no ink outline (a second copy of every
	# mesh) and no cast shadow. The two leaders keep both.
	for child in root.get_children():
		if child is GeometryInstance3D:
			child.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if child.is_in_group(Robots.OUTLINE_GROUP):
				child.remove_from_group(Robots.OUTLINE_GROUP)
				child.visible = false
		lighten_wing(child)

func set_skin(team: int, skin: int, tint: bool = false, hue: String = "") -> void:
	# `tint`: dress the skin in a single colour instead of its own palette. `hue`: which
	# colour, when it is not the team's - that is how the station pilots each get a look of
	# their own out of hulls that already exist.
	var look = str(unit_paints[team]) + String(unit_shots[team]) + String(unit_bricks[team])
	if unit_skins[team] == skin and unit_tints[team] == tint and unit_hues[team] == hue and unit_looks[team] == look:
		return
	unit_looks[team] = look
	var old: Node3D = units[team]
	var team_color: Color = Color(hue) if hue != "" else (CYAN if team == 0 else CORAL)
	unit_hues[team] = hue
	var fresh = build_player(team_color, team, skin, null, tint, {} if tint else unit_paints[team])
	fresh.transform = old.transform
	fresh.set_meta("last_cooldown", old.get_meta("last_cooldown"))
	units[team] = fresh
	if team >= 2:
		lighten_wing(fresh)
	unit_skins[team] = skin
	unit_tints[team] = tint
	shot_colors[team] = Skins.colors(skin, team_color, tint).shot
	var own_shot = String(unit_shots[team])
	if own_shot != "" and own_shot != "rainbow" and not tint:
		shot_colors[team] = Color(own_shot)
	# The wall keeps the team colour whatever the pilot is wearing: whose bricks are whose
	# has to stay unmistakable, and make_brick works that out for itself.
	set_brick_theme(team, skin, tint)
	old.queue_free()
	refresh_ultimate_colors()

# Dress side `team` in OFICINA looks. Rebuilds the pilot only when something changed.
func set_look(team: int, paint: Dictionary, shot: String) -> void:
	if team > 1:
		return
	unit_paints[team] = paint
	unit_shots[team] = shot
	set_skin(team, unit_skins[team], unit_tints[team], unit_hues[team])

func set_pilot_skin(index: int, skin: int) -> void:
	# Dress pilot `index` in another robot: a leader like set_skin, a 3 v 3 wingman here.
	if index < 2:
		set_skin(index, skin)
		return
	if index >= units.size():
		return
	var old: Node3D = units[index]
	var fresh = build_player(CYAN if index % 2 == 0 else CORAL, index % 2, skin)
	fresh.transform = old.transform
	units[index] = fresh
	old.queue_free()

# Station pilots are addressed from here up, well clear of the eleven skins in the shop.
const STATION_SKIN = 100
# The wingmen of the 3 v 3 arena (pilots 2..5): two robots a side besides the leaders.
const SQUAD_SKINS = [2, 3, 4, 5]


func spin_parts(body: Node3D, time: float) -> void:
	# Crests on the robots (a crown, a halo, an orbit) turn slowly.
	var spin: Node3D = body.get_node_or_null("Head/CrestMount/Spin")
	if spin == null:
		spin = body.get_node_or_null("Head/CrestMount/KeyMount/Spin")
	if spin != null:
		spin.rotation.y = time * 1.6

func glass_material() -> ShaderMaterial:
	if not materials.has("glass"):
		var glass = ShaderMaterial.new()
		glass.shader = GLASS
		materials["glass"] = glass
	return materials["glass"]

func stadium_marks(wall: float = -1.0) -> Array:
	# Everything the camera has to keep on screen: the boundary, the rails the pilots walk
	# — which reach outside the wall line at the goal ends on some outlines — and the top of
	# the walls, each with a hair of margin around it.
	var spots: Array = Rules.map_outline(map).duplicate()
	var limit: float = Rules.track_limit_for(map)
	for team in range(2):
		for step in range(9):
			spots.append(Rules.track_position(team, lerpf(-limit, limit, step / 8.0)))
	# The leaning view needs less room around the boundary: the rails are already among the
	# marks, and out there a wide margin is a lot of screen.
	var margin: float = wall if wall >= 0.0 else (0.3 if leaning() else 0.72)
	var marks: Array = []
	for spot in spots:
		for corner in [Vector2(-margin, -margin), Vector2(margin, -margin), Vector2(-margin, margin), Vector2(margin, margin)]:
			for height in [0.0, 1.35]:
				marks.append(Vector3(spot.x + corner.x, height, spot.y + corner.y))
	return marks

func projected_bounds(screen: Vector2) -> Rect2:
	# Where the stadium lands on screen, in HUD units, with the lean's perspective taken
	# into account: the far end really is smaller, so a flat projection would lie about it.
	var basis = camera.global_transform.basis
	var half: float = screen.y * 0.5
	var tan_half: float = tan(deg_to_rad(camera.fov) * 0.5)
	var bounds = Rect2()
	var first = true
	for mark in stadium_marks():
		var offset: Vector3 = mark - camera.global_position
		var depth: float = maxf(-offset.dot(basis.z), 0.05)
		var point = Vector2(offset.dot(basis.x), -offset.dot(basis.y)) * half / (depth * tan_half) + screen * 0.5
		bounds = Rect2(point, Vector2.ZERO) if first else bounds.expand(point)
		first = false
	return bounds

func measure_view_bounds() -> Rect2:
	# What the camera has to show, on the camera plane, for the orthographic seats.
	var basis = camera.global_transform.basis
	var bounds = Rect2()
	var first = true
	# The menu seat measures the field and its wall with a wider margin, never the stands and
	# towers around it: measuring every mesh let the floodlights and skyline decide the zoom
	# and shrank the previewed level to a stamp.
	for mark in stadium_marks(1.1 if camera_home == LANDSCAPE_EYE else -1.0):
		var offset: Vector3 = mark - camera.global_position
		var point = Vector2(offset.dot(basis.x), offset.dot(basis.y))
		bounds = Rect2(point, Vector2.ZERO) if first else bounds.expand(point)
		first = false
	return bounds
	# Menu seat: the field and its wall, not the stands and towers around it. Measuring every
	# mesh let the floodlights and skyline decide the zoom and shrank the level to a stamp.
	for mark in stadium_marks(1.1):
		var offset: Vector3 = mark - camera.global_position
		var point = Vector2(offset.dot(basis.x), offset.dot(basis.y))
		bounds = Rect2(point, Vector2.ZERO) if first else bounds.expand(point)
		first = false
	return bounds

func view_aspect() -> float:
	if view_bounds.size == Vector2.ZERO:
		view_bounds = measure_view_bounds()
	return view_bounds.size.x / view_bounds.size.y

# 50 degrees down: low enough that the walls, the robots and the deck around the field show
# their volume, high enough that the far end of the field still reads clearly.
const LANDSCAPE_EYE = Vector3(0, 21.8, 18.3)

# Whose side of the arena the camera sits on. Each player sees their own goal at the bottom:
# in PvP the second pilot's camera is turned half round, and their stick with it.
var view_team = 0

func turned(point: Vector3) -> Vector3:
	return Basis(Vector3.UP, PI) * point if view_team == 1 else point

func set_view_team(team: int) -> void:
	if view_team == team:
		return
	view_team = team
	# Force every framing to take its seat again from the new side.
	camera_home = Vector3.ZERO
	view_bounds = Rect2()
	turn_world()
	orient_labels()

## The world round the ring turns with whoever is looking: the guest of a duel sees the same lighthouse at the far end as the
## host, and not its back over the keys. Both halves of a ring are alike, so only the team lights on its border have to
## change colour (cenario.gdshader).
func turn_world() -> void:
	var baked: Node3D = get_node_or_null("BakedWorld")
	if baked == null or String(theme.get("dressing", "")) != "cozida":
		return
	var turned: bool = view_team == 1
	baked.rotation.y = PI if turned else 0.0
	for piece in baked.find_children("*", "MeshInstance3D", true, false):
		if piece.material_override is ShaderMaterial:
			piece.material_override.set_shader_parameter("vira", 1.0 if turned else 0.0)
	# And the light painted on its floor.
	var box: Vector4 = ArenaDiorama.COURT_BOX
	court_material.set_shader_parameter("shade_box", Vector4(-box.x, -box.y, -box.z, -box.w) if turned else box)

func orient_labels() -> void:
	# The words painted on the floor turn to face whoever is looking.
	for label in find_children("*", "Label3D", true, false):
		var facing = (PI if view_team == 1 else 0.0) + (PI * 0.5 if sideways else 0.0)
		if not label.has_meta("base_yaw"):
			label.set_meta("base_yaw", label.rotation.y)
			label.set_meta("base_spot", label.position)
		label.rotation.y = float(label.get_meta("base_yaw")) + facing
		# The word under the crest stays under it, whichever side it is read from.
		var spot: Vector3 = label.get_meta("base_spot")
		if absf(spot.z) < 3.0 and absf(spot.x) < 0.01:
			label.position = spot.rotated(Vector3.UP, facing) if sideways else spot

# The camera stick (like a MOBA camera): the player turns the match camera up to 61 degrees
# either way round the arena - enough to look along either side, never enough to sit on the
# rival's end - and pulls it in or out. Closing in slides the view towards their own pilot.
const VIEW_YAW_MAX = 1.065
const VIEW_ZOOM_MIN = 0.8
const VIEW_ZOOM_MAX = 2.4
const VIEW_PIVOT = Vector3(0, -0.15, 0)
var view_yaw = 0.0
var view_zoom = 1.0
# Set while a match is framed; the menu, lobby and tour place the camera themselves.
var match_seat = false
# The framed seat, before the player's turn and zoom.
var seat_size = 0.0
var seat_offset = Vector2.ZERO

func remember_seat() -> void:
	seat_size = camera.size
	seat_offset = Vector2(camera.h_offset, camera.v_offset)

func unsteer() -> void:
	# Back on the framed seat before the framing measures the arena through the camera.
	if match_seat and camera_home != Vector3.ZERO:
		camera.position = camera_home
		camera.look_at(seat_pivot)

# Third person: the camera behind the player's own pilot, following it and looking the way
# it aims. Entered by pulling the zoom in past its closest; the framed seat returns on exit.
var chase = false
# Looking round in third person: the same drag that turns the map turns the view about the
# pilot; let go and it swings back to where the pilot aims.
var chase_look = 0.0
var chase_held = false
const CHASE_LOOK_MAX = 1.9

func set_chase(on: bool) -> void:
	chase = on
	if not on:
		camera_home = Vector3.ZERO
		view_bounds = Rect2()
		lasers.bulk = 1.0
		thin_shields(false)
		chase_seat = Seat.BEHIND
		show_own_head()

# The build for computers sits closer (main.gd, seat_pilot): over the pilot's shoulder, or behind its eyes.
enum Seat {BEHIND, SHOULDER, EYES}
var chase_seat := Seat.BEHIND
# The mouse is already this far along the arc, ahead of the pilot that runs after it; and how near the wheel brought the camera.
var chase_lead := 0.0
var chase_reach := 1.0
# How steeply it looks down (radians), over the shoulder and through the eyes: the mouse, up and down.
const TILT := 0.66
const TILT_RANGE := Vector2(0.24, 1.08)
var chase_tilt := TILT
const EYES_TILT_RANGE := Vector2(-0.30, 0.55)
var eyes_tilt := 0.13
# 0 when the camera has just been called, 1 when it is in its place: from then on it holds on tight.
var chase_settled := 0.0
# What was hidden of the pilot to look through its eyes: its shadow stays.
var unseen: Array = []

## Takes a seat on the pilot, or gives the field back (Seat.BEHIND). frame_desk() lays the field along the screen: from behind the
## pilot it stands.
func sit(seat: int) -> void:
	if seat == Seat.BEHIND:
		if chase:
			set_chase(false)
		return
	lie_down(false)
	if chase and chase_seat == seat:
		return
	chase = true
	chase_seat = seat
	lasers.bulk = 1.12
	thin_shields(true)
	chase_settled = 0.0
	show_own_head()

## Through its eyes the pilot's own head would be in the way.
func thin_shields(on: bool) -> void:
	lasers.material_override.set_shader_parameter("fina", 1.0 if on else 0.0)
	lasers.material_override.set_shader_parameter("tomba", 0.42 if on else 0.24)
	for shell in find_children("Shell", "MeshInstance3D", true, false):
		if shell.material_override is ShaderMaterial and shell.material_override.shader == SHIELD:
			shell.material_override.set_shader_parameter("thin", 1.0 if on else 0.0)

func show_own_head() -> void:
	for piece in unseen:
		if is_instance_valid(piece):
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	unseen.clear()

func hide_own_head(unit: Node3D) -> void:
	var body: Node3D = unit.get_node_or_null("Body")
	if body == null:
		return
	for piece in body.find_children("*", "GeometryInstance3D", true, false):
		var part: Node = piece
		var in_hand := false
		while part != body and not in_hand:
			in_hand = String(part.name) in ["UpperR", "RForearm", "Gun"]
			part = part.get_parent()
		if not in_hand and piece.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			unseen.append(piece)
	# All the eyes are at the same height, over the bricks: the arm of a short robot comes up to where they see it.
	arm_lift = 0.0
	if body.has_meta("limbs"):
		arm_lift = clampf(EYE_HEIGHT - 0.34 - float(body.get_meta("limbs").shoulder_r[1]) * body.scale.y, -0.4, 0.9)

var arm_lift := 0.0

func place_seat(rules, team: int, forward: Vector3, dt: float) -> void:
	var pilot: Vector3 = units[team].global_position
	# The view turns with the mouse at once; the pilot is on its way.
	var now := Rules.forward_direction(team, rules.players[team].angle)
	var soon := Rules.forward_direction(team, clampf(rules.players[team].angle + chase_lead * 0.75, -Rules.TRACK_LIMIT, Rules.TRACK_LIMIT))
	forward = forward.rotated(Vector3.UP, now.angle_to(soon) * -1.0)
	# But only part of the way: at the ends of the arc the gun points at the wall beside it, and the rival's half has to stay in
	# sight. The sight says where the fire goes.
	var ahead := Vector3(0, 0, 1.0 if team == 1 else -1.0)
	forward = ahead.rotated(Vector3.UP, ahead.signed_angle_to(forward, Vector3.UP) * (0.62 if chase_seat == Seat.EYES else 0.34))
	sight_age -= dt
	if sight_age <= 0.0:
		sight_age = 0.05
		var path: PackedVector2Array = rules.predict_path(team, rules.players[team].angle).points
		# The path comes as a row of points: its first bend is the first wall, its end what it breaks.
		var bend := path.size() - 1
		for k in range(1, path.size() - 1):
			if (path[k] - path[0]).normalized().dot((path[k + 1] - path[k]).normalized()) < 0.999:
				bend = k
				break
		sight_reach = clampf(path[0].distance_to(path[bend]) + 0.6, 1.5, 24.0)
	var right := forward.cross(Vector3.UP)
	var eye: Vector3
	var look: Vector3
	if chase_seat == Seat.EYES:
		if unseen.is_empty():
			hide_own_head(units[team])
		eye = pilot + Vector3.UP * EYE_HEIGHT + forward * 0.30
		look = eye + forward * cos(eyes_tilt) - Vector3.UP * sin(eyes_tilt)
		camera.fov = 70.0
	else:
		# Behind and above, turned a little less steeply than that: the pilot stands low in the picture and the field fills it.
		var down := chase_tilt * 0.66
		eye = pilot + Vector3.UP * 1.1 + right * 0.75 - (forward * cos(chase_tilt) - Vector3.UP * sin(chase_tilt)) * 7.0 * chase_reach
		look = eye + forward * cos(down) - Vector3.UP * sin(down)
		camera.fov = 56.0
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	# Each shot knocks the camera back a hair and lifts it.
	var knock := maxf(recoil_curve(shot_age[team]), 0.0)
	eye -= forward * 0.06 * knock
	look += Vector3.UP * 0.006 * knock * (look - eye).length()
	camera.fov += 0.7 * knock
	chase_settled = minf(chase_settled + dt * 1.3, 1.0)
	var hold := lerpf(5.0, 40.0 if chase_seat == Seat.EYES else 17.0, chase_settled * chase_settled)
	camera.global_transform = camera.global_transform.interpolate_with(Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye), 1.0 - exp(-dt * hold))

const EYE_HEIGHT := 1.72

# How far off is the first thing its fire meets.
var sight_reach := 15.0
var sight_age := 0.0

## Where the pilot's fire goes, on the screen: the sight of the seats on the pilot.
func sight(rules, team: int) -> Vector2:
	var aim: Vector2 = rules.players[team].aim
	var at: Vector3 = units[team].global_position + Vector3(aim.x, 0.0, aim.y).normalized() * sight_reach
	return camera.unproject_position(Vector3(at.x, flight, at.z))

func place_chase_camera(rules, team: int, dt: float) -> void:
	if team >= units.size() or not is_instance_valid(units[team]):
		return
	var aim: Vector2 = rules.players[team].aim
	var forward = Vector3(aim.x, 0.0, aim.y)
	forward = forward.normalized() if forward.length() > 0.01 else Vector3.FORWARD
	if chase_seat != Seat.BEHIND:
		place_seat(rules, team, forward, dt)
		return
	if not chase_held:
		chase_look = lerpf(chase_look, 0.0, 1.0 - exp(-dt * 5.0))
	forward = forward.rotated(Vector3.UP, chase_look)
	var pilot: Vector3 = units[team].global_position
	var eye = pilot - forward * 4.4 + Vector3.UP * 3.2
	var look = pilot + forward * 6.0 + Vector3.UP * 0.5
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 62.0
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	var target = Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye)
	camera.global_transform = camera.global_transform.interpolate_with(target, 1.0 - exp(-dt * 8.0))

func steer_view(yaw: float, zoom: float) -> void:
	view_yaw = clampf(yaw, -VIEW_YAW_MAX, VIEW_YAW_MAX)
	view_zoom = clampf(zoom, VIEW_ZOOM_MIN, VIEW_ZOOM_MAX)

func place_match_seat(shake: Vector3) -> void:
	var rel: Vector3 = Basis(Vector3.UP, view_yaw) * (camera_home - seat_pivot)
	var focus = Vector3.ZERO
	var closer = clampf((view_zoom - 1.0) / (VIEW_ZOOM_MAX - 1.0), 0.0, 1.0)
	if closer > 0.0 and is_instance_valid(units[view_team]):
		var pilot: Vector3 = units[view_team].position
		focus = Vector3(pilot.x, 0.0, pilot.z) * closer * 0.7
	# Turned, the long field lies across a tall screen: the camera eases back as it turns so
	# both ends stay in the picture.
	var reach = view_zoom / (1.0 + 0.55 * absf(sin(view_yaw)))
	if camera.projection == Camera3D.PROJECTION_PERSPECTIVE:
		rel /= reach
	else:
		camera.size = seat_size / reach
		camera.h_offset = seat_offset.x / reach
		camera.v_offset = seat_offset.y / reach
	camera.global_transform = Transform3D(Basis.looking_at(-rel, Vector3.UP), seat_pivot + focus + rel + shake)

func frame_landscape(h_offset: float) -> void:
	lobby_view = false
	show_home(false)
	if sideways:
		lie_down(false)
	# Wide screens keep the original lean, which reads more like a stadium seen from a seat.
	if camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera_home = Vector3.ZERO
		view_bounds = Rect2()
	if camera_home != turned(LANDSCAPE_EYE):
		camera_home = turned(LANDSCAPE_EYE)
		camera.position = camera_home
		camera.look_at(Vector3(0, -0.15, 0))
		view_bounds = Rect2()
	camera.size = LANDSCAPE_SIZE
	camera.h_offset = h_offset
	# Keep the enlarged upper wall clear of the scoreboard.
	camera.v_offset = 0.52

# A hair more lean than the landscape seat, no more: at 72 degrees the arena flattened
# into something that read as 2D, and the depth is what gives this game its look.
const PORTRAIT_EYE = Vector3(0, 22.2, 18.6)
# A map that asks to lean is shown through a real perspective instead: the board tips
# towards the player, the near goal comes at you and the far one falls away. The arena has
# to be narrow for this, which is why only the tall one asks for it.
const LEAN_DIR = Vector3(0, 0.64, 0.77)
const LEAN_FOV = 40.0
const LEAN_MARGIN = 1.05

func leaning() -> bool:
	return map.get("lean", false)

## The PC build on a wide screen: the field lies down along it, you on the left and the rival on the right, seen from its long side
## in a real perspective. The worlds were made for tall phones, much longer than wide: like this they fill the picture.
const DESK_DIR = Vector3(0.66, 0.75, 0)
const DESK_FOV = 30.0
var sideways := false
# What the framed seat looks at.
var seat_pivot := VIEW_PIVOT

func frame_desk(rect: Rect2, screen: Vector2) -> void:
	lobby_view = false
	show_home(false)
	PcLook.no_lens(camera)
	frame_leaning(rect, screen, DESK_DIR, DESK_FOV, 0.97)
	seat_pivot = camera.position - camera.global_transform.basis.z * camera.position.y / maxf(camera.global_transform.basis.z.y, 0.1)
	view_bounds = Rect2()
	lie_down(true)

## The words and the crest painted on the floor read from whichever side the camera is on, and what stands between it and the
## field opens up.
func lie_down(on: bool) -> void:
	sideways = on
	if not on:
		seat_pivot = VIEW_PIVOT
	orient_labels()
	var side := (-1.0 if view_team == 1 else 1.0) if on else 0.0
	if court_material != null:
		court_material.set_shader_parameter("deitado", side)
		court_material.set_shader_parameter("encerado", 1.0 if PcLook.on() else 0.0)
	var baked: Node3D = get_node_or_null("BakedWorld")
	if baked != null and PcLook.on():
		for piece in baked.find_children("*", "MeshInstance3D", true, false):
			if piece.material_override is ShaderMaterial:
				piece.material_override.set_shader_parameter("corte", absf(side))

func frame_leaning(rect: Rect2, screen: Vector2, lean_dir := LEAN_DIR, lean_fov := LEAN_FOV, margin := LEAN_MARGIN) -> void:
	# There is no closed form for fitting a perspective view to a rectangle — how big the
	# stadium comes out depends on how far each corner is — so the seat is found by
	# repeatedly projecting it, pulling back to fit and sliding sideways to centre.
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = lean_fov
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	var direction: Vector3 = turned(lean_dir).normalized()
	var pivot := Vector3(0, 0.3, 0)
	var distance := 34.0
	for step in range(6):
		camera.position = pivot + direction * distance
		camera.look_at(pivot)
		var shot: Rect2 = projected_bounds(screen)
		distance *= maxf(shot.size.x / rect.size.x, shot.size.y / rect.size.y) * margin
		camera.position = pivot + direction * distance
		camera.look_at(pivot)
		shot = projected_bounds(screen)
		var delta: Vector2 = rect.get_center() - shot.get_center()
		var basis = camera.global_transform.basis
		var per_unit: float = 2.0 * distance * tan(deg_to_rad(lean_fov) * 0.5) / screen.y
		pivot += (basis.y * delta.y - basis.x * delta.x) * per_unit
	camera.position = pivot + direction * distance
	camera.look_at(pivot)
	camera_home = camera.position

# The lobby: your pilot alone on a pedestal, far below the arena under the same sky, turning
# slowly while the camera sways; the boss of the chosen level waits on a smaller plinth
# behind, in its fighting colours until it has been beaten.
const LOBBY_FOV = 30.0
const LOBBY_PILOT_HEIGHT = 2.6
const SHOWROOM = Vector3(0, -400, 0)
const PEDESTAL_TOP = 0.42
const BOSS_SPOT = Vector3(1.55, 0, -5.2)
var lobby_view = false
var lobby_rect = Rect2()
var lobby_screen = Vector2.ZERO
signal sky_renewed
var showroom: Node3D
var showroom_pilot: Node3D
var showroom_boss: Node3D
var showroom_skins = [-1, -1, false]
# O mundo do piloto equipado (cenario.gd), no lugar do palco azul: vem com ele do hangar para o lobby.
const Cenario = preload("res://scripts/presentation/cenario.gd")
var home: Node3D
var home_of := ""
var plain_stage: Node3D
var air_node: WorldEnvironment
var backdrop_rect: ColorRect
var showroom_turn = 0.0
# Dragging on the stage turns the pilot; it eases back to turning on its own.
var showroom_drag = 0.0
var showroom_idle = 9.0

func build_showroom() -> void:
	showroom = Node3D.new()
	showroom.name = "Showroom"
	showroom.position = SHOWROOM
	add_child(showroom)
	plain_stage = Node3D.new()
	showroom.add_child(plain_stage)
	dress_showroom(plain_stage)
	# The boss's plinth, lower and a shade darker.
	cylinder(plain_stage, BOSS_SPOT + Vector3(0, 0.12, 0), 1.1, 0.24, Color("6e273d"))
	torus(plain_stage, BOSS_SPOT + Vector3(0, 0.24, 0), 1.1, 0.02, Color(CORAL, 0.9))

## The set your pilot stands on: the floor, the pedestal and its two lamps. The hangar stands its
## pilots on the same one (lobby_set), so they look there exactly as they do in the lobby.
func dress_showroom(stage: Node3D) -> void:
	var floor_node = MeshInstance3D.new()
	var disc = PlaneMesh.new()
	disc.size = Vector2(20, 20)
	floor_node.mesh = disc
	var floor_mat = ShaderMaterial.new()
	floor_mat.shader = preload("res://shaders/showroom_floor.gdshader")
	floor_node.material_override = floor_mat
	floor_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(floor_node)
	# A toy showroom: a mint step under a white pedestal with a thin painted lip in the team
	# colour, on a pale floor that melts into the backdrop.
	cylinder(stage, Vector3(0, 0.1, 0), 1.75, 0.2, Color("123559"))
	torus(stage, Vector3(0, 0.2, 0), 1.75, 0.018, Color(CYAN, 0.9))
	cylinder(stage, Vector3(0, 0.31, 0), 1.35, 0.22, Color("24496e"))
	torus(stage, Vector3(0, PEDESTAL_TOP, 0), 1.35, 0.02, Color("f2cb6e"))
	var key = OmniLight3D.new()
	key.position = Vector3(1.6, 3.6, 3.2)
	key.light_color = Color("fff4e8")
	key.light_energy = 0.55
	key.omni_range = 9.0
	stage.add_child(key)
	var rim = OmniLight3D.new()
	rim.position = Vector3(-2.2, 2.6, -2.4)
	rim.light_color = Color("e6eef8")
	rim.light_energy = 0.5
	rim.omni_range = 7.0
	stage.add_child(rim)

## The lobby in another window (the hangar's): the same sky, grade and lights this world has now,
## and the same set, the pedestal's top at height zero.
func lobby_set() -> Node3D:
	var copy = Node3D.new()
	copy.name = "LobbySet"
	var air = WorldEnvironment.new()
	air.name = "Air"
	air.environment = presentation_environment.duplicate()
	copy.add_child(air)
	var layer = CanvasLayer.new()
	layer.name = "SkyLayer"
	layer.layer = -1
	copy.add_child(layer)
	var sky = ColorRect.new()
	sky.name = "Sky"
	sky.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sky.material = backdrop_mat.duplicate()
	sky.material.set_shader_parameter("lobby_mode", 1.0)
	layer.add_child(sky)
	for lamp in [key_light, secondary_light]:
		if is_instance_valid(lamp):
			copy.add_child(lamp.duplicate())
	var stage = Node3D.new()
	stage.name = "Stage"
	stage.position.y = -PEDESTAL_TOP
	copy.add_child(stage)
	dress_showroom(stage)
	return copy

func show_showroom(skin: int, boss: int, boss_dark: bool, paint: Dictionary = {}) -> void:
	# Rebuilt only when the pilot or the boss changes.
	if not is_instance_valid(showroom):
		build_showroom()
		showroom_skins = [-1, -1, false]
	if showroom_skins[0] != skin or showroom_paint != paint:
		showroom_paint = paint
		if is_instance_valid(showroom_pilot):
			showroom_pilot.queue_free()
		showroom_pilot = build_player(CYAN, 0, skin, showroom, false, paint)
		showroom_pilot.position = Vector3(0, PEDESTAL_TOP, 0)
	if showroom_skins[1] != boss or showroom_skins[2] != boss_dark:
		if is_instance_valid(showroom_boss):
			showroom_boss.queue_free()
		Robots.shadow_build = boss_dark
		showroom_boss = build_player(CORAL, 1, boss, showroom, false)
		Robots.shadow_build = false
		showroom_boss.position = BOSS_SPOT + Vector3(0, 0.24, 0)
		showroom_boss.scale = Vector3.ONE * 0.9
		showroom_boss.rotation.y = PI - 0.45
	showroom_skins = [skin, boss, boss_dark]
	dress_home(skin)

## O cenário do piloto equipado à volta dele; sem cenário, o palco azul com o chefe atrás.
func dress_home(skin: int) -> void:
	var place: String = Cenario.of(skin)
	var key := "%s|%d" % [place, skin]
	if key != home_of or (place != "" and not is_instance_valid(home)):
		home_of = key
		if is_instance_valid(home):
			home.queue_free()
		home = null
		if place != "":
			home = Cenario.make(place)
			home.position = Vector3(0, PEDESTAL_TOP, 0)
			showroom.add_child(home)
			home.setup(place, skin, presentation_environment)
	plain_stage.visible = home == null
	showroom_pilot.get_node("TeamRing").visible = home == null          # o anel da equipa é das partidas, não do mundo dele
	if is_instance_valid(showroom_boss):
		showroom_boss.visible = home == null
	show_home(lobby_view)

## No lobby, o ar, o céu e as luzes são os do cenário; fora dele, os da arena.
func show_home(on: bool) -> void:
	on = on and is_instance_valid(home)
	if is_instance_valid(home):
		home.visible = on
	if air_node != null:
		air_node.environment = home.env if on else presentation_environment
	if backdrop_rect != null:
		backdrop_rect.material = home.sky if on else backdrop_mat
	if is_instance_valid(key_light):
		key_light.visible = not on
	if is_instance_valid(secondary_light):
		secondary_light.visible = not on and quality_level > 0

func animate_showroom(dt: float) -> void:
	if not is_instance_valid(showroom_pilot):
		return
	showroom_drag = move_toward(showroom_drag, 0.0, dt * 1.5)
	showroom_idle += dt
	# A pilot faces down -z: turned round to face the camera. A finger turns it all the way
	# round; left alone it stays where it was put (its routine does the moving).
	showroom_pilot.rotation.y = PI + showroom_turn + (float(home.spec.yaw) if is_instance_valid(home) else 0.0)
	for pilot in [showroom_pilot, showroom_boss]:
		if not is_instance_valid(pilot):
			continue
		live_on_pedestal(pilot, 0.0 if pilot == showroom_pilot else 4.3, dt)

# The two robots in the lobby idle quietly: they breathe, look about slowly, shift their
# weight a little and now and then raise the gun to check their aim. Nothing takes the feet
# off the pedestal or pushes them into it - the body only ever rises a hair above where it
# stands. The rival runs the same idle out of step.
const LOBBY_ROUTINE = 12.0

func live_on_pedestal(pilot: Node3D, offset: float, dt: float = 0.016) -> void:
	var body: Node3D = pilot.get_node("Body")
	var mover = Motion.of(body)
	if pilot == showroom_pilot and is_instance_valid(home):
		# No seu mundo: a cena dele (cenario.gd), até alguém o rodar com o dedo.
		var alone: bool = absf(wrapf(showroom_turn, -PI, PI)) < 0.35 and showroom_idle > 1.2
		home.animate(dt, camera, mover, alone)
		if mover != null and home.weight > 0.0:
			# Em casa as armas recolhem; o FAÍSCA, de vez em quando, puxa a catana das costas e volta a embainhá-la.
			var out: float = 1.0 if body.has_meta("rig_sheath") and fmod(clock, 7.0) > 4.0 else 0.0
			body.set_meta("deploy", move_toward(float(body.get_meta("deploy", 1.0)), out, dt * 1.6))
			mover.update(dt, Vector3.ZERO, true, 0.0, false, 0.0)
			body.get_node("Gun/Flash").scale = Vector3.ONE * 0.001
			spin_parts(body, clock)
			return
	if mover != null:
		# Um robô novo tem as suas manias (robot_clips.gd): respira, olha em volta, ajeita os óculos, faz continência.
		body.set_meta("deploy", move_toward(float(body.get_meta("deploy", 1.0)), 0.0 if mover.wants_hand() else 1.0, dt * 1.6))
		mover.update(dt, Vector3.ZERO, true, 0.0, false, 0.0)
		body.get_node("Gun/Flash").scale = Vector3.ONE * 0.001
		spin_parts(body, clock)
		return
	var legs = [body.get_node("LegL"), body.get_node("LegR")]
	var gun: Node3D = body.get_node("Gun")
	var t = fmod(clock + offset, LOBBY_ROUTINE)
	# Aim check: a slow bell between 7 and 9.5 seconds of the loop.
	var aim = smoothstep(7.0, 7.8, t) * (1.0 - smoothstep(8.8, 9.6, t))
	var look = (sin(clock * 0.35 + offset) * 0.3 + sin(clock * 0.9 + offset * 2.0) * 0.08) * (1.0 - aim)
	var breath = 0.5 + 0.5 * sin(clock * 1.6 + offset)
	body.rotation.y = lerp_angle(body.rotation.y, look * 0.35, 0.08)
	body.rotation.x = lerpf(body.rotation.x, 0.0, 0.1)
	body.rotation.z = sin(clock * 0.5 + offset) * 0.018
	body.position.x = lerpf(body.position.x, 0.0, 0.1)
	body.position.z = lerpf(body.position.z, 0.0, 0.1)
	body.position.y = breath * 0.012
	for i in range(2):
		legs[i].rotation.x = lerpf(legs[i].rotation.x, 0.0, 0.1)
		legs[i].rotation.z = lerpf(legs[i].rotation.z, 0.0, 0.1)
	var head: Node3D = body.get_node_or_null("Head")
	if head != null:
		head.rotation.y = lerpf(head.rotation.y, look, 0.08)
		head.rotation.x = lerpf(head.rotation.x, -aim * 0.05 + breath * 0.02, 0.1)
	var arm: Node3D = body.get_node_or_null("Arm")
	if arm != null:
		arm.rotation.x = lerpf(arm.rotation.x, sin(clock * 1.6 + offset) * 0.04 - aim * 0.45, 0.1)
		arm.rotation.z = lerpf(arm.rotation.z, 0.0, 0.1)
	# The barrel rides in the forearm: the arms carry it, and any recoil settles.
	gun.set_meta("kick", lerpf(float(gun.get_meta("kick", 0.0)), 0.0, 0.2))
	Robots.carry_gun(body)
	gun.get_node("Flash").scale = Vector3.ONE * 0.001
	spin_parts(body, clock)

func turn_showroom(amount: float) -> void:
	showroom_turn += amount
	showroom_drag = 0.0
	showroom_idle = 0.0

func frame_lobby(rect: Rect2, screen: Vector2) -> void:
	lobby_view = true
	if backdrop_mat != null:
		backdrop_mat.set_shader_parameter("lobby_mode", 1.0)
	lobby_rect = rect
	lobby_screen = screen
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = LOBBY_FOV
	view_bounds = Rect2()
	show_home(true)
	place_lobby_camera()

func place_lobby_camera() -> void:
	var focus = SHOWROOM + Vector3(0, PEDESTAL_TOP + 0.95, 0)
	var tan_half = tan(deg_to_rad(LOBBY_FOV) * 0.5)
	# The pilot fills most of its band: it is what the lobby is for.
	var distance = LOBBY_PILOT_HEIGHT / 0.8 / (2.0 * tan_half) * (lobby_screen.y / maxf(lobby_rect.size.y, 1.0))
	var yaw = sin(clock * 0.2) * 0.12 - 0.12
	var rise = 0.34
	if is_instance_valid(home):
		yaw = sin(clock * 0.2) * 0.08
		rise = tan(float(home.spec.tilt))
		distance *= float(home.spec.back) * 0.84      # no seu mundo, o robô fica maior: não há chefe atrás para mostrar
	camera.position = focus + Vector3(sin(yaw), rise, cos(yaw)).normalized() * distance
	camera.look_at(focus)
	PcLook.lens(camera, distance)
	camera_home = camera.position
	# Slide the picture so the pilot stands in the middle of its band.
	var per_pixel = 2.0 * distance * tan_half / lobby_screen.y
	camera.h_offset = -(lobby_rect.get_center().x - lobby_screen.x * 0.5) * per_pixel
	camera.v_offset = (lobby_rect.get_center().y + lobby_rect.size.y * 0.04 - lobby_screen.y * 0.5) * per_pixel

func frame_rect(rect: Rect2, screen: Vector2, is_menu: bool = false) -> void:
	lobby_view = false
	show_home(false)
	PcLook.no_lens(camera)
	if sideways:
		lie_down(false)
	# Fit the stadium inside the viewport band between top cards and bottom controls.
	# In menu mode, restore the original camera seat so demo maps look as they did before.
	# In match portrait mode, frame the arena closely without cutting off the sides.
	if leaning() and not is_menu:
		frame_leaning(rect, screen)
		return
	if camera.projection != Camera3D.PROJECTION_ORTHOGONAL:
		# Coming back from a leaning arena: the flat seat has to be taken again from scratch.
		camera.projection = Camera3D.PROJECTION_ORTHOGONAL
		camera_home = Vector3.ZERO
		view_bounds = Rect2()
	var target_eye = LANDSCAPE_EYE if is_menu else turned(PORTRAIT_EYE)
	if camera_home != target_eye:
		camera_home = target_eye
		camera.position = camera_home
		camera.look_at(Vector3(0, -0.15, 0))
		view_bounds = Rect2()
	view_aspect()
	var zoom_factor = 1.015 if is_menu else 1.05
	var units_per_pixel = maxf(view_bounds.size.x / rect.size.x, view_bounds.size.y / rect.size.y) * zoom_factor
	var center = view_bounds.get_center()
	camera.size = units_per_pixel * screen.y
	camera.h_offset = center.x - (rect.get_center().x - screen.x * 0.5) * units_per_pixel
	camera.v_offset = center.y + (rect.get_center().y - screen.y * 0.5) * units_per_pixel

## On the Galaxy A15 the sky behind a baked arena is only painted when it can be seen: from the match seat its world fills the
## screen, and the sky was a whole screen drawn to be covered.
func rest_sky() -> void:
	if not ArenaFinish.raw or backdrop_rect == null or String(theme.get("dressing", "")) != "cozida":
		return
	var seen: bool = lobby_view or not match_seat or chase or absf(view_yaw) > 0.01 or view_zoom < 0.99
	if seen != backdrop_rect.visible:
		backdrop_rect.visible = seen
		presentation_environment.background_mode = Environment.BG_CANVAS if seen else Environment.BG_COLOR
		presentation_environment.background_color = theme.get("sky_low", Color.BLACK)

# The sky all round the arena, on a computer (pc_look.gd, world_around): it goes wherever the camera goes.
var far_sky: MeshInstance3D

func update_state(rules, local_team: int, dt: float, motion_alpha: float = 1.0) -> void:
	clock += dt
	rest_sky()
	if is_instance_valid(far_sky):
		far_sky.global_position = camera.global_position
	# A rainbow shot colour turns through the hues as the match goes on.
	for side in range(2):
		if String(unit_shots[side]) == "rainbow" and not bool(unit_tints[side]):
			shot_colors[side] = Color.from_hsv(fposmod(clock * 0.35 + side * 0.5, 1.0), 0.7, 1.0)
	if rules != null and rules.get("caster") != null:
		for team in range(2):
			casters[team] = clampi(int(rules.caster[team]), 0, units.size() - 1)
	if rules.phase != emote_phase:
		emote_phase = rules.phase
		emote_age = 0.0
	emote_age += dt
	for drift in drifters:
		pass  # The scenery stands still (clouds, fish, asteroids): a static world.
	advance_fx_clock(dt)
	if fx != null: fx.tick(fx_clock)
	fade_boosters(dt)
	if lobby_view:
		place_lobby_camera()
		animate_showroom(dt)
	# A delayed frame must not launch every queued cosmetic burst at once.
	for job in pending:
		job.time -= dt
	var ready: Array = []
	var job_index = 0
	while job_index < pending.size() and ready.size() < 4:
		if pending[job_index].time <= 0:
			ready.append(pending[job_index].call)
			pending.remove_at(job_index)
		else:
			job_index += 1
	for callback in ready:
		callback.call()
	step_flights(dt)
	if warm_frames > 0:
		warm_frames -= 1
		if warm_frames == 0 and is_instance_valid(warm_root):
			warm_root.queue_free()
			warm_root = null
		if warm_frames == 0:
			for pair in beam_lamps:
				for lamp in pair:
					lamp.light_energy = 0.0
					lamp.omni_range = 0.1
					lamp.position = Vector3(0, -50, 0)
	if not lobby_view and rules != null and rules.get("powers") != null:
		apply_mood(rules, dt)
	# Camera shake: a quick decaying wobble, never enough to lose the ball.
	var offset = shake_offset(dt)
	if chase and match_seat and not lobby_view:
		place_chase_camera(rules, local_team, dt)
		# The same shakes as the view from above, halved: this camera is four times closer.
		camera.global_position += offset * 0.5
	elif match_seat and not lobby_view and seat_size > 0.0:
		place_match_seat(offset)
	elif offset != Vector3.ZERO:
		camera.position = camera_home + offset
	elif camera.position != camera_home:
		camera.position = camera_home
	for id in brick_reactions.keys():
		brick_reactions[id] -= dt
		if id < brick_nodes.size():
			var brick: Node3D = brick_nodes[id]
			# A brick near the end jumps harder: its lives are read from how it takes a hit.
			var worn = clampf((Rules.BRICK_LIVES - float(brick.get_meta("hp", Rules.BRICK_LIVES))) * 2.0 / (Rules.BRICK_LIVES - 1), 0.0, 2.0)
			brick.position.y = stand + sin(maxf(0.0, brick_reactions[id]) / 0.14 * PI) * 0.065 * (1.0 + worn * 0.45)
			update_brick_batch(id)
		if brick_reactions[id] <= 0.0:
			brick_reactions.erase(id)
	step_tallies(dt)
	move_stands(rules, dt)
	trail_timer += dt
	var interpolate = not previous_motion.is_empty() and previous_motion.phase == rules.phase
	if map.has("snake") and not wall_segments.is_empty():
		place_wall_segments(Rules.snake_walls(map, rules.obstacle_time))
	for i in range(rules.obstacles.size()):
		var p: Vector2 = rules.obstacles[i].p
		if interpolate:
			p = previous_motion.obstacles[i].p.lerp(p, motion_alpha)
		obstacle_nodes[i].position = Vector3(p.x, 0, p.y)
		var frozen: float = rules.obstacle_stun if rules.get("obstacle_stun") != null else 0.0
		obstacle_nodes[i].get_node("Core").rotation.y = clock * (0.7 if i == 0 else -0.7) * (0.0 if frozen > 0 else 1.0)
		var dazed: Node3D = obstacle_nodes[i].get_node("Stun")
		dazed.visible = frozen > 0
		if dazed.visible:
			dazed.rotation.y = clock * 2.7
	# The plunder flight: the wall is crossing over in the simulation, so the models follow
	# it rather than the other way round — where a brick is drawn is where a shot finds it.
	# Each one lifts as it goes and comes back down on the far side.
	# Crystal plating goes on every brick of the side that called it and comes off the
	# moment it runs out. Only the change is drawn: the rest of the time it costs nothing.
	for team in range(2):
		var lit: bool = rules.powers[team].plating_time > 0
		if plated[team] == lit:
			continue
		plated[team] = lit
		if steel_plating():
			crane_plating(team, lit)
			continue
		var half: int = brick_nodes.size() / 2
		for i in range(brick_nodes.size()):
			if (i < half) != (team == 0):
				continue
			var plate: Node3D = brick_nodes[i].get_node_or_null("Plate")
			if plate != null:
				plate.visible = lit
				update_brick_batch(i)
	var crossing: float = rules.plunder_progress()
	if crossing > 0 or carrying:
		carrying = crossing > 0
		for i in range(rules.bricks.size()):
			var data: Dictionary = rules.bricks[i]
			var node: Node3D = brick_nodes[i]
			# An arc, not a slide: sin gives it the whole hop in the length of the flight.
			var hop: float = sin(pow(clampf(crossing, 0.0, 1.0), 0.62 + Rules.float_scatter(i, 12.9898) * 0.95) * PI)
			node.position = Vector3(data.p.x, stand + hop * (0.5 + Rules.float_scatter(i, 45.164) * 1.1), data.p.y)
			node.rotation.y = -data.rotation + hop * (Rules.float_scatter(i, 91.7) - 0.5) * 3.4
			update_brick_batch(i)
	for pilot in range(mini(units.size(), rules.players.size())):
		# The two leaders are pilots 0 and 1 (the index is the team); on the 3 v 3 arena the
		# wingmen follow, team = pilot % 2.
		var team: int = pilot % 2
		var data: Dictionary = rules.players[pilot]
		var node: Node3D = units[pilot]
		var desired = Vector3(data.p.x, 0, data.p.y)
		var facing: Vector2 = data.aim
		if interpolate and pilot < previous_motion.players.size():
			var angle = lerpf(previous_motion.players[pilot].angle, data.angle, motion_alpha)
			var position_on_arc = Rules.pilot_spot(map, pilot, angle)
			desired = Vector3(position_on_arc.x, 0, position_on_arc.y)
			facing = Rules.pilot_facing(map, pilot, angle)
		var step_vector: Vector3 = desired - node.position
		var speed = minf(step_vector.length() / maxf(dt, 0.001), 5.0)
		node.position = desired
		var body: Node3D = node.get_node("Body")
		body.rotation.y = atan2(-facing.x, -facing.y)
		spin_parts(body, clock)
		var mover = Motion.of(body)
		if mover != null:
			drive_pilot(mover, pilot, team, rules, data, body, step_vector, facing, dt)
			if chase_seat == Seat.EYES and pilot == local_team:
				body.position.y += arm_lift
		else:
			side_step(pilot, team, body, data, step_vector, speed, dt)
		var overload: Node3D = node.get_node_or_null("Surge")
		if overload != null:
			overload.visible = rules.powers[team].surge_time > 0
			if overload.visible:
				overload.rotation.y = -clock * 3.4
		# Worn for as long as their clocks run, and turning at their own pace so that even
		# standing still the pilot is visibly under something.
		var chilled: Node3D = node.get_node_or_null("Frost")
		if chilled != null:
			chilled.visible = rules.powers[team].freeze_time > 0
			if chilled.visible:
				chilled.rotation.y = clock * 0.5
				chilled.scale = Vector3.ONE * (1.0 + sin(clock * 3.0) * 0.03)
		var lode: Node3D = node.get_node_or_null("Magnet")
		if lode != null:
			lode.visible = rules.powers[team].magnet_time > 0
			if lode.visible:
				lode.rotation.y = clock * 2.6
				lode.rotation.x = sin(clock * 1.4) * 0.22
		var drill: Node3D = node.get_node_or_null("Pierce")
		if drill != null:
			drill.visible = rules.powers[team].pierce_time > 0
			if drill.visible:
				drill.get_child(0).rotation_degrees.y = clock * 420.0
		var halo: Node3D = node.get_node("Stun")
		halo.visible = data.stun > 0
		halo.rotation.y = clock * 2.7
		if not ((rules.phase == "goal" or rules.phase == "finished") and rules.winner == team):
			Robots.set_mood(body, 2 if data.stun > 0 else (3 if angry[team] else 0))
		if data.stun > stuns_before[pilot] + 0.2:
			burst(data.p, GOLD, false)
		stuns_before[pilot] = data.stun
		var gun: Node3D = body.get_node("Gun")
		shot_age[pilot] += dt
		var age: float = shot_age[pilot]
		# Visual recoil only, the simulation never moves: the gun snaps back in a frame,
		# holds a hair, returns with a small overshoot; the body takes a little of the kick.
		var recoil = recoil_curve(age)
		if mover == null:
			raise_gun(pilot, body, recoil, age)
		var burst_gun: bool = form_of(pilot) == ShotForms.BURST
		gun.get_node("Flash").scale = Vector3.ONE * maxf(0.001, 0.42 * (1.0 - age / feel.get_value("muzzle_flash_duration")) if burst_gun else 0.0)
		if mover == null:
			emote(team, rules, body, [body.get_node("LegL"), body.get_node("LegR")], body.get_node_or_null("Head"), body.get_node_or_null("Arm"), gun)
			# The transforming arms (BIT's hand-to-cannon, GANCHO's cannon-to-anchor) take their pose.
			Robots.pose_rig(body, float(body.get_meta("deploy", 1.0)))
			Robots.carry_gun(body)
		if pilot < 2:
			goals[team].material_override.set_shader_parameter("unlocked", 1.0 if rules.brick_count(team) == 0 else 0.0)
	for i in range(rules.bricks.size()):
		var data: Dictionary = rules.bricks[i]
		var brick: Node3D = brick_nodes[i]
		if int(brick.get_meta("hp")) == data.hp:
			continue
		brick.set_meta("hp", data.hp)
		brick.visible = data.alive
		# Narrowed along the arena's own axis on a tall map, so the bank reads as separate
		# bricks instead of one bar.
		brick.scale = Vector3(Rules.narrow_of(map), 1.0, 1.0) * maxf(0.001, Rules.brick_scale(data.hp))
		for n in range(Rules.BRICK_LIVES):
			brick.get_node("HP" + str(n)).visible = n < data.hp
			var back = brick.get_node_or_null("HP" + str(n) + "b")
			if back != null:
				back.visible = n < data.hp
		update_brick_batch(i)
	var active: Array = []
	for ball in rules.balls:
		active.append(ball.id)
		# Aura and trail take the shooter's skin colour; the floor glow keeps the team colour.
		var kind: int = int(ball.get("power", 0))
		var color = Color("fff0b0") if ball.get("amplified", false) else (GOLD if ball.get("boosted", false) else shot_colors[ball.owner])
		# Power rounds keep their own colour, boosted or not, so each is read at a glance.
		if kind == 1:
			color = Rules.power_color("blast")
		elif kind == 3:
			color = Rules.power_color("air")
		elif kind == 4:
			color = deep(Rules.power_color("sniper"))
		elif kind == 5 or kind == 7:
			color = deep(Rules.power_color("cluster"))
		elif kind == 6:
			color = deep(Rules.power_color("ricochet"))
		if rules.powers[int(ball.owner)].acid_time > 0:
			color = deep(Rules.power_color("acid"))
		if ball.get("ghost", false):
			color = Rules.power_color("ghost")
		if not projectiles.has(ball.id):
			projectiles[ball.id] = take_lamp()
			# A fresh round leaves from the muzzle of the gun that fired it and drops to the
			# height of the bricks as it flies, so it meets even a worn, shrunken brick.
			var launch = Vector3.ZERO
			var shooter: int = int(ball.get("pilot", ball.owner))
			var owner_unit = units[shooter] if shooter < units.size() else null
			if looks.from_drone(rules, ball):
				# The drone's copies leave from its own little cannon.
				if int(ball.get("bounces", 0)) <= 0:
					launch = looks.barrel(int(ball.owner)) - Vector3(ball.p.x, flight, ball.p.y)
			elif int(ball.get("bounces", 0)) == 0 and is_instance_valid(owner_unit):
				var flash: Node3D = owner_unit.get_node_or_null("Body/Gun/Flash")
				if flash != null and flash.is_inside_tree():
					launch = flash.global_position - Vector3(ball.p.x, flight, ball.p.y)
					# Only the height and the distance ahead: the gun hangs at the robot's side,
					# and a round that started there curved in to the centre line on its way out.
					var ahead = Vector3(ball.v.x, 0, ball.v.y).normalized()
					if ahead != Vector3.ZERO and chase_seat == Seat.BEHIND:
						launch = ahead * launch.dot(ahead) + Vector3(0, launch.y, 0)
					if twin_side.has(shooter) and ahead != Vector3.ZERO:
						# Do canhão que disparou: um passo para o lado dele, que se junta ao meio pelo caminho.
						launch += ahead.cross(Vector3.UP).normalized() * 0.28 * float(twin_side[shooter])
				if ShotForms.blade(form_of(shooter)):
					# It leaves the blade, not a barrel: from in front of the chest, wherever the sword went.
					launch = Vector3(ball.v.x, 0, ball.v.y).normalized() * 0.15 + Vector3(0, 0.95 - flight, 0)
			projectile_launch[ball.id] = [launch, 0.0]
			projectile_form[ball.id] = [form_in_air(rules, ball, shooter), float(cut_side.get(shooter, 1.0))]
		var node: Node3D = projectiles[ball.id]
		var head := Vector3(ball.p.x, flight, ball.p.y)
		if interpolate and previous_motion.balls.has(ball.id):
			var old: Dictionary = previous_motion.balls[ball.id]
			# Do not cut through walls when interpolating across a ricochet.
			if old.bounces == ball.bounces:
				var pos: Vector2 = old.p.lerp(ball.p, motion_alpha)
				head = Vector3(pos.x, flight, pos.y)
		if projectile_launch.has(ball.id):
			var launch_state: Array = projectile_launch[ball.id]
			launch_state[1] += dt
			head += launch_state[0] * (1.0 - smoothstep(0.0, LAUNCH_BLEND, launch_state[1]))
		var charged = ball.get("boosted", false) or ball.get("amplified", false)
		var heading := Vector3(ball.v.x, 0, ball.v.y)
		# The bolt: the shooter's skin colour, or the power's; the pool it leaves on the floor keeps the team's, which says
		# whose it is.
		lasers.fly(ball.id, head, heading, int(ball.get("bounces", 0)), kind, color, CYAN if int(ball.owner) == 0 else CORAL, charged, ball.get("ghost", false), dt, projectile_form[ball.id][0], projectile_form[ball.id][1])
		var back = -heading.normalized()
		node.position = head + back * 0.45
		var lamp: OmniLight3D = node.get_node_or_null("Lamp")
		if lamp != null:
			# At most six lit rounds at once: every lamp is paid again on every mesh it touches.
			var bright: float = POWER_SHOT_LIGHT[clampi(kind, 0, POWER_SHOT_LIGHT.size() - 1)]
			lamp.visible = projectiles.keys().find(ball.id) < 6
			lamp.light_color = LaserBolts.vivid(color)
			lamp.light_energy = (7.0 if charged else 5.0) * bright
			lamp.omni_range = 4.2 * bright
		# What some of them shed on the way: smoke and embers of the shell, the crackle of the ricochet round.
		if fx != null:
			match kind:
				1:
					fx.emit("spark", head + back * 0.6, back * 2.0 + Vector3(randf_range(-1.4, 1.4), randf_range(0, 1.2), randf_range(-1.4, 1.4)), color.lightened(0.25), 0.16, 0.02, 0.35, -2.0, 1.0, 0.08)
				5:
					# A burning fuse: dark smoke rolling off the tail, and embers.
					if Engine.get_process_frames() % 2 == 0:
						fx.smoke(head + back * 0.8, Color("4d433c"), 1, 0.4, 0.9, 0.05, 0.5)
					for n in range(2):
						fx.emit("spark", head + back * 0.7, back * 2.5 + Vector3(randf_range(-1.5, 1.5), randf_range(0, 1.5), randf_range(-1.5, 1.5)), color.lightened(0.2), 0.16, 0.02, 0.45, -3.0, 1.0, 0.08)
				6:
					fx.emit("spark", head, Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1)) * 2.0, Color("e8fff8"), 0.12, 0.02, 0.3, 0.0, 1.0, 0.05)
			looks.trail(rules, ball, head, back)
			if charged and quality_level > 0:
				fx.emit("spark", head, back * 3.0 + Vector3(randf_range(-1, 1), randf_range(-0.5, 1), randf_range(-1, 1)), color.lightened(0.3), 0.12, 0.02, 0.22, -4.0, 2.0, 0.06)
	if trail_timer > trail_interval:
		trail_timer = 0
	for id in projectiles.keys():
		if not active.has(id):
			# The lamps go back to a pool instead of being freed: no churn per shot.
			projectiles[id].hide()
			lamp_pool.append(projectiles[id])
			projectiles.erase(id)
			projectile_launch.erase(id)
			projectile_form.erase(id)
			ball_previous.erase(id)
	_fly_fan(dt)
	lasers.settle(dt)
	update_sentries(rules, dt)
	update_goal_shows(rules, dt)
	var player: Dictionary = rules.players[local_team]
	aim_line.visible = rules.phase == "play" and player.stun <= 0 and not guide_enabled
	update_aim_guide(rules, local_team, dt)
	aim_line.position = units[local_team].position + Vector3.UP * 0.032
	aim_line.rotation.y = body_yaw(units[local_team].get_node("Body"))
	if rules.phase != phase_before and (rules.phase == "goal" or rules.phase == "finished"):
		var end_z = -(Rules.HALF_LENGTH - 1.03) if rules.winner == 0 else Rules.HALF_LENGTH - 1.03
		goal_scored(rules.winner, Vector3(0, 0.1, end_z))
		for i in range(5):
			burst(Vector2((i - 2) * 0.45, -(Rules.HALF_LENGTH - 1.03) if rules.winner == 0 else Rules.HALF_LENGTH - 1.03), CYAN if rules.winner == 0 else CORAL, true)
	phase_before = rules.phase
	update_power_effects(rules, dt)
	for effect_index in range(effects.size() - 1, -1, -1):
		var effect: Dictionary = effects[effect_index]
		effect.ttl -= dt
		if effect.gravity:
			effect.v.y -= dt * 6
		effect.node.position += effect.v * dt
		var remaining = clampf(effect.ttl / effect.life, 0.001, 1)
		if not effect.has("energy") and not effect.get("combat_finish", false) and not effect.get("pooled", false) and effect.get("lamp", 0.0) <= 0.0:
			effect.energy = energize(effect.node)
		for glow_material in effect.get("energy", []):
			glow_material.set_shader_parameter("fade", remaining if effect.get("grow", false) or effect.get("keep", false) else 1.0)
		if effect.has("mark"):
			# An energy mark on the floor: it plays from start to end, and goes out in its last third.
			effect.mark.set_shader_parameter("progress", 1.0 - remaining)
			effect.mark.set_shader_parameter("fade", minf(remaining * 3.0, 1.0))
		if effect.get("combat_finish", false):
			CombatFinish.animate(effect, remaining, self)
		if effect.get("lamp", 0.0) > 0.0:
			# A lamp dies down instead of shrinking.
			effect.node.light_energy = effect.lamp * remaining * remaining
		elif effect.has("expand"):
			# A solid shape that opens out at a steady speed and sinks away at the end.
			var opened = 1.0 - remaining
			var radius = lerpf(0.6, effect.expand, opened)
			var tall = effect.height * clampf(remaining * 1.8, 0.0, 1.0) * (0.5 + 0.5 * minf(opened * 6.0, 1.0))
			effect.node.scale = Vector3(radius, maxf(tall, 0.01), radius)
		elif effect.get("keep", false):
			pass
		elif effect.get("grow", false):
			# Blast ring: opens outwards and fades instead of shrinking away.
			effect.node.scale = effect.base * lerpf(0.25, 1.0, 1.0 - remaining)
			if effect.has("shield"):
				effect.node.material_override.set_shader_parameter("strength", effect.shield * remaining)
			elif effect.energy.is_empty():
				effect.node.material_override = material(Color(effect.tint, snappedf(remaining, 0.1) * 0.9), true)
		else:
			effect.node.scale = effect.base * remaining
		if effect.gravity:
			effect.node.rotate_x(dt * 4)
			effect.node.rotate_z(dt * 2)
		if effect.get("spin", false):
			effect.node.rotate_x(dt * 7.5)
			effect.node.rotate_z(dt * 5.5)
		if effect.get("spin_y", false):
			effect.node.rotate_y(dt * 3.0)
		if effect.has("trail") and fx != null:
			# A shell in flight: a tail of fire that burns down to smoke, and embers.
			var big: float = float(effect.get("blaze", 0.3)) * 2.6
			if Engine.get_process_frames() % 2 == 0:
				fx.smoke(effect.node.position, Color("4a433e"), 1, big * 0.6, 1.2, 0.05, 0.6)
			fire_tail(effect.node.position - effect.v * dt, effect.node.position, effect.trail, big, 0.34)
			fx.emit("spark", effect.node.position, -effect.v.normalized() * 2.0 + Vector3(randf_range(-1, 1), randf_range(-0.4, 1), randf_range(-1, 1)), Color(effect.trail).lightened(0.2), 0.13, 0.02, 0.5, -2.0, 1.0, 0.12)
		if effect.get("blink", false):
			# Lightning does not fade: it stutters and is gone.
			effect.node.visible = fmod(effect.ttl, 0.07) > 0.025
		if effect.ttl <= 0:
			if effect.get("combat_finish", false):
				CombatFinish.recycle(self, effect.node)
			elif effect.get("light_pool", false):
				effect.node.hide()
				light_pool.append(effect.node)
				active_lights -= 1
			elif effect.get("pooled", false):
				effect.node.hide()
				feedback_pool.append(effect.node)
			else:
				effect.node.queue_free()
			effects.remove_at(effect_index)


const ENERGY = preload("res://shaders/fx_energy.gdshader")

func energize(node: Node) -> Array:
	# Turn the flat lit pieces of an effect (rings, beams, shells, bolts) into energy: see
	# shaders/fx_energy.gdshader. Returns the materials, so the effect can fade them out.
	var made: Array = []
	var meshes: Array = node.find_children("*", "MeshInstance3D", true, false)
	if node is MeshInstance3D:
		meshes.append(node)
	for piece in meshes:
		var flat = piece.material_override
		if Light.is_light(flat):
			flat.set_shader_parameter("detail_quality", 0.0 if quality_level == 0 else 1.0)
			made.append(flat)
			continue
		if not (flat is StandardMaterial3D) or not bool(flat.get_meta("always_unshaded", false)):
			continue
		var glow = ShaderMaterial.new()
		glow.shader = ENERGY
		var color: Color = flat.albedo_color
		glow.set_shader_parameter("tint", Color(color.r, color.g, color.b, 1.0))
		glow.set_shader_parameter("strength", color.a)
		glow.set_shader_parameter("detail_quality", 0.0 if quality_level == 0 else 1.0)
		piece.material_override = glow
		made.append(glow)
	return made

func warm_shaders() -> void:
	# Deferred warm-up callbacks can outlive the match view. Avoid asking Godot for
	# global transforms after this node (or its camera) has left the scene tree.
	if not is_inside_tree() or not is_instance_valid(camera) or not camera.is_inside_tree():
		return
	if is_instance_valid(warm_root):
		warm_root.queue_free()
	warm_root = Node3D.new()
	warm_root.name = "ShaderWarmup"
	add_child(warm_root)
	# Just in front of the camera and far too small to cover a pixel, but inside the view,
	# so every sample is really drawn.
	warm_root.global_position = camera.global_position - camera.global_basis.z * 4.0
	var tiny = Vector3.ONE * 0.004
	for sample in [[Color(1, 1, 1, 1), true], [Color(1, 1, 1, 0.5), true], [Color(0.5, 0.5, 0.5, 1), false], [Color(0.05, 0.05, 0.08, 0.45), false]]:
		sphere(warm_root, Vector3.ZERO, tiny, sample[0], sample[1])
		torus(warm_root, Vector3.ZERO, 0.002, 0.001, sample[0], sample[1])
	box(warm_root, Vector3.ZERO, tiny, Color(0.9, 0.9, 0.9), false, 0.001)
	soft_disc(warm_root, Vector3.ZERO, Vector2(0.004, 0.004), Color(0, 0, 0, 0.5)).visible = true
	# One of each shape of light, and the skins and shields: their shaders are heavy, and compiled in the
	# middle of a power they would freeze the picture just when it matters.
	Light.ring(warm_root, Vector3.ZERO, 0.004, 0.0005, Color.WHITE)
	Light.ball(warm_root, Vector3.ZERO, 0.002, Color.WHITE)
	Light.mark(warm_root, Vector3.ZERO, Vector2(0.004, 0.004), Light.Mark.WEB, Color.WHITE)
	hologram(warm_root, {"p": Vector2.ZERO, "rotation": 0.0}, tiny, Color("35d8ff"))
	var shield = sphere(warm_root, Vector3.ZERO, tiny, Color.WHITE)
	shield.material_override = shield_material(Color.WHITE, 6.0, 0.01)
	var coat = looks.skin()
	coat.reparent(warm_root, false)
	coat.scale = tiny
	if fx != null:
		for kind in ["glow", "spark", "star", "ring", "fire"]:
			fx.emit(kind, warm_root.global_position, Vector3.ZERO, Color(1, 1, 1, 0.02), 0.004, 0.004, 0.3)
	# A laser bolt, the one effect every match draws within its first second.
	lasers.warm(warm_root.global_position)
	warm_frames = 4
	# The beam lamps touch the whole arena once now, so every material has its lit variant
	# ready before the first laser - not compiled in the middle of it.
	for pair in beam_lamps:
		for lamp in pair:
			lamp.position = Vector3(0, 2.0, 0)
			lamp.omni_range = Rules.HALF_LENGTH * 2.2
			lamp.light_energy = 0.001

# Rounds fly at brick height; a new one starts at its gun's muzzle and blends down onto its
# path over LAUNCH_BLEND seconds. projectile_launch: id -> [muzzle offset, age].
const SHOT_HEIGHT = 0.3
# On a computer everything on the court stands higher, and the rounds fly at chest height (pc_look.gd, STAND).
var flight := SHOT_HEIGHT
var stand := 0.0
var tall := 1.0
var ring_tall := 1.0
const LAUNCH_BLEND = 0.22
var projectile_launch: Dictionary = {}

var lit_shots_made := 0

func take_lamp() -> Node3D:
	# A real light in every round: it washes the court, the bricks and the robots it flies past.
	var root: Node3D
	if not lamp_pool.is_empty():
		root = lamp_pool.pop_back()
	else:
		root = Node3D.new()
		add_child(root)
		if ArtStyle.lit_shots() and (quality_level > 0 or not OS.has_feature("mobile")):
			var lamp = OmniLight3D.new()
			lamp.name = "Lamp"
			lamp.shadow_enabled = false
			lamp.omni_range = 3.2
			lamp.omni_attenuation = 1.4
			lamp.light_energy = 1.6
			PcLook.lamp(lamp, lit_shots_made < PcLook.LAMP_SHADOWS)
			lit_shots_made += 1
			root.add_child(lamp)
	root.show()
	return root

func dot_batch(parent: Node3D, count: int, radius: float) -> MultiMeshInstance3D:
	var disc = CylinderMesh.new()
	disc.top_radius = radius
	disc.bottom_radius = radius
	disc.height = 0.012
	disc.radial_segments = 10
	disc.rings = 1
	var batch = MultiMeshInstance3D.new()
	batch.multimesh = MultiMesh.new()
	batch.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	batch.multimesh.use_colors = true
	batch.multimesh.mesh = disc
	batch.multimesh.instance_count = count
	var mat = StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	batch.material_override = mat
	batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(batch)
	return batch

func update_aim_guide(rules, local_team: int, dt: float) -> void:
	# Dotted path of the shot the local pilot would fire now, ricochets included, and a ring
	# on whatever it would hit. It uses the rules' own collision prediction.
	var player: Dictionary = rules.players[local_team]
	aim_guide.visible = guide_enabled and rules.phase == "play" and player.stun <= 0
	if not aim_guide.visible:
		guide_angle = INF
		return
	guide_marker.scale = Vector3.ONE * (1.0 + 0.08 * sin(clock * 8.0))
	guide_timer -= dt
	if guide_timer > 0.0:
		return
	# Refresh quickly while aiming, slowly while still (obstacles keep moving). Predicting
	# a whole path costs over a millisecond, so a phone refreshes it less often.
	var moving: bool = absf(player.angle - guide_angle) > 0.0005
	guide_timer = ([0.14, 0.09, 0.05][quality_level] if moving else [0.4, 0.25, 0.15][quality_level])
	guide_angle = player.angle
	var path: Dictionary = rules.predict_path(local_team, player.angle)
	var points: PackedVector2Array = path.points
	var total = 0.0
	for i in range(1, points.size()):
		total += points[i].distance_to(points[i - 1])
	var travelled = 0.0
	var next_dot = 0.35
	var shown = 0
	for i in range(1, points.size()):
		var length = points[i].distance_to(points[i - 1])
		while next_dot <= travelled + length and shown < GUIDE_DOTS:
			var at = points[i - 1].lerp(points[i], (next_dot - travelled) / maxf(length, 0.0001))
			guide_dots.multimesh.set_instance_transform(shown, Transform3D(Basis.IDENTITY, Vector3(at.x, 0.035 if chase_seat == Seat.BEHIND else flight, at.y)))
			guide_dots.multimesh.set_instance_color(shown, Color(CREAM, lerpf(0.85, 0.25, next_dot / maxf(total, 0.001))))
			shown += 1
			next_dot += 0.34
		travelled += length
	guide_dots.multimesh.visible_instance_count = shown
	guide_shown = shown
	var outcome: Dictionary = path.outcome
	guide_marker.show()
	match outcome.get("kind", ""):
		"brick":
			var brick: Dictionary = rules.bricks[outcome.target]
			guide_marker.position = Vector3(brick.p.x, 0.05 if stand == 0.0 else stand + 0.62, brick.p.y)
			guide_marker.material_override = material(LIME, true)
		"goal":
			var end: Vector2 = points[points.size() - 1]
			guide_marker.position = Vector3(end.x, 0.05, end.y)
			guide_marker.material_override = material(GOLD, true)
		"player":
			var target: Dictionary = rules.players[outcome.target]
			guide_marker.position = Vector3(target.p.x, 0.05, target.p.y)
			guide_marker.material_override = material(CORAL.lightened(0.2), true)
		_:
			guide_marker.hide()

func emitter(at: Vector3, color: Color, amount: int, life: float, speed: float, spread: float, size: float, gravity: float = -7.0, direction: Vector3 = Vector3.UP) -> CPUParticles3D:
	# A one-shot spray of embers and sparks from the GPU batches: no node, no per-frame cost.
	if fx == null:
		return null
	var cone = clampf(spread, 5.0, 180.0)
	fx.embers(at, color, amount, speed, size * 1.4, life, direction, cone, gravity * 0.5)
	fx.sparks(at, color.lightened(0.3), maxi(2, amount / 2), speed * 1.4, size * 1.1, life * 0.7, direction, cone, gravity)
	return null

func dust(at: Vector3, color: Color, amount: int, life: float, speed: float, size: float) -> void:
	# Heavy, slow and unlit: the smoke that hangs after an impact, not a spark.
	if fx != null:
		fx.smoke(at, color, amount, size, life * 1.3, size, 0.3 + speed * 0.1)

# -1 follows the quality profile; tests set it to compare.
var light_override = -1

func light_cap() -> int:
	# Every lamp is paid again on every lit pixel of every mesh it touches. On a phone one
	# lamp at a time is enough for the arena to answer a big hit; the particles' glow does
	# the rest.
	if light_override >= 0:
		return light_override
	# Reduced effects: no light flashes at all.
	if feel.intensity < 1.0:
		return 0
	# On a phone: none. The first lamp to touch a material makes the GL renderer compile its
	# lit variant on the spot - the stall of the first blast - and the particles' own glow
	# carries the impact anyway.
	if ArtStyle.lit_shots():
		# The lit look: blasts and powers light the stadium on phones too, from Médio up.
		return ([0, 2, 3] if OS.has_feature("mobile") else [2, 4, 6])[quality_level]
	return 0 if OS.has_feature("mobile") else [2, 4, 6][quality_level]

func flash(at: Vector3, color: Color, energy: float, life: float, reach: float = 7.0) -> void:
	# A short-lived lamp: what sells an impact is the light it throws on the ceramic.
	# Even the performance profile gets one, just dimmer and shorter.
	if effects.size() >= effect_limit:
		return
	if quality_level == 0:
		energy *= 0.6
		life *= 0.7
	if fx != null:
		fx.glow(at, color, clampf(reach * 0.14, 0.4, 1.6), life * 0.8)
	# A big blast lights the whole field for a moment, on every device.
	if reach >= 9.0:
		light_field(color, clampf(energy / 8.0, 0.25, 1.1) * clampf(reach / 14.0, 0.7, 1.3), life)
	if light_pool.is_empty() or active_lights >= light_cap(): return
	var lamp = light_pool.pop_back()
	active_lights += 1
	lamp.show()
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.shadow_enabled = PcLook.on()
	effects.append({"node": lamp, "light_pool": true, "v": Vector3.ZERO, "ttl": life, "life": life, "gravity": false, "base": Vector3.ONE, "keep": true, "lamp": energy})

func dim_beam_lamps(team: int) -> void:
	if team >= beam_lamps.size():
		return
	for lamp in beam_lamps[team]:
		if lamp.light_energy > 0.0:
			lamp.light_energy = 0.0
			lamp.omni_range = 0.1
			lamp.position = Vector3(0, -50, 0)

func place_beam_lamp(team: int, index: int, at: Vector3, color: Color, energy: float, reach: float) -> void:
	if team >= beam_lamps.size() or not beam_lamps_on():
		return
	var lamp: OmniLight3D = beam_lamps[team][index]
	lamp.position = at
	lamp.light_color = color
	lamp.light_energy = energy
	lamp.omni_range = reach
	lamp.omni_attenuation = 0.8

func light_field(color: Color, strength: float, life: float) -> void:
	# The key light itself takes the colour of the blast and swells, then dies back.
	strength *= feel.intensity if feel != null else 1.0
	if strength < field_light * 0.6:
		return
	field_tint = color if field_light <= 0.05 else field_tint.lerp(color, 0.6)
	field_light = maxf(field_light, strength)
	field_decay = field_light / maxf(life * 1.5, 0.2)

func hold_mood(seconds: float) -> void:
	# Ultimates that land in one blow still keep the room dim for a beat after.
	mood_hold = maxf(mood_hold, seconds)

func capture_mood_base() -> void:
	if presentation_environment == null or not is_instance_valid(key_light):
		return
	mood_base = {
		"ambient": presentation_environment.ambient_light_energy,
		"key": key_light.light_energy,
		"key_color": key_light.light_color,
		"fill": secondary_light.light_energy if is_instance_valid(secondary_light) else 0.0,
		"sky": [theme.get("sky_top", Color.BLACK), theme.get("sky_mid", Color.BLACK), theme.get("sky_low", Color.BLACK)],
	}
	mood = 0.0

func beam_lamps_on() -> bool:
	# One laser's worth of lamps is affordable on a phone from Médio up; Leve keeps only the
	# field light.
	return quality_level >= 1 and light_override != 0 and (feel == null or feel.intensity >= 1.0)

func apply_mood(rules, dt: float) -> void:
	if mood_base.is_empty():
		return
	var target = 0.0
	var sun = 0.0
	var laser = 0.0
	for team in range(mini(2, rules.powers.size())):
		var state: Dictionary = rules.powers[team]
		if float(state.get("ultimate_windup", 0.0)) > 0.0 or float(state.get("ultimate_time", 0.0)) > 0.0:
			target = 1.0
		if float(state.get("ultimate_time", 0.0)) > 0.0 and String(state.get("ultimate_id", "")) in ["sun_ray", "sun_beam"]:
			sun = 1.0
		if float(state.get("laser_time", 0.0)) > 0.0:
			laser = 1.0
	mood_hold = maxf(mood_hold - dt, 0.0)
	if mood_hold > 0.0:
		target = 1.0
	mood = move_toward(mood, target, dt * (3.2 if target > mood else 1.1))
	sun_glow = move_toward(sun_glow, sun, dt * 5.0)
	laser_glow = move_toward(laser_glow, laser, dt * 8.0)
	field_light = maxf(field_light - dt * field_decay, 0.0)
	var dark = 1.0 - MOOD_DARK * mood
	var sun_color = Color("ffb467")
	var tint_mix = clampf(field_light * 0.55, 0.0, 0.7)
	var key_color: Color = mood_base.key_color.lerp(field_tint, tint_mix)
	key_color = key_color.lerp(sun_color, sun_glow * 0.65)
	key_color = key_color.lerp(Rules.power_color("laser"), laser_glow * 0.3)
	key_light.light_color = key_color
	key_light.light_energy = mood_base.key * dark + 1.25 * field_light + 1.1 * sun_glow + 0.15 * laser_glow
	presentation_environment.ambient_light_energy = mood_base.ambient * (1.0 - 0.3 * mood) + 0.3 * field_light + 0.35 * sun_glow
	if is_instance_valid(secondary_light):
		secondary_light.light_energy = mood_base.fill * (1.0 - 0.45 * mood)
	if court_painted:
		light_court()
	if backdrop_mat != null and backdrop_rect.visible:
		backdrop_mat.set_shader_parameter("lobby_mode", 1.0 if lobby_view else 0.0)
		var names = ["sky_top", "sky_mid", "sky_low"]
		var sky_dark = 1.0 - MOOD_SKY_DARK * mood
		for i in range(3):
			var base = mood_base.sky[i]
			if not (base is Color):
				continue
			var shade: Color = base.darkened(1.0 - sky_dark).lerp(Color("ffb467"), sun_glow * 0.12 * (1.0 if i > 0 else 0.4)).lerp(field_tint, tint_mix * 0.12)
			backdrop_mat.set_shader_parameter(names[i], shade)

## The painted field under the lights of this moment: how much brighter or darker than at rest, colour by colour, and the
## lamps of the beams that cross it.
func light_court() -> void:
	var rest: Color = mood_base.key_color * (0.788 * mood_base.key)
	var now: Color = key_light.light_color * (0.788 * key_light.light_energy)
	var fill: float = 0.5 * float(mood_base.fill)
	var still: Array = [0.76 * float(mood_base.ambient) + fill, 0.76 * presentation_environment.ambient_light_energy + fill * (secondary_light.light_energy / maxf(float(mood_base.fill), 0.001))]
	court_material.set_shader_parameter("luz", Vector3(
		pow((now.r + still[1]) / (rest.r + still[0]), 0.4545),
		pow((now.g + still[1]) / (rest.g + still[0]), 0.4545),
		pow((now.b + still[1]) / (rest.b + still[0]), 0.4545)))
	var lit := 0
	var where: Array = []
	var hues: Array = []
	for pair in beam_lamps:
		for lamp in pair:
			if lamp.light_energy > 0.01:
				lit += 1
				where.append(Vector4(lamp.position.x, lamp.position.y, lamp.position.z, lamp.omni_range))
				hues.append(Vector3(lamp.light_color.r, lamp.light_color.g, lamp.light_color.b) * lamp.light_energy)
	if lit > 0 or court_lamps > 0:
		court_lamps = lit
		where.resize(4)
		hues.resize(4)
		court_material.set_shader_parameter("lampadas", lit)
		court_material.set_shader_parameter("onde", where.map(func(v): return v if v != null else Vector4(0, -50, 0, 0.1)))
		court_material.set_shader_parameter("cores", hues.map(func(v): return v if v != null else Vector3.ZERO))
var court_lamps := 0

func schedule(seconds: float, call: Callable) -> void:
	pending.append({"time": seconds, "call": call})

func shake(power: float) -> void:
	# The older call: a plain shake without a direction, at a mid frequency.
	shake_event(power, 0.22, 22.0)

func shake_event(strength: float, life: float, hz: float, direction: Vector3 = Vector3.ZERO) -> void:
	# Each shake has its own strength, length, frequency and falloff, and, when the event
	# has one, a direction: the first swing goes the way the blow went.
	strength *= shake_scale
	if strength <= 0.0005:
		return
	if shakes.size() >= 6:
		shakes.remove_at(0)
	shakes.append({"strength": strength, "age": 0.0, "life": life, "hz": hz, "dir": direction.normalized() if direction != Vector3.ZERO else Vector3.ZERO, "seed": randf() * 10.0})

func shake_level(level: int, direction: Vector3 = Vector3.ZERO, scale: float = 1.0) -> void:
	var spec: Dictionary = GameFeel.LEVELS.get(level, {})
	if spec.is_empty():
		return
	shake_event(feel.get_value(spec.camera) * scale, spec.shake_time, spec.shake_hz, direction)

func shake_offset(dt: float) -> Vector3:
	var total = Vector3.ZERO
	for index in range(shakes.size() - 1, -1, -1):
		var item: Dictionary = shakes[index]
		item.age += dt
		var k: float = item.age / item.life
		if k >= 1.0:
			shakes.remove_at(index)
			continue
		var falloff = (1.0 - k) * (1.0 - k)
		var wave = cos(TAU * item.hz * item.age)
		var push: Vector3 = item.dir * wave * item.strength * falloff
		# Around the main swing, a smaller wobble on the other axes so it never reads as a
		# mechanical back-and-forth.
		var wobble = Vector3(sin(TAU * item.hz * 1.37 * item.age + item.seed), cos(TAU * item.hz * 0.83 * item.age + item.seed * 1.7) * 0.6, sin(TAU * item.hz * 1.11 * item.age + item.seed * 0.6) * 0.5)
		total += push + wobble * item.strength * falloff * (0.35 if item.dir != Vector3.ZERO else 0.8)
	return total

## Os robôs novos (corpo em juntas): o animador recebe a velocidade no espaço do robô, os tiros, o atordoamento e o que se
## festeja ou se lamenta, e o corpo inteiro responde (robot_motion.gd).
func drive_pilot(mover, pilot: int, team: int, rules, data: Dictionary, body: Node3D, step_vector: Vector3, facing: Vector2, dt: float) -> void:
	var yaw: float = atan2(-facing.x, -facing.y)
	var before: float = float(body.get_meta("facing", yaw))
	body.set_meta("facing", yaw)
	var flow: Vector3 = (Basis(Vector3.UP, -yaw) * step_vector / maxf(dt, 0.001)).limit_length(7.0)
	mover.turn_rate = clampf(wrapf(yaw - before, -PI, PI) / maxf(dt, 0.001), -6.0, 6.0)
	mover.stun = move_toward(mover.stun, 1.0 if data.stun > 0 else 0.0, dt * 6.0)
	mover.kick = maxf(recoil_curve(shot_age[pilot]), 0.0) * feel.get_value("fire_recoil_strength")
	# Seen from this close, whoever plays keeps the gun up and pointed, between shots too.
	# And runs in one long stride: the frozen leaps are for a phone, seen from above.
	mover.snap = chase_seat == Seat.BEHIND
	mover.punch = 0.0 if chase_seat == Seat.BEHIND else 1.0
	mover.ads = move_toward(mover.ads, 0.36 if chase_seat != Seat.BEHIND and rules.phase == "play" and data.stun <= 0 else 0.0, dt * 2.5)
	var over: bool = rules.phase == "goal" or rules.phase == "finished"
	var won: bool = over and rules.winner == team
	var last: bool = rules.phase == "finished"
	mover.cheer = move_toward(mover.cheer, 1.0 if won and not last else 0.0, dt * 5.0)
	mover.sag = move_toward(mover.sag, 1.0 if over and not won else 0.0, dt * 2.5)
	mover.kneel = move_toward(mover.kneel, 1.0 if last and not won else 0.0, dt * 1.6)
	if won:
		Robots.set_mood(body, 1)
		if last and not mover.playing():      # o vencedor festeja aos saltos e depois dança
			mover.play("festejar" if emote_age < 1.0 else ["danca_passo", "danca_robo", "danca_gira"][(pilot + int(clock)) % 3], emote_age >= 1.0)
	elif rules.phase == "countdown" and emote_age < 0.4 and not mover.playing():
		mover.play(["arma", "pescoco", "olhar"][(pilot + int(clock)) % 3])
	elif not over and mover.playing() and mover.clip.begins_with("danca"):
		mover.play("")
	# Um gesto que quer a mão livre recolhe a arma entretanto.
	body.set_meta("deploy", move_toward(float(body.get_meta("deploy", 1.0)), 0.0 if mover.wants_hand() and shot_age[pilot] > 0.8 else 1.0, dt * 2.2))
	mover.update(dt, flow, true, 0.0, false, 0.0)
	body.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3.ZERO) * body.transform

## Para onde está virado um robô (o tronco dele torce-se e inclina-se: a mira não vai atrás disso).
static func body_yaw(body: Node3D) -> float:
	return float(body.get_meta("facing", body.rotation.y))

## A frente de um piloto, a direito, no mundo.
func ahead_of(unit: Node3D) -> Vector3:
	return -(unit.global_basis.orthonormalized() * Basis(Vector3.UP, body_yaw(unit.get_node("Body")))).z

## O passo de lado dos robôs de sempre.
func side_step(pilot: int, team: int, body: Node3D, data: Dictionary, step_vector: Vector3, speed: float, dt: float) -> void:
	# The pilots run sideways along their rail, facing the field: a side-step gait. Which
	# side of its own body it is heading to, and how hard, both eased so a tap on the stick
	# does not flick the whole robot.
	var right_of_body = Vector3(cos(body.rotation.y), 0, -sin(body.rotation.y))
	var heading: float = signf(step_vector.dot(right_of_body)) if speed > 0.3 else 0.0
	gait_side[pilot] = lerpf(gait_side[pilot], heading, minf(dt * 8.0, 1.0))
	gait_speed[pilot] = lerpf(gait_speed[pilot], clampf(speed / 3.2, 0.0, 1.0), minf(dt * 9.0, 1.0))
	var run: float = gait_speed[pilot]
	var side: float = gait_side[pilot]
	var still: float = 1.0 - run
	# Steps come quicker the faster it goes; standing, the cycle slows to a sway of weight.
	gait_phase[pilot] += dt * lerpf(1.6, 12.5, run)
	var phase: float = gait_phase[pilot]
	# The body: sinks into a runner's crouch, bounces once per step, leans into the run,
	# rocks side to side over the planted foot and twists its hips with the stride.
	var bounce = absf(cos(phase))
	body.position.y = bounce * 0.05 * run - 0.035 * run + (0.5 + 0.5 * sin(clock * 1.8 + team * 1.3)) * 0.01 * still
	var lean = -side * 0.12 * run + sin(phase) * 0.045 * run + sin(phase) * 0.02 * still
	body.rotation.z = lerpf(body.rotation.z, sin(clock * 16) * 0.09 if data.stun > 0 else lean, minf(dt * 10, 1))
	body.rotation.x = -0.06 * run
	body.rotation.y += sin(phase) * 0.09 * run
	# The legs, joint by joint: the lifting leg's hip swings out towards the run and forward,
	# its knee folds to carry the foot up and under; the planted leg pushes off with a softly
	# bent knee. Standing, the weight rolls from one foot to the other.
	var legs = [body.get_node("LegL"), body.get_node("LegR")]
	for i in range(2):
		var leg: Node3D = legs[i]
		if not leg.has_meta("rest"):
			leg.set_meta("rest", leg.position)
		var rest: Vector3 = leg.get_meta("rest")
		var own = phase + (PI if i == 1 else 0.0)
		var lift = maxf(0.0, sin(own))
		var plant = maxf(0.0, -sin(own))
		var out = -1.0 if i == 0 else 1.0
		leg.position = rest + Vector3(0, lift * 0.035 * run, 0)
		leg.rotation.z = (side * 0.16 + cos(own) * side * 0.2 + out * 0.05) * run + out * 0.03 * still
		leg.rotation.x = (lift * 0.55 - plant * 0.12 + 0.1) * run + plant * 0.05 * still
		leg.rotation.y = -body.rotation.y * 0.0 + sin(own) * 0.12 * run
		var knee: Node3D = leg.get_node_or_null("Knee")
		if knee != null:
			knee.rotation.x = -(lift * 1.05 + 0.18 + plant * 0.1) * run - (0.12 * plant) * still
		# The foot peels off: the heel rises and the toes bend as it lifts (toes-down while it
		# rises, flattening as it comes down), and stays flat on the ground when planted.
		var rising: float = 1.0 if cos(own) > 0.0 else 0.45
		Robots.pose_foot(body, leg, -0.75 * lift * rising * run, 0.8 * lift * rising * run)
	# The head keeps its eyes on the field (against the twist), looks the way it runs and
	# wobbles when stunned.
	var head: Node3D = body.get_node_or_null("Head")
	if head != null:
		head.rotation.y = sin(clock * 0.9 + team * 2.0) * 0.14 * still + side * 0.28 * run - sin(phase) * 0.07 * run + (sin(clock * 14.0) * 0.2 if data.stun > 0 else 0.0)
		head.rotation.x = sin(clock * 2.2 + team) * 0.03 + bounce * 0.05 * run
		head.rotation.z = -lean * 0.6
	# The arms swing against the legs, pumping harder the faster it runs; they hold the gun
	# too (its barrel rides in the forearm), so the swing stays small enough to keep it aimed.
	var arm: Node3D = body.get_node_or_null("Arm")
	if arm != null:
		arm.rotation.x = -sin(phase) * 0.35 * run - 0.1 * run + sin(clock * 2.2) * 0.04 * still
		arm.rotation.z = side * 0.2 * run + 0.05 * run

## O tiro dos robôs de sempre: o cano recua, os braços levantam-no e pousam-no.
func raise_gun(pilot: int, body: Node3D, recoil: float, age: float) -> void:
	var gun: Node3D = body.get_node("Gun")
	var arm: Node3D = body.get_node_or_null("Arm")
	var run: float = gait_speed[pilot]
	var side: float = gait_side[pilot]
	var phase: float = gait_phase[pilot]
	# The barrel slides back into its housing on each shot (Robots.carry_gun).
	gun.set_meta("kick", recoil * feel.get_value("fire_recoil_strength"))
	# Aim, fire, recover, aim: the arms bring the gun up level while it keeps firing, kick up
	# with each shot and settle back on the line; a second after the last shot they lower it
	# to a ready carry. The barrel rides in the forearm, so it is the arms that move.
	var ready_pose = smoothstep(0.9, 1.6, age)
	if arm != null:
		arm.rotation.x += recoil * 0.12 - ready_pose * 0.18 + sin(phase) * 0.03 * run * ready_pose
		arm.rotation.z += -side * 0.04 * run * ready_pose
	var kick = recoil * feel.get_value("fire_body_kick")
	# The robot stands on its own spot, centred on its ring and aim line. The rules fire
	# every round down that centre line; a fresh round leaves the muzzle and blends onto
	# it over LAUNCH_BLEND (see projectile_launch), so nothing has to shift the body aside.
	body.position.x = body.basis.z.x * kick
	body.position.z = body.basis.z.z * kick
	body.rotation.x += -recoil * 0.05

func recoil_curve(age: float) -> float:
	var peak = feel.get_value("fire_recoil_peak")
	var back = feel.get_value("fire_return_duration")
	if age < 0.016:
		return age / 0.016
	if age < peak:
		return 1.0
	var x = (age - peak) / back
	if x >= 1.4:
		return 0.0
	if x >= 1.0:
		# Settle: the overshoot eases back to rest.
		return -0.08 * (1.0 - (x - 1.0) / 0.4)
	return pow(1.0 - x, 3.0) - 0.08 * smoothstep(0.55, 1.0, x)

func advance_fx_clock(dt: float) -> void:
	if hitstop_left > 0.0:
		hitstop_left -= dt
		return
	var rate = 1.0
	if dilation_left > 0.0:
		dilation_left -= dt
		rate = dilation_rate
	fx_clock += dt * rate

func hitstop(seconds: float) -> void:
	# Effects hold still for a beat; projectiles, pilots and the rules never do.
	hitstop_left = maxf(hitstop_left, seconds)

func dilate(rate: float, seconds: float) -> void:
	dilation_rate = rate
	dilation_left = maxf(dilation_left, seconds)

func floor_mark(at: Vector2, size: float, style: int, color: Color, life: float, cells: float = 9.0) -> MeshInstance3D:
	# A mark of energy on the floor (see light_shapes.gd): the wave of a blast, frost, a seal, a web of lightning...
	# They cover a lot of screen, so only so many are lit at once: past that the oldest goes out.
	if not floor_marks or effects.size() >= effect_limit:
		return null
	var lit: Array = effects.filter(func(e): return e.has("mark") and e.ttl > 0.0)
	if lit.size() >= [4, 9, 14][quality_level]:
		lit[0].ttl = 0.0
	var node = Light.mark(self, Vector3(at.x, 0.05 + randf() * 0.012, at.y), Vector2(size, size), style, color, cells)
	effects.append({"node": node, "v": Vector3.ZERO, "ttl": life, "life": life, "gravity": false, "base": Vector3.ONE, "keep": true, "mark": node.material_override, "energy": []})
	return node

func landing(at: Vector2, size: float, color: Color, life: float) -> void:
	# Where something is about to land: a seal that turns on the floor. With the marks switched off the place is still
	# told, by one thin ring that closes in on it: that is something to dodge, and not a decoration.
	if floor_marks:
		floor_mark(at, size, Light.Mark.SEAL, color, life)
		return
	if effects.size() >= effect_limit:
		return
	var closing = Light.ring(self, Vector3(at.x, 0.09, at.y), size * 0.45, 0.06, Color(color.lightened(0.2), 0.95))
	effects.append({"node": closing, "v": Vector3.ZERO, "ttl": life, "life": life, "gravity": false, "base": Vector3.ONE})

func scorch(at: Vector2, size: float, color: Color, life: float) -> void:
	# What a blast leaves on the floor: cracks of light that cool down. Never a dark patch: a dark colour only says which light.
	var ember = Color.from_hsv(color.h, maxf(color.s, 0.75), 1.0) if color.v < 0.4 else color
	floor_mark(at, size * 1.25, Light.Mark.BURN, ember, life * 1.3, 11.0)

func burst(pos: Vector2, color: Color, debris: bool = true) -> void:
	# A hit: a hot star and a spray of sparks; when something breaks, chunks of it tumble
	# out in the arena's block colours and the colour that was struck.
	if fx == null:
		return
	var at = Vector3(pos.x, 0.45, pos.y)
	if debris:
		fx.debris(at, [theme.get("block_alt", CREAM), color, color.darkened(0.35)], 6, 3.4, 0.12, 0.95)
		fx.smoke(Vector3(pos.x, 0.25, pos.y), theme.get("frame", DARK).lerp(color, 0.25), 2, 0.35, 0.7, 0.2)
	fx.hit(at, color, 1.0 if debris else 0.8)

func explosion(pos: Vector2, radius: float) -> void:
	# The blast radius has to be readable at a glance: a wave on the floor that opens to its real
	# size under the fireball, sparks, embers, tumbling chunks and a hanging cloud.
	var tint: Color = Rules.power_color("blast")
	var ember := Color("ff7a24")
	if fx != null:
		fx.blast(Vector3(pos.x, 0.45, pos.y), ember, radius)
		fx.debris(Vector3(pos.x, 0.4, pos.y), [theme.get("block_alt", CREAM), tint, DARK], 10, 6.0, 0.14, 1.1)
	floor_mark(pos, radius * 2.7, Light.Mark.SHOCK, tint, 0.5)
	flash(Vector3(pos.x, 0.9, pos.y), ember, 6.5, 0.32, 8.0)
	scorch(pos, radius * 1.7, ember, 0.9)
	shake(0.16)

# --- the second shelf's effects --------------------------------------------------------------
const SHIELD = preload("res://shaders/fx_shield.gdshader")

# Adrenaline's shop colour is near white, which vanishes over a bright floor: its light in the
# arena is a hot red-pink instead.
const IMMUNE_GLOW = Color("ff3f72")

func deep(color: Color) -> Color:
	# The body colour of an effect: the shop's pale tints pushed to full saturation and a
	# touch darker, so rings and beams read over the bright floors instead of washing out.
	return Color.from_hsv(color.h, maxf(color.s, 0.82), minf(color.v, 0.92), color.a)

func shader_time() -> float:
	# The clock the shaders read as TIME (it rolls over every hour).
	return fmod(Time.get_ticks_msec() / 1000.0, 3600.0)

func shield_material(color: Color, cells: float, strength: float = 1.0) -> ShaderMaterial:
	var mat = ShaderMaterial.new()
	mat.shader = SHIELD
	mat.set_shader_parameter("thin", 0.0 if chase_seat == Seat.BEHIND else 1.0)
	mat.set_shader_parameter("tint", color)
	mat.set_shader_parameter("cells", cells)
	mat.set_shader_parameter("strength", strength)
	return mat

func link(parent: Node3D, a: Vector3, b: Vector3, radius: float, color: Color) -> MeshInstance3D:
	# A rod of light from one point to another in any direction.
	return Light.bar(parent, a, b, radius, color)

func lightning(a: Vector3, b: Vector3, color: Color, life: float, jag: float = 0.35, width: float = 0.06) -> void:
	# An arc of electricity between two points: it changes its path every few hundredths of a second, with a fork or two.
	lasers.stroke([a, b], width, color, life, jag)
	if quality_level > 0 and a.distance_to(b) > 1.2:
		var from = a.lerp(b, randf_range(0.3, 0.6))
		var out = Vector3(randf_range(-1, 1), randf_range(-0.2, 0.3), randf_range(-1, 1)).normalized()
		lasers.stroke([from, from + ((b - a).normalized() + out).normalized() * a.distance_to(b) * 0.35], width * 0.55, color, life * 0.8, jag * 0.7)

## A bolt between the towers, for the thunder one hears on the roof in the storm: far from the court, beside the scoreboard
## and gone at once.
func far_lightning() -> void:
	var foot := Vector3(randf_range(5.5, 9.0) * (1.0 if randf() < 0.5 else -1.0), -1.5, randf_range(-21.0, -18.5))
	var top := foot + Vector3(randf_range(-2.0, 2.0), 11.0, -1.0)
	for beat in 2:
		schedule(beat * 0.12, func():
			lightning(top, foot, Color("cfe0ff"), 0.20 + 0.10 * beat, 0.5, 0.17)
			if fx != null:
				fx.glow(top.lerp(foot, 0.6), Color("7f9cff"), 7.0 - 2.0 * beat, 0.22, 1.2))

func sniper_fire(team: int) -> void:
	# (`team`: the pilot that fired - a 3 v 3 wingman passes its own index.)
	# The marksman's shot: a flare off the muzzle, sonic rings punched in the air one after the other, a
	# kick of smoke, and the line of the shot burnt into the air the whole way across the court.
	if not is_instance_valid(units[team]):
		return
	var color = deep(Rules.power_color("sniper"))
	var body: Node3D = units[team].get_node("Body")
	var muzzle: Vector3 = to_global(on_centre_line(units[team], to_local(body.get_node("Gun/Flash").global_position)))
	var ahead: Vector3 = ahead_of(units[team])
	if fx != null:
		fx.star(muzzle, Color("fffbe0"), 3.4, 0.26)
		fx.glow(muzzle, color, 2.4, 0.26, 1.6)
		fx.fire(muzzle + ahead * 0.3, color, 3, 0.7, 0.3, 0.12, 2.0)
		fx.sparks(muzzle, color.lightened(0.2), 20, 13.0, 0.12, 0.32, ahead, 16.0, 0.0)
		fx.smoke(muzzle + ahead * 0.3, Color("d8d4c8"), 4, 0.35, 0.8, 0.12, 0.35)
	for k in range(3):
		if effects.size() >= effect_limit:
			break
		var boom = Light.ring(self, muzzle + ahead * (0.5 + k * 0.9), 0.5, 0.05, Color(color, 0.95 - k * 0.2))
		boom.look_at_from_position(boom.position, boom.position + ahead * 2.0 + Vector3(0.001, 0, 0), Vector3.UP)
		boom.rotate_object_local(Vector3.RIGHT, PI * 0.5)
		effects.append({"node": boom, "v": ahead * (4.0 - k), "ttl": 0.34 + k * 0.05, "life": 0.34 + k * 0.05, "gravity": false, "base": Vector3.ONE * (2.0 - k * 0.45), "grow": true, "tint": color})
	var reach = muzzle + Vector3(ahead.x, 0, ahead.z).normalized() * 16.0
	lasers.stroke([muzzle, reach], 0.10, color, 0.45)
	lasers.stroke([muzzle, reach], 0.035, Color("fffbe0"), 0.3, 0.16)
	if fx != null:
		for k in range(14):
			fx.emit("spark", muzzle.lerp(reach, k / 14.0), Vector3(randf_range(-1.4, 1.4), randf_range(0.5, 2.4), randf_range(-1.4, 1.4)), color.lightened(0.2), 0.11, 0.02, 0.5, 2.0, 1.0, 0.1)
	flash(muzzle, color, 5.0, 0.2, 7.0)
	shake(0.22)

func sniper_hit(at: Vector2, heading: Vector2) -> void:
	# Where the marksman's round lands: a piercing white star, sparks thrown on through and a
	# wave punched into the floor.
	var color = deep(Rules.power_color("sniper"))
	var p = Vector3(at.x, 0.55, at.y)
	var through = Vector3(heading.x, 0.15, heading.y).normalized()
	if fx != null:
		fx.star(p, Color("fffbe0"), 3.2, 0.3)
		fx.fire(p, color, 5, 1.0, 0.36, 0.25, 1.6)
		fx.sparks(p, color.lightened(0.1), 26, 12.0, 0.13, 0.4, through, 38.0)
	floor_mark(at, 3.4, Light.Mark.SHOCK, color, 0.42)
	flash(p, color, 5.0, 0.2, 6.0)

func cluster_flash(at: Vector2) -> void:
	# The shell bursts: a fireball with a white heart, a wave opening on the floor, chunks,
	# smoke and glowing cracks; the shards fly out on their own trails.
	var color = deep(Rules.power_color("cluster"))
	var p = Vector3(at.x, 0.5, at.y)
	if fx != null:
		fx.blast(p, color, 1.35)
		fx.debris(p, [DARK, color, color.darkened(0.3)], 10, 6.5, 0.1, 1.0)
	floor_mark(at, 4.4, Light.Mark.SHOCK, color, 0.5)
	flash(p, color, 6.0, 0.3, 8.0)
	scorch(at, 2.4, color, 0.9)
	shake(0.24)

func drain_beam(from: Vector2, to: Vector2, interrupted: bool) -> void:
	# Violet power ripped out of the rival along a sagging arc of light and poured into the
	# thief: a whirl closing under the rival, a seal opening under you, two strands of energy
	# winding round each other between the two and motes running along them.
	var color = deep(Rules.power_color("drain"))
	var pale = Color("f3e6ff")
	var a = Vector3(from.x, 1.0, from.y)
	var b = Vector3(to.x, 1.0, to.y)
	var lift = Vector3(0, 2.6, 0)
	var arc: Array = []
	for k in range(13):
		var t = k / 12.0
		arc.append(a.lerp(b, t) + lift * 4.0 * t * (1.0 - t))
	lasers.stroke(arc, 0.15, color, 0.95)
	for strand in range(2):
		var twist: Array = []
		for k in range(29):
			var t = k / 28.0
			var turn = t * TAU * 3.5 + strand * PI
			twist.append(a.lerp(b, t) + lift * 4.0 * t * (1.0 - t) + Vector3(cos(turn), sin(turn), 0) * 0.42 * sin(t * PI))
		lasers.stroke(twist, 0.045, color.lightened(0.3), 0.85)
	lasers.stroke([arc[0], arc[4], arc[8], arc[12]], 0.04, pale, 0.7, 0.30)
	floor_mark(from, 4.2, Light.Mark.VORTEX, color, 1.0)
	floor_mark(to, 3.2, Light.Mark.SEAL, color, 0.8)
	if effects.size() + 2 < effect_limit:
		var out = Light.ball(self, a, 1.5, Color(color, 0.95))
		effects.append({"node": out, "v": Vector3.ZERO, "ttl": 0.7, "life": 0.7, "gravity": false, "base": out.scale})
		var gain = Light.ball(self, b, 0.4, Color(color, 0.95))
		effects.append({"node": gain, "v": Vector3.ZERO, "ttl": 0.9, "life": 0.9, "gravity": false, "base": Vector3.ONE * 3.6, "grow": true, "tint": color})
	if fx != null:
		for k in range(12):
			var along = (arc[k + 1] - arc[k]) * 10.0
			fx.emit("glow", arc[k], along, Color(color.lightened(0.2), 0.95), 0.55, 0.08, 0.55)
			fx.emit("spark", arc[k], along * 0.8 + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)), pale, 0.12, 0.03, 0.45, 0.0, 1.5, 0.1)
		fx.embers(a, color, 18, 2.8, 0.2, 0.8, Vector3.UP, 120.0, 1.0)
		fx.star(b, pale, 2.4, 0.4)
	flash(b, color, 5.0, 0.45, 8.0)
	if interrupted:
		# The rival's ultimate breaks in its hands: a white shatter, shards of its own light
		# and a heavier shake - the moment to be proud of.
		if fx != null:
			fx.star(a, Color("ffffff"), 4.2, 0.36)
			fx.fire(a, color, 7, 1.5, 0.5, 0.4, 2.4)
			fx.sparks(a, Color("ffffff"), 34, 11.0, 0.14, 0.55, Vector3.UP, 180.0)
			fx.debris(a, [color, pale, Color("ffffff")], 14, 6.0, 0.08, 0.9)
		floor_mark(from, 8.0, Light.Mark.SHOCK, color, 0.6)
		flash(a, Color("ffffff"), 8.0, 0.35, 10.0)
		shake(0.45)

func emp_flash(at: Vector2) -> void:
	# An electromagnetic storm over the rival: a web of lightning crawling out across the floor,
	# a wave under it, arcs jumping to the wall behind, and a cage of light that clamps down.
	var color = deep(Rules.power_color("emp"))
	var pale = Color("e6f0ff")
	var centre = Vector3(at.x, 0.7, at.y)
	floor_mark(at, 10.5, Light.Mark.WEB, color, 1.0, 12.0)
	floor_mark(at, 11.5, Light.Mark.SHOCK, color, 0.55)
	schedule(0.16, func(): floor_mark(at, 8.0, Light.Mark.SHOCK, pale, 0.45))
	for k in range(3):
		schedule(k * 0.1, func():
			if effects.size() < effect_limit:
				var ring = Light.ring(self, Vector3(at.x, 0.2 + k * 0.4, at.y), 1.0, 0.035, Color(color, 0.95))
				effects.append({"node": ring, "v": Vector3.ZERO, "ttl": 0.5, "life": 0.5, "gravity": false, "base": Vector3.ONE * (5.2 - k), "grow": true, "tint": color}))
	# Arcs from the rival to the bricks behind it.
	var targets: Array = []
	for i in range(brick_nodes.size()):
		var node: Node3D = brick_nodes[i]
		if node.visible and signf(node.position.z) == signf(at.y) and i % 5 == 0:
			targets.append(node.position + Vector3(0, 0.4, 0))
	for k in range(mini(targets.size(), 7)):
		var to: Vector3 = targets[k]
		schedule(randf_range(0.0, 0.35), func(): lightning(centre, to, color, 0.4, 0.38, 0.075))
		if fx != null:
			fx.star(to, pale, 1.0, 0.3)
			fx.sparks(to, color.lightened(0.2), 7, 5.0, 0.1, 0.4, Vector3.UP, 120.0)
			fx.smoke(to, Color("8a93a8"), 2, 0.25, 0.8, 0.1, 0.4)
	# A cage of electric lattice clamps down over the rival for a moment.
	if effects.size() < effect_limit:
		var cage = MeshInstance3D.new()
		var ball = SphereMesh.new()
		ball.radial_segments = 32
		ball.rings = 16
		cage.mesh = ball
		cage.material_override = shield_material(color, 7.0, 1.3)
		cage.position = Vector3(at.x, 0.2, at.y)
		cage.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(cage)
		effects.append({"node": cage, "v": Vector3.ZERO, "ttl": 0.8, "life": 0.8, "gravity": false, "base": Vector3(4.2, 3.0, 4.2), "grow": true, "tint": color, "shield": 1.3})
	for k in range(6):
		var angle = k * TAU / 6.0 + randf_range(-0.3, 0.3)
		var tip = Vector3(at.x, 0.12, at.y) + Vector3(cos(angle), 0, sin(angle)) * randf_range(2.6, 4.2)
		schedule(k * 0.04, func(): lightning(centre, tip, color, 0.36, 0.34, 0.07))
	if fx != null:
		fx.star(centre, Color("ffffff"), 4.6, 0.34)
		fx.fire(centre, color, 6, 1.5, 0.45, 0.4, 2.0)
		fx.sparks(centre, pale, 40, 12.0, 0.14, 0.55, Vector3.UP, 180.0)
	flash(centre, color, 8.0, 0.5, 12.0)
	shake(0.4)

func mortar_shell(from: Vector2, target: Vector2, flight: float) -> void:
	# The launch: a blast of smoke and flame straight up; the shell climbs trailing fire and
	# comes down on a seal that turns on the floor while a ring closes on it.
	var color = deep(Rules.power_color("mortar"))
	var start = Vector3(from.x, 1.0, from.y)
	var end = Vector3(target.x, 0.3, target.y)
	if fx != null:
		fx.muzzle(start, Vector3.UP, color, 0.2, 14, 1.4)
		fx.fire(start, color, 5, 0.8, 0.4, 0.2, 2.2)
		fx.smoke(start, Color("cfc8bb"), 6, 0.45, 1.2, 0.2, 0.9)
	flash(start, color, 4.0, 0.25, 7.0)
	shake(0.15)
	if effects.size() + 3 >= effect_limit:
		return
	# The effects pull down at 6 units/s^2 when they have gravity: pick the launch to land.
	var velocity = (end - start) / flight
	velocity.y += 0.5 * 6.0 * flight
	var shell = Node3D.new()
	add_child(shell)
	shell.position = start
	sphere(shell, Vector3.ZERO, Vector3(0.46, 0.46, 0.62), Color("2d2a2e"))
	Light.ball(shell, Vector3.ZERO, 0.95, Color(color, 0.9))
	effects.append({"node": shell, "v": velocity, "ttl": flight, "life": flight, "gravity": true, "base": Vector3.ONE, "keep": true, "trail": color})
	floor_mark(target, Rules.MORTAR_RADIUS * 3.0, Light.Mark.SEAL, color, flight * 1.04)
	var closing = Light.ring(self, Vector3(target.x, 0.09, target.y), Rules.MORTAR_RADIUS * 2.4, 0.055, Color(color.lightened(0.2), 0.95))
	effects.append({"node": closing, "v": Vector3.ZERO, "ttl": flight, "life": flight, "gravity": false, "base": Vector3.ONE})

func mortar_impact(at: Vector2, radius: float) -> void:
	# A heavy landing: fireball, a column of smoke, a shockwave across the floor, flying
	# chunks of wall and cracks that glow for a while.
	var color = deep(Rules.power_color("mortar"))
	var p = Vector3(at.x, 0.4, at.y)
	explosion(at, radius)
	if fx != null:
		fx.fire(p + Vector3(0, 0.6, 0), color, 7, radius * 1.5, 0.75, radius * 0.5, 2.6)
		fx.star(p, Color("fff4d6"), 4.2, 0.3)
		fx.smoke(p + Vector3(0, 0.8, 0), Color("4a4440"), 8, 0.8, 1.8, 0.5, 1.6)
		fx.debris(p, [theme.get("block_alt", CREAM), DARK, color], 14, 8.0, 0.14, 1.3)
		fx.embers(p, color, 18, 5.0, 0.18, 1.1, Vector3.UP, 70.0, -4.0)
	floor_mark(at, radius * 5.6, Light.Mark.SHOCK, color, 0.6)
	flash(p + Vector3(0, 0.5, 0), color, 9.0, 0.4, 11.0)
	scorch(at, radius * 2.6, color, 1.8)
	shake(0.4)

func absorb_flash(at: Vector2, team: int) -> void:
	# The sponge swallows a round: an implosion where it struck, golden motes flying to its
	# pilot, a +1 floating up.
	var color = deep(Rules.power_color("sponge"))
	var p = Vector3(at.x, 0.45, at.y)
	if effects.size() < effect_limit:
		var gulp = Light.ring(self, p, 0.62, 0.06, Color(color, 0.95))
		effects.append({"node": gulp, "v": Vector3.ZERO, "ttl": 0.34, "life": 0.34, "gravity": false, "base": Vector3.ONE * 1.8})
	if fx != null:
		var home = units[team].position + Vector3(0, 1.0, 0) if is_instance_valid(units[team]) else p
		for k in range(8):
			var jitter = Vector3(randf_range(-0.3, 0.3), randf_range(0, 0.4), randf_range(-0.3, 0.3))
			fx.emit("glow", p + jitter, (home - p) * randf_range(1.2, 1.7), Color(color, 0.95), 0.42, 0.08, 0.6, 0.0, 0.5)
		fx.star(p, Color("fff6d0"), 1.7, 0.2)
	gain_mark(at, 1, color)

func immune_flash(at: Vector2, cleansed: bool) -> void:
	# A column of hot light over the pilot out of a seal on the floor; if frost was on it, the ice shatters off.
	var color = IMMUNE_GLOW
	var p = Vector3(at.x, 0.9, at.y)
	floor_mark(at, 3.6, Light.Mark.SEAL, color, 0.9)
	if effects.size() < effect_limit:
		var column = Light.rod(self, Vector3(at.x, 2.4, at.y), 0.42, 4.8, Color(color, 0.95))
		column.material_override.set_shader_parameter("taper", 1.0)
		column.material_override.set_shader_parameter("coil", 0.5)
		effects.append({"node": column, "v": Vector3.ZERO, "ttl": 0.6, "life": 0.6, "gravity": false, "base": Vector3.ONE, "keep": true})
	if fx != null:
		fx.star(p, Color("ffffff"), 3.4, 0.4)
		fx.embers(Vector3(at.x, 0.1, at.y), Color("ffb3c6"), 24, 3.6, 0.2, 1.0, Vector3.UP, 30.0, 1.0)
		if cleansed:
			fx.debris(p, [deep(Rules.power_color("freeze")), Color("f2fdff"), Color("dff4ff")], 16, 5.0, 0.1, 1.0)
	flash(p, color, 6.0, 0.45, 8.0)

func immune_block(team: int, at: Vector2) -> void:
	# Something tried to put an immune pilot down: the bubble flares where it was struck.
	var color = IMMUNE_GLOW
	var bubble: MeshInstance3D = power_nodes[team].get_node("Immune/Bubble")
	bubble.get_parent().set_meta("flare", 1.0)
	bubble.material_override.set_shader_parameter("ripple_at", Vector3(at.x, 1.0, at.y))
	bubble.material_override.set_shader_parameter("ripple_time", shader_time())
	if fx != null:
		fx.star(Vector3(at.x, 1.0, at.y), Color("ffffff"), 1.4, 0.2)
		fx.sparks(Vector3(at.x, 1.0, at.y), color, 16, 5.0, 0.12, 0.35, Vector3.UP, 180.0)

func dome_ripple(team: int, at: Vector2) -> void:
	# An ultimate strikes the dome and the lattice ripples out from the blow.
	var shell: MeshInstance3D = power_nodes[team].get_node("Dome/Shell")
	shell.material_override.set_shader_parameter("ripple_at", Vector3(at.x, 1.2, at.y))
	shell.material_override.set_shader_parameter("ripple_time", shader_time())
	if fx != null:
		fx.star(Vector3(at.x, 1.6, at.y), Color("ffffff"), 1.2, 0.2)
		fx.sparks(Vector3(at.x, 1.6, at.y), deep(Rules.power_color("dome")), 10, 4.0, 0.1, 0.35, Vector3.UP, 160.0)

func ricochet_spark(at: Vector2, heading: Vector2) -> void:
	# The ricochet round kisses a surface: a teal star, a wave on the floor and a spray of lightning thrown off it.
	var color = deep(Rules.power_color("ricochet"))
	var p = Vector3(at.x, 0.55, at.y)
	if fx != null:
		fx.star(p, Color("d8fff2"), 2.0, 0.2)
		fx.sparks(p, color, 12, 8.0, 0.1, 0.3, Vector3(heading.x, 0.2, heading.y), 60.0)
	floor_mark(at, 1.9, Light.Mark.SHOCK, color, 0.3)
	for k in range(2):
		var way = heading.rotated(randf_range(-1.2, 1.2))
		lasers.stroke([p, p + Vector3(way.x, randf_range(-0.1, 0.4), way.y) * randf_range(0.7, 1.3)], 0.035, color, 0.22, 0.16)

func cast_pilot(at: Vector2, pilot: int = -1) -> int:
	if pilot >= 0 and pilot < units.size(): return pilot
	var nearest = -1
	var distance = INF
	for index in range(units.size()):
		var unit: Node3D = units[index]
		if not unit.visible: continue
		var gap = Vector2(unit.position.x, unit.position.z).distance_squared_to(at)
		if gap < distance:
			nearest = index
			distance = gap
	return nearest

func cast_origin(at: Vector2, pilot: int = -1) -> Vector3:
	var index = cast_pilot(at, pilot)
	if index < 0: return Vector3(at.x, 0.8, at.y)
	var unit: Node3D = units[index]
	var hull: MeshInstance3D = unit.get_node_or_null("Body/Robot_paint")
	var center: Vector3
	if hull != null and hull.mesh != null:
		center = to_local(hull.to_global(hull.mesh.get_aabb().get_center()))
	else:
		center = to_local(unit.get_node("Body").to_global(Vector3(0, 0.8, 0)))
	# Gameplay events can arrive a frame before the rendered pilot moves. Retain
	# the animated hull offset but anchor it to the event's actual pilot position.
	return Vector3(at.x, unit.position.y, at.y) + center - unit.position

func power_flash(pos: Vector2, id: String, pilot: int = -1) -> void:
	# A power going off: a seal of light turning on the floor under the pilot, in its colour; defensive
	# powers lift a column of embers, attacks throw sparks outwards.
	var color = Rules.power_color(id)
	var origin = cast_origin(pos, pilot)
	floor_mark(pos, 2.9, Light.Mark.SEAL, deep(color), 0.62)
	if fx != null:
		var defense = id in ["weld", "rebuild", "mirror", "walls", "bloom", "plating", "dome", "echo", "sponge", "immune"]
		fx.ring(Vector3(pos.x, 0.07, pos.y), color, 1.1, 0.45)
		fx.glow(origin, color, 1.6, 0.35)
		fx.star(origin, color.lightened(0.4), 1.5, 0.22)
		if defense:
			fx.embers(origin, color, 14, 1.8, 0.24, 0.8, Vector3.UP, 25.0, 1.5)
		else:
			fx.sparks(origin, color, 14, 8.0, 0.12, 0.4, Vector3.UP, 100.0)

func laser_beam(from: Vector2, heading: Vector2, team: int, drone: bool = false) -> void:
	# Each bite sparks at the muzzle; the beam itself is drawn every frame below.
	var muzzle: Vector3 = looks.barrel(team) if drone else muzzle_of(casters[team] if team < casters.size() else team)
	burst(Vector2(muzzle.x, muzzle.z) + heading * 0.2, Rules.power_color("laser"), false)

func muzzle_of(team: int) -> Vector3:
	# Where the pilot's weapon actually points from, so a beam leaves the barrel. (`team` is
	# a pilot index: the leaders are 0 and 1.)
	var unit: Node3D = units[team]
	var flash_node: Node3D = unit.get_node_or_null("Body/Gun/Flash")
	if flash_node == null:
		return unit.position + Vector3(0, 0.7, 0)
	return on_centre_line(unit, to_local(flash_node.global_position))

func on_centre_line(unit: Node3D, point: Vector3) -> Vector3:
	# A point by the gun brought onto the pilot's own line of fire: same height, same distance
	# ahead, none of the gun's offset to the side - beams and blasts leave straight ahead of
	# the robot instead of from its flank.
	var body: Node3D = unit.get_node_or_null("Body")
	var facing: Vector3 = ahead_of(unit) if body != null else -unit.global_basis.z
	var ahead = Vector3(facing.x, 0, facing.z).normalized()
	var rel: Vector3 = point - unit.position
	if ahead == Vector3.ZERO:
		return unit.position + Vector3(0, rel.y, 0)
	if ShotForms.blade(form_of(units.find(unit))):
		# The end of a blade goes all over the place while it cuts: what leaves it does so from in front of the chest.
		return unit.position + ahead * maxf(rel.dot(ahead), 0.9) + Vector3(0, clampf(rel.y, 0.75, 1.35), 0)
	return unit.position + ahead * rel.dot(ahead) + Vector3(0, rel.y, 0)

func sun_ray(from: Vector2, heading: Vector2, half_width: float) -> void:
	# The beam itself is a standing node (see update_power_effects); this is the discharge:
	# a shock ring at the muzzle, embers thrown down the barrel and a scorched floor.
	var color = Rules.power_color("sun_ray")
	var hot = Color("fff4d2")
	var origin = Vector3(from.x, 0.62, from.y)
	var direction = Vector3(heading.x, 0, heading.y)
	if effects.size() + 3 < effect_limit:
		var ring = torus(self, origin + direction * 0.8, half_width * 1.1, 0.08, Color(hot, 0.95), true)
		ring.rotation.y = -heading.angle()
		ring.rotation.z = PI * 0.5
		effects.append({"node": ring, "v": direction * 9.0, "ttl": 0.45, "life": 0.45, "gravity": false, "base": Vector3.ONE * 1.4, "grow": true, "tint": color})
	emitter(origin + direction * 1.2, hot, 26, 0.5, 9.0, 26.0, 0.26, -2.0, direction)
	emitter(origin + direction * 0.4, color, 18, 0.7, 3.4, 70.0, 0.36, -1.0, Vector3.UP)
	dust(origin + direction * 2.0, Color("e2c49a"), 9, 1.2, 1.6, 0.8)
	flash(origin + direction * 1.5, color, 7.0, 0.35, 11.0)
	shake(0.55)
	# Embers and scorch marks the length of the band, so the floor remembers it.
	for step in range(6):
		var along = from + heading * (2.4 + step * 2.4)
		if not Rules.point_inside(walls, along):
			break
		scorch(along, half_width * 1.5, Color("ff8a1e"), 0.9)
		if step % 2 == 0:
			emitter(Vector3(along.x, 0.3, along.y), color, 10, 0.55, 4.5, 60.0, 0.3, -6.0, Vector3.UP)

## A ÓRBITA nova abre o mapa do céu sobre o campo do rival, de onde caem os meteoros, e o anel dela dispara a girar.
func open_sky(team: int, pilot: int) -> void:
	if not Robots.use_new("orbita_novo"):
		return
	var side := -1.0 if team == 0 else 1.0
	StarChart.open(self, Vector3(0, 1.3, side * Rules.HALF_LENGTH * 0.5), Rules.HALF_WIDTH * 0.74, Rules.METEOR_SECONDS + 0.45)
	if pilot >= 0 and pilot < units.size():
		whirl_ring(units[pilot])

static func whirl_ring(robot: Node) -> void:
	if robot == null or not is_instance_valid(robot):
		return
	var ring: Node = robot.find_child("RRing", true, false)
	if ring != null and ring.has_method("whirl"):
		ring.whirl(12.0, 1.6)

## A TROVOADA do FAÍSCA novo: os tambores dele acendem-se um a um enquanto ela carrega, e cada raio é uma batida.
var rolling := {}      # o robô de cada equipa cujos tambores estão acesos

func roll_drums(team: int, robot: Node, wind: float) -> void:
	if wind > 0.0:
		rolling[team] = robot
	elif rolling.has(team):
		robot = rolling[team]
		rolling.erase(team)
	else:
		return
	if robot != null and is_instance_valid(robot):
		Floater.roll(robot, wind)

## As asas do HÉLIO novo abrem-se enquanto a ultimate dele carrega e dispara; as lâminas do ECLIPSE novo fazem-se coroa,
## e com a singularidade aberta na arena (`thrown`) já não a tem na garra.
var winged := {}       # o robô de cada equipa com as asas abertas
var thrown := {}       # e se já largou a singularidade
var summoner := {}     # o último de cada equipa que as abriu (a onda de choque sai dele)

func spread_wings(team: int, robot: Node, on: bool, out: bool = false) -> void:
	if winged.get(team) == (robot if on else null):
		if on and thrown.get(team, false) != out:
			thrown[team] = out
			Shards.summon(robot, Shards.THROWN if out else Shards.CALLED)
		return
	if winged.get(team) != null and is_instance_valid(winged[team]):
		Wings.spread(winged[team], false)
		Shards.summon(winged[team], Shards.REST)
	winged[team] = robot if on else null
	thrown[team] = out
	if on:
		summoner[team] = robot
		Wings.spread(robot, true)
		Shards.summon(robot, Shards.THROWN if out else Shards.CALLED)

## A singularidade do ECLIPSE novo é a anomalia do mapa: violeta, sem o ouro da de sempre; a do RUBRO é cor de sangue.
func tint_vortex(vortex: Node3D, robot: Node) -> void:
	var tone: String = Shards.tone_of(robot).to_html(false) if Shards.of(robot) != null else ""
	if String(vortex.get_meta("tone", "")) == tone:
		return
	vortex.set_meta("tone", tone)
	var void_color := Color(tone) if tone != "" else Color.WHITE
	var tones := {"Rim": void_color.lerp(Color.WHITE, 0.62), "Halo": Color(void_color, 0.85)}
	for i in range(4):
		tones["Lance%d" % i] = void_color.lerp(Color.WHITE, 0.32)
		tones["Disc/Ring%d" % i] = Color(void_color, 0.95 - i * 0.12)
	for path in tones:
		var node: Node = vortex.get_node_or_null(path)
		if node == null:
			continue
		for piece in [node] + node.get_children():
			if not (piece is MeshInstance3D) or not Light.is_light(piece.material_override):
				continue
			var mat: ShaderMaterial = piece.material_override
			if not piece.has_meta("own"):
				piece.set_meta("own", Color(mat.get_shader_parameter("tint"), mat.get_shader_parameter("strength")))
			var color: Color = tones[path] if tone != "" else piece.get_meta("own")
			mat.set_shader_parameter("tint", Color(color, 1.0))
			mat.set_shader_parameter("strength", color.a)

func beat_drum(rules, team: int) -> void:
	var pilot := int(rules.caster[team])
	if pilot >= 0 and pilot < units.size():
		Floater.beat(units[pilot])

func meteor_fall(at: Vector2, radius: float, warm: bool) -> void:
	# A rock wrapped in fire comes down at an angle, cracks the floor and throws dust.
	var color = Color("ffb23c") if warm else Color("a673ff")
	var hot = Color("fff0cf") if warm else Color("e8d9ff")
	if effects.size() + 5 >= effect_limit:
		return
	var lean = Vector3(-1.6, 0, -1.1) * (1.0 if warm else -1.0)
	var start = Vector3(at.x, 0.2, at.y) - lean * 4.2 + Vector3(0, 9.4, 0)
	var fall = 0.34
	# The rock: a stone core in a shell of fire, tumbling as it comes.
	var rock = Node3D.new()
	add_child(rock)
	rock.position = start
	# The rock is the Blender kit's (fx_meteor): dark stone with glowing veins.
	var stone = Node3D.new()
	rock.add_child(stone)
	stone.scale = Vector3.ONE * radius * 1.9
	Robots.prop(self, stone, "fx_meteor:" + str(warm), ["fx_meteor"], {"shell": Color("3b3438") if warm else Color("342f45"), "glow": color, "dark": Color("1e1a22"), "wear": 0.6})
	Light.ball(rock, Vector3.ZERO, radius * 3.0, Color(color, 0.95))
	# The floor lights up while the rock is on its way: you see where it lands.
	landing(at, radius * 5.4, color, fall * 1.1)
	var velocity = (Vector3(at.x, 0.2, at.y) - start) / fall
	effects.append({"node": rock, "v": velocity, "ttl": fall, "life": fall, "gravity": false, "base": Vector3.ONE, "keep": true, "spin": true, "trail": color, "blaze": radius})
	# The streak it burns across the sky.
	lasers.stroke([start, Vector3(at.x, 0.3, at.y)], radius * 0.34, color, fall + 0.22)
	# The dust, the light and the crater belong to the landing, not to the launch.
	schedule(fall, func(): meteor_impact(at, radius, color, hot))

func meteor_impact(at: Vector2, radius: float, color: Color, hot: Color) -> void:
	var p = Vector3(at.x, 0.45, at.y)
	scorch(at, radius * 4.4, color, 1.5)
	floor_mark(at, radius * 9.0, Light.Mark.SHOCK, color, 0.5)
	if fx != null:
		fx.blast(p, color, radius * 2.7)
		fx.debris(p, [Color("3b3438"), Color("5a5060"), color], 8, 7.0, 0.14, 1.1)
	emitter(Vector3(at.x, 0.2, at.y), hot, 18, 0.55, 8.0, 74.0, 0.14, -9.0, Vector3.UP)
	dust(Vector3(at.x, 0.4, at.y), Color("cbbfae"), 7, 1.1, 1.6, 0.75)
	flash(Vector3(at.x, 0.9, at.y), color, 7.5, 0.35, 8.0)
	shake(0.32)

# Rockets in flight (Salvo's missiles, Magnus's bazooka round): a kit model flown along a
# curve, trailing fire and smoke. {node, from, apex, to, t, life, fire, big}
var flights: Array = []

func fly(node: Node3D, from: Vector3, apex: Vector3, to: Vector3, life: float, fire: Color, big: bool) -> void:
	node.position = from
	flights.append({"node": node, "from": from, "apex": apex, "to": to, "t": 0.0, "life": maxf(life, 0.05), "fire": fire, "big": big})

func fire_tail(from: Vector3, to: Vector3, color: Color, size: float, life: float) -> void:
	# The fire behind something that flies: tongues close enough to melt into one another, however fast it goes.
	var gap := from.distance_to(to)
	var count := clampi(int(ceil(gap / maxf(size * 0.34, 0.12))), 1, 5 if quality_level > 1 else 2)
	for k in count:
		var at := from.lerp(to, (k + randf()) / count) + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * size * 0.12
		fx.emit("fire", at, Vector3(randf_range(-0.5, 0.5), randf_range(0.1, 0.7), randf_range(-0.5, 0.5)), Color(color, randf_range(0.65, 1.0)), size * randf_range(0.7, 1.05), size * 0.45, life * randf_range(0.6, 1.1), 0.0, 2.0, 0.0, 0.3, randf_range(-3.0, 3.0))

func flight_point(f: Dictionary, k: float) -> Vector3:
	var a: Vector3 = f.from.lerp(f.apex, k)
	var b: Vector3 = f.apex.lerp(f.to, k)
	return a.lerp(b, k)

func step_flights(dt: float) -> void:
	for i in range(flights.size() - 1, -1, -1):
		var f: Dictionary = flights[i]
		f.t += dt
		var k = clampf(f.t / f.life, 0.0, 1.0)
		var node: Node3D = f.node
		if not is_instance_valid(node):
			flights.remove_at(i)
			continue
		var here = flight_point(f, k)
		var ahead = flight_point(f, minf(k + 0.04, 1.0))
		node.position = here
		if ahead.distance_to(here) > 0.001:
			node.look_at(ahead, Vector3.UP if absf((ahead - here).normalized().y) < 0.98 else Vector3.RIGHT)
		if fx != null:
			# Fire out of the nozzle and a trail of smoke that hangs behind.
			var back = -(ahead - here).normalized()
			var nozzle = here + back * (0.62 if f.big else 0.42)
			fire_tail(f.get("behind", nozzle), nozzle, f.fire, 0.95 if f.big else 0.62, 0.32)
			f["behind"] = nozzle
			fx.emit("glow", nozzle, back * 1.2, Color("ffe9b0", 0.95), 0.7 if f.big else 0.45, 0.1, 0.12)
			fx.emit("spark", nozzle, back * 3.0 + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)), f.fire.lightened(0.2), 0.1, 0.02, 0.35, -2.0, 1.0, 0.1)
			if Engine.get_process_frames() % 2 == 0:
				fx.smoke(nozzle, Color("5d5752"), 1, 0.55 if f.big else 0.4, 1.3, 0.05, 0.5)
		if k >= 1.0:
			node.queue_free()
			flights.remove_at(i)

func rocket_paint(team: int) -> Dictionary:
	var paint = Robots.colors(int(unit_skins[team]), CYAN if team == 0 else CORAL)
	paint["wear"] = 0.3
	return paint

func missile_launch(team: int, at: Vector2, seconds: float) -> void:
	# Out of Salvo's shoulder pod, up in an arc and down on the wall. The pod opens for the volley
	# (lid up, rack raised) and shuts a moment after the last missile has left.
	var body: Node3D = units[casters[team]].get_node("Body")
	Robots.open_pod(body)
	var from: Vector3 = body.global_transform * (body.get_meta("pod_mouth", Vector3(0.5, 1.55, -0.3)) as Vector3)
	var to = Vector3(at.x, 0.3, at.y)
	var apex = from.lerp(to, 0.45) + Vector3.UP * 4.5
	var missile = Node3D.new()
	add_child(missile)
	Robots.prop(self, missile, "fx_missile", ["fx_missile"], rocket_paint(team))
	missile.scale = Vector3.ONE * 1.5
	fly(missile, from, apex, to, seconds, Color("ff8a2a"), false)
	if fx != null:
		fx.star(from, Color("fff0c8"), 2.6, 0.26)
		fx.fire(from, Color("ff8a2a"), 5, 0.9, 0.42, 0.2, 2.0)
	emitter(from, Color("ffcf7a"), 10, 0.35, 5.0, 40.0, 0.16, -2.0, Vector3.UP)
	dust(from, Color("8a8580"), 5, 0.9, 1.0, 0.6)
	flash(from, Color("ff9a3c"), 4.0, 0.2, 6.0)
	# Where it will land turns on the floor while it is on its way.
	landing(at, 2.9, Color("ff8a2a"), seconds)

## A BAZUCA do MAGNUS novo (e do IMPERADOR): o braço dele já é a bazuca. Os dois escapes por baixo do cotovelo
## acendem-se enquanto carrega; no tiro sai o foguete que se via na boca e o fogo sai por trás.
func solar_bazooka(team: int, gun: Node3D, muzzle: Vector3, vents: Array, to: Vector3, seconds: float, windup: float) -> void:
	var pilot: int = casters[team]
	var paint := rocket_paint(team)
	var fire := Color(paint.glow).lerp(Color("ff8a2a"), 0.35)
	var back := func() -> Vector3: return (gun.global_basis.z).normalized()
	for step in 3:
		schedule(windup * step / 3.0, func():
			for vent in vents:
				if is_instance_valid(vent) and is_instance_valid(gun):
					emitter(vent.global_position + back.call() * 0.1, fire, 5 + 3 * step, 0.25, 2.0 + step, 24.0, 0.16, 0.5, back.call()))
	schedule(windup, func():
		if not is_instance_valid(gun):
			return
		var mouth: Vector3 = gun.global_transform * muzzle
		var rocket := Node3D.new()
		add_child(rocket)
		var middle := AABB()
		var meshes: Array = Robots.prop(self, rocket, "magnusn_rrocket", ["magnusn_rrocket"], paint)
		for mesh in meshes:
			middle = mesh.mesh.get_aabb() if middle.size == Vector3.ZERO else middle.merge(mesh.mesh.get_aabb())
		for mesh in meshes:
			mesh.position -= middle.get_center()
		rocket.scale = Vector3.ONE * 2.1
		fly(rocket, mouth, mouth.lerp(to, 0.5) + Vector3.UP * 0.5, to, maxf(seconds - windup, 0.08), fire, true)
		flash(mouth, fire.lightened(0.4), 6.5, 0.25, 8.0)
		emitter(mouth, Color("fff0c8"), 18, 0.3, 6.0, 30.0, 0.24, -1.0, (to - mouth).normalized())
		dust(mouth, Color("8a8580"), 6, 1.0, 1.6, 0.7)
		for vent in vents:
			if is_instance_valid(vent):
				emitter(vent.global_position + back.call() * 0.1, fire, 16, 0.4, 7.0, 20.0, 0.26, 0.5, back.call())
				dust(vent.global_position + back.call() * 0.3, Color("6d6761"), 4, 0.9, 1.4, 0.6)
		shake_event(0.55, 0.3, 18.0, (to - mouth).normalized())
		if pilot < shot_age.size():
			shot_age[pilot] = 0.0)      # o coice do braço

func bazooka_fire(team: int, at: Vector2, seconds: float, windup: float) -> void:
	# The arm becomes a rocket tube, kicks back as it fires, then folds away.
	var gun: Node3D = units[casters[team]].get_node_or_null("Body/Gun")
	if gun == null:
		return
	var flash_node: Node3D = gun.get_node_or_null("Flash")
	var muzzle: Vector3 = flash_node.position if flash_node != null else Vector3(0.44, 0.9, -1.1)
	var vents: Array = ["RVent0", "RVent1"].map(func(n): return units[casters[team]].find_child(n, true, false))
	if vents[0] != null and vents[1] != null:
		solar_bazooka(team, gun, muzzle, vents, Vector3(at.x, 0.4, at.y), seconds, windup)
		return
	var tube = Node3D.new()
	tube.name = "Bazooka"
	gun.add_child(tube)
	tube.position = muzzle + Vector3(0, 0.02, 0.62)
	Robots.prop(self, tube, "fx_bazooka", ["fx_bazooka"], rocket_paint(team))
	tube.scale = Vector3.ONE * 0.05
	var grow = create_tween()
	grow.tween_property(tube, "scale", Vector3.ONE * 1.05, windup * 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var color = Rules.power_color("b_forge")
	emitter(gun.global_transform * muzzle, color, 14, 0.35, 2.5, 90.0, 0.16, -1.0, Vector3.UP)
	schedule(windup, func():
		if not is_instance_valid(tube):
			return
		var mouth: Vector3 = tube.global_transform * Vector3(0, 0, -0.72)
		var to = Vector3(at.x, 0.4, at.y)
		var rocket = Node3D.new()
		add_child(rocket)
		Robots.prop(self, rocket, "fx_rocket", ["fx_rocket"], rocket_paint(team))
		rocket.scale = Vector3.ONE * 1.2
		fly(rocket, mouth, mouth.lerp(to, 0.5) + Vector3.UP * 0.5, to, maxf(seconds - windup, 0.08), Color("ffb347"), true)
		flash(mouth, Color("ffcf7a"), 6.0, 0.25, 8.0)
		emitter(mouth, Color("fff0c8"), 18, 0.3, 6.0, 30.0, 0.24, -1.0, (to - mouth).normalized())
		dust(mouth, Color("8a8580"), 6, 1.0, 1.6, 0.7)
		shake_event(0.55, 0.3, 18.0, (to - mouth).normalized())
		# Recoil: the tube kicks back along the arm.
		var kick = create_tween()
		kick.tween_property(tube, "position:z", tube.position.z + 0.25, 0.06)
		kick.tween_property(tube, "position:z", tube.position.z, 0.2))
	schedule(seconds + 0.45, func():
		if is_instance_valid(tube):
			var fold = create_tween()
			fold.tween_property(tube, "scale", Vector3.ONE * 0.02, 0.2)
			fold.tween_callback(tube.queue_free))

func rocket_impact(at: Vector2, radius: float, big: bool) -> void:
	# Salvo's missile: a tight fireball. Magnus's rocket: a wide blast with a mushroom of fire over it.
	var fire = Color("ff8a2a") if not big else Color("ffb347")
	var hot = Color("fff0cf")
	var p = Vector3(at.x, 0.5, at.y)
	scorch(at, radius * (2.2 if big else 3.0), Color("ff6a1e"), 1.8)
	floor_mark(at, radius * (4.4 if big else 5.4), Light.Mark.SHOCK, fire, 0.7 if big else 0.5)
	if fx != null:
		fx.blast(p, fire, radius * (0.95 if big else 1.7))
		if big:
			fx.star(p + Vector3(0, 0.4, 0), hot, radius * 4.0, 0.42)
			for step in range(4):
				schedule(0.07 * step, func(): fx.fire(p + Vector3(0, 0.6 + step * 0.75, 0), fire, 4, radius * (0.95 - step * 0.10), 0.85, radius * 0.30, 2.0))
			schedule(0.12, func(): floor_mark(at, radius * 6.6, Light.Mark.SHOCK, hot, 0.7))
			fx.debris(p, [theme.get("block_alt", CREAM), DARK, fire], 18, 9.0, 0.17, 1.4)
	emitter(Vector3(at.x, 0.3, at.y), hot, 26 if big else 14, 0.55, 9.5 if big else 6.5, 80.0, 0.15, -8.0, Vector3.UP)
	dust(Vector3(at.x, 0.6, at.y), Color("6a625c"), 12 if big else 5, 1.6, 1.8, 1.0 if big else 0.6)
	flash(Vector3(at.x, 1.0, at.y), fire, 10.0 if big else 6.5, 0.45, 16.0 if big else 9.0)
	shake(0.85 if big else 0.35)
	if big:
		light_field(fire, 0.9, 0.5)

func thunder_bolt(at: Vector2, radius: float) -> void:
	# Lightning out of the sky: the spot crackles for an instant, then the bolt comes down on it three times,
	# each stroke by another path, thinner and shorter than the one before.
	var color = Color("4fd2ff")
	var hot = Color("f2fbff")
	if effects.size() + 4 >= effect_limit + NUMBER_ALLOWANCE:
		return
	floor_mark(at, radius * 6.5, Light.Mark.WEB, color, 0.9, 10.0)
	if fx != null:
		fx.sparks(Vector3(at.x, 0.2, at.y), color, 8, 4.0, 0.1, 0.25, Vector3.UP, 60.0, 2.0)
	pending.append({"time": 0.14, "call": func(): thunder_stroke(at, color, hot, 1.0, 0.20)})
	pending.append({"time": 0.29, "call": func(): thunder_stroke(at, color, hot, 0.66, 0.14)})
	pending.append({"time": 0.40, "call": func(): thunder_stroke(at, color, hot, 0.42, 0.12)})
	pending.append({"time": 0.16, "call": func(): thunder_land(at, radius, color, hot)})
	# A column of charged air stays over the spot a moment after the strokes, so the strike
	# is read even by an eye that blinked through the flashes.
	var column = Light.rod(self, Vector3(at.x, BOLT_TOP * 0.5, at.y), radius * 0.55, BOLT_TOP, Color(color, 0.55))
	effects.append({"node": column, "v": Vector3.ZERO, "ttl": 0.75, "life": 0.75, "gravity": false, "base": Vector3.ONE, "keep": true})

func thunder_stroke(at: Vector2, color: Color, hot: Color, weight: float, life: float) -> void:
	# One stroke: the main channel, a finer one twisted round it, and branches that die in the air or run out along the floor.
	var top = Vector3(at.x + randf_range(-0.9, 0.9), BOLT_TOP, at.y + randf_range(-0.9, 0.9))
	var foot = Vector3(at.x, 0.1, at.y)
	lasers.stroke([top, foot], 0.20 * weight, color, life, 0.42 * weight)
	lasers.stroke([top, foot], 0.08 * weight, hot, life, 0.55 * weight)
	for k in range(3 if quality_level > 0 else 1):
		var from = top.lerp(foot, randf_range(0.2, 0.7))
		var out = Vector3(randf_range(-1, 1), randf_range(-0.9, -0.2), randf_range(-1, 1)).normalized()
		lasers.stroke([from, from + out * randf_range(1.0, 1.9)], 0.05 * weight, color, life * 0.8, 0.22)
	for k in range(2):
		var angle = randf() * TAU
		lasers.stroke([foot, foot + Vector3(cos(angle), 0.03, sin(angle)) * randf_range(1.0, 2.0)], 0.05 * weight, color, life, 0.22)
	if fx != null:
		fx.star(foot + Vector3(0, 0.3, 0), hot, 3.6 * weight, life + 0.08)
		fx.glow(foot + Vector3(0, 0.3, 0), color, 3.0 * weight, life + 0.1, 1.1)

func thunder_land(at: Vector2, radius: float, color: Color, hot: Color) -> void:
	# What the ground does about it.
	floor_mark(at, radius * 10.0, Light.Mark.SHOCK, color, 0.5)
	if fx != null:
		fx.fire(Vector3(at.x, 0.4, at.y), color, 5, radius * 2.4, 0.4, 0.3, 2.0)
	emitter(Vector3(at.x, 0.2, at.y), hot, 30, 0.5, 10.0, 78.0, 0.14, -12.0, Vector3.UP)
	dust(Vector3(at.x, 0.3, at.y), Color("b9cdd4"), 5, 0.9, 1.2, 0.6)
	flash(Vector3(at.x, 1.4, at.y), color, 10.0, 0.35, 9.0)
	scorch(at, radius * 4.4, color, 1.2)
	shake(0.5)

func bloom_flash(positions: Array, heal: int) -> void:
	# Flowers of light open across the floor under the wall, a wave of green crosses it, shafts stand up
	# out of the bricks as they heal, petals lift off them and a +2 floats up.
	var color = Color("6cf04a")
	var pale = Color("e6ffd0")
	if positions.is_empty():
		return
	var middle = Vector2.ZERO
	for at in positions:
		middle += at
	middle /= positions.size()
	floor_mark(middle, 15.5, Light.Mark.BLOSSOM, color, 2.1, 13.0)
	schedule(0.18, func(): floor_mark(middle, 13.0, Light.Mark.BLOSSOM, Color("ff8fd0"), 1.9, 9.0))
	if effects.size() < effect_limit:
		var wave = Light.ring(self, Vector3(middle.x, 0.45, middle.y), 1.0, 0.032, Color(color, 0.95))
		effects.append({"node": wave, "v": Vector3.ZERO, "ttl": 0.75, "life": 0.75, "gravity": false, "base": Vector3.ONE * 7.5, "grow": true, "tint": color})
	flash(Vector3(middle.x, 1.2, middle.y), color, 6.0, 0.6, 12.0)
	for index in range(positions.size()):
		var at: Vector2 = positions[index]
		if effects.size() + 2 >= effect_limit:
			return
		if index % 2 == 0:
			var shaft = Light.rod(self, Vector3(at.x, 1.15, at.y), 0.13, 2.3, Color(color, 0.95))
			shaft.material_override.set_shader_parameter("taper", 1.0)
			effects.append({"node": shaft, "v": Vector3.ZERO, "ttl": 0.95, "life": 0.95, "gravity": false, "base": Vector3.ONE, "keep": true})
			gain_mark(at, heal, color)
		if fx != null:
			if index % 3 == 0:
				fx.star(Vector3(at.x, 0.6, at.y), pale, 1.3, 0.35)
			for k in range(2):
				# Petals, pink and green, carried up in a slow turn.
				fx.emit("glow", Vector3(at.x + randf_range(-0.25, 0.25), 0.5, at.y + randf_range(-0.25, 0.25)), Vector3(randf_range(-0.5, 0.5), randf_range(1.6, 3.0), randf_range(-0.5, 0.5)), Color("ff9ad6") if (index + k) % 3 == 0 else color, 0.30, 0.05, 1.3, -0.6, 0.6)

## The new BATIDA's overload, a dose of adrenaline: her heartbeat runs round the pilot as a ribbon of light,
## over a mint ring, with three crosses turning along.
const HEART := Color("ff4d6d")
const HEART_MINT := Color("4ff2c8")

func heart_aura(parent: Node3D) -> void:
	mesh(parent, heart_ribbon(0.7, 0.42, 3, 0.02), Vector3(0, 0.82, 0), Color(HEART, 0.95), true)
	torus(parent, Vector3(0, 0.06, 0), 0.74, 0.03, Color(HEART_MINT, 0.9))
	for i in 3:
		var a := (i + 0.5) * TAU / 3.0
		heart_cross(parent, Vector3(cos(a) * 0.7, 1.34, sin(a) * 0.7), 0.09, HEART_MINT).rotation.y = -a + PI * 0.5

func heart_cross(parent: Node3D, at: Vector3, size: float, color: Color) -> Node3D:
	var cross := Node3D.new()
	parent.add_child(cross)
	cross.position = at
	box(cross, Vector3.ZERO, Vector3(size * 2.0, size * 0.7, size * 0.4), color, true, 0.0)
	box(cross, Vector3.ZERO, Vector3(size * 0.7, size * 2.0, size * 0.4), color, true, 0.0)
	return cross

## One heartbeat, from 0 to 1 along `x` (the P wave, the spike and the T wave), as on her screen.
static func heart_beat(x: float) -> float:
	var out := 0.0
	for wave in [[0.22, 0.045, 0.16], [0.36, 0.018, -0.22], [0.42, 0.022, 1.0], [0.48, 0.02, -0.42], [0.68, 0.06, 0.26]]:
		out += float(wave[2]) * exp(-pow((x - float(wave[0])) / float(wave[1]), 2.0))
	return out

## A ring of light that beats: `beats` heartbeats round a circle, `tall` high, a square wire `thick` wide.
func heart_ribbon(radius: float, tall: float, beats: int, thick: float) -> Mesh:
	var key := "heart%s,%s,%d,%s" % [radius, tall, beats, thick]
	if not shapes.has(key):
		var count := beats * 56
		var rings: Array = []
		for i in count:
			var a := TAU * i / count
			var out := Vector3(cos(a), 0, sin(a))
			var along := Vector3(-sin(a), 0, cos(a))
			var here := heart_beat(fposmod(float(i) * beats / count, 1.0))
			var next := heart_beat(fposmod((float(i) + 0.25) * beats / count, 1.0))
			var before := heart_beat(fposmod((float(i) - 0.25) * beats / count, 1.0))
			var way := (along * (TAU * radius * 0.5 / count) + Vector3.UP * tall * (next - before)).normalized()
			var up := out.cross(way).normalized() * thick
			var c := out * radius + Vector3.UP * tall * here
			rings.append([c + up + out * thick, c + up - out * thick, c - up - out * thick, c - up + out * thick])
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in count:
			var a: Array = rings[i]
			var b: Array = rings[(i + 1) % count]
			for k in 4:
				triangle(st, a[k], b[(k + 1) % 4], b[k])
				triangle(st, a[k], a[(k + 1) % 4], b[(k + 1) % 4])
		shapes[key] = st.commit()
	return shapes[key]

## The new BATIDA's overload going off: two beats close together (the rings), her heartbeat opening round the
## pilot and crosses rising out of it.
func heart_flash(at: Vector2) -> void:
	var here := Vector3(at.x, 0, at.y)
	floor_mark(at, 5.4, Light.Mark.SEAL, HEART, 1.3)
	floor_mark(at, 9.0, Light.Mark.SHOCK, HEART, 0.6)
	schedule(0.22, func(): floor_mark(at, 11.0, Light.Mark.SHOCK, HEART_MINT, 0.6))
	for step in 2:
		if effects.size() >= effect_limit:
			break
		var life := 0.46 + step * 0.3
		var ring = Light.ring(self, here + Vector3(0, 0.3 + step * 0.12, 0), 0.5, 0.03, Color(HEART if step == 0 else HEART_MINT, 0.95))
		effects.append({"node": ring, "v": Vector3(0, 0.4, 0), "ttl": life, "life": life, "gravity": false, "base": Vector3.ONE * (5.0 + step), "grow": true, "tint": HEART if step == 0 else HEART_MINT})
	if effects.size() < effect_limit:
		var trace = mesh(self, heart_ribbon(0.7, 0.42, 3, 0.02), here + Vector3(0, 0.82, 0), Color(HEART, 0.95), true)
		effects.append({"node": trace, "v": Vector3.ZERO, "ttl": 0.8, "life": 0.8, "gravity": false, "base": Vector3.ONE * 2.2, "grow": true, "tint": HEART})
	if effects.size() < effect_limit:
		var column = Light.rod(self, here + Vector3(0, 2.0, 0), 0.34, 4.0, Color(HEART, 0.9))
		column.material_override.set_shader_parameter("taper", 1.0)
		column.material_override.set_shader_parameter("coil", 0.7)
		effects.append({"node": column, "v": Vector3.ZERO, "ttl": 0.9, "life": 0.9, "gravity": false, "base": Vector3.ONE, "keep": true})
	for i in 6:
		if effects.size() >= effect_limit:
			break
		var a := i * TAU / 6.0
		var cross := heart_cross(self, here + Vector3(cos(a) * 0.8, 0.4 + 0.12 * (i % 3), sin(a) * 0.8), 0.11 + 0.03 * (i % 2), HEART_MINT if i % 2 else HEART)
		effects.append({"node": cross, "v": Vector3(cos(a) * 0.3, 1.5 + 0.3 * (i % 3), sin(a) * 0.3), "ttl": 1.0, "life": 1.0, "gravity": false, "base": Vector3.ONE, "keep": true, "spin_y": true})
	if fx != null:
		fx.star(here + Vector3(0, 0.9, 0), Color("ffe0f0"), 3.8, 0.4)
	emitter(here + Vector3(0, 0.7, 0), HEART, 26, 0.9, 3.8, 70.0, 0.18, -1.6, Vector3.UP)
	flash(here + Vector3(0, 1.3, 0), HEART, 6.5, 0.6, 12.0)
	shake(0.35)

func surge_flash(at: Vector2) -> void:
	if Robots.use_new("batida_novo"):
		heart_flash(at)
		return
	# The gauntlet overloads: rings open off the pilot and sparks come with them. The rest
	# of the reading is the rounds themselves, which come out gold like a boosted shot.
	var color = Rules.power_color("surge")
	for step in range(3):
		if effects.size() >= effect_limit:
			break
		var life = 0.5 + step * 0.12
		var ring = torus(self, Vector3(at.x, 0.36 + step * 0.2, at.y), 0.5, 0.07, Color(color, 0.9), true)
		ring.scale = Vector3.ONE * 0.25
		effects.append({"node": ring, "v": Vector3(0, 0.7, 0), "ttl": life, "life": life, "gravity": false, "base": Vector3.ONE * 3.2, "grow": true, "tint": color})
	if effects.size() < effect_limit:
		# A column of overload round the pilot, thinning out as it fades.
		var aura = cylinder(self, Vector3(at.x, 1.1, at.y), 0.8, 2.4, Color(color, 0.7), true, 24)
		effects.append({"node": aura, "v": Vector3(0, 0.4, 0), "ttl": 1.1, "life": 1.1, "gravity": false, "base": Vector3.ONE, "keep": true})
	emitter(Vector3(at.x, 0.7, at.y), GOLD, 26, 0.9, 3.4, 70.0, 0.3, -1.6, Vector3.UP)
	flash(Vector3(at.x, 1.3, at.y), color, 5.0, 0.6, 12.0)
	shake(0.35)

func volley_flash(at: Vector2, heading: Vector2) -> void:
	# One wave of the fan: a wide arc of light off the pilot, five lances of light down the fan and
	# the rockets riding on fire, five times over.
	var color = Rules.power_color("volley")
	var origin = Vector3(at.x, 0.55, at.y)
	burst(at + heading * 0.7, color, false)
	floor_mark(at, 4.6, Light.Mark.SHOCK, color, 0.36)
	for k in range(5):
		var dir = heading.rotated(lerpf(-0.42, 0.42, k / 4.0))
		var way = Vector3(dir.x, 0, dir.y)
		lasers.stroke([origin + way * 0.8, origin + way * 5.2], 0.07, color, 0.3)
	if fx != null:
		fx.fire(origin + Vector3(heading.x, 0.2, heading.y) * 0.8, color, 4, 0.9, 0.35, 0.3, 2.4)
	flash(Vector3(at.x, 0.9, at.y), color, 4.2, 0.3, 8.0)
	for lane in [-0.45, 0.0, 0.45]:
		if effects.size() >= effect_limit:
			break
		var way = heading.rotated(lane)
		var missile = Node3D.new()
		add_child(missile)
		missile.position = Vector3(at.x, 1.3, at.y)
		missile.rotation.y = -Vector2(way.x, way.y).angle() - PI * 0.5
		var body = cylinder(missile, Vector3.ZERO, 0.07, 0.36, Color("4f6db3"), false, 10)
		body.rotation.x = PI * 0.5
		var nose = cone(missile, Vector3(0, 0, -0.24), 0.07, 0.14, color, true, 10)
		nose.rotation.x = -PI * 0.5
		Light.ball(missile, Vector3(0, 0, 0.24), 0.26, Color(color, 0.95))
		effects.append({"node": missile, "v": Vector3(way.x, 0.25, way.y) * 11.0, "ttl": 0.4, "life": 0.4, "gravity": false, "base": Vector3.ONE, "keep": true, "trail": color})

# How fast the front of the wave crosses the floor, so each brick lights up as it
# arrives instead of the whole wall flashing at once.
const SHOCK_SPEED = 24.0

func tally_mark(team: int, at: Vector2, amount: int, color: Color) -> void:
	# Starts at the first bite and climbs with every one after it, then lingers a moment
	# past the last so the final figure can be read.
	if amount <= 0 or team < 0 or team > 1:
		return
	var box: Dictionary = tally[team]
	if not box.is_empty() and is_instance_valid(box.node):
		box.total = int(box.total) + amount
		box.left = TALLY_HOLD
		box.pop = 1.0
		box.node.text = "-%d" % int(box.total)
		return
	# Centred over the half it is hitting, not over the first brick: a blow that starts at
	# the edge of the wall would otherwise put the figure half off the screen.
	var label = world_label("-%d" % amount, Vector3(0.0, 2.5, at.y), color.lightened(0.4), 128)
	label.outline_size = 36
	label.outline_modulate = Color(0.01, 0.04, 0.05, 0.96)
	label.no_depth_test = true
	label.render_priority = 6
	label.outline_render_priority = 5
	if chase:
		# Seen from behind the pilot the figure stands over the bricks it is about.
		label.position.x = at.x
	stand_for_camera(label)
	tally[team] = {"node": label, "total": amount, "left": TALLY_HOLD, "pop": 1.0}

func step_tallies(dt: float) -> void:
	for team in range(2):
		var box: Dictionary = tally[team]
		if box.is_empty():
			continue
		if not is_instance_valid(box.node):
			tally[team] = {}
			continue
		box.left = float(box.left) - dt
		if box.left <= 0:
			box.node.queue_free()
			tally[team] = {}
			continue
		# A kick each time it climbs, then it settles and drifts up as it fades out.
		box.pop = maxf(0.0, float(box.pop) - dt * 4.0)
		box.node.scale = Vector3.ONE * (1.0 + float(box.pop) * 0.3)
		box.node.position.y += dt * 0.4
		box.node.modulate.a = clampf(float(box.left) / TALLY_FADE, 0.0, 1.0)

func float_number(text: String, at: Vector3, color: Color, size: int, life: float) -> void:
	# Every number that floats off the field goes through here, because the field is the
	# hardest place in the game to read text on: a teal floor, cream walls and whatever the
	# effect itself is throwing off. So each one is drawn over everything else, in a strong
	# colour, inside a thick dark outline. Without the outline the greens and the ambers
	# both disappeared into the floor.
	if effects.size() >= effect_limit + NUMBER_ALLOWANCE:
		return
	var label = world_label(text, at, color, size)
	label.outline_size = maxi(18, size / 4)
	label.outline_modulate = Color(0.01, 0.04, 0.05, 0.96)
	label.no_depth_test = true
	label.render_priority = 5
	label.outline_render_priority = 4
	stand_for_camera(label)
	effects.append({"node": label, "v": Vector3(0, 0.8, 0), "ttl": life, "life": life, "gravity": false, "base": Vector3.ONE, "keep": true})

func stand_for_camera(label: Label3D) -> void:
	# From above, the numbers lie on the field like paint. In third person they stand up and
	# turn to the camera like a third-person game's, at a size read from close by.
	if not chase and not sideways:
		return
	label.rotation = Vector3.ZERO
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.pixel_size = 0.0042 if chase else 0.0075

func damage_mark(team: int, at: Vector2, bite: int) -> void:
	# What a single brick took, floating off it. A power hits a whole wall at once and the
	# counter on the card only moves by the total; this is where that total comes from.
	if bite <= 0:
		return
	# Pale for a scratch, amber for two, red for three: the colour says it before the digit.
	var color: Color = [Color("fff6e0"), Color("fff0c4"), Color("ffb13c"), Color("ff6134")][clampi(bite, 0, 3)]
	# A ring says which brick and how hard; the total over the wall says how much the whole
	# attack has taken off so far.
	if effects.size() + 1 < effect_limit:
		var ring = torus(self, Vector3(at.x, 0.42, at.y), 0.3, 0.045, Color(color, 0.9), true)
		effects.append({"node": ring, "v": Vector3(0, 0.8, 0), "ttl": 0.4, "life": 0.4, "gravity": false, "base": Vector3.ONE * 1.7, "grow": true, "tint": color})
	tally_mark(team, at, bite, color)

func gain_mark(at: Vector2, gain: int, tint: Color) -> void:
	# A buff keeps its number on the thing it helps, one by one: it lands on a handful of
	# bricks at most, and seeing which ones is the point. Only damage, which can touch a
	# whole wall at once, is gathered into a single total.
	if gain <= 0:
		return
	float_number("+%d" % gain, Vector3(at.x, 1.6, at.y), tint.lightened(0.45), 84, 1.7)

func shock_mark(team: int, at: Vector2, bite: int, source: Vector2 = Vector2.ZERO) -> void:
	# One brick, caught by the wave: a flare in the colour of the blow and the lives it took
	# floating off it. Without this the ultimate is all sky and you cannot read what it did.
	if effects.size() + 2 >= effect_limit:
		return
	var color: Color = [Color("ffe9c0"), Color("ffd27a"), Color("ff9f5c"), Color("ff6a5c")][clampi(bite, 0, 3)]
	var halo = Light.ring(self, Vector3(at.x, 0.42, at.y), 0.36, 0.035, Color(color, 0.95))
	effects.append({"node": halo, "v": Vector3(0, 1.0, 0), "ttl": 0.5, "life": 0.5, "gravity": false, "base": Vector3.ONE * 2.0, "grow": true, "tint": color})
	if fx != null:
		fx.star(Vector3(at.x, 0.55, at.y), color, 1.0 + bite * 0.25, 0.2)
	# Chips torn off the brick and thrown the way the wave is going.
	var away = (at - source).normalized() if at.distance_to(source) > 0.01 else Vector2.UP
	for i in range(2 + mini(bite, 3)):
		var kick = Vector3(away.x, 0, away.y) * randf_range(2.5, 5.0) + Vector3(randf_range(-1, 1), randf_range(2.5, 4.5), randf_range(-1, 1))
		feedback_chip(Vector3(at.x, 0.4, at.y), kick, Color("2a1d38").lerp(color, 0.35), 0.55, Vector3.ONE * randf_range(0.07, 0.12), true)
	tally_mark(team, at, bite, color)

func shock_wall_shape() -> ArrayMesh:
	# An open band one unit wide and one unit tall, with a rounded lip: scaled out it is the
	# wall of force of the singularity's release.
	if shapes.has("shock_wall"):
		return shapes["shock_wall"]
	var profile = [Vector2(1.0, 0.0), Vector2(1.0, 0.72), Vector2(0.992, 0.9), Vector2(0.975, 1.0), Vector2(0.958, 0.9), Vector2(0.95, 0.72), Vector2(0.95, 0.0)]
	var st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides = 64
	for i in range(sides):
		var a0 = float(i) / sides * TAU
		var a1 = float(i + 1) / sides * TAU
		for k in range(profile.size() - 1):
			var p0: Vector2 = profile[k]
			var p1: Vector2 = profile[k + 1]
			var v00 = Vector3(cos(a0) * p0.x, p0.y, sin(a0) * p0.x)
			var v01 = Vector3(cos(a1) * p0.x, p0.y, sin(a1) * p0.x)
			var v10 = Vector3(cos(a0) * p1.x, p1.y, sin(a0) * p1.x)
			var v11 = Vector3(cos(a1) * p1.x, p1.y, sin(a1) * p1.x)
			triangle(st, v00, v10, v11)
			triangle(st, v00, v11, v01)
			triangle(st, v00, v11, v10)
			triangle(st, v00, v01, v11)
	var shape = st.commit()
	shapes["shock_wall"] = shape
	return shape

## A onda de choque do ECLIPSE novo: uma muralha de escuridão com a crista rasgada e acesa, outra mais baixa logo atrás, o
## chão a estalar por baixo e as lâminas dele a correr na frente. Corre `reach` metros em `life` segundos.
func void_wave(caster: Node, centre: Vector3, reach: float, life: float, tall: float, size: float) -> void:
	Shards.ride(self, caster, centre, reach * 1.04 / life, life, size)
	var tone: Color = Shards.tone_of(caster)
	var send := func(shape: Mesh, height: float, share: float, lift: float, ground: bool) -> void:
		if effects.size() + 1 >= effect_limit:
			return
		var mat := ShaderMaterial.new()
		mat.shader = VOID_WAVE
		mat.set_shader_parameter("tint", tone)
		mat.set_shader_parameter("seed", randf() * 20.0)
		mat.set_shader_parameter("ground", ground)
		var node := mesh(self, shape, centre + Vector3.UP * lift, Color.WHITE)
		node.material_override = mat
		effects.append({"node": node, "v": Vector3.ZERO, "ttl": life, "life": life, "gravity": false, "base": Vector3.ONE, "expand": reach * share, "height": height, "grow": true, "tint": tone, "energy": [mat]})
	if not shapes.has("void_floor"):
		var flat := PlaneMesh.new()
		flat.size = Vector2(2.0, 2.0)
		shapes["void_floor"] = flat
	send.call(shapes["void_floor"], 1.0, 1.0, 0.05, true)
	send.call(shock_wall_shape(), tall, 1.0, 0.0, false)
	schedule(0.16, func(): send.call(shock_wall_shape(), tall * 0.55, 0.84, 0.0, false))

func shock_wave(at: Vector2, marks: Array = [], hurt: int = 1) -> void:
	# The core lets go: a solid wall of dark force, lit white on the inside, that leaves the
	# pilot at the speed the bricks are struck and runs out past the walls. The ground is
	# scorched under the core, dust rises where the front passes, the whole arena flashes
	# violet and the camera takes the blow.
	var color = Rules.power_color("singularity")
	var deep = color.darkened(0.55)
	var pale = Color("f1e2ff")
	var reach = Rules.HALF_LENGTH * 2.0 + 4.0
	var life = reach / SHOCK_SPEED
	var centre = Vector3(at.x, 0.0, at.y)
	var caster = summoner.get(1 - hurt)
	if caster != null and is_instance_valid(caster) and Shards.of(caster) != null:
		void_wave(caster, centre, reach, life, 3.4, 3.2)
	elif effects.size() + 10 < effect_limit:
		# A wall of force taller than a pilot, so it towers over the camera in third person:
		# the dark front, a bright inner face, a glowing crest riding its top and a second,
		# lower wave a beat behind.
		var front = mesh(self, shock_wall_shape(), centre, deep, true)
		effects.append({"node": front, "v": Vector3.ZERO, "ttl": life, "life": life, "gravity": false, "base": Vector3.ONE, "expand": reach * 1.03, "height": 3.4, "energy": []})
		var inner = mesh(self, shock_wall_shape(), centre, pale, true)
		effects.append({"node": inner, "v": Vector3.ZERO, "ttl": life, "life": life, "gravity": false, "base": Vector3.ONE, "expand": reach, "height": 2.3, "energy": []})
		var crest = mesh(self, shock_wall_shape(), centre + Vector3.UP * 0.0, color.lightened(0.35), true)
		effects.append({"node": crest, "v": Vector3.ZERO, "ttl": life, "life": life, "gravity": false, "base": Vector3.ONE, "expand": reach * 1.045, "height": 3.8, "energy": []})
		var floor_ring = mesh(self, shock_wall_shape(), centre, color.lightened(0.15), true)
		effects.append({"node": floor_ring, "v": Vector3.ZERO, "ttl": life * 1.1, "life": life * 1.1, "gravity": false, "base": Vector3.ONE, "expand": reach * 0.96, "height": 0.35, "energy": []})
		schedule(0.22, func():
			if effects.size() + 2 < effect_limit:
				var echo = mesh(self, shock_wall_shape(), centre, deep.lerp(color, 0.5), true)
				effects.append({"node": echo, "v": Vector3.ZERO, "ttl": life, "life": life, "gravity": false, "base": Vector3.ONE, "expand": reach * 0.9, "height": 1.7, "energy": []})
				var echo_face = mesh(self, shock_wall_shape(), centre, pale, true)
				effects.append({"node": echo_face, "v": Vector3.ZERO, "ttl": life, "life": life, "gravity": false, "base": Vector3.ONE, "expand": reach * 0.88, "height": 1.1, "energy": []}))
		# The core bursts: a dome that swells and flattens, and a pillar thrown straight up.
		var dome = sphere(self, centre, Vector3.ONE * 0.8, deep.lerp(color, 0.4), true)
		effects.append({"node": dome, "v": Vector3.ZERO, "ttl": 0.6, "life": 0.6, "gravity": false, "base": Vector3.ONE, "expand": 4.2, "height": 2.6, "energy": []})
		var pillar = cylinder(self, centre + Vector3.UP * 4.0, 0.6, 8.0, pale, true, 24)
		effects.append({"node": pillar, "v": Vector3(0, 7.0, 0), "ttl": 0.45, "life": 0.45, "gravity": false, "base": Vector3(1.6, 1.0, 1.6), "energy": []})
	# Sparks thrown up off the crest as it runs, all the way round.
	if fx != null:
		for step in range(1, 8):
			var radius_s = SHOCK_SPEED * step * 0.1
			schedule(step * 0.1, func():
				for k in range(12):
					var around = k * TAU / 12.0 + step * 0.3
					var spot = at + Vector2(cos(around), sin(around)) * radius_s
					if absf(spot.x) < Rules.HALF_WIDTH + 2.0 and absf(spot.y) < Rules.HALF_LENGTH + 2.0:
						fx.emit("glow", Vector3(spot.x, 3.0, spot.y), Vector3(cos(around) * 2.0, 3.5, sin(around) * 2.0), Color(color.lightened(0.4), 0.95), 0.35, 0.08, 0.45))
	scorch(at, 7.5, Color("1a0d26"), 2.6)
	emitter(Vector3(at.x, 0.6, at.y), pale, 44, 0.9, 14.0, 90.0, 0.34, -4.0, Vector3.UP)
	emitter(Vector3(at.x, 0.3, at.y), color, 30, 0.7, 11.0, 180.0, 0.3, -2.0, Vector3.UP)
	# Dust kicked up by the front as it runs across the floor.
	if fx != null:
		for step in range(1, 7):
			var radius = SHOCK_SPEED * step * 0.12
			schedule(step * 0.12, func():
				for k in range(16):
					var around = k * TAU / 16.0 + step * 0.4
					var spot = at + Vector2(cos(around), sin(around)) * radius
					if absf(spot.x) < Rules.HALF_WIDTH + 1.0 and absf(spot.y) < Rules.HALF_LENGTH + 1.0:
						fx.smoke(Vector3(spot.x, 0.25, spot.y), Color("3b2a4d"), 1, 0.9, 0.9, 0.3, 0.9))
	flash(Vector3(at.x, 1.4, at.y), color.lightened(0.25), 9.0, 0.8, 24.0)
	light_field(color.lightened(0.35), 1.35, 1.0)
	hold_mood(1.6)
	hitstop(0.07)
	dilate(0.55, 0.32)
	shake_event(1.25, 0.55, 15.0)
	schedule(0.3, func(): shake_event(0.5, 0.6, 9.0))
	# Every brick the wave catches lights up as the front reaches it, and says what it took.
	for mark in marks:
		var spot: Vector2 = mark.p
		var bite: int = int(mark.bite)
		pending.append({"time": clampf(at.distance_to(spot) / SHOCK_SPEED, 0.0, 0.8), "call": func(): shock_mark(hurt, spot, bite, at)})

func frost_flash(at: Vector2) -> void:
	# The frost taking hold: ice that grows out across the floor in needles and crystals, cold rings
	# racing over it, shards cracking off the pilot and a mist that hangs. The ice the pilot then
	# wears is built into the model and shown for as long as the clock runs.
	var color = Rules.power_color("freeze")
	var cold = Color("58c4ff")
	var pale = Color("eafaff")
	floor_mark(at, 6.8, Light.Mark.FROST, cold, 2.8, 10.0)
	for wave in range(3):
		if effects.size() >= effect_limit:
			break
		var life = 0.55 + wave * 0.16
		var ring = Light.ring(self, Vector3(at.x, 0.1 + wave * 0.28, at.y), 1.0, 0.04, Color(pale if wave == 0 else cold, 0.95))
		effects.append({"node": ring, "v": Vector3.ZERO, "ttl": life, "life": life, "gravity": false, "base": Vector3.ONE * (3.4 + wave * 1.2), "grow": true, "tint": cold})
	# Shards thrown outwards and falling: the crack of something freezing solid.
	for i in range(10):
		if effects.size() >= effect_limit:
			break
		var throw = i * 2.399
		var shard = cone(self, Vector3(at.x, 0.7, at.y), 0.11, 0.44, Color(pale, 0.95), true, 6)
		shard.rotation_degrees = Vector3(randf_range(-60, 60), randf_range(0, 360), randf_range(-60, 60))
		effects.append({"node": shard, "v": Vector3(cos(throw) * 3.8, 2.6, sin(throw) * 3.8), "ttl": 0.8, "life": 0.8, "gravity": true, "base": Vector3.ONE, "spin": true})
	if effects.size() < effect_limit:
		var burst_ball = Light.ball(self, Vector3(at.x, 0.8, at.y), 0.6, Color(cold, 0.9))
		effects.append({"node": burst_ball, "v": Vector3.ZERO, "ttl": 0.45, "life": 0.45, "gravity": false, "base": Vector3.ONE * 6.6, "grow": true, "tint": cold})
	if fx != null:
		fx.star(Vector3(at.x, 0.9, at.y), pale, 3.6, 0.36)
		fx.fire(Vector3(at.x, 0.7, at.y), cold, 6, 1.4, 0.7, 0.6, 1.8)
		fx.smoke(Vector3(at.x, 0.25, at.y), Color("cfeaff"), 10, 0.9, 2.2, 1.6, 0.15)
	emitter(Vector3(at.x, 0.8, at.y), pale, 30, 1.3, 3.6, 75.0, 0.16, -2.2, Vector3.UP)
	flash(Vector3(at.x, 1.2, at.y), color, 7.0, 0.7, 15.0)
	shake(0.55)

func magnet_flash(at: Vector2) -> void:
	# The field snapping on: a whirl of light on the floor, rings collapsing inwards onto the pilot from
	# wide, filings pulled in with them and arcs closing over the top like the lines of a magnet.
	var color = Rules.power_color("magnet")
	floor_mark(at, 7.0, Light.Mark.VORTEX, Color("ffb52e"), 1.1)
	for step in range(3):
		if effects.size() >= effect_limit:
			break
		var life = 0.5 + step * 0.14
		var ring = Light.ring(self, Vector3(at.x, 0.25 + step * 0.35, at.y), 3.2, 0.07, Color(color, 0.95))
		effects.append({"node": ring, "v": Vector3.ZERO, "ttl": life, "life": life, "gravity": false, "base": Vector3.ONE, "grow": false, "tint": color})
	for i in range(6):
		var lane = i * TAU / 6.0
		var out = Vector3(cos(lane), 0, sin(lane))
		var line: Array = []
		for k in range(9):
			var t = k / 8.0
			line.append(Vector3(at.x, 0.2, at.y) + out * sin(t * PI) * 1.9 + Vector3.UP * (2.2 * t))
		schedule(i * 0.03, func(): lasers.stroke(line, 0.05, color, 0.6))
	if fx != null:
		for i in range(26):
			var lane = randf() * TAU
			var from = Vector3(at.x + cos(lane) * 3.4, randf_range(0.15, 0.9), at.y + sin(lane) * 3.4)
			fx.emit("spark", from, (Vector3(at.x, 0.8, at.y) - from) * 2.4, color.lightened(0.2), 0.11, 0.03, 0.45, 0.0, 0.2, 0.12)
		fx.star(Vector3(at.x, 0.9, at.y), Color("fff0c0"), 2.8, 0.35)
	emitter(Vector3(at.x, 0.7, at.y), Color("ffe09a"), 16, 0.8, 2.6, 70.0, 0.16, -1.6, Vector3.UP)
	flash(Vector3(at.x, 1.1, at.y), color, 6.0, 0.55, 11.0)
	shake(0.3)

func weld_flash(positions: Array) -> void:
	# A welding torch on each brick: a white bead of light, a spray of sparks off it, and an arc that
	# jumps from one brick to the next as the wall is stitched up.
	var color = Rules.power_color("weld")
	var arc = Color("7dffc0")
	for index in range(positions.size()):
		if effects.size() + 2 >= effect_limit:
			return
		var at: Vector2 = positions[index]
		var spot = Vector3(at.x, 0.55, at.y)
		var bead = Light.ball(self, spot, 0.42, Color(arc, 0.95))
		effects.append({"node": bead, "v": Vector3(0, 0.6, 0), "ttl": 0.5, "life": 0.5, "gravity": false, "base": bead.scale})
		var halo = Light.ring(self, Vector3(at.x, 0.42, at.y), 0.4, 0.035, Color(color, 0.95))
		effects.append({"node": halo, "v": Vector3.ZERO, "ttl": 0.55, "life": 0.55, "gravity": false, "base": Vector3.ONE * 1.5, "grow": true, "tint": color})
		if index > 0:
			var before: Vector2 = positions[index - 1]
			if before.distance_to(at) < 2.2:
				schedule(index * 0.02, func(): lasers.stroke([Vector3(before.x, 0.6, before.y), spot], 0.04, arc, 0.35, 0.18))
		if index % 2 == 0:
			emitter(spot, Color("ffd98a"), 12, 0.6, 4.4, 80.0, 0.11, -8.0, Vector3.UP)
			if fx != null: fx.star(spot, Color("f2fff4"), 1.5, 0.3)
	if not positions.is_empty():
		var middle = Vector2.ZERO
		for at in positions:
			middle += at
		middle /= positions.size()
		floor_mark(middle, 7.0, Light.Mark.SEAL, arc, 0.9)
		flash(Vector3(middle.x, 1.0, middle.y), color, 5.5, 0.5, 12.0)

func thorns_flash(team: int) -> void:
	# Spikes of light standing up off every brick of that wall, for as long as they are out.
	var color = Color("d45cff")
	var half: int = brick_nodes.size() / 2
	for i in range(brick_nodes.size()):
		if (i < half) != (team == 0) or not brick_nodes[i].visible:
			continue
		if i % 2 != 0 or effects.size() + 1 >= effect_limit:
			continue
		var spike = Node3D.new()
		add_child(spike)
		spike.position = brick_nodes[i].position + Vector3(0, 0.5, 0)
		cone(spike, Vector3.ZERO, 0.13, 0.46, Color(color, 0.85), true, 6)
		for lean in [-1.0, 1.0]:
			var side = cone(spike, Vector3(0.13 * lean, -0.05, 0), 0.07, 0.28, Color(color.lightened(0.25), 0.85), true, 6)
			side.rotation.z = -0.45 * lean
		Light.ring(spike, Vector3(0, -0.2, 0), 0.26, 0.022, Color(color, 0.85))
		effects.append({"node": spike, "v": Vector3.ZERO, "ttl": Rules.THORNS_SECONDS, "life": Rules.THORNS_SECONDS, "gravity": false, "base": Vector3.ONE, "keep": true})
		if fx != null and i % 4 == 0:
			fx.star(spike.position + Vector3(0, 0.2, 0), color.lightened(0.4), 1.2, 0.35)
	# A wave of violet light down the wall as the spikes come up, so it is not just a
	# quiet change of scenery.
	var line: float = Rules.goal_center(team).y * 0.55
	floor_mark(Vector2(0, line), 15.0, Light.Mark.SHOCK, color, 0.65)
	if effects.size() < effect_limit:
		var wave = Light.ring(self, Vector3(0, 0.4, line), 1.0, 0.03, Color(color, 0.95))
		effects.append({"node": wave, "v": Vector3.ZERO, "ttl": 0.65, "life": 0.65, "gravity": false, "base": Vector3.ONE * 7.5, "grow": true, "tint": color})
	emitter(Vector3(0, 0.6, line), color, 26, 0.9, 3.4, 110.0, 0.18, -2.0, Vector3.UP)
	flash(Vector3(0, 1.0, line), color, 6.0, 0.55, 14.0)
	shake(0.3)

func plating_flash(team: int) -> void:
	# Crystal closes over the wall: a plate lights up on each brick and stays lit while the
	# plating holds, so both sides can see why the rounds are bouncing.
	var color = Rules.power_color("plating")
	var pale = Color("fff3c2")
	var middle = Vector2.ZERO
	var count = 0
	for i in range(brick_nodes.size()):
		var node: Node3D = brick_nodes[i]
		if not node.visible or (i < brick_nodes.size() / 2) != (team == 0):
			continue
		middle += Vector2(node.position.x, node.position.z)
		count += 1
	if count == 0:
		return
	middle /= count
	# A faceted crystal of light rises over every other brick of the wall (the new BIGORNA's frames come
	# down from above instead: crane_plating).
	for i in range(brick_nodes.size() if not steel_plating() else 0):
		var node: Node3D = brick_nodes[i]
		if not node.visible or (i < brick_nodes.size() / 2) != (team == 0) or i % 2 != 0 or effects.size() >= effect_limit:
			continue
		var crystal = Node3D.new()
		add_child(crystal)
		crystal.position = node.position + Vector3(0, 0.75, 0)
		cone(crystal, Vector3(0, 0.14, 0), 0.14, 0.28, Color(color, 0.85), true, 6)
		var under = cone(crystal, Vector3(0, -0.1, 0), 0.14, 0.2, Color(pale, 0.85), true, 6)
		under.rotation.x = PI
		effects.append({"node": crystal, "v": Vector3(0, 0.25, 0), "ttl": 0.9, "life": 0.9, "gravity": false, "base": Vector3.ONE, "keep": true, "spin_y": true})
	# The forge under the wall: a field of golden cells, columns of light at its corners and a wave.
	floor_mark(middle, 15.0, Light.Mark.SHOCK, color, 0.75)
	floor_mark(middle, 13.0, Light.Mark.SEAL, color, 1.2)
	for i in range(brick_nodes.size()):
		var node: Node3D = brick_nodes[i]
		if not node.visible or (i < brick_nodes.size() / 2) != (team == 0) or i % 5 != 0 or effects.size() >= effect_limit:
			continue
		var shaft = Light.rod(self, node.position + Vector3(0, 1.3, 0), 0.10, 2.6, Color(color, 0.95))
		shaft.material_override.set_shader_parameter("taper", 1.0)
		effects.append({"node": shaft, "v": Vector3.ZERO, "ttl": 0.8, "life": 0.8, "gravity": false, "base": Vector3.ONE, "keep": true})
		if fx != null:
			fx.sparks(node.position + Vector3(0, 0.5, 0), Color("ffc861"), 6, 5.0, 0.1, 0.5, Vector3.UP, 70.0, -9.0)
	if effects.size() < effect_limit:
		var sheet = Light.ring(self, Vector3(middle.x, 0.45, middle.y), 1.0, 0.03, Color(pale, 0.95))
		effects.append({"node": sheet, "v": Vector3.ZERO, "ttl": 0.7, "life": 0.7, "gravity": false, "base": Vector3.ONE * 7.0, "grow": true, "tint": color})
	flash(Vector3(middle.x, 1.2, middle.y), color, 6.5, 0.6, 13.0)

## PILHAGEM do GANCHO: enquanto as paredes trocam de lado, o braço-canhão faz-se âncora e lança-a
## presa à amarra à parede do outro lado; o molinete recolhe-a e o braço é canhão outra vez. Os outros
## robôs que usem a Pilhagem ficam com o efeito de sempre.
func plunder_anchor(rules, team: int, pilot: int) -> void:
	if pilot < 0 or pilot >= units.size() or rules == null:
		return
	var body: Node3D = (units[pilot] as Node3D).get_node_or_null("Body")
	if not AnchorShot.supports(body):
		return
	var far := Vector3.ZERO
	var count := 0
	for brick in rules.bricks:
		if int(brick.team) != team:
			var home: Vector2 = brick.get("home", brick.p)
			far += Vector3(home.x, 0.0, home.y)
			count += 1
	if count == 0:
		return
	far /= count
	far.y = 0.45
	var color = Rules.power_color("plunder")
	var shot = AnchorShot.new()
	shot.chain = true
	shot.start(self, body, 0.3)
	shot.fire(far, 0.35, 0.05, 0.45,
		func() -> void:
			flash(far + Vector3(0, 0.3, 0), color, 4.0, 0.4, 9.0)
			burst(Vector2(far.x, far.z), color, true)
			shake(0.35))

func plunder_land(team: int) -> void:
	# The two walls touch down on the far side: one thump per brick, and a wave across the
	# pair of them so the trade is read as one thing and not as eighty little ones.
	var color = Rules.power_color("plunder")
	for i in range(brick_nodes.size()):
		if effects.size() >= effect_limit:
			break
		if i % 3 != 0 or not brick_nodes[i].visible:
			continue
		var node: Node3D = brick_nodes[i]
		var ring = Light.ring(self, node.position + Vector3(0, 0.1, 0), 0.34, 0.03, Color(color, 0.9))
		effects.append({"node": ring, "v": Vector3.ZERO, "ttl": 0.45, "life": 0.45, "gravity": false, "base": Vector3.ONE * 1.8, "grow": true, "tint": color})
		if fx != null:
			fx.smoke(node.position + Vector3(0, 0.1, 0), Color("cbbfae"), 1, 0.35, 0.8, 0.2, 0.2)
	for side in [-1.0, 1.0]:
		floor_mark(Vector2(0, side * Rules.HALF_LENGTH * 0.62), 14.0, Light.Mark.SHOCK, color, 0.6)
	flash(Vector3(0, 1.2, 0), color, 7.0, 0.55, 18.0)
	shake(0.5)

func plunder_flash(team: int) -> void:
	# Two curtains of light cross the arena in opposite directions, dragging embers with
	# them, and every brick flashes as it changes hands.
	var color = Rules.power_color("plunder")
	var pale = Color("fff0c8")
	for side in [-1.0, 1.0]:
		if effects.size() + 2 >= effect_limit:
			break
		var curtain = Node3D.new()
		add_child(curtain)
		curtain.position = Vector3(0, 0, side * Rules.HALF_LENGTH * 0.7)
		var span: float = Rules.side_x(map.get("outline", "hex"), Rules.narrow_of(map)) * 2.0
		Light.curtain(curtain, Vector3(0, 0.05, 0), span, 3.4, Color(color, 0.95))
		Light.curtain(curtain, Vector3(0, 0.05, side * 0.35), span, 2.2, Color("ff9a2e", 0.8))
		Light.bar(curtain, Vector3(-span * 0.5, 0.1, 0), Vector3(span * 0.5, 0.1, 0), 0.10, Color(pale, 0.95))
		effects.append({"node": curtain, "v": Vector3(0, 0, -side * 9.0), "ttl": 0.72, "life": 0.72, "gravity": false, "base": Vector3.ONE, "keep": true})
		emitter(Vector3(0, 0.6, side * Rules.HALF_LENGTH * 0.7), pale, 22, 0.7, 3.4, 85.0, 0.2, -1.2, Vector3.UP)
	flash(Vector3(0, 1.6, 0), color, 7.0, 0.5, 16.0)
	shake(0.4)
	for index in range(brick_nodes.size()):
		if index % 4 != 0 or effects.size() >= effect_limit:
			continue
		var brick: Node3D = brick_nodes[index]
		var mark = Light.ring(self, Vector3(brick.position.x, 0.4, brick.position.z), 0.38, 0.03, Color(color, 0.9))
		effects.append({"node": mark, "v": Vector3(0, 0.6, 0), "ttl": 0.5, "life": 0.5, "gravity": false, "base": Vector3.ONE * 1.4, "grow": true, "tint": color})
		if fx != null:
			fx.star(brick.position + Vector3(0, 0.5, 0), pale, 1.0, 0.25)

func singularity_open(at: Vector2) -> void:
	# The moment the hole opens: the floor turns into a whirl under it, rings are caught on the way in and the dust lifts.
	var color = Color("9a4dff")
	floor_mark(at, 12.0, Light.Mark.VORTEX, color, Rules.SINGULARITY_PULL + 0.5)
	floor_mark(at, 9.0, Light.Mark.SHOCK, color, 0.5)
	for step in range(3):
		if effects.size() >= effect_limit:
			break
		# Three rings caught on the way in, staggered so the collapse reads at once.
		var width = 5.4 - step * 1.2
		var ring = Light.ring(self, Vector3(at.x, 0.4 + step * 0.22, at.y), 1.0, 0.03, Color("ffe6b8" if step == 0 else color, 0.95))
		effects.append({"node": ring, "v": Vector3(0, 0.35, 0), "ttl": 0.5 + step * 0.16, "life": 0.5 + step * 0.16, "gravity": false, "base": Vector3(width, 0.3, width)})
	if fx != null:
		fx.star(Vector3(at.x, 1.0, at.y), Color("e6ccff"), 4.0, 0.4)
		fx.fire(Vector3(at.x, 0.9, at.y), color, 6, 1.4, 0.6, 0.5, 1.4)
	dust(Vector3(at.x, 0.2, at.y), Color("c8b79a"), 10, 1.1, 2.2, 0.8)
	flash(Vector3(at.x, 0.9, at.y), color, 7.0, 0.45, 12.0)
	shake(0.4)

func singularity_wave(at: Vector2, index: int, seconds: float) -> void:
	# A shock front out of the sky. It comes down past the rim of the arena and closes on
	# the pilot, a bright band with a curtain of light hanging off it, sweeping everything
	# it passes over towards the core.
	var color = Color("a85cff")
	var pale = Color("ffeccb")
	if effects.size() + 3 >= effect_limit:
		return
	var front = Node3D.new()
	add_child(front)
	# The front starts just outside the rim, so it sweeps the arena and not the screen.
	var reach = Rules.HALF_LENGTH * 1.5
	Light.ring(front, Vector3.ZERO, 1.0, 0.012, Color(pale, 0.95))
	Light.ring(front, Vector3(0, 0.3, 0), 0.95, 0.008, Color(color, 0.8))
	# A low skirt under the band rather than hanging spokes: a slab sheared by the flat
	# scale reads as a stray bar, a second ring does not.
	Light.ring(front, Vector3(0, -0.22, 0), 1.0, 0.022, Color(color, 0.95))
	var sky = 4.6 - index * 1.1
	front.position = Vector3(at.x, sky, at.y)
	front.scale = Vector3(reach, 1.0, reach)
	# The default fade shrinks it to nothing: that is the sweep closing on the pilot.
	effects.append({"node": front, "v": Vector3(0, -(sky - 0.45) / seconds, 0), "ttl": seconds, "life": seconds, "gravity": false, "base": Vector3(reach, 1.0, reach)})
	# Light lifted off the floor all around the rim as the wave breaks over it, and arcs torn towards the core.
	for i in range(6):
		var angle = i * TAU / 6.0 + index * 0.4
		var edge = at + Vector2(cos(angle), sin(angle)) * (Rules.HALF_WIDTH * 0.85)
		var inward = (at - edge).normalized()
		emitter(Vector3(edge.x, 0.3, edge.y), color, 10, 0.75, 6.5, 22.0, 0.2, -1.0, Vector3(inward.x, 0.25, inward.y))
		schedule(i * 0.05, func(): lightning(Vector3(edge.x, 0.3, edge.y), Vector3(edge.x + inward.x * 3.0, 0.8, edge.y + inward.y * 3.0), color, 0.35, 0.3, 0.06))
	flash(Vector3(at.x, 2.4, at.y), color, 6.0 + index * 1.5, 0.3, 14.0)
	shake(0.3 + index * 0.12)

func singularity_swallow(at: Vector2) -> void:
	# One round going down the throat: a short bright lick around the core.
	if effects.size() >= effect_limit:
		return
	var ring = Light.ring(self, Vector3(at.x, 0.72, at.y), 0.6, 0.05, Color("fff0cf", 0.95))
	effects.append({"node": ring, "v": Vector3.ZERO, "ttl": 0.25, "life": 0.25, "gravity": false, "base": Vector3.ONE * 2.1})
	if fx != null:
		fx.star(Vector3(at.x, 1.0, at.y), Color("ffe2b0"), 1.8, 0.18)
	emitter(Vector3(at.x, 0.62, at.y), Color("ffd79a"), 6, 0.25, 2.4, 120.0, 0.16, 0.0, Vector3.UP)

func shock_pulse(at: Vector2) -> void:
	# A wave of electricity across the whole field, a web of lightning under the pilot, a bubble that
	# swells round it and arcs thrown out in every direction.
	var color = Color("6cc4ff")
	var pale = Color("eafaff")
	floor_mark(at, 21.0, Light.Mark.SHOCK, color, 0.8)
	floor_mark(at, 9.0, Light.Mark.WEB, color, 0.9, 12.0)
	for wave in range(2):
		if effects.size() >= effect_limit:
			break
		var ring = Light.ring(self, Vector3(at.x, 0.35 + wave * 0.15, at.y), 1.0, 0.028, Color(pale if wave == 0 else color, 0.95))
		effects.append({"node": ring, "v": Vector3.ZERO, "ttl": 0.7 + wave * 0.15, "life": 0.7 + wave * 0.15, "gravity": false, "base": Vector3.ONE * (9.0 + wave * 3.0), "grow": true, "tint": color})
	if effects.size() < effect_limit:
		var bubble = MeshInstance3D.new()
		var ball = SphereMesh.new()
		ball.radial_segments = 32
		ball.rings = 16
		bubble.mesh = ball
		bubble.material_override = shield_material(color, 6.0, 1.2)
		bubble.position = Vector3(at.x, 0.4, at.y)
		bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(bubble)
		effects.append({"node": bubble, "v": Vector3.ZERO, "ttl": 0.5, "life": 0.5, "gravity": false, "base": Vector3(5.0, 3.4, 5.0), "grow": true, "tint": color, "shield": 1.2})
	for k in range(7):
		var angle = k * TAU / 7.0 + randf_range(-0.25, 0.25)
		var tip = Vector3(at.x, 0.2, at.y) + Vector3(cos(angle), 0, sin(angle)) * randf_range(2.6, 4.6)
		schedule(k * 0.025, func(): lightning(Vector3(at.x, 0.8, at.y), tip, color, 0.36, 0.34, 0.07))
	if fx != null:
		fx.star(Vector3(at.x, 0.8, at.y), pale, 4.4, 0.34)
	emitter(Vector3(at.x, 0.5, at.y), pale, 26, 0.6, 8.0, 85.0, 0.16, -5.0, Vector3.UP)
	flash(Vector3(at.x, 1.2, at.y), color, 8.0, 0.4, 13.0)
	shake(0.45)

func rebuild_flash(positions: Array) -> void:
	# Each brick comes back inside a ring that closes on it, under a shaft of light, so the wall visibly grows again.
	var color = Color("7dff5a")
	var middle = Vector2.ZERO
	for at in positions:
		middle += at
		if effects.size() + 1 >= effect_limit:
			continue
		var ring = Light.ring(self, Vector3(at.x, 0.3, at.y), 0.62, 0.05, Color(color, 0.95))
		effects.append({"node": ring, "v": Vector3(0, 0.5, 0), "ttl": 0.6, "life": 0.6, "gravity": false, "base": Vector3.ONE * 2.2, "tint": color})
		var shaft = Light.rod(self, Vector3(at.x, 1.2, at.y), 0.15, 2.4, Color(color, 0.9))
		shaft.material_override.set_shader_parameter("taper", 1.0)
		effects.append({"node": shaft, "v": Vector3.ZERO, "ttl": 0.75, "life": 0.75, "gravity": false, "base": Vector3.ONE, "keep": true})
		if fx != null:
			fx.star(Vector3(at.x, 0.6, at.y), Color("eaffdc"), 1.5, 0.3)
			fx.embers(Vector3(at.x, 0.3, at.y), color, 5, 2.2, 0.18, 0.8, Vector3.UP, 30.0, 0.6)
	if not positions.is_empty():
		floor_mark(middle / positions.size(), 6.4, Light.Mark.SEAL, color, 0.9)

func build_sentry(team: int) -> Node3D:
	# A squat little gun platform: ceramic drum on a brass ring, a barrel that recoils, and
	# five pips of health around the collar so the rival can see how close it is to falling.
	var color = CYAN if team == 0 else CORAL
	var root = Node3D.new()
	add_child(root)
	# A glow on the floor marks it as yours from across the arena, the way a shot does.
	soft_disc(root, Vector3(0, 0.02, 0), Vector2(2.2, 2.2), Color(color, 0.4))
	if Robots.use_new("rosca_novo"):
		return new_sentry(root, color)
	var drum = Node3D.new()
	drum.name = "Drum"
	root.add_child(drum)
	# ROSCA's workshop build: a round copper drum with a toothed gear collar, a domed head
	# with a lit lens, and a riveter barrel with a coil spring out front. Tall enough not to
	# be taken for a bumper.
	# The Blender kit's sentry (fx_sentry_body / fx_sentry_gun): armoured gunmetal, a band of
	# the team's energy, a lit lens, a twin barrel that recoils.
	var paint = {"shell": Color("4f5866"), "glow": color, "dark": Color("22262f"), "metal": Color("a3aebb"), "wear": 0.55}
	Robots.prop(self, drum, "fx_sentry_body", ["fx_sentry_body"], paint.duplicate())
	var gun = Node3D.new()
	gun.name = "Gun"
	drum.add_child(gun)
	Robots.prop(self, gun, "fx_sentry_gun", ["fx_sentry_gun"], paint.duplicate())
	var flash = sphere(gun, Vector3(0, 0.6, 0.78), Vector3.ONE * 0.2, Color("fff2cf"), true)
	flash.name = "Flash"
	flash.scale = Vector3.ONE * 0.001
	for pip in range(Rules.TURRET_LIVES):
		var angle = -PI * 0.5 + (pip - (Rules.TURRET_LIVES - 1) * 0.5) * 0.36
		var light = sphere(root, Vector3(cos(angle) * 0.5, 0.34, sin(angle) * 0.5), Vector3.ONE * 0.075, Color(color, 0.95), true)
		light.name = "Pip%d" % pip
	return root

## The new ROSCA's sentry (tools/blender/rosca_novo.py, the kit's roscan_sentry_* parts): one of his
## miniguns on three threaded legs, hard hat and all, in his own colours with the team's on its eye,
## its band and its lights. It unfolds where it lands: the legs swing down and lift it, the barrels
## come down from pointing up, and spin. The same nodes as the old one (Drum, Gun, Flash, Pip0…).
const ROSCA_SKIN := 6
const SENTRY_HINGE := Vector3(0, 0.3, 0.15)      # where a leg turns, out from the hub
const SENTRY_AXIS := Vector3(0, 0.6, 0.06)       # the barrels' axis, along +Z
const SENTRY_FOLDED := 0.24                      # how much lower it sits with its legs up
const SENTRY_SCALE := 1.25                       # read from the arena's high camera

func new_sentry(root: Node3D, color: Color) -> Node3D:
	var paint: Dictionary = Robots.colors(ROSCA_SKIN, color)
	paint["glow"] = color.lightened(0.25)
	paint["wear"] = 0.3
	var piece := func(parent: Node3D, node_name: String, part: String) -> Node3D:
		var node := Node3D.new()
		node.name = node_name
		parent.add_child(node)
		if part != "":
			Robots.prop(self, node, "roscan_sentry_" + part, ["roscan_sentry_" + part], paint.duplicate())
		return node
	var base: Node3D = piece.call(root, "Base", "base")
	var hinges: Array = []
	for k in 3:
		var turn: Node3D = piece.call(base, "Leg%d" % k, "")
		turn.rotation.y = PI + TAU / 3.0 * k
		var hinge: Node3D = piece.call(turn, "Hinge", "leg")
		hinge.position = SENTRY_HINGE
		hinges.append(hinge)
	var drum: Node3D = piece.call(root, "Drum", "body")
	var gun: Node3D = piece.call(drum, "Gun", "")
	var pitch: Node3D = piece.call(gun, "Pitch", "")
	pitch.position = SENTRY_AXIS
	piece.call(pitch, "Rotor", "gun")
	var flash = sphere(gun, Vector3(0, 0.6, 0.78), Vector3.ONE * 0.2, Color("fff2cf"), true)
	flash.name = "Flash"
	flash.scale = Vector3.ONE * 0.001
	for pip in range(Rules.TURRET_LIVES):
		var angle = -PI * 0.5 + (pip - (Rules.TURRET_LIVES - 1) * 0.5) * 0.5
		var light = sphere(root, Vector3(cos(angle) * 0.265, 0.352, sin(angle) * 0.265), Vector3.ONE * 0.07, Color(color, 0.95), true)
		light.name = "Pip%d" % pip
	root.scale = Vector3.ONE * SENTRY_SCALE
	gun.set_meta("spin", 1.4)
	base.position.y = -SENTRY_FOLDED
	drum.position.y = -SENTRY_FOLDED
	pitch.rotation.x = -PI * 0.5
	var open := root.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for hinge in hinges:
		hinge.rotation.x = deg_to_rad(-100.0)
		open.tween_property(hinge, "rotation:x", 0.0, 0.42)
	open.tween_property(base, "position:y", 0.0, 0.42)
	open.tween_property(drum, "position:y", 0.0, 0.42)
	open.tween_property(pitch, "rotation:x", 0.0, 0.36).set_delay(0.28)
	return root

## A sentry's barrels (new_sentry): full speed on every shot, running down after it.
func spin_sentry(gun: Node3D, dt: float) -> void:
	var rotor: Node3D = gun.get_node_or_null("Pitch/Rotor")
	if rotor == null:
		return
	var speed: float = 1.0 if gun.position.z < -0.02 else maxf(0.0, float(gun.get_meta("spin", 0.0)) - dt * 1.1)
	gun.set_meta("spin", speed)
	rotor.rotate_object_local(Vector3.BACK, minf(speed, 1.0) * Robots.ROTOR_SPEED * dt)

func update_sentries(rules, dt: float) -> void:
	# Built when the ultimate puts them down, lit by their own health, and freed the moment
	# the rival shoots one apart.
	var alive: Array = []
	for data in rules.turrets:
		if not data.alive:
			continue
		alive.append(data.id)
		if not sentries.has(data.id):
			sentries[data.id] = build_sentry(int(data.team))
			sentries[data.id].set_meta("reload", float(data.cooldown))
			spawn_flash(data.p, CYAN if data.team == 0 else CORAL)
		var node: Node3D = sentries[data.id]
		node.position = Vector3(data.p.x, 0.0, data.p.y)
		var drum: Node3D = node.get_node("Drum")
		drum.rotation.y = atan2(data.aim.x, data.aim.y)
		var gun: Node3D = drum.get_node("Gun")
		# A round just left: kick the barrel back and light the muzzle.
		if float(data.cooldown) > float(node.get_meta("reload")) + 0.05:
			gun.position.z = -0.16
			gun.get_node("Flash").scale = Vector3.ONE * 1.0
			emitter(gun.get_node("Flash").global_position, Color("fff2cf"), 8, 0.28, 6.0, 20.0, 0.2, -1.0, Vector3(data.aim.x, 0.1, data.aim.y))
		node.set_meta("reload", float(data.cooldown))
		gun.position.z = lerpf(gun.position.z, 0.0, minf(dt * 16, 1))
		spin_sentry(gun, dt)
		gun.get_node("Flash").scale = gun.get_node("Flash").scale.lerp(Vector3.ONE * 0.001, minf(dt * 20, 1))
		for pip in range(Rules.TURRET_LIVES):
			node.get_node("Pip%d" % pip).visible = pip < int(data.hp)
	for id in sentries.keys():
		if not alive.has(id):
			sentries[id].queue_free()
			sentries.erase(id)

func spawn_flash(at: Vector2, color: Color) -> void:
	# A sentry arriving: it unfolds out of a seal of light, under a column that comes down with it.
	floor_mark(at, 4.0, Light.Mark.SEAL, color, 1.1)
	floor_mark(at, 5.0, Light.Mark.SHOCK, color, 0.5)
	if effects.size() + 1 < effect_limit:
		var column = Light.rod(self, Vector3(at.x, 2.4, at.y), 0.4, 4.8, Color(color, 0.95))
		column.material_override.set_shader_parameter("taper", 1.0)
		column.material_override.set_shader_parameter("coil", 0.6)
		effects.append({"node": column, "v": Vector3.ZERO, "ttl": 0.7, "life": 0.7, "gravity": false, "base": Vector3.ONE, "keep": true})
	if fx != null:
		fx.star(Vector3(at.x, 0.7, at.y), color.lightened(0.5), 3.0, 0.35)
	emitter(Vector3(at.x, 0.3, at.y), color, 18, 0.6, 5.0, 60.0, 0.18, -3.0, Vector3.UP)
	flash(Vector3(at.x, 0.8, at.y), color, 5.0, 0.4, 8.0)

func sentry_down(at: Vector2, team: int) -> void:
	# And leaving: the drum blows apart in a ball of fire.
	var color = CYAN if team == 0 else CORAL
	burst(at, color, true)
	if fx != null:
		fx.blast(Vector3(at.x, 0.5, at.y), Color("ff8a2a"), 1.1)
		fx.debris(Vector3(at.x, 0.6, at.y), [DARK, color, Color("8a8f98")], 14, 7.0, 0.14, 1.2)
	floor_mark(at, 5.0, Light.Mark.SHOCK, color, 0.5)
	dust(Vector3(at.x, 0.5, at.y), Color("5d5752"), 7, 1.2, 2.0, 0.8)
	flash(Vector3(at.x, 0.7, at.y), color, 7.0, 0.4, 9.0)
	scorch(at, 2.4, Color("ff7a2a"), 1.2)
	shake(0.45)

func update_power_effects(rules, dt: float) -> void:
	# Capes over the bricks and a curtain in front of a shielded goal.
	for team in range(2):
		var state: Dictionary = rules.powers[team]
		# The robot that cast what is running (a 3 v 3 wingman, or the leader).
		var who: int = casters[team]
		var dome_node: Node3D = power_nodes[team].get_node("Dome")
		dome_node.visible = state.dome_time > 0
		if dome_node.visible:
			var shell_mat: ShaderMaterial = dome_node.get_node("Shell").material_override
			shell_mat.set_shader_parameter("rise", clampf((Rules.DOME_SECONDS - state.dome_time) / 0.7, 0.0, 1.0))
			shell_mat.set_shader_parameter("strength", clampf(state.dome_time / 0.6, 0.0, 1.0))
		var sponge_node: Node3D = power_nodes[team].get_node("Sponge")
		sponge_node.visible = state.sponge_time > 0
		if sponge_node.visible:
			sponge_node.scale = Vector3.ONE * (1.0 + sin(clock * 7.0) * 0.03)
		var immune_node: Node3D = power_nodes[team].get_node("Immune")
		immune_node.visible = state.immune_time > 0
		if immune_node.visible:
			if who < units.size():
				looks.pulse(immune_node, state, units[who], dt)
		var cape: Node3D = power_nodes[team].get_node("Cape")
		cape.visible = state.mirror_time > 0
		if cape.visible:
			cape.scale = Vector3.ONE * (1.0 + sin(clock * 9.0) * 0.04)
		var walls: Node3D = power_nodes[team].get_node("Walls")
		walls.visible = state.walls_time > 0
		if walls.visible:
			# Rise out of the floor in the first third of a second, sink back at the end.
			var elapsed: float = Rules.WALLS_SECONDS - state.walls_time
			var height = clampf(minf(elapsed / 0.3, state.walls_time / 0.45), 0.04, 1.0)
			walls.scale = Vector3(1, height * lerpf(1.0, tall, 0.6), 1)
			walls.position.y = (height - 1.0) * 0.55
			# SALA DE ESPELHOS: the raised walls are lit, because they hand the rounds back.
			walls.get_node("Mirrors").visible = state.mirror_time > 0 or rules.combo_on(team, "mirror_walls")
		var charging: Node3D = power_nodes[team].get_node("Windup")
		charging.visible = state.ultimate_windup > 0
		var storm: bool = charging.visible and String(state.ultimate_id) in ["thunder", "b_spark"]
		roll_drums(team, units[who] if who < units.size() else null, maxf(1.0 - state.ultimate_windup / Rules.ULTIMATE_WINDUP, 0.001) if storm else 0.0)
		spread_wings(team, units[who] if who < units.size() else null, charging.visible or (state.ultimate_time > 0 and String(state.ultimate_id) in ["sun_ray", "sun_beam", "singularity"]),
			not charging.visible and String(state.ultimate_id) == "singularity")
		if charging.visible:
			# Winding up: a ring of light closes on the pilot and sparks rise out of it.
			var pilot: Vector2 = rules.players[who].p
			charging.position = Vector3(pilot.x, 0, pilot.y)
			var wind = clampf(1.0 - state.ultimate_windup / Rules.ULTIMATE_WINDUP, 0.0, 1.0)
			# Broad anticipation settles into a tight seal; the last beat is visually stronger.
			charging.scale = Vector3.ONE * lerpf(2.2, 0.95, smoothstep(0.0, 0.82, wind))
			charging.rotation.y = clock * lerpf(1.6, 5.2, wind)
			var glow: Color = Rules.power_color(String(state.ultimate_id))
			var identity: Dictionary = CombatFinish.signature_for(String(state.ultimate_id))
			var seal: MeshInstance3D = charging.get_node("Seal")
			var seal_mat: ShaderMaterial = seal.material_override
			seal_mat.set_shader_parameter("emblem", float(identity.emblem))
			seal_mat.set_shader_parameter("motif", float(identity.motif))
			seal_mat.set_shader_parameter("rank", identity.rank)
			seal_mat.set_shader_parameter("tint", identity.tint)
			seal_mat.set_shader_parameter("hot", glow.lightened(0.35))
			seal_mat.set_shader_parameter("strength", 0.4 + wind * 0.55)
			seal_mat.set_shader_parameter("detail_quality", 0.0 if quality_level == 0 else 1.0)
			if String(state.ultimate_id).begins_with("b_"):
				glow = glow.lerp(Color("fff4d8"), 0.15)
				charging.rotation.y = -clock * 5.5
				charging.scale.y = 1.25 + 0.15 * sin(clock * 18)
			# Keep the glyph centred on the animated chassis, independent of the
			# rotating/shrinking floor ring and whichever pilot cast it in 3v3.
			seal.global_transform = Transform3D(camera.global_basis.scaled(Vector3.ONE * lerpf(1.25, 0.95, wind)), to_global(cast_origin(pilot, who)))
			for part in charging.get_children():
				if part is MeshInstance3D:
					if part.name == "Seal": continue
					var energy = part.material_override
					if part.name == "Ground":
						energy.set_shader_parameter("progress", wind)
					if not (energy is ShaderMaterial and (energy.shader == ENERGY or Light.is_light(energy))):
						energy = ShaderMaterial.new()
						energy.shader = ENERGY
						part.material_override = energy
					energy.set_shader_parameter("tint", glow)
					energy.set_shader_parameter("strength", 0.35 + 0.65 * wind)
					energy.set_shader_parameter("detail_quality", 0.0 if quality_level == 0 else 1.0)
			if fmod(clock, 0.14) < dt:
				# Embers pulled up into the pilot, faster as the moment approaches.
				var ring_at = pilot + Vector2(cos(clock * 5.0), sin(clock * 5.0)) * lerpf(2.4, 0.8, wind)
				emitter(Vector3(ring_at.x, 0.15, ring_at.y), glow, 4 if quality_level == 0 else 8, 0.45, 1.6 + wind * 2.4, 16.0, 0.20, -2.5, Vector3.UP)
				flash(cast_origin(pilot, who), glow, 1.2 + wind * 3.5, 0.2, 6.0)
		if warm_frames <= 0:
			dim_beam_lamps(team)
		var ray: Node3D = power_nodes[team].get_node("SunRay")
		var firing_sun: bool = state.ultimate_time > 0 and String(state.ultimate_id) in ["sun_ray", "sun_beam"]
		ray.visible = firing_sun
		if firing_sun:
			# Out of the barrel, past the wall, and thick enough to swallow four bricks.
			var muzzle: Vector3 = muzzle_of(who)
			var aim: Vector2 = Rules.pilot_facing(map, who, rules.players[who].angle)
			var reach = 3.0 * (Rules.HALF_LENGTH + Rules.HALF_WIDTH)
			ray.position = muzzle
			ray.rotation.y = -aim.angle()
			var beat = 1.0 + sin(clock * 26.0) * 0.06
			var fade = clampf(state.ultimate_time / 0.25, 0.35, 1.0)
			# BIT DE ELITE's beam is the same sun drawn thin: about one brick across.
			var girth = beat * fade * (Rules.SUN_BEAM_HALF_WIDTH / Rules.SUN_RAY_HALF_WIDTH if String(state.ultimate_id) == "sun_beam" else 1.0) * (1.4 if rules.combo_on(team, "sun_ray_laser") else 1.0)
			ray.scale = Vector3(reach, girth, girth)
			var along = Vector3(aim.x, 0, aim.y)
			if fmod(clock, 0.1) < dt:
				emitter(muzzle, Color("ffe9a8"), 10, 0.4, 9.0, 24.0, 0.18, -1.5, along)
				shake(0.28)
				if fx != null:
					# Flames torn off the beam all the way down, and the sun itself burning at the barrel.
					fx.star(muzzle + along * 0.3, Color("fff4d2"), 5.0 * girth, 0.16)
					fx.glow(muzzle + along * 0.2, Color("ff9a2e"), 4.4 * girth, 0.18, 1.1)
					for k in range(7 if quality_level > 1 else 4):
						var spot = muzzle + along * randf_range(0.6, Rules.HALF_LENGTH * 1.9)
						if Rules.point_inside(self.walls, Vector2(spot.x, spot.z)):
							fx.emit("fire", spot + Vector3(randf_range(-0.6, 0.6), randf_range(-0.2, 0.5), randf_range(-0.6, 0.6)) * girth, along * 7.0 + Vector3(0, 1.4, 0), Color("ff7a1a"), 0.55 * girth, 1.5 * girth, 0.36, 0.0, 1.6, 0.0, 0.8, randf_range(-3.0, 3.0))
							fx.emit("spark", spot, along * 9.0 + Vector3(randf_range(-2, 2), randf_range(0.5, 3), randf_range(-2, 2)), Color("ffd06a"), 0.12, 0.02, 0.4, -4.0, 1.0, 0.12)
			# The ray lights the arena it crosses: a wide warm lamp down its length and a
			# white-hot one at the barrel.
			var down = Vector3(aim.x, 0, aim.y)
			place_beam_lamp(team, 0, muzzle + down * Rules.HALF_LENGTH * 0.9 + Vector3.UP * 1.6, Color("ffa04a"), 4.8 * fade, Rules.HALF_LENGTH * 2.1)
			place_beam_lamp(team, 1, muzzle + Vector3.UP * 0.6, Color("fff1d6"), 3.6 * fade, 6.5)
		var vortex: Node3D = power_nodes[team].get_node("Vortex")
		var collapsing: bool = state.ultimate_time > 0 and String(state.ultimate_id) == "singularity"
		vortex.visible = collapsing
		if collapsing:
			# The core swells and the disc spins faster as the collapse tightens; rings of
			# shock keep falling inwards, and the light bends the same way.
			var pilot: Vector2 = rules.players[who].p
			var draw_in = clampf(1.0 - state.ultimate_time / Rules.SINGULARITY_PULL, 0.0, 1.0)
			var glow: Color = Rules.power_color("singularity")
			tint_vortex(vortex, units[who] if who < units.size() else null)
			vortex.position = Vector3(pilot.x, 1.05, pilot.y)
			vortex.scale = Vector3.ONE * lerpf(0.6, 1.35, draw_in) * (1.0 + sin(clock * 24.0) * 0.03)
			vortex.get_node("Disc").rotation.y = clock * lerpf(2.6, 9.5, draw_in)
			vortex.get_node("Rim").scale = Vector3.ONE * (1.0 + sin(clock * 17.0) * 0.07)
			vortex.get_node("Halo").scale = Vector3.ONE * vortex.scale.x * 4.2 * (1.0 + sin(clock * 11.0) * 0.10)
			vortex.get_node("Core").scale = Vector3.ONE * lerpf(0.8, 1.15, draw_in)
			for i in range(4):
				var lance: Node3D = vortex.get_node("Lance%d" % i)
				lance.rotation.y = -(i * TAU / 4.0 + clock * lerpf(1.4, 5.0, draw_in))
				lance.position = Vector3(cos(-lance.rotation.y) * 1.05, 0, sin(-lance.rotation.y) * 1.05)
			if fmod(clock, 0.09) < dt and effects.size() + 3 < effect_limit:
				# Embers torn off the floor right where the wave is passing, all pulled in.
				var span = clampf(rules.singularity_front(team), 1.2, Rules.HALF_LENGTH)
				for spoke in range(2):
					var around = clock * 2.6 + spoke * PI
					var edge = pilot + Vector2(cos(around), sin(around)) * span
					var inward = (pilot - edge).normalized()
					emitter(Vector3(edge.x, 0.18, edge.y), Color("ffd79a"), 10, 0.55, 6.0 + draw_in * 6.0, 16.0, 0.26, 0.0, Vector3(inward.x, 0.14, inward.y))
				# And a ring around the core itself, drawn down to nothing.
				var wave = torus(self, Vector3(pilot.x, 0.75, pilot.y), 1.0, 0.07, Color(glow, 0.55), true)
				var width = lerpf(3.4, 1.6, draw_in)
				wave.scale = Vector3(width, 0.3, width)
				effects.append({"node": wave, "v": Vector3.ZERO, "ttl": 0.5, "life": 0.5, "gravity": false, "base": Vector3(width, 0.3, width)})
				flash(Vector3(pilot.x, 0.7, pilot.y), glow, 1.6 + draw_in * 3.0, 0.22, 7.5)
				shake(0.1 + draw_in * 0.22)
		var beam: Node3D = power_nodes[team].get_node("Beam")
		beam.visible = state.laser_time > 0
		if beam.visible:
			var origin: Vector2 = rules.players[who].p
			var heading: Vector2 = Rules.pilot_facing(map, who, rules.players[who].angle)
			lay_beam(beam, rules.laser_path(origin, heading, team), muzzle_of(who), state, team, dt)
		var twin: Node3D = power_nodes[team].get_node("Beam2")
		twin.visible = beam.visible and state.drone_time > 0 and rules.combo_on(team, "drone_laser")
		if twin.visible:
			# FOGO CRUZADO: the drone's own lance, from the other side of the arc.
			var angle: float = rules.drone_angle(team)
			lay_beam(twin, rules.laser_path(rules.drone_place(team), rules.forward_direction(team, angle), team), looks.barrel(team), state, -1, dt)
	looks.update(rules, dt)

func lay_beam(beam: Node3D, path: Array, muzzle: Vector3, state: Dictionary, lamps: int, dt: float) -> void:
	# The folded lance, leg by leg, from a barrel to where it dies. `lamps`: whose beam lamps it lights, or none.
	var flicker = 1.0 + sin(clock * 30.0) * 0.14
	# Firing ghost rounds it turns violet (it goes through the barriers); piercing, it burns wider and golden.
	var dye: String = "ghost" if state.ghost_time > 0 else ("pierce" if state.pierce_time > 0 else "laser")
	var girth: float = flicker * (1.45 if state.pierce_time > 0 else 1.0)
	var hue: Color = deep(Rules.power_color(dye)) if dye != "laser" else Color("ff2f45")
	if String(beam.get_meta("dye", "")) != dye:
		beam.set_meta("dye", dye)
		for tube in beam.find_children("*", "MeshInstance3D", true, false):
			tube.material_override.set_shader_parameter("tint", hue)
	for leg in range(Rules.LASER_BOUNCES + 1):
		var limb: Node3D = beam.get_node("Leg%d" % leg)
		limb.visible = leg < path.size() - 1
		if not limb.visible:
			continue
		var from: Vector2 = path[leg]
		# The first leg leaves the barrel and dips to the bricks' height; every leg
		# after it runs at that height, so the beam meets small bricks too.
		var start_y: float = flight
		if leg == 0:
			from = Vector2(muzzle.x, muzzle.z)
			start_y = muzzle.y
		var travel: Vector2 = path[leg + 1] - from
		var drop: float = flight - start_y
		# Each leg is modelled from 0 to 1 along +X, so it grows out of its corner.
		limb.position = Vector3(from.x, start_y, from.y)
		limb.rotation = Vector3(0.0, -travel.angle(), atan2(drop, travel.length()))
		limb.scale = Vector3(sqrt(travel.length_squared() + drop * drop), girth, girth)
		if leg == 0 and lamps >= 0:
			# The laser lights the floor along its path and burns bright where it lands.
			var length = travel.length()
			var mid = Vector3(from.x, 0.7, from.y) + Vector3(travel.x, 0, travel.y) * 0.5
			place_beam_lamp(lamps, 0, mid, hue.lightened(0.2), 4.6 * flicker, length * 0.6 + 2.6)
		if leg == path.size() - 2 and lamps >= 0:
			var landing: Vector2 = path[leg + 1]
			place_beam_lamp(lamps, 1, Vector3(landing.x, 0.55, landing.y), Color("ffc14a"), 5.0 * flicker, 4.2)
		if leg == path.size() - 2 and fx != null and fmod(clock, 0.05) < dt:
			# Where it lands: small yellow and orange sparks, thrown back off the hit.
			var hit: Vector2 = path[leg + 1]
			var back = Vector3(-travel.x, 0.6, -travel.y).normalized()
			var spot = Vector3(hit.x, flight, hit.y)
			fx.star(spot, Color("ffd0c0"), 2.2, 0.12)
			fx.glow(spot, hue, 1.9, 0.14, 1.1)
			fx.emit("fire", spot, back * 1.2 + Vector3(0, 0.8, 0), Color("ff4a2a") if dye == "laser" else hue, 0.4, 1.0, 0.26, 0.0, 2.0, 0.0, 0.4, randf_range(-3.0, 3.0))
			fx.sparks(spot, Color("ffb03f"), 5, 8.0, 0.09, 0.32, back, 60.0, -7.0)
			fx.star(muzzle, Color("ffd0c8"), 1.8, 0.1)


func build_power_effects() -> void:
	# Built once, hidden until a power turns them on.
	power_nodes.clear()
	for team in range(2):
		var root = Node3D.new()
		add_child(root)
		power_nodes.append(root)
		var cape = Node3D.new()
		cape.name = "Cape"
		root.add_child(cape)
		for data in Rules.map_bricks(map):
			if data.team != team:
				continue
			hologram(cape, data, Vector3(0.68, 0.84, 0.44), Color("35d8ff"))
		cape.hide()
		var walls = Node3D.new()
		walls.name = "Walls"
		root.add_child(walls)
		# Steel blocks from the Blender kit (fx_wall_block), laid end to end along each slab,
		# with the team's energy running along them.
		var wall_paint = {"shell": Color("5b6573"), "metal": Color("9aa7b5"), "glow": CYAN if team == 0 else CORAL,
			"dark": Color("262b36"), "wear": 0.55}
		for slab in Rules.team_walls(team, map):
			var a = Vector3(slab.a.x, 0.0, slab.a.y)
			var b = Vector3(slab.b.x, 0.0, slab.b.y)
			var span = a.distance_to(b)
			if span < 0.01:
				continue
			var along = (b - a) / span
			var count = maxi(1, int(round(span / 0.5)))
			for k in range(count):
				var block = Node3D.new()
				walls.add_child(block)
				block.transform = Transform3D(Basis(along, Vector3.UP, along.cross(Vector3.UP)).scaled(Vector3(span / count / 0.5, 1.0, Rules.BARRIER_RADIUS * 2.0 / 0.34)), a.lerp(b, (k + 0.5) / count))
				Robots.prop(self, block, "fx_wall_block", ["fx_wall_block"], wall_paint.duplicate())
		var mirrors = Node3D.new()
		mirrors.name = "Mirrors"
		walls.add_child(mirrors)
		for slab in Rules.team_walls(team, map):
			if slab.a.distance_to(slab.b) < 0.01:
				continue
			var middle: Vector2 = (slab.a + slab.b) * 0.5
			var sheet = Light.curtain(mirrors, Vector3(middle.x, 0.02, middle.y - signf(middle.y) * (Rules.BARRIER_RADIUS + 0.03)), slab.a.distance_to(slab.b), 1.45, Color("35d8ff", 0.95))
			sheet.rotation.y = -(slab.b - slab.a).angle()
		mirrors.hide()
		walls.hide()
		var ray = Node3D.new()
		ray.name = "SunRay"
		root.add_child(ray)
		# Modelled from 0 to 1 along +X: a wide corona of fire, the body of the sun with two coils of
		# light wound round it, and a white core (see light_shapes.gd). They all run away from the gun.
		for layer in [[0.98, Color("ff5a12", 0.75), 0.8, 0.0, 0.2], [0.66, Color("ff9a1e", 1.0), 1.3, 0.34, 0.7], [0.34, Color("ffe27a", 1.0), 2.0, 0.0, 1.0]]:
			var tube = Light.rod(ray, Vector3(0.5, 0, 0), layer[0], 1.0, layer[1])
			tube.rotation.z = -PI * 0.5
			tube.material_override.set_shader_parameter("flow", layer[2])
			tube.material_override.set_shader_parameter("coil", layer[3])
			tube.material_override.set_shader_parameter("heat", layer[4])
		var spiral = Node3D.new()
		spiral.name = "Spiral"
		ray.add_child(spiral)
		for i in range(4):
			var halo = Node3D.new()
			halo.name = "Ring%d" % i
			ray.add_child(halo)
		ray.hide()
		var vortex = Node3D.new()
		vortex.name = "Vortex"
		root.add_child(vortex)
		# A hole, not a light: an opaque black core, a searing rim around it, three discs of
		# light lying flat, and four lances bent around the edge.
		var halo_ball = Light.ball(vortex, Vector3.ZERO, 1.9, Color("8a3cff", 0.85))
		halo_ball.name = "Halo"
		halo_ball.set_meta("size", halo_ball.scale)
		var core = sphere(vortex, Vector3.ZERO, Vector3.ONE * 0.78, Color("04050a"), false)
		core.name = "Core"
		var rim = Light.ring(vortex, Vector3.ZERO, 0.56, 0.055, Color("ffe9c4"))
		rim.name = "Rim"
		rim.rotation.x = 0.16
		var disc = Node3D.new()
		disc.name = "Disc"
		vortex.add_child(disc)
		for i in range(3):
			var ring = Light.ring(disc, Vector3(0, -0.04 * i, 0), 0.92 + i * 0.40, 0.075 - i * 0.012, Color(Color("b04dff"), 0.95 - i * 0.12))
			ring.name = "Ring%d" % i
			ring.rotation.x = 0.13 + i * 0.05
			ring.material_override.set_shader_parameter("flow", 3.0)
		for i in range(4):
			var angle = i * TAU / 4.0
			var lance = Node3D.new()
			vortex.add_child(lance)
			lance.position = Vector3(cos(angle) * 1.05, 0, sin(angle) * 1.05)
			Light.bar(lance, Vector3(-0.6, 0, 0), Vector3(0.6, 0, 0), 0.045, Color("ffd79a"))
			lance.name = "Lance%d" % i
			lance.rotation.y = -angle
		vortex.hide()
		var windup = Node3D.new()
		windup.name = "Windup"
		root.add_child(windup)
		# Built once: the selected ultimate's glyph stays upright inside the closing ring.
		var seal = MeshInstance3D.new()
		seal.name = "Seal"
		var seal_mesh = QuadMesh.new()
		seal_mesh.size = Vector2(1.65, 1.65)
		seal.mesh = seal_mesh
		seal.rotation.x = -PI * 0.5
		seal.position.y = 0.065
		seal.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var seal_mat = ShaderMaterial.new()
		seal_mat.shader = CombatFinish.FRONT
		seal_mat.set_shader_parameter("age", 0.25)
		seal.material_override = seal_mat
		windup.add_child(seal)
		Light.ring(windup, Vector3(0, 0.5, 0), 0.95, 0.045, Color(GOLD, 0.95))
		for i in range(4):
			var angle = i * TAU / 4
			Light.rod(windup, Vector3(cos(angle) * 0.95, 0.7, sin(angle) * 0.95), 0.06, 1.0, Color(GOLD, 0.95)).material_override.set_shader_parameter("taper", 1.0)
		# The seal on the floor makes the cast readable before the bright discharge, even from above.
		var ground = Light.mark(windup, Vector3(0, 0.055, 0), Vector2(3.0, 3.0), Light.Mark.SEAL, Color(GOLD, 0.95))
		ground.name = "Ground"
		ground.visible = floor_marks
		windup.hide()
		# One unit-long lance per leg of the folded beam, each placed every frame; the second one is the drone's.
		for lance_name in ["Beam", "Beam2"]:
			var beam = Node3D.new()
			beam.name = lance_name
			root.add_child(beam)
			for leg in range(Rules.LASER_BOUNCES + 1):
				var limb = Node3D.new()
				limb.name = "Leg%d" % leg
				beam.add_child(limb)
				# A blaster held down: not one long beam but bolts streaming one after another, each a glow, a dense body and a
				# white core (fx_light.gdshader, "rajada").
				for layer in [[0.24, Color("ff1f3a", 0.55), 1.0, 0.0, 0.0], [0.115, Color("ff2a44", 1.0), 2.2, 0.0, 1.0]]:
					var tube = Light.rod(limb, Vector3(0.5, 0, 0), layer[0], 1.0, layer[1])
					tube.rotation.z = -PI * 0.5
					tube.material_override.set_shader_parameter("flow", layer[2])
					tube.material_override.set_shader_parameter("coil", layer[3])
					tube.material_override.set_shader_parameter("heat", layer[4])
					tube.material_override.set_shader_parameter("rajada", 3.1)
					if layer[4] > 0.5:
						tube.material_override.set_shader_parameter("body", 0.62)
			beam.hide()
		# The shields. Dome: a shell of light over the wall. Sponge: a golden skin over the bricks.
		# Adrenaline: a pulse under the pilot (power_looks.gd builds the rest of it).
		var bank = Vector2.ZERO
		var banked = 0
		for data in Rules.map_bricks(map):
			if data.team == team:
				bank += data.p
				banked += 1
		bank /= maxf(banked, 1)
		var dome = Node3D.new()
		dome.name = "Dome"
		root.add_child(dome)
		# The dome: a hexagon lattice of light rising over the wall (shaders/fx_shield).
		var shell = MeshInstance3D.new()
		shell.name = "Shell"
		var half_sphere = SphereMesh.new()
		half_sphere.radius = 0.5
		half_sphere.height = 1.0
		half_sphere.is_hemisphere = true
		half_sphere.radial_segments = 48
		half_sphere.rings = 16
		shell.mesh = half_sphere
		shell.position = Vector3(bank.x, 0.0, bank.y)
		shell.scale = Vector3(Rules.HALF_WIDTH * 2.2, 5.2, 4.6)
		shell.material_override = shield_material(deep(Rules.power_color("dome")), 11.0)
		shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dome.add_child(shell)
		Light.ring(dome, Vector3(bank.x, 0.07, bank.y), 1.0, 0.022, Color("4fd8ff", 0.95)).scale = Vector3(Rules.HALF_WIDTH * 1.1, 1.0, 2.3)
		dome.hide()
		var sponge = Node3D.new()
		sponge.name = "Sponge"
		root.add_child(sponge)
		for data in Rules.map_bricks(map):
			if data.team != team:
				continue
			hologram(sponge, data, Vector3(0.66, 0.78, 0.42), Color("ffc61a"))
		sponge.hide()
		var halo_node = Node3D.new()
		halo_node.name = "Immune"
		root.add_child(halo_node)
		var blessed = Light.mark(halo_node, Vector3(0, 0.07, 0), Vector2(2.9, 2.9), Light.Mark.SEAL, Color(IMMUNE_GLOW, 0.95))
		blessed.name = "Ground"
		blessed.visible = floor_marks
		var spin_ring = Light.ring(halo_node, Vector3(0, 1.0, 0), 0.86, 0.03, Color("ff7d9c", 0.95))
		spin_ring.name = "Orbit"
		spin_ring.rotation.x = 1.1
		# The bubble: a lattice of white light around the pilot.
		var bubble = MeshInstance3D.new()
		bubble.name = "Bubble"
		var ball_mesh = SphereMesh.new()
		ball_mesh.radius = 0.5
		ball_mesh.height = 1.0
		ball_mesh.radial_segments = 32
		ball_mesh.rings = 16
		bubble.mesh = ball_mesh
		bubble.position = Vector3(0, 1.0, 0)
		bubble.scale = Vector3(1.9, 2.3, 1.9)
		bubble.material_override = shield_material(IMMUNE_GLOW, 6.0, 0.95)
		bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		halo_node.add_child(bubble)
		halo_node.hide()
		# Everything these standing effects are built from is energy, not flat colour (the
		# steel walls excepted).
		for piece in root.get_children():
			if piece.name != "Walls":
				energize(piece)
	looks.build(power_nodes)


func world_at(screen: Vector2) -> Vector2:
	var point = Plane(Vector3.UP, 0.58).intersects_ray(camera.project_ray_origin(screen), camera.project_ray_normal(screen))
	return Vector2(point.x, point.z) if point != null else Vector2.ZERO

# Basic feedback uses a bounded reusable pool, separate from the elaborate ultimate VFX.
func feedback_chip(at: Vector3, velocity: Vector3, tint: Color, life: float, size: Vector3, debris: bool = false) -> void:
	# Muzzle sparks and impact chips come from the GPU batches: a chip is written once and
	# animated by its shader, so a volley costs no nodes and no per-frame work.
	if fx == null:
		return
	if debris:
		fx.emit("debris", at, velocity, tint.darkened(0.15), size.x, 0.0, life * 2.2, -9.0, 0.0, 0.0, 0.0, 10.0)
	else:
		fx.emit("spark", at, velocity, tint, size.x * 1.8, size.x * 0.3, life * 1.8, -2.0, 2.0, 0.08)

func shot_feedback(team: int, local: bool = false, pilot: int = -1) -> void:
	# FIRE: the gun snaps back, the barrel flashes with a shape and a direction, and the
	# arena answers for a moment. Everything starts on the frame the shot is made. `pilot`:
	# which robot fired, when it is not the team's leader (the 3 v 3 wingmen).
	if pilot < 0 or pilot >= units.size():
		pilot = team
	shot_age[pilot] = 0.0
	var form := form_of(pilot)
	if ShotForms.blade(form):
		slash(pilot, team, form, local)
		return
	var shooter = Motion.of(units[pilot].get_node("Body"))
	if shooter != null:
		shooter.fire(form)
	var gun: Node3D = units[pilot].get_node("Body/Gun")
	gun.get_node("Flash").scale = Vector3.ONE * (0.42 if form == ShotForms.BURST else 0.001)
	var origin = muzzle_of(pilot)
	var direction = ahead_of(units[pilot])
	if units[pilot].get_node("Body").has_meta("twin"):
		twin_side[pilot] = -float(twin_side.get(pilot, -1.0))
		if twin_side[pilot] < 0.0:
			var right: Vector3 = direction.cross(Vector3.UP).normalized()
			origin -= right * 2.0 * (origin - units[pilot].position).dot(right)
	if fx != null and form != ShotForms.BURST:
		fx.release(form, origin, direction, shot_colors[team], int(feel.get_value("muzzle_spark_amount") * (1.0 if local else 0.6)))
	elif fx != null:
		var spark_count = int(feel.get_value("muzzle_spark_amount") * (1.0 if local else 0.6))
		fx.muzzle(origin, direction, shot_colors[team], feel.get_value("muzzle_flash_duration"), spark_count, feel.get_value("muzzle_flash_size") * (1.0 if local else 0.8) * (0.52 if chase_seat != Seat.BEHIND else 1.0))
	if chase_seat != Seat.BEHIND:
		# From this close the flash lights the robot, its bricks and the floor.
		flash(origin + direction * 0.25, shot_colors[team], 1.5 if local else 1.2, 0.07, 4.2)
	# A lamp for a few frames, where the budget allows (never on a phone's lighter profiles).
	elif local and light_cap() >= 2:
		flash(origin, shot_colors[team], 1.1, 0.05, 3.0)
	if local:
		shake_level(GameFeel.Level.SHOT, -direction)

## Quem traz uma lâmina não dispara: corta o ar, de um lado ao outro, e é o corte que voa. O golpe é do animador (robot_motion.gd,
## cut), o arco de luz de laser_bolts.gd.
func slash(pilot: int, team: int, form: int, local: bool) -> void:
	var unit: Node3D = units[pilot]
	var mover = Motion.of(unit.get_node("Body"))
	var side: float = mover.cut() if mover != null else -float(cut_side.get(pilot, -1.0))
	cut_side[pilot] = side
	var way: Vector3 = ahead_of(unit)
	var across: Vector3 = way.cross(Vector3.UP).normalized() * side
	var color: Color = shot_colors[team]
	# (Through the pilot's own eyes the arc passes right in front of them: half the light.)
	lasers.sweep(unit, 1.0, way, side, form, Color(color, 0.45 if chase_seat == Seat.EYES and local else 1.0))
	if form == ShotForms.KATANA:
		for turn in [-FAN_ANGLE, FAN_ANGLE]:
			fan_serial = (fan_serial + 1) % 500
			var heading: Vector3 = way.rotated(Vector3.UP, turn)
			fan_cuts.append({"id": -1000 - fan_serial, "at": unit.position + heading * 0.9 + Vector3.UP * 0.95, "v": heading * FAN_SPEED,
				"left": FAN_LIFE, "color": color, "team": CYAN if team == 0 else CORAL, "side": 1.0 if turn > 0.0 else -1.0})
	if fx != null:
		for i in fx.scale_count(5 if local else 3):
			var a := randf_range(-1.0, 0.9)
			var out: Vector3 = (way * cos(a) - across * sin(a)).normalized()
			fx.emit("spark", unit.position + Vector3.UP * randf_range(0.8, 1.2) + out * randf_range(0.9, 1.3), (out * 2.0 - across * 6.0 * cos(a)) + Vector3.UP * randf_range(-0.5, 1.2), color.lightened(0.35), 0.10, 0.02, randf_range(0.12, 0.24), -3.0, 3.0, 0.10)
	if chase_seat != Seat.BEHIND:
		flash(unit.position + way * 0.9 + Vector3.UP * 1.0, color, 1.4 if local else 1.1, 0.09, 4.2)
	elif local and light_cap() >= 2:
		flash(unit.position + way * 0.8 + Vector3.UP * 0.9, color, 1.0, 0.07, 3.0)
	if local:
		shake_level(GameFeel.Level.SHOT, -across)

## Os cortes dos lados do leque voam por conta própria e apagam-se ao fim de FAN_LIFE (laser_bolts.gd deixa-os morrer).
func _fly_fan(dt: float) -> void:
	for k in range(fan_cuts.size() - 1, -1, -1):
		var cut: Dictionary = fan_cuts[k]
		cut.left -= dt
		if cut.left <= 0.0:
			fan_cuts.remove_at(k)
			continue
		cut.at += cut.v * dt
		lasers.fly(cut.id, cut.at, cut.v, 0, 0, cut.color, cut.team, false, false, dt, ShotForms.KATANA, cut.side)

## O que atira um piloto (shot_forms.gd): rajadas, cortes, brocas, seringas…
func form_of(pilot: int) -> int:
	return ShotForms.of(int(unit_skins[pilot])) if pilot >= 0 and pilot < unit_skins.size() else ShotForms.BURST

## O que é uma bala que acabou de aparecer: a de quem a atirou, menos a do drone e a das sentinelas, que são armas.
func form_in_air(rules, ball: Dictionary, shooter: int) -> int:
	if looks.from_drone(rules, ball):
		return ShotForms.BURST
	var from: float = ball.p.distance_to(rules.players[shooter].p) if shooter < rules.players.size() else 0.0
	for turret in rules.turrets:
		if turret.alive and int(turret.team) == int(ball.owner) and not ball.has("pilot") and ball.p.distance_to(turret.p) < from:
			return ShotForms.BURST
	return ShotForms.flies(form_of(shooter))

func impact_feedback(event: Dictionary) -> void:
	# IMPACT: exactly where the shot met something, in that thing's own language.
	var kind = String(event.kind)
	var broken = kind == "brick"
	var shield = kind in ["mirror", "player_hit"] or event.get("soaked", false)
	var tint: Color = shot_colors[int(event.get("team", 0))] if shield or kind.begins_with("brick") else GOLD
	var at: Vector2 = event.p
	var heading2: Vector2 = event.get("heading", Vector2.ZERO)
	var heading = Vector3(heading2.x, 0, heading2.y)
	var origin = Vector3(at.x, 0.5, at.y)
	var material = "shield" if shield else ("brick" if kind.begins_with("brick") else ("metal" if event.get("surface", "") == "obstacle" else "wall"))
	if fx != null:
		fx.impact(origin, heading, tint, material, feel.count("impact_particle_amount", quality_level), feel.get_value("impact_flash_size"))
		if broken:
			var brick_color: Color = tint
			fx.break_apart(origin, heading, [theme.get("block_alt", CREAM), brick_color, brick_color.darkened(0.35)], feel.count("destruction_particle_amount", quality_level))
	# What a blade threw leaves its cut: a line of light across whatever it met.
	var thrower: int = 1 - int(event.get("team", 0)) if kind.begins_with("brick") else int(event.get("team", 0))
	if ShotForms.blade(form_of(thrower)) and heading != Vector3.ZERO:
		var across: Vector3 = (heading.cross(Vector3.UP).normalized() + Vector3.UP * (0.45 if randf() < 0.5 else -0.45)).normalized() * (0.62 if broken else 0.46)
		lasers.stroke([origin - across, origin + across], 0.050, shot_colors[thrower].lightened(0.25), 0.17)
	if kind == "brick_hit" and event.has("brick_id"):
		# The hit is confirmed on the brick itself: it jumps, and a little harder the closer
		# it is to falling.
		brick_reactions[int(event.brick_id)] = 0.14
	if broken:
		hitstop(feel.get_value("hitstop_destroy"))
		shake_level(GameFeel.Level.DESTROY, heading)
	elif material != "wall":
		shake_level(GameFeel.Level.IMPACT, heading, 0.6)
	if event.get("defense_open", false):
		defense_falls(int(event.team), tint)

func defense_falls(team: int, tint: Color) -> void:
	# The last brick: CRACK, a beat of stillness, then the goal's shield gives way in a
	# pulse and the goal itself lights up. The match should feel different from here on.
	hitstop(feel.get_value("hitstop_last_brick"))
	shake_level(GameFeel.Level.DESTROY, Vector3.ZERO, feel.get_value("camera_last_brick_strength") / maxf(feel.get_value("camera_destroy_strength"), 0.001))
	var centre: Vector2 = Rules.goal_center(team)
	var spot = Vector3(centre.x, 0.1, centre.y)
	schedule(feel.get_value("hitstop_last_brick"), func():
		if fx != null:
			fx.pulse(spot, tint.lightened(0.2), 1.6, 0.5)
			fx.sparks(spot + Vector3(0, 0.4, 0), tint.lightened(0.3), 14, 6.0, 0.12, 0.4, Vector3.UP, 70.0)
		if effects.size() < effect_limit:
			var ring = torus(self, spot, 1.1, 0.045, tint, true)
			effects.append({"node": ring, "v": Vector3.ZERO, "ttl": 0.45, "life": 0.45, "gravity": false, "base": Vector3.ONE * 2.2, "grow": true, "tint": tint}))

func goal_scored(team_scoring: int, spot: Vector3) -> void:
	# The biggest normal payoff of a match: a longer hold, the effects slowed for a beat,
	# the strongest shake, and the goal erupting.
	hitstop(feel.get_value("hitstop_goal"))
	dilate(0.45, 0.55)
	shake_level(GameFeel.Level.DECISIVE, Vector3(0, 0, -1 if team_scoring == 0 else 1))
	var color = CYAN if team_scoring == 0 else CORAL
	if fx != null:
		fx.pulse(spot, color, 2.6, 0.7)
		fx.star(spot + Vector3(0, 0.6, 0), Color(1, 0.97, 0.9), 1.6, 0.25)
		fx.sparks(spot + Vector3(0, 0.4, 0), color.lightened(0.3), 26, 9.0, 0.16, 0.6, Vector3.UP, 80.0)
		fx.embers(spot, color, 16, 3.0, 0.2, 0.9, Vector3.UP, 60.0, -1.5)
	flash(spot + Vector3(0, 1.0, 0), color, 3.0, 0.3, 7.0)
	light_field(color.lerp(GOLD, 0.3), 1.0, 1.2)
	# Fireworks over the goal, one after another, and confetti coming down on the field.
	var palette = [color, GOLD, Color(1, 0.97, 0.92), color.lightened(0.3)]
	for i in range(7 if quality_level > 0 else 4):
		fireworks.append([0.12 + i * 0.26, spot + Vector3(randf_range(-3.5, 3.5), randf_range(3.5, 6.5), randf_range(-1.5, 1.5)), palette[i % palette.size()]])
	if fx != null:
		for i in range(6 if quality_level > 0 else 3):
			var at = Vector3(randf_range(-4.0, 4.0), 5.5, spot.z * randf_range(0.2, 0.9))
			fx.embers(at, palette[i % palette.size()], 14, 1.2, 0.12, 2.4, Vector3.DOWN, 120.0, -0.4)

func ultimate_accent(at: Vector2, id: String, pilot: int = -1) -> void:
	# Small silhouette accents augment, rather than replace, each themed main effect.
	var tint = deep(Rules.power_color(id))
	# The release itself lights the field and keeps the room dim for a beat.
	hold_mood(1.4)
	light_field(tint.lightened(0.2), 0.8, 0.5)
	var origin = cast_origin(at, pilot)
	var count = 5 if quality_level == 0 else 9
	var rising = id in ["bloom", "meteors", "sun_ray", "sun_beam", "volley", "sentries", "b_hail", "b_patch"]
	var inward = id in ["singularity", "plunder", "b_aim"]
	for i in range(count):
		var a = float(i) / count * TAU
		var radial = Vector3(cos(a), 0, sin(a))
		feedback_chip(origin + radial * (0.95 if inward else 0.22), radial * (-2.0 if inward else 2.4) + Vector3.UP * (2.3 if rising else 0.55), tint, 0.24, Vector3(0.055, 0.22 if rising else 0.055, 0.12))
	shake(0.30)

## A skin of light over a brick (the mirror cape, the sponge): the faces see-through and the edges burning.
func hologram(parent: Node3D, brick: Dictionary, size: Vector3, color: Color) -> void:
	var skin = MeshInstance3D.new()
	var shape = BoxMesh.new()
	shape.size = size
	skin.mesh = shape
	if not materials.has("holo" + str(color)):
		var mat = ShaderMaterial.new()
		mat.shader = preload("res://shaders/fx_holo.gdshader")
		mat.set_shader_parameter("tint", color)
		materials["holo" + str(color)] = mat
	skin.material_override = materials["holo" + str(color)]
	skin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(skin)
	skin.position = Vector3(brick.p.x, stand + size.y * 0.5 + 0.02, brick.p.y)
	skin.rotation.y = -brick.rotation
