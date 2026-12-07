extends SceneTree
## Castle Siege: o tiro, a moeda, a loja, as abilidades e as ultimates. O tiro sai pela mira e
## tira um nível a um tijolo inimigo (10 de moeda, a número a subir); os tijolos da própria equipa
## não se partem; o abate dá 100; a loja abre ao nascer, compra com a moeda da partida e põe nos
## lugares do kit; cada abilidade e cada ultimate faz o que diz neste modo.
const Config = preload("res://scripts/castle_siege/siege_config.gd")
const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")
const FpsPlayer = preload("res://scripts/castle_siege/fps_player.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")

var failures := 0
var cs
var player
var kit
var red
var blue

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
	# Tempo de jogo (não de relógio): não depende de a máquina estar ocupada.
	for i in int(ceil(t * Engine.physics_ticks_per_second)):
		await physics_frame
	await process_frame

## O jogador a olhar para `target`, de `from` (no chão).
func aim(from: Vector3, target: Vector3) -> void:
	var flat := Vector3(target.x - from.x, 0, target.z - from.z)
	player.teleport(from, atan2(-flat.x, -flat.z))
	await frames(6)
	var eye: Vector3 = player.eye()
	player.pitch = atan2(target.y - eye.y, Vector2(target.x - eye.x, target.z - eye.z).length())
	await frames(6)

## O tijolo de pé de `field` mais perto de `point`.
func brick_near(field, point: Vector3) -> int:
	return field.nearest_alive(point)

func run() -> void:
	cs = CastleSiege.new()
	root.add_child(cs)
	player = cs.player
	kit = player.kit
	red = cs.castles[Config.TEAM_RED]
	blue = cs.castles[Config.TEAM_BLUE]
	cs.controls.process_mode = Node.PROCESS_MODE_DISABLED
	cs.abilities.windup = 0.05   # a preparação da ultimate (2 s no jogo) encurtada para o teste
	await frames(10)

	# A loja abre ao nascer, na base; a partida começa com as duas de base e 500 de moeda.
	check(cs.shop.is_open and cs.shop.buy_phase, "a loja abre ao nascer na base")
	check(kit.coins == SiegePowers.START_COINS and kit.slots == SiegePowers.STARTER, "começa com a moeda de início e as duas abilidades de base")
	check(kit.ultimate == SiegePowers.ultimate_for_skin(player.skin), "a ultimate é a do robô")
	cs.shop.close()
	check(not cs.shop.is_open, "a loja fecha")

	# O tiro: pela mira, tira um nível ao tijolo inimigo e dá 10 de moeda, com a número à vista.
	var front: Vector3 = red.front_point()
	var target: int = brick_near(red, front + Vector3(0, 1.35, -3.2))
	await aim(Vector3(front.x - 9.0, 0.1, red.positions[target].z), red.positions[target])
	var coins: int = kit.coins
	var lives: int = red.lives[target]
	var shot: Dictionary = player.weapon.fire()
	check(shot.field == red and int(shot.taken) == 1, "o tiro acerta no castelo inimigo e tira um nível")
	check(kit.coins == coins + 30, "cada tijolo partido dá 30 de moeda")
	check(red.lives[shot.brick] < Config.BRICK_LIVES or shot.brick != target or red.lives[target] == lives - 1, "o tijolo encolhe")
	var popup := false
	for label in cs.combat._popups:
		popup = popup or (label.visible and label.text == "+30")
	check(popup, "a moeda ganha sobe de onde se partiu o tijolo (+30)")
	var shot_sound: String = "shot_%d_" % preload("res://scripts/progression/skins.gd").base_of(player.skin)
	check(cs.audio.played.any(func(n): return String(n).begins_with(shot_sound)) and cs.audio.played.any(func(n): return String(n).begins_with("cs_punch_")), "o tiro tem o som do robô (com o murro grave por baixo)")
	check(float(player.gait.kick) > 0.05, "o cano recua no tiro")
	# Manter o gatilho dispara a eito.
	var before_shots: int = player.weapon.shots
	player.intent.fire_held = true
	await seconds(1.05)
	player.intent.fire_held = false
	var fired: int = player.weapon.shots - before_shots
	check(fired >= 3 and fired <= 6, "manter o gatilho dispara ~4 tiros por segundo (%d)" % fired)

	# Os tijolos da própria equipa travam o tiro mas não se partem.
	var own: int = brick_near(blue, blue.front_point() + Vector3(0, 1.35, 3.2))
	await aim(blue.front_point() + Vector3(8.0, 0.1, blue.positions[own].z - blue.front_point().z), blue.positions[own])
	coins = kit.coins
	var blue_alive: int = blue.alive_count
	shot = player.weapon.fire()
	check(shot.field == blue and blue.lives[shot.brick] == Config.BRICK_LIVES and blue.alive_count == blue_alive and kit.coins == coins, "o tiro nos tijolos da própria equipa não parte nada")

	# A loja: compra com a moeda da partida, vai para o lugar escolhido; sem moeda, não.
	cs.shop.open()
	var ids: Array = SiegePowers.shop_list()
	var o: Vector2 = cs.shop._sheet().position
	check(ids.has("rapid") and ids.has("blast") and ids.has("ariete") and not ids.has("weld") and not ids.has("ghost"), "a loja oferece os poderes adaptados funcionais")
	var k: int = ids.find("ariete")
	cs.shop.tap(cs.shop.to_screen(cs.shop._card_rect(o, k).get_center()))
	check(cs.shop.selected == "ariete", "tocar numa abilidade mostra-a")
	coins = kit.coins
	cs.shop.tap(cs.shop.to_screen(cs.shop._buy_rect(cs.shop._info_rect(cs.shop._sheet())).get_center()))
	check(kit.owned.has("ariete") and kit.slots[0] == "ariete" and kit.coins == coins - SiegePowers.price("ariete"), "COMPRAR gasta a moeda e põe no LUGAR 1")
	kit.coins = 100
	coins = kit.coins
	check(not cs.shop.buy("jato") and kit.coins == coins and not kit.owned.has("jato"), "sem moeda que chegue, não compra")
	check(kit.equip(1, "ariete") and kit.slots == [SiegePowers.STARTER[1], "ariete"], "pôr no outro lugar troca as duas")
	check(not cs.shop.buy("stun") and not kit.owned.has("stun"), "as que precisam de bots ainda não se vendem")
	cs.shop.close()

	# Um abate dá 100 de moeda (e carga da ultimate).
	var enemy = FpsPlayer.new()
	cs.add_child(enemy)
	enemy.setup(cs, Config.TEAM_RED, 1, Config.COLOR_RED)
	enemy.is_local = false
	enemy.camera.current = false
	player.camera.current = true
	cs.combat.robots.append(enemy)
	enemy.teleport(Vector3(-16, 0.1, 0), 0.0)
	await frames(4)
	await aim(Vector3(-22, 0.1, 0), enemy.global_position + Vector3(0, 1.0, 0))
	shot = player.weapon.fire()
	check(shot.robot == enemy and is_equal_approx(enemy.health, Config.MAX_HEALTH - Config.SHOT_DAMAGE), "o tiro tira 12 de vida a um robô inimigo")
	coins = kit.coins
	var charge: float = kit.ult_charge
	enemy.take_damage(500.0, player.global_position, player)
	check(not enemy.alive and kit.kills == 1 and kit.coins == coins + SiegePowers.COINS_PER_KILL, "o abate dá 100 de moeda")
	check(kit.ult_charge > charge, "o abate carrega a ultimate")
	cs.combat.robots.erase(enemy)
	enemy.queue_free()

	# ---------------------------------------------------------------- abilidades
	target = brick_near(red, front + Vector3(0, 1.35, -3.2))
	await aim(Vector3(front.x - 9.0, 0.1, red.positions[target].z), red.positions[target])
	for id in ["blast", "air", "sniper"]:
		var got: int = await use(id, 0.3)
		check(got > 0, "%s tira níveis ao castelo inimigo (+%d)" % [id, got])
	for id in ["rapid", "ghost", "magnet", "pierce", "ricochet"]:
		await use(id, 0.05)
		check(kit.buff(id) > 0.0, "%s fica ligada uns segundos" % id)
	kit.buffs.clear()
	kit.set_buff("rapid", 3.0)
	check(is_equal_approx(player.weapon.interval(), Config.SHOT_INTERVAL / 3.0), "METRALHA: cadência a triplicar")
	kit.buffs.clear()
	kit.set_buff("pierce", 6.0)
	target = brick_near(red, front + Vector3(0, 1.35, -3.2))
	await aim(Vector3(front.x - 9.0, 0.1, red.positions[target].z), red.positions[target])
	shot = player.weapon.fire()
	check(int(shot.taken) >= 2, "PERFURANTE: o tiro atravessa tijolos em fila (%d)" % int(shot.taken))
	kit.buffs.clear()
	for id in ["laser", "cluster", "mortar"]:
		target = brick_near(red, front + Vector3(0, 2.2, -3.2))
		await aim(Vector3(front.x - 9.0, 0.1, red.positions[target].z), red.positions[target])
		var got: int = await use(id, 2.2 if id != "laser" else 1.0)
		check(got > 0, "%s tira níveis ao castelo inimigo (+%d)" % [id, got])
	# Reconstrução e solda: no teu castelo.
	var gate_bricks: PackedInt32Array = blue.alive_within(blue.gate, 3.0)
	var broke: Array = []
	for i in gate_bricks:
		if broke.size() < 7 and blue.hit_levels(i, 3, "power") > 0:
			broke.append(i)
	player.teleport(Vector3(-20, 0.1, 0), -PI * 0.5)
	await frames(4)
	await use("rebuild", 1.0)
	var back := 0
	for i in broke:
		if blue.is_alive(i):
			back += 1
	check(back == broke.size() and broke.size() > 0, "RECONSTRUÇÃO: os tijolos partidos ao pé do portão voltam (%d)" % back)
	var touched: int = blue.nearest_alive(blue.gate + Vector3(0, 1.0, 0))
	blue.hit_levels(touched, 1, "power")
	var standing: int = blue.alive_count
	await use("weld", 0.1)
	check(blue.alive_count > standing, "SOLDA: com tijolos de uma vida, levanta os partidos do teu castelo")
	# Muralha: a muralha de aço do jogo levanta-se à frente, tapa e volta à terra.
	await use("walls", 0.5)
	check(cs.abilities.walls.size() == 1, "MURALHA: a muralha de aço do jogo à tua frente")
	var wall: Dictionary = cs.abilities.walls[0]
	check(is_equal_approx((wall.node as Node3D).scale.y, 1.0), "a muralha sobe da terra")
	var eye: Vector3 = player.eye()
	var cover: Dictionary = cs.combat.trace(null, eye + player.forward() * 4.5, -player.forward(), 4.4)
	check(cover.wall, "a muralha tapa os tiros que vêm da frente")
	wall.left = 0.05
	await seconds(0.8)
	check(cs.abilities.walls.is_empty() and not is_instance_valid(wall.node) and not is_instance_valid(wall.body), "a muralha volta à terra")
	check(cs.abilities.cast(player, "stun") == false, "as que precisam de bots não fazem nada")

	# ---------------------------------------------------------------- ultimates
	player.health = Config.MAX_HEALTH
	for id in ["sun_ray", "sun_beam", "meteors", "thunder", "volley", "b_forge", "b_charge", "surge"]:
		# Com tijolos de uma vida, cada ultimate começa com o castelo inteiro.
		# A ultimate anterior acaba (o raio solar ainda passa outra vez aos 0,75 s) e a câmara
		# volta à 1ª pessoa; só então se reconstrói o castelo e se aponta a seguinte.
		player.cast_view = 0.0
		await frames(60)
		for i in red.count():
			red.rebuild(i)
		await frames(2)
		target = brick_near(red, front + Vector3(0, 1.35, 0.0))
		await aim(Vector3(front.x - 12.0, 0.1, 0.0), red.positions[target])
		var wait: float = {"meteors": 3.6, "thunder": 4.4, "volley": 2.6, "b_forge": 1.0, "b_charge": 1.2, "surge": 0.1}.get(id, 0.3)
		var got: int = await ultimate(id, wait)
		if id == "surge":
			check(kit.buff("surge") > 0.0 and player.weapon.interval() < Config.SHOT_INTERVAL, "SOBRECARGA: a arma em sobrecarga")
			var lives_before: PackedInt32Array = red.lives.duplicate()
			shot = player.weapon.fire()
			var expected: int = mini(2, lives_before[shot.brick]) if shot.field == red and shot.brick >= 0 else -1
			check(expected > 0 and int(shot.taken) == expected, "SOBRECARGA: cada tiro tira 2 níveis (%d)" % int(shot.get("taken", 0)))
			kit.buffs.clear()
		else:
			check(got > 0, "%s tira níveis ao castelo inimigo (+%d)" % [id, got])
	# A singularidade varre o mapa e rebenta na fachada: a frente leva, o fundo não.
	var back_brick := -1
	for i in red.count():
		if red.is_alive(i) and red.depth(i) < 0.15:
			back_brick = i
			break
	var back_lives: int = red.lives[back_brick]
	var front_alive := 0
	for i in red.count():
		if red.is_alive(i) and red.depth(i) >= 0.8:
			front_alive += 1
	var got_s: int = await ultimate("singularity", 3.8)
	check(got_s >= front_alive * 10 * 0.9, "SINGULARIDADE: a onda final tira 1 nível à fachada inteira (+%d)" % got_s)
	check(red.lives[back_brick] == back_lives, "SINGULARIDADE: o fundo do castelo não leva")
	# Sentinelas: três, do lado inimigo, a disparar sozinhas.
	var got_t: int = await ultimate("sentries", 3.0)
	check(cs.abilities.sentries.size() == 3, "SENTINELAS: três metralhadoras")
	var enemy_side := true
	for s in cs.abilities.sentries:
		enemy_side = enemy_side and (s.node as Node3D).global_position.x > 5.0
	check(enemy_side, "as sentinelas caem do lado inimigo")
	check(got_t > 0, "as sentinelas disparam sozinhas contra o castelo inimigo (+%d)" % got_t)
	for s in cs.abilities.sentries:
		s.left = 0.05
	await seconds(0.5)
	check(cs.abilities.sentries.is_empty(), "as sentinelas acabam")
	# Couraça: todos os tijolos do teu castelo em cristal; o tiro normal não os parte.
	await ultimate("plating", 0.2)
	check(blue.armor_left > 0.0, "COURAÇA: o teu castelo fica envolvido em cristal")
	var armored: int = blue.nearest_alive(blue.front_point() + Vector3(0, 1.4, 3.2))
	check(blue.hit_levels(armored, 1, "shot") == 0 and blue.hit_levels(armored, 2, "power") == 1, "com a couraça, o tiro não parte e as abilidades tiram um nível a menos")
	blue.armor_left = 0.0
	# Florescer e pilhagem: o teu castelo cura-se e tapa os buracos com tijolos do inimigo.
	var holes: Array = []
	for i in blue.alive_within(blue.gate, 4.0):
		if holes.size() < 5 and blue.hit_levels(i, 3, "power") > 0:
			holes.append(i)
	player.health = 50.0
	player.teleport(Vector3(-20, 0.1, 0), -PI * 0.5)
	await frames(4)
	await ultimate("bloom", 1.0)
	var restored := 0
	for i in holes:
		if blue.is_alive(i):
			restored += 1
	check(restored == holes.size() and player.health >= 89.0, "FLORESCER: os buracos fecham-se e tu recuperas vida")
	holes.clear()
	for i in blue.alive_within(blue.gate, 4.0):
		if holes.size() < 5 and blue.hit_levels(i, 3, "power") > 0:
			holes.append(i)
	var red_alive: int = red.alive_count
	await ultimate("plunder", 3.5)
	restored = 0
	for i in holes:
		if blue.is_alive(i):
			restored += 1
	check(red.alive_count <= red_alive - 15 and restored == holes.size(), "PILHAGEM: tijolos do inimigo arrancados tapam os buracos do teu castelo")
	# A ultimate tem de carregar e depois espera.
	kit.ult_charge = 0.0
	kit.ult_wait = 0.0
	check(not kit.use_ultimate(), "sem carga, a ultimate não sai")
	kit.ult_charge = SiegePowers.ULTIMATE_FULL
	kit.ultimate = "plating"
	check(kit.use_ultimate() and kit.ult_wait > 0.0 and not kit.ult_ready(), "depois de usada, espera")

	# Lança-se como no Wild Rift: a mira mostra no chão onde vai cair (círculo, linha azul, leque).
	await seconds(0.3)
	target = brick_near(red, front + Vector3(0, 1.35, -3.2))
	await aim(Vector3(front.x - 9.0, 0.1, -3.2), red.positions[target])
	cs.aim.show_for("meteors")
	await frames(2)
	var t: Dictionary = cs.aim.current_target()
	var seen: Dictionary = cs.combat.trace(player, player.eye(), player.aim_dir(0.0), 80.0)
	check(cs.aim._circle.visible and String(t.shape) == "circle" and Vector2(t.point.x, t.point.z).distance_to(Vector2(seen.pos.x, seen.pos.z)) < 0.5,
		"meteoros: um círculo no chão onde a mira aponta")
	check(absf(cs.aim._circle.global_position.y - t.point.y) < 0.2, "o círculo fica assente no chão")
	cs.aim.show_for("sun_ray")
	await frames(2)
	check(cs.aim._line.visible and String(cs.aim.current_target().shape) == "line", "raio de sol: uma linha azul no chão")
	cs.aim.show_for("air")
	await frames(2)
	check(cs.aim._cone.visible, "LEQUE: um leque no chão")
	cs.aim.show_for("walls")
	await frames(2)
	check(cs.aim._wall.visible, "MURALHA: o contorno no chão")
	cs.aim.hide_aim()
	check(not cs.aim._circle.visible and not cs.aim._line.visible, "largar o botão apaga a mira")
	# O círculo não passa do alcance.
	player.pitch = 0.25
	cs.aim.show_for("mortar")
	await frames(2)
	t = cs.aim.current_target()
	check(Vector2(t.point.x - player.global_position.x, t.point.z - player.global_position.z).length() <= SiegePowers.cast("mortar").range + 0.01, "o círculo fica dentro do alcance")
	cs.aim.hide_aim()
	# Um robô inimigo dentro do círculo também leva.
	var foe = FpsPlayer.new()
	cs.add_child(foe)
	foe.setup(cs, Config.TEAM_RED, 2, Config.COLOR_RED)
	foe.is_local = false
	foe.camera.current = false
	player.camera.current = true
	cs.combat.robots.append(foe)
	foe.teleport(Vector3(-8.0, 0.1, 0.0), 0.0)
	await frames(4)
	var circle := {"id": "mortar", "shape": "circle", "point": Vector3(-8.0, 0.0, 0.0), "radius": 2.0, "range": 45.0, "aim": Vector3.FORWARD, "dir": Vector3.FORWARD, "origin": player.global_position}
	kit.owned.append("mortar") if not kit.owned.has("mortar") else null
	kit.equip(0, "mortar")
	kit.cooldown[0] = 0.0
	kit.use(0, circle)
	await seconds(1.5)
	check(foe.health < Config.MAX_HEALTH, "MORTEIRO: o robô inimigo no círculo leva dano (%d)" % int(foe.health))
	cs.combat.robots.erase(foe)
	foe.queue_free()

	print("CASTLE SIEGE COMBATE OK: moeda ", kit.coins, " (ganhou ", kit.earned, "), níveis ", kit.levels, ", tijolos vermelhos de pé ", red.alive_count, "/", red.count())
	cs.queue_free()
	await frames(3)
	quit(failures)

## Usa a abilidade `id` (já comprada) e diz quanta moeda deu em `wait` segundos.
func use(id: String, wait: float) -> int:
	if not kit.owned.has(id):
		kit.owned.append(id)
	kit.equip(0, id)
	kit.cooldown[0] = 0.0
	var before: int = kit.earned
	var ok: bool = kit.use(0)
	if not ok:
		check(false, "%s: a abilidade sai" % id)
	await seconds(wait)
	return kit.earned - before

## Usa a ultimate `id` (carregada) e diz quanta moeda deu em `wait` segundos.
func ultimate(id: String, wait: float) -> int:
	kit.ultimate = id
	kit.ult_charge = SiegePowers.ULTIMATE_FULL
	kit.ult_wait = 0.0
	var before: int = kit.earned
	var ok: bool = kit.use_ultimate()
	if not ok:
		check(false, "%s: a ultimate sai" % id)
	await seconds(wait)
	return kit.earned - before
