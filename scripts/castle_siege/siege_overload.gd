extends Node3D
## SOBRECARGA: o objetivo do Castle Siege 3 contra 3 (escolhe-se no ecrã de escolha; o CERCO,
## partir o castelo todo, fica como o outro objetivo).
##
## Há uma só Carga no mapa, no meio. Quem lhe toca leva-a a flutuar por cima da cabeça, anda um
## pouco mais devagar e pode disparar. PASSAR atira a Carga para onde aponta (um
## colega apanha-a, um inimigo pode intercetá-la). Larga-a ao morrer, quando o gancho de um
## inimigo o puxa (a Carga fica para quem lançou o gancho) ou com um empurrão forte; no chão,
## qualquer um a apanha, e ao fim de 6 s volta ao meio. A Carga não entra nos castelos.
##
## Cada castelo tem um núcleo à frente do portão, fora da barreira. Ligar a Carga ao núcleo
## inimigo dá 8 s de SOBRECARGA: os defensores desligam-na ficando 3 s no anel (com atacantes
## também lá, ninguém avança). No fim, BOOM: o núcleo perde um dos 3 fusíveis, rebenta um pedaço
## da muralha da frente, quem está perto é empurrado e o castelo fica 10 s com escudo; a Carga
## volta ao meio em 5 s. Três fusíveis ganham; ao fim de 5 minutos ganha quem rebentou mais;
## empatados, MORTE SÚBITA: a Carga fica supercarregada (5 s) e a próxima ganha.
##
## Na rede, o anfitrião decide tudo; no P2 (`remote`) só se mostra o que ele manda.

const Config = preload("res://scripts/castle_siege/siege_config.gd")

enum { HOME, CARRIED, LOOSE, PLUGGED, RESET }

const FUSES := 3
const POWER_RADIUS := 12.0
const POWER_PER_SECOND := 1.6
const POWER_FOR_RESULT := 18.0
const MATCH_TIME := 300.0          # 5 minutos
const OVERLOAD_TIME := 8.0         # a sobrecarga, depois de ligada
const SUDDEN_OVERLOAD := 5.0       # …na morte súbita
const UNPLUG_TIME := 3.0           # os defensores no anel, para a desligar
const RING := 3.2                  # o anel do núcleo (m)
const PLUG_REACH := 2.3            # a Carga liga-se a esta distância do núcleo
const LOOSE_TIME := 6.0            # no chão, até voltar ao meio
const RESET_TIME := 5.0            # depois do boom, até voltar ao meio
const SHIELD_TIME := 10.0          # o escudo do castelo atingido
const THROW_SPEED := 18.0
const THROW_LIFT := 3.0
const GRAVITY := 9.0               # a Carga é leve: voa em arco comprido
const PUSH_DROP := 7.5             # um empurrão a partir disto faz largar a Carga
const KNOCK_RADIUS := 7.5          # quem está perto do núcleo é empurrado
const NO_CATCH := 0.5              # quem a atirou não a volta a apanhar logo
const HOVER := 0.95                # no chão, flutua a esta altura
const OVER_HEAD := 2.45            # levada, flutua por cima da cabeça
const CATCH_FLAT := 1.6            # apanha-se a esta distância (no chão)…
const CATCH_LOW := -0.4            # …entre um pouco abaixo dos pés…
const CATCH_HIGH := 2.7            # …e um pouco acima da cabeça
const SUN := Color("ffd23f")
const ALARM := Color("ff3b2f")

## O que aconteceu: "pick", "steal", "throw", "drop", "plug", "unplug", "boom", "home",
## "sudden" e "outside" (quem a leva entrou no seu castelo: a Carga volta ao meio).
## `team` é a equipa de quem o fez (no "plug", "unplug" e "boom": a do núcleo); `who`, o robô.
signal event(kind: String, team: int, who)
signal castle_collapsing(team: int, stage: int)

var view
var state: int = HOME
var carrier = null
var at := Vector3.ZERO             # onde está a Carga (mundo)
var velocity := Vector3.ZERO       # a voar (atirada ou largada)
var timer := 0.0                   # no chão: até voltar; ligada: a sobrecarga; depois do boom: até voltar
var plugged := -1                  # a equipa cujo núcleo está ligado
var plugged_by = null              # quem a ligou
const NEXUS_DURATIONS := [5, 8, 10, 15]

static func duration_option(minutes: Variant) -> int:
	return int(minutes) if int(minutes) in NEXUS_DURATIONS else 10

var unplug_seconds := UNPLUG_TIME
var unplug := 0.0                  # quanto os defensores já a desligaram (s)
var contested := false             # há gente das duas equipas no anel
var fuses: Array = [FUSES, FUSES]  # por equipa: os fusíveis que o núcleo ainda tem
var shield: Array = [0.0, 0.0]     # por equipa: o escudo depois de um boom (s)
var sudden := false                # MORTE SÚBITA
var time_over := false             # o tempo acabou com a Carga ligada: decide-se quando ela se resolver
var home := Vector3.ZERO           # onde a Carga nasce (o meio do corredor do meio, no chão)
var cores: Array = [Vector3.ZERO, Vector3.ZERO]      # o núcleo de cada equipa (no chão)
var tactical := false
var sites: Array = [[], []]
var site_alive: Array = [[], []]
var stations: Array = []
var _station_markers: Array = []
var station_index := 0
var active_site := 0
var _target_cache: Dictionary = {}
var fronts: Array = [Vector3.RIGHT, Vector3.LEFT]   # para onde olha cada castelo
var remote := false                # na rede, no P2
var picks := 0                     # para os testes e o diagnóstico
var throws := 0
var booms := 0

var _no_catch: Dictionary = {}     # robô → segundos até poder voltar a apanhá-la
var _orb: Node3D
var _orb_mat: StandardMaterial3D
var _ring_mat: StandardMaterial3D
var _orb_rings: Array = []
var _light: OmniLight3D
var _cores: Array = []             # por equipa: {"root", "core", "fuses", "ring", "dome", "dome_mat"}
var _clock := 0.0
var _beep := 0.0
var _rest_check := 0.0
var _net_at := Vector3.ZERO
var _snapped := false              # o meio e os núcleos já encaixados nos caminhos dos bots

func setup(p_view) -> void:
	view = p_view
	unplug_seconds = 4.0 if view.map_id == "nexus" else UNPLUG_TIME
	name = "Sobrecarga"
	tactical = view.map.get_script_constant_map().has("CHARGE_STATIONS")
	home = _home_point()
	for team in [Config.TEAM_BLUE, Config.TEAM_RED]:
		var field = view.castles[team]
		fronts[team] = field.front
		cores[team] = _core_point(field)
		if tactical:
			for z in view.map.TARGET_LANES:
				var pos := Vector3(-view.map.TARGET_X if team == Config.TEAM_BLUE else view.map.TARGET_X, 0, z)
				sites[team].append(pos)
				site_alive[team].append(true)
				_build_core(team, sites[team].size() - 1, pos)
		else:
			sites[team].append(cores[team])
			site_alive[team].append(true)
			_build_core(team, 0, cores[team])
	if tactical:
		for p in view.map.CHARGE_STATIONS:
			stations.append(p + Vector3.UP * HOVER)
			var ring := TorusMesh.new()
			ring.inner_radius = 1.1
			ring.outer_radius = 1.25
			ring.rings = 24
			ring.ring_segments = 4
			var marker: MeshInstance3D = _mesh(self, ring, _mat(SUN, 0.6), p + Vector3.UP * 0.06)
			_station_markers.append(marker)
		station_index = 1
		home = stations[station_index]
	_build_orb()
	at = home
	_net_at = home
	for r in view.robots:
		watch(r)
	_animate(0.0)

## Liga-se a um robô: larga a Carga quando morre ou é empurrado com força.
func watch(r) -> void:
	r.died.connect(func(_pos: Vector3, _from: Vector3) -> void:
		if carrier == r:
			drop(r, Vector3.UP * 2.5))
	if r.has_signal("shoved"):
		r.shoved.connect(func(impulse: Vector3) -> void:
			if carrier == r and impulse.length() >= PUSH_DROP:
				drop(r, impulse * 0.45 + Vector3.UP * 3.0))

# ---------------------------------------------------------------- onde ficam as coisas

## O meio do corredor do meio (onde ele cruza x = 0), no chão.
func _home_point() -> Vector3:
	var lanes: Array = view.map.routes()
	var lane: Array = lanes[1] if lanes.size() > 1 else lanes[0]
	var p: Vector3 = lane[lane.size() / 2]
	for i in lane.size() - 1:
		var a: Vector3 = lane[i]
		var b: Vector3 = lane[i + 1]
		if (a.x <= 0.0 and b.x >= 0.0) or (a.x >= 0.0 and b.x <= 0.0):
			var k: float = 0.0 if is_equal_approx(a.x, b.x) else -a.x / (b.x - a.x)
			p = a.lerp(b, k)
			break
	return _floor(p, 14.0, 30.0) + Vector3(0, HOVER, 0)

## O chão (o mapa ou tijolos) por baixo de `p`, procurado de `above` m acima até `depth` m.
func _floor(p: Vector3, above: float, depth: float) -> Vector3:
	var from: Vector3 = p + Vector3(0, above, 0)
	var hit: Dictionary = view.combat.trace(null, from, Vector3.DOWN, depth, false, true)
	if bool(hit.hit) and (hit.normal as Vector3).y > 0.6:
		return hit.pos
	return Vector3(p.x, p.y, p.z)

## Uns instantes depois de a partida começar (a física já vê o mapa e os castelos acabados de
## montar, e os caminhos dos bots estão prontos): o meio e os núcleos assentam no chão a sério e
## passam para o sítio mais perto onde se chega a andar (no ARENA, o meio é em cima dos blocos).
func _snap_to_paths() -> void:
	if _clock < 0.8:
		return
	var nav = view.get("nav")
	if nav != null and not bool(nav.done):
		return
	if nav == null and not (view.get("bots") as Array).is_empty():
		return   # os caminhos ainda não começaram
	_snapped = true
	if tactical:
		for team in 2:
			for k in sites[team].size():
				var p: Vector3 = sites[team][k]
				var walk: Vector3 = nav.closest(p) if nav != null else p
				sites[team][k] = _floor(walk, 3.0, 8.0)
				(_cores[team * 3 + k].root as Node3D).position = sites[team][k]
			cores[team] = sites[team][1]
		for k in stations.size():
			var p: Vector3 = stations[k] - Vector3.UP * HOVER
			var walk: Vector3 = nav.closest(p) if nav != null else p
			stations[k] = _floor(walk, 3.0, 8.0) + Vector3.UP * HOVER
			(_station_markers[k] as Node3D).position = stations[k] - Vector3.UP * (HOVER - 0.06)
		home = stations[station_index]
		if state == HOME:
			at = home
		return
	home = _home_point()
	for team in 2:
		cores[team] = _core_point(view.castles[team])
	if nav != null:
		var ground: Vector3 = home - Vector3(0, HOVER, 0)
		var walk: Vector3 = nav.closest(ground)
		if Vector2(walk.x - ground.x, walk.z - ground.z).length() < 8.0 and walk != Vector3.ZERO:
			home = _floor(walk, 1.0, 3.0) + Vector3(0, HOVER, 0)
		for team in 2:
			var c: Vector3 = cores[team]
			var w: Vector3 = nav.closest(c)
			if Vector2(w.x - c.x, w.z - c.z).length() < 2.0 and w != Vector3.ZERO:
				cores[team] = _floor(w, 1.0, 3.0)
	for team in 2:
		sites[team][0] = cores[team]
		(_cores[team].root as Node3D).position = cores[team]
	if state == HOME:
		at = home

## O núcleo: à frente das torres do portão, fora da barreira, no chão.
func _core_point(field) -> Vector3:
	var f: Vector3 = field.front
	var base: Vector3 = field.front_point()
	for d in [2.7, 2.2, 3.4, 1.8, 4.2]:
		var p: Vector3 = base + f * d
		var g: Vector3 = _floor(p, 3.0, 8.0)
		if absf(g.y - base.y) < 1.6 and g != p:
			return g
	return base + f * 2.7

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## Está no anel do núcleo de `team`?
func in_ring(r, team: int) -> bool:
	var point: Vector3 = plugged_point() if plugged == team else cores[team]
	return r != null and is_instance_valid(r) and bool(r.alive) and _flat(r.global_position, point) < RING and absf(r.global_position.y - point.y) < 2.6

func plugged_point() -> Vector3:
	return sites[plugged][active_site] if plugged >= 0 else Vector3.ZERO

func event_point(team: int) -> Vector3:
	return sites[team][active_site] if tactical else cores[team]

func target_core(team: int, from_position: Vector3) -> Vector3:
	if not tactical:
		return cores[team]
	var cell := Vector2i(floori(from_position.x / 8.0), floori(from_position.z / 8.0))
	var key := Vector3i(team, cell.x, cell.y)
	if _target_cache.has(key) and _clock < float(_target_cache[key].until):
		return _target_cache[key].point
	var best := Vector3.ZERO
	var cost := INF
	for k in sites[team].size():
		if not site_alive[team][k]:
			continue
		var p: Vector3 = sites[team][k]
		var distance := from_position.distance_to(p)
		if view.nav != null and view.nav.done:
			var path: PackedVector3Array = view.nav.path(from_position, p)
			if path.is_empty() or path[-1].distance_to(p) > 2.0:
				continue
			distance = 0.0
			for i in range(1, path.size()):
				distance += path[i - 1].distance_to(path[i])
		if distance < cost:
			best = p
			cost = distance
	var result: Vector3 = best if cost < INF else cores[team]
	_target_cache[key] = {"point": result, "until": _clock + 2.0}
	if _target_cache.size() > 128:
		_target_cache.clear()
	return result

## O núcleo de `team` pode ser ligado agora?
func open(team: int) -> bool:
	return float(shield[team]) <= 0.0

# ---------------------------------------------------------------- o jogo

func _physics_process(dt: float) -> void:
	_clock += dt
	for team in 2:
		shield[team] = maxf(float(shield[team]) - dt, 0.0)
	for r in _no_catch.keys():
		_no_catch[r] = float(_no_catch[r]) - dt
		if float(_no_catch[r]) <= 0.0:
			_no_catch.erase(r)
	if remote:
		at = at.lerp(_net_at, minf(dt * 14.0, 1.0)) if at.distance_to(_net_at) < 6.0 else _net_at
		_animate(dt)
		return
	if not _snapped:
		_snap_to_paths()
	if view.winner < 0:
		if state == CARRIED or state == PLUGGED:
			for r in view.robots:
				if r.alive and r.global_position.distance_squared_to(at) <= POWER_RADIUS * POWER_RADIUS and not view.in_own_castle(r):
					r.kit.charge_ultimate(dt * POWER_PER_SECOND)
		match state:
			HOME:
				_try_pick()
			CARRIED:
				_carry()
			LOOSE:
				_fly(dt)
				if state == LOOSE:
					timer -= dt
					if timer <= 0.0:
						_go_home()
					else:
						_try_pick()
			PLUGGED:
				_overload(dt)
			RESET:
				timer -= dt
				if timer <= 0.0:
					state = HOME
					at = home
					_say("home", -1, null)
	_animate(dt)

func _try_pick() -> void:
	var best = null
	var best_d: float = CATCH_FLAT
	for r in view.robots:
		if not is_instance_valid(r) or not bool(r.alive) or _no_catch.has(r) or r.assembling():
			continue
		var p: Vector3 = r.global_position
		var dy: float = at.y - p.y
		var d: float = _flat(p, at)
		if d < best_d and dy > CATCH_LOW and dy < CATCH_HIGH:
			best = r
			best_d = d
	if best != null:
		pick(best)

## `r` fica com a Carga.
func pick(r, kind: String = "pick") -> void:
	carrier = r
	r.carrying = true
	state = CARRIED
	velocity = Vector3.ZERO
	at = r.global_position + Vector3(0, OVER_HEAD, 0)
	picks += 1
	_say(kind, int(r.team), r)

func _release(r) -> void:
	carrier = null
	if r != null and is_instance_valid(r):
		r.carrying = false

func _carry() -> void:
	var r = carrier
	if r == null or not is_instance_valid(r) or not bool(r.alive):
		drop(r, Vector3.UP * 2.5)
		return
	at = r.global_position + Vector3(0, OVER_HEAD, 0)
	if view.has_method("in_own_castle") and view.in_own_castle(r):
		# A Carga não entra nos castelos (lá dentro o inimigo não chega): volta ao meio.
		_release(r)
		_say("outside", int(r.team), r)
		_go_home()
		return
	# Ligar: tocar no núcleo inimigo (sem escudo).
	var enemy: int = 1 - int(r.team)
	if open(enemy):
		for k in sites[enemy].size():
			var point: Vector3 = sites[enemy][k]
			if site_alive[enemy][k] and _flat(r.global_position, point) < PLUG_REACH and absf(r.global_position.y - point.y) < 2.5:
				active_site = k
				_plug(r, enemy)
				break

func request_pass(r) -> void:
	if view.winner >= 0 or r != carrier or state != CARRIED or not r.alive:
		return
	if remote:
		view.net.send_pass(r.aim_dir(0.0))
	else:
		throw(r)

## PASSAR: a Carga sai para onde `r` aponta (ou `dir`, o que o P2 mandou), em arco.
func throw(r, dir: Vector3 = Vector3.ZERO) -> void:
	if remote or state != CARRIED or carrier != r:
		return
	if dir == Vector3.ZERO:
		dir = r.aim_dir(0.0)
	_release(r)
	at = r.eye() + dir * 0.9
	velocity = dir * THROW_SPEED + Vector3.UP * THROW_LIFT
	state = LOOSE
	timer = LOOSE_TIME
	_no_catch[r] = NO_CATCH
	throws += 1
	_say("throw", int(r.team), r)

## `r` larga a Carga (morreu, foi empurrado…), com o impulso `vel`.
func drop(r, vel: Vector3 = Vector3.ZERO) -> void:
	if remote or state != CARRIED or carrier != r:
		return
	_release(r)
	velocity = vel
	state = LOOSE
	timer = LOOSE_TIME
	if r != null and is_instance_valid(r):
		_no_catch[r] = NO_CATCH
	_say("drop", int(r.team) if r != null and is_instance_valid(r) else -1, r)

## O gancho de `by` apanhou `victim`: se ele levava a Carga, ela passa para quem lançou o gancho.
func hooked(victim, by) -> void:
	if remote or state != CARRIED or carrier != victim or by == null or not is_instance_valid(by) or not bool(by.alive):
		return
	_release(victim)
	pick(by, "steal")

## A voar: cai, bate e ressalta; pousa a flutuar por cima do chão.
func _fly(dt: float) -> void:
	_rest_check -= dt
	if velocity == Vector3.ZERO:
		if _rest_check <= 0.0:
			# Pousada em cima de tijolos que entretanto se partiram: volta a cair.
			_rest_check = 0.25
			var below: Dictionary = view.combat.trace(null, at, Vector3.DOWN, HOVER + 0.3, false, true)
			if not bool(below.hit):
				velocity = Vector3(0, -1.0, 0)
		return
	velocity.y -= GRAVITY * dt
	var step: Vector3 = velocity * dt
	var hit: Dictionary = view.combat.trace(null, at, step.normalized(), step.length() + 0.3, false, true)
	if bool(hit.hit):
		var n: Vector3 = hit.normal
		if n.y > 0.6:
			at = (hit.pos as Vector3) + Vector3(0, HOVER, 0)
			velocity = Vector3.ZERO
			_landed()
			return
		at = (hit.pos as Vector3) + n * 0.3
		velocity = velocity.bounce(n) * 0.45
		return
	at += step
	if at.y < -30.0:
		_go_home()   # caiu do mapa

## Pousou: dentro de um castelo não se chega lá (volta ao meio).
func _landed() -> void:
	for team in view.footprints:
		var box: AABB = view.footprints[team]
		if at.x > box.position.x and at.x < box.end.x and at.z > box.position.z and at.z < box.end.z:
			_go_home()
			return

func _go_home() -> void:
	var from: Vector3 = at
	_release(carrier)
	state = HOME
	velocity = Vector3.ZERO
	at = home
	if view.fx != null:
		view.fx.respawn_beam(from - Vector3(0, HOVER, 0), SUN)
	_say("home", -1, null)

func _plug(r, team: int) -> void:
	_release(r)
	state = PLUGGED
	plugged = team
	plugged_by = r
	timer = SUDDEN_OVERLOAD if sudden else OVERLOAD_TIME
	unplug = 0.0
	contested = false
	at = event_point(team) + Vector3(0, 1.35, 0)
	_beep = 0.0
	_say("plug", team, r)

## Ligada: a contagem, o anel (desligar ou travar) e o boom.
func _overload(dt: float) -> void:
	var team: int = plugged
	timer -= dt
	var defenders := 0
	var attackers := 0
	for r in view.robots:
		if in_ring(r, team):
			if int(r.team) == team:
				defenders += 1
			else:
				attackers += 1
	contested = defenders > 0 and attackers > 0
	if defenders > 0 and attackers == 0:
		unplug += dt
	elif defenders == 0:
		unplug = maxf(unplug - dt * 0.5, 0.0)
	_beep -= dt
	if _beep <= 0.0:
		_beep = lerpf(0.18, 0.8, clampf(timer / OVERLOAD_TIME, 0.0, 1.0))
		_sound("cs_tick", event_point(team), -2.0, 1.0 + (1.0 - clampf(timer / OVERLOAD_TIME, 0.0, 1.0)) * 0.5)
	if unplug >= unplug_seconds:
		_unplug(team)
	elif timer <= 0.0:
		_boom(team)

func _unplug(team: int) -> void:
	for r in view.robots:
		if r.team == team and in_ring(r, team):
			r.kit.charge_ultimate(POWER_FOR_RESULT)
	state = LOOSE
	plugged = -1
	plugged_by = null
	unplug = 0.0
	contested = false
	at = event_point(team) + Vector3(0, 1.4, 0)
	velocity = (fronts[team] as Vector3) * 6.0 + Vector3.UP * 6.0
	timer = LOOSE_TIME
	_say("unplug", team, null)
	if time_over:
		_decide_time()

func _boom(team: int) -> void:
	var by = plugged_by
	for r in view.robots:
		if r.team != team and (r == by or in_ring(r, team)):
			r.kit.charge_ultimate(POWER_FOR_RESULT)
	fuses[team] = maxi(int(fuses[team]) - 1, 0)
	if tactical:
		site_alive[team][active_site] = false
		_target_cache.clear()
		station_index = (station_index + 1) % stations.size()
		home = stations[station_index]
	booms += 1
	plugged = -1
	plugged_by = null
	unplug = 0.0
	contested = false
	state = RESET
	timer = RESET_TIME
	shield[team] = SHIELD_TIME
	_blast(team)
	view.castles[team].set_armor(SHIELD_TIME)
	_say("boom", team, by)
	if int(fuses[team]) <= 0 or sudden:
		view._finish(1 - team)
	elif time_over:
		_decide_time()

## O boom: rebenta o pedaço da muralha à volta do portão e empurra quem está perto do núcleo.
func _blast(team: int) -> void:
	var field = view.castles[team]
	var stage: int = FUSES - int(fuses[team]) - 1
	castle_collapsing.emit(team, stage)
	field.collapse_section(stage)
	var core: Vector3 = event_point(team)
	for r in view.robots:
		if not is_instance_valid(r) or not bool(r.alive):
			continue
		var away: Vector3 = r.global_position - core
		away.y = 0.0
		if away.length() < KNOCK_RADIUS:
			var dir: Vector3 = away.normalized() if away.length() > 0.2 else fronts[team]
			r.push(dir * 11.0 + Vector3.UP * 5.0)

# ---------------------------------------------------------------- o tempo

## O tempo acabou (o castelo chama-a): ganha quem rebentou mais fusíveis; com a Carga ligada,
## espera-se pelo fim dessa sobrecarga; empatados, MORTE SÚBITA.
func time_up() -> void:
	if remote or sudden or time_over or view.winner >= 0:
		return
	if state == PLUGGED:
		time_over = true
		return
	_decide_time()

func _decide_time() -> void:
	time_over = false
	var blue: int = blown_by(Config.TEAM_BLUE)
	var red: int = blown_by(Config.TEAM_RED)
	if blue != red:
		view._finish(Config.TEAM_BLUE if blue > red else Config.TEAM_RED, true)
		return
	sudden = true
	_say("sudden", -1, null)

## Quantos fusíveis a equipa `team` já rebentou ao inimigo.
func blown_by(team: int) -> int:
	return FUSES - int(fuses[1 - team])

# ---------------------------------------------------------------- avisos, sons e efeitos

func _say(kind: String, team: int, who) -> void:
	effects(kind, team)
	event.emit(kind, team, who)

## Os sons e os efeitos de cada acontecimento (no P2 chegam da rede).
func effects(kind: String, team: int) -> void:
	match kind:
		"pick", "steal":
			_sound("power", at, -3.0)
			if view.fx != null:
				view.fx.respawn_beam(at - Vector3(0, OVER_HEAD, 0), Config.team_color(team) if team >= 0 else SUN)
		"throw":
			_sound("boost", at, -4.0)
		"drop":
			_sound("bounce", at, -2.0)
		"plug":
			_sound("surge", event_point(team), 0.0)
			_sound("k:spaceEngineLow_000", event_point(team), -4.0)
			if view.gfx != null:
				view.gfx.siege_explosion(event_point(team) + Vector3(0, 1.3, 0), 1.2, ALARM)
		"unplug":
			_sound("k:forceField_001", event_point(team), -1.0)
			_sound("shield", event_point(team), -4.0)
		"boom":
			var core: Vector3 = event_point(team)
			if view.gfx != null:
				view.gfx.shake_focus = 1.0
				view.gfx.siege_explosion(core + Vector3(0, 1.2, 0), 4.0, ALARM)
				var across := Vector3(-(fronts[team] as Vector3).z, 0.0, (fronts[team] as Vector3).x)
				var gate: Vector3 = core - (fronts[team] as Vector3) * 3.0
				for k in 3:
					var spot: Vector3 = gate + across * (float(k) - 1.0) * 3.2 + Vector3(0, 1.5 + 0.6 * float(k % 2), 0)
					get_tree().create_timer(0.12 + 0.16 * k, true, false, true).timeout.connect(func() -> void:
						if is_instance_valid(self) and view.gfx != null:
							view.gfx.siege_explosion(spot, 3.0, Config.team_color(team)))
			if view.fx != null:
				view.fx.explosion(core + Vector3(0, 1.0, 0))
			_sound("unleash", core, 0.0)
			_sound("k:explosionCrunch_004", core, 1.0)
			_sound("cs_crumble_%d" % randi_range(0, 2), core, 0.0)
		"home":
			_sound("ready", home, -6.0)
			if view.fx != null:
				view.fx.respawn_beam(home - Vector3(0, HOVER, 0), SUN)
		"sudden":
			if view.get("audio") != null:
				view.audio.play("k:jingles_HIT13", -3.0, 0.9)
		"outside":
			_sound("k:error_001", at, -6.0)

func _sound(sound: String, where: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	if view.get("audio") != null:
		view.audio.play_at(sound, where, volume_db, pitch, 0.05)

# ---------------------------------------------------------------- o que se vê

func _mat(color: Color, glow: float = 0.0, alpha: float = 1.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color, alpha)
	if alpha < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m

func _mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

## A Carga: um núcleo de energia com dois anéis a rodar e uma luz.
func _build_orb() -> void:
	_orb = Node3D.new()
	_orb.name = "Carga"
	add_child(_orb)
	var ball := SphereMesh.new()
	ball.radius = 0.3
	ball.height = 0.6
	ball.radial_segments = 18
	ball.rings = 9
	_orb_mat = _mat(SUN, 1.5)
	_mesh(_orb, ball, _orb_mat)
	_ring_mat = _mat(SUN.lightened(0.2), 1.1)
	for k in 2:
		var torus := TorusMesh.new()
		torus.inner_radius = 0.42 + 0.1 * k
		torus.outer_radius = 0.48 + 0.1 * k
		torus.rings = 24
		torus.ring_segments = 6
		var ring: MeshInstance3D = _mesh(_orb, torus, _ring_mat)
		ring.rotation = Vector3(PI * 0.5 if k == 0 else 0.3, 0.0, 0.0 if k == 0 else 0.5)
		_orb_rings.append(ring)
	if not bool(view.get("weak_device")):
		_light = OmniLight3D.new()
		_light.light_color = SUN
		_light.light_energy = 1.4
		_light.omni_range = 4.5
		_light.shadow_enabled = false
		_orb.add_child(_light)

## O núcleo de uma equipa: a base, a esfera na cor da equipa, os três fusíveis, o anel no chão e
## a cúpula do escudo.
func _build_core(team: int, site: int, point: Vector3) -> void:
	var color: Color = Config.team_color(team)
	var root := Node3D.new()
	root.name = "Nucleo%s" % ("Azul" if team == Config.TEAM_BLUE else "Vermelho")
	add_child(root)
	root.position = point
	if tactical:
		var label := Label3D.new()
		label.text = ["A", "B", "C"][site]
		label.position = Vector3(0, 2.8, 0)
		label.font_size = 64
		label.pixel_size = 0.012
		label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		label.modulate = color
		root.add_child(label)
	var base := CylinderMesh.new()
	base.top_radius = 0.85
	base.bottom_radius = 1.05
	base.height = 0.4
	base.radial_segments = 24
	_mesh(root, base, _mat(Color(0.13, 0.15, 0.22)), Vector3(0, 0.2, 0))
	var pillar := CylinderMesh.new()
	pillar.top_radius = 0.22
	pillar.bottom_radius = 0.32
	pillar.height = 0.8
	pillar.radial_segments = 12
	_mesh(root, pillar, _mat(Color(0.2, 0.22, 0.3)), Vector3(0, 0.75, 0))
	var ball := SphereMesh.new()
	ball.radius = 0.36
	ball.height = 0.72
	ball.radial_segments = 16
	ball.rings = 8
	var core_mat: StandardMaterial3D = _mat(color, 2.2)
	_mesh(root, ball, core_mat, Vector3(0, 1.35, 0))
	var fuse_mats: Array = []
	var tube := CapsuleMesh.new()
	tube.radius = 0.11
	tube.height = 0.75
	for k in FUSES:
		var a: float = TAU * float(k) / float(FUSES) + PI * 0.5
		var m: StandardMaterial3D = _mat(color, 2.5)
		fuse_mats.append(m)
		_mesh(root, tube, m, Vector3(cos(a) * 0.62, 0.78, sin(a) * 0.62))
	var torus := TorusMesh.new()
	torus.inner_radius = RING - 0.14
	torus.outer_radius = RING
	torus.rings = 48
	torus.ring_segments = 4
	var ring_mat: StandardMaterial3D = _mat(color, 1.5, 0.75)
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var ring: MeshInstance3D = _mesh(root, torus, ring_mat, Vector3(0, 0.06, 0))
	ring.scale = Vector3(1.0, 0.25, 1.0)
	var dome := SphereMesh.new()
	dome.radius = 1.7
	dome.height = 3.4
	dome.radial_segments = 24
	dome.rings = 12
	var dome_mat: StandardMaterial3D = _mat(color.lightened(0.3), 0.8, 0.22)
	dome_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var dome_node: MeshInstance3D = _mesh(root, dome, dome_mat, Vector3(0, 0.9, 0))
	dome_node.visible = false
	_cores.append({"root": root, "core": core_mat, "fuses": fuse_mats, "ring": ring_mat, "dome": dome_node, "dome_mat": dome_mat, "color": color, "team": team, "site": site})

func _animate(dt: float) -> void:
	if _orb == null:
		return
	for k in _station_markers.size():
		(_station_markers[k] as Node3D).scale = Vector3.ONE * (1.0 + 0.12 * sin(_clock * 4.0) if k == station_index else 0.8)
	_orb.visible = state != RESET
	var bob: float = sin(_clock * 3.0) * 0.08 if velocity == Vector3.ZERO and state in [HOME, LOOSE] else 0.0
	_orb.global_position = at + Vector3(0, bob, 0)
	for k in _orb_rings.size():
		(_orb_rings[k] as Node3D).rotate_y(dt * (2.2 if k == 0 else -3.1))
	var color: Color = SUN
	var carried: bool = state == CARRIED and carrier != null and is_instance_valid(carrier)
	if carried:
		color = Config.team_color(int(carrier.team)).lightened(0.1)
	elif state == PLUGGED:
		color = ALARM.lerp(Color.WHITE, 0.3 * (0.5 + 0.5 * sin(_clock * 14.0)))
	_orb_mat.albedo_color = color
	_orb_mat.emission = color
	_ring_mat.emission = color.lightened(0.3)
	_ring_mat.albedo_color = color.lightened(0.3)
	# Levada, mais pequena (por cima da cabeça não tapa a vista); supercarregada, maior.
	_orb.scale = Vector3.ONE * (0.72 if carried else 1.0) * (1.25 if sudden else 1.0) * (1.0 + 0.06 * sin(_clock * 6.0))
	if _light != null:
		_light.light_color = color
		_light.light_energy = 2.0 if state == PLUGGED else (0.8 if carried else 1.3)
	for c: Dictionary in _cores:
		var team: int = c.team
		var site: int = c.site
		var base: Color = c.color
		var lit: bool = plugged == team and active_site == site
		var pulse: float = 0.5 + 0.5 * sin(_clock * 12.0)
		var core_color: Color = ALARM.lerp(Color.WHITE, 0.3 * pulse) if lit else (base if site_alive[team][site] else Color(0.08, 0.08, 0.1))
		(c.core as StandardMaterial3D).albedo_color = core_color
		(c.core as StandardMaterial3D).emission = core_color
		(c.ring as StandardMaterial3D).albedo_color = Color(ALARM if lit else base, 0.45 + (0.4 * pulse if lit else 0.3))
		(c.ring as StandardMaterial3D).emission = ALARM if lit else base
		for k in (c.fuses as Array).size():
			var m: StandardMaterial3D = c.fuses[k]
			var alive: bool = bool(site_alive[team][site]) if tactical else k < int(fuses[team])
			m.albedo_color = base if alive else Color(0.08, 0.08, 0.1)
			m.emission_enabled = alive
		var s: float = float(shield[team])
		(c.dome as Node3D).visible = s > 0.0
		if s > 0.0:
			(c.dome_mat as StandardMaterial3D).albedo_color = Color(base.lightened(0.3), 0.16 + 0.08 * sin(_clock * 5.0) * clampf(s, 0.0, 1.0))

# ---------------------------------------------------------------- na rede

## No P2: um acontecimento que o anfitrião mandou (os sons, os efeitos e os avisos).
func remote_event(kind: String, team: int, who) -> void:
	effects(kind, team)
	event.emit(kind, team, who)

## O estado para o P2 (o anfitrião manda-o com o dos robôs).
func net_state() -> Array:
	var who: int = int(carrier.get_meta("net_idx", -1)) if carrier != null and is_instance_valid(carrier) else -1
	return [state, at, who, timer, plugged, unplug, fuses[0], fuses[1], shield[0], shield[1], sudden, contested, active_site, station_index, site_alive.duplicate(true)]

## No P2: o que o anfitrião mandou.
func net_apply(s: Array, robot_of: Callable) -> void:
	if s.size() < 12:
		return
	var was = carrier
	state = int(s[0])
	_net_at = s[1]
	var who = robot_of.call(int(s[2]))
	if was != null and is_instance_valid(was) and was != who:
		was.carrying = false
	carrier = who if state == CARRIED else null
	if carrier != null and is_instance_valid(carrier):
		carrier.carrying = true
	timer = float(s[3])
	plugged = int(s[4])
	unplug = float(s[5])
	if tactical:
		fuses = [mini(int(fuses[0]), int(s[6])), mini(int(fuses[1]), int(s[7]))]
	else:
		fuses = [int(s[6]), int(s[7])]
	shield = [float(s[8]), float(s[9])]
	sudden = bool(s[10])
	contested = bool(s[11])
	if tactical and s.size() >= 15:
		var incoming: Array = s[14]
		var current_destroyed := 0
		var incoming_destroyed := 0
		for team in 2:
			for k in 3:
				current_destroyed += 0 if site_alive[team][k] else 1
				incoming_destroyed += 0 if incoming[team][k] else 1
		if incoming_destroyed >= current_destroyed:
			active_site = clampi(int(s[12]), 0, 2)
			station_index = clampi(int(s[13]), 0, stations.size() - 1)
			home = stations[station_index]
		for team in 2:
			for k in 3:
				site_alive[team][k] = site_alive[team][k] and incoming[team][k]
	# O escudo de cristal do castelo atingido também se vê aqui.
	for team in 2:
		var field = view.castles.get(team)
		if field != null and float(shield[team]) > 0.5 and float(field.armor_left) <= 0.0:
			field.set_armor(float(shield[team]))
