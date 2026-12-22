extends SceneTree
# The robots of the hangar's collection, whole and in high resolution, for its cards (needs a GPU;
# under xvfb it renders with OpenGL in software):
#   godot --rendering-driver opengl3 -s tools/render_robot_cards.gd
#   ONLY=0,9,20 godot --rendering-driver opengl3 -s tools/render_robot_cards.gd
# Writes art/ui/cards/robots/cast_<skin>.png and its dark twin cast_<skin>_dark.png (the locked
# card: the black silhouette, only a hard skin's neon lit; DARK_ONLY=1 renders just those):
# 600x800, transparent, the robot standing in a
# three-quarter view under the studio light of the Blender renders (as the portraits), framed
# from the feet to the top of the head with the same margins for all, so the cards line up.
const View = preload("res://scripts/presentation/arena_view.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const Motion = preload("res://scripts/presentation/robot_motion.gd")
const SIZE := Vector2i(600, 800)
const OUT := "res://art/ui/cards/robots/"

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# ROBOS_NOVOS=bit_novo,broto_novo: estes robôs vestidos com o modelo novo (as imagens das versões
	# com essas marcas, que tools/export_apk.sh vai buscar a art/<marca>/cards/).
	Robots.force_new = Array(OS.get_environment("ROBOS_NOVOS").split(",", false))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.size = SIZE
	root.transparent_bg = true
	root.use_hdr_2d = false
	var world = WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
	world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	root.add_child(world)
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	# The studio of the Blender renders (its rim from behind keeps the dark robots' outline on the
	# dark cards), turned to this card camera.
	blender_studio(root, Vector3(-0.55, 0.16, -1.0), world.environment)
	var camera = Camera3D.new()
	camera.fov = 24
	root.add_child(camera)
	var view = View.new()
	view.quality_level = 2
	root.add_child(view)
	var stage = Node3D.new()
	root.add_child(stage)
	var skins: Array = range(Robots.cast().size())
	var only: PackedStringArray = OS.get_environment("ONLY").split(",", false)
	if not only.is_empty():
		skins = skins.filter(func(s): return only.has(str(s)))
	var jobs: Array = []
	var dark_only: bool = OS.get_environment("DARK_ONLY") == "1"
	for skin in skins:
		if not dark_only:
			jobs.append([skin, false])
		jobs.append([skin, true])
	for job in jobs:
		var skin: int = job[0]
		# The dark twin: the locked pilot's silhouette, as the game draws one (Robots.shadow_build):
		# black, and only a hard skin's neon alight (bloomed afterwards by tools/glow_dark_cards.py).
		Robots.shadow_build = job[1]
		var pilot: Node3D = view.build_player(Color("72ddc6"), 0, skin, stage)
		Robots.shadow_build = false
		pilot.position = Vector3.ZERO
		for node in pilot.get_children():
			if node.name != "Body":
				node.hide()
		var body: Node3D = pilot.get_node("Body")
		# The weapon in hand, as in a match: a transforming arm as the cannon (BIT's hand track
		# at 1, GANCHO's anchor track at 0), then the barrel set into its forearm (carry_gun
		# places it; without it the barrel stays where the model left it, off the arm).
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
				flash.scale = Vector3.ONE * 0.001
		Robots.carry_gun(body)
		await process_frame
		Robots.carry_gun(body)
		var mover = Motion.of(body)      # os robôs novos: de pé, como estão no jogo
		if mover != null:
			mover.pose_for_photo()
		# The whole robot: from its lowest point to its highest, whatever it wears on top.
		var low := INF
		var high := -INF
		var wide := 0.0
		for node in body.find_children("*", "MeshInstance3D", true, false):
			if not (node as MeshInstance3D).is_visible_in_tree():
				continue
			var box: AABB = node.global_transform * node.get_aabb()
			low = minf(low, box.position.y)
			high = maxf(high, box.end.y)
			wide = maxf(wide, maxf(absf(box.position.x), absf(box.end.x)))
		if not is_finite(low):
			low = 0.0
			high = 2.0
		var height: float = high - low
		var focus := Vector3(0, low + height * 0.5, 0)
		# Fit the height into 84% of the picture (the card keeps room for its name under it).
		var span: float = maxf(height / 0.84, wide * 2.0 * float(SIZE.y) / float(SIZE.x) / 0.9)
		if not Robots.Wings.of(stage).is_empty():      # o HÉLIO novo, de asas: mais longe, para caberem
			span *= 1.09
		# O que vem para fora do cartão (a foice do ECLIPSE RUBRO): chega-se para o lado e afasta-se até caber.
		var across: Vector3 = Vector3(-0.55, 0.0, -1.0).normalized().cross(Vector3.UP) * -1.0
		var left := INF
		var right := -INF
		for node in body.find_children("Robot_*", "MeshInstance3D", true, false):
			if (node as MeshInstance3D).is_visible_in_tree():
				var box: AABB = node.global_transform * node.get_aabb()
				for i in 8:
					var x: float = (box.get_endpoint(i) - focus).dot(across)
					left = minf(left, x)
					right = maxf(right, x)
		if maxf(-left, right) > span * 0.5 * float(SIZE.x) / float(SIZE.y):
			focus += across * (left + right) * 0.5
			span = maxf(span, (right - left) * float(SIZE.y) / float(SIZE.x) * 0.98)
		var distance: float = span * 0.5 / tan(deg_to_rad(camera.fov * 0.5))
		camera.position = focus + Vector3(-0.55, 0.16, -1.0).normalized() * distance
		camera.look_at(focus + Vector3(0, height * 0.03, 0))
		Robots.set_mood(body, 0)
		var screen: MeshInstance3D = body.get_node_or_null("Head/Robot_screen")
		if screen == null:
			screen = body.get_node_or_null("Robot_screen")
		if screen != null and screen.material_override is ShaderMaterial:
			screen.material_override.set_shader_parameter("seed", 1.5 - Time.get_ticks_msec() / 1000.0)
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var image = preload("res://tools/straight_alpha.gd").fix(root.get_texture().get_image())
		var file = OUT + ("cast_%d_dark.png" if job[1] else "cast_%d.png") % skin
		print("CARD ", file, " ", image.save_png(file))
		pilot.free()
	quit()

## The Blender studio (tools/blender/design_sheet.py, studio()): the key, fill and rim area lights
## (900, 420 and 700 W, aimed at the chest) as directional lights of the same strength
## (P / (π² r²)), turned so the renders' 3/4 camera lands on this camera, and its grey world as the
## ambient light - the pilots come out as in the mockups and in the hangar (game_hud STUDIO_RIG).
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
