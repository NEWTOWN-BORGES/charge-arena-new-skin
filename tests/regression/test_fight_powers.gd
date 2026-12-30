extends "res://tests/regression/test_fight.gd"
## As armas deixam de mandar no alvo depois de uma fuga ou de uma mudança de cena.

func _interrupt_ult() -> void:
	fresh([1, 5, 6], [3, 0, 9], 14.0)
	var first = g.leader(0)
	g.sides[1].life = Rules.LIFE * 0.5
	check(g.start_ult(first) and first.state == "ult", "SALVO starts an ultimate")
	await frames(5)
	check(g.awaken(1), "BROTO interrupts during the wind-up")
	var back: bool = await until(func(): return g.phase == "luta", 6.0)
	check(back and g.leader(1).awake and first.state == "livre", "Both can fight again after the interrupted ultimate (%s)" % first.state)
	first.press("ataque")
	await step()
	check(first.state == "ataque", "The interrupted player can attack")

func _shots() -> void:
	for fps in [30, 60, 120]:
		fresh([1, 5, 6], [8, 0, 9], 3.0)
		var salvo = g.leader(0)
		var rival = g.leader(1)
		# Um tiro rasante: a bala toca com o meio do trajeto mas não com as pontas.
		var at: Vector3 = rival.chest() + Vector3(1.0, 0, 0.408)
		g.powers._object(salvo, "bala", 2.4, at, Vector3.FORWARD * 34.0, 0.42,
			g.powers.blow(9.5, "leve", Color.WHITE), 0.5, 0.0, 4.0, true)
		for frame in fps / 10:
			g.powers.tick(Rules.FIGHT_SPEED / fps)
		check(g.sides[0].combo == 1 and g.powers.shots.is_empty(), "A glancing bullet hits once at %d FPS" % fps)
	fresh([9, 2, 6], [3, 1, 0], 11.0)
	var hook = g.leader(0)
	var foe = g.leader(1)
	hook.begin_power("arpeu")
	g.powers.fire(hook, "arpeu", 0)
	var rope = g.powers.shots[0].cord
	for i in 45:
		g.powers.tick(0.01)
		if not g.powers.fields.is_empty():
			break
	check(foe.trapped() and not g.powers.fields.is_empty() and not rope.is_queued_for_deletion(), "The harpoon holds on a hit")
	check(g.break_free(foe), "The victim can pay to break free")
	g.powers.tick(0.01)
	check(rope.is_queued_for_deletion() and g.powers.fields.is_empty(), "A broken grab also drops the harpoon and rope")

func _laser() -> void:
	for fps in [30, 60, 90, 120]:
		fresh([0, 2, 6], [1, 5, 8], 7.0)
		var bit = g.leader(0)
		bit.begin_power("laser")
		g.powers.fire(bit, "laser", 0)
		# Alvo fixo para isolar a cadência do laser.
		for frame in 2 * fps:
			g.powers.tick(Rules.FIGHT_SPEED / fps)
		var hits: int = g.sides[0].combo
		check(hits == 8 and g.powers.beams.is_empty(), "All laser pulses at %d FPS (%d)" % [fps, hits])

func _flash() -> void:
	fresh([0, 3, 6], [10, 5, 9], 3.0)
	var me = g.leader(0)
	var sun = g.leader(1)
	me.safe = 0.5
	me.guarding = true
	me.prepare_guard()
	g.powers.fire(sun, "clarao", 0)
	check(me.state == "guarda" and g.hud._dazzle == 0.0, "Spawn protection also prevents a flash from stripping guard or blinding")
	me.safe = 0.0
	g.powers.fire(sun, "clarao", 0)
	check(me.state == "atingido" and g.hud._dazzle > 0.0, "The same flash breaks an unprotected guard and blinds")

func _drill() -> void:
	for fps in [30, 60, 90, 120]:
		fresh([6, 2, 9], [1, 5, 8], 1.8)
		var rosca = g.leader(0)
		rosca.begin_power("broca")
		g.powers.fire(rosca, "broca", 0)
		for frame in fps:
			g.powers.tick(Rules.FIGHT_SPEED / fps)
		var hits: int = g.sides[0].combo
		check(hits == 9 and g.powers.fields.is_empty(), "Drill and finishing hit at %d FPS (%d)" % [fps, hits])

func _turret() -> void:
	for fps in [30, 60, 90, 120]:
		fresh([6, 2, 9], [1, 5, 8], 7.0)
		g.powers.fire(g.leader(0), "torre", 0)
		g.leader(1).position.y = 3.0
		for frame in 11 * fps:
			g.powers._tick_turrets(Rules.FIGHT_SPEED / fps)
		var count: int = g.powers.shots.size()
		check(count == 17 and g.powers.turrets.is_empty(), "Turret cadence at %d FPS (%d)" % [fps, count])

func _interrupt_fields() -> void:
	fresh([2, 0, 9], [3, 5, 8], 13.0)
	g.powers.fire(g.leader(0), "gravidade", 0)
	var rocks: Array = g.powers.fields[0].nodes.duplicate()
	g.sides[1].life = Rules.LIFE * 0.5
	g.awaken(1)
	await step()
	await process_frame
	g.powers.fire(g.leader(0), "morteiro", 0)
	check(g.powers._wait.is_empty(), "A queued attack cannot fire during the scene")
	check(g.powers.fields.is_empty() and rocks.all(func(n): return not is_instance_valid(n)),
		"The awakening clears the well and its suspended rocks")
	await until(func(): return g.phase == "luta", 6.0)
	await frames(120)
	check(g.sides[1].life == Rules.LIFE * 0.5, "No invisible gravity damage after the awakening")

func run() -> void:
	await process_frame
	g = load("res://scenes/fight.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.hud.set_process(false)
	await _interrupt_ult()
	_shots()
	_laser()
	_drill()
	_flash()
	_turret()
	await _interrupt_fields()
	g.open_menu()
	await frames(3)
	g.queue_free()
	await create_timer(1.0).timeout
	quit(1 if failures > 0 else 0)
