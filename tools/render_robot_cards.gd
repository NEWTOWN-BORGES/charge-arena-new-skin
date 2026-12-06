extends SceneTree
# The robots of the hangar's collection, whole and in high resolution, for its cards (needs a GPU;
# under xvfb it renders with OpenGL in software):
#   godot --rendering-driver opengl3 -s tools/render_robot_cards.gd
#   ONLY=0,9,20 godot --rendering-driver opengl3 -s tools/render_robot_cards.gd
# Writes art/ui/cards/robots/cast_<skin>.png and its dark twin cast_<skin>_dark.png (the locked
# card: the black silhouette, only a hard skin's neon lit; DARK_ONLY=1 renders just those):
# 600x800, transparent, the robot standing in a
# three-quarter view under the studio light of the portraits (tools/render_portraits.gd), framed
# from the feet to the top of the head with the same margins for all, so the cards line up.
const View = preload("res://scripts/presentation/arena_view.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const SIZE := Vector2i(600, 800)
const OUT := "res://art/ui/cards/robots/"

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.size = SIZE
	root.transparent_bg = true
	root.use_hdr_2d = false
	var world = WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color("c3c9cf")
	world.environment.ambient_light_energy = 0.9
	world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	root.add_child(world)
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	var key = DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38, -32, 0)
	key.light_color = Color("fff3e6")
	key.light_energy = 1.15
	root.add_child(key)
	var fill = DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-10, 150, 0)
	fill.light_energy = 0.35
	fill.light_color = Color("e4ecf6")
	root.add_child(fill)
	# A rim from behind, so the dark robots keep their outline on the dark cards.
	var rim = DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-20, 20, 0)
	rim.light_energy = 0.55
	rim.light_color = Color("bfe9ff")
	root.add_child(rim)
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
		var image = root.get_texture().get_image()
		var file = OUT + ("cast_%d_dark.png" if job[1] else "cast_%d.png") % skin
		print("CARD ", file, " ", image.save_png(file))
		pilot.free()
	quit()
