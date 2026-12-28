extends Node3D
## O mundo de um personagem: o cenário que o rodeia no hangar e, quando está equipado, no lobby.
##
## O cenário vem do Blender (tools/blender/cenarios.py) já com a luz cozida numa imagem, uma malha por peça que mexe, e
## traz o seu céu, o seu ar e as luzes que iluminam o robô como o sítio o iluminaria. Enquanto ninguém mexe no robô ele
## vive ali: agarra o leme, rega as plantas, acerta o telescópio. Cada sítio tem o seu guião em cenas/<nome>.gd, que
## estende este: `build` monta o que não vem do Blender (chamas, faíscas, hologramas), `live` mexe no que se mexe sozinho e
## `act` é o ciclo do robô, por cima do estar de pé do animador (robot_motion.gd): diz a cada mão onde ir (`grab_*`), para
## onde olhar e quanto o corpo se inclina.
##
## Espaço: o robô está na origem, com os pés em y = 0 e virado para +Z (a câmara).
const Robots = preload("res://scripts/presentation/robots.gd")
const Motion = preload("res://scripts/presentation/robot_motion.gd")
const Clips = preload("res://scripts/presentation/robot_clips.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const SHADER = preload("res://shaders/cenario.gdshader")
const SKY = preload("res://shaders/cenario_ceu.gdshader")
const SEA = preload("res://shaders/cenario_mar.gdshader")
const FLAME = preload("res://shaders/cenario_chama.gdshader")
const DIR := "res://art/cenarios/"
const PcLook = preload("res://scripts/presentation/pc_look.gd")

## O cenário de cada robô de origem (0 a 11: BIT, SALVO, ÓRBITA, BROTO, BIGORNA, ECLIPSE, ROSCA, FAÍSCA, BATIDA, GANCHO,
## HÉLIO, MAGNUS). O BIT DE ELITE e o MAGNUS IMPERADOR estão na equipa do HÉLIO, no templo dele.
const OF := ["garagem", "posto", "lua", "estufa", "forja", "santuario", "oficina", "telhado", "enfermaria", "barco", "templo", "hangar_magnetico"]
const ELITE := {22: "templo", 23: "templo"}
## O néon de cada corrompido, com que o seu sítio se acende às escuras.
const NEON := {12: "8dff3a", 13: "ffcf4a", 14: "b6ff3c", 15: "ff6a2a", 16: "ff2338", 17: "ff8a2a", 18: "7a5cff", 19: "ff4fd0", 20: "35f0d0", 21: "ff6a35"}

## Cada cenário: o céu; o sol e a luz de recorte do robô (de onde vêm, no espaço de cima); o ambiente; de que altura se vê
## (`tilt`); para onde o robô está virado (`yaw`, + = para a direita do ecrã); quanto a câmara recua (`back`).
const SCENES := {
	"garagem": {
		"sky": {"top": "4f93cf", "mid": "ffd3a6", "low": "ffa466", "clouds": 0.8, "cloud_light": "fff0dc", "cloud_dark": "c98a86"},
		"sun": [Vector3(-0.45, 0.60, 0.75), "fff0de", 1.40], "rim": [Vector3(-0.6, 0.35, -0.8), "ffb066", 1.3], "ambient": ["b4b9c6", 0.66],
		"tilt": 0.10, "yaw": 0.12, "back": 1.06},
	"posto": {
		"sky": {"top": "5a82ae", "mid": "d6c4a2", "low": "ffcb8c", "clouds": 0.95, "cloud_light": "ffedd2", "cloud_dark": "94879a"},
		"sun": [Vector3(-0.72, 0.58, 0.52), "ffdfb4", 1.55], "rim": [Vector3(0.6, 0.35, -0.8), "ffb27a", 0.9], "ambient": ["b9b39a", 0.62],
		"tilt": 0.10, "yaw": 0.10, "back": 1.06},
	"lua": {
		"sky": {"top": "02030a", "mid": "050817", "low": "0b1230", "stars": 1.0},
		"sun": [Vector3(-0.72, 0.52, 0.46), "fff4e2", 1.85], "rim": [Vector3(0.75, 0.30, -0.5), "5f9cff", 1.0], "ambient": ["47557c", 0.55],
		"tilt": 0.10, "yaw": 0.08, "back": 1.08},
	"estufa": {
		"sky": {"top": "a4cbe0", "mid": "d5e9dc", "low": "eff7e0", "clouds": 0.5, "cloud_light": "ffffff", "cloud_dark": "b9cfc9"},
		"sun": [Vector3(-0.50, 0.72, 0.55), "fbffe6", 1.45], "rim": [Vector3(0.5, 0.55, -0.8), "c9f0a0", 1.0], "ambient": ["b4cfae", 0.70],
		"tilt": 0.10, "yaw": 0.10, "back": 1.06},
	"forja": {
		"sky": {"top": "0c0a10", "mid": "1a1214", "low": "2a1a14"},
		"sun": [Vector3(-0.30, 0.68, 0.80), "f0ecff", 1.25], "rim": [Vector3(-0.8, 0.20, -0.7), "ff8a3a", 1.9], "ambient": ["7c7688", 0.62],
		"tilt": 0.10, "yaw": 0.0, "back": 1.20},
	"santuario": {
		"sky": {"top": "0a0514", "mid": "4d1f55", "low": "ff8650", "clouds": 0.75, "cloud_light": "a8587c", "cloud_dark": "2a1238", "sun": Vector2(0.0, 0.315), "sun_size": 0.082, "sun_color": "ffd9b4", "eclipse": 1.0},
		"sun": [Vector3(-0.35, 0.62, 0.72), "d8ccff", 1.30], "rim": [Vector3(0.1, 0.5, -0.9), "ff9466", 1.8], "ambient": ["66548a", 0.62],
		"tilt": 0.08, "yaw": 0.06, "back": 1.10},
	"oficina": {
		"sky": {"top": "20302c", "mid": "2a3a34", "low": "3a3428"},
		"sun": [Vector3(-0.50, 0.70, 0.70), "ffe6c0", 1.45], "rim": [Vector3(0.7, 0.5, -0.8), "bfe4ff", 0.8], "ambient": ["aea58f", 0.62],
		"tilt": 0.10, "yaw": 0.14, "back": 1.06},
	"telhado": {
		"sky": {"top": "090d2a", "mid": "262a5e", "low": "5c3a6e", "clouds": 1.0, "cloud_light": "6d6fa8", "cloud_dark": "191c3e"},
		"sun": [Vector3(-0.60, 0.70, 0.62), "bccdff", 1.25], "rim": [Vector3(0.5, 0.4, -0.8), "ff5fae", 1.5], "ambient": ["55609c", 0.66],
		"tilt": 0.08, "yaw": 0.0, "back": 1.08},
	"enfermaria": {
		"sky": {"top": "78b8ea", "mid": "c9e6f7", "low": "f4f8ee", "clouds": 0.6, "cloud_light": "ffffff", "cloud_dark": "c2d4e2"},
		"sun": [Vector3(-0.50, 0.65, 0.70), "fff7ea", 1.30], "rim": [Vector3(-0.6, 0.5, -0.7), "ffffff", 0.9], "ambient": ["d2dcde", 0.78],
		"tilt": 0.10, "yaw": 0.10, "back": 1.06},
	"barco": {
		"sky": {"top": "2f78c4", "mid": "9fcdec", "low": "ffdcae", "sun": Vector2(-0.13, 0.20), "sun_size": 0.0, "clouds": 0.85, "cloud_light": "fff3e2", "cloud_dark": "c39a92"},
		"sun": [Vector3(-0.62, 0.62, 0.62), "ffd9a6", 1.55], "rim": [Vector3(0.7, 0.35, -0.8), "ffc890", 0.9], "ambient": ["a9c4de", 0.62],
		"tilt": 0.10, "yaw": 0.10, "back": 1.08, "sea": {"deep": "0c4a60", "crest": "2f97a0", "level": -1.35}},
	"templo": {
		"sky": {"top": "1f66c8", "mid": "6db4f0", "low": "ffe0ac", "clouds": 0.62, "cloud_light": "ffffff", "cloud_dark": "d8c3b8"},
		"sun": [Vector3(-0.55, 0.62, 0.55), "ffe6b8", 1.60], "rim": [Vector3(0.0, 0.55, -0.85), "ffcf70", 1.8], "ambient": ["c4c6d0", 0.68],
		"tilt": 0.09, "yaw": 0.08, "back": 1.10},
	"hangar_magnetico": {
		"sky": {"top": "0c0f1c", "mid": "161a2c", "low": "1e2238"},
		"sun": [Vector3(-0.40, 0.70, 0.72), "e4e6ff", 1.35], "rim": [Vector3(0.6, 0.5, -0.8), "a06aff", 1.7], "ambient": ["747a98", 0.62],
		"tilt": 0.09, "yaw": 0.0, "back": 1.10},
}

var id := ""
var skin := 0
var spec: Dictionary = {}
var parts: Dictionary = {}          # as peças que mexem, pelo nome
var clock := 0.0
var weight := 0.0                   # quanto o robô está na cena (0 = alguém lhe mexe, ou pediu um movimento)
var act_t := 0.0
var env: Environment
var sky: ShaderMaterial
var mat: ShaderMaterial
var sea: Node3D
var lights: Array = []
var corrupted := false
var tone := Color.WHITE             # o néon do corrompido, para as chamas e os raios dele
var eye := Vector3(0, 1.5, 6)       # de onde se vê, no espaço da cena (os raios viram-se para lá)
var _dot: Texture2D

## O cenário deste robô, ou "" se ainda não há um para ele.
static func of(p_skin: int) -> String:
	var name: String = ELITE.get(p_skin, "")
	if name == "":
		var base: int = Clips.BASE[p_skin] if p_skin < Clips.BASE.size() else Skins.base_of(p_skin)
		name = OF[base] if base >= 0 and base < OF.size() else ""
	return name if SCENES.has(name) and ResourceLoader.exists(DIR + name + ".glb") else ""

## O cenário com o guião dele (cenas/<nome>.gd).
static func make(p_id: String) -> Node3D:
	return load("res://scripts/presentation/cenas/%s.gd" % p_id).new()

# O guião de cada sítio.
func build() -> void:
	pass

func live(_dt: float) -> void:
	pass

func act(_p, _dt: float, _mover, _w: float) -> void:
	pass

## Os ficheiros deste cenário, para quem os quiser ir buscar ao disco antes de fazer falta.
## O néon de um corrompido, pelo robô (o branco se não o é).
static func neon_of(p_skin: int) -> String:
	return String(NEON.get(p_skin, "ffffff"))

static func files(p_id: String) -> Array:
	return [] if p_id == "" else [DIR + p_id + ".glb", DIR + p_id + ".jpg"]

## Monta o cenário. `grade`: o ambiente da arena, de onde vem a cor do jogo (exposição, contraste, brilho).
func setup(p_id: String, p_skin: int, grade: Environment) -> void:
	id = p_id
	skin = p_skin
	name = "Cenario"
	spec = SCENES[id]
	corrupted = NEON.has(skin)
	var neon := Color(String(NEON.get(skin, "ffffff")))
	tone = neon
	mat = ShaderMaterial.new()
	mat.shader = SHADER if corrupted or not preload("res://scripts/presentation/arena_finish.gd").raw else preload("res://shaders/cenario_leve.gdshader")
	if PcLook.on():
		mat.shader = load(PcLook.SCENERY)
	mat.set_shader_parameter("luz", load(DIR + id + ".jpg"))
	mat.set_shader_parameter("corrompido", 1.0 if corrupted else 0.0)
	mat.set_shader_parameter("neon", Vector3(neon.r, neon.g, neon.b))
	var model: Node3D = (load(DIR + id + ".glb") as PackedScene).instantiate()
	add_child(model)
	for node in model.find_children("*", "MeshInstance3D", true, false):
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		PcLook.scenery(node)
		parts[String(node.name)] = node
	_widen()
	_air(grade, neon)
	if spec.has("sea"):
		_water(neon)
	build()

## Num ecrã deitado (a versão para PC), o cenário, feito para um telemóvel ao alto, acabava a meio: de cada lado continua num
## reflexo dele, a partir da borda do seu chão. O barco não: à volta dele é mar.
const EDGE := {"garagem": 4.2, "posto": 6.0, "lua": 4.5, "estufa": 3.0, "forja": 2.1, "santuario": 4.4, "oficina": 2.7, "telhado": 3.1,
	"enfermaria": 2.7, "templo": 2.8, "hangar_magnetico": 3.4}

func _widen() -> void:
	if not PcLook.on() or not EDGE.has(id):
		return
	var edge: float = EDGE[id]
	mat.set_shader_parameter("faixa", Vector2(-edge, edge))
	for side in [-1.0, 1.0]:
		var twin: Node3D = (load(DIR + id + ".glb") as PackedScene).instantiate()
		twin.scale.x = -1.0
		twin.position.x = 2.0 * edge * side
		add_child(twin)
		var paint: ShaderMaterial = mat.duplicate()
		paint.set_shader_parameter("faixa", Vector2(edge, 99.0) if side > 0.0 else Vector2(-99.0, -edge))
		if id == "lua":
			paint.set_shader_parameter("teto", 3.4)
		for node in twin.find_children("*", "MeshInstance3D", true, false):
			if String(node.name) != "fixo":
				node.hide()          # a mota, o doente, o balão… são só um
				continue
			node.material_override = paint
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			PcLook.scenery(node)

func _color(hex: String, neon: Color, amount: float = 0.16) -> Vector3:
	var c := Color(hex)
	if corrupted:
		var g: float = c.get_luminance()
		c = Color(0.05, 0.06, 0.12).lerp(Color(0.16, 0.17, 0.30), g).lerp(neon, amount * g)
	return Vector3(c.r, c.g, c.b)

func _air(grade: Environment, neon: Color) -> void:
	env = grade.duplicate()
	env.background_mode = Environment.BG_CANVAS
	env.background_canvas_max_layer = -1
	env.fog_enabled = false
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(String(spec.ambient[0])).lerp(neon, 0.35 if corrupted else 0.0)
	env.ambient_light_energy = float(spec.ambient[1]) * (0.55 if corrupted else 1.0)
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var s: Dictionary = spec.sky
	sky = ShaderMaterial.new()
	sky.shader = SKY
	sky.set_shader_parameter("ruido", load("res://art/voltara/ruido.png"))
	for key in ["top", "mid", "low", "sun_color", "cloud_light", "cloud_dark"]:
		if s.has(key):
			sky.set_shader_parameter(key, _color(String(s[key]), neon, 0.5 if key == "low" else 0.2))
	for key in ["sun_at", "sun_size", "clouds", "stars", "eclipse"]:
		if s.has(key):
			sky.set_shader_parameter(key, s[key])
	if s.has("sun"):
		sky.set_shader_parameter("sun_at", s.sun)
	for item in [["sun", spec.sun], ["rim", spec.rim]]:
		var lamp := DirectionalLight3D.new()
		lamp.name = item[0]
		lamp.shadow_enabled = false
		lamp.light_color = Color(String(item[1][1])).lerp(neon, (0.25 if item[0] == "sun" else 0.8) if corrupted else 0.0)
		lamp.light_energy = float(item[1][2]) * ((0.50 if item[0] == "sun" else 1.3) if corrupted else 1.0)
		lamp.transform = Transform3D(Basis.looking_at(-(item[1][0] as Vector3).normalized(), Vector3.UP), Vector3.ZERO)
		if PcLook.on():
			if item[0] == "sun":
				PcLook.sun(lamp, 24.0)
			else:
				PcLook.fill(lamp)
		add_child(lamp)
		lights.append(lamp)

## Põe o cenário a mandar no ar e no céu desta janela 3D (o hangar tem a sua; no lobby quem manda é a arena).
func own_window() -> void:
	var air := WorldEnvironment.new()
	air.name = "Air"
	air.environment = env
	add_child(air)
	var layer := CanvasLayer.new()
	layer.name = "SkyLayer"
	layer.layer = -1
	add_child(layer)
	var rect := ColorRect.new()
	rect.name = "Sky"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.material = sky
	layer.add_child(rect)

func _water(neon: Color) -> void:
	var m := ShaderMaterial.new()
	m.shader = SEA
	m.set_shader_parameter("ruido", load("res://art/voltara/ruido.png"))
	m.set_shader_parameter("deep", _color(String(spec.sea.deep), neon, 0.1))
	m.set_shader_parameter("crest", _color(String(spec.sea.crest), neon, 0.9))
	m.set_shader_parameter("air", _color(String(spec.sky.low), neon, 0.5))
	m.set_shader_parameter("glitter", 0.25 if corrupted else 1.0)
	m.set_shader_parameter("sun_side", -0.28)
	var plane := PlaneMesh.new()
	plane.size = Vector2(700, 700)
	var water := MeshInstance3D.new()
	water.mesh = plane
	water.material_override = m
	water.position = Vector3(0, 0, -300)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sea = Node3D.new()          # inclina-se à volta do barco, e não do meio do mar
	sea.position.y = float(spec.sea.level)
	sea.add_child(water)
	add_child(sea)

## A cada imagem. `cam`: quem vê (o horizonte segue-a); `mover`: o animador do robô, ou null; `free`: ninguém lhe mexe.
func animate(dt: float, cam: Camera3D, mover, free: bool) -> void:
	clock += dt
	weight = move_toward(weight, 1.0 if free and mover != null else 0.0, dt * 1.6)
	var tilt := 0.0
	if spec.has("sea"):
		# O barco balança: quem está a bordo vê o horizonte a inclinar-se.
		tilt = sin(clock * 0.62) * 0.022
		sea.rotation = Vector3(0, 0, tilt)
	if cam != null and cam.is_inside_tree():
		eye = to_local(cam.global_position)
		var screen: Vector2 = cam.get_viewport().get_visible_rect().size
		var far: Vector3 = cam.global_position + Vector3(-cam.global_basis.z.x, 0, -cam.global_basis.z.z).normalized() * 1000.0
		sky.set_shader_parameter("horizon", cam.unproject_position(far).y / maxf(screen.y, 1.0))
		sky.set_shader_parameter("aspect", screen.x / maxf(screen.y, 1.0))
		sky.set_shader_parameter("roll", tilt)
	mat.set_shader_parameter("pulso", 1.0 + 0.10 * sin(clock * 7.3) * sin(clock * 3.1) + (0.18 * signf(sin(clock * 23.0)) * float(fmod(clock, 5.0) < 0.35) if corrupted else 0.0))
	live(dt)
	if mover != null:
		act_t += dt
		mover.stage = _stage if weight > 0.001 else Callable()

## Enquanto o robô se transforma (metamorfose.gd) o mundo dele escurece, para a luz ser só dele: 0 é como sempre.
func dim(much: float) -> void:
	for paint in [mat, sky]:
		if paint != null:
			paint.set_shader_parameter("ganho", pow(1.0 - 0.9 * much, 2.2))

func _stage(p, dt: float, mover) -> void:
	act(p, dt, mover, _ease(weight))

static func _ease(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)

## Um instante de um ciclo: 0 fora de [a, b], a subir e a descer em `soft` segundos.
static func span(t: float, a: float, b: float, soft: float = 0.5) -> float:
	return smoothstep(a, a + soft, t) * (1.0 - smoothstep(b - soft, b, t))

## Um gesto não agarra nada: se o braço é curto, a mão fica perto e está bem (0,94: _reach não conta o que lhe falta).
const GESTURE := 0.94

## A mão direita à testa, a fazer pala.
func brow(mover, w: float) -> void:
	if w <= 0.001 or mover._head == null:
		return
	var box: float = mover._tall * 0.075
	mover.grab_r = mover._head.global_transform * Vector3(box * 1.25, box * 2.3, -box * 1.7)
	mover.grab_r_w = minf(w, GESTURE)

func spot(part: String, local: Vector3) -> Vector3:
	return (parts[part] as Node3D).global_transform * local

## Um ponto da cena, no mundo.
func at(where: Vector3) -> Vector3:
	return global_transform * where

## Um valor que segue instantes: [[t, valor], ...], com as passagens suaves.
static func keyed(track: Array, t: float) -> Variant:
	if t <= float(track[0][0]):
		return track[0][1]
	for i in range(1, track.size()):
		if t < float(track[i][0]):
			var from: Array = track[i - 1]
			return lerp(from[1], track[i][1], smoothstep(float(from[0]), float(track[i][0]), t))
	return track[-1][1]

# ------------------------------------------------------------------------------------------------------
# O que não vem do Blender: chamas, faíscas, raios e luzes
# ------------------------------------------------------------------------------------------------------
## A cor de um efeito: a sua, ou o néon de quem está corrompido.
func fx_color(hex: String) -> Color:
	return tone if corrupted else Color(hex)

func glow(color: Color, add: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if add else BaseMaterial3D.BLEND_MODE_MIX
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.vertex_color_use_as_albedo = true
	m.albedo_color = color
	return m

func thing(mesh: Mesh, material: Material, where: Vector3 = Vector3.ZERO, parent: Node3D = null) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = where
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent != null else self).add_child(node)
	return node

func soft_dot() -> Texture2D:
	if _dot == null:
		var ramp := Gradient.new()
		ramp.set_color(0, Color.WHITE)
		ramp.set_color(1, Color(1, 1, 1, 0))
		ramp.add_point(0.35, Color(1, 1, 1, 0.75))
		var image := GradientTexture2D.new()
		image.gradient = ramp
		image.fill = GradientTexture2D.FILL_RADIAL
		image.fill_from = Vector2(0.5, 0.5)
		image.fill_to = Vector2(1.0, 0.5)
		image.width = 64
		image.height = 64
		_dot = image
	return _dot

## Pontos soltos: gotas, faíscas, pó, poeira de luz. `area` = meios lados de onde nascem; `speed` em metros por segundo.
func grains(where: Vector3, amount: int, life: float, area: Vector3, color: Color, size: float, way: Vector3, speed: float, pull: float = 0.0, add: bool = true, spread: float = 25.0) -> CPUParticles3D:
	var node := CPUParticles3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * size
	var m := glow(color, add)
	m.albedo_texture = soft_dot()
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true          # as que ainda não nasceram têm tamanho zero: sem isto viam-se, pretas
	quad.material = m
	node.mesh = quad
	node.amount = amount
	node.lifetime = life
	node.randomness = 0.6
	node.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	node.emission_box_extents = area
	node.direction = way
	node.spread = spread
	node.initial_velocity_min = speed * 0.6
	node.initial_velocity_max = speed * 1.3
	node.gravity = Vector3(0, -pull, 0)
	node.scale_amount_min = 0.5
	node.scale_amount_max = 1.2
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0))
	fade.set_color(1, Color(1, 1, 1, 0))
	fade.add_point(0.15, Color.WHITE)
	fade.add_point(0.6, Color.WHITE)
	node.color_ramp = fade
	node.position = where
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

## Uma chama virada para a câmara; `size` = largura e altura, a base em `where`.
func flame(where: Vector3, size: Vector2, low: String, high: String, seed: float = 0.0) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = FLAME
	m.set_shader_parameter("ruido", load("res://art/voltara/ruido.png"))
	var a: Color = fx_color(low)
	var b: Color = a.lerp(Color.WHITE, 0.55) if corrupted else Color(high)
	m.set_shader_parameter("fora", Vector3(a.r, a.g, a.b))
	m.set_shader_parameter("dentro", Vector3(b.r, b.g, b.b))
	m.set_shader_parameter("semente", seed)
	var quad := QuadMesh.new()
	quad.size = size
	quad.center_offset = Vector3(0, size.y * 0.5, 0)
	return thing(quad, m, where)

## Um raio de `a` a `b` (no espaço da cena), somado à malha `im`: desvios grandes ao longe e cada vez mais pequenos ao perto.
func bolt(im: ImmediateMesh, a: Vector3, b: Vector3, width: float, jag: float) -> void:
	var line: Vector3 = b - a
	var long: float = line.length()
	if long < 0.01:
		return
	var path := PackedVector3Array([a, b])
	var loose: float = long * jag * 2.0
	for turn in (5 if long > 0.8 else 4):
		var finer := PackedVector3Array()
		for i in path.size() - 1:
			finer.append(path[i])
			finer.append((path[i] + path[i + 1]) * 0.5 + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * loose)
		finer.append(b)
		path = finer
		loose *= 0.52
	var n: int = path.size() - 1
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n + 1:
		var t: float = float(i) / float(n)
		var way: Vector3 = path[mini(i + 1, n)] - path[maxi(i - 1, 0)]
		var side: Vector3 = way.cross(eye - path[i]).normalized() * width * (1.0 - 0.45 * t)
		im.surface_set_color(Color(1, 1, 1, 1.0 - 0.35 * t))
		im.surface_add_vertex(path[i] - side)
		im.surface_set_color(Color(1, 1, 1, 1.0 - 0.35 * t))
		im.surface_add_vertex(path[i] + side)
	im.surface_end()

## Um cabo pendurado de `a` a `b`.
func cable(im: ImmediateMesh, a: Vector3, b: Vector3, width: float, sag: float) -> void:
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 17:
		var t: float = i / 16.0
		var q: Vector3 = a.lerp(b, t) - Vector3(0, sag * sin(PI * t), 0)
		var side: Vector3 = (b - a).cross(eye - q).normalized() * width
		im.surface_add_vertex(q - side)
		im.surface_add_vertex(q + side)
	im.surface_end()

## Uma luz pequena que só se vê no robô (o cenário já tem a sua): o clarão da forja, o de um raio.
func spark_light(where: Vector3, color: Color, far: float) -> OmniLight3D:
	var lamp := OmniLight3D.new()
	lamp.light_color = color
	lamp.light_energy = 0.0
	lamp.omni_range = far
	lamp.shadow_enabled = false
	lamp.position = where
	add_child(lamp)
	return lamp
