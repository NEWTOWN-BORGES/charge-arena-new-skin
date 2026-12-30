extends "res://tests/regression/test_fight.gd"
## Os disparos do SALVO, o arpéu e as interrupções da cena.

func run() -> void:
	await process_frame
	g = load("res://scenes/fight.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.hud.set_process(false)
	fresh([1, 0, 3], [9, 7, 5], 8.0)
	var salvo = g.leader(0)
	var rival = g.leader(1)
	g.powers.fire(salvo, "morteiro", 0)
	g.powers.fire(salvo, "metralhadora", 0)
	g.powers.fire(rival, "arpeu", 0)
	var nodes: Array = g.powers._wait[0][2].duplicate()
	for s in g.powers.shots:
		nodes.append(s.node)
		if s.has("cord"):
			nodes.append(s.cord)
	check(nodes.size() == 5, "A mortar, a target, a bullet and a harpoon with its rope")
	g.cinema.begin(salvo, rival, "salva")
	await step()
	await process_frame
	check(g.powers.shots.is_empty() and g.powers._wait.is_empty() and nodes.all(func(n): return not is_instance_valid(n)), "The cut clears airborne weapons and their pending impacts")
	await until(func(): return not g.cinema._loose.is_empty(), 2.0)
	var missiles: Array = g.cinema._loose.duplicate()
	check(not missiles.is_empty(), "SALVO launches the first missile")
	g.cinema.stop()
	await process_frame
	check(missiles.all(func(n): return not is_instance_valid(n)), "Interrupting SALVO removes its missiles")
	fresh([1, 0, 3], [9, 7, 5], 8.0)
	g.powers.bolt(g.leader(0))
	g._time_over()
	await step()
	check(g.powers.shots.is_empty(), "No frozen rounds after the bell")
	g.open_menu()
	await frames(3)
	g.queue_free()
	await create_timer(1.0).timeout
	quit(1 if failures > 0 else 0)
