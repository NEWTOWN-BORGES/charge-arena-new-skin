extends "res://scripts/presentation/cenario.gd"
## GANCHO, aprendiz de capitão: governa o leme, espreita o horizonte e, com uma onda, quase cai.

func live(_dt: float) -> void:
	parts.lampiao.rotation = Vector3(sin(clock * 1.35) * 0.05, 0, sin(clock * 0.62 + 0.6) * 0.16)
	var gull: Node3D = parts.gaivota
	var peck: float = span(fmod(clock, 7.0), 4.2, 5.4, 0.25)
	gull.rotation = Vector3(peck * 0.55 + 0.03 * sin(clock * 2.0), 0.30 * sin(clock * 0.5) * (1.0 - peck), 0)

func act(p, _dt: float, mover, w: float) -> void:
	var t: float = fmod(act_t, 12.0)
	var wheel: Node3D = parts.leme
	var wave: float = span(t, 8.6, 10.4, 0.5)          # a onda que o desequilibra
	var steer: float = 0.26 * sin(act_t * 0.9) * (1.0 - wave) - wave * 0.24
	wheel.rotation.z = lerp_angle(wheel.rotation.z, steer, 0.12)
	# A mão esquerda num punho do lado da roda, à altura da cintura, e vai com ele.
	var angle: float = PI * 0.98 + wheel.rotation.z
	mover.grab_l = wheel.global_position + (global_basis * Vector3(cos(angle), sin(angle), 0.05)) * 0.40
	mover.grab_l_w = w
	# A olhar o mar: só a cabeça e o tronco se voltam. (O braço direito fica solto, em baixo: levantado, com o mastro logo
	# atrás, parecia agarrado a ele.)
	var watch: float = span(t, 3.2, 7.6, 0.7)
	p.head = p.head.lerp(Vector3(0.05, -0.55 + 0.35 * sin(act_t * 0.7), 0.04), w * watch)
	p.at.x -= 0.06 * w          # chegado à roda
	p.chest = p.chest.lerp(Vector3(-0.02, 0.10 - 0.16 * watch, 0.03), w * (1.0 - wave) * 0.8)
	# A onda: o corpo atira-se, um pé sai do chão e o braço livre abre para o lado, a equilibrar.
	p.hips = p.hips.lerp(Vector3(0.0, 0.1, 0.20), w * wave)
	p.chest = p.chest.lerp(Vector3(-0.20, 0.16, 0.24), w * wave)
	p.at = p.at.lerp(Vector3(-0.08, -0.13, 0.02), w * wave)
	p.foot_r = p.foot_r.lerp(Vector3(0.16, 0.16 * absf(sin(act_t * 6.0)), -0.05), w * wave)
	p.arm_r = p.arm_r.lerp(Vector3(0.25 + 0.18 * sin(act_t * 7.0), 0.0, 0.75 + 0.16 * cos(act_t * 7.0)), w * wave)
	p.bend_r = lerpf(p.bend_r, 0.35, w * wave)
	p.head = p.head.lerp(Vector3(0.22, 0.25, 0.20), w * wave)
