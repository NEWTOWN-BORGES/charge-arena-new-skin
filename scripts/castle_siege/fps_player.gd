extends CharacterBody3D
## O jogador do Castle Siege na 1ª pessoa, com o robô escolhido no jogo.
##
## Movimento: andar com aceleração e travagem, correr, agachar, deslizar a correr (mais
## depressa a descer), saltar (tempo de coiote, salto carregado antes de aterrar, altura
## variável), controlo no ar, escalar bordas (salta contra um bloco e sobe), cambalhota ao
## cair de alto a correr (guarda a velocidade) e aterragem pesada se cair parado (abranda um
## instante). Câmara: balanço dos passos acertado com os pés do robô, inclinação ao andar de
## lado, afundar ao aterrar, a vista acompanha a cambalhota e a subida, e o campo de visão abre
## a correr e a deslizar. O robô anda por baixo de nós (vê-se a sombra a correr) e a arma dele
## está na mão. V ou o botão da câmara: 3ª pessoa, para ver o robô a mexer-se.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const Gait = preload("res://scripts/castle_siege/robot_gait.gd")
const Intent = preload("res://scripts/castle_siege/siege_input.gd")

const PITCH_LIMIT := 1.45
const VIEWMODEL_SCALE := 0.3                       # pequena e colada à câmara: não atravessa paredes
const VIEWMODEL_SPOT := Vector3(0.31, -0.27, -0.72)  # centro da arma, em tamanho real
const VIEWMODEL_AIM := Vector3(0.06, 0.2, 0.03)    # meio de lado: vê-se o canhão, a apontar para a mira
const SHOULDER := Vector3(0.34, 0.38, 0.0)         # ombro da câmara em 3ª pessoa (dentro da cápsula)
const THIRD_PERSON_DISTANCE := 3.1
const FALL_LIMIT := -12.0

signal stepped(position: Vector3, strength: float)
signal jumped(position: Vector3)
signal landed(position: Vector3, impact: float)
signal slide_started(position: Vector3)
signal mantled(position: Vector3, height: float)
signal rolled(position: Vector3)

var intent = Intent.new()
var team: int = Config.TEAM_BLUE
var skin: int = 0
var yaw: float = 0.0
var pitch: float = 0.0
var third_person: bool = false
var sprinting: bool = false
var crouching: bool = false
var sliding: bool = false
var mantling: bool = false
var rolling: bool = false
var staggered: float = 0.0      # recuperação de uma aterragem pesada (s)
var mantle_count: int = 0
var roll_count: int = 0
var heavy_landings: int = 0

var head: Node3D            # olhar para cima/baixo; balanço e afundar
var rig: Node3D             # inclinação
var arm: SpringArm3D        # 3ª pessoa sem atravessar paredes
var camera: Camera3D
var robot: Node3D
var viewmodel: Node3D
var gait

var _shape: CapsuleShape3D
var _collider: CollisionShape3D
var _vm_pivot: Node3D
var _probes: Dictionary = {}
var _spawn := Vector3.ZERO
var _spawn_yaw := 0.0
var _coyote := 0.0
var _buffer := 0.0
var _slide_time := 0.0
var _was_on_floor := true
var _fall_speed := 0.0
var _mantle_from := Vector3.ZERO
var _mantle_to := Vector3.ZERO
var _mantle_time := 0.0
var _mantle_length := 1.0
var _mantle_low := false
var _mantle_speed := 0.0
var _roll_time := 0.0
var _roll_dir := Vector3.FORWARD
var _eye: float = Config.EYE_STAND
var _bob := 0.0
var _land := 0.0
var _land_v := 0.0
var _tilt := 0.0
var _dip := 0.0
var _turn_rate := 0.0
var _fov: float = Config.FOV
var _sway := Vector2.ZERO
var _look_rate := Vector2.ZERO
var _run_pose := 0.0
var _slide_pose := 0.0
var _vm_jump := 0.0
var _tp := 0.0
var _last_steps := 0

func setup(view, p_team: int, p_skin: int, team_color: Color) -> void:
	team = p_team
	skin = p_skin
	name = "Jogador"
	set_meta("team", team)
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.35
	floor_constant_speed = true
	floor_block_on_wall = true
	_shape = CapsuleShape3D.new()
	_shape.radius = Config.CAPSULE_RADIUS
	_shape.height = Config.STAND_HEIGHT
	_collider = CollisionShape3D.new()
	_collider.shape = _shape
	_collider.position.y = Config.STAND_HEIGHT * 0.5
	add_child(_collider)
	# O robô do jogo, virado para -Z como o jogador.
	robot = Node3D.new()
	robot.name = "Robo"
	add_child(robot)
	Robots.build(view, robot, skin, team_color)
	gait = Gait.new(robot)
	# Câmara: cabeça (inclinação vertical) → balanço → braço de mola → câmara.
	head = Node3D.new()
	head.name = "Cabeca"
	head.position.y = Config.EYE_STAND
	add_child(head)
	rig = Node3D.new()
	rig.name = "Balanco"
	head.add_child(rig)
	arm = SpringArm3D.new()
	arm.name = "BracoCamara"
	arm.spring_length = 0.0
	arm.margin = 0.12
	var probe := SphereShape3D.new()
	probe.radius = 0.22
	arm.shape = probe
	arm.add_excluded_object(get_rid())
	rig.add_child(arm)
	camera = Camera3D.new()
	camera.name = "Camara"
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = Config.FOV
	camera.near = 0.05
	camera.far = 260.0
	arm.add_child(camera)
	camera.current = true
	_build_viewmodel()
	_show_robot(false)

## Põe o jogador num sítio, a olhar para `p_yaw` (0 = -Z).
func spawn_at(pos: Vector3, p_yaw: float) -> void:
	_spawn = pos
	_spawn_yaw = p_yaw
	global_position = pos
	yaw = p_yaw
	pitch = 0.0
	rotation.y = yaw
	velocity = Vector3.ZERO
	mantling = false
	rolling = false
	sliding = false
	staggered = 0.0
	_fall_speed = 0.0

func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()

func forward() -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3(0, 0, -1)

## 0 (parado) … 1 (a correr ou no ar): quanto a mira abre.
func spread() -> float:
	if mantling or rolling:
		return 1.0
	var s: float = clampf(horizontal_speed() / Config.RUN_SPEED, 0.0, 1.0)
	if not is_on_floor():
		s = maxf(s, 0.8)
	return s * (0.6 if crouching else 1.0)

## Progresso da subida a uma borda (0..1), ou -1.
func mantle_progress() -> float:
	return clampf(_mantle_time / _mantle_length, 0.0, 1.0) if mantling else -1.0

## Progresso da cambalhota (0..1), ou -1.
func roll_progress() -> float:
	return clampf(1.0 - _roll_time / Config.ROLL_TIME, 0.0, 1.0) if rolling else -1.0

# ---------------------------------------------------------------- movimento (física)

func _physics_process(dt: float) -> void:
	if intent.take_camera():
		third_person = not third_person
	_buffer = Config.JUMP_BUFFER if intent.take_jump() else _buffer - dt
	if mantling:
		_mantle_step(dt)
		return
	var on_floor: bool = is_on_floor()
	_coyote = Config.COYOTE_TIME if on_floor else _coyote - dt
	staggered = maxf(staggered - dt, 0.0)

	var input: Vector2 = intent.move.limit_length(1.0)
	var wish: Vector3 = Basis(Vector3.UP, yaw) * Vector3(input.x, 0.0, -input.y)
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	var speed: float = hv.length()

	if rolling:
		_roll_time -= dt
		if _roll_time <= 0.0:
			rolling = false
	else:
		# Correr para a frente desfaz o agachar; agachar a correr é deslizar.
		if intent.sprint and input.y > 0.35 and intent.crouch_toggle and _can_stand():
			intent.crouch_toggle = false
		if intent.take_crouch() and on_floor and not sliding and speed > Config.SLIDE_MIN_SPEED:
			_start_slide(hv)
			hv = Vector3(velocity.x, 0.0, velocity.z)
			intent.crouch_toggle = false
		if sliding:
			_slide_time -= dt
			if _slide_time <= 0.0 or speed < Config.CROUCH_SPEED + 0.4 or (not on_floor and _coyote <= 0.0):
				sliding = false
	var want_low: bool = intent.wants_crouch() or sliding or rolling
	crouching = want_low or (crouching and not _can_stand())
	_set_height(Config.CROUCH_HEIGHT if crouching else Config.STAND_HEIGHT)
	sprinting = intent.sprint and input.y > 0.35 and not crouching and staggered <= 0.0

	var target_speed: float = Config.CROUCH_SPEED if crouching else (Config.RUN_SPEED if sprinting else Config.WALK_SPEED)
	if staggered > 0.0:
		target_speed *= 0.4
	if rolling:
		# A cambalhota guarda o embalo, com um pouco de direção.
		if input.length() > 0.1:
			_roll_dir = _roll_dir.lerp(wish.normalized(), minf(2.0 * dt, 1.0)).normalized()
		hv = _roll_dir * maxf(speed, Config.WALK_SPEED)
	elif sliding:
		# Pouco atrito e pouca direção; a descer ganha velocidade e dura mais.
		hv = hv.move_toward(Vector3.ZERO, Config.SLIDE_FRICTION * dt)
		if input.length() > 0.1:
			hv = hv.lerp(wish.normalized() * hv.length(), minf(1.6 * dt, 1.0))
		if on_floor:
			var n: Vector3 = get_floor_normal()
			var downhill := Vector3(n.x, 0.0, n.z)
			if downhill.length() > 0.05 and downhill.dot(hv) > 0.0:
				hv += downhill * Config.GRAVITY * 0.9 * dt
				_slide_time = maxf(_slide_time, 0.2)
	elif on_floor:
		if input.length() > 0.05:
			var target: Vector3 = wish * target_speed
			var rate: float = Config.GROUND_ACCEL
			if hv.dot(target) < 0.0:
				rate += Config.GROUND_FRICTION   # mudar de sentido trava primeiro
			hv = hv.move_toward(target, rate * dt)
		else:
			hv = hv.move_toward(Vector3.ZERO, Config.GROUND_FRICTION * dt)
	elif input.length() > 0.05:
		# No ar: corrige a direção sem perder o embalo.
		var cap: float = maxf(target_speed, speed)
		hv = hv.move_toward(wish * cap, Config.AIR_ACCEL * dt)
	velocity.x = hv.x
	velocity.z = hv.z

	if not on_floor:
		var g: float = Config.GRAVITY
		if velocity.y < 0.0:
			g *= Config.FALL_GRAVITY
		elif not intent.jump_held:
			g *= Config.JUMP_CUT_GRAVITY
		velocity.y -= g * dt
		_fall_speed = maxf(_fall_speed, -velocity.y)

	if _buffer > 0.0 and _coyote > 0.0 and not rolling and staggered < Config.HEAVY_STAGGER * 0.5:
		_jump()

	# Escalar: no ar, a empurrar para a frente contra uma parede com a borda ao alcance.
	if not is_on_floor() and _try_mantle(input):
		return

	move_and_slide()

	var now_floor: bool = is_on_floor()
	if now_floor and not _was_on_floor:
		_on_land()
	if now_floor:
		_fall_speed = 0.0
	_was_on_floor = now_floor
	if global_position.y < FALL_LIMIT:
		spawn_at(_spawn, _spawn_yaw)

func _on_land() -> void:
	var impact: float = clampf((_fall_speed - 2.5) / 10.0, 0.0, 1.0)
	if _fall_speed >= Config.ROLL_FALL_SPEED:
		var hv := Vector3(velocity.x, 0.0, velocity.z)
		if hv.length() > Config.ROLL_MIN_SPEED and hv.normalized().dot(forward()) > 0.3 and not sliding:
			# A correr: cambalhota, a queda vai-se no rolar.
			_start_roll(hv)
			impact *= 0.5
		else:
			# Parado: aterragem pesada, joelhos ao fundo e um instante mais lento.
			staggered = Config.HEAVY_STAGGER
			heavy_landings += 1
			impact = 1.35
	_land_v -= minf(impact, 1.35) * 3.2
	gait.land(impact)
	landed.emit(global_position, minf(impact, 1.0))

func _jump() -> void:
	_buffer = 0.0
	_coyote = 0.0
	if sliding:
		sliding = false   # saltar a deslizar guarda a velocidade
	if crouching and _can_stand():
		crouching = false
		intent.crouch_toggle = false
		_set_height(Config.STAND_HEIGHT)
	velocity.y = sqrt(2.0 * Config.GRAVITY * Config.JUMP_HEIGHT)
	_vm_jump = 1.0
	jumped.emit(global_position)

func _start_slide(hv: Vector3) -> void:
	sliding = true
	_slide_time = Config.SLIDE_TIME
	var boosted: Vector3 = hv.normalized() * (hv.length() + Config.SLIDE_BOOST)
	velocity.x = boosted.x
	velocity.z = boosted.z
	slide_started.emit(global_position)

func _start_roll(hv: Vector3) -> void:
	rolling = true
	roll_count += 1
	_roll_time = Config.ROLL_TIME
	_roll_dir = hv.normalized()
	var speed: float = maxf(hv.length(), Config.WALK_SPEED)
	velocity.x = _roll_dir.x * speed
	velocity.z = _roll_dir.z * speed
	rolled.emit(global_position)

## Há uma borda ao alcance à frente? Se sim, começa a subir.
func _try_mantle(input: Vector2) -> bool:
	if input.y < 0.3 or sliding or rolling:
		return false
	var fwd: Vector3 = forward()
	if not test_move(global_transform, fwd * 0.3):
		return false   # nada encostado à frente
	var ahead: Vector3 = global_position + fwd * (Config.CAPSULE_RADIUS + 0.4)
	var query := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * (Config.MANTLE_REACH + 0.3), ahead + Vector3.UP * Config.MANTLE_MIN)
	query.exclude = [get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.95:
		return false   # parede alta demais, ou uma rampa (essas sobem-se a andar)
	var ledge: Vector3 = hit.position
	var height: float = ledge.y - global_position.y
	if height < Config.MANTLE_MIN or height > Config.MANTLE_REACH:
		return false
	var target: Vector3 = Vector3(ledge.x, ledge.y + 0.04, ledge.z) + fwd * 0.12
	var low := false
	if not _fits(target, Config.STAND_HEIGHT):
		if not _fits(target, Config.CROUCH_HEIGHT):
			return false   # não cabe lá em cima
		low = true
	# Nada por cima: o corpo sobe encostado à parede até à altura da borda.
	if not _fits(Vector3(global_position.x, ledge.y + 0.04, global_position.z) - fwd * 0.04, Config.CROUCH_HEIGHT):
		return false
	_start_mantle(target, height, low)
	return true

func _start_mantle(target: Vector3, height: float, low: bool) -> void:
	mantling = true
	mantle_count += 1
	sliding = false
	_mantle_from = global_position
	_mantle_to = target
	_mantle_time = 0.0
	_mantle_length = Config.MANTLE_TIME * (0.65 + 0.35 * height / Config.MANTLE_REACH)
	_mantle_low = low
	_mantle_speed = clampf(horizontal_speed(), Config.WALK_SPEED * 0.8, Config.RUN_SPEED)
	velocity = Vector3.ZERO
	_fall_speed = 0.0
	mantled.emit(target, height)

func _mantle_step(dt: float) -> void:
	# Sobe depressa encostado à parede, depois passa por cima da borda.
	_mantle_time += dt
	var t: float = clampf(_mantle_time / _mantle_length, 0.0, 1.0)
	var rise: float = 1.0 - pow(1.0 - minf(t / 0.55, 1.0), 2.0)
	var across: float = smoothstep(0.4, 1.0, t)
	var flat: Vector2 = Vector2(_mantle_from.x, _mantle_from.z).lerp(Vector2(_mantle_to.x, _mantle_to.z), across)
	global_position = Vector3(flat.x, lerpf(_mantle_from.y, _mantle_to.y, rise), flat.y)
	if t >= 1.0:
		mantling = false
		var dir := Vector3(_mantle_to.x - _mantle_from.x, 0.0, _mantle_to.z - _mantle_from.z).normalized()
		velocity = dir * _mantle_speed
		if _mantle_low:
			crouching = true
			_set_height(Config.CROUCH_HEIGHT)
		_was_on_floor = true
		_coyote = Config.COYOTE_TIME
		_fall_speed = 0.0

func _fits(feet: Vector3, h: float) -> bool:
	var shape: CapsuleShape3D = _probes.get(h)
	if shape == null:
		shape = CapsuleShape3D.new()
		shape.radius = Config.CAPSULE_RADIUS - 0.02
		shape.height = h
		_probes[h] = shape
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3(0, h * 0.5 + 0.03, 0))
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _can_stand() -> bool:
	if _shape == null or _shape.height >= Config.STAND_HEIGHT - 0.01:
		return true
	return not test_move(global_transform, Vector3(0, Config.STAND_HEIGHT - _shape.height, 0))

func _set_height(h: float) -> void:
	if absf(_shape.height - h) < 0.001:
		return
	_shape.height = h
	_collider.position.y = h * 0.5

# ---------------------------------------------------------------- câmara, corpo e arma

func _process(dt: float) -> void:
	var look: Vector2 = intent.take_look()
	yaw -= look.x
	pitch = clampf(pitch - look.y, -PITCH_LIMIT, PITCH_LIMIT)
	rotation.y = yaw
	_look_rate = _look_rate.lerp(look / maxf(dt, 0.0001), minf(dt * 14.0, 1.0))
	_turn_rate = lerpf(_turn_rate, -look.x / maxf(dt, 0.0001), minf(dt * 10.0, 1.0))

	var grounded: bool = is_on_floor() and not mantling
	var local: Vector3 = global_transform.basis.transposed() * velocity
	var speed: float = horizontal_speed()
	var run_k: float = clampf((speed - Config.WALK_SPEED) / (Config.RUN_SPEED - Config.WALK_SPEED), 0.0, 1.0)
	var crouch_k: float = 1.0 if crouching and not sliding and not rolling else 0.0
	var climb: float = mantle_progress()
	var tumble: float = roll_progress()
	gait.turn_rate = _turn_rate
	gait.mantle_t = climb
	gait.roll_t = tumble
	gait.update(dt, local, grounded, crouch_k, sliding, pitch)
	if gait.steps != _last_steps:
		_last_steps = gait.steps
		if grounded and speed > 1.0:
			stepped.emit(global_position, clampf(speed / Config.RUN_SPEED, 0.0, 1.0))

	# Balanço dos passos, com a passada do robô: mais fundo a correr, curto agachado.
	_bob = lerpf(_bob, clampf(speed / Config.WALK_SPEED, 0.0, 1.0) if grounded and not sliding and not rolling else 0.0, minf(dt * 8.0, 1.0))
	var phase: float = gait.phase
	var amp_y: float = lerpf(0.032, 0.068, run_k) * _bob * (0.55 if crouching else 1.0)
	var amp_x: float = lerpf(0.02, 0.034, run_k) * _bob
	var bob := Vector3(sin(phase) * amp_x, (0.5 - absf(cos(phase))) * amp_y, 0.0)
	# Mola do aterrar (a câmara afunda e volta); passo limitado, estável num telemóvel lento.
	var sdt: float = minf(dt, 0.05)
	_land_v += (-_land * 120.0 - _land_v * 21.9) * sdt
	_land = clampf(_land + _land_v * sdt, -0.3, 0.1)
	var eye: float = Config.EYE_SLIDE if sliding or rolling else (Config.EYE_CROUCH if crouching else Config.EYE_STAND)
	_eye = lerpf(_eye, eye, minf(dt * 12.0, 1.0))
	head.position = Vector3(bob.x, _eye + bob.y + _land, 0.0)
	# A vista acompanha a cambalhota (olha o chão e volta) e a subida a uma borda.
	var dip: float = 0.0
	if climb >= 0.0:
		dip -= 0.3 * sin(PI * climb)
	if tumble >= 0.0:
		dip -= 1.25 * sin(PI * tumble)
	_dip = lerpf(_dip, dip, minf(dt * 20.0, 1.0))
	head.rotation.x = pitch + _dip
	# Inclinação para o lado a que se anda (e mais a deslizar).
	_slide_pose = lerpf(_slide_pose, 1.0 if sliding else 0.0, minf(dt * 10.0, 1.0))
	var tilt: float = -local.x / Config.RUN_SPEED * deg_to_rad(2.4) + _slide_pose * deg_to_rad(3.5)
	if climb >= 0.0:
		tilt += deg_to_rad(4.0) * sin(PI * climb)
	_tilt = lerpf(_tilt, tilt, minf(dt * 8.0, 1.0))
	rig.rotation.z = _tilt
	# Campo de visão: abre a correr e a deslizar.
	var fov: float = Config.FOV_SLIDE if sliding or rolling else (lerpf(Config.FOV, Config.FOV_RUN, run_k) if sprinting else Config.FOV)
	_fov = lerpf(_fov, fov, minf(dt * 6.0, 1.0))
	camera.fov = _fov

	# 1ª ↔ 3ª pessoa, suave.
	_tp = move_toward(_tp, 1.0 if third_person else 0.0, dt * 4.0)
	var t: float = _tp * _tp * (3.0 - 2.0 * _tp)
	arm.position = SHOULDER * t
	arm.spring_length = THIRD_PERSON_DISTANCE * t
	var show_body: bool = _tp > 0.35
	if show_body != robot.get_meta("shown", false):
		_show_robot(show_body)
	viewmodel.visible = _tp < 0.35

	var busy: float = maxf(sin(PI * maxf(climb, 0.0)), sin(PI * maxf(tumble, 0.0)))
	_animate_viewmodel(dt, phase, run_k, busy)

func _animate_viewmodel(dt: float, phase: float, run_k: float, busy: float) -> void:
	if _vm_pivot == null:
		return
	# A arma fica para trás quando se olha depressa e balança em "8" com os passos.
	var sway_target: Vector2 = (-_look_rate * 0.004).limit_length(0.07)
	_sway = _sway.lerp(sway_target, minf(dt * 10.0, 1.0))
	_run_pose = lerpf(_run_pose, run_k if sprinting and is_on_floor() and not sliding else 0.0, minf(dt * 9.0, 1.0))
	_vm_jump = move_toward(_vm_jump, 0.0, dt * 3.0)
	var bob := Vector3(sin(phase) * 0.014, -absf(cos(phase)) * 0.012, 0.0) * _bob
	var pos: Vector3 = VIEWMODEL_SPOT + Vector3(_sway.x, _sway.y, 0.0) + bob
	pos += Vector3(-0.05, -0.07, 0.05) * _run_pose
	pos.y += _land * 0.5 + _vm_jump * 0.025 - _slide_pose * 0.03 - 0.2 * busy
	var rot: Vector3 = VIEWMODEL_AIM + Vector3(_sway.y * 1.6, _sway.x * 1.6, 0.0)
	rot += Vector3(-0.4, 0.55, 0.22) * _run_pose
	rot.z += _slide_pose * 0.35 + sin(phase) * 0.02 * _bob
	rot.x += _land * 0.8 - _vm_jump * 0.06 - 0.9 * busy
	_vm_pivot.position = pos
	_vm_pivot.rotation = rot

## A arma do robô em 1ª pessoa: as mesmas peças, à escala pequena e encostadas à câmara.
func _build_viewmodel() -> void:
	viewmodel = Node3D.new()
	viewmodel.name = "ArmaNaMao"
	viewmodel.scale = Vector3.ONE * VIEWMODEL_SCALE
	camera.add_child(viewmodel)
	_vm_pivot = Node3D.new()
	viewmodel.add_child(_vm_pivot)
	var gun: Node3D = robot.get_node_or_null("Gun")
	if gun == null:
		return
	var pieces: Array = []
	var bounds := AABB()
	for child in gun.get_children():
		if child is MeshInstance3D and String(child.name).begins_with("Robot_") and child.mesh != null:
			var box: AABB = child.transform * (child.mesh as Mesh).get_aabb()
			bounds = box if pieces.is_empty() else bounds.merge(box)
			pieces.append(child)
	var centre: Vector3 = bounds.get_center()
	for child in pieces:
		var mi := MeshInstance3D.new()
		mi.mesh = child.mesh
		mi.material_override = child.material_override
		mi.transform = (child as MeshInstance3D).transform.translated(-centre)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vm_pivot.add_child(mi)
	_vm_pivot.position = VIEWMODEL_SPOT
	_vm_pivot.rotation = VIEWMODEL_AIM

## Em 1ª pessoa o robô só faz sombra; em 3ª pessoa vê-se.
func _show_robot(shown: bool) -> void:
	robot.set_meta("shown", shown)
	for node in robot.find_children("Robot_*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shown else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
