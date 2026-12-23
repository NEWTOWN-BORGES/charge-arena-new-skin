extends SceneTree
## The card of an ultimate (ui/ultimate_card.gd): a picture, a colour and a line for every robot, the match held while it is up and
## picking up again after; and the walls of five lives.
const Rules = preload("res://scripts/gameplay/arena_rules.gd")
const Card = preload("res://scripts/ui/ultimate_card.gd")
const Lines = preload("res://scripts/progression/ultimate_lines.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const Powers = preload("res://scripts/gameplay/powers.gd")
const Campaign = preload("res://scripts/progression/campaign.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const IDLE := {"move": Vector2.ZERO, "fire": false}
var failures := 0

func check(ok: bool, text: String) -> void:
	if ok:
		print("PASS: ", text)
	else:
		failures += 1
		push_error("FAIL: " + text)

func _initialize() -> void:
	call_deferred("run")

func fight(ultimate: String, cinematic: bool) -> Rules:
	var r = Rules.new()
	r.loadouts = [["blast", "rapid", ultimate], ["blast", "air", ""]]
	r.reset_match()
	r.phase = "play"
	r.timer = 0.0
	r.cinematic = cinematic
	r.powers[0].charge = [99, 99, 99]
	return r

## Seconds on the clock from the press to the moment the ultimate lands.
func landing(r: Rules) -> float:
	var clock := 0.0
	while clock < 6.0:
		r.step(1.0 / 60.0, [IDLE, IDLE])
		clock += 1.0 / 60.0
		if r.events.any(func(e): return e.kind == "ultimate"):
			return clock
	return -1.0

func run() -> void:
	# Every robot of the game has its own.
	var lost: Array = []
	var long: Array = []
	for skin in 24:
		var picture = load(Card.ART % skin) if ResourceLoader.exists(Card.ART % skin) else null
		if picture == null or picture.get_size() != Card.ART_SIZE or not Card.SPOTS.has(skin) or Lines.LINES.get(skin, []).is_empty():
			lost.append(skin)
		for line in Lines.LINES.get(skin, []):
			if line.length() > 34:
				long.append(line)
	check(lost.is_empty(), "The 24 robots have a picture, a spot for the power and a line %s" % str(lost))
	check(long.is_empty(), "Every line is read in a second %s" % str(long))
	var tones := {}
	for skin in 12:
		tones[Card.hue(skin, "sun_ray").to_html(false)] = true
	check(tones.size() >= 11, "Each in its own colour (%d)" % tones.size())
	var wide: Array = []
	var same: Array = []
	for lang in ["pt", "en", "fr", "es", "it"]:
		TranslationServer.set_locale(lang)
		for skin in 24:
			var entry: Dictionary = Powers.entry(String(Skins.CATALOG[skin].ultimate))
			if not entry.is_empty() and UiKit.title_font().get_string_size(tr(String(entry.name)), HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x > 520.0:
				wide.append([lang, entry.name])
			for line in Lines.LINES[skin]:
				if UiKit.strong_font().get_string_size("«%s»" % tr(line), HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x > 610.0:
					wide.append([lang, line])
				if lang != "pt" and tr(line) == line:
					same.append([lang, line])
	TranslationServer.set_locale("pt")
	check(wide.is_empty(), "The names and the lines fit in the five languages %s" % str(wide))
	check(same.is_empty(), "and are translated %s" % str(same))

	# The match waits for it, and only for it.
	var plain := landing_of("sun_ray", false)
	var held := landing_of("sun_ray", true)
	check(absf(plain - Rules.ULTIMATE_WINDUP) < 0.05, "Without the card an ultimate lands in two seconds (%.2f)" % plain)
	check(held - plain > 1.0 and held - plain < 1.4, "With it the match is held a little over a second (%.2f)" % (held - plain))
	var r := fight("sun_ray", true)
	check(r.activate_power(0, 2) and r.card_time > 1.0, "The press brings the card")
	var before: float = r.elapsed
	for i in 60: r.step(1.0 / 60.0, [IDLE, IDLE])
	check(r.elapsed - before < 0.08, "For a second everything all but stands still (%.3f s)" % (r.elapsed - before))
	for i in 30: r.step(1.0 / 60.0, [IDLE, IDLE])
	before = r.elapsed
	for i in 30: r.step(1.0 / 60.0, [IDLE, IDLE])
	check(is_zero_approx(r.card_time) and absf(r.elapsed - before - 0.5) < 0.01, "and then it runs at full speed again")
	r = fight("sun_ray", true)
	r.activate_power(0, 0)
	check(is_zero_approx(r.card_time), "An ordinary ability stops nothing")

	# In the game.
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.game_settings.tutorial_match = true
	game.skins.selected = 10
	game.start_pve()
	if game.get("intro") != null and is_instance_valid(game.intro): game.intro.hide()
	for i in 6: await process_frame
	var cards: Array = game.hud.ultimate_cards
	check(cards.size() == 2 and not cards[0].busy() and not cards[1].busy(), "Two cards wait, the rival's and yours")
	game.pause_ai = true
	game.rules.phase = "play"
	game.arena.set_skin(0, 10, false)
	for i in 3: await process_frame
	check(game.rules.cinematic, "The game holds its matches for them")
	game.rules.events.clear()
	game.rules.loadouts[0] = ["blast", "air", "sun_ray"]
	game.rules.powers[0].charge = [99, 99, 99]
	game.rules.activate_power(0, 2)
	game.play_events()
	game.rules.events.clear()
	var mine = cards[1]
	check(mine.busy() and not cards[0].busy() and mine.title == "COROA SOLAR" and mine.who == "HÉLIO" and mine.words == Lines.of(10, 0) and mine.robot.texture != null, "The HÉLIO calls COROA SOLAR: «%s»" % mine.words)
	check(mine.spot.y > cards[0].spot.y and mine.mouse_filter == Control.MOUSE_FILTER_IGNORE, "on your half, out of the way of your fingers")
	game.hud.announce_ultimate(5, "singularity", 1)
	check(cards[0].busy() and not cards[0].mine and cards[0].spot.y < mine.spot.y and cards[0].tone.is_equal_approx(Color(Card.Shards.VOID)), "The ECLIPSE answers on the other, in the colour of the anomaly")
	mine._process(1.0)
	check(mine.busy() and mine.robot.visible and mine.flare.visible, "One has the time to read it")
	mine._process(0.6)
	cards[0]._process(1.6)
	check(not mine.visible and not cards[0].visible and not mine.is_processing(), "and it is gone in a second and a half")
	game.hud.announce_ultimate(10, "sun_ray", 0)
	check(mine.words == Lines.of(10, 1) and mine.words != Lines.of(10, 0), "The second time he says something else")
	game.rules.events.append({"kind": "ultimate_charge", "id": "sun_ray", "team": 0, "p": Vector2.ZERO, "pilot": 0, "echo": true})
	mine.quiet()
	game.play_events()
	game.rules.events.clear()
	check(not mine.busy(), "An ECO of it brings no card")
	game.hud.announce_ultimate(10, "sun_ray", 0)
	game.rules.card_time = 1.0
	game.pause_pve()
	check(not mine.visible and is_zero_approx(game.rules.card_time), "A pause takes it away")
	game.resume_pve()
	mine.prepare([10, 5])
	check(mine.warming > 0 and mine.pictures.size() == 2, "It is drawn unseen before the match")
	for i in 6: await process_frame
	check(not mine.visible and not mine.busy(), "and waits")
	game.hud.announce_ultimate(10, "sun_ray", 0)

	# Five lives in every brick, and nothing else changed.
	check(Rules.BRICK_LIVES == 5 and Campaign.LEVELS.all(func(level): return int(level.map.get("lives", 5)) == 5), "Every wall has bricks of five lives")
	check(game.rules.bricks.all(func(b): return b.hp == 5) and is_equal_approx(Rules.brick_scale(5), 1.0), "which start whole")
	var sizes: Array = range(8).map(func(n): return Rules.brick_scale(n))
	check(range(1, 8).all(func(n): return sizes[n] > sizes[n - 1]) and sizes.back() <= 1.18, "and shrink a little with each one lost %s" % str(sizes))
	check(Rules.BRICK_MAX_LIVES == 7, "FLORESCER still puts two on top of a whole one")
	check(Rules.EXPLOSION_DAMAGE == 2 and Rules.BOOST_DAMAGE == 2 and Rules.TURRET_LIVES == 5 and Rules.PLAYER_LIVES == 5 and game.rules.players[0].hp == 5, "Blows and pilots are as they were")
	var target := range(game.rules.bricks.size()).filter(func(i): return game.rules.bricks[i].team == 1)[0] as int
	var node: Node3D = game.arena.brick_nodes[target]
	var lights := func() -> int: return range(5).filter(func(n): return node.get_node("HP%d" % n).visible).size()
	check(lights.call() == 5, "Five lights on it")
	game.rules.damage_brick(target, 2, 0, game.rules.bricks[target].p)
	game.arena.update_state(game.rules, 0, 0.016)
	check(game.rules.bricks[target].hp == 3 and lights.call() == 3, "and three after a blow of two")
	game.return_to_menu()
	check(not mine.visible, "Back on the menu no card is left")
	game.queue_free()
	for i in 3: await process_frame
	print("ULTIMATE_CARD_RESULT failures=%d" % failures)
	quit(failures)

func landing_of(id: String, cinematic: bool) -> float:
	var r := fight(id, cinematic)
	r.activate_power(0, 2)
	return landing(r)
