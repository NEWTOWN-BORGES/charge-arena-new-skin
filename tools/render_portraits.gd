extends SceneTree
# Renders the HUD portraits from the real robot models (needs a GPU; omit --headless):
#   godot -s tools/render_portraits.gd
#   ONLY=0,9,20 godot -s tools/render_portraits.gd     (just those cast skins, after a redesign)
# Writes art/robots/portraits/cast_<skin>.png and road_<kind>.png, each with a _dizzy twin,
# and for every hard skin a cast_<skin>_dark.png: the locked silhouette with only its neon lit
# (then run tools/glow_dark_portraits.py to bloom that neon).
#   LADO=1536 PASTA=.qa/bustos/ ...    larger, and somewhere else (the busts tools/art/arena_badges.py composes).
const View = preload("res://scripts/presentation/arena_view.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const Motion = preload("res://scripts/presentation/robot_motion.gd")
static var SIZE: int = int(OS.get_environment("LADO")) if OS.get_environment("LADO") != "" else 512
static var OUT: String = "res://" + (OS.get_environment("PASTA") if OS.get_environment("PASTA") != "" else "art/robots/portraits/")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# ROBOS_NOVOS=bit_novo,broto_novo: estes robôs vestidos com o modelo novo (as imagens das versões
	# com essas marcas, que tools/export_apk.sh vai buscar a art/<marca>/portraits/).
	Robots.force_new = Array(OS.get_environment("ROBOS_NOVOS").split(",", false))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.size = Vector2i(SIZE, SIZE)
	root.transparent_bg = true
	root.use_hdr_2d = false
	var world = WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
	# The studio light of the Blender renders, AgX like them.
	world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	root.add_child(world)
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	blender_studio(root, Vector3(-0.95, 0.42, -3.75), world.environment)
	var camera = Camera3D.new()
	camera.fov = 26
	root.add_child(camera)
	camera.position = Vector3(-0.95, 1.68, -3.75)
	camera.look_at(Vector3(0, 1.28, 0))
	var view = View.new()
	view.quality_level = 2
	root.add_child(view)
	var stage = Node3D.new()
	root.add_child(stage)
	var jobs: Array = []
	for skin in range(Robots.cast().size()):
		jobs.append([skin, "cast_%d" % skin, false])
		if Robots.ROSTER.data.cast[skin].has("base"):
			jobs.append([skin, "cast_%d_dark" % skin, true])
	jobs.append([Robots.DUMMY_SKIN, "cast_%d" % Robots.DUMMY_SKIN, false])      # o boneco da sala de treino
	for form in Robots.FORMS:                              # as transformações da LUTA com corpo próprio
		if not String(Robots.FORMS[form]).ends_with("_gala"):
			jobs.append([form, "cast_%d" % form, false])
	for kind in range(10):
		jobs.append([Robots.STATION_SKIN + kind, "road_%d" % kind, false])
	var only: PackedStringArray = OS.get_environment("ONLY").split(",", false)
	if not only.is_empty():
		jobs = jobs.filter(func(job): return job[0] < Robots.STATION_SKIN and only.has(str(job[0])))
	for job in jobs:
		Robots.shadow_build = job[2]
		var pilot: Node3D = view.build_player(Color("72ddc6"), 0, job[0], stage)
		Robots.shadow_build = false
		pilot.position = Vector3.ZERO
		for node in pilot.get_children():
			if node.name != "Body":
				node.hide()
		var body: Node3D = pilot.get_node("Body")
		# Um braço que se transforma: a arma pronta e o cano no antebraço, como nos cartões.
		Robots.pose_rig(body, 0.0 if job[0] == Robots.DUMMY_SKIN else 1.0)
		Robots.carry_gun(body)
		var mover = Motion.of(body)      # os robôs novos: de pé, como estão no jogo
		if mover != null:
			mover.pose_for_photo()
		# A bust, not the whole robot: frame from the top of the head down about a metre, so
		# the face fills the avatar disc whatever the robot's height (crowns and horns too).
		var top = 0.0
		for node in body.find_children("*", "MeshInstance3D", true, false):
			var box: AABB = node.global_transform * node.get_aabb()
			top = maxf(top, box.end.y)
		var focus = Vector3(0, top - 0.46, 0)
		# A hull without a neck can carry tall things (a halo, a sun) far above its face:
		# frame it by the face instead, so the face never drops out of the disc.
		var parts: Dictionary = Robots.recipe(job[0]).parts
		if String(parts.head) == "":
			var shape = Robots.head(String(parts.torso))
			focus.y = minf(focus.y, float(shape.center) * body.scale.y - 0.08)
		camera.position = focus + Vector3(-0.95, 0.42, -3.75).normalized() * 2.45
		camera.look_at(focus)
		for mood in ([0] if job[2] else [0, 2]):
			Robots.set_mood(body, mood)
			# Keep the capture away from a blink.
			# A fused hull may have its face in the trunk, or no face at all.
			var screen: MeshInstance3D = body.get_node_or_null("Head/Robot_screen")
			if screen == null:
				screen = body.get_node_or_null("Robot_screen")
			if screen != null and screen.material_override is ShaderMaterial:
				screen.material_override.set_shader_parameter("seed", 1.5 - Time.get_ticks_msec() / 1000.0)
			await process_frame
			await RenderingServer.frame_post_draw
			var image = preload("res://tools/straight_alpha.gd").fix(root.get_texture().get_image())
			var file = OUT + job[1] + ("_dizzy" if mood == 2 else "") + ".png"
			print("PORTRAIT ", file, " ", image.save_png(file))
		pilot.free()
	quit()

## The Blender studio (tools/blender/design_sheet.py, studio()): the key, fill and rim area lights
## (900, 420 and 700 W, aimed at the chest) as directional lights of the same strength
## (P / (π² r²)), turned so the renders' 3/4 camera lands on this camera, and its grey world as the
## ambient light - the pilots come out as in the mockups.
static func blender_studio(parent: Node, camera_dir: Vector3, env: Environment) -> void:
	var turn := Basis(Vector3.UP, atan2(camera_dir.x, camera_dir.z) - atan2(0.55, -0.8))
	for spec in [[Vector3(-3.5, 5.5, -4.5), 900.0], [Vector3(4.5, 3.0, -2.0), 420.0], [Vector3(0.5, 3.5, 5.0), 700.0]]:
		var spot: Vector3 = spec[0]
		var light := DirectionalLight3D.new()
		light.transform = Transform3D(Basis(), turn * spot).looking_at(Vector3(0, 1, 0), Vector3.UP)
		light.light_energy = float(spec[1]) / (PI * PI * (spot - Vector3(0, 1, 0)).length_squared())
		parent.add_child(light)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.341, 0.3685, 0.396).linear_to_srgb()
	env.ambient_light_energy = 1.0
