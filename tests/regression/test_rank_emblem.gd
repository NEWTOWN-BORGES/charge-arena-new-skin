extends SceneTree
# The emblems of the ranked tiers: every tier has its pieces, one turns into the next piece by piece, the map's card shows the
# player's and climbs the ladder, and a promotion on the ranked screen ends on the new one.
const RankEmblem = preload("res://scripts/ui/rank_emblem.gd")
const RankStage = preload("res://scripts/ui/rank_stage.gd")
const Ranked = preload("res://scripts/progression/ranked.gd")
const TMP = "res://tests/rank-emblem.tmp"
var failures := 0

func check(ok: bool, description: String) -> void:
	if ok:
		print("PASS: ", description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var whole := true
	var grows := true
	var feathers := -1
	for index in Ranked.TIERS.size():
		var id := String(Ranked.TIERS[index].id)
		var sheet: Texture2D = load("res://art/ui/ranked/%s.webp" % id)
		var parts: Array = RankEmblem.parts_of(index)
		var places := parts.map(func(part): return String(part.casa))
		whole = whole and sheet != null and places.has("escudo") and places.has("visor")
		for part in parts:
			whole = whole and Rect2(Vector2.ZERO, sheet.get_size()).encloses(Rect2(part.folha[0], part.folha[1], part.folha[2], part.folha[3]))
			whole = whole and part.em[0] + part.folha[2] <= 640 and part.em[1] + part.folha[3] <= 640
		var count := places.filter(func(place): return place.begins_with("pena")).size()
		grows = grows and count >= feathers
		feathers = count
		whole = whole and RankEmblem.icon(index).get_width() == 256
	check(whole, "The eleven tiers have their pieces, all inside their sheet and their frame")
	check(grows and feathers == 7, "The wings only grow on the way up, to the seven feathers of SOBERANO")

	# One into the next.
	var emblem := RankEmblem.new()
	emblem.size = Vector2(400, 400)
	root.add_child(emblem)
	var told: Array = []
	emblem.started.connect(func(from, to): told.append(["started", from, to]))
	emblem.turned.connect(func(tier): told.append(["turned", tier, emblem.shown_now()]))
	emblem.settled.connect(func(tier): told.append(["settled", tier, emblem.busy()]))
	emblem.show_tier(3)
	check(emblem.tier == 3 and not emblem.busy() and emblem.away("escudo") == 0.0, "GOLD stands whole")
	emblem.morph_to(4)
	emblem._process(0.40)
	check(emblem.shown_now() == 3 and emblem.away("pena0") == 1.0 and emblem.away("coroa") == 1.0, "Its wings and crown are folded behind the shield first")
	emblem._process(0.16)
	check(emblem.shown_now() == 4 and emblem.away("pena0") == 1.0 and not emblem.sparks.is_empty(), "The shield turns with a burst and is already PLATINUM, wings still folded")
	emblem._process(0.74)
	check(absf(emblem.away("pena0")) < 0.05 and absf(emblem.away("coroa")) < 0.05, "Then it opens piece by piece")
	emblem._process(1.0)
	check(emblem.tier == 4 and not emblem.busy() and told == [["started", 3, 4], ["turned", 4, 4], ["settled", 4, false]], "It ends whole, and says each step once")
	check(emblem.sheets.keys() == [4], "Only the one on screen stays in memory")
	emblem.queue_free()

	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.ranked.path = TMP
	game.ranked.tier = 9
	# The map's card.
	var stage := RankStage.new()
	stage.size = Vector2(672, RankStage.HIGH)
	root.add_child(stage)
	stage.start(game.hud, null, "ESTÁDIO DE VOLTARA")
	check(stage.shown == 9 and stage.emblem.tier == 9, "The card opens on the player's own tier")
	check(stage.after(9) == 10 and stage.after(10) == 9 and stage.after(2) == 3, "It climbs to SOBERANO and comes back to the player's")
	stage._process(RankStage.FIRST + 0.1)
	check(stage.emblem.busy() and stage.emblem.going == 10, "After a moment it turns into the next one")
	stage.emblem._process(2.0)
	check(stage.shown == 10 and stage.hold == RankStage.HOLD, "And stays on it for a beat")
	stage.stop()
	check(stage.emblem.sheets.is_empty(), "Closed, it holds nothing")
	stage.queue_free()
	# From the map: the stadium.
	game.hud.open_world()
	await process_frame
	var map = game.hud.city_map
	map.open_spot(map.spots.filter(func(spot): return String(spot.modo) == "ranked")[0], 0.0)
	check(map.rank_stage.visible and not map.spot_picture.visible and map.rank_stage.alive, "The stadium's card on the map is the emblems'")
	map.rank_stage._process(RankStage.FIRST + 0.1)
	check(game.hud.emblem_turning(), "While one turns into another the game does not rest")
	map.close_spot()
	check(not map.rank_stage.alive and not game.hud.emblem_turning(), "And stops with it")

	# A promotion.
	var heard: Array = []
	game.hud.ensure_ranked_screen()
	var screen = game.hud.ranked_screen
	screen.sound.connect(func(name): heard.append(name))
	var before: Dictionary = game.ranked.snapshot()
	game.ranked.tier = 10
	screen.celebrate({"event": "promoted", "before": before, "after": game.ranked.snapshot(), "gain": 0})
	check(screen.busy and screen.emblem.tier == 9, "A promotion opens on the old emblem")
	var limit := Time.get_ticks_msec() + 9000
	while screen.busy and Time.get_ticks_msec() < limit:
		await process_frame
	check(screen.emblem.tier == 10 and heard == ["shatter", "assemble", "promoted"], "It turns into the new one, with its three sounds")
	screen.peek(2)
	check(screen.emblem.going == 2, "A tap on the ladder shows that tier")
	screen.close(true)
	check(not screen.visible and screen.emblem.sheets.is_empty(), "Closing it lets the pictures go")
	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP))
	print("RANK_EMBLEM_RESULT failures=", failures)
	quit(failures)
