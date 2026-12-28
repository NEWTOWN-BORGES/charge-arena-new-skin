extends "res://scripts/fight/fight_arena.gd"
## A sala de treino: um ringue acolchoado num pavilhão oitavado, com um boneco no meio para bater à vontade. A sala vem do Blender com
## a luz já cozida (tools/blender/sala_treino.py) e o chão é um desenho com as distâncias marcadas (tools/fight/chao_treino.py). Os
## sacos de pancada que abanam, os dois ecrãs que contam o combo, o céu e a barreira são feitos aqui.

const Tally = preload("res://scripts/fight/fight_lab_screen.gd")
const SUN := Vector3(0.42, 0.83, 0.36)
const MATS := 32.4                     # metros do desenho do chão, de ponta a ponta
const REACH := 16.0                    # até onde vai o chão: as paredes tapam o resto
const SWAY := 2.35                     # o balanço de um saco: a velocidade a que vai e vem

var _bags: Array = []                  # {no, a, v}: o ângulo de cada saco e a velocidade dele
var _roof: MeshInstance3D
var _seen := -1.0                      # o que o ecrã está a mostrar
var _wait := 0.0
var _swing := 0.0

func _init() -> void:
	radius = 9.2
	eye_limit = 12.4
	wall = 10.0

func build(p_game) -> void:
	game = p_game
	name = "Sala"
	_data = JSON.parse_string(FileAccess.get_file_as_string(DIR + "treino.json"))
	_make_floor()
	_make_hall()
	_make_screens()
	_make_wall()
	_make_sky()
	_make_lights()
	(get_node("Lampioes") as MultiMeshInstance3D).material_override.set_shader_parameter("cor", Color("d6ecff"))
	if game.quality_level >= 2:
		_make_mirror()
		_floor.set_shader_parameter("espelha", 0.42)      # os colchões mal se veem ao espelho

## De dia, com o sol a entrar pelo óculo e as paredes claras a encher o resto.
func light(key: DirectionalLight3D, fill: DirectionalLight3D) -> void:
	key.basis = Basis.looking_at(-SUN.normalized())
	key.light_color = Color("fff3df")
	key.light_energy = 1.30
	fill.basis = Basis.looking_at(Vector3(0.50, -0.30, 0.80).normalized())
	fill.light_color = Color("dcecff")
	fill.light_energy = 0.72

# ---- o que se vê

func _make_floor() -> void:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [0.0, 4.0, 9.2, REACH]
	for k in 64:
		var a := TAU * k / 64.0
		var b := TAU * (k + 1) / 64.0
		for r in rings.size() - 1:
			var p := [Vector3(sin(a), 0, cos(a)) * rings[r], Vector3(sin(a), 0, cos(a)) * rings[r + 1], Vector3(sin(b), 0, cos(b)) * rings[r + 1], Vector3(sin(b), 0, cos(b)) * rings[r]]
			for i in ([0, 2, 1, 0, 3, 2] if r > 0 else [0, 2, 1]):
				tool.set_normal(Vector3.UP)
				tool.add_vertex(p[i])
	_floor = _shader("fight_chao")
	_floor.set_shader_parameter("desenho", load(DIR + "treino_chao.jpg"))
	_floor.set_shader_parameter("aceso", load(DIR + "treino_chao_luz.jpg"))
	_floor.set_shader_parameter("grao", load("res://art/fps/ruido.png"))
	_floor.set_shader_parameter("lado", MATS)
	# À volta: as almofadas das paredes, a madeira clara, os ecrãs e o vidro do teto.
	_floor.set_shader_parameter("polido", 0.62)
	_floor.set_shader_parameter("volta_muro", Vector3(0.12, 0.42, 0.48))
	_floor.set_shader_parameter("volta_um", Vector3(0.90, 0.88, 0.82))
	_floor.set_shader_parameter("volta_dois", Vector3(0.80, 0.62, 0.42))
	_floor.set_shader_parameter("volta_alto", Vector3(0.94, 0.90, 0.82))
	_floor.set_shader_parameter("volta_ceu", Vector3(0.62, 0.82, 1.0))
	_moody.append(_floor)
	_show("Chao", tool.commit(), _floor)

func _make_hall() -> void:
	var parts := _meshes("treino")
	var pivots := _pivots("treino")
	var plain := _shader("fight_navio")
	plain.set_shader_parameter("luz", load(DIR + "treino.jpg"))
	_moody.append(plain)
	var far: ShaderMaterial = plain.duplicate()
	far.set_shader_parameter("bruma", 3.0)
	far.set_shader_parameter("bruma_cor", Vector3(0.66, 0.84, 0.98))
	_moody.append(far)
	for tag in parts:
		var node := _show(tag, parts[tag], far if tag == "cidade" else plain)
		node.position = pivots.get(tag, Vector3.ZERO)
		if tag.begins_with("saco"):
			_bags.append({"no": node, "a": Vector2.ZERO, "v": Vector2.ZERO})
		elif tag == "telhado":
			_roof = node

func _make_screens() -> void:
	_screen = SubViewport.new()
	_screen.name = "Ecra"
	_screen.size = Vector2i(860, 300) if game.quality_level >= 2 else Vector2i(516, 180)
	_screen.disable_3d = true
	_screen.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(_screen)
	_board = Tally.new()
	_board.game = game
	_board.size = Vector2(_screen.size)
	_screen.add_child(_board)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = _screen.get_texture()
	mat.albedo_color = Color(1.2, 1.2, 1.2)
	var corners: Array = _data.ecra.map(func(c): return Vector3(c[0], c[1], c[2]))
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in [0, 1, 2, 0, 2, 3]:
		tool.set_uv([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)][i])
		tool.add_vertex(corners[i])
	var quad := tool.commit()
	for k in 2:
		_show("Imagem", quad, mat, PI * k)

# ---- o que mexe

func _process(dt: float) -> void:
	super(dt)
	if game == null or game.paused:
		return
	# Os sacos: pêndulos que nunca param de todo e apanham o sopro dos golpes grandes.
	_swing += dt
	var left := minf(dt, 0.05)
	while left > 0.0:
		var d := minf(left, 0.02)
		left -= d
		for bag in _bags:
			bag.v += (-SWAY * SWAY * bag.a - 0.55 * bag.v) * d
			bag.a += bag.v * d
	for k in _bags.size():
		var bag: Dictionary = _bags[k]
		(bag.no as Node3D).basis = Basis.from_euler(Vector3(bag.a.x + 0.012 * sin(_swing * 1.1 + k * 1.9), 0.05 * sin(_swing * 0.4 + k), bag.a.y + 0.014 * sin(_swing * 0.9 + k * 2.7)))
	# O ecrã só se volta a pintar quando os números mudam, e no máximo oito vezes por segundo.
	_wait = maxf(_wait - dt, 0.0)
	var now: float = game.tally.dano + game.tally.melhor * 3.0 + float(game.tally.golpes) * 7.0
	if now != _seen and _wait <= 0.0:
		_seen = now
		_wait = 0.125
		_board.queue_redraw()
		_screen.render_target_update_mode = SubViewport.UPDATE_ONCE

func follow(eye: Camera3D) -> void:
	super(eye)
	_roof.visible = eye.global_position.y < 7.0

# ---- o que a partida pede

func rubble() -> Array:
	return [Color("e3edf0"), Color("b3c9d2"), Color("7d95a1")]

func big_hit(tone: Color, much: float) -> void:
	super(tone, much)
	for bag in _bags:
		bag.v += Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)).normalized() * much * randf_range(0.35, 0.85)
