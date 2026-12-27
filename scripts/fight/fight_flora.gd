extends Node3D
## As plantas do BROTO na LUTA. Ele não dá socos: rege o jardim, e são elas que batem. Daqui saem as raízes que furam o ringue, os
## troncos floridos, a árvore, as videiras, as folhas que cortam, o botão onde se fecha e a tora que fica no lugar dele.
## Cada forma faz-se uma vez (_forms) e cada planta é uma cópia com o seu material: `cresce` e `murcha` dão-lhe vida (os sombreadores
## fight_planta e fight_folha). Uma planta cresce para +Z; quem a chama roda-a para onde vai.

const BARK := preload("res://shaders/fight_planta.gdshader")
const LEAFY := preload("res://shaders/fight_folha.gdshader")
const FLOWERS := [Color("fff8f4"), Color("ff9cc4")]                 # as flores dele
const WILD := [Color("ffd65c"), Color("ff4f38")]                    # e as do BROTO SELVAGEM
const LEAVES := [Color("7cc63f"), Color("4f9e35"), Color("a9de58")]
const DIRT := [Color("7a5c42"), Color("a08767"), Color("d8d2c4")]
const CHIPS := [Color("8a5f3a"), Color("c99a62"), Color("7fb04c")]

var game
var _stock := {}                       # tipo -> as suas formas, já feitas
var _shapes := {}                      # a folha, a flor e a pétala
var _live: Array = []                  # as plantas de pé
var _whips: Array = []
var _swarms: Array = []
var _loose: Array = []                 # pétalas no ar
var _buds := {}                        # quem está fechado no botão
var _rides := {}                       # quem vai em cima de uma raiz
var _spins: Array = []                 # as folhas a rodar por cima da cabeça, a pairar
var _dice := RandomNumberGenerator.new()

# ---- fazer as formas

## Uma malha tecida: tubos ao longo de um caminho, tranças e pedras, tudo junto numa superfície.
class Weave:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

	func tube(path: Array, fat: Array, sides: int, seed_: float, tint: Color, from := 0.0, to := 1.0) -> void:
		var rings := path.size()
		var base := v.size()
		var side := Vector3.ZERO
		for k in rings:
			var dir: Vector3 = path[mini(k + 1, rings - 1)] - path[maxi(k - 1, 0)]
			dir = dir.normalized() if dir.length() > 0.0001 else Vector3.UP
			if k == 0:
				side = dir.cross(Vector3(0.31, 0.17, 0.93)).normalized()
			side = (side - dir * side.dot(dir)).normalized()
			var up := dir.cross(side)
			var s := lerpf(from, to, k / float(rings - 1))
			for j in sides + 1:
				var a := TAU * j / sides
				var out := side * cos(a) + up * sin(a)
				var r: float = float(fat[k]) * (1.0 + 0.11 * sin(a * 3.0 + k * 1.9 + seed_))
				v.append((path[k] as Vector3) + out * r)
				n.append(out)
				uv.append(Vector2(j / float(sides), s))
				uv2.append(Vector2(r, seed_))
				c.append(tint)
		for k in rings - 1:
			for j in sides:
				var a := base + k * (sides + 1) + j
				var b := a + sides + 1
				i.append_array([a, a + 1, b, a + 1, b + 1, b])

	## Vários ramos enrolados uns nos outros ao longo do mesmo caminho.
	func braid(path: Array, fat: Array, strands: int, turns: float, sides: int, seed_: float, moss: float) -> void:
		var rings := path.size()
		var sides_at: Array = []
		var side := Vector3.ZERO
		for k in rings:
			var dir: Vector3 = (path[mini(k + 1, rings - 1)] - path[maxi(k - 1, 0)]).normalized()
			if k == 0:
				side = dir.cross(Vector3(0.31, 0.17, 0.93)).normalized()
			side = (side - dir * side.dot(dir)).normalized()
			sides_at.append([side, dir.cross(side)])
		for m in strands:
			var line: Array = []
			var thick: Array = []
			for k in rings:
				var a := TAU * m / strands + turns * TAU * k / (rings - 1.0) + seed_
				var spread: float = float(fat[k]) * 0.60
				line.append((path[k] as Vector3) + (sides_at[k][0] * cos(a) + sides_at[k][1] * sin(a)) * spread)
				thick.append(float(fat[k]) * (0.60 if strands > 2 else 0.66))
			tube(line, thick, sides, seed_ + m * 1.7, Color(1, moss, 0, 1))

	func rock(at: Vector3, size: float, dice: RandomNumberGenerator) -> void:
		var base := v.size()
		for d in [Vector3.UP, Vector3.DOWN, Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
			var out: Vector3 = (d + Vector3(dice.randf_range(-0.35, 0.35), dice.randf_range(-0.35, 0.35), dice.randf_range(-0.35, 0.35))).normalized()
			var r := size * dice.randf_range(0.65, 1.15)
			v.append(at + out * r)
			n.append(out)
			uv.append(Vector2(0, 0.02))
			uv2.append(Vector2(r, 0))
			c.append(Color(1, 0, 1, 1))
		for f in [[0, 4, 2], [0, 2, 5], [0, 5, 3], [0, 3, 4], [1, 2, 4], [1, 5, 2], [1, 3, 5], [1, 4, 3]]:
			i.append_array([base + f[0], base + f[1], base + f[2]])

	## O chão levantado à volta de onde a planta fura: um monte de terra e pedras do ringue.
	func soil(size: float, dice: RandomNumberGenerator) -> void:
		tube([Vector3(0, -0.10, 0), Vector3(0, 0.02, 0), Vector3(0, 0.13 * size, 0)], [0.62 * size, 0.50 * size, 0.12 * size], 9, 0.0, Color(1, 0, 1, 1), 0.0, 0.03)
		for k in int(6 + size * 3):
			var a := TAU * k / int(6 + size * 3) + dice.randf_range(-0.3, 0.3)
			rock(Vector3(cos(a), 0, sin(a)) * dice.randf_range(0.40, 0.72) * size + Vector3(0, 0.05, 0), dice.randf_range(0.07, 0.15) * size, dice)

	func mesh() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = v
		arrays[Mesh.ARRAY_NORMAL] = n
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		arrays[Mesh.ARRAY_COLOR] = c
		arrays[Mesh.ARRAY_INDEX] = i
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return out

## Um caminho macio por estes pontos.
static func _path(points: Array, steps: int) -> Array:
	var out: Array = []
	var last := points.size() - 1
	for k in steps:
		var s := k / (steps - 1.0) * last
		var a := mini(int(s), last - 1)
		var p0: Vector3 = points[maxi(a - 1, 0)]
		var p3: Vector3 = points[mini(a + 2, last)]
		out.append((points[a] as Vector3).cubic_interpolate(points[a + 1], p0, p3, s - a))
	return out

static func _fat(values: Array, steps: int) -> Array:
	var out: Array = []
	for k in steps:
		var s := k / (steps - 1.0) * (values.size() - 1)
		var a := mini(int(s), values.size() - 2)
		out.append(lerpf(values[a], values[a + 1], s - a))
	return out

func _shape(what: String) -> ArrayMesh:
	if _shapes.has(what):
		return _shapes[what]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	match what:
		"leaf":
			# Comprida em +Y, dobrada pelo meio e a cair na ponta.
			var row := [[0.0, 0.03], [0.22, 0.20], [0.45, 0.27], [0.70, 0.20], [0.88, 0.09], [1.0, 0.0]]
			for k in row.size() - 1:
				for s in [-1.0, 1.0]:
					var p := func(q: Array, edge: float) -> void:
						var wide: float = q[1] * edge * s
						st.set_color(Color(LEAVES[1].lerp(LEAVES[2], q[0] * 0.8) if edge < 0.5 else LEAVES[0].lerp(LEAVES[1], q[0] * 0.4), 1.0))
						st.set_normal(Vector3(-0.35 * s * edge, -0.25 * q[0], 1.0).normalized())
						st.add_vertex(Vector3(wide, q[0], absf(wide) * 0.45 - q[0] * q[0] * 0.28))
					for t in [[row[k], 0.0], [row[k], 1.0], [row[k + 1], 1.0], [row[k], 0.0], [row[k + 1], 1.0], [row[k + 1], 0.0]]:
						p.call(t[0], t[1])
		"flower", "petal":
			var petals := 5 if what == "flower" else 1
			var row := [[0.10, 0.05, 0.02], [0.45, 0.24, 0.16], [0.78, 0.27, 0.18], [1.0, 0.0, 0.10]]
			for m in petals:
				var turn := Basis(Vector3.UP, TAU * m / 5.0)
				for k in row.size() - 1:
					var a: Array = row[k]
					var b: Array = row[k + 1]
					var spots := [Vector3(-a[1], a[2], a[0]), Vector3(a[1], a[2], a[0]), Vector3(b[1], b[2], b[0]), Vector3(-a[1], a[2], a[0]), Vector3(b[1], b[2], b[0]), Vector3(-b[1], b[2], b[0])]
					for q in 6:
						st.set_color(Color(clampf(spots[q].z * 1.25 - 0.10, 0.0, 1.0), 0, 0, 0.0))
						st.set_normal(turn * Vector3(spots[q].x * 0.7, 0.9, -0.25).normalized())
						st.add_vertex(turn * spots[q])
			if what == "flower":
				for m in 6:
					for q in [[0.0, 0], [0.19, m + 1], [0.19, m]]:
						st.set_color(Color("ffc83a") if q[0] > 0.0 else Color("ffe58a"))
						st.set_normal(Vector3.UP)
						st.add_vertex(Vector3(cos(TAU * q[1] / 6.0) * q[0], 0.17 if q[0] == 0.0 else 0.09, sin(TAU * q[1] / 6.0) * q[0]))
	_shapes[what] = st.commit()
	return _shapes[what]

## Uma folha ou uma flor nesta planta: onde, para onde aponta, o tamanho e em que altura do crescer rebenta.
func _bit(list: Array, at: Vector3, way: Vector3, size: float, s: float) -> void:
	var y := way.normalized()
	var x := y.cross(Vector3(_dice.randf_range(-1, 1), 0.3, _dice.randf_range(-1, 1))).normalized()
	list.append([Transform3D(Basis(x, y, x.cross(y)).scaled(Vector3.ONE * size), at), Color(s, _dice.randf(), _dice.randf(), 1.0)])

func _sow(list: Array, path: Array, fat: Array, many: int, from: float, to: float, size: float, along: float) -> void:
	for k in many:
		var s := lerpf(from, to, (k + _dice.randf_range(0.1, 0.9)) / many)
		var at := s * (path.size() - 1)
		var a := mini(int(at), path.size() - 2)
		var spot: Vector3 = (path[a] as Vector3).lerp(path[a + 1], at - a)
		var dir: Vector3 = ((path[a + 1] as Vector3) - (path[a] as Vector3)).normalized()
		var out := dir.cross(Vector3(_dice.randf_range(-1, 1), _dice.randf_range(-1, 1), _dice.randf_range(-1, 1))).normalized()
		if out.y < -0.2:
			out.y = -out.y
		_bit(list, spot + out * lerpf(fat[a], fat[a + 1], at - a) * 1.05, out + dir * along, size * _dice.randf_range(0.75, 1.25), s)

func _form(w: Weave, leaves: Array, flowers: Array) -> Dictionary:
	var out := {"mesh": w.mesh() if w != null and not w.v.is_empty() else null, "bits": []}
	for pair in [["leaf", leaves], ["flower", flowers]]:
		if pair[1].is_empty():
			continue
		out.bits.append(_many(pair[0], pair[1]))
	return out

func _many(shape: String, list: Array) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _shape(shape)
	mm.instance_count = list.size()
	for k in list.size():
		mm.set_instance_transform(k, list[k][0])
		mm.set_instance_color(k, Color.WHITE)
		mm.set_instance_custom_data(k, list[k][1])
	return mm

func _forms(kind: String) -> Array:
	if not _stock.has(kind):
		var made: Array = []
		for k in {"espeto": 3, "raizinha": 3, "tronco": 2, "canteiro": 2}.get(kind, 1):
			_dice.seed = hash(kind) + k * 77
			made.append(_make(kind))
		_dice.randomize()
		_stock[kind] = made
	return _stock[kind]

func _make(kind: String) -> Dictionary:
	var w := Weave.new()
	var leaves: Array = []
	var flowers: Array = []
	var wry := func(much: float) -> float: return _dice.randf_range(-much, much)
	match kind:
		"espeto":
			# A raiz que fura o chão e espeta: sai de baixo, dobra e acaba em bico.
			var path := _path([Vector3(0, -0.45, 0.05), Vector3(wry.call(0.08), 0.42, -0.14), Vector3(wry.call(0.10), 1.02, 0.42), Vector3(0, 1.26, 1.45)], 13)
			var fat := _fat([0.17, 0.15, 0.115, 0.07, 0.004], 13)
			w.braid(path, fat, 3, 0.9, 6, _dice.randf() * 6.0, 0.55)
			for k in 3:
				var a := 0.18 + 0.2 * k
				var at: Vector3 = path[int(a * 12)]
				var out := Vector3(1.0 if k % 2 == 0 else -1.0, _dice.randf_range(0.2, 0.8), _dice.randf_range(-0.2, 0.6))
				w.tube(_path([at, at + out * 0.22, at + out * 0.34 + Vector3(0, 0.16, 0.12)], 6), _fat([0.05, 0.03, 0.002], 6), 5, k, Color(1, 0.4, 0, 1), a, a + 0.35)
			w.soil(0.8, _dice)
			_sow(leaves, path, fat, 6, 0.30, 0.80, 0.30, 0.6)
			_sow(flowers, path, fat, 2, 0.42, 0.66, 0.20, 0.0)
		"raizinha":
			var path := _path([Vector3(0, -0.2, 0), Vector3(wry.call(0.1), 0.26, 0.05), Vector3(wry.call(0.16), 0.56, 0.26)], 7)
			w.braid(path, _fat([0.085, 0.06, 0.003], 7), 2, 0.7, 5, _dice.randf() * 6.0, 0.5)
			w.soil(0.42, _dice)
			_sow(leaves, path, _fat([0.08, 0.05, 0.0], 7), 2, 0.4, 0.8, 0.22, 0.7)
		"tronco":
			# O aríete: um tronco grosso, de raízes trançadas, com um nó na ponta e flores a abrir por ele fora.
			var path := _path([Vector3(0, -0.6, 0.1), Vector3(wry.call(0.1), 0.62, -0.42), Vector3(0, 1.10, 0.75), Vector3(wry.call(0.1), 1.10, 1.75), Vector3(0, 1.08, 2.42)], 17)
			var fat := _fat([0.24, 0.27, 0.27, 0.27, 0.28, 0.40, 0.36, 0.05], 17)
			w.braid(path, fat, 5, 0.8, 7, _dice.randf() * 6.0, 0.75)
			w.soil(1.25, _dice)
			_sow(leaves, path, fat, 18, 0.22, 0.95, 0.42, 0.5)
			_sow(flowers, path, fat, 11, 0.28, 0.97, 0.30, 0.1)
		"martelo":
			# O tronco que se dobra por cima e cai: na pose final o nó está no chão, à frente.
			var path := _path([Vector3(0, -0.6, 0), Vector3(0, 1.45, 0.02), Vector3(0, 2.30, 0.95), Vector3(0, 1.62, 2.02), Vector3(0, 0.62, 2.34)], 17)
			var fat := _fat([0.26, 0.25, 0.23, 0.23, 0.26, 0.55, 0.58, 0.10], 17)
			w.braid(path, fat, 5, 0.9, 7, 1.3, 0.75)
			_sow(leaves, path, fat, 18, 0.25, 0.92, 0.44, 0.5)
			_sow(flowers, path, fat, 10, 0.35, 0.95, 0.32, 0.1)
		"arvore":
			var path := _path([Vector3(0, -0.6, 0), Vector3(0.16, 1.1, 0.05), Vector3(-0.12, 2.35, 0.08), Vector3(0.05, 3.5, 0)], 15)
			var fat := _fat([0.46, 0.36, 0.30, 0.26, 0.16], 15)
			w.braid(path, fat, 5, 1.15, 7, 0.6, 0.55)
			w.soil(1.5, _dice)
			for k in 5:
				var a: float = TAU * k / 5.0 + wry.call(0.25)
				var out := Vector3(cos(a), 0, sin(a))
				w.tube(_path([Vector3(0, 0.42, 0) + out * 0.25, out * 0.75 + Vector3(0, 0.16, 0), out * 1.35 + Vector3(0, -0.12, 0)], 7), _fat([0.15, 0.11, 0.03], 7), 6, k, Color(1, 0.8, 0, 1), 0.02, 0.22)
			for k in 7:
				var a: float = TAU * k / 7.0 + wry.call(0.3)
				var s := _dice.randf_range(0.66, 0.92)
				var at: Vector3 = path[int(s * 14)]
				var out := Vector3(cos(a), 0, sin(a)) * _dice.randf_range(1.0, 1.45)
				var end := at + out + Vector3(0, _dice.randf_range(0.35, 0.95), 0)
				w.tube(_path([at, at + out * 0.5 + Vector3(0, 0.12, 0), end], 7), _fat([0.11, 0.07, 0.02], 7), 5, k, Color(1, 0.7, 0, 1), s, 1.0)
				for j in 6:
					var puff := Vector3(wry.call(1), _dice.randf_range(-0.35, 1.0), wry.call(1)).normalized()
					_bit(flowers, end + puff * _dice.randf_range(0.25, 0.58), puff + Vector3(0, 0.3, 0), _dice.randf_range(0.30, 0.46), _dice.randf_range(0.86, 0.98))
				for j in 6:
					var puff := Vector3(wry.call(1), wry.call(0.8), wry.call(1)).normalized()
					_bit(leaves, end + puff * _dice.randf_range(0.15, 0.5), puff, _dice.randf_range(0.42, 0.62), _dice.randf_range(0.82, 0.95))
			_sow(leaves, path, fat, 9, 0.30, 0.75, 0.40, 0.4)
			_sow(flowers, path, fat, 5, 0.35, 0.75, 0.26, 0.0)
		"mola":
			for m in 2:
				var path: Array = []
				for k in 34:
					var s := k / 33.0
					var a := TAU * 2.6 * s + m * PI
					path.append(Vector3(cos(a), 0, sin(a)) * lerpf(0.74, 0.50, s) + Vector3(0, -0.25 + 2.25 * s, 0))
				var fat := _fat([0.13, 0.11, 0.09, 0.05, 0.004], 34)
				w.tube(path, fat, 6, m * 2.0, Color(1, 0.6, 0, 1))
				_sow(leaves, path, fat, 9, 0.2, 0.95, 0.30, 0.5)
				_sow(flowers, path, fat, 3, 0.3, 0.9, 0.22, 0.0)
			w.soil(1.2, _dice)
		"arco":
			# A onda de raiz em que ele surfa: sai do chão, faz uma lomba e volta a entrar.
			var path := _path([Vector3(0, -0.40, -1.35), Vector3(0, 0.26, -0.62), Vector3(0, 0.34, 0.12), Vector3(0, 0.12, 0.82), Vector3(0, -0.40, 1.25)], 13)
			var fat := _fat([0.14, 0.21, 0.24, 0.21, 0.14], 13)
			w.braid(path, fat, 4, 0.7, 6, 0.4, 0.8)
			for k in 2:
				w.rock(Vector3(0.35 - 0.7 * k, 0.04, 0.95), 0.16, _dice)
				w.rock(Vector3(0.3 - 0.6 * k, 0.03, -0.95), 0.13, _dice)
			_sow(leaves, path, fat, 12, 0.15, 0.85, 0.36, -0.8)
			_sow(flowers, path, fat, 4, 0.2, 0.7, 0.24, 0.0)
		"tora":
			# O que fica no sítio dele quando troca: um toro com uma flor.
			var fat := [0.0, 0.27, 0.28, 0.27, 0.28, 0.27, 0.0]
			var path := [Vector3(0, 0.005, 0), Vector3(0, 0, 0), Vector3(0.01, 0.32, 0), Vector3(-0.01, 0.62, 0), Vector3(0, 0.92, 0), Vector3(0, 1.10, 0), Vector3(0, 1.105, 0)]
			w.tube(path, fat, 11, 0.8, Color(1, 0.35, 0, 1), 0.1, 0.6)
			for cap in [-0.004, 1.11]:
				w.tube([Vector3(0, cap, 0), Vector3(0, cap + (0.004 if cap > 0.5 else -0.004), 0)], [0.255, 0.0], 11, 0.0, Color(0, 0, 0, 1), 0.1, 0.1)
			w.tube(_path([Vector3(0.2, 0.62, 0), Vector3(0.44, 0.78, 0), Vector3(0.56, 1.02, 0.04)], 6), _fat([0.075, 0.055, 0.03], 6), 6, 2.0, Color(1, 0.4, 0, 1), 0.2, 0.6)
			_bit(leaves, Vector3(0.56, 1.02, 0.04), Vector3(0.6, 1, 0.2), 0.42, 0.6)
			_bit(leaves, Vector3(0.52, 0.94, 0.02), Vector3(0.4, 0.3, -0.8), 0.36, 0.6)
			_bit(flowers, Vector3(0.05, 1.13, 0.05), Vector3(0.1, 1, 0.1), 0.30, 0.6)
		"vagem":
			# A semente gigante que cai do céu.
			var path := _path([Vector3(0, -0.72, 0), Vector3(0, -0.45, 0), Vector3(0, 0, 0), Vector3(0, 0.42, 0), Vector3(0, 0.62, 0)], 11)
			w.braid(path, _fat([0.02, 0.46, 0.62, 0.44, 0.10], 11), 6, 0.35, 6, 0.0, 0.9)
			for k in 7:
				var a := TAU * k / 7.0
				_bit(leaves, Vector3(cos(a) * 0.12, 0.55, sin(a) * 0.12), Vector3(cos(a), 0.9, sin(a)), 0.72, 0.5)
			_bit(flowers, Vector3(0, 0.66, 0), Vector3.UP, 0.42, 0.7)
		"trompa":
			# A flor que sopra: vira a cara para +Z.
			flowers.append([Transform3D(Basis(Vector3.RIGHT, PI * 0.5).scaled(Vector3.ONE * 1.05), Vector3(0, 0, 0.12)), Color(0.0, 0.2, 0.75, 1)])
			flowers.append([Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.UP, 0.63).scaled(Vector3.ONE * 0.80), Vector3(0, 0, 0.22)), Color(0.25, 0.6, 0.15, 1)])
			for k in 7:
				var a := TAU * k / 7.0
				_bit(leaves, Vector3(cos(a), sin(a), 0) * 0.2, Vector3(cos(a), sin(a), -0.25), 0.80, 0.10)
			w = null
		"canteiro":
			for k in 26:
				var a := _dice.randf() * TAU
				var r := sqrt(_dice.randf()) * 1.35 + 0.35
				var at := Vector3(cos(a) * r, 0, sin(a) * r)
				var s := clampf(r / 2.2, 0.0, 0.9)
				for j in 3:
					_bit(leaves, at, Vector3(wry.call(0.55), 1, wry.call(0.55)), _dice.randf_range(0.18, 0.36), s)
				if k % 2 == 0:
					_bit(flowers, at + Vector3(0, _dice.randf_range(0.16, 0.40), 0), Vector3(wry.call(0.4), 1, wry.call(0.4)), _dice.randf_range(0.17, 0.30), minf(s + 0.05, 0.92))
			w = null
	return _form(w, leaves, flowers)

## Faz já tudo o que se vai usar, durante a entrada, para nada engasgar a meio de um combo.
func warm() -> void:
	for kind in ["espeto", "raizinha", "tronco", "martelo", "arvore", "mola", "arco", "tora", "vagem", "trompa", "canteiro"]:
		_forms(kind)
	_shape("petal")
	# Uma de cada sombreador, do tamanho de um grão, para o telemóvel os compilar agora.
	grow("raizinha", Vector3(0, 0.4, -1.0), 0.0, 0.05, 0.5, 0.05, 0.01)
	petals(Vector3(0, 0.4, -1.0), 2, Vector3.ZERO, 0.0, false, 0.01)

# ---- plantar

static func yaw_of(way: Vector3) -> float:
	return atan2(way.x, way.z)

func _leafy(wild: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = LEAFY
	var tones: Array = WILD if wild else FLOWERS
	mat.set_shader_parameter("petala_a", Vector3(tones[0].r, tones[0].g, tones[0].b))
	mat.set_shader_parameter("petala_b", Vector3(tones[1].r, tones[1].g, tones[1].b))
	return mat

func _bark(wild: bool, vine := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = BARK
	if vine:
		mat.set_shader_parameter("casca", Vector3(0.50, 0.74, 0.26))
		mat.set_shader_parameter("veio", Vector3(0.24, 0.46, 0.15))
	elif wild:
		mat.set_shader_parameter("casca", Vector3(0.50, 0.30, 0.27))
		mat.set_shader_parameter("veio", Vector3(0.25, 0.11, 0.13))
		mat.set_shader_parameter("seiva", Vector3(1.0, 0.72, 0.30))
	return mat

## Uma planta neste sítio: cresce em `up` segundos, fica `hold` e recolhe em `down`. `step` mexe nela enquanto vive.
func grow(kind: String, at: Vector3, yaw: float, up := 0.12, hold := 0.24, down := 0.30, size := 1.0, wild := false, step := Callable()) -> Dictionary:
	var forms := _forms(kind)
	var form: Dictionary = forms[_dice.randi() % forms.size()]
	var node := Node3D.new()
	node.position = at
	node.rotation.y = yaw
	node.scale = Vector3.ONE * size * (1.14 if wild else 1.0)
	add_child(node)
	var mats: Array = []
	if form.mesh != null:
		var body := MeshInstance3D.new()
		body.mesh = form.mesh
		body.material_override = _bark(wild)
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 7, 6))
		node.add_child(body)
		mats.append(body.material_override)
	for many in form.bits:
		var bits := MultiMeshInstance3D.new()
		bits.multimesh = many
		bits.material_override = _leafy(wild)
		bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bits.custom_aabb = AABB(Vector3(-3, -1, -3), Vector3(6, 7, 6))
		node.add_child(bits)
		mats.append(bits.material_override)
	var p := {"node": node, "mats": mats, "t": 0.0, "up": up, "hold": hold, "down": down, "step": step, "stay": false}
	_dress(p)
	_live.append(p)
	return p

func _dress(p: Dictionary) -> void:
	var k := clampf(float(p.t) / maxf(float(p.up), 0.001), 0.0, 1.0)
	var gone := clampf((float(p.t) - float(p.up) - float(p.hold)) / maxf(float(p.down), 0.001), 0.0, 1.0)
	for mat in p.mats:
		mat.set_shader_parameter("cresce", 1.0 - pow(1.0 - k, 2.0))
		mat.set_shader_parameter("murcha", gone * gone)

## Terra e lascas a saltar de onde uma planta fura.
func dirt(at: Vector3, size: float) -> void:
	game.fx.debris(at + Vector3(0, 0.08, 0), DIRT, int(5 * size) + 1, 4.0 + 1.8 * size, 0.10 + 0.05 * size, 0.7)
	game.fx.smoke(at + Vector3(0, 0.10, 0), Color("d9c8ab"), int(2 * size) + 1, 0.5 + 0.4 * size, 0.5, 0.25 * size, 0.3)

## O que salta de um golpe de planta: lascas, folhas e pétalas.
func hit(at: Vector3, way: Vector3, big: bool, wild := false) -> void:
	game.fx.debris(at, CHIPS, 11 if big else 5, 7.0 if big else 5.0, 0.12 if big else 0.08, 0.7, way * 0.7)
	petals(at, 18 if big else 7, way * (3.2 if big else 2.0), 3.6 if big else 2.2, wild)

func petals(at: Vector3, many: int, push: Vector3, speed: float, wild := false, size := 0.15) -> void:
	var node := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _shape("petal")
	mm.instance_count = many
	node.multimesh = mm
	node.material_override = _leafy(wild)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 18, 40))
	add_child(node)
	var each: Array = []
	for k in many:
		mm.set_instance_color(k, Color.WHITE)
		mm.set_instance_custom_data(k, Color(-0.2, _dice.randf(), _dice.randf(), 1))
		var out := Vector3(_dice.randf_range(-1, 1), _dice.randf_range(-0.3, 1.1), _dice.randf_range(-1, 1)).normalized()
		each.append([at + out * 0.12, push * _dice.randf_range(0.3, 1.0) + out * speed * _dice.randf_range(0.5, 1.2), Vector3(_dice.randf(), _dice.randf(), _dice.randf()) * TAU, Vector3(_dice.randf_range(-7, 7), _dice.randf_range(-5, 5), _dice.randf_range(-7, 7)), size * _dice.randf_range(0.7, 1.3)])
	_loose.append({"node": node, "mm": mm, "each": each, "t": 0.0, "life": 1.25})
	_fly_petals(_loose[-1], 0.0)

func _fly_petals(b: Dictionary, dt: float) -> void:
	var small: float = 1.0 - smoothstep(0.72, 1.0, float(b.t) / float(b.life))
	for k in b.each.size():
		var e: Array = b.each[k]
		var vel: Vector3 = e[1]
		vel *= exp(-2.4 * dt)
		vel.y -= 2.0 * dt
		e[1] = vel
		e[0] += (vel + Vector3(sin(b.t * 6.0 + k), 0, cos(b.t * 5.0 + k * 1.7)) * 0.5) * dt
		e[2] += (e[3] as Vector3) * dt
		(b.mm as MultiMesh).set_instance_transform(k, Transform3D(Basis.from_euler(e[2]).scaled(Vector3.ONE * float(e[4]) * small), Vector3(e[0].x, maxf(e[0].y, 0.03), e[0].z)))

# ---- os golpes

## A mão que rege: a palma, onde o robô a tem.
static func hand(f, which: String) -> Vector3:
	if which == "r":
		var palm: Node3D = f.robot.get_node_or_null("Arm/RForearm/RPalm")
		if palm != null and palm.is_visible_in_tree():
			return palm.global_position + palm.global_basis.z.normalized() * 0.02
	var ends: Array = f.limb_ends(which)
	return (ends[0] as Vector3).lerp(ends[1], 1.0 if which == "l" else 0.75 * f.big)

## Chamado um instante antes de o golpe bater: a planta tem de crescer. `spot` é onde o rival vai estar.
func cast(f, what: String, spot: Vector3, way: Vector3) -> void:
	var wild: bool = f.awake
	var side := way.cross(Vector3.UP)
	var ground := Vector3(spot.x, 0, spot.z)
	match what:
		"espeto":
			# Um rasto de raízes pequenas corre do BROTO ao rival, e a grande sai-lhe aos pés.
			var base := ground - way * 1.30 + side * _dice.randf_range(-0.35, 0.35)
			var start: Vector3 = f.position * Vector3(1, 0, 1) + way * 0.9
			var steps := clampi(int(start.distance_to(base) / 1.5), 1, 5)
			for k in steps:
				grow("raizinha", start.lerp(base, (k + 0.4) / steps) + side * _dice.randf_range(-0.22, 0.22), yaw_of(way) + _dice.randf_range(-0.5, 0.5), 0.07, 0.05 + 0.03 * k, 0.20, _dice.randf_range(0.65, 0.95), wild)
			grow("espeto", base, yaw_of(ground - base), 0.10, 0.20, 0.28, 1.0, wild)
			dirt(base, 0.9)
			game.sound.at("raiz", base, 0.9, _dice.randf_range(0.95, 1.1))
		"cruz":
			for s in [-1.0, 1.0]:
				var base: Vector3 = ground + side * s * 1.28 - way * 0.35
				grow("espeto", base, yaw_of(ground + way * 0.1 - base), 0.10, 0.22, 0.28, 0.95, wild)
				dirt(base, 0.7)
			game.sound.at("raiz", ground, 0.9, 1.2)
		"tronco":
			var base := ground - way * 2.55
			grow("tronco", base, yaw_of(way), 0.13, 0.34, 0.38, 1.0, wild)
			dirt(base, 1.7)
			game.sound.at("tronco", base, 1.0, _dice.randf_range(0.95, 1.05))
			game.shake(0.14)
		"arvore":
			grow("arvore", ground - way * 0.35, _dice.randf() * TAU, 0.16, 0.85, 0.55, 1.0, wild)
			dirt(ground, 2.6)
			game.sound.at("arvore", ground, 1.0)
			game.look.mark(ground, 5.4, game.look.Light.Mark.BLOSSOM, (WILD if wild else FLOWERS)[1], 0.9)
			later(0.15, func() -> void: petals(ground + Vector3(0, 3.6, 0), 24, Vector3(0, -0.4, 0), 4.0, wild, 0.17))
			game.shake(0.3)
		"mola":
			grow("mola", ground, _dice.randf() * TAU, 0.11, 0.20, 0.28, 1.0, wild)
			dirt(ground, 1.4)
			game.sound.at("raiz", ground, 1.0, 0.8)
		"martelo":
			# Nasce atrás do rival, arma-se para trás e cai-lhe em cima.
			var base := ground + way * 2.30
			var turn := yaw_of(-way)
			grow("martelo", base, turn, 0.10, 0.42, 0.36, 1.0, wild, func(n: Node3D, t: float, _d: float) -> void:
				var swing := smoothstep(0.03, 0.16, t)
				n.basis = (Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, lerpf(-1.25, 0.0, swing * swing))).scaled(n.scale))
			dirt(base, 1.4)
			game.sound.at("tronco", base, 1.0, 0.85)
		"laca":
			whip(f, 1.0, 0.42, true)
			game.sound.at("chicote", f.chest(), 0.9, 0.9)
		"folhas":
			swarm([hand(f, "r"), hand(f, "l")], spot + Vector3(0, 1.0, 0), 18, 0.24)
			game.sound.at("folhas", f.chest(), 0.9)
		"sopro":
			var at: Vector3 = f.position + way * 0.62 + Vector3(0, 1.05 * f.big, 0)
			grow("trompa", at, yaw_of(way), 0.12, 0.16, 0.18, 1.0, wild)
			game.fx.embers(at + way * 0.5, Color("fff0a0"), 22, 9.0, 0.14, 0.5, way, 26.0, 0.0)
			petals(at + way * 0.5, 14, way * 9.0, 1.6, wild)
			var o: Node3D = game.look.ring(at + way * 0.6, 0.3, 2.2, 0.10, Color("ffe9a8"), 0.35)
			o.basis = Basis.looking_at(way) * Basis(Vector3.RIGHT, PI * 0.5)
			game.sound.at("flor_abre", at, 1.0)
		"onda":
			for k in 5:
				var a := (k - 2) * 0.42
				grow("espeto", f.position * Vector3(1, 0, 1) + way.rotated(Vector3.UP, a) * 0.7, yaw_of(way.rotated(Vector3.UP, a)), 0.09, 0.16, 0.26, 0.85, wild)
			dirt(f.position * Vector3(1, 0, 1) + way, 1.8)
			game.sound.at("tronco", f.position, 0.9, 1.15)
		"chicote_e", "chicote_d":
			whip(f, 1.0 if what == "chicote_d" else -1.0, 0.24)
			game.sound.at("chicote", f.chest(), 0.8, _dice.randf_range(1.0, 1.15))
		"vagem":
			var enemy = f.foe()
			grow("vagem", spot + Vector3(0, 4.4, 0), _dice.randf() * TAU, 0.05, 0.45, 0.14, 1.0, wild, func(n: Node3D, t: float, _d: float) -> void:
				var fall := smoothstep(0.0, 0.16, t)
				var over: Vector3 = enemy.position + Vector3(0, 1.75, 0)
				n.position = Vector3(over.x, lerpf(over.y + 3.0, over.y, fall * fall), over.z)
				n.rotation.x = 0.6 * (1.0 - fall))
			game.sound.at("gira_forte", spot, 0.8, 0.8)

# ---- a videira: um chicote que sai da mão

func whip(f, lean: float, secs: float, coil := false) -> void:
	var node := MeshInstance3D.new()
	node.mesh = ArrayMesh.new()
	node.material_override = _bark(f.awake, true)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_whips.append({"node": node, "f": f, "lean": lean, "t": 0.0, "secs": secs, "coil": coil})

func _lash(w: Dictionary) -> void:
	var f = w.f
	var enemy = f.foe()
	var q: float = float(w.t) / float(w.secs)
	var a: Vector3 = hand(f, "r" if w.lean > 0.0 else "l")
	var b: Vector3 = enemy.chest()
	var way: Vector3 = (b - a).normalized()
	var side := way.cross(Vector3.UP).normalized()
	var reach := smoothstep(0.10, 0.42, q) * (1.0 - smoothstep(0.78, 1.0, q))
	var swing := cos(clampf(q, 0.0, 1.0) * PI)
	var tip := a.lerp(b, reach) + side * float(w.lean) * swing * 1.8 * (1.0 - reach) + Vector3(0, 1.3 * (1.0 - reach) * maxf(swing, 0.0), 0)
	var far := a.distance_to(b)
	var c1 := a + way * far * 0.28 * reach + side * float(w.lean) * swing * 1.5 + Vector3(0, 0.9 - 0.5 * reach, 0)
	var c2 := a.lerp(tip, 0.72) + side * float(w.lean) * cos(clampf(q, 0.0, 1.0) * PI * 1.25) * 1.1
	var path: Array = []
	for k in 17:
		path.append(a.bezier_interpolate(c1, c2, tip, k / 16.0))
	var fat := _fat([0.075, 0.065, 0.05, 0.035, 0.012], 17)
	if w.coil and reach > 0.85:
		# Dá a volta ao rival.
		for k in 14:
			var turn := TAU * 1.6 * k / 13.0
			path.append(enemy.position + (-way * cos(turn) + side * sin(turn)) * 0.46 + Vector3(0, 1.25 - 0.045 * k, 0))
			fat.append(lerpf(0.05, 0.015, k / 13.0))
	var weave := Weave.new()
	weave.tube(path, fat, 6, 0.0, Color(1, 0.3, 0, 1), 0.10, 0.80)
	var mesh: ArrayMesh = w.node.mesh
	mesh.clear_surfaces()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = weave.v
	arrays[Mesh.ARRAY_NORMAL] = weave.n
	arrays[Mesh.ARRAY_TEX_UV] = weave.uv
	arrays[Mesh.ARRAY_TEX_UV2] = weave.uv2
	arrays[Mesh.ARRAY_COLOR] = weave.c
	arrays[Mesh.ARRAY_INDEX] = weave.i
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

# ---- as folhas que cortam

func swarm(from: Array, to: Vector3, many: int, secs: float, size := 0.46) -> void:
	var node := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = _shape("leaf")
	mm.instance_count = many
	node.multimesh = mm
	node.material_override = _leafy(false)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-25, -3, -25), Vector3(50, 20, 50))
	add_child(node)
	var each: Array = []
	for k in many:
		mm.set_instance_color(k, Color.WHITE)
		mm.set_instance_custom_data(k, Color(-0.2, _dice.randf(), _dice.randf(), 1))
		each.append([0.30 * k / many, (1.0 if k % 2 == 0 else -1.0) * _dice.randf_range(0.5, 2.1), _dice.randf_range(-0.2, 1.3), _dice.randf_range(-9, 9), size * _dice.randf_range(0.75, 1.25), k % from.size()])
	_swarms.append({"node": node, "mm": mm, "each": each, "from": from, "to": to, "t": 0.0, "secs": secs})
	_fly_leaves(_swarms[-1])

func _fly_leaves(s: Dictionary) -> void:
	var way: Vector3 = s.to - s.from[0]
	var side := way.normalized().cross(Vector3.UP).normalized()
	for k in s.each.size():
		var e: Array = s.each[k]
		var spot := func(q: float) -> Vector3:
			return (s.from[e[5]] as Vector3).lerp(s.to, q) + side * e[1] * sin(minf(q, 1.0) * PI) + Vector3(0, e[2] * sin(minf(q, 1.0) * PI), 0)
		var q: float = clampf((float(s.t) / float(s.secs) - e[0]) / 0.70, 0.0, 1.45)
		var at: Vector3 = spot.call(q)
		var next: Vector3 = spot.call(q + 0.04)
		var dir := (next - at).normalized() if next.distance_to(at) > 0.001 else way.normalized()
		var x := dir.cross(Vector3.UP).normalized()
		var small := smoothstep(0.0, 0.08, q) * (1.0 - smoothstep(1.12, 1.42, q))
		s.mm.set_instance_transform(k, Transform3D((Basis(x, dir, x.cross(dir)) * Basis(Vector3.UP, e[3] * q)).scaled(Vector3.ONE * e[4] * small), at))

## Uma folha solta, para os disparos: voa de ponta e a rodar.
func blade(size: float) -> Node3D:
	var node := Node3D.new()
	add_child(node)
	for k in 2:
		var leaf := MeshInstance3D.new()
		leaf.mesh = _shape("leaf")
		leaf.material_override = _leafy(false)
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		leaf.basis = (Basis(Vector3.BACK, PI * k) * Basis(Vector3.RIGHT, -PI * 0.5)).scaled(Vector3.ONE * size)
		node.add_child(leaf)
	return node

# ---- o botão: fecha-se nas pétalas para defender

func bud(f, on: bool) -> void:
	if not _buds.has(f.id):
		if not on:
			return
		var node := Node3D.new()
		add_child(node)
		var petals_: Array = []
		var mat := _leafy(f.awake)
		var tones: Array = WILD if f.awake else FLOWERS
		var warm_: Color = (tones[0] as Color).lerp(tones[1], 0.40)
		mat.set_shader_parameter("petala_a", Vector3(warm_.r, warm_.g, warm_.b))
		# Cinco pétalas por dentro, cinco por fora desencontradas, e as folhinhas verdes que as seguram.
		for k in 15:
			var hinge := Node3D.new()
			hinge.rotation.y = TAU * k / 5.0 + (PI / 5.0 if k >= 5 and k < 10 else 0.0)
			node.add_child(hinge)
			var leaf := MeshInstance3D.new()
			leaf.mesh = _sepal(k >= 10)
			leaf.material_override = mat
			leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			leaf.scale = Vector3.ONE * (0.97 if k < 5 else (1.0 if k < 10 else 1.03))
			hinge.add_child(leaf)
			petals_.append(leaf)
		_buds[f.id] = {"node": node, "f": f, "petals": petals_, "k": 0.0, "on": true, "knock": 0.0}
		game.sound.at("botao", f.chest(), 0.7)
	_buds[f.id].on = on

## Levou um golpe fechado: o botão estremece e larga pétalas.
func bud_hit(f, at: Vector3, way: Vector3) -> void:
	if _buds.has(f.id):
		_buds[f.id].knock = 1.0
	petals(at, 6, way * 2.0, 2.0, f.awake)

## Uma pétala do botão, como as do lótus: estreita em baixo, larga a meio, a fechar em bico lá em cima. A verde é a folhinha da base.
func _sepal(green: bool) -> ArrayMesh:
	var key := "sepal%d" % int(green)
	if _shapes.has(key):
		return _shapes[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tall := 0.46 if green else 1.0
	var spot := func(u: float, s: float) -> Vector3:
		var up := s * tall
		var wide: float = 0.74 * pow(sin(PI * pow(clampf(up, 0.001, 0.999), 0.72)), 0.75)
		var arc: float = (0.46 if green else 0.80) * pow(sin(PI * pow(clampf(0.03 + 0.97 * s, 0.0, 0.999), 0.62 if not green else 0.45)), 0.85)
		var a := u * arc
		var out := wide * (1.0 + 0.10 * (1.0 - u * u)) + 0.04
		return Vector3(sin(a) * out, 1.86 * up, cos(a) * out)
	for k in 9:
		for j in 6:
			for q in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
				var s: float = (k + q[1]) / 9.0
				var u: float = (j + q[0]) / 6.0 * 2.0 - 1.0
				var at: Vector3 = spot.call(u, s)
				if green:
					st.set_color(Color((LEAVES[1] as Color).lerp(LEAVES[2], clampf(0.25 + 0.75 * (1.0 - absf(u)), 0.0, 1.0)), 1.0))
				else:
					# Clara ao meio, a cor a subir para as bordas e para o bico; uma nervura.
					var edge := smoothstep(0.45, 1.0, absf(u)) * 0.75 + smoothstep(0.62, 1.0, s) * 0.55 + (1.0 - smoothstep(0.0, 0.30, s)) * 0.35
					st.set_color(Color(clampf(1.0 - edge, 0.0, 1.0), 0, 0, 0.0))
				st.set_normal((at * Vector3(1, 0, 1) + Vector3(0, 0.25 * (s - 0.35), 0)).normalized())
				st.add_vertex(at)
	_shapes[key] = st.commit()
	return _shapes[key]

# ---- a surfar numa raiz

func ride(f, on: bool, way := Vector3.FORWARD) -> void:
	if on:
		var p := grow("arco", f.position * Vector3(1, 0, 1), yaw_of(way), 0.08, 0.0, 0.26, 1.0, f.awake)
		p.stay = true
		_rides[f.id] = {"f": f, "p": p, "last": f.position * Vector3(1, 0, 1)}
		dirt(f.position * Vector3(1, 0, 1), 1.2)
		game.sound.at("surfa", f.position, 0.9)
	elif _rides.has(f.id):
		var p: Dictionary = _rides[f.id].p
		p.stay = false
		p.t = p.up
		p.hold = 0.04
		_rides.erase(f.id)

## O segundo salto: as folhas da cabeça rodam como uma hélice e ele desce devagar.
func spin(f) -> void:
	var list: Array = []
	for k in 8:
		_bit(list, Vector3.ZERO, Vector3.UP, 1.0, -0.2)
	var node := MultiMeshInstance3D.new()
	node.multimesh = _many("leaf", list)
	node.material_override = _leafy(f.awake)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-2, -2, -2), Vector3(4, 4, 4))
	add_child(node)
	_spins.append({"node": node, "f": f, "t": 0.0})
	petals(f.position + Vector3(0, 0.4, 0), 8, Vector3(0, -2.0, 0), 1.6, f.awake)
	game.sound.at("folhas", f.position, 0.6, 1.2)

func _whirl(s: Dictionary) -> void:
	var f = s.f
	var mm: MultiMesh = s.node.multimesh
	var small := smoothstep(0.0, 0.10, float(s.t)) * float(s.get("left", 1.0))
	s.node.position = f.position + Vector3(0, 1.86 * f.big, 0)
	for k in 8:
		var a := TAU * k / 8.0 + float(s.t) * (19.0 if k % 2 == 0 else -15.0)
		var out := Vector3(cos(a), 0, sin(a))
		var y := (out + Vector3(0, 0.12, 0)).normalized()
		var x := y.cross(Vector3.UP).normalized()
		mm.set_instance_transform(k, Transform3D(Basis(x, y, x.cross(y)).scaled(Vector3.ONE * 0.62 * small), out * 0.16 + Vector3(0, 0.10 * (k % 2), 0)))

## A tora que fica no lugar de quem trocou: tomba e rebola um bocadinho.
func log_at(f) -> void:
	var at: Vector3 = f.position
	var turn := _dice.randf() * TAU
	var fall := Vector3(cos(turn), 0, sin(turn))
	grow("tora", at, turn, 0.03, 0.85, 0.25, 1.05, f.awake, func(n: Node3D, t: float, _d: float) -> void:
		var drop: float = maxf(at.y + 0.9 * t - 9.0 * t * t, 0.0)
		var tip := smoothstep(0.10, 0.48, t) * PI * 0.5
		n.basis = (Basis(fall.cross(Vector3.UP).normalized(), -tip) * Basis(Vector3.UP, turn)).scaled(n.scale)
		n.position = Vector3(at.x, drop + 0.27 * sin(tip), at.z) + fall * smoothstep(0.35, 0.85, t) * 0.5)
	petals(f.chest(), 16, Vector3.UP, 3.0, f.awake)
	game.fx.smoke(f.chest(), Color("f4efe6"), 12, 1.0, 0.55, 0.7, 0.3)
	game.sound.at("tora", at, 0.9)

# ---- o tempo

var _wait: Array = []

func later(seconds: float, call: Callable) -> void:
	_wait.append([seconds, call])

func clear() -> void:
	for p in _live:
		p.node.queue_free()
	for list in [_whips, _swarms, _loose, _spins]:
		for one in list:
			one.node.queue_free()
		list.clear()
	for id in _buds:
		_buds[id].node.queue_free()
	_live.clear()
	_buds.clear()
	_rides.clear()
	_wait.clear()

func tick(dt: float) -> void:
	for k in range(_wait.size() - 1, -1, -1):
		_wait[k][0] -= dt
		if _wait[k][0] <= 0.0:
			var call: Callable = _wait[k][1]
			_wait.remove_at(k)
			call.call()
	for id in _rides:
		var r: Dictionary = _rides[id]
		var f = r.f
		var node: Node3D = r.p.node
		var flat := Vector3(f.vel.x, 0, f.vel.z)
		node.position = f.position * Vector3(1, 0, 1)
		if flat.length() > 1.0:
			node.rotation.y = lerp_angle(node.rotation.y, yaw_of(flat), 0.5)
		if node.position.distance_to(r.last) > 1.05:
			r.last = node.position
			grow("raizinha", node.position - flat.normalized() * 1.1 + Vector3(_dice.randf_range(-0.3, 0.3), 0, _dice.randf_range(-0.3, 0.3)), node.rotation.y + PI, 0.07, 0.10, 0.28, _dice.randf_range(0.7, 1.05), f.awake)
			game.fx.smoke(node.position, Color("d9c8ab"), 1, 0.6, 0.4, 0.2, 0.2)
	for k in range(_live.size() - 1, -1, -1):
		var p: Dictionary = _live[k]
		p.t += dt
		if p.stay:
			p.t = minf(p.t, p.up)
		if p.t >= p.up + p.hold + p.down:
			p.node.queue_free()
			_live.remove_at(k)
			continue
		_dress(p)
		if (p.step as Callable).is_valid():
			p.step.call(p.node, p.t, dt)
	for k in range(_whips.size() - 1, -1, -1):
		var w: Dictionary = _whips[k]
		w.t += dt
		if w.t >= w.secs or w.f.broken:
			w.node.queue_free()
			_whips.remove_at(k)
		else:
			_lash(w)
	for k in range(_swarms.size() - 1, -1, -1):
		var s: Dictionary = _swarms[k]
		s.t += dt
		if s.t >= s.secs * 1.35:
			s.node.queue_free()
			_swarms.remove_at(k)
		else:
			_fly_leaves(s)
	for k in range(_spins.size() - 1, -1, -1):
		var s: Dictionary = _spins[k]
		s.t += dt
		if s.f.state != "salto" and not (s.f.state == "ataque" and s.f.route == "ar"):
			s.left = maxf(float(s.get("left", 1.0)) - dt * 6.0, 0.0)
		if float(s.get("left", 1.0)) <= 0.0:
			s.node.queue_free()
			_spins.remove_at(k)
		else:
			_whirl(s)
	for k in range(_loose.size() - 1, -1, -1):
		var b: Dictionary = _loose[k]
		b.t += dt
		if b.t >= b.life:
			b.node.queue_free()
			_loose.remove_at(k)
		else:
			_fly_petals(b, dt)
	for id in _buds.keys():
		var b: Dictionary = _buds[id]
		b.k = move_toward(b.k, 1.0 if b.on else 0.0, dt * (11.0 if b.on else 6.0))
		b.knock = move_toward(b.knock, 0.0, dt * 6.0)
		if b.k <= 0.0 and not b.on:
			b.node.queue_free()
			_buds.erase(id)
			continue
		var f = b.f
		b.node.position = f.position
		b.node.rotation.y = f.yaw + 0.25 * sin(b.knock * 9.0) * b.knock
		b.node.scale = Vector3.ONE * f.big * 1.10 * lerpf(0.55, 1.0, b.k) * (1.0 + 0.10 * b.knock)
		for m in b.petals.size():
			var open: float = 1.0 - b.k * (1.0 if m < 5 else (0.97 if m < 10 else 0.80))
			b.petals[m].rotation.x = 1.20 * open
