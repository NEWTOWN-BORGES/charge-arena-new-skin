extends "res://tests/regression/test_fight.gd"
## Uma desforra no mesmo mapa reutiliza as malhas das formas. Nada da ronda anterior pode reaparecer.

func bare() -> bool:
	return not g.forms.seen() and not g.forms._motes.visible and (g.garden._place == null or not g.garden._place.visible) \
		and g.forms.world._made.values().all(func(w): return not w.node.visible and not w.open)

func only_world(base: int) -> bool:
	var forms = g.forms
	if forms._lays.size() != 1 or forms._lays[0].base != base or not forms.seen() or not forms._motes.visible:
		return false
	if forms._floors.filter(func(n): return n.visible).size() != 1:
		return false
	if (g.garden._place != null and g.garden._place.visible) != (base == 3):
		return false
	if base == 3 and not g.garden._giants.any(func(p): return p.k > 0.9):
		return false
	for other in forms.world.WORLDS:
		var w: Dictionary = forms.world._made.get(other, {})
		if forms.world.on(other) != (other == base) or (not w.is_empty() and w.node.visible) != (other == base):
			return false
		if other == base and not w.things.any(func(p): return p.k > 0.9):
			return false
	return true

## A 30 imagens por segundo, também se verifica a cena desde o toque no botão.
func roster() -> void:
	for arena in ["estadio", "navio", "treino"]:
		g.open_menu()
		g.change_place(arena)
		for base in Rules.KITS.size():
			var label := "%s, %s" % [arena, g.called(base)]
			fresh([base, (base + 1) % 12, (base + 2) % 12], [(base + 3) % 12, (base + 4) % 12, (base + 5) % 12], 8.0)
			for k in 24:
				g.step(1.0 / 30.0)
			check(g.place == arena and bare(), label + " starts clean")
			var f = g.leader(0)
			g.sides[0].life = Rules.LIFE * 0.30
			check(g.awaken(0), label + " starts the awakening")
			for k in 300:
				g.step(1.0 / 30.0)
				if k % 30 == 0:
					await process_frame
				if g.phase == "luta" and g.forms.reach > 40.0 and g.forms._mounts.is_empty():
					break
			check(g.phase == "luta" and f.awake and f.skin == Rules.KITS[base].desperta and g.forms.who == f
				and g.forms._mounts.is_empty() and only_world(base), label + " shows just its own form and scenery")
			match arena:
				"estadio":
					# O temporizador do combate chama _sleep, sem ter de esperar a duração inteira.
					g.sides[0].awake_t = 0.01
				"navio":
					check(g.change_leader(0, 1) and g.leader(0) != f, label + " switches leader while transformed")
				"treino":
					check(g.awaken(0), label + " uses the button to return to normal")
			for k in 90:
				g.step(1.0 / 30.0)
				if k % 30 == 0:
					await process_frame
			check(not f.awake and f.skin == base and not g.forms.on() and g.forms._lays.is_empty()
				and g.forms._now.clima.a < 0.02 and bare(), label + " leaves no world behind")

func run() -> void:
	await process_frame
	g = load("res://scenes/fight.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.hud.set_process(false)
	g.open_menu()
	g.change_place("estadio")
	fresh([7, 9, 0], [3, 1, 2], 3.0)
	await frames(60)
	check(bare(), "The warm-up hides every world without an awakening")
	g.awoken(g.leader(0))
	g.awoken(g.leader(1))
	await frames(200)
	var sky: Dictionary = g.forms.world._made[7]
	check(sky.things.any(func(p): return p.k > 0.9) and g.garden._giants.any(func(p): return p.k > 0.9),
		"Both forms still grow their scenery")
	g._winner = 0
	g.sides[0].wins = Rules.TO_WIN
	g._after_ko()
	check(bare(), "No clouds, petals or carpet behind the result")
	fresh([7, 9, 0], [3, 1, 2], 3.0)
	check(sky.things.all(func(p): return p.k == 0.0) and g.garden._giants.all(func(p): return p.k == 0.0)
		and g.garden._rain.get_shader_parameter("quanto") == 0.0, "A rematch warms only empty scenery")
	g.open_menu()
	check(bare(), "Quitting during warm-up leaves the menu clean")
	g.change_place("navio")
	fresh([9, 0, 1], [4, 2, 5])
	await frames(60)
	check(bare(), "Changing arenas leaves no prior world behind")
	await roster()
	g.queue_free()
	await process_frame
	quit(1 if failures else 0)
