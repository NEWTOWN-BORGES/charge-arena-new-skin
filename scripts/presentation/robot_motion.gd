extends RefCounted
## O animador dos robôs novos (o corpo em juntas do Robots._build_limbs): dá-lhes os movimentos de um jogo de tiros.
##
## - parado: respira, passa o peso de uma perna para a outra, olha em volta e tem as suas manias (robot_clips.gd);
## - anda, corre e dispara a correr em qualquer direção: a bacia vira-se para onde vai e o tronco continua a apontar;
## - roda no lugar aos passinhos, com os pés plantados até ter mesmo de os mudar;
## - agacha-se, anda agachado, desliza, salta (sobe, cai e aterra, leve ou de herói), rebola e escala;
## - a disparar estica o braço da arma em frente, à altura do ombro, com a outra mão a ampará-la, e recua a cada tiro;
## - mira, estremece ao levar dano, e faz gestos e danças.
##
## As pernas não rodam à sorte: cada pé tem o seu sítio (no chão, preso; no ar, em arco) e o joelho e a anca saem daí
## (IK). O tronco roda na cintura, por cima da bacia, contra as pernas; a cabeça fica firme, a olhar para onde se aponta.
##
## Unidades: tudo no espaço do robô por escalar (metros do modelo); as poses usam o comprimento da perna como medida, por
## isso servem a um BROTO e a um HÉLIO. Frente em -Z, direita em +X; rodar em X positivo é para a frente num braço ou numa
## coxa, e para trás num tronco.

const Robots = preload("res://scripts/presentation/robots.gd")
const Clips = preload("res://scripts/presentation/robot_clips.gd")
const Forms = preload("res://scripts/presentation/shot_forms.gd")
const SHOT_TIME := 0.45           # quanto dura o gesto de um disparo
const Smear = preload("res://scripts/presentation/robot_smear.gd")
const GRAVITY := 9.8
const CADENCE := 2.7          # voltas por segundo, no máximo: um robô baixo estica o passo em vez de zumbir
const PAD_FOLLOW := 0.38      # quanto a ombreira vai atrás do braço
# A correr, a passada fica presa na pose mais aberta (as duas pernas no ar) e passa à seguinte num estalo, com os membros
# desfeitos em arcos (robot_smear.gd).
const SNAP := 0.27            # que parte de cada passo dura o estalo
const DRIFT := 0.20           # quanto do caminho se faz enquanto está presa: nunca fica parada de todo
const SNAP_FROM := -0.10      # a fase em que o estalo começa (0 = o pé a assentar)
const SNAP_CADENCE := 1.95    # voltas por segundo, no máximo, aos estalos: a pose tem de se ver

## Uma pose do corpo todo. Os deslocamentos são em pernas (1 = da anca ao tornozelo).
class Pose:
	var at := Vector3.ZERO          # a bacia: quanto sai do sítio de estar de pé
	var hips := Vector3.ZERO        # e quanto roda
	var chest := Vector3.ZERO       # o tronco, em relação ao robô (e não à bacia)
	var head := Vector3.ZERO        # a cabeça, também em relação ao robô
	var arm_l := Vector3.ZERO       # ombros: x à frente, y torcido para dentro, z para fora
	var arm_r := Vector3.ZERO
	var bend_l := 0.2               # cotovelos: 0 = direito
	var bend_r := 0.2
	var hand_l := Vector3.ZERO
	var foot_l := Vector3.ZERO      # tornozelos: quanto saem do sítio de estar de pé
	var foot_r := Vector3.ZERO
	var sole_l := Vector3.ZERO      # pés: x ponta para cima, y ponta para fora
	var sole_r := Vector3.ZERO
	var toe_l := 0.0                # dedos dobrados para cima
	var toe_r := 0.0
	var whirl := 0.0                # o robô inteiro à roda (uma dança)

	func mix(o: Pose, t: float) -> void:
		if t <= 0.0:
			return
		at = at.lerp(o.at, t)
		hips = hips.lerp(o.hips, t)
		chest = chest.lerp(o.chest, t)
		head = head.lerp(o.head, t)
		arm_l = arm_l.lerp(o.arm_l, t)
		arm_r = arm_r.lerp(o.arm_r, t)
		bend_l = lerpf(bend_l, o.bend_l, t)
		bend_r = lerpf(bend_r, o.bend_r, t)
		hand_l = hand_l.lerp(o.hand_l, t)
		foot_l = foot_l.lerp(o.foot_l, t)
		foot_r = foot_r.lerp(o.foot_r, t)
		sole_l = sole_l.lerp(o.sole_l, t)
		sole_r = sole_r.lerp(o.sole_r, t)
		toe_l = lerpf(toe_l, o.toe_l, t)
		toe_r = lerpf(toe_r, o.toe_r, t)

	func clear() -> void:
		at = Vector3.ZERO
		hips = Vector3.ZERO
		chest = Vector3.ZERO
		head = Vector3.ZERO
		arm_l = Vector3.ZERO
		arm_r = Vector3.ZERO
		bend_l = 0.2
		bend_r = 0.2
		hand_l = Vector3.ZERO
		foot_l = Vector3.ZERO
		foot_r = Vector3.ZERO
		sole_l = Vector3.ZERO
		sole_r = Vector3.ZERO
		toe_l = 0.0
		toe_r = 0.0
		whirl = 0.0

var body: Node3D
var style: Dictionary = {}
var phase := 0.0            # o ciclo da passada, em radianos (uma volta = dois passos; 0 = o pé direito a assentar)
var steps := 0              # passos dados (o pó e o som acertam por aqui)
var snap := true            # corre em estalos; false = a passada contínua
var smear: RefCounted       # os arcos do estalo
## Escritos por quem manda, antes de cada update:
var turn_rate := 0.0        # a rodar (rad/s, + = para a esquerda)
var mantle_t := -1.0        # a escalar: progresso 0..1 (-1 = não)
var roll_t := -1.0          # cambalhota: progresso 0..1 (-1 = não)
var kick := 0.0             # recuo do cano (m)
var punch := 0.0            # visto de perto (o PC em 3.ª pessoa): 1 = o corpo todo leva o coice e firma-se para disparar
var ads := 0.0              # a mirar: 0..1
var aim_yaw := 0.0          # para onde aponta em relação ao corpo (+ = para a esquerda)
var stun := 0.0             # atordoado: 0..1
const CUT_TIME := 0.125     # quanto dura um golpe, de um lado ao outro (menos, se vier outro logo a seguir)
const CUT_HOLD := 0.26      # e quanto fica a lâmina onde acabou, à espera do seguinte
var cheer := 0.0            # a festejar aos saltos: 0..1
var sag := 0.0              # derrotado, cabisbaixo: 0..1
var kneel := 0.0            # e de joelho em terra: 0..1
## O cenário (cenario.gd): `stage` (pose, dt, este animador) mexe na pose a cada imagem; cada mão vai a um sítio do mundo
## (`grab_l`, `grab_r`) com a força `..._w`, e a cabeça olha para `gaze`. As forças gastam-se em cada update: quem as quer
## volta a dizê-las.
var stage := Callable()
var loose := 0.0            # 1 = o ECLIPSE larga a pose do vazio e mexe o braço esquerdo como os outros
var own := 0.0              # 1 = a pose manda também no antebraço da arma (a luta, scripts/fight): não aponta sozinho em frente
var grab_l := Vector3.ZERO
var grab_l_w := 0.0
var grab_r := Vector3.ZERO
var grab_r_w := 0.0
var gaze := Vector3.ZERO
var gaze_w := 0.0
var miss := Vector2.ZERO           # quanto faltou à mão esquerda e à direita para chegarem ao que agarram (m; os testes leem-no)

# O corpo
var _legs: Array = []
var _knees: Array = []
var _feet: Array = []
var _toes: Array = []
var _hip: Array = []
var _hinge: Array = []
var _thigh := 0.45
var _shin := 0.45
var _long := 0.9
var _ankle := 0.12
var _middle := Vector3.ZERO         # entre as ancas
var _waist := Vector3.ZERO
var _tall := 1.8
var _head: Node3D
var _arms: Node3D
var _pelvis: Node3D
var _pads: Array = []
var _upper: Array = []
var _fore_l: Node3D
var _hand_l: Node3D
var _fore_r: Node3D
var _gun: Node3D
var _barrel := Vector3(0, 0, -1)
var _elbow := Vector3.ZERO
var _held := false                  # o antebraço esquerdo já vem erguido do modelo (o ECLIPSE)
var _bent := 0.0                    # e quanto: a dobra do cotovelo no modelo
var _hull: Array = []               # as peças do corpo que tocam no chão a rebolar: [malha, meio, meios lados]

# O que se vai seguindo
var _clock := 0.0
var _shown := 0.0                   # a fase que se vê: a da passada, presa e solta aos estalos
var _snapping := 9.0                # há quanto do estalo se partiu (0 a 1; mais = já passou)
var _bound := 0.0                   # quanto corre aos saltos
var _pace_of := 0                   # o passo em que vai o estalo
var _fresh := false
var _seed := 0.0
var _speed := 0.0
var _dir := Vector3(0, 0, -1)
var _back := false                  # a correr de costas
var _turned := 0.0                  # quanto a bacia está virada para o caminho
var _last := Vector3.ZERO
var _push := Vector3.ZERO           # a aceleração, alisada: arranca inclinado, trava para trás
var _air := 0.0
var _rise := 0.0
var _crouch := 0.0
var _slide := 0.0
var _mantle := 0.0
var _mantle_p := 0.0
var _roll := 0.0
var _roll_p := 0.0
var _drop := 0.0                    # a mola do aterrar
var _drop_v := 0.0
var _hero := 0.0                    # aterragem pesada: mão no chão
var _hit := Vector2.ZERO
var _hit_v := Vector2.ZERO
var _turn := 0.0
var _plant := [0.0, 0.0]            # quanto cada pé ficou para trás ao rodar no lugar
var _step := [-1.0, -1.0]           # e o passinho que o traz de volta
var _step_from := [0.0, 0.0]
var _fight := 0.0                   # a disparar: 1 enquanto dispara e um pouco depois
var _cut_t := 9.0                   # há quanto tempo partiu o golpe
var _cut_len := CUT_TIME
var _cut_from := 1.0                # de que lado: 1 = da direita
var _swing := 0.0                   # onde vai a lâmina: 1 = toda à direita, 0 = em frente, -1 = toda à esquerda
var _lift := 0.0                    # e a que altura aponta (rad)
var _edge := 0.0                    # 1 = a cortar; 0 = a lâmina aponta em frente, como uma arma
var _shot_t := 9.0                  # há quanto tempo disparou (quem não corta)
var _shot_form := 0
var _shot_side := 1.0               # cada disparo roda para um lado
var _hold := 0.0                    # quanto a mão esquerda ampara a arma
var _calm := 9.0
var _look := Vector2.ZERO
var _look_to := Vector2.ZERO
var _look_in := 1.0
var _jerk := Vector3.ZERO           # os espasmos dos corrompidos
var _jerk_in := 2.0
var _p := Pose.new()
var _q := Pose.new()

# Os gestos (robot_clips.gd)
var clip := ""
var _clip_t := 0.0
var _clip_w := 0.0
var _clip_loop := false
var _still := 0.0                   # há quanto tempo está parado
var _next_habit := 5.0
var _habit := 0

func _init(p_body: Node3D) -> void:
	body = p_body
	var limbs: Dictionary = body.get_meta("limbs")
	style = Clips.style_of(int(body.get_meta("robot_skin", 0)))
	_seed = fposmod(float(hash(String(body.get_meta("design_signature", "")))) * 0.001, 20.0)
	for side in ["LegL", "LegR"]:
		var leg: Node3D = body.get_node(side)
		var knee: Node3D = leg.get_node("Knee")
		var foot: Node3D = knee.get_node("Ankle")
		var toe: Node3D = foot.get_node_or_null("Toe")
		_legs.append(leg)
		_knees.append(knee)
		_feet.append(foot)
		_toes.append(toe)
		_hip.append(leg.position)
		_hinge.append(toe.position if toe != null else Vector3(0, -0.08, -0.1))
	_thigh = -(_knees[0] as Node3D).position.y
	_shin = -(_feet[0] as Node3D).position.y
	_long = _thigh + _shin
	_ankle = maxf((_hip[0] as Vector3).y - _long, 0.02)
	_middle = ((_hip[0] as Vector3) + (_hip[1] as Vector3)) * 0.5
	_waist = _vec(limbs.waist)
	_head = body.get_node_or_null("Head")
	_arms = body.get_node("Arm")
	_pelvis = body.get_node("Pelvis")
	_pads = [body.get_node("PadL"), body.get_node("PadR")]
	_upper = [_arms.get_node("UpperL"), _arms.get_node("UpperR")]
	_fore_l = _upper[0].get_node("ForeL")
	_hand_l = _fore_l.get_node("HandL")
	_fore_r = _arms.get_node_or_null("RForearm")
	_gun = body.get_node_or_null("Gun")
	if _gun != null:
		_barrel = _gun.get_meta("rig_axis", _barrel)
	_elbow = _vec(limbs.elbow_r) - _arms.position
	_tall = _vec(limbs.shoulder_r).y * 1.22
	var upper: Vector3 = _vec(limbs.elbow_l) - _vec(limbs.shoulder_l)
	var lower: Vector3 = _vec(limbs.wrist_l) - _vec(limbs.elbow_l)
	_held = upper.angle_to(lower) > 0.9
	_bent = atan2(-lower.z, -lower.y) - atan2(-upper.z, -upper.y)
	_next_habit = 4.0 + fposmod(_seed, 4.0)

static func can(p_body: Node3D) -> bool:
	return p_body != null and p_body.has_meta("limbs") and p_body.has_node("LegL/Knee/Ankle")

## O animador deste robô (fica guardado nele), ou null se for dos antigos, sem juntas.
static func of(p_body: Node3D) -> RefCounted:
	if p_body == null:
		return null
	if p_body.has_meta("motion"):
		return p_body.get_meta("motion")
	if not can(p_body):
		return null
	var mover = new(p_body)
	p_body.set_meta("motion", mover)
	return mover

static func _vec(v: Array) -> Vector3:
	return Vector3(float(v[0]), float(v[1]), float(v[2]))

# ======================================================================================
# O que acontece ao robô
# ======================================================================================
## Pancada ao aterrar (0..1; mais de 1 numa aterragem pesada, com a mão no chão).
func land(impact: float) -> void:
	_drop_v += clampf(impact, 0.0, 1.6) * 26.0
	if impact > 1.05 and _speed < 1.0:
		_hero = 1.0

## Levou dano. `from`: de onde veio, no plano do robô (x = direita, y = frente).
func hit(from: Vector2, strength: float) -> void:
	var push: Vector2 = from.normalized() if from.length() > 0.01 else Vector2(0, 1)
	var s: float = clampf(strength, 0.0, 1.5)
	_hit_v += push * s * 11.0
	_drop_v += s * 6.0

## Começa um gesto ou uma dança; "" acaba o que estiver a fazer.
## Quem traz uma lâmina corta o ar, uma vez de cada lado e sempre de cima para baixo. Devolve o lado de onde parte o golpe
## (1 = da direita, -1 = da esquerda).
func cut() -> float:
	_cut_from = signf(_swing) if absf(_swing) > 0.45 and _edge > 0.3 else 1.0
	_cut_len = clampf(_cut_t * 0.72, 0.045, CUT_TIME)
	_cut_t = 0.0
	_edge = 1.0
	_swing = _cut_from
	return _cut_from

## Quem não corta também se mexe a sério a disparar: um gesto por forma do disparo (shot_forms.gd), com o lado a alternar.
func fire(form: int) -> void:
	_shot_side = -_shot_side
	_shot_form = form
	_shot_t = 0.0

func _shot_pose(p: Pose, w: float) -> void:
	var t: float = _shot_t
	var s: float = _shot_side
	var kickback: float = exp(-t * 10.0) * w                            # o coice: chega de uma vez e vai-se
	var thrust: float = sin(clampf(t / 0.30, 0.0, 1.0) * PI) * w        # o gesto de atirar: vai e volta
	match _shot_form:
		Forms.BURST:
			var heavy: float = kickback * float(style.get("recoil", 1.0))
			p.chest += Vector3(0.20, 0.32 * s, 0.09 * s) * heavy          # o ombro vai atrás, ora um ora outro
			p.hips.y += 0.14 * s * heavy
			p.at += Vector3(0.030 * s, -0.045, 0.085) * heavy             # e o peso salta para trás
			p.arm_r.x += 0.30 * heavy                                     # o cano sobe
			p.bend_r += 0.22 * heavy
			p.head.x -= 0.12 * heavy
		Forms.DRILL:       # BIGORNA: puxa o peso atrás e atira-o com o corpo todo
			var back: float = sin(clampf(t / 0.12, 0.0, 1.0) * PI) * w
			var push: float = sin(clampf((t - 0.08) / 0.34, 0.0, 1.0) * PI) * w
			p.chest += Vector3(0.16 * back - 0.32 * push, -0.28 * s * push, 0.0)
			p.hips.y -= 0.18 * s * push
			p.at += Vector3(0.0, -0.07 * push, 0.06 * back - 0.14 * push)
		Forms.NEEDLE:      # BATIDA: uma estocada de esgrima
			p.arm_r = p.arm_r.lerp(Vector3(1.60, 0.0, 0.05), thrust)
			p.bend_r = lerpf(p.bend_r, 0.05, thrust)
			p.chest += Vector3(-0.18, 0.36 * s, 0.0) * thrust
			p.at.z -= 0.13 * thrust
		Forms.HOOK:        # GANCHO: arremessa com o ombro, como quem lança a âncora
			var wind: float = sin(clampf(t / 0.14, 0.0, 1.0) * PI) * w
			var heave: float = sin(clampf((t - 0.10) / 0.32, 0.0, 1.0) * PI) * w
			p.arm_r.x += 0.45 * heave - 0.50 * wind
			p.chest += Vector3(-0.18 * heave, 0.45 * wind - 0.42 * heave, -0.08 * heave)
			p.hips.y += 0.20 * wind - 0.22 * heave
			p.at += Vector3(0.0, -0.05 * heave, 0.07 * wind - 0.09 * heave)
		Forms.LEAF:        # BROTO: um lançar de pulso, de um lado ao outro, com um saltinho
			p.arm_r += Vector3(0.20, 0.0, 0.85 * s) * thrust
			p.chest += Vector3(-0.08, -0.44 * s, 0.07 * s) * thrust
			p.at.y += 0.06 * thrust

func _cutting(dt: float) -> void:
	if _cut_t > 5.0:
		return
	_cut_t += dt
	if _cut_t < _cut_len:
		var x: float = _cut_t / _cut_len
		x = 1.0 - (1.0 - x) * (1.0 - x)
		_swing = lerpf(_cut_from, -_cut_from, x)
		_lift = lerpf(0.55, -0.32, x)
	else:
		_swing = -_cut_from * (1.0 + 0.10 * exp(-(_cut_t - _cut_len) * 14.0))
		_lift = move_toward(_lift, 0.42, dt * 3.4)          # sobe outra vez, para o golpe seguinte também vir de cima
		if _cut_t > _cut_len + CUT_HOLD:
			_edge = move_toward(_edge, 0.0, dt * 4.5)
			if _edge <= 0.0:
				_swing = 0.0
				_cut_t = 9.0

func play(name: String, loop: bool = false) -> void:
	if name != "" and not Clips.CLIPS.has(name):
		return
	if name == "":
		_clip_loop = false
		if clip != "":
			_clip_t = maxf(_clip_t, float(Clips.CLIPS[clip].len) - 0.2)
		return
	clip = name
	_clip_t = 0.0
	_clip_loop = loop

## Quieto para a fotografia (os cartões e os retratos): de pé, a olhar em frente, sem manias nem espasmos.
func pose_for_photo() -> void:
	_look_in = 1e9
	_look_to = Vector2.ZERO
	_next_habit = 1e9
	_jerk_in = 1e9
	for i in 30:
		update(1.0 / 60.0, Vector3.ZERO, true, 0.0, false, 0.0)

## A velocidade (m/s) de um andamento, à medida das pernas deste robô: 0,5 = andar, 1,3 = correr, 2,5 = a fundo.
func speed_at(pace: float) -> float:
	return pace * sqrt(GRAVITY * _long) * body.scale.y

func playing() -> bool:
	return clip != ""

## Um gesto que precisa da mão direita livre: quem manda recolhe a arma entretanto.
func wants_hand() -> bool:
	return clip != "" and bool(Clips.CLIPS[clip].get("hand", false))

# ======================================================================================
# A cada imagem
# ======================================================================================
## velocity: no espaço do robô (x = direita, -z = frente, y = vertical), em metros do mundo. aim_pitch: + = para cima.
func update(dt: float, velocity: Vector3, grounded: bool, crouch: float, sliding: bool, aim_pitch: float) -> void:
	dt = minf(dt, 0.1)
	_clock += dt
	var size: float = maxf(body.scale.y, 0.01)
	var v: Vector3 = velocity / size
	_follow(dt, v, grounded, crouch, sliding)
	var pace: float = _speed / sqrt(GRAVITY * _long)          # 0,5 a andar, 1 a correr devagar, 2 e mais a fundo
	var run: float = smoothstep(0.55, 1.25, pace)
	var sprint: float = smoothstep(1.55, 2.6, pace)
	var move: float = smoothstep(0.03, 0.28, pace) * (1.0 - _air) * (1.0 - _slide)
	var stride: float = _long * (0.95 + 1.35 * pace)
	_bound = smoothstep(0.85, 1.25, pace) * (1.0 - _air) * (1.0 - _slide) * (1.0 - _roll) * (1.0 - _mantle) * (1.0 - smoothstep(0.1, 0.5, _crouch)) if snap else 0.0
	var beat: float = minf(_speed / maxf(stride, 0.1), lerpf(CADENCE, SNAP_CADENCE, _bound) * float(style.get("cadence", 1.0)))
	var reach: float = lerpf(lerpf(0.42, 0.80, smoothstep(0.0, 0.45, pace)), 1.02 + 0.14 * _bound, run) * (1.0 - 0.22 * _crouch)
	var duty: float = clampf(reach * _long * beat / maxf(_speed, 0.05), 0.24, 0.64) if _speed > 0.05 else 0.6
	var before: int = int(floor(_shown / PI))
	if grounded and not sliding and _roll < 0.01:
		phase += TAU * beat * dt
	_snap()
	if int(floor(_shown / PI)) > before:
		steps += 1
	_stand(_p, dt, 1.0 - move)
	if move > 0.001:
		_stride(_q, run, sprint, reach, duty)
		_p.mix(_q, move)
	_low(_p, move)
	if _air > 0.001:
		_jump(_q, run)
		_p.mix(_q, _air)
	if _slide > 0.001:
		_skid(_q)
		_p.mix(_q, _slide)
	if _mantle > 0.001:
		_climb(_q)
		_p.mix(_q, _mantle)
	_absorb(_p)
	_weapon(_p, dt, aim_pitch, sprint * move)
	if punch > 0.0:
		_firm(_p, move)
	_gesture(_p, dt, move)
	if stage.is_valid():
		stage.call(_p, dt, self)
	_shake(_p, dt)
	var spin := Transform3D.IDENTITY
	if _roll > 0.001:
		_ball(_q)
		_p.mix(_q, _roll)
		spin = _tumble()
	if _p.whirl != 0.0:
		spin = Transform3D(Basis(Vector3.UP, _p.whirl), Vector3.ZERO) * spin
	_apply(_p, spin, aim_pitch, sprint * move)
	if _roll > 0.001:
		_touch_ground()
	if _bound > 0.0 or smear != null:
		if smear == null:
			smear = Smear.new()
		smear.follow(self, _snapping, _fresh, _bound)

## A fase que se vê. Cada passo começa pelo estalo, que faz quase todo o caminho, e o resto do tempo é a pose aberta, a
## andar devagarinho no mesmo sentido.
func _snap() -> void:
	var most: float = DRIFT * SNAP * 0.5 + (1.0 - DRIFT) * 0.5
	var at: float = (phase - SNAP_FROM) / PI - most + SNAP * 0.5
	var step: int = int(floor(at))
	var done: float = at - step
	var way: float = DRIFT * done + (1.0 - DRIFT) * smoothstep(0.0, SNAP, done)
	_shown = lerpf(phase, SNAP_FROM + PI * (step + way), _bound)
	_snapping = done / SNAP
	_fresh = step != _pace_of
	_pace_of = step

## Alisa tudo o que manda no corpo.
func _follow(dt: float, v: Vector3, grounded: bool, crouch: float, sliding: bool) -> void:
	var flat := Vector3(v.x, 0, v.z)
	var speed: float = flat.length() if grounded or _air < 0.5 else _speed
	_speed = lerpf(_speed, speed, minf(dt * 11.0, 1.0))
	if speed > 0.25:
		_dir = _dir.lerp(flat / maxf(flat.length(), 0.01), minf(dt * 9.0, 1.0))
		if _dir.length() < 0.05:
			_dir = flat.normalized()
	var gain: Vector3 = (flat - _last) / maxf(dt, 0.001)
	_last = flat
	_push = _push.lerp(gain.limit_length(30.0), minf(dt * 7.0, 1.0))
	# Para que lado se vira a bacia: até aos lados corre de frente; daí para trás corre de costas.
	var way: float = atan2(_dir.x, -_dir.z)
	_back = absf(way) > (1.35 if _back else 1.95)
	var face: float = wrapf(way - PI, -PI, PI) if _back else way
	var moving: float = smoothstep(0.1, 1.0, _speed)
	_turned = lerpf(_turned, -clampf(face, -1.05, 1.05) * moving, minf(dt * 9.0, 1.0))
	_air = move_toward(_air, 0.0 if grounded else 1.0, dt * (11.0 if grounded else 8.0))
	_rise = lerpf(_rise, clampf(v.y / 5.0, -1.0, 1.0), minf(dt * 9.0, 1.0))
	_crouch = lerpf(_crouch, crouch, minf(dt * 11.0, 1.0))
	_slide = lerpf(_slide, 1.0 if sliding else 0.0, minf(dt * 13.0, 1.0))
	_mantle = lerpf(_mantle, 1.0 if mantle_t >= 0.0 else 0.0, minf(dt * 16.0, 1.0))
	if mantle_t >= 0.0:
		_mantle_p = mantle_t
	_roll = 1.0 if roll_t >= 0.0 else move_toward(_roll, 0.0, dt * 7.0)
	if roll_t >= 0.0:
		_roll_p = roll_t
	_turn = lerpf(_turn, clampf(turn_rate, -7.0, 7.0), minf(dt * 9.0, 1.0))
	_hero = move_toward(_hero, 0.0, dt * 1.7)
	# As molas do aterrar e da pancada, criticamente amortecidas.
	var h: float = minf(dt, 0.04)
	_drop_v += (-_drop * 150.0 - _drop_v * 24.0) * h
	_drop = clampf(_drop + _drop_v * h, -0.15, 1.2)
	_hit_v += (-_hit * 170.0 - _hit_v * 21.0) * h
	_hit += _hit_v * h
	# Rodar no lugar: os pés ficam plantados até estarem torcidos demais, e então dão um passinho, um de cada vez.
	var still: bool = _speed < 0.35 and grounded
	for i in 2:
		if not still:
			_plant[i] = lerpf(_plant[i], 0.0, minf(dt * 10.0, 1.0))
			_step[i] = -1.0
			continue
		if _step[i] >= 0.0:
			_step[i] += dt / 0.24
			_plant[i] = lerpf(_step_from[i], clampf(_turn * 0.10, -0.3, 0.3), _ease(_step[i]))
			if _step[i] >= 1.0:
				_step[i] = -1.0
				steps += 1
			continue
		_plant[i] -= turn_rate * dt
		if absf(_plant[i]) > (0.42 if i == (1 if _turn < 0.0 else 0) else 0.62) and _step[1 - i] < 0.0:
			_step[i] = 0.0
			_step_from[i] = clampf(_plant[i], -1.1, 1.1)

# ---- parado ----
func _stand(p: Pose, dt: float, w: float) -> void:
	p.clear()
	var slow: float = float(style.get("calm", 1.0))
	var breath: float = sin(_clock * 1.9 * slow + _seed)
	var sway: float = sin(_clock * 0.62 * slow + _seed) + 0.35 * sin(_clock * 1.07 * slow + _seed * 2.0)
	sway = clampf(sway * 1.3, -1.0, 1.0) * float(style.get("sway", 1.0))
	var wide: float = float(style.get("stance", 0.0))
	p.at = Vector3(0.040 * sway, -0.022 - 0.012 * absf(sway) + 0.004 * breath, 0.0)
	p.hips = Vector3(0.0, 0.045 * sway, 0.050 * sway)
	p.chest = Vector3(float(style.get("hunch", 0.0)) + 0.014 * breath, -0.050 * sway, -0.030 * sway)
	p.foot_l = Vector3(-0.030 - wide, 0.0, -0.060)
	p.foot_r = Vector3(0.030 + wide, 0.0, 0.050)
	p.sole_l = Vector3(0.0, 0.14, 0.0)
	p.sole_r = Vector3(0.0, 0.24, 0.0)
	var out: float = float(style.get("arms", 0.10))
	p.arm_l = Vector3(0.05 + 0.02 * breath, 0.22, out + 0.012 * breath)
	p.arm_r = Vector3(0.02 - 0.02 * breath, 0.22, out + 0.012 * breath)
	p.bend_l = 0.32 + 0.02 * breath
	p.bend_r = 0.32 - 0.02 * breath
	# Os olhos passeiam: de tantos em tantos segundos fixa outro sítio.
	_look_in -= dt
	if _look_in <= 0.0:
		_look_in = randf_range(1.4, 3.8) / slow
		_look_to = Vector2(randf_range(-0.55, 0.55), randf_range(-0.10, 0.14)) if randf() < 0.72 else Vector2.ZERO
	_look = _look.lerp(_look_to, minf(dt * 5.0, 1.0))
	var idle: float = w * (1.0 - _fight) * (1.0 - _crouch * 0.5)
	p.head = Vector3(_look.y * idle, _look.x * idle, 0.0)
	p.chest.y += _look.x * 0.18 * idle

# ---- a andar e a correr ----
func _stride(p: Pose, run: float, sprint: float, reach: float, duty: float) -> void:
	p.clear()
	var bounce: float = float(style.get("bounce", 1.0))
	var forth: float = -_dir.z
	var side: float = _dir.x
	var facing: float = cos(atan2(_dir.x, -_dir.z) + _turned)          # 1 = a bacia corre de frente, -1 = de costas
	var mid: float = PI * duty                                          # o meio do apoio do pé direito
	var over: float = cos(_shown - mid)                                  # +1 com o peso na perna direita
	var lift: float = cos(2.0 * _shown - 2.0 * mid)
	p.at = Vector3(over * lerpf(0.034, 0.014, run) * float(style.get("sway", 1.0)),
		-lerpf(0.040, 0.105, run) - 0.020 * sprint + lift * lerpf(0.013, -0.034, run) * bounce, 0.0)
	# Aos estalos, a pose aberta é um salto: o corpo e os pés sobem, e só tocam no chão durante o estalo.
	var leap: float = 0.075 * _bound * bounce * smoothstep(0.1, -0.7, lift)
	p.at.y += leap
	var twist: float = cos(_shown) * lerpf(0.10, 0.15, run) * signf(facing)
	p.hips = Vector3(-(0.03 + 0.09 * run + 0.07 * sprint) * facing, _turned + twist, over * lerpf(0.060, 0.040, run))
	# O tronco: inclina-se para onde vai, torce contra as pernas e continua virado para onde se aponta.
	var pump: float = cos(_shown) * lerpf(0.09, 0.19, run) * (1.0 - 0.6 * _fight)
	p.chest = Vector3(-(0.03 + 0.15 * run + 0.13 * sprint) * forth + float(style.get("hunch", 0.0)) * 0.8 + 0.02 * lift * run,
		_turned * 0.16 - pump, -side * 0.10 * run + over * 0.020)
	p.chest.x += float(style.get("lean", 0.0)) * sprint
	p.head = Vector3.ZERO
	# Cada pé no seu ponto do ciclo.
	for i in 2:
		var q: float = fposmod(_shown / TAU + (0.5 if i == 0 else 0.0), 1.0)
		var f: Array = _footfall(q, duty, reach, run, sprint, facing)
		var spot: Vector3 = _dir * float(f[0]) + Vector3(0, float(f[1]) + leap, 0)
		var wide: float = (0.012 + float(style.get("stance", 0.0)) * 0.7) * (-1.0 if i == 0 else 1.0)
		if i == 0:
			p.foot_l = spot + Vector3(wide, 0, 0)
			p.sole_l = Vector3(float(f[2]), 0.05, 0.0)
			p.toe_l = float(f[3])
		else:
			p.foot_r = spot + Vector3(wide, 0, 0)
			p.sole_r = Vector3(float(f[2]), 0.05, 0.0)
			p.toe_r = float(f[3])
	# Os braços, contra as pernas: soltos a andar, dobrados e a bombear a correr.
	var swing: float = lerpf(0.36, 0.78, run) + 0.26 * sprint
	var s: float = cos(_shown) * (1.0 if not _back else -0.6)
	var heavy: float = float(style.get("arms", 0.10))
	p.arm_l = Vector3(lerpf(0.04, 0.08, run) + s * swing, 0.22 + 0.22 * run * maxf(s, 0.0), heavy + 0.05 * run)
	p.arm_r = Vector3(lerpf(0.04, 0.08, run) - s * swing, 0.22 + 0.22 * run * maxf(-s, 0.0), heavy + 0.05 * run)
	p.bend_l = lerpf(0.40, 1.42, run) + s * lerpf(0.16, 0.30, run) + 0.10 * sprint
	p.bend_r = lerpf(0.40, 1.42, run) - s * lerpf(0.16, 0.30, run) + 0.10 * sprint
	if String(style.get("run", "")) == "ninja":        # o FAÍSCA: tronco deitado e braços para trás
		var k: float = sprint * maxf(forth, 0.0)
		p.arm_l = p.arm_l.lerp(Vector3(-1.05 + s * 0.05, 0.0, 0.30), k)
		p.arm_r = p.arm_r.lerp(Vector3(-1.05 - s * 0.05, 0.0, 0.30), k)
		p.bend_l = lerpf(p.bend_l, 0.10, k)
		p.bend_r = lerpf(p.bend_r, 0.10, k)

## Onde está um pé em `q` (0 = assenta à frente): [ao longo do caminho, altura, ponta para cima, dedos], em pernas.
func _footfall(q: float, duty: float, reach: float, run: float, sprint: float, facing: float) -> Array:
	var front: float = reach * lerpf(0.50, 0.43, run)
	var strike: float = lerpf(0.34, 0.12, run) - 0.24 * sprint
	var peel: float = lerpf(0.72, 0.95, run)
	var along: float
	var high := 0.0
	var pitch: float
	var toe: float
	if q < duty:
		var u: float = q / duty
		along = front - reach * u
		var off: float = smoothstep(lerpf(0.55, 0.40, run), 1.04, u)
		pitch = strike * (1.0 - smoothstep(0.0, 0.22, u)) - peel * off
		toe = peel * 0.88 * off
	else:
		var w: float = (q - duty) / (1.0 - duty)
		# O pé sai para trás à velocidade do chão, varre para a frente, passa do ponto e recolhe antes de assentar.
		var m: float = -reach * (1.0 - duty) / duty * lerpf(0.34, 0.50, run)
		var w2: float = w * w
		var w3: float = w2 * w
		along = (2.0 * w3 - 3.0 * w2 + 1.0) * (front - reach) + (w3 - 2.0 * w2 + w) * m + (3.0 * w2 - 2.0 * w3) * front + (w3 - w2) * m
		high = (lerpf(0.085, 0.300, run) + 0.110 * sprint) * pow(maxf(sin(PI * pow(w, 0.86)), 0.0), 1.15)
		var tuck: float = 1.0 + 0.55 * run * sin(PI * minf(w / 0.5, 1.0))
		pitch = -peel * tuck * (1.0 - smoothstep(0.22, 0.78, w)) + strike * smoothstep(0.62, 1.0, w)
		toe = peel * 0.88 * (1.0 - smoothstep(0.0, 0.32, w))
	# De costas e de lado o pé rola muito menos.
	var roll: float = lerpf(-0.30, 1.0, clampf(facing * 0.5 + 0.5, 0.0, 1.0))
	return [along, high, pitch * roll, toe * maxf(facing, 0.0)]

# ---- agachado ----
func _low(p: Pose, move: float) -> void:
	var c: float = _crouch
	if c < 0.001:
		return
	var still: float = 1.0 - move
	p.at += Vector3(0, -0.40 * c, 0.050 * c)
	p.hips.x -= 0.10 * c
	p.chest.x -= 0.30 * c
	p.foot_l += Vector3(-0.030, 0, -0.150) * c * still
	p.foot_r += Vector3(0.030, 0, 0.200) * c * still
	p.sole_r.x -= 0.62 * c * still
	p.toe_r += 0.55 * c * still
	p.arm_l += Vector3(0.18, 0.12, 0.04) * c
	p.arm_r += Vector3(0.10, 0.10, 0.04) * c
	p.bend_l += 0.55 * c
	p.bend_r += 0.55 * c

# ---- no ar ----
func _jump(p: Pose, run: float) -> void:
	p.clear()
	var up: float = smoothstep(-0.35, 0.65, _rise)
	var wide: float = 0.62 + 0.38 * run
	# A subir: um joelho à frente e a outra perna a empurrar atrás. A cair: as pernas procuram o chão.
	p.foot_r = Vector3(0.02, 0.13, 0.06).lerp(Vector3(0.0, 0.40, -0.30 * wide), up)
	p.foot_l = Vector3(-0.02, 0.24, -0.16).lerp(Vector3(0.0, 0.13, 0.34 * wide), up)
	p.sole_r = Vector3(lerpf(-0.42, -0.30, up), 0.05, 0)
	p.sole_l = Vector3(lerpf(-0.20, -0.95, up), 0.05, 0)
	p.toe_l = 0.35 * up
	p.at = Vector3(0, 0.02 * up, 0)
	p.hips = Vector3(lerpf(0.05, -0.10, up), _turned * 0.6 + 0.10 * up, 0.0)
	p.chest = Vector3(lerpf(-0.10, -0.16, up) - 0.10 * run, -0.10 * up, 0.0)
	p.arm_l = Vector3(0.30, 0.0, 1.05).lerp(Vector3(1.10, 0.20, 0.34), up)
	p.arm_r = Vector3(0.10, 0.0, 1.05).lerp(Vector3(-0.55, 0.10, 0.42), up)
	p.bend_l = lerpf(0.55, 1.05, up)
	p.bend_r = lerpf(0.55, 0.85, up)

# ---- a deslizar ----
func _skid(p: Pose) -> void:
	p.clear()
	p.at = Vector3(0, -0.735, 0.22)
	p.hips = Vector3(0.52, -0.16, 0.05)
	p.chest = Vector3(0.24, 0.0, 0.09)
	p.foot_r = Vector3(0.0, 0.03, -0.735)
	p.sole_r = Vector3(0.42, 0.04, 0)
	p.foot_l = Vector3(-0.10, 0.045, 0.02)
	p.sole_l = Vector3(-0.72, 0.30, 0)
	p.toe_l = 0.6
	p.arm_l = Vector3(-0.95, 0.0, 0.42)          # a mão de trás a roçar o chão
	p.bend_l = 0.16
	p.arm_r = Vector3(0.55, 0.20, 0.20)
	p.bend_r = 1.05

# ---- a escalar uma borda ----
func _climb(p: Pose) -> void:
	p.clear()
	var t: float = _mantle_p
	var haul: float = sin(PI * t)
	var push: float = smoothstep(0.42, 0.95, t)
	p.at = Vector3(0, -0.10 * haul, -0.06 * haul)
	p.hips = Vector3(-0.30 * haul, 0.10 * haul, 0)
	p.chest = Vector3(-0.08 - 0.52 * haul, 0, 0)
	p.foot_r = Vector3(0.02, 0.62 * haul, -0.34 * haul)
	p.sole_r = Vector3(-0.12 * haul, 0, 0)
	p.foot_l = Vector3(-0.02, 0.16 * (1.0 - t), 0.20 * (1.0 - t) + 0.12 * haul)
	p.sole_l = Vector3(-0.85 * (1.0 - t), 0, 0)
	p.toe_l = 0.5 * (1.0 - t)
	p.arm_l = Vector3(2.75, 0.10, 0.12).lerp(Vector3(0.35, 0.30, 0.22), push)
	p.arm_r = p.arm_l
	p.bend_l = lerpf(0.25 + 1.2 * smoothstep(0.1, 0.45, t), 0.22, push)
	p.bend_r = p.bend_l
	p.head = Vector3(0.35 * (1.0 - t), 0, 0)

# ---- a cambalhota ----
func _ball(p: Pose) -> void:
	p.clear()
	p.at = Vector3(0, -0.20, 0.04)
	p.hips = Vector3(-0.55, 0, 0)
	p.chest = Vector3(-1.25, 0, 0)
	p.head = Vector3(-1.85, 0, 0)
	p.foot_l = Vector3(0, 0.50, -0.42)
	p.foot_r = Vector3(0, 0.46, -0.36)
	p.sole_l = Vector3(-0.35, 0, 0)
	p.sole_r = Vector3(-0.35, 0, 0)
	p.arm_l = Vector3(1.15, 0.35, 0.10)
	p.arm_r = Vector3(1.15, 0.35, 0.10)
	p.bend_l = 1.75
	p.bend_r = 1.75

## Uma volta para a frente à roda do meio do corpo enrolado.
func _tumble() -> Transform3D:
	return _about(Vector3(0, _tall * 0.44, -0.10 * _long), Basis(Vector3.RIGHT, -TAU * _ease(_roll_p) if _roll >= 1.0 else 0.0))

## A rebolar, assenta sempre no chão: desce ou sobe o corpo até a peça mais baixa lhe tocar (cada uma vale por um ovo do
## seu tamanho; o que baloiça, flutua ou bate asas não conta).
func _touch_ground() -> void:
	if _hull.is_empty():
		var hand: Node = _fore_r.get_node_or_null("RRelaxed") if _fore_r != null else null
		var parts: Array = [body, _head, _pelvis, _pads[0], _pads[1], _upper[0], _upper[1], _fore_l, _hand_l, _fore_r, hand] + _legs + _knees + _feet + _toes
		for part in parts:
			var mesh: MeshInstance3D = part.get_node_or_null("Robot_paint") if part != null else null
			if mesh != null and mesh.mesh != null:
				var box: AABB = mesh.mesh.get_aabb()
				_hull.append([mesh, box.get_center(), box.size * 0.5])
	var home: Node3D = body.get_parent() as Node3D
	if home == null or not body.is_inside_tree():
		return
	var up: Vector3 = home.global_transform.basis.y.normalized()
	var low := INF
	for part in _hull:
		var place: Transform3D = (part[0] as MeshInstance3D).global_transform
		var half: Vector3 = part[2]
		var deep := Vector3(place.basis.x.dot(up) * half.x, place.basis.y.dot(up) * half.y, place.basis.z.dot(up) * half.z)
		low = minf(low, (place * (part[1] as Vector3) - home.global_position).dot(up) - deep.length())
	if low < INF:
		body.position.y += -low / maxf(home.global_transform.basis.y.length(), 0.01) * _roll

# ---- arranques, aterragens, pancadas ----
func _absorb(p: Pose) -> void:
	var ground: float = 1.0 - _air
	# Arranca inclinado para a frente e trava deitado para trás.
	var lean_x: float = clampf(_push.z * 0.012, -0.20, 0.20) * ground * (1.0 - _slide)
	var lean_z: float = clampf(-_push.x * 0.011, -0.18, 0.18) * ground * (1.0 - _slide)
	p.chest += Vector3(lean_x, 0, lean_z)
	p.hips += Vector3(lean_x, 0, lean_z) * 0.4
	# Nas curvas deita-se para dentro.
	p.chest.z += clampf(_turn * 0.045, -0.22, 0.22) * smoothstep(1.5, 5.0, _speed) * ground
	p.hips.z += clampf(_turn * 0.020, -0.10, 0.10) * smoothstep(1.5, 5.0, _speed) * ground
	# Rodar no lugar: a bacia fica entre os pés e o tronco.
	var left: float = (_plant[0] + _plant[1]) * 0.5
	p.hips.y += left * 0.62
	p.chest.y += left * 0.14
	var d: float = maxf(_drop, 0.0)
	p.at.y -= 0.33 * _drop
	p.at.z += 0.05 * d
	p.hips.x -= 0.10 * d
	p.chest.x -= 0.42 * d
	p.head.x += 0.10 * d
	p.arm_l += Vector3(-0.20, 0, 0.42) * d
	p.arm_r += Vector3(-0.20, 0, 0.42) * d
	if _hero > 0.001:
		# A aterragem de herói: um joelho e a mão no chão, o outro braço atrás.
		var h: float = _ease(minf(_hero * 1.8, 1.0))
		var q := Pose.new()
		q.at = Vector3(0, -0.56, 0.08)
		q.hips = Vector3(-0.35, 0.18, 0)
		q.chest = Vector3(-0.92, 0.10, -0.10)
		q.head = Vector3(-0.10, 0, 0)
		q.foot_l = Vector3(-0.10, 0, -0.26)
		q.sole_l = Vector3(0, 0.2, 0)
		q.foot_r = Vector3(0.10, 0.02, 0.34)
		q.sole_r = Vector3(-0.95, 0.1, 0)
		q.toe_r = 0.85
		q.arm_l = Vector3(1.25, 0.10, 0.10)
		q.bend_l = 0.10
		q.arm_r = Vector3(-0.95, 0, 0.55)
		q.bend_r = 0.35
		p.mix(q, h)
	# A pancada: tomba para longe de onde veio, a cabeça dá um esticão ao contrário.
	p.chest.x += _hit.y * 0.55
	p.chest.z += _hit.x * 0.42
	p.hips.x += _hit.y * 0.16
	p.at.z += _hit.y * 0.05
	p.at.x -= _hit.x * 0.05
	p.head.x += _hit.y * 0.35 - _hit_v.y * 0.010
	p.head.z += _hit.x * 0.30
	p.arm_l.z += absf(_hit.x) * 0.5 + absf(_hit.y) * 0.4
	if stun > 0.001:
		p.chest += Vector3(-0.12, 0.10 * sin(_clock * 5.0), 0.16 * sin(_clock * 6.3)) * stun
		p.at += Vector3(0.05 * sin(_clock * 6.3), -0.05, 0) * stun
		p.head += Vector3(-0.22, 0.30 * sin(_clock * 7.0), 0.26 * cos(_clock * 5.2)) * stun
		p.arm_l += Vector3(0, 0, 0.35) * stun
	if cheer > 0.001:
		var hop: float = absf(sin(_clock * 6.6))
		p.at.y += (0.24 * hop - 0.10 * (1.0 - hop)) * cheer
		p.foot_l.y += 0.21 * hop * cheer
		p.foot_r.y += 0.21 * hop * cheer
		p.sole_l.x -= 0.5 * hop * cheer
		p.sole_r.x -= 0.5 * hop * cheer
		p.arm_l = p.arm_l.lerp(Vector3(2.65 + 0.2 * sin(_clock * 13.2), 0, 0.30), cheer)
		p.bend_l = lerpf(p.bend_l, 0.35 + 0.35 * hop, cheer)
		p.head.x += 0.22 * cheer
	if sag > 0.001:
		p.chest.x -= 0.34 * sag
		p.at.y -= 0.05 * sag
		p.head += Vector3(-0.62, 0.22 * sin(_clock * 2.6), 0) * sag
		p.arm_l = p.arm_l.lerp(Vector3(0.36, 0.1, 0.04), sag)
		p.bend_l = lerpf(p.bend_l, 0.10, sag)
	if kneel > 0.001:
		var k: float = _ease(kneel)
		p.at = p.at.lerp(Vector3(0, -0.46, 0.05), k)
		p.hips = p.hips.lerp(Vector3(-0.08, 0, 0), k)
		p.foot_l = p.foot_l.lerp(Vector3(-0.04, 0, -0.34), k)
		p.sole_l = p.sole_l.lerp(Vector3(0, 0.1, 0), k)
		p.foot_r = p.foot_r.lerp(Vector3(0.03, 0.02, 0.46), k)
		p.sole_r = p.sole_r.lerp(Vector3(-1.05, 0, 0), k)
		p.toe_r = lerpf(p.toe_r, 0.9, k)
		p.arm_l = p.arm_l.lerp(Vector3(0.62, 0.35, 0.05), k)
		p.bend_l = lerpf(p.bend_l, 0.75, k)

# ---- a arma ----
func _weapon(p: Pose, dt: float, aim_pitch: float, sprint: float) -> void:
	var deploy: float = _deployed()
	_cutting(dt)
	_calm = 0.0 if kick > 0.004 or ads > 0.3 or _cut_t < _cut_len else _calm + dt
	_fight = lerpf(_fight, 1.0 if _calm < 2.0 and deploy > 0.4 else 0.0, minf(dt * (22.0 if _calm < 0.15 else 3.0), 1.0))
	var armed: float = smoothstep(0.25, 0.85, deploy) * (1.0 - sprint * (1.0 - _fight))
	armed *= (1.0 - _mantle)
	var sight: float = _ease(ads)
	var shoot: float = maxf(_fight, sight)
	var two: float = float(style.get("brace", 0.0))      # 1 = dispara a duas mãos
	# O braço da arma: em descanso, ao lado do peito; a disparar, esticado em frente à altura do ombro; a mirar, à dos olhos.
	# Cada tiro empurra-o um pouco para trás, sem o deixar cair: quem recua a sério é o cano (carry_gun).
	var ready_arm := Vector3(0.10, 0.16, 0.14).lerp(Vector3(1.38, 0.02, 0.03 - 0.60 * two), _fight).lerp(Vector3(1.46, 0.0, -0.60 * two), sight)
	p.arm_r = p.arm_r.lerp(ready_arm + Vector3(p.arm_r.x * 0.16 * (1.0 - shoot) - minf(kick, 0.10) * 2.2, 0, 0), armed)
	p.bend_r = lerpf(p.bend_r, lerpf(1.30, 0.20, shoot), armed)
	if body.has_meta("rig_sheath"):
		# A catana anda às costas: a meio da transformação a mão vai ao punho, por cima do ombro, e puxa-a.
		var reach: float = smoothstep(0.12, 0.40, deploy) * (1.0 - smoothstep(0.62, 0.92, deploy))
		p.arm_r = p.arm_r.lerp(Vector3(2.55, 0.10, 0.30), reach)
		p.bend_r = lerpf(p.bend_r, 2.30, reach)
	# A outra mão vai amparar a arma por baixo (_brace); quem a traz ocupada, ou é largo demais, leva-a à frente do peito.
	_hold = armed * shoot * two * (1.0 - _slide) * (1.0 - _air * 0.5) * (1.0 - _roll)
	if not _held:
		var guard: float = armed * shoot * (1.0 - _slide) * (1.0 - _air * 0.6) * float(style.get("guard", 1.0))
		p.arm_l = p.arm_l.lerp(Vector3(0.62, 0.55, 0.12).lerp(Vector3(0.95, 0.70, 0.02), sight), guard)
		p.bend_l = lerpf(p.bend_l, lerpf(1.22, 1.05, sight), guard)
	# Quem dispara põe-se um pouco de lado (com uma mão, o ombro da arma à frente; com duas, o outro), o tronco acompanha a
	# mira e leva com o recuo.
	p.chest.y += lerpf(0.16, -0.24, two) * shoot * armed
	p.chest.x += clampf(aim_pitch, -0.8, 0.8) * 0.34 * maxf(_fight, 0.35) * (1.0 - _roll) + kick * 0.55
	p.head.x += clampf(aim_pitch, -0.7, 0.7) * 0.8 - kick * 0.25
	p.head.z -= 0.07 * sight
	p.head.y += aim_yaw * 0.7
	if _edge > 0.001:
		# O golpe: o braço estende-se ao passar pela frente, os ombros e as ancas rodam com ele e o corpo vai atrás da lâmina.
		var w: float = _edge * (1.0 - _mantle) * (1.0 - _roll) * smoothstep(0.25, 0.85, deploy)
		var through: float = 1.0 - minf(_swing * _swing, 1.0)
		p.arm_r = p.arm_r.lerp(Vector3(1.46 + 0.42 * _lift, 0.0, 0.34 + 0.92 * _swing), w)
		p.bend_r = lerpf(p.bend_r, lerpf(0.62 if _swing < 0.0 else 0.95, 0.12, through), w)
		p.chest += Vector3(-0.10 * through, -0.54 * _swing, -0.09 * _swing) * w
		p.hips.y -= 0.20 * _swing * w
		p.at += Vector3(-0.030 * _swing, -0.030 * through, -0.080 * through) * w
	if _shot_t < SHOT_TIME:
		_shot_t += dt
		_shot_pose(p, smoothstep(0.25, 0.85, deploy) * (1.0 - _mantle) * (1.0 - _roll))

## De arma apontada: joelhos dobrados, um pé à frente e o tronco por cima da arma; a cada tiro o braço sobe, o ombro vai atrás e o
## peso passa para a perna de trás. A andar de lado, as pernas cruzam por baixo e o tronco fica na mira.
func _firm(p: Pose, move: float) -> void:
	var ready: float = maxf(_fight, _ease(ads)) * (1.0 - _slide) * (1.0 - _air) * (1.0 - _roll) * (1.0 - _mantle) * punch
	if ready <= 0.001:
		return
	var still: float = 1.0 - move
	p.at.y -= (0.050 + 0.020 * move) * ready
	p.at.z -= 0.030 * ready * still
	p.foot_l += Vector3(-0.035, 0, -0.130) * ready * still
	p.foot_r += Vector3(0.045, 0, 0.130) * ready * still
	p.sole_r.y += 0.25 * ready * still
	p.chest.x -= 0.085 * ready
	p.head.x += 0.060 * ready
	var shot: float = clampf(kick, 0.0, 0.14) * ready
	p.at.z += shot * 0.55
	p.arm_r.x += shot * 2.3
	p.bend_r += shot * 3.4
	p.arm_l.x += shot * 1.1
	p.chest.y -= shot * 1.5
	p.chest.x += shot * 1.1
	p.hips.y -= shot * 0.6
	p.head.x -= shot * 0.5

func _deployed() -> float:
	return clampf(float(body.get_meta("deploy", 1.0)), 0.0, 1.0)

# ---- os gestos e as manias ----
func _gesture(p: Pose, dt: float, move: float) -> void:
	var calm: bool = move < 0.05 and _air < 0.05 and _slide < 0.05 and _crouch < 0.15 and _roll < 0.01 and _mantle < 0.01 and _fight < 0.2 and stun <= 0.0
	_still = _still + dt if calm and clip == "" else 0.0
	if clip == "" and calm and sag <= 0.0 and cheer <= 0.0 and _still > _next_habit:
		var habits: Array = style.get("habits", [])
		if not habits.is_empty():
			play(String(habits[_habit % habits.size()]))
			_habit += 1
			_still = 0.0
			_next_habit = randf_range(5.0, 9.0)
	if clip == "":
		return
	var data: Dictionary = Clips.CLIPS[clip]
	var long: float = float(data.len)
	_clip_t += dt * float(data.get("rate", 1.0))
	if _clip_t >= long:
		if _clip_loop and calm:
			_clip_t = fposmod(_clip_t, long)
		else:
			clip = ""
			return
	if not calm and not bool(data.get("moving", false)):
		_clip_loop = false
		_clip_t = maxf(_clip_t, long - 0.2)
	var fade: float = smoothstep(0.0, 0.22, _clip_t) if not _clip_loop or _clip_w < 0.99 else 1.0
	if not _clip_loop:
		fade *= 1.0 - smoothstep(long - 0.24, long, _clip_t)
	_clip_w = fade
	Clips.lay(p, data.tracks, _clip_t, fade, bool(data.get("snap", false)))

# ---- os espasmos de quem perdeu a memória ----
func _shake(p: Pose, dt: float) -> void:
	var glitch: float = float(style.get("glitch", 0.0))
	if glitch <= 0.0:
		return
	_jerk_in -= dt
	if _jerk_in <= 0.0:
		_jerk_in = randf_range(0.05, 0.09) if randf() < 0.55 else randf_range(1.2, 3.6)
		_jerk = Vector3(randf_range(-0.16, 0.16), randf_range(-0.42, 0.42), randf_range(-0.38, 0.38))
	_jerk = _jerk.lerp(Vector3.ZERO, minf(dt * 9.0, 1.0))
	p.head += _jerk * glitch + Vector3(0, 0, 0.10 * glitch * (1.0 - _fight))
	p.chest += _jerk * 0.22 * glitch
	p.arm_l.x += _jerk.y * 0.35 * glitch

# ======================================================================================
# Da pose às juntas
# ======================================================================================
func _apply(p: Pose, spin: Transform3D, aim_pitch: float, sprint: float) -> void:
	var size: float = body.scale.y
	var pelvis: Transform3D = spin * _about(_middle, Basis.from_euler(p.hips), p.at * _long)
	var chest_basis: Basis = spin.basis * Basis.from_euler(p.chest)
	var waist: Vector3 = pelvis * _waist
	var chest := Transform3D(chest_basis, waist - chest_basis * _waist)
	body.transform = Transform3D(chest.basis.scaled(Vector3.ONE * size), chest.origin * size)
	var home: Transform3D = chest.affine_inverse()
	_pelvis.transform = home * pelvis * Transform3D(Basis.IDENTITY, _waist)
	for i in 2:
		_leg(i, p, pelvis, spin, home)
	if _head != null:
		_head.basis = chest_basis.inverse() * spin.basis * Basis.from_euler(p.head)
		if gaze_w > 0.001 and body.is_inside_tree():
			_look_to_gaze()
	# Os braços.
	var left := Basis(Vector3.RIGHT, p.arm_l.x) * Basis(Vector3.BACK, -p.arm_l.z) * Basis(Vector3.UP, -p.arm_l.y)
	var fold: float = p.bend_l
	if _held:          # o ECLIPSE leva o vazio na palma: só larga essa pose para escalar, rebolar e fazer gestos
		var free: float = maxf(maxf(maxf(_mantle, _roll), loose), _clip_w if clip != "" and Clips.CLIPS[clip].tracks.has("arm_l") else 0.0)
		left = Basis.IDENTITY.slerp(left, lerpf(0.30, 1.0, free))
		fold = lerpf((p.bend_l - 0.3) * 0.18, p.bend_l - _bent, free)
	(_upper[0] as Node3D).basis = left
	_fore_l.basis = Basis(Vector3.RIGHT, fold)
	_hand_l.basis = Basis.from_euler(p.hand_l)
	var right := Basis(Vector3.RIGHT, p.arm_r.x) * Basis(Vector3.BACK, p.arm_r.z) * Basis(Vector3.UP, p.arm_r.y)
	(_upper[1] as Node3D).basis = right
	var follow: float = float(style.get("pads", PAD_FOLLOW))
	(_pads[0] as Node3D).basis = Basis.IDENTITY.slerp(left, follow)
	(_pads[1] as Node3D).basis = Basis.IDENTITY.slerp(right, follow)
	if _gun != null:
		_gun.set_meta("kick", kick)
	Robots.pose_rig(body, _deployed())
	if _fore_r != null:
		_right_fore(p, right, chest_basis, aim_pitch, sprint)
		if _hold > 0.01:
			_brace(left, fold)
	miss = Vector2.ZERO
	if body.is_inside_tree():
		if grab_l_w > 0.001:
			_reach(0, grab_l, grab_l_w)
		if grab_r_w > 0.001 and _fore_r != null:
			_reach(1, grab_r, grab_r_w)
	grab_l_w = 0.0
	grab_r_w = 0.0
	gaze_w = 0.0
	Robots.carry_gun(body)

## Um ponto do mundo à volta de um ombro: `dir` no mundo, `k` = quanto se estica o braço (1 = todo). Serve a robôs de
## qualquer tamanho, para os gestos que não agarram nada.
func arm_point(side: int, dir: Vector3, k: float) -> Vector3:
	var shoulder: Vector3 = (_upper[side] as Node3D).position
	var bone: Vector3 = _fore_l.position if side == 0 else _elbow - shoulder
	var long: float = (bone.length() + _hand_l.position.length() + _tall * 0.045) * body.global_transform.basis.get_scale().y
	return _arms.global_transform * shoulder + dir.normalized() * long * k

## A palma da mão esquerda, no mundo.
func palm() -> Vector3:
	return _hand_l.global_transform * Vector3(0, -_tall * 0.045, 0)

## A cabeça vira-se para uma coisa do cenário, até onde o pescoço deixa.
func _look_to_gaze() -> void:
	var there: Vector3 = body.global_transform.affine_inverse() * gaze - _head.position
	if there.length() < 0.05:
		return
	there = there.normalized()
	var yaw: float = clampf(atan2(-there.x, -there.z), -1.15, 1.15)
	var pitch: float = clampf(asin(clampf(there.y, -1.0, 1.0)), -0.65, 0.55)
	_head.basis = _head.basis.orthonormalized().slerp(Basis.from_euler(Vector3(pitch, yaw, 0)), gaze_w)

## Uma mão chega a um ponto do mundo (IK): o ombro e o cotovelo saem daí, com o cotovelo para fora e para baixo.
func _reach(side: int, point: Vector3, weight: float) -> void:
	var upper: Node3D = _upper[side]
	var fore: Node3D = _fore_l if side == 0 else _fore_r
	var out: float = -1.0 if side == 0 else 1.0
	var spot: Vector3 = _arms.global_transform.affine_inverse() * point
	var shoulder: Vector3 = upper.position
	# Os ossos no modelo: do ombro ao cotovelo e daí à palma (a direita é o espelho da esquerda).
	var bone: Vector3 = _fore_l.position if side == 0 else _elbow - shoulder
	var a: float = bone.length()
	var b: float = _hand_l.position.length() + _tall * 0.045
	var line: Vector3 = spot - shoulder
	var far: float = clampf(line.length(), absf(a - b) + 0.02, (a + b) * 0.995)
	if weight > 0.95:
		miss[side] = line.length() - (a + b)
	var way: Vector3 = line.normalized()
	var pole := Vector3(out * 0.55, -1.0, 0.45)
	pole = (pole - way * pole.dot(way)).normalized()
	var open: float = acos(clampf((a * a + far * far - b * b) / (2.0 * a * far), -1.0, 1.0))
	var down: Vector3 = (way * cos(open) + pole * sin(open)).normalized()
	var lower: Vector3 = (way * far - down * a).normalized()
	var bend: Vector3 = lower - down * lower.dot(down)
	if bend.length() < 0.004:
		bend = Vector3(0, 0, -1) - down * -down.z
	var hinge: Vector3 = down.cross(bend.normalized()).normalized()
	var rest: Vector3 = bone.normalized()
	var across: Vector3 = (Vector3.RIGHT - rest * rest.x).normalized()
	var turn: Basis = (Basis(hinge, down, hinge.cross(down)) * Basis(across, rest, across.cross(rest)).inverse()).orthonormalized()
	var fold: float = down.angle_to(lower)
	if side == 0:
		upper.basis = upper.basis.orthonormalized().slerp(turn, weight)
		fore.basis = fore.basis.orthonormalized().slerp(Basis(Vector3.RIGHT, fold - _bent), weight)
	else:
		var was: Vector3 = shoulder + upper.basis * bone
		upper.basis = upper.basis.orthonormalized().slerp(turn, weight)
		var joint: Vector3 = shoulder + upper.basis * bone
		var from: Vector3 = (fore.basis * _barrel).normalized()
		var goal: Vector3 = (spot - joint).normalized()
		var swing := Basis.IDENTITY
		if from.dot(goal) > -0.985:
			swing = Basis(Quaternion.IDENTITY.slerp(Quaternion(from, goal), weight))
		fore.transform = Transform3D(swing, joint) * Transform3D(Basis.IDENTITY, -was) * fore.transform
	(_pads[side] as Node3D).basis = Basis.IDENTITY.slerp(upper.basis.orthonormalized(), float(style.get("pads", PAD_FOLLOW)))

## O antebraço direito, com a arma: vai com o ombro, dobra pelo cotovelo e, com a arma feita, aponta a direito.
func _right_fore(p: Pose, right: Basis, chest_basis: Basis, aim_pitch: float, sprint: float) -> void:
	var shoulder: Vector3 = (_upper[1] as Node3D).position
	var now: Vector3 = _fore_r.basis * _barrel
	var bent: float = atan2(-now.z, -now.y)          # 0 = pendurado, 90 graus = em frente
	var at: Transform3D = _about(shoulder, right) * _about(_elbow, Basis(Vector3.RIGHT, p.bend_r - bent)) * _fore_r.transform
	var weight: float = smoothstep(0.30, 0.90, _deployed()) * (1.0 - sprint * (1.0 - _fight)) * (1.0 - _mantle) * (1.0 - _roll) * (1.0 - _clip_w * float(clip != "")) * (1.0 - own)
	if weight > 0.001:
		var up: float = aim_pitch * lerpf(0.55, 1.0, maxf(_fight, _ease(ads))) + float(style.get("carry", -0.16)) * (1.0 - _fight) * (1.0 - _ease(ads)) - sag * 0.9 + cheer * 1.2 + kick * 0.9
		var yaw: float = aim_yaw + 0.05 * (1.0 - _fight)
		if _edge > 0.001:
			yaw = lerpf(yaw, aim_yaw - 1.80 * _swing, _edge)
			up = lerpf(up, _lift, _edge)
		var want: Vector3 = chest_basis.inverse() * Vector3(-sin(yaw) * cos(up), sin(up), -cos(yaw) * cos(up))
		var dir: Vector3 = (at.basis * _barrel).normalized()
		if dir.dot(want) > -0.98:
			var elbow: Vector3 = at.origin
			at = _about(elbow, Basis(Quaternion.IDENTITY.slerp(Quaternion(dir, want.normalized()), weight))) * at
		if _edge > 0.001:          # a lâmina deita-se: corta com o gume, e de cima vê-se-lhe a face
			at = _about(at.origin, Basis((at.basis * _barrel).normalized(), -_cut_from * PI * 0.5 * _edge * weight)) * at
	_fore_r.transform = at

## O braço esquerdo a amparar a arma: a mão vai ao encontro do antebraço direito, por baixo e do lado de dentro, com o
## cotovelo para fora e para baixo (IK). `left` e `fold`: o ombro e o cotovelo da pose, para onde volta quando a larga.
func _brace(left: Basis, fold: float) -> void:
	var shoulder: Vector3 = (_upper[0] as Node3D).position
	var elbow: Vector3 = _fore_l.position
	var wrist: Vector3 = _hand_l.position
	var a: float = elbow.length()
	var b: float = wrist.length()
	var dir: Vector3 = (_fore_r.basis * _barrel).normalized()
	var under := Vector3.UP - dir * dir.y
	var spot: Vector3 = _fore_r.position + dir * b * 0.62 - under.normalized() * _tall * 0.050 + Vector3.LEFT * _tall * 0.030
	var line: Vector3 = spot - shoulder
	var hold: float = _hold * (1.0 - smoothstep(1.0, 1.25, line.length() / (a + b)))      # os mais largos não lhe chegam
	var far: float = clampf(line.length(), absf(a - b) + 0.02, (a + b) * 0.985)
	var way: Vector3 = line.normalized()
	var pole := Vector3(-0.75, -1.0, 0.15)
	pole = (pole - way * pole.dot(way)).normalized()
	var open: float = acos(clampf((a * a + far * far - b * b) / (2.0 * a * far), -1.0, 1.0))
	var down: Vector3 = (way * cos(open) + pole * sin(open)).normalized()
	var lower: Vector3 = (way * far - down * a).normalized()
	var bend: Vector3 = lower - down * lower.dot(down)
	if bend.length() < 0.01:
		return
	var hinge: Vector3 = down.cross(bend.normalized())
	var rest: Vector3 = elbow.normalized()
	var side: Vector3 = (Vector3.RIGHT - rest * rest.x).normalized()
	var turn: Basis = Basis(hinge, down, hinge.cross(down)) * Basis(side, rest, side.cross(rest)).inverse()
	(_upper[0] as Node3D).basis = left.slerp(turn.orthonormalized(), hold)
	_fore_l.basis = Basis(Vector3.RIGHT, lerpf(fold, down.angle_to(lower) - _bent, hold))
	(_pads[0] as Node3D).basis = Basis.IDENTITY.slerp((_upper[0] as Node3D).basis, float(style.get("pads", PAD_FOLLOW)))

## Uma perna: do sítio da anca ao sítio do tornozelo, com o joelho para a frente.
func _leg(i: int, p: Pose, pelvis: Transform3D, spin: Transform3D, home: Transform3D) -> void:
	var side: float = -1.0 if i == 0 else 1.0
	var off: Vector3 = p.foot_l if i == 0 else p.foot_r
	var sole: Vector3 = p.sole_l if i == 0 else p.sole_r
	var toe: float = p.toe_l if i == 0 else p.toe_r
	var plant: float = _plant[i]
	var yaw: float = _turned * (1.0 - _air * 0.4) * (1.0 - _slide) + plant - side * sole.y
	var tilt := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, sole.x) * Basis(Vector3.BACK, sole.z)
	# O sítio do tornozelo: o de estar de pé, rodado com a bacia, mais o passo; e a rolar pelo calcanhar ou pelos dedos.
	var stand: Vector3 = Basis(Vector3.UP, _turned * (1.0 - _slide) + plant) * Vector3((_hip[i] as Vector3).x, 0, (_hip[i] as Vector3).z)
	var spot: Vector3 = stand + Vector3(0, _ankle, 0) + off * _long
	if _step[i] >= 0.0:
		spot.y += sin(PI * _step[i]) * 0.085 * _long
	var pivot: Vector3 = _hinge[i] if sole.x < 0.0 else Vector3(0, -_ankle, 0.055 * _long / 0.9)
	var flat := Basis(Vector3.UP, yaw)
	spot += flat * pivot - tilt * pivot
	var hip: Vector3 = pelvis * (_hip[i] as Vector3)
	var ankle: Vector3 = spin * spot
	var line: Vector3 = ankle - hip
	var reach: float = clampf(line.length(), _long * 0.24, _long * 0.9992)
	var down: Vector3 = line.normalized() if line.length() > 0.001 else Vector3.DOWN
	var ahead: Vector3 = spin.basis * (Basis(Vector3.UP, lerpf(p.hips.y, yaw, 0.45)) * Vector3(0, 0, -1))
	ahead = ahead + pelvis.basis * Vector3(0, 0.02, 0)
	var up: Vector3 = -down
	var fore: Vector3 = ahead - up * ahead.dot(up)
	fore = fore.normalized() if fore.length() > 0.02 else (pelvis.basis * Vector3(0, 0, -1))
	var base := Basis(fore.cross(up).normalized(), up, -fore)
	var a: float = acos(clampf((_thigh * _thigh + reach * reach - _shin * _shin) / (2.0 * _thigh * reach), -1.0, 1.0))
	var k: float = acos(clampf((_thigh * _thigh + _shin * _shin - reach * reach) / (2.0 * _thigh * _shin), -1.0, 1.0))
	var leg: Basis = base * Basis(Vector3.RIGHT, a)
	var knee: float = -(PI - k)
	(_legs[i] as Node3D).transform = home * Transform3D(leg, hip)
	(_knees[i] as Node3D).rotation = Vector3(knee, 0, 0)
	(_feet[i] as Node3D).basis = (leg * Basis(Vector3.RIGHT, knee)).inverse() * spin.basis * tilt
	if _toes[i] != null:
		(_toes[i] as Node3D).rotation.x = toe

static func _about(centre: Vector3, turn: Basis, shift := Vector3.ZERO) -> Transform3D:
	return Transform3D(turn, centre + shift - turn * centre)

static func _ease(t: float) -> float:
	var c: float = clampf(t, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)
