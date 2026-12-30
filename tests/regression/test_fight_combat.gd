extends "res://tests/regression/test_fight.gd"
## Contactos junto à barreira, defesas, investidas e a leitura da vida.

func _parry_support(team: int) -> void:
	fresh([0, 10, 4], [1, 8, 3], 5.0)
	var helper = g.pilots[g.sides[team].crew[1]]
	var target = g.leader(1 - team)
	check(g.call_support(team, 1), "Support joins on side %d" % team)
	var block_at := float(Rules.POWERS[helper.power].at[0]) - 0.06
	await until(func(): return helper.t >= block_at, 0.5)
	target.guarding = true
	check(await until(func(): return helper.state == "atingido", 0.5), "A perfect guard interrupts %s" % g.called(helper.base))
	await frames(105)
	check(helper.state == "fora" and not helper.visible and g.pilots.filter(func(f): return f.visible).size() == 2,
		"The parried support leaves the arena on side %d" % team)
	# Um efeito retardado ainda pode acertar depois da saída do assistente.
	target.loose()
	target.prepare_guard()
	target.face(helper.position)
	var got: String = g.strike(helper, target, {"dano": 10.0, "tipo": "medio", "de_longe": true})
	check(got == "perfeita" and helper.state == "fora", "A delayed hit can be parried without pulling the helper back into play")
	g.sides[team].wait[1] = 0.0
	check(g.call_support(team, 1), "The recovered support can be called again on side %d" % team)

func _wall() -> void:
	fresh([0, 1, 2], [4, 5, 6])
	var a = g.leader(0)
	var b = g.leader(1)
	var radius: float = g.map.radius
	var valid := true
	for axis in [Vector3.RIGHT, Vector3.FORWARD, Vector3(3, 0, 4).normalized()]:
		for offset in [Vector3.ZERO, -axis * 0.05, axis.cross(Vector3.UP) * 0.05]:
			a.position = axis * radius
			b.position = (a.position + offset).limit_length(radius) + Vector3.UP * 0.5
			g._part_them()
			valid = valid and a.far() >= 0.9499 and a.position.length() <= radius + 0.0001 \
				and Vector2(b.position.x, b.position.z).length() <= radius + 0.0001 and is_equal_approx(b.position.y, 0.5)
	check(valid, "A single contact separates both leaders fully even against the curved wall")

func _guard_turn() -> void:
	fresh([7, 0, 3], [1, 2, 4], 4.0)
	var a = g.leader(0)
	var b = g.leader(1)
	a.lean = Vector2.RIGHT
	a.press("investida")
	check(await until(func(): return b.blind > 0.0, 0.3), "Shadow step briefly conceals the attacker")
	await frames(40)
	check(is_zero_approx(b.blind), "Shadow step expires even when the opponent was not guarding")

func _health(team: int) -> void:
	fresh([0, 1, 2], [4, 5, 6])
	var target = g.sides[1 - team]
	g.strike(g.leader(team), g.leader(1 - team), Rules.HITS.jab)
	await frames(8)
	check(target.life < Rules.LIFE and target.shown == Rules.LIFE, "Damage remains visible during the opponent's combo on side %d" % team)
	await frames(110)
	check(is_equal_approx(target.shown, target.life), "Damage settles after the combo on side %d" % team)

func _spent_jump(skin: int) -> void:
	fresh([skin, 1, 2], [4, 5, 6], 1.6)
	var a = g.leader(0)
	a.jump()
	a.jump()
	a.dash()
	a.press("salto")
	await step()
	check(a.state == "ataque" and a.route == "choque", "An unavailable third jump cannot cancel a dash hit for %s" % g.called(skin))

func run() -> void:
	await process_frame
	g = load("res://scenes/fight.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.hud.set_process(false)
	g.change_place("estadio")
	for team in 2:
		await _parry_support(team)
		await _health(team)
	_wall()
	await _guard_turn()
	for skin in [0, 7]:
		await _spent_jump(skin)
	g.open_menu()
	await frames(3)
	g.queue_free()
	await create_timer(1.0).timeout
	quit(1 if failures > 0 else 0)
