extends Node
## Os monstros do MATA-MATA (brawl_monster.gd), postos pelo mapa:
## - os covis da jungle: o chefe do covil (maior, vale mais) e dois monstrinhos do mesmo tipo,
##   que patrulham o covil;
## - a ENGRENAGEM sozinha, que rola pelo rio de um fosso ao outro;
## - os barões, cada um no seu fosso. Aparecem a meio da partida, com aviso; destruídos,
##   voltam passados 2 minutos e meio.
##
## A recompensa vai para quem dá o último golpe:
## - de qualquer monstro: moedas e carga da ultimate;
## - TITÃ DE SUCATA: +30% de dano durante 60 s;
## - DRAGÃO DE FERRO: a vida toda, regeneração e couraça (menos dano) durante 45 s;
## - ARAUTO DA FORJA: +20% de velocidade durante 45 s e a ultimate cheia.

const Monster = preload("res://scripts/brawl/brawl_monster.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")

## Os ERRANTES: robôs de lata mais pequenos que andam pelo mapa todo (não ficas à espera dos covis);
## atacam quem passa perto e dão moedas. Destruídos, renascem passado ROAM_RESPAWN, longe dos robôs.
const ROAMERS := ["lata", "mola", "parafuso", "pistao", "lata", "mola", "parafuso", "pistao"]
const ROAM_RESPAWN := 30.0
const ROAM_SIZE := 0.85

## Quando cada barão aparece (segundos de partida).
const BOSS_AT := {"arauto": 45.0, "dragao": 80.0, "tita": 115.0}
const BUFFS := {"tita": ["titan", 60.0], "dragao": ["dragon", 45.0], "arauto": ["herald", 45.0]}
const WHERE := {"tita": "NO FOSSO DO NOROESTE", "arauto": "NO CENTRO", "dragao": "NO FOSSO DO SUDESTE"}

var game
var list: Array = []
var bosses: Dictionary = {}          # id -> monstro
var _clock := 0.0

func setup(p_game, layout: Dictionary) -> void:
	game = p_game
	name = "Monstros"
	for camp in layout.get("camps", []):
		var kind: String = camp.id
		var at := Vector3(float(camp.at[0]), 0.1, float(camp.at[1]))
		if kind == "engrenagem":
			# A do rio: rola pela margem, de um fosso ao outro.
			var route: Array = []
			for o in layout.get("objectives", []):
				if String(o.id) != "dragao":
					route.append(Vector3(float(o.at[0]) + 7.0, 0.0, float(o.at[1]) + 7.0) if String(o.id) == "tita" else Vector3(float(o.at[0]) - 7.0, 0.0, float(o.at[1]) - 7.0))
			route.insert(1, at)
			var roller = _add(kind, at, route, 1.15)
			roller.leash = 16.0
			continue
		var ring: Array = []
		for p in camp.get("patrol", []):
			ring.append(Vector3(float(p[0]), 0.0, float(p[1])))
		_add(kind, at, ring, 1.3)
		for k in 2:
			var a: float = TAU * k / 2.0 + 0.7
			var off := Vector3(cos(a), 0, sin(a)) * 1.8
			var mine: Array = ring.duplicate()
			mine.reverse()
			_add(kind, at + off, mine, 0.9)
	for kind in ROAMERS:
		var r = _add(String(kind), roam_spawn(), [], ROAM_SIZE)
		r.roamer = true
		r.leash = 14.0
		r.reward_k = 0.7
		r.respawn_time = ROAM_RESPAWN
		r.display_name = "%s ERRANTE" % r.display_name
	for o in layout.get("objectives", []):
		var m = _add(String(o.id), Vector3(float(o.at[0]), 0.1, float(o.at[1])), [], 1.0)
		m.leash = float(o.radius) + 2.0
		bosses[String(o.id)] = m

func _add(kind: String, at: Vector3, patrol: Array, size: float):
	var m = Monster.new()
	m.setup(game, kind, at, patrol, size)
	add_child(m)
	m.died.connect(_on_died)
	list.append(m)
	return m

func _process(dt: float) -> void:
	if game == null or game.winner >= 0:
		return
	_clock += dt
	for id in bosses:
		var m = bosses[id]
		if m.state == Monster.WAIT and _clock >= float(BOSS_AT.get(id, 60.0)):
			m.appear()
			_announce("%s APARECEU %s!" % [m.display_name, WHERE.get(id, "")])

## Onde nasce um ERRANTE: um ponto das trilhas longe de todos os robôs (mais de 22 m) e dos covis.
func roam_spawn() -> Vector3:
	var pts: Array = game.trail_points
	if pts.is_empty():
		return Vector3(0, 0.1, 0)
	var best: Vector3 = pts[randi() % pts.size()]
	var best_d := -1.0
	for n in 24:
		var p: Vector3 = pts[randi() % pts.size()]
		var d := INF
		for r in game.robots:
			if is_instance_valid(r) and bool(r.alive):
				d = minf(d, p.distance_to(r.global_position))
		for m in list:
			if not bool(m.get("roamer")) and not m.boss:
				d = minf(d, p.distance_to(m.home) * 2.5)
		if d >= 22.0:
			return p + Vector3(0, 0.1, 0)
		if d > best_d:
			best_d = d
			best = p
	return best + Vector3(0, 0.1, 0)

## Para onde passeia um ERRANTE: um ponto das trilhas entre 8 e 28 m de `from`.
func roam_point(from: Vector3) -> Vector3:
	var pts: Array = game.trail_points
	if pts.is_empty():
		return from
	for n in 16:
		var p: Vector3 = pts[randi() % pts.size()]
		var d: float = p.distance_to(from)
		if d >= 8.0 and d <= 28.0:
			return p
	return pts[randi() % pts.size()]

## Para os bots: o monstro vivo mais perto (os barões só se `bosses_too`).
func nearest(from: Vector3, reach: float, bosses_too: bool):
	var best = null
	var best_d: float = reach
	for m in list:
		if not bool(m.alive) or (m.boss and not bosses_too):
			continue
		var d: float = from.distance_to(m.global_position)
		if d < best_d:
			best_d = d
			best = m
	return best

func _on_died(m, killer) -> void:
	# (um bicho domado dá o abate ao dono; marcado, dá o prémio da MARCA a quem marcou)
	if game.get("powers") != null:
		killer = game.powers.credit(killer)
		game.powers.mark_bonus(m)
	if game.pad != null:
		game.pad.kill_feed(killer, m)
	if killer == null or not is_instance_valid(killer) or not game.robots.has(killer) or killer.kit == null:
		return
	if game.get("mob_kills") != null:
		game.mob_kills[killer] = int(game.mob_kills.get(killer, 0)) + 1
	var kit = killer.kit
	var coins: int = roundi(float(m.info.coins) * float(m.reward_k) * float(kit.coin_mult()))
	kit.earn(coins)
	kit.charge_ultimate(float(m.info.ult) * float(m.reward_k))
	if game.combat != null:
		game.combat.show_coins(killer, m.global_position + Vector3(0, 1.5, 0), coins)
	if not m.boss:
		return
	var buff: Array = BUFFS[m.kind]
	kit.set_buff(String(buff[0]), float(buff[1]))
	match String(m.kind):
		"dragao":
			killer.heal(float(killer.max_health()))
		"arauto":
			kit.charge_ultimate(SiegePowers.ULTIMATE_FULL)
	var who: String = game.pad._name_of(killer)
	_announce("%s DERROTOU O %s!" % [who, m.display_name])
	if game.audio != null:
		game.audio.play("k:jingles_STEEL02", -4.0)

func _announce(text: String) -> void:
	if game.pad != null:
		game.pad.toast(text)
