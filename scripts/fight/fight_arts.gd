extends Node3D
## O que os golpes próprios de cada robô fazem para lá da pose (os golpes estão em fight_moves.gd): o canhão do BIT encostado ao rival,
## as rajadas, a granada e a mina do SALVO, os agarrões do BIGORNA. Um golpe chama por nome: `prepara` antes de bater, `arte` em cada
## pancada (mesmo que falhe) e `toca` só quando acerta. Quem agarra leva o rival nas mãos até ao `fim`.

const Steel = preload("res://scripts/fight/fight_steel.gd")
const Props = preload("res://scripts/fight/fight_props.gd")
const Light = preload("res://scripts/presentation/light_shapes.gd")
const PUFF := Color("e6dfd2")

var game
var _wait: Array = []                # [segundos, função]
var _held: Array = []                # {att, vic, h, t, as}
var _stuck: Array = []               # os objetos que ficam presos a alguém: {node, on, at}
var _worn: Array = []                # o que anda com o corpo durante um golpe: {f, n, nodes, step}
var _own := {}                       # "lutador coisa" -> o objeto dele, sempre o mesmo de golpe para golpe
var _yard := {}                      # MAGNUS -> os dois punhos de sucata que lhe obedecem; ÓRBITA -> as três luas

func _init(p_game) -> void:
	game = p_game
	name = "Artes"

func clear() -> void:
	_wait = []
	for g in _held:
		if is_instance_valid(g.vic):
			g.vic.hang = 0.7
	_held = []
	for s in _stuck:
		if is_instance_valid(s.node):
			s.node.queue_free()
	_stuck = []
	_worn = []
	for key in _own:
		if is_instance_valid(_own[key]):
			_own[key].queue_free()
	_own = {}
	_yard = {}

## Daqui a `seconds` do combate (com o mundo parado o tempo não conta).
func later(seconds: float, call: Callable) -> void:
	_wait.append([seconds, call])

func tick(dt: float) -> void:
	for k in range(_wait.size() - 1, -1, -1):
		if k >= _wait.size():
			continue
		_wait[k][0] -= dt
		if _wait[k][0] <= 0.0:
			var call: Callable = _wait[k][1]
			_wait.remove_at(k)
			call.call()

## Depois de os corpos estarem desenhados: o que vai nas mãos ou colado a alguém fica onde deve nesta mesma imagem.
func carry(dt: float) -> void:
	for g in _held.duplicate():
		_carry(g, dt)
	for s in _stuck.duplicate():
		if not is_instance_valid(s.node) or not is_instance_valid(s.on) or not s.on.visible or s.on.broken:
			if is_instance_valid(s.node):
				s.node.queue_free()
			_stuck.erase(s)
		elif not s.loose:
			s.node.global_position = s.on.chest() + Basis(Vector3.UP, s.on.yaw) * s.at
	for w in _worn.duplicate():
		# Um assistente também usa os seus golpes durante o combo da equipa.
		if is_instance_valid(w.f) and w.f.visible and not w.f.broken and w.f.blows == w.n and (w.f.state == "ataque" or (w.f.state == "apoio" and w.f.power == "")):
			w.step.call(w.f.clip_t, dt)
			continue
		_worn.erase(w)
		for node in w.nodes:
			if is_instance_valid(node) and not _worn.any(func(o): return node in o.nodes):
				node.visible = false
	var about: Array = [game.leader(0), game.leader(1)]
	for f in _yard:                          # quem saiu do ringue leva as suas consigo
		if f not in about:
			about.append(f)
	for f in about:
		if not is_instance_valid(f):
			continue
		match String(f.kit.escola):
			"iman": _magnet(f, dt)
			"astros": _astros(f, dt)

## O objeto de `f` chamado `what`: faz-se uma vez, esconde-se no fim do golpe e volta a usar-se.
func own(f, what: String, maker: Callable) -> Node3D:
	var key := "%d %s" % [f.id, what]
	if not _own.has(key) or not is_instance_valid(_own[key]):
		_own[key] = maker.call()
	_own[key].visible = true
	return _own[key]

## Enquanto este golpe de `f` durar, `step(segundo do gesto, dt)` põe `nodes` no sítio, já com o corpo desenhado.
func wear(f, nodes: Array, step: Callable) -> void:
	_worn.append({"f": f, "n": f.blows, "nodes": nodes, "step": step})

## Trocou de sítio: o que ele tinha colado fica para trás, e quem o segurava fica de mãos vazias.
func slipped(f) -> void:
	let_go(null, f)
	for s in _stuck:
		if s.on == f:
			s.loose = true

## Chama uma função deste módulo pelo nome que vem no golpe.
func act(what: String, args: Array) -> void:
	var name_ := "_" + what
	if has_method(name_):
		callv(name_, args)
	elif not game.forms.act(what, args):
		push_error("LUTA: não há a arte '%s'" % what)

func knows(what: String) -> bool:
	return has_method("_" + what) or game.forms.knows(what)

func tones(f) -> Array:
	return Steel.ramp(f.skin, f.shot)

func ground(at: Vector3) -> Vector3:
	return game.map.near(at * Vector3(1, 0, 1)) * Vector3(1, 0, 1)

# ---- agarrar: quem é agarrado vai para onde as mãos do outro forem, até ele o largar com o `fim`

func holding(att) -> Dictionary:
	for g in _held:
		if g.att == att:
			return g
	return {}

func held(vic) -> bool:
	return _held.any(func(g): return g.vic == vic)

func grab(att, vic, h: Dictionary) -> void:
	vic.seize("voa")
	vic.hurt_age = 0.0
	_held.append({"att": att, "vic": vic, "h": h, "t": 0.0, "as": String(h.get("segura", "ergue")), "from": vic.position, "high": att.position.y, "tail": 0.0})
	game.sound.at("crava", vic.chest(), 0.7, 1.2)
	game.eye.pop(-4.0)

## O rival fica livre sem levar o fim: quem o segurava levou um golpe, ou ele trocou.
func let_go(att, vic = null) -> void:
	for g in _held.duplicate():
		if (att != null and g.att == att) or (vic != null and g.vic == vic):
			_held.erase(g)
			if is_instance_valid(g.vic) and g.vic.state == "preso" and is_instance_valid(g.att):
				g.vic.hang = 0.7
				g.vic.take_hit("ar", (g.vic.position - g.att.position).normalized() * 3.0 * Vector3(1, 0, 1), 0.4)

## O `fim`: larga-o e bate.
func finish(att) -> String:
	var g := holding(att)
	if g.is_empty():
		return "nada"
	_held.erase(g)
	var vic = g.vic
	if vic.state != "preso":
		return "nada"
	vic.hang = 0.7
	vic.enter("voa")
	vic.play("voa", 1.0, 0.04)
	if vic.position.y < -0.1:
		# Estava enterrado: sai do chão com um estalo.
		game.props.crack(ground(vic.position), 0.9, 1.6)
		game.fx.debris(ground(vic.position), game.map.rubble(), 12, 7.0, 0.13, 0.8)
	vic.position = game.map.near(vic.position) + Vector3(0, maxf(vic.position.y, 0.05), 0)
	var last: Dictionary = {"tom": att.shot, "forte": true}
	last.merge(g.h.fim, true)
	var got: String = game.strike(att, vic, last)
	if last.has("arte"):
		act(last.arte, [att, vic, att.ahead(), got, last, 0])
	return got

func _carry(g: Dictionary, dt: float) -> void:
	var att = g.att
	var vic = g.vic
	if not is_instance_valid(att) or not is_instance_valid(vic):
		_held.erase(g)
		return
	if att.state != "ataque" or not att.hit.has("agarra") or vic.state != "preso" or game.phase != "luta":
		let_go(att)
		return
	g.t += dt
	var hand_r: Vector3 = att.limb_ends("r")[1]
	var hand_l: Vector3 = att.limb_ends("l")[1]
	var hands := (hand_r + hand_l) * 0.5
	var mid := Vector3(0, 0.95 * vic.big, 0)
	var soon := smoothstep(0.0, 0.10, g.t)          # chega às mãos sem saltar
	var spot := hands
	match String(g.as):
		"ergue":
			# Deitado por cima da cabeça dele, atravessado; ao descer, bate de costas.
			var up: float = smoothstep(0.9, 1.9, hands.y - att.position.y)
			vic.yaw = lerp_angle(vic.yaw, att.yaw + PI * 0.5, minf(dt * 14.0, 1.0))
			vic.hang = lerpf(0.9, 1.52, up)
			spot = hands + Vector3(0, 0.20 * up, 0) + (att.ahead() as Vector3) * 0.16 * (1.0 - up)
		"roda":
			# Pelos pés: o corpo estica para fora com a força da volta.
			var out: Vector3 = (hands - att.chest()) * Vector3(1, 0, 1)
			out = out.normalized() if out.length() > 0.05 else att.ahead()
			vic.yaw = atan2(out.x, out.z)
			vic.hang = lerpf(0.8, 1.50, smoothstep(0.10, 0.30, g.t))
			spot = hands + out * 0.86 * vic.big + Vector3(0, 0.10, 0)
			g.tail -= dt
			if g.tail <= 0.0:
				g.tail = 0.07
				game.fx.smoke(att.position + out * 1.9 + Vector3(0, 0.15, 0), Color("e6dfd2"), 3, 0.5, 0.6, 0.45, 0.3)
				if int(g.t / 0.07) % 4 == 0:
					game.sound.at("gira_forte", att.chest(), 0.9, 0.85 + g.t * 0.35)
		"pilao":
			# De cabeça para baixo, os dois a cair.
			var k := clampf(g.t / 0.74, 0.0, 1.0)
			var high: float = g.high
			var arc := high + 1.5 * sin(minf(k / 0.42, 1.0) * PI * 0.5) if k < 0.42 else lerpf(high + 1.5, 0.0, pow((k - 0.42) / 0.58, 1.8))
			att.position.y = maxf(arc, 0.0)
			att.vel = Vector3.ZERO
			att.floaty = 0.1
			vic.yaw = lerp_angle(vic.yaw, att.yaw, minf(dt * 16.0, 1.0))
			vic.hang = lerpf(0.9, PI, smoothstep(0.05, 0.30, g.t))
			spot = att.position + Vector3(0, 0.92 * vic.big, 0) + (att.ahead() as Vector3) * 0.52
		"touro":
			# Leva-o ao ombro a correr até o esmagar.
			var way: Vector3 = att.ahead()
			if att.clip_t < att.hit.agarra - 0.06:
				att.vel = way * 15.0
			vic.yaw = atan2(way.x, way.z)
			vic.hang = 1.15
			spot = att.chest() + way * 0.62 + Vector3(0, -0.05, 0)
			g.tail -= dt
			if g.tail <= 0.0:
				g.tail = 0.05
				game.fx.smoke(att.position + Vector3(0, 0.2, 0), Color("e6dfd2"), 3, 0.7, 0.7, 0.5, 0.4)
				game.quake(att.position, 0.12)
		"aperta":
			# A chave fecha-se nele e roda-o como um parafuso, cada vez mais enterrado no chão.
			var front: Vector3 = att.position + (att.ahead() as Vector3) * 1.42
			vic.yaw = wrapf(vic.yaw + dt * 17.0, -PI, PI)
			vic.hang = 0.0
			vic.position = (g.from as Vector3).lerp(Vector3(front.x, lerpf(0.30, -0.66, smoothstep(0.08, 0.50, g.t)), front.z), soon)
			vic.vel = Vector3.ZERO
			g.tail -= dt
			if g.tail <= 0.0:
				g.tail = 0.11
				var hole := ground(vic.position)
				game.fx.sparks(vic.chest(), Color("ffc070"), 6, 7.0, 0.06, 0.3, Vector3.UP, 70.0, -10.0)
				game.fx.smoke(hole + Vector3(0, 0.12, 0), Color("e6dfd2"), 5, 0.7, 0.6, 0.6, 0.4)
				game.sound.at("servo", vic.chest(), 1.2, 0.8 + g.t)
				game.sound.at("placa", vic.chest(), 0.7, 0.85 + g.t * 0.8)
				game.quake(hole, 0.14)
			return
	var want := spot - mid
	want.y = maxf(want.y, 0.24 - 0.95 * vic.big if absf(vic.hang) > 1.2 else 0.0)
	var flat := Vector2(want.x, want.z).limit_length(game.map.radius - 0.2)
	want = Vector3(flat.x, want.y, flat.y)
	vic.position = (g.from as Vector3).lerp(want, soon) if soon < 1.0 else want
	vic.vel = Vector3.ZERO

# ---- o que alguns golpes têm em comum

## Para onde aponta quem dispara à queima-roupa: a boca da arma pode já estar encostada (ou passar) ao peito dele.
func _to(att, vic, way: Vector3) -> Vector3:
	var gap: Vector3 = vic.chest() - att.mouth()
	return (way * maxf(gap.dot(way), 0.8) + Vector3(0, clampf(gap.y, -1.6, 0.8), 0)).normalized()

## A boca de fogo: clarão, invólucro (se o houver) e fumo.
func _blast(att, way: Vector3, much: float, shells := false) -> Vector3:
	var from: Vector3 = att.mouth()
	game.fx.muzzle(from, way, att.shot, 0.06, int(6 * much), 0.9 * much)
	if shells:
		game.props.shell_out(from - way * 0.35, way)
	return from

func _push_back(att, way: Vector3, much: float) -> void:
	att.jolt(-way * much, 0.0)

# ================================================================ BIT

## O canhão encostado: a descarga atravessa-o e sai pelas costas.
func _cano(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var aim := _to(att, vic, way)
	var from := _blast(att, aim, 1.4)
	var to: Vector3 = from + aim * (2.6 if got != "" else 4.2)
	game.grand.ray(from, to, tones(att), 0.34, 0.20, 0.6)
	game.look.ring(from, 0.12, 0.95, 0.07, att.shot, 0.22)
	game.fx.sparks(from + aim * 0.4, att.shot, 16, 12.0, 0.08, 0.32, aim, 34.0, -4.0)
	game.sound.at("canhao", from, 0.85, 1.25)
	game.quake(from, 0.22)
	_push_back(att, aim * Vector3(1, 0, 1), 5.0)

## Puxa a carga para a boca do canhão enquanto se firma.
func _carga(att, h: Dictionary, seconds: float) -> void:
	game.sound.at("carrega", att.chest(), 1.0, 1.3)
	game.grand.omen(func() -> Vector3: return att.mouth(), att.shot, 0.42, seconds)
	var t := tones(att)
	for k in 4:
		later(seconds * (0.12 + 0.2 * k), func() -> void:
			if att.state == "ataque" and att.hit == h:
				var at: Vector3 = att.mouth()
				var out := Vector3(randf_range(-1, 1), randf_range(-0.3, 1), randf_range(-1, 1)).normalized() * 1.3
				game.look.bolts.stroke([at + out, at], 0.05, t[1], 0.14, 0.12))

func _mega(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var aim := _to(att, vic, way) if got != "" else way
	var from := _blast(att, aim, 2.4)
	var to: Vector3 = from + aim * 6.4
	game.grand.ray(from, to, tones(att), 0.62, 0.40, 0.9)
	for k in 3:
		game.look.ring(from + aim * (0.5 + 1.1 * k), 0.25, 1.25 - 0.22 * k, 0.08, att.shot, 0.28 + 0.05 * k)
	game.sound.at("feixe", from, 1.0, 1.25)
	game.sound.at("canhao", from, 0.8, 1.1)
	game.quake(from, 0.55)
	game.fx.smoke(att.position + Vector3(0, 0.12, 0) - aim * 0.4, Color("e6dfd2"), 10, 1.1, 0.8, 0.6, 0.3)

## O gancho para cima sobe com o cotovelo a deitar fogo.
func _foguete(att, _vic, _way: Vector3, _got: String, h: Dictionary, _n: int) -> void:
	game.sound.at("solta", att.chest(), 0.7, 1.4)
	for k in 7:
		later(0.018 * k, func() -> void:
			if att.state == "ataque" and att.hit == h:
				var elbow: Vector3 = att.limb_ends("r")[0]
				game.fx.fire(elbow, Color("ffb04a"), 3, 0.5, 0.22)
				game.fx.sparks(elbow, att.shot, 4, 7.0, 0.07, 0.25, Vector3.DOWN, 26.0, -6.0))

## Dispara para baixo, a direito: a explosão levanta-o.
func _bomba(att, vic, way: Vector3, got: String, h: Dictionary, n: int) -> void:
	_cano(att, vic, way, got, h, n)
	var at := ground(vic.position if got != "" else att.position + way * 1.2)
	game.look.explosion(at, 1.5, att.shot, false)
	game.props.crack(at, 0.85, 1.8)
	game.sound.at("explode", at, 0.9, 1.1)
	if att.position.y < 0.4:
		att.vel.y = 6.5
		att.position.y = maxf(att.position.y, 0.05)

# ================================================================ SALVO

## Uma bala da rajada: clarão, invólucro e o risco até ao rival.
func _rajada(att, vic, way: Vector3, _got: String, _h: Dictionary, n: int) -> void:
	var goal: Vector3 = vic.chest() + Vector3(randf_range(-0.25, 0.25), randf_range(-0.35, 0.3), randf_range(-0.25, 0.25))
	var aim: Vector3 = (goal - att.mouth()).normalized() if att.far() < 6.0 else way
	aim = aim.lerp(att.ahead(), 0.25).normalized()
	var from := _blast(att, aim, 0.7, true)
	game.look.bolts.stroke([from, from + aim * 3.6], 0.045, att.shot.lightened(0.3), 0.06, 0.0)
	game.sound.at("metralha", from, 0.85, randf_range(0.94, 1.08))
	if n % 2 == 0:
		game.fx.sparks(goal, Color("ffe2a0"), 5, 8.0, 0.06, 0.25, -aim, 60.0, -10.0)
	_push_back(att, aim * Vector3(1, 0, 1), 0.9)

## Cola-lhe a granada ao peito e vira-lhe as costas.
func _granada(att, vic, way: Vector3, got: String, h: Dictionary, _n: int) -> void:
	if got != "acerta":
		return
	var node: MeshInstance3D = game.props.put("celula", att, 0.95)
	_stuck.append({"node": node, "on": vic, "by": att, "loose": false, "at": Basis(Vector3.UP, vic.yaw).inverse() * (-way * 0.34) + Vector3(0, 0.05, 0)})
	game.sound.at("poe_placa", vic.chest(), 1.0, 1.4)
	var wait := float(h.fim.espera)
	for k in 4:
		later(wait * (0.15 + 0.22 * k), func() -> void:
			if is_instance_valid(node):
				game.sound.at("capsula", node.global_position, 1.0, 1.5 + 0.18 * k)
				game.fx.glow(node.global_position, Color("ff4a3a"), 0.5, 0.10))
	later(wait + 0.02, func() -> void:
		if is_instance_valid(node):
			node.queue_free())

## Rebenta onde o rival estiver.
func _estoira(att, vic, _way: Vector3, _got: String, h: Dictionary, n: int) -> void:
	var spot: Vector3 = vic.position
	for s in _stuck:
		if s.by == att and is_instance_valid(s.node):
			spot = s.node.global_position - Vector3(0, 1.1, 0)
	if h.get("prepara", "") != "obuses" and h.has("raio"):
		spot = att.aim
	elif h.has("raio"):
		spot = att.aim + Vector3([0.0, 0.8, -0.6][n % 3], 0, [0.0, -0.5, 0.7][n % 3])
	var big: bool = n == int(h.get("vezes", 1)) - 1
	var at := spot if spot.y > 0.8 else ground(spot)
	game.look.explosion(at, 1.9 if big else 1.4, Color("ff9a4a"), big)
	game.fx.fire(at + Vector3(0, 0.4, 0), Color("ff9a4a"), 8, 0.9, 0.5)
	game.fx.smoke(at + Vector3(0, 0.5, 0), Color("6b6560"), 8, 1.4, 0.9, 0.9, 0.5)
	if big and at.y < 0.1:
		game.props.crack(at, 1.05, 2.0)
	if h.has("madeira"):        # as aduelas do barril pelo ar
		game.fx.debris(at + Vector3(0, 0.5, 0), [Color("a0693a"), Color("7f5230"), Color("3d434d")], 16, 9.0, 0.20, 1.1)
	game.sound.at("explode_grande" if big else "explode", at, 0.9, randf_range(0.95, 1.1))
	game.quake(at, 0.5 if big else 0.3)

## Os três obuses que ele pediu caem do céu, um atrás do outro.
func _obuses(att, h: Dictionary, seconds: float) -> void:
	var vic = att.foe()
	var blow: int = att.blows
	att.aim = vic.position * Vector3(1, 0, 1)
	game.sound.at("servo", att.chest(), 1.0, 1.5)
	game.look.mark(ground(att.aim), 3.4, Light.Mark.SEAL, Color("ff6a3a"), seconds + 0.5)
	for n in int(h.vezes):
		var when: float = seconds + float(h.cada) * n / maxf(att.rate, 0.1)
		var fall := 0.20
		later(maxf(when - fall, 0.0), func() -> void:
			if game.phase != "luta" or not is_instance_valid(att) or att.blows != blow or att.hit.get("prepara", "") != "obuses":
				return
			if n == 0:
				att.aim = vic.position * Vector3(1, 0, 1)
			var to: Vector3 = att.aim + Vector3([0.0, 0.8, -0.6][n % 3], 0.2, [0.0, -0.5, 0.7][n % 3])
			var from := to + Vector3(1.4 * (att.id % 2 * 2 - 1), 9.0, 1.0)
			var shell: MeshInstance3D = game.props.put("morteiro", att, 1.5)
			game.sound.at("missil", to, 0.6, 1.3)
			game.props.run(shell, fall, func(node: Node3D, k: float, _d: float) -> void:
				if game.phase != "luta" or not is_instance_valid(att) or att.blows != blow or att.state != "ataque":
					node.queue_free()
					return
				node.transform = Transform3D(Props.facing(to - from, k * 5.0, 1.5), from.lerp(to, k))))

## A mina à frente da bota.
func _mina(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var at := ground(vic.position if got != "" else att.position + way * 1.7)
	game.look.explosion(at, 1.6, Color("ffb04a"), false)
	game.grand.column(at, 0.26, 2.3, [Color("fff4d0"), Color("ffc65a"), Color("ff7a2a"), Color("7a2a10")], 0.45)
	game.props.crack(at, 0.95, 2.0)
	game.fx.debris(at + Vector3(0, 0.2, 0), [Color("8a6a4a"), Color("5a4a3a")], 12, 8.0, 0.14, 0.9)
	game.sound.at("explode", at, 1.0, 0.95)
	game.quake(at, 0.5)

# ================================================================ BIGORNA

## O chão abre onde ele o deitou.
func _racha(att, vic, way: Vector3, got: String, h: Dictionary, _n: int) -> void:
	var at := ground(vic.position if got in ["acerta", "defende", "quebra"] else att.position + way * 1.5)
	game.props.crack(at, 1.35, 2.4)
	var side := way.cross(Vector3.UP)
	game.grand.rocks(at, [way, side, -side, (way + side).normalized(), (way - side).normalized()], 2.0, tones(att), {"vida": 0.95, "tamanho": 0.55, "pedra": game.map.rubble(), "corre": 0.07})
	game.fx.smoke(at + Vector3(0, 0.2, 0), Color("e6dfd2"), 14, 2.0, 1.0, 0.8, 0.4)
	game.sound.at("abalo", at, 1.0, 1.05)
	game.quake(at, 0.8 if h.get("tipo", "") == "cai" else 0.5)

# ================================================================ GANCHO

const ANCHOR := 0.70

## A âncora na ponta da corrente, a rodar à volta dele ou por cima da cabeça. fio: [caminho, de, até, começa, acaba, raio, altura]
func _corrente(att, h: Dictionary, _seconds: float) -> void:
	var chain := own(att, "corrente", func() -> Node3D: return game.props.cord("elo", 6.0))
	var anchor := own(att, "ancora", func() -> Node3D: return game.props.put("ancora", att, ANCHOR))
	var fio: Array = h.fio
	var from := float(fio[1])
	var to := float(fio[2])
	var starts := float(fio[3])
	var ends := float(fio[4])
	var whirls := absf(to - from) > 6.3
	var now := {"room": clampf(att.far(), 1.5, float(fio[5])), "turns": 0}
	game.sound.at("corrente", att.chest(), 0.8, randf_range(1.0, 1.15))
	wear(att, [chain, anchor], func(t: float, dt: float) -> void:
		var k := clampf((t - starts) / (ends - starts), 0.0, 1.0)
		var a := lerpf(from, to, k if whirls else smoothstep(0.0, 1.0, k))
		var ahead: Vector3 = att.ahead()
		var out := ahead.rotated(Vector3.UP, a) if fio[0] == "roda" else ahead * cos(a) + Vector3.UP * sin(a)
		now.room = lerpf(now.room, clampf(att.far(), 1.5, float(fio[5])), minf(dt * 20.0, 1.0))
		var far: float = lerpf(0.75, now.room - 0.32, smoothstep(0.0, 0.42, k)) * (1.0 - 0.5 * smoothstep(ends, ends + 0.16, t))
		var at: Vector3 = att.chest() + Vector3(0, float(fio[6]), 0) + out * far
		at.y = maxf(at.y, 0.24)
		var hand: Vector3 = att.limb_ends("r")[1]
		var pull := (at - hand).normalized()
		anchor.global_transform = Transform3D(Props.facing(pull, a * 0.4, ANCHOR), at)
		game.props.stretch(chain, hand, at - pull * 0.80 * ANCHOR, 0.05, 0.015, t)
		if k > 0.0 and k < 1.0:
			att._trail.add(at - pull * 0.30, at + pull * 0.46)
			if at.y < 0.3 and randf() < 0.6:
				game.fx.sparks(at * Vector3(1, 0, 1) + Vector3(0, 0.06, 0), Color("ffc070"), 3, 6.0, 0.06, 0.25, Vector3.UP, 50.0, -10.0)
			if whirls and int(a / TAU + 2.0) != now.turns:
				now.turns = int(a / TAU + 2.0)
				game.sound.at("gira_forte", att.chest(), 0.8, 0.95 + 0.08 * now.turns))

## O arpéu sai da mão esquerda, crava-se nele e volta a puxá-lo.
func _arpao(att, h: Dictionary, _seconds: float) -> void:
	var line := own(att, "corda", func() -> Node3D: return game.props.cord("corda", 9.0))
	var hook := own(att, "arpeu", func() -> Node3D: return game.props.put("arpeu", att, 1.05))
	var vic = att.foe()
	var lands: float = att.hit_at()
	game.sound.at("arpeu", att.chest(), 1.0, 1.1)
	wear(att, [line, hook], func(t: float, _dt: float) -> void:
		if att.foe() != vic:
			line.visible = false
			hook.visible = false
			return
		var hand: Vector3 = att.limb_ends("l")[1]
		var goal: Vector3 = vic.chest()
		if hand.distance_to(goal) > float(h.alcance) + 0.6:
			goal = hand + (goal - hand).normalized() * float(h.alcance)
		var out := smoothstep(lands * 0.35, lands, t)
		var at := hand.lerp(goal, out)
		var loose_ := 0.0
		if t > lands + 0.02:
			if att.connected:
				at = vic.chest() - (vic.chest() - hand).normalized() * 0.28
			else:
				at = hand.lerp(goal, 1.0 - smoothstep(lands, lands + 0.22, t))
				loose_ = 0.12
		var way := at - hand
		hook.visible = way.length() > 0.25
		line.visible = hook.visible
		if hook.visible:
			hook.global_transform = Transform3D(Props.facing(way, t * 16.0 if out < 1.0 else 0.0, 1.05), at)
			game.props.stretch(line, hand, at - way.normalized() * 0.38, loose_, 0.10 * (1.0 - out), t))

## O tiro à queima-roupa: a bala de canhão leva-o com ela.
func _canhonada(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var aim := _to(att, vic, way) if got != "" else way
	var from := _blast(att, aim, 2.6)
	var ball: MeshInstance3D = game.props.put("bola", att, 1.6)
	var to: Vector3 = from + aim * 8.5
	game.props.run(ball, 0.32, func(node: Node3D, k: float, _d: float) -> void:
		node.position = from.lerp(to, k) + Vector3(0, -1.3 * k * k, 0)
		node.rotation = Vector3(k * 9.0, 0, 0))
	for k in 2:
		game.look.ring(from + aim * (0.35 + 0.75 * k), 0.2, 1.35 - 0.3 * k, 0.09, Color("ffcf8a"), 0.26)
	game.fx.fire(from + aim * 0.5, Color("ffb04a"), 12, 1.0, 0.4)
	game.fx.smoke(from + aim * 0.7, Color("efe8da"), 18, 1.7, 1.1, 1.0, 0.5)
	game.sound.at("canhao", from, 1.0, 0.86)
	game.quake(from, 0.6)

## A âncora crava-se no chão.
func _crava(att, vic, way: Vector3, got: String, h: Dictionary, n: int) -> void:
	_racha(att, vic, way, got, h, n)
	game.sound.at("ancora", att.position + way * 2.0, 0.85, 1.12)

## O barril de pólvora, com o rastilho aceso: da mão dele até ao sítio onde o rival está.
func _barril(att, h: Dictionary, seconds: float) -> void:
	var vic = att.foe()
	var keg: MeshInstance3D = game.props.put("barril", att, 0.62)
	var n: int = att.blows
	var throw := 0.40
	var now := {"from": Vector3.ZERO, "gone": false}
	att.aim = vic.position * Vector3(1, 0, 1)
	game.sound.at("barril", att.chest(), 0.8, 1.15)
	game.props.run(keg, seconds, func(node: Node3D, k: float, _d: float) -> void:
		if not is_instance_valid(att) or att.state != "ataque" or att.blows != n:
			node.visible = false
			return
		var hand: Vector3 = att.limb_ends("l")[1]
		if k < throw:
			node.transform = Transform3D(Basis.from_euler(Vector3(0.4, att.yaw, 0.3)).scaled(Vector3.ONE * 0.62), hand + Vector3(0, 0.34, 0))
			var room: Vector3 = (vic.position - att.position) * Vector3(1, 0, 1)
			att.aim = att.position * Vector3(1, 0, 1) + room.limit_length(float(h.alcance))
			now.from = node.position
			return
		if not now.gone:
			now.gone = true
			game.sound.at("gira_forte", hand, 0.8, 0.8)
		var x := (k - throw) / (1.0 - throw)
		var at: Vector3 = (now.from as Vector3).lerp(att.aim + Vector3(0, 0.55, 0), x) + Vector3(0, 1.5 * x * (1.0 - x) * 2.0, 0)
		node.transform = Transform3D(Basis.from_euler(Vector3(x * 9.0, att.yaw, 0.3)).scaled(Vector3.ONE * 0.62), at)
		game.fx.sparks(at + Vector3(0, 0.35, 0), Color("ffd070"), 2, 3.0, 0.06, 0.25, Vector3.UP, 60.0, -4.0))

## À abordagem: vem pendurado num cabo que desce do nada.
func _abordagem(att, _h: Dictionary, _seconds: float) -> void:
	var line := own(att, "cabo", func() -> Node3D: return game.props.cord("corda", 13.0))
	var top: Vector3 = att.position + (att.ahead() as Vector3) * 2.6 + Vector3(0, 8.6, 0)
	game.sound.at("corda", att.chest(), 1.0, 1.1)
	wear(att, [line], func(t: float, _dt: float) -> void:
		var hand: Vector3 = att.limb_ends("l")[1]
		game.props.stretch(line, top, hand + (hand - top).normalized() * 0.55, 0.0, 0.03, t))

# ================================================================ ROSCA

## A ferramenta na mão direita. mao: [objeto, tamanho, quanto se inclina para cima do braço]
func _ferramenta(att, h: Dictionary, _seconds: float) -> void:
	var what: String = h.mao[0]
	var size := float(h.mao[1])
	var tool := own(att, what, func() -> Node3D: return game.props.put(what, att, size))
	wear(att, [tool], func(_t: float, _dt: float) -> void:
		var ends: Array = att.limb_ends("r")
		var arm: Vector3 = (ends[1] - ends[0]).normalized()
		var side := arm.cross(Vector3.UP)
		side = side.normalized() if side.length() > 0.15 else (att.ahead() as Vector3).cross(Vector3.UP)
		var way := arm.rotated(side, float(h.mao[2]))
		var at: Vector3 = ends[1] - arm * 0.10 + way * 0.30 * size
		tool.global_transform = Transform3D(Props.facing(way, PI * 0.5, size), at)
		if absf(att.clip_t - att.hit_at()) < 0.16 or h.has("vezes"):
			att._trail.add(at, at + way * 0.64 * size))

## A broca no lugar da mão, sempre a rodar.
func _broca(att, _h: Dictionary, _seconds: float) -> void:
	var drill := own(att, "broca", func() -> Node3D: return game.props.put("broca", att, 1.0))
	game.sound.at("broca", att.chest(), 1.0, 1.12)
	wear(att, [drill], func(t: float, _dt: float) -> void:
		var ends: Array = att.limb_ends("r")
		var way: Vector3 = (ends[1] - ends[0]).normalized()
		var size := maxf(1.20 * smoothstep(0.0, 0.09, t), 0.05)
		drill.global_transform = Transform3D(Props.facing(way, -t * 52.0, size), (ends[0] as Vector3) + way * (0.30 + 0.48 * size)))

## A broca a comer blindagem: faíscas e aparas para trás.
func _limalha(att, vic, way: Vector3, got: String, h: Dictionary, _n: int) -> void:
	if got == "":
		return
	var at: Vector3 = vic.chest() - way * 0.3
	game.fx.sparks(at, Color("ffb45a"), 14, 11.0, 0.07, 0.35, -way + Vector3(0, 0.5, 0), 42.0, -12.0)
	game.fx.debris(at, [Color("8d96a3"), Color("565d69")], 3, 5.0, 0.07, 0.6)
	if h.has("arrasta") and got == "acerta":
		att.vel = way * float(h.arrasta)
		vic.vel = way * float(h.arrasta) + Vector3(0, vic.vel.y, 0)

## Um parafuso do tamanho de um poste sai do chão a rodar, por baixo dele.
func _parafuso(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var at := ground(vic.position if got != "" else att.position + way * 1.9)
	var bolt: MeshInstance3D = game.props.put("parafuso", att, 7.0)
	game.props.crack(at, 1.0, 1.7)
	game.fx.smoke(at + Vector3(0, 0.2, 0), Color("e6dfd2"), 10, 1.3, 0.8, 0.8, 0.6)
	game.sound.at("broca", at, 0.9, 0.8)
	game.sound.at("ferro_forte", at, 0.8, 0.85)
	game.quake(at, 0.45)
	game.props.run(bolt, 0.95, func(node: Node3D, k: float, _d: float) -> void:
		var up := 2.75 * (smoothstep(0.0, 0.13, k) - smoothstep(0.70, 1.0, k))
		node.transform = Transform3D(Props.facing(Vector3.UP, k * 24.0, 7.0), at + Vector3(0, up - 1.35, 0)))

## A porca gigante: assobia a chamá-la e ela cai-lhe em cima, com ele dentro.
func _porca(att, h: Dictionary, seconds: float) -> void:
	var vic = att.foe()
	var n: int = att.blows
	var fall := 0.15
	att.aim = vic.position * Vector3(1, 0, 1)
	game.look.mark(ground(vic.position), 2.4, Light.Mark.SEAL, att.shot, seconds + 0.3)
	later(maxf(seconds - fall, 0.0), func() -> void:
		if not is_instance_valid(att) or att.state != "ataque" or att.blows != n:
			return
		att.aim = ((vic.position - att.position) * Vector3(1, 0, 1)).limit_length(float(h.alcance)) + att.position * Vector3(1, 0, 1)
		var to: Vector3 = ground(att.aim) + Vector3(0, 0.43, 0)
		var nut: MeshInstance3D = game.props.put("porca", att, 1.85)
		game.sound.at("missil", to, 0.5, 0.8)
		game.props.run(nut, fall + 1.25, func(node: Node3D, k: float, _d: float) -> void:
			var t := k * (fall + 1.25)
			var high := 8.5 * (1.0 - t / fall) if t < fall else 0.16 * absf(sin((t - fall) * 24.0)) * exp(-(t - fall) * 7.0)
			var size := 1.85 * (1.0 - smoothstep(fall + 1.0, fall + 1.25, t))
			node.transform = Transform3D(Basis.from_euler(Vector3(0.10 * exp(-(t - fall) * 5.0) * sin(t * 30.0) if t > fall else 0.0, t * 5.0 if t < fall else fall * 5.0, 0)).scaled(Vector3.ONE * maxf(size, 0.02)), to + Vector3(0, high, 0))))

func _porca_cai(att, _vic, _way: Vector3, _got: String, _h: Dictionary, _n: int) -> void:
	var at := ground(att.aim)
	game.props.crack(at, 1.5, 2.2)
	game.look.ring(at + Vector3(0, 0.1, 0), 0.8, 3.4, 0.10, Color("e6dfd2"), 0.4)
	game.fx.smoke(at + Vector3(0, 0.2, 0), Color("e6dfd2"), 16, 2.0, 1.0, 1.0, 0.4)
	game.sound.at("bigorna", at, 0.85, 1.12)
	game.quake(at, 0.8)

# ================================================================ MAGNUS

const FIST := 0.86

## Manda nos punhos: `path(mão, segundo do gesto)` devolve [sítio, para onde aponta, quanto teima, tamanho], ou [] para a guarda.
## Mão: 1 direita, -1 esquerda; `leads` é a que deixa rasto.
func _order(att, path: Callable, leads := 0) -> void:
	if _yard.has(att):
		_yard[att].path = path
		_yard[att].n = att.blows
		_yard[att].leads = leads

## O que anda sempre com `f` enquanto ele está no ringue (`many`: o nome de cada peça): aparece com ele e desaparece com ele.
func _company(f, dt: float, many: Array) -> Dictionary:
	var here: bool = not f.broken and f == game.leader(f.team) and f.state not in ["fora", "ult", "sai"] and f.robot != null and f.robot.visible
	if not _yard.has(f):
		if not here:
			return {}
		var at := {}
		for k in many:
			at[k] = f.chest()
		_yard[f] = {"path": Callable(), "n": -1, "leads": 0, "on": 0.0, "at": at, "age": randf() * 9.0}
	var y: Dictionary = _yard[f]
	y.on = move_toward(y.on, 1.0 if here else 0.0, dt * (3.6 if here else 7.0))
	y.age += dt
	return y

## Os dois punhos de sucata andam à volta do MAGNUS, seguem o que ele faz com as mãos e caem com ele.
func _magnet(f, dt: float) -> void:
	var y := _company(f, dt, [1, -1])
	if y.is_empty():
		return
	var way: Vector3 = f.ahead()
	var right := way.cross(Vector3.UP)
	for s in [1, -1]:
		var fist := own(f, "punho_d" if s == 1 else "punho_e", func() -> Node3D: return game.props.put("punho_d" if s == 1 else "punho_e", f, FIST))
		fist.visible = y.on > 0.02
		if not fist.visible:
			y.at[s] = f.chest()
			continue
		var want: Vector3 = f.chest() + right * s * 1.06 + way * 0.18 + Vector3(0, 0.10 + 0.07 * sin(y.age * 2.3 + s), 0)
		var aim := way
		var firm := 11.0
		var size := FIST
		match String(f.state):
			"guarda":
				want = f.chest() + way * 0.86 + right * s * 0.36 + Vector3(0, 0.05, 0)
				firm = 24.0
			"atingido", "voa", "levanta":
				want = f.chest() + right * s * 0.95 - way * 0.35 - Vector3(0, 0.45, 0)
				aim = (way - Vector3(0, 0.7, 0)).normalized()
				firm = 7.0
			"chao":
				want = f.position + right * s * 1.05 + Vector3(0, 0.26, 0)
				aim = (way - Vector3(0, 0.2, 0)).normalized()
				firm = 9.0
			"energia":
				want = f.chest() + right.rotated(Vector3.UP, y.age * 7.0) * s * 1.15 + Vector3(0, 0.2, 0)
			"ataque":
				if y.n == f.blows and y.path.is_valid():
					var told: Array = y.path.call(s, f.clip_t)
					if not told.is_empty():
						want = told[0]
						aim = told[1]
						firm = told[2]
						size = FIST * (told[3] if told.size() > 3 else 1.0)
		var was: Vector3 = y.at[s]
		y.at[s] = want if firm >= 150.0 else was.lerp(want, 1.0 - exp(-dt * firm))
		var at: Vector3 = y.at[s]
		at.y = maxf(at.y, 0.30)
		var turn: Basis = Props.facing(aim, 0.0, 1.0)
		if firm < 60.0:
			turn = fist.global_transform.basis.orthonormalized().slerp(turn, 1.0 - exp(-dt * 16.0))
		fist.global_transform = Transform3D(turn.scaled(Vector3.ONE * maxf(size * smoothstep(0.0, 1.0, y.on), 0.02)), at)
		if s == y.leads and y.n == f.blows and firm >= 60.0 and at.distance_to(was) > 0.12:
			var tall := aim.cross(right).normalized() if absf(aim.dot(right)) < 0.9 else Vector3.UP
			f._trail.add(at - tall * 0.30, at + tall * 0.30)

## O sítio do golpe: no peito do rival, ou no ar se ele estiver longe de mais.
func _goal(att, h: Dictionary) -> Vector3:
	var vic = att.foe()
	var to: Vector3 = vic.chest() - att.chest()
	return att.chest() + to.limit_length(float(h.alcance) + 0.4)

## As versões aéreas dos punhos e da lua atingem o peito. O choque no chão fica
## a cargo da aterragem. A peça solta-se do rival assim que o golpe entra.
func _air_slam(att, h: Dictionary, moon: bool) -> void:
	var lands: float = att.hit_at()
	var start := lands - (0.09 if moon else 0.07)
	var contact := {}
	_order(att, func(k: int, t: float) -> Array:
		if (moon and k != 2) or t > lands + 0.07:
			return []
		var target: Vector3 = contact.at if contact.has("at") else _goal(att, h)
		if t >= lands:
			contact.at = target
		var fall := smoothstep(start, lands, t)
		if moon:
			var size := lerpf(1.0, 3.7, smoothstep(0.0, start, t))
			return [target + Vector3.UP * lerpf(2.8, 0.28, fall), 24.0 if t < start else 200.0, size]
		var side: Vector3 = att.ahead().cross(Vector3.UP) * k * 0.36
		return [target + side + Vector3.UP * lerpf(2.5, 0.12, fall), Vector3.DOWN, 30.0 if t < start else 200.0, 1.45])

func _punch(att, h: Dictionary, which: int) -> void:
	var lands: float = att.hit_at()
	var start := {"at": null}
	_order(att, func(s: int, t: float) -> Array:
		if s != which:
			return []
		var goal := _goal(att, h)
		var way: Vector3 = (goal - att.chest()).normalized()
		var right := way.cross(Vector3.UP).normalized()
		var back: Vector3 = att.chest() + right * s * 1.10 - way * 0.75 + Vector3(0, 0.25, 0)
		if t < lands - 0.065:
			return [back, way, 34.0]
		if t < lands + 0.10:
			if start.at == null:
				start.at = back
			return [(start.at as Vector3).lerp(goal - way * 0.42, clampf((t - lands + 0.065) / 0.065, 0.0, 1.0)), way, 200.0, 1.12]
		return [], which)

func _punho_d(att, h: Dictionary, _seconds: float) -> void:
	_punch(att, h, 1)

func _punho_e(att, h: Dictionary, _seconds: float) -> void:
	_punch(att, h, -1)

## Os punhos vão buscá-lo por trás enquanto o íman o puxa.
func _atrai(att, h: Dictionary, seconds: float) -> void:
	var lands: float = att.hit_at()
	var vic = att.foe()
	game.sound.at("iman", att.chest(), 1.0, 1.15)
	for k in 3:
		later(seconds * (0.3 + 0.35 * k), func() -> void:
			if att.state == "ataque" and vic.far() < float(h.alcance) + 0.8:
				game.look.ring(vic.chest(), 1.5, 0.25, 0.05, att.shot, 0.22)
				game.look.bolts.stroke([att.limb_ends("r" if k % 2 == 0 else "l")[1], vic.chest()], 0.05, tones(att)[1], 0.12, 0.16))
	_order(att, func(s: int, t: float) -> Array:
		var goal := _goal(att, h)
		var way: Vector3 = ((goal - att.chest()) * Vector3(1, 0, 1)).normalized()
		var right := way.cross(Vector3.UP)
		if t < lands:
			return [goal + right * s * lerpf(1.3, 0.55, t / lands) + way * 0.55 * smoothstep(0.4, 1.0, t / lands), way, 45.0]
		if t < lands + 0.24:
			return [vic.chest() + right * s * 0.40 + way * 0.62, -way, 90.0]
		return [])

## Um de cada lado, e fecham-se.
func _prensa(att, h: Dictionary, _seconds: float) -> void:
	var lands: float = att.hit_at()
	_order(att, func(s: int, t: float) -> Array:
		var goal := _goal(att, h)
		var way: Vector3 = ((goal - att.chest()) * Vector3(1, 0, 1)).normalized()
		var right := way.cross(Vector3.UP)
		if t < lands - 0.05:
			return [goal + right * s * 2.0, -right * s, 40.0, 1.15]
		if t < lands + 0.16:
			return [goal + right * s * lerpf(2.0, 0.58, clampf((t - lands + 0.05) / 0.05, 0.0, 1.0)), -right * s, 200.0, 1.15]
		return [])

func _ferragens(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var at: Vector3 = vic.chest() if got != "" else att.chest() + way * 2.6
	var right := way.cross(Vector3.UP)
	for s in [-1.0, 1.0]:
		game.fx.sparks(at + right * s * 0.3, Color("ffc070"), 12, 10.0, 0.08, 0.4, right * s + Vector3(0, 0.6, 0), 40.0, -11.0)
	game.look.ring(at, 0.2, 1.5, 0.07, att.shot, 0.25)
	game.fx.debris(at, [Color("8a4a2a"), Color("8d96a3")], 7, 7.0, 0.12, 0.8)
	game.quake(at, 0.35)

## Andam à roda dele, cada vez mais depressa e mais perto, até ele abrir os braços.
func _concentra(att, h: Dictionary, seconds: float) -> void:
	var lands: float = att.hit_at()
	game.sound.at("carrega", att.chest(), 0.8, 1.2)
	game.grand.omen(func() -> Vector3: return att.chest(), att.shot, 0.5, seconds)
	_order(att, func(s: int, t: float) -> Array:
		var way: Vector3 = att.ahead()
		if t < lands:
			var out := way.rotated(Vector3.UP, s * PI * 0.5 + 26.0 * t * t / lands)
			return [att.chest() + out * lerpf(1.25, 0.80, t / lands), out.cross(Vector3.UP) * -1.0, 60.0]
		if t < lands + 0.20:
			var goal := _goal(att, h)
			var right := way.cross(Vector3.UP)
			return [att.chest().lerp(goal, smoothstep(lands, lands + 0.07, t)) + right * s * 0.62, way, 160.0, 1.2]
		return [])

## O íman ao contrário: tudo o que é metal foge dele.
func _repulsa(att, _vic, way: Vector3, _got: String, _h: Dictionary, _n: int) -> void:
	var at: Vector3 = att.chest() + way * 0.5
	for k in 3:
		later(0.045 * k, func() -> void: game.look.ring(at + way * (0.3 + 0.8 * k), 0.4, 2.3 + 0.4 * k, 0.09, att.shot, 0.34))
	for k in 5:
		var bit: MeshInstance3D = game.props.scrap(k, 0.8)
		var out := (way + way.cross(Vector3.UP) * randf_range(-0.6, 0.6) + Vector3(0, randf_range(0.05, 0.6), 0)).normalized()
		game.props.toss(bit, at + out * 0.6, out * randf_range(11.0, 16.0), 1.5)
	game.look.mark(ground(at), 4.6, Light.Mark.SHOCK, att.shot, 0.45)
	for s in [-0.5, 0.0, 0.5]:
		var far := way.rotated(Vector3.UP, s) * 3.6
		game.look.bolts.stroke([at, at + far * 0.5 + Vector3(0, randf_range(-0.3, 0.5), 0), at + far], 0.07, tones(att)[1], 0.16, 0.22)
	game.sound.at("solta", at, 0.9, 1.0)
	game.sound.at("iman", at, 1.0, 0.8)
	game.quake(at, 0.55)

## O punho direito sai-lhe de baixo dos pés.
func _levita(att, h: Dictionary, seconds: float) -> void:
	var lands: float = att.hit_at()
	later(seconds, func() -> void:
		if att.state == "ataque":
			var at := ground(_goal(att, h))
			game.props.crack(at, 0.8, 1.6)
			game.look.ring(at + Vector3(0, 0.1, 0), 0.3, 1.8, 0.08, att.shot, 0.3)
			game.sound.at("iman", at, 0.8, 1.3))
	_order(att, func(s: int, t: float) -> Array:
		if s < 0:
			return []
		var goal := _goal(att, h)
		var way: Vector3 = ((goal - att.chest()) * Vector3(1, 0, 1)).normalized()
		var under := ground(goal) - way * 0.15
		if t < lands - 0.05:
			return [under - way * 0.7 + Vector3(0, 0.3, 0), (Vector3.UP + way * 0.6).normalized(), 40.0, 1.15]
		if t < lands + 0.20:
			return [under + Vector3(0, lerpf(0.3, 3.1, smoothstep(lands - 0.05, lands + 0.13, t)), 0), Vector3.UP, 200.0, 1.3]
		return [], 1)

## De mãos dadas lá em cima, e caem-lhe os dois na cabeça.
func _bloco(att, h: Dictionary, seconds: float) -> void:
	game.sound.at("iman", att.chest(), 0.9, 0.9)
	if not h.has("raio"):
		_air_slam(att, h, false)
		return
	var lands: float = att.hit_at()
	var n: int = att.blows
	var vic = att.foe()
	att.aim = vic.position * Vector3(1, 0, 1)
	later(maxf(seconds - 0.08, 0.0), func() -> void:
		if is_instance_valid(att) and att.state == "ataque" and att.blows == n:
			att.aim = ((vic.position - att.position) * Vector3(1, 0, 1)).limit_length(float(h.alcance)) + att.position * Vector3(1, 0, 1))
	_order(att, func(s: int, t: float) -> Array:
		var way: Vector3 = att.ahead()
		var right := way.cross(Vector3.UP)
		var over: Vector3 = (vic.position if t < lands - 0.08 else att.aim) * Vector3(1, 0, 1)
		var high := Vector3(0, maxf(vic.position.y, 0.0) + 3.6, 0)
		if t < lands - 0.07:
			return [over + high + right * s * 0.36, Vector3.DOWN, 30.0, 1.45]
		if t < lands + 0.22:
			return [over + right * s * 0.36 + Vector3(0, lerpf(high.y, 0.55, clampf((t - lands + 0.07) / 0.07, 0.0, 1.0)), 0), Vector3.DOWN, 200.0, 1.45]
		return [])

func _bloco_cai(att, vic, _way: Vector3, got: String, h: Dictionary, _n: int) -> void:
	if not h.has("raio") and (got == "" or vic.position.y > 0.2):
		if got != "":
			game.fx.sparks(vic.chest(), att.shot, 12, 8.0, 0.08, 0.32, Vector3.DOWN, 65.0, -8.0)
			game.look.ring(vic.chest(), 0.25, 1.6, 0.08, att.shot, 0.22)
			game.sound.at("bigorna", vic.chest(), 0.8, 1.0)
		return
	var at := ground(att.aim if h.has("raio") or got == "" else vic.position)
	game.props.crack(at, 1.45, 2.3)
	for k in 5:
		var bit: MeshInstance3D = game.props.scrap(k, 0.7)
		var out := Vector3.RIGHT.rotated(Vector3.UP, k * TAU / 5.0 + 0.4)
		game.props.toss(bit, at + out * 0.5 + Vector3(0, 0.6, 0), out * 5.0 + Vector3(0, randf_range(5.0, 8.0), 0), 1.6)
	game.fx.smoke(at + Vector3(0, 0.2, 0), Color("e6dfd2"), 14, 1.9, 1.0, 0.9, 0.4)
	game.look.ring(at + Vector3(0, 0.1, 0), 0.6, 3.2, 0.10, att.shot, 0.4)
	game.sound.at("bigorna", at, 0.8, 1.0)
	game.quake(at, 0.8)

## O anel: punhos e sucata à roda dele, a abrir.
func _anel(att, h: Dictionary, _seconds: float) -> void:
	var lands: float = att.hit_at()
	var last: float = lands + float(h.cada) * (int(h.vezes) - 1)
	var spin: float = TAU / 5.0 / float(h.cada)             # a cada pancada passa um deles à frente
	var bits: Array = []
	for k in 3:
		bits.append(own(att, "sucata%d" % k, func() -> Node3D: return game.props.scrap(k, 1.0)))
	var place_ := func(k: int, t: float) -> Array:
		var a := spin * (t - lands) + TAU * k / 5.0
		var out := (att.ahead() as Vector3).rotated(Vector3.UP, a)
		var far := lerpf(1.1, clampf(att.far(), 1.7, 3.0), smoothstep(0.0, lands, t))
		if t > last:
			far = lerpf(far, 3.6, smoothstep(last, last + 0.14, t))
		return [att.chest() + out * far + Vector3(0, 0.12 * sin(t * 9.0 + k * 2.0), 0), out.rotated(Vector3.UP, PI * 0.5)]
	game.sound.at("iman", att.chest(), 0.9, 1.0)
	_order(att, func(s: int, t: float) -> Array:
		if t > last + 0.12:
			return []
		var told: Array = place_.call(0 if s > 0 else 2, t)
		return [told[0], told[1], 160.0 if t > lands * 0.6 else 40.0])
	wear(att, bits, func(t: float, _dt: float) -> void:
		for k in 3:
			var told: Array = place_.call([1, 3, 4][k], t)
			var size: float = Props.SCRAP_SIZE[k] * 1.05 * smoothstep(0.0, lands, t) * (1.0 - smoothstep(last + 0.06, last + 0.22, t))
			bits[k].global_transform = Transform3D(Basis.from_euler(Vector3(t * 7.0 + k, t * 5.0, k)).scaled(Vector3.ONE * maxf(size, 0.02)), told[0]))

## De punhos à frente, como um aríete.
func _ariete(att, h: Dictionary, _seconds: float) -> void:
	var lands: float = att.hit_at()
	_order(att, func(s: int, t: float) -> Array:
		if t > lands + 0.16:
			return []
		var way: Vector3 = att.ahead()
		var right := way.cross(Vector3.UP)
		return [att.chest() + way * lerpf(0.7, 1.5, smoothstep(lands - 0.08, lands, t)) + right * s * 0.42, way, 60.0, 1.25])

# ================================================================ ÓRBITA

const MOON := 1.05

## Três luas andam sempre à roda da ÓRBITA, cada uma na sua órbita. Num golpe vão aonde `path(lua 0..2, segundo do gesto)` as mandar:
## [sítio, quanto teima, tamanho], ou [] para continuarem a girar. `leads` é a que deixa rasto (1..3).
func _astros(f, dt: float) -> void:
	var y := _company(f, dt, [0, 1, 2])
	if y.is_empty():
		return
	var way: Vector3 = f.ahead()
	var right := way.cross(Vector3.UP)
	for k in 3:
		var moon := own(f, "lua%d" % k, func() -> Node3D: return game.props.put("lua%d" % k, f, MOON))
		moon.visible = y.on > 0.02
		if not moon.visible:
			y.at[k] = f.chest()
			continue
		var a: float = y.age * (1.9 + 0.25 * k) + TAU * k / 3.0
		var want: Vector3 = f.chest() + Vector3(0, 0.12, 0) + Basis(way, [0.34, -0.42, 0.10][k]) * (right * cos(a) + way * sin(a)) * (1.02 + 0.10 * k)
		var firm := 16.0
		var size := 1.0
		match String(f.state):
			"guarda":                            # em roda à frente dela, como um escudo
				want = f.chest() + way * 0.82 + (right * cos(a * 3.0) + Vector3.UP * sin(a * 3.0)) * 0.46
				firm = 26.0
			"atingido", "voa", "levanta":
				want = f.chest() - way * 0.5 + right * (k - 1) * 0.8 - Vector3(0, 0.35, 0)
				firm = 5.0
			"chao":
				want = f.position + right.rotated(Vector3.UP, TAU * k / 3.0) * 1.2 + Vector3(0, 0.26, 0)
				firm = 6.0
			"energia":
				want = f.chest() + right.rotated(Vector3.UP, y.age * 8.0 + TAU * k / 3.0) * 1.15 + Vector3(0, 0.35 * sin(y.age * 5.0 + k * 2.0), 0)
				firm = 30.0
			"investida":                         # atrás dela, em fila, como a cauda de um cometa
				want = f.chest() - way * (0.5 + 0.55 * k) + right * 0.3 * sin(y.age * 11.0 + k * 2.1)
				firm = 20.0
			"ataque":
				if y.n == f.blows and y.path.is_valid():
					var told: Array = y.path.call(k, f.clip_t)
					if not told.is_empty():
						want = told[0]
						firm = told[1]
						size = told[2] if told.size() > 2 else 1.0
		var was: Vector3 = y.at[k]
		y.at[k] = want if firm >= 150.0 else was.lerp(want, 1.0 - exp(-dt * firm))
		y["big%d" % k] = lerpf(y.get("big%d" % k, 1.0), size, 1.0 - exp(-dt * 20.0))
		var at: Vector3 = y.at[k]
		at.y = maxf(at.y, 0.28)
		size = MOON * float(y["big%d" % k]) * smoothstep(0.0, 1.0, y.on)
		moon.global_transform = Transform3D(Basis.from_euler(Vector3(0.35 * k, y.age * (1.3 + 0.5 * k), 0.2)).scaled(Vector3.ONE * maxf(size, 0.02)), at)
		var ran := at - was
		if y.leads == k + 1 and y.n == f.blows and firm >= 60.0 and ran.length() > 0.12:
			var edge := ran.cross(game.camera.global_position - at).normalized() * 0.21 * size
			f._trail.add(at - edge, at + edge)

## Uma lua sai disparada, bate e ressalta para a órbita. `bend`: quanto a viagem dela se curva.
func _send_moon(att, h: Dictionary, which: int, bend: float) -> void:
	var lands: float = att.hit_at()
	var fly := 0.085 if bend == 0.0 else 0.11
	var side := 1.0 if which == 0 else -1.0
	var start := {"at": null}
	_order(att, func(k: int, t: float) -> Array:
		if k != which:
			return []
		var goal := _goal(att, h)
		var way: Vector3 = (goal - att.chest()).normalized()
		var right := way.cross(Vector3.UP).normalized()
		var home: Vector3 = att.chest() + right * side * 0.85 + way * 0.1 + Vector3(0, 0.30, 0)
		if t < lands - fly:
			return [home, 45.0, 1.15]
		if t < lands + 0.03:
			if start.at == null:
				start.at = home
			var x := clampf((t - lands + fly) / fly, 0.0, 1.0)
			var from: Vector3 = start.at
			var mid := from.lerp(goal, 0.55) + right * side * bend
			return [from.lerp(mid, x).lerp(mid.lerp(goal - way * 0.28, x), x), 200.0, 1.5]
		if t < lands + 0.26:
			var x := (t - lands - 0.03) / 0.23
			return [goal - way * (0.28 + 1.3 * x) + right * side * 0.9 * x + Vector3(0, 0.95 * sin(x * PI), 0), 90.0, lerpf(1.5, 1.0, x)]
		return [], which + 1)

func _lua_direita(att, h: Dictionary, _seconds: float) -> void:
	_send_moon(att, h, 0, 0.0)

func _lua_curva(att, h: Dictionary, _seconds: float) -> void:
	_send_moon(att, h, 1, 1.5)

## A lua bateu: lascas de pedra clara e pó.
func _lua_toca(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	if got == "":
		return
	var at: Vector3 = vic.chest() - way * 0.25
	game.fx.debris(at, [Color("cbc6d6"), Color("9d97b0")], 5, 6.0, 0.08, 0.7)
	game.look.ring(at, 0.1, 0.9, 0.05, att.shot, 0.18)
	game.fx.sparks(at, tones(att)[1], 8, 8.0, 0.06, 0.28, -way + Vector3(0, 0.4, 0), 60.0, -4.0)

## As três à volta dela numa roda larga: a cada pancada passa uma pelo rival.
func _rodopio_luas(att, h: Dictionary, _seconds: float) -> void:
	var lands: float = att.hit_at()
	var last: float = lands + float(h.cada) * (int(h.vezes) - 1)
	var turn: float = TAU / 3.0 / float(h.cada)
	_order(att, func(k: int, t: float) -> Array:
		if t > last + 0.18:
			return []
		var out := (att.ahead() as Vector3).rotated(Vector3.UP, TAU * k / 3.0 - turn * (t - lands))
		var far := lerpf(1.1, clampf(att.far(), 1.5, 3.1), smoothstep(0.0, lands, t))
		return [att.chest() + out * far + Vector3(0, 0.15 * sin(t * 8.0 + k * 2.0), 0), 170.0 if t > lands * 0.5 else 40.0, 1.35], 1)

## O poço: um ponto preto à frente dela, com as luas a cair para lá, e tudo o que está perto vai atrás.
func _poco(att, h: Dictionary, seconds: float) -> void:
	var lands: float = att.hit_at()
	var vic = att.foe()
	var light: Color = tones(att)[1]
	var eye := func() -> Vector3: return att.chest() + (att.ahead() as Vector3) * 1.35 + Vector3(0, 0.05, 0)
	game.sound.at("inspira", att.chest(), 1.0, 1.25)
	game.grand.omen(eye, att.shot, 0.80, seconds + 0.22)
	for k in 6:
		later(seconds * 0.2 * k, func() -> void:
			if att.state != "ataque" or att.hit != h:
				return
			var heart: Vector3 = eye.call()
			game.look.ring(heart, 1.8 - 0.16 * k, 0.12, 0.05, att.shot, 0.22)
			if att.far() < float(h.alcance) + 0.8:
				for j in 2:
					var from: Vector3 = vic.chest() + Vector3(randf_range(-0.4, 0.4), randf_range(-0.6, 0.6), randf_range(-0.4, 0.4))
					game.look.bolts.stroke([from, from.lerp(heart, 0.6) + Vector3(0, randf_range(-0.3, 0.3), 0), heart], 0.028, light, 0.13))
	_order(att, func(k: int, t: float) -> Array:
		if t > lands + 0.28:
			return []
		var way: Vector3 = att.ahead()
		var a := t * 26.0 + TAU * k / 3.0
		var out := lerpf(1.0, 0.40, smoothstep(0.0, lands, t))
		return [eye.call() + (way.cross(Vector3.UP) * cos(a) + Vector3.UP * sin(a)) * out + way * 0.14 * sin(a * 2.0), 130.0, 0.85])

## Um golpe que cai do céu segue o rival até faltarem `before` segundos; depois já não muda de sítio, e é aí que se chama `go(sítio)`.
func _lock(att, h: Dictionary, seconds: float, before: float, go := Callable()) -> void:
	var vic = att.foe()
	var n: int = att.blows
	att.aim = vic.position * Vector3(1, 0, 1)
	later(maxf(seconds - before, 0.0), func() -> void:
		if not is_instance_valid(att) or att.state != "ataque" or att.blows != n:
			return
		att.aim = ((vic.position - att.position) * Vector3(1, 0, 1)).limit_length(float(h.alcance)) + att.position * Vector3(1, 0, 1)
		if go.is_valid():
			go.call(ground(att.aim)))

## Aponta para o céu, e o céu responde: um meteoro em diagonal, a deitar fogo.
func _meteoro(att, h: Dictionary, seconds: float) -> void:
	var fall := 0.21
	var vic = att.foe()
	game.look.mark(ground(vic.position), 3.4, Light.Mark.SEAL, att.shot, seconds + 0.15)
	game.grand.glint(func() -> Vector3: return att.limb_ends("r")[1], att.shot, 0.7, 0.22)
	_lock(att, h, seconds, fall, func(at: Vector3) -> void:
		var back: Vector3 = -(att.ahead() as Vector3)
		var from := at + back * 5.4 + Vector3(0, 8.6, 0) + back.cross(Vector3.UP) * 2.0
		var rock: MeshInstance3D = game.props.put("meteoro0", null, 2.1)
		game.sound.at("meteoro", at, 0.9, 1.25)
		game.props.run(rock, fall, func(node: Node3D, k: float, _d: float) -> void:
			var here := from.lerp(at + Vector3(0, 0.5, 0), k)
			node.transform = Transform3D(Basis.from_euler(Vector3(k * 7.0, k * 4.0, 1.0)).scaled(Vector3.ONE * 2.1), here)
			game.fx.fire(here, Color("ff9a4a"), 4, 1.1, 0.35, 0.5, 1.0)
			game.fx.sparks(here, Color("ffd9a0"), 3, 6.0, 0.10, 0.35, (from - at).normalized(), 24.0, -2.0)))

func _meteoro_bate(att, _vic, _way: Vector3, _got: String, _h: Dictionary, _n: int) -> void:
	var at := ground(att.aim)
	var ways := []
	for k in 6:
		ways.append(Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 6.0 + 0.3))
	game.look.explosion(at, 2.1, Color("ff9a4a"), true)
	game.props.crack(at, 1.5, 2.3)
	game.grand.rocks(at, ways, 2.3, [Color("fff1d8"), Color("ffc27a"), Color("ff7a2a"), Color("6a3a5a")], {"vida": 1.0, "tamanho": 0.62, "pedra": game.map.rubble(), "corre": 0.06})
	game.look.ring(at + Vector3(0, 0.2, 0), 0.6, 4.0, 0.12, att.shot, 0.38)
	game.sound.at("meteoro_cai", at, 1.0)
	game.quake(at, 0.9)

## A gravidade ao contrário: as pedras do chão sobem, as luas sobem em espiral, e ele com elas.
func _sem_peso(att, h: Dictionary, seconds: float) -> void:
	var lands: float = att.hit_at()
	var vic = att.foe()
	game.look.mark(ground(vic.position), 3.6, Light.Mark.VORTEX, att.shot, seconds + 0.5)
	game.sound.at("inspira", vic.chest(), 0.9, 1.3)
	for k in 5:
		later(seconds * 0.2 * k, func() -> void:
			if att.state == "ataque" and att.hit == h:
				var at := ground(vic.position) + Vector3(randf_range(-0.9, 0.9), 0.1, randf_range(-0.9, 0.9))
				game.fx.debris(at, game.map.rubble(), 3, 4.0, 0.11, 0.9)
				game.look.bolts.stroke([at, at + Vector3(0, randf_range(1.0, 2.2), 0)], 0.022, tones(att)[1], 0.16))
	later(seconds, func() -> void:
		if att.state == "ataque" and att.hit == h:
			var at := ground(_goal(att, h))
			for k in 3:
				later(0.05 * k, func() -> void: game.look.ring(at + Vector3(0, 0.2 + 0.9 * k, 0), 1.5 - 0.2 * k, 0.5, 0.07, att.shot, 0.28)))
	_order(att, func(k: int, t: float) -> Array:
		if t > lands + 0.34:
			return []
		var goal := _goal(att, h)
		var a := t * 17.0 + TAU * k / 3.0
		var up := smoothstep(lands - 0.10, lands + 0.26, t)
		return [Vector3(goal.x, lerpf(0.35, 3.3, up) + 0.32 * k, goal.z) + Vector3(cos(a), 0, sin(a)) * lerpf(1.15, 0.75, up), 110.0, 1.2], 1)

## Uma das luas cresce lá em cima até tapar o rival, e cai.
func _lua_cai(att, h: Dictionary, seconds: float) -> void:
	game.sound.at("carrega", att.chest(), 0.8, 0.85)
	if not h.has("raio"):
		_air_slam(att, h, true)
		return
	var lands: float = att.hit_at()
	var vic = att.foe()
	var drop := 0.09
	game.look.mark(ground(vic.position), 3.4, Light.Mark.SEAL, att.shot, seconds + 0.12)
	_lock(att, h, seconds, drop)
	_order(att, func(k: int, t: float) -> Array:
		if k != 2:
			return []
		var high := maxf(vic.position.y, 0.0) + 3.9
		if t < lands - drop:
			return [vic.position * Vector3(1, 0, 1) + Vector3(0, high, 0), 24.0, lerpf(1.0, 3.7, smoothstep(0.0, lands - drop, t))]
		if t < lands + 0.30:
			return [att.aim * Vector3(1, 0, 1) + Vector3(0, lerpf(high, 0.62, clampf((t - lands + drop) / drop, 0.0, 1.0)), 0), 200.0, 3.7]
		return [])

func _lua_pisa(att, vic, way: Vector3, got: String, h: Dictionary, n: int) -> void:
	if not h.has("raio") and (got == "" or vic.position.y > 0.2):
		_lua_toca(att, vic, way, got, h, n)
		if got != "":
			game.sound.at("lua_forte", vic.chest(), 0.9, 0.9)
		return
	var at := ground(att.aim if h.has("raio") or got == "" else vic.position)
	game.props.crack(at, 1.6, 2.3)
	game.look.ring(at + Vector3(0, 0.1, 0), 0.8, 3.8, 0.11, att.shot, 0.4)
	game.look.mark(at, 5.0, Light.Mark.SHOCK, tones(att)[1], 0.5)
	game.fx.debris(at + Vector3(0, 0.3, 0), game.map.rubble(), 16, 8.0, 0.14, 0.9)
	game.fx.smoke(at + Vector3(0, 0.2, 0), PUFF, 14, 1.9, 1.0, 1.0, 0.4)
	game.sound.at("lua_forte", at, 0.9, 0.9)
	game.quake(at, 0.9)

## O anel de Saturno à roda dela: abre até ao rival, rala-o e no fim atira-o para longe.
func _saturno(att, h: Dictionary, _seconds: float) -> void:
	var lands: float = att.hit_at()
	var last: float = lands + float(h.cada) * (int(h.vezes) - 1)
	var ring := own(att, "anel", func() -> Node3D: return game.props.put("anel", att, 1.0))
	game.sound.at("gira_forte", att.chest(), 1.0, 0.7)
	wear(att, [ring], func(t: float, _dt: float) -> void:
		var size := lerpf(0.5, clampf(att.far(), 1.7, 3.3) + 0.25, smoothstep(0.0, lands, t))
		size = lerpf(size, 4.6, smoothstep(last, last + 0.14, t))
		var stays := 1.0 - smoothstep(last + 0.10, last + 0.26, t)
		var turn := Basis.from_euler(Vector3(0.12 * sin(t * 9.0), -t * 11.0, 0.12 * cos(t * 9.0)))
		ring.global_transform = Transform3D(turn * Basis.from_scale(Vector3(size, maxf(size * 1.1 * stays, 0.02), size)), att.chest() - Vector3(0, 0.10, 0)))

## Ela é que é o cometa: as luas à frente, em triângulo, e a cauda atrás.
func _cometa(att, _h: Dictionary, seconds: float) -> void:
	var lands: float = att.hit_at()
	var t4 := tones(att)
	game.sound.at("meteoro", att.chest(), 0.7, 1.5)
	game.grand.moon(att.chest(), Vector3.UP, att.ahead(), 1.35, t4, {"vida": seconds + 0.20, "abertura": 3.4, "grosso": 0.34,
		"passo": func(p: Dictionary, _k: float, _d: float) -> void: p.node.global_position = att.chest() + (att.ahead() as Vector3) * 0.35})
	wear(att, [], func(t: float, _dt: float) -> void:
		if t < lands + 0.16:
			var way: Vector3 = att.ahead()
			game.fx.sparks(att.chest() - way * 0.3 + Vector3(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4), randf_range(-0.4, 0.4)), t4[1 + randi() % 2], 3, 7.0, 0.10, 0.45, -way, 16.0, -1.0)
			game.fx.glow(att.chest() - way * 0.6, t4[2], 0.5, 0.25))
	_order(att, func(k: int, t: float) -> Array:
		if t > lands + 0.20:
			return []
		var way: Vector3 = att.ahead()
		var a := t * 24.0 + TAU * k / 3.0
		return [att.chest() + way * 0.95 + (way.cross(Vector3.UP) * cos(a) + Vector3.UP * sin(a)) * 0.5, 120.0], 1)

# ================================================================ BATIDA

const SHOCK_BLUE := Color("bfe9ff")

## O traço do coração de `a` a `b`: liso, o salto, a queda, e liso outra vez.
func _ecg(a: Vector3, b: Vector3, tall: float, wide: float, tone: Color, life: float) -> void:
	var line := []
	for p: Vector2 in [Vector2(0, 0), Vector2(0.24, 0), Vector2(0.31, 0.16), Vector2(0.38, 0), Vector2(0.44, -0.22), Vector2(0.51, 1.0), Vector2(0.59, -0.55), Vector2(0.66, 0), Vector2(0.75, 0.24), Vector2(0.83, 0), Vector2(1, 0)]:
		line.append(a.lerp(b, p.x) + Vector3(0, tall * p.y, 0))
	game.look.bolts.stroke(line, wide, tone, life)

## Cada pancada dela é uma batida: o traço passa pelo rival e ouve-se.
func _pulso(att, vic, _way: Vector3, got: String, h: Dictionary, _n: int) -> void:
	if got == "":
		return
	var much := 1.35 if h.get("forte", false) or h.tipo != "leve" else 1.0
	var at: Vector3 = vic.chest()
	var side: Vector3 = game.camera.global_transform.basis.x
	_ecg(at - side * 1.3 * much, at + side * 1.3 * much, 0.75 * much, 0.045 * much, tones(att)[1], 0.20)
	game.look.ring(at, 0.15, 1.1 * much, 0.06, att.shot, 0.22)
	game.sound.at("coracao", at, 0.9 * much, 1.3)

## As pás do desfibrilhador: esfrega-as uma na outra, saltam faíscas, e aponta-as.
func _pas(att, _h: Dictionary, _seconds: float) -> void:
	var lands: float = att.hit_at()
	var two := [own(att, "pa_d", func() -> Node3D: return game.props.put("pa", att, 1.4)), own(att, "pa_e", func() -> Node3D: return game.props.put("pa", att, 1.4))]
	game.sound.at("carrega", att.chest(), 1.0, 1.55)
	wear(att, two, func(t: float, _dt: float) -> void:
		var hands: Array = [att.limb_ends("r"), att.limb_ends("l")]
		var size := 1.4 * smoothstep(0.0, 0.08, t)
		for k in 2:
			var arm: Vector3 = (hands[k][1] - hands[k][0]).normalized()
			var other: Vector3 = (hands[1 - k][1] - hands[k][1]).normalized()
			var way := other.lerp(arm, smoothstep(lands - 0.10, lands - 0.04, t)).normalized()
			two[k].global_transform = Transform3D(Props.facing(way, 0.0, maxf(size, 0.02)), (hands[k][1] as Vector3) + way * 0.06)
		if t < lands - 0.08 and randf() < 0.55:
			var a: Vector3 = two[0].global_position
			var b: Vector3 = two[1].global_position
			game.look.bolts.stroke([a, b], 0.03, SHOCK_BLUE, 0.07, 0.22)
			game.fx.sparks((a + b) * 0.5, SHOCK_BLUE, 4, 6.0, 0.06, 0.3, Vector3.UP, 80.0, -9.0)
			if randf() < 0.4:
				game.sound.at("raio", (a + b) * 0.5, 0.45, 1.6))

## CARREGAR... JÁ! O choque atravessa-o e o traço dá um salto do tamanho dele.
func _choca(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var at: Vector3 = vic.chest() if got != "" else att.chest() + way * 1.3
	var t4 := tones(att)
	var side: Vector3 = game.camera.global_transform.basis.x
	game.grand.star(at, 1.15, Color.WHITE, SHOCK_BLUE, 0.16)
	for k in 2:
		later(0.11 * k, func() -> void:
			game.look.ring(at, 0.2, 2.5 + 0.9 * k, 0.10, t4[1] if k == 0 else SHOCK_BLUE, 0.32)
			game.sound.at("coracao", at, 1.3, 1.1))
	for k in 7:
		var out := Vector3(randf_range(-1, 1), randf_range(-0.8, 1), randf_range(-1, 1)).normalized()
		game.look.bolts.stroke([at + out * 0.25, at + out * randf_range(1.0, 1.7)], 0.05, SHOCK_BLUE, 0.18, 0.26)
	_ecg(at - side * 2.7, at + side * 2.7, 1.6, 0.085, t4[1], 0.36)
	game.fx.sparks(at, SHOCK_BLUE, 26, 12.0, 0.08, 0.5)
	game.sound.at("trovao", at, 0.9, 1.35)
	game.sound.at("raio", at, 1.0, 1.0)
	game.quake(at, 0.6)
	_push_back(att, way, 4.0)

## A seringa do tamanho de um braço, empunhada como um punhal.
func _seringa(att, h: Dictionary, _seconds: float) -> void:
	var lands: float = att.hit_at()
	var shot := own(att, "seringa", func() -> Node3D: return game.props.put("seringa", att, 3.6))
	game.sound.at("poe_placa", att.chest(), 0.7, 1.4)
	wear(att, [shot], func(t: float, _dt: float) -> void:
		var ends: Array = att.limb_ends("r")
		var arm: Vector3 = (ends[1] - ends[0]).normalized()
		var to: Vector3 = (_goal(att, h) - ends[1]).normalized()
		var way := to.lerp(arm + Vector3(0, -0.5, 0), smoothstep(lands - 0.06, lands, t)).normalized()
		shot.global_transform = Transform3D(Props.facing(way, t * 2.0, maxf(3.6 * smoothstep(0.0, 0.10, t), 0.02)), (ends[1] as Vector3) + way * 0.30))

## Crava, e o que sai dele cura-a a ela.
func _suga(att, vic, _way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	if got == "":
		return
	game.look.ring(vic.chest(), 1.3, 0.15, 0.07, att.shot, 0.26)
	game.sound.at("crava", vic.chest(), 1.0, 1.15)
	if got != "acerta":
		return
	game.look.drain(vic, att, att.shot)
	game.sound.at("tiro_dreno", vic.chest(), 1.0, 0.9)
	var side: Dictionary = game.sides[att.team]
	side.life = minf(side.life + 14.0, game.Rules.LIFE)

## Bate com as mãos no chão e a batida corre pelo ringue fora: um traço de coração que levanta quem apanha.
func _compasso(att, h: Dictionary, seconds: float) -> void:
	var slam := seconds * 0.63
	var n: int = att.blows
	game.sound.at("inspira", att.chest(), 0.6, 1.4)
	later(slam, func() -> void:
		if att.state != "ataque" or att.blows != n:
			return
		var from := ground(att.position + att.ahead() * 0.7)
		var way: Vector3 = ((_goal(att, h) - from) * Vector3(1, 0, 1)).normalized()
		var t4 := tones(att)
		game.look.ring(from + Vector3(0, 0.1, 0), 0.3, 2.0, 0.09, att.shot, 0.26)
		game.props.crack(from, 0.7, 1.4)
		game.sound.at("abalo", from, 0.8, 1.3)
		game.quake(from, 0.45)
		for k in 5:
			later((seconds - slam) * k / 4.0, func() -> void:
				var a := from + way * (0.3 + 1.15 * k) + Vector3(0, 0.12, 0)
				_ecg(a, a + way * 1.25, 1.05 + 0.16 * k, 0.075, t4[1], 0.30)
				game.fx.sparks(a + way * 0.6, att.shot, 7, 8.0, 0.08, 0.4, Vector3.UP, 26.0, -9.0)
				game.look.mark(a + way * 0.6, 1.5, Light.Mark.SHOCK, att.shot, 0.4)
				game.sound.at("coracao", a, 0.7, 1.1 + 0.08 * k)))

func _eletro(att, vic, _way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	if got == "":
		return
	var at: Vector3 = vic.chest()
	for k in 5:
		var a := TAU * k / 5.0
		var out := Vector3(cos(a), 0, sin(a)) * 0.6
		game.look.bolts.stroke([ground(at) + out * 1.5, at + out + Vector3(0, 0.9, 0)], 0.05, SHOCK_BLUE if k % 2 == 0 else tones(att)[1], 0.18, 0.2)
	game.look.ring(at, 0.3, 1.8, 0.08, att.shot, 0.28)
	game.sound.at("raio", at, 0.9, 1.1)

# ================================================================ HÉLIO e POENTE

## Um aro de frente para `way`: o ar furado por uma estocada.
func _hoop(at: Vector3, way: Vector3, from: float, to: float, thick: float, tone: Color, life: float) -> void:
	game.look.ring(at, from, to, thick, tone, life).basis = Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT) * Basis(Vector3.RIGHT, PI * 0.5)

func _ponta(att, vic, way: Vector3, got: String, _h: Dictionary, n: int) -> void:
	var tip: Vector3 = att.mouth()
	var aim := _to(att, vic, way) if got != "" else way
	var t4 := tones(att)
	game.look.bolts.stroke([tip - aim * 1.2, tip + aim * (0.9 + 0.12 * n)], 0.045, t4[1], 0.12)
	_hoop(tip + aim * 0.15, aim, 0.08, 0.62 + 0.10 * n, 0.045, att.shot, 0.16)
	game.fx.sparks(tip, att.shot, 5, 9.0, 0.06, 0.22, aim, 20.0, 0.0)

## A volta inteira abre uma coroa de sol à roda dele.
func _coroa(att, _vic, way: Vector3, _got: String, _h: Dictionary, _n: int) -> void:
	var t4 := tones(att)
	game.grand.moon(att.chest(), way.cross(Vector3.UP), way, 2.3, t4, {"vida": 0.36, "abertura": 6.0, "grosso": 0.32, "onda": 1.0})
	game.look.ring(att.chest() - Vector3(0, 0.1, 0), 1.2, 3.0, 0.07, t4[1], 0.28)
	for k in 10:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 10.0)
		game.fx.sparks(att.chest() + out * 1.6, t4[1], 3, 6.0, 0.08, 0.35, out, 20.0, -3.0)
	game.sound.at("chama", att.chest(), 0.7, 1.4)

## O sol nasce-lhe atrás da cabeça e a luz junta-se na ponta da arma.
func _junta_sol(att, h: Dictionary, seconds: float) -> void:
	var t4 := tones(att)
	var tip := func() -> Vector3: return att.limb_ends("r")[1]
	var behind: Vector3 = att.chest() - (att.ahead() as Vector3) * 0.75 + Vector3(0, 0.75, 0)
	behind += (behind - game.camera.global_position).normalized() * 0.9
	game.powers._sun(behind, game.camera.global_position - behind, 1.30, seconds + 0.40)
	game.sound.at("carrega", att.chest(), 1.0, 1.2)
	game.grand.omen(tip, att.shot, 0.62, seconds)
	for k in 7:
		later(seconds * (0.08 + 0.11 * k), func() -> void:
			if att.state == "ataque" and att.hit == h:
				var at: Vector3 = tip.call()
				var out := Vector3(randf_range(-1, 1), randf_range(-0.3, 1), randf_range(-1, 1)).normalized() * 1.5
				game.look.bolts.stroke([at + out, at], 0.04, t4[1], 0.15))

## A arma feita uma roda de fogo à volta da mão.
func _roda_fogo(att, vic, way: Vector3, got: String, _h: Dictionary, n: int) -> void:
	var hub: Vector3 = (att.robot.get_node("Gun") as Node3D).global_position
	if n % 2 == 0:
		game.grand.moon(hub, Vector3.UP.rotated(way.cross(Vector3.UP), n * 1.1), way.rotated(way.cross(Vector3.UP), n * 1.1), 1.75, tones(att), {"vida": 0.20, "abertura": 5.7, "grosso": 0.20})
	if got != "":
		game.fx.sparks(vic.chest(), tones(att)[1], 6, 9.0, 0.07, 0.25, Vector3.UP + way * 0.3, 40.0, -8.0)

## Uma coluna de luz: o miolo da cor dele, não branco.
func _light_column(att, at: Vector3, radius: float, tall: float, life: float) -> void:
	var t4 := tones(att)
	game.grand.column(at, radius * 0.7, tall, [t4[1], (t4[1] as Color).lerp(t4[2], 0.55), t4[2], t4[3]], life)

## Onde a arma bate no chão.
func _under(att, vic, way: Vector3, got: String) -> Vector3:
	return ground(vic.position if got != "" else att.position + way * 1.9)

func _sol_corta(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var at := _under(att, vic, way, got)
	var t4 := tones(att)
	_light_column(att, at, 0.40, 5.6, 0.55)
	game.look.explosion(at, 1.7, att.shot, false)
	game.props.crack(at, 1.25, 2.1)
	game.grand.rocks(at, [way.rotated(Vector3.UP, 0.3), way, way.rotated(Vector3.UP, -0.3)], 2.6, t4, {"vida": 1.0, "tamanho": 0.60, "pedra": game.map.rubble(), "corre": 0.10})
	game.look.ring(at + Vector3(0, 0.1, 0), 0.5, 3.6, 0.10, t4[1], 0.36)
	game.sound.at("explode", at, 0.9, 1.1)
	game.sound.at("chama", at, 0.9, 0.9)
	game.quake(at, 0.8)

## O corte para cima deixa um crescente de luz a subir.
func _aurora(att, _vic, way: Vector3, _got: String, _h: Dictionary, _n: int) -> void:
	var t4 := tones(att)
	var from: Vector3 = att.chest() + way * 0.7
	game.grand.moon(from, Vector3.UP, way, 1.9, t4, {"vida": 0.42, "abertura": 3.5, "grosso": 0.38,
		"passo": func(p: Dictionary, k: float, _d: float) -> void: p.node.global_position = from + Vector3(0, 2.0 * k, 0) + way * 0.5 * k})
	game.fx.sparks(from, t4[1], 16, 10.0, 0.08, 0.45, Vector3.UP + way * 0.2, 26.0, -8.0)
	game.sound.at("chama", from, 0.6, 1.5)

## A espada cravada: o chão acende-se como um relógio de sol e a luz sobe à volta da lâmina.
func _relogio_sol(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var at := _under(att, vic, way, got)
	var t4 := tones(att)
	game.look.mark(at, 5.0, Light.Mark.SEAL, att.shot, 0.95)
	_light_column(att, at, 0.28, 4.6, 0.42)
	for k in 12:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 12.0)
		game.look.bolts.stroke([at + out * 0.9 + Vector3(0, 0.08, 0), at + out * (2.6 if k % 3 == 0 else 1.9) + Vector3(0, 0.08, 0)], 0.055, t4[1], 0.34)
	game.props.crack(at, 1.0, 1.9)
	game.sound.at("crava", at, 1.0, 0.9)
	game.sound.at("sol_tique" if game.sound.has("sol_tique") else "chama", at, 0.8, 1.1)
	game.quake(at, 0.6)

## Um crescente que sai da lâmina quando ela passa à frente (`start`, parte do tempo) e chega ao rival no instante do golpe.
func _fly_crescent(att, h: Dictionary, seconds: float, start: float, size: float, dark := false) -> void:
	var n: int = att.blows
	later(seconds * start, func() -> void:
		if att.state != "ataque" or att.blows != n:
			return
		var from: Vector3 = att.chest() + (att.ahead() as Vector3) * 0.8
		var goal := _goal(att, h)
		var way := (goal - from).normalized()
		var fly := seconds * (1.0 - start)
		var t4 := tones(att)
		var skins: Array = [[t4[2], 1.0], [Color.WHITE, 0.90]] if not dark else [[t4[1], 1.10], [t4[2], 1.04], [Color("07040e"), 0.95]]
		for k in skins.size():
			var one: Node3D = game.powers._crescent(size * float(skins[k][1]), skins[k][0])
			(one.material_override as StandardMaterial3D).render_priority = k
			if dark:                              # a noite não brilha: tapa o que está atrás
				(one.material_override as StandardMaterial3D).blend_mode = BaseMaterial3D.BLEND_MODE_MIX
				(one.material_override as StandardMaterial3D).albedo_color = skins[k][0]
			var turn := Props.facing(way, 0.42)
			game.props.run(one, fly + 0.13, func(node: Node3D, x: float, _d: float) -> void:
				var t := x * (fly + 0.13)
				var over := maxf(t - fly, 0.0)
				var wide := smoothstep(-0.4, 1.0, t / fly) * (1.0 + over * 3.0)
				node.global_transform = Transform3D(turn.scaled(Vector3(wide, wide, wide * maxf(1.0 - over / 0.13, 0.05))), from.lerp(goal, minf(t / fly, 1.0)) + way * (over * 22.0 + 0.01 * k) + Vector3(0, 0.004 * k, 0)))
		game.sound.at("zas_forte", from, 1.0, 0.9 if dark else 1.2))

func _onda_sol(att, h: Dictionary, seconds: float) -> void:
	_fly_crescent(att, h, seconds, 0.66, 1.9)

## O dardo: uma lança de luz igual à dele voa da mão e atravessa o rival.
func _dardo(att, h: Dictionary, seconds: float) -> void:
	var n: int = att.blows
	var start := 0.64
	game.sound.at("carrega", att.chest(), 0.8, 1.5)
	later(seconds * start, func() -> void:
		if att.state != "ataque" or att.blows != n:
			return
		var from: Vector3 = att.mouth()
		var goal := _goal(att, h)
		var way := (goal - from).normalized()
		var fly := seconds * (1.0 - start)
		var spear: MeshInstance3D = game.props.put("dardo", att, 1.0)
		var gone := {"by": from}
		game.sound.at("solta", from, 0.9, 1.3)
		_hoop(from, way, 0.2, 1.2, 0.07, att.shot, 0.22)
		game.props.run(spear, fly + 0.20, func(node: Node3D, x: float, _d: float) -> void:
			var t := x * (fly + 0.20)
			var at := from.lerp(goal, t / fly)
			node.global_transform = Transform3D(Props.facing(way, t * 30.0, 1.15), at)
			game.look.bolts.stroke([gone.by, at], 0.05, tones(att)[2], 0.18)
			game.fx.fire(at - way * 0.5, Color("ff8a3a"), 2, 0.55, 0.25)
			gone.by = at))

func _dardo_bate(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	if got == "":
		return
	_hoop(vic.chest(), way, 0.3, 2.2, 0.09, att.shot, 0.30)
	game.fx.sparks(vic.chest() + way * 0.4, tones(att)[1], 20, 12.0, 0.08, 0.4, way, 30.0, -5.0)
	game.sound.at("chama", vic.chest(), 0.8, 1.2)

## O sol põe-se em cima dele: meio disco no chão, a coluna e a terra em brasa para a frente.
func _ocaso(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var at := _under(att, vic, way, got)
	var t4 := tones(att)
	game.powers._sun(at + Vector3(0, 0.25, 0), game.camera.global_position - at, 1.7, 0.60)
	_light_column(att, at, 0.36, 4.2, 0.46)
	game.props.crack(at, 1.3, 2.2)
	game.grand.rocks(at, [way.rotated(Vector3.UP, 0.5), way.rotated(Vector3.UP, 0.17), way.rotated(Vector3.UP, -0.17), way.rotated(Vector3.UP, -0.5)], 2.3, t4, {"vida": 1.0, "tamanho": 0.56, "pedra": game.map.rubble(), "corre": 0.08})
	game.look.ring(at + Vector3(0, 0.1, 0), 0.5, 3.4, 0.10, t4[1], 0.34)
	game.sound.at("crava", at, 1.0, 0.85)
	game.sound.at("explode", at, 0.9, 0.95)
	game.quake(at, 0.8)

# ================================================================ ECLIPSE

## Preto por dentro, com a borda na cor dele.
func _night(att) -> Array:
	var t4 := tones(att)
	return [t4[0], t4[2], Color("1c1030"), Color("07040e")]

## A mão esquerda aberta: o vazio junta-se na palma e o rival vai atrás do que lhe foge.
func _garra(att, h: Dictionary, seconds: float) -> void:
	var vic = att.foe()
	var t4 := tones(att)
	var palm := func() -> Vector3: return (att.limb_ends("l")[1] as Vector3) + (att.ahead() as Vector3) * 0.28
	game.sound.at("inspira", att.chest(), 1.0, 0.8)
	game.grand.omen(palm, att.shot, 0.85, seconds + 0.20)
	for k in 6:
		later(seconds * 0.19 * k, func() -> void:
			if att.state != "ataque" or att.hit != h:
				return
			var hand: Vector3 = palm.call()
			game.look.ring(hand, 1.1 - 0.08 * k, 0.08, 0.05, att.shot, 0.20)
			if att.far() < float(h.alcance) + 0.8:
				game.look.ring(vic.chest(), 1.5 - 0.16 * k, 0.5, 0.05, t4[2], 0.18)
				for j in 2:
					var from: Vector3 = vic.chest() + Vector3(randf_range(-0.4, 0.4), randf_range(-0.7, 0.7), randf_range(-0.4, 0.4))
					game.look.bolts.stroke([from, from.lerp(hand, 0.5) + Vector3(0, randf_range(-0.4, 0.4), 0), hand], 0.032, t4[1 + j], 0.14))

## Ergue a espada com as duas mãos e a noite junta-se nela: a lua dele nasce por trás.
func _junta_noite(att, _h: Dictionary, seconds: float) -> void:
	game.reaper.moonrise(att)
	game.grand.omen(func() -> Vector3: return att.limb_ends("r")[1], att.shot, 0.95, seconds)
	game.sound.at("carrega", att.chest(), 1.0, 0.75)

## O golpe que fecha: o chão abre-se num vórtice e uma coluna preta sobe.
func _noite(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var at := _under(att, vic, way, got)
	var t4 := tones(att)
	game.grand.vortex(at, 2.7, t4, 1.0)
	game.grand.black_star(at + Vector3(0, 1.0, 0), 1.9, att.shot, 0.28)
	game.grand.column(at, 0.62, 5.4, [Color("0d0718"), Color("2c1458"), t4[2], t4[1]], 0.55)
	game.props.crack(at, 1.6, 2.4)
	game.reaper.planted(att, 1.35)
	game.look.ring(at + Vector3(0, 0.1, 0), 0.6, 4.2, 0.12, t4[2], 0.40)
	game.sound.at("colapso", at, 0.9, 1.15)
	game.sound.at("talho_forte", at, 1.0, 0.7)
	game.quake(at, 1.0)

## A sombra dele corre pelo chão até ficar debaixo do rival.
func _sombra(att, h: Dictionary, seconds: float) -> void:
	var from: Vector3 = ground(att.position + att.ahead() * 0.6)
	var vic = att.foe()
	game.sound.at("some", att.chest(), 0.9, 0.7)
	for k in 6:
		later(seconds * 0.13 * k, func() -> void:
			if att.state == "ataque" and att.hit == h:
				var at := from.lerp(ground(vic.position), (k + 1) / 6.0)
				game.fx.smoke(at + Vector3(0, 0.08, 0), Color("1a0f2a"), 4, 0.75, 0.45, 0.4, 0.15)
				game.fx.sparks(at + Vector3(0, 0.1, 0), att.shot, 3, 3.0, 0.06, 0.3, Vector3.UP, 50.0, -3.0))
	_lock(att, h, seconds, 0.09, func(at: Vector3) -> void: game.look.mark(at, 3.4, Light.Mark.VORTEX, att.shot, 0.7))

## E dela saem os espinhos.
func _espinhos(att, _vic, _way: Vector3, _got: String, _h: Dictionary, _n: int) -> void:
	var at := ground(att.aim)
	game.props.crack(at, 1.1, 1.7)
	for k in 6:
		var a := TAU * k / 5.0 + 0.4
		var spot := at + (Vector3.ZERO if k == 0 else Vector3(cos(a), 0, sin(a)) * randf_range(0.75, 1.1))
		var size := 1.25 if k == 0 else randf_range(0.62, 0.86)
		var turn := Basis(Vector3.UP, randf() * TAU) if k == 0 else Basis(Vector3(-sin(a), 0, cos(a)), -0.42) * Basis(Vector3.UP, randf() * TAU)
		var wait := 0.0 if k == 0 else 0.012 * k
		var node: MeshInstance3D = game.props.put("espinho%d" % (k % 2), att, 0.02)
		game.props.run(node, 0.95, func(n_: Node3D, x: float, _d: float) -> void:
			var t := x * 0.95 - wait
			var up := (1.0 - pow(1.0 - clampf(t / 0.08, 0.0, 1.0), 3.0)) * (1.0 + 0.16 * exp(-maxf(t, 0.0) * 14.0))
			var down := smoothstep(0.62, 0.93, x * 0.95)
			n_.transform = Transform3D(turn.scaled(Vector3(size, size * maxf(up, 0.02), size)), spot - Vector3(0, 2.4 * size * down + 0.04, 0)))
	game.fx.debris(at, game.map.rubble(), 12, 8.0, 0.13, 0.9)
	game.fx.smoke(at + Vector3(0, 0.15, 0), Color("2a1a40"), 10, 1.4, 0.8, 0.8, 0.5)
	game.sound.at("crava", at, 1.0, 0.7)
	game.sound.at("raiz", at, 0.7, 0.8)
	game.quake(at, 0.55)

## A espada até meio no chão, com um corte que se vê de alto a baixo.
func _sentenca(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var at := _under(att, vic, way, got)
	game.steel.gash(at + Vector3(0, 1.4, 0), Vector3.UP + way * 0.15, _night(att), 3.8, 0.28, 0.16)
	game.grand.black_star(at + Vector3(0, 0.5, 0), 2.0, att.shot, 0.28)
	game.props.crack(at, 1.35, 2.1)
	game.reaper.planted(att, 1.15)
	game.sound.at("talho_forte", at, 0.9, 0.75)
	game.quake(at, 0.7)

func _onda_noite(att, h: Dictionary, seconds: float) -> void:
	_fly_crescent(att, h, seconds, 0.70, 2.2, true)

## Já está do outro lado, de costas; só então o corte se abre.
func _corte_atrasado(att, vic, way: Vector3, _got: String, _h: Dictionary, _n: int) -> void:
	var at: Vector3 = vic.chest()
	var side: Vector3 = way.cross(Vector3.UP)
	game.grand.black_star(at, 2.6, att.shot, 0.30)
	for a: float in [0.55, -0.55]:
		game.steel.gash(at, side + Vector3(0, a, 0), _night(att), 3.2, 0.26, 0.11)
	game.sound.at("talho_forte", at, 1.0, 0.85)
	game.quake(at, 0.45)
