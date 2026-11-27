extends CharacterBody3D
## Jogador humano em primeira pessoa. Trata do movimento, da câmara e do input
## (teclado+rato no PC, toque no telemóvel). Avisa o orquestrador por sinais quando
## dispara ou pede a ultimate; o orquestrador cria as balas e aplica o dano.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Weapon = preload("res://scripts/castle_siege/weapon.gd")
const AbilityController = preload("res://scripts/castle_siege/ability_controller.gd")

signal fired(origin: Vector3, dir: Vector3)
signal ultimate_requested()
signal died()
signal respawned()

var team: int = Config.TEAM_BLUE
var hp: float = Config.PLAYER_MAX_HP
var dead: bool = false
var respawn_timer: float = 0.0
var protect_timer: float = 0.0
var spawn_point: Vector3 = Vector3.ZERO

var weapon := Weapon.new()
var abilities := AbilityController.new()

var camera: Camera3D
var _gun: MeshInstance3D

# input
var _shoot_held: bool = false
var _move_stick: Vector2 = Vector2.ZERO
var _touch_move_idx: int = -1
var _touch_move_origin: Vector2 = Vector2.ZERO
var _touch_look_idx: int = -1
var _run_held: bool = false

func setup(p_team: int, p_spawn: Vector3) -> void:
	team = p_team
	spawn_point = p_spawn
	position = p_spawn
	set_meta("is_character", true)
	set_meta("team", team)

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.7
	col.shape = cap
	col.position.y = 0.85
	add_child(col)

	camera = Camera3D.new()
	camera.position = Vector3(0, 1.45, 0)
	camera.current = true
	add_child(camera)

	_gun = MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.16, 0.18, 0.55)
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color("283547")
	gmat.metallic = 0.8
	gmat.roughness = 0.2
	gmat.emission_enabled = true
	gmat.emission = Config.team_color(team)
	gmat.emission_energy_multiplier = 0.7
	_gun.mesh = gm
	_gun.material_override = gmat
	_gun.position = Vector3(0.28, -0.22, -0.55)
	camera.add_child(_gun)

func is_protected() -> bool:
	return protect_timer > 0.0

func fire_origin() -> Vector3:
	return camera.global_position + (-camera.global_transform.basis.z * 0.5)

func fire_dir() -> Vector3:
	return -camera.global_transform.basis.z

# chamados pelos botões do HUD
func set_fire(on: bool) -> void:
	_shoot_held = on

func do_jump() -> void:
	if not dead and is_on_floor():
		velocity.y = Config.JUMP_SPEED

func set_run(on: bool) -> void:
	_run_held = on

func try_ultimate() -> void:
	if not dead and abilities.ult_ready():
		emit_signal("ultimate_requested")

func try_reload() -> void:
	weapon.start_reload()

func take_damage(amount: float) -> void:
	if dead or is_protected():
		return
	hp = maxf(0.0, hp - amount)
	if hp <= 0.0:
		dead = true
		respawn_timer = Config.RESPAWN_TIME
		visible = false
		emit_signal("died")

func respawn() -> void:
	dead = false
	hp = Config.PLAYER_MAX_HP
	protect_timer = Config.SPAWN_PROTECT
	global_position = spawn_point
	velocity = Vector3.ZERO
	if camera != null:
		camera.rotation = Vector3.ZERO
	rotation = Vector3.ZERO
	visible = true
	weapon.reset()
	emit_signal("respawned")

func _physics_process(dt: float) -> void:
	weapon.update(dt)
	abilities.update(dt)
	if protect_timer > 0.0:
		protect_timer -= dt

	if dead:
		respawn_timer -= dt
		if respawn_timer <= 0.0:
			respawn()
		return

	_move(dt)
	_try_fire()

func _move(dt: float) -> void:
	var input_dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): input_dir.y -= 1.0
	if Input.is_key_pressed(KEY_S): input_dir.y += 1.0
	if Input.is_key_pressed(KEY_A): input_dir.x -= 1.0
	if Input.is_key_pressed(KEY_D): input_dir.x += 1.0
	if _move_stick.length_squared() > 0.01:
		input_dir = _move_stick
	input_dir = input_dir.normalized()

	var forward := -global_transform.basis.z
	var right := global_transform.basis.x
	forward.y = 0.0; forward = forward.normalized()
	right.y = 0.0; right = right.normalized()

	var running: bool = _run_held or Input.is_key_pressed(KEY_SHIFT)
	var speed: float = Config.RUN_SPEED if running else Config.MOVE_SPEED
	var wish := (forward * -input_dir.y + right * input_dir.x).normalized()
	var target := wish * speed

	if not is_on_floor():
		velocity.y -= Config.GRAVITY * dt
	elif Input.is_key_pressed(KEY_SPACE):
		velocity.y = Config.JUMP_SPEED

	velocity.x = lerpf(velocity.x, target.x, 14.0 * dt)
	velocity.z = lerpf(velocity.z, target.z, 14.0 * dt)
	move_and_slide()

func _try_fire() -> void:
	var want: bool = _shoot_held or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if want and not is_protected() and weapon.can_fire():
		weapon.on_fire()
		emit_signal("fired", fire_origin(), fire_dir())

func _unhandled_input(event: InputEvent) -> void:
	if dead:
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else Input.MOUSE_MODE_CAPTURED
	if event is InputEventKey and event.pressed and event.keycode == KEY_R:
		weapon.start_reload()

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_look(-event.relative.x * Config.LOOK_SENS_MOUSE, -event.relative.y * Config.LOOK_SENS_MOUSE)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_shoot_held = event.pressed

	if event is InputEventScreenTouch:
		if event.pressed:
			if event.position.x < get_viewport().get_visible_rect().size.x * 0.5:
				_touch_move_idx = event.index
				_touch_move_origin = event.position
			else:
				_touch_look_idx = event.index
		else:
			if event.index == _touch_move_idx:
				_touch_move_idx = -1
				_move_stick = Vector2.ZERO
			elif event.index == _touch_look_idx:
				_touch_look_idx = -1
	elif event is InputEventScreenDrag:
		if event.index == _touch_look_idx:
			_look(-event.relative.x * Config.LOOK_SENS_TOUCH, -event.relative.y * Config.LOOK_SENS_TOUCH)
		elif event.index == _touch_move_idx:
			_move_stick = ((event.position - _touch_move_origin) / 60.0).limit_length(1.0)

func _look(yaw: float, pitch: float) -> void:
	rotate_y(yaw)
	camera.rotate_x(pitch)
	var lim := deg_to_rad(Config.PITCH_LIMIT)
	camera.rotation.x = clampf(camera.rotation.x, -lim, lim)
