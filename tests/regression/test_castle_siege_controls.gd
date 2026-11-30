extends SceneTree
## Castle Siege: os controlos de toque, na horizontal — o joystick move para a frente,
## empurrado para lá da borda corre, arrastar à direita roda a vista, e os botões SALTAR,
## AGACHAR, CÂMARA, SAIR, DISPARAR, as abilidades, a ULTIMATE e a LOJA fazem o que dizem.
const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")

var failures := 0
var cs
var controls
var player

func _initialize() -> void: call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: ", description)

func touch(index: int, at: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = pressed
	controls._input(e)

func drag(index: int, at: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = at
	controls._input(e)

func frames(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame

func button(id: String) -> Vector2:
	for b in controls._buttons:
		if b.id == id:
			return b.c
	return Vector2(-1000, -1000)

func run() -> void:
	cs = CastleSiege.new()
	cs.open_shop_at_start = false
	root.add_child(cs)
	controls = cs.controls
	player = cs.player
	var left := [0]
	controls.exit_requested.disconnect(cs.leave)
	controls.exit_requested.connect(func() -> void: left[0] += 1)
	await frames(20)
	var size: Vector2 = controls.panel.size

	# Joystick: aparece onde se pousa o dedo; para cima = para a frente.
	var base := Vector2(220, size.y - 200)
	touch(0, base, true)
	check(controls.touch_mode, "um toque liga os controlos de toque")
	drag(0, base + Vector2(0, -70))
	await frames(2)
	check(player.intent.move.y > 0.8 and not player.intent.sprint, "joystick para cima: anda para a frente")
	drag(0, base + Vector2(0, -120))
	await frames(30)
	check(player.intent.sprint and player.sprinting, "joystick para lá da borda: corre")
	touch(0, base + Vector2(0, -120), false)
	await frames(2)
	check(player.intent.move == Vector2.ZERO and not player.intent.sprint, "largar o joystick para")

	# Olhar: arrastar no lado direito roda a vista.
	var yaw0: float = player.yaw
	touch(1, Vector2(size.x * 0.6, size.y * 0.4), true)
	drag(1, Vector2(size.x * 0.6 + 120, size.y * 0.4))
	await frames(2)
	touch(1, Vector2(size.x * 0.6 + 120, size.y * 0.4), false)
	check(player.yaw < yaw0 - 0.2, "arrastar para a direita vira à direita")

	# SALTAR: salta (e segura enquanto o dedo está no botão).
	await frames(20)
	touch(2, button("jump"), true)
	check(player.intent.jump_held, "segurar SALTAR = salto alto")
	await frames(10)
	check(player.velocity.y > 0.5 or not player.is_on_floor(), "SALTAR salta")
	touch(2, button("jump"), false)
	await frames(60)

	# AGACHAR: liga e desliga.
	touch(3, button("crouch"), true)
	touch(3, button("crouch"), false)
	await frames(10)
	check(player.crouching, "AGACHAR agacha")
	touch(3, button("crouch"), true)
	touch(3, button("crouch"), false)
	await frames(10)
	check(not player.crouching, "outro toque em AGACHAR levanta")

	# CORRER fica ligado enquanto se anda para a frente.
	touch(4, button("sprint"), true)
	touch(4, button("sprint"), false)
	touch(0, base, true)
	drag(0, base + Vector2(0, -70))
	await frames(30)
	check(player.sprinting, "CORRER ligado: corre com o joystick normal")
	touch(0, base + Vector2(0, -70), false)
	await frames(2)

	# CÂMARA e SAIR.
	touch(5, button("camera"), true)
	touch(5, button("camera"), false)
	await frames(2)
	check(player.third_person, "CÂMARA passa à 3ª pessoa")
	touch(6, button("exit"), true)
	touch(6, button("exit"), false)
	check(left[0] == 1, "SAIR pede para sair")
	touch(5, button("camera"), true)
	touch(5, button("camera"), false)
	await frames(30)

	# DISPARAR: manter dispara a eito; arrastar o mesmo dedo mexe a mira.
	var shots: int = player.weapon.shots
	touch(7, button("fire"), true)
	check(player.intent.fire_held, "segurar DISPARAR = gatilho carregado")
	var yaw1: float = player.yaw
	drag(7, button("fire") + Vector2(-90, 0))
	await frames(40)
	check(player.weapon.shots > shots, "DISPARAR dispara")
	check(player.yaw > yaw1 + 0.1, "arrastar o dedo do DISPARAR mexe a mira")
	touch(7, button("fire") + Vector2(-90, 0), false)
	check(not player.intent.fire_held, "largar DISPARAR para de disparar")

	# As abilidades e a ultimate, como no Wild Rift: manter mostra a mira no chão, largar lança,
	# arrastar até CANCELAR desiste. (O LEQUE no 2.º lugar: a mira em leque; as do jogo estão
	# guardadas fora da loja, mas a mira é a mesma para todas.)
	if not player.kit.owned.has("air"):
		player.kit.owned.append("air")
	player.kit.slots[1] = "air"
	await frames(4)
	touch(8, button("ability1"), true)
	await frames(2)
	check(cs.aim.id == player.kit.slots[1] and cs.aim._cone.visible, "manter a 2.ª abilidade mostra a mira no chão (o leque)")
	drag(8, controls._cancel_center())
	await frames(2)
	check(cs.aim.cancelling, "levar o dedo a CANCELAR põe a mira a vermelho")
	touch(8, controls._cancel_center(), false)
	await frames(3)
	check(player.kit.cooldown[1] <= 0.0 and cs.aim.id == "", "largar em CANCELAR não lança")
	touch(8, button("ability1"), true)
	await frames(2)
	touch(8, button("ability1"), false)
	await frames(3)
	check(player.kit.cooldown[1] > 0.0 and cs.aim.id == "", "largar o botão lança (fica à espera)")
	player.kit.ult_charge = 0.0
	touch(8, button("ultimate"), true)
	touch(8, button("ultimate"), false)
	await frames(3)
	check(player.kit.ult_wait <= 0.0 and controls._denied.has("ultimate"), "sem carga, a ULTIMATE abana e não sai")
	player.kit.ult_charge = 1000.0
	touch(8, button("ultimate"), true)
	touch(8, button("ultimate"), false)
	await frames(3)
	check(player.kit.ult_wait > 0.0, "carregada, a ULTIMATE sai")

	# LOJA: abre a loja; enquanto aberta, os toques não mexem no robô.
	touch(9, button("shop"), true)
	touch(9, button("shop"), false)
	check(cs.shop.is_open, "LOJA abre a loja")
	touch(0, base, true)
	drag(0, base + Vector2(0, -70))
	await frames(4)
	check(player.intent.move == Vector2.ZERO, "com a loja aberta, o joystick não mexe")
	touch(0, base + Vector2(0, -70), false)
	cs.shop.close()
	await frames(2)

	# As cartas de melhoria: grandes (letra legível), sem tapar nenhum botão nem a mira do meio;
	# tocar numa escolhe-a.
	player.kit.card_offer = ["vampiro", "explosivas", "renascer"]
	await frames(3)
	var h: float = controls.unit(size)
	var cards: Array = controls._buttons.filter(func(b): return String(b.id).begins_with("card"))
	check(cards.size() == 3, "aparecem três cartas à escolha")
	var clear := true
	var big := true
	for c in cards:
		var rc: Rect2 = c.rect
		big = big and rc.size.x >= 0.27 * h - 0.5 and int(c.fs) >= 16 and rc.size.y >= 0.17 * h
		clear = clear and not rc.has_point(size * 0.5)
		for b in controls._buttons:
			if String(b.id).begins_with("card"):
				continue
			var near := Vector2(clampf(b.c.x, rc.position.x, rc.end.x), clampf(b.c.y, rc.position.y, rc.end.y))
			if near.distance_to(b.c) < float(b.r):
				clear = false
				print("a carta %s tapa o botão %s" % [c.id, b.id])
	check(big, "as cartas são grandes e com letra legível (%.0f×%.0f, letra %d)" % [(cards[0].rect as Rect2).size.x, (cards[0].rect as Rect2).size.y, int(cards[0].fs)])
	check(clear, "as cartas não tapam nenhum botão nem a mira do meio")
	touch(9, (cards[1].rect as Rect2).get_center() + Vector2(40, 30), true)
	touch(9, (cards[1].rect as Rect2).get_center() + Vector2(40, 30), false)
	await frames(2)
	check((player.kit.cards as Array).has("explosivas") and (player.kit.card_offer as Array).is_empty(), "tocar numa carta (em qualquer sítio dela) escolhe-a")
	cs.free()
	for k in 3:
		await process_frame
	quit(failures)
