extends "res://scripts/presentation/cenario.gd"
## BATIDA na enfermaria: faz festas ao robozinho doente, confere-lhe o coração no monitor com a ficha e diz-lhe adeus.

const BEAT = preload("res://shaders/cenario_ecg.gdshader")
var screen: ShaderMaterial
var hearts: Array = []
var joy := 0.0            # quão contente está o doente
var bye := 0.0
var rate := 1.0
var beat_clock := 0.0
var rest_body := Vector3.ZERO
var rest_head := Vector3.ZERO

func build() -> void:
	screen = ShaderMaterial.new()
	screen.shader = BEAT
	var c: Color = fx_color("5affc0")
	screen.set_shader_parameter("cor", Vector3(c.r, c.g, c.b))
	var quad := QuadMesh.new()
	quad.size = Vector2(0.375, 0.265)
	thing(quad, screen, Vector3(0.5515, 1.312, -0.3470)).rotation.y = -0.16
	rest_body = parts.doente.position
	rest_head = parts.doente_cabeca.position
	var shape: ArrayMesh = _heart()
	for k in 4:
		hearts.append(thing(shape, glow(Color(fx_color("ff6f8e"), 0.95), false)))
	grains(Vector3(0, 1.2, -0.4), 16, 8.0, Vector3(0.9, 0.9, 0.9), Color(1, 1, 1, 0.35), 0.010, Vector3(0.3, 1, 0), 0.04, 0.0, true, 60.0)

static func _heart() -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_color(Color.WHITE)
	var rim := func(k: int) -> Vector3:
		var a: float = TAU * k / 28.0
		return Vector3(16.0 * pow(sin(a), 3.0), 13.0 * cos(a) - 5.0 * cos(2.0 * a) - 2.0 * cos(3.0 * a) - cos(4.0 * a), 0) * 0.0026
	for k in 28:
		for q in [Vector3.ZERO, rim.call(k), rim.call(k + 1)]:
			tool.add_vertex(q)
	return tool.commit()

func live(dt: float) -> void:
	if weight <= 0.001:
		joy = move_toward(joy, 0.0, dt * 0.5)
		bye = move_toward(bye, 0.0, dt)
	rate = lerpf(rate, 1.0 + 0.55 * joy, minf(dt * 1.5, 1.0))
	beat_clock += dt * rate
	screen.set_shader_parameter("relogio", beat_clock)
	parts.balao.rotation = Vector3(0.03 * sin(clock * 0.9), 0, 0.055 * sin(clock * 0.7) + 0.02 * sin(clock * 1.9))
	# O doente balança as pernas de contente e segue-a com os olhos.
	var hop: float = absf(sin(clock * 6.5)) * joy * 0.022
	parts.doente.position = rest_body + Vector3(0, hop, 0)
	parts.doente.rotation = Vector3(0, 0.30, 0.06 * sin(clock * 6.5) * joy)
	parts.doente_cabeca.position = rest_head + Vector3(0.012 * sin(clock * 6.5) * joy, hop, 0)
	parts.doente_cabeca.rotation = Vector3(-0.10 - 0.12 * joy, 0.42 + 0.10 * sin(clock * 0.8), (0.16 * sin(clock * 3.0) + 0.05) * maxf(joy, bye) + 0.05 * sin(clock * 0.6))
	for k in hearts.size():
		var u: float = fposmod(clock * 0.55 + k / float(hearts.size()), 1.0)
		var node: Node3D = hearts[k]
		node.visible = joy > 0.15
		node.position = rest_head + Vector3(0.05 * sin(clock * 2.0 + k * 2.4) - 0.02, 0.26 + 0.55 * u, 0.10)
		node.scale = Vector3.ONE * maxf(sin(PI * u), 0.01) * clampf(joy * 1.4, 0.0, 1.0)

func act(p, dt: float, mover, w: float) -> void:
	var t: float = fmod(act_t, 14.0)
	# As festas na cabeça, com a mão direita.
	var pat: float = span(t, 0.6, 5.2, 0.8) * w
	joy = move_toward(joy, float(t > 1.4 and t < 6.4) * w, dt * 0.9)
	if pat > 0.0:
		mover.grab_r = at(parts.doente_cabeca.position + Vector3(0.015 + 0.030 * sin(t * 5.0), 0.255 + 0.020 * absf(cos(t * 5.0)), 0.02))
		mover.grab_r_w = pat
		p.hips = p.hips.lerp(Vector3(-0.05, -0.16, 0.0), pat)
		p.chest = p.chest.lerp(Vector3(-0.20, -0.42, 0.10), pat)
		mover.gaze = at(parts.doente_cabeca.position + Vector3(0, 0.12, 0.1))
		mover.gaze_w = 0.9 * pat
		p.head.z += 0.14 * pat
	# O monitor: olha para o traço e aponta na ficha, que leva na mão esquerda.
	var check: float = span(t, 5.8, 10.0, 0.7) * w
	if check > 0.0:
		var board := Vector3(0.20, 1.10, 0.33)
		mover.grab_l = at(board)
		mover.grab_l_w = check
		mover.grab_r = at(board + Vector3(-0.10 + 0.03 * sin(t * 11.0), 0.03 + 0.012 * sin(t * 17.0), 0.05))
		mover.grab_r_w = check * smoothstep(7.4, 8.0, t)
		p.hips = p.hips.lerp(Vector3(0.0, 0.10, 0.0), check)
		p.chest = p.chest.lerp(Vector3(-0.04, 0.22, -0.03), check)
		mover.gaze = at(Vector3(0.55, 1.31, -0.35)) if t < 7.6 else at(board + Vector3(0, 0.05, 0.15))
		mover.gaze_w = 0.9 * check
	# E o adeus.
	bye = span(t, 10.5, 13.3, 0.45) * w
	if bye > 0.0:
		mover.grab_r = mover.arm_point(1, global_basis * Vector3(-0.62 + 0.24 * sin(t * 8.0), 0.62, 0.62), 0.80)
		mover.grab_r_w = bye
		p.head = p.head.lerp(Vector3(0.02, -0.10, -0.16), bye)
		p.at.x -= 0.03 * bye
