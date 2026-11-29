extends Node
## Um bot do Castle Siege: o mesmo robô de quem joga (FpsPlayer), comandado pelo mesmo `intent`
## que os controlos usam. Vai por uma das três rotas até ao castelo inimigo (pela malha de
## navegação), luta com os robôs inimigos que vê (mira com atraso e erro, como uma pessoa,
## dispara a eito, anda de lado e salta), lança as abilidades e a ultimate para onde a mira
## aponta e compra abilidades na base com a moeda que ganha. No castelo inimigo parte os
## tijolos todos (vai atrás dos que restam) e, quando já não há tijolos, ataca o coração. Se
## houver inimigos dentro do seu castelo, volta para o defender. Morre e renasce na base.

const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")

enum { ADVANCE, FIGHT, SIEGE, DEFEND }

const THINK := 0.2              # decide 5 vezes por segundo
const SIGHT := 34.0             # vê robôs inimigos até aqui (com linha de vista)
const TURN := 7.0               # rad/s, no máximo
const AIM_ERROR := 0.032        # rad de erro de mira (a variar devagar)
const ARRIVE := 1.6
const SIEGE_RANGE := 30.0       # a esta distância do coração inimigo, cerca o castelo
const INTRUDER := 20.0          # um inimigo a menos disto do nosso coração: defender
# As três rotas, do lado azul para o vermelho (o vermelho usa-as espelhadas em X):
# cima (socalcos, -Z), centro (hub) e baixo (planalto, +Z).
const ROUTES := [
	[Vector3(-34, 0, -12), Vector3(-27, 0, -23.5), Vector3(-14, 1.2, -23.5), Vector3(0, 2.4, -23.5), Vector3(14, 1.2, -23.5), Vector3(27, 0, -23.5), Vector3(34, 0, -12)],
	[Vector3(-31, 0, 0), Vector3(-12, 0, 1.5), Vector3(12, 0, 1.5), Vector3(31, 0, 0)],
	[Vector3(-34, 0, 12), Vector3(-27, 0, 18), Vector3(-13, 0, 16.6), Vector3(0, 0, 18), Vector3(13, 0, 16.6), Vector3(27, 0, 18), Vector3(34, 0, 12)],
]
# O que cada bot leva: as duas primeiras são as iniciais, as outras compra-as na base.
const WISHLISTS := [
	["rapid", "cluster", "pierce", "mortar"],
	["sniper", "mortar", "ricochet", "laser"],
	["walls", "blast", "rebuild", "laser"],
	["cluster", "magnet", "weld", "sniper"],
	["mortar", "rapid", "laser", "pierce"],
]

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
var _was_alive := true
var _t := 0.0
var _phase := Vector4.ZERO
var _rng := RandomNumberGenerator.new()

func setup(p_player, p_view, p_route: int, p_wants: Array) -> void:
	player = p_player
	view = p_view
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
			_was_alive = false
			target = null
			_path = PackedVector3Array()
			_leg = 0
			_shopped = false
		return
	_was_alive = true
	_t += dt
	_think -= dt
	if _think <= 0.0:
		_think = THINK + _rng.randf_range(-0.04, 0.04)
		_decide()
	var move: Vector3 = _steer(dt)
	_turn(dt, move)
	var local: Vector3 = Basis(Vector3.UP, -float(player.yaw)) * move
	intent.move = Vector2(local.x, -local.z).limit_length(1.0)
	intent.sprint = _aim == null and intent.move.y > 0.7
	intent.fire_held = _aim != null and _clear and _on_target()
	_jump_hold = maxf(_jump_hold - dt, 0.0)
	intent.jump_held = _jump_hold > 0.0

# ---------------------------------------------------------------- decidir

func _decide() -> void:
	var team: int = int(player.team)
	var feet: Vector3 = player.global_position
	var foe = _spot_enemy()
	if foe != null:
		target = foe
		_lost = 0.0
	elif target != null:
		_lost += THINK
		if _lost > 1.4 or not is_instance_valid(target) or not bool(target.alive):
			target = null
	if _intruder() and feet.distance_to(view.castles[team].heart) < 75.0:
		objective = DEFEND
	elif _leg >= ROUTES[route].size() or feet.distance_to(view.castles[1 - team].center) < SIEGE_RANGE:
		objective = SIEGE
	else:
		objective = ADVANCE
	state = FIGHT if target != null else objective
	_pick_aim()
	_powers()
	_shop()

## O robô inimigo mais perto que se vê (o que já se combatia conta como mais perto).
func _spot_enemy():
	var eye: Vector3 = player.eye()
	var best = null
	var best_d: float = SIGHT
	for r in view.combat.robots:
		if not is_instance_valid(r) or r == player or r.has_meta("is_heart") or not bool(r.alive) or int(r.team) == int(player.team):
			continue
		var chest: Vector3 = r.global_position + Vector3(0, 1.1, 0)
		var d: float = eye.distance_to(chest) - (6.0 if r == target else 0.0)
		if d < best_d:
			var seen: Dictionary = view.combat.trace(player, eye, (chest - eye).normalized(), eye.distance_to(chest) + 0.5)
			if seen.robot == r:
				best = r
				best_d = d
	return best

func _intruder() -> bool:
	var heart: Vector3 = view.castles[int(player.team)].heart
	for r in view.combat.robots:
		if is_instance_valid(r) and not r.has_meta("is_heart") and bool(r.alive) and int(r.team) != int(player.team) and r.global_position.distance_to(heart) < INTRUDER:
			return true
	return false

## Para onde apontar: o robô que se combate; perto do castelo inimigo, o coração (se se vê) ou a
## porta selada — ou o tijolo inimigo que estiver no caminho do tiro até ela.
func _pick_aim() -> void:
	_aim = null
	_clear = false
	var eye: Vector3 = player.eye()
	var team: int = int(player.team)
	var enemy = view.castles[1 - team]
	var heart = view.hearts.get(1 - team)
	# Castelo inimigo sem tijolos e o coração à vista: ataca-o (a não ser que haja um robô mesmo em cima).
	if objective == SIEGE and heart != null and bool(heart.alive) and int(enemy.alive_count) == 0 and (target == null or eye.distance_to(target.global_position) > 12.0):
		var hc: Vector3 = heart.center()
		if eye.distance_to(hc) < 52.0 and heart.exposed_to(eye):
			_aim = hc
			_clear = true
			_aim_tol = clampf(atan2(0.5, eye.distance_to(hc)), 0.012, 0.2)
			return
	if target != null:
		var chest: Vector3 = target.global_position + Vector3(0, 1.05, 0)
		_aim = chest
		_clear = _lost <= 0.0
		_aim_tol = clampf(atan2(0.45, eye.distance_to(chest)), 0.012, 0.25)
		return
	if int(enemy.alive_count) == 0:
		_brick = -1
		if heart != null and bool(heart.alive) and heart.exposed_to(eye) and eye.distance_to(heart.center()) < 52.0:
			_aim = heart.center()
			_clear = true
			_aim_tol = clampf(atan2(0.5, eye.distance_to(_aim)), 0.012, 0.2)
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
	for s in 2:
		var id: String = String(kit.slots[s])
		if kit.ready(s) and _worth(id, shot, dist) and kit.use(s, view.abilities.aim_target(player, id)):
			casts += 1
			return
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
	return shot and dist <= float(SiegePowers.cast(id).get("range", 30.0))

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
	if _shopped or player.global_position.distance_to(player._spawn) > 6.0:
		return
	_shopped = true
	var kit = player.kit
	for id in wants:
		if kit.owned.has(id):
			continue
		if kit.can_buy(id):
			var slot: int = 0 if SiegePowers.price(String(kit.slots[0])) <= SiegePowers.price(String(kit.slots[1])) else 1
			kit.buy(id, slot)
		return

# ---------------------------------------------------------------- andar e mirar

func _goal_point() -> Vector3:
	var team: int = int(player.team)
	match objective:
		SIEGE:
			var enemy = view.castles[1 - team]
			# Sem ver o tijolo que anda a partir, vai até ele; sem tijolos, ao corredor do coração.
			if int(enemy.alive_count) > 0 and _brick >= 0 and _unseen > 1.5:
				return view.nav.closest(enemy.positions[_brick])
			var across := Vector3(-enemy.front.z, 0.0, enemy.front.x)
			return enemy.door_point + enemy.front * 3.8 + across * _spot + Vector3(0, -1.3, 0)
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
		if _path_i == _path.size() - 1 and dir.length() < ARRIVE:
			dir = Vector3.ZERO
			if objective == ADVANCE and _leg < ROUTES[route].size():
				_leg += 1
				_repath = 0.0
		elif dir.length() > 0.01:
			dir = dir.normalized()
	if state == FIGHT and target != null:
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
	var dy: float = wrapf(want_yaw - float(player.yaw), -PI, PI)
	player.yaw = float(player.yaw) + clampf(dy * 10.0 * dt, -TURN * dt, TURN * dt)
	var dp: float = want_pitch - float(player.pitch)
	player.pitch = clampf(float(player.pitch) + clampf(dp * 10.0 * dt, -4.0 * dt, 4.0 * dt), -1.3, 1.3)
