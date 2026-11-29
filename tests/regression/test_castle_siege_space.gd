extends SceneTree
## Castle Siege, mapa ESPAÇO (o gémeo da Estação Orbital, no traçado das ILHAS): monta-se com o
## seu céu (estrelas e o planeta), os castelos assentam nas plataformas-base,
## há caminho pelas pontes de um castelo ao outro, a guarda das beiras trava os robôs (não
## deixa cair) mas não trava os tiros, quem cai na mesma é destruído, os efeitos das abilidades
## desenham-se no chão onde acontecem (não lá em baixo, a 0 m) e a câmara sai para se ver o que
## se lança (3ª pessoa nas abilidades, afastada e alta nas ultimates). Os bots jogam sem cair.
const Config = preload("res://scripts/castle_siege/siege_config.gd")
const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")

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
	cs.map_id = "espaco"
	cs.open_shop_at_start = false
	root.add_child(cs)
	cs.controls.process_mode = Node.PROCESS_MODE_DISABLED
	for b in cs.bots:
		b.active = false
	var p = cs.player
	var blue = cs.castles[Config.TEAM_BLUE]
	var red = cs.castles[Config.TEAM_RED]
	check(String(cs.map.NAME) == "ESPAÇO" and cs.world.get_node_or_null("Espaco") != null, "joga-se na estação feita no Blender")
	var we: WorldEnvironment = cs.find_children("*", "WorldEnvironment", true, false)[0]
	check(we.environment.sky.sky_material is ShaderMaterial, "o céu é o do espaço (estrelas e planeta)")
	check(cs.get_node_or_null("Ambiente") != null, "ouve-se a estação")
	check(cs.find_children("Deriva", "", true, false).size() == 1, "os satélites rodam devagar")
	check(absf(blue.center.x + cs.castle_x()) < 1.0 and absf(red.center.x - cs.castle_x()) < 1.0, "um castelo em cada ilha-base")
	await frames(2)
	for c in [blue, red]:
		var g: float = cs.combat.ground(Vector3(c.center.x + 12.0 * float(c.front.x), 12.0, 0.0), 30.0)
		check(absf(g) < 0.3, "à frente do castelo há chão de ilha (y=%.2f)" % g)
	check(p.global_position.distance_to(blue.center) < 10.0, "nasce-se no castelo azul")

	# Os bots têm caminho pelas pontes de um castelo ao outro (e não pelo ar).
	var route := PackedVector3Array()
	for k in 240:
		route = cs.nav.path(p.global_position, red.center) if cs.nav != null else PackedVector3Array()
		if route.size() > 2:
			break
		await physics_frame
	check(route.size() > 2 and route[route.size() - 1].distance_to(red.center) < 14.0, "há caminho até ao castelo vermelho (%d pontos)" % route.size())
	var lowest := 99.0
	for q in route:
		lowest = minf(lowest, q.y)
	check(lowest > -3.0, "o caminho vai sempre por cima das ilhas e das pontes (mais fundo: %.1f m)" % lowest)

	# A guarda da beira: a andar para fora da ilha-base, para no rebordo e não cai.
	p.teleport(Vector3(-56.0, 0.1, -11.0), 0.0)
	p.intent.move = Vector2(0, 1)
	await frames(150)
	p.intent.move = Vector2.ZERO
	check(p.alive and p.global_position.y > -0.5 and p.global_position.z < -12.5, "a guarda da beira não deixa cair (y=%.1f, z=%.1f)" % [p.global_position.y, p.global_position.z])
	# ...mas os tiros passam por ela (para o vazio à frente não bate em nada perto).
	var shot: Dictionary = cs.combat.trace(p, p.eye(), Vector3(0, -0.05, -1).normalized(), 20.0)
	check(not bool(shot.hit) or float(shot.distance) > 4.0, "a guarda não trava os tiros (bateu a %.1f m)" % float(shot.distance))

	# Quem cai (atirado para fora) é destruído e renasce na base.
	var bot = cs.robots.filter(func(r): return int(r.team) == Config.TEAM_RED)[0]
	bot.teleport(Vector3(30.0, 2.0, -40.0), 0.0)
	await frames(150)
	check(not bool(bot.alive) or int(bot.deaths) > 0, "quem cai das ilhas é destruído")

	# Os efeitos das abilidades nascem no chão onde se está (no poleiro, a 4,5 m).
	p.teleport(Vector3(0.0, 4.6, -30.0), PI)
	await frames(20)
	check(absf(p.global_position.y - 4.5) < 0.4, "está-se no poleiro (y=%.2f)" % p.global_position.y)
	var first: int = cs.gfx.get_child_count()
	cs.gfx.at_height(p.global_position.y, func() -> void: cs.gfx.spawn_flash(Vector2(0.0, -30.0), Color.WHITE))
	var top := -99.0
	for i in range(first, cs.gfx.get_child_count()):
		var n := cs.gfx.get_child(i) as Node3D
		if n != null:
			top = maxf(top, n.position.y)
	check(top > 4.0, "o efeito aparece no poleiro, não dentro da ilha (y=%.2f)" % top)
	var origin: Array = [-99.0]   # (os lambdas não mudam as variáveis de fora; um Array sim)
	cs.gfx.as_caster(p)
	cs.gfx.at_height(p.global_position.y, func() -> void: origin[0] = cs.gfx.cast_origin(Vector2(0.0, -30.0), cs.gfx.units.find(p)).y + cs.gfx.fx.lift)
	check(absf(float(origin[0]) - (p.global_position.y + 1.0)) < 1.0, "o que já vem à altura do robô não sobe outra vez (y=%.2f)" % float(origin[0]))
	check(cs.abilities.cast(p, "air"), "lança-se o leque")
	# A câmara sai: 3ª pessoa na abilidade...
	check(p.cast_view > 0.5 and p.cast_far == 0.0, "ao lançar a abilidade a câmara passa à 3ª pessoa")
	await frames(30)
	check(p.camera.global_position.distance_to(p.head.global_position) > 1.5, "a câmara está fora do robô")
	# ...e afastada e alta na ultimate (o raio solar), e depois volta à 1ª pessoa.
	cs.abilities.windup = 0.3
	check(cs.abilities.begin_ultimate(p, "sun_ray"), "lança-se o raio solar")
	check(p.cast_far == 1.0 and p.cast_view > 2.0, "na ultimate a câmara afasta-se e sobe")
	await frames(60)
	check(p.camera.global_position.y > p.head.global_position.y + 1.2, "a câmara está alta, por trás")
	await frames(240)
	check(p.cast_view == 0.0 and p.camera.global_position.distance_to(p.head.global_position) < 0.3, "no fim volta à 1ª pessoa")

	# Os bots jogam um bocado sem cair sozinhos (as abilidades podem empurrar para fora: isso vale).
	var falls: Array = []
	for r in cs.robots:
		r.died.connect(func(at: Vector3, _from: Vector3) -> void:
			if at.y < -4.0 and float(r.pushed) <= 0.0:
				falls.append(at))
	var start: Dictionary = {}
	for b in cs.bots:
		b.active = true
		start[b] = b.player.global_position
	await frames(1500)
	var moved := 0
	for b in cs.bots:
		if b.player.global_position.distance_to(start[b]) > 15.0:
			moved += 1
	check(moved >= 2, "os bots avançam pelas pontes (%d de %d)" % [moved, cs.bots.size()])
	check(falls.is_empty(), "nenhum bot caiu das ilhas sem ser empurrado (%d quedas: %s)" % [falls.size(), str(falls)])

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
