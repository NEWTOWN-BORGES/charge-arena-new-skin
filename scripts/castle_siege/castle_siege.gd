extends Node3D
## Castle Siege — Parte 1: reaproveita o estádio do 3 contra 3 como campo de batalha e
## constrói as duas fortalezas de tijolos nas pontas (fora do campo). A jogabilidade
## (jogador, bots, poderes) volta nas partes seguintes.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Fortress = preload("res://scripts/castle_siege/fortress.gd")
const ArenaStadium = preload("res://scripts/presentation/arena_stadium.gd")

# Constantes que o ArenaStadium espera do "view".
const CYAN := Color("00caff")
const CORAL := Color("ff2a4b")

# Contexto para o Robots.brick e o ArenaStadium (o orquestrador faz de "view").
var materials: Dictionary = {}
var quality_level: int = 1
var theme: Dictionary = {}
var walls: Array = []

var team_bricks := {Config.TEAM_BLUE: [], Config.TEAM_RED: []}

func _ready() -> void:
	_setup_environment()
	_setup_field()
	ArenaStadium.build(self, quality_level)   # reaproveita o estádio 3v3
	_build_fortresses()
	_default_camera()

func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0a111e")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8ea4c4")
	env.ambient_light_energy = 0.95
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff5e6")
	sun.light_energy = 1.25
	sun.rotation_degrees = Vector3(-52, -36, 0)
	sun.shadow_enabled = true
	add_child(sun)

func _setup_field() -> void:
	var h := Config.FIELD_HALF
	# As paredes que o estádio usa para se dimensionar (perímetro do campo).
	walls = [Vector2(-h.x, -h.y), Vector2(h.x, -h.y), Vector2(h.x, h.y), Vector2(-h.x, h.y)]
	# O relvado.
	var pitch := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(h.x * 2.0, h.y * 2.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("1b2a22")
	mat.roughness = 0.95
	pitch.mesh = pm
	pitch.material_override = mat
	add_child(pitch)

func _build_fortresses() -> void:
	# Na ponta de cada extremidade do campo, com o portão virado para o centro.
	var end := Config.FIELD_HALF.y - 2.0
	team_bricks[Config.TEAM_BLUE] = Fortress.build(self, Config.TEAM_BLUE, Vector3(0, 0, -end), 1.0, CYAN)
	team_bricks[Config.TEAM_RED] = Fortress.build(self, Config.TEAM_RED, Vector3(0, 0, end), -1.0, CORAL)

func _default_camera() -> void:
	# Câmara de vista geral, caso a cena seja aberta sem jogador (as partes seguintes
	# trazem a 1ª pessoa). Uma captura pode sobrepor a sua própria câmara.
	var cam := Camera3D.new()
	cam.position = Vector3(18, 15, 30)
	cam.look_at(Vector3(0, 1.5, 0), Vector3.UP)
	cam.current = true
	add_child(cam)

# --- Métodos que o ArenaStadium usa do "view" (versões simples) ---

func box(parent: Node3D, pos: Vector3, dimensions: Vector3, color: Color, luminous: bool = false, _bevel: float = 0.06) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = dimensions
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if luminous:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = 1.0
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func world_label(text: String, pos: Vector3, color: Color, font_size: int = 48, _horizontal: bool = true) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.position = pos
	l.modulate = color
	l.font_size = font_size
	l.pixel_size = 0.01
	add_child(l)
	return l
