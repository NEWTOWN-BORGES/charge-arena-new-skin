extends SceneTree

const Story = preload("res://scripts/story/story_script.gd")

func _initialize():
	call_deferred("run")

func run():
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var hud = game.hud
	assert(not hud.story_lab)
	game.configure_test_access(true)
	hud.story_lab = true
	var wins = game.skins.story_won.duplicate()
	var defeated = game.skins.defeated.duplicate()
	game.open_bosses()
	var map = hud.city_map
	var pages = []
	for season in [0, 1]:
		hud.show_bosses_tab(season == 1)
		var chapters = hud.bosses_entries.chapters[season]
		var steps = {}
		map.play(0)
		assert(is_instance_valid(map.menu))
		map.close_list()
		for i in chapters.size():
			var chapter = chapters[i]
			steps[chapter.step] = true
			map.read_chapter(i)
			var talk = hud.story_talk
			assert(talk.visible and talk.lines[0][0] == Story.SCENE and talk.lines.size() > 1)
			assert(talk.lines.filter(func(line): return line[0] == Story.SCENE).size() == 1)
			assert(talk.lines.all(func(line): return line[0] != Story.VERSUS))
			for line in talk.lines:
				if line[0] == Story.PAGE:
					pages.append(line[2].panels[0])
			while talk.visible:
				assert(game.story_run.is_empty(), "A leitura de capítulos não inicia uma partida")
				talk.next_entry()
			assert(hud.bosses_overlay.visible and map.hard == (season == 1) and map.menu == null)
			assert(map.read_chapters[season].has(i) and game.story_run.is_empty())
			await process_frame
		assert(steps.size() == Story.ORDER.size())
		print("Season ", season + 1, " chapters ", chapters.size())
		map.play(1)
		assert(hud.story_talk_running())
		hud.story_talk.skip_button.pressed.emit()
		assert(hud.bosses_overlay.visible and not hud.story_talk_running())
	hud.show_bosses_tab(false)
	var episodes = game.side_episodes()
	for i in episodes.size():
		map.play(Story.ORDER.size() + i)
		var talk = hud.story_talk
		assert(talk.lines == Story.episode_lines(episodes[i], "intro") + Story.episode_lines(episodes[i], "won"))
		while talk.visible:
			assert(game.story_run.is_empty(), "A leitura de capítulos não inicia uma partida")
			if talk.who() == Story.PAGE:
				pages.append(talk.options().panels[0])
			talk.next_entry()
		assert(hud.bosses_overlay.visible and game.story_run.is_empty())
		await process_frame
	assert(pages.size() == 20 and episodes.size() == 45)
	assert(wins == game.skins.story_won and defeated == game.skins.defeated)
	print("STORY_LAB_PASS ", pages.size(), " pages, ", episodes.size(), " side episodes, no matches or awards")
	quit()
