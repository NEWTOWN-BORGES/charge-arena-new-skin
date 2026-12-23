extends SceneTree
# The VS screen before a match of the original game: without a screen (the tests) a match still
# starts in the same instant; with it, the VS shows at once with your robot, the rival and the
# arena, the match is set up under it after a moment and the card parts to show it. Not before a
# story match (the story deals the same card at the end of its talk).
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
	var card = intro.card if intro != null else null
	check(card != null and card.info.picture != null and card.fighters[0].texture != null and card.fighters[1].texture != null and card.name_of(0) != "" and card.name_of(1) != "", "with the arena's picture, both fighters and their names")
	await create_timer(0.5).timeout
	check(card.since() > 0.0 and card.gap() == 0.0, "Its two halves have slammed shut")
	await create_timer(1.2).timeout
	check(game.mode == "pve" and game.level_index == 0 and game.rules.phase == "countdown", "The match is set up under it, the countdown armed")
	await create_timer(0.7).timeout
	check(game.match_intro == null and not is_instance_valid(intro), "and the VS parts for the countdown")

	game.return_to_menu()
	await process_frame
	game.hud.marathon_requested.emit()
	var m = game.match_intro
	check(m != null and int(m.info.you) == game.marathon_next_skin, "MARATONA: the VS shows the robot drawn for the round")
	var drawn: int = int(m.info.you) if m != null else -1
	await create_timer(2.3).timeout
	check(game.marathon_live() and game.marathon_current_player_skin == drawn and game.arena.unit_skins[0] == drawn, "and the round is played with that robot")

	game.return_to_menu()
	await process_frame
	game.start_story(1, false, false)
	check(game.match_intro == null, "No VS before a story match (the story has its own)")

	# The story deals the same card at the end of its talk, and it opens on to the match.
	game.return_to_menu()
	await process_frame
	game.start_story(1, false, true)
	var talk = game.hud.story_talk
	talk.index = talk.lines.size() - 1
	talk.show_entry()
	var dealt = talk.card
	check(talk.state == "versus" and is_instance_valid(dealt) and dealt.info.picture != null and int(dealt.info.rival) == int(talk.lines[-1][2].right), "The story's talk ends on the VS card, with the rival in his arena")
	for i in 100:
		if not game.story_run.is_empty() and not game.hud.story_talk_running(): break
		await create_timer(0.05).timeout
	check(not game.hud.story_talk_running() and game.mode == "pve" and int(game.story_run.get("step", -1)) == 1, "The match is set up behind it")
	await create_timer(0.7).timeout
	check(not is_instance_valid(dealt), "and the card parts and leaves")
	for picture in range(24):
		if not ResourceLoader.exists("res://art/ui/cards/vs/cast_%d.png" % picture):
			check(false, "Fighter %d has its VS picture" % picture)
	print("MATCH_INTRO_RESULT failures=%d" % failures)
	game.queue_free()
	for i in 3:
		await process_frame
	await create_timer(0.2).timeout
	quit(failures)
