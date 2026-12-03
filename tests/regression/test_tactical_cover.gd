extends "res://tests/regression/test_castle_siege_overload.gd"

func run() -> void:
	var cs = CastleSiege.new()
	cs.team_size = 3
	cs.objective = "sobrecarga"
	cs.map_id = "tatico"
	cs.spectator = true
	cs.open_shop_at_start = false
	root.add_child(cs)
	for b in cs.bots:
		b.active = false
	await seconds(1.0)
	var cover = cs.tactical_cover
	var p: Vector3 = cover.positions[0]
	cover.destroy_near(p, 1.0)
	await frames(3)
	check(not cover.alive[0] and cover.alive[1], "só a cobertura atingida é destruída")
	var blue = cs.robots.filter(func(r): return r.team == Config.TEAM_BLUE)[0]
	place(blue, p - Vector3.UP * 1.5)
	await frames(2)
	cover.restore_near(p, 4)
	check(not cover.alive[0], "Florescer não fecha a cobertura sobre um robô")
	place(blue, p + Vector3(8, 0, 0))
	await frames(2)
	cs.abilities.cast_ultimate(blue, "bloom")
	check(cover.alive[0], "Florescer recupera a cobertura próxima livre")
	cs.abilities.cast_ultimate(blue, "surge")
	check(blue.kit.speed_mult() > 1.0, "Surge aumenta a mobilidade")
	cs.queue_free()
	await frames(3)
	print("FAILURES: %d" % failures)
	quit(1 if failures else 0)
