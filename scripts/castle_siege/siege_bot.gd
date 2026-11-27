extends CharacterBody3D
## Bot de Castle Siege. Papéis: "attacker" abre caminho para o castelo inimigo e parte
## tijolos; "defender" guarda a base e atira aos invasores; "support" (BROTO) acompanha,
## atira e repara o castelo aliado. Pede alvos e efeitos ao orquestrador (game).

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Weapon = preload("res://scripts/castle_siege/weapon.gd")
const AbilityController = preload("res://scripts/castle_siege/ability_controller.gd")

var team: int = Config.TEAM_RED
var role: String = "attacker"
var hp: float = Config.BOT_MAX_HP
var dead: bool = false
var respawn_timer: float = 0.0
var protect_timer: float = 0.0
var spawn_point: Vector3 = Vector3.ZERO
var lane_x: float = 0.0

var weapon := Weapon.new()
var abilities := AbilityController.new()
var game: Node = null   # orquestrador (duck-typed)

var _hp_label: Label3D

func setup(p_team: int, p_spawn: Vector3, p_role: String, p_game: Node) -> void:
	team = p_team
	spawn_point = p_spawn
	role = p_role
	game = p_game
	position = p_spawn
	lane_x = [-Config.LANE_X, 0.0, Config.LANE_X].pick_random()
	set_meta("is_character", true)
	set_meta("team", team)
	if role == "support":
		abilities.can_repair = true

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.45
	cap.height = 1.7
	col.shape = cap
	col.position.y = 0.85
	add_child(col)

	var color: Color = Config.team_color(team)
	var body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.38
	cyl.bottom_radius = 0.38
	cyl.height = 1.4
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.5
	mat.roughness = 0.3
	body.mesh = cyl
	body.material_override = mat
	body.position.y = 0.85
	add_child(body)

	var head := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.28
	sph.height = 0.45
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color("1e293b")
	hmat.emission_enabled = true
	hmat.emission = color
	hmat.emission_energy_multiplier = 1.2
	head.mesh = sph
	head.material_override = hmat
	head.position = Vector3(0, 1.55, 0)
	add_child(head)

	_hp_label = Label3D.new()
	_hp_label.text = "100%"
	_hp_label.font_size = 28
	_hp_label.pixel_size = 0.01
	_hp_label.modulate = color
	_hp_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_label.position = Vector3(0, 2.05, 0)
	add_child(_hp_label)

func is_protected() -> bool:
	return protect_timer > 0.0

func take_damage(amount: float) -> void:
	if dead or is_protected():
		return
	hp = maxf(0.0, hp - amount)
	if is_instance_valid(_hp_label):
		_hp_label.text = "%d%%" % int(clampf(hp / Config.BOT_MAX_HP * 100.0, 0, 100))
	if hp <= 0.0:
		dead = true
		respawn_timer = Config.RESPAWN_TIME
		visible = false

func respawn() -> void:
	dead = false
	hp = Config.BOT_MAX_HP
	protect_timer = Config.SPAWN_PROTECT
	global_position = spawn_point + Vector3(randf_range(-2, 2), 0, 0)
	velocity = Vector3.ZERO
	visible = true
	weapon.reset()
	lane_x = [-Config.LANE_X, 0.0, Config.LANE_X].pick_random()
	if is_instance_valid(_hp_label):
		_hp_label.text = "100%"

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
	if game == null:
		return

	# Suporte: repara o castelo aliado quando pode.
	if role == "support" and abilities.repair_ready() and game.own_castle_damaged(team):
		game.do_repair(team)
		abilities.use_repair()

	var enemy: Node = game.closest_enemy_character(global_position, team)
	var target_pos: Vector3

	if enemy != null and global_position.distance_to(enemy.global_position) < 17.0:
		target_pos = enemy.global_position
		_face(target_pos)
		if weapon.can_fire() and not is_protected():
			weapon.on_fire()
			var origin := global_position + Vector3(0, 1.2, 0)
			var dir: Vector3 = (enemy.global_position + Vector3(0, 1.0, 0) - origin).normalized()
			game.spawn_bullet(origin, dir, team)
	else:
		target_pos = _objective_pos()
		if role != "defender":
			var brick: Node = game.closest_enemy_brick(global_position, team)
			if brick != null and global_position.distance_to(brick.global_position) < 15.0:
				target_pos = brick.global_position
				_face(target_pos)
				if weapon.can_fire() and not is_protected():
					weapon.on_fire()
					var origin := global_position + Vector3(0, 1.2, 0)
					var dir: Vector3 = (brick.global_position - origin).normalized()
					game.spawn_bullet(origin, dir, team)

	_move_towards(target_pos, dt)

func _objective_pos() -> Vector3:
	if role == "defender":
		# Patrulha à frente do próprio castelo.
		return spawn_point + Vector3(lane_x * 0.4, 0, (6.0 if team == Config.TEAM_BLUE else -6.0))
	# attacker/support avançam pela rota até ao castelo inimigo
	var dest_z: float = -Config.ARENA_LENGTH * 0.33 if team == Config.TEAM_BLUE else Config.ARENA_LENGTH * 0.33
	return Vector3(lane_x, global_position.y, dest_z)

func _face(p: Vector3) -> void:
	var to := p - global_position
	to.y = 0.0
	if to.length() > 0.05:
		look_at(global_position + to.normalized(), Vector3.UP)

func _move_towards(p: Vector3, dt: float) -> void:
	var dir := p - global_position
	dir.y = 0.0
	if dir.length() > 4.0:
		dir = dir.normalized()
		velocity.x = dir.x * 4.5
		velocity.z = dir.z * 4.5
	else:
		velocity.x = move_toward(velocity.x, 0.0, 8.0 * dt)
		velocity.z = move_toward(velocity.z, 0.0, 8.0 * dt)
	if not is_on_floor():
		velocity.y -= Config.GRAVITY * dt
	move_and_slide()
