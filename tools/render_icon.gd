extends SceneTree
# The face for the app icon, rendered from the real model under the studio light of the Blender renders (needs a GPU;
# under xvfb it renders in software):
#   godot --rendering-driver opengl3 -s tools/render_icon.gd      # writes art/icon/broto_face.png (864 x 864, transparent)
#   SKIN=0 NOME=bit godot ...                                     # another robot
# The picture is the whole canvas of Android's adaptive icon, drawn at twice its size: the head fills the middle, which every
# phone shows, and the shoulders run off the edges. tools/make_icon.py puts it on its background.
const View = preload("res://scripts/presentation/arena_view.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const Motion = preload("res://scripts/presentation/robot_motion.gd")
const SIDE := 864

func _initialize() -> void:
	call_deferred("run")

func setting(name: String, otherwise: String) -> String:
	return OS.get_environment(name) if OS.get_environment(name) != "" else otherwise

func run() -> void:
	var skin := int(setting("SKIN", "3"))
	Robots.force_new = Robots.NEW_ROBOTS.values()
	root.size = Vector2i(SIDE, SIDE)
	root.transparent_bg = true
	root.use_hdr_2d = false
	root.msaa_3d = Viewport.MSAA_4X
	var world = WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
	world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	root.add_child(world)
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	# From where the camera looks: a little to one side and a little above, so the head has volume.
	var way := Vector3(float(setting("LADO", "-0.14")), float(setting("ALTO", "0.10")), -1.0).normalized()
	load("res://tools/render_robot_cards.gd").blender_studio(root, way, world.environment)
	var view = View.new()
	view.quality_level = 2
	root.add_child(view)
	var stage = Node3D.new()
	root.add_child(stage)
	var pilot: Node3D = view.build_player(Color("72ddc6"), 0, skin, stage)
	for node in pilot.get_children():
		if node.name != "Body":
			node.hide()
	var body: Node3D = pilot.get_node("Body")
	Robots.carry_gun(body)
	await process_frame
	Robots.carry_gun(body)
	var mover = Motion.of(body)
	if mover != null:
		mover.pose_for_photo()
	Robots.set_mood(body, int(setting("CARA", "1")))
	# Framed on the head: its screen in the middle, and what it wears around it inside what the phone shows.
	var head: Node3D = body.get_node("Head")
	var box := AABB()
	for node in head.find_children("*", "MeshInstance3D", true, false):
		if (node as MeshInstance3D).is_visible_in_tree():
			var part: AABB = node.global_transform * node.get_aabb()
			box = part if not box.has_volume() else box.merge(part)
	var focus := box.get_center() + Vector3(0, box.size.y * float(setting("SOBE", "-0.035")), 0)
	var span: float = maxf(box.size.x, box.size.y) * float(setting("LONGE", "1.13"))
	var camera = Camera3D.new()
	camera.fov = 22
	root.add_child(camera)
	camera.position = focus + way * span * 0.5 / tan(deg_to_rad(camera.fov * 0.5))
	camera.look_at(focus)
	camera.current = true
	print("CABEÇA ", box)
	for i in 6:
		await process_frame
	await RenderingServer.frame_post_draw
	var image = preload("res://tools/straight_alpha.gd").fix(root.get_texture().get_image())
	var out := setting("SAIDA", "res://art/icon/%s_face.png" % setting("NOME", "broto"))
	print("ICON ", out, " ", image.save_png(out))
	quit()
