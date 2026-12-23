extends SceneTree
# Pictures of the open worlds and of season two (needs a GPU; omit --headless):
#   godot -s tools/render_dark_worlds.gd -- mundos [mundo,mundo...]     art/ui/maps/<world>.png, the map picker's thumbnail
#   godot -s tools/render_dark_worlds.gd -- chefes [boss,boss...]       art/story/scenes/arena_s2_<boss>.png
# The thumbnail is a 256 px view of a quick match. The story picture is the empty, corrupted court where each season-two
# rival fights, portrait 1080x1920, for the story's round cards. (The rivals' own arenas: tools/render_story_arenas.gd.)
const Story = preload("res://scripts/story/story_script.gd")
const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
const Campaign = preload("res://scripts/progression/campaign.gd")
var game

func _initialize() -> void:
	call_deferred("run")

func settle() -> void:
	if game.get("intro") != null and is_instance_valid(game.intro): game.intro.hide()
	if game.hud.tutorial_running(): game.hud.tutorial.close(true)
	game.video.apply(root, game.arena)
	game.set_process(false)
	game.set_physics_process(false)
	game.hud.visible = false
	game.rules.phase = "play"
	for i in range(40): game.arena.update_state(game.rules, game.local_team, 1.0 / 60.0, 1.0)
	game.arena.aim_guide.hide()
	game.arena.aim_line.hide()

func shoot() -> Image:
	for i in range(6): await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func wake() -> void:
	game.set_process(true)
	game.set_physics_process(true)
	game.hud.visible = true

func run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var what: String = args[0] if args.size() > 0 else "chefes"
	var only: PackedStringArray = args[1].split(",") if args.size() > 1 else PackedStringArray()
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await create_timer(0.6).timeout
	if game.hud.privacy_prompt_open(): game.hud.answer_privacy(false)
	game.game_settings.tutorial_match = true
	game.video.configure(60, 2, false, false)
	if what == "mundos":
		root.size = Vector2i(1080, 2340)
		for world in ArenaTheme.WORLDS:
			if ArenaTheme.baked(world) or (not only.is_empty() and not world in only):
				continue
			game.start_pve(Campaign.quick_map(world))
			await create_timer(0.4).timeout
			settle()
			var square: Image = (await shoot()).get_region(Rect2i(0, 640, 1080, 1080))
			square.resize(256, 256, Image.INTERPOLATE_LANCZOS)
			print("THUMB ", world, " ", square.save_png(ArenaTheme.WORLD_PICTURE % world))
			wake()
	else:
		root.size = Vector2i(1080, 1920)
		for boss in Story.ORDER_HARD:
			if not only.is_empty() and not str(boss) in only:
				continue
			game.begin_story(Story.ORDER_HARD.find(boss), true)
			await create_timer(0.4).timeout
			settle()
			for unit in game.arena.units:
				unit.visible = false
			var cam: Camera3D = game.arena.camera
			cam.projection = Camera3D.PROJECTION_PERSPECTIVE
			cam.fov = 58
			cam.h_offset = 0
			cam.v_offset = 0
			cam.global_position = Vector3(3.2, 3.6, 12.5)
			cam.look_at(Vector3(-0.4, 1.4, -6.0))
			print("S2 ", boss, " ", (await shoot()).save_png("res://art/story/scenes/arena_s2_%d.png" % boss))
			wake()
	quit()
