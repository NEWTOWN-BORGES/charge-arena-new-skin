extends Node3D
## O que se vê de cada abilidade e de cada ultimate do TÁTICO: as formas de luz, as partículas e as peças do jogo original
## (light_shapes.gd, laser_bolts.gd, fx.gd, robots.gd) à escala da 1.ª pessoa. Aqui nada decide nada: quem fere, tapa ou cura
## é tactic_abilities.gd, que chama isto em todos os telemóveis com o mesmo sítio e o mesmo acaso.

const Light = preload("res://scripts/presentation/light_shapes.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const Bolts = preload("res://scripts/presentation/laser_bolts.gd")
const StarChart = preload("res://scripts/presentation/star_chart.gd")
const Wings = preload("res://scripts/presentation/wings.gd")
const Shards = preload("res://scripts/presentation/shards.gd")
const Floater = preload("res://scripts/presentation/floater.gd")
const Map = preload("res://scripts/fps/tactic_map.gd")
const SHIELD = preload("res://shaders/fx_shield.gdshader")
const PALE := Color("fff6e4")
const SOOT := Color("4a433e")

var game
var fx
var bolts
var burns := Callable()             # em que sítios o chão pode ficar queimado (sem isto: em todos)
var _acts: Array = []              # {node, t, life, step}
var _wait: Array = []              # {t, call}
var _auras := {}                   # "id/género" -> o ato que segue o robô
var _dice := RandomNumberGenerator.new()
var _tower: ArrayMesh
var _hedge: Mesh
var _leaves: Material

func setup(p_game) -> void:
	game = p_game
	fx = game.fx
	bolts = Bolts.new()
	add_child(bolts)
	bolts.warm(Vector3(0, -40, 0))

func clear() -> void:
	for a in _acts:
		if is_instance_valid(a.node):
			a.node.queue_free()
	_acts = []
	_wait = []
	_auras = {}
	bolts.clear()

func tick(dt: float) -> void:
	for k in range(_wait.size() - 1, -1, -1):
		var w: Dictionary = _wait[k]
		w.t -= dt
		if w.t <= 0.0:
			_wait.remove_at(k)
			(w.call as Callable).call()
	for k in range(_acts.size() - 1, -1, -1):
		var a: Dictionary = _acts[k]
		a.t += dt
		if not is_instance_valid(a.node) or a.t >= a.life:
			if is_instance_valid(a.node):
				a.node.queue_free()
			_acts.remove_at(k)
		elif (a.step as Callable).is_valid():
			(a.step as Callable).call(a.node, a.t / a.life, dt)
	bolts.settle(dt)

# ---- as peças de que tudo se faz

func later(seconds: float, call: Callable) -> void:
	_wait.append({"t": seconds, "call": call})

## Um nó que vive `life` segundos; `step(nó, 0..1, dt)` mexe-lhe.
func act(node: Node3D, life: float, step: Callable = Callable()) -> Node3D:
	_acts.append({"node": node, "t": 0.0, "life": life, "step": step})
	if step.is_valid():
		step.call(node, 0.0, 0.0)
	return node

## Acaba com um deles antes do tempo, a apagar-se.
func drop(node) -> void:
	for a in _acts:
		if a.node == node:
			a.t = maxf(a.t, a.life - 0.22)

static func dim(node: Node3D, v: float) -> void:
	var mat = (node as GeometryInstance3D).material_override if node is GeometryInstance3D else null
	if mat is ShaderMaterial:
		mat.set_shader_parameter("fade", v)

func ring(at: Vector3, from: float, to: float, thick: float, color: Color, life: float) -> Node3D:
	var node := Light.ring(self, at, 1.0, thick, color)
	return act(node, life, func(n: Node3D, k: float, _d: float) -> void:
		var r := lerpf(from, to, 1.0 - pow(1.0 - k, 2.2))
		n.scale = Vector3(maxf(r, 0.01), 1.0, maxf(r, 0.01))
		dim(n, minf((1.0 - k) * 1.8, 1.0)))

## Uma marca de energia no chão. `hold`: a que ponto do desenho fica (as zonas que duram); -1 = corre de uma ponta à outra.
func mark(at: Vector3, size: float, style: int, color: Color, life: float, hold := -1.0, cells := 9.0) -> Node3D:
	var node := Light.mark(self, at + Vector3(0, 0.05, 0), Vector2(size, size), style, color, cells)
	var born := 0.5 / life
	var gone := 1.0 - 0.6 / maxf(life, 0.61)
	return act(node, life, func(n: Node3D, k: float, _d: float) -> void:
		var p := k
		if hold >= 0.0:
			p = hold * minf(k / born, 1.0) if k < gone else lerpf(hold, 1.0, (k - gone) / maxf(1.0 - gone, 0.001))
		(n as MeshInstance3D).material_override.set_shader_parameter("progress", p)
		dim(n, minf((1.0 - k) * maxf(3.0, life * 1.6), 1.0)))

func beam(a: Vector3, b: Vector3, radius: float, color: Color, life: float, coil := 0.0) -> Node3D:
	var node := Light.bar(self, a, b, radius, color)
	if coil > 0.0:
		node.material_override.set_shader_parameter("coil", coil)
	return act(node, life, func(n: Node3D, k: float, _d: float) -> void: dim(n, minf((1.0 - k) * 2.2, 1.0)))

## Uma coluna de luz a sair do chão.
func pillar(at: Vector3, radius: float, tall: float, color: Color, life: float) -> Node3D:
	var node := Light.rod(self, at + Vector3(0, tall * 0.5, 0), radius, tall, color)
	node.material_override.set_shader_parameter("taper", 1.0)
	return act(node, life, func(n: Node3D, k: float, _d: float) -> void: dim(n, minf(k * 12.0, 1.0) * minf((1.0 - k) * 2.0, 1.0)))

## Uma parede de luz redonda, que abre de um raio a outro.
func tower(at: Vector3, from: float, to: float, tall: float, color: Color, life: float) -> Node3D:
	if _tower == null:
		var points := PackedVector3Array()
		var uvs := PackedVector2Array()
		var index := PackedInt32Array()
		for k in 49:
			var way := Vector3(cos(k * TAU / 48.0), 0, sin(k * TAU / 48.0))
			for up in 2:
				points.append(way + Vector3(0, up, 0))
				uvs.append(Vector2(k / 48.0 * 6.0, up))
		for k in 48:
			index.append_array([k * 2, k * 2 + 2, k * 2 + 3, k * 2, k * 2 + 3, k * 2 + 1])
		_tower = Light._mesh(points, uvs, index)
	var node := MeshInstance3D.new()
	node.mesh = _tower
	node.material_override = Light.paint(3, color)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.position = at
	return act(node, life, func(n: Node3D, k: float, _d: float) -> void:
		var r := maxf(lerpf(from, to, 1.0 - pow(1.0 - k, 1.8)), 0.01)
		n.scale = Vector3(r, tall, r)
		dim(n, minf((1.0 - k) * 1.6, 1.0)))

func ball(at: Vector3, size: float, color: Color, life: float, grow := 1.0) -> Node3D:
	var node := Light.ball(self, at, size, color)
	return act(node, life, func(n: Node3D, k: float, _d: float) -> void:
		n.scale = Vector3.ONE * size * 2.2 * lerpf(1.0, grow, k)
		dim(n, minf((1.0 - k) * 2.5, 1.0)))

func shell_of(radius: float, color: Color, strength: float, cells := 9.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 1.0
	mesh.height = 2.0
	mesh.radial_segments = 32
	mesh.rings = 16
	node.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = SHIELD
	mat.set_shader_parameter("tint", color)
	mat.set_shader_parameter("strength", strength)
	mat.set_shader_parameter("cells", cells)
	mat.set_shader_parameter("rise", 0.0)
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale = Vector3.ONE * radius
	add_child(node)
	return node

## Uma cúpula de luz pousada no chão, que sobe, fica e se desfaz.
func dome(at: Vector3, radius: float, color: Color, life: float, strength := 1.0) -> Node3D:
	var node := shell_of(radius, color, strength, 12.0)
	node.position = at
	return act(node, life, func(n: Node3D, k: float, _d: float) -> void:
		var mat: ShaderMaterial = (n as MeshInstance3D).material_override
		mat.set_shader_parameter("rise", minf(k * life / 0.35, 1.0))
		mat.set_shader_parameter("strength", strength * minf((1.0 - k) * life / 0.5, 1.0)))

## Uma pancada na cúpula (ou na bolha): a onda que corre dela.
func ripple(node, at: Vector3) -> void:
	if node is MeshInstance3D and node.material_override is ShaderMaterial:
		node.material_override.set_shader_parameter("ripple_at", at)
		node.material_override.set_shader_parameter("ripple_time", Time.get_ticks_msec() * 0.001)

## A bolha à volta de um robô enquanto dura um poder. O teu não a tem (estavas lá dentro): vês a cor nas bordas do ecrã.
func aura(id: int, kind: String, color: Color, seconds: float, size := 1.12) -> void:
	var key := "%d/%s" % [id, kind]
	if _auras.has(key) and is_instance_valid(_auras[key]):
		_auras[key].queue_free()
	var p = game.pilots[id]
	var node := shell_of(size, color, 0.85)
	_auras[key] = node
	act(node, seconds, func(n: Node3D, k: float, _d: float) -> void:
		var mat: ShaderMaterial = (n as MeshInstance3D).material_override
		n.visible = p.alive and not (p == game.me and not p.third)
		n.global_position = p.global_position + Vector3(0, 0.95, 0)
		n.scale = Vector3(size * 0.86, size, size * 0.86)
		mat.set_shader_parameter("rise", minf(k * seconds / 0.3, 1.0))
		mat.set_shader_parameter("strength", 0.85 * minf((1.0 - k) * seconds / 0.4, 1.0)))

func aura_hit(id: int, kind: String, at: Vector3) -> void:
	var node = _auras.get("%d/%s" % [id, kind])
	if node != null and is_instance_valid(node):
		ripple(node, at)

func piece(parent: Node3D, part: String, paint: Dictionary) -> Array:
	return Robots.prop(game, parent, part, [part], paint)

func paint_of(who) -> Dictionary:
	var paint: Dictionary = Robots.colors(who.skin, game.tone_of(game.info[who.id].team))
	paint["wear"] = 0.3
	return paint

## Uma coisa a voar em arco de um ponto ao outro, com fogo e fumo atrás.
func fly(node: Node3D, from: Vector3, to: Vector3, seconds: float, arc: float, trail: Color, spin := 0.0, smoky := true) -> void:
	if node.get_parent() == null:
		add_child(node)
	node.position = from
	var state := {"was": from, "puff": 0.0}
	act(node, seconds, func(n: Node3D, k: float, d: float) -> void:
		var at := from.lerp(to, k) + Vector3.UP * arc * 4.0 * k * (1.0 - k)
		var way: Vector3 = at - state.was
		n.position = at
		if spin != 0.0:
			n.rotate_x(spin * d)
			n.rotate_z(spin * 0.7 * d)
		elif way.length() > 0.001:
			n.basis = Basis.looking_at(way.normalized(), Vector3.UP if absf(way.normalized().y) < 0.95 else Vector3.RIGHT).scaled(n.basis.get_scale())
		state.was = at
		state.puff -= d
		if state.puff <= 0.0 and d > 0.0:
			state.puff = 0.03
			fx.emit("glow", at, Vector3.ZERO, trail, 0.9, 0.15, 0.3)
			fx.emit("fire", at, -way.normalized() * 1.5, trail, 0.35, 0.8, 0.35, 0.0, 2.0)
			if smoky:
				fx.smoke(at, SOOT, 1, 0.5, 1.2, 0.05, 0.4))

# ---- momentos

## Uma explosão: a do jogo, com a onda e a queimadura no chão.
func explosion(at: Vector3, radius: float, color: Color, big := false) -> void:
	fx.blast(at + Vector3(0, 0.4, 0), color, radius * (0.75 if big else 0.6))
	mark(at, radius * 2.6, Light.Mark.SHOCK, color.lightened(0.2), 0.55)
	if not burns.is_valid() or burns.call(at):
		mark(at, radius * 1.9, Light.Mark.BURN, Color("ff7a2a"), 3.2)
	fx.debris(at + Vector3(0, 0.3, 0), [Color("cfc6ba"), Color("8d7f70"), color], 16 if big else 7, 8.0 if big else 5.5, 0.15, 1.2)
	if big:
		for k in 4:
			later(0.07 * k, func() -> void: fx.fire(at + Vector3(0, 0.6 + k * 0.8, 0), color, 4, radius * (0.55 - k * 0.06), 0.85, radius * 0.2, 2.0))
		tower(at, radius * 0.4, radius * 1.5, 2.4, color, 0.5)
		fx.smoke(at + Vector3(0, 1.0, 0), SOOT, 10, 1.7, 2.4, 1.6, 1.3)
	game.quake(at, 0.9 if big else 0.45)

## O varrimento do VISOR: três arcos de luz que correm em frente.
func scan(at: Vector3, yaw: float, reach: float, color: Color) -> void:
	for k in 3:
		later(k * 0.12, func() -> void:
			var node := Light.curtain(self, at, 1.0, 2.6, color)
			node.rotation.y = yaw
			act(node, 0.75, func(n: Node3D, x: float, _d: float) -> void:
				n.position = at + Basis(Vector3.UP, yaw) * Vector3(0, 0, -reach * x)
				n.scale = Vector3(1.5 + reach * 1.25 * x, 2.6, 1.0)
				dim(n, minf((1.0 - x) * 1.6, 1.0))))
	ring(at + Vector3(0, 0.15, 0), 0.4, 3.0, 0.05, color, 0.5)

## CONTAS FEITAS: a parede de luz que sai do robô e varre a estufa toda, e um farol por cima de cada rival.
func sweep_all(at: Vector3, color: Color, foes: Array, seconds: float) -> void:
	for k in 2:
		later(k * 0.18, func() -> void: tower(at, 1.0, 74.0, 3.4 - k, color, 1.5))
	mark(at, 9.0, Light.Mark.SEAL, color, 1.6)
	fx.star(at + Vector3(0, 1.2, 0), color, 4.0, 0.4)
	for id in foes:
		var p = game.pilots[id]
		var node := Light.rod(self, p.global_position, 0.05, 7.0, color)
		node.material_override.set_shader_parameter("taper", 1.0)
		act(node, seconds, func(n: Node3D, k: float, _d: float) -> void:
			n.visible = p.alive
			n.position = p.global_position + Vector3(0, 5.6, 0)
			dim(n, minf((1.0 - k) * 6.0, 0.85)))

func burst_of_speed(at: Vector3, way: Vector3, color: Color) -> void:
	fx.smoke(at + Vector3(0, 0.3, 0), color, 6, 0.6, 0.55, 0.3, 0.1)
	ring(at + Vector3(0, 0.9, 0), 0.3, 1.5, 0.08, color, 0.28).basis = Basis.looking_at(way, Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)
	for k in 7:
		var side := Vector3(_dice.randf_range(-0.5, 0.5), _dice.randf_range(0.2, 1.7), _dice.randf_range(-0.5, 0.5))
		bolts.stroke([at + side - way * 2.0, at + side + way * 0.6], 0.018, color, 0.25)

## O PISCAR do ECLIPSE: fecha-se num sítio e abre-se no outro.
func blink(from: Vector3, to: Vector3, color: Color) -> void:
	mark(from, 2.6, Light.Mark.VORTEX, color, 0.6)
	ring(from + Vector3(0, 1.0, 0), 1.4, 0.05, 0.10, color, 0.3)
	fx.smoke(from + Vector3(0, 0.9, 0), Color("3a1a55"), 7, 0.8, 0.7, 0.4, 0.2)
	for k in 5:
		fx.glow(from.lerp(to, (k + 0.5) / 5.0) + Vector3(0, 1.0, 0), color, 0.7, 0.16 + k * 0.05)
	bolts.stroke([from + Vector3(0, 1.0, 0), to + Vector3(0, 1.0, 0)], 0.05, color, 0.3, 0.25)
	later(0.06, func() -> void:
		mark(to, 3.4, Light.Mark.SHOCK, color, 0.45)
		tower(to, 0.3, 1.1, 2.4, color, 0.4)
		fx.sparks(to + Vector3(0, 1.0, 0), color, 14, 5.0, 0.07, 0.4)
		fx.smoke(to + Vector3(0, 0.9, 0), Color("3a1a55"), 6, 0.8, 0.7, 0.4, 0.2))

func heal(who_at: Vector3, at: Vector3, color: Color) -> void:
	if who_at.distance_to(at) > 0.6:
		bolts.stroke([who_at + Vector3(0, 1.1, 0), who_at.lerp(at, 0.5) + Vector3(0, 1.9, 0), at + Vector3(0, 1.1, 0)], 0.04, color, 0.5)
	mark(at, 2.4, Light.Mark.BLOSSOM, color, 1.3)
	tower(at, 0.35, 0.8, 2.0, color, 0.8)
	fx.embers(at + Vector3(0, 0.4, 0), color, 10, 1.6, 0.13, 1.0, Vector3.UP, 25.0, 0.8)

## O CLARÃO.
func flare(at: Vector3) -> void:
	fx.star(at, Color.WHITE, 7.0, 0.35)
	fx.glow(at, Color("fff7d8"), 5.0, 0.35, 1.8)
	for k in 9:
		var way: Vector3 = fx.cone_direction(Vector3.UP, 180.0)
		bolts.stroke([at + way * 0.2, at + way * _dice.randf_range(1.5, 3.2)], 0.03, Color("fff3c0"), 0.28)
	fx.sparks(at, Color("fff3c0"), 16, 8.0, 0.08, 0.4)

## O ABALO do MAGNUS: o chão racha em frente e a onda corre.
func quake_line(at: Vector3, way: Vector3, color: Color) -> void:
	for k in 5:
		later(k * 0.055, func() -> void:
			var spot := at + way * (1.4 + k * 2.1)
			spot.y = game.floor_under(spot + Vector3(0, 0.6, 0))
			mark(spot, 2.6 + k * 0.5, Light.Mark.BURN, color, 1.6, -1.0, 7.0)
			fx.debris(spot + Vector3(0, 0.1, 0), [Color("cfc6ba"), Color("8d7f70")], 5, 5.0, 0.16, 0.8)
			fx.smoke(spot + Vector3(0, 0.3, 0), Color("b8a894"), 2, 0.8, 0.8, 0.5, 0.7))
	var wave := Light.curtain(self, at, 1.0, 1.8, color)
	wave.basis = Basis.looking_at(way, Vector3.UP)
	act(wave, 0.42, func(n: Node3D, k: float, _d: float) -> void:
		n.position = at + way * (1.0 + 10.5 * k)
		n.scale = Vector3(1.5 + 7.0 * k, 1.9, 1.0)
		dim(n, minf((1.0 - k) * 1.8, 1.0)))
	mark(at, 5.0, Light.Mark.SHOCK, color, 0.5)
	game.quake(at, 0.7)

## A RAJADA DE AR: lâminas de vento a correr em frente.
func gust(at: Vector3, way: Vector3, color: Color) -> void:
	for k in 5:
		later(k * 0.05, func() -> void:
			var node := Light.curtain(self, at, 1.0, 1.0, color)
			var tall := 1.0 + 0.35 * k
			node.basis = Basis.looking_at(way, Vector3.UP)
			act(node, 0.5, func(n: Node3D, x: float, _d: float) -> void:
				n.position = at + way * (0.6 + 11.0 * x) + Vector3(0, 0.15, 0)
				n.scale = Vector3(1.2 + 6.0 * x, tall + 1.2 * x, 1.0)
				dim(n, minf((1.0 - x) * 1.4, 0.8))))
	for k in 12:
		var side := way.cross(Vector3.UP) * _dice.randf_range(-1.4, 1.4) + Vector3(0, _dice.randf_range(0.3, 2.0), 0)
		later(_dice.randf() * 0.2, func() -> void: bolts.stroke([at + side, at + side * 1.8 + way * _dice.randf_range(5.0, 9.0)], 0.02, Color(color, 0.8), 0.3))
	fx.smoke(at + way * 1.5 + Vector3(0, 0.5, 0), Color("eaf6ff"), 8, 0.9, 0.7, 0.7, 0.2)

## O PULSO DE CHOQUE.
func shock(at: Vector3, radius: float, color: Color) -> void:
	mark(at, radius * 2.1, Light.Mark.WEB, color, 1.0, -1.0, 12.0)
	tower(at, 0.5, radius, 2.2, color, 0.5)
	ring(at + Vector3(0, 1.0, 0), 0.4, radius, 0.03, color.lightened(0.3), 0.45)
	fx.star(at + Vector3(0, 1.0, 0), color.lightened(0.4), 3.4, 0.25)
	for k in 8:
		var a := TAU * k / 8.0 + _dice.randf() * 0.5
		var way := Vector3(cos(a), 0, sin(a))
		bolts.stroke([at + Vector3(0, 1.0, 0), at + way * radius * 0.8 + Vector3(0, 0.3, 0)], 0.045, color, 0.4, 0.45)
	game.quake(at, 0.5)

## O PULSO EMP: uma cúpula de colmeia que abre e desliga tudo.
func emp(at: Vector3, radius: float, color: Color) -> void:
	var node := shell_of(1.0, color, 1.2, 18.0)
	node.position = at + Vector3(0, 0.4, 0)
	act(node, 0.9, func(n: Node3D, k: float, _d: float) -> void:
		var mat: ShaderMaterial = (n as MeshInstance3D).material_override
		mat.set_shader_parameter("rise", 1.0)
		mat.set_shader_parameter("strength", 1.3 * minf((1.0 - k) * 1.6, 1.0))
		n.scale = Vector3.ONE * lerpf(0.4, radius, 1.0 - pow(1.0 - k, 2.0)))
	mark(at, radius * 2.0, Light.Mark.WEB, color, 1.2, -1.0, 14.0)
	fx.star(at + Vector3(0, 1.0, 0), Color("e6f0ff"), 4.5, 0.3)
	game.quake(at, 0.35)

## Uma coisa que se desliga: faíscas e um fio de fumo.
func shut(at: Vector3) -> void:
	fx.sparks(at, Color("a8c8ff"), 16, 5.0, 0.08, 0.5)
	fx.smoke(at, SOOT, 4, 0.6, 1.2, 0.2, 0.6)
	bolts.stroke([at + Vector3(-0.5, 0, 0), at + Vector3(0.5, 0.5, 0)], 0.03, Color("a8c8ff"), 0.4, 0.3)

## O DRENO: a energia a sair do rival para quem lho rouba.
func drain(from, to, color: Color) -> void:
	for k in 6:
		later(k * 0.09, func() -> void:
			if is_instance_valid(from) and is_instance_valid(to):
				var a: Vector3 = from.chest()
				var b: Vector3 = to.mouth() if to == game.me else to.chest()
				bolts.stroke([a, a.lerp(b, 0.5) + Vector3(0, 0.6, 0), b], 0.05, color, 0.18, 0.22)
				fx.emit("glow", a, (b - a) * 1.6, color, 0.35, 0.1, 0.6))
	ring(from.global_position + Vector3(0, 0.2, 0), 1.6, 0.2, 0.08, color, 0.6)

func arrows_up(id: int, color: Color, seconds: float) -> void:
	# Riscos de luz a subir à volta de quem ganhou força.
	var p = game.pilots[id]
	var state := {"t": 0.0}
	var node := Node3D.new()
	add_child(node)
	act(node, seconds, func(_n: Node3D, _k: float, d: float) -> void:
		state.t -= d
		if state.t <= 0.0 and p.alive and not (p == game.me and not p.third):
			state.t = 0.09
			var a := _dice.randf() * TAU
			var at: Vector3 = p.global_position + Vector3(cos(a) * 0.55, _dice.randf_range(0.1, 0.9), sin(a) * 0.55)
			bolts.stroke([at, at + Vector3(0, 0.7, 0)], 0.02, color, 0.3))

## Uma pancada devolvida pelo espelho ou pelos espinhos.
func bounce_back(from: Vector3, to: Vector3, color: Color) -> void:
	bolts.stroke([from, to], 0.035, color, 0.22)
	fx.star(from, color.lightened(0.3), 0.9, 0.15)

# ---- as ultimates a preparar-se

## O selo a fechar-se sobre o robô, a luz a juntar-se-lhe no peito e o gesto próprio de cada um.
func windup(who, skill: String, seconds: float, color: Color) -> void:
	var own: bool = who == game.me and not who.third
	var seal := Light.mark(self, who.global_position, Vector2(3.4, 3.4), Light.Mark.SEAL, color)
	act(seal, seconds + 0.25, func(n: Node3D, k: float, _d: float) -> void:
		n.global_position = who.global_position + Vector3(0, 0.06, 0)
		(n as MeshInstance3D).material_override.set_shader_parameter("progress", k)
		n.scale = Vector3(1, 1, 1) * lerpf(4.6, 2.8, smoothstep(0.0, 0.8, k))
		dim(n, minf(k * 8.0, 1.0) * minf((1.0 - k) * 4.0, 1.0)))
	if not own:
		var heart := Light.ball(self, who.chest(), 0.2, color)
		act(heart, seconds + 0.1, func(n: Node3D, k: float, _d: float) -> void:
			n.global_position = who.chest() + who.ahead() * 0.4
			n.scale = Vector3.ONE * lerpf(0.3, 1.7, k))
	var state := {"t": 0.0}
	var dust := Node3D.new()
	add_child(dust)
	act(dust, seconds, func(_n: Node3D, k: float, d: float) -> void:
		state.t -= d
		if state.t <= 0.0:
			state.t = 0.05
			var a := _dice.randf() * TAU
			var r := lerpf(2.6, 1.2, k)
			var at: Vector3 = who.global_position + Vector3(cos(a) * r, 0.1, sin(a) * r)
			fx.emit("spark", at, Vector3(-cos(a) * 2.0, 3.4, -sin(a) * 2.0), color.lightened(0.2), 0.11, 0.03, 0.55, 0.0, 1.0, 0.1))
	match skill:
		"raio_sol":
			Wings.spread(who.robot, true, seconds + 1.8)
			later(seconds + 1.8, func() -> void:
				if is_instance_valid(who):
					Wings.spread(who.robot, false))
		"singularidade":
			Shards.summon(who.robot, Shards.CALLED)
			later(seconds + 3.0, func() -> void:
				if is_instance_valid(who):
					Shards.summon(who.robot, Shards.REST))
		"trovoada":
			var drums := Node3D.new()
			add_child(drums)
			act(drums, seconds, func(_n: Node3D, k: float, _d: float) -> void:
				if is_instance_valid(who):
					Floater.roll(who.robot, maxf(k, 0.001)))
			later(seconds, func() -> void:
				if is_instance_valid(who):
					Floater.roll(who.robot, 0.0))

## Interrompida: o selo parte-se.
func broken(who) -> void:
	fx.sparks(who.chest(), Color("ff6a6a"), 18, 6.0, 0.08, 0.5)
	ring(who.global_position + Vector3(0, 0.2, 0), 1.6, 2.4, 0.05, Color("ff6a6a"), 0.35)

# ---- as ultimates

func missile(who, to: Vector3, seconds: float, color: Color) -> void:
	var body: Node3D = who.robot
	Robots.open_pod(body)
	var from: Vector3 = body.global_transform * (body.get_meta("pod_mouth", Vector3(0.5, 1.55, -0.3)) as Vector3)
	if who == game.me and not who.third:
		from = who.eye() + who.look_basis() * Vector3(0.5, 0.35, -0.4)
	var node := Node3D.new()
	add_child(node)
	piece(node, "fx_missile", paint_of(who))
	node.scale = Vector3.ONE * 1.3
	fly(node, from, to + Vector3(0, 0.2, 0), seconds, 5.5 + _dice.randf() * 1.5, color)
	fx.star(from, Color("fff0c8"), 1.6, 0.2)
	fx.fire(from, color, 4, 0.5, 0.4, 0.2, 2.0)
	fx.smoke(from, Color("8a8580"), 4, 0.7, 1.0, 0.3, 0.5)

## Onde vai cair: o círculo a fechar-se até à hora.
func landing(at: Vector3, radius: float, seconds: float, color: Color) -> Node3D:
	var node := Light.mark(self, at + Vector3(0, 0.06, 0), Vector2(radius * 2.2, radius * 2.2), Light.Mark.SEAL, Color(color, 0.8), 9.0)
	return act(node, seconds, func(n: Node3D, k: float, _d: float) -> void:
		(n as MeshInstance3D).material_override.set_shader_parameter("progress", k)
		dim(n, minf(k * 6.0, 1.0)))

func sky_map(at: Vector3, radius: float, seconds: float) -> void:
	StarChart.open(self, at + Vector3(0, 7.5, 0), radius, seconds)
	mark(at, radius * 2.2, Light.Mark.SEAL, Color("cbb2ff"), seconds, 0.6)
	tower(at, radius * 0.96, radius, 2.2, Color("9f7cff", 0.6), seconds)

func meteor(at: Vector3, seconds: float, color: Color) -> void:
	var node := Node3D.new()
	add_child(node)
	piece(node, "fx_meteor", {"shell": Color("6b5876"), "glow": Color("ffcf7a"), "wear": 0.6})
	node.scale = Vector3.ONE * _dice.randf_range(1.0, 1.5)
	fly(node, at + Vector3(_dice.randf_range(3.0, 5.0), 13.0, _dice.randf_range(-4.0, -2.0)), at, seconds, 0.0, color, 9.0)

func storm(at: Vector3, radius: float, seconds: float, color: Color) -> void:
	mark(at, radius * 2.1, Light.Mark.WEB, color, seconds + 0.6, 0.5, 12.0)
	tower(at, radius * 0.95, radius, 1.6, Color(color, 0.7), seconds + 0.4)
	var state := {"t": 0.0}
	var node := Node3D.new()
	add_child(node)
	act(node, seconds + 0.2, func(_n: Node3D, _k: float, d: float) -> void:
		state.t -= d
		if state.t <= 0.0:
			state.t = 0.07
			var a := _dice.randf() * TAU
			var r := sqrt(_dice.randf()) * radius
			var top := at + Vector3(cos(a) * r, 8.4 + _dice.randf(), sin(a) * r)
			fx.smoke(top, Color("4b5468"), 1, 2.2, 1.6, 0.6, 0.0)
			if _dice.randf() < 0.4:
				bolts.stroke([top, top + Vector3(_dice.randf_range(-2.5, 2.5), _dice.randf_range(-0.6, 0.4), _dice.randf_range(-2.5, 2.5))], 0.03, color, 0.16, 0.5))

func lightning(at: Vector3, radius: float, color: Color) -> void:
	var top := at + Vector3(_dice.randf_range(-1.5, 1.5), 8.8, _dice.randf_range(-1.5, 1.5))
	bolts.stroke([top, at], 0.13, color, 0.34, 0.55)
	bolts.stroke([top, at], 0.05, Color("f2fbff"), 0.24, 0.4)
	mark(at, radius * 2.8, Light.Mark.WEB, color, 0.6, -1.0, 10.0)
	fx.star(at + Vector3(0, 0.4, 0), Color("f2fbff"), 3.0, 0.2)
	fx.sparks(at + Vector3(0, 0.2, 0), color, 14, 7.0, 0.09, 0.4, Vector3.UP, 75.0, -8.0)
	game.quake(at, 0.4)

## A SINGULARIDADE: a bola negra, o disco de luz à volta e tudo a cair lá para dentro.
func black_hole(at: Vector3, radius: float, seconds: float, color: Color) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	root.position = at
	var core := MeshInstance3D.new()
	var orb := SphereMesh.new()
	orb.radius = 0.5
	orb.height = 1.0
	core.mesh = orb
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color("05020a")
	core.material_override = dark
	root.add_child(core)
	Light.ball(root, Vector3.ZERO, 0.8, Color(color, 0.8))
	var disc := Light.mark(root, Vector3.ZERO, Vector2(4.6, 4.6), Light.Mark.VORTEX, color)
	disc.rotation = Vector3(0.32, 0, 0.16)
	var rim := Light.ring(root, Vector3.ZERO, 0.62, 0.05, Color("ffd9a0"))
	rim.rotation = Vector3(0.32, 0, 0.16)
	var under := Light.mark(self, at - Vector3(0, 1.1, 0), Vector2(radius * 2.0, radius * 2.0), Light.Mark.VORTEX, color)
	act(under, seconds, func(n: Node3D, k: float, _d: float) -> void: dim(n, minf(k * 6.0, 0.8)))
	var state := {"t": 0.0}
	return act(root, seconds, func(n: Node3D, k: float, d: float) -> void:
		var big := smoothstep(0.0, 0.12, k) * lerpf(0.9, 1.5, k)
		n.scale = Vector3.ONE * maxf(big, 0.01) * (1.0 + 0.04 * sin(k * seconds * 24.0))
		disc.rotate_object_local(Vector3.UP, d * 5.0)
		state.t -= d
		if state.t <= 0.0:
			state.t = 0.05
			var a := _dice.randf() * TAU
			var r := radius * _dice.randf_range(0.5, 0.95)
			var from := at + Vector3(cos(a) * r, _dice.randf_range(-0.9, 1.4), sin(a) * r)
			fx.emit("spark", from, (at - from) * 2.4, color.lightened(0.3), 0.14, 0.03, 0.42, 0.0, 0.0, 0.12)
			if _dice.randf() < 0.35:
				bolts.stroke([from, from.lerp(at, 0.5) + Vector3(0, 0.4, 0).rotated(Vector3.UP, a), at], 0.025, color, 0.22))

func collapse(at: Vector3, radius: float, color: Color) -> void:
	var foot := at - Vector3(0, 1.1, 0)
	fx.star(at, Color("fff0f4"), 7.0, 0.35)
	fx.blast(at, color, 3.2)
	mark(foot, radius * 2.8, Light.Mark.SHOCK, color, 0.7)
	tower(foot, 0.6, radius * 1.3, 3.4, color, 0.6)
	ring(at, 0.5, radius * 1.4, 0.03, Color("ffd9e0"), 0.55)
	for k in 10:
		var way: Vector3 = fx.cone_direction(Vector3.UP, 180.0)
		bolts.stroke([at, at + way * 4.5], 0.05, color, 0.35, 0.3)
	game.quake(at, 1.1)

## O RAIO DE SOL: o tubo de luz com os fios enrolados, a coroa na boca e o chão em brasa por onde passa.
func sun(who, seconds: float, color: Color) -> Node3D:
	var node := Light.rod(self, Vector3.ZERO, 0.42, 1.0, color)
	node.material_override.set_shader_parameter("coil", 0.55)
	node.material_override.set_shader_parameter("heat", 1.0)
	var halo := Light.ring(self, Vector3.ZERO, 1.0, 0.09, Color("ff9a3c"))
	# Visto por quem o dispara, o halo fica pequeno e à frente do cano, para não tapar a mira.
	var own: bool = who == game.me and not who.third
	act(halo, seconds, func(n: Node3D, k: float, _d: float) -> void:
		var way: Vector3 = who.aim_way()
		n.global_position = _mouth_of(who) + way * (1.5 if own else 0.6)
		n.basis = (Basis.looking_at(way, Vector3.UP) * Basis(Vector3.RIGHT, PI * 0.5)).scaled(Vector3.ONE * (0.24 if own else 0.7) * (1.0 + 0.17 * sin(k * 60.0)))
		dim(n, minf((1.0 - k) * 5.0, 1.0)))
	var state := {"t": 0.0}
	return act(node, seconds, func(n: Node3D, k: float, d: float) -> void:
		var way: Vector3 = who.aim_way()
		var from := _mouth_of(who)
		var to := from + way * 60.0
		var side := way.cross(Vector3.UP).normalized()
		var girth := (1.0 + 0.10 * sin(k * 90.0)) * minf(k * 10.0, 1.0) * minf((1.0 - k) * 6.0, 1.0)
		n.transform = Transform3D(Basis(side * girth, way * 60.0, side.cross(way) * girth), (from + to) * 0.5)
		state.t -= d
		if state.t <= 0.0:
			state.t = 0.06
			fx.embers(from, Color("fff4d2"), 5, 7.0, 0.2, 0.4, way, 24.0, -1.0)
			var hit: Dictionary = game.map.ray(from + way * _dice.randf_range(3.0, 24.0), from + way * _dice.randf_range(3.0, 24.0) + Vector3(0, -3.0, 0))
			if not hit.is_empty():
				mark(hit.position, 1.8, Light.Mark.BURN, Color("ffb02a"), 1.6)
				fx.fire(hit.position + Vector3(0, 0.2, 0), color, 2, 0.5, 0.4, 0.2, 1.0))

func _mouth_of(who) -> Vector3:
	return who.eye() + who.look_basis() * Vector3(0.22, -0.34, -0.5) if who == game.me and not who.third else who.mouth()

func rocket(who, to: Vector3, seconds: float, color: Color) -> void:
	var from := _mouth_of(who)
	var node := Node3D.new()
	add_child(node)
	piece(node, "fx_rocket", paint_of(who))
	node.scale = Vector3.ONE * 1.25
	fly(node, from, to, seconds, 0.0, color)
	fx.star(from, Color("fff0c8"), 2.4, 0.25)
	fx.smoke(from - who.aim_way() * 0.8, Color("8a8580"), 8, 1.0, 1.4, 0.5, 0.4)
	game.quake(from, 0.5)

func crystal(id: int, color: Color, seconds: float) -> void:
	# Seis cristais descem, rodam à volta do robô e ficam a guardá-lo.
	var p = game.pilots[id]
	aura(id, "cristal", color, seconds, 1.2)
	mark(p.global_position, 3.0, Light.Mark.SEAL, color, 1.0)
	var root := Node3D.new()
	add_child(root)
	var shard := PrismMesh.new()
	shard.size = Vector3(0.18, 0.42, 0.10)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(color.lightened(0.35), 0.9)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for k in 6:
		var one := MeshInstance3D.new()
		one.mesh = shard
		one.material_override = mat
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(one)
	act(root, seconds, func(n: Node3D, k: float, _d: float) -> void:
		var t := k * seconds
		n.visible = p.alive and not (p == game.me and not p.third)
		n.global_position = p.global_position
		for i in 6:
			var a := TAU * i / 6.0 + t * 1.8
			var fall := pow(maxf(1.0 - t / (0.35 + i * 0.06), 0.0), 2.0) * 6.0
			var one: Node3D = n.get_child(i)
			one.position = Vector3(cos(a) * 0.86, 0.95 + 0.25 * sin(t * 3.0 + i) + fall, sin(a) * 0.86)
			one.rotation = Vector3(0.2, -a, 0.0)
			one.scale = Vector3.ONE * minf((1.0 - k) * seconds / 0.4, 1.0))

func pulse_of(id: int, color: Color, seconds: float) -> void:
	# A SOBRECARGA: o coração a bater no chão e eletricidade a correr pelo corpo.
	var p = game.pilots[id]
	aura(id, "sobrecarga", color, 0.9, 1.15)
	mark(p.global_position, 3.4, Light.Mark.SEAL, color, 0.9)
	var state := {"beat": 0.0, "arc": 0.0}
	var node := Node3D.new()
	add_child(node)
	act(node, seconds, func(_n: Node3D, _k: float, d: float) -> void:
		if not p.alive:
			return
		state.beat -= d
		state.arc -= d
		if state.beat <= 0.0:
			state.beat = 0.75
			ring(p.global_position + Vector3(0, 0.08, 0), 0.4, 1.7, 0.07, color, 0.5)
		if state.arc <= 0.0 and not (p == game.me and not p.third):
			state.arc = 0.16
			var a := _dice.randf() * TAU
			var at: Vector3 = p.global_position + Vector3(cos(a) * 0.4, _dice.randf_range(0.3, 1.2), sin(a) * 0.4)
			bolts.stroke([at, at + Vector3(_dice.randf_range(-0.4, 0.4), 0.6, _dice.randf_range(-0.4, 0.4))], 0.022, color, 0.16, 0.14))

func garden(at: Vector3, radius: float, seconds: float, color: Color) -> Node3D:
	tower(at, 0.4, radius, 2.6, color, 0.9)
	pillar(at, 0.5, 6.0, color, 1.2)
	var state := {"t": 0.0}
	var petals := Node3D.new()
	add_child(petals)
	act(petals, seconds, func(_n: Node3D, _k: float, d: float) -> void:
		state.t -= d
		if state.t <= 0.0:
			state.t = 0.14
			var a := _dice.randf() * TAU
			var r := sqrt(_dice.randf()) * radius
			fx.emit("glow", at + Vector3(cos(a) * r, 0.1, sin(a) * r), Vector3(0, 0.9, 0), [color, Color("ffb0d8"), Color("fff2b0")][_dice.randi() % 3], 0.16, 0.05, 1.4, -0.2))
	return mark(at, radius * 2.1, Light.Mark.BLOSSOM, color, seconds, 0.7, 13.0)

# ---- a âncora do GANCHO

func _bar(parent: Node3D, at: Vector3, size: Vector3, mat: Material, turn := Vector3.ZERO) -> void:
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	node.mesh = box
	node.material_override = mat
	node.position = at
	node.rotation = turn
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)

func anchor(who, to: Vector3, out: float, back: float, color: Color) -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color("5b6270")
	iron.metallic = 0.6
	iron.roughness = 0.45
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color("ffcf5a")
	gold.metallic = 0.5
	gold.roughness = 0.35
	var root := Node3D.new()
	add_child(root)
	_bar(root, Vector3(0, 0, 0.1), Vector3(0.13, 0.13, 1.3), iron)
	_bar(root, Vector3(0, 0, 0.62), Vector3(0.86, 0.09, 0.10), gold)
	for s in [-1.0, 1.0]:
		_bar(root, Vector3(s * 0.26, 0, -0.52), Vector3(0.14, 0.12, 0.66), iron, Vector3(0, s * -0.95, 0))
		_bar(root, Vector3(s * 0.50, 0, -0.30), Vector3(0.30, 0.14, 0.18), gold, Vector3(0, s * 0.5, 0))
	var links := MultiMesh.new()
	links.transform_format = MultiMesh.TRANSFORM_3D
	var link := TorusMesh.new()
	link.inner_radius = 0.035
	link.outer_radius = 0.075
	link.rings = 10
	link.ring_segments = 5
	links.mesh = link
	links.instance_count = 160
	var chain := MultiMeshInstance3D.new()
	chain.multimesh = links
	chain.material_override = iron
	chain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	chain.custom_aabb = AABB(Vector3.ONE * -60.0, Vector3.ONE * 120.0)
	add_child(chain)
	var state := {"hit": false}
	var from := _mouth_of(who)
	act(root, out + back, func(n: Node3D, k: float, _d: float) -> void:
		var t := k * (out + back)
		var hand := _mouth_of(who) if is_instance_valid(who) else from
		var at := hand.lerp(to, minf(t / out, 1.0)) if t < out else to.lerp(hand, smoothstep(0.0, 1.0, (t - out) / back))
		var way := (to - hand).normalized()
		n.position = at
		n.basis = Basis.looking_at(way, Vector3.UP) * Basis(Vector3.BACK, t * 5.0 if t < out else 0.0)
		if t >= out and not state.hit:
			state.hit = true
			fx.star(to, Color("fff0c8"), 2.6, 0.25)
			mark(to, 5.0, Light.Mark.SHOCK, color, 0.5)
			fx.debris(to, [Color("cfc6ba"), Color("8d7f70")], 10, 6.0, 0.14, 0.9)
			game.quake(to, 0.6)
		var tail := at + n.basis.z * 0.75
		var length := hand.distance_to(tail)
		var count := clampi(int(length / 0.13), 0, links.instance_count)
		var sag := (1.0 - minf(t / out, 1.0)) * 0.5 if t < out else 0.0
		for i in links.instance_count:
			if i >= count:
				links.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))
				continue
			var x := (i + 0.5) / float(count)
			var spot := hand.lerp(tail, x) - Vector3(0, sag * 4.0 * x * (1.0 - x), 0)
			links.set_instance_transform(i, Transform3D(Basis.looking_at(way, Vector3.UP) * Basis(Vector3.BACK, PI * 0.5 * (i % 2)), spot)))
	act(chain, out + back)

# ---- o que fica no mapa

func fire_pool(at: Vector3, radius: float, seconds: float) -> Node3D:
	mark(at, radius * 2.4, Light.Mark.SHOCK, Color("ffb05a"), 0.4)
	return mark(at, radius * 2.2, Light.Mark.BURN, Color("ff7a2a"), seconds, 0.12, 8.0)

func gravity_well(at: Vector3, radius: float, seconds: float, color: Color) -> Node3D:
	dome(at, radius, color, seconds, 0.35)
	var state := {"t": 0.0}
	var dust := Node3D.new()
	add_child(dust)
	act(dust, seconds, func(_n: Node3D, _k: float, d: float) -> void:
		state.t -= d
		if state.t <= 0.0:
			state.t = 0.16
			var a := _dice.randf() * TAU
			var r := sqrt(_dice.randf()) * radius * 0.9
			fx.emit("debris", at + Vector3(cos(a) * r, 0.1, sin(a) * r), Vector3(0, 1.1, 0), [Color("cfc6ba"), color][_dice.randi() % 2], 0.11, 0.0, 1.5, 0.0, 0.2, 0.0, 0.0, 3.0)
			ring(at + Vector3(0, 0.12, 0), radius, 0.3, 0.02, Color(color, 0.5), 1.2) if _dice.randf() < 0.18 else null)
	return mark(at, radius * 2.0, Light.Mark.VORTEX, color, seconds, 0.5)

func acid_pool(at: Vector3, radius: float, seconds: float, color: Color) -> Node3D:
	fx.sparks(at + Vector3(0, 0.2, 0), color, 14, 5.0, 0.12, 0.5, Vector3.UP, 70.0, -12.0)
	return mark(at, radius * 2.4, Light.Mark.ACID, color, seconds, 0.45)

## O GELO: a geada no chão e uma coroa de cristais a romper.
func ice_field(at: Vector3, radius: float, seconds: float, color: Color) -> Node3D:
	var spikes := MultiMesh.new()
	spikes.transform_format = MultiMesh.TRANSFORM_3D
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0
	cone.bottom_radius = 0.17
	cone.height = 1.0
	cone.radial_segments = 6
	cone.rings = 1
	spikes.mesh = cone
	spikes.instance_count = 22
	var places := []
	for k in 22:
		var a := TAU * k / 22.0 + _dice.randf_range(-0.12, 0.12)
		var r := radius * (_dice.randf_range(0.80, 0.98) if k % 3 != 0 else _dice.randf_range(0.2, 0.7))
		places.append([Vector3(cos(a) * r, 0, sin(a) * r), Vector3(sin(a) * 0.3, _dice.randf() * TAU, -cos(a) * 0.3), _dice.randf_range(0.5, 1.25) * (1.0 if k % 3 != 0 else 0.45), _dice.randf() * 0.25])
	var node := MultiMeshInstance3D.new()
	node.multimesh = spikes
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("d8f2ff")
	mat.emission_enabled = true
	mat.emission = Color("7fc8f0")
	mat.emission_energy_multiplier = 0.5
	mat.roughness = 0.15
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.position = at
	act(node, seconds, func(_n: Node3D, k: float, _d: float) -> void:
		var t := k * seconds
		for i in 22:
			var p: Array = places[i]
			var up := clampf((t - float(p[3])) / 0.18, 0.0, 1.0) * minf((1.0 - k) * seconds / 0.35, 1.0)
			var tall: float = maxf(float(p[2]) * up, 0.001)
			spikes.set_instance_transform(i, Transform3D(Basis.from_euler(p[1]).scaled_local(Vector3(maxf(up, 0.001), tall, maxf(up, 0.001))), (p[0] as Vector3) + Vector3(0, tall * 0.45, 0))))
	fx.smoke(at + Vector3(0, 0.4, 0), Color("e6f6ff"), 10, 1.2, 1.6, radius * 0.6, 0.2)
	fx.star(at + Vector3(0, 0.6, 0), color, 3.0, 0.3)
	return mark(at, radius * 2.2, Light.Mark.FROST, color, seconds, 0.6)

## A ARMADILHA: um disco com um anel a rodar. Aos rivais quase não se vê.
func trap(at: Vector3, color: Color, friend: bool) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	root.position = at
	var puck := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.16
	disc.bottom_radius = 0.20
	disc.height = 0.06
	disc.radial_segments = 14
	puck.mesh = disc
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("3a3f4a")
	mat.metallic = 0.5
	puck.material_override = mat
	puck.position.y = 0.03
	root.add_child(puck)
	var halo := Light.ring(root, Vector3(0, 0.07, 0), 0.5, 0.03, Color(color, 0.9 if friend else 0.22))
	var spin := root.create_tween().set_loops()
	spin.tween_property(halo, "scale", Vector3(1.15, 1, 1.15), 0.7).set_trans(Tween.TRANS_SINE)
	spin.tween_property(halo, "scale", Vector3(0.8, 1, 0.8), 0.7).set_trans(Tween.TRANS_SINE)
	return root

func trap_snap(at: Vector3, color: Color) -> void:
	fx.blast(at + Vector3(0, 0.4, 0), color, 0.9)
	tower(at, 0.3, 1.3, 1.8, color, 0.5)
	for k in 5:
		var a := TAU * k / 5.0
		bolts.stroke([at + Vector3(cos(a), 0.05, sin(a)), at + Vector3(0, 1.2, 0)], 0.03, color, 0.5, 0.12)

## O MURO VIVO do BROTO: a sebe da estufa, a crescer do chão.
func hedge(body: Node3D, wide: float, tall: float) -> void:
	if _hedge == null:
		_hedge = Map._malhas("pecas")["p_sebe_a"]
		_leaves = game.map._cozido("pecas", true)
	for side in [0.0, PI]:
		for k in 3:
			var node := MeshInstance3D.new()
			node.mesh = _hedge
			node.material_override = _leaves
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.rotation.y = side
			body.add_child(node)
			var x: float = (k - 1) * wide / 3.0
			node.position = Vector3(x, -tall * 0.5 - tall * 0.34, 0) + Basis(Vector3.UP, side) * Vector3(0, 0, 0.42)
			node.scale = Vector3(wide / 6.0, 0.02, 0.55)
			var grow := node.create_tween()
			grow.tween_property(node, "scale:y", tall * 1.34 / 3.05, 0.45 + 0.08 * k).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var foot := body.global_position - Vector3(0, tall * 0.5, 0)
	for k in 14:
		var spot := foot + body.global_basis.x * _dice.randf_range(-wide * 0.5, wide * 0.5)
		fx.emit("glow", spot + Vector3(0, 0.2, 0), Vector3(_dice.randf_range(-1, 1), _dice.randf_range(1.5, 3.5), _dice.randf_range(-1, 1)), [Color("9fe37a"), Color("5fae3c"), Color("ffb0d8")][k % 3], 0.18, 0.05, 1.0, -3.0, 1.0)

## O MURO DE FERRO e as MURALHAS: os blocos de aço do jogo a subir, um a seguir ao outro. `slots`: onde fica cada bloco (x).
func steel(body: Node3D, slots: Array, wide: float, tall: float, team: int) -> void:
	var tone: Color = game.tone_of(team)
	for k in slots.size():
		var node := Node3D.new()
		body.add_child(node)
		var meshes := piece(node, "fx_wall_block", {"shell": Color("5b6573"), "metal": Color("9aa7b5"), "glow": tone, "dark": Color("262b36"), "wear": 0.55})
		var size := Vector3(0.5, 0.6, 0.34)
		if not meshes.is_empty():
			size = (meshes[0].mesh as Mesh).get_aabb().size
		var fit := Vector3(wide / maxf(size.x, 0.05), tall / maxf(size.y, 0.05), 0.42 / maxf(size.z, 0.05))
		node.position = Vector3(slots[k], -tall * 1.6, 0)
		node.scale = fit
		var up := node.create_tween()
		up.tween_interval(0.035 * k)
		up.tween_property(node, "position:y", -tall * 0.5, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var foot := body.global_position - Vector3(0, tall * 0.5, 0)
	fx.smoke(foot + Vector3(0, 0.2, 0), Color("b8b0a4"), 8, 0.8, 0.9, 1.8, 0.4)
	fx.sparks(foot + Vector3(0, 0.2, 0), Color("ffd08a"), 14, 5.0, 0.07, 0.4, Vector3.UP, 80.0, -9.0)

func crumble(body: Node3D, color: Color) -> void:
	fx.debris(body.global_position, [color, color.darkened(0.3)], 14, 4.0, 0.2, 1.0)
	fx.smoke(body.global_position, color.lightened(0.2), 8, 1.0, 1.0, 1.6, 0.3)

# ---- a torre do ROSCA e o drone

const HINGE := Vector3(0, 0.3, 0.15)
const AXIS := Vector3(0, 0.6, 0.06)

## A sentinela do ROSCA (as peças roscan_sentry_*), a desdobrar-se onde cai. Devolve {node, gun, pitch, rotor}.
func sentry(at: Vector3, team: int, size: float) -> Dictionary:
	var tone: Color = game.tone_of(team)
	var paint: Dictionary = Robots.colors(6, tone)
	paint["glow"] = tone.lightened(0.25)
	paint["wear"] = 0.3
	var part := func(parent: Node3D, what: String) -> Node3D:
		var node := Node3D.new()
		parent.add_child(node)
		if what != "":
			piece(node, "roscan_sentry_" + what, paint.duplicate())
		return node
	var root := Node3D.new()
	add_child(root)
	root.position = at
	root.scale = Vector3.ONE * size
	var base: Node3D = part.call(root, "base")
	var legs := []
	for k in 3:
		var turn: Node3D = part.call(base, "")
		turn.rotation.y = PI + TAU / 3.0 * k
		var hinge: Node3D = part.call(turn, "leg")
		hinge.position = HINGE
		legs.append(hinge)
	var drum: Node3D = part.call(root, "body")
	var gun: Node3D = part.call(drum, "")
	var pitch: Node3D = part.call(gun, "")
	pitch.position = AXIS
	var rotor: Node3D = part.call(pitch, "gun")
	base.position.y = -0.24
	drum.position.y = -0.24
	pitch.rotation.x = -PI * 0.5
	var open := root.create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for hinge in legs:
		hinge.rotation.x = deg_to_rad(-100.0)
		open.tween_property(hinge, "rotation:x", 0.0, 0.42)
	open.tween_property(base, "position:y", 0.0, 0.42)
	open.tween_property(drum, "position:y", 0.0, 0.42)
	open.tween_property(pitch, "rotation:x", 0.0, 0.36).set_delay(0.28)
	mark(at, 2.6 * size, Light.Mark.SEAL, tone, 0.9)
	Light.ring(root, Vector3(0, 0.06, 0), 0.62, 0.03, Color(tone, 0.8))
	fx.smoke(at + Vector3(0, 0.2, 0), Color("b8b0a4"), 5, 0.6, 0.8, 0.4, 0.3)
	return {"node": root, "gun": gun, "pitch": pitch, "rotor": rotor}

func drone(team: int) -> Dictionary:
	var tone: Color = game.tone_of(team)
	var paint := {"shell": Color("eef2f7"), "trim": Color("39424f"), "dark": Color("20262f"), "metal": Color("aab5c2"), "rubber": Color("14181e"), "hazard": Color("ffb21a"), "team": tone, "glow": tone.lightened(0.35), "wear": 0.2}
	var root := Node3D.new()
	add_child(root)
	var hull := Node3D.new()
	hull.scale = Vector3.ONE * 0.95
	root.add_child(hull)
	piece(hull, "drone_corpo", paint.duplicate())
	var rotors := []
	for k in 4:
		var one := Node3D.new()
		var a := deg_to_rad(45.0 + 90.0 * k)
		one.position = Vector3(cos(a), 0, sin(a)) * 0.335        # tools/blender/drone.py, HUB
		hull.add_child(one)
		piece(one, "drone_helice", paint.duplicate())
		rotors.append(one)
	var gun := Node3D.new()
	gun.position = Vector3(0, -0.165, -0.06)
	hull.add_child(gun)
	piece(gun, "drone_canhao", paint.duplicate())
	Light.ball(root, Vector3(0, -0.12, 0), 0.2, Color(tone, 0.8))
	return {"node": root, "gun": gun, "rotors": rotors}
