extends Node3D
## O que fazem as abilidades e as ultimates do TÁTICO: as dos robôs, as compradas na ronda e as ultimates (tactic_rules.gd).
## Poças, muros, torres, quedas do céu, cúpulas, feixes e drones vivem aqui até se acabarem; o dano passa sempre pela partida
## (tactic_match.gd, damage) e o que se vê é todo de tactic_fx.gd. As ultimates preparam-se primeiro (Rules.WINDUP).

const Rules = preload("res://scripts/fps/tactic_rules.gd")
const Duel = preload("res://scripts/fps/fps_rules.gd")
const Look = preload("res://scripts/fps/tactic_fx.gd")
const BITE := 0.2                      # o fogo, o ácido e os feixes ferem às dentadas

var game
var look
var zones: Array = []          # {kind, at, radius, left, team, by, node, bite}
var walls: Array = []          # {node, left, team, tone}
var turrets: Array = []        # {node, gun, rotor, at, team, by, hp, cool, left, heavy, spin}
var drones: Array = []         # {node, gun, rotors, at, team, by, cool, left}
var strikes: Array = []        # {at, delay, radius, damage, team, by, kind, node}
var vortexes: Array = []       # {at, left, radius, team, by, node}
var domes: Array = []          # {at, radius, left, team, node}
var beams: Array = []          # {kind, by, left, bite, node}
var flares: Array = []         # {at, delay, by}
var casting := {}              # id -> {skill, left, point, seed}: a ultimate a preparar-se
var _queue: Array = []         # {t, call}: o que ainda vai no ar
var _dice := RandomNumberGenerator.new()
var _puff := 0.0
var last_point := Vector3.INF          # onde caiu a última (para os outros telemóveis a mostrarem no mesmo sítio)

func _ready() -> void:
	look = Look.new()
	look.name = "Efeitos"
	add_child(look)
	look.setup(game)

func clear() -> void:
	for list in [zones, walls, turrets, drones, strikes, vortexes, domes, beams]:
		for item in list:
			if item.get("node") != null and is_instance_valid(item.node):
				item.node.queue_free()
	zones = []
	walls = []
	turrets = []
	drones = []
	strikes = []
	vortexes = []
	domes = []
	beams = []
	flares = []
	casting = {}
	_queue = []
	look.clear()

func _after(seconds: float, call: Callable) -> void:
	_queue.append({"t": seconds, "call": call})

## Onde cai o que se aponta: o primeiro sítio sólido à frente, até `reach`, pousado no chão.
func aim_point(who, reach: float) -> Vector3:
	var from: Vector3 = who.eye()
	var way: Vector3 = who.aim_way()
	var hit: Dictionary = game.map.ray(from, from + way * reach)
	var at: Vector3 = hit.position - way * 0.3 if not hit.is_empty() else from + way * reach
	at.y = game.floor_under(at + Vector3(0, 0.2, 0))
	return at

func skill_of(id: int, slot: String) -> String:
	return String(game.info[id].extra) if slot == "c" else String(Rules.AGENTS[game.pilots[id].skin][slot])

func ready_to(id: int, slot: String) -> bool:
	var data: Dictionary = game.info[id]
	if data.hush > 0.0 or data.stun > 0.0 or casting.has(id):
		return false
	return data.ult >= Rules.ULT_COST if slot == "x" else (data[slot] > 0 and skill_of(id, slot) != "")

## Usa a abilidade `slot` ("q", "e", "c" a comprada, "x" a ultimate). `point`: para onde apontam os bots. Devolve se saiu.
func cast(id: int, slot: String, point: Variant = null, seed_value: int = -1) -> bool:
	var who = game.pilots[id]
	if not who.alive or game.frozen or game.phase != "joga" or who.busy or not ready_to(id, slot):
		return false
	var data: Dictionary = game.info[id]
	var skill := skill_of(id, slot)
	if seed_value < 0:
		seed_value = randi() & 0x7fffffff
	last_point = Vector3.INF
	if not play(id, skill, point, seed_value):
		return false
	if slot == "x":
		data.ult = 0
	else:
		data[slot] -= 1
		if slot == "c":
			data.extra = ""
			data.spent_extra = 0
		if skill != "eco":
			data.last = skill
	game.on_skill(id, slot, skill)
	if game.net.role == "client":
		game.net.cast.rpc_id(1, slot, last_point, seed_value)
	elif game.net.role == "host":
		game.net.others("replay", [id, skill, last_point, seed_value], id)
	return true

## Começa uma abilidade; as ultimates só saem no fim da preparação (release).
func play(id: int, skill: String, point: Variant, seed_value: int) -> bool:
	var who = game.pilots[id]
	if not Rules.ULT_ICONS.has(skill):
		_dice.seed = seed_value
		return _do(id, who, skill, point)
	casting[id] = {"skill": skill, "left": Rules.WINDUP, "point": point, "seed": seed_value}
	look.windup(who, skill, Rules.WINDUP, Rules.tone(skill))
	game.sound.at("carrega", who.chest(), 1.0, 20.0)
	return true

const REACH := {"meteoros": 45.0, "trovoada": 42.0, "singularidade": 32.0, "salva": 45.0, "saque": 32.0, "bazuca": 60.0}

## A ultimate sai. Quem manda (o anfitrião, ou tu sozinho) diz para onde; os outros telemóveis recebem o sítio certo.
func release(id: int, skill: String, point: Variant, seed_value: int) -> void:
	casting.erase(id)
	var who = game.pilots[id]
	if not who.alive:
		return
	if point == null and REACH.has(skill):
		point = aim_point(who, REACH[skill]) if skill != "bazuca" else _first_solid(who, 60.0)
	if game.net.role == "host":
		game.net.others("released", [id, skill, Vector3.INF if point == null else point, seed_value])
	_dice.seed = seed_value
	_do(id, who, skill, point)
	game.sound.at("solta", who.chest(), 0.9, 24.0)

func _first_solid(who, reach: float) -> Vector3:
	var from: Vector3 = who.eye()
	var hit: Dictionary = game.map.ray(from, from + who.aim_way() * reach)
	return hit.position if not hit.is_empty() else from + who.aim_way() * reach

## Um choque, um dreno ou um EMP a meio da preparação: a ultimate perde-se.
func interrupt(id: int) -> bool:
	if not casting.has(id):
		return false
	casting.erase(id)
	look.broken(game.pilots[id])
	game.sound.at("quebra", game.pilots[id].chest(), 1.0, 18.0)
	return true

# ---- as cúpulas

## Uma linha de um ponto ao outro entra ou sai de alguma cúpula? Devolve [onde, a cúpula] ou [].
func stopped(from: Vector3, to: Vector3) -> Array:
	var best := []
	var near := INF
	for d in domes:
		var c: Vector3 = d.at
		var way := to - from
		var far := way.length()
		if far < 0.01:
			continue
		way /= far
		var m := from - c
		var b := m.dot(way)
		var q: float = m.length_squared() - float(d.radius) * float(d.radius)
		var h: float = b * b - q
		if h < 0.0:
			continue
		var t := -b + sqrt(h) if q < 0.0 else -b - sqrt(h)
		if t > 0.02 and t < far and t < near:
			near = t
			best = [from + way * t, d]
	return best

func dome_hit(hit: Array) -> void:
	look.ripple(hit[1].node, hit[0])
	look.fx.star(hit[0], Rules.tone("cupula"), 0.8, 0.15)

# ---- o que cada uma faz

func _do(id: int, who, skill: String, point: Variant) -> bool:
	var team: int = game.info[id].team
	var mine: Dictionary = game.info[id]
	var tone: Color = Rules.tone(skill)
	var feet: Vector3 = who.global_position
	var sound = game.sound
	var at := func(reach: float) -> Vector3:
		last_point = point if point != null else aim_point(who, reach)
		return last_point
	# Atirado de quem o lança até ao sítio: devolve quantos segundos demora.
	var lob := func(spot: Vector3, node: Node3D, arc: float, speed: float, spin: float) -> float:
		var from: Vector3 = who.eye() + who.look_basis() * Vector3(0.2, -0.2, -0.5)
		var seconds := clampf(from.distance_to(spot) / speed, 0.28, 1.6)
		look.fly(node, from, spot, seconds, arc * clampf(from.distance_to(spot) / 16.0, 0.25, 1.4), tone, spin, false)
		sound.at("atira", from, 0.8, 9.0)
		return seconds
	match skill:
		# ---- as dos robôs
		"visor":
			for e in game.enemies_of(id):
				var to: Vector3 = game.pilots[e].chest() - who.eye()
				if to.length() < 32.0 and who.ahead().angle_to(Vector3(to.x, 0, to.z)) < 0.7:
					game.reveal(e, 3.0)
					look.ring(game.pilots[e].global_position + Vector3(0, 0.1, 0), 1.6, 0.5, 0.06, tone, 0.6)
			look.scan(feet, who.yaw, 32.0, tone)
			sound.at("visor", feet, 0.8, 14.0)
		"salto":
			var move: Vector2 = who.wish.move
			var way: Vector3 = Basis(Vector3.UP, who.yaw) * Vector3(move.x, 0, -move.y) if move.length() > 0.2 else who.ahead()
			who.shove = way.normalized() * 16.0 + Vector3(0, 2.2, 0)
			who.shove_t = 0.17
			look.burst_of_speed(feet, way.normalized(), tone)
			sound.at("rajada_ar", feet, 0.6, 9.0, 1.4)
		"molotov":
			var spot: Vector3 = at.call(24.0)
			var fly: float = lob.call(spot, _can(Color("7a4a22"), 0.09, 0.26), 2.2, 20.0, 14.0)
			_after(fly, func() -> void:
				_zone("fire", spot, 3.0, 6.5, team, id)
				look.explosion(spot, 1.5, tone)
				sound.at("explosao_longe", spot, 0.7, 12.0, 1.3))
		"fumo":
			var spot: Vector3 = at.call(22.0)
			var fly: float = lob.call(spot, _can(Color("8d949e"), 0.07, 0.2), 2.0, 22.0, 12.0)
			_after(fly, func() -> void:
				look.ring(spot + Vector3(0, 0.2, 0), 0.4, 3.6, 0.05, tone, 0.6)
				game.pour_smoke(spot))
		"orbital":
			var spot: Vector3 = at.call(45.0)
			look.landing(spot, 3.0, 0.4, tone)
			look.beam(spot + Vector3(0, 16, 0), spot, 0.16, tone, 0.5, 0.8)
			_after(0.35, func() -> void:
				look.tower(spot, 0.5, 3.2, 2.6, tone, 0.6)
				game.pour_smoke(spot))
			sound.at("orbital", spot, 0.8, 18.0)
		"gravidade":
			var spot: Vector3 = at.call(25.0)
			var fly: float = lob.call(spot, look.shell_of(0.18, tone, 1.2), 2.0, 20.0, 4.0)
			_after(fly, func() -> void: _zone("slow", spot, 4.5, 7.0, team, id))
		"muro_vivo":
			_wall(at.call(14.0), who.yaw, "vivo", team)
		"muro_ferro":
			_wall(at.call(14.0), who.yaw, "ferro", team)
		"cura":
			var healed := false
			for a in game.allies_of(id):
				var p = game.pilots[a]
				if p.global_position.distance_to(feet) < 9.0 and p.health < Duel.HEALTH:
					p.health = minf(p.health + 45.0, Duel.HEALTH)
					look.heal(feet, p.global_position, tone)
					healed = true
			if not healed:
				return false
			sound.at("cura", feet, 0.8, 12.0)
		"couraca":
			mine.armor = minf(mine.armor + 35.0, 60.0)
			look.aura(id, "couraca", tone, 1.2)
			look.ring(feet + Vector3(0, 0.8, 0), 2.0, 0.6, 0.06, tone, 0.4)
			sound.at("couraca", feet, 0.8, 10.0)
		"piscar":
			var to: Vector3 = at.call(8.0)
			for k in 6:
				var spot: Vector3 = feet.lerp(to, 1.0 - k * 0.15)
				spot.y = game.floor_under(spot + Vector3(0, 0.3, 0)) + 0.02
				if who._fits(spot, Duel.STAND):
					look.blink(feet, spot, tone)
					sound.at("dreno", feet, 0.9, 12.0, 1.3)
					who.global_position = spot
					who._was = spot
					who._is = spot
					return true
			return false
		"armadilha":
			_zone("trap", at.call(7.0), 1.6, 80.0, team, id)
		"torre":
			_turret(at.call(8.0), team, id, false)
		"clarao":
			var way: Vector3 = who.aim_way()
			var reach := 7.0
			var hit: Dictionary = game.map.ray(who.eye(), who.eye() + way * reach)
			var spot: Vector3 = hit.position - way * 0.3 if not hit.is_empty() else who.eye() + way * reach
			if point != null:
				spot = who.eye().lerp(point + Vector3(0, 1.4, 0), 0.8)
			lob.call(spot, _can(Color("e8e2d0"), 0.06, 0.16), 0.3, 26.0, 18.0)
			flares.append({"at": spot, "delay": 0.35, "by": id})
			sound.at("pino", spot, 0.8, 9.0)
		"arpeu":
			var hit: Dictionary = game.map.ray(who.eye(), who.eye() + who.aim_way() * 24.0)
			if hit.is_empty():
				return false
			var spot: Vector3 = hit.position + hit.normal * 0.7
			var to: Vector3 = spot - feet
			who.shove = to.normalized() * 19.0
			who.shove_t = clampf(to.length() / 19.0, 0.08, 1.0)
			look.bolts.stroke([look._mouth_of(who), hit.position], 0.03, tone, who.shove_t + 0.1)
			look.fx.impact(hit.position, -hit.normal, tone, "metal", 6, 0.6)
			sound.at("trepa", feet, 0.9, 9.0)
		"barril":
			var spot: Vector3 = at.call(22.0)
			var fly: float = lob.call(spot, _barrel(), 2.6, 15.0, 7.0)
			_strike(spot, fly, 3.8, 90.0, team, id, "barrel")
		"abalo":
			for e in game.enemies_of(id):
				var p = game.pilots[e]
				var to: Vector3 = p.global_position - feet
				if to.length() < 12.0 and who.ahead().angle_to(Vector3(to.x, 0, to.z)) < 0.8:
					p.shove = to.normalized() * 9.0 + Vector3(0, 4.0, 0)
					p.shove_t = 0.22
					game.info[e].slow = 2.5
					game.damage(e, 25.0, feet, id, "body")
			look.quake_line(feet, who.ahead(), tone)
			sound.at("explosao_longe", feet, 0.9, 16.0, 0.8)
		# ---- as ultimates
		"contas":
			for e in game.enemies_of(id):
				game.reveal(e, 7.0)
			mine.magnet = maxf(mine.magnet, 7.0)
			look.sweep_all(feet, tone, game.enemies_of(id), 7.0)
			sound.at("contas", feet, 1.0, 40.0)
		"salva":
			var marks := []
			for e in game.enemies_of(id):
				if game.info[e].seen > 0.0 or game.seen_by_team(e, team):
					marks.append(game.pilots[e].global_position)
			var mid: Vector3 = at.call(45.0)
			for k in range(marks.size(), 5):
				var a := _dice.randf() * TAU
				var r := sqrt(_dice.randf()) * 4.0
				marks.append(mid + Vector3(cos(a) * r, 0, sin(a) * r) if point != null or marks.is_empty() else marks[k % marks.size()] + Vector3(cos(a), 0, sin(a)) * 2.0)
			for k in marks.size():
				var spot: Vector3 = marks[k]
				spot.y = game.floor_under(spot + Vector3(0, 0.6, 0))
				_strike(spot, 1.25 + k * 0.12, 2.8, 75.0, team, id, "missile")
				look.later(k * 0.12, func() -> void:
					# Depois da largada, os cinco impactos já estão marcados, mesmo que o SALVO caia.
					if is_instance_valid(who) and is_instance_valid(who.robot):
						look.missile(who, spot, 1.25, tone))
			sound.at("salva", feet, 1.0, 34.0)
		"meteoros":
			var mid: Vector3 = at.call(45.0)
			look.sky_map(mid, 7.0, 3.2)
			for k in 13:
				var a := _dice.randf() * TAU
				var r := sqrt(_dice.randf()) * 6.2
				var spot := mid + Vector3(cos(a) * r, 0, sin(a) * r)
				spot.y = game.floor_under(spot + Vector3(0, 0.8, 0))
				_strike(spot, 1.0 + k * 0.17, 2.4, 65.0, team, id, "meteor")
			sound.at("meteoros", mid, 1.0, 40.0)
		"florescer":
			var best := -1
			for a in game.team_of(id):
				var p = game.pilots[a]
				if not p.alive and p.global_position.distance_to(feet) < 18.0:
					best = a
			var spot: Vector3 = game.pilots[best].global_position if best >= 0 else feet
			spot.y = game.floor_under(spot + Vector3(0, 0.4, 0))
			if best >= 0:
				game.revive(best, 75.0)
			_zone("garden", spot, 5.0, 8.0, team, id)
			sound.at("florescer", spot, 1.0, 26.0)
		"bigornas":
			for a in game.allies_of(id):
				game.info[a].armor = 50.0
				game.info[a].crystal = 8.0
				look.crystal(a, tone, 8.0)
			sound.at("cristal", feet, 1.0, 34.0)
		"singularidade":
			var spot: Vector3 = at.call(32.0) + Vector3(0, 1.2, 0)
			vortexes.append({"at": spot, "left": 3.0, "radius": 8.0, "team": team, "by": id, "node": look.black_hole(spot, 8.0, 3.05, tone)})
			look.bolts.stroke([look._mouth_of(who), spot], 0.07, tone, 0.3, 0.2)
			sound.at("vortice", spot, 1.0, 34.0)
		"sentinelas":
			var side: Vector3 = Basis(Vector3.UP, who.yaw).x
			for k in [-1.0, 1.0]:
				var spot: Vector3 = feet + who.ahead() * 2.5 + side * k * 1.8
				if point != null:
					spot = point + side * k * 1.8
				if not game.map.ray(feet + Vector3(0, 1, 0), spot + Vector3(0, 1, 0)).is_empty():
					spot = feet + side * k * 0.8
				spot.y = game.floor_under(spot + Vector3(0, 0.3, 0))
				_turret(spot, team, id, true)
			sound.at("sentinelas", feet, 1.0, 26.0)
		"trovoada":
			var mid: Vector3 = at.call(42.0)
			look.storm(mid, 6.0, 2.9, tone)
			for k in 11:
				var a := _dice.randf() * TAU
				var r := sqrt(_dice.randf()) * 5.5
				var spot := mid + Vector3(cos(a) * r, 0, sin(a) * r)
				spot.y = game.floor_under(spot + Vector3(0, 0.8, 0))
				_strike(spot, 0.7 + k * 0.2, 2.3, 48.0, team, id, "thunder")
			sound.at("trovoada", mid, 1.0, 40.0)
		"sobrecarga":
			for a in game.allies_of(id):
				if a == id or game.pilots[a].global_position.distance_to(feet) < 12.0:
					game.info[a].surge = 8.0
					look.pulse_of(a, tone, 8.0)
			sound.at("sobrecarga", feet, 1.0, 30.0)
		"saque":
			var to: Vector3 = at.call(32.0) + Vector3(0, 0.5, 0)
			var out := clampf(feet.distance_to(to) / 40.0, 0.18, 0.7)
			look.anchor(who, to, out, 0.75, tone)
			sound.at("saque", feet, 1.0, 30.0)
			_after(out, func() -> void:
				for e in game.enemies_of(id):
					var p = game.pilots[e]
					if p.chest().distance_to(to) > 4.4 or not game.map.ray(to + Vector3(0, 0.4, 0), p.chest()).is_empty() or not stopped(to, p.chest()).is_empty():
						continue
					var pull: Vector3 = who.global_position - p.global_position
					var far := maxf(pull.length() - 2.6, 0.0)
					p.shove = Vector3(pull.x, 0, pull.z).normalized() * minf(far / 0.55, 30.0) + Vector3(0, 1.4, 0)
					p.shove_t = 0.55
					mine.ult = mini(mine.ult + mini(game.info[e].ult, 1), Rules.ULT_COST)
					game.info[e].ult = maxi(0, game.info[e].ult - 2)
					game.info[e].slow = maxf(game.info[e].slow, 1.6)
					game.reveal(e, 4.0)
					interrupt(e)
					game.damage(e, 55.0, to, id, "body"))
			mine.credits = mini(mine.credits + 400, Rules.CREDITS_MAX)
		"raio_sol":
			beams.append({"kind": "sun", "by": id, "left": 1.3, "bite": 0.0, "node": look.sun(who, 1.3, tone)})
			sound.at("sol", feet, 1.0, 40.0)
		"bazuca":
			var spot: Vector3 = at.call(60.0)
			var fly: float = clampf(who.eye().distance_to(spot) / 42.0, 0.08, 1.4)
			look.rocket(who, spot, fly, tone)
			_strike(spot, fly, 6.0, 165.0, team, id, "rocket")
			sound.at("bazuca", feet, 1.0, 34.0)
		# ---- as compradas
		"explosao", "certeiro":
			mine.arm = skill
			look.fx.star(look._mouth_of(who), tone, 0.8, 0.25)
			sound.at("arma" if skill == "explosao" else skill, feet, 0.7, 7.0)
		"metralhadora":
			_buff(id, "rapid", 4.0, tone, skill)
		"fantasma":
			_buff(id, "ghost", 5.0, tone, skill)
		"iman":
			_buff(id, "magnet", 6.0, tone, skill)
		"perfurante":
			_buff(id, "pierce", 6.0, tone, skill)
		"ricochete":
			_buff(id, "bounce", 8.0, tone, skill)
		"adrenalina":
			for bad in ["blind", "slow", "stun", "chill", "hush", "acid"]:
				mine[bad] = 0.0
			_buff(id, "rush", 6.0, tone, skill)
		"solda":
			_buff(id, "mend", 4.0, tone, skill)
			look.heal(feet, feet, tone)
		"espelho":
			_buff(id, "mirror", 4.0, tone, skill)
			look.aura(id, "espelho", tone, 4.0)
		"espinhos":
			_buff(id, "thorns", 7.0, tone, skill)
			look.aura(id, "espinhos", tone, 7.0, 1.05)
		"esponja":
			mine.soak = 70.0
			_buff(id, "sponge", 5.0, tone, skill)
			look.aura(id, "esponja", tone, 5.0)
		"morteiro":
			var spot: Vector3 = at.call(45.0)
			var node := _can(Color("2d2a2e"), 0.15, 0.42)
			look.fly(node, who.eye() + Vector3(0, 0.6, 0), spot, 1.35, 8.0, tone)
			_strike(spot, 1.35, 3.8, 95.0, team, id, "mortar")
			sound.at(skill, feet, 0.9, 22.0)
		"fragmentacao":
			var spot: Vector3 = at.call(28.0)
			var fly: float = lob.call(spot, _can(Color("4a3a2e"), 0.13, 0.26), 2.4, 18.0, 9.0)
			_strike(spot, fly, 2.6, 45.0, team, id, "cluster")
			for k in 6:
				var a := TAU * k / 6.0 + _dice.randf() * 0.4
				var bit := spot + Vector3(cos(a), 0, sin(a)) * _dice.randf_range(2.4, 3.4)
				bit.y = game.floor_under(bit + Vector3(0, 0.8, 0))
				look.later(fly, func() -> void: look.fly(_can(Color("4a3a2e"), 0.06, 0.12), spot + Vector3(0, 0.3, 0), bit, 0.42, 1.3, tone, 14.0, false))
				_strike(bit, fly + 0.42 + 0.03 * k, 2.1, 32.0, team, id, "bit")
			sound.at(skill, feet, 0.8, 16.0)
		"laser":
			beams.append({"kind": "laser", "by": id, "left": 2.5, "bite": 0.0, "node": null})
			mine.laser = 2.5
			sound.at(skill, feet, 0.9, 20.0)
		"acido":
			var spot: Vector3 = at.call(24.0)
			var fly: float = lob.call(spot, _can(Color("b8f23a"), 0.09, 0.2), 2.0, 20.0, 10.0)
			_after(fly, func() -> void:
				_zone("acid", spot, 3.2, 7.0, team, id)
				sound.at(skill, spot, 0.9, 14.0))
		"gelo":
			var spot: Vector3 = at.call(24.0)
			var fly: float = lob.call(spot, _can(Color("cfeeff"), 0.11, 0.2), 2.0, 20.0, 10.0)
			_after(fly, func() -> void:
				_zone("ice", spot, 3.8, 3.2, team, id)
				sound.at(skill, spot, 1.0, 18.0))
		"choque":
			for e in game.enemies_of(id):
				var p = game.pilots[e]
				var far: float = p.global_position.distance_to(feet)
				if far < 3.5 or (far < 9.0 and game.map.ray(who.chest(), p.chest()).is_empty()):
					game.stun(e, 1.3)
			look.shock(feet, 9.0, tone)
			sound.at(skill, feet, 1.0, 22.0)
		"emp":
			var spot: Vector3 = at.call(30.0)
			_emp(spot, 13.0, team, id)
			look.emp(spot, 13.0, tone)
			sound.at(skill, spot, 1.0, 28.0)
		"rajada_ar":
			_gust(feet, who.ahead(), team, id)
			look.gust(feet, who.ahead(), tone)
			sound.at(skill, feet, 1.0, 16.0)
		"dreno":
			var best := -1
			var near := 0.30
			for e in game.enemies_of(id):
				var p = game.pilots[e]
				var to: Vector3 = p.chest() - who.eye()
				var off: float = who.aim_way().angle_to(to) if point == null else p.global_position.distance_to(point) * 0.05
				if to.length() < 30.0 and off < near and game.map.clear(who.eye(), p.chest()):
					near = off
					best = e
			if best < 0:
				return false
			last_point = game.pilots[best].global_position
			var got: int = mini(2, game.info[best].ult)
			game.info[best].ult -= got
			mine.ult = mini(mine.ult + got, Rules.ULT_COST)
			game.info[best].slow = maxf(game.info[best].slow, 0.6)
			interrupt(best)
			look.drain(game.pilots[best], who, tone)
			sound.at(skill, feet, 0.9, 18.0)
		"drone":
			var set: Dictionary = look.drone(team)
			set.merge({"at": feet + Vector3(0, 2.0, 0), "team": team, "by": id, "cool": 0.8, "left": 12.0})
			set.node.position = set.at
			drones.append(set)
			sound.at(skill, feet, 0.9, 14.0)
		"eco":
			if String(mine.last) == "" or not _do(id, who, mine.last, point):
				return false
			look.ring(feet + Vector3(0, 0.2, 0), 0.4, 2.4, 0.08, tone, 0.5)
			look.aura(id, "eco", tone, 0.8)
			sound.at(skill, feet, 0.7, 10.0)
		"reconstrucao":
			for a in game.allies_of(id):
				var p = game.pilots[a]
				if p.global_position.distance_to(feet) < 10.0:
					game.info[a].armor = minf(game.info[a].armor + 25.0, 60.0)
					look.aura(a, "reconstrucao", tone, 1.0)
					look.tower(p.global_position, 1.1, 0.7, 2.0, tone, 0.7)
			for w in walls:
				if w.team == team:
					w.left += 8.0
			for t in turrets:
				if t.team == team:
					t.hp = minf(t.hp + 60.0, 160.0)
			sound.at(skill, feet, 0.8, 14.0)
		"muralhas":
			_wall(at.call(14.0), who.yaw, "blocos", team)
		"cupula":
			domes.append({"at": feet + Vector3(0, 0.6, 0), "radius": 3.4, "left": 7.0, "team": team, "node": look.dome(feet + Vector3(0, 0.6, 0), 3.4, tone, 7.0)})
			look.mark(feet, 7.4, look.Light.Mark.SEAL, tone, 1.0)
			sound.at(skill, feet, 1.0, 18.0)
		_:
			return false
	return true

func _buff(id: int, field: String, seconds: float, tone: Color, skill: String) -> void:
	game.info[id][field] = seconds
	look.arrows_up(id, tone, seconds)
	look.ring(game.pilots[id].global_position + Vector3(0, 0.1, 0), 0.3, 1.5, 0.08, tone, 0.45)
	game.sound.at(skill, game.pilots[id].global_position, 0.8, 10.0)

# ---- as coisas que se atiram

func _can(color: Color, thick: float, tall: float) -> Node3D:
	var node := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = thick
	mesh.height = maxf(tall, thick * 2.0)
	mesh.radial_segments = 10
	mesh.rings = 3
	node.mesh = mesh
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.45
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func _barrel() -> Node3D:
	var root := Node3D.new()
	for part in [[0.24, 0.62, 0.0, Color("8a5a34")], [0.255, 0.05, 0.17, Color("ffcf5a")], [0.255, 0.05, -0.17, Color("ffcf5a")]]:
		var node := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = part[0]
		mesh.bottom_radius = part[0]
		mesh.height = part[1]
		mesh.radial_segments = 14
		node.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = part[3]
		node.material_override = mat
		node.position.y = part[2]
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(node)
	return root

# ---- o que fica no mapa

func _zone(kind: String, at: Vector3, radius: float, seconds: float, team: int, by: int) -> void:
	var node: Node3D
	match kind:
		"fire":
			node = look.fire_pool(at, radius, seconds)
		"slow":
			node = look.gravity_well(at, radius, seconds, Rules.tone("gravidade"))
			game.sound.at("vortice", at, 0.5, 12.0, 1.4)
		"trap":
			node = look.trap(at, Rules.tone("armadilha"), team == game.my_team)
			game.sound.at("recarrega_a", at, 0.6, 7.0, 1.3)
		"acid":
			node = look.acid_pool(at, radius, seconds, Rules.tone("acido"))
		"ice":
			node = look.ice_field(at, radius, seconds, Rules.tone("gelo"))
		"garden":
			node = look.garden(at, radius, seconds, Rules.tone("florescer"))
	zones.append({"kind": kind, "at": at, "radius": radius, "left": seconds, "team": team, "by": by, "node": node, "bite": 0.0})

## Três muros: a sebe viva, o de ferro e os blocos com frestas.
func _wall(at: Vector3, yaw: float, kind: String, team: int) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Duel.WORLD
	body.collision_mask = 0
	body.set_meta("som", "w" if kind == "vivo" else "m")
	var spans := [[0.0, 5.0]] if kind != "blocos" else [[-1.95, 1.3], [0.0, 1.3], [1.95, 1.3]]
	for span in spans:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(span[1], 2.6, 0.4)
		shape.shape = box
		shape.position.x = span[0]
		body.add_child(shape)
	add_child(body)
	body.global_position = at + Vector3(0, 1.3, 0)
	body.rotation.y = yaw
	var tone: Color = Rules.tone({"vivo": "muro_vivo", "ferro": "muro_ferro", "blocos": "muralhas"}[kind])
	match kind:
		"vivo":
			look.hedge(body, 5.0, 2.6)
			game.sound.at("florescer", at, 0.6, 14.0, 1.3)
		"ferro":
			look.steel(body, range(10).map(func(k): return -2.25 + 0.5 * k), 0.5, 2.6, team)
			game.sound.at("muralhas", at, 0.8, 14.0, 0.9)
		"blocos":
			look.steel(body, [-1.95, 0.0, 1.95], 1.3, 2.6, team)
			game.sound.at("muralhas", at, 0.8, 14.0)
	walls.append({"node": body, "left": 18.0, "team": team, "tone": tone})

func _turret(at: Vector3, team: int, by: int, heavy: bool) -> void:
	var set: Dictionary = look.sentry(at, team, 1.25 if heavy else 0.85)
	set.merge({"at": at, "team": team, "by": by, "hp": 140.0 if heavy else 60.0, "cool": 0.9, "left": 18.0 if heavy else 30.0, "heavy": heavy, "spin": 0.0})
	turrets.append(set)
	game.sound.at("sentinelas", at, 0.6 if not heavy else 0.8, 12.0)

const STRIKE_TONES := {"missile": "salva", "meteor": "meteoros", "thunder": "trovoada", "rocket": "bazuca", "mortar": "morteiro", "barrel": "barril", "cluster": "fragmentacao", "bit": "fragmentacao"}

func _strike(at: Vector3, delay: float, radius: float, damage: float, team: int, by: int, kind: String) -> void:
	var tone: Color = Rules.tone(STRIKE_TONES[kind])
	var node = null
	if kind in ["missile", "mortar", "barrel"]:
		node = look.landing(at, radius, delay, tone if team == game.my_team else Color("ff5a4a"))
	elif kind == "meteor":
		look.later(maxf(delay - 0.5, 0.0), func() -> void: look.meteor(at, minf(delay, 0.5), Color("ffa04a")))
	strikes.append({"at": at, "delay": delay, "radius": radius, "damage": damage, "team": team, "by": by, "kind": kind, "node": node})

func _emp(at: Vector3, radius: float, team: int, _by: int) -> void:
	for t in turrets:
		if t.team != team and t.at.distance_to(at) < radius:
			t.hp = 0.0
			look.shut(t.at + Vector3(0, 0.7, 0))
	for d in drones:
		if d.team != team and (d.at as Vector3).distance_to(at) < radius:
			d.left = 0.0
			look.shut(d.at)
	for z in zones:
		if z.team != team and z.kind in ["trap", "slow"] and z.at.distance_to(at) < radius:
			z.left = 0.0
	for w in walls:
		if w.team != team and is_instance_valid(w.node) and w.node.global_position.distance_to(at) < radius:
			w.left = 0.0
	for d in domes:
		if d.team != team and d.at.distance_to(at) < radius:
			d.left = 0.0
			look.drop(d.node)
	for p in game.pilots:
		var data: Dictionary = game.info[p.id]
		if p.alive and data.team != team and p.global_position.distance_to(at) < radius:
			if data.rush <= 0.0:
				data.hush = 5.0
			for good in ["surge", "rapid", "ghost", "magnet", "pierce", "bounce", "mirror", "thorns", "sponge", "crystal", "mend"]:
				data[good] = 0.0
			data.arm = ""
			interrupt(p.id)
			look.shut(p.chest())

func _gust(from: Vector3, way: Vector3, team: int, by: int) -> void:
	for p in game.pilots:
		var to: Vector3 = p.global_position - from
		if p.alive and game.info[p.id].team != team and to.length() < 11.0 and way.angle_to(Vector3(to.x, 0, to.z)) < 0.75 and game.map.ray(from + Vector3(0, 1, 0), p.chest()).is_empty():
			p.shove = Vector3(to.x, 0, to.z).normalized() * 15.0 + Vector3(0, 3.0, 0)
			p.shove_t = 0.3
			game.damage(p.id, 10.0, from, by, "body")
	var ahead := func(spot: Vector3) -> bool: return Vector2(spot.x - from.x - way.x * 5.0, spot.z - from.z - way.z * 5.0).length() < 7.5
	for cloud in game.map.smokes.duplicate():
		if is_instance_valid(cloud) and ahead.call(cloud.global_position):
			look.fx.smoke(cloud.global_position + Vector3(0, 1, 0), Color("eaf0f4"), 12, 1.6, 0.8, 1.6, 0.5)
			game.map.smokes.erase(cloud)
			cloud.queue_free()
	for z in zones:
		if z.kind in ["fire", "acid", "ice"] and ahead.call(z.at):
			z.left = 0.0

## De onde convém a `team` fugir agora: a poça, o buraco negro ou o que está para cair ali. Vector3.INF se está bem.
func danger(at: Vector3, team: int) -> Vector3:
	for z in zones:
		if z.team != team and z.kind in ["fire", "acid", "ice", "slow"] and Vector2(at.x - z.at.x, at.z - z.at.z).length() < z.radius + 0.7 and absf(at.y - z.at.y) < 2.0:
			return z.at
	for s in strikes:
		if s.team != team and s.delay < 1.4 and s.kind != "rocket" and Vector2(at.x - s.at.x, at.z - s.at.z).length() < s.radius + 0.9:
			return s.at
	for v in vortexes:
		if v.team != team and at.distance_to(v.at) < v.radius:
			return v.at
	return Vector3.INF

# ---- o tempo

func tick(dt: float) -> void:
	_puff -= dt
	var puff := _puff <= 0.0
	if puff:
		_puff = 0.09
	for k in range(_queue.size() - 1, -1, -1):
		var q: Dictionary = _queue[k]
		q.t -= dt
		if q.t <= 0.0:
			_queue.remove_at(k)
			(q.call as Callable).call()
	for id in casting.keys():
		var c: Dictionary = casting[id]
		if not game.pilots[id].alive:
			casting.erase(id)
			continue
		c.left -= dt
		if c.left <= 0.0 and game.net.role != "client":
			var point: Variant = c.point
			if game.info[id].bot != null:
				point = game.info[id].bot.ult_point(c.skill, point)
			release(id, c.skill, point, c.seed)
		elif c.left < -2.5:
			casting.erase(id)                  # o anfitrião disse que não saiu
	_tick_zones(dt, puff)
	for k in range(walls.size() - 1, -1, -1):
		walls[k].left -= dt
		if walls[k].left <= 0.0:
			look.crumble(walls[k].node, walls[k].tone)
			walls[k].node.queue_free()
			walls.remove_at(k)
	_tick_turrets(dt)
	_tick_drones(dt)
	_tick_strikes(dt)
	_tick_vortexes(dt)
	_tick_beams(dt)
	for k in range(domes.size() - 1, -1, -1):
		domes[k].left -= dt
		if domes[k].left <= 0.0:
			domes.remove_at(k)
	for k in range(flares.size() - 1, -1, -1):
		var f: Dictionary = flares[k]
		f.delay -= dt
		if f.delay > 0.0:
			continue
		look.flare(f.at)
		game.sound.at("clarao", f.at, 1.0, 20.0)
		for p in game.pilots:
			if not p.alive or game.info[p.id].team == game.info[f.by].team:
				continue                        # nem os teus, nem tu: num telemóvel não há tempo de virar a cara
			var to: Vector3 = f.at - p.eye()
			var off: float = p.aim_way().angle_to(to)
			if to.length() < 30.0 and off < 1.7 and game.map.clear(p.eye(), f.at):
				game.blind(p.id, lerpf(2.4, 0.5, off / 1.7))
		flares.remove_at(k)

func _tick_zones(dt: float, puff: bool) -> void:
	for k in range(zones.size() - 1, -1, -1):
		var z: Dictionary = zones[k]
		z.left -= dt
		z.bite -= dt
		var bites: bool = z.bite <= 0.0
		if bites:
			z.bite = BITE
		var done: bool = z.left <= 0.0
		for p in game.pilots:
			if not p.alive or Vector2(p.global_position.x - z.at.x, p.global_position.z - z.at.z).length() > z.radius or absf(p.global_position.y - z.at.y) > 2.0:
				continue
			var data: Dictionary = game.info[p.id]
			var foe: bool = data.team != z.team
			match z.kind:
				"fire":
					if bites and (foe or p.id == z.by):
						game.damage(p.id, 24.0 * BITE, z.at, z.by, "fire")
				"acid":
					if bites and foe:
						data.acid = 2.5
						data.armor = maxf(data.armor - 22.0 * BITE, 0.0)
						game.damage(p.id, 11.0 * BITE, z.at, z.by, "fire")
				"slow":
					if foe and data.rush <= 0.0:
						data.slow = maxf(data.slow, 0.25)
				"ice":
					if foe and data.rush <= 0.0:
						data.chill = maxf(data.chill, 1.4)
						data.hush = maxf(data.hush, 1.4)
						interrupt(p.id)
				"garden":
					if bites and not foe and p.health < Duel.HEALTH:
						p.health = minf(p.health + 15.0 * BITE, Duel.HEALTH)
				"trap":
					if foe and not done:
						if data.rush <= 0.0:
							data.slow = 2.5
						game.reveal(p.id, 3.5)
						look.trap_snap(z.at, Rules.tone("armadilha"))
						game.sound.at("granada_bate", z.at, 1.0, 16.0)
						done = true
		if puff and z.kind == "fire":
			for n in 2:
				var a := _dice.randf() * TAU
				var r: float = sqrt(_dice.randf()) * z.radius
				look.fx.fire(z.at + Vector3(cos(a) * r, 0.15, sin(a) * r), Color("ff8a2a"), 2, 0.75, 0.55, 0.25, 1.2)
			look.fx.embers(z.at + Vector3(0, 0.4, 0), Color("ffb05a"), 2, 2.0, 0.1, 1.0, Vector3.UP, 60.0, 1.0)
		elif puff and z.kind == "acid" and _dice.randf() < 0.6:
			var a := _dice.randf() * TAU
			var r: float = sqrt(_dice.randf()) * z.radius * 0.8
			look.fx.emit("glow", z.at + Vector3(cos(a) * r, 0.1, sin(a) * r), Vector3(0, 1.3, 0), Rules.tone("acido"), 0.12, 0.22, 0.7, -1.5)
		if done:
			look.drop(z.node)
			if z.kind == "trap":
				z.node.queue_free()
			zones.remove_at(k)

## O rival mais perto que se vê daqui.
func _prey(from: Vector3, team: int, reach: float):
	var best = null
	var near := reach
	for p in game.pilots:
		if p.alive and game.info[p.id].team != team and from.distance_to(p.chest()) < near and game.map.clear(from, p.chest()):
			best = p
			near = from.distance_to(p.chest())
	return best

## Um tiro de uma torre ou de um drone.
func _pop(from: Vector3, prey, amount: float, item: Dictionary) -> void:
	var to: Vector3 = prey.chest() + Vector3(_dice.randf_range(-0.2, 0.2), _dice.randf_range(-0.2, 0.2), 0)
	var wall := stopped(from, to)
	if not wall.is_empty():
		dome_hit(wall)
		to = wall[0]
	game.bolt(from, to, game.tone_of(item.team).lightened(0.2), 0.08)
	look.fx.muzzle(from, (to - from).normalized(), game.tone_of(item.team), 0.05, 1, 0.3)
	game.sound.at("sentinela", from, 0.55, 12.0)
	if wall.is_empty():
		game.damage(prey.id, amount, item.at, item.by, "body")

func _tick_turrets(dt: float) -> void:
	for k in range(turrets.size() - 1, -1, -1):
		var t: Dictionary = turrets[k]
		t.left -= dt
		t.cool -= dt
		if t.left <= 0.0 or t.hp <= 0.0:
			look.explosion(t.at, 1.3, Color("ffb05a"))
			game.sound.at("explosao_longe", t.at, 0.7, 12.0, 1.4)
			t.node.queue_free()
			turrets.remove_at(k)
			continue
		var muzzle: Vector3 = t.at + Vector3(0, 0.95 if t.heavy else 0.68, 0)
		var best = _prey(muzzle, t.team, 24.0 if t.heavy else 17.0)
		t.spin = move_toward(t.spin, 1.0 if best != null else 0.0, dt * 2.0)
		t.rotor.rotate_object_local(Vector3.BACK, t.spin * 26.0 * dt)
		if best == null:
			t.gun.rotation.y = lerp_angle(t.gun.rotation.y, sin(t.left * 0.8) * 1.2, minf(dt * 2.0, 1.0))
			continue
		var to: Vector3 = best.chest() - muzzle
		t.gun.rotation.y = lerp_angle(t.gun.rotation.y, atan2(to.x, to.z), minf(dt * 9.0, 1.0))
		if t.cool <= 0.0:
			t.cool = 0.2 if t.heavy else 0.42
			_pop(muzzle + Vector3(to.x, 0, to.z).normalized() * 0.6, best, 8.0 if t.heavy else 6.0, t)

func _tick_drones(dt: float) -> void:
	for k in range(drones.size() - 1, -1, -1):
		var d: Dictionary = drones[k]
		var who = game.pilots[d.by]
		d.left -= dt
		d.cool -= dt
		if d.left <= 0.0 or not who.alive:
			look.shut(d.at)
			d.node.queue_free()
			drones.remove_at(k)
			continue
		var goal: Vector3 = who.global_position + Basis(Vector3.UP, who.yaw) * Vector3(0.95, 2.05 + 0.10 * sin(d.left * 3.0), -0.5)
		var hit: Dictionary = game.map.ray(who.eye(), goal)
		if not hit.is_empty():
			goal = hit.position + hit.normal * 0.3
		d.at = (d.at as Vector3).lerp(goal, minf(dt * 6.0, 1.0))
		d.node.position = d.at
		for one in d.rotors:
			one.rotate_y(40.0 * dt)
		var best = _prey(d.at, d.team, 22.0)
		var turn: float = who.yaw
		if best != null:
			var to: Vector3 = best.chest() - d.at
			turn = atan2(-to.x, -to.z)
			game.reveal(best.id, 0.6)
			if d.cool <= 0.0:
				d.cool = 0.34
				_pop(d.at + to.normalized() * 0.4, best, 6.5, d)
		d.node.rotation.y = lerp_angle(d.node.rotation.y, turn, minf(dt * 9.0, 1.0))

func _tick_strikes(dt: float) -> void:
	for k in range(strikes.size() - 1, -1, -1):
		var s: Dictionary = strikes[k]
		s.delay -= dt
		if s.delay > 0.0:
			continue
		strikes.remove_at(k)
		var tone: Color = Rules.tone(STRIKE_TONES[s.kind])
		match s.kind:
			"thunder":
				look.lightning(s.at, s.radius, tone)
				game.sound.at("trovao", s.at, 0.8, 24.0)
			"meteor":
				look.explosion(s.at, s.radius, Color("ffa04a"))
				game.sound.at("meteoro", s.at, 0.8, 24.0)
			"rocket":
				look.explosion(s.at, s.radius, tone, true)
				game.sound.at("explosao", s.at, 1.0, 40.0, 0.8)
			"bit":
				look.explosion(s.at, s.radius * 0.8, tone)
				game.sound.at("explosao_longe", s.at, 0.6, 14.0, 1.4)
			_:
				look.explosion(s.at, s.radius, tone, s.kind == "mortar")
				game.sound.at("explosao", s.at, 0.9, 24.0)
		for p in game.pilots:
			if not p.alive or (game.info[p.id].team == s.team and p.id != s.by) or p.chest().distance_to(s.at + Vector3(0, 1.0, 0)) > s.radius + 0.5:
				continue
			var from: Vector3 = s.at + Vector3(0, 0.6, 0)
			var shield := stopped(from, p.chest())
			if not shield.is_empty():
				dome_hit(shield)
				continue
			if game.map.ray(from, p.chest()).is_empty():
				game.damage(p.id, s.damage * (0.5 if p.id == s.by else 1.0), s.at, s.by, "blast")
				if s.kind == "thunder" and game.info[p.id].rush <= 0.0:
					game.info[p.id].slow = maxf(game.info[p.id].slow, 0.9)
					interrupt(p.id)

func _tick_vortexes(dt: float) -> void:
	for k in range(vortexes.size() - 1, -1, -1):
		var v: Dictionary = vortexes[k]
		v.left -= dt
		for p in game.pilots:
			if p.alive and game.info[p.id].team != v.team:
				var to: Vector3 = v.at - p.chest()
				if to.length() < v.radius and game.map.ray(v.at, p.chest()).is_empty() and stopped(v.at, p.chest()).is_empty():
					p.velocity += Vector3(to.x, 0, to.z).normalized() * 34.0 * dt
					game.info[p.id].slow = maxf(game.info[p.id].slow, 0.15)
		if v.left <= 0.0:
			look.collapse(v.at, 6.0, Rules.tone("singularidade"))
			game.sound.at("vortice_fim", v.at, 1.0, 34.0)
			for p in game.pilots:
				if p.alive and game.info[p.id].team != v.team and p.chest().distance_to(v.at) < 4.8 and stopped(v.at, p.chest()).is_empty():
					game.damage(p.id, 90.0, v.at, v.by, "blast")
			vortexes.remove_at(k)

## O raio de sol e o laser: ferem às dentadas quem está na linha.
func _tick_beams(dt: float) -> void:
	for k in range(beams.size() - 1, -1, -1):
		var b: Dictionary = beams[k]
		var who = game.pilots[b.by]
		b.left -= dt
		if b.left <= 0.0 or not who.alive or game.info[b.by].stun > 0.0:
			if b.node != null:
				look.drop(b.node)
			game.info[b.by].laser = 0.0
			beams.remove_at(k)
			continue
		var from: Vector3 = who.eye()
		var to: Vector3 = from + who.aim_way() * 60.0
		var sun: bool = b.kind == "sun"
		if not sun:
			var wall: Dictionary = game.map.ray(from, to)
			if not wall.is_empty():
				to = wall.position
		var shield := stopped(from, to)
		if not shield.is_empty():
			to = shield[0]
		b.bite -= dt
		var bites: bool = b.bite <= 0.0
		if bites:
			b.bite = 0.1
			if not shield.is_empty():
				dome_hit(shield)
			if fmod(b.left, 0.3) < 0.1:
				game.sound.at("sol_tique" if sun else "laser_tique", from, 0.5, 18.0)
		if not sun:
			var mouth: Vector3 = look._mouth_of(who)
			look.bolts.stroke([mouth, to], 0.075, Rules.tone("laser"), 0.05)
			look.bolts.stroke([mouth, to], 0.03, Color("fff0ee"), 0.05)
			if bites:
				look.fx.sparks(to, Color("ffb0a0"), 5, 5.0, 0.07, 0.25, (from - to).normalized(), 60.0)
				look.fx.glow(to, Rules.tone("laser"), 0.9, 0.14)
		if not bites:
			continue
		var wide := 1.1 if sun else 0.5
		for e in game.enemies_of(b.by):
			var p = game.pilots[e]
			var near := Geometry3D.get_closest_point_to_segment(p.chest(), from, to)
			if near.distance_to(p.chest()) < wide or Geometry3D.get_closest_point_to_segment(p.eye(), from, to).distance_to(p.eye()) < wide * 0.6:
				game.damage(e, 11.5 if sun else 6.4, from, b.by, "beam")
				if game.info[b.by].bot == null and b.by == game.my_id:
					game.hud.hit(false, p.health <= 0.0)
