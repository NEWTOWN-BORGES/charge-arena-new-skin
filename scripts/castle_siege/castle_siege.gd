extends Node3D
## Castle Siege — mapa em blockout FPS (estilo Kenney Prototype): arena grande com 3 rotas
## (cima, centro, baixo), vários níveis ligados por escadas, plataformas, torres de blocos e
## portas, e um castelo de tijolos do jogo em cada base. Joga-se na horizontal.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Fortress = preload("res://scripts/castle_siege/fortress.gd")
const SiegeMap = preload("res://scripts/castle_siege/siege_map.gd")

const CASTLE_X := 47.0   # centro de cada castelo: azul em -X, vermelho em +X

# Contexto para o Robots.brick (o orquestrador faz de "view", como o arena_view).
var materials: Dictionary = {}
var quality_level: int = 1
var theme: Dictionary = {}

var team_bricks := {Config.TEAM_BLUE: [], Config.TEAM_RED: []}
var _tex_cache: Dictionary = {}
var _mat_cache: Dictionary = {}

func _ready() -> void:
	_set_landscape()
	_setup_environment()
	SiegeMap.build(self)
	team_bricks[Config.TEAM_BLUE] = Fortress.build(self, Config.TEAM_BLUE, Vector3(-CASTLE_X, 0, 0), 1.0, Config.COLOR_BLUE)
	team_bricks[Config.TEAM_RED] = Fortress.build(self, Config.TEAM_RED, Vector3(CASTLE_X, 0, 0), -1.0, Config.COLOR_RED)
	_default_camera()

func _set_landscape() -> void:
	# Este modo joga-se com o telemóvel de lado (horizontal).
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE)

func _setup_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("6f86b8")
	sky_mat.sky_horizon_color = Color("c3cde4")
	sky_mat.ground_bottom_color = Color("2a2f3a")
	sky_mat.ground_horizon_color = Color("c3cde4")
	var sky := Sky.new()
	sky.sky_material = sky_mat
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("aab4cc")
	env.ambient_light_energy = 0.75
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff3e0")
	sun.light_energy = 1.15
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.shadow_enabled = true
	add_child(sun)

func _default_camera() -> void:
	# Vista geral, caso a cena abra sem jogador (a 1ª pessoa vem numa parte seguinte).
	var cam := Camera3D.new()
	cam.position = Vector3(0, 62, 70)
	cam.look_at(Vector3(0, 0, 2), Vector3.UP)
	cam.current = true
	add_child(cam)

# ---------------------------------------------------------------- blockout

## Textura de grelha gerada (sem ficheiros): cor base + linhas claras, como as
## "dev textures" do Kenney. Em espaço-mundo, 1 quadrado grande = 1 metro.
func grid_texture(base: Color) -> ImageTexture:
	var key := base.to_html()
	if _tex_cache.has(key):
		return _tex_cache[key]
	var s := 128
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	img.fill(base)
	var major: Color = base.lerp(Color.WHITE, 0.32)
	var minor: Color = base.lerp(Color.WHITE, 0.10)
	for i in range(s):
		for j in range(s):
			if i % 64 < 2 or j % 64 < 2:
				img.set_pixel(i, j, major)
			elif i % 16 == 0 or j % 16 == 0:
				img.set_pixel(i, j, minor)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex

func _grid_material(base: Color, lit: bool) -> StandardMaterial3D:
	var key := base.to_html() + ("L" if lit else "")
	if _mat_cache.has(key):
		return _mat_cache[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = grid_texture(base)
	mat.uv1_triplanar = true
	mat.uv1_world_triplanar = true
	mat.uv1_scale = Vector3(0.5, 0.5, 0.5)
	mat.roughness = 0.85
	if lit:
		mat.emission_enabled = true
		mat.emission = base
		mat.emission_energy_multiplier = 0.3
	_mat_cache[key] = mat
	return mat

## Caixa sólida (colisão + grelha).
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
	mi.mesh = bm
	mi.material_override = _grid_material(base, lit)
	body.add_child(mi)
	add_child(body)
	return body

## Caixa só visual (sem colisão): os caminhos pintados no chão.
func tmesh(pos: Vector3, size: Vector3, base: Color, lit: bool = false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = _grid_material(base, lit)
	mi.position = pos
	add_child(mi)
	return mi

## Cunha de colisão (prisma) de a (em baixo) a b (em cima): as escadas do mapa sobem-se a andar.
func wedge(a: Vector3, b: Vector3, width: float, across: Vector3) -> void:
	var half: Vector3 = across.normalized() * width * 0.5
	var bb := Vector3(b.x, a.y, b.z)
	var shape := ConvexPolygonShape3D.new()
	shape.points = PackedVector3Array([a - half, a + half, b - half, b + half, bb - half, bb + half])
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.add_child(cs)
	add_child(body)

## Rampa fina de colisão de a a b (por cima das escadas de tijolos do castelo).
func ramp(a: Vector3, b: Vector3, width: float) -> void:
	var dir: Vector3 = b - a
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, 0.12, dir.length())
	var cs := CollisionShape3D.new()
	cs.shape = shape
	var body := StaticBody3D.new()
	body.add_child(cs)
	body.transform = Transform3D(Basis.looking_at(dir.normalized(), Vector3.UP), (a + b) * 0.5)
	add_child(body)
