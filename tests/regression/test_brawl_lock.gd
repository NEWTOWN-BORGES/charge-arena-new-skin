extends SceneTree
# A jogabilidade do MATA-MATA depois de jogar no telemóvel:
# - a mira semi-automática, com prioridade aos robôs: segurar o ataque prende o robô inimigo à vista
#   e dispara sem parar; não troca por outro mais perto; quando o alvo morre prende o seguinte; largar
#   para; sem robôs à vista prende um bicho, que dá lugar a um robô que apareça; o alvo que sai do
#   ecrã passa logo ao seguinte à vista; arrastar para o vazio não o solta; um toque rápido dá um
#   tiro; a abilidade vai para o alvo preso;
# - visão justa: um bot fora do teu ecrã não te vê, no ecrã vê; entre bots, a mais de 18 m não se veem;
# - os bichos atacam quem entra no covil;
# - a loja: com o MATA-MATA a correr, um toque numa carta escolhe-a, e a folha cresce num ecrã largo.
const Brawl = preload("res://scripts/brawl/brawl.gd")
const Monster = preload("res://scripts/brawl/brawl_monster.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
	else:
		print("PASS: ", message)

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func touch(at: Vector2, pressed: bool):
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.position = at
	e.pressed = pressed
	return e

func drag(at: Vector2):
	var e := InputEventScreenDrag.new()
	e.index = 0
	e.position = at
	return e

## Põe um robô num sítio (parado, longe dos arbustos que o escondam).
func put(r, at: Vector3) -> void:
	r.global_position = at + Vector3(0, 0.3, 0)
	r.velocity = Vector3.ZERO

func run() -> void:
	root.size = Vector2i(1600, 720)
	var game = Brawl.new()
	game.intro = false
	root.add_child(game)
	var t0 := Time.get_ticks_msec()
	while (game.pad == null or game.mobs == null) and Time.get_ticks_msec() - t0 < 120000:
		await process_frame
	for i in 240:
		if NavigationServer3D.map_get_iteration_id(game.nav.map) > 1:
			break
		await physics_frame
	for b in game.bots:
		b.active = false
	var pad = game.pad
	var me = game.player
	me.shield = 999.0
	var home: Vector3 = game.spawn_points[0]
	# Todos os outros robôs longe (no nascimento do lado oposto), menos os dois do teste.
	var far: Vector3 = -home
	for i in game.robots.size():
		var r = game.robots[i]
		if r != me:
			put(r, far + Vector3(i % 3, 0, i / 3))
	put(me, home)
	game.top_cam.snap()
	await frames(10)
	var a = game.robots[1]
	var b = game.robots[2]
	put(a, home + Vector3(3, 0, -5))
	put(b, home + Vector3(-7, 0, -6))
	game.top_cam.snap()
	await frames(4)
	var s: Vector2 = pad.panel.size
	var stick: Vector2 = pad._home_aim(s)

	# Segurar: prende o mais perto à vista e dispara sem parar.
	pad._input(touch(stick, true))
	await frames(18)
	check(pad.lock == a and pad.holding and bool(me.intent.fire_held), "segurar o ataque prende o robô à vista e dispara sem parar")
	put(b, me.global_position + Vector3(1.5, 0, -1.5))
	await frames(6)
	check(pad.lock == a, "outro mais perto não rouba o alvo preso")
	a.take_damage(99999.0, me.global_position, me)
	await frames(6)
	check(pad.lock == b, "o alvo morre: prende o seguinte enquanto seguras")
	pad._input(touch(stick, false))
	await frames(3)
	check(not pad.holding and not bool(me.intent.fire_held), "largar para de disparar")

	# Um toque rápido: um tiro ao alvo preso.
	var shots0: int = int(me.weapon.shots)
	pad._input(touch(stick, true))
	pad._input(touch(stick, false))
	var shot := false
	for i in 40:
		await physics_frame
		if int(me.weapon.shots) > shots0:
			shot = true
			break
	check(shot and pad.lock == b, "um toque rápido dá um tiro ao alvo preso")

	# A abilidade vai para o alvo preso.
	me.kit.cooldown[0] = 0.0
	me.yaw = 0.0
	pad._cast(0)
	var to: Vector3 = b.global_position - me.global_position
	var want: float = atan2(-to.x, -to.z)
	check(absf(wrapf(float(me.yaw) - want, -PI, PI)) < 0.15, "a abilidade vira-se para o alvo preso")

	# Visão justa: um bot fora do teu ecrã não te vê; no ecrã vê.
	b.take_damage(99999.0, me.global_position, me)
	await frames(3)
	var bot_robot = game.robots[3]
	var bot = game.bots.filter(func(x): return x.player == bot_robot)[0]
	put(bot_robot, me.global_position + Vector3(0, 0, 30))
	await frames(3)
	check(not game.on_screen(bot_robot.global_position + Vector3(0, 1, 0)) and bot._spot_enemy() != me, "um bot fora do teu ecrã não te vê")
	put(bot_robot, me.global_position + Vector3(4, 0, -3))
	await frames(3)
	check(game.on_screen(bot_robot.global_position + Vector3(0, 1, 0)) and bot._spot_enemy() == me, "no teu ecrã, o bot vê-te")
	var other = game.robots[4]
	put(other, bot_robot.global_position + Vector3(0, 0, -22))
	put(me, far + Vector3(0, 0, 6))
	await frames(3)
	check(bot._spot_enemy() != other, "entre bots, a mais de 18 m não se veem")
	put(other, far + Vector3(2, 0, 0))

	# Sem robôs à vista: prende um bicho.
	var mob = game.monsters.filter(func(m): return not m.boss and m.kind == "lata" and bool(m.alive))[0]
	for r in game.robots:
		if r != me:
			put(r, far + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)))
	pad.lock = null
	put(me, mob.home + Vector3(0, 0, 9))
	game.top_cam.snap()
	await frames(4)
	pad._input(touch(stick, true))
	await frames(18)
	check(pad.lock != null and pad.lock.get("kit") == null, "sem robôs à vista, a mira presa apanha um bicho")
	pad._input(touch(stick, false))
	await frames(2)

	# Prioridade aos robôs: o bicho preso sozinho dá lugar a um robô que apareça.
	var r1 = game.robots[5]
	var r2 = game.robots[6]
	put(r1, me.global_position + Vector3(4, 0, -2))
	await frames(6)
	check(pad.lock == r1, "um bicho preso sozinho dá lugar a um robô que aparece")
	# O alvo que sai do ecrã passa logo ao seguinte à vista (sem esperar).
	put(r2, me.global_position + Vector3(-4, 0, -3))
	put(r1, me.global_position + Vector3(0, 0, 45))
	await frames(4)
	check(pad.lock == r2, "o alvo que sai do ecrã passa logo ao seguinte à vista")
	# Arrastar para o vazio (para o lado contrário) não solta o alvo.
	var away := Vector2.ZERO
	for i in 16:
		var cand := Vector2.RIGHT.rotated(i * TAU / 16.0)
		if pad._target_along(Vector3(cand.x, 0, cand.y)) == null:
			away = cand
			break
	var empty: bool = away != Vector2.ZERO
	pad._input(touch(stick + away * 30.0, true))
	pad._input(drag(stick + away * 90.0))
	await frames(4)
	pad._input(touch(stick + away * 90.0, false))
	await frames(4)
	check(empty and pad.lock == r2, "arrastar para o vazio não solta o alvo")
	put(r1, far + Vector3(1, 0, 1))
	put(r2, far + Vector3(-1, 0, 1))

	# Os bichos atacam quem entra no covil.
	var camp_mob = game.monsters.filter(func(m): return not m.boss and m.kind == "mola" and bool(m.alive))[0]
	camp_mob.target = null
	camp_mob.state = Monster.IDLE
	put(me, camp_mob.home + Vector3(2.5, 0, 2.5))
	var chased := false
	for i in 60:
		await physics_frame
		if camp_mob.target == me:
			chased = true
			break
	check(chased, "quem entra no covil é atacado pelos bichos")

	# A loja: os toques chegam-lhe (com os controlos do MATA-MATA por cima) e a folha cresce.
	put(me, home)
	game.shop.open(false)
	await process_frame
	var ids: Array = game.shop._tab_ids()
	var card: Vector2 = game.shop.to_screen(game.shop._card_rect(Vector2.ZERO, 1).get_center())
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = card
	Input.parse_input_event(ev)
	await process_frame
	await process_frame
	check(game.shop.selected == String(ids[1]), "com o MATA-MATA a correr, tocar numa carta da loja escolhe-a")
	check(float(game.shop._u) >= 1.15, "a loja cresce num ecrã de 1600×720 (escala %.2f)" % float(game.shop._u))
	game.shop.close()

	print("BRAWL_LOCK_RESULT failures=%d" % failures)
	game.queue_free()
	for i in 3:
		await process_frame
	await create_timer(0.3).timeout
	quit(failures)
