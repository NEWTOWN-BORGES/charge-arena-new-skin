extends SceneTree
# The build for the Galaxy A15: the arena in a 3D window of its own (palco.gd), whose resolution gives way so that the 60 frames
# do not; its colours laid on with the picture; distant robots in fewer triangles; the screen asked for 60 Hz. Everything the
# player touches still lands where it is seen.
const VideoSettings = preload("res://scripts/settings/video_settings.gd")
const ArenaFinish = preload("res://scripts/presentation/arena_finish.gd")
const Palco = preload("res://scripts/presentation/palco.gd")
const ScreenRate = preload("res://scripts/settings/screen_rate.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
var failures := 0

func check(ok: bool, description: String) -> void:
	if ok:
		print("PASS: ", description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	call_deferred("run")

func feed(stage, fps: float, times: int) -> int:
	var changes := 0
	for k in times:
		if stage.adapt(fps):
			changes += 1
	return changes

func run() -> void:
	# The other builds are untouched.
	check(not VideoSettings.is_a15_build() and VideoSettings.is_a15_build(["a15"]), "Only the build marked a15 is the A15's")
	var graded := Environment.new()
	ArenaFinish.environment(graded, 1)
	check(graded.adjustment_enabled and graded.tonemap_mode == Environment.TONE_MAPPER_AGX, "Elsewhere the engine grades the picture")
	VideoSettings.pretend_a15 = true
	root.size = Vector2i(1080, 2340)
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	var stage = game.palco
	check(stage != null and game.arena.get_parent() == stage.window, "The arena stands in its own window")
	check(game.hud.get_viewport() == root, "And the interface stays on the screen, at full resolution")
	check(stage.window.msaa_3d == Viewport.MSAA_4X, "Its edges are multisampled")
	var env: Environment = game.arena.presentation_environment
	check(not env.adjustment_enabled and not env.glow_enabled and env.tonemap_mode == Environment.TONE_MAPPER_LINEAR and is_equal_approx(env.tonemap_exposure, 1.0),
		"Nothing in it asks for a second pass over the picture")
	check(stage.sheet.material.get_shader_parameter("tabela") is ImageTexture3D, "The colours come from the table")
	game.start_pve(game.Campaign.quick_map("farol"), 6)
	game.rules.phase = "play"
	await process_frame
	await process_frame
	check(game.arena.get_parent() == stage.window and game.arena.camera.current, "A new arena takes the same place")
	# What is drawn smaller is still measured in the interface's units.
	var hud_size: Vector2 = game.hud.size
	var middle: Vector2 = game.arena.camera.unproject_position(Vector3(0, 0, 0))
	check(Vector2(stage.window.size_2d_override).is_equal_approx(hud_size.round()) and Rect2(Vector2.ZERO, hud_size).has_point(middle), "A point of the arena is found on the screen (%s of %s)" % [middle, hud_size])
	var back = Plane(Vector3.UP, 0.0).intersects_ray(game.arena.camera.project_ray_origin(middle), game.arena.camera.project_ray_normal(middle))
	check(back != null and (back as Vector3).length() < 0.05, "And a touch there goes back to it")
	check(stage.window.size == Vector2i(int(1080 * stage.zoom), int(2340 * stage.zoom)), "The window has %d%% of the screen's pixels a side" % roundi(stage.zoom * 100))
	env = game.arena.presentation_environment
	check(not game.arena.backdrop_rect.visible and env.background_mode == Environment.BG_COLOR, "From the match seat the sky is not painted: the world covers it")
	game.arena.view_yaw = 0.5
	game.arena.rest_sky()
	check(game.arena.backdrop_rect.visible and env.background_mode == Environment.BG_CANVAS, "Turn the camera and it is back")
	game.arena.view_yaw = 0.0
	# Too slow: pixels go, frames stay.
	stage.zoom = Palco.TOP
	stage.fresh()
	check(feed(stage, 30.0, Palco.GRACE) == 0, "The first instants of an arena do not count")
	check(feed(stage, 52.0, Palco.PATIENCE) == 1 and is_equal_approx(stage.zoom, Palco.TOP - Palco.STEP), "Below 57 for a second and a half: one step down")
	feed(stage, 56.0, 4)
	check(not stage.settled, "It helped: it may go on")
	feed(stage, 55.0, 40)
	check(stage.zoom >= Palco.LOW - 0.001 and game.video.runtime_fps == 60, "The limit is still 60")
	stage.zoom = Palco.TOP
	stage.fresh()
	feed(stage, 48.0, Palco.GRACE + Palco.PATIENCE)
	feed(stage, 48.2, 4)
	check(is_equal_approx(stage.zoom, Palco.TOP) and stage.settled, "If fewer pixels bring nothing, the sharp picture comes back")
	check(feed(stage, 40.0, 30) == 0, "And stays")
	stage.zoom = Palco.TOP
	stage.fresh()
	check(feed(stage, 60.0, 100) == 0, "At 60, nothing changes")
	# Kept for the next time the game opens.
	var path := "user://a15-stage.tmp"
	VideoSettings.keep_stage_zoom(0.66, path)
	game.video.save_preferences(path)
	check(is_equal_approx(VideoSettings.stage_zoom(Palco.TOP, path), 0.66), "The size that worked is remembered, and saving the options does not lose it")
	# Behind the hangar nothing is drawn.
	stage.show_arena(false)
	check(stage.window.render_target_update_mode == SubViewport.UPDATE_DISABLED, "Covered, the window rests")
	game.pve_paused = true
	await process_frame
	await process_frame
	check(stage.sheet.visible and stage.window.render_target_update_mode == SubViewport.UPDATE_ALWAYS, "Paused, or in the tutorial, the arena is still shown")
	game.pve_paused = false
	# The screen's rate.
	ScreenRate.over = false
	check(ScreenRate.limit(30) == 30, "A resting screen keeps its limit")
	check(ScreenRate.limit(60) == (0 if ScreenRate.at_sixty() else 60), "At 60 Hz the screen sets the pace; at any other rate the limit does")
	ScreenRate.over = true
	check(ScreenRate.limit(60) == 60, "And if more than 60 come out, the limit is back")
	ScreenRate.over = false
	# Fewer triangles: the levels are lighter one after the other, and drawn from the same vertices.
	var kit := {"bitn_x": [[3, [[0.018, PackedInt32Array([0, 1, 2])]]]]}
	check(Robots.lighter("bitn_torso").is_empty(), "Without the lighter meshes the robots are drawn whole")
	check(kit.size() == 1 and Robots.LIGHT_STEPS[0] < Robots.LIGHT_STEPS[1], "The steps go from near to far")
	game.queue_free()
	await process_frame
	ArenaFinish.raw = false
	VideoSettings.pretend_a15 = false
	print("A15_STAGE_RESULT failures=", failures)
	quit(failures)
