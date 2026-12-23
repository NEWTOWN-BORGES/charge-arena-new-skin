extends RefCounted
## A arma do duelo: a rajada, o coice, abrir a mira e recarregar. O tiro sai dos olhos pela mira; o raio vê-se sair do cano.

const Rules = preload("res://scripts/fps/fps_rules.gd")

var pilot
var duel
var ammo := Rules.MAG
var bloom := 0.0
var reload_t := 0.0                  # segundos que faltam
var since := 99.0                    # desde o último tiro
var shots := 0
var hits := 0
var heads := 0
var _wait := 0.0
var _run := 0                        # tiros seguidos: o coice tem desenho, aprende-se
var _dry := false

func _init(p_pilot, p_duel) -> void:
	pilot = p_pilot
	duel = p_duel

func refill() -> void:
	ammo = Rules.MAG
	bloom = 0.0
	reload_t = 0.0
	since = 99.0
	_wait = 0.0
	_run = 0

func reload_share() -> float:
	return 1.0 - reload_t / Rules.RELOAD if reload_t > 0.0 else -1.0

func stop_reload() -> void:
	reload_t = 0.0

## Quanto a mira está aberta, em radianos.
func spread() -> float:
	var pace: float = clampf(pilot.flat_speed() / Rules.RUN, 0.0, 1.0)
	var hip: float = Rules.SPREAD + Rules.SPREAD_MOVE * pace + bloom
	if not pilot.is_on_floor() and not pilot.climbing:
		hip = maxf(hip, Rules.SPREAD_AIR)
	if pilot.crouched:
		hip *= 0.75
	return lerpf(hip, Rules.SPREAD_AIM + bloom * 0.22 + 0.004 * pace, pilot.ads)

func tick(dt: float) -> void:
	_wait = maxf(_wait - dt, 0.0)
	since += dt
	bloom = move_toward(bloom, 0.0, dt * (0.02 if since < 0.2 else 0.09))
	if since > 0.28:
		_run = 0
	if reload_t > 0.0:
		reload_t -= dt
		if reload_t <= 0.0:
			reload_t = 0.0
			ammo = Rules.MAG
			duel.on_loaded(pilot)
		return
	var busy: bool = pilot.climbing or pilot.held != "" or pilot.throw_t >= 0.0 or pilot.running or duel.frozen
	if (pilot.wish.take("reload") or ammo <= 0) and ammo < Rules.MAG and not busy:
		reload_t = Rules.RELOAD
		duel.on_reload(pilot)
		return
	if not pilot.wish.fire:
		_dry = false
		return
	if busy or pilot.raise > 0.0 or _wait > 0.0 or ammo <= 0:
		return
	_wait = Rules.GAP
	ammo -= 1
	shots += 1
	since = 0.0
	_run += 1
	var open := spread()
	var a := randf() * TAU
	var r := open * sqrt(randf())
	var way: Vector3 = pilot.shoot_way()
	var right := way.cross(Vector3.UP).normalized()
	way = (way + right * cos(a) * r + right.cross(way) * sin(a) * r).normalized()
	duel.fire(pilot, pilot.eye(), way)
	bloom = minf(bloom + Rules.BLOOM, Rules.BLOOM_MAX)
	# Os primeiros tiros sobem; depois a arma foge para os lados, sempre pelo mesmo desenho.
	var k := lerpf(1.0, 0.72, pilot.ads) * (0.8 if pilot.crouched else 1.0)
	var up := 1.0 if _run < 7 else 0.55
	pilot.recoil(Vector2(sin(_run * 0.72) * Rules.KICK.x * (0.4 if _run < 5 else 1.0), Rules.KICK.y * up) * k)
