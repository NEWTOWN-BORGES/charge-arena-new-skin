extends "res://tests/regression/test_fight.gd"
## O relógio de cada forma pertence à partida. Só avança na fase de luta.
## A entrada, os festejos e a câmara lenta do K.O. não gastam esse tempo.

func _transform(team: int, left: float) -> void:
	# Sair da cena pelo mesmo ponto em que ela veste o lutador.
	g.sides[team].awoke = true
	g.awoken(g.leader(team))
	check(is_equal_approx(g.sides[team].awake_t, 35.0), "%s starts with 35 seconds" % g.called(g.leader(team).base))
	g.sides[team].awake_t = left

func _active(team: int, base: int, left: float) -> bool:
	var f = g.leader(team)
	return f.alive and not f.broken and f.awake and f.skin == Rules.KITS[base].desperta \
		and is_equal_approx(g.sides[team].awake_t, left) and f in [g.forms.who, g.forms.other] \
		and g.forms._lays.any(func(layer): return layer.base == base and layer.floor.visible) \
		and (base != 3 or g.garden._open) and (not g.forms.world.WORLDS.has(base) or g.forms.world.on(base))

func _plain(team: int, base: int) -> bool:
	var f = g.leader(team)
	return not f.awake and f.skin == base and is_zero_approx(g.sides[team].awake_t)

func _knockout() -> void:
	fresh([3, 0, 7], [9, 1, 2], 3.0)
	_transform(0, 0.6)
	_transform(1, 2.4)
	g.sides[1].life = 1.0
	var result: String = g.strike(g.leader(0), g.leader(1), {"dano": 40.0, "tipo": "medio"})
	check(result == "acerta" and g.phase == "ko" and not g.leader(1).alive, "K.O. with two transformations running")
	if g.phase != "ko":
		return
	# Não saltar nenhuma das fases nesta transição.
	check(await until(func(): return g.phase == "ronda", 6.0), "Round one ends")
	check(await until(func(): return g.phase == "entra", 4.0), "Round two introduction starts")
	check(await until(func(): return g.phase == "luta", 4.0), "Round two is playable")
	check(g.round_no == 2 and g.sides[0].wins == 1 and g.sides[1].life == Rules.LIFE, "Round score and new health survive the transition")
	check(_active(0, 3, 0.6) and _active(1, 9, 2.4) and g.forms.halved(),
		"Winner and rebuilt opponent retain separate clocks and scenery throughout the break")
	for side in g.sides:
		side.life = Rules.LIFE * 0.30
	check(not g.can_awake(0) and not g.can_awake(1), "Low health cannot refresh an inherited form")
	await frames(60)
	check(_plain(0, 3) and g.leader(1).awake and g.forms.who == g.leader(1) and g.forms.other == null \
		and g.sides[1].awake_t > 0.0 and g.sides[1].awake_t < 2.4, "Only the shorter transformation expires")
	check(g.can_awake(0) and not g.can_awake(1), "Only the player back to normal can awaken again this round")
	check(await until(func(): return _plain(1, 9), 4.0) and not g.forms.on(), "The other transformation expires on its own")
	check(g.can_awake(1), "Going back to normal frees the second player's awakening too")

func _roster() -> void:
	var n: int = Rules.KITS.size()
	for base in n:
		var rival := (base + 3) % n
		fresh([base, (base + 1) % n, (base + 2) % n], [rival, (base + 4) % n, (base + 5) % n], 5.0)
		_transform(0, 12.75)
		g.next_round()
		g._phase_t = g.entry()
		await step()
		check(g.phase == "luta" and _active(0, base, 12.75) and _plain(1, rival) and g.forms.other == null,
			"%s alone resumes with the unspent time" % g.called(base))
		await process_frame
	# Começar do zero ainda com uma forma ativa na partida anterior.
	fresh([n - 1, 0, 1], [3, 4, 5], 5.0)
	# warm() mostra uma malha transparente por 0,6 s para compilar o shader.
	check(g.forms._lays.is_empty() and not g.forms.on(), "No active layers during shader warm-up")
	await frames(42)
	check(g.round_no == 1 and _plain(0, n - 1) and _plain(1, 3) and not g.forms.on() and not g.forms.seen() \
		and not g.sides[0].awoke and not g.sides[1].awoke, "A new match inherits no transformation, scenery or spent awakening")

func run() -> void:
	await process_frame
	g = load("res://scenes/fight.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.hud.set_process(false)
	g.change_place("estadio")
	await _knockout()
	await _roster()
	g.open_menu()
	await frames(3)
	g.queue_free()
	await create_timer(1.0).timeout
	quit(1 if failures > 0 else 0)
