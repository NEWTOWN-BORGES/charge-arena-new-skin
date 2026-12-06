extends SceneTree
# The arenas in high resolution for the menus' cards (ARENAS, the quick match's map picker):
#   xvfb-run godot --rendering-driver opengl3 -s tools/render_world_cards.gd
# A quick match in each world, seen from the match camera with the HUD hidden, rendered at
# 1080x1920 and cropped 16:10 around the middle: art/ui/cards/worlds/<world>.png (960x600).
const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
const Rules = preload("res://scripts/gameplay/arena_rules.gd")
const OUT := "res://art/ui/cards/worlds/"

func _initialize() -> void:
	call_deferred("run")

func settle(frames: int = 24) -> void:
	for i in range(frames):
		await process_frame
	await RenderingServer.frame_post_draw

func run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT))
	root.size = Vector2i(1920, 1080)
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await create_timer(0.6).timeout
	game.video.configure(60, 2, false, false)
	for world in ArenaTheme.WORLDS:
		game.start_pve(Rules.quick_map(world))
		await create_timer(0.8).timeout
		if game.hud.tutorial_running():
			game.hud.tutorial.close(true)
		game.pve_paused = true
		game.video.apply(root, game.arena)
		game.hud.visible = false
		await settle()
		var image: Image = root.get_texture().get_image()
		var w: int = image.get_width()
		var h: int = int(w * 10.0 / 16.0)
		if h > image.get_height():
			h = image.get_height()
			w = int(h * 1.6)
		var crop: Image = image.get_region(Rect2i(int((image.get_width() - w) * 0.5), int((image.get_height() - h) * 0.5), w, h))
		crop.convert(Image.FORMAT_RGB8)
		crop.resize(960, 600, Image.INTERPOLATE_LANCZOS)
		print("WORLD ", world, " ", crop.save_png(OUT + "%s.png" % world))
		game.hud.visible = true
		game.pve_paused = false
	quit()
