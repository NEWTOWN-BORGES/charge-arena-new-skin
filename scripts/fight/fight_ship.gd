extends "res://scripts/fight/fight_arena.gd"
## O navio do GANCHO: um ringue pequeno, no convés, entre o castelo da proa e a cabina do capitão. O navio vem do Blender com a luz já
## cozida (tools/blender/navio_luta.py); o convés, as velas, o mar, o céu, a tripulação, as gaivotas e a salva dos canhões são feitos aqui.
## Quem balança é o mar, com o céu e as ilhas atrás: o convés fica quieto, para se lutar.

const Sail = preload("res://scripts/fight/fight_sail.gd")
const SUN := Vector3(0.652, 0.547, 0.526)
const ROPE := 9.75
const DECK := Vector2(12.0, 14.2)      # meia boca e meio comprido do convés
const SAILS := [[-19.4, 5.9, 13.4, 6.4, 5.0, 1.0], [17.8, 7.7, 14.2, 5.6, 4.3, -1.0]]      # z, de baixo a cima, meia largura em baixo e em cima, para onde enche
const DRIFT := 2.6                     # a velocidade do navio

var _data := {}
var _world: Node3D                     # o mar, o céu e o que passa ao longe
var _sea: ShaderMaterial
var _hides: Array = []                 # os materiais do que se desfaz à frente da câmara
var _sails: Array = []
var _word := 0.0
var _wheel: MeshInstance3D
var _far: Array = []                   # as ilhotas e os navios que passam: [nó, velocidade, tamanho, raio da praia]
var _shores := PackedVector3Array()    # onde a onda quebra: x, z e raio
var _salute: ShaderMaterial
var _salute_t := 99.0
var _smoke: MultiMeshInstance3D
var _roll := 0.0

func _init() -> void:
	radius = 9.2
	eye_limit = 13.6
	wall = 10.15

func build(p_game) -> void:
	game = p_game
	name = "Navio"
	_data = JSON.parse_string(FileAccess.get_file_as_string(DIR + "navio.json"))
	_make_floor()
	_make_ship()
	_make_sails()
	_make_world()
	_make_crowd()
	_make_lights()
	_make_gulls()
	_make_salute()
	_make_wall()
	if game.quality_level >= 2:
		_make_mirror()

func light(key: DirectionalLight3D, fill: DirectionalLight3D) -> void:
	key.basis = Basis.looking_at(-SUN)
	key.light_color = Color("ffe3bd")
	key.light_energy = 1.35
	fill.basis = Basis.looking_at(Vector3(0.62, -0.34, 0.70).normalized())
	fill.light_color = Color("c3d2ff")
	fill.light_energy = 0.62

func eye_room(flat: Vector2) -> Vector2:
	return Vector2(flat.x, clampf(flat.y, -12.9, 12.9)).limit_length(eye_limit)

# ---- o que se vê

func _make_floor() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 8
	var nz := 10
	for i in nx:
		for k in nz:
			var x0 := lerpf(-DECK.x, DECK.x, float(i) / nx)
			var x1 := lerpf(-DECK.x, DECK.x, float(i + 1) / nx)
			var z0 := lerpf(-DECK.y, DECK.y, float(k) / nz)
			var z1 := lerpf(-DECK.y, DECK.y, float(k + 1) / nz)
			for p in [Vector3(x0, 0, z0), Vector3(x1, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z0), Vector3(x1, 0, z1), Vector3(x0, 0, z1)]:
				tool.set_normal(Vector3.UP)
				tool.add_vertex(p)
	_floor = _shader("fight_conves")
	_floor.set_shader_parameter("tabuas", load(DIR + "navio_tabuas.jpg"))
	_floor.set_shader_parameter("ferro", load(DIR + "navio_ferro.png"))
	_floor.set_shader_parameter("luz", load(DIR + "navio_luz.png"))
	_floor.set_shader_parameter("grao", load("res://art/fps/ruido.png"))
	_floor.set_shader_parameter("cabo", ROPE)
	_floor.set_shader_parameter("sol", SUN)
	_moody.append(_floor)
	_show("Chao", tool.commit(), _floor)

func _make_ship() -> void:
	var parts := _meshes("navio")
	var baked: Texture2D = load(DIR + "navio.jpg")
	var plain := _shader("fight_navio")
	plain.set_shader_parameter("luz", baked)
	var hides := _shader("fight_navio_some")
	hides.set_shader_parameter("luz", baked)
	_moody.append(plain)
	_moody.append(hides)
	_hides.append(hides)
	var pivots := _pivots("navio")
	for tag in parts:
		if tag.begins_with("ilha") or tag == "vela_longe":
			continue
		var soft: bool = tag in ["bombordo", "estibordo", "festa_l", "festa_o"] or tag.begins_with("carga")
		var node := _show(tag, parts[tag], hides if soft else plain)
		node.position = pivots.get(tag, Vector3.ZERO)
		if tag == "leme":
			_wheel = node

static func _pivots(file: String) -> Dictionary:
	var out := {}
	var world: Node = (load(DIR + file + ".glb") as PackedScene).instantiate()
	for node in world.find_children("*", "MeshInstance3D", true, false):
		out[String(node.name)] = (node as MeshInstance3D).position
	world.free()
	return out

func _make_sails() -> void:
	_screen = SubViewport.new()
	_screen.name = "Letras"
	_screen.size = Vector2i(768, 256) if game.quality_level >= 2 else Vector2i(384, 128)
	_screen.disable_3d = true
	_screen.transparent_bg = true
	_screen.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_screen)
	_board = Sail.new()
	_board.game = game
	_board.size = Vector2(_screen.size)
	_screen.add_child(_board)
	var nu := 26 if game.quality_level >= 2 else 16
	var nv := 14 if game.quality_level >= 2 else 9
	for spec in SAILS:
		var tool := SurfaceTool.new()
		tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		var face: float = spec[5]                                     # 1: a vela de norte olha para +z; a de sul, para -z
		for i in nu:
			for k in nv:
				for c in [[0, 0], [1, 0], [1, 1], [0, 0], [1, 1], [0, 1]]:
					var u := float(i + c[0]) / nu
					var v := float(k + c[1]) / nv                         # 0 em cima, 1 em baixo
					var wide := lerpf(spec[4], spec[3], v)
					var full := 1.9 * pow(sin(PI * u), 0.6) * pow(sin(PI * clampf(0.06 + 0.86 * v, 0.0, 1.0)), 0.8)
					tool.set_uv(Vector2(u, v))
					tool.set_normal(Vector3(0, 0, face))
					tool.add_vertex(Vector3((u * 2.0 - 1.0) * wide * face, lerpf(spec[2], spec[1], v), float(spec[0]) + face * (0.75 + full)))
		var mat := _shader("fight_vela")
		mat.set_shader_parameter("ferro", load(DIR + "navio_ferro.png"))
		mat.set_shader_parameter("letras", _screen.get_texture())
		mat.set_shader_parameter("grao", load("res://art/fps/ruido.png"))
		mat.set_shader_parameter("lado", Vector2(spec[3] + spec[4], spec[2] - spec[1]))
		mat.set_shader_parameter("sol", SUN)
		_moody.append(mat)
		_sails.append(mat)
		var node := _show("Vela", tool.commit(), mat)
		node.custom_aabb = node.mesh.get_aabb().grow(0.6)

func _make_world() -> void:
	_world = Node3D.new()
	_world.name = "Mundo"
	add_child(_world)
	var dome := SphereMesh.new()
	dome.radius = 380.0
	dome.height = 760.0
	dome.radial_segments = 32
	dome.rings = 16
	var sky := _shader("fight_ceu_mar")
	sky.render_priority = -100           # antes de todas as luzes: senão tapa as que estiverem à frente do céu
	sky.set_shader_parameter("sol", SUN)
	if ResourceLoader.exists(DIR + "navio_nuvens.png"):
		sky.set_shader_parameter("nuvens", load(DIR + "navio_nuvens.png"))
		sky.set_shader_parameter("tem_nuvens", 1.0)
	_moody.append(sky)
	_put(_world, "Ceu", dome, sky)
	# O mar: anéis cada vez mais largos, com o meio vazio (é onde está o navio).
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [0.0, 16.0, 30.0, 55.0, 100.0, 190.0, 372.0]
	for k in 40:
		var a := TAU * k / 40.0
		var b := TAU * (k + 1) / 40.0
		for r in rings.size() - 1:
			var p := [Vector3(sin(a), 0, cos(a)) * rings[r], Vector3(sin(a), 0, cos(a)) * rings[r + 1], Vector3(sin(b), 0, cos(b)) * rings[r + 1], Vector3(sin(b), 0, cos(b)) * rings[r]]
			for i in ([0, 2, 1, 0, 3, 2] if r > 0 else [0, 2, 1]):
				tool.set_normal(Vector3.UP)
				tool.add_vertex(p[i])
	_sea = _shader("fight_mar")
	_sea.set_shader_parameter("ondas", load(DIR + "navio_ondas.png"))
	_sea.set_shader_parameter("sol", SUN)
	_sea.set_shader_parameter("andar", DRIFT)
	_moody.append(_sea)
	var water := _put(_world, "Mar", tool.commit(), _sea)
	water.position.y = float(_data.mar)
	# As ilhotas e os navios que passam ao longe: andam para +z e voltam a aparecer à frente.
	var parts := _meshes("navio")
	var hazy := _shader("fight_navio")
	hazy.set_shader_parameter("luz", load(DIR + "navio.jpg"))
	hazy.set_shader_parameter("bruma", 0.62)
	_moody.append(hazy)
	# Quase sem se rodarem: a luz vem cozida com o sol do navio.
	for spec in [["ilha_a", -62.0, -40.0, 1.15, 0.2], ["ilha_c", -46.0, 34.0, 1.0, -0.3], ["ilha_b", 78.0, -92.0, 1.4, 0.1], ["ilha_a", 70.0, 58.0, 1.1, -0.35], ["ilha_c", 52.0, -18.0, 1.1, 0.3],
			["ilha_b", -112.0, 96.0, 1.6, -0.2], ["ilha_a", -96.0, -170.0, 1.8, -0.1], ["ilha_b", 46.0, -200.0, 1.5, 0.35], ["vela_longe", 104.0, 6.0, 1.15, 1.75], ["vela_longe", -86.0, 20.0, 1.0, 1.4]]:
		if not parts.has(spec[0]):
			continue
		var node := _put(_world, "Longe", parts[spec[0]], hazy)
		node.position = Vector3(spec[1], float(_data.mar) - 0.2, spec[2])
		node.rotation.y = spec[4]
		node.scale = Vector3.ONE * float(spec[3])
		var shore: float = {"ilha_a": 11.2, "ilha_b": 9.0, "ilha_c": 9.6}.get(spec[0], 0.0)
		_far.append([node, DRIFT * (0.34 if spec[0] == "vela_longe" else 1.0), float(spec[3]), shore * float(spec[3])])
		if shore > 0.0:
			_shores.append(Vector3(spec[1], spec[2], shore * float(spec[3])))
	if game.quality_level >= 2:
		_sea.set_shader_parameter("ilhas", _shores)
		_sea.set_shader_parameter("quantas", _shores.size())

func _put(parent: Node3D, tag: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = tag
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node, true)
	return node

func _make_crowd() -> void:
	var meshes: Array = _meshes("tripulacao").values()
	_crowd = _shader("fight_marujos")
	_crowd.set_shader_parameter("sol", SUN)
	_moody.append(_crowd)
	var rich: bool = game.quality_level >= 2 or PcLook.on()
	var fill := [0.94, 0.80, 0.90, 1.0] if rich else [0.66, 0.24, 0.55, 1.0]
	var dice := RandomNumberGenerator.new()
	dice.seed = 5
	var seats := [[[], [], []], [[], [], []]]
	for p in _data.lugares:
		if dice.randf() > float(fill[int(p[4])]):
			continue
		var size := dice.randf_range(1.05, 1.28)
		var turn := Basis(Vector3.UP, float(p[3]) + dice.randf_range(-0.22, 0.22)).scaled(Vector3.ONE * size)
		seats[0 if p[2] < 0.0 else 1][dice.randi() % 3].append([Transform3D(turn, Vector3(p[0], p[1], p[2])),
			Color(dice.randf(), dice.randf(), fposmod(atan2(float(p[0]), -float(p[2])) / TAU, 1.0), dice.randf())])
	for end in seats:
		for m in 3:
			if end[m].is_empty():
				continue
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.use_custom_data = true
			many.use_colors = true
			many.mesh = meshes[m]
			many.instance_count = end[m].size()
			for i in end[m].size():
				many.set_instance_transform(i, end[m][i][0])
				many.set_instance_color(i, Color.WHITE)
				many.set_instance_custom_data(i, end[m][i][1])
			_many("Tripulacao", many, _crowd)

func _many(tag: String, mesh: MultiMesh, mat: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = tag
	node.multimesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node, true)
	return node

func _make_lights() -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	var card := QuadMesh.new()
	card.size = Vector2.ONE * 2.0
	many.mesh = card
	many.instance_count = _data.luzes.size()
	for i in _data.luzes.size():
		var p: Array = _data.luzes[i]
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * (0.62 + 0.42 * float(p[3]))), Vector3(p[0], p[1], p[2])))
	var mat := _shader("fight_halo")
	_moody.append(mat)
	_many("Lampioes", many, mat).custom_aabb = AABB(Vector3(-15, 0, -26), Vector3(30, 12, 50))

func _make_gulls() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := func(a: Array, b: Array, c: Array) -> void:
		for p in [a, b, c]:
			tool.set_color(Color(p[1], p[2], p[3]))
			tool.add_vertex(p[0])
	for s in [-1.0, 1.0]:                                             # cada asa: o braço e a ponta
		var a := [Vector3(0.05 * s, 0.03, 0.13), 0.0, 0.0, 1.0]
		var b := [Vector3(0.05 * s, 0.03, -0.13), 0.0, 0.0, 0.8]
		var c := [Vector3(0.52 * s, 0.10, 0.16), 0.45, 0.25, 1.0]
		var d := [Vector3(0.50 * s, 0.09, -0.10), 0.45, 0.35, 0.8]
		var e := [Vector3(1.08 * s, 0.04, -0.14), 1.0, 1.0, 0.8]
		tri.call(a, c, b)
		tri.call(b, c, d)
		tri.call(c, e, d)
	var nose := [Vector3(0, 0.02, 0.38), 0.0, 0.0, 1.0]
	var tail := [Vector3(0, 0.03, -0.42), 0.0, 0.2, 0.8]
	for s in [-1.0, 1.0]:
		var top := [Vector3(0, 0.12, 0.05), 0.0, 0.0, 1.0]
		var low := [Vector3(0, -0.10, 0.02), 0.0, 0.1, 0.5]
		var hip := [Vector3(0.09 * s, 0.02, 0.02), 0.0, 0.0, 0.9]
		for pair in [[nose, top], [top, tail], [nose, low], [low, tail]]:
			tri.call(pair[0], pair[1], hip)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.use_colors = true
	many.mesh = tool.commit()
	many.instance_count = 11 if game.quality_level >= 2 else 6
	var dice := RandomNumberGenerator.new()
	dice.seed = 8
	for i in many.instance_count:
		many.set_instance_transform(i, Transform3D.IDENTITY)
		many.set_instance_color(i, Color.WHITE)
		many.set_instance_custom_data(i, Color(dice.randf(), dice.randf(), dice.randf(), dice.randf()))
	var mat := _shader("fight_gaivota")
	_moody.append(mat)
	_many("Gaivotas", many, mat).custom_aabb = AABB(Vector3(-45, 4, -45), Vector3(90, 20, 90))

## O fumo e os clarões dos dez canhões, à espera do fim da ronda.
func _make_salute() -> void:
	var puffs := 6 if game.quality_level >= 2 else 4
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	many.use_colors = true
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	many.mesh = card
	many.instance_count = _data.bocas.size() * (puffs + 1)
	var dice := RandomNumberGenerator.new()
	dice.seed = 3
	var n := 0
	for i in _data.bocas.size():
		var p: Array = _data.bocas[i]
		var side := signf(float(p[0]))
		# De ponta a ponta: cada canhão dispara um pouco depois do vizinho.
		var late: float = (i % 5) * 0.11 + (0.055 if side > 0.0 else 0.0)
		for k in puffs + 1:
			many.set_instance_transform(n, Transform3D(Basis(Vector3(side, 0, 0), Vector3.UP, Vector3(0, 0, side)), Vector3(p[0], p[1], p[2])))
			many.set_instance_color(n, Color.WHITE)
			many.set_instance_custom_data(n, Color(late + (0.0 if k == puffs else dice.randf() * 0.10), dice.randf(), dice.randf(), 1.0 if k == puffs else 0.0))
			n += 1
	_salute = _shader("fight_salva")
	_smoke = _many("Salva", many, _salute)
	_smoke.custom_aabb = AABB(Vector3(-20, -3, -14), Vector3(40, 9, 28))
	_smoke.visible = false

# ---- o que mexe

func _process(dt: float) -> void:
	super(dt)
	if game == null or game.paused:
		return
	# O mar balança (e com ele o horizonte); as velas apagam o ferro para dar lugar às palavras.
	_roll += dt
	_world.rotation = Vector3(0.0062 * sin(_roll * 0.71 + 1.0), 0.0, 0.0205 * sin(_roll * 0.93))
	_world.position.y = 0.22 * sin(_roll * 0.71)
	if _wheel != null:
		_wheel.rotation.z = 0.55 * sin(_roll * 0.46) + 0.12 * sin(_roll * 1.3)
	var said := 1.0 if _word_t > 0.0 else 0.0
	if _word != said:
		_word = move_toward(_word, said, dt * 5.0)
		for mat in _sails:
			mat.set_shader_parameter("palavra", _word)
	var shore := 0
	for f in _far:
		var node: MeshInstance3D = f[0]
		node.position.z += f[1] * dt
		if node.position.z > 215.0:
			node.position.z -= 430.0
		# Nasce e some-se no horizonte, sem dar nas vistas.
		var there := smoothstep(215.0, 185.0, absf(node.position.z))
		node.scale = Vector3(1, maxf(there, 0.01), 1) * f[2]
		if f[3] > 0.0:
			_shores[shore] = Vector3(node.position.x, node.position.z, f[3] * there)
			shore += 1
	if game.quality_level >= 2:
		_sea.set_shader_parameter("ilhas", _shores)
	if _salute_t < 4.0:
		_salute_t += dt
		_salute.set_shader_parameter("idade", _salute_t)
		_smoke.visible = _salute_t < 3.6

func follow(eye: Camera3D) -> void:
	super(eye)
	var spot: Vector3 = game.eye.aim if game.eye != null else Vector3.ZERO
	for mat in _hides:
		mat.set_shader_parameter("olho", eye.global_position)
		mat.set_shader_parameter("foco", spot)

func board(text: String, tone := Color("ffcf48"), seconds := 1.6) -> void:
	if text == "":
		# A palavra fica pintada até o ferro voltar.
		_word_t = 0.0
		return
	super(text, tone, seconds)

## A salva: os canhões disparam de ponta a ponta, com o fumo da cor de quem ganhou.
func rubble() -> Array:
	return [Color("cf9a5e"), Color("93602f"), Color("4d2c18")]

func salute(tone: Color) -> void:
	_salute.set_shader_parameter("cor", tone)
	_salute_t = 0.0
	_salute.set_shader_parameter("idade", 0.0)
	_smoke.visible = true
	game.sound.here("salva_navio", 0.9)
	cheer(0.9)

func clean() -> void:
	super()
	_salute_t = 99.0
	_smoke.visible = false
