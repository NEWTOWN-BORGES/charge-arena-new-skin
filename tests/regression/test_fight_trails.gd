extends "res://tests/regression/test_fight.gd"
## A trajetória segue a pose e acaba com o gesto, qualquer que seja o ritmo do ecrã.

func _empty(f) -> bool:
	return not f._wake.visible and f._wake._past.is_empty() and f._edge._arcs.is_empty() \
		and f._trail._dots.is_empty() and f._trail.mesh.get_surface_count() == 0

func _move(f, rate: int) -> void:
	var dt := 1.0 / rate
	var tag := "%d FPS" % rate
	var start: Vector3 = f.position
	f.clear_trails()
	f.vel = Vector3.FORWARD * 7.0
	for k in range(0, rate / 3):
		f.position += f.vel * dt
		f._wake.trace(f, dt, "both", false)
	var w = f._wake
	var end: Vector4 = w._path[0]
	var tail: Vector4 = w._path[w.POINTS - 1]
	check(w.visible and is_equal_approx(tail.z - end.z, 7.0 * w.LIFE), tag + " samples the same distance at constant speed")
	check(w._path[2 * w.POINTS].w > 0.9 and w._path[3 * w.POINTS].w > 0.9, tag + " draws both fists independently")
	var count: int = w._past.size()
	for k in 45:
		w.trace(f, 0.0, "both", false)
	check(w._past.size() == count, tag + " does not append frozen poses")
	f._trail.add(Vector3.ZERO, Vector3.UP)
	f._trail.add(Vector3.RIGHT, Vector3.RIGHT + Vector3.UP)
	f._trail.tick(dt)
	f._edge.add(Vector3.ZERO, Vector3.RIGHT, Vector3.RIGHT * 2)
	f.place(start, Vector3.FORWARD)
	check(_empty(f), tag + " relocation discards body, weapon and blade trails")
	for k in 6:
		f.position += Vector3.RIGHT * 6.0 * dt
		w.trace(f, dt, "l", false)
	f.position += Vector3.RIGHT * 4.0
	w.trace(f, dt, "l", false)
	check(not w.visible and w._past.size() <= 1, tag + " cannot join the two sides of a teleport")
	f.position = start
	f.vel = Vector3.ZERO
	f.clear_trails()

func run() -> void:
	await process_frame
	g = load("res://scenes/fight.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.hud.set_process(false)
	fresh([0, 7, 9], [1, 3, 5], 10.0)
	for fps in [30, 60, 120]:
		_move(g.leader(0), fps)
	for base in Rules.KITS.size():
		var tag: String = g.called(base)
		fresh([base, (base + 1) % 12, (base + 2) % 12], [(base + 3) % 12, (base + 4) % 12, (base + 5) % 12], 11.0)
		var f = g.leader(0)
		var quiet := true
		var ran := false
		var intact := true
		for i in 78:
			f.go = Vector3.FORWARD * (0.12 if i < 24 else 1.0)
			g.step(1.0 / 60.0)
			if i < 24:
				quiet = quiet and not f._wake.visible
			else:
				ran = ran or f._wake.visible
			intact = intact and f.motion.smear == null and f.motion._legs.all(func(leg): return leg.visible) and f.motion._upper.all(func(arm): return arm.visible)
		check(quiet and ran and intact, tag + " walks quietly and runs with a trail and all limbs visible")
		f.go = Vector3.ZERO
		await frames(36)
		check(_empty(f), tag + " leaves nothing behind at rest")
		f.place(Vector3(0, 0, 0.9), Vector3.FORWARD)
		g.leader(1).place(Vector3(0, 0, -0.9), Vector3.BACK)
		var clean := true
		for i in 100:
			f.press("ataque")
			g.step(1.0 / 60.0)
			clean = clean and f._wake._past.size() <= 32 and f.motion.smear == null
			if f._wake.visible:
				for p in f._wake._path:
					clean = clean and p.is_finite() and p.w >= 0.0 and p.w <= 1.0
		f.enter("atingido")
		check(clean and _empty(f), tag + " keeps combo trails bounded and clears them on interruption")
		await process_frame
	g.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)
