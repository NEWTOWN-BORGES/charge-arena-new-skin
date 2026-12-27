extends RefCounted
## A arma do duelo: a rajada, o coice, abrir a mira e recarregar. O tiro sai dos olhos pela mira; o raio vê-se sair do cano.

const Rules = preload("res://scripts/fps/fps_rules.gd")

var pilot
var duel
# A arma na mão (o TÁTICO troca-a): o carregador, o ritmo, o coice, a abertura e quantos chumbos por tiro.
var w := {"mag": Rules.MAG, "gap": Rules.GAP, "reload": Rules.RELOAD, "spread": Rules.SPREAD, "move": Rules.SPREAD_MOVE, "aim": Rules.SPREAD_AIM, "kick": 1.0, "pellets": 1}
var rate := 1.0                      # quanto encurta o intervalo entre tiros (sobrecarga)
var haste := 1.0                     # e quanto encurta a recarga
var jam := false                     # atordoado ou a preparar uma ultimate: não dispara nem recarrega
var free := false                    # a disparar sem gastar balas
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
	ammo = w.mag
	bloom = 0.0
	reload_t = 0.0
	since = 99.0
	_wait = 0.0
	_run = 0

func reload_share() -> float:
	return 1.0 - reload_t / (w.reload * haste) if reload_t > 0.0 else -1.0

func stop_reload() -> void:
	reload_t = 0.0

## Quanto a mira está aberta, em radianos.
func spread() -> float:
	var pace: float = clampf(pilot.flat_speed() / Rules.RUN, 0.0, 1.0)
	var hip: float = w.spread + w.move * pace + bloom
	if not pilot.is_on_floor() and not pilot.climbing:
		hip = maxf(hip, Rules.SPREAD_AIR)
	if pilot.crouched:
		hip *= 0.75
	return lerpf(hip, w.aim + bloom * 0.22 + 0.004 * pace, pilot.ads)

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
			ammo = w.mag
			duel.on_loaded(pilot)
		return
	var busy: bool = jam or pilot.busy or pilot.climbing or pilot.held != "" or pilot.throw_t >= 0.0 or pilot.running or duel.frozen
	if (pilot.wish.take("reload") or ammo <= 0) and ammo < w.mag and not busy:
		reload_t = w.reload * haste
		duel.on_reload(pilot)
		return
	if not pilot.wish.fire:
		_dry = false
		return
	if busy or pilot.raise > 0.0 or _wait > 0.0 or ammo <= 0:
		return
	_wait = w.gap * rate
	ammo -= 0 if free else 1
	shots += 1
	since = 0.0
	_run += 1
	var open := spread()
	var aim: Vector3 = pilot.shoot_way()
	var right := aim.cross(Vector3.UP).normalized()
	for pellet in int(w.pellets):
		var a := randf() * TAU
		var r := open * sqrt(randf())
		var way: Vector3 = (aim + right * cos(a) * r + right.cross(aim) * sin(a) * r).normalized()
		duel.fire(pilot, pilot.eye(), way, pellet > 0)
	bloom = minf(bloom + Rules.BLOOM, Rules.BLOOM_MAX)
	# Os primeiros tiros sobem; depois a arma foge para os lados, sempre pelo mesmo desenho.
	var k := lerpf(1.0, 0.72, pilot.ads) * (0.8 if pilot.crouched else 1.0)
	var up := 1.0 if _run < 7 else 0.55
	pilot.recoil(Vector2(sin(_run * 0.72) * Rules.KICK.x * (0.4 if _run < 5 else 1.0), Rules.KICK.y * up) * k * float(w.kick))
