extends SceneTree
## Regras do Castle Siege testáveis sem interface: config, arma, habilidades,
## dano/destruição de tijolos e — integração — castelos e condição de vitória.
const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Weapon = preload("res://scripts/castle_siege/weapon.gd")
const Ability = preload("res://scripts/castle_siege/ability_controller.gd")
const Brick = preload("res://scripts/castle_siege/brick.gd")
const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")

func _initialize() -> void: call_deferred("run")

func run() -> void:
	test_config()
	test_weapon()
	test_ability()
	test_brick()
	test_integration()
	print("CASTLE SIEGE OK")
	quit()

func test_config() -> void:
	assert(Config.brick_hp("normal") == 25.0, "HP tijolo normal")
	assert(Config.brick_hp("blindado") == 120.0, "HP tijolo blindado")
	assert(Config.brick_damage("blindado") == 8.0, "dano ao blindado")
	assert(Config.team_color(Config.TEAM_BLUE) == Config.COLOR_BLUE, "cor azul")
	assert(Config.team_color(Config.TEAM_RED) == Config.COLOR_RED, "cor vermelha")

func test_weapon() -> void:
	var w = Weapon.new()
	assert(w.can_fire(), "arma cheia pode disparar")
	w.on_fire()
	assert(not w.can_fire(), "cadência trava o disparo seguinte")
	w.update(Config.FIRE_INTERVAL + 0.001)
	assert(w.can_fire(), "após a cadência volta a poder disparar")
	# esvaziar o carregador dispara a recarga
	for i in range(Config.MAG_SIZE):
		if w.ammo > 0:
			w.on_fire()
			w.update(Config.FIRE_INTERVAL + 0.001)
	assert(w.ammo == 0, "carregador esvazia")
	assert(w.reloading, "ficar sem munição inicia recarga")
	assert(not w.can_fire(), "não dispara a recarregar")
	w.update(Config.RELOAD_TIME + 0.001)
	assert(not w.reloading and w.ammo == Config.MAG_SIZE, "recarga repõe o carregador")

func test_ability() -> void:
	var a = Ability.new()
	assert(not a.ult_ready(), "ultimate começa vazia")
	for i in range(Config.ULT_CHARGE_BRICKS):
		a.add_ult_progress()
	assert(a.ult_ready(), "ultimate enche com os tijolos")
	a.consume_ult()
	assert(not a.ult_ready(), "usar a ultimate esvazia-a")
	# reparação: só suporte, com recarga
	assert(not a.repair_ready(), "sem suporte não repara")
	a.can_repair = true
	assert(a.repair_ready(), "suporte pode reparar")
	a.use_repair()
	assert(not a.repair_ready(), "reparação entra em recarga")
	a.update(Config.REPAIR_COOLDOWN + 0.1)
	assert(a.repair_ready(), "recarga da reparação termina")

func test_brick() -> void:
	var n = Brick.new()
	n.setup(Config.TEAM_RED, "normal", Config.COLOR_RED, true)
	assert(n.hp == 25.0, "tijolo normal nasce com 25")
	assert(n.take_damage(Config.brick_damage("normal")), "um tiro parte o tijolo normal")
	n.free()

	var armored = Brick.new()
	armored.setup(Config.TEAM_RED, "blindado", Config.COLOR_RED, true)
	assert(not armored.take_damage(Config.brick_damage("blindado")), "o blindado aguenta um tiro")
	assert(armored.hp == 112.0, "dano certo ao blindado")
	armored.free()

func test_integration() -> void:
	var cs = CastleSiege.new()
	root.add_child(cs)   # dispara _ready: monta mapa, castelos e combatentes
	assert(cs.team_initial[Config.TEAM_BLUE] > 0, "castelo azul tem tijolos")
	assert(cs.team_initial[Config.TEAM_RED] > 0, "castelo vermelho tem tijolos")
	assert(cs._alive_valid(Config.TEAM_RED) == cs.team_initial[Config.TEAM_RED], "integridade inicial = 100%")
	assert(not cs.match_over, "jogo não acaba ao início")

	# destruir todo o castelo vermelho → o jogador (azul) vence
	for b in cs.team_bricks[Config.TEAM_RED].duplicate():
		cs._destroy_brick(b)
	assert(cs._alive_valid(Config.TEAM_RED) == 0, "castelo vermelho destruído")
	assert(cs.match_over, "o último tijolo válido termina a partida")
	cs.free()
