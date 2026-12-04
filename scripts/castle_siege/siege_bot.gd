extends Node
## Um bot do Castle Siege: o mesmo robô de quem joga (FpsPlayer), comandado pelo mesmo `intent`
## que os controlos usam. Vai por uma das três rotas até ao castelo inimigo (pela malha de
## navegação), luta com os robôs inimigos que vê (mira com atraso e erro, como uma pessoa,
## dispara a eito, anda de lado e salta), lança as abilidades e a ultimate para onde a mira
## aponta e compra abilidades na base com a moeda que ganha. No castelo inimigo parte os
## tijolos todos (vai atrás dos que restam, até ao último). Se houver inimigos dentro do seu
## castelo, volta para o defender. Morre e renasce na base.
## Na SOBRECARGA (siege_overload.gd) joga pelo objetivo: os dois mais perto vão buscar a Carga e o
## outro guarda o núcleo; quem a apanha leva-a ao núcleo inimigo sem parar para lutar (e passa-a a
## um colega mais adiantado quando está apertado); os colegas escoltam-no; os da outra equipa caçam
## quem a leva (com o GANCHO, se o tiverem); com um núcleo ligado, a equipa dele vai desligá-la e a
## outra vai travar o anel.

const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")
const SiegeOverload = preload("res://scripts/castle_siege/siege_overload.gd")

enum { ADVANCE, FIGHT, SIEGE, DEFEND, CARRY, ESCORT, HUNT, FETCH, UNPLUG, PUSH, GUARD }

const THINK := 0.2              # decide 5 vezes por segundo
const SIGHT := 34.0             # vê robôs inimigos até aqui (com linha de vista)
const TURN := 7.0               # rad/s, no máximo
const AIM_ERROR := 0.032        # rad de erro de mira (a variar devagar)
const ARRIVE := 1.6
const SIEGE_RANGE := 30.0       # a esta distância do castelo inimigo, cerca-o
const SiegeArsenal = preload("res://scripts/castle_siege/siege_arsenal.gd")
const INTRUDER := 20.0          # um inimigo a menos disto do nosso castelo: defender
# As três rotas vêm do mapa (cada mapa tem as suas: view.map.routes()).
var ROUTES: Array = []
# O que cada bot leva: as duas primeiras são as iniciais, as outras compra-as na base.
const WISHLISTS := [
	["bolha", "ariete", "blast", "sniper", "gancho"],
	["ariete", "bolha", "air", "rapid", "jato"],
	["gancho", "ariete", "cluster", "laser", "bolha"],
	["ariete", "trampolim", "mortar", "ricochet", "gancho"],
	["bolha", "gancho", "walls", "rapid", "jato"],
	["jato", "gancho", "blast", "pierce", "bolha"],
	["gancho", "bolha", "rebuild", "magnet", "ariete"],
]
# A arma que cada bot compra quando a moeda chega (siege_arsenal.gd).
const WEAPON_PREFS := ["rajada", "metralhadora", "cacadeira", "granadas", "railgun"]

var player
var view
var route: int = 1
var active: bool = true
var state: int = ADVANCE
var objective: int = ADVANCE      # o que faz quando não está a lutar
var target = null
var wants: Array = []
var casts: int = 0
var ults: int = 0

var _think := 0.0
var _path := PackedVector3Array()
var _path_i := 0
var _goal := Vector3.INF
var _repath := 0.0
var _leg := 0
var _stuck := 0.0
var _jump_hold := 0.0
var _side := 1.0
var _side_t := 0.0
var _spot := 0.9                  # de que lado do corredor fica a cercar
var _lost := 0.0
var _aim = null                   # para onde aponta (null = para onde anda)
var _aim_tol := 0.05
var _clear := false               # o tiro chega lá
var _ult_t := 0.0
var _brick := -1                  # o tijolo inimigo que anda a partir
var _brick_t := 0.0
var _unseen := 0.0                # há quanto tempo não vê esse tijolo (então vai até ele)
var _shopped := false
var _next_purchase := 0.0
var _was_alive := true
var _t := 0.0
var _phase := Vector4.ZERO
var _rng := RandomNumberGenerator.new()
var weapon_pref := ""
var _passing = null               # SOBRECARGA: o colega a quem vai passar a Carga
var _danger := Vector3.INF
var _danger_time := 0.0
var _detour := Vector3.INF
var _danger_retry := 0.0
var _tactical_points: Array = []
var _tactical_objective := -1
var _tactical_destination := Vector3.INF

var _nexus := false
var _contact := Vector3.INF
var _contact_until := 0.0
var _retreat := Vector3.INF
var _retreat_until := 0.0
var _exit := Vector3.INF
var _leaving_spawn := true
var _sentry_spots: Dictionary = {}
var _guard_post := Vector3.INF
var _guard_door := Vector3.INF
var _guard_refresh := 0.0
var _search_leg := 0
var _listen_until := 0.0
var _next_scan := 0.0

func _heard(team: int, point: Vector3, reach: float) -> void:
	if team != player.team and player.alive and player.global_position.distance_squared_to(point) <= reach * reach and target == null:
		_contact = point
		_contact_until = _t + 4.0

func _hit(_amount: float, _from: Vector3) -> void:
	_danger = player.global_position
	_danger_time = 18.0
	_danger_retry = 0.0

func setup(p_player, p_view, p_route: int, p_wants: Array) -> void:
	player = p_player
	view = p_view
	_nexus = view.map_id == "nexus"
	if _nexus:
		view.combat.combat_noise.connect(_heard)
		player.damaged.connect(_hit)
	ROUTES = view.map.routes()
	route = clampi(p_route, 0, ROUTES.size() - 1)
	wants = p_wants.duplicate()
	name = "Cabeca"
	_rng.randomize()
	_phase = Vector4(_rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU, _rng.randf() * TAU)
	_side = 1.0 if _rng.randf() < 0.5 else -1.0
	_spot = 0.9 if _rng.randf() < 0.5 else -0.9

func _physics_process(dt: float) -> void:
	if player == null or view == null or view.nav == null:
		return
	var intent = player.intent
	if not active or not bool(player.alive):
		intent.move = Vector2.ZERO
		intent.fire_held = false
		intent.sprint = false
		intent.jump_held = false
		if not bool(player.alive) and _was_alive:
			if view.map_id in ["tatico", "nexus"]:
				route = (route + 1) % ROUTES.size()
				_tactical_points.clear()
				_tactical_objective = -1
				_danger = player.global_position
				_danger_time = 30.0
				_detour = Vector3.INF
				_danger_retry = 0.0
			_was_alive = false
			_leaving_spawn = true
			_exit = Vector3.INF
			_contact = Vector3.INF
			_retreat = Vector3.INF
			target = null
			_path = PackedVector3Array()
			_leg = 0
			_shopped = false
		return
	_was_alive = true
	_danger_time = maxf(_danger_time - dt, 0.0)
	_danger_retry = maxf(_danger_retry - dt, 0.0)
	_t += dt
	_think -= dt
	if _think <= 0.0:
		_think = THINK + _rng.randf_range(-0.04, 0.04)
		_decide()
	var move: Vector3 = _steer(dt)
	_turn(dt, move)
	var local: Vector3 = Basis(Vector3.UP, -float(player.yaw)) * move
	intent.move = Vector2(local.x, -local.z).limit_length(1.0)
	intent.sprint = (_aim == null or objective in [CARRY, FETCH, ESCORT, HUNT, UNPLUG]) and intent.move.y > 0.7
	var lined_up: bool = _aim != null and _clear and _on_target()
	intent.fire_held = _passing == null and lined_up
	if _passing != null and lined_up and player.carrying:
		view.overload.request_pass(player)
	_jump_hold = maxf(_jump_hold - dt, 0.0)
	intent.jump_held = _jump_hold > 0.0

# ---------------------------------------------------------------- decidir

func _decide() -> void:
	var team: int = int(player.team)
	var feet: Vector3 = player.global_position
	var foe = _spot_enemy()
	if foe != null:
		target = foe
		if _nexus:
			_contact = foe.global_position
			_contact_until = _t + 5.0
		_lost = 0.0
	elif target != null:
		_lost += THINK
		if _nexus or _lost > 1.4 or not is_instance_valid(target) or not bool(target.alive):
			target = null
	if view.get("overload") != null:
		objective = _overload_objective()
		if _nexus and _t >= _next_scan:
			_next_scan = _t + 0.65
			_scan_sentries()
			if foe != null and player.health < player.max_health() * 0.34 and objective not in [CARRY, UNPLUG]:
				_find_cover(foe)
		var carrier = view.overload.carrier
		if carrier != null and int(carrier.team) != team and _sees(carrier):
			target = carrier
			_lost = 0.0
	elif _intruder() and feet.distance_to(view.castles[team].center) < 75.0:
		objective = DEFEND
	elif _leg >= ROUTES[route].size() or feet.distance_to(view.castles[1 - team].center) < SIEGE_RANGE:
		objective = SIEGE
	else:
		objective = ADVANCE
	# Quem leva a Carga não para para lutar; e no anel de um núcleo ligado fica-se lá (a mira
	# continua no inimigo).
	state = FIGHT if target != null and not objective in [CARRY, ESCORT, UNPLUG, PUSH, FETCH] else objective
	_pick_aim()
	_passing = null
	if objective == CARRY:
		_plan_pass()
	_powers()
	_shop()
	# As cartas de melhoria: escolhe uma ao acaso.
	var kit = player.kit
	if kit != null and not (kit.card_offer as Array).is_empty():
		kit.pick_card(String(kit.card_offer[_rng.randi() % (kit.card_offer as Array).size()]))

## O robô inimigo mais perto que se vê (o que já se combatia conta como mais perto).
func _spot_enemy():
	var eye: Vector3 = player.eye()
	var best = null
	var best_d: float = SIGHT
	for r in view.combat.robots:
		if not is_instance_valid(r) or r == player or not bool(r.alive) or int(r.team) == int(player.team) or view.combat.protected(r):
			continue
		var chest: Vector3 = r.global_position + Vector3(0, 1.1, 0)
		var d: float = eye.distance_to(chest) - (6.0 if r == target else 0.0)
		if _nexus and not _in_view(chest):
			continue
		if d < best_d:
			var seen: Dictionary = view.combat.trace(player, eye, (chest - eye).normalized(), eye.distance_to(chest) + 0.5)
			if seen.robot == r:
				best = r
				best_d = d
	return best

func _intruder() -> bool:
	if _nexus:
		return target != null and target.global_position.distance_to(view.castles[int(player.team)].center) < INTRUDER
	var home: Vector3 = view.castles[int(player.team)].center
	for r in view.combat.robots:
		if is_instance_valid(r) and bool(r.alive) and int(r.team) != int(player.team) and r.global_position.distance_to(home) < INTRUDER:
			return true
	return false

## Para onde apontar: o robô que se combate; perto do castelo inimigo, o tijolo mais perto (ou o
## tijolo inimigo que estiver no caminho do tiro até ele).
func _pick_aim() -> void:
	_aim = null
	_clear = false
	var eye: Vector3 = player.eye()
	var team: int = int(player.team)
	var enemy = view.castles[1 - team]
	if target != null:
		var chest: Vector3 = target.global_position + Vector3(0, 1.05, 0)
		_aim = chest
		_clear = _lost <= 0.0
		_aim_tol = clampf(atan2(0.45, eye.distance_to(chest)), 0.012, 0.25)
		return
	# Uma sentinela inimiga junto da Carga ameaça toda a equipa. Aponta-lhe
	# apenas quando está à vista e pode ser atingida pelos disparos.
	if view.get("overload") != null:
		var closest := SIGHT
		for sentry: Dictionary in view.abilities.sentries:
			var body = sentry.get("body")
			if int(sentry.team) == team or not is_instance_valid(body):
				continue
			var point: Vector3 = body.global_position + Vector3.UP
			var distance: float = eye.distance_to(point)
			if (_nexus and not _in_view(point)) or distance >= closest or (not _nexus and point.distance_to(view.overload.at) > 25.0):
				continue
			var hit: Dictionary = view.combat.trace(player, eye, (point - eye).normalized(), distance + 1.0)
			if hit.get("sentry") == body:
				closest = distance
				_aim = point
				_clear = true
				_aim_tol = clampf(atan2(0.55, distance), 0.02, 0.25)
		if _aim != null:
			return
	if view.get("overload") != null:
		return  # Sem adversário à vista, orienta a corrida para o objetivo.
	if int(enemy.alive_count) == 0:
		_brick = -1
		return
	if eye.distance_to(enemy.center) > 58.0:
		return
	# O tijolo inimigo mais perto (escolhido de novo de vez em quando ou quando se parte).
	_brick_t -= THINK
	if _brick < 0 or not enemy.is_alive(_brick) or _brick_t <= 0.0:
		_brick = enemy.nearest_alive(eye, 60.0)
		_brick_t = 1.2
	if _brick < 0:
		return
	var p: Vector3 = enemy.positions[_brick]
	var d: float = eye.distance_to(p)
	var hit: Dictionary = view.combat.trace(player, eye, (p - eye).normalized(), d + 0.6)
	if hit.field == enemy and d < 50.0:
		_aim = p
		_clear = true
		_unseen = 0.0
		_aim_tol = clampf(atan2(0.4, d), 0.012, 0.2)
	else:
		_unseen += THINK

func _on_target() -> bool:
	var to: Vector3 = (_aim as Vector3) - player.eye()
	if to.length() < 0.2:
		return true
	return player.aim_dir(0.0).angle_to(to) < _aim_tol + 0.02

# ---------------------------------------------------------------- abilidades, ultimate e loja

func _powers() -> void:
	var kit = player.kit
	if kit == null:
		return
	var shot: bool = _aim != null and _clear and _on_target()
	var dist: float = player.eye().distance_to(_aim) if _aim != null else INF
	if view.get("overload") != null:
		_overload_powers(kit)
		return
	for s in 2:
		var id: String = String(kit.slots[s])
		if kit.ready(s) and _worth(id, shot, dist) and kit.use(s, view.abilities.aim_target(player, id)):
			casts += 1
			return
	# A granada: a um inimigo a meia distância, de vez em quando.
	if state == FIGHT and target != null and kit.has_method("gear_ready") and kit.gear_ready() and String(kit.gear) == "granada":
		var d: float = player.global_position.distance_to(target.global_position)
		if d > 6.0 and d < 20.0 and _clear and _rng.randf() < 0.08:
			kit.use_gear({})
	if kit.ult_ready():
		_ult_t += THINK
		var ult: String = String(kit.ultimate)
		if (_ult_worth(ult, shot, dist) or (_ult_t > 25.0 and shot)) and kit.use_ultimate(view.abilities.aim_target(player, ult)):
			ults += 1
			_ult_t = 0.0
	else:
		_ult_t = 0.0

func _worth(id: String, shot: bool, dist: float) -> bool:
	var own = view.castles[int(player.team)]
	match id:
		"rapid", "ghost", "pierce", "ricochet", "magnet":
			return shot
		"rebuild":
			return _broken(own) >= 5
		"weld":
			return _broken(own) >= 3 and _rng.randf() < 0.3
		"walls":
			return state == FIGHT and shot and dist < 16.0 and float(player.health) < 70.0
		"bolha":
			return (state == FIGHT or (objective == CARRY and _spot_enemy() != null)) and float(player.health) < float(player.max_health()) * 0.65
		"ariete":
			return shot and dist <= 13.0 and (state == SIEGE or state == FIGHT)
		"gancho":
			# SOBRECARGA: o gancho rouba a Carga a quem a leva.
			return objective == HUNT and target != null and view.get("overload") != null and target == view.overload.carrier and shot and dist > 4.0 and dist < float(SiegePowers.cast("gancho").get("range", 34.0)) * 0.9
		"jato", "trampolim":
			return false
	return shot and dist <= float(SiegePowers.cast(id).get("range", 30.0))

## Os poderes da Sobrecarga respondem à posição dos robôs e do núcleo.
## Uma mira num tijolo ou num colega para o passe não é um alvo ofensivo.
func _overload_powers(kit) -> void:
	var ov = view.overload
	if _passing != null or view.in_own_castle(player):
		return
	var foe = target if is_instance_valid(target) and target.alive and _lost <= 0.0 else null
	var feet: Vector3 = player.global_position
	var dist: float = feet.distance_to(foe.global_position) if foe != null else INF
	var in_action: bool = feet.distance_to(ov.at) < 14.0
	var ring: bool = ov.plugged >= 0 and ov.in_ring(player, ov.plugged)
	var aimed: bool = foe != null and _aim != null and _clear and _on_target()
	if kit.ult_ready():
		var ult: String = kit.ultimate
		var spot: Vector3 = foe.global_position if foe != null else feet
		if ov.plugged >= 0 and foe != null and ov.in_ring(foe, ov.plugged):
			spot = ov.plugged_point()
		var worth := false
		match ult:
			"meteors", "thunder", "volley":
				worth = foe != null and feet.distance_to(spot) <= float(SiegePowers.cast(ult).range)
			"sentries":
				worth = in_action and (foe != null or ring)
			"bloom":
				for ally in view.robots:
					if ally.team == player.team and ally.alive and feet.distance_to(ally.global_position) <= 10.0 and ally.health <= ally.max_health() - 25.0:
						worth = true
						break
			"plating":
				worth = foe != null and (in_action or dist < 12.0)
			"singularity":
				worth = dist <= 16.0
			"plunder":
				worth = foe != null and ((foe == ov.carrier and dist <= 24.0) or (in_action and ov.carrier == null))
			"surge":
				worth = foe != null and dist < 26.0
			_:
				worth = aimed and dist <= float(SiegePowers.cast(ult).get("range", SIGHT))
		if worth:
			var t: Dictionary = view.abilities.aim_target(player, ult)
			if t.shape == "circle":
				t.point = spot
			if kit.use_ultimate(t):
				ults += 1
				return
	if foe != null and dist > 6.0 and dist < 20.0 and kit.gear == "granada" and kit.gear_ready() and aimed and _rng.randf() < 0.08:
		kit.use_gear({})
	var mobile: bool = not ring and player.is_on_floor() and not player.jetting() and _goal.is_finite() and feet.distance_to(_goal) > 8.0 and objective in [FETCH, CARRY, ESCORT, HUNT, UNPLUG, PUSH]
	for s in 2:
		if not kit.ready(s):
			continue
		var id: String = kit.slots[s]
		match id:
			"gancho":
				if foe == null or dist < 3.0 or dist > 34.0 or not (foe == ov.carrier or in_action) or view.abilities.hook_grab(player, player.aim_dir(0.0)) != foe:
					continue
			"bolha":
				if player.bubble_t > 0.0 or foe == null or not (in_action or player.health < player.max_health() * 0.65):
					continue
			"ariete":
				if not aimed or dist > 13.0 or absf(foe.global_position.y - feet.y) > 1.8:
					continue
				if objective == CARRY and player.forward().dot(feet.direction_to(ov.target_core(1 - int(player.team), feet))) < 0.6:
					continue
			"jato", "trampolim":
				var blocked: bool = player.is_on_wall() or _stuck > 0.25
				if not mobile or not (blocked or (objective == HUNT and foe != null and dist < 24.0)):
					continue
			_:
				if not _worth(id, aimed, dist):
					continue
		var t: Dictionary = view.abilities.aim_target(player, id)
		if id == "trampolim":
			t.point = feet
		elif id in ["cluster", "mortar"] and foe != null:
			# A granada deve cair no inimigo avistado, mesmo quando a mira
			# 3D aponta ao peito e não interseta o chão nesse ponto.
			t.point = foe.global_position
		if kit.use(s, t):
			casts += 1
			return

func _ult_worth(id: String, shot: bool, dist: float) -> bool:
	var own = view.castles[int(player.team)]
	match id:
		"singularity", "sentries", "surge":
			return state == FIGHT or (state == SIEGE and shot)
		"bloom":
			return _broken(own) >= 10
		"plunder":
			return state == SIEGE or _broken(own) >= 10
		"plating":
			return _intruder()
	return shot and dist <= float(SiegePowers.cast(id).get("range", 50.0))

func _broken(field) -> int:
	return field.count() - int(field.alive_count)

## Na base, ao nascer: compra a seguinte da lista se a moeda chegar (para o lugar mais barato).
func _shop() -> void:
	if _nexus:
		_shop_nexus()
		return
	if _shopped or player.global_position.distance_to(player._spawn) > 6.0:
		return
	_shopped = true
	var kit = player.kit
	# A arma: quando a moeda chega para a que prefere (e sobra para uma abilidade depois).
	if weapon_pref == "":
		weapon_pref = WEAPON_PREFS[_rng.randi() % WEAPON_PREFS.size()]
	if kit.has_method("buy_weapon") and String(kit.weapon) == "canhao" and int(kit.coins) >= int(SiegeArsenal.weapon(weapon_pref).price) + 150:
		kit.buy_weapon(weapon_pref)
	for id in wants:
		if kit.owned.has(id):
			continue
		if kit.can_buy(id):
			var slot: int = 0 if SiegePowers.price(String(kit.slots[0])) <= SiegePowers.price(String(kit.slots[1])) else 1
			kit.buy(id, slot)
		return

## Compra no início e volta a gastar a moeda ganha em momentos seguros.
func _shop_nexus() -> void:
	if _t < _next_purchase or target != null or player.carrying:
		return
	_next_purchase = _t + 3.0
	var kit = player.kit
	if kit == null or kit.net_locked:
		return
	if weapon_pref.is_empty():
		weapon_pref = WEAPON_PREFS[_rng.randi_range(0, WEAPON_PREFS.size() - 1)]
	if kit.weapon != weapon_pref and kit.coins >= int(SiegeArsenal.weapon(weapon_pref).price):
		kit.buy_weapon(weapon_pref)
	elif kit.weapon == "canhao":
		var first := "rajada" if route == 0 else "cacadeira"
		if kit.coins >= int(SiegeArsenal.weapon(first).price):
			kit.buy_weapon(first)
	for id in wants:
		if kit.can_buy(id):
			var slot: int = 0 if SiegePowers.price(kit.slots[0]) < SiegePowers.price(kit.slots[1]) else 1
			kit.buy(id, slot)
			return
	if not kit.owned.has("air") and not kit.owned.has("blast"):
		kit.buy("air" if kit.weapon == "cacadeira" else "blast", 1)

# ---------------------------------------------------------------- andar e mirar

func _goal_point() -> Vector3:
	var team: int = int(player.team)
	if view.get("overload") != null and objective >= CARRY:
		return _overload_goal()
	match objective:
		SIEGE:
			return _vantage(view.castles[1 - team])
		DEFEND:
			var own = view.castles[team]
			return own.door_point + own.front * 5.0 + Vector3(0, -1.3, 0)
	var pts: Array = ROUTES[route]
	var p: Vector3 = pts[mini(_leg, pts.size() - 1)]
	return Vector3(p.x * (1.0 if team == 0 else -1.0), p.y, p.z)

## Para onde andar (no chão, comprimento até 1): pelo caminho da malha; a lutar, de lado.
func _steer(dt: float) -> Vector3:
	var feet: Vector3 = player.global_position
	var goal: Vector3 = _goal_point()
	var priority := false
	if _nexus:
		var local_goal := _nexus_priority(goal)
		if local_goal.is_finite():
			goal = local_goal
			priority = true
	if not priority and view.map_id in ["tatico", "nexus"] and view.get("overload") != null:
		goal = _tactical_goal(feet, goal)
	if not priority and view.map_id in ["tatico", "nexus"] and _tactical_points.is_empty() and _danger_time > 0.0 and objective not in [CARRY, UNPLUG, PUSH]:
		if _detour.is_finite() and feet.distance_to(_detour) < 3.0:
			_detour = Vector3.INF
			_danger_time = 0.0
		elif not _detour.is_finite() and _danger_retry <= 0.0:
			_detour = _safer_route(feet, goal)
			_danger_retry = 3.0
		if _detour.is_finite():
			goal = _detour
	_repath -= dt
	if _repath <= 0.0 or goal.distance_to(_goal) > 1.5:
		_goal = goal
		_repath = 1.0
		_path = view.nav.path(feet, goal)
		_path_i = 1 if _path.size() > 1 else 0
	var dir := Vector3.ZERO
	if _path.size() > 0:
		while _path_i < _path.size() - 1 and Vector2(_path[_path_i].x - feet.x, _path[_path_i].z - feet.z).length() < 0.6:
			_path_i += 1
		var p: Vector3 = _path[_path_i]
		dir = Vector3(p.x - feet.x, 0.0, p.z - feet.z)
		# Para apanhar a Carga é preciso chegar mesmo lá (não basta ficar perto).
		if _path_i == _path.size() - 1 and dir.length() < (0.3 if objective == FETCH else ARRIVE):
			dir = Vector3.ZERO
			if objective == ADVANCE and _leg < ROUTES[route].size():
				_leg += 1
				_repath = 0.0
		elif dir.length() > 0.01:
			dir = dir.normalized()
	if not priority and state == FIGHT and target != null:
		var to: Vector3 = target.global_position - feet
		to.y = 0.0
		var dist: float = to.length()
		to = to.normalized() if dist > 0.01 else player.forward()
		_side_t -= dt
		if _side_t <= 0.0:
			_side = -_side
			_side_t = _rng.randf_range(0.5, 1.4)
			if _rng.randf() < 0.25:
				_hop()
		var want: Vector3 = Vector3(-to.z, 0.0, to.x) * _side * 0.9
		if dist > 22.0:
			want += to * 0.8
		elif dist < 8.0:
			want -= to * 0.6
		else:
			want += dir * 0.35
		dir = want.normalized()
	# Preso (uma borda, um muro, outro robô): salta e procura outro caminho.
	if dir.length() > 0.1 and float(player.horizontal_speed()) < 0.7:
		_stuck += dt
		if _stuck > 0.6:
			_hop()
			_repath = 0.0
			_stuck = -0.4
	else:
		_stuck = maxf(_stuck - dt, 0.0)
	return dir

## Threats are remembered only after sight, sound or damage.
func _in_view(point: Vector3) -> bool:
	var eye: Vector3 = player.eye()
	return eye.distance_squared_to(point) < 25.0 or player.forward().dot(eye.direction_to(point)) >= 0.2

func _scan_sentries() -> void:
	for point in _sentry_spots.keys():
		if float(_sentry_spots[point]) <= _t:
			_sentry_spots.erase(point)
	for s in view.abilities.sentries:
		if s.team == player.team or not is_instance_valid(s.body):
			continue
		var point: Vector3 = s.body.global_position + Vector3.UP
		var eye: Vector3 = player.eye()
		var distance := eye.distance_to(point)
		if distance < SIGHT and _in_view(point) and view.combat.trace(player, eye, eye.direction_to(point), distance + 1.0).sentry == s.body:
			_sentry_spots[point] = _t + 20.0

func _find_cover(foe) -> void:
	if _retreat.is_finite() and _retreat_until > _t:
		return
	var feet: Vector3 = player.global_position
	var eye: Vector3 = foe.eye()
	var away := eye.direction_to(feet)
	away.y = 0.0
	for angle in [0.0, 0.7, -0.7, 1.4, -1.4]:
		var position: Vector3 = view.nav.closest(feet + away.rotated(Vector3.UP, angle) * 8.0)
		var upper := position + Vector3.UP * 1.15
		var hit: Dictionary = view.combat.trace(foe, eye, eye.direction_to(upper), eye.distance_to(upper))
		if hit.hit and hit.robot == null and hit.distance + 0.8 < eye.distance_to(upper):
			var path: PackedVector3Array = view.nav.path(feet, position)
			if not path.is_empty() and path[-1].distance_to(position) < 1.0 and _path_length(path) < 14.0:
				_retreat = position
				_retreat_until = _t + 3.0
				return

func _nexus_priority(goal: Vector3) -> Vector3:
	var feet: Vector3 = player.global_position
	if _leaving_spawn and view.nav.done:
		if not _exit.is_finite():
			var best_cost := INF
			for doorway: Vector3 in view.map.spawn_exits(int(player.team)):
				var path: PackedVector3Array = view.nav.path(feet, doorway)
				if path.size() < 2 or path[-1].distance_to(doorway) > 2.0:
					continue
				var cost := _path_length(path) + doorway.distance_to(goal) * 0.4
				if _danger_time > 0.0:
					cost += maxf(0.0, 22.0 - _danger.distance_to(doorway)) * 3.0
				for point: Vector3 in _sentry_spots:
					cost += maxf(0.0, 25.0 - point.distance_to(doorway)) * 3.0
				if _contact.is_finite() and _contact_until > _t:
					cost += maxf(0.0, 20.0 - _contact.distance_to(doorway))
				if cost < best_cost:
					_exit = doorway
					best_cost = cost
		if _exit.is_finite() and feet.distance_to(_exit) > 2.0 and feet.distance_to(player._spawn) < 26.0:
			return _exit
		_leaving_spawn = false
	if _retreat.is_finite() and _retreat_until > _t and objective not in [CARRY, UNPLUG]:
		return _retreat
	if target == null and _contact.is_finite() and _t < _contact_until and objective in [GUARD, DEFEND] and feet.distance_to(_contact) < 14.0:
		return view.nav.closest(_contact)
	return Vector3.INF

## Segue a rota atribuída enquanto ela aproxima o robô do objetivo. Quando
## chega ao último ponto retoma o alvo real, incluindo a Carga em movimento.
func _tactical_goal(feet: Vector3, destination: Vector3) -> Vector3:
	if objective != _tactical_objective or not _tactical_destination.is_finite() or destination.distance_to(_tactical_destination) > 24.0:
		_tactical_points.clear()
		_tactical_destination = destination
		_tactical_objective = objective
		if objective in [FETCH, CARRY, HUNT, UNPLUG, PUSH] and absf(destination.x - feet.x) > 25.0:
			var direction: float = signf(destination.x - feet.x)
			var points: Array = ROUTES[route].duplicate()
			if direction < 0.0:
				points.reverse()
			for point: Vector3 in points:
				var progress: float = (point.x - feet.x) * direction
				var remaining: float = (destination.x - point.x) * direction
				if progress > 4.0 and remaining > 5.0:
					_tactical_points.append(view.nav.closest(point))
	while not _tactical_points.is_empty() and feet.distance_to(_tactical_points[0]) < 3.0:
		_tactical_points.pop_front()
	if not _tactical_points.is_empty():
		return _tactical_points[0]
	return destination

## Depois de uma eliminação, evita atravessar a mesma zona durante algum tempo,
## desde que haja uma rota alternativa realmente ligada à navegação.
func _safer_route(feet: Vector3, goal: Vector3) -> Vector3:
	var direct: PackedVector3Array = view.nav.path(feet, goal)
	if direct.is_empty() or not _near_danger(direct):
		return Vector3.INF
	var best := Vector3.INF
	var best_cost := INF
	for z in view.map.LANES_Z:
		if absf(float(z) - _danger.z) < 12.0:
			continue
		var via: Vector3 = view.nav.closest(Vector3(_danger.x, feet.y, float(z)))
		var first: PackedVector3Array = view.nav.path(feet, via)
		var second: PackedVector3Array = view.nav.path(via, goal)
		if first.size() < 2 or second.size() < 2 or first[-1].distance_to(via) > 2.0 or second[-1].distance_to(goal) > 3.0:
			continue
		if _near_danger(first) or _near_danger(second):
			continue
		var cost := _path_length(first) + _path_length(second)
		if cost < best_cost:
			best_cost = cost
			best = via
	return best

func _near_danger(path: PackedVector3Array) -> bool:
	for i in range(path.size() - 1):
		var a: Vector3 = path[i]
		var b: Vector3 = path[i + 1]
		var line: Vector3 = b - a
		var k: float = clampf((_danger - a).dot(line) / maxf(line.length_squared(), 0.001), 0.0, 1.0)
		if (a + line * k).distance_to(_danger) < 9.0:
			return true
	return false

func _path_length(path: PackedVector3Array) -> float:
	var distance := 0.0
	for i in range(path.size() - 1):
		distance += path[i].distance_to(path[i + 1])
	return distance

## De onde partir os tijolos do castelo inimigo, por fora (a barreira não deixa entrar): à frente
## ou, se o tijolo que anda a partir não se vê, o sítio à volta do castelo mais perto dele.
func _vantage(enemy) -> Vector3:
	var box: AABB = view.footprints[int(enemy.team)]
	var c: Vector3 = box.get_center()
	c.y = 0.0
	var hx: float = box.size.x * 0.5 + 2.5
	var hz: float = box.size.z * 0.5 + 2.5
	var f: Vector3 = enemy.front
	var across := Vector3(-f.z, 0.0, f.x)
	var spots: Array = [c + f * hx + across * _spot * 2.5, c + f * hx + across * hz * 0.85, c + f * hx - across * hz * 0.85,
		c + across * hz, c - across * hz, c - f * (hx - 0.8) + across * hz * 0.9, c - f * (hx - 0.8) - across * hz * 0.9]
	var pick: Vector3 = spots[0]
	if int(enemy.alive_count) > 0 and _brick >= 0 and _unseen > 1.5:
		var brick: Vector3 = enemy.positions[_brick]
		var best: float = INF
		for p in spots:
			var d: float = (p as Vector3).distance_to(Vector3(brick.x, 0.0, brick.z))
			if d < best:
				best = d
				pick = p
	return view.nav.closest(pick)

func _hop() -> void:
	player.intent.press_jump()
	_jump_hold = 0.35

## Vira a cabeça para o alvo (com atraso e um erro que varia devagar) ou para onde anda.
func _turn(dt: float, move: Vector3) -> void:
	var want_yaw: float = float(player.yaw)
	var want_pitch: float = 0.0
	if _aim != null:
		var d: Vector3 = (_aim as Vector3) - player.eye()
		want_yaw = atan2(-d.x, -d.z)
		want_pitch = atan2(d.y, Vector2(d.x, d.z).length())
		var e: float = AIM_ERROR * (1.0 if _clear else 2.0)
		want_yaw += (sin(_t * 1.3 + _phase.x) + 0.5 * sin(_t * 2.9 + _phase.y)) * e * 0.67
		want_pitch += (sin(_t * 1.7 + _phase.z) + 0.5 * sin(_t * 3.3 + _phase.w)) * e * 0.5
	elif move.length() > 0.1:
		want_yaw = atan2(-move.x, -move.z)
		want_pitch = -0.06
	elif _nexus and objective == GUARD and _guard_door.is_finite():
		var watch: Vector3 = _guard_door - player.global_position
		want_yaw = atan2(-watch.x, -watch.z)
	var dy: float = wrapf(want_yaw - float(player.yaw), -PI, PI)
	player.yaw = float(player.yaw) + clampf(dy * 10.0 * dt, -TURN * dt, TURN * dt)
	var dp: float = want_pitch - float(player.pitch)
	player.pitch = clampf(float(player.pitch) + clampf(dp * 10.0 * dt, -4.0 * dt, 4.0 * dt), -1.3, 1.3)

# ---------------------------------------------------------------- SOBRECARGA

## O que fazer pela Carga agora.
func _overload_objective() -> int:
	var ov = view.overload
	var team: int = int(player.team)
	var st: int = int(ov.state)
	if st == SiegeOverload.CARRIED:
		var c = ov.carrier
		if c == player:
			return CARRY
		if c != null and is_instance_valid(c) and int(c.team) == team:
			return ESCORT
		# O inimigo tem-na: o mais perto do nosso núcleo guarda-o, os outros caçam.
		var danger_at: Vector3 = c.global_position if is_instance_valid(c) else ov.at
		if _nexus:
			danger_at = _contact if _contact.is_finite() and _t < _contact_until else player.global_position
		return GUARD if _rank_to(ov.target_core(team, danger_at)) == 0 else HUNT
	if st == SiegeOverload.PLUGGED:
		return UNPLUG if int(ov.plugged) == team else PUSH
	# No meio, no chão ou a voltar: os dois mais perto vão buscá-la, o outro guarda o núcleo.
	var where: Vector3 = ov.home if st == SiegeOverload.RESET else ov.at
	return FETCH if _rank_to(where) < 2 else GUARD

## Quantos colegas vivos estão mais perto de `point` do que eu.
func _rank_to(point: Vector3) -> int:
	var mine: float = player.global_position.distance_to(point)
	var n := 0
	for r in view.robots:
		if r != player and is_instance_valid(r) and bool(r.alive) and int(r.team) == int(player.team) and r.global_position.distance_to(point) < mine:
			n += 1
	return n

func _sees(r) -> bool:
	var eye: Vector3 = player.eye()
	var chest: Vector3 = r.global_position + Vector3(0, 1.1, 0)
	if _nexus and r.team != player.team and not _in_view(chest):
		return false
	if eye.distance_to(chest) > SIGHT * 1.3:
		return false
	var seen: Dictionary = view.combat.trace(player, eye, (chest - eye).normalized(), eye.distance_to(chest) + 0.5)
	return seen.robot == r

## Para onde ir pela Carga.
func _overload_goal() -> Vector3:
	var ov = view.overload
	var team: int = int(player.team)
	var own: Vector3 = ov.target_core(team, player.global_position)
	var foe: Vector3 = ov.target_core(1 - team, player.global_position)
	if ov.plugged >= 0:
		if ov.plugged == team:
			own = ov.plugged_point()
		else:
			foe = ov.plugged_point()
	match objective:
		CARRY:
			return view.nav.closest(foe)
		ESCORT:
			var c = ov.carrier
			if c != null and is_instance_valid(c):
				var p: Vector3 = c.global_position
				# Um aliado limpa o anel antes de o portador chegar, o outro
				# acompanha-o para ajudar sob fogo e receber um passe.
				var carrier_goal: Vector3 = ov.target_core(1 - team, p)
				if view.map_id in ["tatico", "nexus"] and _rank_to(carrier_goal) <= 1:
					return view.nav.closest(carrier_goal + (ov.fronts[1 - team] as Vector3) * 1.2)
				var ahead: Vector3 = Vector3(foe.x - p.x, 0.0, foe.z - p.z).normalized()
				var side := Vector3(-ahead.z, 0.0, ahead.x)
				var lead: float = minf(8.5, p.distance_to(foe))
				return view.nav.closest(p + ahead * lead + side * _spot * 3.5)
			return view.nav.closest(foe)
		HUNT:
			if _nexus:
				if target != null:
					return view.nav.closest(target.global_position)
				if _contact.is_finite() and _t < _contact_until:
					return view.nav.closest(_contact)
				var sector: Array = ROUTES[route]
				var patrol: Vector3 = sector[_search_leg % sector.size()]
				if player.global_position.distance_to(patrol) < 3.0 and _listen_until <= _t:
					_listen_until = _t + 1.2
					_search_leg += 1
				return player.global_position if _listen_until > _t else view.nav.closest(patrol)
			var c = ov.carrier
			if c != null and is_instance_valid(c):
				return view.nav.closest(c.global_position)
			return view.nav.closest(ov.at)
		FETCH:
			return view.nav.closest(ov.home if int(ov.state) == SiegeOverload.RESET else ov.at)
		UNPLUG:
			return view.nav.closest(own)
		PUSH:
			return view.nav.closest(foe + (ov.fronts[1 - team] as Vector3) * 1.2)
		GUARD:
			if _nexus:
				return _guard_approach(own, team)
			var f: Vector3 = ov.fronts[team]
			return view.nav.closest(own + f * 4.5 + Vector3(-f.z, 0.0, f.x) * _spot * 3.0)
	return view.nav.closest(ov.at)

## Cover the entrance from its flank. If a sector shutter is closed, guard an open side door.
func _guard_approach(core: Vector3, team: int) -> Vector3:
	var front: Vector3 = view.overload.fronts[team]
	var doorway := core + front * 12.0
	for gate in view.nexus.gates:
		if gate.team == team and not gate.open and absf(gate.body.position.z - core.z) < 1:
			doorway = core + Vector3(0, 0, signf(_spot) * 12.0)
			break
	if _guard_post.is_finite() and doorway.is_equal_approx(_guard_door) and _t < _guard_refresh:
		return _guard_post
	_guard_refresh = _t + 4.0
	_guard_door = doorway
	var inward := doorway.direction_to(core)
	var across := Vector3(-inward.z, 0, inward.x) * signf(_spot)
	_guard_post = view.nav.closest(core + front * 3.0)
	for side in [1.0, -1.0]:
		var post: Vector3 = view.nav.closest(doorway + inward * 2.8 + across * float(side) * 4.5)
		if absf(post.y - core.y) > 1:
			continue
		var eye := post + Vector3.UP * 1.25
		var threshold := doorway + Vector3.UP * 1.25
		if view.combat.trace(player, eye, eye.direction_to(threshold), eye.distance_to(threshold), false, true).hit:
			continue
		var path: PackedVector3Array = view.nav.path(player.global_position, post)
		if path.size() >= 2 and path[-1].distance_to(post) <= 1:
			_guard_post = post
			break
	return _guard_post

## Com a Carga e apertado (um inimigo perto ou pouca vida): passa-a a um colega mais adiantado,
## livre e à vista. A mira vai ao peito dele, um pouco acima (a Carga cai em arco).
func _plan_pass() -> void:
	var ov = view.overload
	var team: int = int(player.team)
	var foe: Vector3 = ov.target_core(1 - team, player.global_position)
	var me: Vector3 = player.global_position
	var pressed: bool = float(player.health) < float(player.max_health()) * 0.4
	if not pressed:
		for r in view.combat.enemy_robots(team):
			if r.global_position.distance_to(me) < 9.0 and (not _nexus or _sees(r)):
				pressed = true
				break
	if not pressed:
		return
	var best = null
	var best_gain: float = 6.0
	for r in view.robots:
		if r == player or not is_instance_valid(r) or not bool(r.alive) or int(r.team) != team:
			continue
		var d: float = r.global_position.distance_to(me)
		var gain: float = me.distance_to(foe) - r.global_position.distance_to(foe)
		if d > 5.0 and d < 22.0 and gain > best_gain and _sees(r):
			best = r
			best_gain = gain
	if best == null:
		return
	_passing = best
	var chest: Vector3 = best.global_position + Vector3(0, 1.1, 0)
	var t: float = player.eye().distance_to(chest) / SiegeOverload.THROW_SPEED
	_aim = chest + Vector3(0, 0.5 * SiegeOverload.GRAVITY * t * t - SiegeOverload.THROW_LIFT * t, 0)
	_clear = true
	_aim_tol = clampf(atan2(0.6, player.eye().distance_to(chest)), 0.02, 0.2)
