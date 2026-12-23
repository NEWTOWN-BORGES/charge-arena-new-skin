extends SceneTree
const S = preload("res://scripts/progression/skins.gd")
const R = preload("res://scripts/presentation/robots.gd")
const P = preload("res://scripts/gameplay/powers.gd")
var failures := 0

func check(ok: bool, message: String):
	if not ok:
		failures += 1
		push_error(message)

func _initialize():
	call_deferred("run")

func run():
	# The fillers are out of the game (Skins.in_game): here they are put back, so what they bring keeps working for the day
	# they return.
	S.in_game = S.CATALOG.size()
	var game = load("res://scenes/main.tscn").instantiate()
	game.skins.config_path = "user://relic-test.cfg"
	root.add_child(game)
	await process_frame
	var skins = game.skins
	skins.unlock_all = false
	skins.story_won.clear()
	skins.defeated.clear()
	check(R.cast().size() == S.CATALOG.size(), "roster")
	for i in range(24, S.CATALOG.size()):
		var entry: Dictionary = S.CATALOG[i]
		var recipe = R.recipe(i)
		check(S.base_of(i) == entry.relic_of and S.hard_of_boss(entry.relic_of) < 24, entry.name)
		check(P.base_id(entry.ultimate) == entry.boost and not P.is_ultimate(entry.ultimate), entry.name)
		for slot in recipe.parts:
			var part: String = recipe.parts[slot]
			if slot == "legs" and R.part(part).is_empty():
				check(not R.part(part + "_l").is_empty() and not R.part(part + "_r").is_empty(), part)
			elif part != "":
				check(not R.part(part).is_empty(), part)
		check(ResourceLoader.exists("res://art/story/faces/%d.png" % i), entry.name)
	var entries = game.story_entries(false)
	check(not entries[11].open and not entries[14].open and game.story_entries(true).size() == 11, "locked")
	skins.story_won.append("n3")
	entries = game.story_entries(false)
	check(entries[11].open and not entries[12].open and not entries[14].open, "branches")
	game.open_bosses()
	var city = game.hud.city_map
	check(city.active.has("eclipse") and not city.active.has("gancho"), "Voltara districts")
	game.hud.set_hub_lens("historia")
	city.choose(city.point(city.BRANCHES.eclipse))
	check(is_instance_valid(city.menu), "district list")
	city.close_list()
	var old_zoom = city.zoom
	city.magnify(city.size / 2, 1.15)
	check(city.zoom > old_zoom, "map zoom")
	game.hud.show_bosses_tab(true)
	check(city.active.is_empty() and city.pins.is_empty(), "no missions on hard")
	game.hud.close_bosses()
	game.start_story(11, false)
	check(game.hud.story_talk_running(), "intro")
	game.hud.story_talk.close(true)
	await process_frame
	check(game.arena.unit_skins[1] == 24, "first")
	game.rules.winner = 1
	game.finish_level()
	check(not skins.is_unlocked(24), "loss")
	game.start_story(11, false, false)
	game.rules.scores[0] = 1
	game.step_filler()
	check(game.arena.unit_skins[1] == 25, "relay")
	game.rules.phase = "play"
	game.rules.powers[1].charge[2] = 100
	check(game.rules.activate_power(1,2) and game.rules.powers[0].cool[0] == 10, "EMP x2")
	game.rules.winner = 0
	game.finish_level()
	check(skins.is_unlocked(24) and skins.is_unlocked(25) and game.story_entries(false)[12].open, "prizes")
	check(not game.story_hard_open() and not skins.is_unlocked(5), "optional")
	var saved = S.new()
	saved.config_path = skins.config_path
	saved.load_preferences()
	check(saved.story_won.has("fe1") and saved.is_unlocked(24), "save")
	game.return_to_menu()
	skins.story_won.clear()
	for boss in game.story_bosses():
		skins.story_won.append("n%d" % boss)
	var missions = game.side_episodes()
	check(missions.size() == 45, "6 fillers + 39 missions")
	for i in range(6, missions.size()):
		var mission = missions[i]
		check(game.side_open(mission), mission.title)
		skins.story_won.append("f" + mission.id)
	game.start_story(17, false, false)
	game.rules.match_clock = 111.0
	game.step_filler()
	check(game.rules.winner == 1 and game.rules.phase == "finished", "timeout")
	game.return_to_menu()
	game.hud.show_relics([])
	game.hud.show_relics([24])
	await process_frame
	skins.defeated = range(1,72)
	check(skins.platinum() and skins.profile_title() == "PLATINA", "platinum")
	skins.defeated.erase(71)
	check(not skins.platinum(), "incomplete")
	print("RELICS failures=", failures)
	quit(failures)
