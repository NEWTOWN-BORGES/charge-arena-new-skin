extends SceneTree
# Pictures of the story's arenas (needs a GPU; omit --headless):
#   godot -s tools/render_story_arenas.gd [-- <boss,boss...>]        every arena, or only these bosses' (0 = the training one)
# Writes art/story/scenes/treino.png (the training arena) and arena_<boss>.png, the arena where each story rival plays:
# the empty court from a low, wide angle behind BIT's wall, portrait 1080x1920, no pilots and no HUD. And
# art/ui/maps/<arena>.png, its 256 px thumbnail: the match as the match camera sees it, cropped square.
const Story = preload("res://scripts/story/story_script.gd")
const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
const OUT = "res://art/story/scenes/"

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.size = Vector2i(1080, 2340)
	var only: PackedStringArray = OS.get_cmdline_user_args()[0].split(",") if not OS.get_cmdline_user_args().is_empty() else PackedStringArray()
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await create_timer(0.6).timeout
	if game.hud.privacy_prompt_open(): game.hud.answer_privacy(false)
	game.game_settings.tutorial_match = true
	if game.hud.tutorial_running(): game.hud.tutorial.close(true)
	game.video.configure(60, 2, false, false)
	var jobs: Array = [["treino", 0, 0]]
	for boss in Story.ORDER:
		jobs.append(["arena_%d" % boss, game.story_level_of(boss), boss])
	for job in jobs:
		if not only.is_empty() and not str(job[2]) in only:
			continue
		root.size = Vector2i(1080, 2340)
		game.start_level(int(job[1]))
		await create_timer(0.4).timeout
		if game.get("intro") != null and is_instance_valid(game.intro): game.intro.hide()
		game.video.apply(root, game.arena)
		game.set_process(false)
		game.set_physics_process(false)
		game.hud.visible = false
		var arena = game.arena
		# (MAGNUS plays at a station whose own pilot is nobody: his wall and himself, as in the story.)
		arena.set_skin(1, int(job[2]), false)
		game.rules.phase = "play"
		for i in range(40): arena.update_state(game.rules, game.local_team, 1.0 / 60.0, 1.0)
		arena.aim_guide.hide()
		arena.aim_line.hide()
		for i in range(4): await process_frame
		await RenderingServer.frame_post_draw
		var square: Image = root.get_texture().get_image().get_region(Rect2i(0, 640, 1080, 1080))
		square.resize(256, 256, Image.INTERPOLATE_LANCZOS)
		var thumb: String = ArenaTheme.WORLD_PICTURE % ArenaTheme.id_for(arena.map)
		print("THUMB ", thumb, " ", square.save_png(thumb))
		root.size = Vector2i(1080, 1920)
		for unit in arena.units:
			unit.visible = false
		var cam: Camera3D = arena.camera
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.fov = 58
		cam.h_offset = 0
		cam.v_offset = 0
		cam.global_position = Vector3(3.2, 3.6, 12.5)
		cam.look_at(Vector3(-0.4, 1.4, -6.0))
		for i in range(6):
			await process_frame
		await RenderingServer.frame_post_draw
		var file = OUT + String(job[0]) + ".png"
		print("ARENA ", file, " ", root.get_texture().get_image().save_png(file))
		game.set_process(true)
		game.set_physics_process(true)
		game.hud.visible = true
	quit()
