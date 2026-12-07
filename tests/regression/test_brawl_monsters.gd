extends SceneTree
# Os monstros do MATA-MATA:
# - os covis têm os robôs de lata (o chefe e dois monstrinhos), a ENGRENAGEM rola no rio e os
#   barões esperam pela hora de aparecer;
# - atacado, o monstro persegue quem lhe bateu; longe da trela, volta ao covil sem se curar (a vida
#   só volta, devagar, passados 10 s sem levar dano);
# - destruído: quem deu o último golpe ganha moedas; o monstro renasce no covil;
# - as explosões também lhes acertam;
# - os barões aparecem à hora e dão o prémio (o ARAUTO: velocidade e a ultimate cheia);
# - sem inimigos à vista, os bots vão aos covis.
const Brawl = preload("res://scripts/brawl/brawl.gd")
const Monster = preload("res://scripts/brawl/brawl_monster.gd")
const BrawlMonsters = preload("res://scripts/brawl/brawl_monsters.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")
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

func run() -> void:
	root.size = Vector2i(1280, 720)
	root.content_scale_size = Vector2i(1280, 720)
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
	var me = game.player
	me.shield = 999.0
	var small: Array = game.monsters.filter(func(m): return not m.boss and not m.roamer)
	var kinds := {}
	for m in small:
		kinds[m.kind] = true
	var waiting: bool = game.mobs.bosses.values().all(func(b): return not bool(b.alive) and b.state == Monster.WAIT)
	check(small.size() == 13 and kinds.size() == 5 and game.mobs.bosses.size() == 3 and waiting, "13 robôs de lata em 5 tipos; os 3 barões à espera da hora")

	# Atacado, persegue; longe da trela, volta e regenera.
	var mob = small.filter(func(m): return m.kind == "lata" and m.size_k > 1.2)[0]
	me.global_position = mob.home + Vector3(3, 0.3, 0)
	await frames(2)
	mob.take_damage(40.0, me.global_position, me)
	check(mob.state == Monster.CHASE and mob.target == me and mob.health < mob.hp_max, "atacado, persegue quem lhe bateu")
	me.global_position = mob.home + Vector3(0, 0.3, 30)
	var back := false
	for i in 600:
		await physics_frame
		if mob.state == Monster.IDLE:
			back = true
			break
	check(back and float(mob.health) < float(mob.hp_max) - 30.0 and mob.global_position.distance_to(mob.home) < 3.0, "longe da trela, volta ao covil sem se curar")
	var hp_back: float = float(mob.health)
	for i in 60:
		await physics_frame
	check(float(mob.health) <= hp_back + 0.01, "antes de 10 s sem dano, a vida não volta")
	mob._last_hit = mob._clock - 10.5
	for i in 60:
		await physics_frame
	check(float(mob.health) > hp_back + 1.0 and float(mob.health) < float(mob.hp_max), "passados 10 s sem dano, a vida volta devagar")

	# Destruído: as moedas para quem deu o último golpe; renasce no covil.
	var coins0: int = int(me.kit.coins)
	mob.take_damage(9999.0, me.global_position, me)
	check(not bool(mob.alive) and int(me.kit.coins) > coins0 and mob.respawn_left > 30.0, "destruído: moedas para quem o destruiu")
	mob.respawn_left = 0.05
	await frames(10)
	check(bool(mob.alive) and mob.visible and mob.global_position.distance_to(mob.home) < 1.0, "renasce no covil")

	# As explosões também lhes acertam.
	var other = small.filter(func(m): return m.kind == "pistao")[0]
	var hp0: float = float(other.health)
	game.combat.explode(me, other.global_position + Vector3(0, 0.6, 0), 3.0, 1, "ability", 30.0, Color.RED, "", false)
	check(float(other.health) < hp0, "as explosões acertam nos monstros")

	# Os barões aparecem à hora; o ARAUTO dá a velocidade e a ultimate cheia.
	game.mobs._clock = float(BrawlMonsters.BOSS_AT["arauto"]) + 0.1
	await process_frame
	await process_frame
	var herald = game.mobs.bosses["arauto"]
	check(bool(herald.alive) and herald.visible, "o ARAUTO DA FORJA aparece à hora")
	var speed0: float = float(me.kit.speed_mult())
	herald.take_damage(99999.0, me.global_position, me)
	check(float(me.kit.buff("herald")) > 0.0 and float(me.kit.speed_mult()) > speed0 and float(me.kit.ult_charge) >= SiegePowers.ULTIMATE_FULL - 0.01, "o ARAUTO dá velocidade e a ultimate cheia a quem o derrota")

	# Sem inimigos à vista, um bot vai aos covis.
	var bot_robot = game.robots[3]
	var bot = game.bots.filter(func(b): return b.player == bot_robot)[0]
	var keep: Array = []
	for r in game.robots:
		if r != bot_robot:
			keep.append([r, r.alive])
			r.alive = false
	var camp = small.filter(func(m): return m.kind == "mola")[0]
	bot_robot.global_position = camp.home + Vector3(4, 0.3, 0)
	await frames(2)
	bot.target = null
	bot._decide()
	check(bot.target != null and bot.target.get("kit") == null, "sem inimigos à vista, o bot vai ao covil")
	for k in keep:
		k[0].alive = k[1]
	print("BRAWL_MONSTERS_RESULT failures=%d" % failures)
	game.queue_free()
	for i in 3:
		await process_frame
	await create_timer(0.3).timeout
	quit(failures)
