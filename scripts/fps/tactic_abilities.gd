extends Node3D
## O que fazem as abilidades e as ultimates do TÁTICO (quais tem cada robô: tactic_rules.gd). Poças, muros, torres, quedas do
## céu, vórtices e clarões vivem aqui até se acabarem; o dano passa sempre pela partida (tactic_match.gd, damage).

const Rules = preload("res://scripts/fps/tactic_rules.gd")
const Duel = preload("res://scripts/fps/fps_rules.gd")

var game
var zones: Array = []          # {kind, at, radius, left, team, by, node}
var walls: Array = []          # {node, left}
var turrets: Array = []        # {node, at, team, by, hp, cool, left, heavy}
var strikes: Array = []        # {at, delay, radius, damage, team, by, kind, ring}
var vortexes: Array = []       # {at, left, radius, team, by, node}
var flares: Array = []         # {at, delay, by}
var _dice := RandomNumberGenerator.new()
var _puff := 0.0
var last_point := Vector3.INF          # onde caiu a última (para os outros telemóveis a mostrarem no mesmo sítio)

func clear() -> void:
	for list in [zones, walls, turrets, strikes, vortexes]:
		for item in list:
			for key in ["node", "ring"]:
				if item.get(key) != null and is_instance_valid(item[key]):
					item[key].queue_free()
	zones = []
	walls = []
	turrets = []
	strikes = []
	vortexes = []
	flares = []

## Onde cai o que se aponta: o primeiro sítio sólido à frente, até `reach`, pousado no chão.
func aim_point(who, reach: float) -> Vector3:
	var from: Vector3 = who.eye()
	var way: Vector3 = who.aim_way()
	var hit: Dictionary = game.map.ray(from, from + way * reach)
	var at: Vector3 = hit.position - way * 0.3 if not hit.is_empty() else from + way * reach
	at.y = game.floor_under(at + Vector3(0, 0.2, 0))
	return at

## Usa a abilidade `slot` ("q", "e" ou "x"). `point`: para onde apontam os bots. Devolve se saiu.
func cast(id: int, slot: String, point: Variant = null, seed_value: int = -1) -> bool:
	var who = game.pilots[id]
	if not who.alive or game.frozen or game.phase != "joga" or who.busy:
		return false
	var data: Dictionary = game.info[id]
	var skill: String = Rules.AGENTS[who.skin][slot]
	if slot == "x":
		if data.ult < Rules.ULT_COST:
			return false
	elif data[slot] <= 0:
		return false
	if seed_value < 0:
		seed_value = randi() & 0x7fffffff
	_dice.seed = seed_value
	last_point = Vector3.INF
	if not _do(id, who, skill, point):
		return false
	if slot == "x":
		data.ult = 0
	else:
		data[slot] -= 1
	game.on_skill(id, slot, skill)
	if game.net.role == "client":
		game.net.cast.rpc_id(1, slot, last_point, seed_value)
	elif game.net.role == "host":
		game.net.others("replay", [id, skill, last_point, seed_value], id)
	return true

func _do(id: int, who, skill: String, point: Variant) -> bool:
	var team: int = game.info[id].team
	var at := func(reach: float) -> Vector3:
		last_point = point if point != null else aim_point(who, reach)
		return last_point
	match skill:
		"visor":
			for e in game.enemies_of(id):
				var to: Vector3 = game.pilots[e].chest() - who.eye()
				if to.length() < 32.0 and who.ahead().angle_to(Vector3(to.x, 0, to.z)) < 0.7:
					game.reveal(e, 3.0)
			game.fx.ring(who.global_position + Vector3(0, 0.3, 0), Color("6fe0ff"), 6.0, 0.5)
		"salto":
			var move: Vector2 = who.wish.move
			var way: Vector3 = Basis(Vector3.UP, who.yaw) * Vector3(move.x, 0, -move.y) if move.length() > 0.2 else who.ahead()
			who.shove = way.normalized() * 16.0 + Vector3(0, 2.2, 0)
			who.shove_t = 0.17
			game.fx.smoke(who.global_position + Vector3(0, 0.4, 0), Color("bfe8ff"), 6, 0.5, 0.5, 0.3, 0.1)
		"molotov":
			_zone("fire", at.call(24.0), 3.0, 6.0, team, id)
		"fumo":
			game.pour_smoke(at.call(22.0))
		"orbital":
			var spot: Vector3 = at.call(45.0)
			game.bolt(spot + Vector3(0, 24, 0), spot, Color("c9b6ff"), 0.35)
			game.pour_smoke(spot)
		"gravidade":
			_zone("slow", at.call(25.0), 4.5, 7.0, team, id)
		"muro_vivo":
			_wall(at.call(14.0), who.yaw, Color("5d9b45"), "w")
		"muro_ferro":
			_wall(at.call(14.0), who.yaw, Color("66748a"), "m")
		"cura":
			var healed := false
			for a in game.allies_of(id):
				var p = game.pilots[a]
				if p.global_position.distance_to(who.global_position) < 9.0 and p.health < Duel.HEALTH:
					p.health = minf(p.health + 45.0, Duel.HEALTH)
					game.fx.sparks(p.chest(), Color("8dff9a"), 14, 2.0, 0.06, 0.7, Vector3.UP, 40.0, 1.0)
					healed = true
			if not healed:
				return false
		"couraca":
			game.info[id].armor = minf(game.info[id].armor + 35.0, 60.0)
			game.fx.ring(who.global_position + Vector3(0, 0.8, 0), Color("ffd27a"), 1.2, 0.4)
		"piscar":
			var from: Vector3 = who.global_position
			var to: Vector3 = at.call(8.0)
			for k in 6:
				var spot: Vector3 = from.lerp(to, 1.0 - k * 0.15)
				spot.y = game.floor_under(spot + Vector3(0, 0.3, 0)) + 0.02
				if who._fits(spot, Duel.STAND):
					game.fx.smoke(from + Vector3(0, 1, 0), Color("3a1a55"), 8, 0.8, 0.7, 0.4, 0.2)
					who.global_position = spot
					who._was = spot
					who._is = spot
					game.fx.smoke(spot + Vector3(0, 1, 0), Color("3a1a55"), 8, 0.8, 0.7, 0.4, 0.2)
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
			flares.append({"at": spot, "delay": 0.35, "by": id})
			game.sound.at("pino", spot, 0.8, 9.0)
		"arpeu":
			var hit: Dictionary = game.map.ray(who.eye(), who.eye() + who.aim_way() * 24.0)
			if hit.is_empty():
				return false
			var spot: Vector3 = hit.position + hit.normal * 0.7
			var to: Vector3 = spot - who.global_position
			who.shove = to.normalized() * 19.0
			who.shove_t = clampf(to.length() / 19.0, 0.08, 1.0)
			game.bolt(who.eye() + Vector3(0, -0.3, 0), hit.position, Color("ffd24a"), 0.12)
			game.sound.at("trepa", who.global_position, 0.9, 9.0)
		"barril":
			game.throw_from(who, "frag")
		"abalo":
			for e in game.enemies_of(id):
				var p = game.pilots[e]
				var to: Vector3 = p.global_position - who.global_position
				if to.length() < 11.0 and who.ahead().angle_to(Vector3(to.x, 0, to.z)) < 0.8:
					p.shove = to.normalized() * 9.0 + Vector3(0, 4.0, 0)
					p.shove_t = 0.22
					game.info[e].slow = 2.5
					game.damage(e, 25.0, who.global_position, id, "body")
			game.fx.blast(who.global_position + who.ahead() * 3.0 + Vector3(0, 1, 0), Color("ff6a4a"), 2.4)
			game.sound.at("explosao_longe", who.global_position, 0.8, 14.0)
		"contas":
			for e in game.enemies_of(id):
				game.reveal(e, 7.0)
		"salva":
			var marks := []
			for e in game.enemies_of(id):
				if game.info[e].seen > 0.0 or game.seen_by_team(e, team):
					marks.append(game.pilots[e].global_position)
			if marks.is_empty():
				return false
			for spot in marks:
				_strike(spot, 1.2, 2.6, 75.0, team, id, "missile")
		"meteoros":
			var mid: Vector3 = at.call(45.0)
			game.fx.ring(mid + Vector3(0, 0.1, 0), Color("ff7a3a"), 7.0, 1.2)
			for k in 11:
				var a := _dice.randf() * TAU
				var r := sqrt(_dice.randf()) * 6.0
				_strike(mid + Vector3(cos(a) * r, 0, sin(a) * r), 1.1 + k * 0.17, 2.3, 65.0, team, id, "meteor")
		"florescer":
			var best := -1
			for a in game.team_of(id):
				var p = game.pilots[a]
				if not p.alive and p.global_position.distance_to(who.global_position) < 16.0:
					best = a
			if best < 0:
				return false
			game.revive(best, 60.0)
		"bigornas":
			for a in game.allies_of(id):
				game.info[a].armor = 50.0
				game.fx.ring(game.pilots[a].global_position + Vector3(0, 0.9, 0), Color("ffd27a"), 1.3, 0.6)
		"singularidade":
			var spot: Vector3 = at.call(30.0) + Vector3(0, 1.2, 0)
			var node := MeshInstance3D.new()
			var ball := SphereMesh.new()
			ball.radius = 0.55
			ball.height = 1.1
			node.mesh = ball
			var mat := StandardMaterial3D.new()
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.albedo_color = Color("18081f")
			mat.emission_enabled = true
			node.material_override = mat
			add_child(node)
			node.global_position = spot
			vortexes.append({"at": spot, "left": 3.0, "radius": 8.0, "team": team, "by": id, "node": node})
			game.sound.at("fumo", spot, 1.0, 16.0, 0.55)
		"sentinelas":
			var side: Vector3 = Basis(Vector3.UP, who.yaw).x
			for k in [-1.0, 1.0]:
				var spot: Vector3 = who.global_position + who.ahead() * 2.5 + side * k * 1.8
				if not game.map.ray(who.global_position + Vector3(0, 1, 0), spot + Vector3(0, 1, 0)).is_empty():
					spot = who.global_position + side * k * 0.8
				spot.y = game.floor_under(spot + Vector3(0, 0.3, 0))
				_turret(spot, team, id, true)
		"trovoada":
			var mid: Vector3 = at.call(40.0)
			game.fx.ring(mid + Vector3(0, 0.1, 0), Color("9ad8ff"), 6.0, 1.0)
			for k in 9:
				var a := _dice.randf() * TAU
				var r := sqrt(_dice.randf()) * 5.5
				_strike(mid + Vector3(cos(a) * r, 0, sin(a) * r), 0.8 + k * 0.2, 2.2, 48.0, team, id, "thunder")
		"sobrecarga":
			for a in game.allies_of(id):
				if game.pilots[a].global_position.distance_to(who.global_position) < 11.0:
					game.info[a].surge = 8.0
					game.fx.ring(game.pilots[a].global_position + Vector3(0, 0.2, 0), Color("ff6aa8"), 1.4, 0.6)
		"saque":
			for e in game.enemies_of(id):
				game.info[e].ult = maxi(0, game.info[e].ult - 2)
				game.reveal(e, 4.0)
			game.info[id].credits = mini(game.info[id].credits + 600, Rules.CREDITS_MAX)
		"raio_sol":
			var from: Vector3 = who.eye()
			var to: Vector3 = from + who.aim_way() * 60.0
			if point != null:
				to = from + (point + Vector3(0, 1.0, 0) - from).normalized() * 60.0
			for e in game.enemies_of(id):
				var p = game.pilots[e]
				if Geometry3D.get_closest_point_to_segment(p.chest(), from, to).distance_to(p.chest()) < 1.15:
					game.damage(e, 135.0, from, id, "body")
			for k in 4:
				game.bolt(who.mouth() + Vector3(0, 0.05 * k, 0), to, Color("ffd35a"), 0.5 - 0.08 * k)
			game.fx.blast(who.mouth(), Color("ffd35a"), 1.0)
			game.sound.at("explosao_longe", from, 1.0, 30.0, 1.5)
		"bazuca":
			var from: Vector3 = who.eye()
			var to: Vector3 = point + Vector3(0, 0.4, 0) if point != null else from + who.aim_way() * 60.0
			var hit: Dictionary = game.map.ray(from, to)
			var spot: Vector3 = hit.position if not hit.is_empty() else to
			game.bolt(who.mouth(), spot, Color("ff8a3c"), 0.45)
			_strike(spot, from.distance_to(spot) / 45.0 + 0.05, 6.0, 165.0, team, id, "missile")
		_:
			return false
	return true

# ---- o que fica no mapa

func _ring(at: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = radius - 0.12
	ring.outer_radius = radius
	ring.rings = 40
	ring.ring_segments = 4
	node.mesh = ring
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	node.material_override = mat
	add_child(node)
	node.global_position = at + Vector3(0, 0.08, 0)
	return node

func _zone(kind: String, at: Vector3, radius: float, seconds: float, team: int, by: int) -> void:
	var tone: Color = {"fire": Color("ff7a2a"), "slow": Color("9a7bff"), "trap": Color("ffd23f")}[kind]
	var node := _ring(at, radius if kind != "trap" else 0.5, tone)
	zones.append({"kind": kind, "at": at, "radius": radius, "left": seconds, "team": team, "by": by, "node": node})
	game.sound.at("fumo" if kind != "fire" else "explosao_longe", at, 0.5, 8.0, 1.3)

func _wall(at: Vector3, yaw: float, tone: Color, sound: String) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = Duel.WORLD
	body.collision_mask = 0
	body.set_meta("som", sound)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(5.0, 2.6, 0.35)
	shape.shape = box
	body.add_child(shape)
	for k in 5:
		var slat := MeshInstance3D.new()
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.98, 2.6 - 0.12 * (k % 2), 0.36)
		slat.mesh = mesh
		var mat := StandardMaterial3D.new()
		mat.albedo_color = tone.darkened(0.12 * (k % 2))
		slat.material_override = mat
		slat.position = Vector3(-2.0 + k, -0.06 * (k % 2), 0)
		body.add_child(slat)
	add_child(body)
	body.global_position = at + Vector3(0, 1.3, 0)
	body.rotation.y = yaw
	walls.append({"node": body, "left": 18.0})
	game.fx.smoke(at + Vector3(0, 0.3, 0), tone.lightened(0.3), 10, 0.8, 0.8, 2.2, 0.4)

func _turret(at: Vector3, team: int, by: int, heavy: bool) -> void:
	var node := Node3D.new()
	var tone: Color = game.tone_of(team)
	for part in [[Vector3(0.5, 0.55, 0.5), Vector3(0, 0.28, 0), Color("3a3f4a")], [Vector3(0.62, 0.36, 0.55), Vector3(0, 0.75, 0), tone], [Vector3(0.14, 0.14, 0.7), Vector3(-0.16, 0.76, -0.45), Color("22252c")], [Vector3(0.14, 0.14, 0.7), Vector3(0.16, 0.76, -0.45), Color("22252c")]]:
		var mesh := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = part[0] * (1.25 if heavy else 1.0)
		mesh.mesh = box
		var mat := StandardMaterial3D.new()
		mat.albedo_color = part[2]
		mesh.material_override = mat
		mesh.position = part[1] * (1.25 if heavy else 1.0)
		node.add_child(mesh)
	add_child(node)
	node.global_position = at
	turrets.append({"node": node, "at": at, "team": team, "by": by, "hp": 120.0 if heavy else 60.0, "cool": 0.8, "left": 18.0 if heavy else 30.0, "heavy": heavy})
	game.sound.at("recarrega_b", at, 0.9, 9.0)

func _strike(at: Vector3, delay: float, radius: float, damage: float, team: int, by: int, kind: String) -> void:
	var ring: MeshInstance3D = _ring(at, radius, Color("ff5a3a") if kind != "thunder" else Color("8ad0ff"))
	strikes.append({"at": at, "delay": delay, "radius": radius, "damage": damage, "team": team, "by": by, "kind": kind, "ring": ring})

func tick(dt: float) -> void:
	_puff -= dt
	var puff := _puff <= 0.0
	if puff:
		_puff = 0.09
	for k in range(zones.size() - 1, -1, -1):
		var z: Dictionary = zones[k]
		z.left -= dt
		var done: bool = z.left <= 0.0
		for p in game.pilots:
			if not p.alive or Vector2(p.global_position.x - z.at.x, p.global_position.z - z.at.z).length() > z.radius or absf(p.global_position.y - z.at.y) > 2.0:
				continue
			var foe: bool = game.info[p.id].team != z.team
			match z.kind:
				"fire":
					if foe or p.id == z.by:
						game.damage(p.id, 24.0 * dt, z.at, z.by, "fire")
				"slow":
					if foe:
						game.info[p.id].slow = maxf(game.info[p.id].slow, 0.25)
				"trap":
					if foe and not done:
						game.info[p.id].slow = 2.5
						game.reveal(p.id, 3.5)
						game.fx.blast(z.at + Vector3(0, 0.4, 0), Color("ffd23f"), 0.9)
						game.sound.at("granada_bate", z.at, 1.0, 16.0)
						done = true
		if puff and z.kind == "fire":
			var a := _dice.randf() * TAU
			var r: float = sqrt(_dice.randf()) * z.radius
			game.fx.fire(z.at + Vector3(cos(a) * r, 0.15, sin(a) * r), Color("ff8a2a"), 3, 0.55, 0.5, 0.25, 1.1)
		if done:
			z.node.queue_free()
			zones.remove_at(k)
	for k in range(walls.size() - 1, -1, -1):
		walls[k].left -= dt
		if walls[k].left <= 0.0:
			walls[k].node.queue_free()
			walls.remove_at(k)
	for k in range(turrets.size() - 1, -1, -1):
		var t: Dictionary = turrets[k]
		t.left -= dt
		t.cool -= dt
		if t.left <= 0.0 or t.hp <= 0.0:
			game.fx.blast(t.at + Vector3(0, 0.6, 0), Color("ffb05a"), 1.0)
			t.node.queue_free()
			turrets.remove_at(k)
			continue
		var muzzle: Vector3 = t.at + Vector3(0, 0.95, 0)
		var best = null
		var near := 22.0 if t.heavy else 16.0
		for p in game.pilots:
			if p.alive and game.info[p.id].team != t.team and muzzle.distance_to(p.chest()) < near and game.map.clear(muzzle, p.chest()):
				best = p
				near = muzzle.distance_to(p.chest())
		if best == null:
			continue
		if Vector2(best.global_position.x - t.at.x, best.global_position.z - t.at.z).length() > 0.2:
			t.node.look_at(Vector3(best.global_position.x, t.at.y, best.global_position.z), Vector3.UP)
		if t.cool <= 0.0:
			t.cool = 0.2 if t.heavy else 0.42
			game.bolt(muzzle, best.chest() + Vector3(_dice.randf_range(-0.2, 0.2), _dice.randf_range(-0.2, 0.2), 0), game.tone_of(t.team), 0.07)
			game.sound.at("tiro", muzzle, 0.55, 10.0, 1.4)
			game.damage(best.id, 8.0 if t.heavy else 6.0, t.at, t.by, "body")
	for k in range(strikes.size() - 1, -1, -1):
		var s: Dictionary = strikes[k]
		s.delay -= dt
		if s.delay > 0.0:
			continue
		var tone := Color("ffa04a")
		if s.kind == "thunder":
			tone = Color("9ad8ff")
			game.bolt(s.at + Vector3(_dice.randf_range(-2, 2), 22, _dice.randf_range(-2, 2)), s.at, tone, 0.3)
		elif s.kind == "meteor":
			game.bolt(s.at + Vector3(8, 20, -6), s.at, tone, 0.5)
		game.fx.blast(s.at + Vector3(0, 0.4, 0), tone, s.radius * 0.8)
		game.sound.at("explosao", s.at, 0.8, 18.0)
		for p in game.pilots:
			if p.alive and (game.info[p.id].team != s.team or p.id == s.by) and p.chest().distance_to(s.at + Vector3(0, 1.0, 0)) < s.radius + 0.5:
				if game.map.ray(s.at + Vector3(0, 0.6, 0), p.chest()).is_empty():
					game.damage(p.id, s.damage * (0.5 if p.id == s.by else 1.0), s.at, s.by, "blast")
					if s.kind == "thunder":
						game.info[p.id].slow = maxf(game.info[p.id].slow, 0.9)
		s.ring.queue_free()
		strikes.remove_at(k)
	for k in range(vortexes.size() - 1, -1, -1):
		var v: Dictionary = vortexes[k]
		v.left -= dt
		v.node.scale = Vector3.ONE * (1.0 + 0.3 * sin(v.left * 14.0))
		if puff:
			var a := _dice.randf() * TAU
			game.fx.sparks(v.at + Vector3(cos(a) * 3.0, _dice.randf_range(-1, 1), sin(a) * 3.0), Color("b45cff"), 3, 6.0, 0.07, 0.4, Vector3(-cos(a), 0, -sin(a)), 10.0, 0.0)
		for p in game.pilots:
			if p.alive and game.info[p.id].team != v.team:
				var to: Vector3 = v.at - p.chest()
				if to.length() < v.radius and game.map.ray(v.at, p.chest()).is_empty():
					p.velocity += Vector3(to.x, 0, to.z).normalized() * 34.0 * dt
					game.info[p.id].slow = maxf(game.info[p.id].slow, 0.15)
		if v.left <= 0.0:
			game.fx.blast(v.at, Color("b45cff"), 4.0)
			game.sound.at("explosao", v.at, 1.0, 24.0, 0.7)
			for p in game.pilots:
				if p.alive and game.info[p.id].team != v.team and p.chest().distance_to(v.at) < 4.5:
					game.damage(p.id, 90.0, v.at, v.by, "blast")
			v.node.queue_free()
			vortexes.remove_at(k)
	for k in range(flares.size() - 1, -1, -1):
		var f: Dictionary = flares[k]
		f.delay -= dt
		if f.delay > 0.0:
			continue
		game.fx.blast(f.at, Color("fffbe8"), 1.6)
		game.sound.at("granada_bate", f.at, 1.0, 20.0, 1.8)
		for p in game.pilots:
			if not p.alive or (game.info[p.id].team == game.info[f.by].team and p.id != f.by):
				continue
			var to: Vector3 = f.at - p.eye()
			var off: float = p.aim_way().angle_to(to)
			if to.length() < 30.0 and off < 1.7 and game.map.clear(p.eye(), f.at):
				game.blind(p.id, lerpf(2.4, 0.5, off / 1.7))
		flares.remove_at(k)
