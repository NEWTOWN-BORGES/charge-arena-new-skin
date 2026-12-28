extends "res://scripts/fight/forms/form.gd"
## FAÍSCA CELESTE, o deus do trovão: paira, corta com um eco de luz e toca os oito tambores que traz às costas. Cada golpe que entra
## acende um; ao oitavo o céu cai em cima do rival e eles recomeçam. Para se defender, os tambores passam-lhe para a frente, em roda.

const Rules = preload("res://scripts/fight/fight_rules.gd")
const Floater = preload("res://scripts/presentation/floater.gd")
const GOLD := [Color("fffdf2"), Color("ffe98a"), Color("ffc21e"), Color("2b7be0")]
const EIGHT := 8
const DOOM := 34.0                     # o que o raio do oitavo tambor tira
const WARN := 0.32                     # o aviso no chão antes de ele cair
const RING := 0.80                     # o tamanho da roda da defesa

var _lit := {}                         # quem -> quantos tambores acesos (com fração: uma rajada vale menos)
var _shields := {}
var _choir: Array = []                 # os tambores grandes em roda do rival, na ultimate

func warm() -> void:
	# As peças soltas têm outro sombreador (sem ser às dúzias): mostram-se um instante, encolhidas, na entrada.
	for what in ["tambor0", "tufo0"]:
		var node: MeshInstance3D = game.forms.world.piece(7, what)
		node.material_override.set_shader_parameter("cresce", 0.0)
		node.position = Vector3(0, 0.6, 0)
		add_child(node)
		game.look.act(node, 0.4)

func clear() -> void:
	for id in _shields:
		_shields[id].node.queue_free()
	_shields.clear()
	_lit.clear()
	hush()

func begin(f) -> void:
	_lit[f.id] = 0.0

func finish(f) -> void:
	_lit.erase(f.id)

# ---- os oito tambores

func landed(att, vic, h: Dictionary, _at: Vector3, _way: Vector3, big: bool) -> void:
	if big:
		game.forms.world.pulse(vic.position, 1.0)
	if h.get("oitavo", false) or game.phase != "luta":
		return
	var was := float(_lit.get(att.id, 0.0))
	var now := was + maxf(1.0 / float(h.get("vezes", 1)), 0.34)
	for n in range(int(was + 0.01), mini(int(now + 0.01), EIGHT)):
		_strike(att, n, true)
		game.sound.at("taiko", att.chest(), 0.55, 0.80 + 0.075 * n)
	_lit[att.id] = now
	if now + 0.01 >= EIGHT:
		_lit[att.id] = 0.0
		_judge(att, vic)

## O tambor `n` das costas dele leva uma pancada; com `stay` fica aceso.
func _strike(f, n: int, stay: bool) -> void:
	var all: Array = Floater.drums(f.robot)
	if n < all.size():
		all[n].lit = stay
		all[n].strike()

func _judge(att, vic) -> void:
	var spot := {"at": vic.position * Vector3(1, 0, 1)}
	var seal: Node3D = game.look.mark(spot.at, 3.4, game.look.Light.Mark.SEAL, GOLD[2], WARN + 0.35, 0.8)
	game.look.ring(spot.at + Vector3(0, 0.1, 0), 2.6, 0.3, 0.07, GOLD[1], WARN)
	game.sound.at("raio", vic.chest(), 0.9, 1.5)
	game.grand.omen(func() -> Vector3: return vic.chest() + Vector3(0, 2.6, 0), GOLD[2], 1.1, WARN)
	game.arts.later(WARN, func() -> void:
		for n in EIGHT:
			_strike(att, n, false)
		if game.phase != "luta" or att != game.leader(att.team) or vic != game.leader(vic.team):
			return
		# Quem ainda está preso no combo leva com ele onde estiver; quem se escapou só se lá ficou.
		if vic.state in ["atingido", "voa"]:
			spot.at = vic.position * Vector3(1, 0, 1)
		if is_instance_valid(seal):
			seal.position = spot.at + Vector3(0, 0.05, 0)
		game.grand.bolt(spot.at, GOLD, 2.5)
		game.look.tower(spot.at, 0.3, 1.9, 5.0, GOLD[1], 0.35)
		game.sound.at("trovao_grande", spot.at, 0.9, 1.05)
		game.sound.at("taiko", spot.at, 1.2, 0.62)
		game.forms.world.pulse(spot.at, 1.0)
		if Vector2(vic.position.x - spot.at.x, vic.position.z - spot.at.z).length() < 1.7:
			game.strike(att, vic, {"dano": DOOM, "tipo": "lanca", "tom": GOLD[2], "para": 0.12, "forte": true, "oitavo": true, "de_longe": true, "som": "trovao", "atordoa": 0.7}, spot.at - att.ahead() * 0.4))

# ---- a defesa: a roda dos tambores

func shield(f, on: bool) -> void:
	if not on:
		if _shields.has(f.id):
			_shields[f.id].on = false
		return
	for d in Floater.drums(f.robot):
		d.visible = false                      # são os mesmos: passaram das costas para a frente
	if _shields.has(f.id):
		_shields[f.id].on = true
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	var model: MeshInstance3D = game.forms.world.piece(7, "tambor0")
	mm.mesh = model.mesh
	mm.instance_count = EIGHT
	for n in EIGHT:
		mm.set_instance_color(n, Color.WHITE)
	var mat: ShaderMaterial = model.material_override
	mat.set_shader_parameter("enxame", 1.0)
	model.free()
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-3, -3, -3), Vector3(6, 6, 6))
	add_child(node)
	_shields[f.id] = {"f": f, "node": node, "mm": mm, "k": 0.0, "on": true, "turn": 0.0, "beat": PackedFloat32Array([1, 0, 0, 0, 0, 0, 0, 0]), "next": 0, "zap": 0.0, "burst": 0.0, "spots": []}
	game.sound.at("taiko", f.chest(), 0.6, 1.35)
	_ring(_shields[f.id], 0.0)

## Põe a roda à frente dele: abre-se das costas para a frente, gira devagar, e corre-lhe um raio de tambor em tambor.
func _ring(o: Dictionary, dt: float) -> void:
	var f = o.f
	o.k = move_toward(float(o.k), 1.0 if o.on else 0.0, dt * (9.0 if o.on else 7.0))
	o.turn += dt * (0.9 + 5.0 * float(o.burst))
	o.burst = maxf(float(o.burst) - dt * 3.0, 0.0)
	var k := 1.0 - pow(1.0 - float(o.k), 3.0)
	var ahead: Vector3 = f.ahead()
	var side := ahead.cross(Vector3.UP)
	var heart: Vector3 = f.global_position + Vector3(0, 0.98 * f.big, 0) + ahead * lerpf(-0.35, 0.78, k)
	var wide: float = RING * f.big * (0.25 + 0.75 * k) * (1.0 + 0.55 * float(o.burst))
	o.spots = []
	for n in EIGHT:
		o.beat[n] = maxf(o.beat[n] - dt * 4.5, 0.0)
		var a := TAU * n / EIGHT + float(o.turn)
		var out := side * cos(a) + Vector3.UP * sin(a)
		var look_: Vector3 = (ahead * 1.0 + out * 0.30).normalized()
		var size: float = 0.40 * f.big * k * (1.0 + 0.18 * o.beat[n])
		var at: Vector3 = heart + out * wide + ahead * 0.10 * o.beat[n]
		o.spots.append(at)
		o.mm.set_instance_transform(n, Transform3D(Basis.looking_at(-look_, out).scaled(Vector3.ONE * maxf(size, 0.01)), at))
		o.mm.set_instance_custom_data(n, Color(0.0, 0.0, 0.5, o.beat[n]))
	o.zap -= dt
	if o.zap <= 0.0 and float(o.k) > 0.8:
		o.zap = 0.09
		var n := randi() % EIGHT
		game.look.bolts.stroke([o.spots[n], o.spots[(n + 1) % EIGHT]], 0.028, GOLD[1], 0.14, 0.10)

func shield_hit(f, at: Vector3, _way: Vector3) -> void:
	if not _shields.has(f.id):
		return
	var o: Dictionary = _shields[f.id]
	o.beat[o.next] = 1.0
	o.beat[(int(o.next) + 4) % EIGHT] = 0.6
	o.next = (int(o.next) + 1) % EIGHT
	game.sound.at("taiko", at, 0.9, 1.0 + 0.09 * f.pricks)
	game.look.ring(at, 0.15, 1.1, 0.05, GOLD[1], 0.22).basis = Basis.looking_at(f.ahead()) * Basis(Vector3.RIGHT, PI * 0.5)
	for n in 3:
		game.look.bolts.stroke([o.spots[(int(o.next) + n * 3) % EIGHT], at], 0.035, GOLD[1], 0.13, 0.16)

## Batem todos ao mesmo tempo e o trovão atira para trás quem lá estava.
func shield_burst(f, att) -> void:
	var at: Vector3 = f.chest() + f.ahead() * 0.9
	if _shields.has(f.id):
		var o: Dictionary = _shields[f.id]
		o.burst = 1.0
		for n in EIGHT:
			o.beat[n] = 1.0
	game.sound.at("taiko", at, 1.3, 0.7)
	game.sound.at("trovao", at, 0.8, 1.25)
	for k in 2:
		game.look.ring(at, 0.4, 2.2 + 1.1 * k, 0.08, GOLD[1 + k], 0.30 + 0.08 * k).basis = Basis.looking_at(f.ahead()) * Basis(Vector3.RIGHT, PI * 0.5)
	game.grand.bolt(att.position * Vector3(1, 0, 1), GOLD, 1.3)
	game.forms.world.pulse(at, 0.9)

func tick(dt: float) -> void:
	for id in _shields.keys():
		var o: Dictionary = _shields[id]
		_ring(o, dt)
		if not o.on and float(o.k) <= 0.0:
			for d in Floater.drums(o.f.robot):
				d.visible = true
			o.node.queue_free()
			_shields.erase(id)

## A cada salto pisa uma nuvem.
func jumped(f) -> void:
	_puff(f.position + Vector3(0, 0.06, 0), 1.5 if f.jumps < 2 else 1.9)

func _puff(at: Vector3, size: float) -> void:
	var node: MeshInstance3D = game.forms.world.piece(7, "tufo0")
	node.position = at
	add_child(node)
	var turn := randf() * TAU
	game.look.act(node, 0.55, func(n: Node3D, k: float, _d: float) -> void:
		var open := 1.0 - pow(1.0 - minf(k / 0.35, 1.0), 3.0)
		n.basis = Basis(Vector3.UP, turn).scaled(Vector3(1.25, 0.8, 1.25) * maxf(size * open * (1.0 - smoothstep(0.45, 1.0, k)), 0.02)))

# ---- as artes dos golpes

func _under(att, vic, way: Vector3, got: String) -> Vector3:
	return (vic.position if got != "" else game.map.near(att.position + way * 2.2)) * Vector3(1, 0, 1)

## O eco: o mesmo corte outra vez, um instante depois, maior e só de luz, com o raio a correr pela orla.
func _tro_eco(att, vic, way: Vector3, got: String, h: Dictionary, n: int) -> void:
	var at: Vector3 = vic.chest() if got != "" else att.chest() + way * 1.5
	var run: Vector3 = att.edge_way()
	if run.length() < 0.1:
		run = way.cross(Vector3.UP) * (1.0 if n % 2 == 0 else -1.0)
	run = (run.normalized() + Vector3(0, randf_range(-0.25, 0.25), 0)).normalized()
	game.look.later(0.07, func() -> void:
		game.steel.gash(at, run, [Color.WHITE, GOLD[1], GOLD[2]], 3.1, 0.20, 0.10)
		var list: Array = []
		for k in 5:
			var x := -1.0 + 0.5 * k
			list.append(at + run * x * 1.45 + way * (0.55 * (1.0 - x * x) - 0.15))
		game.look.bolts.stroke(list, 0.034, GOLD[1], 0.18, 0.13)
		if int(h.get("vezes", 1)) < 3:
			game.sound.at("raio", at, 0.30, 1.7))

## Atravessa o rival aos ziguezagues, tão depressa que só se vê o caminho.
func _tro_zigue(att, vic, way: Vector3, got: String, h: Dictionary, _n: int) -> void:
	var from: Vector3 = att.position
	var to: Vector3 = game.map.near(vic.position + way * float(h.get("passa", 2.0))) if got == "acerta" else from + way * 2.6
	to.y = from.y
	var side := way.cross(Vector3.UP)
	var high := Vector3(0, 0.95 * att.big, 0)
	var turn := 1.0 if randf() < 0.5 else -1.0
	from -= way * 1.4
	var corners := [from, from.lerp(to, 0.28) + side * 1.15 * turn, from.lerp(to, 0.52) - side * 1.05 * turn, from.lerp(to, 0.78) + side * 0.65 * turn, to]
	game.look.bolts.stroke(corners.map(func(p: Vector3) -> Vector3: return p + high), 0.15, GOLD[2], 0.34, 0.05)
	game.look.bolts.stroke(corners.map(func(p: Vector3) -> Vector3: return p + high), 0.060, GOLD[0], 0.40, 0.05)
	for k in [1, 2]:
		var out: Vector3 = (corners[k + 1] - corners[k]).normalized()
		game.ninja.shade(att, 0.26, 1.0, corners[k], corners[k] + out * 0.5, atan2(-out.x, -out.z))
		game.fx.sparks(corners[k] + high, GOLD[1], 5, 5.0, 0.07, 0.3)
	game.sound.at("raio", vic.chest(), 0.9, 1.25)

## Um tambor do tamanho dele aparece entre os dois, com a pele virada ao rival.
func _tro_taiko(att, _h: Dictionary, seconds: float) -> void:
	var drum: MeshInstance3D = game.forms.world.piece(7, "tambor0")
	add_child(drum)
	var mat: ShaderMaterial = drum.material_override
	var life := seconds + 0.46
	var was := {"at": att.position, "way": att.ahead()}
	game.look.act(drum, life, func(n: Node3D, k: float, _d: float) -> void:
		var t := k * life
		if t < seconds and is_instance_valid(att):
			was.at = att.position
			was.way = att.ahead()
		var open := 1.0 - pow(1.0 - clampf(t / (seconds * 0.65), 0.0, 1.0), 3.0)
		var gone := smoothstep(seconds + 0.20, life, t)
		var beat := exp(-(t - seconds) * 8.0) if t >= seconds else 0.0
		n.global_transform = Transform3D(Basis.looking_at(-was.way).scaled(Vector3.ONE * maxf(1.55 * open * (1.0 - gone), 0.02)), was.at + was.way * (1.02 + 0.25 * beat) + Vector3(0, 1.02, 0))
		mat.set_shader_parameter("bate", beat))
	game.sound.at("some", att.chest(), 0.5, 1.5)

## A palma na pele: a onda sai do tambor em anéis de pé.
func _tro_onda(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var at: Vector3 = att.position + way * 1.25 + Vector3(0, 1.02, 0)
	var flat := Basis.looking_at(way) * Basis(Vector3.RIGHT, PI * 0.5)
	for k in 3:
		game.look.later(0.045 * k, func() -> void:
			game.look.ring(at + way * 0.55 * k, 0.5, 1.7 + 0.45 * k, 0.09 - 0.02 * k, GOLD[1 if k < 2 else 2], 0.30).basis = flat)
	for k in 5:
		var out := (way.cross(Vector3.UP) * cos(TAU * k / 5.0 + 0.4) + Vector3.UP * sin(TAU * k / 5.0 + 0.4))
		game.look.bolts.stroke([at + out * 0.75, at + out * 1.25 + way * 0.8, (vic.chest() if got != "" else at + way * 2.4) + out * 0.3], 0.04, GOLD[1], 0.18, 0.18)
	game.look.gust(at, way, GOLD[1])
	if got == "":
		game.sound.at("taiko", at, 1.0, 0.85)
	game.quake(att.position + way * 1.5, 0.5)
	game.forms.world.pulse(att.position, 0.9)

## Uma estocada da chuva: um risco direito, cada um em seu sítio.
func _tro_ponta(att, vic, way: Vector3, got: String, h: Dictionary, n: int) -> void:
	var at: Vector3 = vic.chest() if got != "" else att.chest() + way * 1.8
	var off := way.cross(Vector3.UP) * randf_range(-0.30, 0.30) + Vector3(0, randf_range(-0.45, 0.35), 0)
	var end: bool = n == int(h.get("vezes", 1)) - 1
	game.steel.gash(at + off - way * 0.25, way + off * 0.22, [Color.WHITE, GOLD[1], GOLD[2]], 3.4 if end else 2.3, 0.18 if end else 0.11, 0.10 if end else 0.05)
	if end:
		game.look.ring(at, 0.15, 1.3, 0.05, GOLD[1], 0.22).basis = Basis.looking_at(way) * Basis(Vector3.RIGHT, PI * 0.5)
		game.grand.star(at + way * 0.3, 1.1, Color.WHITE, GOLD[2], 0.14)

## A espada ao céu: três raios caem-lhe na ponta, cada um mais grosso.
func _tro_ceu(att, _h: Dictionary, seconds: float) -> void:
	game.sound.at("carrega", att.chest(), 0.9, 1.3)
	game.look.mark(att.position * Vector3(1, 0, 1), 3.6, game.look.Light.Mark.SEAL, GOLD[2], seconds + 0.4, 0.8)
	var blow: int = att.blows
	for k in 3:
		game.look.later(seconds * (0.40 + 0.17 * k), func() -> void:
			if att.blows != blow or not att.state in ["ataque", "ult"]:
				return
			var tip: Vector3 = att.limb_ends("r")[1]
			game.look.bolts.stroke([tip + Vector3(randf_range(-1.6, 1.6), 9.0, randf_range(-1.6, 1.6)), tip + Vector3(randf_range(-0.4, 0.4), 3.6, randf_range(-0.4, 0.4)), tip], 0.07 + 0.05 * k, GOLD[1], 0.17, 0.5)
			game.fx.glow(tip, GOLD[1], 1.2 + 0.5 * k, 0.14, 1.6)
			game.sound.at("raio", tip, 0.6, 1.2 + 0.15 * k)
			_strike(att, k * 2, false))
	game.grand.glint(func() -> Vector3: return att.limb_ends("r")[1], GOLD[1], 1.3, seconds * 0.9)

## E desce com ela: um crescente de pé e três raios em fila por trás do rival.
func _tro_sentenca(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var at := _under(att, vic, way, got)
	game.grand.moon(att.chest() + way * 0.7, Vector3(0, -1, 0) + way * 0.15, way, 2.5, GOLD, {"vida": 0.42, "grosso": 0.42, "abertura": 3.9})
	game.grand.thunder([at, at + way * 1.9, at + way * 3.8], GOLD, 2.1, 0.55, [0.0, 0.07, 0.14])
	game.look.mark(at, 6.4, game.look.Light.Mark.WEB, GOLD[2], 0.8, -1.0, 10.0)
	game.look.ring(at + Vector3(0, 0.1, 0), 0.6, 4.6, 0.12, GOLD[1], 0.42)
	game.fx.smoke(at + Vector3(0, 0.2, 0), Color("fff6e4"), 12, 1.6, 1.0, 1.6, 0.5)
	game.sound.at("trovao_grande", at, 1.0)
	game.quake(at, 1.0)
	game.forms.world.pulse(at, 1.0)

## Sobe com um raio que sai do chão em vez de cair.
func _tro_coluna(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var at := _under(att, vic, way, got)
	game.grand.column(at, 0.62, 6.4, GOLD, 0.55)
	for k in 4:
		var out := Vector3.FORWARD.rotated(Vector3.UP, TAU * k / 4.0 + 0.4) * 0.75
		game.look.bolts.stroke([at + out, at + out * 0.5 + Vector3(0, 2.6, 0), at + out * 1.2 + Vector3(0, 6.2, 0)], 0.055, GOLD[1], 0.26, 0.30)
	game.look.mark(at, 3.6, game.look.Light.Mark.WEB, GOLD[2], 0.6, -1.0, 9.0)
	game.sound.at("trovao", at, 0.9, 1.3)
	game.forms.world.pulse(at, 0.9)

## Cai do alto como um raio.
func _tro_queda(att, vic, way: Vector3, got: String, _h: Dictionary, _n: int) -> void:
	var at := _under(att, vic, way, got)
	game.grand.bolt(at, GOLD, 2.3)
	game.look.ring(at + Vector3(0, 0.1, 0), 0.5, 3.8, 0.11, GOLD[1], 0.38)
	game.fx.smoke(at + Vector3(0, 0.2, 0), Color("fff6e4"), 10, 1.4, 0.9, 1.5, 0.4)
	game.sound.at("trovao", at, 1.1, 0.95)
	game.forms.world.pulse(at, 1.0)

## O rasto da investida rebenta: três raios de onde ele partiu até ao rival.
func _tro_estala(att, vic, _way: Vector3, _got: String, _h: Dictionary, _n: int) -> void:
	var a: Vector3 = att.position * Vector3(1, 0, 1)
	var b: Vector3 = vic.position * Vector3(1, 0, 1)
	game.grand.thunder([b, b.lerp(a, 0.45), b + (b - a).normalized() * 1.3], GOLD, 1.5, 0.45, [0.0, 0.05, 0.10])
	game.look.mark(b, 3.8, game.look.Light.Mark.WEB, GOLD[2], 0.6, -1.0, 9.0)
	game.sound.at("trovao", b, 1.0, 1.15)

# ---- a ultimate: oito tambores do tamanho de portas à roda do rival

func choir(center: Vector3, wide: float) -> void:
	hush()
	for n in EIGHT:
		var a := TAU * n / EIGHT + 0.2
		var out := Vector3(sin(a), 0, cos(a))
		var drum: MeshInstance3D = game.forms.world.piece(7, "tambor0")
		add_child(drum)
		var o := {"node": drum, "mat": drum.material_override, "beat": 1.0, "t": -0.035 * n, "off": 0.0}
		_choir.append(o)
		var at := center + out * wide + Vector3(0, 1.75, 0)
		o.hold = game.look.act(Node3D.new(), 6.0, func(_n: Node3D, _k: float, d: float) -> void:
			if not is_instance_valid(drum):
				return
			o.t += d
			o.beat = maxf(float(o.beat) - d * 4.0, 0.0)
			# O que ficar entre a câmara e eles encolhe-se.
			var eye: Vector3 = game.camera.global_position
			var line := (center + Vector3(0, 1.0, 0)) - eye
			var along := clampf((at - eye).dot(line) / maxf(line.length_squared(), 0.01), 0.0, 1.0)
			var free: bool = (at - eye).length() > 4.4 and ((at - eye) - line * along).length() > 2.3
			o.off = move_toward(float(o.off), 0.0 if free else 1.0, d * (4.0 if free else 14.0))
			var open := (1.0 - pow(1.0 - clampf(float(o.t) / 0.22, 0.0, 1.0), 3.0)) * (1.0 - float(o.off))
			drum.global_transform = Transform3D(Basis.looking_at(out).scaled(Vector3.ONE * maxf(2.0 * open * (1.0 + 0.16 * float(o.beat)), 0.02)), at + Vector3(0, 0.10 * sin(float(o.t) * 2.0 + n), 0))
			o.mat.set_shader_parameter("bate", o.beat))

## Bate o tambor `n` da roda (-1: todos).
func toll(n: int) -> void:
	for k in _choir.size():
		if n < 0 or k == n % EIGHT:
			_choir[k].beat = 1.0
	game.sound.at("taiko", Vector3.ZERO if _choir.is_empty() else _choir[maxi(n, 0) % _choir.size()].node.global_position, 1.3 if n < 0 else 0.9, 0.6 if n < 0 else 0.85 + 0.05 * (n % 9))

func hush() -> void:
	for o in _choir:
		for one in [o.node, o.hold]:
			if is_instance_valid(one):
				one.queue_free()
	_choir.clear()

# ---- a cena em que desperta

## De joelhos, no escuro, com a espada baixa. Três pancadas de tambor, cada vez mais perto; ergue-a ao céu... silêncio... e o céu cai-lhe
## em cima. Quando a luz passa há outro no lugar dele, branco e ouro, a pairar, e os tambores acendem-se à roda um a um.
func scene(c) -> Array:
	var f = c._f
	var ahead: Vector3 = f.ahead()
	var side: Vector3 = ahead.cross(Vector3.UP) * c._side
	var low: Vector3 = f.position * Vector3(1, 0, 1)
	var up := Vector3.UP
	var beats := [[0.0, func():
		f.play("tro_ajoelha", 1.0, 0.10)
		game.sound.duck(18.0)
		game.sound.at("inspira", f.chest(), 0.8, 0.7)
		game.fx.embers(low, GOLD[1], 16, 1.6, 0.06, 1.5, up, 60.0, 0.4)
		c._shot(low - ahead * 2.1 + side * 0.9 + up * 0.55, low - ahead * 1.6 + side * 0.6 + up * 0.75, low + up * 0.80, low + up * 0.95, 0.72, 46.0)],
	[0.72, func():
		c._shot(low + side * 2.4 + ahead * 0.5 + up * 0.35, low + side * 1.9 + ahead * 0.9 + up * 0.45, low + up * 0.72, low + up * 0.80, 0.56, 52.0)],
	[1.28, func():
		game.mood(f, 3)
		c._shot(low + ahead * 1.35 - side * 0.35 + up * 0.62, low + ahead * 1.0 - side * 0.20 + up * 0.80, low + up * 0.86, low + up * 0.98, 0.46, 40.0)],
	[1.74, func():
		# Ergue a espada: a câmara fica no chão a olhar para o céu.
		f.play("tro_ergue", 1.0, 0.08)
		game.sound.at("ergue", f.chest(), 1.0)
		c._shot(low + ahead * 1.9 + side * 0.9 + up * 0.18, low + ahead * 2.3 + side * 1.1 + up * 0.14, low + up * 1.5, low + up * 2.4, 0.66, 60.0)],
	[2.14, func(): game.sound.hush(0.24)],
	[2.40, func():
		c._flash(Color("fffbe8"), 1.0)
		game.map.night(false)
		game.grand.thunder([low], GOLD, 3.6, 0.75)
		game.look.later(0.10, func() -> void: game.grand.storm(low, [{"sitios": [low + side * 3.0, low - side * 3.0, low + ahead * 3.0, low - ahead * 3.0], "quando": 0.05}], GOLD, 1.7))
		game.awoken(f)
		c._tone = f.shot
		f.enter("ult")
		f.play("tro_desperta", 1.0, 0.03)
		game.sound.at("trovao_grande", f.chest(), 1.2)
		game.sound.at("desperta", f.chest(), 1.0)
		game.look.tower(low, 0.5, 6.0, 5.0, GOLD[1], 0.7)
		game.look.mark(low, 9.0, game.look.Light.Mark.WEB, GOLD[2], 1.0, -1.0, 10.0)
		game.fx.smoke(low + up * 0.2, Color("fff6e4"), 18, 2.4, 1.4, 2.4, 0.5)
		game.shake(1.0)
		game.map.board(tr(Rules.FORMS[f.skin].nome), GOLD[2], 1.9)
		game.hud.flash_word(f.team, tr(Rules.FORMS[f.skin].nome))
		game.map.cheer(1.0)
		c._shove(ahead)
		var node := Node3D.new()
		c.add_child(node)
		game.look.act(node, 1.7, func(_n: Node3D, k: float, _d: float) -> void:
			if is_instance_valid(f) and c._kind == "desperta":
				f.position.y = 1.05 * sin(PI * pow(k, 0.50)))
		c._shot(low + ahead * 2.7 + side * 0.5 + up * 0.7, low + ahead * 3.5 + side * 1.3 + up * 0.5, c._of(f, 1.0), c._of(f, 1.05), 1.02, 52.0)],
	[3.42, func(): f.play(game.marks.SIGN[f.kit.escola], 1.0, 0.10)],
	[3.66, func():
		# Volta-se para nós, com os tambores acesos, e a câmara recua até se ver o céu todo.
		game.mood(f, 1)
		c._shot(low - ahead * 2.0 + side * 0.8 + up * 0.85, low - ahead * 4.8 + side * 1.8 + up * 1.5, c._of(f, 1.05), low + ahead * 2.4 + up * 1.5, 1.28, 56.0)]]
	# As três pancadas, no escuro: a cada uma acendem-se dois tambores dos antigos.
	for k in 3:
		beats.append([0.18 + 0.56 * k, func():
			for n in 2:
				_strike(f, k * 2 + n, true)
			game.sound.at("taiko", f.chest(), 1.2, 0.72 + 0.06 * k)
			game.look.ring(low + up * 0.08, 0.4, 2.6 + 0.8 * k, 0.07, GOLD[1], 0.45)
			game.fx.glow(low + up * 1.0, GOLD[1], 1.8 + 0.5 * k, 0.22, 1.2)
			game.shake(0.22 + 0.08 * k)])
	for k in 3:
		beats.append([1.92 + 0.08 * k, func():
			var tip: Vector3 = f.limb_ends("r")[1]
			game.look.bolts.stroke([tip + Vector3(randf_range(-1.5, 1.5), 8.0, randf_range(-1.5, 1.5)), tip], 0.05 + 0.04 * k, GOLD[1], 0.16, 0.5)
			game.fx.glow(tip, GOLD[1], 1.0 + 0.4 * k, 0.12, 1.5)
			game.sound.at("raio", tip, 0.7, 1.3 + 0.1 * k)])
	for n in EIGHT:
		beats.append([2.72 + 0.080 * n, func():
			_strike(f, n, true)
			game.sound.at("taiko", f.chest(), 0.8, 0.80 + 0.06 * n)
			game.forms.world.pulse(low, 0.5 + 0.06 * n)])
	beats.append([3.50, func():
		for n in EIGHT:
			_strike(f, n, false)])
	beats.sort_custom(func(a, b): return a[0] < b[0])
	return [beats, 4.95]
