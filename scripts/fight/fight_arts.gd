extends Node3D
## O que os golpes próprios de cada robô fazem para lá da pose (os golpes estão em fight_moves.gd): o canhão do BIT encostado ao rival,
## as rajadas, a granada e a mina do SALVO, os agarrões do BIGORNA. Um golpe chama por nome: `prepara` antes de bater, `arte` em cada
## pancada (mesmo que falhe) e `toca` só quando acerta. Quem agarra leva o rival nas mãos até ao `fim`.

const Steel = preload("res://scripts/fight/fight_steel.gd")
const Props = preload("res://scripts/fight/fight_props.gd")
const Light = preload("res://scripts/presentation/light_shapes.gd")

var game
var _wait: Array = []                # [segundos, função]
var _held: Array = []                # {att, vic, h, t, as}
var _stuck: Array = []               # os objetos que ficam presos a alguém: {node, on, at}
var _worn: Array = []                # o que anda com o corpo durante um golpe: {f, n, nodes, step}
var _own := {}                       # "lutador coisa" -> o objeto dele, sempre o mesmo de golpe para golpe
var _yard := {}                      # MAGNUS -> os dois punhos de sucata que lhe obedecem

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
		if not is_instance_valid(s.node) or not is_instance_valid(s.on):
			_stuck.erase(s)
		elif not s.loose:
			s.node.global_position = s.on.chest() + Basis(Vector3.UP, s.on.yaw) * s.at
	for w in _worn.duplicate():
		if is_instance_valid(w.f) and w.f.state == "ataque" and w.f.blows == w.n:
			w.step.call(w.f.clip_t, dt)
			continue
		_worn.erase(w)
		for node in w.nodes:
			if is_instance_valid(node) and not _worn.any(func(o): return node in o.nodes):
				node.visible = false
	for team in 2:
		var f = game.leader(team)
		if f != null and f.kit.get("escola", "") == "iman":
			_magnet(f, dt)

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
	else:
		push_error("LUTA: não há a arte '%s'" % what)

func knows(what: String) -> bool:
	return has_method("_" + what)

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
	att.aim = vic.position * Vector3(1, 0, 1)
	game.sound.at("servo", att.chest(), 1.0, 1.5)
	game.look.mark(ground(att.aim), 3.4, Light.Mark.SEAL, Color("ff6a3a"), seconds + 0.5)
	for n in int(h.vezes):
		var when: float = seconds + float(h.cada) * n / maxf(att.rate, 0.1)
		var fall := 0.20
		later(maxf(when - fall, 0.0), func() -> void:
			if game.phase != "luta" or not is_instance_valid(att) or not att.hit.has("prepara"):
				return
			if n == 0:
				att.aim = vic.position * Vector3(1, 0, 1)
			var to: Vector3 = att.aim + Vector3([0.0, 0.8, -0.6][n % 3], 0.2, [0.0, -0.5, 0.7][n % 3])
			var from := to + Vector3(1.4 * (att.id % 2 * 2 - 1), 9.0, 1.0)
			var shell: MeshInstance3D = game.props.put("morteiro", att, 1.5)
			game.sound.at("missil", to, 0.6, 1.3)
			game.props.run(shell, fall, func(node: Node3D, k: float, _d: float) -> void:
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

## Os dois punhos de sucata andam à volta do MAGNUS, seguem o que ele faz com as mãos e caem com ele.
func _magnet(f, dt: float) -> void:
	var here: bool = not f.broken and f.state not in ["fora", "ult", "sai"] and f.robot != null and f.robot.visible
	if not _yard.has(f):
		if not here:
			return
		_yard[f] = {"path": Callable(), "n": -1, "leads": 0, "on": 0.0, "at": {1: f.chest(), -1: f.chest()}, "age": randf() * 9.0}
	var y: Dictionary = _yard[f]
	y.on = move_toward(y.on, 1.0 if here else 0.0, dt * (3.6 if here else 7.0))
	y.age += dt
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
	var lands: float = att.hit_at()
	var n: int = att.blows
	var vic = att.foe()
	att.aim = vic.position * Vector3(1, 0, 1)
	game.sound.at("iman", att.chest(), 0.9, 0.9)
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
