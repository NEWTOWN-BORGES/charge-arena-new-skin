extends "res://tests/regression/test_fight.gd"
## As armas que seguem o corpo e as que um assistente traz para o combo.

func run() -> void:
	await process_frame
	g = load("res://scenes/fight.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.hud.set_process(false)
	fresh([0, 6, 9], [1, 3, 5], 2.0)
	g.leader(1).take_hit("leve", Vector3.ZERO, 1.5)
	g.sides[0].combo_t = 1.5
	check(g.call_support(0, 1), "ROSCA joins the combo")
	var drill := await until(func(): return not g.arts._worn.is_empty(), 1.5)
	check(drill and g.arts._worn[0].nodes[0].visible, "A support keeps its drill through the swing")
	g.support_done(g.pilots[1])
	await step()
	check(g.arts._worn.is_empty() and g.arts._own.values().all(func(n): return not n.visible), "The drill leaves with ROSCA")

	fresh([4, 9, 11], [1, 3, 5], 8.0)
	g.powers.fire(g.leader(0), "couraca", 0)
	var aura = g.look._auras.get("0/couraca")
	check(is_instance_valid(aura) and g.change_leader(0, 1), "BIGORNA leaves with armour active")
	await step()
	await process_frame
	check(g.props._plates.is_empty() and not is_instance_valid(aura), "No armour or aura at the former leader’s position")
	g.powers.fire(g.leader(0), "arpeu", 0)
	var cord = g.powers.shots[0].cord
	g.leader(0).take_hit("leve", Vector3.ZERO, 0.5)
	await step()
	await process_frame
	check(g.powers.shots.is_empty() and not is_instance_valid(cord), "An interruption removes GANCHO’s tether")

	fresh([11, 0, 8], [1, 3, 5], 8.0)
	g.powers.fire(g.leader(0), "sucata", 0)
	var scrap: Array = g.powers.fields[0].nodes.duplicate()
	check(g.change_leader(0, 1), "MAGNUS leaves before firing")
	await step()
	await process_frame
	check(g.powers.fields.is_empty() and scrap.all(func(n): return not is_instance_valid(n)), "Unlaunched scrap leaves with MAGNUS")
	g.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)
