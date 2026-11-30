extends SceneTree
## Castle Siege: o arsenal e o ritmo de shooter. As armas da loja (rajada de três, caçadeira de
## oito chumbos, lança-granadas, railgun que atravessa tijolos), o equipamento (granada, mina,
## armadilha de choque, com cargas que voltam), as cartas de melhoria (aparecem com a moeda
## ganha e mudam o dano, a vida, a velocidade, o renascer), as abilidades próprias do modo
## (gancho, jato, aríete, bolha, trampolim) e os avisos de abate (DUPLO) com a lista de abates.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")
const SiegeArsenal = preload("res://scripts/castle_siege/siege_arsenal.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")

var failures := 0
var cs
var player
var kit
var red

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

func seconds(t: float) -> void:
	for i in int(ceil(t * Engine.physics_ticks_per_second)):
		await physics_frame
	await process_frame

func aim(from: Vector3, target: Vector3) -> void:
	var flat := Vector3(target.x - from.x, 0, target.z - from.z)
	player.teleport(from, atan2(-flat.x, -flat.z))
	await frames(6)
	var eye: Vector3 = player.eye()
	player.pitch = atan2(target.y - eye.y, Vector2(target.x - eye.x, target.z - eye.z).length())
	await frames(6)

func lives_lost(field) -> int:
	var lost := 0
	for i in field.count():
		lost += Config.BRICK_LIVES - int(field.lives[i])
	return lost

## Diante da frente do castelo vermelho, a apontar a um tijolo a meia altura.
func face_red(dist: float, dz: float = 0.0) -> void:
	var front: Vector3 = red.front_point()
	var target: int = red.nearest_alive(front + Vector3(0, 1.35, dz))
	await aim(Vector3(front.x - dist, 0.1, red.positions[target].z), red.positions[target])

func run() -> void:
	seed(424242)
	cs = CastleSiege.new()
	cs.team_size = 2
	cs.open_shop_at_start = false
	root.add_child(cs)
	player = cs.player
	kit = player.kit
	red = cs.castles[Config.TEAM_RED]
	cs.controls.process_mode = Node.PROCESS_MODE_DISABLED
	for b in cs.bots:
		b.active = false
	await frames(10)
	var enemies: Array = cs.robots.filter(func(r): return int(r.team) == Config.TEAM_RED)

	# ---------------- armas
	kit.coins = 20000
	check(kit.weapon == "canhao", "começa com o canhão")
	check(kit.buy_weapon("rajada") and kit.weapon == "rajada" and kit.weapons.has("rajada"), "compra o fuzil de rajada (fica na mão)")
	await face_red(10.0)
	var shots0: int = player.weapon.shots
	var lost0: int = lives_lost(red)
	player.weapon.fire()
	await seconds(0.3)
	check(player.weapon.shots - shots0 == 3, "a rajada sai em três tiros (%d)" % (player.weapon.shots - shots0))
	check(lives_lost(red) - lost0 >= 2, "a rajada parte vários tijolos (%d)" % (lives_lost(red) - lost0))
	check(kit.buy_weapon("cacadeira") and kit.weapon == "cacadeira", "compra a caçadeira")
	await face_red(7.0, 2.0)
	shots0 = player.weapon.shots
	lost0 = lives_lost(red)
	player.weapon.fire()
	check(player.weapon.shots - shots0 == 8, "a caçadeira dispara oito chumbos (%d)" % (player.weapon.shots - shots0))
	check(lives_lost(red) - lost0 >= 3, "os chumbos abrem uma cratera (%d níveis)" % (lives_lost(red) - lost0))
	check(kit.buy_weapon("railgun"), "compra a railgun")
	await face_red(12.0, -2.0)
	var shot: Dictionary = player.weapon.fire()
	check(int(shot.get("taken", 0)) >= 4, "a railgun atravessa vários tijolos em fila (%d níveis)" % int(shot.get("taken", 0)))
	check(kit.buy_weapon("granadas"), "compra o lança-granadas")
	await face_red(7.0, 4.0)
	lost0 = lives_lost(red)
	player.weapon.fire()
	check(cs.gear.items.size() >= 1, "o lança-granadas lança uma granada em arco")
	await seconds(1.5)
	check(lives_lost(red) - lost0 >= 3, "a granada rebenta no castelo e parte tijolos à volta (%d)" % (lives_lost(red) - lost0))
	check(kit.equip_weapon("canhao") and kit.weapon == "canhao", "volta-se a pegar no canhão (as compradas ficam tuas)")

	# ---------------- equipamento
	check(kit.gear == "granada" and kit.gear_charges == kit.gear_max(), "começa com granadas (cargas cheias)")
	await face_red(6.0, -4.0)
	lost0 = lives_lost(red)
	cs.gear.boomed.connect(func(_id, pos) -> void: print("granada rebentou em ", pos, " (frente ", red.front_point(), ")"))
	check(kit.use_gear({}), "atira uma granada")
	check(kit.gear_charges == kit.gear_max() - 1, "gasta uma carga")
	await seconds(2.2)
	check(lives_lost(red) - lost0 >= 2, "a granada ressalta e rebenta, a partir tijolos (%d)" % (lives_lost(red) - lost0))
	await seconds(SiegeArsenal.gear("granada").recharge + 0.3)
	check(kit.gear_charges == kit.gear_max(), "a carga volta com o tempo")
	# A mina: rebenta quando um inimigo passa por cima.
	check(kit.buy_gear("mina") and kit.gear == "mina", "troca para as minas")
	var victim = enemies[0]
	var spot := Vector3(0.0, 0.1, 8.0)
	player.teleport(spot, 0.0)
	victim.teleport(spot + Vector3(0, 0, -12.0), 0.0)
	await frames(6)
	check(kit.use_gear({"point": spot + Vector3(0, 0, -4.0)}), "põe uma mina no chão")
	await seconds(1.2)
	victim.shield = 0.0
	var hp: float = victim.health
	victim.teleport(spot + Vector3(0, 0, -4.0), 0.0)
	await seconds(0.3)
	check(float(victim.health) < hp or not bool(victim.alive), "a mina rebenta quando o inimigo lhe passa por cima (%.0f → %.0f)" % [hp, float(victim.health)])
	# A armadilha de choque: atordoa.
	await seconds(Config.RESPAWN_TIME + 0.5)
	check(kit.buy_gear("choque") and kit.gear == "choque", "troca para as armadilhas de choque")
	var other = enemies[1]
	other.shield = 0.0
	player.teleport(spot + Vector3(6, 0, 0), 0.0)
	await frames(4)
	check(kit.use_gear({"point": spot + Vector3(6, 0, -5.0)}), "põe uma armadilha")
	await seconds(1.2)
	other.teleport(spot + Vector3(6, 0, -5.0), 0.0)
	await seconds(0.3)
	check(float(other.stunned) > 0.5, "a armadilha atordoa quem a pisa (%.1f s)" % float(other.stunned))

	# ---------------- cartas de melhoria
	kit.cards.clear()
	kit.card_offer = []
	kit.card_steps = 0
	kit._pending_cards = 0
	kit.earned = 0
	kit.earn(SiegeArsenal.CARD_STEPS[0] + 10)
	check(kit.card_offer.size() == 3, "com a moeda ganha aparecem três cartas à escolha")
	kit.card_offer = ["dano", "vida", "veloz"]
	check(kit.pick_card("dano") and is_equal_approx(kit.damage_mult(), 1.2), "a carta MAIS DANO dá +20% de dano")
	kit.card_offer = ["vida", "renascer", "veloz"]
	kit.pick_card("vida")
	check(is_equal_approx(player.max_health(), Config.MAX_HEALTH + 30.0), "a BLINDAGEM dá +30 de vida máxima")
	kit.card_offer = ["renascer", "veloz", "ouro"]
	kit.pick_card("renascer")
	check(is_equal_approx(kit.respawn_time(), Config.RESPAWN_TIME - 1.0), "RENASCER RÁPIDO tira 1 s ao renascer")
	kit.card_offer = ["veloz", "ouro", "mira"]
	kit.pick_card("veloz")
	check(kit.speed_mult() > 1.1, "o TURBO dá mais velocidade")

	# ---------------- abilidades próprias
	for id in ["gancho", "jato", "ariete", "bolha", "trampolim"]:
		check(SiegePowers.is_ready(id) and SiegePowers.shop_list().has(id) and SiegePowers.info(id).has("name"), "a abilidade %s está na loja" % id)
	# O gancho puxa-te até à parede para onde apontas.
	await face_red(20.0, 6.0)
	var before: Vector3 = player.global_position
	var ok_hook: bool = cs.abilities.cast(player, "gancho", {})
	await seconds(0.8)
	check(ok_hook and player.global_position.distance_to(before) > 6.0, "o GANCHO puxa o robô até à parede (%.1f m)" % player.global_position.distance_to(before))
	# Apontado a um inimigo, mesmo um pouco ao lado e com o castelo atrás, o gancho apanha-o a ele
	# e puxa-o até à tua frente (não te leva para a muralha); de longe também chega ao pé de ti.
	await seconds(0.6)
	var prey = enemies[0] if bool(enemies[0].alive) else enemies[1]
	# (perto: a 16 m da frente do castelo vermelho, a única faixa sem coberturas até lá; longe: a
	# 31 m, no campo aberto do lado azul)
	var brick: int = red.nearest_alive(red.front_point() + Vector3(0, 1.35, 1.0))
	var lanes := [[Vector3(red.front_point().x - 16.0, 0.1, red.positions[brick].z), red.positions[brick], 10.0, 1.0],
		[Vector3(-36.0, 0.1, -24.0), Vector3(-36.0, 1.5, 10.0), 31.0, 0.8]]
	for lane in lanes:
		await aim(lane[0], lane[1])
		var far: float = lane[2]
		var me: Vector3 = player.global_position
		var line: Vector3 = Vector3(player.aim_dir(0.0).x, 0.0, player.aim_dir(0.0).z).normalized()
		var side := Vector3(-line.z, 0.0, line.x)
		prey.shield = 0.0
		prey.teleport(me + line * far + side * float(lane[3]), 0.0)
		await frames(4)
		var aim_t: Dictionary = cs.abilities.aim_target(player, "gancho")
		check((aim_t.point as Vector3).distance_to(prey.global_position + Vector3(0, 1.0, 0)) < 0.5, "a mira do GANCHO acaba no inimigo a %.0f m (e não no que está atrás)" % far)
		var ok_grab: bool = cs.abilities.cast(player, "gancho", aim_t)
		await seconds(2.4)
		var gap: float = prey.global_position.distance_to(player.global_position)
		check(ok_grab and gap < 5.0, "o GANCHO apanha o inimigo a %.0f m, %.1f m ao lado da mira, e puxa-o até ti (fica a %.1f m)" % [far, float(lane[3]), gap])
		check(player.global_position.distance_to(me) < 1.5, "e não te leva para trás dele (andaste %.1f m)" % player.global_position.distance_to(me))
	# O jato sobe.
	var open_field := Vector3(-33.0, 0.1, 0.0)   # campo aberto (sem tetos por cima)
	player.teleport(open_field, 0.0)
	await frames(8)
	var y0: float = player.global_position.y
	cs.abilities.cast(player, "jato", {})
	await seconds(1.2)
	check(player.global_position.y > y0 + 2.5, "o JATO levanta o robô (%.1f m)" % (player.global_position.y - y0))
	await seconds(2.5)
	# O aríete investe em frente e parte tijolos.
	await face_red(10.0, -6.0)
	lost0 = lives_lost(red)
	before = player.global_position
	cs.abilities.cast(player, "ariete", cs.abilities.aim_target(player, "ariete"))
	await seconds(0.8)
	check(player.global_position.distance_to(before) > 4.0, "o ARIETE atira o robô em frente (%.1f m)" % player.global_position.distance_to(before))
	check(lives_lost(red) - lost0 >= 2, "o ARIETE parte tijolos no caminho (%d)" % (lives_lost(red) - lost0))
	# A bolha aguenta dano.
	await seconds(1.0)
	player.shield = 0.0
	player.health = player.max_health()
	cs.abilities.cast(player, "bolha", {})
	player.take_damage(50.0, player.global_position + Vector3(2, 1, 0), enemies[0])
	check(is_equal_approx(float(player.health), player.max_health()), "a BOLHA aguenta o dano")
	# O trampolim atira quem o pisa.
	player.teleport(open_field + Vector3(0, 0, -3.0), 0.0)
	await frames(8)
	var pad_at: Vector3 = player.global_position + Vector3(0, 0, -4.0)
	cs.abilities.cast(player, "trampolim", {"point": pad_at})
	player.teleport(pad_at + Vector3(0, 0.05, 0), 0.0)
	var top: float = player.global_position.y
	for i in 40:
		await physics_frame
		top = maxf(top, player.global_position.y)
	check(top > pad_at.y + 3.0, "o TRAMPOLIM atira o robô ao ar (%.1f m)" % (top - pad_at.y))

	# ---------------- abates: a lista e o aviso
	cs.controls.process_mode = Node.PROCESS_MODE_INHERIT
	await seconds(Config.RESPAWN_TIME + 0.5)
	for r in enemies:
		r.shield = 0.0
		r.take_damage(999.0, r.global_position + Vector3(1, 1, 0), player)
	await frames(3)
	check(cs.controls._feed.size() >= 2 and String(cs.controls._feed[0].a) == "TU", "a lista de abates mostra quem destruiu quem")
	check(cs.controls._banner == "ABATE DUPLO!", "dois abates seguidos: ABATE DUPLO! (%s)" % cs.controls._banner)
	print("FAILURES: %d" % failures)
	quit(1 if failures > 0 else 0)
