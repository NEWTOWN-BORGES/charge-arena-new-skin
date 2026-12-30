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

## Com e sem transformação, as folhas saem das mãos. Nem o remate nem
## uma troca de lugar podem deixar madeira no ar.
func garden_combo(wild: bool) -> void:
	fresh([3, 5, 6], [0, 1, 2], 4.0)
	var f = g.leader(0)
	if wild:
		g.awoken(f)
	var shape: String = "petala" if wild else "folha"
	var clean := true
	for k in f.kit.ar.size():
		again(4.0, 2.4)
		f.start_attack("ar", k)
		g.flora.cast(f, f.hit.planta, f.foe().position, f.ahead())
		clean = clean and g.flora._live.is_empty() and g.flora._swarms.size() == 1
		if not g.flora._swarms.is_empty():
			var fans: Dictionary = g.flora._swarms[0]
			clean = clean and fans.mm.mesh == g.flora.shape(shape) and fans.from.all(func(point):
				return point.is_equal_approx(g.flora.hand(f, "l")) or point.is_equal_approx(g.flora.hand(f, "r")))
		g.flora.tick(0.65)
		clean = clean and g.flora._swarms.is_empty()
	g.flora.log_at(f)
	check(clean and g.flora._live.is_empty(), "%s volleys leave the hands without airborne trunks" % shape)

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
	garden_combo(false)
	garden_combo(true)
	powers_in_air()
	g.open_menu()
	await frames(3)
	g.queue_free()
	await create_timer(1.0).timeout
	quit(1 if failures > 0 else 0)
