extends SceneTree
## Castle Siege, mapa ESPAÇO (o gémeo da Estação Orbital: duas naves-mãe e um campo de
## asteroides): monta-se com o seu céu (estrelas e o planeta), o som e o que flutua; cada castelo
## assenta no convés da sua nave-mãe; há caminho pelos asteroides de um castelo ao outro; a guarda
## da beira do convés trava os robôs (não deixa cair) mas não trava os tiros; quem cai é
## destruído; no casco da fragata caída (o chão alto do meio) os efeitos das abilidades nascem lá
## em cima e a câmara sai para se ver o que se lança. Os bots jogam sem cair.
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
	var pads: Array = cs.find_children("ChaoCastelo*", "MeshInstance3D", false, false)
	check(pads.size() == 2 and pads.all(func(m): return m.material_override is ShaderMaterial and absf(m.position.x) > 30.0), "a área de cada castelo tem o chão hexagonal do campo da arena gémea")
	check(String(cs.map.NAME) == "ESPAÇO" and cs.world.get_node_or_null("Espaco") != null, "joga-se nas naves-mãe e nos asteroides feitos no Blender")
	var we: WorldEnvironment = cs.find_children("*", "WorldEnvironment", true, false)[0]
	check(we.environment.sky.sky_material is ShaderMaterial, "o céu é o do espaço (estrelas e planeta)")
	check(cs.get_node_or_null("Ambiente") != null, "ouve-se a nave")
	var air = cs.get_node_or_null("Ar")
	check(air != null and air.get_node_or_null("PoeiraCosmica") is CPUParticles3D, "há poeira cósmica à volta de quem joga")
	check(air != null and air.find_children("Som*", "AudioStreamPlayer3D", false, false).size() == 2, "ouvem-se os motores das duas naves-mãe, cada um do seu lado")
	var drift = cs.find_children("Deriva", "", true, false)
	check(drift.size() == 1 and drift[0].ships.size() == 3, "há naves a voar à volta do mapa")
	check(absf(blue.center.x + cs.castle_x()) < 1.0 and absf(red.center.x - cs.castle_x()) < 1.0, "um castelo em cada nave-mãe")
	await frames(2)
	for c in [blue, red]:
		var g: float = cs.combat.ground(Vector3(c.center.x + 12.0 * float(c.front.x), 12.0, 0.0), 30.0)
		check(absf(g) < 0.3, "à frente do castelo há convés (y=%.2f)" % g)
		var under: float = cs.combat.ground(Vector3(c.center.x + 34.0 * float(c.front.x), 12.0, 0.0), 30.0)
		check(absf(under - 1.0) < 0.3, "à frente da proa há a rocha da proa, mais alta (y=%.2f)" % under)
	check(p.global_position.distance_to(blue.center) < 10.0, "nasce-se no castelo azul")

	# Os bots têm caminho pelos asteroides de um castelo ao outro (e não pelo ar).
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
	check(lowest > -4.0, "o caminho vai sempre por cima dos asteroides e das pontes (mais fundo: %.1f m)" % lowest)
	for r in cs.map.routes():
		for q in r:
			var g: float = cs.combat.ground(q + Vector3(0, 6, 0), 20.0)
			check(absf(g - q.y) < 0.6, "o ponto da rota %s está no chão (y=%.2f)" % [str(q), g])

	# A guarda da beira do convés: a andar para fora (ao lado do castelo), para no rebordo.
	p.teleport(Vector3(-64.0, 0.1, -11.0), 0.0)
	p.intent.move = Vector2(0, 1)
	await frames(150)
	p.intent.move = Vector2.ZERO
	check(p.alive and p.global_position.y > -0.5 and p.global_position.z < -12.5, "a guarda da beira não deixa cair (y=%.1f, z=%.1f)" % [p.global_position.y, p.global_position.z])
	# ...mas os tiros passam por ela (para o vazio à frente não bate em nada perto).
	var shot: Dictionary = cs.combat.trace(p, p.eye(), Vector3(0, -0.05, -1).normalized(), 20.0)
	check(not bool(shot.hit) or float(shot.distance) > 4.0, "a guarda não trava os tiros (bateu a %.1f m)" % float(shot.distance))

	# Quem cai (atirado para fora) é destruído e renasce na base.
	var bot = cs.robots.filter(func(r): return int(r.team) == Config.TEAM_RED)[0]
	bot.teleport(Vector3(12.0, 2.0, 46.0), 0.0)
	await frames(150)
	check(not bool(bot.alive) or int(bot.deaths) > 0, "quem cai no espaço é destruído")

	# Os efeitos das abilidades nascem no casco da fragata (o chão alto do meio, a 3 m).
	p.teleport(Vector3(0.0, 3.1, 0.0), PI)
	await frames(20)
	check(absf(p.global_position.y - 3.0) < 0.4, "está-se no casco da fragata (y=%.2f)" % p.global_position.y)
	var first: int = cs.gfx.get_child_count()
	cs.gfx.at_height(p.global_position.y, func() -> void: cs.gfx.spawn_flash(Vector2(0.0, 0.0), Color.WHITE))
	var top := -99.0
	for i in range(first, cs.gfx.get_child_count()):
		var n := cs.gfx.get_child(i) as Node3D
		if n != null:
			top = maxf(top, n.position.y)
	check(top > 2.5, "o efeito aparece em cima do casco, não lá dentro (y=%.2f)" % top)
	check(cs.abilities.cast(p, "air"), "lança-se o leque")
	check(p.cast_view > 0.5 and p.cast_far == 0.0, "ao lançar a abilidade a câmara passa à 3ª pessoa")
	await frames(30)
	check(p.camera.global_position.distance_to(p.head.global_position) > 1.5, "a câmara está fora do robô")
	cs.abilities.windup = 0.3
	check(cs.abilities.begin_ultimate(p, "sun_ray"), "lança-se o raio solar")
	check(p.cast_far == 1.0 and p.cast_view > 2.0, "na ultimate a câmara afasta-se e sobe")
	await frames(300)
	check(p.cast_view == 0.0, "no fim volta à 1ª pessoa")

	# Os bots jogam um bocado sem cair sozinhos (as abilidades podem empurrar para fora: isso vale).
	var falls: Array = []
	for r in cs.robots:
		r.died.connect(func(at: Vector3, _from: Vector3) -> void:
			if at.y < -5.0 and float(r.pushed) <= 0.0:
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
	check(moved >= 2, "os bots avançam pelos asteroides (%d de %d)" % [moved, cs.bots.size()])
	check(falls.is_empty(), "nenhum bot caiu sem ser empurrado (%d quedas: %s)" % [falls.size(), str(falls)])

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
