extends "res://tests/regression/test_fight.gd"
## Segundos reais à velocidade habitual da luta. As medições isoladas avançam
## o piloto sem efeitos de câmara. O combo passa pelo relógio da partida.
const ORIGIN := Vector3(0, 0, 4)

func flight(f, mode: String, fps: int) -> float:
	f.place(ORIGIN, Vector3.FORWARD)
	match mode:
		"jump":
			f.press("salto")
		"air":
			f.position.y = 2.0
			f.take_hit("ar", Vector3.UP * 3.4, 0.44)
		"launch":
			f.take_hit("lanca", Vector3.UP * 12.2, 0.44)
	for i in 3 * fps:
		f.tick(Rules.FIGHT_SPEED / fps)
		if f.grounded():
			return float(i + 1) / fps
	return INF

func recovery(f, move: bool) -> float:
	f.place(ORIGIN, Vector3.FORWARD)
	f.take_hit("varre", Vector3.UP * 6.4, 0.44)
	for i in 120:
		f.tick(Rules.FIGHT_SPEED / 60.0)
		if f.state == "chao":
			break
	if f.state != "chao":
		return INF
	for i in 180:
		f.go = Vector3.RIGHT if move else Vector3.ZERO
		f.tick(Rules.FIGHT_SPEED / 60.0)
		if f.state == "livre":
			f.go = Vector3.ZERO
			return float(i + 1) / 60.0
	return INF

func slam(f, tag: String) -> void:
	f.place(ORIGIN + Vector3.UP * 3.0, Vector3.FORWARD)
	f.take_hit("cai", Vector3.DOWN * 24.0, 0.44)
	var bounced := false
	var peak := 0.0
	for i in 90:
		f.tick(Rules.FIGHT_SPEED / 60.0)
		bounced = bounced or f.vel.y > 0.0
		if bounced:
			peak = maxf(peak, f.position.y)
		if f.state == "chao":
			break
	check(f.state == "chao" and f.grounded() and peak <= 0.30, "%s settles after a slam (bounce %.2f m)" % [tag, peak])

func airborne_combo(f, other, tag: String) -> void:
	f.place(Vector3(0, 0, 0.85), Vector3.FORWARD)
	other.place(Vector3(0, 0, -0.85), Vector3.BACK)
	other.take_hit("lanca", Vector3.UP * 12.2, 0.44)
	f.press("salto")
	var index := -1
	var combo := 0
	var landed := INF
	for i in 240:
		if i >= 7 and i <= 85 and not f.grounded():
			f.press("ataque")
		g.step(1.0 / 60.0)
		if f.state == "ataque" and f.route == "ar" and not f.grounded():
			index = maxi(index, f.idx)
		combo = maxi(combo, g.sides[0].combo)
		if i > 7 and f.grounded() and other.grounded():
			landed = float(i + 1) / 60.0
			break
	check(index >= 1 and combo >= 2, "%s chains airborne attacks (%d moves, %d hits)" % [tag, index + 1, combo])
	check(landed <= 3.2, "%s and the opponent come down after the combo (%.2f s)" % [tag, landed])

## Cada golpe aéreo do Broto tem um efeito próprio, mesmo nos remates.
func garden_combo(wild: bool) -> void:
	fresh([3, 5, 6], [0, 1, 2], 4.0)
	var f = g.leader(0)
	if wild:
		g.awoken(f)
	var moves := ["corte_d", "corte_e", "remoinho", "sol_cai"] if wild else ["chicote_d", "chicote_e", "folhas", "vagem"]
	check(f.kit.ar.size() == moves.size(), "Broto has four aerial moves")
	for k in moves.size():
		again(4.0, 2.4)
		f.start_attack("ar", k)
		g.flora.cast(f, f.hit.planta, f.foe().position, f.ahead())
		var effect := false
		var whips: Array = g.flora._whips
		match moves[k]:
			"chicote_d", "chicote_e", "corte_d", "corte_e":
				effect = whips.size() == 1 and whips[0].rose == wild and whips[0].lean == (1.0 if k == 0 else -1.0)
			"folhas", "remoinho":
				effect = whips.size() == 2 and whips[0].lean == -whips[1].lean and whips[0].coil and whips[1].coil
			"vagem", "sol_cai":
				var plants: Array = g.flora._live
				var shape := "gigante1" if wild else "vagem0"
				if plants.size() == 1 and plants[0].node.get_child(0).mesh == g.flora.shape(shape):
					var start: float = plants[0].node.position.y
					g.flora.tick(0.18)
					effect = plants[0].node.position.y < start
		if k < 3:
			g.flora.tick(f.hit.cresce)
			for vine in whips:
				effect = effect and vine.node.mesh.get_surface_count() == 1 and vine.rose == wild
		check(f.hit.planta == moves[k] and effect and g.flora._swarms.is_empty() and g.garden._fliers.is_empty()
			and g.garden._rings.is_empty(), "Broto aerial effect without flying leaves: " + moves[k])
		g.flora.tick(1.0)
		g.garden.tick(1.0)
	g.flora.log_at(f)
	check(g.flora._live.is_empty() and g.flora._whips.is_empty() and g.flora._swarms.is_empty()
		and g.garden._storms.is_empty() and g.garden._rings.is_empty() and g.garden._fliers.is_empty(),
		"Broto clears aerial effects and leaves no suspended log on swap")
	again(4.0)
	f.foe().position.y = 2.4
	f.start_attack("base", 0)
	g.flora.cast(f, f.hit.planta, f.foe().position, f.ahead())
	check(g.flora._live.is_empty() and g.flora._swarms.is_empty() and not g.flora._whips.is_empty(),
		"Broto reaches a jumping rival with a vine")
	g.flora.tick(1.0)
	again(4.0, 2.4)
	f.route = "base"
	f.begin_link()
	for i in 90:
		f.tick(Rules.FIGHT_SPEED / 60.0)
		if f._sown:
			break
	check(g.flora._whips.size() == 2 and g.flora._swarms.is_empty() and g.garden._rings.is_empty(),
		"Broto's aerial assist uses both vines even with a ground route")
	g.flora.tick(1.0)
	for heights in [[2.4, 0.0], [0.0, 2.4], [0.0, 0.0]]:
		again(6.0)
		f.position.y = heights[0]
		f.foe().position.y = heights[1]
		g.shoot(f)
		g.powers.tick(0.025)
		var shot: Dictionary = g.powers.shots[0]
		var air: bool = heights[0] + heights[1] > 0.0
		check(shot.kind == ("vinha" if air else "folha") and (not air or shot.node.mesh.get_surface_count() == 1),
			"Broto projectile at heights %s (wild=%s)" % [heights, wild])
		g.powers.clear_shots()
		check(shot.node.is_queued_for_deletion(), "Broto releases the projectile with its vine")
	var bad: Array = await missed(f, "ar", 4.7)
	check(bad.is_empty(), "Broto connects the entire aerial combo (wild=%s, missed=%s)" % [wild, bad])

func powers_in_air() -> void:
	for move in ["raizes", "abalo", "broca", "solar", "relampago", "gravidade"]:
		var base: int = {"raizes": 3, "abalo": 4, "broca": 6, "solar": 10, "relampago": 7, "gravidade": 2}[move]
		fresh([base, 5, 8], [0, 1, 9], 7.0)
		var f = g.leader(0)
		f.position.y = 3.0
		f.vel.y = -4.0
		f.begin_power(move)
		g.powers.fire(f, move, 0)
		match move:
			"raizes", "abalo":
				check(is_zero_approx(g.powers.fields[0].at.y), move + " travels on the floor when cast in the air")
			"broca":
				g.powers.tick(0.02)
				check(f.vel.y < -3.9, "The drill preserves falling speed")
			"solar", "relampago":
				check(f.position.y >= 3.0, move + " never snaps the pilot to the floor")
			"gravidade":
				var other = f.foe()
				other.position.x += 5.0
				g.powers.tick(0.35)
				check(g.sides[1].life == Rules.LIFE and other.state == "livre", "The gravity well misses an escaped target")

func run() -> void:
	await process_frame
	g = load("res://scenes/fight.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.hud.set_process(false)
	var n: int = Rules.KITS.size()
	for base in n:
		fresh([base, (base + 1) % n, (base + 2) % n], [(base + 3) % n, (base + 4) % n, (base + 5) % n], 8.0)
		var f = g.leader(0)
		var tag: String = g.called(base)
		for fps in [30, 60, 120]:
			var jump := flight(f, "jump", fps)
			var launch := flight(f, "launch", fps)
			var air := flight(f, "air", fps)
			check(jump >= 0.60 and jump <= 1.01 and launch >= 0.70 and launch <= 1.22 and air >= 0.35 and air <= 1.05,
				"%s at %d FPS, jump %.2f s, launch %.2f s, air hit %.2f s" % [tag, fps, jump, launch, air])
		var stand := recovery(f, false)
		var quick := recovery(f, true)
		check(stand <= 1.05 and quick <= 0.85 and quick < stand, "%s gets up in %.2f s, %.2f s with input" % [tag, stand, quick])
		slam(f, tag)
		airborne_combo(f, g.leader(1), tag)
		await process_frame
	await garden_combo(false)
	await garden_combo(true)
	powers_in_air()
	g.open_menu()
	await frames(3)
	g.queue_free()
	await create_timer(1.0).timeout
	quit(1 if failures > 0 else 0)
