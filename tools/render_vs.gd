extends SceneTree
# The fighters of the VS cards: each robot in its aiming stance, seen from low and close, on a transparent background
# (needs a GPU; omit --headless):
#   ROBOS_NOVOS=bit_novo,salvo_novo,… ONLY=0,5,9 LADO=1536 godot -s tools/render_vs.gd
# Writes .qa/vs/cast_<skin>.png; tools/art/vs_fighters.py cuts them to size into art/ui/cards/vs/.
const View = preload("res://scripts/presentation/arena_view.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const Motion = preload("res://scripts/presentation/robot_motion.gd")
const Clips = preload("res://scripts/presentation/robot_clips.gd")
const Portraits = preload("res://tools/render_portraits.gd")
const OUT := "res://.qa/vs/"

func _initialize() -> void:
	call_deferred("run")

# How each one stands. Whoever fires with both hands takes aim, the free hand under the gun. The others keep it low, at the
# hip and across the belly: with the free hand under it too when it reaches, and down by the side when it does not or when it
# is busy (an anvil, a clipboard, the void). No arm stays up in the air.
const HIP := {
	# skin of the family: [how far across the gun points (radians), its pitch, the free hand under it]
	1: [0.52, -0.06, true], 3: [0.55, 0.02, true], 4: [0.30, -0.10, false], 5: [0.18, -0.42, false], 6: [0.55, -0.02, true],
	8: [0.42, 0.10, false], 9: [0.55, -0.04, true], 10: [0.20, -0.40, false], 11: [0.45, -0.08, true]}

func pitch_of(mover) -> float:
	return 0.05 if float(mover.style.get("brace", 0.0)) > 0.5 else 0.0

func stance(mover, skin: int) -> void:
	if float(mover.style.get("brace", 0.0)) > 0.5:
		mover.ads = 1.0
		mover.aim_yaw = deg_to_rad(10.0)
		return
	var family: int = Clips.BASE[skin] if skin < Clips.BASE.size() else skin
	var how: Array = HIP.get(family, [0.4, -0.05, true])
	mover.aim_yaw = how[0]
	mover.style = mover.style.duplicate()
	mover.style["carry"] = how[1]
	mover.stage = func(p, _dt, m) -> void:
		p.arm_r = Vector3(0.42, 0.10, 0.02)
		p.bend_r = 1.25
		p.chest.y += 0.10
		p.head.y += 0.10
		p.arm_l = Vector3(-0.10, 0.10, 0.20)
		p.bend_l = 0.62
		m._hold = 1.0 if how[2] else 0.0

func run() -> void:
	Robots.force_new = Array(OS.get_environment("ROBOS_NOVOS").split(",", false))
	var side: int = int(OS.get_environment("LADO")) if OS.get_environment("LADO") != "" else 1536
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.size = Vector2i(side, side)
	root.transparent_bg = true
	root.use_hdr_2d = false
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_CLEAR_COLOR
	world.environment.tonemap_mode = Environment.TONE_MAPPER_AGX
	root.add_child(world)
	RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	# From the front and a little to the side of the raised gun, below the chest and looking up.
	var toward := Vector3(sin(deg_to_rad(-34.0)), -0.10, -cos(deg_to_rad(-34.0))).normalized()
	Portraits.blender_studio(root, Vector3(toward.x, 0.3, toward.z), world.environment)
	var camera := Camera3D.new()
	camera.fov = 34
	root.add_child(camera)
	var view = View.new()
	view.quality_level = 2
	root.add_child(view)
	var stage := Node3D.new()
	root.add_child(stage)
	var only: PackedStringArray = OS.get_environment("ONLY").split(",", false)
	for skin in 24:
		if not only.is_empty() and not only.has(str(skin)):
			continue
		var pilot: Node3D = view.build_player(Color("72ddc6"), 0, skin, stage)
		pilot.position = Vector3.ZERO
		for node in pilot.get_children():
			if node.name != "Body":
				node.hide()
		var body: Node3D = pilot.get_node("Body")
		Robots.pose_rig(body, 1.0)
		Robots.carry_gun(body)
		var mover = Motion.of(body)
		if mover != null:
			mover.pose_for_photo()
			stance(mover, skin)
			for i in 60:
				mover.update(1.0 / 60.0, Vector3(1.2, 0, -1.2), true, 0.35, false, pitch_of(mover))
			for i in 40:
				mover.update(1.0 / 60.0, Vector3.ZERO, true, 0.30, false, pitch_of(mover))
		Robots.set_mood(body, 3)
		await process_frame
		var box := AABB()
		for node in body.find_children("*", "MeshInstance3D", true, false):
			var piece: AABB = node.global_transform * node.get_aabb()
			box = piece if not box.has_volume() else box.merge(piece)
		var focus := Vector3(0, box.position.y + box.size.y * 0.58, 0)
		camera.position = focus + toward * (box.size.y * 2.05)
		camera.look_at(focus)
		for i in 2: await process_frame
		await RenderingServer.frame_post_draw
		var image = preload("res://tools/straight_alpha.gd").fix(root.get_texture().get_image())
		print("VS ", skin, " ", image.save_png(OUT + "cast_%d.png" % skin))
		pilot.free()
	quit()
