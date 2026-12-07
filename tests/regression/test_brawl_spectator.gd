extends SceneTree
# O MODO ESPECTADOR do MATA-MATA:
# - na escolha do MATA-MATA há o botão MODO ESPECTADOR, e escolhê-lo arranca a partida a ver;
# - os 10 robôs são bots (nenhum é teu); a câmara segue um deles; ninguém se chama "TU";
# - tocar num robô da fila de baixo segue-o (e desliga o AUTO); ▶ passa ao seguinte;
# - quando o seguido é destruído, a câmara passa para quem o destruiu;
# - os bots jogam sozinhos; no fim, o pódio sem ninguém destacado como "TU".
const Brawl = preload("res://scripts/brawl/brawl.gd")
const SiegePick = preload("res://scripts/castle_siege/siege_pick.gd")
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

func hit(list: Array, id: String):
	for h in list:
		if String(h.id) == id:
			return h
	return null

func run() -> void:
	# A escolha do MATA-MATA tem o botão do MODO ESPECTADOR, e ele confirma a ver.
	root.size = Vector2i(720, 1280)
	var pick = SiegePick.new()
	pick.brawl = true
	root.add_child(pick)
	for i in 4:
		await process_frame
	var key = hit(pick._hits, "spectate")
	var got := [false]
	pick.confirmed.connect(func(_skin: int, _picks: Array) -> void: got[0] = bool(pick.spectate))
	if key != null:
		pick._act(key)
	check(key != null and got[0], "a escolha do MATA-MATA tem o MODO ESPECTADOR e ele arranca a ver")
	pick.queue_free()
	await process_frame

	root.size = Vector2i(1600, 720)
	var game = Brawl.new()
	game.intro = false
	game.spectator = true
	root.add_child(game)
	var t0 := Time.get_ticks_msec()
	while (game.pad == null or game.mobs == null) and Time.get_ticks_msec() - t0 < 120000:
		await process_frame
	for i in 240:
		if NavigationServer3D.map_get_iteration_id(game.nav.map) > 1:
			break
		await physics_frame
	var pad = game.pad
	var locals: int = game.lineup.filter(func(e): return bool(e.local)).size()
	check(game.bots.size() == 10 and locals == 0 and pad.spectator, "os 10 robôs são bots, nenhum é teu")
	await frames(10)
	check(pad.watch != null and game.top_cam.target == pad.watch, "a câmara segue um robô")
	var names: Array = game.robots.map(func(r): return pad._name_of(r))
	check(not names.has("TU"), "ninguém se chama TU")

	# Tocar num robô da fila de baixo segue-o; ▶ passa ao seguinte.
	pad.panel.queue_redraw()
	await process_frame
	await process_frame
	var chip = hit(pad._hits, "watch:3")
	if chip != null:
		pad._input(touch((chip.rect as Rect2).get_center(), true))
	await frames(2)
	check(chip != null and pad.watch == game.robots[3] and not pad.auto and game.top_cam.target == game.robots[3], "tocar num robô da fila segue-o (e desliga o AUTO)")
	pad._press("next")
	check(pad.watch == game.robots[4], "▶ passa ao seguinte")

	# Destruído o seguido, a câmara passa para quem o destruiu.
	var victim = game.robots[5]
	var killer = game.robots[6]
	pad._follow(victim)
	victim.take_damage(99999.0, killer.global_position, killer)
	var followed := false
	for i in 150:
		await physics_frame
		if pad.watch == killer:
			followed = true
			break
	check(followed, "o seguido é destruído: a câmara passa para quem o destruiu")

	# Os bots jogam sozinhos uns segundos (sem erros) e o AUTO volta a escolher.
	pad._press("auto")
	Engine.time_scale = 3.0
	await create_timer(4.0).timeout
	Engine.time_scale = 1.0
	check(pad.auto and pad.watch != null and is_instance_valid(pad.watch), "com AUTO, a câmara continua a seguir alguém")

	# No fim, o pódio sem "TU".
	game.time_left = 0.01
	for i in 30:
		await process_frame
	check(game.board.visible and game.board.player == null, "no fim, o pódio sem ninguém destacado como TU")
	print("BRAWL_SPECTATOR_RESULT failures=%d" % failures)
	Engine.time_scale = 1.0
	game.queue_free()
	for i in 3:
		await process_frame
	await create_timer(0.3).timeout
	quit(failures)
