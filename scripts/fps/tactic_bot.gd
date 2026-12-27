extends "res://scripts/fps/fps_bot.gd"
## Um bot do TÁTICO: luta como o rival do duelo (fps_bot.gd) e, fora do combate, cumpre o que o chefe da equipa lhe dá
## (tactic_brain.gd): juntar-se, entrar, limpar um canto, guardar, rodar, retomar, desarmar, poupar. Foge do que está para cair,
## troca a baixa de quem morre ao lado e escolhe, das abilidades que tem, a que mais vale naquele momento.

const Rules2 = preload("res://scripts/fps/tactic_rules.gd")
const Map = preload("res://scripts/fps/tactic_map.gd")
const REACH := {"fumo": 21.0, "orbital": 43.0, "molotov": 23.0, "gravidade": 24.0, "barril": 21.0, "morteiro": 43.0, "fragmentacao": 27.0, "acido": 23.0, "gelo": 23.0, "emp": 29.0, "clarao": 17.0,
	"meteoros": 44.0, "trovoada": 41.0, "singularidade": 30.0, "bazuca": 45.0, "salva": 44.0}
const FROM_SKY := ["orbital", "morteiro", "meteoros", "trovoada", "emp", "salva"]

var id := 0
var job := {}                          # {at, look, run, hold}: o que o chefe quer agora
var _job_in := 0.0
var _pick_in := 0.0
var _ability_in := 3.0
var _blind := 0.0
var _flee := 0.0
var _noise_in := 0.0
var _lead_in := 0.0                    # sai-se da base uns atrás dos outros
var _low := false

func setup_team(p_me, p_game, p_level: int, p_id: int) -> void:
	me = p_me
	duel = p_game
	map = duel.map
	level = clampi(p_level, 0, 2)
	id = p_id
	_dice.randomize()

func chief():
	return duel.brains[duel.info[id].team]

func fresh() -> void:
	super.fresh()
	foe = null
	job = {}
	_job_in = 0.0
	_blind = 0.0
	_flee = 0.0
	_ability_in = _dice.randf_range(1.0, 3.0)
	_lead_in = _dice.randf_range(0.0, 1.4)

func attacking() -> bool:
	return duel.info[id].team == duel.attack

func blinded(seconds: float) -> void:
	_blind = maxf(_blind, seconds * 0.9)
	seeing = 0.0

## O chefe mudou o plano: larga-se o caminho que se levava.
func hurry() -> void:
	_job_in = 0.0
	route = PackedVector3Array()
	if mood != "luta":
		mood = "procura"

## Recuar já, mesmo a meio de uma luta.
func fall_back() -> void:
	_job_in = 0.0
	mood = "procura"
	job = chief().order(id)
	_go(job.at)
	_flee = 1.6

## Caiu alguém aqui ao lado: já se sabe de onde veio.
func avenge(at: Vector3) -> void:
	known = at
	known_age = 0.0
	_think = 0.0

func hear(at: Vector3, loud: float) -> void:
	super.hear(at, loud)
	if me.alive and me.global_position.distance_to(at) < loud:
		chief().heard(at, loud)

func _physics_process(dt: float) -> void:
	if me == null:
		return
	var wish = me.wish
	if not me.alive or duel.frozen or duel.phase != "joga" or duel.info[id].stun > 0.0:
		wish.fire = false
		wish.run = false
		wish.move = Vector2.ZERO
		if me.alive and id < duel.info.size():
			duel.info[id].using = false
		return
	_flee -= dt
	_noise_in -= dt
	_lead_in = maxf(_lead_in - dt, 0.0)
	_pick_in -= dt
	if _pick_in <= 0.0:
		_pick_in = 0.2
		_pick()
		if _dice.randf() < [0.35, 0.7, 1.0][level]:
			_dodge()
	if _blind > 0.0:
		_blind -= dt
		known_age += dt
		duel.info[id].using = false
		wish.fire = false
		wish.run = false
		wish.move = Vector2(sin(_blind * 5.0), -0.6)
		return
	_job_in -= dt
	if _job_in <= 0.0:
		_job_in = 0.3
		job = chief().order(id)
		if mood == "procura" and _flee <= 0.0 and flat(job.at, goal) > 1.4 and flat(job.at, me.global_position) > 1.0 and not _chasing():
			_go(job.at)
	_objective()
	_ability_in -= dt
	if _ability_in <= 0.0:
		_ability_in = _dice.randf_range(0.35, 0.8) * [2.2, 1.3, 1.0][level]
		if _skills():
			_ability_in = _dice.randf_range(1.2, 2.6) * [1.6, 1.1, 0.8][level]
	if duel.abilities.casting.has(id):
		_charge(dt, wish)
	elif foe != null:
		super._physics_process(dt)
	else:
		# Não há ninguém para combater: só o que falta fazer.
		known_age += dt
		_think -= dt
		if _think <= 0.0:
			_think = 0.25
			if arrived():
				_seek()
		_walk(dt, wish)
		var at := _gaze()
		_turn_to(dt, at if at != Vector3.INF else me.eye() + me.ahead() * 4.0, 4.0)
		wish.fire = false

static func flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## Quem guarda um canto já apontado reage mais depressa do que quem entra a correr.
func _see(dt: float, numbers: Array) -> void:
	super._see(dt, numbers)
	if not _seen or foe == null:
		return
	if me.flat_speed() < 1.2 and me.aim_way().angle_to(foe.chest() - me.eye()) < 0.45:
		seeing += dt * 0.7
	elif me.flat_speed() > 4.6:
		seeing -= dt * 0.35

func _chasing() -> bool:
	return known_age < 4.0 and known.distance_to(me.global_position) < 16.0 and chief().may_chase(id)

func _seek() -> void:
	if job.is_empty():
		return
	if _chasing() and _dice.randf() < 0.7:
		super._seek()
	elif flat(me.global_position, job.at) > 0.9 or absf(me.global_position.y - job.at.y) > 1.5:
		_go(job.at)
	else:
		_low = _dice.randf() < 0.3

## Aqui a vida não volta sozinha: depois de se tapar segue-se com o plano, e com pressa nem isso.
func _decide() -> void:
	super._decide()
	var spike: Dictionary = duel.spike
	var stage: String = chief().stage
	var rush: bool = (spike.carrier == id and duel.left < 35.0) or (spike.planted and not attacking() and spike.timer < 22.0) or stage in ["poupar", "fugir"]
	if (mood == "tapado" and _hold <= 0.0 and me.gun.reload_t <= 0.0) or (rush and mood in ["tapado", "foge"]):
		mood = "procura"
		route = PackedVector3Array()
		_seek()

func _walk(dt: float, wish) -> void:
	if duel.info[id].using or (_lead_in > 0.0 and seeing <= 0.0):
		_stuck = 0.0
		_last = me.global_position
		wish.move = Vector2.ZERO
		wish.run = false
		wish.lean = 0.0
		wish.low = duel.info[id].using and seeing <= 0.0
		return
	super._walk(dt, wish)
	if _flee > 0.0:
		wish.run = true
		wish.low = false
	elif mood == "procura" and not job.is_empty():
		wish.run = wish.run and bool(job.run)
		if arrived() and job.hold:
			wish.low = _low

# ---- para onde se olha

## Sem ninguém à vista: o canto que se guarda, ou para onde se vai. INF deixa a decisão ao rival do duelo.
func _gaze() -> Vector3:
	if job.is_empty() or known_age < 2.5:
		return Vector3.INF
	var near: bool = flat(me.global_position, job.at) < 9.0
	if arrived() or near or duel.info[id].using:
		var look: Vector3 = job.look
		var way: Vector3 = look - me.global_position
		if Vector2(way.x, way.z).length() < 1.0:
			return Vector3.INF
		way = way.rotated(Vector3.UP, sin(Time.get_ticks_msec() * 0.0009 + id * 1.7) * (0.22 if arrived() else 0.08))
		return me.global_position + way + Vector3(0, 1.3, 0)
	return me.eye() + (route[mini(_leg + 1, route.size() - 1)] - me.global_position).normalized() * 5.0

func _turn_to(dt: float, at: Vector3, quick: float) -> void:
	var to: Vector3 = at - me.eye()
	if to.length() < 0.05:
		return
	var turn := wrapf(atan2(-to.x, -to.z) - me.yaw, -PI, PI)
	var pitch := atan2(to.y, Vector2(to.x, to.z).length())
	var most := quick * 0.75 * dt
	me.wish.look(Vector2(-clampf(turn * minf(quick * dt, 1.0), -most, most), -clampf((pitch - me.pitch) * minf(quick * dt, 1.0), -most, most)))

func _aim(dt: float, wish, numbers: Array) -> void:
	if seeing <= 0.0:
		var at := _gaze()
		if at != Vector3.INF:
			_turn_to(dt, at, float(numbers[2]) * 0.7)
			wish.aim = arrived() and bool(job.hold) and level > 0 and me.global_position.distance_to(at) > 12.0
			return
	super._aim(dt, wish, numbers)

## A preparar a ultimate: olha para onde a vai largar e mexe-se de lado.
func _charge(dt: float, wish) -> void:
	known_age += dt
	_see(dt, LEVELS[level])
	wish.fire = false
	wish.run = false
	wish.aim = false
	wish.move = Vector2(sin(Time.get_ticks_msec() * 0.004 + id), 0.0)
	var at: Vector3 = foe.chest() if foe != null and seeing > 0.0 else (known + Vector3(0, 1.0, 0) if known_age < 6.0 else Vector3.INF)
	if at == Vector3.INF:
		at = _gaze()
	if at != Vector3.INF:
		_turn_to(dt, at, 11.0)

## No fim da preparação: onde está agora quem se queria apanhar.
func ult_point(skill: String, point: Variant) -> Variant:
	if not REACH.has(skill) and skill != "saque":
		return point
	var crowd: Array = chief().cluster(1.2)
	if crowd[1] > 0 and _reaches(skill, crowd[0]):
		return Map.level(crowd[0]) if skill != "bazuca" else crowd[0] + Vector3(0, 0.6, 0)
	return known if known_age < 2.0 else point

# ---- os tiros

func _shoot(dt: float, wish, numbers: Array) -> void:
	var data: Dictionary = duel.info[id]
	if data.laser > 0.0:
		wish.fire = false
		return
	if seeing <= 0.0 and _burst <= 0.0:
		var to: Vector3 = known + Vector3(0, 1.2, 0) - me.eye()
		if data.ghost > 0.0 and known_age < 2.5 and me.aim_way().angle_to(to) < 0.08:
			_burst = 0.5                      # as balas atravessam a parede: dispara para onde o sabe
		elif _noise_in <= 0.0 and arrived() and chief().jobs.has(id) and chief().jobs[id].noise and attacking() and chief().stage in ["juntar", "entrar"]:
			_noise_in = _dice.randf_range(0.8, 1.9)
			_burst = _dice.randf_range(0.2, 0.5)
	super._shoot(dt, wish, numbers)

## Quem combater: o rival à vista mais perto; senão, continua atrás do mesmo. O que se vê conta-se ao chefe.
func _pick() -> void:
	var best = null
	var near := 70.0
	var team: int = duel.info[id].team
	for k in duel.enemies_of(id):
		var p = duel.pilots[k]
		var far: float = me.global_position.distance_to(p.global_position)
		if duel.info[k].seen > 0.0:
			chief().saw(k)
			if seeing <= 0.0 and far < 45.0 and far < known.distance_to(me.global_position) + 8.0:
				known = p.global_position
				known_age = minf(known_age, 0.3)
		if far >= 70.0:
			continue
		var to: Vector3 = p.chest() - me.eye()
		if me.look_basis().z.angle_to(-to) > 1.15 and far > 5.0:
			continue
		if map.clear(me.eye(), p.chest()) or map.clear(me.eye(), p.eye()):
			duel.spotted(k, team)
			if far < near:
				best = p
				near = far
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

# ---- o núcleo e os perigos

func _objective() -> void:
	var data: Dictionary = duel.info[id]
	var spike: Dictionary = duel.spike
	var here: Vector3 = me.global_position
	data.using = false
	if _flee > 0.0:
		return
	if attacking() and not spike.planted and spike.carrier == id:
		if Map.site_at(here) == chief().site and chief().stage == "entrar" and (seeing <= 0.0 or duel.left < 8.0) and (flat(here, job.at) < 2.0 or duel.left < 14.0 or (spike.plant > 0.0)):
			data.using = true
	elif not attacking() and spike.planted and chief().defuser == id:
		var far := flat(here, spike.at)
		if far < 1.5 and absf(here.y - spike.at.y) < 1.2:
			# Com o rival à vista larga e luta, a não ser que já falte pouco.
			data.using = seeing <= 0.25 or spike.timer < 9.5 or (spike.defuse > Rules2.DEFUSE_TIME - 1.5)
		elif far < 3.0 and arrived():
			_go(spike.at)

## Está para cair ali alguma coisa, ou já arde: sai-se para o lado que estiver livre.
func _dodge() -> void:
	if _flee > 0.0:
		return
	var team: int = duel.info[id].team
	var here: Vector3 = me.global_position
	var bad: Vector3 = duel.abilities.danger(here, team)
	if bad == Vector3.INF:
		return
	var away := Vector3(here.x - bad.x, 0, here.z - bad.z)
	away = away.normalized() if away.length() > 0.2 else Vector3(1, 0, 0).rotated(Vector3.UP, _dice.randf() * TAU)
	for turn in [0.0, 0.6, -0.6, 1.2, -1.2, 1.9, -1.9, PI]:
		for far in [6.0, 4.0]:
			var spot: Vector3 = map.near(here + away.rotated(Vector3.UP, turn) * far)
			if flat(spot, here) > 2.0 and duel.abilities.danger(spot, team) == Vector3.INF and map.ray(here + Vector3(0, 0.9, 0), spot + Vector3(0, 0.9, 0)).is_empty():
				_go(spot)
				_flee = 0.9
				return

# ---- as abilidades

func _reaches(skill: String, point: Vector3) -> bool:
	var from: Vector3 = me.eye()
	if from.distance_to(point) > float(REACH.get(skill, 30.0)):
		return false
	if FROM_SKY.has(skill):
		return true
	var up := point + Vector3(0, 0.9, 0)
	if map.ray(from, up).is_empty():
		return true
	if skill in ["bazuca", "saque", "clarao", "singularidade"]:
		return false
	# Atirado em arco, por cima do que estiver no meio.
	var top := from.lerp(up, 0.5) + Vector3(0, 3.6, 0)
	return map.ray(from, top).is_empty() and map.ray(top, up).is_empty()

## Usa a abilidade que mais vale agora. Devolve se usou.
func _skills() -> bool:
	var data: Dictionary = duel.info[id]
	var boss = chief()
	var task: Dictionary = boss.task_of(id)
	if not task.is_empty():
		if data[task.slot] <= 0 or duel.abilities.skill_of(id, task.slot) != task.skill or boss.stage_t > 14.0:
			boss.done(task)
		elif _reaches(task.skill, task.point):
			boss.done(task)
			if duel.abilities.cast(id, task.slot, task.point):
				return true
	if level == 0 and _dice.randf() < 0.45:
		return false
	var best := 0.5
	var slot := ""
	var point: Variant = null
	for key in ["x", "c", "e", "q"]:
		if not duel.abilities.ready_to(id, key):
			continue
		var skill: String = duel.abilities.skill_of(id, key)
		var worth: Array = _worth(String(data.last) if skill == "eco" else skill, boss)
		if float(worth[0]) * _dice.randf_range(0.85, 1.15) > best:
			best = worth[0]
			slot = key
			point = worth[1]
	return slot != "" and duel.abilities.cast(id, slot, point)

## Quanto vale uma abilidade agora (0 a 1) e para onde apontá-la.
func _worth(skill: String, boss) -> Array:
	var data: Dictionary = duel.info[id]
	var spike: Dictionary = duel.spike
	var here: Vector3 = me.global_position
	var far := here.distance_to(known)
	var fight: bool = seeing > 0.15
	var hidden: bool = not fight and known_age < 3.0          # sabe-se dele, mas não se vê
	var hurt: bool = me.health < 58.0
	var going: bool = boss.stage in ["entrar", "retomar"] and boss.stage_t < 9.0
	var holding: bool = boss.stage in ["defender", "guardar"] and arrived() and flat(here, job.at) < 3.0
	var working: bool = data.using or (boss.defuser == id and flat(here, spike.at) < 3.0)
	var crowd: Array = boss.cluster()
	var mates := 0
	for k in duel.allies_of(id):
		if k != id and duel.pilots[k].global_position.distance_to(here) < 11.0:
			mates += 1
	var defused: bool = attacking() and spike.planted and spike.defuser >= 0
	# Do lado de onde hão de vir.
	var toward: Vector3 = (job.look - here) if not job.is_empty() else me.ahead()
	toward = Vector3(toward.x, 0, toward.z).normalized()
	var rushed: bool = not attacking() and not spike.planted and boss.jobs.has(id) and boss.heat_of()[boss.jobs[id].site] >= 1.5
	var door: Vector3 = Map.level(boss.GATES[boss.jobs[id].site][boss.jobs[id].gate][1]) if boss.jobs.has(id) else here
	match skill:
		"cura":
			for k in duel.allies_of(id):
				if duel.pilots[k].health < 55.0 and duel.pilots[k].global_position.distance_to(here) < 8.5 and not fight:
					return [0.9, null]
			return [0.75 if hurt else 0.0, null]
		"solda":
			return [0.85 if hurt and not fight else 0.0, null]
		"couraca":
			return [0.8 if (fight or going) and data.armor < 26.0 else 0.0, null]
		"reconstrucao":
			return [0.75 if (fight or going) and data.armor < 30.0 else 0.0, null]
		"florescer":
			for k in duel.team_of(id):
				if not duel.pilots[k].alive and duel.pilots[k].global_position.distance_to(here) < 17.0:
					return [1.0 if not fight else 0.7, null]
			return [0.6 if hurt and mates > 0 and not fight else 0.0, null]
		"bigornas", "sobrecarga":
			return [0.9 if mates > 0 and (going or fight) else (0.6 if fight else 0.0), null]
		"contas":
			return [0.85 if going or (not fight and boss.foes() >= 2 and boss.stage != "juntar" and known_age > 4.0) else 0.0, null]
		"visor":
			return [0.7 if not fight and (hidden or going or rushed) else 0.0, null]
		"salto":
			return [0.8 if mood == "foge" and hurt else (0.62 if going and boss.jobs[id].role == "ASSALTO" and not boss.jobs[id].inside else 0.0), null]
		"piscar":
			if hurt and fight and mood == "foge" and not arrived():
				return [0.85, route[mini(_leg + 1, route.size() - 1)]]
			return [0.0, null]
		"arpeu":
			if fight or job.is_empty() or flat(here, job.at) < 18.0 or not job.run or arrived():
				return [0.0, null]
			var hit: Dictionary = map.ray(me.eye(), me.eye() + me.aim_way() * 24.0)
			return [0.6 if not hit.is_empty() and me.eye().distance_to(hit.position) > 11.0 and me.aim_way().angle_to(route[_leg] - here) < 0.5 else 0.0, null]
		"molotov", "acido", "gelo", "fragmentacao", "barril", "morteiro", "gravidade", "meteoros", "trovoada", "singularidade":
			var big: bool = Rules2.ULT_ICONS.has(skill)
			if defused and _reaches(skill, spike.at):
				return [1.0, spike.at]
			if crowd[1] >= 2 and here.distance_to(crowd[0]) > 7.0 and _reaches(skill, crowd[0]):
				return [0.95, Map.level(crowd[0])]
			if big and going and attacking() and flat(here, boss.center(boss.site)) < 40.0 and _reaches(skill, Map.level(boss.center(boss.site))):
				return [0.7, Map.level(boss.center(boss.site))]
			if rushed and here.distance_to(door) > 6.0 and _reaches(skill, door):
				return [0.75 if big else 0.65, door]
			if (hidden or (fight and skill != "gravidade")) and far > 6.5 and _reaches(skill, known):
				return [0.6 if big else (0.75 if hidden else 0.6), Map.level(known)]
			return [0.0, null]
		"fumo", "orbital":
			if working and not fight:
				return [0.95, spike.at if spike.planted else here]
			if hurt and fight and far > 6.0:
				return [0.75, Map.level(here.lerp(known, 0.45))]
			if rushed and _reaches(skill, door):
				return [0.6, door]
			return [0.0, null]
		"clarao":
			return [0.8 if hidden and far > 4.0 and far < 17.0 and _reaches(skill, known) else 0.0, known]
		"muro_vivo", "muro_ferro", "muralhas":
			if hurt and fight and far > 5.0:
				return [0.85, Map.level(here + (known - here).normalized() * 2.6)]
			if working:
				return [0.75, Map.level(here + toward * 3.0)]
			if rushed and flat(here, door) < 13.0:
				return [0.65, door]
			return [0.0, null]
		"armadilha":
			return [0.8 if holding else 0.0, door if flat(here, door) < 6.8 else Map.level(here + toward * 5.5)]
		"torre":
			return [0.8 if holding or rushed else (0.6 if fight else 0.0), Map.level(here + toward * 2.5)]
		"sentinelas":
			return [0.85 if rushed or (holding and spike.planted) or (fight and mates < 2) else 0.0, Map.level(here + toward * 2.5)]
		"drone":
			return [0.8 if fight or going or rushed else 0.0, null]
		"abalo", "rajada_ar":
			return [0.8 if fight and far < 10.0 else 0.0, null]
		"choque":
			var close := 0
			for k in duel.enemies_of(id):
				if duel.pilots[k].global_position.distance_to(here) < 8.0 and map.clear(me.chest(), duel.pilots[k].chest()):
					close += 1
			return [minf(0.7 + 0.15 * close, 1.0) if close > 0 else 0.0, null]
		"emp":
			for list in [duel.abilities.turrets, duel.abilities.domes, duel.abilities.drones]:
				for thing in list:
					if thing.team != data.team and here.distance_to(thing.at) < 28.0:
						return [0.9, Map.level(thing.at)]
			if crowd[1] >= 2 and here.distance_to(crowd[0]) < 28.0:
				return [0.8, Map.level(crowd[0])]
			return [0.0, null]
		"cupula":
			return [0.95 if working and (spike.planted or boss.foes() > 0) else (0.65 if hurt and fight else 0.0), null]
		"espelho", "espinhos", "esponja":
			return [0.75 if fight and foe != null and foe.aim_way().angle_to(me.chest() - foe.eye()) < 0.3 else 0.0, null]
		"explosao", "certeiro":
			return [0.75 if data.arm == "" and (fight or hidden) else 0.0, null]
		"metralhadora", "iman", "perfurante", "ricochete":
			return [(0.8 if skill == "perfurante" and foe != null and duel.info[foe.id].armor > 10.0 else 0.68) if fight else 0.0, null]
		"fantasma":
			return [0.85 if hidden and far < 35.0 else 0.0, null]
		"laser":
			return [0.82 if fight and far < 34.0 else 0.0, null]
		"adrenalina":
			return [0.9 if data.slow > 0.0 or data.chill > 0.0 or data.hush > 0.0 else (0.65 if going or (fight and hurt) else 0.0), null]
		"dreno":
			if not fight or foe == null or far > 28.0:
				return [0.0, null]
			return [1.0 if duel.abilities.casting.has(foe.id) else (0.8 if duel.info[foe.id].ult >= 2 else 0.4), foe.global_position]
		"salva":
			var many := 0
			for k in duel.enemies_of(id):
				if duel.info[k].seen > 0.0 or (boss.seen.has(k) and boss.seen[k][0] < 0.6):
					many += 1
			return [0.95 if many >= 2 else (0.65 if many == 1 and fight else 0.0), Map.level(known)]
		"saque":
			return [0.85 if fight and far > 5.0 and far < 28.0 else 0.0, known]
		"raio_sol":
			return [0.85 if fight and far < 45.0 else (0.66 if hidden and far < 30.0 else 0.0), null]
		"bazuca":
			if crowd[1] >= 2 and here.distance_to(crowd[0]) > 8.0 and _reaches(skill, crowd[0]):
				return [1.0, crowd[0]]
			return [0.75 if fight and far > 9.0 else 0.0, known]
	return [0.0, null]
