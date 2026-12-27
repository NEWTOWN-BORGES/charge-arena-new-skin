extends "res://scripts/fps/fps_map.gd"
## O mapa do TÁTICO: a ESTUFA do BROTO. A ação é toda lá dentro, debaixo de uma cúpula de vidro: três locais (A o jardim das
## pedras a poente, B a grande árvore ao meio, C o orquidário a nascente), desníveis com rampas (a varanda dos defensores, o
## terraço das pedras, o estrado, o morro do meio) e quatro casas onde se entra (Sementes, Máquinas, Ferramentas e Viveiro).
## Atacantes a sul, defensores a norte. A jogar: AREAS (o chão), COVERS (coberturas), TERRACES e RAMPS (desníveis) e HOUSES;
## o resto é muro de sebes e vidro, com a mata por cima. O aspeto faz-se todo daqui (tactic_plants.gd), sem imagens.

const Plants = preload("res://scripts/fps/tactic_plants.gd")

const CELL := 2.0
const BOUNDS := Rect2(-38, -38, 76, 76)       # x, z, largura, fundo
const WALL := 4.6
const HOUSE := 3.2                            # a altura das paredes das casas
# Por onde se anda: [x0, x1, z0, z1, zona]
const AREAS := [
	[-14, 14, 24, 36, "atk"], [-36, -14, 24, 32, "a"], [14, 36, 24, 32, "c"],
	[-36, -24, 2, 24, "a"], [24, 36, 2, 24, "c"], [-6, 6, -4, 24, "meio"],
	[-24, -6, 6, 12, "meio"], [6, 24, 6, 12, "meio"],
	[-36, -16, -24, 2, "a"], [16, 36, -24, 2, "c"], [-8, 8, -22, -4, "b"],
	[-16, -8, -16, -10, "b"], [8, 16, -16, -10, "b"],
	[-36, 36, -30, -24, "def"], [-10, 10, -36, -30, "def"], [-4, 4, -24, -22, "b"],
	[-24, -6, 14, 22, "sementes"], [6, 24, 14, 22, "maquinas"], [-16, -8, -10, 0, "ferramentas"], [8, 16, -10, 0, "viveiro"],
]
# As coberturas: [x, z, largura, fundo, altura, o quê] (w floreira, m canteiro alto, b pedras, p tanque, t tronco,
# s estante, k máquina, n bancada, r barril). Assentam no chão que houver (ground).
const COVERS := [
	[-29.5, -8, 2.4, 2.4, 1.2, "w"], [-22, -15, 6.0, 2.4, 2.6, "m"], [-25, -1.5, 3.0, 1.0, 1.2, "b"], [-18.5, -5, 1.6, 1.6, 1.6, "w"], [-22, -21.5, 3.0, 2.0, 0.6, "p"],
	[27.5, -12, 2.4, 6.0, 2.6, "m"], [22, -7, 2.4, 2.4, 1.2, "w"], [23.5, -19, 5.0, 1.2, 1.3, "b"], [25, -1.5, 1.6, 1.6, 1.6, "w"], [18, -18, 1.6, 1.6, 1.2, "w"], [22, -21.8, 3.0, 2.0, 0.6, "p"],
	[0, -14, 2.6, 2.6, 1.3, "w"], [0, -14, 1.4, 1.4, 5.8, "t"], [-5, -8, 1.2, 1.2, 4.6, "t"], [5, -8, 1.2, 1.2, 4.6, "t"], [-5, -19, 3.0, 1.2, 1.2, "b"], [5.5, -18, 1.6, 1.6, 2.4, "w"],
	[-3.5, 10, 2.4, 2.4, 1.2, "w"], [4, 1, 1.2, 3.0, 1.6, "b"], [0, 17, 3.0, 1.0, 0.9, "p"],
	[-29, 14, 2.4, 1.2, 1.2, "w"], [-34.5, 6, 2.0, 2.0, 1.6, "w"], [30, 16, 1.2, 3.0, 1.6, "b"], [27, 6, 2.4, 2.4, 1.2, "w"],
	[-11, 26.5, 2.4, 2.4, 1.2, "w"], [11, 26.5, 2.4, 2.4, 1.2, "w"], [-15, 11, 2.0, 1.0, 1.1, "b"], [15, 7, 2.0, 1.0, 1.1, "b"],
	[-13, -27, 1.6, 1.6, 1.3, "w"], [13, -27, 1.6, 1.6, 1.3, "w"],
	[-19.5, 14.7, 3.0, 0.8, 2.2, "s"], [-11, 14.7, 3.0, 0.8, 2.2, "s"], [-19.5, 21.3, 3.0, 0.8, 2.2, "s"], [-11, 21.3, 3.0, 0.8, 2.2, "s"], [-15, 18, 2.4, 1.2, 1.0, "n"],
	[12, 15.4, 2.4, 2.4, 2.6, "k"], [18.5, 20.6, 2.0, 1.6, 1.2, "k"], [17.5, 15.0, 1.6, 1.6, 1.8, "k"], [10.5, 21.2, 2.4, 1.0, 1.0, "n"],
	[-12.5, -0.6, 4.0, 0.8, 2.0, "s"], [-12, -5, 1.6, 1.0, 0.9, "n"], [-9.1, -1.6, 1.0, 1.0, 1.1, "r"],
	[12.5, -0.6, 4.0, 0.8, 2.0, "s"], [12, -5, 2.4, 1.0, 1.0, "n"], [9.1, -1.6, 1.0, 1.0, 1.1, "r"],
]
const SOUND := {"w": "w", "m": "w", "b": "b", "p": "b", "t": "w", "s": "w", "k": "m", "n": "w", "r": "w"}
# Terraços: [x0, x1, z0, z1, altura]; rampas: [x0, x1, z0, z1, altura em z0, altura em z1].
const TERRACES := [
	[-36, 36, -30, -24, 1.2], [-10, 10, -36, -30, 1.2],
	[-36, -31, -14, -4, 1.4],
	[31, 36, -16, -6, 1.4],
	[-6, 6, -4, 4, 1.0],
]
const RAMPS := [
	[-30, -26, -24, -20.5, 1.2, 0.0], [-2, 2, -24, -20.5, 1.2, 0.0], [26, 30, -24, -20.5, 1.2, 0.0],
	[-36, -31, -17.5, -14, 0.0, 1.4], [-36, -31, -4, -0.5, 1.4, 0.0],
	[31, 36, -19.5, -16, 0.0, 1.4], [31, 36, -6, -2.5, 1.4, 0.0],
	[-6, 6, -7, -4, 0.0, 1.0], [-6, 6, 4, 6.5, 1.0, 0.0],
]
# As casas: [zona, letreiro, [x0, x1, z0, z1], paredes finas por lado (o poente, e nascente, n norte): aberturas [o quê, de, até]]
const HOUSES := [
	["sementes", "SEMENTES", [-24, -6, 14, 22], {"o": [["porta", 16.5, 19.5], ["janela", 14.5, 15.9]], "e": [["porta", 16.5, 19.5], ["janela", 20.1, 21.5]]}],
	["maquinas", "MÁQUINAS", [6, 24, 14, 22], {"o": [["porta", 16.5, 19.5], ["janela", 20.1, 21.5]], "e": [["porta", 16.5, 19.5], ["janela", 14.5, 15.9]]}],
	["ferramentas", "FERRAMENTAS", [-16, -8, -10, 0], {"o": [["porta", -6.5, -3.5], ["janela", -2.4, -1.0]], "e": [["porta", -8.5, -5.5]], "n": [["porta", -13.5, -10.5]]}],
	["viveiro", "VIVEIRO", [8, 16, -10, 0], {"e": [["porta", -6.5, -3.5], ["janela", -2.4, -1.0]], "o": [["porta", -8.5, -5.5]], "n": [["porta", 10.5, 13.5]]}],
]
const SITES := {"A": Rect2(-31, -18, 12, 16), "B": Rect2(-6, -19, 12, 12), "C": Rect2(19, -18, 12, 16)}
# Para os bots: onde plantar, onde guardar, para onde olhar quem guarda e onde ficar depois de plantado (a altura é a do chão).
const PLANTS := {"A": [Vector3(-27, 0, -10), Vector3(-24, 0, -5), Vector3(-20, 0, -12)], "B": [Vector3(0, 0, -10), Vector3(-3, 0, -16.5), Vector3(3, 0, -15)], "C": [Vector3(24, 0, -8), Vector3(23, 0, -13), Vector3(24, 0, -4)]}
const HOLDS := {"A": [Vector3(-33.5, 0, -9), Vector3(-25, 0, -18), Vector3(-19, 0, -9)], "B": [Vector3(-4, 0, -20.5), Vector3(3, 0, -20.5), Vector3(-6, 0, -12)], "C": [Vector3(33.5, 0, -11), Vector3(19, 0, -21), Vector3(20, 0, -5)]}
const WATCH := {"A": Vector3(-30, 0, 5), "B": Vector3(0, 0, -1), "C": Vector3(30, 0, 5)}
const POSTS := {"A": [Vector3(-33.5, 0, -6), Vector3(-19, 0, -20), Vector3(-30, 0, 4), Vector3(-17, 0, -3), Vector3(-25, 0, 0)],
	"B": [Vector3(-6, 0, -5), Vector3(6, 0, -5), Vector3(0, 0, -20), Vector3(-7, 0, -21), Vector3(7, 0, -12)],
	"C": [Vector3(33.5, 0, -8), Vector3(18, 0, -22), Vector3(30, 0, 4), Vector3(18, 0, -3), Vector3(25, 0, 0)]}
const SPAWN_ATK := 31.5
const SPAWN_DEF := -33.0
const ZONE_TONE := {"atk": Color("d9ccae"), "def": Color("cdbfa0"), "a": Color("e3c796"), "b": Color("bccca6"), "c": Color("cabfd4"), "meio": Color("d2cab0"),
	"sementes": Color("b98a58"), "maquinas": Color("8f9296"), "ferramentas": Color("b4705a"), "viveiro": Color("bd9566")}
const SITE_TONE := {"A": Color("ffb347"), "B": Color("4fe0b8"), "C": Color("c48dff")}
const HOUSE_TONE := {"sementes": Color("e2b458"), "maquinas": Color("b8684a"), "ferramentas": Color("3f9089"), "viveiro": Color("cfe3c4")}
# O que é cada face (vai no alfa da cor; shaders/tactic_map.gdshader).
const PLAIN := 1.0
const PAVE := 0.9
const HEDGE := 0.8
const BRICK := 0.7
const PLANK := 0.6
const WATER := 0.5
const GLASS := 0.4
const SOIL := 0.3
const LAMP := 0.2

var _kit := {}          # nome -> [malha, [transformações]]
var _leaf_mat: ShaderMaterial

func build(seen: bool = true) -> void:
	name = "Mapa"
	data = {"dentro": [], "solidos": []}
	sun_way = Vector3(-0.42, 0.52, 0.74)
	_make_solid()
	if seen:
		_make_seen()
	_make_paths()

static func walkable(x: float, z: float) -> bool:
	for a in AREAS:
		if x > a[0] and x < a[1] and z > a[2] and z < a[3]:
			return true
	return false

## A altura do chão num ponto: rampas, terraços ou o rés-do-chão.
static func ground(x: float, z: float) -> float:
	for r in RAMPS:
		if x >= r[0] and x <= r[1] and z >= r[2] and z <= r[3]:
			return lerpf(r[4], r[5], (z - r[2]) / (r[3] - r[2]))
	for t in TERRACES:
		if x >= t[0] and x <= t[1] and z >= t[2] and z <= t[3]:
			return t[4]
	return 0.0

static func level(at: Vector3) -> Vector3:
	return Vector3(at.x, ground(at.x, at.z), at.z)

## Os muros: tudo o que não é chão, em quadrados de CELL juntos em retângulos.
static func walls() -> Array:
	var cols := int(BOUNDS.size.x / CELL)
	var rows := int(BOUNDS.size.y / CELL)
	var solid := {}
	for i in cols:
		for j in rows:
			if not walkable(BOUNDS.position.x + (i + 0.5) * CELL, BOUNDS.position.y + (j + 0.5) * CELL):
				solid[Vector2i(i, j)] = true
	var out := []
	for j in rows:
		for i in cols:
			if not solid.has(Vector2i(i, j)):
				continue
			var w := 1
			while solid.has(Vector2i(i + w, j)):
				w += 1
			var h := 1
			while range(w).all(func(k): return solid.has(Vector2i(i + k, j + h))):
				h += 1
			for dx in w:
				for dy in h:
					solid.erase(Vector2i(i + dx, j + dy))
			out.append(Rect2(BOUNDS.position.x + i * CELL, BOUNDS.position.y + j * CELL, w * CELL, h * CELL))
	return out

static func site_at(at: Vector3) -> String:
	for letter in SITES:
		if (SITES[letter] as Rect2).has_point(Vector2(at.x, at.z)):
			return letter
	return ""

static func spawn(attacker: bool, slot: int) -> Transform3D:
	var x: float = [-7.0, -3.5, 0.0, 3.5, 7.0][slot % 5]
	var z := SPAWN_ATK if attacker else SPAWN_DEF
	return Transform3D(Basis(Vector3.UP, 0.0 if attacker else PI), Vector3(x, ground(x, z) + 0.05, z))

# ---- o que é sólido

func _solid_box(at: Vector3, size: Vector3, sound: String, bodies: Dictionary, turn := Basis.IDENTITY) -> void:
	if not bodies.has(sound):
		var body := StaticBody3D.new()
		body.name = "Solido_" + sound
		body.collision_layer = Rules.WORLD
		body.collision_mask = 0
		body.set_meta("som", sound)
		add_child(body)
		bodies[sound] = body
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.transform = Transform3D(turn, at)
	(bodies[sound] as StaticBody3D).add_child(shape)

## Um troço da parede fina de uma casa, entre `a` e `b` ao longo de x (norte/sul) ou de z (poente/nascente).
static func _piece(along_x: bool, at: float, a: float, b: float, y0: float, y1: float) -> Array:
	var mid := Vector3((a + b) * 0.5, (y0 + y1) * 0.5, at) if along_x else Vector3(at, (y0 + y1) * 0.5, (a + b) * 0.5)
	var size := Vector3(b - a, y1 - y0, 0.4) if along_x else Vector3(0.4, y1 - y0, b - a)
	return [mid, size]

static func house_walls(house: Array) -> Array:
	var r: Array = house[2]
	var out := []
	for side in house[3]:
		var along_x: bool = side == "n" or side == "s"
		var at: float = {"o": r[0], "e": r[1], "n": r[2], "s": r[3]}[side]
		var cursor: float = r[0] if along_x else r[2]
		var end: float = r[1] if along_x else r[3]
		var holes: Array = (house[3][side] as Array).duplicate()
		holes.sort_custom(func(p, q): return p[1] < q[1])
		for hole in holes:
			if hole[1] > cursor:
				out.append(_piece(along_x, at, cursor, hole[1], 0.0, HOUSE))
			if hole[0] == "porta":
				out.append(_piece(along_x, at, hole[1], hole[2], 2.5, HOUSE))
			else:
				out.append(_piece(along_x, at, hole[1], hole[2], 0.0, 1.1))
				out.append(_piece(along_x, at, hole[1], hole[2], 2.2, HOUSE))
			cursor = hole[2]
		if end > cursor:
			out.append(_piece(along_x, at, cursor, end, 0.0, HOUSE))
	return out

## A rampa é uma tábua inclinada: o cimo passa pelas duas alturas.
func _solid_ramp(r: Array, bodies: Dictionary) -> void:
	var run: float = r[3] - r[2]
	var rise: float = r[4] - r[5]
	var turn := Basis(Vector3.RIGHT, atan2(rise, run))
	var top := Vector3((r[0] + r[1]) * 0.5, (r[4] + r[5]) * 0.5, (r[2] + r[3]) * 0.5)
	_solid_box(top - turn.y * 0.15, Vector3(r[1] - r[0], 0.3, Vector2(run, rise).length()), "b", bodies, turn)

func _make_solid() -> void:
	var bodies := {}
	_solid_box(Vector3(0, -0.5, 0), Vector3(BOUNDS.size.x, 1.0, BOUNDS.size.y), "b", bodies)
	for r in walls():
		var c: Vector2 = r.get_center()
		_solid_box(Vector3(c.x, WALL * 0.5, c.y), Vector3(r.size.x, WALL, r.size.y), "b", bodies)
	for t in TERRACES:
		_solid_box(Vector3((t[0] + t[1]) * 0.5, t[4] * 0.5, (t[2] + t[3]) * 0.5), Vector3(t[1] - t[0], t[4], t[3] - t[2]), "b", bodies)
	for r in RAMPS:
		_solid_ramp(r, bodies)
	for c in COVERS:
		_solid_box(Vector3(c[0], ground(c[0], c[1]) + c[4] * 0.5, c[1]), Vector3(c[2], c[4], c[3]), SOUND[c[5]], bodies)
	for house in HOUSES:
		for piece in house_walls(house):
			_solid_box(piece[0], piece[1], "w", bodies)
		var r: Array = house[2]
		_solid_box(Vector3((r[0] + r[1]) * 0.5, HOUSE + 0.13, (r[2] + r[3]) * 0.5), Vector3(r[1] - r[0] + 0.4, 0.26, r[3] - r[2] + 0.4), "w", bodies)

# ---- o que se vê: uma malha grande com a cor nos vértices, as plantas repetidas e os bichos

static func _c(tone: Color, kind: float = PLAIN) -> Color:
	return Color(tone, kind)

func _face(st: SurfaceTool, pts: Array, normal: Vector3, tone: Color) -> void:
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_normal(normal)
		st.set_color(tone.srgb_to_linear())
		st.add_vertex(pts[k])

## Uma caixa sem fundo: os lados em `side`, o topo em `top`.
func _block(st: SurfaceTool, c: Vector3, s: Vector3, side: Color, top: Color) -> void:
	var a := c - s * 0.5
	var b := c + s * 0.5
	_face(st, [Vector3(a.x, b.y, b.z), Vector3(b.x, b.y, b.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z)], Vector3.BACK, side)
	_face(st, [Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z), Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z)], Vector3.FORWARD, side)
	_face(st, [Vector3(b.x, b.y, b.z), Vector3(b.x, b.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z)], Vector3.RIGHT, side)
	_face(st, [Vector3(a.x, b.y, a.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, b.z), Vector3(a.x, a.y, a.z)], Vector3.LEFT, side)
	_face(st, [Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)], Vector3.UP, top)

func _box(st: SurfaceTool, c: Vector3, s: Vector3, tone: Color) -> void:
	_block(st, c, s, tone, tone.lightened(0.1))

func _flat(st: SurfaceTool, x0: float, x1: float, z0: float, z1: float, y: float, tone: Color) -> void:
	_face(st, [Vector3(x0, y, z0), Vector3(x1, y, z0), Vector3(x1, y, z1), Vector3(x0, y, z1)], Vector3.UP, tone)

## Uma viga entre dois pontos (só para o que se vê).
func _beam(st: SurfaceTool, a: Vector3, b: Vector3, thick: float, tone: Color) -> void:
	var along := (b - a).normalized()
	var u := along.cross(Vector3.UP if absf(along.y) < 0.9 else Vector3.RIGHT).normalized() * thick * 0.5
	var v := along.cross(u).normalized() * thick * 0.5
	var ring := [u + v, -u + v, -u - v, u - v]
	for k in 4:
		var p: Vector3 = ring[k]
		var q: Vector3 = ring[(k + 1) % 4]
		var out := (p + q).normalized()
		_face(st, [a + p, a + q, b + q, b + p] if out.cross(along).dot(q - p) > 0.0 else [a + q, a + p, b + p, b + q], out, tone)

## Uma placa fina encostada a um muro: centro `face`, virada para `n`, de `y0` a `y1`, saliente `out`.
func _panel(st: SurfaceTool, face: Vector2, n: Vector2, side: Vector2, wide: float, y0: float, y1: float, out: float, tone: Color) -> void:
	var mid := Vector3(face.x + n.x * out * 0.5, (y0 + y1) * 0.5, face.y + n.y * out * 0.5)
	var size := Vector3(absf(side.x) * wide + absf(n.x) * out, y1 - y0, absf(side.y) * wide + absf(n.y) * out)
	_box(st, mid, size, tone)

## Junta uma peça do kit (tactic_plants.gd) num sítio; todas as iguais vão numa só chamada de desenho.
func _put(kind: String, at: Vector3, turn: float = 0.0, scale_by: float = 1.0, tilt: Basis = Basis.IDENTITY) -> void:
	if not _kit.has(kind):
		_kit[kind] = [_mesh(kind), []]
	_kit[kind][1].append(Transform3D(tilt * Basis(Vector3.UP, turn).scaled(Vector3.ONE * scale_by), at))

func _mesh(kind: String) -> ArrayMesh:
	var n := int(kind.right(1)) if kind.right(1).is_valid_int() else 0
	match kind.rstrip("0123456789"):
		"sebe": return Plants.cluster(100 + n)
		"tufo": return Plants.tuft(200 + n)
		"feto": return Plants.fern(300 + n)
		"palmeira": return Plants.palm([6.5, 8.0, 9.5][n % 3], 400 + n)
		"bananeira": return Plants.broadleaf(500 + n)
		"bola": return Plants.bush(600 + n, [0.55, 0.8, 1.0][n % 3], n)
		"copa": return Plants.bush(650 + n, 1.9, n)
		"flor": return Plants.flowers(700 + n, [Color("ff6fa5"), Color("ffffff"), Color("ffb63a"), Color("b98cff")][n % 4])
		"cato": return Plants.cactus(800 + n)
		"suculenta": return Plants.succulent(900 + n)
		"pedra": return Plants.rock(1000 + n)
		"liana": return Plants.vine(1100 + n)
		"nenufar": return Plants.lily(1200 + n, n == 1)
		"vaso": return Plants.pot(1300 + n)
		"ra": return Plants.frog()
		"tartaruga": return Plants.turtle()
	return Plants.tuft(1)

func _solid_look(tag: String, mesh: ArrayMesh, mat: Material) -> void:
	var out := MeshInstance3D.new()
	out.name = tag
	out.mesh = mesh
	out.material_override = mat
	out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(out)

func _paint_mat() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/tactic_map.gdshader")
	mat.set_shader_parameter("grain", load("res://art/fps/ruido.png"))
	return mat

func _make_seen() -> void:
	_leaf_mat = ShaderMaterial.new()
	_leaf_mat.shader = load("res://shaders/tactic_leaf.gdshader")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	_see_floor(st, dice)
	_see_levels(st, dice)
	_see_walls(st, dice)
	_see_houses(st, dice)
	_see_covers(st, dice)
	_see_garden(dice)
	_see_outside(dice)
	_solid_look("Estufa", st.commit(), _paint_mat())
	_see_wood()
	for kind in _kit:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = _kit[kind][0]
		many.instance_count = _kit[kind][1].size()
		for k in many.instance_count:
			many.set_instance_transform(k, _kit[kind][1][k])
		var inst := MultiMeshInstance3D.new()
		inst.name = "Planta_" + kind
		inst.multimesh = many
		inst.material_override = _leaf_mat
		inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(inst)
	_kit = {}
	_see_fauna(dice)
	_see_signs()

func _see_floor(st: SurfaceTool, dice: RandomNumberGenerator) -> void:
	for k in AREAS.size():
		var a: Array = AREAS[k]
		var kind: float = {"sementes": PLANK, "viveiro": PLANK, "ferramentas": BRICK}.get(a[4], PAVE)
		_flat(st, a[0], a[1], a[2], a[3], 0.001 * (k % 5), _c(ZONE_TONE[a[4]], kind))
	# Por fora, o chão da mata.
	_flat(st, -64, 64, -64, 64, -0.03, _c(Color("5d7f47"), SOIL))
	# Os contornos dos locais, pintados no chão.
	for letter in SITES:
		var r: Rect2 = SITES[letter]
		var tone := _c(SITE_TONE[letter])
		for edge in [[r.position.x, r.end.x, r.position.y, r.position.y + 0.2], [r.position.x, r.end.x, r.end.y - 0.2, r.end.y],
				[r.position.x, r.position.x + 0.2, r.position.y, r.end.y], [r.end.x - 0.2, r.end.x, r.position.y, r.end.y]]:
			_flat(st, edge[0], edge[1], edge[2], edge[3], 0.015, tone)
	# Areia no jardim das pedras.
	for p in [[-27.0, -19.5, 1.6], [-26.5, -12.0, 1.3], [-20.0, -1.0, 1.1], [-33.0, 9.0, 1.4]]:
		_flat(st, p[0] - p[2], p[0] + p[2], p[1] - p[2], p[1] + p[2], ground(p[0], p[1]) + 0.008, _c(Color("e9cf98"), SOIL))
		for k in 4:
			var at := Vector3(p[0] + dice.randf_range(-p[2], p[2]), 0.0, p[1] + dice.randf_range(-p[2], p[2]))
			_put("suculenta%d" % (k % 3), level(at), dice.randf() * TAU, dice.randf_range(0.6, 0.9))

func _see_levels(st: SurfaceTool, dice: RandomNumberGenerator) -> void:
	var look := [
		[_c(Color("aa8470"), BRICK), _c(Color("c9a272"), PLANK)], [_c(Color("aa8470"), BRICK), _c(Color("c9a272"), PLANK)],
		[_c(Color("b9ad96"), BRICK), _c(Color("e6c68c"), SOIL)],
		[_c(Color("8a5f3a"), PLANK), _c(Color("c9a06a"), PLANK)],
		[_c(Color("b9b09a"), BRICK), _c(Color("8cae5c"), SOIL)]]
	for k in TERRACES.size():
		var t: Array = TERRACES[k]
		_block(st, Vector3((t[0] + t[1]) * 0.5, t[4] * 0.5, (t[2] + t[3]) * 0.5), Vector3(t[1] - t[0], t[4], t[3] - t[2]), look[k][0], look[k][1])
	for r in RAMPS:
		var steps := int(ceilf(maxf(r[4], r[5]) / 0.2))
		for i in steps:
			var z0 := lerpf(r[2], r[3], float(i) / steps)
			var z1 := lerpf(r[2], r[3], float(i + 1) / steps)
			var top := lerpf(r[4], r[5], (i + 0.5) / steps)
			_block(st, Vector3((r[0] + r[1]) * 0.5, top * 0.5, (z0 + z1) * 0.5), Vector3(r[1] - r[0], top, z1 - z0), _c(Color("bfb5a0"), BRICK), _c(Color("ded5c0"), PAVE))
			# As bordas de pedra clara.
			for x in [r[0] + 0.08, r[1] - 0.08]:
				if absf(x) < 35.7:
					_box(st, Vector3(x, top + 0.09, (z0 + z1) * 0.5), Vector3(0.14, 0.18, z1 - z0), _c(Color("e8e1d0")))
	# Vasos e flores ao fundo da varanda.
	for k in 22:
		var x := -34.0 + k * 3.2
		if absf(x) < 9.0:
			continue
		_put("vaso%d" % (k % 2), Vector3(x, 1.2, -29.5), k * 1.3)
		_put("flor%d" % (k % 4), Vector3(x, 1.62, -29.5), k * 0.7, 0.75)
	# Catos, pedras e a tartaruga no terraço das pedras.
	for k in 9:
		var z := -13.4 + k * 1.15
		_put("cato%d" % (k % 3), Vector3(-35.45, 1.4, z), k * 2.1, dice.randf_range(0.8, 1.15))
		if k % 3 == 1:
			_put("pedra%d" % (k % 3), Vector3(-35.2, 1.4, z + 0.5), k * 1.7, 0.9)
	_put("tartaruga", Vector3(-34.9, 1.4, -4.6), 2.2)
	# A pérgula do estrado, com lianas e orquídeas.
	for x in [31.3, 35.7]:
		for z in [-15.7, -6.3]:
			_box(st, Vector3(x, 2.85, z), Vector3(0.16, 2.9, 0.16), _c(Color("8a5f3a"), PLANK))
	for z in [-15.7, -13.35, -11.0, -8.65, -6.3]:
		_box(st, Vector3(33.5, 4.36, z), Vector3(4.8, 0.14, 0.18), _c(Color("9a6b42"), PLANK))
		for k in 5:
			_put("liana%d" % (k % 3), Vector3(31.6 + k * 0.95, 4.3, z), k * 1.9, dice.randf_range(0.6, 0.95))
	for k in 10:
		_put("flor3", Vector3(35.4, 1.4, -15.2 + k * 0.95), k * 2.3, 1.0)

## O que há do lado aberto de cada troço de muro (2 m): sebe, vidro caiado ou tijolo com lianas; dentro das casas, a parede delas.
func _see_walls(st: SurfaceTool, dice: RandomNumberGenerator) -> void:
	for r in walls():
		var c: Vector2 = r.get_center()
		_block(st, Vector3(c.x, WALL * 0.5, c.y), Vector3(r.size.x, WALL, r.size.y), _c(Color("528045"), HEDGE), _c(Color("68984a"), HEDGE))
	var cols := int(BOUNDS.size.x / CELL)
	var rows := int(BOUNDS.size.y / CELL)
	for i in cols:
		for j in rows:
			var c := Vector2(BOUNDS.position.x + (i + 0.5) * CELL, BOUNDS.position.y + (j + 0.5) * CELL)
			if walkable(c.x, c.y):
				continue
			for n in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				var open: Vector2 = c + n * CELL
				if walkable(open.x, open.y):
					_see_face(st, dice, c + n * (CELL * 0.5), n, _zone_at(open.x, open.y), i if n.y != 0.0 else j, j if n.y != 0.0 else i)

func _see_face(st: SurfaceTool, dice: RandomNumberGenerator, face: Vector2, n: Vector2, zone: String, along: int, line: int) -> void:
	var side := Vector2(-n.y, n.x)
	var turn := atan2(n.x, n.y)
	if HOUSE_TONE.has(zone):
		var wall: Color = HOUSE_TONE[zone]
		_panel(st, face, n, side, 2.0, 0.0, HOUSE, 0.04, _c(wall.lightened(0.06), BRICK if zone in ["maquinas", "ferramentas"] else PLANK))
		_panel(st, face, n, side, 2.0, 0.0, 0.25, 0.07, _c(wall.darkened(0.45)))
		return
	var bloom: String = "flor%d" % {"a": 2, "c": 3, "b": 1}.get(zone, along % 4)
	var style := posmod(int(floor(along / 3.0)) * 7 + line * 3, 6)
	if style == 4:      # tijolo com lianas
		_panel(st, face, n, side, 2.0, 0.0, WALL - 0.02, 0.05, _c(Color("b79078"), BRICK))
		for k in 3:
			var hang := face + side * (-0.66 + k * 0.66 + dice.randf_range(-0.2, 0.2)) + n * 0.1
			_put("liana%d" % (k % 3), Vector3(hang.x, WALL + 0.05, hang.y), turn, dice.randf_range(1.1, 2.0))
	elif style == 2:    # vidro caiado em caixilhos de ferro branco
		_panel(st, face, n, side, 2.0, 0.0, 0.9, 0.08, _c(Color("b98d6a"), BRICK))
		_panel(st, face, n, side, 2.0, 0.9, 4.3, 0.03, _c(Color("bfe3d2"), GLASS))
		for k in 4:
			_panel(st, face + side * (-0.96 + k * 0.64), n, side, 0.08, 0.9, 4.35, 0.09, _c(Color("f3f7f2")))
		for y in [0.9, 2.55, 4.28]:
			_panel(st, face, n, side, 2.0, y, y + 0.09, 0.1, _c(Color("f3f7f2")))
	else:               # sebe sobre um murete de pedra
		_panel(st, face, n, side, 2.0, 0.0, 0.7, 0.1, _c(Color("cfc7b2"), BRICK))
		for k in 2:
			for row in 4:
				var leaves := face + side * (-0.5 + k + dice.randf_range(-0.12, 0.12)) + n * 0.02
				_put("sebe%d" % ((along + row + k) % 3), Vector3(leaves.x, 1.18 + row * 0.94 + dice.randf_range(-0.1, 0.1), leaves.y), turn, dice.randf_range(0.95, 1.15))
		if dice.randf() < 0.14:
			var bud := face + side * dice.randf_range(-0.6, 0.6) + n * 0.2
			_put(bloom, Vector3(bud.x, dice.randf_range(1.3, 3.0), bud.y), turn, 1.3, Basis(Vector3(side.x, 0, side.y), -PI * 0.5))
	# O remate em cima e o canteiro rente ao chão.
	_panel(st, face, n, side, 2.0, WALL - 0.16, WALL + 0.04, 0.16, _c(Color("e8e1d0")))
	if dice.randf() < 0.3:
		var drop := face + side * dice.randf_range(-0.7, 0.7) + n * 0.2
		_put("liana%d" % (along % 3), Vector3(drop.x, WALL, drop.y), turn, dice.randf_range(0.7, 1.3))
	var bed := face + n * 0.3
	if ground(bed.x, bed.y) == 0.0:
		_flat(st, bed.x - absf(side.x) - absf(n.x) * 0.28, bed.x + absf(side.x) + absf(n.x) * 0.28,
			bed.y - absf(side.y) - absf(n.y) * 0.28, bed.y + absf(side.y) + absf(n.y) * 0.28, 0.012, _c(Color("7a5a3c"), SOIL))
	for k in 2:
		var spot := face + side * (-0.55 + k * 1.1 + dice.randf_range(-0.25, 0.25)) + n * dice.randf_range(0.2, 0.34)
		_put("tufo%d" % ((along + k) % 3), Vector3(spot.x, ground(spot.x, spot.y), spot.y), dice.randf() * TAU, dice.randf_range(0.8, 1.3))
	var roll := dice.randf()
	var here := face + side * dice.randf_range(-0.7, 0.7) + n * 0.36
	if roll < 0.14:
		_put("feto%d" % (along % 3), Vector3(here.x, ground(here.x, here.y), here.y), dice.randf() * TAU, dice.randf_range(0.8, 1.15))
	elif roll < 0.24:
		_put(bloom, Vector3(here.x, ground(here.x, here.y), here.y), dice.randf() * TAU)

func _see_houses(st: SurfaceTool, dice: RandomNumberGenerator) -> void:
	var white := _c(Color("f3f7f2"))
	for house in HOUSES:
		var zone: String = house[0]
		var tone: Color = HOUSE_TONE[zone]
		var kind: float = BRICK if zone in ["maquinas", "ferramentas"] else PLANK
		for piece in house_walls(house):
			_block(st, piece[0], piece[1], _c(tone, kind), _c(tone.darkened(0.2)))
		var r: Array = house[2]
		# Os caixilhos das portas e das janelas.
		for side in house[3]:
			var along_x: bool = side == "n" or side == "s"
			var at: float = {"o": r[0], "e": r[1], "n": r[2], "s": r[3]}[side]
			for hole in house[3][side]:
				var y0 := 0.0 if hole[0] == "porta" else 1.1
				var y1 := 2.5 if hole[0] == "porta" else 2.2
				for edge in [hole[1], hole[2]]:
					_box(st, Vector3(edge, (y0 + y1) * 0.5, at) if along_x else Vector3(at, (y0 + y1) * 0.5, edge), Vector3(0.14, y1 - y0, 0.52) if along_x else Vector3(0.52, y1 - y0, 0.14), white)
				var mid: float = (hole[1] + hole[2]) * 0.5
				var wide: float = hole[2] - hole[1] + 0.14
				for y in ([y1] if hole[0] == "porta" else [y0, y1]):
					_box(st, Vector3(mid, y, at) if along_x else Vector3(at, y, mid), Vector3(wide, 0.12, 0.54) if along_x else Vector3(0.54, 0.12, wide), white)
		# O teto por dentro e o telhado de duas águas, de vidro caiado, com as vigas.
		var x0: float = r[0] - 0.25
		var x1: float = r[1] + 0.25
		var z0: float = r[2] - 0.25
		var z1: float = r[3] + 0.25
		_face(st, [Vector3(x0, HOUSE, z1), Vector3(x1, HOUSE, z1), Vector3(x1, HOUSE, z0), Vector3(x0, HOUSE, z0)], Vector3.DOWN, _c(Color("f0d9b0"), PLANK))
		_box(st, Vector3((x0 + x1) * 0.5, HOUSE + 0.13, (z0 + z1) * 0.5), Vector3(x1 - x0, 0.24, z1 - z0), _c(tone.darkened(0.3)))
		var long_x: bool = (x1 - x0) >= (z1 - z0)
		var low := HOUSE + 0.26
		var high := HOUSE + 1.45
		var glass := _c(Color("c6e8da"), GLASS)
		var cap := _c(tone.lightened(0.05), kind)
		if long_x:
			var zm := (z0 + z1) * 0.5
			var up := Vector3(0, (z1 - z0) * 0.5, high - low).normalized()
			_face(st, [Vector3(x0, low, z1), Vector3(x0, high, zm), Vector3(x1, high, zm), Vector3(x1, low, z1)], up, glass)
			_face(st, [Vector3(x1, low, z0), Vector3(x1, high, zm), Vector3(x0, high, zm), Vector3(x0, low, z0)], Vector3(0, up.y, -up.z), glass)
			_face(st, [Vector3(x0, low, z0), Vector3(x0, high, zm), Vector3(x0, low, z1), Vector3(x0, low, z1)], Vector3.LEFT, cap)
			_face(st, [Vector3(x1, low, z1), Vector3(x1, high, zm), Vector3(x1, low, z0), Vector3(x1, low, z0)], Vector3.RIGHT, cap)
			for k in int((x1 - x0) / 3.0) + 2:
				var x := minf(x0 + k * 3.0, x1)
				_beam(st, Vector3(x, low + 0.02, z0), Vector3(x, high + 0.02, zm), 0.09, white)
				_beam(st, Vector3(x, low + 0.02, z1), Vector3(x, high + 0.02, zm), 0.09, white)
			_box(st, Vector3((x0 + x1) * 0.5, high + 0.04, zm), Vector3(x1 - x0, 0.14, 0.16), white)
		else:
			var xm := (x0 + x1) * 0.5
			var up := Vector3(high - low, (x1 - x0) * 0.5, 0).normalized()
			_face(st, [Vector3(x0, low, z0), Vector3(xm, high, z0), Vector3(xm, high, z1), Vector3(x0, low, z1)], Vector3(-up.x, up.y, 0), glass)
			_face(st, [Vector3(x1, low, z1), Vector3(xm, high, z1), Vector3(xm, high, z0), Vector3(x1, low, z0)], up, glass)
			_face(st, [Vector3(x1, low, z0), Vector3(xm, high, z0), Vector3(x0, low, z0), Vector3(x0, low, z0)], Vector3.FORWARD, cap)
			_face(st, [Vector3(x0, low, z1), Vector3(xm, high, z1), Vector3(x1, low, z1), Vector3(x1, low, z1)], Vector3.BACK, cap)
			for k in int((z1 - z0) / 3.0) + 2:
				var z := minf(z0 + k * 3.0, z1)
				_beam(st, Vector3(x0, low + 0.02, z), Vector3(xm, high + 0.02, z), 0.09, white)
				_beam(st, Vector3(x1, low + 0.02, z), Vector3(xm, high + 0.02, z), 0.09, white)
			_box(st, Vector3(xm, high + 0.04, (z0 + z1) * 0.5), Vector3(0.16, 0.14, z1 - z0), white)
		# Os candeeiros.
		for k in 2:
			var lamp := Vector3(lerpf(r[0], r[1], 0.28 + 0.44 * k), HOUSE - 0.45, (r[2] + r[3]) * 0.5) if long_x else Vector3((r[0] + r[1]) * 0.5, HOUSE - 0.45, lerpf(r[2], r[3], 0.28 + 0.44 * k))
			_box(st, lamp + Vector3(0, 0.24, 0), Vector3(0.05, 0.45, 0.05), _c(Color("2b2b30")))
			_box(st, lamp, Vector3(0.42, 0.14, 0.42), _c(Color("ffe4a0"), LAMP))
			_box(st, lamp + Vector3(0, 0.1, 0), Vector3(0.52, 0.08, 0.52), _c(Color("34343c")))
	# Os canos das máquinas, as ferramentas penduradas e os sacos de sementes.
	for y in [2.75, 2.98]:
		_box(st, Vector3(15, y, 14.16), Vector3(17.2, 0.14, 0.14), _c(Color("e08f58") if y < 2.9 else Color("7f8b95")))
		_box(st, Vector3(15, y, 21.84), Vector3(17.2, 0.14, 0.14), _c(Color("7f8b95")))
	for k in 6:
		var x := -15.2 + k * 1.3
		if x > -13.8 and x < -10.2:
			continue
		_box(st, Vector3(x, 1.7, -9.72), Vector3(0.09, 1.1, 0.08), _c(Color("9a6b42"), PLANK))
		_box(st, Vector3(x, 2.3 if k % 2 == 0 else 1.1, -9.72), Vector3(0.36, 0.2, 0.09), _c(Color("8f98a0")))
	for p in [[-22.6, 15.0], [-22.0, 15.5], [-22.6, 20.9], [-7.4, 15.1], [-14.4, 21.4], [-15.6, 14.6]]:
		var h := dice.randf_range(0.45, 0.62)
		_box(st, Vector3(p[0], h * 0.5, p[1]), Vector3(0.55, h, 0.55), _c(Color("cfb98a"), SOIL))
		_box(st, Vector3(p[0], h + 0.06, p[1]), Vector3(0.3, 0.12, 0.3), _c(Color("b39a6a"), SOIL))

func _see_covers(st: SurfaceTool, dice: RandomNumberGenerator) -> void:
	for c in COVERS:
		var y := ground(c[0], c[1])
		var at := Vector3(c[0], y + c[4] * 0.5, c[1])
		var size := Vector3(c[2], c[4], c[3])
		var top: float = y + c[4]
		match c[5]:
			"w":
				_block(st, at, size, _c(Color("c98d52"), PLANK), _c(Color("6a4a30"), SOIL))
				for edge in [[0.0, c[3] * 0.5, c[2] + 0.12, 0.14], [0.0, -c[3] * 0.5, c[2] + 0.12, 0.14], [c[2] * 0.5, 0.0, 0.14, c[3] + 0.12], [-c[2] * 0.5, 0.0, 0.14, c[3] + 0.12]]:
					_box(st, Vector3(c[0] + edge[0], top - 0.05, c[1] + edge[1]), Vector3(edge[2], 0.12, edge[3]), _c(Color("8a5a34"), PLANK))
				if not (c[0] == 0 and c[1] == -14):
					for k in int(c[2] * c[3] * 1.6) + 2:
						var p := Vector3(c[0] + dice.randf_range(-c[2], c[2]) * 0.36, top, c[1] + dice.randf_range(-c[3], c[3]) * 0.36)
						if k % 3 == 0:
							_put("flor%d" % (k % 4), p, dice.randf() * TAU, 0.7)
						else:
							_put("tufo%d" % (k % 3), p, dice.randf() * TAU, 0.8)
			"m":
				_block(st, at, size, _c(Color("d8754a"), BRICK), _c(Color("e8e1d0")))
				_box(st, Vector3(c[0], top - 0.09, c[1]), Vector3(c[2] + 0.14, 0.18, c[3] + 0.14), _c(Color("e8e1d0")))
				var n := int(maxf(c[2], c[3]) / 1.3)
				for k in n:
					var off := (k - (n - 1) * 0.5) * 1.3
					var p := Vector3(c[0] + (off if c[2] > c[3] else 0.0), top - 0.1, c[1] + (0.0 if c[2] > c[3] else off))
					_put("bola%d" % (k % 2), p, dice.randf() * TAU)
					_put("liana%d" % (k % 3), p + (Vector3(0, 0, c[3] * 0.5 + 0.1) if c[2] > c[3] else Vector3(c[2] * 0.5 + 0.1, 0, 0)), 0.0 if c[2] > c[3] else PI * 0.5, 0.9)
			"b":
				_block(st, at, size, _c(Color("cfc8b4"), BRICK), _c(Color("8aa862"), SOIL))
				_box(st, Vector3(c[0], top - 0.07, c[1]), Vector3(c[2] + 0.06, 0.1, c[3] + 0.06), _c(Color("e2dccb")))
				_put("pedra0", Vector3(c[0] + c[2] * 0.5 + 0.15, y, c[1] + c[3] * 0.2), dice.randf() * TAU, 0.6)
				_put("pedra1", Vector3(c[0] - c[2] * 0.5 - 0.12, y, c[1] - c[3] * 0.3), dice.randf() * TAU, 0.45)
			"p":
				var rim := 0.22
				for edge in [[0.0, c[3] * 0.5 - rim * 0.5, c[2], rim], [0.0, -c[3] * 0.5 + rim * 0.5, c[2], rim], [c[2] * 0.5 - rim * 0.5, 0.0, rim, c[3]], [-c[2] * 0.5 + rim * 0.5, 0.0, rim, c[3]]]:
					_block(st, Vector3(c[0] + edge[0], y + c[4] * 0.5, c[1] + edge[1]), Vector3(edge[2], c[4], edge[3]), _c(Color("d9d2c0"), BRICK), _c(Color("efe9da")))
				_flat(st, c[0] - c[2] * 0.5 + rim, c[0] + c[2] * 0.5 - rim, c[1] - c[3] * 0.5 + rim, c[1] + c[3] * 0.5 - rim, top - 0.07, _c(Color("2f9aa0"), WATER))
				for k in 4:
					var p := Vector3(c[0] + (k - 1.5) * c[2] * 0.2, top - 0.055, c[1] + (0.22 if k % 2 == 0 else -0.22) * c[3])
					_put("nenufar%d" % (1 if k == 1 else 0), p, dice.randf() * TAU, 0.75)
				_put("ra", Vector3(c[0] - c[2] * 0.3, top - 0.05, c[1] + 0.22 * c[3]), dice.randf() * TAU)
			"s":
				_block(st, at, size - Vector3(0.1, 0, 0.36), _c(Color("8a5f3a"), PLANK), _c(Color("a5764a"), PLANK))
				for shelf in [0.08, 0.78, 1.48, c[4] - 0.06]:
					_box(st, Vector3(c[0], y + shelf, c[1]), Vector3(c[2], 0.09, c[3]), _c(Color("c49460"), PLANK))
				for x in [c[0] - c[2] * 0.5 + 0.05, c[0] + c[2] * 0.5 - 0.05]:
					_box(st, Vector3(x, at.y, c[1]), Vector3(0.1, c[4], c[3]), _c(Color("a5764a"), PLANK))
				for shelf in [0.12, 0.82, 1.52]:
					var x: float = c[0] - c[2] * 0.5 + 0.28
					while x < c[0] + c[2] * 0.5 - 0.2:
						var h := dice.randf_range(0.2, 0.46)
						var jar: Color = [Color("e8b04a"), Color("7fb8c4"), Color("c86a5a"), Color("9ab86a"), Color("cfb98a")][dice.randi() % 5]
						for front in [c[3] * 0.5 - 0.14, -c[3] * 0.5 + 0.14]:
							_box(st, Vector3(x, y + shelf + h * 0.5, c[1] + front), Vector3(0.24, h, 0.22), _c(jar))
						x += dice.randf_range(0.34, 0.55)
			"k":
				_block(st, at, size, _c(Color("7f8b95")), _c(Color("9aa6b0")))
				for band in [0.2, c[4] - 0.22]:
					_box(st, Vector3(c[0], y + band, c[1]), Vector3(c[2] + 0.1, 0.14, c[3] + 0.1), _c(Color("4a525c")))
				_box(st, Vector3(c[0], at.y, c[1]), Vector3(c[2] * 0.6, c[4] * 0.55, c[3] + 0.04), _c(Color("e08f58")))
				_box(st, Vector3(c[0], at.y, c[1]), Vector3(c[2] + 0.04, c[4] * 0.3, c[3] * 0.4), _c(Color("e08f58")))
				for s in [-1.0, 1.0]:
					_box(st, Vector3(c[0] + 0.3, at.y + 0.15, c[1] + s * (c[3] * 0.5 + 0.05)), Vector3(0.3, 0.3, 0.05), _c(Color("fff2c8"), LAMP))
				_box(st, Vector3(c[0] - c[2] * 0.25, (top + HOUSE) * 0.5, c[1]), Vector3(0.24, HOUSE - top, 0.24), _c(Color("7f8b95")))
			"n":
				_block(st, at, size - Vector3(0.14, 0, 0.14), _c(Color("8a5f3a"), PLANK), _c(Color("8a5f3a"), PLANK))
				_box(st, Vector3(c[0], top - 0.06, c[1]), Vector3(c[2], 0.12, c[3]), _c(Color("d9b07a"), PLANK))
				for k in int(c[2] / 0.6):
					var p := Vector3(c[0] - c[2] * 0.5 + 0.35 + k * 0.6, top, c[1] + dice.randf_range(-0.2, 0.2))
					if k % 2 == 0:
						_put("vaso%d" % (k % 2), p, dice.randf() * TAU, 0.5)
						_put("tufo%d" % (k % 3), p + Vector3(0, 0.22, 0), dice.randf() * TAU, 0.55)
					else:
						_box(st, p + Vector3(0, 0.05, 0), Vector3(0.34, 0.1, 0.22), _c(Color("7f8b95")))
			"r":
				var foot := Vector3(c[0], y, c[1])
				var head := Vector3(c[0], top, c[1])
				for k in 8:
					var a := TAU * k / 8.0
					var b := TAU * (k + 1) / 8.0
					var p: Vector3 = Vector3(cos(a), 0, sin(a)) * c[2] * 0.54
					var q: Vector3 = Vector3(cos(b), 0, sin(b)) * c[2] * 0.54
					var stave := _c(Color("b77a44") if k % 2 == 0 else Color("a56a38"), PLANK)
					_face(st, [head + q, head + p, foot + p, foot + q], (p + q).normalized(), stave)
					_face(st, [head, head + p, head + q, head + q], Vector3.UP, stave)
				for band in [0.16, c[4] - 0.16]:
					_box(st, Vector3(c[0], y + band, c[1]), Vector3(c[2] * 1.02, 0.08, c[3] * 1.02), _c(Color("4a525c")))

## O que enfeita o chão (sem colisão, sempre baixo ou rente aos muros).
func _see_garden(dice: RandomNumberGenerator) -> void:
	# Vasos com bananeiras nas entradas.
	for p in [[-13.3, 35.2], [13.3, 35.2], [-13.4, 24.8], [13.4, 24.8], [-35.3, 31.3], [35.3, 31.3], [-35.3, 25.0], [35.3, 25.0], [-9.3, -35.3], [9.3, -35.3]]:
		var at := level(Vector3(p[0], 0, p[1]))
		_put("vaso%d" % (int(absf(p[0])) % 2), at, p[0])
		_put("bananeira%d" % (int(absf(p[1])) % 2), at + Vector3(0, 0.3, 0), p[1], 0.75)
	# Bananeiras nos cantos dos pátios, rentes aos muros.
	for p in [[-35.2, -21.5], [-17.0, -23.0], [35.2, -22.5], [17.0, -0.8], [-35.2, 1.0], [35.2, 0.6], [-35.2, 22.8], [35.2, 22.8], [-23.2, 30.8], [23.2, 30.8], [-7.0, -21.0], [7.0, -21.2]]:
		_put("bananeira%d" % (int(absf(p[0] + p[1])) % 2), level(Vector3(p[0], 0, p[1])), dice.randf() * TAU, dice.randf_range(0.9, 1.2))
	# Flores à volta da grande árvore e canteiros de orquídeas em C.
	for k in 16:
		var a := TAU * k / 16.0
		_put("flor%d" % (1 if k % 2 == 0 else 3), Vector3(cos(a) * 1.75, 0, -14 + sin(a) * 1.75), a, 0.8)
		_put("tufo%d" % (k % 3), Vector3(cos(a + 0.2) * 1.6, 0, -14 + sin(a + 0.2) * 1.6), a)
	for p in [[17.2, -17.0], [17.2, -14.5], [34.6, 9.0], [34.6, 12.0], [25.4, 21.0], [17.4, 27.0], [20.5, 31.0], [29.0, 31.0]]:
		for k in 3:
			_put("flor3" if k != 1 else "flor0", Vector3(p[0] + dice.randf_range(-0.5, 0.5), 0, p[1] + dice.randf_range(-0.6, 0.6)), dice.randf() * TAU, dice.randf_range(0.9, 1.25))
		_put("feto%d" % (int(absf(p[1])) % 3), Vector3(p[0], 0, p[1] + 0.9), dice.randf() * TAU)

## A grande árvore de B e as palmeiras grossas: troncos, raízes, ramos e copas.
func _see_wood() -> void:
	var st := Plants.start()
	var bark := Color("8a6844")
	var dark := Color("6f5236")
	var at := Vector3(0, 0, -14)
	var last := at
	for k in 12:
		var t := (k + 1) / 12.0
		var next := at + Vector3(sin(t * 4.0) * 0.12, 7.4 * t, cos(t * 3.0) * 0.1)
		Plants.tube(st, last, next, lerpf(0.78, 0.42, k / 12.0), lerpf(0.78, 0.42, t), 11, bark, dark)
		last = next
	for k in 7:
		var a := TAU * k / 7.0 + 0.3
		var out := Vector3(cos(a), 0, sin(a))
		Plants.tube(st, at + out * 0.55 + Vector3(0, 2.3, 0), at + out * 1.25 + Vector3(0, 1.42, 0), 0.2, 0.14, 7, bark, dark)
		Plants.tube(st, at + out * 1.25 + Vector3(0, 1.42, 0), at + out * 1.55, 0.14, 0.06, 6, bark, dark)
		var high := at + out * (3.4 + (k % 3) * 0.6) + Vector3(0, 7.4 + (k % 2) * 1.1, 0)
		var elbow := at.lerp(high, 0.45) + Vector3(0, 3.6, 0)
		Plants.tube(st, at + Vector3(0, 5.2 + (k % 3) * 0.6, 0), elbow, 0.24, 0.17, 7, bark, dark)
		Plants.tube(st, elbow, high, 0.17, 0.07, 6, bark, dark)
		_put("copa%d" % (k % 3), high + Vector3(0, -0.8, 0), a, 1.0 + (k % 3) * 0.12)
		for v in 3:
			_put("liana%d" % v, elbow.lerp(high, 0.35 + v * 0.25) + Vector3(0, -0.05, 0), a + v, 1.4 + 0.3 * v)
	_put("copa1", at + Vector3(0, 8.0, 0), 1.0, 1.35)
	for x in [-5.0, 5.0]:
		var foot := Vector3(x, 0, -8)
		var trunk := foot
		for k in 11:
			var next := foot + Vector3(0, 5.6 * (k + 1) / 11.0, 0)
			Plants.tube(st, trunk, next, 0.66 - 0.012 * k, 0.56 - 0.012 * k, 10, Color("ad8a62"), Color("93714c"))
			Plants.tube(st, next - Vector3(0, 0.07, 0), next + Vector3(0, 0.02, 0), 0.68 - 0.012 * k, 0.69 - 0.012 * k, 10, Color("6f5236"), Color("5f4630"))
			trunk = next
		for k in 11:
			Plants.frond(st, trunk, TAU * k / 11.0, 2.9, 0.8, 1.2, 0.36, 9, Plants.GREENS[k % 4], Plants.GREENS[(k + 1) % 4], 1.0)
	_solid_look("Arvores", st.commit(), _leaf_mat)

## Por cima dos muros e à volta: a mata, as colunas brancas da cúpula e o anel delas.
func _see_outside(dice: RandomNumberGenerator) -> void:
	var cols := int(BOUNDS.size.x / CELL)
	var rows := int(BOUNDS.size.y / CELL)
	for i in cols:
		for j in rows:
			var c := Vector2(BOUNDS.position.x + (i + 0.5) * CELL, BOUNDS.position.y + (j + 0.5) * CELL)
			if walkable(c.x, c.y):
				continue
			var roll := dice.randf()
			var p := Vector3(c.x + dice.randf_range(-0.5, 0.5), WALL, c.y + dice.randf_range(-0.5, 0.5))
			if roll < 0.085:
				_put("palmeira%d" % (i % 3), Vector3(p.x, 2.0, p.z), dice.randf() * TAU, dice.randf_range(0.85, 1.1))
			elif roll < 0.19:
				_put("bananeira%d" % (j % 2), p, dice.randf() * TAU, dice.randf_range(1.0, 1.5))
			elif roll < 0.42:
				_put("bola%d" % ((i + j) % 3), p + Vector3(0, -0.2, 0), dice.randf() * TAU, dice.randf_range(0.8, 1.35))
	for k in 56:
		var a := TAU * k / 56.0 + dice.randf() * 0.08
		var far := 42.0 + dice.randf() * 13.0
		var at := Vector3(cos(a) * far, 0, sin(a) * far)
		_put("palmeira%d" % (k % 3), at, dice.randf() * TAU, dice.randf_range(1.1, 1.7))
		_put("copa%d" % (k % 3), at + Vector3(dice.randf_range(-3, 3), dice.randf_range(0.5, 3.5), dice.randf_range(-3, 3)), a, dice.randf_range(1.1, 1.8))
	var iron := Plants.start()
	var white := Color("eef4ee")
	for k in 12:
		var a := TAU * (k + 0.5) / 12.0
		var foot := Vector3(cos(a) * 50.0, 0, sin(a) * 50.0)
		Plants.tube(iron, foot, foot + Vector3(0, 24.6, 0), 0.45, 0.34, 8, white, white.darkened(0.12))
	for k in 48:
		var a := TAU * k / 48.0
		var b := TAU * (k + 1) / 48.0
		Plants.tube(iron, Vector3(cos(a) * 50.0, 24.6, sin(a) * 50.0), Vector3(cos(b) * 50.0, 24.6, sin(b) * 50.0), 0.3, 0.3, 6, white, white.darkened(0.12))
	_solid_look("Ferro", iron.commit(), _leaf_mat)

# ---- os bichos: borboletas, pássaros, peixes nos tanques e pólen no ar (voam só no sombreador)

func _flock(mesh: ArrayMesh, list: Array, mat: ShaderMaterial, tag: String) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	many.mesh = mesh
	many.instance_count = list.size()
	for k in list.size():
		many.set_instance_transform(k, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * list[k][2]), list[k][0]))
		many.set_instance_color(k, Color.WHITE)
		many.set_instance_custom_data(k, list[k][1])
	var inst := MultiMeshInstance3D.new()
	inst.name = "Bicho_" + tag
	inst.multimesh = many
	inst.material_override = mat
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.custom_aabb = AABB(Vector3(-45, -2, -45), Vector3(90, 30, 90))
	add_child(inst)

func _see_fauna(dice: RandomNumberGenerator) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/tactic_fauna.gdshader")
	var homes := [Vector3(0, 2.4, -12), Vector3(1.5, 3.0, -16), Vector3(-2, 2.0, -15), Vector3(-25, 1.6, -13), Vector3(-33, 2.6, -8), Vector3(19, 1.6, -15), Vector3(33, 2.8, -11), Vector3(24, 2.0, -3),
		Vector3(0, 2.2, 14), Vector3(-10, 1.8, 29), Vector3(10, 1.8, 29), Vector3(-30, 2.0, 12), Vector3(30, 2.0, 12), Vector3(-15, 1.6, 18), Vector3(0, 2.5, -20), Vector3(12, 1.6, -3)]
	var wings := [Color("ffb02e"), Color("6fd8ff"), Color("ff7ab0")]
	for c in 3:
		var list := []
		for k in homes.size():
			if k % 3 != c:
				continue
			for q in 2:
				list.append([homes[k] + Vector3(dice.randf_range(-0.6, 0.6), dice.randf_range(-0.3, 0.3), dice.randf_range(-0.6, 0.6)), Color(dice.randf_range(0.5, 1.4), dice.randf_range(0.5, 0.95), dice.randf() * TAU, 0.0), dice.randf_range(0.85, 1.15)])
		_flock(Plants.butterfly(wings[c]), list, mat, "borboletas%d" % c)
	var tones := [Color("3f8fe0"), Color("ffd23f")]
	for c in 2:
		var list := []
		for k in 5:
			list.append([Vector3(dice.randf_range(-10, 10), dice.randf_range(8.0, 15.0), dice.randf_range(-10, 10)), Color(dice.randf_range(9.0, 22.0), dice.randf_range(0.22, 0.4) * (1.0 if c == 0 else -1.0), dice.randf() * TAU, 1.0), 1.0])
		_flock(Plants.bird(tones[c]), list, mat, "passaros%d" % c)
	var koi := [Color("ff7a2a"), Color("f4f0e6")]
	for c in 2:
		var list := []
		for cover in COVERS:
			if cover[5] != "p":
				continue
			var top: float = ground(cover[0], cover[1]) + cover[4]
			for k in 3:
				list.append([Vector3(cover[0], top - 0.05 + 0.002 * k, cover[1]), Color(minf(cover[2], cover[3] * 1.5) * dice.randf_range(0.18, 0.28), dice.randf_range(0.5, 1.0) * (1.0 if k != 1 else -1.0), dice.randf() * TAU, 2.0), 0.8])
		_flock(Plants.fish(koi[c]), list, mat, "peixes%d" % c)
	var pollen := []
	for k in 110:
		pollen.append([Vector3(dice.randf_range(-14, 14), dice.randf_range(1.2, 4.0), dice.randf_range(-22, 14)), Color(dice.randf_range(0.2, 0.7), dice.randf_range(0.15, 0.45), dice.randf() * TAU, 3.0), dice.randf_range(0.6, 1.2)])
	_flock(Plants.mote(), pollen, mat, "polen")

# ---- os letreiros

func _say(text: String, at: Vector3, turn: float, pixel: float, tone: Color) -> void:
	var label := Label3D.new()
	label.text = text
	if ResourceLoader.exists("res://art/fonts/Anton-Regular.ttf"):
		label.font = load("res://art/fonts/Anton-Regular.ttf")
	label.font_size = 200
	label.pixel_size = pixel
	label.modulate = tone
	label.outline_modulate = Color(0.08, 0.06, 0.1, 0.95)
	label.outline_size = 30
	label.double_sided = false
	label.position = at
	label.rotation = Vector3(0, turn, 0)
	add_child(label)

func _see_signs() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for letter in SITES:
		var r: Rect2 = SITES[letter]
		var mid := r.get_center()
		# A letra no chão e uma placa por cima, a ver-se dos dois lados.
		var low := Vector3(mid.x, ground(mid.x, mid.y + 2.0) + 0.03, mid.y + 2.0)
		_say(letter, low, 0.0, 0.026, Color(SITE_TONE[letter], 0.9))
		get_child(get_child_count() - 1).rotation = Vector3(-PI * 0.5, 0, 0)
		var sign_at := Vector3(mid.x, 4.3, mid.y - 3.0) if letter != "B" else Vector3(0, 3.7, -13.1)
		_box(st, sign_at, Vector3(1.86, 1.86, 0.1), _c(SITE_TONE[letter]))
		_box(st, sign_at, Vector3(1.66, 1.66, 0.14), _c(Color("8a5f3a"), PLANK))
		if letter != "B":
			for x in [-0.6, 0.6]:
				_box(st, sign_at + Vector3(x, 2.6, 0), Vector3(0.05, 3.4, 0.05), _c(Color("4a525c")))
		_say(letter, sign_at + Vector3(0, 0, 0.09), 0.0, 0.0065, SITE_TONE[letter])
		_say(letter, sign_at + Vector3(0, 0, -0.09), PI, 0.0065, SITE_TONE[letter])
	for house in HOUSES:
		var r: Array = house[2]
		for side in house[3]:
			var along_x: bool = side == "n" or side == "s"
			var at: float = {"o": r[0], "e": r[1], "n": r[2], "s": r[3]}[side]
			var out: float = -1.0 if side in ["o", "n"] else 1.0
			for hole in house[3][side]:
				if hole[0] != "porta":
					continue
				var mid: float = (hole[1] + hole[2]) * 0.5
				var spot := Vector3(mid, 2.86, at + out * 0.27) if along_x else Vector3(at + out * 0.27, 2.86, mid)
				var turn: float = (0.0 if out > 0 else PI) if along_x else (PI * 0.5 if out > 0 else -PI * 0.5)
				var push := Vector3(0, 0, out) if along_x else Vector3(out, 0, 0)
				_box(st, spot - push * 0.04, Vector3(2.5, 0.5, 0.06) if along_x else Vector3(0.06, 0.5, 2.5), _c(Color("2f4a42")))
				_say(tr(house[1]), spot + push * 0.01, turn, 0.0019, Color("fff1cf"))
	_solid_look("Placas", st.commit(), _paint_mat())

func _zone_at(x: float, z: float) -> String:
	for a in AREAS:
		if x >= a[0] and x <= a[1] and z >= a[2] and z <= a[3]:
			return a[4]
	return ""

# ---- os caminhos e os esconderijos

func _make_paths() -> void:
	nav = bake_paths()
	_region = NavigationServer3D.region_create()
	var map := get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, nav.cell_size)
	NavigationServer3D.map_set_cell_height(map, nav.cell_height)
	NavigationServer3D.region_set_map(_region, map)
	NavigationServer3D.region_set_navigation_mesh(_region, nav)
	call_deferred("_find_spots")

func bake_paths() -> NavigationMesh:
	var mesh := NavigationMesh.new()
	mesh.cell_size = 0.25
	mesh.cell_height = 0.2
	mesh.agent_radius = 0.5
	mesh.agent_height = 1.8
	mesh.agent_max_climb = 0.4
	mesh.region_min_size = 4.0
	mesh.edge_max_error = 1.3
	var source := NavigationMeshSourceGeometryData3D.new()
	for body in get_children():
		if body is StaticBody3D:
			for at in body.get_children():
				source.add_faces(_box_faces((at.shape as BoxShape3D).size), at.transform)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	return mesh

## Os esconderijos dos bots: atrás de cada cobertura, com os lados de onde tapa (agachado e de pé).
func _find_spots() -> void:
	await get_tree().physics_frame
	spots = []
	var probe := PhysicsPointQueryParameters3D.new()
	probe.collision_mask = Rules.WORLD
	for c in COVERS:
		for side in [Vector3(1, 0, 0), Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 0, -1)]:
			var at: Vector3 = level(Vector3(c[0], 0, c[1]) + side * (absf(side.x) * c[2] * 0.5 + absf(side.z) * c[3] * 0.5 + 0.6))
			probe.position = at + Vector3(0, 0.5, 0)
			if not walkable(at.x, at.z) or not get_world_3d().direct_space_state.intersect_point(probe, 1).is_empty():
				continue
			if not ray(at + Vector3(0, 0.5, 0), at + Vector3(0, 1.7, 0)).is_empty():
				continue
			var low := 0
			var high := 0
			for k in 16:
				var way := Vector3(sin(k / 16.0 * TAU), 0, cos(k / 16.0 * TAU))
				if not ray(at + Vector3(0, 0.9, 0), at + Vector3(0, 0.9, 0) + way * 1.8).is_empty():
					low |= 1 << k
				if not ray(at + Vector3(0, 1.55, 0), at + Vector3(0, 1.55, 0) + way * 1.8).is_empty():
					high |= 1 << k
			if low != 0:
				spots.append([at, low, high])
