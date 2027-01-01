extends "res://tests/regression/test_fight.gd"
## Mede contactos no relógio real, incluindo a pausa do impacto. Uma rajada
## da Órbita ou do Salvo conta como um só ataque, mesmo acertando várias vezes.

func three_attacks(skin: int, fps: int) -> void:
	fresh([skin, (skin + 1) % 12, (skin + 2) % 12], [(skin + 3) % 12, (skin + 4) % 12, (skin + 5) % 12], 1.65)
	var f = g.leader(0)
	var life: float = g.sides[1].life
	var times: Array[float] = []
	for i in 2 * fps:
		f.press("ataque")
		g.step(1.0 / fps)
		if g.sides[1].life < life:
			life = g.sides[1].life
			if f.route == "base" and f.idx == times.size():
				times.append(float(i + 1) / fps)
				if times.size() == 3:
					break
	var tag := "%s %d FPS" % [g.called(skin), fps]
	check(times.size() == 3 and times[0] >= Rules.OPENING / Rules.FIGHT_SPEED,
		"%s gives time to react to the opener and connects all three moves" % tag)
	var limit := 1.08 if skin == 4 else 1.0
	check(times.size() == 3 and times[2] <= limit + 2.0 / fps,
		"%s lands the third attack on time %s" % [tag, times])

func run() -> void:
	await process_frame
	g = load("res://scenes/fight.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.hud.set_process(false)
	for skin in [1, 2, 4, 6, 9, 11]:
		for fps in [30, 60, 120]:
			three_attacks(skin, fps)
			await process_frame
		var f = g.leader(0)
		f.loose()
		check(is_equal_approx(f.pace(), f.kit.ritmo), "%s keeps its non-combo pace" % g.called(skin))
	var sea := Rules.kit_of(89)
	check(sea.ritmo_ataque == sea.ritmo, "The trident keeps its own timing")
	g.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)
