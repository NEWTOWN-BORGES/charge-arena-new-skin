extends RefCounted
## O rival da LUTA, por níveis (Rules.BRAINS): carrega nos mesmos botões que tu. Aproxima-se, encadeia golpes, defende quando te vê a
## atacar, troca quando está a levar, castiga quem falha, carrega energia ao longe, chama os suportes para continuar um combo,
## muda de líder, desperta e guarda a ultimate para quando ela entra.

const Rules = preload("res://scripts/fight/fight_rules.gd")

var game
var team := 1
var level := 1
var _n: Dictionary
var _next := 0.0
var _plan := "aproxima"
var _plan_t := 0.0
var _guard_for := 0.0
var _react := 0.0
var _seen := ""
var _around := 1.0
var _last_pilot := -1
var _last_blow := -1
var _route := Vector2.ZERO
var _taken := 0                        # os golpes que já levou deste combo
var _flee_at := 99                     # ao fim de quantos foge
var _dice := RandomNumberGenerator.new()

func setup(p_game, p_team: int, p_level: int) -> void:
	game = p_game
	team = p_team
	level = clampi(p_level, 0, 2)
	_n = Rules.BRAINS[level]
	_dice.randomize()

func _luck(p: float) -> bool:
	return _dice.randf() < p

func think(dt: float) -> void:
	var f = game.leader(team)
	var enemy = f.foe()
	var side: Dictionary = game.sides[team]
	_next -= dt
	_plan_t -= dt
	_guard_for -= dt
	f.go = Vector3.ZERO
	f.lean = _route
	f.charging = false
	f.guarding = _guard_for > 0.0
	# A levar: foge, se tiver com quê e se for capaz.
	if f.trapped():
		_flee(f, side)
		if f.state == "voa" and _luck(float(_n.defende) * (0.2 if f.position.y < 0.7 and f.vel.y < 0.0 else 0.06)):
			f.press("salto")
		return
	_taken = 0
	if game.can_awake(team) and _luck(dt * (0.8 + level)):
		game.awaken(team)
		return
	var gap: float = f.far()
	var d: Vector3 = enemy.position - f.position
	var way: Vector3 = Vector3(d.x, 0, d.z).normalized() if gap > 0.05 else f.ahead()
	# O que o rival está a fazer, visto com o atraso de quem reage.
	if enemy.state != _seen:
		_seen = enemy.state
		_react = float(_n.reage) * _dice.randf_range(0.7, 1.3)
	_react -= dt
	var threat: bool = enemy.state in ["ataque", "investida", "ult"] or (enemy.state == "abilidade" and float(Rules.POWERS.get(enemy.power, {}).get("longe", 0.0)) < 99.0)
	if threat and gap < (9.0 if enemy.state in ["investida", "ult"] else enemy.reach() + 1.6) and _react <= 0.0 and f.state in ["livre", "guarda", "energia"] and _guard_for <= 0.0:
		_react = 0.4
		if _luck(float(_n.defende)):
			_guard_for = _dice.randf_range(0.35, 0.8)
			f.guarding = true
			return
		if _luck(float(_n.defende) * 0.6):
			f.press("salto")
	if f.state == "ataque":
		_combo(f, enemy, side)
		return
	if f.state in ["abilidade", "ult", "investida", "disparo"] or f.busy() or _guard_for > 0.0:
		return
	# Castigar: o rival falhou, está a carregar ou de guarda partida.
	var open: bool = enemy.state in ["quebrada"] or (enemy.state == "energia" and gap > 2.0) or (enemy.state == "ataque" and enemy.clip_t > enemy.hit_at() + 0.12 and not enemy.connected) or enemy.state == "atingido"
	if open and _luck(dt * 9.0 * float(_n.castiga)):
		if side.energy >= Rules.ULT_COST and gap < 9.0 and _luck(0.7):
			f.press("ult")
			return
		if gap < f.reach() + 0.6:
			f.press("ataque")
		else:
			f.press("investida")
			f.press("ataque")
		return
	if _plan_t <= 0.0:
		_choose(side, gap)
	if f.gardener() and gap < 3.4 and _plan in ["aproxima", "investe", "rodeia", "foge"]:
		# O BROTO não gosta de os ter em cima: sopra-os para longe ou foge a surfar.
		if _next <= 0.0:
			_next = float(_n.pausa) * _dice.randf_range(0.5, 1.2)
			if side.energy > 12.0 and _luck(0.35 + 0.15 * level):
				f.lean = Vector2(0, -1)
				f.press("investida")
			else:
				_route = [Vector2.ZERO, Vector2(0, 1), Vector2(0, -1), Vector2(1, 0)][_dice.randi() % 4]
				f.press("ataque")
		else:
			f.go = (-way + way.cross(Vector3.UP) * _around * 0.6).normalized()
		return
	if f.ninja() and _shadow(f, enemy, side, gap, way, dt):
		return
	match _plan:
		"aproxima":
			f.go = (way * (1.0 if not f.gardener() or gap > float(f.kit.distancia) else -0.25) + way.cross(Vector3.UP) * _around * 0.35).normalized()
			if gap < f.reach():
				if _next <= 0.0:
					_next = float(_n.pausa) * _dice.randf_range(0.5, 1.4)
					_route = [Vector2.ZERO, Vector2(0, 1), Vector2(0, -1), Vector2(1, 0)][_dice.randi() % 4]
					f.press("ataque")
				else:
					f.go = way.cross(Vector3.UP) * _around * 0.6
		"investe":
			if f.gardener():
				_plan = "aproxima"
			elif side.energy > 12.0:
				if f.ninja():
					f.lean = Vector2.ZERO            # a direito; de lado são os passos de sombra
				f.press("investida")
				f.press("ataque")
			_plan_t = 0.0
		"rodeia":
			f.go = (way.cross(Vector3.UP) * _around + way * (0.35 if gap > 6.0 else -0.35)).normalized() * 0.8
			if _next <= 0.0 and gap > 4.5:
				_next = _dice.randf_range(0.5, 1.1)
				f.press("disparo")
				if _luck(0.5):
					f.press("disparo")
		"carrega":
			if gap > 5.5 and side.energy < Rules.ENERGY - 4.0:
				f.charging = true
			else:
				_plan_t = 0.0
		"abilidade":
			_use_power(f, side, gap)
			_plan_t = minf(_plan_t, 0.1)
		"foge":
			f.go = (-way + way.cross(Vector3.UP) * _around * 0.5).normalized()
			if gap > 8.0:
				_plan_t = 0.0
	# Os suportes: para ajudar a aproximar-se, ou para tirar pressão.
	if _luck(dt * (0.10 + 0.14 * level)):
		_call(side)
	if side.lead_wait <= 0.0 and _luck(dt * 0.05 * (1 + level)) and gap > 3.0:
		_change(side)

## Decide uma vez por combo se foge e ao fim de quantos golpes; se ele se arrasta, volta a pensar nisso. Com trocas troca, senão
## gasta a energia, senão chama um assistente.
func _flee(f, side: Dictionary) -> void:
	var blows: int = game.sides[1 - team].combo
	if blows != _taken:
		if _taken == 0 or blows < _taken or blows % 9 == 0:
			_flee_at = blows + _dice.randi_range(0, 4) if _luck(float(_n.troca)) else 99
		_taken = blows
	if blows < _flee_at or f.hurt_age < float(_n.reage) * 0.4:
		return
	_flee_at = 99
	if side.swaps >= 1.0 and _luck(0.85):
		f.press("guarda")
	elif side.free_wait <= 0.0 and side.energy >= Rules.FREE_COST:
		f.press("energia")
	else:
		for slot in 3:
			if game.rescue(team, slot):
				return
		f.press("guarda")

## O que só o FAÍSCA faz: atira kunais enquanto corre para o rival, e a quem se fecha na guarda aparece-lhe nas costas.
func _shadow(f, enemy, side: Dictionary, gap: float, _way: Vector3, dt: float) -> bool:
	if enemy.state == "guarda" and gap < 5.0 and side.energy > 14.0 and _luck(dt * (1.0 + 1.6 * level)):
		f.lean = Vector2(1.0 if _luck(0.5) else -1.0, 0)
		f.press("investida")
		f.press("ataque")
		return true
	if _plan == "aproxima" and gap > 3.8 and gap < 10.0 and _luck(dt * (0.7 + 0.5 * level)):
		f.press("disparo")
		return true
	return false

func _choose(side: Dictionary, gap: float) -> void:
	_around = 1.0 if _luck(0.5) else -1.0
	var worth := {"aproxima": 2.2, "investe": 1.2 if gap > 4.0 else 0.0, "rodeia": 1.0, "carrega": 0.0, "abilidade": 0.0, "foge": 0.25}
	if game.leader(team).ninja():
		worth.investe = 2.4 if gap > 3.6 else 0.0      # a força dele é estar em cima do rival
		worth.rodeia = 0.7
		worth.foge = 0.15
	if side.energy < 45.0 and gap > 5.0:
		worth.carrega = 2.4
	elif side.energy < Rules.ULT_COST and gap > 8.0:
		worth.carrega = 1.6
	if side.energy >= 30.0:
		worth.abilidade = 1.1 + 0.4 * level
	if side.energy >= Rules.ULT_COST:
		worth.abilidade *= 0.5
		worth.aproxima += 1.0
	var sum := 0.0
	for key in worth:
		sum += worth[key]
	var at := _dice.randf() * sum
	for key in worth:
		at -= worth[key]
		if at <= 0.0:
			_plan = key
			break
	_plan_t = {"aproxima": 1.6, "rodeia": 1.3, "carrega": 1.7, "foge": 0.9}.get(_plan, 0.4) * _dice.randf_range(0.7, 1.4)

func _use_power(f, side: Dictionary, gap: float) -> void:
	var keys := ["a", "b"]
	keys.shuffle()
	for key in keys:
		var p: Dictionary = Rules.POWERS[f.kit[key]]
		if side.energy < float(p.custo) or gap > float(p.longe) or gap < float(p.get("perto", 0.0)):
			continue
		if f.kit[key] == "cura" and side.life > Rules.LIFE * 0.75:
			continue
		if f.kit[key] == "couraca" and f.armor > 0.0:
			continue
		f.press(key)
		return

## A meio de um combo: continua, muda-lhe o fim, e gasta o que tiver enquanto está a entrar.
func _combo(f, _enemy, side: Dictionary) -> void:
	# Uma decisão por golpe, não uma por imagem enquanto se vê o impacto.
	if f.id == _last_pilot and f.blows == _last_blow:
		return
	if f.clip_t < f.hit_at() + (0.03 if f.connected else 0.075):
		return
	_last_pilot = f.id
	_last_blow = f.blows
	if not f.connected:
		if _luck(0.35):
			f.press("ataque")
		return
	var hits := int(side.combo)
	var marks: int = game.marks.many(f.foe())
	if marks >= 3 and _luck([0.05, 0.16, 0.34][level]) or marks == 2 and hits > 9 and _luck(0.03 * level):
		f.press("remate")
		return
	if side.energy >= Rules.ULT_COST and hits > 4 and _luck(0.10 + 0.10 * level):
		f.press("ult")
		return
	if side.energy >= 34.0 and hits > 6 and _luck(0.05 + 0.05 * level):
		_use_power(f, side, f.far())
		return
	if hits > 3 and _luck(0.012 + 0.022 * level):
		_call(side)
	if _luck([0.53, 0.80, 0.94][level]):
		f.press("ataque")

func _call(side: Dictionary) -> void:
	if game.clock > Rules.ROUND_TIME - 3.0:
		return      # primeiro medem-se os dois
	for slot in [1, 2, 0]:
		if slot != side.lead and side.wait[slot] <= 0.0 and game.call_support(team, slot):
			return

func _change(side: Dictionary) -> void:
	for slot in [0, 1, 2]:
		if slot != side.lead and _luck(0.6) and game.change_leader(team, slot):
			return
