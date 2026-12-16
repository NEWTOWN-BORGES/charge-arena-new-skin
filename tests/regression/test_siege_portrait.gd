extends SceneTree
# Castle Siege up to the pick, upright like the menus: the pick laid out tall (three tabs, VOLTAR
# and JOGAR at the bottom, the options in a sheet), every key on screen and apart, the NEXUS time
# kept between visits; the loading screen's 3v3 cards inside the screen whatever the team size,
# and its "turn the phone" sign while the screen is still upright.
const Pick = preload("res://scripts/castle_siege/siege_pick.gd")
const Loading = preload("res://scripts/castle_siege/siege_loading.gd")
const SiegeControls = preload("res://scripts/castle_siege/siege_controls.gd")
var failures = 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
	else:
		print("PASS: ", message)

func _initialize() -> void:
	call_deferred("run")

func frames(n: int = 3) -> void:
	for i in n:
		await process_frame

func screen_hits(pick) -> Array:
	var out: Array = []
	for h in pick._hits:
		out.append({"rect": Rect2(pick._o + (h.rect as Rect2).position * pick._k, (h.rect as Rect2).size * pick._k), "id": String(h.id), "arg": h.arg})
	return out

func ids(hits: Array) -> Array:
	return hits.map(func(h): return h.id)

func laid_out(hits: Array, screen: Rect2, sheet: bool) -> bool:
	# On screen; apart (the sheet's own shade, which covers the page behind it, aside).
	for i in hits.size():
		if hits[i].id == "sheet_close" and sheet:
			continue
		if not screen.grow(0.5).encloses(hits[i].rect):
			return false
		for j in range(i + 1, hits.size()):
			if hits[j].id == "sheet_close" and sheet:
				continue
			if (hits[i].rect as Rect2).intersects(hits[j].rect):
				return false
	return true

func run() -> void:
	for size in [Vector2i(720, 1600), Vector2i(720, 1280)]:
		root.size = size
		root.content_scale_size = Vector2i(720, 1280)
		var pick = Pick.new()
		root.add_child(pick)
		await frames()
		var label := "%dx%d" % [size.x, size.y]
		var screen := Rect2(Vector2.ZERO, pick.panel.size)
		check(pick._tall, label + ": the pick is laid out tall")
		var wanted := {0: ["robot", 24], 1: ["ability", 5], 2: ["map", 7]}
		for t in 3:
			pick.tab = t
			pick.panel.queue_redraw()
			await frames(2)
			var hits := screen_hits(pick)
			var names := ids(hits)
			check(names.count(wanted[t][0]) == wanted[t][1], label + ": tab %d shows its %d %s keys" % [t, wanted[t][1], wanted[t][0]])
			check(names.count("tab") == 3 and names.has("back") and names.has("play") and names.has("net") and names.has("options"), label + ": tab %d keeps the tabs, VOLTAR, JOGAR, the room and the options" % t)
			check(laid_out(hits, screen, false), label + ": tab %d: every key on screen, none over another" % t)
		pick.tab = 0
		for expected in [24,48,0]:
			pick._act({"id":"robot_next"})
			pick.panel.queue_redraw()
			await frames(2)
			var page = pick._hits.filter(func(h):return h.id == "robot")
			check(page.size() == 24 and page[0].arg == expected and page[-1].arg == expected + 23 and laid_out(screen_hits(pick),screen,false), "Pilot page starting at %d" % expected)
		pick.tab = 2
		pick.panel.queue_redraw()
		await frames(2)
		var hits := screen_hits(pick)
		var play: Rect2 = hits.filter(func(h): return h.id == "play")[0].rect
		var back: Rect2 = hits.filter(func(h): return h.id == "back")[0].rect
		check(play.end.y >= screen.size.y * 0.9 and back.end.y >= screen.size.y * 0.9 and play.size.x > screen.size.x * 0.5, label + ": JOGAR (wide) and VOLTAR at the bottom, where the thumb is")
		if size.y == 1600:
			# A tap on a tab opens it.
			var map_tab: Rect2 = hits.filter(func(h): return h.id == "tab" and int(h.arg) == 1)[0].rect
			pick.tap(map_tab.get_center())
			check(pick.tab == 1, "A tap on ABILIDADES opens it")
			pick._act({"id": "options", "arg": null})
			pick.panel.queue_redraw()
			await frames(2)
			var sheet := screen_hits(pick)
			var sheet_ids := ids(sheet)
			check(pick.sheet_open and ["edit", "auto", "fire_ads", "free", "spectate", "sheet_close"].all(func(i): return sheet_ids.has(i)) and not sheet_ids.has("play"), "The options sheet: EDITAR BOTÕES, TIRO AUTO, MIRAR AO DISPARAR, MODO LIVRE and ESPECTADOR, over the page")
			check(laid_out(sheet, screen, true), "The sheet's keys are on screen and apart")
			pick._act({"id": "sheet_close", "arg": null})
			check(not pick.sheet_open, "and it closes")
			# The NEXUS time is kept for the next visit.
			pick.map_id = "nexus"
			var before: int = pick.nexus_minutes
			pick._act({"id": "duration", "arg": null})
			var again = Pick.new()
			root.add_child(again)
			check(pick.nexus_minutes != before and again.nexus_minutes == pick.nexus_minutes and int(SiegeControls.load_options().nexus_minutes) == pick.nexus_minutes, "TEMPO is kept: the next pick opens with %d min" % pick.nexus_minutes)
			again.queue_free()
		pick.queue_free()
		await frames(1)
	# Wide windows keep the 1280x720 sheet.
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
	var wide = Pick.new()
	root.add_child(wide)
	await frames()
	check(not wide._tall and ids(screen_hits(wide)).count("robot") == 24 and ids(screen_hits(wide)).has("edit"), "Wide: the sheet of always, all on one page")
	wide.queue_free()
	await frames(1)

	# The loading screen: each team in its half, 1, 2 or 3 a side, while sliding in and after.
	var fits := true
	for n in [1, 2, 3]:
		for side in 2:
			for i in n:
				for slide in [0.0, 0.5, 1.0]:
					var r: Rect2 = Loading.card_rect(side, i, n, slide)
					fits = fits and Rect2(Vector2(20, 0), Vector2(1240, 720)).encloses(r) and (r.end.x <= 610.0 if side == 0 else r.position.x >= 670.0)
	check(fits, "Loading: the cards stay inside the screen and in their half (1v1, 2v2, 3v3, sliding in)")
	for size in [Vector2i(720, 1600), Vector2i(1600, 720)]:
		root.size = size
		root.content_scale_size = Vector2i(720, 1280)
		var l = Loading.new()
		l.setup([{"team": 0, "skin": 0, "who": "TU", "local": true, "slot": 0, "abilities": ["gancho", "jato"], "ultimate": ""}])
		root.add_child(l)
		await frames()
		check(l.turning() == (size.y > size.x), "Loading at %dx%d: %s" % [size.x, size.y, "the turn-the-phone sign" if size.y > size.x else "the match cards"])
		l.free()
	print("SIEGE_PORTRAIT_RESULT failures=%d" % failures)
	quit(failures)
