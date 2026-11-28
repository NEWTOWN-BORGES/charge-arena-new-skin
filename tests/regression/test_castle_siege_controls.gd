extends SceneTree
## Castle Siege: os controlos de toque, na horizontal — o joystick move para a frente,
## empurrado para lá da borda corre, arrastar à direita roda a vista, e os botões SALTAR,
## AGACHAR, CÂMARA e SAIR fazem o que dizem.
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
	cs.free()
	quit(failures)
