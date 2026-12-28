extends Node3D
## O peso de um golpe de lâmina (FAÍSCA, HÉLIO, ECLIPSE), em cinco tempos: o rival fica branco uns instantes; o som bate seco em cima do
## choque; as lascas saltam para onde o golpe vai; o rival é empurrado e quem bateu ressalta um pouco; o ecrã treme e o mundo pára.
## Sem vida, o rival incha e rebenta como um balão.

const POOL := 7
# Do branco quente ao fundo: o rasto da lâmina e as lascas, por skin.
const RAMPS := {
	83: ["fffaf0", "ffe08a", "ff86be", "c22f78"], 87: ["fffdf2", "ffe98a", "ffc21e", "2b7be0"], 89: ["fbffff", "a8f4ff", "22a8ea", "1546b8"],
	5: ["fcf4ff", "e0adff", "a23cff", "5a18cc"], 16: ["fff3f0", "ffa08f", "ff2f42", "8a0f46"],
	7: ["f6feff", "9df1ff", "2bb4ff", "4148ff"], 18: ["f4fff6", "a4ffb8", "27d98a", "0f7f9c"],
	10: ["fffbe6", "ffe24a", "ff991f", "ff4676"], 21: ["fff4e0", "ffc13a", "ff6328", "bd2a78"],
}
const CODE := "shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
uniform float idade = 0.0;
uniform float quantas = 1.0;                     // que parte das lascas aparece
uniform float grandes = 1.0;
uniform vec3 fora : source_color = vec3(1.0);
uniform vec3 perto : source_color = vec3(1.0, 0.88, 0.29);
uniform vec3 meio : source_color = vec3(1.0, 0.6, 0.12);
uniform vec3 dentro : source_color = vec3(1.0, 0.3, 0.48);
varying vec3 tinta;
void vertex() {
	// NORMAL = para onde vai; UV = o canto; UV2 = velocidade e volta; COLOR = tamanho, vida, fase, ordem
	float life = mix(0.24, 0.56, COLOR.g);
	float k = clamp(idade / life, 0.0, 1.0);
	mat3 back = inverse(mat3(MODEL_MATRIX));
	vec3 path = normalize(NORMAL) * UV2.x * (1.0 - exp(-idade * 4.2)) / 4.2;
	path += back * vec3(0.0, -4.0 * idade * idade, 0.0);
	float turn = COLOR.b * 6.283 + UV2.y * idade;
	float size = mix(0.55, 1.0, COLOR.r) * (1.0 - k * k) * step(COLOR.a, quantas) * grandes;
	vec2 c = vec2(UV.x * 0.125 * mix(0.40, 1.0, abs(cos(turn * 1.4))), UV.y * 0.235) * size;
	float s = sin(turn * 0.6);
	float o = cos(turn * 0.6);
	c = vec2(c.x * o - c.y * s, c.x * s + c.y * o);
	VERTEX = path + back * (INV_VIEW_MATRIX[0].xyz * c.x + INV_VIEW_MATRIX[1].xyz * c.y);
	tinta = k < 0.12 ? fora : (k < 0.42 ? perto : (k < 0.72 ? meio : dentro));
}
void fragment() {
	ALBEDO = tinta;
}"
# O risco que a lâmina deixa no corpo de quem leva: uma agulha de luz, sempre virada para a câmara.
const GASH := "shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, depth_test_disabled, shadows_disabled, fog_disabled;
uniform float k = 0.0;
uniform vec3 fora : source_color = vec3(1.0);
uniform vec3 perto : source_color = vec3(0.6, 0.95, 1.0);
void vertex() {
	vec3 axis = normalize(mat3(MODEL_MATRIX) * vec3(1.0, 0.0, 0.0));
	vec3 heart = MODEL_MATRIX[3].xyz;
	vec3 side = normalize(cross(axis, INV_VIEW_MATRIX[3].xyz - heart));
	float long = length(MODEL_MATRIX[0].xyz) * mix(0.35, 1.0, 1.0 - pow(1.0 - k, 4.0));
	float thin = length(MODEL_MATRIX[1].xyz) * (1.0 - k) * (1.0 - k * 0.4);
	vec3 at = heart + axis * VERTEX.x * long + side * VERTEX.y * thin;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(at, 1.0)).xyz;
}
void fragment() {
	float shape = 1.0 - abs(UV.x);
	float v = abs(UV.y) / max(shape, 0.001);
	ALBEDO = mix(fora, perto, smoothstep(0.42, 0.62, v));
	ALPHA = (1.0 - smoothstep(0.80, 1.0, v)) * step(0.0, shape);
}"
static var _shader: Shader
static var _gash_shader: Shader
static var _needle: ArrayMesh
static var _cone: ArrayMesh
static var _ball: ArrayMesh

var game
var _bursts: Array = []                # {node, mat, t}
var _next := 0
var _gashes: Array = []                # {node, mat, t, life}
var _next_gash := 0
var _pop := {}                         # quem vai rebentar: {who, way, t, tones}

func _ready() -> void:
	name = "Aco"
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
		_gash_shader = Shader.new()
		_gash_shader.code = GASH
		_needle = _quad()
		_cone = _shards(26, false)
		_ball = _shards(40, true)
	for k in POOL:
		var node := MeshInstance3D.new()
		var mat := ShaderMaterial.new()
		mat.shader = _shader
		node.mesh = _cone
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-6, -6, -6), Vector3(12, 12, 12))
		node.visible = false
		add_child(node)
		_bursts.append({"node": node, "mat": mat, "t": 99.0, "rush": 0.0})
	for k in 5:
		var node := MeshInstance3D.new()
		var mat := ShaderMaterial.new()
		mat.shader = _gash_shader
		mat.render_priority = 3
		node.mesh = _needle
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-2, -40, -40), Vector3(4, 80, 80))
		node.visible = false
		add_child(node)
		_gashes.append({"node": node, "mat": mat, "t": 9.0, "life": 0.2})

static func ramp(skin: int, shot: Color) -> Array:
	if RAMPS.has(skin):
		return (RAMPS[skin] as Array).map(func(c: String) -> Color: return Color(c))
	return [Color.WHITE, Color.from_hsv(shot.h, 0.38, 1.0), Color.from_hsv(shot.h, 0.80, 1.0), Color.from_hsv(fposmod(shot.h + 0.10, 1.0), 0.85, 0.80)]

static func _quad() -> ArrayMesh:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(-1, -1, 0), Vector3(1, -1, 0), Vector3(1, 1, 0), Vector3(-1, 1, 0)])
	data[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)])
	data[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return out

## O risco do corte, ao comprido de `along`: abre-se num instante e fecha-se.
func gash(at: Vector3, along: Vector3, tones: Array, long: float, life := 0.16, thick := 0.075) -> void:
	var g: Dictionary = _gashes[_next_gash]
	_next_gash = (_next_gash + 1) % _gashes.size()
	along = along.normalized() if along.length() > 0.01 else Vector3.RIGHT
	var up := along.cross(Vector3.UP if absf(along.y) < 0.95 else Vector3.RIGHT).normalized()
	g.node.global_transform = Transform3D(Basis(along * long, up * thick, along.cross(up) * 1.0), at)
	g.node.visible = true
	g.t = 0.0
	g.life = life
	g.mat.set_shader_parameter("k", 0.0)
	g.mat.set_shader_parameter("fora", tones[0])
	g.mat.set_shader_parameter("perto", tones[2])

## As lascas: losangos soltos, cada um com o seu caminho. Num leque estreito para a frente (-Z), ou para todos os lados.
static func _shards(many: int, round_: bool) -> ArrayMesh:
	var dice := RandomNumberGenerator.new()
	dice.seed = 77 if round_ else 41
	var spots := PackedVector3Array()
	var ways := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var tints := PackedColorArray()
	var index := PackedInt32Array()
	for k in many:
		var way := Vector3.FORWARD
		if round_:
			way = Vector3(dice.randfn(), dice.randfn() * 0.8 + 0.25, dice.randfn()).normalized()
		else:
			var open := deg_to_rad(34.0) * sqrt(dice.randf())
			var around := dice.randf() * TAU
			way = Vector3(sin(open) * cos(around), sin(open) * sin(around) * 0.75 + 0.10, -cos(open)).normalized()
		var speed := dice.randf_range(4.0, 15.0) * (0.72 if round_ else 1.0)
		var spin := dice.randf_range(7.0, 17.0) * (1.0 if dice.randf() < 0.5 else -1.0)
		var tint := Color(dice.randf(), dice.randf(), dice.randf(), (k + 0.5) / many)
		for corner in [Vector2(0, 1), Vector2(1, 0), Vector2(0, -1), Vector2(-1, 0)]:
			spots.append(way * 0.01)
			ways.append(way)
			uv.append(corner)
			uv2.append(Vector2(speed, spin))
			tints.append(tint)
		for q in [0, 1, 2, 0, 2, 3]:
			index.append(k * 4 + q)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = spots
	data[Mesh.ARRAY_NORMAL] = ways
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_TEX_UV2] = uv2
	data[Mesh.ARRAY_COLOR] = tints
	data[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return out

func clear() -> void:
	_pop = {}
	for b in _bursts:
		b.t = 99.0
		b.node.visible = false
	for g in _gashes:
		g.t = 9.0
		g.node.visible = false

func tick(dt: float, real: float) -> void:
	# Com o mundo parado, as lascas ainda andam, devagarinho.
	var step := maxf(dt, real * 0.22)
	for b in _bursts:
		if b.t < 0.7:
			b.t += step if b.t >= b.rush else maxf(real * 0.9, dt)
			b.mat.set_shader_parameter("idade", b.t)
			b.node.visible = b.t < 0.62
	for g in _gashes:
		if g.node.visible:
			g.t += maxf(dt, real * 0.45)
			g.mat.set_shader_parameter("k", clampf(g.t / g.life, 0.0, 1.0))
			g.node.visible = g.t < g.life
	if not _pop.is_empty():
		_swell(real)

## `rush`: até aqui rebentam em tempo a sério, mesmo com o mundo devagar.
func burst(at: Vector3, way: Vector3, tones: Array, share: float, size := 1.0, all_round := false, rush := 0.0) -> void:
	var b: Dictionary = _bursts[_next]
	_next = (_next + 1) % _bursts.size()
	b.t = 0.0
	b.rush = rush
	b.node.mesh = _ball if all_round else _cone
	b.node.global_transform = Transform3D(Basis.looking_at(way if way.length() > 0.1 and absf(way.normalized().y) < 0.97 else Vector3.FORWARD, Vector3.UP) * Basis(Vector3.FORWARD, randf() * TAU if all_round else randf_range(-0.5, 0.5)), at)
	b.node.visible = true
	b.mat.set_shader_parameter("idade", 0.0)
	b.mat.set_shader_parameter("quantas", share)
	b.mat.set_shader_parameter("grandes", size)
	for k in 4:
		b.mat.set_shader_parameter(["fora", "perto", "meio", "dentro"][k], tones[k])

## Uma lâmina de `att` acertou em `vic`. A partida já parou o mundo e abanou a câmara.
func punch(att, vic, way: Vector3, big: bool, much := 1.0) -> void:
	var tones := ramp(att.skin, att.shot)
	vic.blaze(0.10 if big else 0.07, tones[1])
	vic.jolt(way * (5.0 if big else 3.2) * much, 3.6 if big else 2.4)
	att.jolt(-way * (6.4 if big else 3.6) * much, 0.0)
	burst(vic.chest() + way * 0.22, way + Vector3(0, 0.12, 0), tones, (1.0 if big else 0.52) * much, 1.30 if big else 1.0)
	# O risco vai para onde a lâmina ia; se ela não ia para lado nenhum (uma cena), atravessado.
	var cut: Vector3 = att.edge_way()
	if cut.length() < 0.1:
		cut = way.cross(Vector3.UP).rotated(way, randf_range(-0.9, 0.9))
	gash(vic.chest() - way * 0.15, cut, tones, 1.9 if big else 1.25, 0.20 if big else 0.13, 0.10 if big else 0.065)
	game.sound.at("zas_forte" if big else "zas", vic.chest(), 1.0 if big else 0.85, randf_range(0.96, 1.05))

# ---- sem vida: incha e rebenta

func pop(vic, way: Vector3, att) -> void:
	_pop = {"who": vic, "way": way, "t": 0.0, "tones": ramp(att.skin, att.shot)}
	vic.blaze(9.0, _pop.tones[1])
	game._stop = 0.36

func _swell(real: float) -> void:
	_pop.t += real
	var vic = _pop.who
	if not is_instance_valid(vic) or game.phase != "ko":
		if is_instance_valid(vic):
			vic.white = 0.0
			vic.swell = 0.0
		_pop = {}
		return
	vic.swell = 0.34 * smoothstep(0.20, 0.32, float(_pop.t))
	if _pop.t < 0.33:
		return
	var gone: Dictionary = _pop
	_pop = {}
	vic.white = 0.0
	vic.swell = 0.0
	vic.draw_body(0.0)
	var at: Vector3 = vic.chest()
	burst(at, gone.way, gone.tones, 1.0, 1.35, true, 0.13)
	burst(at, gone.way + Vector3(0, 0.3, 0), gone.tones, 1.0, 1.15, false, 0.13)
	game.fx.debris(at, [game.tone_of(vic.team), vic.shot, Color("f4f0ff"), game.tone_of(vic.team).darkened(0.25)], 26, 8.5, 0.20, 1.2, gone.way)
	game.fx.star(at, Color("fffdf2"), 3.4, 0.16)
	game.look.ring(at, 0.4, 4.2, 0.10, gone.tones[1], 0.4)
	game.sound.at("estoira", at, 1.0)
	game.sound.here("ko", 0.9)
	game.hud.flash(Color("fffaf0"), 0.55)
	game.slow_motion(0.22, 1.35)
	game.shake(0.9)
	game.eye.pop(8.0)
	game.burst_robot(vic, gone.way)
