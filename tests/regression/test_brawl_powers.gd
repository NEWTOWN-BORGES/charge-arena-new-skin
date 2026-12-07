extends SceneTree
# As 15 abilidades do MATA-MATA (scripts/brawl/brawl_powers.gd), cada uma com o seu efeito:
# ARBUSTO esconde, ISCO atrai os bots, DOMADOR põe um bicho do teu lado, CHOQUE NO RIO fere quem está
# na água, RADAR revela quem está num arbusto, MARCA (+30% e +80 moedas), TROCA de lugar, BUMERANGUE
# (acerta à ida e à volta), ISCA de bichos, CAIXA-SURPRESA, BARRIL, PORTAL, ECO, DRONE e PROVOCAÇÃO;
# no MATA-MATA a loja e a escolha só têm estas 15, e os bots usam-nas numa partida sem erros.
const Brawl = preload("res://scripts/brawl/brawl.gd")
const BrawlMap = preload("res://scripts/brawl/brawl_map.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")
const SiegePick = preload("res://scripts/castle_siege/siege_pick.gd")
var failures := 0
var game
var me

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
	else:
		print("PASS: ", message)

func _initialize() -> void:
	call_deferred("run")

func wait(seconds: float) -> void:
	for i in int(seconds * 60.0):
		await physics_frame

func put(r, at: Vector3) -> void:
	r.global_position = at + Vector3(0, 0.3, 0)
	r.velocity = Vector3.ZERO

func face(at: Vector3) -> void:
	var to: Vector3 = at - me.global_position
	me.yaw = atan2(-to.x, -to.z)
	me.pitch = 0.0

## Lança `id` como quem joga (pela SiegeAbilities, com a mira de agora).
func cast(id: String) -> bool:
	return game.abilities.cast(me, id, game.abilities.aim_target(me, id))

## Um inimigo pronto a levar: vida cheia, sem escudo.
func foe(i: int, at: Vector3):
	var r = game.robots[i]
	if not bool(r.alive):
		r.respawn()
	r.shield = 0.0
	r.health = r.max_health()
	put(r, at)
	return r

## Uma direção (no chão) sem paredes até `reach` m.
func open_dir(reach: float) -> Vector3:
	for i in 16:
		var d := Vector3(cos(i * TAU / 16.0), 0, sin(i * TAU / 16.0))
		if game.combat.map_distance(me.eye(), d, reach) >= reach - 0.5:
			return d
	return Vector3(1, 0, 0)

## Um ponto num arbusto do mapa entre `lo` e `hi` m de `from`.
func bush_near(from: Vector3, lo: float, hi: float) -> Vector3:
	var rows: Array = BrawlMap.layout().get("bushes", [])
	for j in rows.size():
		for i in String(rows[j]).length():
			if String(rows[j])[i] != "B":
				continue
			var p := Vector3(-BrawlMap.HALF.x + (i + 0.5) * BrawlMap.TILE, 0.0, -BrawlMap.HALF.y + (j + 0.5) * BrawlMap.TILE)
			var d: float = Vector2(p.x - from.x, p.z - from.z).length()
			if d > lo and d < hi:
				return p
	return Vector3.INF

func run() -> void:
	root.size = Vector2i(1600, 720)
	game = Brawl.new()
	game.intro = false
	root.add_child(game)
	var t0 := Time.get_ticks_msec()
	while (game.pad == null or game.mobs == null or game.powers == null) and Time.get_ticks_msec() - t0 < 120000:
		await process_frame
	for i in 240:
		if NavigationServer3D.map_get_iteration_id(game.nav.map) > 1:
			break
		await physics_frame
	for b in game.bots:
		b.active = false
	me = game.player
	me.shield = 999.0
	var home: Vector3 = game.spawn_points[0]
	var far: Vector3 = Vector3(-home.x, 0, -home.z)
	for i in game.robots.size():
		if game.robots[i] != me:
			put(game.robots[i], far + Vector3(i % 3, 0, i / 3) * 2.0)
	put(me, home)
	await wait(0.2)
	var P = game.powers
	var dir: Vector3 = open_dir(16.0)
	var base: Vector3 = me.global_position

	# Só as 15 no MATA-MATA: no kit, na loja e na escolha.
	var kit_ok: bool = SiegePowers.BRAWL.has(String(me.kit.slots[0])) and SiegePowers.BRAWL.has(String(me.kit.slots[1]))
	check(kit_ok and game.shop._tab_ids() == SiegePowers.brawl_list() and SiegePowers.BRAWL.size() == 15, "no MATA-MATA o kit e a loja só têm as 15 abilidades de lá")
	var pick = SiegePick.new()
	pick.brawl = true
	root.add_child(pick)
	await process_frame
	check(pick._ability_list() == SiegePowers.BRAWL and pick.picks == SiegePowers.BRAWL_STARTER, "a escolha do MATA-MATA mostra as 15 e começa com as duas iniciais")
	pick.queue_free()
	var all_icons := true
	for id in SiegePowers.BRAWL:
		all_icons = all_icons and ResourceLoader.exists(SiegePowers.icon_path(id)) and SiegePowers.info(id).has("name")
	check(all_icons, "as 15 têm nome, descrição e ícone")

	# ARBUSTO: quem lá está fica escondido de quem está a mais de 4 m.
	var viewer = foe(1, base + dir * 7.0)
	game._shots[me] = [int(me.weapon.shots), 0.0]
	check(cast("arbusto") and P.in_bush(me.global_position) and game.hidden_from(viewer, me), "ARBUSTO: quem está lá dentro fica escondido")
	for b in P.bushes:
		b.until = 0.0
	await wait(0.1)
	put(viewer, far)

	# ISCO: uma cópia corre e um bot que a vê ataca-a. (Sem os iscos que um bot tenha lançado antes de
	# os bots pararem: numa máquina lenta, a espera pela navmesh dá-lhes tempo para isso.)
	for old in P.decoys.duplicate():
		P._pop_decoy(old)
	face(base + dir)
	check(cast("isco") and P.decoys.size() == 1, "ISCO: a cópia holográfica sai a correr")
	await wait(1.0)
	var decoy = P.decoys[0] if not P.decoys.is_empty() else null
	var hunter = game.robots[2]
	var hunter_bot = game.bots.filter(func(x): return x.player == hunter)[0]
	if decoy != null:
		foe(2, decoy.global_position + dir * 5.0)
		put(me, far + Vector3(0, 0, 8))
		await wait(0.1)
	check(decoy != null and hunter_bot._spot_enemy() == decoy, "ISCO: um bot que o vê escolhe-o como alvo")
	if decoy != null:
		decoy.take_damage(999.0, decoy.global_position, hunter)
	check(P.decoys.is_empty(), "ISCO: rebenta com o dano")
	put(hunter, far)
	put(me, base)
	await wait(0.1)

	# DOMADOR: o bicho pequeno mais perto passa a ser teu e ataca os teus inimigos.
	var mob = game.monsters.filter(func(m): return not m.boss and bool(m.alive))[0]
	put(mob, base + dir * 3.0)
	mob.state = 1
	await wait(0.1)
	check(cast("domador") and mob.tamer == me and int(mob.team) == int(me.team), "DOMADOR: o bicho passa a ser da tua equipa")
	var prey = foe(3, base + dir * 5.0)
	var hunted := false
	for i in 120:
		await physics_frame
		if mob.target == prey:
			hunted = true
			break
	check(hunted, "DOMADOR: o bicho domado vai atrás dos teus inimigos")
	mob.untame()
	put(prey, far)

	# CHOQUE NO RIO: quem está na água leva dano e anda mais devagar.
	var wet = foe(3, Vector3(16, 0, 16))
	await wait(0.6)
	var in_water: bool = wet.global_position.y < -0.22
	var hp0: float = float(wet.health)
	cast("choque_rio")
	await wait(0.8)
	check(in_water and float(wet.health) < hp0 and float(wet.kit.buff("choque")) > 0.0, "CHOQUE NO RIO: quem está na água leva dano e fica lento")
	put(wet, far)

	# RADAR: quem está num arbusto passa a ver-se.
	var spot: Vector3 = bush_near(base, 6.0, 12.0)
	if not spot.is_finite():
		spot = bush_near(base, 6.0, 22.0)
	var hider = foe(4, spot if spot.is_finite() else far)
	game._shots[hider] = [int(hider.weapon.shots), 0.0]
	await wait(0.1)
	var was_hidden: bool = spot.is_finite() and game.hidden_from(me, hider)
	cast("radar")
	check(was_hidden and not game.hidden_from(me, hider), "RADAR: revela quem está escondido num arbusto")
	put(hider, far)

	# MARCA: o marcado leva +30% e, destruído, dá +80 moedas a quem marcou.
	var prey2 = foe(5, base + dir * 8.0)
	face(prey2.global_position)
	check(cast("marca") and P.marks.has(prey2) and float(prey2.kit.buff("marca")) > 0.0, "MARCA: o inimigo na linha fica marcado")
	var hp1: float = float(prey2.health)
	game.combat.strike_robot(me, prey2, 10.0, me.global_position)
	check(absf((hp1 - float(prey2.health)) - 13.0) < 0.6, "MARCA: o marcado leva mais 30% de dano")
	var coins0: int = int(me.kit.coins)
	prey2.take_damage(9999.0, me.global_position, me)
	await wait(0.1)
	check(int(me.kit.coins) - coins0 >= 180, "MARCA: destruído marcado, +80 moedas (além do abate)")
	await wait(0.1)

	# TROCA: trocas de lugar com o primeiro inimigo na linha.
	put(me, base)
	var other = foe(6, base + dir * 9.0)
	face(other.global_position)
	await wait(0.1)
	var mine_before: Vector3 = me.global_position
	var his_before: Vector3 = other.global_position
	cast("troca")
	await wait(0.15)
	check(Vector2(me.global_position.x - his_before.x, me.global_position.z - his_before.z).length() < 1.0 and Vector2(other.global_position.x - mine_before.x, other.global_position.z - mine_before.z).length() < 1.0, "TROCA: trocam de lugar")
	put(other, far)
	put(me, base)
	await wait(0.1)

	# BUMERANGUE: acerta à ida e à volta.
	var target = foe(6, base + dir * 6.0)
	face(target.global_position)
	var hp2: float = float(target.health)
	cast("bumerangue")
	await wait(2.0)
	check(hp2 - float(target.health) >= 40.0, "BUMERANGUE: acerta à ida e à volta (%d de dano)" % int(hp2 - float(target.health)))
	put(target, far)

	# ISCA: os bichos perto da isca atacam o robô mais perto dela.
	var mob2 = game.monsters.filter(func(m): return not m.boss and bool(m.alive) and m != mob)[0]
	var bait_victim = foe(7, base + dir * 7.0)
	put(mob2, base + dir * 10.0)
	await wait(0.1)
	var t_bait: Dictionary = game.abilities.aim_target(me, "isca")
	t_bait.point = bait_victim.global_position + dir * 1.0
	check(game.abilities.cast(me, "isca", t_bait) and mob2.target == bait_victim and float(mob2.lure_left) > 0.0, "ISCA: os bichos atacam o robô mais perto da isca")
	put(bait_victim, far)
	put(mob2, mob2.home)

	# CAIXA-SURPRESA: rebenta no primeiro inimigo que lhe toca.
	var t_trap: Dictionary = game.abilities.aim_target(me, "surpresa")
	t_trap.point = base + dir * 5.0
	var spots0: int = game.heal_spots.spots.size()
	game.abilities.cast(me, "surpresa", t_trap)
	var walker = foe(8, base + dir * 5.0)
	var hp3: float = float(walker.health)
	await wait(0.3)
	check(game.heal_spots.spots.size() == spots0 and float(walker.health) < hp3, "CAIXA-SURPRESA: rebenta no inimigo que lhe toca")
	put(walker, far)

	# BARRIL: rebenta quando lhe acertam e fere quem está perto.
	var t_barrel: Dictionary = game.abilities.aim_target(me, "barril")
	t_barrel.point = base + dir * 6.0
	var barrels0: int = P._barrels.size()
	game.abilities.cast(me, "barril", t_barrel)
	var barrel = null
	for b in P._barrels:
		if b.owner_robot == me:
			barrel = b
	var placed: bool = barrel != null and P._barrels.size() == barrels0 + 1
	var near_barrel = foe(9, base + dir * 7.5)
	await physics_frame
	var hp4: float = float(near_barrel.health)
	if barrel != null:
		barrel.take_damage(5.0, me.global_position, me)
	await wait(0.1)
	check(placed and P._barrels.size() == barrels0 and float(near_barrel.health) < hp4, "BARRIL: rebenta com um tiro e fere quem está perto")
	put(near_barrel, far)

	# PORTAL: quem entra num sai no outro.
	put(me, base)
	face(base + dir)
	await wait(0.1)
	var portals0: int = P._portals.size()
	check(cast("portal") and P._portals.size() == portals0 + 1, "PORTAL: abre dois portais")
	var gate: Dictionary = P._portals.back() if not P._portals.is_empty() else {}
	put(me, base - dir * 4.0)
	var traveller = foe(1, gate.get("a", base))
	await wait(0.3)
	check(not gate.is_empty() and Vector2(traveller.global_position.x - gate.b.x, traveller.global_position.z - gate.b.z).length() < 3.0, "PORTAL: quem entra num sai no outro")
	put(traveller, far)
	for g in P._portals:
		g.until = 0.0

	# ECO: 3 s depois voltas ao sítio e recuperas parte do dano.
	put(me, base)
	await wait(0.1)
	me.shield = 0.0
	me.health = me.max_health()
	var echo_at: Vector3 = me.global_position
	cast("eco")
	put(me, base + dir * 8.0)
	me.take_damage(40.0, me.global_position, game.robots[2])
	var hp_hit: float = float(me.health)
	await wait(3.3)
	check(Vector2(me.global_position.x - echo_at.x, me.global_position.z - echo_at.z).length() < 1.5 and float(me.health) > hp_hit + 10.0, "ECO: volta ao sítio e recupera parte do dano")
	me.shield = 999.0

	# DRONE: voa até ao inimigo mais perto e rebenta.
	var droned = foe(2, base + dir * 8.0)
	var hp5: float = float(droned.health)
	check(cast("drone"), "DRONE: sai")
	await wait(2.5)
	check(float(droned.health) < hp5, "DRONE: rebenta no inimigo mais perto")
	put(droned, far)

	# PROVOCAÇÃO: os bots e os bichos perto atacam quem provoca, que leva menos dano.
	var taunted = foe(3, base + dir * 6.0)
	var taunted_bot = game.bots.filter(func(x): return x.player == taunted)[0]
	var mob3 = game.monsters.filter(func(m): return not m.boss and bool(m.alive) and m.tamer == null)[0]
	put(mob3, base - dir * 5.0)
	await wait(0.1)
	check(cast("provocar") and taunted_bot._taunted_by == me and mob3.target == me and float(me.kit.buff("provocar")) > 0.0, "PROVOCAÇÃO: bots e bichos perto vão atrás de quem provoca")
	put(taunted, far)
	put(mob3, mob3.home)

	# Os bots usam-nas numa partida (sem erros).
	for b in game.bots:
		b.casts = 0
		b.active = true
	for i in game.robots.size():
		var r = game.robots[i]
		if r != me:
			put(r, game.spawn_points[i % game.spawn_points.size()])
	Engine.time_scale = 3.0
	await create_timer(5.0).timeout
	Engine.time_scale = 1.0
	var casts := 0
	for b in game.bots:
		casts += int(b.casts)
	check(casts > 0, "os bots usam as abilidades do MATA-MATA (%d lançamentos)" % casts)

	print("BRAWL_POWERS_RESULT failures=%d" % failures)
	Engine.time_scale = 1.0
	game.queue_free()
	for i in 3:
		await process_frame
	await create_timer(0.3).timeout
	quit(failures)
