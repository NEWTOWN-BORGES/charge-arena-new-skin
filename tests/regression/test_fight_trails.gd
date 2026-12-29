extends "res://tests/regression/test_fight.gd"
## A trajetória segue a pose e acaba com o gesto, qualquer que seja o ritmo do ecrã.

func _empty(f) -> bool:
	return not f._wake.visible and f._wake._past.is_empty() and f._edge._arcs.is_empty() \
		and f._trail._dots.is_empty() and f._trail.mesh.get_surface_count() == 0 \
		and (f._smear == null or (f._smear._past.is_empty() and (not is_instance_valid(f._smear.node) or not f._smear.node.visible)))

## Os arcos de cor são independentes da fita. No shader, limb[0..1] são
## as pernas e limb[2..3] os braços. A componente y dá a intensidade.
func _arc(f, first: int) -> bool:
	var smear = f._smear
	if smear == null or not is_instance_valid(smear.node) or not smear.node.is_visible_in_tree() or smear._past.size() < 2:
		return false
	var limbs = smear.node.material_override.get_shader_parameter("limb")
	return limbs is PackedVector4Array and limbs.size() == 4 and maxf(limbs[first].y, limbs[first + 1].y) > 0.02

func _move(f, rate: int) -> void:
	var dt := 1.0 / rate
	var tag := "%d FPS" % rate
	var start: Vector3 = f.position
	f.clear_trails()
	f.vel = Vector3.FORWARD * 7.0
	var arcs = f._smear
	for k in range(0, rate / 3):
		f.position += f.vel * dt
		f._wake.trace(f, dt, "both", false)
		arcs.trail(f.motion, dt)
	var w = f._wake
	var end: Vector4 = w._path[0]
	var tail: Vector4 = w._path[w.POINTS - 1]
	check(w.visible and is_equal_approx(tail.z - end.z, 7.0 * w.LIFE), tag + " samples the same distance at constant speed")
	check(w._path[2 * w.POINTS].w > 0.9 and w._path[3 * w.POINTS].w > 0.9, tag + " draws both fists independently")
	var delta: Vector3 = f.pivot.global_basis * (arcs._from[0] - arcs._now[0])
	check(delta.is_equal_approx(-f.vel * 0.085 * 0.24), tag + " samples the same arc tail between poses")
	var poses: int = arcs._past.size()
	var count: int = w._past.size()
	for k in 45:
		w.trace(f, 0.0, "both", false)
		arcs.trail(f.motion, 0.0)
	check(arcs._past.size() == poses and w._past.size() == count, tag + " does not append frozen poses")
	f._trail.add(Vector3.ZERO, Vector3.UP)
	f._trail.add(Vector3.RIGHT, Vector3.RIGHT + Vector3.UP)
	f._trail.tick(dt)
	f._edge.add(Vector3.ZERO, Vector3.RIGHT, Vector3.RIGHT * 2)
	f.place(start, Vector3.FORWARD)
	check(_empty(f), tag + " relocation discards body, weapon and blade trails")
	for k in 6:
		f.position += Vector3.RIGHT * 6.0 * dt
		w.trace(f, dt, "l", false)
		arcs.trail(f.motion, dt)
	f.position += Vector3.RIGHT * 4.0
	w.trace(f, dt, "l", false)
	arcs.trail(f.motion, dt)
	check(arcs._past.size() == 1 and not w.visible and w._past.size() <= 1, tag + " cannot join the two sides of a teleport")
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
		var leg_frames := 0
		var intact := true
		for i in 78:
			f.go = Vector3.FORWARD * (0.12 if i < 24 else 1.0)
			g.step(1.0 / 60.0)
			if i < 24:
				quiet = quiet and not f._wake.visible and not _arc(f, 0) and not _arc(f, 2)
			else:
				ran = ran or f._wake.visible
				if base == 0 and f.vel.length() > 5.0 and _arc(f, 0):
					leg_frames += 1
					if leg_frames == 1:
						f.clear_trails()
						check(_empty(f), "Clearing an active stride hides the arcs and forgets the previous pose")
			intact = intact and f.motion.smear == null and f.motion._legs.all(func(leg): return leg.visible) and f.motion._upper.all(func(arm): return arm.visible)
		check(quiet and ran and intact, tag + " walks quietly and runs with a trail and all limbs visible")
		if base == 0:
			check(leg_frames > 1, "BIT draws leg arcs during a run and resumes after clearing (%d frames)" % leg_frames)
		f.go = Vector3.ZERO
		await frames(36)
		check(_empty(f), tag + " leaves nothing behind at rest")
		f.place(Vector3(0, 0, 0.9), Vector3.FORWARD)
		g.leader(1).place(Vector3(0, 0, -0.9), Vector3.BACK)
		var clean := true
		var punch_frames := 0
		for i in 100:
			f.press("ataque")
			g.step(1.0 / 60.0)
			if base == 0 and f.state == "ataque" and f.clip in ["bit_um", "bit_dois"] and _arc(f, 2):
				punch_frames += 1
			clean = clean and f._wake._past.size() <= 32 and f.motion.smear == null
			if f._wake.visible:
				for p in f._wake._path:
					clean = clean and p.is_finite() and p.w >= 0.0 and p.w <= 1.0
		if base == 0:
			check(punch_frames > 1, "BIT draws arm arcs during ordinary punches (%d frames)" % punch_frames)
		f.enter("atingido")
		check(clean and _empty(f), tag + " keeps combo trails bounded and clears them on interruption")
		await process_frame
	g.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)
