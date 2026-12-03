extends "res://tests/regression/test_castle_siege_overload.gd"

func run() -> void:
	var cs = build(true)
	for b in cs.bots:
		b.active = false
	await seconds(1.0)
	var blue = cs.robots.filter(func(r): return r.team == Config.TEAM_BLUE)[0]
	var red = cs.robots.filter(func(r): return r.team == Config.TEAM_RED)[0]
	var pos: Vector3 = cs.nav.closest(Vector3(-20, 0, 0)) + Vector3.UP * 0.1
	place(red, pos - Vector3(6, 0, 0), pos + Vector3.UP)
	cs.abilities._place_sentry(blue, pos, 21)
	cs.abilities._place_sentry(blue, pos + Vector3(0, 0, 4), 22)
	await frames(3)
	var s = cs.abilities.sentries[0]
	var dir: Vector3 = (pos + Vector3(0, 0.8, 0) - red.eye()).normalized()
	var hit: Dictionary = cs.combat.trace(red, red.eye(), dir, 10.0)
	check(hit.sentry == s.body, "os tiros encontram a sentinela")
	cs.combat.shoot(red, dir, 1, "shot", 100.0)
	await frames(3)
	check(cs.abilities.sentries.size() == 1 and cs.abilities.sentries[0].id == 22, "um tiro destrói apenas a sentinela atingida")
	cs.abilities.set_sentry_health(30, 0.0)
	cs.abilities._place_sentry(blue, pos + Vector3(0, 0, 8), 30)
	await frames(3)
	check(cs.abilities.sentries.size() == 1, "a destruição recebida antes da criação também é aplicada")
	var blast: Vector3 = cs.abilities.sentries[0].body.global_position + Vector3.UP * 0.8
	cs.combat.explode(red, blast, 2.0, 1, "ultimate", 100.0, Color.WHITE, "", false)
	await frames(3)
	check(cs.abilities.sentries.is_empty(), "explosões também destroem sentinelas próximas")
	cs.queue_free()
	await frames(3)
	print("FAILURES: %d" % failures)
	quit(1 if failures else 0)
