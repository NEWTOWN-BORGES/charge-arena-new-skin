extends Node3D
## Castle Siege — mapa novo, limpo (sem estádio). Arena grande em blockout FPS (texturas de
## grelha roxo/magenta/amarelo/preto, estilo "dev textures"), com 3 rotas até à base inimiga
## e uma fortaleza de tijolos do jogo em cada ponta. Jogado na horizontal (telemóvel de lado).

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Fortress = preload("res://scripts/castle_siege/fortress.gd")

# Arena (meio-tamanho). Grande e comprida entre as duas bases.
const ARENA_HALF := Vector2(22.0, 40.0)
const LANE_X := 14.0          # centro das rotas esquerda/direita
const DIVIDER_X := 7.0        # muros que separam as 3 rotas
const WALL_H := 4.5

# Cores do blockout (paleta tipo Kenney Prototype).
const C_FLOOR := Color("3a3f4a")
const C_PURPLE := Color("964ac4")
const C_MAGENTA := Color("d6405c")
const C_AMBER := Color("f0a020")
const C_GREEN := Color("4caf50")
const CYAN := Color("00caff")
const CORAL := Color("ff2a4b")

# Contexto para o Robots.brick (o orquestrador faz de "view").
var materials: Dictionary = {}
var quality_level: int = 1
var theme: Dictionary = {}

var team_bricks := {Config.TEAM_BLUE: [], Config.TEAM_RED: []}
var _tex_cache: Dictionary = {}

func _ready() -> void:
	_set_landscape()
	_setup_environment()
	_build_floor()
	_build_perimeter()
	_build_lanes()
	_build_fortresses()
	_default_camera()

func _set_landscape() -> void:
	# Este modo joga-se com o telemóvel de lado (horizontal).
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)

func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("12101c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("9aa6c8")
	env.ambient_light_energy = 1.0
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff3e0")
	sun.light_energy = 1.2
	sun.rotation_degrees = Vector3(-55, -42, 0)
	sun.shadow_enabled = true
	add_child(sun)

# ---------------------------------------------------------------- blockout

## Textura de grelha gerada (sem ficheiros): cor base + linhas claras, estilo dev-texture.
func grid_texture(base: Color) -> ImageTexture:
	var key := base.to_html()
	if _tex_cache.has(key):
		return _tex_cache[key]
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(base)
	var major := Color(1, 1, 1, 0.30)
	var minor := Color(1, 1, 1, 0.10)
	for i in range(s):
		for j in range(s):
			var on_major: bool = (i % 64 == 0) or (j % 64 == 0) or i == s - 1 or j == s - 1
			var on_minor: bool = (i % 16 == 0) or (j % 16 == 0)
			if on_major:
				img.set_pixel(i, j, base.lerp(Color.WHITE, major.a))
			elif on_minor:
				img.set_pixel(i, j, base.lerp(Color.WHITE, minor.a))
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

## Caixa texturada com a grelha a repetir ~1 célula por metro.
func tbox(pos: Vector3, size: Vector3, base: Color, lit: bool = false) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = grid_texture(base)
	mat.uv1_scale = Vector3(maxf(size.x, size.z) * 0.5, size.y * 0.5, 1.0)
	mat.texture_repeat = true
	if lit:
		mat.emission_enabled = true
		mat.emission = base
		mat.emission_energy_multiplier = 0.25
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)
	return body

func _build_floor() -> void:
	tbox(Vector3(0, -0.25, 0), Vector3(ARENA_HALF.x * 2.0, 0.5, ARENA_HALF.y * 2.0), C_FLOOR)

func _build_perimeter() -> void:
	var w := ARENA_HALF.x * 2.0
	var l := ARENA_HALF.y * 2.0
	tbox(Vector3(0, WALL_H * 0.5, -ARENA_HALF.y), Vector3(w, WALL_H, 1.0), C_PURPLE)
	tbox(Vector3(0, WALL_H * 0.5, ARENA_HALF.y), Vector3(w, WALL_H, 1.0), C_PURPLE)
	tbox(Vector3(-ARENA_HALF.x, WALL_H * 0.5, 0), Vector3(1.0, WALL_H, l), C_PURPLE)
	tbox(Vector3(ARENA_HALF.x, WALL_H * 0.5, 0), Vector3(1.0, WALL_H, l), C_PURPLE)

## As 3 rotas até à base inimiga, separadas por muros com um cruzamento ao centro.
func _build_lanes() -> void:
	# Muros divisórios (x = ±DIVIDER_X), em dois troços, deixando a passagem do meio aberta.
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			tbox(Vector3(sx * DIVIDER_X, WALL_H * 0.45, sz * 18.0), Vector3(0.8, WALL_H * 0.9, 24.0), C_MAGENTA)
	# Coberturas em cada rota (blocos de blockout) + escadas para plataformas.
	for lane_x in [-LANE_X, 0.0, LANE_X]:
		for z in [-22.0, -8.0, 8.0, 22.0]:
			tbox(Vector3(lane_x, 1.0, z), Vector3(2.4, 2.0, 2.4), C_AMBER, true)
		# plataforma elevada ao centro da rota, com escada de blocos
		var plat := tbox(Vector3(lane_x, 1.6, 0.0), Vector3(5.0, 0.6, 5.0), C_GREEN)
		for i in range(4):
			tbox(Vector3(lane_x + 3.0 + i * 0.6, 0.3 + i * 0.4, 0.0), Vector3(0.6, 0.6 + i * 0.8, 3.0), C_FLOOR)

func _build_fortresses() -> void:
	var end := ARENA_HALF.y - 6.0
	team_bricks[Config.TEAM_BLUE] = Fortress.build(self, Config.TEAM_BLUE, Vector3(0, 0, -end), 1.0, CYAN)
	team_bricks[Config.TEAM_RED] = Fortress.build(self, Config.TEAM_RED, Vector3(0, 0, end), -1.0, CORAL)

func _default_camera() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(26, 22, 46)
	cam.look_at(Vector3(0, 2, 0), Vector3.UP)
	cam.current = true
	add_child(cam)
