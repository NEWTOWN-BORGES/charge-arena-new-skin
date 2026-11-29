extends SceneTree
## Castle Siege, a sensação dos tiros e das mortes (à maneira dos shooters da Bungie): o som do
## sítio (o eco de cada mapa), os passos dos robôs com o som do chão, a bala inimiga a assobiar
## rente à cabeça, o coração e o som abafado com pouca vida e, ao ser destruído, o robô a
## apagar-se, o zumbido, a cor a fugir, a câmara virada para quem destruiu — e tudo de volta ao
## renascer.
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

func heard(cs, prefix: String) -> bool:
	return cs.audio.played.any(func(s): return String(s).begins_with(prefix))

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
	var bot = cs.robots.filter(func(r): return int(r.team) == Config.TEAM_RED)[0]
	await frames(2)

	# O som do sítio: o eco do mapa (metálico, na estação) e o filtro que abafa.
	var bus: int = AudioServer.get_bus_index("SiegeMundo")
	check(bus >= 0 and AudioServer.get_bus_effect(bus, 0) is AudioEffectReverb and AudioServer.get_bus_effect(bus, 1) is AudioEffectLowPassFilter, "os sons passam pelo eco do mapa e pelo filtro")
	check(absf((AudioServer.get_bus_effect(bus, 0) as AudioEffectReverb).room_size - 0.55) < 0.01, "o eco é o do ESPAÇO")

	# Os passos: a andar, ouvem-se (no castelo, a pisar o campo hexagonal: metal).
	cs.audio.played.clear()
	p.intent.move = Vector2(0, 1)
	await frames(90)
	p.intent.move = Vector2.ZERO
	check(heard(cs, "cs_step_"), "os passos ouvem-se (%s)" % str(cs.audio.played.filter(func(s): return String(s).begins_with("cs_step_")).slice(0, 3)))

	# A bala inimiga a passar rente à cabeça (no ar, sem nada pelo meio): estala e assobia.
	p.teleport(Vector3(0, 30, 60), 0.0)
	bot.teleport(Vector3(0, 30, 75), PI)
	cs.audio.played.clear()
	var side: Vector3 = p.eye() + Vector3(0.9, 0.0, 0.0)
	cs.combat.shoot(bot, (side - bot.eye()).normalized(), 1, "shot", 0.0)
	check(heard(cs, "cs_whiz_"), "a bala que passa rente assobia")
	cs.audio.played.clear()
	cs.combat.shoot(bot, (p.eye() + Vector3(6.0, 0, 0) - bot.eye()).normalized(), 1, "shot", 0.0)
	check(not heard(cs, "cs_whiz_"), "a que passa longe não")
	p.teleport(Vector3(-62, 0.1, -12), 0.0)
	bot.teleport(Vector3(-62, 0.1, 12), PI)
	await frames(10)

	# Pouca vida: o coração e o som abafado.
	cs.audio.played.clear()
	p.health = 12.0
	await frames(70)
	check(heard(cs, "cs_heart"), "com pouca vida ouve-se o coração")
	check(cs.audio.muffle > 0.3 and cs.audio.muffle < 1.0, "e o som fica abafado (%.2f)" % cs.audio.muffle)

	# Destruído pelo bot: o robô a apagar-se, o zumbido, a cor a fugir, a câmara para quem destruiu.
	cs.audio.played.clear()
	p.take_damage(500.0, bot.global_position, bot)
	check(not p.alive and p.killer == bot, "sabe-se quem destruiu")
	await frames(70)
	check(heard(cs, "cs_down") and heard(cs, "cs_ring"), "ouve-se o robô a apagar-se e o zumbido")
	check(cs.audio.muffle == 1.0, "o som fica todo abafado")
	check(cs.world_environment.adjustment_saturation < 0.6, "a cor foge do ecrã (%.2f)" % cs.world_environment.adjustment_saturation)
	var to: Vector3 = bot.global_position - p.global_position
	var forward := Vector3(-sin(p.rotation.y), 0, -cos(p.rotation.y))
	check(forward.angle_to(Vector3(to.x, 0, to.z)) < 0.5, "a câmara vira-se para quem destruiu (%.2f rad)" % forward.angle_to(Vector3(to.x, 0, to.z)))

	# Ao renascer, tudo volta.
	await frames(int(Config.RESPAWN_TIME * 60.0) + 60)
	check(p.alive and p.killer == null, "renasce-se")
	check(cs.audio.muffle == 0.0, "o som volta a ficar limpo")
	check(cs.world_environment.adjustment_saturation > 0.95, "e a cor volta (%.2f)" % cs.world_environment.adjustment_saturation)

	# O que vem do Kenney (CC0): o céu de nebulosa, as marcas dos tiros, a explosão e o fumo.
	var sky := cs.world_environment.sky.sky_material as ShaderMaterial
	check(sky.get_shader_parameter("panorama") != null and float(sky.get_shader_parameter("panorama_amount")) > 0.9, "o céu do ESPAÇO é a nebulosa do Kenney")
	p.teleport(Vector3(-27, 1.1, 0), -PI * 0.5)
	await frames(5)
	cs.combat.shoot(p, Vector3(0, -1, 0), 1, "shot", 0.0)
	check(cs.fx._scorches.any(func(e): return e[0].visible), "o tiro no chão deixa a marca queimada")
	cs.audio.played.clear()
	bot.shield = 0.0
	bot.take_damage(500.0, p.global_position, p)
	await frames(3)
	check(heard(cs, "k:explosionCrunch_"), "o robô destruído explode com o estrondo do Kenney")
	check(cs.fx._booms.any(func(e): return e[0].visible), "e com a explosão do Kenney")
	for sound in ["k:explosionCrunch_000", "k:forceField_000", "k:jingles_HIT15", "k:jingles_STEEL02", "k:jingles_STEEL05", "k:jingles_HIT13", "k:spaceEngineLow_000"]:
		check(ResourceLoader.exists("res://audio/sfx/kenney/%s.ogg" % sound.substr(2)), "existe o som %s" % sound)

	print("FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
