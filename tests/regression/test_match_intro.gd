extends SceneTree
# The VS screen before a match of the original game: without a screen (the tests) a match still
# starts in the same instant; with it, the VS shows at once with your robot, the rival and the
# arena, the match is set up under it after a moment and the VS fades out. Not before a story
# match (the story has its own VS card).
const Campaign = preload("res://scripts/progression/campaign.gd")
const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
var failures = 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
	else:
		print("PASS: ", message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(720, 1600)
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await create_timer(0.3).timeout
	game.hud.level_selected.emit(0)
	check(game.mode == "pve" and game.level_index == 0 and game.match_intro == null, "Without a screen the level starts in the same instant, with no VS")
	game.return_to_menu()
	await process_frame

	game.force_match_intro = true
	game.hud.level_selected.emit(0)
	var intro = game.match_intro
	check(intro != null and game.mode == "menu", "With a screen the VS comes first, the match not yet")
	var level: Dictionary = Campaign.LEVELS[0]
	check(intro != null and int(intro.info.you) == int(game.skins.selected) and int(intro.info.rival) == int(level.boss) and String(intro.info.world) == ArenaTheme.id_for(level.map), "It shows your robot, the level's rival and its arena")
	await create_timer(1.5).timeout
	check(game.mode == "pve" and game.level_index == 0 and game.rules.phase == "countdown", "The match is set up under it, the countdown armed")
	await create_timer(0.6).timeout
	check(game.match_intro == null and not is_instance_valid(intro), "and the VS fades out for the countdown")

	game.return_to_menu()
	await process_frame
	game.hud.marathon_requested.emit()
	var m = game.match_intro
	check(m != null and int(m.info.you) == game.marathon_next_skin, "MARATONA: the VS shows the robot drawn for the round")
	var drawn: int = int(m.info.you) if m != null else -1
	await create_timer(2.0).timeout
	check(game.marathon_live() and game.marathon_current_player_skin == drawn and game.arena.unit_skins[0] == drawn, "and the round is played with that robot")

	game.return_to_menu()
	await process_frame
	game.start_story(1, false, false)
	check(game.match_intro == null, "No VS before a story match (the story has its own)")
	print("MATCH_INTRO_RESULT failures=%d" % failures)
	game.queue_free()
	for i in 3:
		await process_frame
	await create_timer(0.2).timeout
	quit(failures)
