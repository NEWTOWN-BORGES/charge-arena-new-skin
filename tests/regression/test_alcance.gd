extends SceneTree
## O arco mira em todo o lado. Em todas as arenas que se jogam, das duas pontas do campo: o robô anda o arco inteiro, a mira só
## roda num sentido, chega em cheio a quase toda a parede de cada lado e a todos os aceleradores (com os obstáculos a mexer), a
## bola acelerada ainda vai ter ao rival, e quase não há sítio no arco de onde o tiro não dê em nada.
const Rules = preload("res://scripts/gameplay/arena_rules.gd")
const Campaign = preload("res://scripts/progression/campaign.gd")
const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
const LOOKS := 150
var failed := 0

func check(ok: bool, what: String) -> void:
	if ok: print("ok  ", what)
	else:
		failed += 1
		push_error("FAIL: " + what)

## O tiro deste sítio do arco: cada embate, até acertar no rival ou acabar.
func shot(r, team: int, angle: float, clock: float) -> Array:
	var heading: Vector2 = Rules.forward_direction(team, angle)
	var ball := {"owner": team, "p": Rules.track_position(team, angle) + heading * 0.64, "v": heading * Rules.BALL_SPEED, "bounces": 0, "damage": 1, "boosted": false}
	var hits: Array = []
	for tick in range(80):
		var before: int = ball.bounces
		var was: bool = ball.boosted
		var outcome: Dictionary = r.advance_ball(ball, 0.055, false, true, clock + tick * 0.055)
		if ball.bounces > before:
			hits.append({"p": ball.p, "boost": ball.boosted and not was})
		if not outcome.is_empty():
			hits.append({"p": ball.p, "end": outcome.kind})
			break
	return hits

## O acelerador a que o cano aponta a direito.
func pad_ahead(r, from: Vector2, way: Vector2) -> int:
	for i in r.boost_pads.size():
		var pad: Dictionary = r.boost_pads[i]
		var closing: float = way.dot(pad.n)
		if closing >= 0.0: continue
		var reach: float = (Vector2(pad.p) + pad.n * (Rules.PERIMETER_RADIUS + Rules.BALL_RADIUS) - from).dot(pad.n) / closing
		if reach > 0.0 and absf((from + way * reach - pad.p).dot(pad.along)) <= Rules.BOOST_HALF + 0.02: return i
	return -1

func _initialize() -> void:
	var maps: Array = []
	# (Os postos menores usam os ringues e os tijolos das outras; só o do MAGNUS se joga.)
	for level in Campaign.LEVELS:
		if not level.get("minor", false) or String(level.map.id) == "posto_05": maps.append(level.map)
	for world in ArenaTheme.WORLDS: maps.append(Campaign.quick_map(world))
	maps.append(Rules.pvp_map())
	for map in maps:
		var id := String(map.id)
		var r = Rules.new()
		r.set_map(map.duplicate(true))
		check(r.track_limit > Rules.TRACK_LIMIT - 0.03, "%s (%s): o arco inteiro, %.2f" % [id, map.outline, r.track_limit])
		var last := -INF
		var turns := true
		var roomy := true
		for k in range(LOOKS + 1):
			var a: float = lerpf(-r.track_limit, r.track_limit, float(k) / LOOKS)
			var way: Vector2 = Rules.forward_direction(0, a)
			var turn: float = atan2(way.x, -way.y)
			if turn <= last: turns = false
			last = turn
			# O cano fica sempre dentro do campo, longe das paredes.
			var muzzle: Vector2 = Rules.track_position(0, a) + way * 0.64
			for i in r.walls.size():
				if muzzle.distance_to(Geometry2D.get_closest_point_to_segment(muzzle, r.walls[i], r.walls[(i + 1) % r.walls.size()])) < Rules.PERIMETER_RADIUS + Rules.BALL_RADIUS + 0.03: roomy = false
		check(turns and rad_to_deg(last) > 50.0, "%s: a mira abre sempre, até %d graus" % [id, roundi(rad_to_deg(last))])
		check(roomy, "%s: o cano não entra na parede nas pontas do arco" % id)
		for team in range(2):
			var wall := {}
			var pads := {}
			var after := [0, 0]
			var useful := 0
			for k in range(LOOKS + 1):
				var a: float = lerpf(-r.track_limit, r.track_limit, float(k) / LOOKS)
				var hits: Array = shot(r, team, a, (k % 7) * 1.7)
				if hits.is_empty(): continue
				var first: Dictionary = hits[0]
				if not first.has("end") and absf(first.p.y) < Rules.HALF_LENGTH - 0.8 and absf(first.p.x) > 4.6:
					wall[Vector2i(int(signf(first.p.x)), floori(first.p.y))] = true
				if first.get("boost", false):
					pads[pad_ahead(r, Rules.track_position(team, a), Rules.forward_direction(team, a))] = true
					after[0] += 1
					if hits.back().get("end", "") in ["brick", "player", "goal"]: after[1] += 1
				if hits.back().get("end", "") in ["brick", "player", "goal"]: useful += 1
			var stretch: int = 2 * int(2.0 * (Rules.HALF_LENGTH - 0.8))
			check(wall.size() >= stretch * 0.80, "%s, equipa %d: %d%% das paredes laterais em cheio" % [id, team, roundi(100.0 * wall.size() / stretch)])
			check(pads.size() == r.boost_pads.size(), "%s, equipa %d: %d de %d aceleradores em cheio" % [id, team, pads.size(), r.boost_pads.size()])
			if after[0] > 0:
				check(float(after[1]) / after[0] > 0.7, "%s, equipa %d: %d%% das bolas aceleradas vão ter ao rival" % [id, team, roundi(100.0 * after[1] / after[0])])
			check(useful > LOOKS * 0.72, "%s, equipa %d: %d%% do arco dá em alguma coisa" % [id, team, roundi(100.0 * useful / (LOOKS + 1))])
	print("TEST PASSED" if failed == 0 else "TEST FAILED")
	quit(1 if failed > 0 else 0)
