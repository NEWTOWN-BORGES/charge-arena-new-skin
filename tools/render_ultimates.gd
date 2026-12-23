extends SceneTree
# The robots of the ultimate cards (scripts/ui/ultimate_card.gd): each one calling its ultimate, weapon up and everything that
# opens for it open, seen from low and close, on a transparent background (needs a GPU; omit --headless):
#   ROBOS_NOVOS=bit_novo,salvo_novo,… ONLY=0,5,9 LADO=1536 godot -s tools/render_ultimates.gd
# Writes .qa/ult/cast_<skin>.png and, in .qa/ult/spot_<skin>.txt, where the power gathers in the picture (0..1);
# tools/art/ult_cast.py cuts them to size into art/ui/cards/ult/.
const View = preload("res://scripts/presentation/arena_view.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const Motion = preload("res://scripts/presentation/robot_motion.gd")
const Clips = preload("res://scripts/presentation/robot_clips.gd")
const Wings = preload("res://scripts/presentation/wings.gd")
const Shards = preload("res://scripts/presentation/shards.gd")
const Floater = preload("res://scripts/presentation/floater.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const Portraits = preload("res://tools/render_portraits.gd")
const OUT := "res://.qa/ult/"

func _initialize() -> void:
	call_deferred("run")

# How each one calls it, by the skin of the family. "gun": where the weapon points [across, up] (radians); "arm": the shoulder
# that carries it; "left"/"bend"/"hand": the free arm; "chest", "head"; "low": how far down on its knees; "turn": the robot
# itself; "spot": what glows ("gun", the tip of the weapon; "palm", the free hand).
const CALLS := {
	0: {"gun": [0.40, 0.14], "arm": Vector3(1.25, 0.0, 0.10), "left": Vector3(1.75, 0.0, 0.75), "bend": 0.95, "chest": Vector3(-0.10, 0.10, 0.05), "head": Vector3(0.02, 0.32, 0.08), "low": 0.55, "spot": "gun"},
	1: {"gun": [0.42, 0.30], "arm": Vector3(0.55, 0.05, 0.25), "left": Vector3(1.60, 0.05, 0.30), "bend": 0.10, "chest": Vector3(0.05, 0.22, 0.0), "head": Vector3(0.05, 0.20, 0.0), "low": 0.30, "spot": "palm"},
	2: {"gun": [0.30, 0.95], "arm": Vector3(1.45, 0.0, 0.30), "left": Vector3(2.35, 0.0, 0.62), "bend": 0.35, "chest": Vector3(0.12, 0.14, 0.0), "head": Vector3(0.22, 0.12, 0.0), "low": 0.20, "spot": "gun"},
	3: {"gun": [-0.10, 0.85], "arm": Vector3(1.30, 0.0, 0.70), "left": Vector3(2.05, 0.0, 0.95), "bend": 0.40, "chest": Vector3(0.12, 0.10, 0.0), "head": Vector3(0.14, 0.18, 0.08), "low": 0.35, "spot": "gun"},
	4: {"gun": [0.15, 0.95], "arm": Vector3(1.35, 0.0, 0.45), "left": Vector3(1.15, 0.35, 0.55), "bend": 1.35, "chest": Vector3(0.14, 0.12, 0.0), "head": Vector3(-0.02, 0.20, 0.0), "low": 0.45, "spot": "gun"},
	5: {"gun": [-0.35, 0.80], "arm": Vector3(1.10, 0.0, 0.55), "left": Vector3(1.55, 0.10, 0.25), "bend": 0.55, "chest": Vector3(-0.05, 0.22, 0.0), "head": Vector3(-0.10, 0.22, 0.0), "low": 0.15, "spot": "palm"},
	6: {"gun": [0.50, 0.35], "arm": Vector3(0.75, 0.05, 0.25), "left": Vector3(2.35, 0.0, 0.40), "bend": 0.55, "chest": Vector3(0.05, 0.18, 0.0), "head": Vector3(0.06, 0.22, 0.05), "low": 0.35, "spot": "gun"},
	7: {"gun": [0.20, 1.00], "arm": Vector3(1.55, 0.0, 0.30), "left": Vector3(0.85, 0.95, 0.12), "bend": 1.75, "chest": Vector3(-0.08, 0.20, 0.0), "head": Vector3(-0.04, 0.22, 0.0), "low": 0.30, "spot": "gun"},
	8: {"gun": [0.25, 0.90], "arm": Vector3(1.35, 0.0, 0.32), "left": Vector3(0.55, 0.40, 0.30), "bend": 1.20, "chest": Vector3(0.06, 0.18, 0.05), "head": Vector3(0.08, 0.26, 0.10), "low": 0.25, "spot": "gun"},
	9: {"gun": [0.15, 0.90], "arm": Vector3(1.45, 0.0, 0.40), "left": Vector3(1.55, 0.0, 0.35), "bend": 0.12, "chest": Vector3(0.06, 0.16, 0.05), "head": Vector3(0.10, 0.20, 0.06), "low": 0.30, "spot": "gun"},
	10: {"gun": [0.10, 1.10], "arm": Vector3(1.60, 0.0, 0.25), "left": Vector3(0.95, 0.50, 0.30), "bend": 1.05, "chest": Vector3(0.10, 0.16, 0.0), "head": Vector3(0.02, 0.22, 0.0), "low": 0.10, "spot": "gun"},
	11: {"gun": [0.50, 0.06], "arm": Vector3(1.05, 0.05, 0.25), "left": Vector3(0.70, 0.45, 0.45), "bend": 1.85, "chest": Vector3(-0.08, 0.20, 0.0), "head": Vector3(-0.06, 0.24, 0.0), "low": 0.45, "spot": "gun"}}

# The ones that do it in another way from their family.
const OWN := {
	16: {"gun": [0.80, 1.02], "arm": Vector3(1.40, 0.0, 0.12)}, 22: {"gun": [0.48, 0.18], "arm": Vector3(1.30, 0.0, 0.05), "low": 0.55}}

func call_of(skin: int) -> Dictionary:
	var family: int = Clips.BASE[skin] if skin < Clips.BASE.size() else skin
	var how: Dictionary = CALLS.get(family, CALLS[0]).duplicate()
	how.merge(OWN.get(skin, {}), true)
	return how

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
	# From the front and a little to the side of the raised gun, from below the chest, looking up.
	var toward := Vector3(sin(deg_to_rad(-26.0)), -0.20, -cos(deg_to_rad(-26.0))).normalized()
	Portraits.blender_studio(root, Vector3(toward.x, 0.3, toward.z), world.environment)
	var camera := Camera3D.new()
	camera.fov = 64
	root.add_child(camera)
	var view = View.new()
	view.quality_level = 2
	root.add_child(view)
	var glow := OmniLight3D.new()
	glow.light_energy = 2.6
	glow.omni_attenuation = 1.2
	root.add_child(glow)
	var stage := Node3D.new()
	root.add_child(stage)
	var only: PackedStringArray = OS.get_environment("ONLY").split(",", false)
	for skin in 24:
		if not only.is_empty() and not only.has(str(skin)):
			continue
		var how := call_of(skin)
		var pilot: Node3D = view.build_player(Color("72ddc6"), 0, skin, stage)
		pilot.position = Vector3.ZERO
		for node in pilot.get_children():
			if node.name != "Body":
				node.hide()
		var body: Node3D = pilot.get_node("Body")
		if (body.get_meta("rig_tracks", []) as Array).has("volley"):
			body.set_meta("volley", 1.0)
		Robots.pose_rig(body, 1.0)
		Robots.carry_gun(body)
		var mover = Motion.of(body)
		if mover != null:
			mover.pose_for_photo()
			mover.aim_yaw = how.gun[0]
			mover.style = mover.style.duplicate()
			mover.style["carry"] = how.gun[1]
			mover.style["brace"] = 0.0
			mover.stage = func(p, _dt, m) -> void:
				p.arm_r = how.arm
				p.bend_r = 0.35
				p.arm_l = how.left
				p.bend_l = how.bend
				p.hand_l = how.get("hand", Vector3.ZERO)
				p.chest = how.chest
				p.head = how.head
				m._hold = 0.0
			for i in 60:
				mover.update(1.0 / 60.0, Vector3(1.2, 0, -1.2), true, how.low, false, 0.0)
			for i in 40:
				mover.update(1.0 / 60.0, Vector3.ZERO, true, how.low, false, 0.0)
		Robots.set_mood(body, 3)
		# ROSCA calls his miniguns: one on each side of him, already standing.
		var guns: Array = []
		if Clips.BASE[skin] == 6:
			for far in [Vector3(0.66, 0.66, 0.16), Vector3(-0.64, 0.66, 0.16)]:
				var gun := Node3D.new()
				view.add_child(gun)
				view.new_sentry(gun, Color(String(Skins.CATALOG[skin].get("ult_color", Skins.CATALOG[skin].light))))
				gun.position = far
				gun.scale = Vector3.ONE * 0.80
				gun.rotation.y = PI + (0.30 if far.x > 0 else -0.10)
				guns.append(gun)
		Wings.spread(pilot, true, 9.0)
		Shards.summon(pilot, Shards.CALLED)
		Floater.roll(pilot, 1.0)
		for i in 40:             # (os que se abrem por si precisam de tempo)
			await process_frame
		var box := AABB()
		var head: Node = body.get_node_or_null("Head")
		if head != null:
			for node in head.find_children("*", "MeshInstance3D", true, false):
				var piece: AABB = node.global_transform * node.get_aabb()
				box = piece if not box.has_volume() else box.merge(piece)
		var tall := AABB()
		for node in body.find_children("*", "MeshInstance3D", true, false):
			var piece: AABB = node.global_transform * node.get_aabb()
			tall = piece if not tall.has_volume() else tall.merge(piece)
		var high: float = box.get_center().y if box.has_volume() else tall.position.y + tall.size.y * 0.82
		var focus := Vector3(0, high * 0.90, 0)
		camera.position = focus + toward * (high * 1.55)
		camera.look_at(focus)
		camera.rotate_object_local(Vector3.BACK, deg_to_rad(-5.0))
		var spot := Vector3.ZERO
		if how.spot == "palm" and mover != null:
			spot = mover.palm()
		else:
			var flash: Node3D = body.get_node_or_null("Gun/Flash")
			spot = flash.global_position if flash != null else focus
		# What it is calling lights it up.
		var own: Dictionary = Skins.CATALOG[skin]
		glow.light_color = Shards.tone_of(body) if Shards.of(body) != null else Color(String(own.get("ult_color", own.light if own.light != "" else "4fe0ff")))
		glow.position = spot + toward * high * 0.12
		glow.omni_range = high * 1.3
		for i in 2: await process_frame
		await RenderingServer.frame_post_draw
		var image = preload("res://tools/straight_alpha.gd").fix(root.get_texture().get_image())
		var at: Vector2 = camera.unproject_position(spot) / root.get_visible_rect().size
		var note := FileAccess.open(OUT + "spot_%d.txt" % skin, FileAccess.WRITE)
		# And where to cut it: the middle of the head and the waist.
		var brow: Vector2 = camera.unproject_position(box.get_center() if box.has_volume() else focus) / root.get_visible_rect().size
		var waist: Vector2 = camera.unproject_position(pilot.to_global(mover._waist * body.scale.y) if mover != null else Vector3(0, high * 0.5, 0)) / root.get_visible_rect().size
		note.store_string("%.4f %.4f %.4f %.4f %.4f %.4f" % [at.x, at.y, brow.x, brow.y, waist.x, waist.y])
		note.close()
		print("ULT ", skin, " ", image.save_png(OUT + "cast_%d.png" % skin), " ", at)
		pilot.free()
		for gun in guns:
			gun.free()
	quit()
