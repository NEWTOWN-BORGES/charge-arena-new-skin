extends RefCounted
## Locomoção dos robôs do jogo no Castle Siege: parado (o peso a passar de um pé para o outro),
## andar e correr em qualquer direção (frente, trás e de lado), agachar, deslizar, saltar, cair
## e aterrar. Mexe só nas juntas que o Robots.build cria: Head, Arm, LegL/LegR (com Knee) e Gun.
## Os pés de apoio ficam no chão: ao dobrar os joelhos o corpo desce o que as pernas encolhem.

const Config = preload("res://scripts/castle_siege/siege_config.gd")

var body: Node3D
var phase: float = 0.0      # ciclo da passada (2 passos por volta)
var steps: int = 0          # passos dados: o pó e o balanço da câmara acertam por aqui

var _legs: Array = []
var _knees: Array = []
var _leg_rest: Array = []
var _thigh := 0.24
var _shin := 0.4
var _head: Node3D
var _arm: Node3D
var _gun: Node3D
var _gun_rest := Vector3.ZERO
var _clock := 0.0
var _move := 0.0            # 0 parado → 1 a andar
var _sprint := 0.0          # 0 a andar → 1 a correr
var _dir := Vector2(0, 1)   # para onde se move, no corpo (x direita, y frente)
var _air := 0.0
var _rise := 0.0            # +1 a subir, -1 a cair
var _crouch := 0.0
var _slide := 0.0
var _land := 0.0            # 0..1: o corpo afunda ao aterrar e recupera (mola)
var _land_v := 0.0

func _init(p_body: Node3D) -> void:
	body = p_body
	for side in ["LegL", "LegR"]:
		var leg: Node3D = body.get_node_or_null(side)
		_legs.append(leg)
		_knees.append(leg.get_node_or_null("Knee") if leg != null else null)
		_leg_rest.append(leg.position if leg != null else Vector3.ZERO)
	if _legs[0] != null:
		var hip: float = (_legs[0] as Node3D).position.y
		if _knees[0] != null:
			_thigh = -(_knees[0] as Node3D).position.y
			_shin = maxf(hip - _thigh, 0.05)
		else:
			_thigh = hip
			_shin = 0.0
	_head = body.get_node_or_null("Head")
	_arm = body.get_node_or_null("Arm")
	_gun = body.get_node_or_null("Gun")
	if _gun != null:
		_gun_rest = _gun.position

## Pancada ao aterrar (0..1).
func land(impact: float) -> void:
	_land_v += clampf(impact, 0.0, 1.0) * 30.0

## local_velocity: velocidade no espaço do jogador (x = direita, -z = frente, y = vertical).
## aim_pitch: para onde a câmara olha (rad, + = para cima): a arma e a cabeça seguem a mira.
func update(dt: float, local_velocity: Vector3, grounded: bool, crouch: float, sliding: bool, aim_pitch: float) -> void:
	_clock += dt
	var flat := Vector2(local_velocity.x, -local_velocity.z)
	var speed: float = flat.length()
	var k: float = minf(dt * 10.0, 1.0)
	var moving: float = clampf(speed / Config.WALK_SPEED, 0.0, 1.0) if grounded and not sliding else 0.0
	_move = lerpf(_move, moving, k)
	_sprint = lerpf(_sprint, clampf((speed - Config.WALK_SPEED) / (Config.RUN_SPEED - Config.WALK_SPEED), 0.0, 1.0), k)
	if speed > 0.4:
		_dir = _dir.lerp(flat / speed, minf(dt * 8.0, 1.0))
	_air = lerpf(_air, 0.0 if grounded else 1.0, minf(dt * 12.0, 1.0))
	_rise = lerpf(_rise, clampf(local_velocity.y / 5.0, -1.0, 1.0), minf(dt * 8.0, 1.0))
	_crouch = lerpf(_crouch, crouch, minf(dt * 12.0, 1.0))
	_slide = lerpf(_slide, 1.0 if sliding else 0.0, minf(dt * 14.0, 1.0))
	# Mola do aterrar, criticamente amortecida: afunda depressa e volta sem saltitar.
	_land_v += (-_land * 160.0 - _land_v * 25.3) * dt
	_land = clampf(_land + _land_v * dt, -0.2, 1.2)

	# A cadência acompanha a velocidade: passadas mais longas a correr.
	var stride: float = lerpf(1.9, 2.9, _sprint)
	if grounded and not sliding:
		var before: int = int(floor(phase / PI))
		phase += TAU * speed / stride * dt
		if int(floor(phase / PI)) != before:
			steps += 1

	var walk: float = _move * (1.0 - _slide)
	var fwd: float = _dir.y
	var side: float = _dir.x
	var still: float = (1.0 - _move) * (1.0 - _air) * (1.0 - _slide)
	var swing_amp: float = lerpf(0.42, 0.74, _sprint) * walk * (1.0 - 0.45 * _crouch)
	var sway: float = sin(_clock * 1.7)
	var tuck: float = _air * clampf(0.5 + _rise, 0.0, 1.0)
	var reach: float = _air * clampf(-_rise, 0.0, 1.0)

	# Pernas, junta a junta.
	for i in 2:
		var leg: Node3D = _legs[i]
		if leg == null:
			continue
		var own: float = phase + (PI if i == 1 else 0.0)
		var swing: float = sin(own)
		var lift: float = maxf(0.0, cos(own))   # a perna que avança vai no ar
		var out: float = -1.0 if i == 0 else 1.0
		# A andar/correr: a anca balança na direção do movimento, o joelho dobra a levantar o pé.
		var hip_x: float = swing * swing_amp * fwd
		var hip_z: float = swing * swing_amp * 0.6 * side + out * 0.04 * walk
		var knee: float = -(lift * lerpf(0.75, 1.35, _sprint) + 0.1) * walk
		# Parado: o peso passa de um pé para o outro.
		hip_z += (out * 0.03 + sway * 0.03) * still
		knee -= (0.06 + 0.05 * maxf(0.0, sway * out)) * still
		# Agachar e aterrar: anca à frente, joelho para trás — a perna encolhe.
		hip_x += 0.95 * _crouch + 0.5 * _land
		knee -= 1.9 * _crouch + 1.0 * _land
		# No ar: a subir, uma perna encolhida à frente e a outra atrás; a cair, estendem-se.
		hip_x += tuck * (0.6 if i == 0 else -0.22) + reach * 0.22
		knee -= tuck * (1.15 if i == 0 else 0.55) + reach * 0.25
		# Deslizar: a perna da frente esticada, a de trás dobrada por baixo.
		hip_x = lerpf(hip_x, 1.25 if i == 1 else 0.35, _slide)
		knee = lerpf(knee, -0.12 if i == 1 else -1.75, _slide)
		hip_z = lerpf(hip_z, out * 0.12, _slide)
		leg.rotation = Vector3(hip_x, swing * 0.08 * walk, hip_z)
		leg.position = _leg_rest[i] + Vector3(0, lift * 0.03 * walk, 0)
		var joint: Node3D = _knees[i]
		if joint != null:
			joint.rotation.x = knee

	# Corpo: desce o que as pernas de apoio encolhem, salta a cada passo, inclina-se para a
	# frente a correr e para o lado a andar de lado, roda a anca com a passada.
	var bend_hip: float = 0.95 * _crouch + 0.5 * _land
	var bend_knee: float = -(1.9 * _crouch + 1.0 * _land)
	var drop: float = (_thigh + _shin) - (_thigh * cos(bend_hip) + _shin * cos(bend_hip + bend_knee))
	var bounce: float = absf(cos(phase))
	var y: float = -drop - (0.02 + 0.035 * _sprint) * walk + bounce * (0.025 + 0.04 * _sprint) * walk
	y += (0.5 + 0.5 * sin(_clock * 1.7 * 2.0)) * 0.008 * still
	y = lerpf(y, -0.36, _slide)
	body.position.y = y * body.scale.y
	var lean: float = -(0.06 + 0.12 * _sprint) * walk * fwd + 0.08 * _crouch - 0.06 * tuck
	body.rotation.x = lerpf(lean, 0.3, _slide)
	body.rotation.z = -side * 0.08 * walk + sin(phase) * 0.03 * walk + sway * 0.012 * still
	body.rotation.y = sin(phase) * 0.06 * walk

	# Braço livre: contra as pernas a correr; no ar, abre para se equilibrar.
	if _arm != null:
		var arm_x: float = -sin(phase) * lerpf(0.35, 0.8, _sprint) * walk * fwd - 0.12 * walk * _sprint
		arm_x += sin(_clock * 2.2) * 0.04 * still - 0.35 * tuck + 0.25 * reach
		_arm.rotation.x = lerpf(arm_x, -0.55, _slide)
		_arm.rotation.z = 0.06 * walk + 0.22 * _air + 0.45 * _slide

	# Cabeça e arma seguem a mira (contra a inclinação do corpo); a correr, a arma baixa.
	var run_pose: float = _sprint * walk
	if _head != null:
		_head.rotation.x = clampf(aim_pitch * 0.45, -0.35, 0.35) - body.rotation.x * 0.6
		_head.rotation.y = -body.rotation.y * 0.8 + sin(_clock * 0.8) * 0.05 * still
		_head.rotation.z = -body.rotation.z * 0.5
	if _gun != null:
		_gun.rotation.x = lerpf(aim_pitch - body.rotation.x, -0.55, run_pose * 0.9)
		_gun.rotation.y = -body.rotation.y + 0.25 * run_pose
		_gun.position = _gun_rest + Vector3(0, bounce * 0.012 * walk, 0)
