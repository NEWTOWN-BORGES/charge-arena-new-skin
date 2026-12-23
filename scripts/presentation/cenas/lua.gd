extends "res://scripts/presentation/cenario.gd"
## ÓRBITA na Lua: acerta o telescópio, espreita, aponta para a Terra e dá um salto de gravidade fraca.

const EARTH := Vector3(0.98, 4.35, -14.0)
var pitch := 0.42
var yaw := -0.10
var dust: CPUParticles3D
var landed := -1.0

func build() -> void:
	grains(Vector3(0, 1.0, 0.2), 20, 9.0, Vector3(1.0, 1.0, 0.8), Color(fx_color("cfe2ff"), 0.45), 0.010, Vector3(0.4, 1, 0), 0.035, 0.0, true, 70.0)
	dust = grains(Vector3(0, 0.03, 0.05), 20, 2.2, Vector3(0.22, 0.01, 0.16), Color(0.72, 0.74, 0.80, 0.34), 0.13, Vector3(0, 1, 0), 0.26, 0.10, false, 88.0)
	dust.one_shot = true
	dust.emitting = false

func live(dt: float) -> void:
	parts.antena.rotation.y = 0.9 * sin(clock * 0.31) + 0.25 * sin(clock * 0.83)
	if weight <= 0.001:
		pitch = lerpf(pitch, 0.42, minf(dt * 2.0, 1.0))
		yaw = lerpf(yaw, -0.10, minf(dt * 2.0, 1.0))
	parts.telescopio.transform = Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch), parts.telescopio.position)

func act(p, dt: float, mover, w: float) -> void:
	var t: float = fmod(act_t, 15.0)
	# Acerta o tubo aos poucos, com a mão esquerda no botão de focar, e chega-se à ocular.
	var tune: float = span(t, 0.4, 7.4, 0.9) * w
	var aim: float = 0.42 + 0.13 * sin(t * 0.8) + 0.03 * sin(t * 2.7)
	pitch = lerpf(pitch, lerpf(0.42, aim, tune), minf(dt * 4.0, 1.0))
	yaw = lerpf(yaw, lerpf(-0.10, -0.10 + 0.16 * sin(t * 0.55), tune), minf(dt * 4.0, 1.0))
	mover.grab_l = spot("telescopio", Vector3(-0.062, -0.012, 0.21))
	mover.grab_l_w = tune
	var peer: float = span(t, 2.0, 6.6, 0.8) * w
	p.hips = p.hips.lerp(Vector3(-0.06, 0.20, -0.05), peer)
	p.chest = p.chest.lerp(Vector3(-0.30, 0.34, -0.16), peer)
	p.at += Vector3(-0.07, -0.05, 0.02) * peer
	mover.gaze = spot("telescopio", Vector3(0, 0, 0.30))
	mover.gaze_w = 0.85 * peer
	# Lá está ela: aponta para a Terra.
	var show: float = span(t, 7.6, 10.4, 0.5) * w
	if show > 0.0:
		mover.grab_l = mover.arm_point(0, global_basis * Vector3(0.35, 0.95, 0.25), 0.94).lerp(mover.grab_l, tune)
		mover.grab_l_w = maxf(show, tune)
		p.head = p.head.lerp(Vector3(0.24, 0.50, 0.06), show)
		p.chest = p.chest.lerp(Vector3(0.12, 0.22, 0.06), show)
	# E o salto, devagarinho: sobe, pára no ar e desce como uma pena.
	var k: float = clampf((t - 10.8) / 3.1, 0.0, 1.0)
	var crouch: float = (span(t, 10.35, 11.0, 0.25) + span(t, 13.75, 14.5, 0.25)) * w
	var up: float = 4.0 * k * (1.0 - k) * w
	p.at.y += 0.42 * up - 0.13 * crouch
	p.foot_l.y += 0.42 * up
	p.foot_r.y += 0.36 * up
	p.foot_l.z -= 0.16 * up
	p.foot_r.z += 0.12 * up
	p.sole_l.x -= 0.40 * up
	p.sole_r.x -= 0.55 * up
	p.chest = p.chest.lerp(Vector3(-0.06, 0.10 * sin(t * 1.4), 0.12 * sin(t * 1.1)), up)
	p.arm_l = p.arm_l.lerp(Vector3(0.55 + 0.2 * sin(t * 1.7), 0.1, 1.05), up)
	p.arm_r = p.arm_r.lerp(Vector3(0.55 - 0.2 * sin(t * 1.7), 0.1, 1.05), up)
	p.head = p.head.lerp(Vector3(0.16, 0.0, 0.0), up)
	if k >= 1.0 and landed != floorf(act_t / 15.0) and w > 0.5:
		landed = floorf(act_t / 15.0)
		dust.restart()
