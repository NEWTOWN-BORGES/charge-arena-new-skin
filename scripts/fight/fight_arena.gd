extends Node3D
## O ringue da LUTA 1 contra 1: redondo, no meio do Estádio de Voltara. O estádio vem do Blender em duas fatias (tools/blender/
## estadio_taca.py), repetidas à volta; o chão é um desenho polido (tools/fight/chao_taca.py) e a torcida, as fitas de luz, os
## ecrãs, a barreira e o céu são feitos aqui. `radius` é até onde se vai.

const Rules = preload("res://scripts/fight/fight_rules.gd")
const Screen = preload("res://scripts/fight/fight_screen.gd")
const PcLook = preload("res://scripts/presentation/pc_look.gd")
const DIR := "res://art/fight/"
const RING := 18.6
const FLOOR_SIDE := 37.6
const MIRROR := 1 << 19                # a camada do que o chão reflete (os lutadores)

var game
var radius := Rules.RADIUS
var eye_limit := 22.5                  # até onde a câmara pode ir, do meio
var wall := 17.9                       # onde está a barreira de luz
var smokes: Array = []                 # os efeitos do TÁTICO perguntam pelas nuvens; aqui não há
var hype := 0.15                       # a torcida: 0 calma, 1 ao rubro
var _moody: Array = []                 # os materiais que escurecem nas cenas e se acendem nos golpes
var _crowd: ShaderMaterial
var _leds: Array = []
var _wall: MeshInstance3D
var _wall_mat: ShaderMaterial
var _touch: Array = [Vector4(0, 0, 0, 9), Vector4(0, 0, 0, 9), Vector4(0, 0, 0, 9), Vector4(0, 0, 0, 9)]
var _force: Array = [1.0, 1.0, 1.0, 1.0]
var _next_touch := 0
var _wave := -1.0
var _night := 0.0
var _night_to := 0.0
var _glow := 0.0
var _flash := 0.0
var _screen: SubViewport
var _board: Control
var _word_t := 0.0
var _mirror: SubViewport
var _mirror_eye: Camera3D
var _floor: ShaderMaterial
var _paper: MultiMeshInstance3D
var _paper_t := 99.0
var _data := {}                        # o que o cenário traz do Blender (art/fight/<campo>.json)

func build(p_game) -> void:
	game = p_game
	name = "Ringue"
	_make_floor()
	_make_stands()
	_make_bands()
	_make_crowd()
	_make_screens()
	_make_wall()
	_make_sky()
	if game.quality_level >= 2:
		_make_mirror()

## A luz que cai nos lutadores.
func light(key: DirectionalLight3D, fill: DirectionalLight3D) -> void:
	key.basis = Basis.looking_at(Vector3(-0.45, -0.78, -0.42).normalized())
	key.light_color = Color("fff1dc")
	key.light_energy = 1.25
	fill.rotation_degrees = Vector3(-24, 150, 0)
	fill.light_color = Color("cfe2ff")
	fill.light_energy = 0.55

## Onde a câmara pode estar, o mais perto possível de `flat`.
func eye_room(flat: Vector2) -> Vector2:
	return flat.limit_length(eye_limit)

## O fim de uma ronda: no navio disparam os canhões.
func salute(_tone: Color) -> void:
	pass

static func _meshes(file: String) -> Dictionary:
	var out := {}
	var world: Node = (load(DIR + file + ".glb") as PackedScene).instantiate()
	for node in world.find_children("*", "MeshInstance3D", true, false):
		out[String(node.name)] = (node as MeshInstance3D).mesh
	world.free()
	return out

## À volta de que ponto roda cada peça que mexe.
static func _pivots(file: String) -> Dictionary:
	var out := {}
	var world: Node = (load(DIR + file + ".glb") as PackedScene).instantiate()
	for node in world.find_children("*", "MeshInstance3D", true, false):
		out[String(node.name)] = (node as MeshInstance3D).position
	world.free()
	return out

func _shader(file: String) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/%s.gdshader" % file)
	return mat

func _show(tag: String, mesh: Mesh, mat: Material, turn := 0.0) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = tag
	node.mesh = mesh
	node.material_override = mat
	node.rotation.y = turn
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node, true)
	return node

func _put(parent: Node3D, tag: String, mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = tag
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node, true)
	return node

func _many(tag: String, mesh: MultiMesh, mat: Material) -> MultiMeshInstance3D:
	var node := MultiMeshInstance3D.new()
	node.name = tag
	node.multimesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node, true)
	return node

## O halo de cada candeeiro.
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

# ---- o que se vê

func _make_floor() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [0.0, 4.0, 9.0, 14.0, RING]
	for k in 72:
		var a := TAU * k / 72.0
		var b := TAU * (k + 1) / 72.0
		for r in rings.size() - 1:
			var p := [Vector3(sin(a), 0, cos(a)) * rings[r], Vector3(sin(a), 0, cos(a)) * rings[r + 1], Vector3(sin(b), 0, cos(b)) * rings[r + 1], Vector3(sin(b), 0, cos(b)) * rings[r]]
			for i in ([0, 2, 1, 0, 3, 2] if r > 0 else [0, 2, 1]):
				tool.set_normal(Vector3.UP)
				tool.add_vertex(p[i])
	_floor = _shader("fight_chao")
	_floor.set_shader_parameter("desenho", load(DIR + "chao.jpg"))
	_floor.set_shader_parameter("aceso", load(DIR + "chao_luz.jpg"))
	_floor.set_shader_parameter("grao", load("res://art/fps/ruido.png"))
	_floor.set_shader_parameter("lado", FLOOR_SIDE)
	_moody.append(_floor)
	_show("Chao", tool.commit(), _floor)

func _make_stands() -> void:
	var parts := _meshes("estadio")
	var light: Texture2D = load(DIR + "estadio.jpg")
	var plain := _shader("fight_estadio")
	plain.set_shader_parameter("luz", light)
	_moody.append(plain)
	for k in range(1, 12):
		if k != 6:
			_show("Bancada", parts.setor, plain, -deg_to_rad(30.0 * (k - 1)))
	# As duas portas: a do rival a norte (-z), a tua a sul.
	for k in 2:
		var gate := _shader("fight_estadio")
		gate.set_shader_parameter("luz", light)
		gate.set_shader_parameter("equipa", game.RED if k == 0 else game.BLUE)
		_moody.append(gate)
		_show("Porta", parts.porta, gate, PI * k)
	for k in 2:
		_show("Moldura", parts.ecra, plain, PI * k)

## Uma fita à volta do estádio, com aberturas onde estão as portas.
func _band(radius: float, low: float, high: float, gap: float) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 120:
		var a := TAU * k / 120.0
		var b := TAU * (k + 1) / 120.0
		var mid := (a + b) * 0.5
		if absf(sin(mid)) * radius < gap:
			continue
		for i in [0, 2, 1, 0, 3, 2]:
			var turn: float = [a, b, b, a][i]
			var top: bool = i < 2
			tool.set_uv(Vector2(-turn * radius, 0.0 if top else 1.0))
			tool.set_normal(Vector3(-sin(turn), 0, -cos(turn)))
			tool.add_vertex(Vector3(sin(turn) * radius, high if top else low, cos(turn) * radius))
	return tool.commit()

func _make_bands() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "estadio.json"))
	for k in 2:
		var spec: Array = data.led[k]
		var mat := _shader("fight_led")
		mat.set_shader_parameter("letras", load(DIR + "fita.png"))
		mat.set_shader_parameter("modo", k)
		mat.set_shader_parameter("alto", float(spec[2]) - float(spec[1]))
		_leds.append(mat)
		_show("Fita", _band(float(spec[0]), float(spec[1]), float(spec[2]), 3.9 if k == 0 else 0.0), mat)

## Nas filas das cadeiras: cada fatia tem a sua torcida, para só se desenhar a que se vê.
func _make_crowd() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "estadio.json"))
	var meshes: Array = _meshes("publico").values()
	_crowd = _shader("fight_publico")
	_moody.append(_crowd)
	var full: float = 0.80 if game.quality_level >= 2 else 0.42
	if PcLook.on():
		full = 0.94
	var dice := RandomNumberGenerator.new()
	dice.seed = 11
	for k in 12:
		var rows: Array = data.filas.porta if k % 6 == 0 else data.filas.setor
		var seats: Array = [[], [], []]
		for row in rows:
			for s in int(row[4]):
				if dice.randf() > full:
					continue
				var a := deg_to_rad(30.0 * k) + lerpf(float(row[2]), float(row[3]), (s + 0.5) / float(row[4]))
				var r := float(row[0]) - 0.12
				var size := dice.randf_range(0.92, 1.14)
				var turn := Basis(Vector3.UP, PI - a + dice.randf_range(-0.22, 0.22)).scaled(Vector3.ONE * size)
				var at := Vector3(sin(a) * r, float(row[1]) + dice.randf_range(0.02, 0.10), -cos(a) * r)
				seats[dice.randi() % 3].append([Transform3D(turn, at), Color(dice.randf(), dice.randf(), fposmod(a / TAU, 1.0), _shirt(dice, k, float(row[2])))])
		for m in 3:
			var many := MultiMesh.new()
			many.transform_format = MultiMesh.TRANSFORM_3D
			many.use_custom_data = true
			many.use_colors = true              # sem cor própria, com dados próprios, sai tudo a preto
			many.mesh = meshes[m]
			many.instance_count = seats[m].size()
			for i in seats[m].size():
				many.set_instance_transform(i, seats[m][i][0])
				many.set_instance_color(i, Color.WHITE)
				many.set_instance_custom_data(i, seats[m][i][1])
			var node := MultiMeshInstance3D.new()
			node.name = "Torcida"
			node.multimesh = many
			node.material_override = _crowd
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node, true)

## As cores de quem está em cada bancada: mais azuis do teu lado, mais vermelhos do outro, e de tudo um pouco pelo meio.
func _shirt(dice: RandomNumberGenerator, k: int, _side: float) -> float:
	var near_mine: float = 0.5 - 0.5 * cos(TAU * k / 12.0)
	var pick := dice.randi() % 8
	if dice.randf() < 0.45:
		pick = 6 if dice.randf() < near_mine else 5
	return (pick + 0.5) / 8.0

func _make_screens() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "estadio.json"))
	_screen = SubViewport.new()
	_screen.name = "Ecra"
	_screen.size = Vector2i(640, 320) if game.quality_level >= 2 else Vector2i(384, 192)
	_screen.disable_3d = true
	_screen.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_screen)
	_board = Screen.new()
	_board.game = game
	_board.size = Vector2(_screen.size)
	_screen.add_child(_board)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _screen.get_texture()
	mat.albedo_color = Color(1.25, 1.25, 1.25)
	var corners: Array = data.ecra.map(func(c): return Vector3(c[0], c[1], c[2]))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in [0, 1, 2, 0, 2, 3]:
		tool.set_uv([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][i])
		tool.add_vertex(corners[i])
	var quad := tool.commit()
	for k in 2:
		_show("Imagem", quad, mat, PI * k)

func _make_wall() -> void:
	var tube := CylinderMesh.new()
	tube.top_radius = wall
	tube.bottom_radius = wall
	tube.height = 7.0
	tube.radial_segments = 96
	tube.rings = 1
	tube.cap_top = false
	tube.cap_bottom = false
	_wall_mat = _shader("fight_barreira")
	_wall_mat.set_shader_parameter("raio_todo", wall)
	_wall = _show("Barreira", tube, _wall_mat)
	_wall.position.y = 3.5
	_wall.visible = false

func _make_sky() -> void:
	var dome := SphereMesh.new()
	dome.radius = 240.0
	dome.height = 480.0
	dome.radial_segments = 32
	dome.rings = 16
	var mat := _shader("fight_ceu")
	mat.render_priority = -100           # antes de todas as luzes: senão tapa as que estiverem à frente do céu
	mat.set_shader_parameter("ruido", load("res://art/fps/ruido.png"))
	_moody.append(mat)
	_show("Ceu", dome, mat)

## O reflexo dos lutadores no chão: uma segunda câmara, por baixo dele, que só os vê a eles.
func _make_mirror() -> void:
	_mirror = SubViewport.new()
	_mirror.name = "Espelho"
	_mirror.transparent_bg = true
	_mirror.handle_input_locally = false
	_mirror.msaa_3d = Viewport.MSAA_2X
	_mirror.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_mirror)
	_mirror_eye = Camera3D.new()
	_mirror_eye.cull_mask = MIRROR
	_mirror_eye.near = 0.08
	_mirror_eye.far = 80.0
	var plain := Environment.new()
	plain.background_mode = Environment.BG_CLEAR_COLOR
	plain.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	plain.ambient_light_color = Color("cfd8e4")
	plain.ambient_light_energy = 0.8
	_mirror_eye.environment = plain
	_mirror.add_child(_mirror_eye)
	_floor.set_shader_parameter("espelho", _mirror.get_texture())
	_floor.set_shader_parameter("espelha", 1.0)

## Um lutador acabado de vestir: passa a ver-se também no chão.
func reflect(body: Node3D) -> void:
	if _mirror == null:
		return
	for node in body.find_children("*", "VisualInstance3D", true, false):
		(node as VisualInstance3D).layers |= MIRROR

# ---- o que mexe

func _process(dt: float) -> void:
	if game == null or game.paused:
		return
	hype = move_toward(hype, 0.15, dt * 0.22)
	if _crowd != null:
		_crowd.set_shader_parameter("festa", clampf(hype, 0.0, 1.0))
	if _wave >= 0.0:
		_wave += dt * 0.30
		if _wave > 2.0:
			_wave = -1.0
		if _crowd != null:
			_crowd.set_shader_parameter("onda", _wave)
	_glow = maxf(_glow - dt * 3.0, 0.0)
	_flash = maxf(_flash - dt * 1.9, 0.0)
	_night = move_toward(_night, _night_to, dt * 3.0)
	for mat in _moody:
		mat.set_shader_parameter("noite", _night)
		mat.set_shader_parameter("brilho", _glow)
	for mat in _leds:
		mat.set_shader_parameter("festa", clampf(hype, 0.0, 1.0))
		mat.set_shader_parameter("golpe", _flash)
	if _wall.visible:
		var on := false
		for k in 4:
			_touch[k].w += dt * 1.5
			on = on or _touch[k].w < 1.0
		_wall_mat.set_shader_parameter("toques", _touch)
		_wall_mat.set_shader_parameter("forcas", _force)
		_wall.visible = on
	if _word_t > 0.0:
		_word_t -= dt
		if _word_t <= 0.0:
			board("")
	if _paper != null and _paper_t < 9.0:
		_paper_t += dt
		(_paper.material_override as ShaderMaterial).set_shader_parameter("idade", _paper_t)
		_paper.visible = _paper_t < 8.5

## Depois de a câmara da partida se pôr no sítio.
func follow(eye: Camera3D) -> void:
	if _mirror == null:
		return
	var view := get_viewport()
	var wanted := Vector2i(view.get_visible_rect().size * 0.42)
	if view.get_window() != null:
		var scale_factor := 0.24 if game.fx.quality == 0 else 0.34
		wanted = Vector2i(Vector2(view.get_window().size) * scale_factor)
	wanted = Vector2i(maxi(wanted.x, 64), maxi(wanted.y, 64))
	if _mirror.size != wanted:
		_mirror.size = wanted
	var b := eye.global_basis
	var flip := func(v: Vector3) -> Vector3: return Vector3(v.x, -v.y, v.z)
	_mirror_eye.global_transform = Transform3D(Basis(flip.call(b.x), -flip.call(b.y), flip.call(b.z)), flip.call(eye.global_position))
	_mirror_eye.fov = eye.fov
	_mirror_eye.keep_aspect = eye.keep_aspect

# ---- o que a partida pede

## Só há chão: o que os efeitos precisam de saber.
func ray(from: Vector3, to: Vector3, _mask := 0, _skip: Array[RID] = []) -> Dictionary:
	if from.y > 0.0 and to.y <= 0.0:
		var k := from.y / maxf(from.y - to.y, 0.0001)
		return {"position": from.lerp(to, k), "normal": Vector3.UP, "collider": self}
	return {}

func clear(_from: Vector3, _to: Vector3) -> bool:
	return true

func near(at: Vector3) -> Vector3:
	var flat := Vector2(at.x, at.z).limit_length(radius)
	return Vector3(flat.x, 0, flat.y)

## A barreira acende-se onde alguém lhe bate.
func ring_hit(at: Vector3, force: float) -> void:
	var flat := Vector2(at.x, at.z).normalized() * wall
	_touch[_next_touch] = Vector4(flat.x, at.y, flat.y, 0.0)
	_force[_next_touch] = force
	_next_touch = (_next_touch + 1) % 4
	_wall.visible = true

## De que é feito o chão que se parte aqui: a cor à luz, a do meio e a da sombra.
func rubble() -> Array:
	return [Color("e6d6b8"), Color("b49c7c"), Color("6f5a4c")]

## A torcida anima-se. Ao rubro, faz a onda.
func cheer(much: float) -> void:
	hype = minf(maxf(hype, much * 0.7) + much * 0.08, 1.0)
	game.sound.heat(much)
	if much >= 0.95 and _wave < 0.0:
		_wave = 0.0

## Um golpe grande: as fitas correm na cor de quem bateu e as bancadas apanham o clarão.
func big_hit(tone: Color, much: float) -> void:
	_flash = maxf(_flash, much)
	_glow = maxf(_glow, much * 0.8)
	for mat in _leds:
		mat.set_shader_parameter("golpe_cor", tone)
	for mat in _moody:
		mat.set_shader_parameter("brilho_cor", Vector3(tone.r, tone.g, tone.b))

## Escurece (as cenas) ou volta ao dia.
func night(on: bool) -> void:
	_night_to = 1.0 if on else 0.0

## Os ecrãs gigantes: uma palavra durante um tempo, ou os dois líderes.
func board(text: String, tone := Color("ffcf48"), seconds := 1.6) -> void:
	_board.word = text
	_board.tone = tone
	_word_t = seconds if text != "" else 0.0
	_board.queue_redraw()
	_screen.render_target_update_mode = SubViewport.UPDATE_ONCE

## O fim: chovem papelinhos da cor de quem ganhou.
func confetti(tone: Color) -> void:
	if _paper == null:
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.use_custom_data = true
		many.use_colors = true
		var card := QuadMesh.new()
		card.size = Vector2(0.13, 0.08)
		many.mesh = card
		many.instance_count = 520 if game.quality_level >= 2 else 240
		for k in many.instance_count:
			var a := randf() * TAU
			var r := sqrt(randf()) * (radius - 1.0)
			many.set_instance_transform(k, Transform3D(Basis.IDENTITY, Vector3(cos(a) * r, randf_range(9.0, 26.0), sin(a) * r)))
			many.set_instance_color(k, Color.WHITE)
			many.set_instance_custom_data(k, Color(randf(), randf(), randf(), randf()))
		_paper = MultiMeshInstance3D.new()
		_paper.name = "Papelinhos"
		_paper.multimesh = many
		_paper.material_override = _shader("fight_papel")
		_paper.custom_aabb = AABB(Vector3(-20, -2, -20), Vector3(40, 32, 40))
		_paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_paper)
	(_paper.material_override as ShaderMaterial).set_shader_parameter("cor", tone)
	_paper_t = 0.0
	_paper.visible = true

func clean() -> void:
	_paper_t = 99.0
	if _paper != null:
		_paper.visible = false
