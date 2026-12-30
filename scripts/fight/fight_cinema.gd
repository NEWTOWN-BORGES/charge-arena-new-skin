extends Node
## As cenas da LUTA: as ultimates, o despertar e a ultimate da equipa. Uma ultimate começa por se preparar e correr para o rival; se
## o primeiro golpe entra, o combate pára e vê-se a cena, com a sua câmara; se é defendida, trocada ou falha, quem a usou fica à
## mercê. Cada cena é uma lista de momentos: [segundo, o que acontece].

const Rules = preload("res://scripts/fight/fight_rules.gd")
const Props = preload("res://scripts/fight/fight_props.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const Fight = preload("res://scripts/fight/fight_clips.gd")

var game
var _f                                  # quem a faz
var _v                                  # quem leva
var _t := 0.0
var _beats: Array = []
var _next := 0
var _end := 0.0
var _kind := ""                        # "", ult, equipa, desperta
var _cam := {}                         # {from, to, look_a, look_b, fov, start, len, roll}
var _seen := Vector3(0, 1, 0)
var _dutch := 1.0                      # cada corte inclina-se para o lado contrário do anterior
var _tone := Color.WHITE
var _loose: Array = []                 # nós que só vivem durante a cena
var _hurt := 0.0
var _side := 1.0
var _fell := false                     # já caiu, no epílogo

## O vazio antes do golpe que decide cada cena: [quando começa, quando acaba]. Cala-se tudo, e o golpe cai no silêncio.
const HOLD := {"contas": [2.14, 2.45], "salva": [2.50, 2.68], "meteoros": [2.40, 2.70], "florescer": [2.64, 2.96], "bigorna": [2.30, 2.60], "singularidade": [2.06, 2.38], "trovoada": [2.10, 2.44], "sobrecarga": [2.10, 2.42],
	"saque": [2.30, 2.62], "raio_sol": [1.48, 1.78], "bazuca": [1.93, 2.25], "equipa": [2.92, 3.20]}

func films() -> bool:
	return _kind != ""

func stop() -> void:
	_kind = ""
	_cam = {}
	game.map.night(false)
	if game.hud != null:
		game.hud.scene(false)                      # quem sai a meio de uma cena não leva o ecrã de cinema para a luta seguinte
	if game.forms != null:
		game.forms.hush()
	_beats = []
	for n in _loose:
		if is_instance_valid(n):
			n.queue_free()
	_loose = []

# ---- como começa

## A corrida da ultimate: meio segundo a preparar-se, e depois ao encontro do rival.
func ult(f) -> void:
	f.enter("ult")
	f.power = ""
	f.vel = Vector3.ZERO
	f.safe = 0.55
	var id: String = f.kit.ult
	var tone := Rules.tone(id)
	f.face(f.foe().position)
	f.play("abre" if not f.blade() else ("ergue" if not f.ninja() else "nin_prepara"), 1.0, 0.06)
	game.look.windup(f, "", 0.45, tone)
	game.eye.portrait(f)
	game.sound.at("carrega", f.chest(), 1.0, 1.2)
	if not f.blade():
		game.sound.at("transforma", f.chest(), 1.0, 1.1)
	game.hud.ult_card(f.team, id, f.skin)
	game.sound.here("cartao", 0.9)
	game.sound.duck(12.0)
	game.slow_motion(0.35, 0.45)
	_rush(f, id, tone, 0)

func _rush(f, id: String, tone: Color, _n: int) -> void:
	var state := {"t": 0.0, "going": false, "puff": 0.0}
	var node := Node3D.new()
	add_child(node)
	game.look.act(node, 1.4, func(n: Node3D, _k: float, d: float) -> void:
		if not is_instance_valid(f) or f.state != "ult" or game.phase != "luta":
			return
		state.t += d
		var enemy = f.foe()
		if state.t < 0.42:
			f.face(enemy.position)
			return
		if not state.going:
			state.going = true
			f.play("investida", 1.0, 0.05)
			game.sound.at("investida", f.chest(), 1.0, 0.85)
			game.sound.at("solta", f.chest(), 0.9)
			game.look.burst_of_speed(f.position, f.aim_way(), tone)
		var to: Vector3 = enemy.position - f.position
		f.face(enemy.position)
		f.vel = to.normalized() * 30.0
		state.puff -= d
		if state.puff <= 0.0:
			state.puff = 0.02 if not f.ninja() else 0.05
			if f.ninja():
				game.ninja.shade(f, 0.22, 0.9)
			game.fx.emit("glow", f.chest(), Vector3.ZERO, tone, 1.5, 0.2, 0.3)
			game.look.bolts.stroke([f.chest() - f.vel * 0.05, f.chest()], 0.10, tone, 0.18)
		if Vector2(to.x, to.z).length() < 1.9 and absf(to.y) < 2.2:
			f.vel = Vector3.ZERO
			var got: String = game.strike(f, enemy, {"dano": 24.0, "tipo": "medio", "tom": tone, "para": 0.12, "forte": true, "atordoa": 1.2})
			if got == "acerta" and game.phase == "luta":
				begin(f, enemy, id)
			else:
				_missed(f)
			state.t = -99.0
			n.queue_free()
		elif state.t > 1.15:
			_missed(f)
			state.t = -99.0
			n.queue_free())

func _missed(f) -> void:
	if f.state == "ult":
		f.vel *= 0.2
		f.enter("atingido")
		f.stun = 0.85
		f.play("leva_b", 0.7, 0.10)

func begin(f, v, id: String) -> void:
	_f = f
	_v = v
	_kind = "ult"
	_fell = false
	_t = 0.0
	_next = 0
	_tone = Rules.tone(id) if game.forms.mod(f) == null else f.shot
	_hurt = 0.0
	_side = 1.0 if randf() < 0.5 else -1.0
	game.phase = "cena"
	game._stop = 0.0
	game._drag_left = 0.0
	f.enter("ult")
	f.vel = Vector3.ZERO
	v.seize("leva_b")
	# A cena faz-se ao meio do ringue, onde a câmara tem lugar.
	var way: Vector3 = v.position - f.position
	way.y = 0.0
	way = way.normalized() if way.length() > 0.05 else f.ahead()
	var mid: Vector3 = (f.position + v.position) * 0.5
	mid.y = 0.0
	mid = Vector3(mid.x, 0, mid.z).limit_length(minf(game.map.radius * 0.52, game.map.radius - 5.6))
	f.position = mid - way * 1.1
	v.position = mid + way * 1.1
	f.face(v.position)
	v.face(f.position)
	game.hud.scene(true)
	game.map.night(true)
	var form = game.forms.mod(f)
	var made: Array = form.ultimate(self) if form != null else []
	var own := not made.is_empty()
	game.map.board(tr(String(Rules.FORMS[f.skin].get("ultimate", "")) if own else Rules.ULTS[id].nome), _tone, 3.0)
	if not own:
		made = call("_" + id)
	_beats = made[0]
	_end = made[1]
	if not own:
		_cuts(id)
		_still(id)
	_frame()

## Cortes a meio dos planos compridos: [quando, de onde, até onde (como em _p), a que altura do rival olha, segundos, abertura].
const CUTS := {
	"contas": [[0.52, Vector3(-2.9, 0.6, 1.0), Vector3(-2.3, 0.7, 0.2), 1.0, 0.50, 44.0], [1.04, Vector3(1.8, 4.2, 0.5), Vector3(1.0, 3.6, -0.1), 0.6, 0.55, 50.0]],
	"salva": [[2.06, Vector3(2.7, 0.45, -1.5), Vector3(2.3, 0.55, -0.9), 1.0, 0.60, 54.0]],
	"meteoros": [[1.46, Vector3(-4.7, 0.9, -0.6), Vector3(-4.0, 1.3, 0.4), 1.2, 0.84, 52.0]],
	"singularidade": [[0.62, Vector3(-3.0, 0.7, 1.2), Vector3(-2.5, 0.9, 0.5), 1.1, 0.56, 44.0], [1.20, Vector3(3.0, 3.8, -0.6), Vector3(2.2, 3.1, -0.2), 0.7, 0.58, 50.0]],
	"sentinelas": [[0.70, Vector3(-2.3, 1.1, -2.6), Vector3(-2.9, 1.3, -1.7), 1.0, 0.58, 54.0]],
	"saque": [[1.12, Vector3(-2.7, 0.5, 1.7), Vector3(-2.1, 0.6, 1.0), 0.9, 0.60, 58.0]],
	"raio_sol": [[2.08, Vector3(2.7, 0.45, -1.8), Vector3(2.3, 0.55, -1.2), 1.0, 0.44, 50.0]],
}

func _cuts(id: String) -> void:
	for c in CUTS.get(id, []):
		var at: int = 0
		while at < _beats.size() and float(_beats[at][0]) <= float(c[0]):
			at += 1
		_beats.insert(at, [c[0], func(): _shot(_p(c[1].x, c[1].y, c[1].z), _p(c[2].x, c[2].y, c[2].z), _of(_v, c[3]), _of(_v, c[3]), c[4], c[5])])

const BEFORE := 0.40                   # a cara de quem levou o primeiro golpe
const AFTER := 1.05                    # e quem ganhou a cena de costas para ele

## O que todas têm antes e depois: o rival percebe o que aí vem; no fim, quem atacou já lhe virou as costas e faz o seu sinal
## enquanto ele cai lá atrás.
func _frame() -> void:
	for b in _beats:
		b[0] = float(b[0]) + BEFORE
	var last := _end + BEFORE
	_beats.push_front([0.0, func():
		game.grand.pages([{"t": 0.050, "fundo": game.Show.NIGHT, "risco": _tone, "quantos": 0.40, "perto": 0.16, "corpos": {_v: [_tone.darkened(0.2), Color.WHITE], _f: [Color("120c22"), _tone]}}], _v.chest(), true)
		game.mood(_v, 3)
		game.sound.at("zas", _v.chest(), 0.8, 0.8)
		var face: Vector3 = _v.eye()
		_shot(face - _way() * 2.1 + _way().cross(Vector3.UP) * 0.75 * _side - Vector3(0, 0.35, 0), face - _way() * 1.45 + _way().cross(Vector3.UP) * 0.45 * _side - Vector3(0, 0.15, 0), face, face, BEFORE, 40.0)])
	_beats.append([last, _after])
	_end = last + AFTER

func _after() -> void:
	if game.sides[_v.team].life <= 0.0:
		_t = _end                                    # acabou a ronda: a cena é outra
		return
	var way := _way()
	var side := way.cross(Vector3.UP) * _side
	var ring: float = game.map.radius - 0.6
	var ground: Vector3 = _v.position * Vector3(1, 0, 1)
	var from: Vector3 = _v.position
	var to: Vector3 = (ground + way * 1.8).limit_length(ring)
	_f.position = (ground - way * 2.9).limit_length(ring)
	_f.visible = true
	_f.face(ground)
	_f.play(game.marks.SIGN[_f.kit.escola], 1.05, 0.05)
	_v.play("voa", 1.0, 0.05)
	_fell = true
	var v = _v
	var node := Node3D.new()
	add_child(node)
	game.look.act(node, 0.60, func(_n: Node3D, k: float, _d: float) -> void:
		if is_instance_valid(v) and v.state == "preso":
			v.position = from.lerp(to, k)
			v.position.y = maxf(from.y * (1.0 - k) + sin(PI * k) * 2.1, 0.0))
	game.look.later(0.60, func() -> void:
		if _kind == "" or not is_instance_valid(v):
			return
		v.play("chao", 1.0, 0.04)
		game.fx.smoke(v.position + Vector3(0, 0.2, 0), Color("e6dfd2"), 10, 1.0, 0.8, 1.4, 0.3)
		game.sound.at("abalo", v.position, 0.6, 1.25)
		game.shake(0.25)
		if _f != null and is_instance_valid(_f):
			var eyes = _f
			game.grand.glint(func() -> Vector3: return eyes.eye(), _tone.lightened(0.3), 0.8, 0.22))
	game.slow_motion(0.62, 0.55)
	var high: float = _f.big * (1.30 if int(_f.base) in [5, 10, 11] else 1.0)
	_shot(_f.position - way * 2.9 * high + side * 2.2 * high + Vector3(0, 0.50, 0), _f.position - way * 2.45 * high + side * 1.7 * high + Vector3(0, 0.78, 0),
		_f.position + way * 1.0 + Vector3(0, 1.0 * high, 0), _f.position + way * 0.9 + Vector3(0, 1.08 * high, 0), AFTER, 46.0)

## Mete na cena o vazio antes do golpe final.
func _still(id: String) -> void:
	if not HOLD.has(id):
		return
	var from: float = HOLD[id][0]
	var seconds: float = float(HOLD[id][1]) - from
	var k := 0
	while k < _beats.size() and float(_beats[k][0]) <= from:
		k += 1
	_beats.insert(k, [from, func(): game.sound.hush(seconds)])
	# E, mesmo antes do golpe, um instante em que não há quase nada: só os dois, no escuro.
	var dark := from + seconds - 0.13
	while k < _beats.size() and float(_beats[k][0]) <= dark:
		k += 1
	_beats.insert(k, [dark, func(): game.grand.hole(0.24, _f, _v)])

# ---- o tempo da cena

func tick(dt: float) -> void:
	if _kind == "":
		return
	_t += dt
	while _next < _beats.size() and _t >= float(_beats[_next][0]):
		var call: Callable = _beats[_next][1]
		_next += 1
		call.call()
		if _kind == "":
			return
	if _t >= _end:
		_finish()

func _finish() -> void:
	var kind := _kind
	_kind = ""
	_cam = {}
	for n in _loose:
		if is_instance_valid(n):
			n.queue_free()
	_loose = []
	game.forms.hush()
	game.hud.scene(false)
	game.map.night(false)
	game.phase = "luta"
	_f.position.y = 0.0
	_f.loose()
	_f.safe = 0.35
	if kind == "desperta":
		return
	var way: Vector3 = _v.position - _f.position
	way.y = 0.0
	way = way.normalized() if way.length() > 0.05 else _f.ahead()
	if kind == "equipa":
		for slot in 3:
			var g = game.pilots[game.sides[_f.team].crew[slot]]
			if g != _f:
				game._leave(g)
	if game.sides[_v.team].life <= 0.0:
		game._knock_out(_v, way, _f if _f.blade() else null)
		return
	if _fell:
		_fell = false
		_v.position.y = 0.0
		_v.enter("chao")
		_v.play("chao", 1.0, 0.06)
		_v.vel = Vector3.ZERO
		_v.safe = 0.5
		return
	_v.enter("voa")
	_v.position.y = maxf(_v.position.y, 0.1)
	_v.play("voa", 1.0, 0.05)
	_v.vel = way * 11.0 + Vector3(0, 5.0, 0)
	_v.spin = 6.0
	_v.safe = 0.5

## Uma pancada da cena: tira vida sem acabar a ronda antes do fim (o golpe final é que a pode acabar).
func _bite(much: float, big := false, at := Vector3.INF) -> void:
	var own: Dictionary = game.sides[_f.team]
	var his: Dictionary = game.sides[_v.team]
	var hurt: float = much * float(_f.kit.forca) * (1.2 if _f.awake else 1.0)
	if own.brain != null:
		hurt *= float(Rules.BRAINS[own.brain.level].dano)
	his.life = maxf(his.life - hurt, 0.0 if big and not game.drill else 1.0)
	own.combo += 1
	own.combo_hurt += hurt
	own.combo_t = 1.2
	game.count(_f.team, hurt, Vector3.INF, big)
	game.hud.struck(_f.team, own.combo, own.combo_hurt)
	var spot: Vector3 = _v.chest() if at == Vector3.INF else at
	var out: Vector3 = (_v.position - _f.position).normalized() if _v.position.distance_to(_f.position) > 0.1 else Vector3.FORWARD
	game.impact(spot, out, _tone, 2.4 if big else 0.9, 0.14 if big else (0.05 if _f.blade() else 0.03), _f.blade() and not big)
	if _f.blade():
		game.steel.punch(_f, _v, out, big)
	if big:
		game.sound.at(("talho_forte" if _f.ninja() else "corta_forte") if _f.blade() else "soco_forte", spot, 1.0, 0.92)
		game.sound.duck(10.0)
	elif not _f.blade():
		game.sound.at("soco", spot, 0.9, randf_range(1.0, 1.15))
	game.sound.moan(_v, big)
	game.mood(_v, 3)
	if big:
		game.grand.blow(_f, _v, spot, _tone)
		game.eye.slam(1.0)
		game.map.cheer(1.0)
		game.map.big_hit(game.tone_of(_f.team), 1.0)

# ---- a câmara das cenas

## De um sítio a outro em `seconds`, a olhar de um ponto a outro. Os pontos podem ser funções (para seguir quem se mexe).
func _shot(from: Variant, to: Variant, look_a: Variant, look_b: Variant, seconds: float, fov := 46.0) -> void:
	_dutch = -_dutch
	_cam = {"from": from, "to": to, "look_a": look_a, "look_b": look_b, "len": seconds, "fov": fov, "start": _t, "roll": _dutch * randf_range(0.025, 0.048)}

static func _where(point: Variant) -> Vector3:
	return (point as Callable).call() if point is Callable else point

func camera(cam: Camera3D) -> bool:
	if _cam.is_empty():
		return false
	# Plano, lente e gestos seguem o mesmo relógio, mesmo em câmara lenta.
	var k := clampf((_t - _cam.start) / maxf(_cam.len, 0.01), 0.0, 1.0)
	k = k * k * (3.0 - 2.0 * k)
	var at := _where(_cam.from).lerp(_where(_cam.to), k)
	var inside: Vector2 = game.map.eye_room(Vector2(at.x, at.z))
	at = Vector3(inside.x, maxf(at.y, 0.25), inside.y)
	var look := _where(_cam.look_a).lerp(_where(_cam.look_b), k)
	if at.distance_to(look) < 0.2:
		look += Vector3.FORWARD
	_seen = look
	cam.look_at_from_position(at, look, Vector3.UP if absf((look - at).normalized().y) < 0.98 else Vector3.RIGHT)
	# Entra em cada plano já a chegar-se, inclinada, e vai-se endireitando.
	cam.fov = float(_cam.fov) + lerpf(3.0, -1.0, k) + (10.0 if game.hud.tall() else 0.0)
	cam.rotate_object_local(Vector3.FORWARD, float(_cam.roll) * lerpf(1.0, 0.35, k))
	return true

## O que a câmara está a ver agora: é à volta disto que ela dança (fight_eye.gd).
func focus() -> Vector3:
	return _seen

## Um ponto em relação à cena: x = para o lado, y = para cima, z = para trás de quem ataca.
func _p(x: float, y: float, z: float) -> Vector3:
	var way: Vector3 = _v.position - _f.position
	way.y = 0.0
	way = way.normalized() if way.length() > 0.05 else _f.ahead()
	var mid: Vector3 = (_f.position + _v.position) * 0.5
	return Vector3(mid.x, 0, mid.z) + way.cross(Vector3.UP) * x * _side + Vector3(0, y, 0) - way * z

func _way() -> Vector3:
	var way: Vector3 = _v.position - _f.position
	way.y = 0.0
	return way.normalized() if way.length() > 0.05 else _f.ahead()

## A câmara segue `who`; se ele desaparecer a meio (uma peça que rebenta), fica a olhar para onde ele estava.
func _of(who, up := 1.1) -> Callable:
	var held: WeakRef = weakref(who)
	var seen: Array = [who.position + Vector3(0, up * who.big, 0)]
	return func() -> Vector3:
		var it = held.get_ref()
		if it != null:
			seen[0] = it.position + Vector3(0, up * it.big, 0)
		return seen[0]

## Quem ataca aparece noutro lado do rival e bate.
func _jab(angle: float, clip: String, high := 0.0, far := 1.5) -> void:
	var was: Vector3 = _f.position
	_f.position = _v.position + Vector3(sin(angle), 0, cos(angle)) * far
	_f.position.y = maxf(_v.position.y + high, 0.0)
	_f.face(_v.position)
	_f.play(clip, 1.35, 0.02)
	game.look.bolts.stroke([was + Vector3(0, 1.0, 0), _f.chest()], 0.06, _tone, 0.22)
	game.sound.at("lamina" if _f.blade() else "gira", _f.chest(), 1.0, 1.25)

## Um só desenho de impacto, com a cor do disparo a recortar os corpos.
func _fire_pages(light: Color) -> void:
	game.grand.pages([{"t": 0.085, "fundo": light.darkened(0.23), "risco": _tone.darkened(0.55), "quantos": 0.32, "perto": 0.27,
		"corpos": {_f: [game.Show.INK, light], _v: [_tone.darkened(0.65), light]}}], _v.chest())

func _flash(color := Color.WHITE, much := 0.8) -> void:
	game.hud.flash(color, much * 0.42)

func _lift(high: float, seconds: float) -> void:
	var from: float = _v.position.y
	var v = _v
	var node := Node3D.new()
	add_child(node)
	game.look.act(node, seconds, func(_n: Node3D, k: float, _d: float) -> void:
		if is_instance_valid(v) and v.state == "preso":
			v.position.y = lerpf(from, high, 1.0 - pow(1.0 - k, 3.0)))

func _slam(seconds: float) -> void:
	var from: float = _v.position.y
	var v = _v
	var node := Node3D.new()
	add_child(node)
	game.look.act(node, seconds, func(_n: Node3D, k: float, _d: float) -> void:
		if is_instance_valid(v) and v.state == "preso":
			v.position.y = lerpf(from, 0.0, k * k))

func _boom(at: Vector3, radius := 4.0) -> void:
	game.look.explosion(at, radius, _tone, true)
	game.look.tower(at, 0.6, radius * 1.4, 4.0, _tone, 0.6)
	game.look.mark(at, radius * 2.8, game.look.Light.Mark.SHOCK, _tone.lightened(0.2), 0.7)
	game.sound.at("explode_grande", at, 1.0, clampf(4.2 / radius, 0.82, 1.15))
	if at.y < 0.4:
		game.props.crack(at, radius * 0.52, 3.2)

## O chão rompe em rochas para todos os lados.
func _eruption(reach: float) -> void:
	game.grand.rocks(_v.position * Vector3(1, 0, 1), game.Powers._around(7), reach, game.Steel.ramp(_f.skin, _tone), {"pedra": game.map.rubble(), "corre": 0.08})

## Um míssil do casulo do SALVO: sai do ombro e cai em arco.
func _missile(to: Vector3, seconds: float) -> void:
	var body: Node3D = _f.robot
	Robots.open_pod(body)
	var from: Vector3 = body.global_transform * (body.get_meta("pod_mouth", Vector3(0.5, 1.55, -0.3)) as Vector3)
	var missile := game.props.put("missil", _f, 1.25) as Node3D
	_loose.append(missile)
	game.look.fly(missile, from, to + Vector3(0, 0.2, 0), seconds, 5.5 + randf() * 1.5, _tone)
	game.fx.star(from, Color("fff0c8"), 1.6, 0.2)
	game.sound.at("missil", from, 0.9, randf_range(0.92, 1.12))
	game.fx.fire(from, _tone, 4, 0.5, 0.4, 0.2, 2.0)
	game.fx.smoke(from, Color("8a8580"), 4, 0.7, 1.0, 0.3, 0.5)

## Um meteoro da ÓRBITA, a arder desde o céu.
func _meteor(at: Vector3, seconds: float, color: Color, size: float) -> void:
	game.sound.at("meteoro_cai", at + Vector3(0, 2, 0), clampf(size, 0.6, 1.2), 0.42 / seconds * clampf(1.1 / size, 0.75, 1.2))
	game.look.fly(game.props.put("meteoro%d" % (randi() % 2), null, size), at + Vector3(randf_range(3.0, 5.0), 13.0, randf_range(-4.0, -2.0)), at, seconds, 0.0, color, 9.0)

# ---- as doze ultimates: [momentos, fim]

## BIT: seis investidas de todos os lados e, no fim, o canhão à queima-roupa.
func _contas() -> Array:
	var beats := [[0.0, func():
		_v.seize("leva_b")
		_shot(_p(4.6, 1.5, 0.4), _p(4.0, 1.9, -0.6), _of(_v), _of(_v), 1.5, 48.0)]]
	for k in 7:
		var n: int = k
		beats.append([0.18 + k * 0.17, func():
			_jab(n * 2.4, ["jab", "pontape", "direto", "joelho", "gancho_e", "giro", "upper"][n])
			_v.play(["leva_a", "leva_b", "leva_c"][n % 3], 1.0, 0.02)
			_bite(17.0)])
	beats.append_array([[1.50, func():
		_v.play("voa", 1.0, 0.05)
		_lift(3.4, 0.45)
		game.sound.at("gira_forte", _v.chest(), 1.2)],
	[1.62, func():
		_f.position = _p(0.0, 0.0, 3.4)
		_f.face(_v.position)
		_f.power = ""
		_f.play("aponta", 1.0, 0.06)
		_shot(_f.position - _way() * 0.5 + _way().cross(Vector3.UP) * 2.1 + Vector3(0, 0.75, 0), _f.position - _way() * 1.3 + _way().cross(Vector3.UP) * 2.7 + Vector3(0, 0.6, 0), _of(_v, 0.1), _of(_v, 0.2), 0.95, 56.0)
		game.sound.at("carrega", _f.chest(), 1.1, 1.0)
		game.sound.at("transforma", _f.chest(), 1.0)
		game.look.windup(_f, "", 0.7, _tone)
		# A carga cresce à boca do canhão, com os aros a rodar.
		var f = _f
		var cell: Node3D = game.props.put("celula", _f, 0.01)
		_loose.append(cell)
		game.props.run(cell, 0.86, func(n: Node3D, x: float, _d: float) -> void:
			n.transform = Transform3D(Props.facing(f.aim_way(), x * x * 26.0, 0.3 + 1.9 * smoothstep(0.0, 0.9, x) + 0.10 * sin(x * 70.0) * x), f.mouth() + f.aim_way() * 0.35))],
	[1.76, func():
		# A linha de mira, com aros a correr por ela.
		var f = _f
		var v = _v
		var line := Node3D.new()
		_loose.append(line)
		game.look.act(line, 0.53, func(_n: Node3D, x: float, _d: float) -> void:
			var a: Vector3 = f.mouth()
			game.look.bolts.stroke([a, a + (v.chest() - a).normalized() * 24.0], 0.012 + 0.020 * x, _tone, 0.03))
		for k in 3:
			game.look.later(0.12 * k, func() -> void:
				var a: Vector3 = f.mouth()
				var way: Vector3 = (v.chest() - a).normalized()
				var hoop: Node3D = game.look.Light.ring(game.look, a, 1.0, 0.06, _tone.lightened(0.3))
				game.look.act(hoop, 0.26, func(n: Node3D, x: float, _d: float) -> void:
					n.transform = Transform3D((Basis.looking_at(way) * Basis(Vector3.RIGHT, PI * 0.5)).scaled(Vector3.ONE * lerpf(0.55, 0.16, x)), a + way * lerpf(0.4, 6.5, x))))],
	[1.94, func(): game.grand.omen(func() -> Vector3: return _f.mouth() + _f.aim_way() * 0.5, _tone, 1.5, 0.37)],
	[2.45, func():
		_fire_pages(Color("e4fbff"))
		_shot(_p(6.2, 2.2, 0.6), _p(7.4, 2.6, 0.2), _of(_v, 0.3), _of(_v, 0.3), 0.9, 52.0)
		game.sound.at("feixe", _f.chest(), 1.1)
		var from: Vector3 = _f.mouth()
		game.grand.ray(from, from + (_v.chest() - from).normalized() * 26.0, game.Steel.ramp(_f.skin, _tone), 0.80, 0.86)
		game.eye.slam(0.9)
		game.shake(0.9)],
	[2.55, func(): _bite(40.0)], [2.70, func(): _bite(40.0)], [2.88, func():
		_bite(95.0, true)
		_boom(_v.position, 3.4)]])
	return [beats, 3.35]

## SALVO: o casulo abre-se e o céu enche-se de mísseis.
func _salva() -> Array:
	var beats := [[0.0, func():
		_f.play("ombrada", 1.0, 0.04)
		_bite(28.0)
		_v.play("leva_c", 0.7, 0.03)
		_shot(_p(3.2, 1.0, 1.0), _p(3.4, 1.1, 1.6), _of(_f), _of(_f), 0.7, 44.0)],
	[0.45, func():
		_f.position = _p(0.0, 0.0, 5.2)
		_f.face(_v.position)
		_f.play("energia", 1.0, 0.10)
		_shot(_f.position + _way() * 2.6 + Vector3(0, 0.5, 0), _f.position + _way() * 3.2 + Vector3(0, 0.7, 0), _of(_f, 1.4), _of(_f, 1.8), 0.9, 48.0)
		game.sound.at("transforma", _f.chest(), 1.2, 0.9)
		game.sound.at("salva", _f.chest(), 0.4)]]
	# Cada míssil e a respetiva explosão partilham o alvo e o instante de chegada.
	var targets := []
	for k in 9:
		var launch := 0.62 + k * 0.075
		var flight := 1.78 + k * 0.085 - launch
		beats.append([launch, func():
			var a := randf() * TAU
			var spot: Vector3 = game.map.near(_v.position + Vector3(cos(a), 0, sin(a)) * randf_range(0.2, 1.7))
			targets.append(spot)
			_missile(spot, flight)
			game.shake(0.10)])
	beats.append([1.42, func(): _shot(_p(5.5, 5.4, -1.0), _p(6.4, 3.4, -1.6), _of(_v, 2.6), _of(_v, 0.9), 0.9, 54.0)])
	for k in 9:
		beats.append([1.78 + k * 0.085, func():
			game.look.explosion(targets[k], 1.5, _tone)
			game.sound.at("explode", _v.chest(), 0.8, randf_range(0.9, 1.25))
			_v.play(["leva_a", "leva_b", "leva_c"][randi() % 3], 1.0, 0.02)
			_bite(17.0)])
	beats.append([2.68, func():
		_v.play("voa", 1.0, 0.05)
		_bite(92.0, true)
		_eruption(4.0)
		_boom(_v.position * Vector3(1, 0, 1), 4.6)])
	return [beats, 3.2]

## ÓRBITA: leva o rival para o meio das estrelas e faz-lhe cair o céu em cima.
func _meteoros() -> Array:
	var beats := [[0.0, func():
		_f.play("ergue", 1.0, 0.06)
		_v.play("voa", 1.0, 0.06)
		_lift(4.2, 0.8)
		_shot(_p(4.2, 1.2, 1.4), _p(5.0, 3.0, 1.6), _of(_v), _of(_v, 0.8), 0.9, 48.0)
		game.sound.at("iman", _v.chest(), 1.2, 0.8)],
	[0.70, func():
		game.look.sky_map(_v.position * Vector3(1, 0, 1), 6.0, 2.9)
		game.sound.at("meteoros", _v.chest(), 0.6)
		_flash(Color("1a1040"), 0.6)
		_shot(_p(2.4, 0.5, 4.6), _p(1.6, 0.8, 5.4), _of(_v, 1.8), _of(_v, 1.0), 0.9, 58.0)]]
	for k in 8:
		beats.append([1.15 + k * 0.13, func():
			_meteor(_v.position + Vector3(randf_range(-0.6, 0.6), 0.4, randf_range(-0.6, 0.6)), 0.34, Color("ffa04a"), randf_range(0.65, 1.0))])
		beats.append([1.49 + k * 0.13, func():
			_v.play(["leva_a", "leva_c", "voa"][randi() % 3], 1.0, 0.02)
			game.fx.blast(_v.chest(), Color("ffa04a"), 1.3)
			game.sound.at("meteoro", _v.chest(), 0.8, randf_range(0.95, 1.25))
			_bite(16.0)])
	beats.append_array([[2.30, func():
		_f.play("ground", 1.0, 0.05)
		_shot(_p(7.4, 3.2, -0.4), _p(6.4, 1.4, -0.2), _of(_v, 0.6), _of(_v, 0.4), 0.5, 52.0)
		_meteor(_v.position, 0.42, Color("ff8a3a"), 2.1)
		_slam(0.42)
		_v.play("voa", 1.0, 0.04)],
	[2.70, func():
		_bite(104.0, true)
		game.grand.black_star(_v.chest(), 3.4, _tone, 0.34)
		_eruption(4.4)
		_boom(_v.position * Vector3(1, 0, 1), 5.0)]])
	beats.sort_custom(func(a, b): return a[0] < b[0])
	return [beats, 3.25]

## BROTO: as raízes prendem o rival, a flor abre-se debaixo dele e os dois canhões disparam.
func _florescer() -> Array:
	var flora = game.flora
	var wild: bool = _f.awake
	if wild:
		_tone = _f.shot
	var beats := [[0.0, func():
		# Bate o pé: as raízes correm pelo ringue até ao rival.
		_f.play("rege_empurra", 0.9, 0.05)
		_v.play("leva_b", 0.6, 0.04)
		_shot(_f.position + _way().cross(Vector3.UP) * 1.7 * _side + _way() * 0.9 + Vector3(0, 0.45, 0), _f.position + _way().cross(Vector3.UP) * 2.4 * _side + _way() * 0.2 + Vector3(0, 0.7, 0), _of(_f, 0.7), _of(_v, 0.8), 0.7, 52.0)],
	[0.20, func():
		game.shake(0.5)
		game.sound.at(flora.rustle("tronco", wild), _f.position, 1.0, 0.8)
		for k in 16:
			var turn := TAU * k / 16.0
			var out := Vector3(cos(turn), 0, sin(turn))
			flora.grow("raizinha", _f.position * Vector3(1, 0, 1) + out * (1.0 + 0.7 * (k % 3)), flora.yaw_of(out), 0.10 + 0.05 * (k % 3), 1.3, 0.4, (1.1 + 0.25 * (k % 3)) * (0.50 if wild else 1.0), wild)],
	[0.42, func():
		# Prendem-no: quatro raízes cruzadas e uma mola à volta.
		var at: Vector3 = _v.position * Vector3(1, 0, 1)
		flora.grow("mola", at, 0.0, 0.14, 0.75, 0.3, 1.0, wild)
		for k in 4:
			var out := Vector3(cos(TAU * k / 4.0 + 0.5), 0, sin(TAU * k / 4.0 + 0.5))
			flora.grow("espeto", at + out * 1.25, flora.yaw_of(-out), 0.12, 0.70, 0.3, 1.0, wild)
		flora.dirt(at, 2.0, wild)
		game.sound.at(flora.rustle("raiz", wild), at, 1.0, 0.8)
		_v.play("leva_c", 1.0, 0.03)
		_shot(_p(3.4, 0.6, -1.6), _p(3.0, 1.1, -0.8), _of(_v, 0.9), _of(_v, 1.1), 0.55, 46.0)
		_bite(24.0)],
	[0.58, func(): _v.play("leva_a", 1.0, 0.02); _bite(18.0)],
	[0.74, func(): _v.play("leva_b", 1.0, 0.02); _bite(18.0)]]
	beats.append_array([[0.98, func():
		_f.position = _p(0.0, 0.0, 3.4)
		_f.face(_v.position)
		_f.play("rege_ergue", 0.85, 0.05)
		_shot(_f.position - _way() * 1.6 + _way().cross(Vector3.UP) * 1.2 * _side + Vector3(0, 0.9, 0), _f.position - _way() * 2.3 + _way().cross(Vector3.UP) * 1.5 * _side + Vector3(0, 1.0, 0), _of(_f, 1.3), _of(_v, 3.4), 0.75, 58.0)],
	[1.30, func():
		# A árvore nasce debaixo dele e leva-o para cima, preso na copa.
		var at: Vector3 = _v.position * Vector3(1, 0, 1)
		# (Em flor não há árvore: é um cálice do tamanho dela, com a roseira enrolada no caule, e o rival fica lá dentro.)
		flora.grow("calice0" if wild else "arvore", at, 0.6, 0.30, 1.75, 0.5, 1.0 if wild else 1.35, wild)
		flora.dirt(at, 3.2, wild)
		if wild:
			game.garden.storm(3, at, Vector3.FORWARD, 120, 2.6, 6.0, 1.5, 0.20)
		game.sound.at(flora.rustle("arvore", wild), at, 1.0, 0.9)
		game.shake(0.8)
		_v.play("voa", 1.0, 0.05)
		_lift(4.25 if wild else 4.7, 0.32)
		_bite(30.0)],
	[1.72, func():
		_f.play("rege_gira", 0.9, 0.05)
		_shot(_p(5.6, 2.2, 1.0), _p(4.4, 4.2, 2.6), _of(_v, 0.2), _of(_v, 0.4), 0.85, 50.0)
		game.sound.at("folhas", _v.chest(), 1.0, 0.9)]])
	for k in 5:
		beats.append([1.80 + k * 0.13, func():
			# Um furacão de folhas à volta da copa.
			var turn := TAU * k * 0.38
			var side := Vector3(cos(turn), 0.1, sin(turn))
			flora.swarm([_v.chest() + side * 4.2, _v.chest() + side.rotated(Vector3.UP, 0.5) * 4.0], _v.chest(), 12, 0.22, 0.55, wild)
			_v.play(["leva_a", "leva_b", "leva_c"][k % 3], 1.0, 0.02)
			_bite(13.0)])
	beats.append_array([[2.52, func():
		# O silêncio antes do acorde final: braços no ar.
		_f.play("rege_esmaga", 0.62, 0.10)
		game.sound.at("carrega", _f.chest(), 1.0, 1.1)
		_shot(_f.position + _way() * 1.7 + _way().cross(Vector3.UP) * 0.7 * _side + Vector3(0, 0.8, 0), _f.position + _way() * 1.4 + _way().cross(Vector3.UP) * 0.5 * _side + Vector3(0, 1.0, 0), _of(_f, 1.35), _of(_f, 1.45), 0.45, 42.0)],
	[2.96, func():
		_flash(Color("ffe4f0"), 0.85)
		_shot(_p(6.4, 1.6, 0.6), _p(7.6, 2.6, 0.2), _of(_v, 0.0), _of(_v, 0.4), 0.9, 54.0)
		_bite(96.0, true)
		game.look.mark(_v.position * Vector3(1, 0, 1), 9.0, game.look.Light.Mark.BLOSSOM, _tone, 1.2)
		_boom(_v.position * Vector3(1, 0, 1), 3.4)
		for k in 3:
			flora.petals(_v.chest() + Vector3(0, 0.4 * k, 0), 26, Vector3(0, 1.5, 0), 7.5, wild, 0.24)
		if wild:
			game.garden.storm(3, _v.position * Vector3(1, 0, 1), Vector3.FORWARD, 170, 5.0, 5.5, 1.3, 0.24)
		game.fx.embers(_v.chest(), Color("ffd0e8"), 40, 8.0, 0.16, 1.6, Vector3.UP, 140.0, -1.5)
		game.sound.at("flor_abre", _v.chest(), 1.0, 0.7)]])
	return [beats, 3.75]

## BIGORNA: atira o rival ao ar e faz-lhe cair uma bigorna do tamanho de uma casa.
func _bigorna() -> Array:
	return [[[0.0, func():
		_f.play("marreta_d", 1.0, 0.04)
		_shot(_p(3.6, 1.1, 0.8), _p(3.2, 1.3, 0.2), _of(_v), _of(_v), 0.6, 46.0)],
	[0.18, func(): _v.play("leva_c", 1.0, 0.02); _bite(26.0)],
	[0.42, func(): _f.play("marreta_e", 1.0, 0.04)],
	[0.60, func(): _v.play("leva_a", 1.0, 0.02); _bite(26.0)],
	[0.85, func(): _f.play("upper", 1.0, 0.04)],
	[1.02, func():
		_v.play("voa", 1.0, 0.03)
		_lift(6.5, 0.7)
		_bite(34.0)
		_shot(_p(4.6, 0.6, 1.4), _p(4.2, 1.4, 1.8), _of(_v), _of(_v, 0.6), 0.7, 56.0)],
	[1.55, func():
		_f.position = _p(0.0, 0.0, 3.2)
		_f.face(_v.position)
		_f.play("ergue", 1.0, 0.08)
		game.sound.at("forja", _f.chest(), 0.6)
		game.sound.at("corrente", _f.chest(), 1.0, 0.7)
		_anvil(1.05)
		_shot(_p(1.0, 0.4, 4.6), _p(1.4, 0.4, 5.4), _of(_v, 2.4), _of(_v, 1.0), 0.75, 60.0)],
	[2.16, func(): game.sound.at("meteoro_cai", _v.chest(), 1.4, 0.85)],
	[2.30, func():
		_slam(0.28)
		_f.play("ground", 1.0, 0.04)
		_shot(_p(8.0, 2.8, 0.4), _p(7.4, 2.2, 0.4), _p(0, 1.6, 0), _p(0, 1.2, 0), 0.5, 54.0)],
	[2.60, func():
		_v.play("chao", 1.0, 0.03)
		_bite(128.0, true)
		game.sound.at("bigorna", _v.position, 1.2)
		game.sound.at("abalo", _v.position, 1.0, 0.9)
		_boom(_v.position * Vector3(1, 0, 1), 5.4)
		_eruption(4.8)
		game.shake(1.0)]], 3.35]

## A bigorna gigante a cair do céu até ao rival (em `seconds`).
func _anvil(seconds: float) -> void:
	var root: Node3D = game.props.put("bigorna", _f)
	_loose.append(root)
	var v = _v
	root.rotation.y = atan2(_way().x, _way().z) + 0.5
	game.look.act(root, seconds + 1.0, func(n: Node3D, k: float, _d: float) -> void:
		var x := minf(k * (seconds + 1.0) / seconds, 1.0)
		var high := lerpf(26.0, 0.15, x * x * x)
		n.position = Vector3(v.position.x, high, v.position.z)
		n.scale = Vector3.ONE * (1.0 if x < 1.0 else 1.0 - 0.06 * sin(k * 60.0) * (1.0 - k)))

## ECLIPSE: o mundo fica sem luz, mil cortes vindos do escuro, e o buraco negro fecha-se.
func _singularidade() -> Array:
	var beats := [[0.0, func():
		_flash(Color.BLACK, 1.0)
		game.hud.night(2.35)
		_v.play("leva_b", 0.6, 0.04)
		_shot(_p(4.4, 1.3, 0.6), _p(4.9, 1.7, -0.4), _of(_v), _of(_v), 1.9, 46.0)
		game.sound.at("aspira", _v.chest(), 1.0, 0.95)
		_loose.append(game.look.black_hole(_v.position * Vector3(1, 0, 1) + Vector3(0, 3.6, 0), 5.0, 2.5, _tone))]]
	for k in 11:
		var n: int = k
		beats.append([0.32 + k * 0.125, func():
			var a := n * 2.1 + randf() * 0.5
			var out := Vector3(cos(a), randf_range(-0.35, 0.45), sin(a))
			_f.position = _v.position * Vector3(1, 0, 1) + Vector3(out.x, 0, out.z) * 2.2
			_f.face(_v.position)
			_f.play("corte_d" if n % 2 == 0 else "corte_e", 1.8, 0.01)
			game.look.bolts.stroke([_v.chest() - out * 3.4, _v.chest() + out * 3.4], 0.055, _tone.lightened(0.2), 0.30)
			_v.play(["leva_a", "leva_b", "leva_c"][n % 3], 1.0, 0.01)
			game.sound.at("corta", _v.chest(), 0.95, randf_range(0.95, 1.2))
			game.sound.at("lamina", _v.chest(), 1.2, randf_range(0.9, 1.2))
			_bite(13.0)])
	beats.append_array([[1.80, func():
		_f.position = _p(0.0, 0.0, 4.0)
		_f.face(_v.position + _way())
		_f.play("corte_desce", 0.7, 0.05)
		_shot(_f.position + _way() * 2.4 + _way().cross(Vector3.UP) * 0.8 + Vector3(0, 0.6, 0), _f.position + _way() * 2.9 + _way().cross(Vector3.UP) * 1.0 + Vector3(0, 0.7, 0), _of(_f, 1.3), _of(_f, 1.3), 0.6, 42.0)],
	[2.38, func():
		_shot(_p(7.0, 2.2, -0.6), _p(7.6, 2.6, -1.0), _of(_v), _of(_v), 0.8, 52.0)
		_v.play("voa", 1.0, 0.03)
		game.look.collapse(_v.position * Vector3(1, 0, 1) + Vector3(0, 1.4, 0), 5.0, _tone)
		game.sound.at("colapso", _v.chest(), 1.0)
		game.sound.at("abalo", _v.chest(), 0.8, 0.9)
		_bite(104.0, true)
		game.grand.black_star(_v.position * Vector3(1, 0, 1) + Vector3(0, 1.4, 0), 4.2, _tone, 0.34)
		game.grand.waves(_v.position, _f.yaw, game.Steel.ramp(_f.skin, _tone), 5.2, 1.6)]])
	return [beats, 3.05]

## ROSCA: seis torres à volta do rival a disparar, e ele próprio a acabar o serviço com a broca.
func _sentinelas() -> Array:
	var guns := []
	var beats := [[0.0, func():
		_f.play("ground", 1.0, 0.06)
		_v.play("leva_b", 0.6, 0.04)
		_shot(_p(5.0, 4.2, 2.6), _p(5.6, 3.6, 1.0), _of(_v, 0.6), _of(_v, 0.8), 1.0, 54.0)
		game.sound.at("sentinelas", _v.position, 0.5)
		for k in 3:
			game.look.later(0.12 * k, func() -> void: game.sound.at("transforma", _v.position, 1.0, 0.9 + 0.12 * k))
		for k in 6:
			var a := TAU * k / 6.0 + 0.3
			var at: Vector3 = _v.position * Vector3(1, 0, 1) + Vector3(cos(a), 0, sin(a)) * 3.6
			var set: Dictionary = game.look.sentry(at, _f.team, 1.0)
			set.gun.rotation.y = atan2(_v.position.x - at.x, _v.position.z - at.z)
			set["at"] = at
			guns.append(set)
			_loose.append(set.node)
		_f.position = _p(0.0, 0.0, 5.4)
		_f.face(_v.position)]]
	for k in 20:
		beats.append([0.70 + k * 0.062, func():
			var g: Dictionary = guns[randi() % guns.size()]
			var from: Vector3 = g.at + Vector3(0, 0.95, 0)
			g.rotor.rotate_object_local(Vector3.BACK, 1.4)
			game.look.bolts.stroke([from, _v.chest() + Vector3(randf_range(-0.3, 0.3), randf_range(-0.4, 0.4), 0)], 0.045, _tone, 0.08)
			game.fx.muzzle(from, (_v.chest() - from).normalized(), _tone, 0.04, 2, 0.6)
			game.sound.at("metralha", from, 0.9, randf_range(0.95, 1.15))
			if randi() % 3 == 0:
				game.sound.at("capsula", g.at, 1.0)
			if randi() % 2 == 0:
				_v.play(["leva_a", "leva_b", "leva_c"][randi() % 3], 1.0, 0.02)
			_bite(6.6)])
	beats.append_array([[1.30, func(): _shot(_p(1.6, 0.9, 2.6), _p(-1.2, 1.1, 2.8), _of(_v), _of(_v), 0.8, 50.0)],
	[2.02, func():
		_f.play("estocada", 0.55, 0.05)
		game.sound.at("broca", _f.chest(), 1.5, 0.95)
		_shot(_p(4.6, 1.0, 2.0), _p(4.2, 1.2, 0.0), _of(_f), _of(_v), 0.5, 48.0)
		var node := Node3D.new()
		add_child(node)
		var from: Vector3 = _f.position
		var f = _f
		var line := _way()
		var drill: Node3D = game.props.put("broca", _f, 0.01)
		_loose.append(drill)
		game.props.run(drill, 0.60, func(n: Node3D, x: float, _d: float) -> void:
			n.transform = Transform3D(Props.facing(line, x * 34.0, 1.35 * minf(x * 6.0, 1.0) + 0.01), f.mouth() + line * 0.32))
		var to: Vector3 = _v.position * Vector3(1, 0, 1) - _way() * 1.3
		game.look.act(node, 0.28, func(_n: Node3D, x: float, _d: float) -> void: f.position = from.lerp(to, x * x))],
	[2.30, func(): _bore()], [2.38, func(): _bore()], [2.46, func(): _bore()],
	[2.58, func():
		_flash(Color("fff0d8"), 0.8)
		_v.play("voa", 1.0, 0.03)
		_bite(78.0, true)
		_boom(_v.position * Vector3(1, 0, 1), 4.0)]])
	beats.sort_custom(func(a, b): return a[0] < b[0])
	return [beats, 3.15]

## Uma volta da broca dentro da chapa.
func _bore() -> void:
	game.sound.at("aco", _v.chest(), 1.0, randf_range(0.8, 1.0))
	_bite(24.0)

## FAÍSCA: três selos com as mãos, sete kunais à volta do rival, e ele a saltar de uma para outra a cortar pelo meio. Pára de costas,
## embainha a katana devagar; quando ela estala na bainha caem os raios todos.
func _trovoada() -> Array:
	var ninja = game.ninja
	var nails: Array = []                  # onde ficam as kunais
	var ring := 3.3
	var center: Vector3 = (_f.position + _v.position) * 0.5 + _way() * 0.6
	center.y = 0.0
	var god = game.forms.mod(_f)           # já transformado: oito tambores enormes à roda do rival, e cada corte toca um
	var beats := [[0.0, func():
		game.grand.ready_glass()
		_v.play("leva_c", 0.45, 0.04)
		_v.position = center
		_f.position = center - _way() * 4.4
		_f.face(center)
		_f.sheathed = true
		_f._hush = 0.22
		_f.play("nin_selos", 2.6, 0.08)
		game.hud.night(2.75)
		var side: Vector3 = _way().cross(Vector3.UP) * _side
		_shot(_f.position + _way() * 1.75 + side * 0.55 + Vector3(0, 1.15, 0), _f.position + _way() * 1.35 + side * 0.30 + Vector3(0, 1.30, 0), _of(_f, 1.25), _of(_f, 1.30), 0.62, 40.0)
		game.look.windup(_f, "", 0.55, _tone)
		game.sound.at("carrega", _f.chest(), 1.0, 1.35)]]
	for k in 3:
		beats.append([0.06 + 0.17 * k, func():
			game.sound.at("embainha", _f.chest(), 0.8, 1.5 + 0.2 * k)
			game.look.ring(_f.chest() + _way() * 0.4, 0.1, 0.55 + 0.15 * k, 0.05, _tone, 0.22).basis = Basis.looking_at(_way()) * Basis(Vector3.RIGHT, PI * 0.5)])
	beats.append([0.58, func():
		# As kunais caem em volta, todas ao mesmo tempo, e ficam ligadas por raios.
		_shot(_p(0.0, 5.6, 5.4), _p(0.0, 4.4, 5.8), center + Vector3(0, 0.5, 0), center + Vector3(0, 0.7, 0), 0.75, 50.0)
		ninja.shade(_f, 0.4, 1.0)
		_f.visible = false
		game.sound.at("some", _f.chest(), 1.0)
		game.sound.at("kunai", center, 1.4, 0.8)
		for k in 7:
			var a := TAU * k / 7.0 + 0.4
			var spot := center + Vector3(sin(a), 0, cos(a)) * ring
			nails.append(spot)
			var node: Node3D = game.Ninja.make(2.6)
			ninja.add_child(node)
			_loose.append(node)
			var lean: Basis = ninja._along(Vector3(-sin(a) * 0.35, -1.0, -cos(a) * 0.35)).scaled(Vector3.ONE * 2.6)
			game.look.act(Node3D.new(), 0.12 + 0.015 * k, func(_n: Node3D, x: float, _d: float) -> void:
				if is_instance_valid(node):
					node.transform = Transform3D(lean, spot + Vector3(0, lerpf(5.0, 0.48, x * x), 0)))
			game.look.later(0.12 + 0.015 * k, func() -> void:
				game.sound.at("crava", spot, 1.0, 0.9 + 0.05 * k)
				game.fx.sparks(spot + Vector3(0, 0.1, 0), _tone, 6, 5.0, 0.07, 0.3)
				game.look.mark(spot, 1.5, game.look.Light.Mark.SEAL, _tone, 1.6))])
	beats.append([0.80, func():
		for k in 7:
			game.look.bolts.stroke([nails[k] + Vector3(0, 0.45, 0), nails[(k + 1) % 7] + Vector3(0, 0.45, 0)], 0.045, _tone, 1.0, 0.25)
		game.look.mark(center, ring * 2.3, game.look.Light.Mark.WEB, _tone, 1.5, 0.6)
		if god != null:
			god.choir(center, ring + 1.5)
		game.sound.at("raio", center, 1.3, 0.8)
		game.sound.at("trovao", center, 0.7, 1.4)])
	# De kunai em kunai, sempre pelo meio dele: uma estrela de sete pontas.
	for k in 9:
		beats.append([0.96 + k * 0.098, func():
			var a: Vector3 = nails[k * 3 % 7]
			var b: Vector3 = nails[(k * 3 + 3) % 7]
			var way := (b - a).normalized()
			_f.visible = true
			_f.position = b - way * 0.9
			_f.yaw = atan2(-way.x, -way.z)
			_f.play(["nin_rasto", "nin_volta", "nin_x", "nin_atras"][k % 4], 1.5, 0.01)
			_f.clip_t = 0.09
			_f.clear_trails()
			ninja.shade(_f, 0.26, 1.1, a, b - way * 1.6)
			game.look.bolts.stroke([a + Vector3(0, 0.9, 0), _v.chest(), b + Vector3(0, 0.9, 0)], 0.085, _tone, 0.24, 0.22)
			ninja.slash(_v.chest(), way.rotated(Vector3.UP, 0.4), _tone, 1.9, 0.16)
			_v.play(["leva_a", "leva_b", "leva_c"][k % 3], 1.0, 0.01)
			game.sound.at("talho", _v.chest(), 1.0, randf_range(0.95, 1.2))
			if k % 3 == 0:
				game.sound.at("raio", b, 0.9)
			if k == 0:
				_shot(_p(4.4, 1.5, 2.2), _p(5.4, 2.0, -1.6), _of(_v), _of(_v), 0.95, 50.0)
			if god != null:
				god.toll(k)
			_bite(13.0)])
	beats.append_array([[1.90, func():
		# De costas para o rival, a guardar a katana.
		_f.visible = true
		_f.position = center + _way() * 3.4
		_f.yaw = atan2(-_way().x, -_way().z)
		_f._hush = 0.12
		_f.play("nin_embainha", 1.0, 0.02)
		_f.sheathed = true
		_v.play("leva_c", 0.35, 0.05)
		var side: Vector3 = _way().cross(Vector3.UP) * _side
		_shot(_f.position + _way() * 2.3 + side * 0.85 + Vector3(0, 0.85, 0), _f.position + _way() * 2.0 + side * 0.70 + Vector3(0, 1.05, 0), _of(_f, 1.15), _of(_f, 1.2), 0.62, 42.0)
		game.sound.at("embainha", _f.chest(), 1.6, 0.8)
		# Os cortes todos de uma vez: o mundo racha e fica parado atrás dele.
		game.sound.at("talho_forte", _v.chest(), 1.0, 0.85)
		game.sound.here("vidro_racha", 1.0)
		game.grand.crack(_f, _v, _tone)],
	[2.44, func():
		# O clique da bainha: os pedaços caem, e por trás deles vem a tempestade, em três coroas.
		game.grand.shatter()
		game.sound.here("vidro_cai", 1.0)
		var far: Array = []
		for k in 5:
			var a := TAU * k / 5.0 + 0.9
			far.append(game.map.near(center + Vector3(sin(a), 0, cos(a)) * ring * 2.0))
		game.grand.storm(center, [{"sitios": nails, "quando": 0.13}, {"sitios": far, "quando": 0.32}], game.Steel.ramp(_f.skin, _tone))
		if god != null:
			god.toll(-1)
			game.grand.thunder([center], game.Steel.ramp(_f.skin, _tone), 4.2, 0.70)
			game.look.tower(center, 0.6, 5.0, 6.0, _tone, 0.6)
		game.look.later(0.13, func() -> void: game.sound.at("trovao", center, 1.1, 0.9))
		game.look.later(0.32, func() -> void:
			game.sound.at("trovao", center, 1.2, 0.72)
			game.shake(0.5))
		game.look.mark(center, ring * 2.8, game.look.Light.Mark.WEB, _tone, 0.8, -1.0, 10.0)
		for a in [0.4, -0.5, 1.6]:
			ninja.slash(_v.chest(), _way().rotated(Vector3.UP, a), _tone, 3.4, 0.3)
		game.sound.at("trovao_grande", _v.chest(), 1.0)
		_v.play("voa", 1.0, 0.03)
		_shot(_p(7.4, 2.4, 0.6), _p(8.2, 3.0, 0.6), _of(_v), _of(_v), 0.8, 54.0)
		_bite(118.0, true)
		_boom(center, 3.6)]])
	return [beats, 3.1]

## BATIDA: prende o pulso ao rival e dá-lhe a descarga: um, dois, três.
func _sobrecarga() -> Array:
	var beats := [[0.0, func():
		_f.play("palma", 0.9, 0.04)
		_v.play("leva_b", 0.6, 0.04)
		_shot(_p(3.2, 1.2, 0.8), _p(3.0, 1.3, 0.2), _of(_v), _of(_v), 0.7, 44.0)
		game.sound.at("poder", _v.chest(), 0.5)
		game.sound.at("raio", _v.chest(), 1.0, 0.8)],
	[0.40, func():
		# O coração mecânico do rival sai-lhe do peito: cada descarga é um batimento, e no fim rebenta.
		var v = _v
		var heart: Node3D = game.props.put("coracao", _f, 0.01)
		_loose.append(heart)
		game.props.run(heart, 2.02, func(n: Node3D, x: float, _d: float) -> void:
			var t := x * 2.02 + 0.40
			var beat := 0.0
			for k in 3:
				beat += exp(-pow((t - 0.57 - k * 0.42) * 11.0, 2.0))
			var swell := smoothstep(1.80, 2.42, t)
			var out: Vector3 = (game.camera.global_position - v.chest()).normalized()
			var size := minf((t - 0.40) * 9.0, 1.0) * (0.52 + 0.24 * beat + 0.42 * swell + 0.06 * swell * sin(t * 75.0))
			n.transform = Transform3D(Props.facing(out, 0.12 * sin(t * 2.6), maxf(size, 0.01)), v.chest() + out * (0.60 + 0.25 * swell) + Vector3(0, 0.05, 0)))]]
	for k in 3:
		var n: int = k
		beats.append([0.55 + k * 0.42, func():
			_f.play(["direto", "gancho_e", "palma"][n], 1.2, 0.03)
			_v.play(["leva_a", "leva_c", "leva_b"][n], 1.0, 0.02)
			game.hud.pulse(_tone)
			game.look.tower(_v.position * Vector3(1, 0, 1), 0.3, 3.0 + n, 2.2, _tone, 0.4)
			game.look.mark(_v.position * Vector3(1, 0, 1), 5.0 + n * 1.5, game.look.Light.Mark.WEB, _tone, 0.6)
			for j in 6:
				game.look.bolts.stroke([_f.chest(), _v.chest() + Vector3(randf_range(-0.4, 0.4), randf_range(-0.7, 0.6), randf_range(-0.4, 0.4))], 0.05, _tone, 0.25, 0.4)
			game.sound.at("coracao", _v.chest(), 1.8, 1.0 + n * 0.1)
			game.sound.at("solta", _v.chest(), 0.8, 1.0 + n * 0.15)
			game.sound.at("raio", _v.chest(), 1.2, 0.9 + n * 0.1)
			_flash(Color("ffd0f0"), 0.35)
			_bite(38.0)
			_shot(_p(3.6 - n * 0.4, 1.0 + n * 0.3, 0.4 - n * 0.6), _p(3.9 - n * 0.4, 1.2 + n * 0.3, 0.0 - n * 0.6), _of(_v), _of(_v), 0.45, 44.0 - n * 3.0)])
	beats.append_array([[1.80, func():
		_f.position = _p(0.0, 0.0, 2.6)
		_f.face(_v.position)
		_f.play("aponta", 1.0, 0.06)
		game.look.windup(_f, "", 0.6, _tone)
		game.sound.at("carrega", _f.chest(), 1.0, 1.2)
		game.sound.at("transforma", _f.chest(), 1.0, 1.1)
		_shot(_f.position - _way() * 1.5 + _way().cross(Vector3.UP) * 0.9 + Vector3(0, 1.2, 0), _f.position - _way() * 1.9 + _way().cross(Vector3.UP) * 1.1 + Vector3(0, 1.2, 0), _of(_v), _of(_v), 0.6, 42.0)],
	[2.42, func():
		_flash(Color("ffe0f4"), 1.0)
		_v.play("voa", 1.0, 0.03)
		_shot(_p(6.6, 2.0, 0.0), _p(7.2, 2.4, -0.4), _of(_v), _of(_v), 0.8, 52.0)
		game.look.mark(_v.position * Vector3(1, 0, 1), 11.0, game.look.Light.Mark.BLOSSOM, _tone, 0.9)
		_bite(108.0, true)
		_boom(_v.position * Vector3(1, 0, 1), 4.2)]])
	return [beats, 3.05]

## GANCHO: a âncora apanha o rival, dá-lhe duas voltas ao ringue e espeta-o no chão; depois, o canhão.
func _saque() -> Array:
	var swing := {"on": false}
	return [[[0.0, func():
		_f.position = _p(0.0, 0.0, 2.2)
		_f.face(_v.position)
		_f.play("aponta", 1.0, 0.05)
		_anchor(0.18, 1.96, 2.24)
		game.sound.at("arpeu", _f.chest(), 1.2, 0.8)
		game.sound.at("corrente", _f.chest(), 1.2)
		_shot(_p(4.0, 1.4, 2.4), _p(4.6, 1.8, 1.6), _of(_f), _of(_v), 0.5, 48.0)],
	[0.22, func(): _v.play("voa", 1.0, 0.03); game.sound.at("placa", _v.chest(), 1.2, 0.8); _bite(28.0)],
	[0.42, func():
		swing.on = true
		_f.play("rodopio", 0.42, 0.06)
		_shot(_p(6.6, 5.0, 3.0), _p(6.0, 5.6, -1.0), _of(_f, 1.0), _of(_f, 1.0), 1.3, 58.0)
		var f = _f
		var v = _v
		var start: float = atan2(_v.position.x - _f.position.x, _v.position.z - _f.position.z)
		var node := Node3D.new()
		add_child(node)
		game.look.act(node, 1.30, func(_n: Node3D, k: float, _d: float) -> void:
			if v.state != "preso":
				return
			var a := start + TAU * 2.0 * k * k * (1.6 - 0.6 * k)
			v.position = f.position + Vector3(sin(a), 0, cos(a)) * lerpf(2.4, 4.4, k) + Vector3(0, 0.9 + 1.6 * k, 0)
			v.face(f.position)
			f.yaw = atan2(-sin(a), -cos(a))
			if fmod(k, 0.05) < 0.02:
				game.fx.smoke(v.position * Vector3(1, 0, 1), Color("e6dfd2"), 1, 0.7, 0.5, 0.3, 0.2))],
	[0.75, func(): game.sound.at("gira_forte", _v.chest(), 1.5, 0.8); game.sound.at("corrente", _v.chest(), 1.0, 0.8); _bite(20.0)],
	[1.05, func(): game.sound.at("gira_forte", _v.chest(), 1.5, 0.95); game.sound.at("corrente", _v.chest(), 1.0, 0.95); _bite(20.0)],
	[1.35, func(): game.sound.at("gira_forte", _v.chest(), 1.5, 1.1); game.sound.at("corrente", _v.chest(), 1.0, 1.1); _bite(20.0)],
	[1.74, func():
		_f.play("esmaga", 1.3, 0.05)
		_slam(0.20)
		_shot(_p(5.4, 1.4, 0.4), _p(5.0, 1.2, 0.2), _of(_v, 0.8), _of(_v, 0.6), 0.5, 50.0)],
	[1.96, func():
		_v.play("chao", 1.0, 0.03)
		_bite(52.0)
		game.look.explosion(_v.position * Vector3(1, 0, 1), 2.6, _tone, true)
		game.props.crack(_v.position, 1.5, 3.0)
		game.sound.at("ancora", _v.position, 1.2)
		game.shake(0.9)],
	[2.25, func():
		_f.play("aponta", 1.0, 0.06)
		_f.face(_v.position)
		game.sound.at("transforma", _f.chest(), 1.0, 1.2)],
	[2.62, func():
		game.sound.at("canhao", _f.chest(), 1.2, 0.85)
		_flash(Color("fff0c8"), 0.8)
		_v.play("voa", 1.0, 0.03)
		game.fx.muzzle(_f.mouth(), _way(), _tone, 0.1, 10, 1.8)
		_bite(98.0, true)
		_boom(_v.position * Vector3(1, 0, 1), 4.2)]], 3.2]

## A âncora sai do braço, crava-se no rival aos `out` segundos, anda à roda com ele e volta pela corrente a partir dos `back`.
func _anchor(out: float, back: float, ends: float) -> void:
	var f = _f
	var v = _v
	var node: Node3D = game.props.put("ancora", _f, 1.0)
	var chain: Node3D = game.props.cord("elo", 14.0)
	_loose.append_array([node, chain])
	var from: Vector3 = _f.mouth()
	game.props.run(node, ends, func(n: Node3D, k: float, _d: float) -> void:
		var t := k * ends
		var hand: Vector3 = f.mouth() if t < 0.42 or t > back else f.chest() + f.ahead() * 0.45
		var on: Vector3 = v.chest()
		var line := (on - hand).normalized()
		var at: Vector3 = on - line * 0.55
		if t < out:
			at = from.lerp(at, t / out)
		elif t > back:
			at = at.lerp(hand + line * 0.8, smoothstep(back, ends, t))
		n.transform = Transform3D(Props.facing(line, t * 7.0 if t < out else 0.0, 1.0), at)
		chain.visible = k < 0.98
		game.props.stretch(chain, hand, at - line * 0.80, 0.16 if t < 0.42 or t > back else 0.0, 0.05 if t < 0.42 else 0.012, t))

## HÉLIO: ergue a espada, o sol desce por cima dela e cai sobre o rival.
func _raio_sol() -> Array:
	var beats := [[0.0, func():
		_f.play("corte_sobe", 1.0, 0.04)
		_shot(_p(3.8, 0.9, 0.9), _p(4.2, 1.4, 1.2), _of(_v), _of(_v, 1.4), 0.6, 48.0)],
	[0.16, func():
		_v.play("voa", 1.0, 0.03)
		_lift(3.6, 0.55)
		_bite(34.0)],
	[0.60, func():
		_f.position = _p(0.0, 0.0, 3.8)
		_f.face(_v.position)
		_f.play("ergue", 1.0, 0.08)
		game.Wings.spread(_f.robot, true, 2.6)
		game.sound.at("sol", _f.chest(), 1.0)
		game.look.pillar(_f.position, 0.6, 11.0, _tone, 1.4)
		game.look.mark(_f.position, 6.0, game.look.Light.Mark.SEAL, _tone, 1.4)
		_shot(_f.position + _way() * 2.7 + Vector3(0, 0.4, 0), _f.position + _way() * 5.4 + Vector3(0, 0.35, 0), _of(_f, 1.6), _of(_f, 3.0), 0.95, 62.0)
		var orb: Node3D = game.look.ball(_f.position + Vector3(0, 5.6, 0), 0.8, _tone, 1.5, 1.9)
		_loose.append(orb)
		# O aro de ouro à volta do sol: abre-se, roda, e depois deita-se por cima do rival para o raio lhe passar pelo meio.
		var v = _v
		var top: Vector3 = _f.position + Vector3(0, 5.6, 0)
		var side := _way()
		var rim: Node3D = game.props.put("sol", null, 0.01)
		_loose.append(rim)
		game.props.run(rim, 2.10, func(n: Node3D, k: float, _d: float) -> void:
			var t := k * 2.10
			var go := smoothstep(0.86, 1.16, t)
			var look_to := side.lerp(Vector3.DOWN, go).normalized()
			var size := (1.0 - pow(1.0 - minf(t / 0.5, 1.0), 3.0)) * lerpf(1.35, 1.75, go) * minf((2.10 - t) * 5.0, 1.0)
			n.transform = Transform3D(Props.facing(look_to, t * 2.4 + 9.0 * maxf(t - 1.1, 0.0), maxf(size, 0.01)), top.lerp(Vector3(v.position.x, 6.6, v.position.z), go)))],
	[1.60, func():
		_f.play("corte_desce", 1.0, 0.05)
		_shot(_p(7.4, 3.6, 0.8), _p(8.4, 3.0, 0.2), _of(_v, 0.8), _of(_v, 0.8), 1.1, 56.0)],
	[1.78, func():
		_fire_pages(Color("fff3c4"))
		game.sound.at("feixe", _v.chest(), 1.0, 0.8)
		game.sound.at("chama", _v.chest(), 1.2, 0.8)
		game.shake(0.9)
		game.eye.slam(0.9)
		var under := Vector3(_v.position.x, 0.0, _v.position.z)
		var fire: Dictionary = game.grand.column(under, 1.30, 17.0, game.Steel.ramp(_f.skin, _tone), 1.02)
		fire.step = func(p: Dictionary, _k: float, _d: float) -> void: p.mat.set_shader_parameter("silhueta", 1.0 if game.grand.paged() else 0.0)
		game.grand.rocks(under, game.Powers._around(7), 2.6, game.Steel.ramp(_f.skin, _tone), {"tamanho": 0.7, "corre": 0.04, "pedra": game.map.rubble()})]]
	for k in 6:
		beats.append([1.86 + k * 0.10, func():
			_v.play("voa", 1.0, 0.02)
			game.fx.fire(_v.chest(), _tone, 5, 1.0, 0.5, 0.5, 2.0)
			game.sound.at("sol_tique", _v.chest(), 0.5)
			_bite(17.0)])
	beats.append([2.52, func():
		_bite(94.0, true)
		_v.position.y = 0.0
		_boom(_v.position * Vector3(1, 0, 1), 4.6)])
	return [beats, 3.1]

## MAGNUS: enterra o rival em sucata, encosta-lhe a bazuca e dispara.
func _bazuca() -> Array:
	var junk := []
	var beats := [[0.0, func():
		_f.play("cabecada", 1.0, 0.04)
		_shot(_p(3.4, 1.0, 0.9), _p(3.7, 1.2, 0.6), _of(_v), _of(_v), 0.6, 46.0)],
	[0.16, func(): _v.play("leva_a", 0.7, 0.02); _bite(34.0)],
	[0.45, func():
		_f.position = _p(0.0, 0.0, 3.4)
		_f.face(_v.position)
		_f.play("abre", 1.0, 0.06)
		game.sound.at("iman", _v.chest(), 1.4, 0.8)
		for k in 6:                                 # a sucata cola-se peça a peça
			game.look.later(0.36 + 0.07 * k, func() -> void: game.sound.at("placa", _v.chest(), 0.9, randf_range(0.7, 1.0)))
		_shot(_p(4.8, 2.4, 1.4), _p(4.4, 2.0, 0.6), _of(_v), _of(_v), 1.1, 50.0)
		var v = _v
		for k in 12:
			var node: Node3D = game.props.scrap(k, randf_range(0.85, 1.20))
			junk.append(node)
			_loose.append(node)
			var a := TAU * k / 12.0
			var from: Vector3 = _v.position + Vector3(cos(a) * 9.0, randf_range(3.0, 7.0), sin(a) * 9.0)
			var to := Vector3(cos(a * 3.0) * 0.62, 0.25 + (k % 4) * 0.45, sin(a * 3.0) * 0.62)
			var turn := Vector3(randf(), randf(), randf()) * TAU
			game.look.act(node, 2.6, func(n: Node3D, x: float, _d: float) -> void:
				var y := smoothstep(0.0, 1.0, clampf((x * 2.6 - k * 0.035) / 0.42, 0.0, 1.0))
				n.position = from.lerp(v.position + to, y * y)
				n.rotation = turn * (1.0 + (1.0 - y) * 3.0))],
	[0.98, func(): _v.play("leva_b", 0.6, 0.03); game.sound.at("ancora", _v.chest(), 0.7, 1.2); _bite(44.0)],
	[1.45, func():
		_f.position = _p(0.0, 0.0, 1.5)
		_f.face(_v.position)
		_f.play("aponta", 1.0, 0.08)
		_shot(_f.position + _way().cross(Vector3.UP) * 1.6 - _way() * 0.6 + Vector3(0, 1.5, 0), _f.position + _way().cross(Vector3.UP) * 1.9 - _way() * 0.9 + Vector3(0, 1.4, 0), _of(_v, 1.2), _of(_v, 1.2), 0.75, 40.0)
		game.sound.at("transforma", _f.chest(), 1.2, 0.8)
		game.sound.at("carrega", _f.chest(), 1.0, 0.9)
		game.look.windup(_f, "", 0.7, _tone)],
	[1.72, func(): game.grand.omen(func() -> Vector3: return _f.mouth() + _way() * 0.3, _tone, 1.3, 0.38)],
	[2.25, func():
		game.sound.at("canhao", _f.chest(), 1.4, 0.75)
		game.fx.muzzle(_f.mouth(), _way(), _tone, 0.12, 14, 2.4)
		for k in junk.size():
			if is_instance_valid(junk[k]):
				# A sucata voa toda para fora com o tiro.
				var piece: Node3D = game.props.scrap(k, 1.0)
				var out: Vector3 = ((junk[k].position - _v.chest()) * Vector3(1, 0.4, 1)).normalized()
				game.props.toss(piece, junk[k].position, out * randf_range(5.0, 9.0) + Vector3(0, randf_range(3.0, 7.5), 0) + _way() * 3.0, 1.7, Vector3.ZERO, 0.16)
				junk[k].queue_free()
		game.fx.debris(_v.chest(), [Color("6b7078"), Color("a0643c"), Color("cfc6ba")], 40, 14.0, 0.26, 1.6)
		_v.play("voa", 1.0, 0.03)
		_shot(_p(7.8, 2.0, 0.8), _p(8.6, 2.6, 0.4), _of(_v), _of(_v), 0.9, 54.0)
		_bite(150.0, true)
		_boom(_v.position * Vector3(1, 0, 1), 5.6)
		_eruption(4.6)
		game.shake(1.0)]]
	return [beats, 3.05]

# ---- a ultimate dos três

## Os três ao mesmo tempo: um de cada lado, e no fim todos juntos.
func team_ult(f) -> void:
	var v = f.foe()
	if not v.state in ["atingido", "quebrada", "livre", "guarda", "energia", "salto", "ataque", "disparo", "investida", "voa"] or v.safe > 0.0:
		ult(f)
		return
	begin_team(f, v)

## Um golpe do próprio robô, a bater no instante `when` da cena, com o que ele traz (o objeto, a planta, a lua).
func _own(g, key: String, when: float, then: Callable, speed := 1.1) -> Array:
	var h: Dictionary = Rules.HITS[key]
	var lead: float = float(Fight.CLIPS[h.clip].hit) / speed
	var list := [[when - lead, func():
		g.go = Vector3.ZERO
		g.vel = Vector3.ZERO
		g.enter("ult")
		g.hit = h
		g.blows += 1
		g.face(_v.position)
		g.play(h.clip, speed, 0.05)
		_tone = g.shot
		game.swung(g, h)
		if h.clip == "foi_sentenca":
			game.reaper.moonrise(g)
		if h.has("prepara"):
			game.arts.act(h.prepara, [g, h, lead])],
	[when, func():
		var way: Vector3 = (_v.position - g.position) * Vector3(1, 0, 1)
		way = way.normalized() if way.length() > 0.05 else g.ahead()
		if h.has("arte") and not h.has("agarra"):
			game.arts.act(h.arte, [g, _v, way, "acerta", h, 0])
		then.call()]]
	if h.has("planta"):
		list.append([when - float(h.cresce), func(): game.flora.cast(g, h.planta, _v.position, g.ahead())])
	return list

func _slide(who, to: Vector3, seconds: float) -> void:
	var from: Vector3 = who.position
	var node := Node3D.new()
	add_child(node)
	game.look.act(node, seconds, func(_n: Node3D, k: float, _d: float) -> void:
		if is_instance_valid(who) and _kind != "":
			who.position = from.lerp(to, 1.0 - pow(1.0 - k, 3.0)))

## A jogada dos três: correm lado a lado, o primeiro lança-o ao ar, o segundo devolve-o ao chão, o líder acerta-lhe em cheio, e
## os três viram as costas enquanto as marcas de cada um rebentam.
func begin_team(f, v) -> void:
	_f = f
	_v = v
	_kind = "equipa"
	_t = 0.0
	_next = 0
	_tone = f.shot
	_side = 1.0
	game.phase = "cena"
	game._stop = 0.0
	v.seize("leva_b")
	game.marks.drop(v)
	var ring: float = game.map.radius
	var mid: Vector3 = Vector3(v.position.x, 0, v.position.z).limit_length(minf(5.0, ring - 5.6))
	var way: Vector3 = (mid - f.position) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.1 else f.ahead()
	if (mid - way * 6.0).length() > ring - 0.8 and (mid + way * 6.0).length() < (mid - way * 6.0).length():
		way = -way
	var side := way.cross(Vector3.UP)
	v.position = mid
	v.face(mid - way)
	game.hud.scene(true)
	game.hud.ult_card(f.team, "equipa", f.skin)
	game.map.night(true)
	game.map.board(tr("ULTIMATE DE EQUIPA"), Color("ff8ad4"), 3.0)
	game.sound.here("cartao", 1.0)
	game.sound.duck(12.0)
	var crew: Array = game.sides[f.team].crew.map(func(id): return game.pilots[id])
	crew.erase(f)
	crew.append(f)                                   # o líder é sempre o último a bater
	var up := Vector3.UP
	var beats := [[0.0, func():
		_flash(Color.WHITE, 0.7)
		for k in 3:
			var g = crew[k]
			g.forget()
			g.place((mid - way * [5.4, 5.4, 6.3][k] + side * [-1.75, 1.75, 0.0][k]).limit_length(ring - 0.5), mid)
			g.enter("livre")
			g.go = way
			g.vel = way * 7.0
			game.look.tower(g.position, 0.3, 1.5, 2.6, g.shot, 0.4)
			game.look.burst_of_speed(g.position, way, g.shot)
		game.sound.at("lider", mid, 1.0)
		game.sound.at("investida", mid, 1.0, 0.9)
		_shot(mid - way * 1.7 + side * 1.3 + up * 0.55, mid + way * 0.9 + side * 1.7 + up * 0.75, func(): return crew[2].position + up * 1.0, func(): return crew[2].position + up * 1.05, 0.80, 54.0)]]
	# 1: ao ar.
	beats.append([0.70, func():
		var g = crew[0]
		var was: Vector3 = g.chest()
		g.position = mid - way * 1.5
		game.look.bolts.stroke([was, g.chest()], 0.08, g.shot, 0.24)
		_shot(mid - way * 1.5 + side * 2.7 + up * 0.35, mid - way * 0.7 + side * 2.4 + up * 0.55, _of(_v, 0.8), _of(_v, 0.4), 0.72, 56.0)])
	beats.append_array(_own(crew[0], crew[0].kit.cima[0], 1.02, func():
		_bite(50.0)
		_mark(crew[0])
		_v.play("voa", 1.0, 0.04)
		_lift(3.1, 0.34)))
	# 2: do ar para o chão.
	beats.append([1.34, func():
		var g = crew[1]
		var was: Vector3 = g.chest()
		g.go = Vector3.ZERO
		g.position = _v.position - way * 0.9 + side * 1.0 + up * 0.9
		game.look.bolts.stroke([was, g.chest()], 0.08, g.shot, 0.24)
		_shot(mid + side * 3.6 - way * 1.0 + up * 3.4, mid + side * 3.0 + way * 0.4 + up * 2.5, _of(_v, 0.8), _of(_v, 0.9), 0.52, 52.0)])
	beats.append_array(_own(crew[1], crew[1].kit.ar[-1], 1.64, func():
		_bite(50.0)
		_mark(crew[1])
		_slam(0.16), 1.25))
	beats.append([1.80, func():
		var ground: Vector3 = _v.position * Vector3(1, 0, 1)
		_v.play("leva_c", 0.9, 0.04)
		_slide(crew[1], mid - side * 3.0 - way * 0.2, 0.30)
		_slide(crew[0], mid - side * 2.3 + way * 1.3, 0.26)
		game.quake(ground, 0.7)
		game.props.crack(ground, 1.8, 3.0)
		game.fx.smoke(ground + up * 0.2, Color("e6dfd2"), 12, 1.1, 0.8, 1.6, 0.3)
		game.sound.at("abalo", ground, 0.9, 1.1)])
	# 3: o líder, em cheio.
	beats.append([1.88, func():
		var g = crew[2]
		var was: Vector3 = g.chest()
		g.position = mid - way * 2.0
		game.look.bolts.stroke([was, g.chest()], 0.09, g.shot, 0.26)
		_shot(mid - way * 4.2 + side * 1.5 + up * 1.25, mid - way * 3.5 + side * 1.75 + up * 0.85, mid + up * 1.0, _of(_v, 1.0), 0.70, 50.0)])
	beats.append_array(_own(crew[2], crew[2].kit.base[-1], 2.34, func():
		_bite(70.0)
		_mark(crew[2])
		game.eye.slam(0.7)
		_v.play("leva_a", 0.8, 0.03)
		_slide(_v, mid + way * 2.3, 0.34), 1.3))
	# 4: de costas para ele, os três sinais ao mesmo tempo.
	beats.append([2.74, func():
		for k in 3:
			var g = crew[k]
			g.go = Vector3.ZERO
			g.vel = Vector3.ZERO
			g.position = mid - way * [1.3, 1.3, 1.9][k] + side * [-1.8, 1.8, 0.0][k]
			g.enter("ult")
			g.face(_v.position)
			g.play(game.marks.SIGN[g.kit.escola], 1.0, 0.05)
		_tone = _f.shot
		_v.play("leva_c", 0.5, 0.10)
		game.sound.at("inspira", mid, 1.0)
		_shot(mid - way * 5.5 + side * 1.7 + up * 0.60, mid - way * 4.9 + side * 0.9 + up * 0.85, mid - way * 0.2 + up * 1.30, mid + up * 1.35, 2.0, 46.0)])
	for k in 3:
		var n: int = k
		beats.append([3.20 + 0.17 * k, func():
			_tone = crew[n].shot
			game.marks.pop(_v, n, n == 2)
			_v.play(["leva_a", "leva_b", "voa"][n], 1.0, 0.02)
			_bite(40.0)])
	beats.append([3.72, func():
		_tone = _f.shot
		_bite(100.0, true)
		var ground: Vector3 = _v.position * Vector3(1, 0, 1)
		_boom(ground, 5.0)
		for g in crew:
			game.grand.ray(ground + up * 0.2, ground + up * 9.0 + side * (g.slot - 1) * 2.2, game.Steel.ramp(g.skin, g.shot), 0.5, 0.7, 0.4)
			game.fx.smoke(ground + Vector3(randf_range(-1, 1), 1.0, randf_range(-1, 1)), g.shot, 9, 2.0, 1.4, 1.8, 1.2)
		game.slow_motion(0.45, 0.6)])
	beats.sort_custom(func(a, b): return a[0] < b[0])
	_beats = beats
	_end = 4.65
	_still("equipa")

func _mark(g) -> void:
	game.marks._wait[_v.team] = 0.0
	game.marks.leave(g, _v)

# ---- o despertar

func awaken(f) -> void:
	_f = f
	_v = f.foe()
	# A corrida da ultimate é um ato de duração limitada. Se o despertar a
	# interromper, o ato acaba durante a cena e já não pode soltar o rival.
	if _v.state == "ult":
		_v.vel = Vector3.ZERO
		_missed(_v)
	_kind = "desperta"
	_t = 0.0
	_next = 0
	_tone = f.shot
	game.phase = "cena"
	game._stop = 0.0
	f.enter("ult")
	f.vel = Vector3.ZERO
	f.position.y = 0.0
	game.hud.scene(true)
	game.map.night(true)
	game.map.board(tr("DESPERTAR"), _tone, 1.8)
	var made: Array = _florir() if f.base == 3 else game.forms.scene(f, self)
	if not made.is_empty():
		_beats = made[0]
		_end = made[1]
		return
	var ahead: Vector3 = f.ahead()
	var side: Vector3 = ahead.cross(Vector3.UP)
	_beats = [[0.0, func():
		_f.play("energia", 1.0, 0.08)
		_shot(_f.position + ahead * 3.0 + side * 1.0 + Vector3(0, 0.7, 0), _f.position + ahead * 2.2 + side * 0.5 + Vector3(0, 1.1, 0), _of(_f, 1.0), _of(_f, 1.35), 0.85, 44.0)
		game.sound.at("carrega", _f.chest(), 1.1, 0.9)
		game.sound.duck(8.0)
		game.look.windup(_f, "", 0.8, _tone)],
	[0.35, func(): game.shake(0.3); game.look.ring(_f.position + Vector3(0, 0.1, 0), 0.4, 3.0, 0.06, _tone, 0.4)],
	[0.88, func():
		_flash(Color.WHITE, 1.0)
		game.awoken(_f)
		_tone = _f.shot
		_f.enter("ult")
		_f.play("abre", 1.0, 0.03)
		game.sound.at("desperta", _f.chest(), 1.0)
		game.sound.duck(10.0)
		game.look.tower(_f.position, 0.5, 7.0, 3.6, _tone, 0.7)
		game.look.mark(_f.position, 9.0, game.look.Light.Mark.SHOCK, _tone, 0.7)
		game.fx.debris(_f.position + Vector3(0, 0.1, 0), [Color("d8d2c4"), Color("a39a8a")], 24, 9.0, 0.2, 1.3)
		game.shake(1.0)
		game.hud.flash_word(_f.team, tr("DESPERTAR"))
		game.map.cheer(1.0)
		_shove(ahead)
		_shot(_f.position + ahead * 3.6 - side * 1.2 + Vector3(0, 0.6, 0), _f.position + ahead * 4.6 - side * 1.6 + Vector3(0, 0.9, 0), _of(_f, 1.2), _of(_f, 1.2), 0.9, 48.0)]]
	_end = 1.75

## Quem está perto é empurrado pela transformação.
func _shove(ahead: Vector3) -> void:
	if _v.position.distance_to(_f.position) < 7.5 and _v.safe <= 0.0:
		var way: Vector3 = _v.position - _f.position
		way.y = 0.0
		way = way.normalized() if way.length() > 0.05 else ahead
		_v.take_hit("longe", way * 13.0 + Vector3(0, 5.0, 0), 0.6)

## O BROTO floresce: a relva e os ramos nascem-lhe aos pés, as pétalas fecham-se sobre ele num botão que pulsa... silêncio... e o botão
## abre-se: outro corpo, outra música, e o jardim a correr pelo campo fora.
func _florir() -> Array:
	var flora = game.flora
	var garden = game.garden
	var ahead: Vector3 = _f.ahead()
	var side: Vector3 = ahead.cross(Vector3.UP) * _side
	var low: Vector3 = _f.position * Vector3(1, 0, 1)
	var pink := Color("ff8cc4")
	var beats := [[0.0, func():
		_f.play("energia_flor", 0.75, 0.08)
		game.sound.at("inspira", _f.chest(), 1.0, 0.8)
		game.sound.duck(16.0)
		game.fx.embers(low, Color("ffe08a"), 22, 1.4, 0.07, 1.4, Vector3.UP, 60.0, 0.4)
		_shot(low + ahead * 1.7 + side * 0.5 + Vector3(0, 0.20, 0), low + ahead * 2.1 + side * 1.1 + Vector3(0, 0.62, 0), low + Vector3(0, 0.18, 0), low + Vector3(0, 0.75, 0), 0.80, 50.0)],
	[0.80, func():
		_shot(low + ahead * 2.3 - side * 1.5 + Vector3(0, 0.9, 0), low + ahead * 1.9 - side * 2.4 + Vector3(0, 1.3, 0), _of(_f, 0.75), _of(_f, 0.95), 0.62, 50.0)],
	[0.98, func():
		garden.cocoon(_f)
		garden.storm(3, low, ahead, 90, 1.7, 2.4, 1.0, 0.16)
		game.sound.at("folhas", _f.chest(), 1.0, 0.8)],
	[1.42, func():
		_shot(low + ahead * 4.6 + side * 1.9 + Vector3(0, 0.9, 0), low + ahead * 3.5 + side * 1.2 + Vector3(0, 1.0, 0), low + Vector3(0, 0.95, 0), low + Vector3(0, 1.0, 0), 0.80, 42.0)],
	[1.86, func(): game.sound.hush(0.26)],
	[2.14, func():
		_flash(Color("fff0f6"), 1.0)
		game.map.night(false)
		garden._burst(_f, low)
		game.awoken(_f)
		_tone = _f.shot
		_f.enter("ult")
		_f.play("abre", 0.8, 0.03)
		game.sound.at("desperta", _f.chest(), 1.0)
		garden.storm(3, low, ahead, 150, 4.6, 3.4, 1.3, 0.22)
		game.look.tower(low, 0.5, 5.0, 4.4, pink, 0.7)
		game.look.mark(low, 9.0, game.look.Light.Mark.BLOSSOM, pink, 1.1)
		game.shake(0.9)
		game.map.board(tr(Rules.FORMS[_f.skin].nome), pink, 1.8)
		game.hud.flash_word(_f.team, tr(Rules.FORMS[_f.skin].nome))
		game.map.cheer(1.0)
		_shove(ahead)
		# Sai do botão no ar e assenta devagar, enquanto o jardim corre até à barreira.
		var f = _f
		var node := Node3D.new()
		add_child(node)
		game.look.act(node, 1.5, func(_n: Node3D, k: float, _d: float) -> void:
			if is_instance_valid(f) and _kind == "desperta":
				f.position.y = 0.95 * sin(PI * pow(k, 0.55)))
		_shot(low + ahead * 3.0 + side * 0.4 + Vector3(0, 1.0, 0), low + ahead * 3.5 + side * 1.2 + Vector3(0, 0.6, 0), _of(_f, 0.95), _of(_f, 1.0), 0.95, 52.0)],
	[2.90, func(): _f.play(game.marks.SIGN[_f.kit.escola], 1.0, 0.10)],
	[3.16, func():
		game.mood(_f, 1)
		# Volta-se para nós, de cara ao pé da câmara, e ela recua até se ver o jardim todo e o rival lá ao fundo.
		_shot(low - ahead * 1.9 + side * 0.8 + Vector3(0, 0.75, 0), low - ahead * 4.6 + side * 1.7 + Vector3(0, 2.0, 0), _of(_f, 1.0), low + ahead * 2.6 + Vector3(0, 1.0, 0), 1.25, 54.0)]]
	# Três rodas de florinhas, cada uma maior do que a de dentro, e depois os ramos de roseira a subir à volta dele.
	for n in 3:
		beats.append([0.06 + 0.16 * n, func():
			game.sound.at("folha", low, 0.7, 1.25 - 0.12 * n)
			for k in 6 + 2 * n:
				var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / (6.0 + 2.0 * n) + 0.5 * n)
				flora.grow("raizinha", low + out * (0.55 + 0.42 * n), flora.yaw_of(out), 0.22, 1.75 - 0.16 * n, 0.25, 0.34 + 0.07 * n, true)])
	for k in 6:
		beats.append([0.52 + 0.07 * k, func():
			# (só dos lados e por trás: à frente está a câmara)
			var out := ahead.rotated(Vector3.UP, (1.0 if k % 2 == 0 else -1.0) * (1.35 + 0.62 * (k / 2)))
			flora.grow("ramo%d" % (k % 2), low + out * 1.30, flora.yaw_of(-out), 0.30, 1.25 - 0.07 * k, 0.25, 0.78, true)
			game.sound.at("raiz" if k == 0 else "folha", low, 0.6, 1.3)])
	for k in 2:
		beats.append([1.50 + 0.28 * k, func():
			game.fx.glow(low + Vector3(0, 1.0, 0), pink, 2.6 + 1.2 * k, 0.24, 1.5)
			game.look.ring(low + Vector3(0, 0.1, 0), 0.5, 3.0 + k, 0.07, pink, 0.4)
			game.sound.at("coracao", low, 1.0, 1.1 + 0.15 * k)
			game.shake(0.25)])
	beats.sort_custom(func(a, b): return a[0] < b[0])
	return [beats, 4.35]
