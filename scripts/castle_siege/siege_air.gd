extends Node3D
## O ar e os sons de cada mapa do Castle Siege, à volta de quem joga (para se sentir lá dentro):
## partículas que acompanham a câmara — pó no ARENA, pólen e folhas a cair na FLORESTA, rajadas
## de vento e pétalas nas ILHAS, poeira cósmica a cintilar no ESPAÇO (a SUBMARINA já tem a neve
## marinha, siege_sea_life.gd) — e sons presos a sítios do mapa, que se ouvem mais perto ou mais
## longe conforme se anda: o rio na FLORESTA, o vento nas beiras das ILHAS, o sonar no centro da
## SUBMARINA e os motores das naves-mãe no ESPAÇO. Nos telemóveis fracos, metade das partículas.

## Cada nuvem de partículas: quantas, quanto vivem, a caixa à volta da câmara (e a que altura
## por cima dela), a cor (ou várias, ao acaso), o tamanho (e o comprimento, para os riscos do
## vento), a gravidade, a velocidade, a direção, o espalhamento e o rodopio (folhas e pétalas).
const AIR := {
	"arena": [
		{"name": "Po", "amount": 50, "life": 8.0, "box": Vector3(12, 4, 12), "lift": 0.0, "color": Color(1.0, 0.96, 0.85, 0.35), "size": 0.12, "tex": "light_01.png",
			"gravity": Vector3(0, 0.02, 0), "speed": Vector2(0.05, 0.2), "dir": Vector3(1, 0.3, 0.2), "spread": 180.0}],
	"floresta": [
		{"name": "Polen", "amount": 90, "life": 8.0, "box": Vector3(14, 5, 14), "lift": 0.5, "color": Color(1.0, 0.94, 0.6, 0.7), "size": 0.18, "tex": "light_01.png",
			"gravity": Vector3(0, -0.01, 0), "speed": Vector2(0.1, 0.3), "dir": Vector3(1, 0.2, 0.3), "spread": 60.0},
		{"name": "Folhas", "amount": 24, "life": 9.0, "box": Vector3(16, 1, 16), "lift": 7.0, "colors": [Color("7fbf4a"), Color("e8a03a"), Color("c9d653")], "size": 0.28,
			"gravity": Vector3(0, -0.35, 0), "speed": Vector2(0.4, 0.9), "dir": Vector3(1, 0, 0.4), "spread": 30.0, "spin": 120.0}],
	"ilhas": [
		{"name": "Vento", "amount": 18, "life": 2.5, "box": Vector3(18, 6, 18), "lift": 1.0, "color": Color(1, 1, 1, 0.3), "size": 0.05, "stretch": 30.0,
			"gravity": Vector3.ZERO, "speed": Vector2(6.0, 10.0), "dir": Vector3(1, 0, 0.3), "spread": 8.0},
		{"name": "Petalas", "amount": 30, "life": 9.0, "box": Vector3(16, 2, 16), "lift": 6.0, "colors": [Color("ffc2d9"), Color("ffffff"), Color("ffe08a")], "size": 0.12,
			"gravity": Vector3(0, -0.25, 0), "speed": Vector2(0.6, 1.2), "dir": Vector3(1, 0, 0.3), "spread": 25.0, "spin": 180.0}],
	"espaco": [
		{"name": "PoeiraCosmica", "amount": 90, "life": 6.0, "box": Vector3(14, 6, 14), "lift": 0.0, "color": Color(0.8, 0.95, 1.0, 0.85), "size": 0.16, "tex": "star_06.png",
			"gravity": Vector3.ZERO, "speed": Vector2(0.02, 0.12), "dir": Vector3(0, 1, 0), "spread": 180.0, "twinkle": true}],
}
## Os sons presos a sítios: o ficheiro (mono), o volume, a distância a que se ouve por inteiro e
## a que deixa de se ouvir, e onde ficam.
const SOUNDS := {
	"floresta": {"file": "pt_rio", "db": -4.0, "unit": 5.0, "far": 38.0, "at": [Vector3(0, 0, -28), Vector3(0, 0, -9), Vector3(0, 0, 9), Vector3(0, 0, 28)]},
	"ilhas": {"file": "pt_vento", "db": -8.0, "unit": 9.0, "far": 45.0,
		"at": [Vector3(-42, 2, -38), Vector3(42, 2, -38), Vector3(-42, 2, 38), Vector3(42, 2, 38), Vector3(0, 6, -42), Vector3(0, 2, 42)]},
	"submarina": {"file": "pt_sonar", "db": -6.0, "unit": 8.0, "far": 50.0, "at": [Vector3(0, 2, 0)]},
	"espaco": {"path": "res://audio/sfx/kenney/spaceEngineLow_000.ogg", "db": -1.0, "unit": 12.0, "far": 80.0, "at": [Vector3(-88.5, -3.4, 0), Vector3(88.5, -3.4, 0)]},
}
const DIR := "res://audio/sfx/siege/"
const KENNEY := "res://art/castle_siege/kenney/"

var view
var emitters: Array = []   # [partículas, altura por cima da câmara]
var _last := Vector3.INF   # onde estava a câmara (um salto grande — nascer, renascer — recomeça o ar)

func setup(v, map_id: String, weak: bool) -> void:
	view = v
	for spec in AIR.get(map_id, []):
		var e := _emitter(spec, weak)
		add_child(e)
		emitters.append([e, float(spec.get("lift", 0.0))])
	var snd: Dictionary = SOUNDS.get(map_id, {})
	var path: String = String(snd.get("path", DIR + String(snd.get("file", "")) + ".wav"))
	if snd.is_empty() or not ResourceLoader.exists(path):
		return
	var stream := looped(path)
	for k in snd.at.size():
		var p := AudioStreamPlayer3D.new()
		p.name = "Som%d" % k
		p.stream = stream
		p.volume_db = float(snd.db)
		p.unit_size = float(snd.unit)
		p.max_distance = float(snd.far)
		p.position = snd.at[k]
		p.autoplay = true
		add_child(p)

## Um som em ciclo (como o som de fundo do mapa): um WAV nosso ou um OGG do Kenney.
static func looped(path: String) -> AudioStream:
	var src = load(path)
	if src is AudioStreamOggVorbis:
		# Cópia funda (com os pacotes): um som em ciclo ainda a tocar quando o jogo fecha não
		# deixa o ficheiro importado preso.
		var ogg := (src as AudioStreamOggVorbis).duplicate(true) as AudioStreamOggVorbis
		ogg.loop = true
		return ogg
	var stream := (src as AudioStreamWAV).duplicate() as AudioStreamWAV
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_begin = 0
	stream.loop_end = int(stream.get_length() * stream.mix_rate)
	return stream

func _emitter(spec: Dictionary, weak: bool) -> CPUParticles3D:
	var e := CPUParticles3D.new()
	e.name = String(spec.name)
	e.amount = maxi(4, int(spec.amount) / (2 if weak else 1))
	e.lifetime = float(spec.life)
	e.preprocess = float(spec.life)
	e.local_coords = false
	e.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	e.emission_box_extents = spec.box
	e.direction = spec.dir
	e.spread = float(spec.spread)
	e.gravity = spec.gravity
	e.initial_velocity_min = float(spec.speed.x)
	e.initial_velocity_max = float(spec.speed.y)
	if spec.has("spin"):
		e.angle_min = 0.0
		e.angle_max = 360.0
		e.angular_velocity_min = -float(spec.spin)
		e.angular_velocity_max = float(spec.spin)
	if spec.has("colors"):
		var pick := Gradient.new()
		pick.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT
		var colors: Array = spec.colors
		pick.offsets = PackedFloat32Array(range(colors.size()).map(func(i): return float(i) / colors.size()))
		pick.colors = PackedColorArray(colors)
		e.color_initial_ramp = pick
	else:
		e.color = spec.color
	# Aparecem e desaparecem devagar (a poeira cósmica cintila).
	var fade := Gradient.new()
	if bool(spec.get("twinkle", false)):
		fade.offsets = PackedFloat32Array([0.0, 0.2, 0.4, 0.6, 0.8, 1.0])
		fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.25), Color(1, 1, 1, 1), Color(1, 1, 1, 0.3), Color(1, 1, 1, 0)])
	else:
		fade.offsets = PackedFloat32Array([0.0, 0.15, 0.8, 1.0])
		fade.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
	e.color_ramp = fade
	var mesh := QuadMesh.new()
	mesh.size = Vector2(float(spec.size) * float(spec.get("stretch", 1.0)), float(spec.size))
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color.WHITE
	if spec.has("tex") and ResourceLoader.exists(KENNEY + String(spec.tex)):
		mat.albedo_texture = load(KENNEY + String(spec.tex))   # Particle Pack do Kenney (CC0)
	mesh.material = mat
	e.mesh = mesh
	return e

func _process(_dt: float) -> void:
	var player = view.get("player") if view != null else null
	if player == null or player.camera == null:
		return
	var at: Vector3 = player.camera.global_position
	var jump: bool = _last == Vector3.INF or at.distance_to(_last) > 20.0
	_last = at
	for e in emitters:
		var p := e[0] as CPUParticles3D
		p.global_position = at + Vector3(0, float(e[1]), 0)
		if jump:
			p.restart()   # já cheio à volta de onde se está (o "preprocess"), não a encher devagar
