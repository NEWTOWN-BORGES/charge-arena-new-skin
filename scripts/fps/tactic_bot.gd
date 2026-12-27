extends "res://scripts/fps/fps_bot.gd"
## Um bot do TÁTICO: luta como o rival do duelo (fps_bot.gd), e fora do combate cumpre o plano da ronda: atacar um local,
## levar e plantar o núcleo, guardar o seu local, retomar e desarmar; e usa as abilidades do seu robô.

const Rules2 = preload("res://scripts/fps/tactic_rules.gd")
const Map = preload("res://scripts/fps/tactic_map.gd")

var id := 0
var site := "A"
var slot := 0
var _pick_in := 0.0
var _ability_in := 3.0
var _wait := 0.0
var _blind := 0.0

func setup_team(p_me, p_game, p_level: int, p_id: int) -> void:
	me = p_me
	duel = p_game
	map = duel.map
	level = clampi(p_level, 0, 2)
	id = p_id
	_dice.randomize()

func fresh() -> void:
	super.fresh()
	foe = null
	_blind = 0.0
	_ability_in = _dice.randf_range(2.0, 7.0)
	_wait = _dice.randf_range(0.0, 2.5)

## O plano da ronda: os atacantes vão todos ao mesmo local; os defensores repartem-se (dois em A, um em B, dois em C).
func plan(target: String, guard: int) -> void:
	slot = id % 5
	if duel.info[id].team == duel.attack:
		site = target
	else:
		site = ["A", "C", "B", "A", "C"][guard % 5]
		if guard == 1:
			slot = 0

func attacking() -> bool:
	return duel.info[id].team == duel.attack

func blinded(seconds: float) -> void:
	_blind = maxf(_blind, seconds * 0.9)
	seeing = 0.0

func rotate(target: String) -> void:
	site = target
	route = PackedVector3Array()
	if mood != "luta":
		mood = "procura"

func on_planted() -> void:
	if not attacking():
		site = duel.spike.site
	route = PackedVector3Array()
	if mood != "luta":
		mood = "procura"

func _physics_process(dt: float) -> void:
	if me == null or not me.alive or duel.frozen or duel.phase != "joga":
		if me != null:
			me.wish.fire = false
			me.wish.move = Vector2.ZERO
		return
	_wait = maxf(_wait - dt, 0.0)
	_pick_in -= dt
	if _pick_in <= 0.0:
		_pick_in = 0.2
		_pick()
	if _blind > 0.0:
		_blind -= dt
		me.wish.fire = false
		me.wish.move = Vector2(sin(_blind * 5.0), -0.6)
		return
	_objective(dt)
	if foe != null and foe.alive:
		super._physics_process(dt)
	else:
		# Ninguém à vista para combater: só andar e olhar em frente.
		known_age += dt
		_think -= dt
		if _think <= 0.0:
			_think = 0.25
			if arrived():
				_seek()
		_walk(dt, me.wish)
		_look_ahead(dt)
		me.wish.fire = false

## Parado a plantar, a desarmar ou à espera: não anda (nem salta por julgar que ficou preso).
func _walk(dt: float, wish) -> void:
	if duel.info[id].using or _wait > 0.0:
		_stuck = 0.0
		_last = me.global_position
		wish.move = Vector2.ZERO
		wish.run = false
		wish.lean = 0.0
		return
	super._walk(dt, wish)

## Aqui a vida não volta: depois de se tapar um pouco segue com o plano, e com o tempo a acabar nem se tapa.
func _decide() -> void:
	super._decide()
	var spike: Dictionary = duel.spike
	var urgent: bool = (spike.carrier == id and duel.left < 40.0) or (spike.planted and not attacking() and spike.timer < 25.0)
	if (mood == "tapado" and _hold <= 0.0 and me.gun.reload_t <= 0.0) or (urgent and mood != "luta" and mood != "procura"):
		mood = "procura"
		route = PackedVector3Array()
		_seek()

func _look_ahead(dt: float) -> void:
	var to := Vector3.ZERO
	if not arrived():
		to = route[mini(_leg, route.size() - 1)] - me.global_position
	else:
		to = Map.level(Map.WATCH[site]) - me.global_position
	if Vector2(to.x, to.z).length() < 0.3:
		return
	var turn := wrapf(atan2(-to.x, -to.z) - me.yaw, -PI, PI)
	me.wish.look(Vector2(-clampf(turn * minf(5.0 * dt, 1.0), -0.2, 0.2), clampf(me.pitch * minf(5.0 * dt, 1.0), -0.1, 0.1)))

## Quem combater: o rival à vista mais perto; senão, continua atrás do mesmo. Os revelados dizem onde estão.
func _pick() -> void:
	var best = null
	var near := 70.0
	for k in duel.enemies_of(id):
		var p = duel.pilots[k]
		var far: float = me.global_position.distance_to(p.global_position)
		if duel.info[k].seen > 0.0 and seeing <= 0.0 and far < 45.0:
			known = p.global_position
			known_age = 0.3
		if far >= near:
			continue
		var to: Vector3 = p.chest() - me.eye()
		if me.look_basis().z.angle_to(-to) > 1.15 and far > 5.0:
			continue
		if map.clear(me.eye(), p.chest()) or map.clear(me.eye(), p.eye()):
			best = p
			near = far
			if not attacking():
				duel.spotted(k)
	if best != null:
		if best != foe:
			seeing = minf(seeing, 0.05)
			foe = best
	elif foe == null or not foe.alive:
		foe = null
		for k in duel.enemies_of(id):
			var p = duel.pilots[k]
			if foe == null or p.global_position.distance_to(known) < foe.global_position.distance_to(known):
				foe = p

## Para onde ir quando não se está a lutar.
func _goal_point() -> Vector3:
	var spike: Dictionary = duel.spike
	if attacking():
		if spike.planted:
			return Map.level(Map.POSTS[spike.site][slot])
		if spike.carrier == id:
			return Map.level(Map.PLANTS[site][slot % 3])
		if spike.carrier < 0:
			var nearest := true
			for k in duel.allies_of(id):
				if duel.pilots[k].global_position.distance_to(spike.at) < me.global_position.distance_to(spike.at) - 0.1:
					nearest = false
			if nearest:
				return spike.at
		var lead: Vector3 = Map.PLANTS[site][(slot + 1) % 3]
		return Map.level(lead + Vector3(_dice.randf_range(-4, 4), 0, _dice.randf_range(-3, 5)))
	if spike.planted:
		return spike.at
	return Map.level(Map.HOLDS[site][slot % 3])

func _seek() -> void:
	var goal_at := _goal_point()
	var urgent: bool = duel.spike.planted or (attacking() and duel.spike.carrier == id) or (duel.left < 30.0 and attacking())
	if known_age < 5.0 and known.distance_to(me.global_position) < 14.0 and not urgent:
		super._seek()
		return
	_go(map.near(goal_at))
	if me.global_position.distance_to(goal_at) < 1.5 and not urgent:
		# A guardar: olha para de onde hão de vir.
		known = Map.level(Map.WATCH[site])
		known_age = 5.5

func _objective(dt: float) -> void:
	var data: Dictionary = duel.info[id]
	var spike: Dictionary = duel.spike
	data.using = false
	if attacking() and not spike.planted and spike.carrier == id:
		if Map.site_at(me.global_position) != "" and (seeing <= 0.0 or duel.left < 8.0):
			data.using = true
	elif not attacking() and spike.planted:
		var far: float = Vector2(me.global_position.x - spike.at.x, me.global_position.z - spike.at.z).length()
		if far < 1.6 and absf(me.global_position.y - spike.at.y) < 1.2 and (seeing <= 0.0 or spike.timer < 10.0):
			data.using = true
		elif far < 3.0 and arrived():
			_go(spike.at)
	_ability_in -= dt
	if _ability_in <= 0.0:
		_ability_in = _dice.randf_range(1.5, 4.0)
		_skills()

func _skills() -> void:
	var data: Dictionary = duel.info[id]
	var agent: Dictionary = Rules2.AGENTS[me.skin]
	var here: Vector3 = me.global_position
	var center: Vector2 = (Map.SITES[site] as Rect2).get_center()
	var at_site: bool = Vector2(here.x, here.z).distance_to(center) < 22.0
	var fighting: bool = seeing > 0.2 or known_age < 2.0
	var target: Vector3 = known if known_age < 6.0 else (Map.level(Map.WATCH[site]) if not attacking() else Map.level(Vector3(center.x, 0, center.y)))
	if data.ult >= Rules2.ULT_COST and (fighting or (attacking() and at_site and _dice.randf() < 0.3)):
		if duel.abilities.cast(id, "x", target):
			return
	for key in ["q", "e"]:
		if data[key] <= 0:
			continue
		var use := false
		var point: Variant = target
		match String(agent[key]):
			"cura":
				use = me.health < 60.0
			"couraca":
				use = fighting or at_site
			"salto", "piscar", "arpeu":
				use = mood == "foge"
				point = null
			"visor":
				use = not fighting and _dice.randf() < 0.3
				point = null
			"muro_vivo", "muro_ferro":
				use = not attacking() and fighting and here.distance_to(target) > 6.0
				point = here.lerp(target, 0.35)
			"abalo", "barril":
				use = fighting and here.distance_to(target) < 12.0
			_:
				use = (fighting and here.distance_to(target) < 24.0) or (attacking() and at_site and _dice.randf() < 0.4)
		if use and _dice.randf() < 0.7:
			duel.abilities.cast(id, key, point)
			return
