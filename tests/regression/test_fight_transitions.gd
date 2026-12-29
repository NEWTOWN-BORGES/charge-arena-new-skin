extends "res://tests/regression/test_fight.gd"
## Saídas de um combo, marcas e comandos que não podem passar para a ronda seguinte.

func run() -> void:
	await process_frame
	g = load("res://scenes/fight.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.hud.set_process(false)
	g.open_menu()
	g.change_place("estadio")
	for skin in 12:
		fresh([skin, (skin + 1) % 12, (skin + 2) % 12], [(skin + 3) % 12, (skin + 4) % 12, (skin + 5) % 12], 1.65)
		var me = g.leader(0)
		var foe = g.leader(1)
		me.press("ataque")
		var lands := await until(func(): return me._struck, 1.1)
		await until(func(): return me.state == "livre", 2.0)
		me.press("disparo")
		var fired := await until(func(): return me.state == "disparo" and me._shots == 1, 0.9)
		check(lands and fired, "Robot %d fires after a melee attack" % skin)
		g.marks.clear()
		g.marks.leave(me, foe)
		var colour: Color = g.marks.colour(foe, 0)
		check(g.marks.many(foe) == 1 and g.marks.get_child_count() == 0 and colour.a > 0.0, "Robot %d marks only the HUD" % skin)
		g.marks.drop(foe)
		check(g.marks.many(foe) == 0, "Robot %d drops its mark" % skin)
		await process_frame
	fresh([0, 7, 9], [1, 3, 5], 5.0)
	var f = g.leader(0)
	f._shot_in = 0.08
	f.press("disparo")
	check(await until(func(): return f._shots == 1, 0.7), "A shot buffered shortly before cooldown fires")
	g.hud._hold = 0.14
	g.hud._press_t[1] = 0.34
	g.hud._roles[2] = "guarda"
	g.pause(true)
	check(g.hud._roles.is_empty() and g.hud._hold < 0 and g.hud._press_t.is_empty(), "Pausing drops held buttons")
	g.pause(false)
	g.sides[0].combo_hurt = 152.0
	g.sides[0].guard_wait = 1.0
	f.jumps = 2
	f.blind = 0.4
	f._shot_in = 0.5
	g.next_round()
	check(f.jumps == 0 and f.blind == 0 and f._shot_in == 0 and g.sides[0].combo_hurt == 0 and g.sides[0].guard_wait == 0, "Round has clean jump, shot, combo and guard counters")
	g.open_menu()
	await frames(3)
	g.queue_free()
	g = null
	await create_timer(1.0).timeout
	quit(1 if failures else 0)
