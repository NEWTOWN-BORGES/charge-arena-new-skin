extends CharacterBody3D
## Um piloto do duelo em 1.ª pessoa: tu (com a câmara nos olhos) ou o rival (visto por fora). Quem manda escreve em `wish`.
##
## Movimento: arranca e trava com peso, corre, agacha, desliza a correr, salta (com um nada de tolerância), trepa ao que lhe dá pelo
## peito, espreita para os lados sem sair do sítio e cai com peso. Câmara: passada, inclinação, afundar ao aterrar, coice e
## estremeção. A arma é a do robô: o antebraço que se transforma, o mesmo do jogo.

const Rules = preload("res://scripts/fps/fps_rules.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const Motion = preload("res://scripts/presentation/robot_motion.gd")
const Wreck = preload("res://scripts/presentation/robot_wreck.gd")
const PcLook = preload("res://scripts/presentation/pc_look.gd")
const Stature = preload("res://scripts/presentation/robot_stature.gd")
const TALL := 1.82                            # o BIT; os outros à proporção, e o tiro acerta no que se vê
const HEAD_LOW := 1.42                        # ninguém tem a cabeça abaixo disto: os tiros saem dos olhos, a 1,60 m

# A arma na mão, à escala 0,3 e colada à câmara: não entra nas paredes.
const HAND_SCALE := 0.36
const HAND_FAR := 0.34                         # perto: o cotovelo fica fora do ecrã
const HAND_AIM := Vector3(0.0, -0.140, -0.42)
const HAND_REACH := 0.575

var duel                                       # fps_duel.gd
var wish := Rules.Wish.new()
var side := 0
var skin := 0
var mine := false                              # o deste ecrã
var gun                                        # fps_gun.gd
var yaw := 0.0
var pitch := 0.0
var alive := true
var health := Rules.HEALTH
var hurt_age := 99.0
var ads := 0.0
var lean := 0.0
var running := false
var crouched := false
var sliding := false
var climbing := false
var throw_t := -1.0                            # o gesto de atirar: 0..1
var held := ""                                 # a granada na mão
var frags := Rules.FRAGS
var smokes := Rules.SMOKES
var raise := 0.0                               # segundos até poder disparar (vinha a correr)
var dead_age := 0.0
var killer: Node3D
var third := false                             # visto por cima do ombro, em vez de pelos olhos
var _out := 0.0                                # quanto a câmara já saiu (0..1)
var _back := 2.5
var moves := {"saltos": 0, "deslizes": 0, "subidas": 0}
# Para o TÁTICO 5 contra 5 (tactic_match.gd); o duelo deixa tudo como está.
var id := 0
var heals := true                              # recupera sozinho depois de um tempo sem levar
var pace_k := 1.0                              # campos que abrandam
var shove := Vector3.ZERO                      # um impulso (salto, arpéu): manda nas pernas enquanto dura
var shove_t := 0.0
var busy := false                              # a plantar ou a desarmar: não anda nem dispara
var weapon_fov := Rules.FOV_AIM                # quanto a arma aproxima ao apontar
# O TÁTICO em rede: o robô de outro telemóvel. Não se mexe sozinho: segue a posição e o que o outro diz que faz.
var puppet := false
var net_at := Vector3.ZERO
var net_vel := Vector3.ZERO

var robot: Node3D
var motion
var camera: Camera3D
var hand: Node3D
var _shape: CapsuleShape3D
var _at: CollisionShape3D
var _probe: CapsuleShape3D
var _wreck
var _coyote := 0.0
var _buffer := 0.0
var _slide_t := 0.0
var _stagger := 0.0
var _climb_t := 0.0
var _climb_len := 0.4
var _climb_from := Vector3.ZERO
var _climb_to := Vector3.ZERO
var _climb_low := false
var _fall := 0.0
var _grounded := true
var _eye := Rules.EYE
var _was := Vector3.ZERO
var _is := Vector3.ZERO
var _steps := 0
var _bob := 0.0
var _land := 0.0
var _land_v := 0.0
var _tilt := 0.0
var _kick := Vector2.ZERO
var _kick_v := Vector2.ZERO
var _shake := 0.0
var _hurt := Vector2.ZERO
var _hurt_v := Vector2.ZERO
var _sway := Vector2.ZERO
var _look := Vector2.ZERO
var _run_k := 0.0
var _slide_k := 0.0
var _fov := Rules.FOV
var _turn := 0.0
var _pivot: Node3D
var _mouth: Node3D
var _flash: MeshInstance3D
var _flash_k := 0.0
var _push := 0.0
var _push_v := 0.0
var _rig: Array = []
var _fore: Node3D
var _cannon: Node3D
var _elbow := Vector3.ZERO
var _left: Node3D
var _left_ball: MeshInstance3D
var _clock := 0.0

func setup(p_duel, p_side: int, p_skin: int, color: Color, p_mine: bool) -> void:
	duel = p_duel
	side = p_side
	skin = p_skin
	mine = p_mine
	name = "Eu" if mine else "Rival"
	collision_layer = 0
	collision_mask = Rules.WORLD | Rules.RAIL
	floor_max_angle = deg_to_rad(48.0)
	floor_snap_length = 0.35
	floor_constant_speed = true
	floor_block_on_wall = true
	_shape = CapsuleShape3D.new()
	_shape.radius = Rules.RADIUS
	_shape.height = Rules.STAND
	_at = CollisionShape3D.new()
	_at.shape = _shape
	_at.position.y = Rules.STAND * 0.5
	add_child(_at)
	robot = Node3D.new()
	robot.name = "Body"
	add_child(robot)
	Robots.build(duel, robot, skin, color)
	motion = Motion.of(robot)
	if motion != null:
		motion.snap = false
		motion.punch = 1.0
		_size_up()
	robot.set_meta("deploy", 1.0)
	_wreck = Wreck.new()
	_wreck.setup(robot)
	get_parent().add_child(_wreck)
	if mine:
		camera = Camera3D.new()
		camera.name = "Camara"
		camera.top_level = true
		camera.fov = Rules.FOV
		camera.near = 0.04
		camera.far = 320.0
		add_child(camera)
		camera.make_current()
		_make_hand()
		_show_body(false)

var _skull: Node3D                             # a cabeça e a bacia que se veem: é aí que o tiro acerta
var _skull_at := Vector3.ZERO
var _skull_r := 0.185
var _belt: Node3D
var _wide := 0.29
var _crown := 2.1

## O tamanho deste robô ao pé dos outros, e onde tem a cabeça, o tronco e a bacia.
func _size_up() -> void:
	robot.scale = Vector3.ONE
	var box: AABB = Stature.head_box(robot)
	var size: float = minf(Stature.scale_for(robot, TALL), TALL / maxf(float(motion._tall), 0.5))
	if box.size != Vector3.ZERO:
		# O que sobe e sai da cabeça (antenas, folhas, cornos) não conta: a bola assenta no fundo da caixa.
		var sides: Array = [box.size.x, box.size.y, box.size.z]
		sides.sort()
		var ball: float = (sides[0] + minf(sides[1], sides[0] * 1.3)) * 0.25
		var high: float = box.position.y + ball * 1.05
		size = maxf(size, HEAD_LOW / high)
		_skull = robot.get_node("Head")
		_skull_at = _skull.transform.affine_inverse() * Vector3(0.0, high, clampf(box.get_center().z, -0.05, 0.05))
		_skull_r = clampf(ball * size * 1.12, 0.17, 0.30)
		_crown = box.end.y * size + 0.14
	_belt = robot.get_node_or_null("Pelvis")
	var pad: Node3D = robot.get_node_or_null("PadR")
	if pad != null:
		_wide = clampf(absf(pad.position.x) * size, 0.25, 0.38)
	robot.scale = Vector3.ONE * size

## O meio da cabeça que se vê.
func skull() -> Vector3:
	return _skull.global_transform * _skull_at if _skull != null else eye() + Vector3(0, 0.03, 0)

## Por cima da cabeça: onde se põe o nome ou a seta.
func crown() -> Vector3:
	return global_position + Vector3(0, _crown - (Rules.EYE - _eye), 0)

func place(at: Transform3D) -> void:
	global_position = at.origin
	_was = at.origin
	_is = at.origin
	yaw = at.basis.get_euler().y
	pitch = 0.0
	rotation = Vector3(0, yaw, 0)
	velocity = Vector3.ZERO
	alive = true
	health = Rules.HEALTH
	hurt_age = 99.0
	frags = Rules.FRAGS
	smokes = Rules.SMOKES
	throw_t = -1.0
	held = ""
	ads = 0.0
	lean = 0.0
	sliding = false
	climbing = false
	running = false
	crouched = false
	_fall = 0.0
	_kick = Vector2.ZERO
	_hurt = Vector2.ZERO
	_shake = 0.0
	dead_age = 0.0
	killer = null
	wish.clear()
	wish.low = false
	_tall(Rules.STAND)
	if _wreck.is_busy():
		_wreck.reassemble()
	Robots.set_mood(robot, 0)
	if gun != null:
		gun.refill()

# ---- perguntas

func flat_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()

func ahead() -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3.FORWARD

func look_basis() -> Basis:
	return Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)

## Os olhos, com o espreitar: daqui saem os tiros e daqui se vê.
func eye() -> Vector3:
	return global_position + Basis(Vector3.UP, yaw) * Vector3(lean * Rules.LEAN, _eye - absf(lean) * 0.05, 0)

func chest() -> Vector3:
	return global_position + Basis(Vector3.UP, yaw) * Vector3(lean * Rules.LEAN * 0.6, _eye * 0.72, 0)

func aim_way() -> Vector3:
	return (look_basis() * Basis(Vector3.UP, _kick.x) * Basis(Vector3.RIGHT, _kick.y)) * Vector3.FORWARD

## Para onde vai o tiro. Por cima do ombro a câmara não está nos olhos: dispara-se para o que ela tem ao centro.
func shoot_way() -> Vector3:
	if not mine or _out < 0.05:
		return aim_way()
	var from := camera.global_position
	var way := -camera.global_basis.z.normalized()
	var clear_of_me := from + way * (_back * _out + 0.4)
	var wall: Dictionary = duel.map.ray(clear_of_me, from + way * Rules.REACH)
	var far: float = from.distance_to(wall.position) if not wall.is_empty() else Rules.REACH
	var hit: Dictionary = duel.struck_by(self, from, way, far)
	if not hit.is_empty():
		far = hit.t
	var to := from + way * far - eye()
	return to.normalized() if to.length() > 0.6 and to.normalized().dot(aim_way()) > 0.3 else aim_way()

func mouth() -> Vector3:
	if mine and _mouth != null and alive and _out < 0.4:
		return _mouth.global_position
	var flash: Node3D = robot.get_node_or_null("Gun/Flash")
	return flash.global_position if flash != null else eye() + aim_way() * 0.5

## Onde um raio acerta neste piloto: {} ou {t, part}. A cabeça, o tronco e as pernas seguem o corpo que se vê.
func struck(from: Vector3, way: Vector3, reach: float) -> Dictionary:
	if not alive:
		return {}
	var top := skull()
	var hips: Vector3 = _belt.global_position if _belt != null else global_position + Vector3(0, _eye * 0.52, 0)
	var middle := Vector3(top.x, maxf(top.y - _skull_r - _wide * 0.6, hips.y + 0.05), top.z)
	var feet := global_position + Vector3(0, 0.1, 0)
	var best := {}
	# As pernas acabam por baixo da bacia: quem se agacha muito não passa a ter a barriga a contar como perna.
	for zone in [["head", top, top, _skull_r], ["body", middle, hips, _wide], ["legs", hips - Vector3(0, 0.31, 0), feet, 0.21]]:
		var t := _meet(from, way, zone[1], zone[2], zone[3])
		if t >= 0.0 and t <= reach and (best.is_empty() or t < best.t):
			best = {"t": t, "part": zone[0]}
	return best

## O que a mira deste piloto tem à frente agora: o rival, ou {}.
func duel_struck() -> Dictionary:
	var from := eye()
	var way := shoot_way()
	var wall: Dictionary = duel.map.ray(from, from + way * Rules.REACH)
	return duel.struck_by(self, from, way, from.distance_to(wall.position) if not wall.is_empty() else Rules.REACH)

static func _meet(from: Vector3, way: Vector3, a: Vector3, b: Vector3, radius: float) -> float:
	var pair := Geometry3D.get_closest_points_between_segments(from, from + way * Rules.REACH, a, b)
	var gap := pair[0].distance_to(pair[1])
	if gap > radius:
		return -1.0
	return maxf((pair[0] - from).dot(way) - sqrt(maxf(radius * radius - gap * gap, 0.0)), 0.0)

# ---- andar

func _physics_process(dt: float) -> void:
	if duel == null or not alive:
		return
	if puppet:
		_follow_net(dt)
		return
	hurt_age += dt
	if heals and hurt_age > Rules.HEAL_AFTER and health < Rules.HEALTH:
		health = minf(health + Rules.HEAL_RATE * dt, Rules.HEALTH)
	raise = maxf(raise - dt, 0.0)
	_stagger = maxf(_stagger - dt, 0.0)
	_buffer = Rules.BUFFER if wish.take("jump") else _buffer - dt
	_was = global_position
	if shove_t > 0.0 and not duel.frozen:
		shove_t -= dt
		velocity = shove if shove_t > 0.0 else Vector3(shove.x, 0, shove.z) * 0.35
		move_and_slide()
		_is = global_position
		_grounded = is_on_floor()
		gun.tick(dt)
		return
	if climbing:
		_climb_step(dt)
		_is = global_position
		gun.tick(dt)
		_throwing(dt)
		return
	var on: bool = is_on_floor()
	_coyote = Rules.COYOTE if on else _coyote - dt
	var input: Vector2 = Vector2.ZERO if duel.frozen or busy else wish.move.limit_length(1.0)
	var go := Basis(Vector3.UP, yaw) * Vector3(input.x, 0, -input.y)
	var flat := Vector3(velocity.x, 0, velocity.z)
	var pace := flat.length()
	# Agachar a correr é deslizar.
	if wish.take("duck") and on and not sliding and pace > Rules.SLIDE_FROM and not duel.frozen:
		sliding = true
		_slide_t = Rules.SLIDE_TIME
		flat = flat.normalized() * (pace + Rules.SLIDE_PUSH)
		moves.deslizes += 1
		duel.on_slide(self)
	if sliding:
		_slide_t -= dt
		if _slide_t <= 0.0 or flat.length() < Rules.CROUCH + 0.5 or (not on and _coyote <= 0.0):
			sliding = false
	var low: bool = wish.low or sliding
	crouched = low or (crouched and not _room_to_stand())
	_tall(Rules.LOW if crouched else Rules.STAND)
	var was_running := running
	running = wish.run and input.y > 0.35 and absf(input.x) < 0.8 and not crouched and _stagger <= 0.0 and not wish.aim and not wish.fire and throw_t < 0.0 and held == "" and gun.reload_t <= 0.0
	if was_running and not running:
		raise = Rules.RAISE
	var speed: float = Rules.CROUCH if crouched else (Rules.RUN if running else Rules.WALK)
	speed *= lerpf(1.0, Rules.AIM_PACE, ads) * (0.45 if _stagger > 0.0 else 1.0) * pace_k
	if input.y < -0.2:
		speed *= 0.85
	if sliding:
		flat = flat.move_toward(Vector3.ZERO, Rules.SLIDE_DRAG * dt)
		if input.length() > 0.1:
			flat = flat.lerp(go.normalized() * flat.length(), minf(1.8 * dt, 1.0))
	elif on:
		if input.length() > 0.05:
			var goal := go * speed
			flat = flat.move_toward(goal, (Rules.ACCEL + (Rules.BRAKE if flat.dot(goal) < 0.0 else 0.0)) * dt)
		else:
			flat = flat.move_toward(Vector3.ZERO, Rules.BRAKE * dt)
	elif input.length() > 0.05:
		flat = flat.move_toward(go * maxf(speed, pace), Rules.AIR * dt)
	velocity.x = flat.x
	velocity.z = flat.z
	if not on:
		velocity.y -= Rules.GRAVITY * dt * (Rules.FALL if velocity.y < 0.0 else (1.0 if wish.jump_held else 1.9))
		_fall = maxf(_fall, -velocity.y)
	if _buffer > 0.0 and _coyote > 0.0 and not duel.frozen and _stagger <= 0.0:
		if not _try_climb(input):
			_jump()
		else:
			_buffer = 0.0
	if not is_on_floor() and _try_climb(input):
		_is = global_position
		return
	move_and_slide()
	if is_on_floor() and not _grounded:
		_landed()
	if is_on_floor():
		_fall = 0.0
	_grounded = is_on_floor()
	_is = global_position
	if global_position.y < -8.0:
		hurt(999.0, global_position, null, "body")
	# Espreitar: só até onde houver espaço para a cabeça.
	var want: float = 0.0 if running or sliding or climbing or duel.frozen else wish.lean
	if absf(want) > 0.01:
		var from := global_position + Vector3(0, _eye, 0)
		var hit: Dictionary = duel.map.ray(from, from + Basis(Vector3.UP, yaw) * Vector3(signf(want) * (Rules.LEAN + 0.2), 0, 0))
		if not hit.is_empty():
			want *= clampf((from.distance_to(hit.position) - 0.2) / Rules.LEAN, 0.0, 1.0)
	lean = move_toward(lean, want, dt * 6.0)
	gun.tick(dt)
	_throwing(dt)

func _follow_net(dt: float) -> void:
	hurt_age += dt
	gun.since += dt
	_was = global_position
	velocity = net_vel
	var goal_at := net_at + net_vel * 0.05
	global_position = goal_at if global_position.distance_to(goal_at) > 4.0 else global_position.lerp(goal_at, minf(dt * 14.0, 1.0))
	_is = global_position
	_tall(Rules.LOW if crouched else Rules.STAND)

## No chão: o meu pergunta à física, o de outro telemóvel diz o que ele disse.
func grounded() -> bool:
	return _grounded if puppet else is_on_floor()

func _jump() -> void:
	_buffer = 0.0
	_coyote = 0.0
	sliding = false
	if crouched and _room_to_stand():
		crouched = false
		wish.low = false
		_tall(Rules.STAND)
	velocity.y = sqrt(2.0 * Rules.GRAVITY * Rules.JUMP)
	moves.saltos += 1
	_land_v += 0.5
	duel.on_jump(self)

func _landed() -> void:
	var weight := clampf((_fall - 2.0) / 9.0, 0.0, 1.0)
	if _fall > Rules.HEAVY:
		_stagger = 0.32
	_land_v -= weight * 3.0
	if motion != null:
		motion.land(weight)
	duel.on_land(self, weight)

## Uma borda à frente, ao alcance dos braços? Trepa.
func _try_climb(input: Vector2) -> bool:
	if input.y < 0.3 or sliding or duel.frozen:
		return false
	var way := ahead()
	if not test_move(global_transform, way * 0.3):
		return false
	var over := global_position + way * (Rules.RADIUS + 0.38)
	var hit: Dictionary = duel.map.ray(over + Vector3.UP * (Rules.CLIMB_MAX + 0.3), over + Vector3.UP * Rules.CLIMB_MIN, Rules.WORLD | Rules.RAIL)
	if hit.is_empty() or hit.normal.y < 0.92:
		return false
	var high: float = hit.position.y - global_position.y
	if high < Rules.CLIMB_MIN or high > Rules.CLIMB_MAX:
		return false
	var to: Vector3 = hit.position + Vector3(0, 0.04, 0) + way * 0.10
	_climb_low = false
	if not _fits(to, Rules.STAND):
		if not _fits(to, Rules.LOW):
			return false
		_climb_low = true
	if not _fits(Vector3(global_position.x, hit.position.y + 0.05, global_position.z) - way * 0.05, Rules.LOW):
		return false
	climbing = true
	moves.subidas += 1
	_climb_from = global_position
	_climb_to = to
	_climb_t = 0.0
	_climb_len = Rules.CLIMB_TIME * (0.6 + 0.4 * high / Rules.CLIMB_MAX)
	velocity = Vector3.ZERO
	_fall = 0.0
	duel.on_climb(self)
	return true

func _climb_step(dt: float) -> void:
	_climb_t += dt
	var t := clampf(_climb_t / _climb_len, 0.0, 1.0)
	var up := 1.0 - pow(1.0 - minf(t / 0.6, 1.0), 2.0)
	var over := smoothstep(0.42, 1.0, t)
	global_position = Vector3(lerpf(_climb_from.x, _climb_to.x, over), lerpf(_climb_from.y, _climb_to.y, up), lerpf(_climb_from.z, _climb_to.z, over))
	if t >= 1.0:
		climbing = false
		velocity = ahead() * Rules.WALK * 0.8
		if _climb_low:
			crouched = true
			_tall(Rules.LOW)
		_grounded = true
		_coyote = Rules.COYOTE

func _fits(feet: Vector3, high: float) -> bool:
	if _probe == null:
		_probe = CapsuleShape3D.new()
		_probe.radius = Rules.RADIUS - 0.03
	_probe.height = high
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _probe
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3(0, high * 0.5 + 0.03, 0))
	query.collision_mask = collision_mask
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _room_to_stand() -> bool:
	return _shape.height > Rules.STAND - 0.02 or not test_move(global_transform, Vector3(0, Rules.STAND - _shape.height, 0))

func _tall(high: float) -> void:
	if absf(_shape.height - high) > 0.001:
		_shape.height = high
		_at.position.y = high * 0.5

# ---- as granadas: segura-se para ver o arco, larga-se para atirar

func _throwing(dt: float) -> void:
	if throw_t >= 0.0:
		var before := throw_t
		throw_t += dt / 0.42
		if before < 0.45 and throw_t >= 0.45:
			duel.throw_from(self, held)
			if held == "frag":
				frags -= 1
			else:
				smokes -= 1
			held = ""
		if throw_t >= 1.0:
			throw_t = -1.0
			raise = Rules.RAISE
		return
	if duel.frozen:
		held = ""
		return
	if wish.throwing != "" and held == "" and (frags if wish.throwing == "frag" else smokes) > 0:
		held = wish.throwing
		gun.stop_reload()
	elif wish.throwing == "" and held != "":
		throw_t = 0.0
		duel.on_throw(self)

## De onde sai e com que velocidade: a do arco que se mostra e a da granada.
func throw_start() -> Vector3:
	return eye() + look_basis() * Vector3(-0.22, -0.02, -0.35)

func throw_speed() -> Vector3:
	return (aim_way() + Vector3.UP * Rules.LOB).normalized() * Rules.THROW + velocity * 0.35

# ---- levar e cair

func hurt(amount: float, from: Vector3, by, part: String) -> void:
	if not alive or duel.frozen:
		return
	health -= amount
	hurt_age = 0.0
	var way := Basis(Vector3.UP, yaw).inverse() * (from - global_position)
	var force := clampf(amount / 30.0, 0.3, 1.4)
	_hurt_v += Vector2(randf_range(-0.6, 0.6), 1.0) * force * 2.2
	if motion != null:
		motion.hit(Vector2(way.x, -way.z), force)
	Robots.set_mood(robot, 3)
	duel.on_hurt(self, amount, from, by, part)
	if health <= 0.0:
		health = 0.0
		alive = false
		killer = by
		dead_age = 0.0
		held = ""
		_show_body(true)
		_wreck.break_apart(from, duel.floor_under(global_position))
		if mine:
			hand.visible = false
		duel.on_down(self, by, part)

func recoil(kick: Vector2) -> void:
	_kick_v += Vector2(kick.x, kick.y) * 34.0
	_push_v += 1.0
	_flash_k = 1.0
	if motion != null:
		motion.kick = 0.12

func shake(much: float) -> void:
	_shake = minf(_shake + much, 1.2)

# ---- o que se vê

func _show_body(shown: bool) -> void:
	robot.visible = shown or PcLook.on()
	for node in robot.find_children("*", "GeometryInstance3D", true, false):
		if not node in _edge:
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shown else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY

func _process(dt: float) -> void:
	if duel == null:
		return
	_clock += dt
	var step := minf(dt, 0.04)
	var by: Vector2 = wish.take_look()
	if not alive:
		dead_age += dt
		if mine:
			_death_view(dt)
		return
	yaw = wrapf(yaw - by.x, -PI, PI)
	pitch = clampf(pitch - by.y, -1.45, 1.45)
	rotation.y = yaw
	var way := by / maxf(dt, 0.0001)
	_look = _look.lerp(way, minf(dt * 14.0, 1.0))
	_turn = lerpf(_turn, -way.x, minf(dt * 10.0, 1.0))
	var aiming: bool = wish.aim and not running and not climbing and held == "" and throw_t < 0.0 and gun.reload_t <= 0.0
	ads = move_toward(ads, 1.0 if aiming else 0.0, dt / 0.16)
	var goal := Rules.EYE_SLIDE if sliding else (Rules.EYE_LOW if crouched else Rules.EYE)
	_eye = lerpf(_eye, goal, minf(dt * 13.0, 1.0))
	_push_v += (-_push * 300.0 - _push_v * 26.0) * step
	_push += _push_v * step
	_kick_v += (-_kick * 60.0 - _kick_v * 13.0) * step
	_kick += _kick_v * step
	_hurt_v += (-_hurt * 220.0 - _hurt_v * 24.0) * step
	_hurt += _hurt_v * step
	_flash_k = move_toward(_flash_k, 0.0, dt * 16.0)
	if hurt_age > 0.9 and hurt_age < 1.0 + dt:
		Robots.set_mood(robot, 0)
	_pose_robot(dt)
	if mine:
		_first_person(dt, step)

func _pose_robot(dt: float) -> void:
	if motion == null:
		return
	robot.position = Vector3(lean * 0.14, 0, 0)
	robot.rotation.z = -lean * 0.24
	motion.ads = maxf(ads, 0.85 if gun.since < 1.2 or wish.fire else 0.55) if not running else 0.0
	motion.turn_rate = _turn
	motion.mantle_t = clampf(_climb_t / _climb_len, 0.0, 1.0) if climbing else -1.0
	motion.kick = lerpf(motion.kick, 0.0, minf(dt * 16.0, 1.0))
	motion.update(dt, Basis(Vector3.UP, yaw).inverse() * velocity, _grounded or climbing, 1.0 if crouched and not sliding else 0.0, sliding, pitch)
	if motion.steps != _steps:
		_steps = motion.steps
		if _grounded and flat_speed() > 1.2 and not sliding:
			duel.on_step(self, 1.0 if running else (0.25 if crouched else 0.55))
	var flash: Node3D = robot.get_node_or_null("Gun/Flash")
	if flash != null:
		flash.scale = Vector3.ONE * maxf(0.42 * _flash_k, 0.001)

func _first_person(dt: float, step: float) -> void:
	var pace := flat_speed()
	var side_way := (Basis(Vector3.UP, yaw).inverse() * velocity).x
	_run_k = lerpf(_run_k, 1.0 if running and _grounded else 0.0, minf(dt * 9.0, 1.0))
	_slide_k = lerpf(_slide_k, 1.0 if sliding else 0.0, minf(dt * 11.0, 1.0))
	_bob = lerpf(_bob, clampf(pace / Rules.WALK, 0.0, 1.0) if _grounded and not sliding else 0.0, minf(dt * 8.0, 1.0))
	_land_v += (-_land * 130.0 - _land_v * 21.0) * step
	_land = clampf(_land + _land_v * step, -0.3, 0.12)
	_shake = maxf(_shake - dt * 1.7, 0.0)
	var phase: float = motion.phase if motion != null else _clock * 9.0
	var calm := 1.0 - ads * 0.75
	var bob := Vector3(sin(phase) * lerpf(0.017, 0.032, _run_k), (0.5 - absf(cos(phase))) * lerpf(0.026, 0.060, _run_k), 0) * _bob * calm
	var climb := sin(PI * clampf(_climb_t / _climb_len, 0.0, 1.0)) if climbing else 0.0
	_tilt = lerpf(_tilt, -side_way / Rules.RUN * 0.04 + _slide_k * 0.055 + climb * 0.07, minf(dt * 8.0, 1.0))
	# Entre dois passos da física a câmara vai pelo meio: nos ecrãs rápidos o andar é liso.
	var at := _was.lerp(_is, Engine.get_physics_interpolation_fraction())
	var turn := Basis(Vector3.UP, yaw)
	var tremble := Vector2(sin(_clock * 71.0), sin(_clock * 57.0 + 1.3)) * _shake * _shake * 0.05
	camera.global_position = at + turn * (Vector3(lean * Rules.LEAN, _eye - absf(lean) * 0.05 + _land, 0) + bob)
	camera.global_basis = turn * Basis(Vector3.UP, _kick.x + tremble.x) * Basis(Vector3.RIGHT, pitch + _kick.y - climb * 0.22 + _hurt.y * 0.07 + _land * 0.18 + tremble.y) * Basis(Vector3.BACK, _tilt - lean * Rules.LEAN_TILT + _hurt.x * 0.06)
	# Ao alto abre-se mais, para se ver para os lados.
	var wide := lerpf(1.32, 1.0, clampf((_aspect() - 0.5) / 0.9, 0.0, 1.0))
	var fov: float = lerpf(Rules.FOV, Rules.FOV_RUN, maxf(_run_k, _slide_k)) * wide
	fov = lerpf(fov, weapon_fov * lerpf(1.18, 1.0, clampf((_aspect() - 0.5) / 0.9, 0.0, 1.0)), ads * ads * (3.0 - 2.0 * ads))
	_fov = lerpf(_fov, fov, minf(dt * 16.0, 1.0))
	camera.fov = _fov + 4.0 * _out
	_step_out(dt)
	_pose_hand(dt, phase, climb)

## A 3.ª pessoa: a câmara recua por cima do ombro direito, sem atravessar paredes. A apontar chega-se.
func _step_out(dt: float) -> void:
	var before := _out
	_out = move_toward(_out, 1.0 if third else 0.0, dt * 4.5)
	if (before < 0.4) != (_out < 0.4):
		_show_body(_out >= 0.4)
		hand.visible = _out < 0.4
	if _out <= 0.0:
		return
	var k := smoothstep(0.0, 1.0, _out)
	var frame := camera.global_basis
	var pivot := camera.global_position
	var side_step: Vector3 = frame.x * lerpf(0.80, 0.86, ads) * (-1.0 if lean < -0.4 else 1.0) + Vector3.UP * lerpf(0.34, 0.24, ads)
	var shoulder: Dictionary = duel.map.ray(pivot, pivot + side_step * 1.25)
	if not shoulder.is_empty():
		side_step *= maxf(pivot.distance_to(shoulder.position) - 0.18, 0.0) / maxf(side_step.length() * 1.0, 0.01)
		side_step = side_step.limit_length(0.9)
	var from := pivot + side_step * k
	var want := lerpf(3.0, 2.0, ads)
	var wall: Dictionary = duel.map.ray(from, from + frame.z * (want + 0.25))
	if not wall.is_empty():
		want = maxf(from.distance_to(wall.position) - 0.25, 0.15)
	_back = minf(want, lerpf(_back, want, minf(dt * 7.0, 1.0)))
	camera.global_position = from + frame.z * _back * k
	_fade_gear(k)

# ---- 3.ª pessoa: os adereços não tapam a vista

## O que se junta aos sombreadores do robô de quem joga: as asas, a capa, as folhas e as mochilas ficam meio transparentes, ponto
## sim ponto não, e o que passar à frente da mira quase desaparece.
const GHOST_HEAD := """
uniform float fantasma = 0.0;           // quanto se desfaz (0 = nada)
uniform float folga = 9.0;              // nesta peça, de que distância para trás e para os lados começam os adereços
uniform float largo = 9.0;
varying vec3 fantasma_p;
float trama(vec2 a) {                   // a trama de 4 por 4: a metade é um xadrez certinho, que no telemóvel se vê liso
	a = floor(mod(a, 4.0));
	vec2 b = floor(a * 0.5);
	return fract(b.x * 0.5 + b.y * b.y * 0.75) * 0.25 + fract(mod(a.x, 2.0) * 0.5 + mod(a.y, 2.0) * 0.75);
}
void vertex() {
	fantasma_p = VERTEX;
"""
const GHOST_BODY := """void fragment() {
	if (fantasma > 0.0) {
		float adereco = max(smoothstep(folga, folga + 0.04, fantasma_p.z), smoothstep(largo, largo + 0.05, abs(fantasma_p.x)));
		vec2 fm = (SCREEN_UV - 0.5) * vec2(VIEWPORT_SIZE.x / VIEWPORT_SIZE.y, 1.0);
		float mira = 1.0 - smoothstep(0.06, 0.22, length(fm));
		if (trama(FRAGCOORD.xy) + 0.03 < fantasma * max(adereco * 0.53, mira * 0.88)) {
			discard;
		}
	}
"""
## As peças que são adereço de uma ponta à outra, e onde acabam as costas de cada robô (o ECLIPSE traz a capa colada a elas).
const GEAR := ["RWing", "RHalo", "RHub", "RQuill", "RWheel", "RCrest", "RStorm", "RSheathed", "RHelm"]
const GEAR_FROM := {5: 0.10}
static var _ghost_shaders := {}
var _ghosts: Array = []                 # os materiais só deste robô, para se desfazerem sem mexer nos outros

func _fade_gear(much: float) -> void:
	if _ghosts.is_empty():
		for node in robot.find_children("*", "GeometryInstance3D", true, false):
			var mat: Material = node.material_override
			if not (mat is ShaderMaterial) or mat.shader == null:
				continue
			var key: int = mat.shader.get_instance_id()
			if not _ghost_shaders.has(key):
				var code: String = mat.shader.code
				if not code.contains("void vertex() {"):
					code = code.replace("void fragment() {", "void vertex() {\n}\n\nvoid fragment() {")
				var soft := Shader.new()
				soft.code = code.replace("void vertex() {", GHOST_HEAD).replace("void fragment() {", GHOST_BODY)
				_ghost_shaders[key] = soft
			var own: ShaderMaterial = mat.duplicate()
			own.shader = _ghost_shaders[key]
			var path := String(robot.get_path_to(node))
			if GEAR.any(func(name): return path.contains(name)):
				own.set_shader_parameter("folga", -9.0)
			elif node.get_parent() == robot or path.begins_with("Head/"):
				own.set_shader_parameter("folga", (float(GEAR_FROM.get(skin % 100, 0.22)) if node.get_parent() == robot else 0.34) / robot.scale.z)
				own.set_shader_parameter("largo", 0.44 / robot.scale.x)
			node.material_override = own
			_ghosts.append(own)
	for own in _ghosts:
		own.set_shader_parameter("fantasma", much)

# ---- o contorno dos rivais

const EDGE := preload("res://shaders/fps_contorno.gdshader")
const EDGE_PARTS := 26                  # só as peças maiores: os dedos e os parafusos não fazem falta à silhueta
var _edge: Array = []

## Liga e desliga o contorno vermelho deste robô (quem decide é tactic_match.gd: só os rivais que estão mesmo à vista).
func edge(on: bool) -> void:
	if _edge.is_empty():
		if on:
			_make_edge()
		return
	if _edge[0].visible != on:
		for line in _edge:
			line.visible = on

func _make_edge() -> void:
	var parts: Array = []
	for node in robot.find_children("*", "MeshInstance3D", true, false):
		if node.mesh != null and String(node.name) in ["Robot_paint", "Robot_glass"]:
			var wide: float = node.mesh.get_aabb().get_longest_axis_size()
			if wide > 0.16:
				parts.append([wide, node])
	parts.sort_custom(func(a, b): return a[0] > b[0])
	for item in parts.slice(0, EDGE_PARTS):
		var box: AABB = item[1].mesh.get_aabb()
		var mat := ShaderMaterial.new()
		mat.shader = EDGE
		mat.set_shader_parameter("centro", box.get_center())
		mat.set_shader_parameter("meio", (box.size * 0.5).max(Vector3.ONE * 0.02))
		var line := MeshInstance3D.new()
		line.name = "Contorno"
		line.mesh = item[1].mesh
		line.material_override = mat
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		line.lod_bias = 0.35
		item[1].add_child(line)
		_edge.append(line)

func _aspect() -> float:
	var view := get_viewport().get_visible_rect().size
	return view.x / maxf(view.y, 1.0)

func _death_view(dt: float) -> void:
	camera.global_position = camera.global_position.lerp(global_position + Vector3(0, 0.55, 0) - ahead() * -0.3, minf(dt * 3.5, 1.0))
	if is_instance_valid(killer) and killer != self and dead_age > 0.25:
		var to: Vector3 = (killer.chest() - camera.global_position).normalized()
		if to.length() > 0.5 and absf(to.y) < 0.98:
			camera.global_basis = camera.global_basis.orthonormalized().slerp(Basis.looking_at(to), minf(dt * 3.2, 1.0))
	camera.fov = lerpf(camera.fov, 52.0, minf(dt * 2.0, 1.0))

# ---- a mão

## O antebraço que se transforma e o cano, copiados do robô: os mesmos do jogo, à escala da câmara.
func _make_hand() -> void:
	hand = Node3D.new()
	hand.name = "Mao"
	hand.scale = Vector3.ONE * HAND_SCALE
	camera.add_child(hand)
	_pivot = Node3D.new()
	hand.add_child(_pivot)
	var barrel: Node3D = robot.get_node_or_null("Gun")
	var fore: Node3D = robot.get_node_or_null("Arm/RForearm")
	if barrel == null or fore == null or not barrel.has_meta("rig_keys"):
		return
	var arms: Node3D = robot.get_node("Arm")
	var elbow: Vector3 = arms.position + (fore.get_meta("rig_rest") as Vector3)
	var axis: Vector3 = barrel.get_meta("rig_axis")
	var flash: Node3D = barrel.get_node_or_null("Flash")
	var reach: float = ((barrel.get_meta("rig_rest") as Vector3) + (flash.position if flash != null else Vector3.ZERO)).dot(axis)
	var zoom := clampf(HAND_REACH / maxf(reach, 0.1), 1.0, 1.7)
	var back := 0.32 / zoom
	if robot.has_meta("rig_viewmodel"):
		zoom = (robot.get_meta("rig_viewmodel") as Vector2).x
		back = (robot.get_meta("rig_viewmodel") as Vector2).y
	_pivot.scale = Vector3.ONE * zoom
	_elbow = elbow - (elbow + axis * back)
	_fore = fore.duplicate() as Node3D
	_pivot.add_child(_fore)
	_cannon = barrel.duplicate() as Node3D
	_pivot.add_child(_cannon)
	for node in (robot.get_meta("rig") as Array):
		var path := String(fore.get_path_to(node))
		var copy: Node3D = _fore.get_node_or_null(path) if path != "." else null
		if copy == null:
			copy = _cannon.get_node_or_null(String(barrel.get_path_to(node)))
		if copy != null:
			_rig.append(copy)
	var shine: Node3D = _cannon.get_node_or_null("Flash")
	if shine != null:
		shine.visible = false
	_mouth = Node3D.new()
	_mouth.position = flash.position if flash != null else Vector3(0, 0, -0.4)
	_cannon.add_child(_mouth)
	_flash = _ball(Color("fff3cf"), 0.5)
	_mouth.add_child(_flash)
	# A mão esquerda, para as granadas.
	var left: Node3D = robot.get_node_or_null("Arm/UpperL/ForeL")
	if left != null:
		_left = Node3D.new()
		hand.add_child(_left)
		var copy := left.duplicate() as Node3D
		copy.transform = Transform3D(Basis(Vector3.RIGHT, 1.45), Vector3.ZERO)
		_left.add_child(copy)
		_left_ball = _ball(Color("3d4a3a"), 0.22)
		var wrist: Node3D = copy.get_node_or_null("HandL")
		(wrist if wrist != null else copy).add_child(_left_ball)
		_left_ball.position = Vector3(0, -0.14, -0.05)
		_left_ball.scale = Vector3.ONE
		_left.visible = false
	for g in hand.find_children("*", "GeometryInstance3D", true, false):
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _ball(color: Color, size: float) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = size * 0.5
	ball.height = size
	ball.radial_segments = 12
	ball.rings = 6
	out.mesh = ball
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	out.material_override = mat
	return out

func _pose_hand(dt: float, phase: float, climb: float) -> void:
	if _fore == null:
		return
	_sway = _sway.lerp((-_look * 0.0032).limit_length(0.055), minf(dt * 10.0, 1.0))
	var aim: float = ads * ads * (3.0 - 2.0 * ads)
	var load: float = gun.reload_share()                       # 0..1 a recarregar, -1 se não
	var dip := sin(PI * clampf(load, 0.0, 1.0)) if load >= 0.0 else 0.0
	var toss := 0.0
	if held != "":
		toss = 1.0
	elif throw_t >= 0.0:
		toss = 1.0 - smoothstep(0.55, 1.0, throw_t)
	# O canto de onde sai a arma vem do ecrã: ao alto ele é estreito.
	var high := tan(deg_to_rad(_fov * 0.5)) * HAND_FAR
	var broad: float = high * _aspect()
	var at := Vector3(clampf(broad * 0.46, 0.05, 0.20), -high * 0.72, -HAND_FAR) + Vector3(_sway.x, _sway.y, 0) + Vector3(sin(phase) * 0.013, -absf(cos(phase)) * 0.011, 0) * _bob
	at += Vector3(-0.05, -0.07, 0.05) * _run_k + Vector3(0.02, -0.02, 0.02) * _slide_k
	at.y += _land * 0.45 + sin(_clock * 1.7) * 0.0025 - climb * 0.26 - _hurt.y * 0.02
	var rot := Vector3(0.10 + _sway.y * 1.2, 0.05 + _sway.x * 1.2, sin(phase) * 0.014 * _bob)
	rot += Vector3(-0.28, 0.46, 0.20) * _run_k + Vector3(0, 0.05, 0.28) * _slide_k
	rot.x += _land * 0.5 - climb * 0.35
	at = at.lerp(HAND_AIM + Vector3(_sway.x, _sway.y, 0) * 0.25, aim)
	rot = rot.lerp(Vector3.ZERO, aim)
	at += Vector3(-0.02, -0.10, 0.03) * dip + Vector3(0.05, -0.13, 0.05) * toss
	rot += Vector3(0.30, 0.10, 0.85) * dip + Vector3(-0.15, 0.1, 0.25) * toss
	at.z += _push * lerpf(0.016, 0.009, aim)
	rot.x += _push * lerpf(0.020, 0.005, aim)
	hand.position = at
	hand.rotation = rot
	# Ao recarregar o braço abre-se e volta a fechar-se: as peças são as da transformação.
	var open := 1.0 - 0.5 * smoothstep(0.08, 0.35, load) * (1.0 - smoothstep(0.62, 0.90, load)) if load >= 0.0 else 1.0
	robot.set_meta("deploy", open)
	Robots.pose_rig(robot, open, _rig)
	var barrel: Node3D = robot.get_node("Gun")
	var fore: Node3D = robot.get_node("Arm/RForearm")
	var oq: Array = Robots.sample_rig(fore.get_meta("rig_keys"), Robots.track_t(robot, fore))
	_fore.transform = Transform3D(Basis(oq[1]), _elbow + oq[0])
	var go: Array = Robots.sample_rig(barrel.get_meta("rig_keys"), Robots.track_t(robot, barrel))
	var slide := Transform3D(Basis.IDENTITY, -(barrel.get_meta("rig_axis") as Vector3) * _push * 0.05)
	_cannon.transform = _fore.transform * Transform3D(Basis(go[1]), (barrel.get_meta("rig_rest") as Vector3) + go[0]) * slide
	Robots.show_gun(_cannon, Robots.track_t(robot, barrel))
	var rotor: Node3D = _cannon.get_node_or_null("Rotor")
	if rotor != null and barrel.get_node_or_null("Rotor") != null:
		rotor.transform = (barrel.get_node("Rotor") as Node3D).transform
	_flash.scale = Vector3.ONE * maxf(_flash_k * 0.5, 0.001)
	if _left != null:
		_left.visible = held != "" or (throw_t >= 0.0 and throw_t < 0.9)
		if _left.visible:
			var t := clampf(throw_t, 0.0, 1.0)
			var wind := smoothstep(0.0, 0.32, t)
			var fling := smoothstep(0.30, 0.52, t)
			_left.position = Vector3(-0.30, -0.27, -0.52) + Vector3(0.02, 0.06, 0.16) * wind * (1.0 - fling) + Vector3(0.10, 0.10, -0.30) * fling + Vector3(0, -0.35, 0) * smoothstep(0.62, 0.9, t)
			_left.rotation = Vector3(0.15 + 0.5 * wind * (1.0 - fling) - 0.9 * fling, 0.25, 0.1)
			_left_ball.visible = t < 0.45
			(_left_ball.material_override as StandardMaterial3D).albedo_color = Color("c9d2d6") if (held if held != "" else wish.throwing) == "smoke" else Color("47573f")
