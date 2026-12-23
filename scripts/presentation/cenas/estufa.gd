extends "res://scripts/presentation/cenario.gd"
## BROTO na estufa fria: rega o rebento, que cresce, fica todo contente e dá a mão a uma borboleta.

const FLOOR := Vector3(0.52, 0.24, 0.26)          # onde fica o regador quando ninguém lhe pega
var drops: CPUParticles3D
var grow := 0.35
var friend := 0.0
var perch := Vector3(-0.30, 1.1, 0.4)
var fly := Vector3(0.3, 1.4, 0.3)
var pouring := 0.0

func build() -> void:
	mat.set_shader_parameter("proprio", 0.13)          # às escuras, os vidros não são lâmpadas
	drops = grains(Vector3.ZERO, 34, 0.42, Vector3(0.012, 0.004, 0.012), Color(0.75, 0.92, 1.0, 0.95), 0.017, Vector3(0.35, -1, 0), 0.35, 6.5, false, 14.0)
	drops.emitting = false
	grains(Vector3(0, 1.1, 0.1), 26, 7.0, Vector3(0.8, 0.9, 0.8), Color(fx_color("f6ffc8"), 0.55), 0.012, Vector3(0.2, 1, 0), 0.05, 0.0, true, 60.0)

func live(dt: float) -> void:
	# A borboleta passeia; quando ele lhe estende a mão, pousa.
	var free := Vector3(0.10 + 0.46 * sin(clock * 0.53), 1.36 + 0.24 * sin(clock * 0.91 + 1.0), 0.34 + 0.26 * cos(clock * 0.47))
	var goal: Vector3 = free.lerp(perch, _ease(clampf(friend * 1.15, 0.0, 1.0)))
	var way: Vector3 = goal - fly
	fly = goal
	var calm: float = smoothstep(0.92, 1.0, friend)
	var turn: float = atan2(-way.x, -way.z) if way.length() > 0.0008 else float(_turn)
	_turn = lerp_angle(_turn, turn, minf(dt * 5.0, 1.0))
	var beat: float = lerpf(absf(sin(clock * 15.0)) * 1.15 - 0.15, 0.55 + 0.45 * sin(clock * 2.4), calm)
	for item in [["asa_e", -1.0], ["asa_d", 1.0]]:
		var wing: Node3D = parts[item[0]]
		wing.transform = Transform3D(Basis(Vector3.UP, _turn) * Basis(Vector3.RIGHT, 0.35) * Basis(Vector3.BACK, float(item[1]) * beat), fly + Vector3(0, 0.012 * sin(clock * 15.0) * (1.0 - calm), 0))
	grow = move_toward(grow, 1.0 if pouring > 0.8 else 0.0, dt * (0.24 if pouring > 0.8 else 0.075))
	var spring: float = 1.0 + 0.05 * sin(clock * 9.0) * float(pouring > 0.8)
	parts.rebento.scale = Vector3(1.0, spring, 1.0) * (0.78 + 0.50 * grow)
	if weight <= 0.001:
		pouring = 0.0
		friend = move_toward(friend, 0.0, dt)
		_can(FLOOR, 0.0)
	drops.emitting = pouring > 0.85

var _turn := 0.0

func _can(where: Vector3, tip: float) -> void:
	parts.regador.transform = Transform3D(Basis(Vector3.BACK, -tip), where)
	drops.position = parts.regador.transform * Vector3(0.268, 0.004, 0)

func act(p, _dt: float, mover, w: float) -> void:
	var t: float = fmod(act_t, 14.0)
	var pour: float = span(t, 0.9, 6.2, 1.0)
	var joy: float = span(t, 6.6, 8.7, 0.35)
	friend = span(t, 8.9, 13.6, 0.9) * w
	pouring = pour * w
	# O regador anda sempre na mão esquerda; a deitar água vai por cima do vaso.
	var hand: Vector3 = Vector3(0.37, 0.84, 0.22).lerp(Vector3(0.335, 1.06 + 0.012 * sin(clock * 3.0), -0.36), _ease(pour))
	mover.grab_l = at(hand)
	mover.grab_l_w = w
	_can(FLOOR.lerp(hand, w), (0.66 + 0.05 * sin(clock * 3.0)) * _ease(pour) * w)
	p.hips.y += 0.30 * pour * w
	p.chest.y += 0.62 * pour * w
	p.chest.x -= 0.10 * pour * w
	mover.gaze = at(parts.rebento.position + Vector3(0, 0.12, 0))
	mover.gaze_w = 0.9 * pour * w
	# Contente: dois saltinhos, de braço no ar.
	var hop: float = absf(sin((t - 6.6) * PI / 0.62)) * joy
	p.at.y += (0.13 * hop - 0.04 * joy) * w
	p.foot_l.y += 0.13 * hop * w
	p.foot_r.y += 0.13 * hop * w
	p.sole_l.x -= 0.35 * hop * w
	p.sole_r.x -= 0.35 * hop * w
	p.arm_r = p.arm_r.lerp(Vector3(1.25 + 0.6 * hop, 0.0, 0.55), joy * w)
	p.bend_r = lerpf(p.bend_r, 1.95 - 0.8 * hop, joy * w)
	p.head = p.head.lerp(Vector3(0.16, 0.10, 0.16 * sin(t * 10.0)), joy * w)
	# A borboleta: estende-lhe a mão direita e fica a olhar para ela.
	if friend > 0.0:
		var out: Vector3 = to_local(mover.arm_point(1, global_basis * Vector3(-0.10, -0.12, 1.0), 0.86))
		mover.grab_r = at(out)
		mover.grab_r_w = friend
		perch = out + Vector3(0.0, 0.055, 0.02)
		mover.gaze = at(fly)
		mover.gaze_w = maxf(mover.gaze_w, friend * 0.9)
		p.chest.y -= 0.18 * friend
		p.head.z -= 0.14 * friend
