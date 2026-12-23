extends "res://scripts/presentation/cenario.gd"
## ROSCA na oficina: dá à manivela e a máquina das rodas dentadas anda; pára, coça a cabeça e lá tem uma ideia.

var spin := 0.0
var speed := 0.0
var sparks: CPUParticles3D
var lit := 0.0

func build() -> void:
	sparks = grains(Vector3(0.05, 2.02, -3.10), 14, 0.55, Vector3(0.02, 0.02, 0.02), fx_color("ffd27a"), 0.020, Vector3(0.3, 1, 0.8), 1.3, 5.0, true, 50.0)
	sparks.emitting = false
	grains(Vector3(0, 1.4, -0.3), 20, 7.0, Vector3(0.9, 0.9, 1.2), Color(fx_color("ffe6b8"), 0.40), 0.011, Vector3(0.3, 1, 0), 0.05, 0.0, true, 60.0)

func live(dt: float) -> void:
	if weight <= 0.001:
		speed = move_toward(speed, 0.0, dt * 1.6)
	spin += speed * dt
	parts.manivela.rotation.z = -spin
	parts.roda_a.rotation.z = -spin * 0.42
	parts.roda_b.rotation.z = spin * 0.42 * 24.0 / 16.0
	parts.roda_c.rotation.z = -spin * 0.42 * 24.0 / 20.0
	parts.ponteiro.rotation.z = lerpf(1.7, -1.5, clampf(speed / 5.2, 0.0, 1.0)) + 0.10 * sin(clock * 21.0) * clampf(speed / 5.2, 0.0, 1.0)
	parts.candeeiro.rotation = Vector3(0.03 * sin(clock * 1.1), 0, 0.045 * sin(clock * 1.5) + 0.012 * sin(clock * 17.0) * clampf(speed / 5.2, 0.0, 1.0))
	sparks.emitting = speed > 4.2

func act(p, dt: float, mover, w: float) -> void:
	var t: float = fmod(act_t, 14.0)
	var work: float = span(t, 0.3, 7.6, 0.9)
	speed = move_toward(speed, 5.2 * smoothstep(0.45, 1.0, work) * w, dt * 3.2)
	# A mão esquerda na pega, às voltas com ela; o corpo todo ajuda.
	var a: float = -spin
	mover.grab_l = at(parts.manivela.position + Vector3(0.15 * cos(a), 0.15 * sin(a), 0.115))
	mover.grab_l_w = work * w
	var push: float = work * w * clampf(speed / 3.0, 0.0, 1.0)
	p.chest = p.chest.lerp(Vector3(-0.10 + 0.05 * sin(a), 0.26 + 0.07 * cos(a), -0.05 + 0.04 * cos(a)), work * w)
	p.at.x -= 0.05 * push * cos(a) + 0.03 * work * w
	p.at.y += 0.022 * push * sin(a)
	p.hips.y += 0.12 * work * w
	mover.gaze = at(parts.manivela.position) if fmod(t, 4.0) < 2.4 else at(Vector3(0.1, 2.0, -3.2))
	mover.gaze_w = 0.65 * work * w
	# Pára e coça a cabeça...
	var think: float = span(t, 8.0, 10.6, 0.5) * w
	if think > 0.0:
		var box: float = mover._tall * 0.075
		mover.grab_r = mover._head.global_transform * Vector3(box * 1.35, box * (2.9 + 0.35 * sin(t * 13.0)), -box * 0.3)
		mover.grab_r_w = minf(think, GESTURE)
		p.head = p.head.lerp(Vector3(-0.16, 0.10, 0.20), think)
		p.chest = p.chest.lerp(Vector3(-0.08, 0.0, 0.06), think)
	# ... e o dedo no ar: já sei!
	var idea: float = span(t, 10.8, 13.3, 0.28) * w
	if idea > 0.0:
		mover.grab_r = mover.arm_point(1, global_basis * Vector3(-0.35, 1.0, 0.35), 0.92 + 0.03 * sin(t * 9.0))
		mover.grab_r_w = idea
		p.head = p.head.lerp(Vector3(0.16, 0.0, -0.08), idea)
		p.chest = p.chest.lerp(Vector3(0.08, -0.10, -0.05), idea)
		p.at.y += 0.03 * idea
	mat.set_shader_parameter("ganho", 1.0 + 0.10 * idea)
