extends SceneTree
# A imersão do MATA-MATA:
# - o joystick da direita: arrastar roda e aponta sem disparar (e prende quem está na linha); tocar no
#   centro dá um tiro; segurar o centro prende o alvo e dispara sem parar;
# - os poderes: segurar e arrastar aponta (a mira no chão) e largar lança; voltar ao botão cancela;
# - as cartas de melhoria aparecem quando há oferta e tocar numa escolhe-a;
# - levar dano acende a beira vermelha; as sequências: PRIMEIRO SANGUE, DUPLO!, SEQUÊNCIA ×3 (+50);
#   o líder leva o prémio na cabeça e quem o destrói ganha +150 (e o prémio sai);
# - os passos: areia nas trilhas, metal nos hexágonos, a água no rio;
# - os bichos: começar a perseguir toca o bip;
# - a música toca e muda quando aparece um barão;
# - o dano feito conta; no fim, o resumo e os recordes gravados e lidos de novo.
const Brawl = preload("res://scripts/brawl/brawl.gd")
const Monster = preload("res://scripts/brawl/brawl_monster.gd")
const BrawlRecords = preload("res://scripts/brawl/brawl_records.gd")
const SiegeArsenal = preload("res://scripts/castle_siege/siege_arsenal.gd")
const RECORDS := "user://test_brawl_feel_records.cfg"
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

func touch(at: Vector2, pressed: bool, index: int = 0):
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = pressed
	return e

func drag(at: Vector2, index: int = 0):
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = at
	return e

func put(r, at: Vector3) -> void:
	r.global_position = at + Vector3(0, 0.3, 0)
	r.velocity = Vector3.ZERO

func kill(game, victim, killer) -> void:
	victim.shield = 0.0
	victim.take_damage(99999.0, killer.global_position, killer)

func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RECORDS))
	root.size = Vector2i(1600, 720)
	var game = Brawl.new()
	game.intro = false
	game.records_path = RECORDS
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
	var far: Vector3 = -home
	for i in game.robots.size():
		var r = game.robots[i]
		if r != me:
			put(r, far + Vector3(i % 3, 0, i / 3))
		game.kills[r] = 0
	game.first_blood = false
	put(me, home)
	game.top_cam.snap()
	await frames(10)
	var s: Vector2 = pad.panel.size
	var k: float = s.y / 720.0
	var stick: Vector2 = pad._home_aim(s)

	# A música da partida toca (a calma, sem barões).
	await frames(20)
	check(game.music != null and game.music_key == "calma", "a música da partida toca (a calma)")

	# Arrastar o joystick da direita roda e aponta, sem disparar; quem está na linha fica preso.
	var a = game.robots[1]
	put(a, me.global_position + Vector3(6, 0, 0))
	await frames(4)
	var shots0: int = int(me.weapon.shots)
	pad._input(touch(stick + Vector2(30, 0) * k, true))
	pad._input(drag(stick + Vector2(90, 0) * k))
	await frames(10)
	var facing_right: bool = absf(wrapf(float(me.yaw) - atan2(-1.0, 0.0), -PI, PI)) < 0.2
	check(facing_right and not bool(me.intent.fire_held), "arrastar o joystick da direita roda o robô sem disparar")
	pad._input(touch(stick + Vector2(90, 0) * k, false))
	await frames(25)
	check(int(me.weapon.shots) == shots0 and pad.lock == a, "largar a mira não dispara e prende quem está na linha")

	# Tocar no centro: um tiro (ao alvo preso).
	pad._input(touch(stick, true))
	pad._input(touch(stick, false))
	var shot := false
	for i in 40:
		await physics_frame
		if int(me.weapon.shots) > shots0:
			shot = true
			break
	check(shot, "tocar no centro do joystick dá um tiro")

	# Segurar o centro prende o alvo e dispara sem parar.
	pad._input(touch(stick, true))
	await frames(18)
	check(pad.holding and pad.lock == a and bool(me.intent.fire_held), "segurar o centro prende o alvo e dispara sem parar")
	pad._input(touch(stick, false))
	await frames(3)
	check(not bool(me.intent.fire_held), "largar o centro para de disparar")

	# Os poderes: segurar e arrastar aponta; largar lança.
	put(a, far + Vector3(4, 0, 4))
	pad.lock = null
	await frames(3)
	var buttons: Array = pad._buttons(s)
	me.kit.cooldown[0] = 0.0
	var b0: Vector2 = buttons[0][0]
	pad._input(touch(b0, true, 1))
	pad._input(drag(b0 + Vector2(0, -200) * k, 1))
	await frames(4)
	var aiming_up: bool = absf(wrapf(float(me.yaw), -PI, PI)) < 0.2
	check(String(game.aim.id) != "" and not bool(game.aim.cancelling) and aiming_up, "arrastar um poder mostra a mira no chão para onde se arrasta")
	pad._input(touch(b0 + Vector2(0, -200) * k, false, 1))
	var cast := false
	for i in 40:
		await physics_frame
		if float(me.kit.cooldown[0]) > 0.0:
			cast = true
			break
	check(cast and String(game.aim.id) == "", "largar o poder arrastado lança-o")
	# Voltar ao botão cancela.
	me.kit.cooldown[1] = 0.0
	var b1: Vector2 = buttons[1][0]
	pad._input(touch(b1, true, 1))
	pad._input(drag(b1 + Vector2(-160, 0) * k, 1))
	await frames(3)
	pad._input(drag(b1, 1))
	await frames(2)
	var red: bool = bool(game.aim.cancelling)
	pad._input(touch(b1, false, 1))
	await frames(20)
	check(red and float(me.kit.cooldown[1]) <= 0.0 and String(game.aim.id) == "", "voltar ao botão cancela o poder")

	# As cartas de melhoria: aparecem e tocar numa escolhe-a.
	var ids: Array = SiegeArsenal.CARDS.keys().slice(0, 3)
	me.kit.card_offer = ids.duplicate()
	await frames(2)
	pad.panel.queue_redraw()
	await process_frame
	await process_frame
	var card_hit = null
	for h in pad._hits:
		if String(h.id) == "card:1":
			card_hit = h
	var buzz0: int = int(pad.buzzes)
	if card_hit != null:
		pad._input(touch((card_hit.rect as Rect2).get_center(), true, 2))
		pad._input(touch((card_hit.rect as Rect2).get_center(), false, 2))
	check(card_hit != null and (me.kit.cards as Array).has(ids[1]) and (me.kit.card_offer as Array).is_empty() and int(pad.buzzes) > buzz0, "as cartas aparecem e tocar numa escolhe-a (com vibração)")

	# Levar dano acende a beira vermelha.
	me.shield = 0.0
	me.health = float(me.max_health())
	me.take_damage(5.0, me.global_position + Vector3(3, 0, 0), game.robots[2])
	check(float(pad._hurt) > 0.0, "levar dano acende a beira vermelha do ecrã")
	me.health = float(me.max_health())
	me.shield = 999.0

	# As sequências: PRIMEIRO SANGUE, DUPLO!, e a 3.ª seguida dá SEQUÊNCIA ×3 (+50, além dos 100).
	var v: Array = [game.robots[3], game.robots[4], game.robots[5]]
	kill(game, v[0], me)
	await frames(2)
	check(String(pad._banner) == "PRIMEIRO SANGUE", "o primeiro abate da partida: PRIMEIRO SANGUE")
	kill(game, v[1], me)
	await frames(2)
	check(String(pad._banner) == "DUPLO!", "dois abates seguidos: DUPLO!")
	var coins0: int = int(me.kit.coins)
	kill(game, v[2], me)
	await frames(2)
	check(int(game.streak.get(me, 0)) == 3 and int(me.kit.coins) - coins0 >= 150, "a sequência de 3 dá +50 moedas (além dos 100 do abate)")
	check(pad.bounty == me, "com 3 abates e à frente, o líder leva o prémio na cabeça")

	# O prémio: o líder (com mais abates) destruído dá +150 e o prémio sai.
	var lead = game.robots[6]
	game.kills[lead] = 6
	game._update_bounty()
	check(pad.bounty == lead, "o prémio passa para o novo líder")
	var coins1: int = int(me.kit.coins)
	kill(game, lead, me)
	await frames(2)
	check(String(pad._banner) == "PRÉMIO!" and int(me.kit.coins) - coins1 >= 250 and pad.bounty == null, "destruir o líder coroado dá +150 (PRÉMIO!) e o prémio sai")

	# O dano feito conta para o resumo.
	var target = game.robots[7]
	target.shield = 0.0
	game.combat.strike_robot(me, target, 12.0, me.global_position)
	check(float(game.damage_by.get(me, 0.0)) >= 12.0, "o dano feito conta para o resumo")

	# Os passos: areia nas trilhas, metal nos hexágonos, água no rio.
	var trail_sand := false
	for p in game.trail_points:
		var near_spawn := false
		for sp in game.spawn_points:
			if Vector2(p.x, p.z).distance_to(Vector2(sp.x, sp.z)) < 4.0:
				near_spawn = true
		if not near_spawn and game.step_surface(p) == "sand":
			trail_sand = true
			break
	check(trail_sand and game.step_surface(game.spawn_points[0]) == "metal" and game.step_surface(Vector3(10, -0.4, 10)) == "river", "os passos: areia nas trilhas, metal nos hexágonos, água no rio")

	# Os bichos: começar a perseguir toca o bip.
	var camp_mob = game.monsters.filter(func(m): return not m.boss and not m.roamer and bool(m.alive))[0]
	camp_mob.target = null
	camp_mob.state = Monster.IDLE
	game.audio.played.clear()
	me.shield = 0.0
	put(me, camp_mob.home + Vector3(2.5, 0, 2.5))
	var beeped := false
	for i in 60:
		await physics_frame
		if camp_mob.target == me:
			beeped = game.audio.played.has("k:select_001")
			break
	check(beeped, "um bicho que começa a perseguir toca o bip")
	me.shield = 999.0
	put(me, home)

	# Com um barão vivo, a música muda para a intensa.
	game.mobs.bosses["arauto"].appear()
	var hot := false
	for i in 150:
		await physics_frame
		if game.music_key == "barao":
			hot = true
			break
	check(hot, "aparece um barão: a música muda para a intensa")

	# Os recordes: gravam-se e leem-se de novo; o fim mostra o resumo e guarda a partida.
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RECORDS))
	var first: Dictionary = BrawlRecords.submit({"kills": 5, "streak": 3, "place": 2}, RECORDS)
	var second: Dictionary = BrawlRecords.submit({"kills": 3, "streak": 4, "place": 1}, RECORDS)
	var back: Dictionary = BrawlRecords.read(RECORDS)
	check((first.beaten as Array).has("best_kills") and not (second.beaten as Array).has("best_kills") and (second.beaten as Array).has("best_streak"), "os recordes caem só quando se faz melhor")
	check(int(back.best_kills) == 5 and int(back.best_streak) == 4 and int(back.best_place) == 1 and int(back.matches) == 2 and int(back.wins) == 1, "os recordes ficam gravados e leem-se de novo")
	game.time_left = 0.01
	for i in 30:
		await process_frame
	var summary: Dictionary = game.summary
	check(game.board.visible and not summary.is_empty() and int(summary.stats.kills) == int(game.kills.get(me, 0)) and int(BrawlRecords.read(RECORDS).matches) == 3, "no fim: o resumo da partida e os recordes guardados")
	await create_timer(2.5).timeout
	check(game.music == null or game.music_key == "", "no fim, a música cala-se")

	print("BRAWL_FEEL_RESULT failures=%d" % failures)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(RECORDS))
	Engine.time_scale = 1.0
	game.queue_free()
	for i in 3:
		await process_frame
	await create_timer(0.3).timeout
	quit(failures)
