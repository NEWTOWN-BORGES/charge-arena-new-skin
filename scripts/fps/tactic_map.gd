extends "res://scripts/fps/fps_map.gd"
## A ESTUFA VIVA, o mapa do TÁTICO: o palácio de vidro da arena do BROTO, por dentro e em grande (104 m). Ao meio, a rotunda da
## palmeira-mãe debaixo da cúpula; A é o lago dos nenúfares, B a fonte diante do arco do sol, C a rega dos depósitos de cobre. A
## alameda do poente sobe uma colina, a do nascente desce ao ribeiro, a varanda do fundo olha tudo de cima, e entra-se na casa das
## sementes, das máquinas, das ferramentas, no viveiro, no aviário e na casa das borboletas. Atacantes a sul, defensores a norte.
## Tudo vem do Blender: tools/blender/estufa_planta.py (a planta), estufa_pecas.py, estufa_casas.py, estufa_viva.py (a luz cozida e
## o que é sólido), estufa_bichos.py, e tools/fps/estufa_texturas.py (o chão). Os caminhos: tools/fps/caminhos_estufa.gd.

const Video = preload("res://scripts/settings/video_settings.gd")
const DIR := "res://art/fps/estufa/"
const HALF := 52.0
const NAV_FILE := DIR + "nav.res"
const SPOTS_FILE := DIR + "sitios.json"
const SITES := {"A": Rect2(-49, -32, 22, 22), "B": Rect2(-12.5, -36, 25, 20.5), "C": Rect2(27, -32, 22, 22)}
const SITE_TONE := {"A": Color("ffb347"), "B": Color("4fe0b8"), "C": Color("c48dff")}
# Para os bots: onde plantar, onde guardar, para onde olhar quem guarda e onde ficar depois de plantado (a altura é a do chão).
const PLANTS := {"A": [Vector3(-32.2, 0, -16.2), Vector3(-32.4, 0, -23.6), Vector3(-38.6, 0, -12.6)], "B": [Vector3(0, 0, -18.6), Vector3(-6.0, 0, -29.6), Vector3(6.0, 0, -22.4)], "C": [Vector3(34.6, 0, -25.6), Vector3(35.4, 0, -14.4), Vector3(31.2, 0, -18.4)]}
const HOLDS := {"A": [Vector3(-28.4, 0, -31.0), Vector3(-47.6, 0, -21.0), Vector3(-27.4, 0, -21.6)], "B": [Vector3(-10.4, 0, -34.6), Vector3(10.2, 0, -34.4), Vector3(-10.6, 0, -23.4)], "C": [Vector3(47.4, 0, -23.8), Vector3(34.4, 0, -31.4), Vector3(27.2, 0, -26.0)]}
const WATCH := {"A": Vector3(-40, 0, -6), "B": Vector3(0, 0, -9), "C": Vector3(40, 0, -6)}
const POSTS := {"A": [Vector3(-47.4, 0, -15.0), Vector3(-29.6, 0, -33.0), Vector3(-41.6, 0, -4.6), Vector3(-24.4, 0, -11.0), Vector3(-37.6, 0, -33.0)],
	"B": [Vector3(-10.6, 0, -16.6), Vector3(10.6, 0, -16.8), Vector3(0, 0, -34.6), Vector3(-10.6, 0, -31.0), Vector3(3.4, 0, -11.6)],
	"C": [Vector3(47.6, 0, -19.6), Vector3(29.4, 0, -32.6), Vector3(41.6, 0, -4.6), Vector3(24.4, 0, -11.0), Vector3(40.6, 0, -27.4)]}
# As casas e as salas: o nome e um ponto lá dentro.
const HOUSES := {"sementes": ["SEMENTES", Vector3(-25.0, 0, 11.2)], "maquinas": ["MÁQUINAS", Vector3(35.0, 0, 13.0)], "ferramentas": ["FERRAMENTAS", Vector3(-23.0, 0, -20.0)], "viveiro": ["VIVEIRO", Vector3(17.0, 0, -21.4)],
	"aviario": ["AVIÁRIO", Vector3(-26.6, 0, 31.6)], "borboletas": ["BORBOLETAS", Vector3(26.8, 0, 31.6)]}
const SPAWN_X := [-7.0, -3.5, 0.0, 3.5, 7.0]
const SPAWN_Z := 46.0
const CELL := 26.0
const AR := Vector3(0.74, 0.86, 0.79)            # o ar da estufa, que cobre o que está longe
# Até onde se vê cada peça miúda (as outras veem-se sempre).
const LONGE := {"tufo": 20.0, "lancil": 44.0, "flores_rosa": 42.0, "flores_brancas": 42.0, "flores_laranja": 42.0, "flores_lilas": 42.0, "feto_a": 50.0, "feto_b": 42.0, "agave": 50.0, "nenufar": 60.0, "lotus": 36.0, "regador": 32.0, "banana_a": 66.0, "vaso_flor": 60.0}
const VERDES := ["palma_a", "palma_b", "palma_c", "banana_a", "banana_b", "feto_a", "feto_b", "agave", "buxo", "tufo", "flores_rosa", "flores_brancas", "flores_laranja", "flores_lilas"]
const MACICAS := ["fachada", "arco", "vidraca_a", "grade", "pilar", "deposito", "caixote", "banco", "regador", "lancil", "roda_a", "roda_b", "canto", "canto_liso"]

static var _info: Dictionary = {}
static var _alturas: PackedByteArray
var _rodas: Array = []
var _vozes: Array = []

static func planta() -> Dictionary:
	if _info.is_empty():
		_info = read(DIR + "estufa.json")
		_alturas = Marshalls.base64_to_raw(_info.alturas.b)
	return _info

func build(seen: bool = true) -> void:
	name = "Mapa"
	data = planta()
	# Debaixo de telha, para o som ecoar.
	data["dentro"] = data.casas.values().map(func(r): return [r[0], -2.0, r[2], r[1], 7.0, r[3]])
	sun_way = _v(data.sol)
	_make_solid()
	if seen:
		_make_seen()
	_make_paths()

# ---- a planta

static func _amostra(i: int, j: int) -> float:
	var n: int = _info.alturas.n
	var b: int = _alturas[clampi(j, 0, n - 1) * n + clampi(i, 0, n - 1)]
	return -99.0 if b == 255 else b * 0.02 - 2.0

## A altura do chão num ponto (0 onde não se anda).
static func ground(x: float, z: float) -> float:
	planta()
	var u: float = (x + HALF) / float(_info.alturas.passo)
	var v: float = (z + HALF) / float(_info.alturas.passo)
	var i := int(floor(u))
	var j := int(floor(v))
	var c := [_amostra(i, j), _amostra(i + 1, j), _amostra(i, j + 1), _amostra(i + 1, j + 1)]
	var lo: float = c.min()
	if lo > -50.0 and c.max() - lo < 0.42:
		return lerpf(lerpf(c[0], c[1], u - i), lerpf(c[2], c[3], u - i), v - j)
	var near := _amostra(roundi(u), roundi(v))
	return near if near > -50.0 else maxf(c.max(), 0.0) if c.max() > -50.0 else 0.0

static func walkable(x: float, z: float) -> bool:
	planta()
	return absf(x) < HALF and absf(z) < HALF and _amostra(roundi((x + HALF) / float(_info.alturas.passo)), roundi((z + HALF) / float(_info.alturas.passo))) > -50.0

static func level(at: Vector3) -> Vector3:
	return Vector3(at.x, ground(at.x, at.z), at.z)

static func site_at(at: Vector3) -> String:
	for letter in SITES:
		if (SITES[letter] as Rect2).has_point(Vector2(at.x, at.z)):
			return letter
	return ""

static func spawn(attacker: bool, slot: int) -> Transform3D:
	var x: float = SPAWN_X[slot % 5]
	var z := SPAWN_Z if attacker else -SPAWN_Z
	return Transform3D(Basis(Vector3.UP, 0.0 if attacker else PI), Vector3(x, ground(x, z) + 0.05, z))

# ---- o que é sólido

func _make_solid() -> void:
	super()
	var terra := StaticBody3D.new()
	terra.name = "Terra"
	terra.collision_layer = Rules.WORLD
	terra.collision_mask = 0
	terra.set_meta("som", "b")
	var shape := CollisionShape3D.new()
	shape.shape = _malhas("palacio")["chao"].create_trimesh_shape()
	terra.add_child(shape)
	add_child(terra)

## As malhas de um ficheiro do Blender, por nome.
static func _malhas(file: String) -> Dictionary:
	var out := {}
	var world: Node = (load(DIR + file + ".glb") as PackedScene).instantiate()
	for node in world.find_children("*", "MeshInstance3D", true, false):
		out[String(node.name)] = (node as MeshInstance3D).mesh
	world.free()
	return out

# ---- o que se vê

func _cozido(picture: String, leaves: bool, varied := 0.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	var shader: Shader = load("res://shaders/tactic_cozido.gdshader")
	if not leaves:
		var solid := Shader.new()
		solid.code = shader.code.replace("cull_disabled", "cull_back")
		shader = solid
	mat.shader = shader
	mat.set_shader_parameter("luz", load(DIR + picture + ".jpg"))
	mat.set_shader_parameter("grao", load("res://art/fps/ruido.png"))
	mat.set_shader_parameter("variado", varied)
	mat.set_shader_parameter("ar", AR)
	mat.set_shader_parameter("vultos", load(DIR + "vultos.png"))
	mat.set_shader_parameter("sol", sun_way.normalized())
	mat.set_shader_parameter("fino", 1 if Video.is_a15_build() else 2)
	paint.append(mat)
	return mat

func _ve(tag: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = tag
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

func _make_seen() -> void:
	var casa := _malhas("palacio")
	var chao := ShaderMaterial.new()
	chao.shader = load("res://shaders/tactic_chao.gdshader")
	for what in ["laje", "relva", "terra", "mistura"]:
		chao.set_shader_parameter(what, load(DIR + what + ".png"))
	chao.set_shader_parameter("luz", load(DIR + "luz_chao.jpg"))
	chao.set_shader_parameter("lado", HALF)
	chao.set_shader_parameter("grao", load("res://art/fps/ruido.png"))
	chao.set_shader_parameter("sol", sun_way.normalized())
	chao.set_shader_parameter("ar", AR)
	paint.append(chao)
	_ve("Chao", casa["chao"], chao)
	var noise: Texture2D = load("res://art/fps/ruido.png")
	for pair in [["vidro", "tactic_vidro"], ["ferro", "tactic_ferro"], ["agua", "tactic_agua"], ["vidrinho", "tactic_vidrinho"]]:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/%s.gdshader" % pair[1])
		if pair[0] != "ferro":
			mat.set_shader_parameter("ruido", noise)
			mat.set_shader_parameter("sol", sun_way)
		_ve(String(pair[0]).capitalize(), casa[pair[0]], mat)
	_ve("Obra", _malhas("obra")["f_obra"], _cozido("obra", false))
	_ve("Casas", _malhas("casas")["f_casas"], _cozido("casas", false))
	_see_pieces()
	_see_jets(noise)
	_see_life()
	_see_air(noise)
	_see_signs()
	_hear_places()

## As peças que se repetem: uma nuvem de cópias por género e por zona, para só se desenhar o que está à frente.
func _see_pieces() -> void:
	var meshes := _malhas("pecas")
	var green := _cozido("pecas", true, 0.26)
	var soft := _cozido("pecas", true)
	var hard := _cozido("pecas", false)
	for kind in data.pecas:
		var list: Array = data.pecas[kind]
		var mesh: Mesh = meshes["p_" + kind]
		var mat: ShaderMaterial = green if VERDES.has(kind) else hard if MACICAS.has(kind) else soft
		if kind in ["roda_a", "roda_b"]:
			for k in range(0, list.size(), 7):
				var wheel := _ve("Roda", mesh, mat)
				wheel.transform = _onde(list, k)
				_rodas.append([wheel, 0.55 if kind == "roda_a" else -0.93])
			continue
		var cells := {}
		for k in range(0, list.size(), 7):
			# O que é pouco vai todo numa só nuvem; o resto, por zonas.
			var key := Vector2i(floori(float(list[k]) / CELL), floori(float(list[k + 2]) / CELL)) if list.size() > 84 else Vector2i.ZERO
			if not cells.has(key):
				cells[key] = []
			cells[key].append(_onde(list, k))
		for key in cells:
			_nuvem(kind, mesh, cells[key], mat, float(LONGE.get(kind, 0.0)))

static func _onde(list: Array, k: int) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, float(list[k + 3])).scaled_local(Vector3(list[k + 4], list[k + 5], list[k + 6])), Vector3(list[k], list[k + 1], list[k + 2]))

func _nuvem(tag: String, mesh: Mesh, places: Array, mat: Material, far: float, custom: Array = [], room := Vector3.ZERO) -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = not custom.is_empty()
	many.use_colors = many.use_custom_data          # sem cor própria, com dados próprios, sai tudo a preto
	many.mesh = mesh
	many.instance_count = places.size()
	var mid := Vector3.ZERO
	for t in places:
		mid += t.origin / places.size()
	var node := MultiMeshInstance3D.new()
	for k in places.size():
		var t: Transform3D = places[k]
		many.set_instance_transform(k, Transform3D(t.basis, t.origin - mid))
		if many.use_custom_data:
			many.set_instance_color(k, Color.WHITE)
			many.set_instance_custom_data(k, custom[k])
	node.name = tag
	node.multimesh = many
	node.position = mid
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if room != Vector3.ZERO:
		node.custom_aabb = many.get_aabb().grow(maxf(room.x, maxf(room.y, room.z)))
	if far > 0.0:
		node.visibility_range_end = far * (0.7 if Video.is_a15_build() else 1.0) + CELL * 0.5
		node.visibility_range_end_margin = 2.0
	add_child(node)

## A água a cair: da taça da fonte, do bico de cima e do cano de cobre do ribeiro.
func _see_jets(noise: Texture2D) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var f := Vector3(data.fonte[0], 1.0, data.fonte[1])
	var fitas := []
	for k in 8:
		var way := Vector3(cos(TAU * k / 8.0), 0, sin(TAU * k / 8.0))
		fitas.append([f + way * 1.66 + Vector3(0, 2.18, 0), f + way * 2.62 + Vector3(0, 0.60, 0), 0.15, k * 0.13])
		way = way.rotated(Vector3.UP, 0.39)
		fitas.append([f + way * 0.66 + Vector3(0, 3.08, 0), f + way * 1.12 + Vector3(0, 2.20, 0), 0.11, k * 0.17 + 0.4])
	var r: Array = data.ribeiro[0]
	fitas.append([Vector3(50.95, 0.02, r[1]), Vector3(50.62, -1.42, r[1]), 0.34, 0.7])
	for fita in fitas:
		var a: Vector3 = fita[0]
		var b: Vector3 = fita[1]
		var out := Vector3(b.x - a.x, 0, b.z - a.z)
		for turn in 2:
			var side: Vector3 = (Vector3.UP.cross(out).normalized() if turn == 0 else out.normalized()) * float(fita[2]) * 0.5
			for k in 6:
				var q := []
				for s in [k / 6.0, (k + 1) / 6.0]:
					var p := Vector3(a.x + out.x * s, lerpf(a.y, b.y, s * s), a.z + out.z * s)
					q.append([p - side * (0.7 + 0.5 * s), Vector2(0, s)])
					q.append([p + side * (0.7 + 0.5 * s), Vector2(1, s)])
				for i in [0, 1, 3, 0, 3, 2]:
					st.set_uv(q[i][1])
					st.set_uv2(Vector2(float(fita[3]) + turn * 0.37, 0))
					st.add_vertex(q[i][0])
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/tactic_jorro.gdshader")
	mat.set_shader_parameter("ruido", noise)
	_ve("Jorros", st.commit(), mat)

## Os bichos: borboletas nas flores e na casa delas, araras nos poleiros e a voar à volta da palmeira-mãe, carpas e rãs na água,
## libélulas por cima. Mexem-se todos no sombreador.
func _see_life() -> void:
	var meshes := _malhas("bichos")
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	var flock := func(kind: String, mode: int, list: Array, room: float) -> void:
		var mat := ShaderMaterial.new()
		mat.shader = load("res://shaders/tactic_bicho.gdshader")
		mat.set_shader_parameter("modo", mode)
		_nuvem("Bicho_" + kind, meshes["b_" + kind], list.map(func(e): return e[0]), mat, 0.0, list.map(func(e): return e[1]), Vector3.ONE * room)
	var here := func(at: Vector3, size: float, turn := -1.0) -> Transform3D:
		return Transform3D(Basis(Vector3.UP, dice.randf() * TAU if turn < 0.0 else turn).scaled(Vector3.ONE * size), at)
	var own := func(reach: float, pace: float) -> Color:
		return Color(dice.randf(), reach, pace, dice.randf())
	# Borboletas: por zonas, para não se desenharem todas sempre.
	var beds := []
	for kind in ["flores_rosa", "flores_brancas", "flores_laranja", "flores_lilas"]:
		var list: Array = data.pecas[kind]
		for k in range(0, list.size(), 7):
			beds.append(Vector3(list[k], list[k + 1], list[k + 2]))
	var zones := {}
	for k in 54:
		var at: Vector3 = beds[dice.randi() % beds.size()] + Vector3(0, dice.randf_range(0.9, 1.5), 0)
		var key := Vector2i(floori(at.x / 40.0), floori(at.z / 40.0))
		if not zones.has(key):
			zones[key] = []
		var size := dice.randf_range(0.95, 1.55)
		zones[key].append([here.call(at, size), own.call(dice.randf_range(0.8, 1.7) / size, dice.randf_range(0.7, 1.15))])
	for key in zones:
		flock.call("borboleta", 0, zones[key], 3.0)
	var room: Array = data.salas["borboletas"]
	var inside := []
	for k in 34:
		var a := dice.randf() * TAU
		var q := dice.randf_range(0.6, 3.0)
		var size := dice.randf_range(1.0, 1.8)
		inside.append([here.call(Vector3(room[0] + cos(a) * q, dice.randf_range(1.3, 4.4), room[1] + sin(a) * q), size), own.call(dice.randf_range(0.6, 1.35) / size, dice.randf_range(0.6, 1.1))])
	flock.call("borboleta", 0, inside, 3.0)
	# Araras: poisadas (nas galhas e argolas do aviário, na varanda, nos canos) e a voar.
	var perched := []
	for p in data.poleiros:
		perched.append([here.call(Vector3(p[0], p[1] + 0.05, p[2]), dice.randf_range(1.05, 1.25)), own.call(0.0, dice.randf_range(0.7, 1.2))])
	flock.call("arara", 1, perched, 1.0)
	var out := []
	for p in [Vector3(-30.2, 3.13, -40.22), Vector3(-8.6, 3.13, -40.22), Vector3(9.4, 3.13, -40.22), Vector3(29.4, 3.13, -40.22), Vector3(38.4, 5.42, -22.0), Vector3(32.0, 5.42, -25.4), Vector3(45.2, 5.42, -22.0)]:
		out.append([here.call(p, dice.randf_range(1.1, 1.3), dice.randf_range(0.0, 0.6)), own.call(0.0, dice.randf_range(0.7, 1.2))])
	flock.call("arara", 1, out, 1.0)
	var flying := []
	for p in [Vector4(0, 9.2, 9, 8.6), Vector4(0, 11.0, 9, 10.4), Vector4(2, 14.5, 9, 7.8), Vector4(-39, 7.4, -20, 8.6), Vector4(38, 7.8, -19, 8.8), Vector4(0, 7.6, -27, 9.2)]:
		var size := dice.randf_range(1.1, 1.35)
		flying.append([here.call(Vector3(p.x, p.y, p.z), size), own.call(p.w / size, dice.randf_range(1.0, 1.35))])
	flock.call("arara_voa", 5, flying, 12.0)
	# A água.
	var fish := []
	for k in 8:
		fish.append([here.call(Vector3(data.lago[0], 0.432, data.lago[1]), 1.15), own.call(1.5 + 0.38 * k, 0.55 + 0.09 * (k % 4))])
	for k in 5:
		fish.append([here.call(Vector3(data.fonte[0], 1.612, data.fonte[1]), 0.8), own.call((1.55 + 0.3 * k) / 0.8, 0.7 + 0.1 * (k % 3))])
	flock.call("carpa", 2, fish, 6.0)
	var frogs := []
	var pads: Array = data.pecas["nenufar"]
	for k in range(0, pads.size(), 21):
		if float(pads[k + 4]) > 0.5:
			frogs.append([here.call(Vector3(pads[k] + 0.2, pads[k + 1] + 0.01, pads[k + 2]), 1.5), own.call(0.0, 1.0)])
	for p in data.ribeiro:
		if absf(p[0]) < 50.0:
			var at := Vector3(p[0] - 1.15, 0, p[1] + 0.3)
			frogs.append([here.call(level(at) + Vector3(0, 0.12, 0), 1.4), own.call(0.0, 1.0)])
	flock.call("ra", 3, frogs, 1.0)
	var flies := []
	for p in [Vector3(data.lago[0], 1.2, data.lago[1]), Vector3(46.0, 0.0, 19.0), Vector3(data.fonte[0], 2.6, data.fonte[1])]:
		for k in 4:
			flies.append([here.call(p + Vector3(dice.randf_range(-2, 2), dice.randf_range(0, 0.6), dice.randf_range(-2, 2)), 1.5), own.call(1.7, dice.randf_range(0.8, 1.3))])
	flock.call("libelula", 4, flies, 4.0)

## O ar: os raios de sol que descem da cúpula e o pólen a pairar.
func _see_air(noise: Texture2D) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var way := sun_way.normalized()
	for spot in [Vector4(-3, 2, 8, 19), Vector4(5, 14, 8, 19), Vector4(-8, 12, 6, 17), Vector4(9, 3, 7, 18), Vector4(1, 20, 6, 16), Vector4(-39, -20, 7, 10), Vector4(-34, -14, 5, 10), Vector4(38, -18, 7, 10), Vector4(0, -26, 8, 11), Vector4(-44, 16, 6, 10), Vector4(44, 18, 6, 10), Vector4(0, 40, 7, 10)]:
		var foot := Vector3(spot.x, ground(spot.x, spot.y) + 0.4, spot.y)
		var top: Vector3 = foot + way * (float(spot.w) / way.y)
		for turn in 2:
			var side: Vector3 = way.cross(Vector3.UP if turn == 0 else way.cross(Vector3.UP)).normalized() * spot.z * 0.5 * dice.randf_range(0.7, 1.0)
			var roll := dice.randf()
			for q in [[top - side, Vector2(0, 0)], [top + side, Vector2(1, 0)], [foot + side, Vector2(1, 1)], [top - side, Vector2(0, 0)], [foot + side, Vector2(1, 1)], [foot - side, Vector2(0, 1)]]:
				st.set_uv(q[1])
				st.set_uv2(Vector2(roll, 0))
				st.add_vertex(q[0])
	var rays := ShaderMaterial.new()
	rays.shader = load("res://shaders/tactic_raios.gdshader")
	rays.set_shader_parameter("ruido", noise)
	_ve("Raios", st.commit(), rays)
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	var dust := ShaderMaterial.new()
	dust.shader = load("res://shaders/tactic_polen.gdshader")
	var places := []
	var seeds := []
	for k in 150:
		places.append(Transform3D.IDENTITY)
		seeds.append(Color(dice.randf(), dice.randf(), dice.randf(), dice.randf()))
	_nuvem("Polen", quad, places, dust, 0.0, seeds, Vector3.ONE * HALF * 2.0)

func _say(text: String, at: Vector3, turn: float, pixel: float, tone: Color, size := 200) -> void:
	var label := Label3D.new()
	label.text = text
	if ResourceLoader.exists("res://art/fonts/Anton-Regular.ttf"):
		label.font = load("res://art/fonts/Anton-Regular.ttf")
	label.font_size = size
	label.pixel_size = pixel
	label.modulate = tone
	label.outline_size = 0
	label.double_sided = false
	label.shaded = false
	label.position = at
	label.rotation = Vector3(0, turn, 0)
	add_child(label)

func _see_signs() -> void:
	for sign in data.letreiros:
		var turn := float(sign[2])
		var front := Vector3(sin(turn), 0, cos(turn))
		_say(tr(HOUSES[sign[0]][0]), _v(sign[1]) + front * 0.06, turn, 0.0019, Color("fff4d2"))
	for sign in data.get("placas", []):
		var turn := float(sign[2])
		for side in [0.0, PI]:
			_say(sign[0], _v(sign[1]) + Vector3(sin(turn + side), 0, cos(turn + side)) * 0.055, turn + side, 0.0022, Color("fff4d2"))

## O que se ouve de um sítio: a fonte, o ribeiro, a casa das máquinas e o aviário. Baixo, e com o volume do lugar das Opções.
func _hear_places() -> void:
	var saved := ConfigFile.new()
	var share := 0.5
	if saved.load("user://game_settings.cfg") == OK:
		share = clampf(float(saved.get_value("game", "place_volume", 0.5)), 0.0, 1.0)
	if share <= 0.01:
		return
	var room: Array = data.salas["aviario"]
	for spot in [["fonte", Vector3(data.fonte[0], 2.4, data.fonte[1]), 5.0, 26.0], ["fonte", Vector3(data.lago[0], 0.8, data.lago[1]), 2.6, 16.0], ["ribeiro", Vector3(49.6, -0.8, 26.4), 4.0, 22.0], ["ribeiro", Vector3(46.0, -1.0, 15.0), 3.0, 18.0], ["maquinas", Vector3(32.8, 0.4, 14.0), 5.0, 21.0], ["aves", Vector3(room[0], 3.0, room[1]), 5.0, 27.0]]:
		var file := "res://audio/fps/estufa_%s.ogg" % spot[0]
		if not ResourceLoader.exists(file):
			continue
		var stream: AudioStreamOggVorbis = (load(file) as AudioStreamOggVorbis).duplicate()
		stream.loop = true
		var voice := AudioStreamPlayer3D.new()
		voice.name = "Som_" + String(spot[0])
		voice.stream = stream
		voice.position = spot[1]
		voice.unit_size = spot[2]
		voice.max_distance = spot[3]
		voice.volume_db = linear_to_db(share * share * 4.0) + 8.0
		add_child(voice)
		voice.play(randf() * 9.0)
		_vozes.append(voice)

func _exit_tree() -> void:
	super()
	for voice in _vozes:
		voice.stop()
		voice.stream = null
	_vozes.clear()

func _process(dt: float) -> void:
	super(dt)
	for wheel in _rodas:
		wheel[0].rotate_object_local(Vector3.BACK, wheel[1] * dt)

# ---- os caminhos dos bots

func _make_paths() -> void:
	if ResourceLoader.exists(NAV_FILE):
		nav = load(NAV_FILE)
	var found: Variant = read(SPOTS_FILE)
	if found is Array:
		for s in found:
			spots.append([Vector3(s[0], s[1], s[2]), int(s[3]), int(s[4])])
	if nav != null:
		_region = NavigationServer3D.region_create()
		var field := get_world_3d().navigation_map
		NavigationServer3D.map_set_cell_size(field, nav.cell_size)
		NavigationServer3D.map_set_cell_height(field, nav.cell_height)
		NavigationServer3D.region_set_map(_region, field)
		NavigationServer3D.region_set_navigation_mesh(_region, nav)

## Cozidos uma vez por tools/fps/caminhos_estufa.gd.
func bake_paths() -> NavigationMesh:
	var mesh := NavigationMesh.new()
	mesh.cell_size = 0.2
	mesh.cell_height = 0.1
	mesh.agent_radius = 0.4
	mesh.agent_height = 1.8
	mesh.agent_max_climb = 0.3
	mesh.agent_max_slope = 40.0
	mesh.region_min_size = 12.0
	mesh.edge_max_error = 1.2
	var source := NavigationMeshSourceGeometryData3D.new()
	for body in get_children():
		if body is StaticBody3D:
			for at in body.get_children():
				var shape: Shape3D = at.shape
				var faces: PackedVector3Array = _box_faces(shape.size) if shape is BoxShape3D else (shape as ConcavePolygonShape3D).get_faces() if shape is ConcavePolygonShape3D else shape.get_debug_mesh().get_faces()
				source.add_faces(faces, at.transform)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	return mesh
