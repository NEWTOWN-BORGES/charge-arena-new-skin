extends SceneTree
## Castle Siege: o jogador na 1ª pessoa com o robô do jogo — nasce na torre de menagem, anda,
## corre mais depressa, salta (mais alto se segurar o salto) e aterra, agacha, desliza a
## correr, sobe as escadas do mapa e a escada de tijolos do castelo até à varanda.
const Config = preload("res://scripts/castle_siege/siege_config.gd")
const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")

var cs
var player

var failures := 0

func _initialize() -> void: call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: ", description)

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func reset(pos: Vector3, p_yaw: float) -> void:
	player.intent.move = Vector2.ZERO
	player.intent.sprint = false
	player.intent.crouch_held = false
	player.intent.crouch_toggle = false
	player.intent.jump_held = false
	player.sliding = false
	player.spawn_at(pos, p_yaw)
	await frames(20)

func run() -> void:
	cs = CastleSiege.new()
	root.add_child(cs)
	player = cs.player
	# O teste faz de comando: os controlos do ecrã/teclado ficam desligados.
	cs.controls.process_mode = Node.PROCESS_MODE_DISABLED
	check(player.robot.get_node_or_null("LegL") != null, "o jogador é um robô do jogo, com pernas")
	check(player.viewmodel.get_child(0).get_child_count() > 0, "a arma do robô está na mão")
	await frames(30)
	check(player.is_on_floor(), "nasce de pé na torre de menagem")

	# Andar: chega à velocidade de andar, para a frente (o campo).
	await reset(Vector3(-33, 0.1, 0), PI * 0.5)
	var start: Vector3 = player.global_position
	player.intent.move = Vector2(0, 1)
	await frames(36)
	var walk: float = player.horizontal_speed()
	check(absf(walk - Config.WALK_SPEED) < 0.3, "anda a %.2f m/s" % walk)
	check(player.global_position.x < start.x - 1.5, "anda para onde olha")
	check(player.gait.steps > 0, "o robô dá passos")
	# O BIT tem tornozelo: a andar, o pé da perna que está à frente fica assente (paralelo ao
	# chão), contra a inclinação do corpo, da anca e do joelho.
	var body: Node3D = player.gait.body
	var ankles := 0
	var flat := true
	for side in ["LegL", "LegR"]:
		var leg: Node3D = body.get_node_or_null(side)
		var knee: Node3D = leg.get_node_or_null("Knee") if leg != null else null
		var ankle: Node3D = knee.get_node_or_null("Ankle") if knee != null else null
		if ankle == null:
			continue
		ankles += 1
		if leg.rotation.x >= 0.0:
			flat = flat and absf(body.rotation.x + leg.rotation.x + knee.rotation.x + ankle.rotation.x) < 0.02
	check(int(player.skin) != 0 or (ankles == 2 and flat), "o BIT tem tornozelos e o pé da frente fica assente no chão (%d tornozelos)" % ankles)

	# Correr: mais depressa e com o campo de visão aberto.
	player.intent.sprint = true
	await frames(30)
	var run_speed: float = player.horizontal_speed()
	check(player.sprinting and absf(run_speed - Config.RUN_SPEED) < 0.3, "corre a %.2f m/s" % run_speed)
	await process_frame
	check(player.camera.fov > Config.FOV + 2.0, "a correr, o campo de visão abre")

	# Deslizar: a correr + agachar dá um impulso e acaba sozinho.
	player.intent.press_crouch()
	await frames(3)
	check(player.sliding and player.horizontal_speed() > Config.RUN_SPEED, "desliza mais depressa do que corre")
	check(player._shape.height < Config.STAND_HEIGHT, "a deslizar vai baixo")
	await frames(int((Config.SLIDE_TIME + 0.3) * 60))
	check(not player.sliding, "o deslize acaba")

	# Salto alto (segurar) e salto curto (largar logo).
	await reset(Vector3(-33, 0.1, 0), PI * 0.5)
	var landed := [0]
	player.landed.connect(func(_p, _i) -> void: landed[0] += 1)
	var floor_y: float = player.global_position.y
	player.intent.jump_held = true
	player.intent.press_jump()
	var peak := floor_y
	for i in 70:
		await physics_frame
		peak = maxf(peak, player.global_position.y)
	check(peak - floor_y > Config.JUMP_HEIGHT - 0.25, "salto alto: %.2f m" % (peak - floor_y))
	check(player.is_on_floor() and landed[0] >= 1, "aterra")
	player.intent.jump_held = false
	player.intent.press_jump()
	var short_peak := floor_y
	for i in 70:
		await physics_frame
		short_peak = maxf(short_peak, player.global_position.y)
	check(short_peak - floor_y < peak - floor_y - 0.3, "largar cedo = salto mais baixo (%.2f m)" % (short_peak - floor_y))

	# Agachar: cápsula baixa, mais devagar.
	player.intent.crouch_held = true
	player.intent.move = Vector2(0, 1)
	await frames(40)
	check(player.crouching and absf(player.horizontal_speed() - Config.CROUCH_SPEED) < 0.3, "agachado anda devagar")
	player.intent.crouch_held = false
	await frames(10)
	check(not player.crouching, "volta a pôr-se de pé")

	# Escadas do mapa: sobe a andar ao hub do centro (1,8 m).
	await reset(Vector3(11.5, 0.1, 0), PI * 0.5)
	player.intent.move = Vector2(0, 1)
	await frames(110)
	check(player.global_position.x < 5.0 and player.global_position.y > 1.6, "sobe a escada do hub (y=%.2f)" % player.global_position.y)

	# Escada de tijolos do castelo azul até à varanda do 2.º andar (3,6 m).
	await reset(Vector3(-48.84, 0.1, -6.9), PI)
	player.intent.move = Vector2(0, 1)
	await frames(120)
	check(player.global_position.y > 3.3, "sobe a escada de tijolos até à varanda (y=%.2f)" % player.global_position.y)

	# Escalar: salta contra a parede do hub (1,8 m) e sobe para cima dela (ao lado da escada).
	await reset(Vector3(-2.5, 0.1, 8.5), 0.0)
	player.intent.move = Vector2(0, 1)
	await frames(14)
	player.intent.jump_held = true
	player.intent.press_jump()
	await frames(60)
	player.intent.jump_held = false
	check(player.mantle_count == 1 and player.global_position.y > 1.7, "escala a borda do hub (y=%.2f)" % player.global_position.y)
	await frames(10)
	check(player.is_on_floor() and not player.mantling, "fica de pé lá em cima")

	# A muralha do castelo (3,6 m) não se escala: entra-se pelo portão ou partindo tijolos.
	await reset(Vector3(-46.54, 0.1, -10.2), PI)
	player.intent.move = Vector2(0, 1)
	await frames(14)
	player.intent.jump_held = true
	player.intent.press_jump()
	await frames(70)
	player.intent.jump_held = false
	check(player.mantle_count == 1 and player.global_position.y < 1.0, "a muralha do castelo não se escala (y=%.2f)" % player.global_position.y)

	# Cambalhota: cair de 5 m a correr — rola e não perde a velocidade.
	await reset(Vector3(-31, 0.1, 0), PI * 0.5)
	player.spawn_at(Vector3(-31, 5.0, 0), PI * 0.5)
	player.velocity = Vector3(-6.5, 0, 0)
	player.intent.move = Vector2(0, 1)
	player.intent.sprint = true
	var rolled_at := -1.0
	for i in 90:
		await physics_frame
		if player.rolling and rolled_at < 0.0:
			rolled_at = player.horizontal_speed()
	check(player.roll_count == 1, "cai a correr: cambalhota")
	check(rolled_at >= Config.WALK_SPEED, "na cambalhota guarda a velocidade (%.2f m/s)" % rolled_at)
	check(not player.rolling and player.horizontal_speed() > Config.WALK_SPEED, "depois da cambalhota continua a correr")

	# Aterragem pesada: cair de 5 m parado — joelhos ao fundo e um instante mais lento.
	await reset(Vector3(-33, 0.1, 0), PI * 0.5)
	player.spawn_at(Vector3(-33, 5.0, 0), PI * 0.5)
	var heavy_slow := -1.0
	for i in 60:
		await physics_frame
		if player.heavy_landings == 1 and heavy_slow < 0.0:
			player.intent.move = Vector2(0, 1)
			await frames(9)
			heavy_slow = player.horizontal_speed()
	check(player.heavy_landings == 1 and player.roll_count == 1, "cai parado: aterragem pesada, sem cambalhota")
	check(heavy_slow >= 0.0 and heavy_slow < Config.WALK_SPEED * 0.5, "logo a seguir anda devagar (%.2f m/s)" % heavy_slow)
	await frames(40)
	check(absf(player.horizontal_speed() - Config.WALK_SPEED) < 0.3, "e recupera o passo")

	# Rodar no lugar: os pés dão passinhos.
	await reset(Vector3(-33, 0.1, 0), PI * 0.5)
	var steps_before: int = player.gait.steps
	for i in 50:
		player.intent.add_look(Vector2(0.06, 0.0))
		await process_frame
	check(player.gait.steps > steps_before, "a rodar no lugar dá passinhos")

	print("CASTLE SIEGE JOGADOR OK: anda %.2f, corre %.2f, salto %.2f/%.2f m, passos %d" % [walk, run_speed, peak - floor_y, short_peak - floor_y, player.gait.steps])
	cs.free()
	quit(failures)
