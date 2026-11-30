extends SceneTree
## Castle Siege 2 contra 2: ganha quem partir o último tijolo do castelo inimigo (ou, no fim do
## tempo, quem partiu mais), os bots (avançam pelas rotas,
## disparam e lançam abilidades), a corrida travada, os botões à medida, o ecrã de escolha e o
## de carregamento.
const Config = preload("res://scripts/castle_siege/siege_config.gd")
const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")
const SiegeControls = preload("res://scripts/castle_siege/siege_controls.gd")
const SiegePick = preload("res://scripts/castle_siege/siege_pick.gd")
const SiegeLoading = preload("res://scripts/castle_siege/siege_loading.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")
const Skins = preload("res://scripts/progression/skins.gd")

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
	check(cs.robots.size() == 4 and cs.bots.size() == 3, "2 contra 2: tu, um bot aliado e dois bots inimigos")
	# No jogo (a cena) é 3 contra 3, e numa partida nunca há personagens repetidas (a versão
	# difícil de um robô conta como a mesma personagem), nem sozinho nem na rede.
	var scene_cs = load("res://scenes/castle_siege/castle_siege.tscn").instantiate()
	check(int(scene_cs.team_size) == 3, "o jogo é 3 contra 3 (a cena: %d por equipa)" % int(scene_cs.team_size))
	scene_cs.free()
	cs.team_size = 3
	var repeated := 0
	var sizes_ok := true
	for k in 6:
		for skin in Skins.CATALOG.size():
			var line: Array = cs._make_lineup(skin, [])
			sizes_ok = sizes_ok and line.size() == 6
			var seen := {}
			for e in line:
				seen[SiegePowers.character_of(int(e.skin))] = true
			if seen.size() != line.size():
				repeated += 1
	check(sizes_ok and repeated == 0, "sozinho: 6 robôs, todos personagens diferentes (%d equipas com repetidos)" % repeated)
	repeated = 0
	for a in Skins.CATALOG.size():
		for b in [a, int(Skins.CATALOG[a].get("hard_of", (a + 12) % Skins.CATALOG.size())), (a + 1) % Skins.CATALOG.size()]:
			var line: Array = cs._make_net_lineup({"skin": a, "picks": []}, {"skin": b, "picks": []})
			var seen := {}
			for e in line:
				seen[SiegePowers.character_of(int(e.skin))] = true
			if seen.size() != 6:
				repeated += 1
	check(repeated == 0, "na rede: o P1, o P2 e os bots sempre personagens diferentes, mesmo se os dois escolhem a mesma (%d)" % repeated)
	cs.team_size = 2
	check(red.door.is_empty() and p.global_position.distance_to(cs.castles[Config.TEAM_BLUE].center) < 10.0, "nasce-se na torre de menagem, com a porta aberta")
	var route := PackedVector3Array()
	for k in 90:
		route = cs.nav.path(p.global_position, red.center) if cs.nav != null else PackedVector3Array()
		if route.size() > 2:
			break
		await physics_frame
	check(route.size() > 2, "os bots têm caminho até ao castelo inimigo")
	# Castelos protegidos: a barreira não deixa entrar no castelo inimigo e lá dentro não há dano.
	var red_box: AABB = cs.footprints[Config.TEAM_RED]
	p.teleport(Vector3(red_box.position.x - 2.5, 0.1, 0.0), -PI * 0.5)
	p.intent.move = Vector2(0, 1)
	await frames(90)
	p.intent.move = Vector2.ZERO
	check(p.global_position.x < red_box.position.x + 0.1, "a barreira não deixa entrar no castelo inimigo (x=%.1f)" % p.global_position.x)
	var red_bot = cs.robots.filter(func(r): return int(r.team) == Config.TEAM_RED)[0]
	var hp: float = red_bot.health
	check(cs.combat.protected(red_bot) and not cs.combat.strike_robot(p, red_bot, 50.0, p.eye()) and red_bot.health == hp, "dentro do próprio castelo não se leva dano")
	# A mira à Bungie: um inimigo à frente, a mira um pouco ao lado — fica vermelha, abranda e o
	# tiro curva para ele; na cabeça é crítico.
	p.teleport(Vector3(-32, 0.1, 1.5), -PI * 0.5)
	red_bot.teleport(Vector3(-22, 0.1, 1.5), PI * 0.5)
	await frames(12)
	var chest: Vector3 = red_bot.global_position + Vector3(0, 1.05, 0)
	var to: Vector3 = chest - p.eye()
	p.yaw = atan2(-to.x, -to.z) + 0.03
	p.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	await frames(3)
	check(p.weapon.has_target() and p.weapon.friction() < 1.0, "com o inimigo debaixo da mira, a mira fica vermelha e abranda")
	var hits: Array = []
	p.weapon.hit.connect(func(kind: String, crit: bool, _killed: bool) -> void: hits.append([kind, crit]))
	hp = red_bot.health
	p.weapon.fire()
	check(red_bot.health < hp and hits.size() == 1 and hits[0][0] == "robot", "o tiro rente curva para o inimigo e acerta (marca na mira)")
	var head: Vector3 = red_bot.global_position + Vector3(0, 1.6, 0)
	to = head - p.eye()
	p.yaw = atan2(-to.x, -to.z)
	p.pitch = atan2(to.y, Vector2(to.x, to.z).length())
	await frames(3)
	p.weapon.fire()
	check(hits.size() == 2 and bool(hits[1][1]), "na cabeça é crítico")
	# MIRAR: zoom e a arma sobe até ao olho.
	var fov: float = p.camera.fov
	p.aiming = true
	await frames(30)
	check(p.ads > 0.95 and p.camera.fov < fov * 0.8 and p.gait._arm.position.y > p.gait._arm_rest.y + 0.1, "MIRAR: zoom e a arma sobe até ao olho")
	p.aiming = false
	# O tempo: no fim, ganha quem partiu mais do castelo inimigo.
	for i in 30:
		red.hit_levels(i, 3, "ultimate")
	check(cs.damage_done(Config.TEAM_BLUE) > cs.damage_done(Config.TEAM_RED), "conta quanto cada equipa já partiu")
	# O último tijolo: partir o castelo vermelho todo dá a vitória à equipa azul.
	for i in red.count():
		red.hit_levels(i, 3, "ultimate")
	await frames(4)
	check(red.alive_count == 0 and cs.winner == Config.TEAM_BLUE, "partir o último tijolo do castelo vermelho dá a vitória à equipa azul")
	check(cs.bots.all(func(b): return not b.active) and cs.score.winner == Config.TEAM_BLUE, "a partida acaba: os bots param e aparece VITÓRIA")
	await create_timer(1.6, true, false, true).timeout
	check(is_equal_approx(Engine.time_scale, 1.0), "o fim em câmara lenta volta ao normal")
	cs.queue_free()
	await frames(3)

	# Os bots a jogar sozinhos: saem da base pelas rotas, disparam e usam o kit (com a sorte
	# fixa: as rotas e os robôs são sorteados, assim o teste dá sempre o mesmo).
	seed(20261129)
	var cs2 = CastleSiege.new()
	cs2.team_size = 2
	cs2.open_shop_at_start = false
	root.add_child(cs2)
	cs2.controls.process_mode = Node.PROCESS_MODE_DISABLED
	# A malha dos caminhos junta-se ao mapa numa thread: espera-se por ela (com a máquina ocupada,
	# os bots ficavam sem caminhos e o teste contava imagens em vão).
	var t0: int = Time.get_ticks_msec()
	while cs2.nav != null and NavigationServer3D.map_get_iteration_id(cs2.nav.map) == 0 and Time.get_ticks_msec() - t0 < 15000:
		await process_frame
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
	var base_r: float = float(game._defaults(game.panel.size).filter(func(b): return b.id == "fire")[0].r)
	check((fire.c as Vector2).distance_to(Vector2(300, 300)) < 2.0 and absf(float(fire.r) - base_r * 1.5) < 0.1, "no jogo, o botão aparece onde e do tamanho que se pôs")
	ed.queue_free()
	game.queue_free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SiegeControls.LAYOUT_PATH))

	# O ecrã de escolha: robô e as duas abilidades iniciais.
	var pick = SiegePick.new()
	root.add_child(pick)
	await frames(2)
	pick._act({"id": "ability", "arg": "ariete"})
	pick._act({"id": "ability", "arg": "jato"})
	var got: Array = []
	pick.confirmed.connect(func(_skin: int, picks: Array) -> void: got.append(picks))
	pick._act({"id": "play", "arg": null})
	check(got.size() == 1 and got[0] == ["ariete", "jato"], "escolhem-se as duas abilidades iniciais e começa-se")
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
