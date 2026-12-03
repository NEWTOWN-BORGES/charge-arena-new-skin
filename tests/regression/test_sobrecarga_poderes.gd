extends "res://tests/regression/test_castle_siege_overload.gd"

func run() -> void:
	var cs = build(true)
	for b in cs.bots:
		b.active = false
	await seconds(1.2)
	var blue: Array = cs.robots.filter(func(r): return r.team == Config.TEAM_BLUE)
	var red: Array = cs.robots.filter(func(r): return r.team == Config.TEAM_RED)
	var ground: Vector3 = cs.nav.closest(Vector3(-20, 0, 0)) + Vector3.UP * 0.1
	place(blue[0], ground)
	place(blue[1], ground + Vector3.RIGHT * 3)
	place(red[0], ground + Vector3.RIGHT * 6)
	var ov = cs.overload
	ov.pick(blue[1])
	blue[1].kit.ult_charge = 0.0
	red[0].kit.ult_charge = 0.0
	await seconds(1.0)
	check(blue[1].kit.ult_charge > 1.7 and red[0].kit.ult_charge > 1.7, "portador e interceptor carregam ultimate na disputa")
	cs.abilities.cast(blue[0], "bolha")
	check(blue[0].bubble_hp == 70 and blue[1].bubble_hp == 35 and red[0].bubble_hp == 0, "a escolta partilha a Bolha com o portador aliado")
	blue[1].health = 15
	red[0].health = 15
	cs.abilities.cast_ultimate(blue[0], "bloom")
	check(blue[1].health == 55 and red[0].health == 15, "Florescer cura a equipa em redor")
	cs.abilities.cast_ultimate(blue[0], "plating")
	check(blue[0].bubble_hp == 70 and blue[1].bubble_hp == 55 and red[0].bubble_hp == 0, "Couraça protege aliados e preserva o escudo mais forte")
	cs.abilities.windup = 0.1
	cs.abilities.begin_ultimate(red[0], "plunder")
	await seconds(0.35)
	check(ov.carrier == red[0], "Pilhagem rouba a Carga ao portador exposto")
	check(cs.spectate._last_cast.has(red[0]), "o espectador identifica a ultimate do robô")
	cs.queue_free()
	await frames(3)

	var live = build(true)
	var uses := {}
	var supers := {}
	live.abilities.cast_done.connect(func(_r, id: String, _t: Dictionary): uses[id] = int(uses.get(id, 0)) + 1)
	live.abilities.ult_begun.connect(func(_r, id: String, _t: Dictionary): supers[id] = int(supers.get(id, 0)) + 1)
	for i in 150:
		await seconds(1.0)
		if live.winner >= 0 or (uses.size() >= 2 and not supers.is_empty()):
			break
	check(uses.size() >= 2, "partida de seis bots: habilidades lançadas %s" % str(uses))
	check(not supers.is_empty(), "partida de seis bots: ultimates carregadas e lançadas %s" % str(supers))
	live.queue_free()
	await frames(3)
	print("FAILURES: %d" % failures)
	quit(1 if failures else 0)
