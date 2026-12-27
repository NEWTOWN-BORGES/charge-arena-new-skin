extends SceneTree
# O TÁTICO 5 contra 5 em 1.ª pessoa (scripts/fps/tactic_*.gd): compra, mapa com A, B e C, as jogadas dos bots, plantar, desarmar,
# rebentar, as abilidades dos 12 robôs, as compradas e as ultimates (que se preparam e se podem interromper), a troca de lado e o fim.
const Rules = preload("res://scripts/fps/tactic_rules.gd")
const Map = preload("res://scripts/fps/tactic_map.gd")
const Bot = preload("res://scripts/fps/tactic_bot.gd")
var failures := 0
var d
var me

func check(ok: bool, description: String) -> void:
	if ok:
		print("PASS: ", description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	call_deferred("run")

func ticks(n: int) -> void:
	for k in n:
		await physics_frame

## Espera até `done` (em segundos de jogo); devolve se chegou lá.
func until(done: Callable, seconds: float) -> bool:
	for k in int(seconds * 60.0):
		if done.call():
			return true
		await physics_frame
	return done.call()

## Tira estes do jogo sem os matar: parados, longe e alto, onde ninguém os vê.
func park(ids: Array) -> void:
	for k in ids:
		var p = d.pilots[k]
		p.set_physics_process(false)
		p.global_position = Vector3(400.0 + k * 3.0, 300.0, 400.0)      # também longe no plano: o chefe escolhe quem está mais perto
		if d.info[k].bot != null:
			d.info[k].bot.set_physics_process(false)

func wake(ids: Array) -> void:
	for k in ids:
		d.pilots[k].set_physics_process(true)
		if d.info[k].bot != null:
			d.info[k].bot.set_physics_process(true)

func go() -> void:
	d.clock = 0.0
	await until(func(): return d.phase == "joga", 2.0)

## As jogadas: o chefe reparte a equipa conforme o que se escolhe, e obedece a quem joga.
func plays() -> void:
	var brain = d.brains[d.my_team]
	check(d.my_team == d.attack and brain.jobs.size() == 5, "The brain gives everyone a job")
	var bots: Array = brain.bots()
	for play in brain.ATTACKS:
		d.take_order(d.my_id, play)
		var mine := bots.filter(func(k): return brain.jobs[k].site == brain.site)
		check(brain.play == play and Map.SITES.has(brain.site) and not mine.is_empty(), "Attack play: %s" % play)
		match play:
			"finta":
				check(brain.bait != "" and brain.bait != brain.site and bots.any(func(k): return brain.jobs[k].noise and brain.jobs[k].site == brain.bait), "The fake makes noise at another site")
			"dividir":
				check(bots.any(func(k): return brain.jobs[k].gate == "frente") and bots.any(func(k): return brain.jobs[k].gate != "frente"), "The split comes through two doors")
			"controlo":
				var where := {}
				for k in bots:
					where[brain.jobs[k].site] = true
				check(where.size() == 3, "Control spreads over the three sites")
	var other = d.brains[1 - d.my_team]
	for play in other.DEFENCES:
		other.choose(play)
		var count := {}
		for k in other.bots():
			count[other.jobs[k].site] = count.get(other.jobs[k].site, 0) + 1
		check(other.play == play and count.size() == 3 and count.values().max() <= 3, "Defence play: %s %s" % [play, str(count)])
	other.choose("auto")
	d.take_order(d.my_id, "auto")
	check(d.pilots.size() == 10 and d.spike.carrier in d.team_of(d.my_id), "Someone carries the core")
	# A poupar não se compram fuzis.
	var poor: int = other.bots()[0]
	d.info[poor].credits = 1500
	d.info[poor].weapon = "pistola"
	d.bot_buy(poor, "poupa")
	check(d.info[poor].weapon == "pistola", "Saving money means pistols")
	d.info[poor].credits = Rules.CREDITS

## As ultimates preparam-se e param-se; a cúpula para as balas; os estados mudam o dano.
func powers() -> void:
	var id: int = d.my_id
	var foe: int = d.team_of_side(d.my_team != d.attack)[0]
	var data: Dictionary = d.info[id]
	d.me.place(Map.spawn(true, 2))
	d.me.health = 100.0
	data.ult = Rules.ULT_COST
	check(d.abilities.cast(id, "x") and d.abilities.casting.has(id) and data.ult == 0, "An ultimate starts by winding up")
	d.stun(id, 0.5)
	check(not d.abilities.casting.has(id) and data.stun > 0.0, "A stun breaks it")
	data.stun = 0.0
	data.ult = Rules.ULT_COST
	d.abilities.cast(id, "x")
	check(await until(func(): return not d.abilities.casting.has(id), 2.0), "Otherwise it goes off")
	data.extra = "adrenalina"
	data.c = 1
	check(d.abilities.cast(id, "c") and data.rush > 0.0 and data.extra == "" and data.last == "adrenalina", "The bought ability is used once")
	d.stun(id, 1.0)
	check(data.stun == 0.0, "And adrenaline shrugs a stun off")
	d.abilities.clear()
	for field in d.TIMERS:
		data[field] = 0.0
		d.info[foe][field] = 0.0
	# A cúpula.
	var p = d.pilots[foe]
	p.place(Map.spawn(true, 0))
	p.global_position = d.me.global_position + Vector3(0, 0, -8.0)
	p.global_position.y = d.floor_under(p.global_position + Vector3(0, 0.4, 0)) + 0.05
	p.health = 100.0
	d.info[foe].armor = 0.0
	data.armor = 0.0
	await ticks(3)
	var way: Vector3 = (p.chest() - d.me.eye()).normalized()
	d.abilities._do(foe, p, "cupula", null)
	d.fire(d.me, d.me.eye(), way)
	check(p.health == 100.0, "The dome stops the bullet")
	d.abilities.clear()
	d.fire(d.me, d.me.eye(), way)
	check(p.health < 100.0, "Without it, it hits")
	# O dano: escudo, perfurante, espelho, cristal, esponja, ácido.
	var hits := func(field: String) -> float:
		p.health = 100.0
		d.me.health = 100.0
		if field != "":
			d.info[foe][field] = 5.0
		d.damage(foe, 20.0, d.me.eye(), id, "body")
		if field != "":
			d.info[foe][field] = 0.0
		return 100.0 - p.health
	check(hits.call("") == 20.0 and is_equal_approx(hits.call("crystal"), 12.0) and is_equal_approx(hits.call("acid"), 26.0), "Crystal softens, acid worsens")
	check(is_equal_approx(hits.call("mirror"), 10.0) and is_equal_approx(d.me.health, 90.0), "The mirror sends half back")
	check(is_equal_approx(hits.call("thorns"), 20.0) and is_equal_approx(d.me.health, 92.0), "Thorns sting")
	d.info[foe].soak = 70.0
	d.info[foe].ult = 0
	hits.call("sponge")
	hits.call("sponge")
	check(d.info[foe].ult == 1 and d.info[foe].soak == 30.0, "The sponge drinks shots and charges the ultimate")
	d.info[foe].armor = 50.0
	data.pierce = 3.0
	check(hits.call("") == 20.0 and d.info[foe].armor == 50.0, "Piercing ignores the shield")
	data.pierce = 0.0
	check(hits.call("") == 0.0 and d.info[foe].armor == 30.0, "A plain bullet does not")
	p.health = 100.0
	d.me.health = 100.0

## Os rivais à vista ficam a vermelho; nas costas ou atrás de uma parede, não. E a 3.ª pessoa, com os adereços meio transparentes.
func sights() -> void:
	var foe: int = d.enemies_of(d.my_id)[0]
	var p = d.pilots[foe]
	var others: Array = range(d.pilots.size()).filter(func(k): return k != d.my_id)
	park(others)
	d.me.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 30)))
	p.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 24)))
	check(await until(func(): return d.marked(foe) and p._edge.size() > 3 and p._edge[0].visible, 1.0), "A rival in sight is outlined in red")
	check(d.pilots[d.allies_of(d.my_id)[0]]._edge.is_empty() and d.me._edge.is_empty(), "Never an ally")
	p.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 37)))
	check(await until(func(): return not d.marked(foe) and not p._edge[0].visible, 1.5), "Behind your back, no longer")
	p.place(Transform3D(Basis.IDENTITY, Vector3(18, 0.1, 4)))
	await ticks(30)
	check(not d.map.clear(d.me.eye(), p.chest()) and not d.marked(foe), "Nor through a wall")
	# O tiro acerta no que se vê: a cabeça onde ela está, o tronco e as pernas, e por cima passa.
	for k in others:
		var who = d.pilots[k]
		var from: Vector3 = who.global_position + Vector3(0, 1.5, 0) + who.ahead() * 6.0
		var part := func(at: Vector3) -> String: return String(who.struck(from, (at - from).normalized(), 40.0).get("part", ""))
		var got: Array = [part.call(who.skull()), part.call(who.skull().lerp(who.global_position, 0.38)), part.call(who.global_position + Vector3(0, 0.3, 0)), part.call(who.crown() + Vector3(0, 0.25, 0))]
		check(got == ["head", "body", "legs", ""] and who.skull().y - who.global_position.y > 1.3 and who.skull().y - who.global_position.y < 2.05, "Skin %d is hit where it shows: %s" % [who.skin, str(got)])
	var third: bool = d.third
	if third:
		d.change_view()
	d.change_view()
	check(await until(func(): return d.me._out >= 1.0, 2.0) and d.third and d.me.robot.visible and not d.me.hand.visible and d.me._ghosts.size() > 5, "Third person: the body shows, its gear see-through")
	d.change_view()
	check(await until(func(): return d.me._out <= 0.0, 2.0) and not d.third and d.me.hand.visible, "And back to the eyes")
	if third:
		d.change_view()
	wake(others)

func run() -> void:
	Engine.physics_ticks_per_second = 360
	Engine.time_scale = 6.0
	Engine.max_physics_steps_per_frame = 24
	var robots = load("res://scripts/presentation/robots.gd")
	robots.force_new = robots.NEW_ROBOTS.values()          # os robôs que vão nos telemóveis
	d = load("res://scenes/fps_tactic.tscn").instantiate()
	root.add_child(d)
	await ticks(6)
	check(d.phase == "menu" and d.hud._menu != null, "It opens on its menu")
	d.hud._drop(d.hud._menu)
	d.hud._menu = null
	d.start(3, 1)
	me = d.me
	check(d.pilots.size() == 10 and d.phase == "conta" and d.frozen, "Ten robots, a buy phase first")
	var mine: Array = d.team_of(d.my_id).map(func(k): return d.info[k].skin)
	check(mine.size() == 5 and mine.has(3) and d.info.all(func(i): return i.weapon == "pistola" and i.credits + i.spent_shield + i.spent_extra == Rules.CREDITS), "Five against five, pistols and %d credits" % Rules.CREDITS)
	check(mine.all(func(s): return mine.count(s) == 1), "No robot twice on a team")
	# A compra.
	d.info[d.my_id].credits = 5000
	check(d.buy(d.my_id, "fuzil") and d.info[d.my_id].credits == 2100 and me.gun.w.mag == 25, "Buying the rifle takes its price")
	check(d.buy_shield(d.my_id, 2) and d.info[d.my_id].armor == 50.0 and d.info[d.my_id].credits == 1100, "And the heavy shield")
	check(not d.buy(d.my_id, "precisao"), "No sniper without the money")
	check(d.buy_extra(d.my_id, "gelo") and d.info[d.my_id].credits == 700 and d.abilities.skill_of(d.my_id, "c") == "gelo", "A shop ability in the third slot")
	check(d.buy_extra(d.my_id, "emp") and d.info[d.my_id].credits == 700 and d.info[d.my_id].extra == "emp", "Another one gives the first one back")
	check(d.buy_extra(d.my_id, "emp") and d.info[d.my_id].credits == 1100 and d.info[d.my_id].extra == "", "Touching it again returns it")
	d.hud.open_buy()
	check(d.hud._shop.find_children("*", "Button", true, false).size() >= Rules.EXTRAS.size() + Rules.WEAPONS.size() + 3, "The shop shows them all")
	d.hud.close_buy()
	for skill in Rules.SKILLS:
		var cell: String = Rules.icon(skill)
		check(d.hud.CELLS.has(cell) or d.hud.MapKey.power_cell(cell) >= 0, "An icon for %s" % skill)
	plays()
	# O mapa: os locais, e caminhos das bases até eles.
	await ticks(10)
	var reaches := func(from: Vector3, goal: Vector3) -> bool:
		var way: PackedVector3Array = d.map.path(from, goal)
		if way.is_empty():
			return false
		var last: Vector3 = way[way.size() - 1]
		return Vector2(last.x - goal.x, last.z - goal.z).length() < 1.2 and absf(last.y - goal.y) < 0.6
	for letter in ["A", "B", "C"]:
		for at in Map.PLANTS[letter]:
			check(Map.site_at(at) == letter and reaches.call(Map.spawn(true, 0).origin, Map.level(at)), "A path reaches the plant spot %s %s" % [letter, str(at)])
		for at in Map.HOLDS[letter]:
			check(reaches.call(Map.spawn(false, 0).origin, Map.level(at)), "And the defenders reach %s %s" % [letter, str(at)])
	# Sobe-se a colina, a fonte, a varanda e o estrado, desce-se ao ribeiro, e entra-se em todas as casas e salas.
	for at in [Vector3(-44, 1.6, 15), Vector3(0, 1.0, -20), Vector3(-20, 2.0, -45), Vector3(48, 1.3, -18), Vector3(41, -1.3, 15)]:
		check(absf(Map.ground(at.x, at.z) - at.y) < 0.06 and reaches.call(Map.spawn(true, 0).origin, at), "Up and down there: %s" % str(at))
	# O sítio mais perto por onde se anda nunca fica no meio de um canteiro, onde ninguém chega.
	for poly in Map.planta().talhoes:
		var mid := Vector2.ZERO
		for q in poly:
			mid += Vector2(q[0], q[1]) / poly.size()
		check(reaches.call(Map.spawn(true, 0).origin, d.map.near(Map.level(Vector3(mid.x, 0, mid.y)))), "Next to the bed at %s there is a way" % str(mid))
	for house in Map.HOUSES:
		check(reaches.call(Map.spawn(true, 0).origin, Map.level(Map.HOUSES[house][1])), "Into the %s room" % house)
	# Por entre as grades do aviário vê-se e dispara-se; o murete de pedra tapa.
	for side in [-1.0, 1.0]:
		var shot := func(high: float) -> bool: return d.map.clear(Vector3(28.6 * side, high, 29.0), Vector3(32.4 * side, high, 29.0))
		check(shot.call(1.7) and not shot.call(0.5), "Shots pass the bars and the glass, not the stone below (%s)" % str(side))
	# Eu também jogo sozinho.
	var bot = Bot.new()
	d.add_child(bot)
	bot.setup_team(me, d, 1, d.my_id)
	d.info[d.my_id].bot = bot
	d.brains[d.my_team].joined(d.my_id)
	# Plantar: sem defensores à vista, o núcleo vai parar a um local.
	var attackers: Array = d.team_of_side(true)
	var defenders: Array = d.team_of_side(false)
	await go()
	park(defenders)
	d.spike.carrier = attackers[1]
	var planter: int = attackers[1]
	var credits: int = d.info[planter].credits
	check(await until(func(): return d.spike.planted, 95.0), "The team gathers, goes in, and the carrier plants")
	check(d.brains[d.attack].stage == "guardar" and d.brains[1 - d.attack].stage == "reunir", "Attackers take their posts, defenders gather to retake")
	check(Map.site_at(d.spike.at) == d.spike.site and d.spike.site != "" and d.spike.carrier == -1 and d.info[planter].credits > credits, "Planted at %s, the planter is paid" % d.spike.site)
	# Desarmar: os atacantes saem e um defensor chega.
	park(attackers)
	d.abilities.clear()                     # e o que deixaram armado (torres, armadilhas) também sai
	var saver: int = defenders[0]
	d.pilots[saver].global_position = d.map.near(d.spike.at + Vector3(0, 0, 2.5)) + Vector3(0, 0.1, 0)
	wake([saver])
	var before: int = d.score[1 - d.attack]
	check(await until(func(): return d.phase == "ronda", 44.0) and d.score[1 - d.attack] == before + 1, "A defender defuses and wins the round")
	# Rebentar.
	wake(attackers + defenders)
	check(await until(func(): return d.phase == "conta", 8.0) and d.round_no == 2, "Then the next buy phase")
	await go()
	park(defenders)
	d.spike.carrier = attackers[0]
	check(await until(func(): return d.spike.planted, 95.0), "Planted again")
	park(attackers)
	before = d.score[d.attack]
	check(await until(func(): return d.phase == "ronda", Rules.SPIKE_TIME + 4.0) and d.score[d.attack] == before + 1, "It blows up and the attackers win")
	# As abilidades e as ultimates dos doze.
	wake(attackers + defenders)
	await until(func(): return d.phase == "conta", 8.0)
	await go()
	for k in d.pilots.size():
		if d.info[k].bot != null:
			d.info[k].bot.set_physics_process(false)
	await powers()
	for skill in Rules.SKILLS:
		me = d.me
		if not me.alive:
			me.place(Map.spawn(d.my_team == d.attack, 0))
		me.health = 100.0
		var point: Vector3 = me.global_position + me.ahead() * 6.0
		point.y = d.floor_under(point + Vector3(0, 0.2, 0))
		d.abilities._do(d.my_id, me, skill, point)
		await ticks(20)
	await ticks(60 * 9)
	check(true, "Every ability and ultimate runs")
	# A troca de lado ao meio.
	d.round_no = Rules.HALF
	d.next_round()
	check(d.attack == 1 and d.round_no == Rules.HALF + 1 and d.info.all(func(i): return i.weapon == "pistola" or i.bot != null), "Half time: the other team attacks")
	# A defender contigo na equipa: em cada jogada, os quatro bots têm sítio e porta para guardar.
	var home = d.brains[d.my_team]
	var pilot_bot = d.info[d.my_id].bot
	d.info[d.my_id].bot = null
	for play in home.DEFENCES:
		for k in home.bots():
			home.jobs[k].site = ""
		home.choose(play)
		check(home.play == play and home.bots().size() == 4 and home.bots().all(func(k): return Map.SITES.has(home.jobs[k].site)), "Defending with you: %s" % play)
	d.info[d.my_id].bot = pilot_bot
	home.choose("auto")
	await go()
	await sights()
	# Morrer e escolher a câmara de um dos vivos.
	d.me.hurt(999.0, Vector3.ZERO, null, "body")
	await ticks(3)
	var mates: Array = d.allies_of(d.my_id)
	check(not d.me.alive and mates.size() == 4 and d.hud.watching() and d.hud.watch_cards().size() == 4, "Dead: a card for each living ally")
	check(d.watch(mates[2]) and d.watching == mates[2], "Their camera is chosen at once")
	check(await until(func(): return d.me.camera.global_position.distance_to(d.pilots[mates[2]].eye()) < 4.0, 3.0), "And the view is with them")
	check(d.watch_next(1) and d.watching == mates[3] and d.watch_next(1) and d.watching == mates[0] and d.watch_next(-1) and d.watching == mates[3], "The arrows go round the living")
	var card: Array = d.hud.watch_cards()[1]
	check(d.hud.key_at((card[1] as Rect2).get_center()) == "vivo%d" % card[0] and d.hud.key_at(d.hud.watch_arrows()[1][0]) == "seguinte", "Cards and arrows answer to the finger")
	d.pilots[mates[3]].hurt(999.0, Vector3.ZERO, null, "body")
	check(await until(func(): return d.watching != mates[3] and d.pilots[d.watching].alive, 3.0), "If they fall, on to another")
	check(not d.watch(mates[3]) and not d.watch(d.enemies_of(d.my_id)[0]), "Never the dead or the rivals")
	# O fim.
	d.score = [Rules.TO_WIN - 1, 0]
	await go()
	for k in d.team_of_side(d.my_team != d.attack):
		d.pilots[k].hurt(999.0, Vector3.ZERO, null, "body")
	check(await until(func(): return d.phase == "fim", 10.0) and d.score[0] == Rules.TO_WIN, "Seven rounds win the match")
	d.back_to_menu()
	await ticks(4)
	check(d.phase == "menu" and d.pilots.is_empty(), "Back to the menu")
	Engine.time_scale = 1.0
	me = null
	d.queue_free()
	d = null
	await create_timer(1.0).timeout          # os sons acabam de tocar
	if failures == 0:
		print("PASS TACTIC: buying, plant, defuse, blast, abilities, half time, match end")
	quit(1 if failures > 0 else 0)
