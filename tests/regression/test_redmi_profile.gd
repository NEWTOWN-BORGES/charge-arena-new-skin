extends SceneTree
# O jogo num telemóvel como o Redmi 15C (Mali-G52/G57, ecrã 1600×720 de 60/120 Hz, entalhe em gota):
# - a meta de FPS segue o ecrã: 45 só a 90 Hz (o A15); 60 a 60/120 Hz; a migração budget_v2 tira o
#   45 a quem dava solavancos, sem mexer noutras escolhas;
# - a adaptação da partida: desce a resolução até ~480 linhas e só depois um degrau de FPS (com a
#   imagem nítida de volta); a 30 FPS cumpridos não mexe; com o tempo volta a subir, e uma subida
#   que não aguentou faz esperar o dobro;
# - quando o carregamento começa, a partida passa ao ritmo das Opções (o menu deixava 30);
# - com um entalhe simulado, os joysticks e os botões do MATA-MATA e do Castle Siege ficam fora dele;
# - os monstros longe de todos os robôs descansam e acordam quando alguém chega;
# - a versão feita para o Redmi 15C (marca "redmi15c") usa a física do Jolt (o movimento dos robôs
#   e dos monstros custava 8 vezes mais); o jogo normal fica com a de sempre.
const Settings = preload("res://scripts/settings/video_settings.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Brawl = preload("res://scripts/brawl/brawl.gd")
const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")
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

func touch(index: int, at: Vector2, pressed: bool):
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = at
	e.pressed = pressed
	return e

func run() -> void:
	# A meta de FPS pelo ecrã e a migração.
	check(Settings.budget_fps(120.0) == 60 and Settings.budget_fps(60.0) == 60 and Settings.budget_fps(-1.0) == 60 and Settings.budget_fps(90.0) == 45, "telemóvel barato: 60 FPS num ecrã de 60/120 Hz, 45 só num de 90 Hz")
	check(Settings.budget_migration(45, 1, 0, 120.0) == 60 and Settings.budget_migration(45, 1, 0, 90.0) == 45, "budget_v2: o 45 de um ecrã de 120 Hz passa a 60; o de 90 Hz fica")
	check(Settings.budget_migration(30, 1, 0, 120.0) == 30 and Settings.budget_migration(45, 1, 1, 120.0) == 45 and Settings.budget_migration(60, 0, 0, 90.0) == 45, "as outras escolhas ficam; a primeira vez segue o ecrã")
	check(absf(Settings.scale_floor(720) - 0.6667) < 0.001 and is_equal_approx(Settings.scale_floor(1080), 0.55), "o piso da resolução 3D: ~480 linhas (0,67 num ecrã de 720), nunca abaixo de 0,55")

	# A adaptação da partida (ecrã de 720 a 120 Hz, perfil fraco: 0,75 no máximo).
	var fl: float = Settings.scale_floor(720)
	var st := {"scale": 0.75, "fps": 60}
	st = Settings.adapt_match(st, 31.0, 60, 0.75, fl, 120.0)
	check(is_equal_approx(float(st.scale), fl) and int(st.fps) == 60, "não aguenta 60: primeiro desce a resolução, até ao piso")
	st = Settings.adapt_match(st, 31.0, 60, 0.75, fl, 120.0)
	check(int(st.fps) == 30 and is_equal_approx(float(st.scale), 0.75), "mesmo assim não chega: 30 FPS e a imagem nítida de volta")
	var held := st.duplicate()
	held = Settings.adapt_match(held, 29.0, 60, 0.75, fl, 120.0)
	check(int(held.fps) == 30 and is_equal_approx(float(held.scale), 0.75), "a 30 FPS, 29 medidos é cumprir: não mexe")
	var steps := 0
	while int(st.fps) == 30 and steps < 40:
		st = Settings.adapt_match(st, 30.0, 60, 0.75, fl, 120.0)
		steps += 1
	check(int(st.fps) == 60 and steps * 1.5 >= 18.0 and bool(st.recovered), "estável muito tempo: volta a tentar 60 (ao fim de %.0f s)" % (steps * 1.5))
	st = Settings.adapt_match(st, 40.0, 60, 0.75, fl, 120.0)
	st = Settings.adapt_match(st, 40.0, 60, 0.75, fl, 120.0)
	check(int(st.fps) == 30 and float(st.recover) >= 36.0, "a subida não aguentou: volta a 30 e a próxima espera é o dobro")
	var strong := Settings.adapt_match({"scale": 0.9, "fps": 60}, 58.0, 60, 0.9, Settings.scale_floor(1080), 60.0)
	check(int(strong.fps) == 60 and is_equal_approx(float(strong.scale), 0.9), "um telemóvel que aguenta 60 fica como está")

	# O ritmo da partida: o menu deixa 30; ao começar o carregamento passa à meta das Opções.
	var keep_fps: int = Engine.max_fps
	Engine.max_fps = 30
	var probe = Brawl.new()
	probe._match_rate(true)
	check(Engine.max_fps == int(probe.video_fps) and int(probe.video_fps) == int(Settings.new().target_fps()) and int(probe.video_fps) > 30 and bool(probe._rated), "a partida passa ao limite das Opções (%d), não aos 30 do menu" % Engine.max_fps)
	probe.free()
	Engine.max_fps = keep_fps
	var probe2 = CastleSiege.new()
	probe2._rotate_landscape()
	check(bool(probe2._rated) and int(probe2.video_fps) == int(Settings.new().target_fps()), "o carregamento do Castle Siege arma o ritmo da partida")
	probe2.free()

	# O MATA-MATA com o entalhe.
	root.size = Vector2i(1600, 720)
	root.content_scale_size = Vector2i(1600, 720)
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
	UiKit.safe_test = Vector4(0, 0, 90, 0)
	await process_frame
	await process_frame
	var s: Vector2 = pad.panel.size
	var inside: bool = pad._home_aim(s).x + pad.STICK * pad._k <= s.x - 90.0 + 0.5
	for b in pad._buttons(s):
		inside = inside and (b[0] as Vector2).x + float(b[1]) <= s.x - 90.0 + 0.5
	check(inside, "MATA-MATA, entalhe à direita: o joystick de apontar, as abilidades e a ultimate ficam fora dele")
	UiKit.safe_test = Vector4(90, 0, 0, 0)
	await process_frame
	pad._input(touch(0, Vector2(12, s.y - 220), true))
	check(pad._move_home.x >= 90.0, "MATA-MATA, entalhe à esquerda: o joystick de andar aparece ao lado dele")
	pad._input(touch(0, Vector2(12, s.y - 220), false))
	UiKit.safe_test = Vector4(-1, -1, -1, -1)

	# Os monstros longe de todos descansam; acordam quando alguém chega.
	var mob = game.monsters.filter(func(m): return not m.boss and m.kind == "mola")[0]
	# Todos os robôs (os bots parados) para o meio do mapa, a 40 m do covil.
	var inward: Vector3 = Vector3(-mob.home.x, 0, -mob.home.z).normalized()
	for i in game.robots.size():
		game.robots[i].global_position = mob.home + inward * 40.0 + Vector3(i % 3, 0.4, i / 3)
	await frames(30)
	var before: Vector3 = mob.global_position
	await frames(30)
	check(bool(mob.asleep) and mob.global_position.distance_to(before) < 0.01, "ninguém a menos de 30 m: o monstro descansa")
	game.player.global_position = mob.home + inward * 6.0 + Vector3(0, 0.4, 0)
	await frames(30)
	check(not bool(mob.asleep), "chega um robô: o monstro acorda")
	check(String(ProjectSettings.get_setting("physics/3d/physics_engine.redmi15c", "")) == "Jolt Physics" and String(ProjectSettings.get_setting("physics/3d/physics_engine", "DEFAULT")) != "Jolt Physics", "a versão do Redmi 15C usa a física do Jolt; o jogo normal fica com a de sempre")
	game.queue_free()
	for i in 3:
		await process_frame

	# O Castle Siege com o entalhe: os botões (também os mudados no editor) e o joystick fora dele.
	root.size = Vector2i(1600, 720)
	var cs = CastleSiege.new()
	cs.open_shop_at_start = false
	root.add_child(cs)
	await frames(20)
	var controls = cs.controls
	UiKit.safe_test = Vector4(0, 0, 90, 0)
	controls._layout()
	var cs_s: Vector2 = controls.panel.size
	var ok := true
	for b in controls._buttons:
		ok = ok and (b.c as Vector2).x + float(b.r) <= cs_s.x - 90.0 + 0.5
	UiKit.safe_test = Vector4(90, 0, 0, 0)
	controls._layout()
	ok = ok and controls._stick_rest.x - controls._stick_r >= 90.0 - 0.5
	for b in controls._buttons:
		ok = ok and (b.c as Vector2).x - float(b.r) >= 90.0 - 0.5
	check(ok, "Castle Siege: com o entalhe de qualquer lado, nenhum botão nem o joystick por baixo dele")
	UiKit.safe_test = Vector4(-1, -1, -1, -1)
	controls._layout()
	print("REDMI_PROFILE_RESULT failures=%d" % failures)
	cs.queue_free()
	for i in 3:
		await process_frame
	await create_timer(0.3).timeout
	quit(failures)
