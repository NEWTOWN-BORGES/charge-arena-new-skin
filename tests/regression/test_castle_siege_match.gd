extends SceneTree
## Castle Siege 2 contra 2: o coração de cada castelo (só pode ser atingido quando o castelo já
## não tem tijolos, e só do que o vê), a vitória ao parti-lo, os bots (avançam pelas rotas,
## disparam e lançam abilidades), a corrida travada, os botões à medida, o ecrã de escolha e o
## de carregamento.
const Config = preload("res://scripts/castle_siege/siege_config.gd")
const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")
const SiegeControls = preload("res://scripts/castle_siege/siege_controls.gd")
const SiegePick = preload("res://scripts/castle_siege/siege_pick.gd")
const SiegeLoading = preload("res://scripts/castle_siege/siege_loading.gd")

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
	await process_frame

func face(p, at: Vector3) -> void:
	var d: Vector3 = at - p.eye()
	p.yaw = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())

func run() -> void:
	var cs = CastleSiege.new()
	cs.team_size = 2
	cs.open_shop_at_start = false
	root.add_child(cs)
	cs.controls.process_mode = Node.PROCESS_MODE_DISABLED
	for b in cs.bots:
		b.active = false
	var p = cs.player
	var red = cs.castles[Config.TEAM_RED]
	var heart = cs.hearts[Config.TEAM_RED]
	check(cs.hearts.size() == 2 and cs.combat.robots.has(heart), "um coração em cada castelo")
	check(red.door.size() == 6 and cs.castles[Config.TEAM_BLUE].door.size() == 6, "a porta da torre de menagem está selada (6 tijolos)")
	check(cs.robots.size() == 4 and cs.bots.size() == 3, "2 contra 2: tu, um bot aliado e dois bots inimigos")
	await frames(3)
	var route := PackedVector3Array()
	for k in 90:
		route = cs.nav.path(p.global_position, red.heart) if cs.nav != null else PackedVector3Array()
		if route.size() > 2:
			break
		await physics_frame
	check(route.size() > 2 and route[route.size() - 1].distance_to(red.heart) < 1.5, "os bots têm caminho até ao coração inimigo (pela porta selada)")
	# No corredor do castelo vermelho, de frente para a porta selada (os bots vermelhos saem dali).
	for r in cs.robots:
		if int(r.team) == Config.TEAM_RED:
			r.teleport(Vector3(20, 0.1, 18.5), 0.0)
	p.teleport(red.door_point + red.front * 4.0 + Vector3(0, -1.25, 0), PI * 0.5)
	await frames(12)
	face(p, heart.center())
	await frames(2)
	var eye: Vector3 = p.eye()
	check(not heart.exposed_to(eye), "com a porta selada, o coração não se vê")
	var before: float = heart.health
	cs.combat.strike_robot(p, heart, 50.0, eye)
	check(heart.health == before, "através dos tijolos, o coração não leva dano")
	for i in red.door:
		red.hit_levels(i, 3, "ultimate")
	await frames(2)
	cs.combat.strike_robot(p, heart, 50.0, p.eye())
	check(not heart.exposed_to(p.eye()) and heart.health == before, "partida a porta, ainda há tijolos: o coração continua protegido")
	for i in red.count():
		red.hit_levels(i, 3, "ultimate")
	await frames(2)
	check(red.alive_count == 0 and heart.exposed_to(p.eye()), "sem tijolos no castelo, o coração fica à mercê")
	for k in 8:
		p.weapon.fire()
		await frames(2)
	check(heart.health < before, "o tiro chega ao coração (%.0f de vida)" % heart.health)
	heart.take_damage(5000.0, p.eye(), p)
	await frames(4)
	check(cs.winner == Config.TEAM_BLUE and not heart.alive, "partir o coração vermelho dá a vitória à equipa azul")
	check(cs.bots.all(func(b): return not b.active) and cs.score.winner == Config.TEAM_BLUE, "a partida acaba: os bots param e aparece VITÓRIA")
	await create_timer(1.6, true, false, true).timeout
	check(is_equal_approx(Engine.time_scale, 1.0), "o fim em câmara lenta volta ao normal")
	cs.queue_free()
	await frames(3)

	# Os bots a jogar sozinhos: saem da base pelas rotas, disparam e usam o kit.
	var cs2 = CastleSiege.new()
	cs2.team_size = 2
	cs2.open_shop_at_start = false
	root.add_child(cs2)
	cs2.controls.process_mode = Node.PROCESS_MODE_DISABLED
	var start: Dictionary = {}
	for b in cs2.bots:
		start[b] = b.player.global_position
	await frames(1500)
	var moved := 0
	var shots := 0
	var legs := 0
	for b in cs2.bots:
		if b.player.global_position.distance_to(start[b]) > 12.0 or b.player.deaths > 0:
			moved += 1
		shots += int(b.player.weapon.shots)
		legs += int(b._leg)
	check(moved == cs2.bots.size(), "os %d bots saem da base pelas rotas" % moved)
	check(legs >= 3, "avançam pelos pontos das rotas (%d)" % legs)
	check(shots > 0, "disparam (%d tiros)" % shots)

	# Corrida travada: empurrar o joystick até ao cadeado e largar.
	var c = cs2.controls
	c.process_mode = Node.PROCESS_MODE_INHERIT
	c.touch_mode = true
	cs2.player.alive = true
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.position = Vector2(150, 560)
	t.pressed = true
	c._touch(t)
	var d := InputEventScreenDrag.new()
	d.index = 0
	d.position = Vector2(150, 560 - 78.0 * 1.58)
	c._drag(d)
	check(c._lock_ready, "empurrar até ao máximo para cima acende o cadeado")
	t.pressed = false
	c._touch(t)
	c._feed_intent()
	check(c._run_locked and cs2.player.intent.move.y > 0.99 and cs2.player.intent.sprint, "largar: o robô corre sozinho (corrida travada)")
	t.pressed = true
	c._touch(t)
	check(not c._run_locked, "tocar outra vez no joystick desliga")
	t.pressed = false
	c._touch(t)
	var lineup: Array = cs2.lineup
	cs2.queue_free()
	await frames(3)

	# Botões à medida: arrastar e mudar o tamanho; fica guardado.
	var ed = SiegeControls.new()
	ed.editing = true
	root.add_child(ed)
	await frames(2)
	ed._edit_sel = "fire"
	ed._edit_place("fire", Vector2(300, 300), 1.4)
	ed._edit_action("plus")
	var done := [false]
	ed.edit_done.connect(func() -> void: done[0] = true)
	ed._edit_action("save")
	var saved: Dictionary = SiegeControls.load_layout()
	check(done[0] and saved.has("fire") and absf(float(saved.fire.z) - 1.5) < 0.01, "o botão DISPARAR muda de sítio e de tamanho e fica guardado")
	var game = SiegeControls.new()
	root.add_child(game)
	await frames(2)
	game._layout()
	var fire: Dictionary = game._buttons.filter(func(b): return b.id == "fire")[0]
	check((fire.c as Vector2).distance_to(Vector2(300, 300)) < 2.0 and absf(float(fire.r) - 64.0 * 1.5) < 0.1, "no jogo, o botão aparece onde e do tamanho que se pôs")
	ed.queue_free()
	game.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SiegeControls.LAYOUT_PATH))

	# O ecrã de escolha: robô e as duas abilidades iniciais.
	var pick = SiegePick.new()
	root.add_child(pick)
	await frames(2)
	pick._act({"id": "ability", "arg": "sniper"})
	pick._act({"id": "ability", "arg": "mortar"})
	var got: Array = []
	pick.confirmed.connect(func(_skin: int, picks: Array) -> void: got.append(picks))
	pick._act({"id": "play", "arg": null})
	check(got.size() == 1 and got[0] == ["sniper", "mortar"], "escolhem-se as duas abilidades iniciais e começa-se")
	pick.queue_free()

	# O ecrã de carregamento com os cartões das duas equipas.
	var ld = SiegeLoading.new()
	ld.setup(lineup)
	root.add_child(ld)
	ld.progress = 0.6
	await frames(10)
	var ended := [false]
	ld.finished.connect(func() -> void: ended[0] = true)
	ld.close()
	await create_timer(0.8).timeout
	check(ended[0] and lineup.size() == 4, "os cartões dos 2 contra 2 aparecem e o ecrã sai quando acaba")
	print("CASTLE SIEGE PARTIDA OK: tiros dos bots ", shots, ", pontos das rotas ", legs)
	quit(failures)
