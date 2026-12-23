extends "res://scripts/presentation/cenario.gd"
## BIGORNA na mina: levanta o eixo de uma vagonete só com a mão direita (na esquerda anda sempre a bigorna dele), deixa-o
## cair e ainda faz umas flexões de braço com a bigorna.

const REST := Vector3(0, 0.30, 0.42)
var fire: OmniLight3D
var dust: CPUParticles3D
var bar := REST
var fell := 0.0
var speed := 0.0

func build() -> void:
	if corrupted:          # a mina já é escura: às escuras não se via nada
		mat.set_shader_parameter("ganho", 2.2)
		mat.set_shader_parameter("proprio", 0.55)
	for item in [[-1.10, 0.62, 0.0], [-0.92, 0.78, 3.1], [-0.76, 0.58, 6.7]]:
		flame(Vector3(item[0], 0.36, -3.86), Vector2(0.42, item[1]), "ff5a14", "ffd27a", item[2])
	grains(Vector3(-0.92, 0.8, -3.7), 26, 2.6, Vector3(0.25, 0.1, 0.05), fx_color("ffb050"), 0.022, Vector3(0.25, 1, 0.35), 0.8, -0.25, true, 30.0)
	grains(Vector3(0, 1.2, 0.2), 16, 5.0, Vector3(0.8, 0.8, 0.8), Color(fx_color("ffb878"), 0.45), 0.012, Vector3(0.4, 1, 0), 0.08, 0.0, true, 60.0)
	dust = grains(Vector3(0, 0.05, 0.42), 22, 0.9, Vector3(0.62, 0.02, 0.10), Color(0.62, 0.50, 0.42, 0.42), 0.20, Vector3(0, 1, 0), 0.55, 0.5, false, 85.0)
	dust.one_shot = true
	dust.emitting = false
	fire = spark_light(Vector3(-0.95, 0.9, -0.7), fx_color("ff8030"), 3.4)

func live(dt: float) -> void:
	fire.light_energy = 1.5 + 0.35 * sin(clock * 11.0) * sin(clock * 4.3)
	if weight <= 0.001 and bar.y > REST.y:          # largou-o: cai e ressalta
		speed -= 9.8 * dt
		bar = Vector3(0, bar.y + speed * dt, move_toward(bar.z, REST.z, dt))
		if bar.y <= REST.y:
			bar.y = REST.y
			if speed < -1.0:
				dust.restart()
			speed = -speed * 0.25 if speed < -1.0 else 0.0
	elif weight <= 0.001:
		speed = 0.0
		bar = REST
	var high: float = clampf((bar.y - REST.y) / 1.3, 0.0, 1.0)
	parts.haltere.transform = Transform3D(Basis(Vector3.UP, 0.62 * high) * Basis(Vector3.RIGHT, (bar.y - REST.y) * 0.6), bar)

func act(p, _dt: float, mover, w: float) -> void:
	var t: float = fmod(act_t, 15.0)
	var top: Vector3 = to_local(mover.arm_point(1, global_basis * Vector3(0.06, 1.0, 0.10), 0.93))
	var chin: Vector3 = to_local(mover.arm_point(1, global_basis * Vector3(0.05, -0.10, 1.0), 0.42))
	var knee := Vector3(-0.10, 0.80, 0.40)
	# Agacha-se, arranca do chão, apoia no ombro, empurra para cima, segura e deixa cair.
	var lift: Vector3 = keyed([[0.0, REST], [1.8, REST], [2.7, knee], [3.0, knee], [3.7, chin], [4.5, chin - Vector3(0, 0.05, 0)], [5.4, top], [8.2, top],
		[8.9, chin], [9.25, knee], [9.6, REST]], t)
	var drop: float = t - 9.6
	if drop > 0.0 and drop < 0.6:
		lift.y += 0.07 * absf(sin(drop * PI / 0.3)) * (1.0 - drop / 0.6)
	var strain: float = span(t, 5.2, 8.4, 0.3)
	lift.y += 0.010 * sin(t * 31.0) * strain
	bar = bar.lerp(lift, w) if w < 0.99 else lift
	speed = 0.0
	var lap: float = floorf(act_t / 15.0) + 1.0
	if t >= 9.6 and fell != lap and w > 0.5:
		fell = lap
		dust.restart()
	var grip: float = span(t, 0.8, 9.3, 0.7) * w
	mover.grab_r = at(bar + Vector3(0.0, 0.0, 0.01))
	mover.grab_r_w = grip
	var low: float = clampf(1.0 - (bar.y - REST.y) / 0.72, 0.0, 1.0) * grip      # com o eixo pelo joelho ainda vai dobrado
	p.at += Vector3(0, -0.56, 0.12) * low
	p.hips.x -= 0.32 * low
	p.chest.x -= 0.78 * low
	p.chest.y += 0.42 * low          # o ombro direito desce para o eixo
	p.head.x += 0.42 * low
	p.at.y -= 0.10 * span(t, 4.1, 4.9, 0.3) * w          # o balanço antes de empurrar
	p.foot_l.x -= 0.10 * grip
	p.foot_r.x += 0.10 * grip
	# O outro braço abre-se para o lado, a fazer de contrapeso com a bigorna.
	var held: float = span(t, 2.6, 9.0, 0.6) * w
	p.arm_l = p.arm_l.lerp(Vector3(0.15, -0.1, 0.42 + 0.24 * strain), held)
	p.bend_l = lerpf(p.bend_l, 0.40, held)
	p.chest = p.chest.lerp(Vector3(0.08, 0.0, 0.10), strain * w)
	p.head = p.head.lerp(Vector3(0.20, -0.25 + 0.05 * sin(t * 23.0), 0.0), strain * w)
	# E três flexões com a bigorna, a olhar para o braço.
	var curl: float = span(t, 10.4, 14.5, 0.5) * w
	if curl > 0.0:
		var up: float = 0.5 - 0.5 * cos((t - 10.6) * TAU / 1.25)
		p.arm_l = p.arm_l.lerp(Vector3(0.18 + 0.25 * up, 0.35, 0.16), curl)
		p.bend_l = lerpf(p.bend_l, 0.30 + 1.65 * up, curl)
		p.arm_r = p.arm_r.lerp(Vector3(-0.32, 0.95, 0.62), curl)
		p.bend_r = lerpf(p.bend_r, 1.55, curl)
		p.head = p.head.lerp(Vector3(-0.22 + 0.10 * up, 0.55, 0.08), curl)
		p.chest = p.chest.lerp(Vector3(0.04 + 0.04 * up, 0.10, 0.05 * up), curl)
