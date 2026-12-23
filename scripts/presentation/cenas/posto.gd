extends "res://scripts/presentation/cenario.gd"
## SALVO no posto avançado: fala pelo rádio de campanha, dá as ordens com o braço e faz continência.

const RADIO := Vector3(0.74, 0.995, -0.50)
var wire := ImmediateMesh.new()
var smoke: CPUParticles3D
var held := 0.0

func build() -> void:
	thing(wire, glow(Color(0.06, 0.065, 0.055), false))
	smoke = grains(Vector3(-1.5, 0.9, -11.0), 16, 9.0, Vector3(0.12, 0.05, 0.1), Color(0.34, 0.30, 0.33, 0.55), 1.5, Vector3(0.25, 1, 0), 0.42, -0.02, false, 8.0)
	grains(Vector3(0, 0.6, 0.0), 18, 6.0, Vector3(1.1, 0.6, 1.0), Color(fx_color("ffe2b0"), 0.35), 0.013, Vector3(1, 0.25, 0), 0.10, 0.0, true, 40.0)

func live(_dt: float) -> void:
	if weight <= 0.001:
		held = 0.0
		_phone(RADIO, 0.0)
	wire.clear_surfaces()
	cable(wire, Vector3(0.60, 0.86, -0.46), parts.auscultador.transform * Vector3(0, -0.10, 0), 0.0045, lerpf(0.05, 0.16, held))

func _phone(where: Vector3, up: float) -> void:
	var lying := Basis(Vector3.UP, 0.25) * Basis(Vector3.BACK, PI * 0.5)
	var ear := Basis(Vector3.UP, -PI * 0.42) * Basis(Vector3.RIGHT, 0.20)
	parts.auscultador.transform = Transform3D(Basis(lying.get_rotation_quaternion().slerp(ear.get_rotation_quaternion(), up)), where)

func act(p, _dt: float, mover, w: float) -> void:
	var t: float = fmod(act_t, 14.0)
	var call: float = span(t, 0.4, 8.8, 1.5)
	# A mão vai buscar o auscultador ao rádio e leva-o ao ouvido.
	var grip: float = smoothstep(0.0, 0.32, call)
	var lift: float = smoothstep(0.34, 1.0, call)
	var box: float = mover._tall * 0.075
	var ear: Vector3 = to_local(mover._head.global_transform * Vector3(-box * 2.15, box * 1.25, -box * 0.55))
	var hand: Vector3 = RADIO.lerp(ear, _ease(lift))
	mover.grab_l = at(hand)
	mover.grab_l_w = w * (grip if lift < 0.01 else minf(grip, GESTURE))
	held = lift * w
	_phone(RADIO.lerp(hand, w), _ease(lift) * w)
	var reach: float = grip * (1.0 - lift)
	p.hips.y += 0.32 * reach * w
	p.chest.y += 0.60 * reach * w
	mover.gaze = at(RADIO)
	mover.gaze_w = 0.8 * reach * w
	# A falar: acena com a cabeça e o braço direito aponta o caminho.
	var talk: float = lift * w
	p.head = p.head.lerp(Vector3(-0.06 + 0.07 * sin(t * 6.0), 0.10 + 0.25 * sin(t * 0.9), 0.14), talk)
	p.chest.y += 0.10 * sin(t * 0.9) * talk
	var order: float = span(t, 3.2, 6.6, 0.5) * w
	if order > 0.0:
		mover.grab_r = mover.arm_point(1, global_basis * Vector3(-0.55 + 0.25 * sin(t * 1.7), 0.10 + 0.08 * sin(t * 5.0), 0.95), 0.93)
		mover.grab_r_w = order
	# A continência: pés juntos, peito feito.
	var salute: float = span(t, 9.6, 12.8, 0.45) * w
	if salute > 0.0:
		brow(mover, salute)
		p.chest = p.chest.lerp(Vector3(0.10, 0.0, 0.0), salute)
		p.head = p.head.lerp(Vector3(0.05, 0.0, 0.0), salute)
		p.foot_l = p.foot_l.lerp(Vector3(0.02, 0, 0), salute)
		p.foot_r = p.foot_r.lerp(Vector3(-0.02, 0, 0), salute)
		p.at.y += 0.02 * salute
