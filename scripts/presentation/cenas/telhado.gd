extends "res://scripts/presentation/cenario.gd"
## FAÍSCA no telhado, com a trovoada: chama um raio com a mão, fica carregado e descarrega-o aos murros no ar.

const COILS := [Vector3(-0.80, 1.79, -0.98), Vector3(0.80, 1.79, -0.98)]
const ROD := Vector3(0, 3.28, -2.75)
var arcs := ImmediateMesh.new()
var strike := ImmediateMesh.new()
var lamp: OmniLight3D
var tick := 0.0
var spark := 0.0          # as bobinas a descarregar
var flash := 0.0
var charge := 0.0
var struck := -1.0
var hand := Vector3(0.3, 1.0, 0.2)
var other := Vector3(-0.3, 1.0, 0.2)
var next := 1.5

func build() -> void:
	thing(arcs, glow(fx_color("9fe4ff")))
	thing(strike, glow(fx_color("d6f4ff")))
	lamp = spark_light(Vector3(0, 2.0, 0.9), fx_color("a8dcff"), 4.5)
	# A chuva miúda, a cair de lado.
	var rain: CPUParticles3D = grains(Vector3(0.3, 3.4, 0.2), 70, 0.62, Vector3(1.6, 0.2, 2.2), Color(0.62, 0.74, 1.0, 0.34), 1.0, Vector3(-0.12, -1, 0), 6.2, 3.0, true, 2.0)
	(rain.mesh as QuadMesh).size = Vector2(0.006, 0.17)
	((rain.mesh as QuadMesh).material as StandardMaterial3D).albedo_texture = null

func live(dt: float) -> void:
	if weight <= 0.001:
		charge = move_toward(charge, 0.0, dt * 1.5)
	next -= dt
	if next <= 0.0:
		next = randf_range(1.6, 3.6)
		spark = 1.0
		if randf() < 0.4:
			flash = maxf(flash, randf_range(0.3, 0.6))          # um relâmpago lá longe
	spark = move_toward(spark, 0.0, dt * 1.5)
	flash = move_toward(flash, 0.0, dt * (1.6 if flash > 0.4 else 1.0))
	var blink: float = flash * (0.72 + 0.28 * sin(clock * 53.0))
	sky.set_shader_parameter("clarao", blink)
	mat.set_shader_parameter("ganho", 1.0 + 0.75 * blink)
	mat.set_shader_parameter("pulso", 1.0 + 0.8 * spark + 0.6 * charge)
	lamp.light_energy = 4.0 * blink + 1.1 * charge * (0.7 + 0.3 * sin(clock * 29.0))
	tick -= dt
	if tick > 0.0:
		return
	tick = 0.045
	arcs.clear_surfaces()
	if spark > 0.05:
		bolt(arcs, COILS[0], COILS[1], 0.010 * spark + 0.003, 0.10)
		bolt(arcs, COILS[randi() % 2], ROD, 0.007 * spark + 0.002, 0.10)
	if charge > 0.05:
		for k in 3:          # o corpo a crepitar, de mão a mão e para o chão
			var from: Vector3 = hand if k % 2 == 0 else other
			bolt(arcs, from, from + Vector3(randf_range(-0.22, 0.22), randf_range(-0.30, 0.20), randf_range(0.0, 0.2)), 0.006 * charge + 0.001, 0.20)
		bolt(arcs, hand, COILS[1], 0.006 * charge, 0.12)
		bolt(arcs, other, COILS[0], 0.006 * charge, 0.12)

func act(p, dt: float, mover, w: float) -> void:
	var t: float = fmod(act_t, 13.0)
	hand = to_local(mover.palm())
	other = to_local(mover.arm_point(1, global_basis * Vector3(-0.2, -1, 0.2), 0.9))
	# A mão ao céu...
	var call: float = span(t, 1.6, 6.4, 0.45) * w
	if call > 0.0:
		mover.grab_l = mover.arm_point(0, global_basis * Vector3(0.16, 1.0, 0.10), 0.97)
		mover.grab_l_w = call
		p.head = p.head.lerp(Vector3(0.40, 0.12, 0.0), call)
		p.chest = p.chest.lerp(Vector3(0.14, 0.14, 0.08), call)
		p.foot_l = p.foot_l.lerp(Vector3(-0.12, 0, -0.10), call)
		p.foot_r = p.foot_r.lerp(Vector3(0.12, 0, 0.12), call)
		p.at.y -= 0.07 * call
	# ... e o raio cai-lhe na palma.
	var turn: float = floorf(act_t / 13.0)
	if t >= 3.0 and t < 5.0 and struck != turn and w > 0.6:
		struck = turn
		flash = 1.0
		spark = 1.0
	var bolting: float = float(t >= 3.0 and t < 3.55 and struck == turn) * w
	strike.clear_surfaces()
	if bolting > 0.0 and fmod(t, 0.10) < 0.075:
		var sky_at: Vector3 = hand + Vector3(randf_range(-0.2, 0.4), 3.2, -1.2)
		bolt(strike, sky_at, hand, 0.020, 0.07)
		bolt(strike, sky_at.lerp(hand, 0.45), hand + Vector3(randf_range(-0.9, 0.9), 0.4, -0.6), 0.008, 0.10)
	charge = move_toward(charge, span(t, 3.0, 9.6, 0.4) * w, dt * 3.0)
	p.at.y += 0.010 * sin(clock * 57.0) * charge * w * float(t < 6.4)
	# Os murros: esquerda, direita, esquerda.
	var guard: float = span(t, 6.3, 9.9, 0.35) * w
	if guard > 0.0:
		var hits := [7.0, 7.45, 7.9, 8.6, 8.95]
		var jab := [0.0, 0.0]
		for k in hits.size():
			jab[k % 2] += span(t, float(hits[k]) - 0.14, float(hits[k]) + 0.24, 0.14)
		mover.grab_l = mover.arm_point(0, global_basis * Vector3(-0.10 - 0.05 * jab[0], 0.20 - 0.12 * jab[0], 1.0), lerpf(0.52, 0.98, jab[0]))
		mover.grab_l_w = guard
		mover.grab_r = mover.arm_point(1, global_basis * Vector3(0.10 + 0.05 * jab[1], 0.20 - 0.12 * jab[1], 1.0), lerpf(0.52, 0.98, jab[1]))
		mover.grab_r_w = guard
		p.chest = p.chest.lerp(Vector3(-0.16, -0.42 * jab[0] + 0.42 * jab[1], 0.0), guard)
		p.hips = p.hips.lerp(Vector3(-0.05, -0.18 * jab[0] + 0.18 * jab[1], 0.0), guard)
		p.at += Vector3(0.03 * sin(t * 6.0), -0.10 + 0.02 * absf(sin(t * 6.0)), -0.04 * (jab[0] + jab[1])) * guard
		p.foot_l = p.foot_l.lerp(Vector3(-0.08, 0, -0.16), guard)
		p.foot_r = p.foot_r.lerp(Vector3(0.10, 0, 0.18), guard)
