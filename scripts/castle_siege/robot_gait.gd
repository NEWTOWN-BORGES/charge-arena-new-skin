extends RefCounted
## Locomoção dos robôs do jogo no Castle Siege: parado (o peso a passar de um pé para o outro),
## rodar no lugar com passinhos, andar e correr em qualquer direção (frente, trás e de lado)
## inclinando-se nas curvas, agachar, deslizar, saltar, cair, aterrar (leve ou pesado),
## cambalhota, escalar bordas e estremecer ao levar dano. Mexe só nas juntas que o
## Robots.build cria: Head, Arm (os dois braços — o da arma tem a caixa do antebraço onde vai o
## cano), LegL/LegR (com Knee) e Gun. O cano nunca roda sozinho: vai com os braços
## (Robots.carry_gun) e só desliza para trás no recuo. Os pés de apoio ficam no chão: ao dobrar
## os joelhos o corpo desce o que as pernas encolhem.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const Motion = preload("res://scripts/presentation/robot_motion.gd")

var body: Node3D
## Os robôs novos têm o corpo em juntas e um animador só deles (robot_motion.gd): aqui só se lhe passa o que se passa com
## o jogador. O resto deste ficheiro é o andar dos robôs de sempre (A15 e 15C).
var motion
var phase: float = 0.0      # ciclo da passada (2 passos por volta)
var steps: int = 0          # passos dados: o pó e o balanço da câmara acertam por aqui
## Escritos pelo jogador antes de cada update:
var turn_rate: float = 0.0  # a rodar (rad/s, + = para a esquerda)
var mantle_t: float = -1.0  # a escalar: progresso 0..1 (-1 = não)
var roll_t: float = -1.0    # cambalhota: progresso 0..1 (-1 = não)
var kick: float = 0.0       # recuo: o cano desliza para trás no antebraço (m)
var ads: float = 0.0        # MIRAR: 0..1, a arma sobe à frente até à altura do olho
var _arm_rest := Vector3.ZERO

var _legs: Array = []
var _knees: Array = []
var _ankles: Array = []     # pés articulados (BIT): ficam assentes no chão
var _leg_rest: Array = []
var _thigh := 0.24
var _shin := 0.4
var _head: Node3D
var _arm: Node3D
var _gun: Node3D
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
var _turn := 0.0
var _mantle := 0.0
var _mantle_p := 0.0
var _roll := 0.0
var _roll_p := 0.0
var _hit := Vector2.ZERO    # estremecer: x = tomba para a esquerda, y = tomba para trás
var _hit_v := Vector2.ZERO

func _init(p_body: Node3D) -> void:
	body = p_body
	motion = Motion.of(body)
	if motion != null:
		return
	for side in ["LegL", "LegR"]:
		var leg: Node3D = body.get_node_or_null(side)
		_legs.append(leg)
		_knees.append(leg.get_node_or_null("Knee") if leg != null else null)
		_ankles.append(_knees[-1].get_node_or_null("Ankle") if _knees[-1] != null else null)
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
	if _arm != null:
		_arm_rest = _arm.position
	_gun = body.get_node_or_null("Gun")

## Pancada ao aterrar (0..1; mais de 1 numa aterragem pesada).
func land(impact: float) -> void:
	if motion != null:
		motion.land(impact)
		return
	_land_v += clampf(impact, 0.0, 1.6) * 30.0

## Levou dano: `from` é de onde veio, no plano do robô (x = direita, y = frente). O corpo
## estremece para o lado oposto, a cabeça dá um esticão e os joelhos cedem um pouco.
func hit(from: Vector2, strength: float) -> void:
	if motion != null:
		motion.hit(from, strength)
		return
	var push: Vector2 = from.normalized() if from.length() > 0.01 else Vector2(0, 1)
	var s: float = clampf(strength, 0.0, 1.5)
	_hit_v += Vector2(push.x, push.y) * s * 9.0
	_land_v += s * 8.0

## local_velocity: velocidade no espaço do jogador (x = direita, -z = frente, y = vertical).
## aim_pitch: para onde a câmara olha (rad, + = para cima): a arma e a cabeça seguem a mira.
func update(dt: float, local_velocity: Vector3, grounded: bool, crouch: float, sliding: bool, aim_pitch: float) -> void:
	if motion != null:
		motion.turn_rate = turn_rate
		motion.mantle_t = mantle_t
		motion.roll_t = roll_t
		motion.kick = kick
		motion.ads = ads
		motion.update(dt, local_velocity, grounded, crouch, sliding, aim_pitch)
		phase = motion.phase
		steps = motion.steps
		return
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
	_turn = lerpf(_turn, clampf(turn_rate, -6.0, 6.0), minf(dt * 8.0, 1.0))
	_mantle = lerpf(_mantle, 1.0 if mantle_t >= 0.0 else 0.0, minf(dt * 18.0, 1.0))
	if mantle_t >= 0.0:
		_mantle_p = mantle_t
	_roll = 1.0 if roll_t >= 0.0 else move_toward(_roll, 0.0, dt * 8.0)
	if roll_t >= 0.0:
		_roll_p = roll_t
	# Mola do aterrar, criticamente amortecida: afunda depressa e volta sem saltitar (passo
	# limitado, para ficar estável num telemóvel lento).
	var sdt: float = minf(dt, 0.05)
	_land_v += (-_land * 160.0 - _land_v * 25.3) * sdt
	_land = clampf(_land + _land_v * sdt, -0.2, 1.4)
	_hit_v += (-_hit * 196.0 - _hit_v * 28.0) * sdt
	_hit += _hit_v * sdt

	# Parado a rodar: passinhos no lugar.
	var still: float = (1.0 - _move) * (1.0 - _air) * (1.0 - _slide)
	var shuffle: float = clampf(absf(_turn) / 3.0, 0.0, 1.0) * still
	# A cadência acompanha a velocidade: passadas mais longas a correr.
	var stride: float = lerpf(1.9, 2.9, _sprint)
	if grounded and not sliding and _roll < 0.01:
		var before: int = int(floor(phase / PI))
		phase += (TAU * speed / stride + TAU * 1.5 * shuffle) * dt
		if int(floor(phase / PI)) != before:
			steps += 1

	var walk: float = _move * (1.0 - _slide)
	var fwd: float = _dir.y
	var side: float = _dir.x
	var swing_amp: float = lerpf(0.42, 0.74, _sprint) * walk * (1.0 - 0.45 * _crouch)
	var sway: float = sin(_clock * 1.7) * (1.0 - shuffle)
	var tuck: float = _air * clampf(0.5 + _rise, 0.0, 1.0)
	var reach: float = _air * clampf(-_rise, 0.0, 1.0)
	var climb: float = sin(PI * _mantle_p)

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
		var twist: float = swing * 0.08 * walk
		# Parado: o peso passa de um pé para o outro; a rodar, os pés dão passinhos e torcem.
		hip_z += (out * 0.03 + sway * 0.03) * still
		knee -= (0.06 + 0.05 * maxf(0.0, sway * out)) * still + lift * 0.7 * shuffle
		twist += swing * 0.3 * shuffle * signf(_turn)
		# Agachar e aterrar: anca à frente, joelho para trás — a perna encolhe.
		hip_x += 0.95 * _crouch + 0.85 * _land
		knee -= 1.9 * _crouch + 1.7 * _land
		# No ar: a subir, uma perna encolhida à frente e a outra atrás; a cair, uma perna
		# dobrada e a outra a esticar-se para o chão.
		hip_x += tuck * (0.6 if i == 0 else -0.22) + reach * (0.45 if i == 0 else 0.1)
		knee -= tuck * (1.15 if i == 0 else 0.55) + reach * (0.75 if i == 0 else 0.2)
		# Deslizar: a perna da frente esticada, a de trás dobrada por baixo.
		hip_x = lerpf(hip_x, 1.25 if i == 1 else 0.35, _slide)
		knee = lerpf(knee, -0.12 if i == 1 else -1.75, _slide)
		hip_z = lerpf(hip_z, out * 0.12, _slide)
		# Escalar: a perna direita sobe à borda, a esquerda empurra por baixo.
		if i == 1:
			hip_x = lerpf(hip_x, 0.2 + 1.5 * climb, _mantle)
			knee = lerpf(knee, -0.2 - 1.9 * climb, _mantle)
		else:
			hip_x = lerpf(hip_x, -0.35 + 0.7 * _mantle_p, _mantle)
			knee = lerpf(knee, -0.1 - 0.6 * (1.0 - _mantle_p), _mantle)
		# Cambalhota: pernas encolhidas contra o peito.
		hip_x = lerpf(hip_x, 1.5, _roll)
		knee = lerpf(knee, -2.15, _roll)
		leg.rotation = Vector3(hip_x, twist, hip_z * (1.0 - _roll))
		leg.position = _leg_rest[i] + Vector3(0, lift * (0.03 * walk + 0.05 * shuffle), 0)
		var joint: Node3D = _knees[i]
		if joint != null:
			joint.rotation.x = knee

	# Corpo: desce o que as pernas de apoio encolhem, salta a cada passo, inclina-se para a
	# frente a correr, para o lado a andar de lado e para dentro das curvas.
	var bend_hip: float = 0.95 * _crouch + 0.85 * _land
	var bend_knee: float = -(1.9 * _crouch + 1.7 * _land)
	var drop: float = (_thigh + _shin) - (_thigh * cos(bend_hip) + _shin * cos(bend_hip + bend_knee))
	var bounce: float = absf(cos(phase))
	var y: float = -drop - (0.02 + 0.035 * _sprint) * walk + bounce * (0.025 + 0.04 * _sprint) * walk
	y += (0.5 + 0.5 * sin(_clock * 3.4)) * 0.008 * still
	y = lerpf(y, -0.36, _slide)
	var lean: float = -(0.06 + 0.12 * _sprint) * walk * fwd + 0.08 * _crouch - 0.06 * tuck - 0.2 * maxf(_land, 0.0)
	var bank: float = clampf(_turn * 0.06, -0.26, 0.26) * walk * (0.4 + 0.6 * _sprint)
	var rot := Vector3(lerpf(lean, 0.3, _slide), sin(phase) * 0.06 * walk, -side * 0.08 * walk + sin(phase) * 0.03 * walk + sway * 0.012 * still + bank)
	var z: float = 0.0
	# Escalar: o corpo deita-se para a frente por cima da borda.
	rot.x = lerpf(rot.x, -0.4 * climb - 0.1, _mantle)
	y = lerpf(y, -0.1 * climb, _mantle)
	# Cambalhota: uma volta inteira para a frente, à volta do meio do corpo enrolado (dos pés
	# encolhidos ao alto da cabeça): de pernas para o ar, a cabeça e os ombros roçam o chão.
	if _roll > 0.001:
		var spin: float = -TAU * _ease(_roll_p)
		var centre: float = 1.05
		# O meio do corpo fica à altura que o mantém a roçar o chão: alto de pé ou de cabeça
		# para baixo, rente ao chão deitado.
		var support: float = sqrt(pow(0.75 * cos(spin), 2.0) + pow(0.35 * sin(spin), 2.0))
		rot.x = lerpf(rot.x, spin, _roll)
		y = lerpf(y, support - centre * cos(spin), _roll)
		z = -centre * sin(spin) * _roll
	# Estremecer ao levar dano: tomba para longe de onde veio o tiro e volta.
	rot.x += _hit.y * 0.45
	rot.z += _hit.x * 0.35
	body.position = Vector3(0.0, y * body.scale.y, z)
	body.rotation = rot
	# Tornozelos e dedos: o pé rola como numa passada a sério. Assenta pelo calcanhar (a ponta
	# ainda levantada), fica plano no apoio, e atrás levanta o calcanhar enquanto os dedos dobram
	# e ficam no chão; descola com a ponta para baixo e a apontar para trás, os dedos ainda
	# dobrados, e no ar endireita-os e vem com a ponta para cima até voltar a assentar
	# (Robots.stride_foot). Parado fica plano; a saltar aponta a ponta para baixo; na cambalhota
	# vai com a canela.
	for i in 2:
		var foot: Node3D = _ankles[i]
		if foot == null:
			continue
		var leg_x: float = (_legs[i] as Node3D).rotation.x
		var level: float = -(rot.x + leg_x + (_knees[i] as Node3D).rotation.x)
		var own: float = phase + (PI if i == 1 else 0.0)
		var step: Vector2 = Robots.stride_foot(own) * walk * clampf(fwd, 0.0, 1.0) * lerpf(1.0, 1.15, _sprint)
		var roll_foot: float = step.x - 0.25 * _air
		foot.rotation.x = lerpf(level + roll_foot, 0.0, _roll)
		var toe: Node3D = foot.get_node_or_null("Toe")
		if toe != null:
			toe.rotation.x = step.y * (1.0 - _roll)

	# Braços — seguram a arma (o cano vai no antebraço): apontam para onde a câmara olha, contra
	# a inclinação do corpo, e balançam pouco com os passos; a correr levam a arma em baixo; no
	# ar abrem um pouco; a escalar agarram a borda e empurram; na cambalhota, encolhidos.
	var run_pose: float = _sprint * walk
	var hands_up: float = 1.0 - smoothstep(0.35, 0.8, _mantle_p)
	if _arm != null:
		var arm_x: float = clampf(aim_pitch, -0.6, 0.6) * 0.8 * (1.0 - run_pose) - rot.x * 0.8
		arm_x += -sin(phase) * lerpf(0.1, 0.2, _sprint) * walk * fwd - 0.42 * run_pose
		arm_x += sin(_clock * 2.2) * 0.03 * still - 0.25 * tuck + 0.45 * reach + _hit.y * 0.5
		arm_x = lerpf(arm_x, -0.35, _slide)
		arm_x = lerpf(arm_x, lerpf(0.3, 2.3, hands_up), _mantle)
		# A MIRAR: a arma sobe e vem à frente até perto do olho e aponta direita à mira.
		var sight: float = _ease(ads) * (1.0 - _mantle) * (1.0 - _roll)
		arm_x = lerpf(arm_x, clampf(aim_pitch, -0.6, 0.6) - rot.x * 0.8 + 0.05, sight)
		_arm.position = _arm_rest + Vector3(0.0, 0.17, -0.1) * sight
		_arm.rotation.x = lerpf(arm_x, 1.1, _roll)
		_arm.rotation.z = (0.04 * walk + 0.12 * _air + 0.2 * reach + 0.2 * _slide) * (1.0 - _mantle) * (1.0 - _roll) - _hit.x * 0.3
	# A cabeça segue a mira; o cano vai com os braços e só desliza no recuo.
	if _head != null:
		_head.rotation.x = lerpf(clampf(aim_pitch * 0.45, -0.35, 0.35) - rot.x * 0.6, 0.5, _roll) + _hit.y * 0.35 - 0.12 * _ease(ads)
		_head.rotation.y = -rot.y * 0.8 + sin(_clock * 0.8) * 0.05 * still - _turn * 0.05 * still
		_head.rotation.z = -rot.z * 0.5 + _hit.x * 0.4
	if _gun != null:
		_gun.set_meta("kick", kick)
	Robots.pose_rig(body, float(body.get_meta("deploy", 1.0)))
	Robots.carry_gun(body)

static func _ease(t: float) -> float:
	var c: float = clampf(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)
