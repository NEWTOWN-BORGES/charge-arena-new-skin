extends Node3D
## O rasto de uma lâmina: um crescente grosso, em bico na cauda e largo ao pé da espada, em faixas de cor (branco por fora, depois a
## cor quente, a do robô e a mais funda por dentro) e com um halo à volta. Fica inteiro no ar enquanto o mundo está parado no
## impacto e depois a cauda corre atrás da lâmina.
##
## Aqui só se guardam os sítios por onde a lâmina passou; quem os transforma num arco é o shader (fight_crescente.gdshader).

const SHADER := preload("res://shaders/fight_crescente.gdshader")
const Video = preload("res://scripts/settings/video_settings.gd")
const LIFE := 0.135                    # segundos que cada sítio fica no ar
const MOST := 14                       # sítios por arco (o mesmo número está no shader)
const SLOTS := 3                       # arcos ao mesmo tempo
const FACING := 0.66                   # quanto um corte se vira para a câmara, pelo menos (0 = de perfil, 1 = de frente)
const SWEEP := 3.5                     # radianos de arco, no máximo: mais do que isto fecha-se em anel e já não se vê para onde vai
static var _grid: ArrayMesh

var width := 0.62
var _arcs: Array = []                  # cada arco: {dots: [[ombro, para onde aponta a lâmina, ponta, idade, mão]], side, turn, set}
var _nodes: Array = []

func _init() -> void:
	top_level = true
	if _grid == null:
		_grid = _make_grid(36 if Video.is_a15_build() else 48)
	for k in SLOTS:
		var node := MeshInstance3D.new()
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		node.mesh = _grid
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-40, -4, -40), Vector3(80, 40, 80))
		node.visible = false
		add_child(node)
		_nodes.append(node)

static func _make_grid(many: int) -> ArrayMesh:
	var spots := PackedVector3Array()
	var uv := PackedVector2Array()
	var index := PackedInt32Array()
	for k in many + 1:
		for row in 4:
			spots.append(Vector3.ZERO)
			uv.append(Vector2(k / float(many), row))
			if k < many and row < 3:
				var a := k * 4 + row
				index.append_array([a, a + 1, a + 4, a + 1, a + 5, a + 4])
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = spots
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return out

func paint(tones: Array) -> void:
	for node in _nodes:
		for k in 4:
			node.material_override.set_shader_parameter(["fora", "perto", "meio", "dentro"][k], tones[k])

## A lâmina passou por aqui: do ombro (à volta do qual roda) à base e à ponta.
func add(heart: Vector3, inner: Vector3, outer: Vector3) -> void:
	var dot := [heart, (outer - inner).normalized(), outer, 0.0, (inner - heart).normalized()]
	if not _arcs.is_empty():
		var dots: Array = _arcs.back().dots
		var last: Array = dots.back()
		var step: Vector3 = outer - last[2]
		var travel := step.length_squared()
		if travel < 0.03 * 0.03:
			return
		if travel < 2.8 * 2.8 and last[3] < 0.09:
			var turned: bool = dots.size() > 1 and step.normalized().dot((last[2] - dots[dots.size() - 2][2]).normalized()) < -0.30
			if turned:
				dots = [[last[0], last[1], last[2], 0.0, last[4]]]      # voltou para trás: é outro corte
				_arcs.append(_arc(dots))
			_bridge(dots, dot)
			dots.append(dot)
			while dots.size() > MOST:
				dots.pop_front()
			return
	_arcs.append(_arc([dot]))

func _arc(dots: Array) -> Dictionary:
	return {"dots": dots, "side": 0.0, "turn": Basis.IDENTITY, "set": false}

## Entre duas imagens a lâmina pode dar meia volta: metem-se os sítios do meio, pelo lado por onde a mão passou.
func _bridge(dots: Array, dot: Array) -> void:
	var last: Array = dots.back()
	var from: Vector3 = ((last[2] as Vector3) - (last[0] as Vector3))
	var to: Vector3 = ((dot[2] as Vector3) - (dot[0] as Vector3))
	var a := from.normalized()
	var b := to.normalized()
	var wide := a.angle_to(b)
	if wide < 0.85:
		return
	var mid := (a + b + ((last[4] as Vector3) + (dot[4] as Vector3)) * smoothstep(1.4, 2.8, wide)).normalized()
	if mid.length() < 0.5:
		return
	var parts := 4 if wide > 1.7 else 2
	for k in range(1, parts):
		var x := k / float(parts)
		var way := (a.slerp(mid, x * 2.0) if x <= 0.5 else mid.slerp(b, x * 2.0 - 1.0)).normalized()
		var heart: Vector3 = (last[0] as Vector3).lerp(dot[0], x)
		var blade: Vector3 = (last[1] as Vector3).lerp(dot[1], x)
		blade = blade.normalized() if blade.length() > 0.3 else way
		dots.append([heart, blade, heart + way * lerpf(from.length(), to.length(), x), lerpf(last[3], 0.0, x), (last[4] as Vector3).lerp(dot[4], x)])

func clear() -> void:
	_arcs.clear()
	for node in _nodes:
		node.visible = false

## Para onde ia a lâmina no fim do último arco.
func way() -> Vector3:
	if _arcs.is_empty() or _arcs.back().dots.size() < 2:
		return Vector3.ZERO
	var dots: Array = _arcs.back().dots
	return ((dots.back()[2] as Vector3) - (dots[dots.size() - 2][2] as Vector3)).normalized()

## `real`: o tempo a sério. Um corte antigo não espera pelo mundo parado: sai para deixar ver o novo.
func tick(dt: float, real: float) -> void:
	if _arcs.is_empty():
		return
	var alive: Array = []
	for arc in _arcs:
		var dots: Array = arc.dots
		var step := dt if is_same(arc, _arcs.back()) else maxf(dt, real)
		for d in dots:
			d[3] += step
		while dots.size() > 1 and float(dots[1][3]) > LIFE:
			dots.pop_front()
		var swept := 0.0
		for k in range(dots.size() - 1, 0, -1):
			swept += ((dots[k][2] as Vector3) - (dots[k][0] as Vector3)).angle_to((dots[k - 1][2] as Vector3) - (dots[k - 1][0] as Vector3))
			if swept > SWEEP:
				arc.dots = dots.slice(k)
				dots = arc.dots
				break
		if swept > 1.9:
			arc.set = true
		if dots.size() > 1 or float(dots[0][3]) <= LIFE:
			alive.append(arc)
	_arcs = alive if alive.size() <= SLOTS else alive.slice(-SLOTS)

## Põe os arcos no shader: depois de a lâmina estar no sítio desta imagem.
func show_arcs() -> void:
	for k in SLOTS:
		var node: MeshInstance3D = _nodes[k]
		var ready: bool = k < _arcs.size() and _arcs[k].dots.size() > 1
		if node.visible != ready:
			node.visible = ready
		if ready:
			_feed(node.material_override, _arcs[k])

func _feed(mat: ShaderMaterial, arc: Dictionary) -> void:
	var dots: Array = arc.dots
	var n := dots.size()
	var hearts := PackedVector4Array()
	var arms := PackedVector4Array()
	var blades := PackedVector4Array()
	# Os uniformes são fixos, mas o shader só lê os pontos até "quantos".
	hearts.resize(MOST)
	arms.resize(MOST)
	blades.resize(MOST)
	var long := 0.0
	var gone := PackedFloat32Array()
	for k in n:
		if k > 0:
			long += (dots[k][2] as Vector3).distance_to(dots[k - 1][2])
		gone.append(long)
	var sheet := Vector3.ZERO              # a perpendicular ao plano do corte
	for k in n:
		var d: Array = dots[k]
		var heart: Vector3 = d[0]
		var arm: Vector3 = (d[2] as Vector3) - heart
		var far := arm.length()
		arm = arm / maxf(far, 0.001)
		hearts[k] = Vector4(heart.x, heart.y, heart.z, gone[k] / maxf(long, 0.001))
		arms[k] = Vector4(arm.x, arm.y, arm.z, far)
		var b: Vector3 = d[1]
		blades[k] = Vector4(b.x, b.y, b.z, 0)
		if k > 0 and not arc.set:
			sheet += ((dots[k][2] as Vector3) - (dots[k - 1][2] as Vector3)).cross(arm)
	var first := 0.0
	if float(dots[0][3]) > LIFE:
		first = clampf((float(dots[0][3]) - LIFE) / maxf(float(dots[0][3]) - float(dots[1][3]), 0.0001), 0.0, 0.98)
	mat.set_shader_parameter("ombro", hearts)
	mat.set_shader_parameter("braco", arms)
	mat.set_shader_parameter("gume", blades)
	mat.set_shader_parameter("quantos", n)
	mat.set_shader_parameter("cauda", first)
	# Afina a lâmina e o halo juntos. Usa só a parte do arco que ainda se vê
	# para não saltar de largura ao retirar o ponto mais antigo.
	var visible_length := maxf(long - first * gone[1], 0.0)
	var fade := 1.0 - smoothstep(LIFE * 0.15, LIFE, float(dots.back()[3]))
	var open := smoothstep(0.0, 1.55, visible_length) * fade
	mat.set_shader_parameter("largura", width * open)
	mat.set_shader_parameter("halo", 0.24 * open)
	# A inclinação acerta-se enquanto o corte abre e depois fica: o crescente não anda a rodar sozinho.
	if not arc.set:
		arc.turn = _lay(arc, sheet, dots[n - 1])
	mat.set_shader_parameter("deita", arc.turn)

## Visto de perfil, um corte era só uma linha. Roda-o à volta da lâmina, que assim fica no sítio, até se ver o crescente; e se ela
## aponta para o fundo do ecrã, em que rodar à volta dela nada abre, inclina-se o resto pelo caminho mais curto.
func _lay(arc: Dictionary, sheet: Vector3, head: Array) -> Basis:
	var cam := get_viewport().get_camera_3d()
	if cam == null or sheet.length() < 0.01:
		return Basis.IDENTITY
	var axis: Vector3 = ((head[2] as Vector3) - (head[0] as Vector3)).normalized()
	var normal := sheet.normalized()
	var view: Vector3 = (cam.global_position - (head[0] as Vector3)).normalized()
	if arc.side == 0.0:
		arc.side = -1.0 if normal.dot(view) < -0.15 else 1.0
	view *= float(arc.side)
	var out := Basis.IDENTITY
	var across := normal - axis * normal.dot(axis)
	var seen := view - axis * view.dot(axis)
	var room := seen.length()
	if across.length() > 0.05 and room > 0.12:
		out = _toward(across.normalized(), seen / room, minf(FACING / room, 0.97), 1.4)
	return _toward(out * normal, view, 0.50, 0.55) * out

## A rotação que leva `from` a fazer com `to` um cosseno de pelo menos `least`, sem passar de `most` radianos.
static func _toward(from: Vector3, to: Vector3, least: float, most: float) -> Basis:
	var now := from.dot(to)
	var hinge := from.cross(to)
	if now >= least or hinge.length() < 0.001:
		return Basis.IDENTITY
	return Basis(hinge.normalized(), minf(acos(clampf(now, -1.0, 1.0)) - acos(least), most))
