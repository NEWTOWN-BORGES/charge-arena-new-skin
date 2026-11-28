extends SceneTree
## Castle Siege: vida, dano, morte e renascimento na base. O dano tira vida e faz o robô
## estremecer; a zero, o robô desfaz-se em peças e a câmara mostra os destroços; uns segundos
## depois renasce na torre de menagem com a vida cheia, as peças voltam ao sítio e fica
## protegido uns instantes.
const Config = preload("res://scripts/castle_siege/siege_config.gd")
const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")

var failures := 0
var cs
var player

func _initialize() -> void: call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: ", description)

func frames(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame

func run() -> void:
	cs = CastleSiege.new()
	root.add_child(cs)
	player = cs.player
	cs.controls.process_mode = Node.PROCESS_MODE_DISABLED
	await frames(20)
	var spawn: Vector3 = player.global_position
	check(player.health == Config.MAX_HEALTH and player.alive, "começa com a vida cheia")

	# Dano: tira vida, o robô estremece e a câmara sabe de onde veio.
	player.teleport(Vector3(-33, 0.1, 0), PI * 0.5)
	await frames(20)
	var hits := [0]
	player.damaged.connect(func(_a, _f) -> void: hits[0] += 1)
	var shooter: Vector3 = player.global_position + Vector3(0, 1.0, 6.0)
	player.take_damage(30.0, shooter)
	check(is_equal_approx(player.health, 70.0) and hits[0] == 1, "30 de dano: fica com 70")
	await frames(4)
	check(player.gait._hit.length() > 0.02, "o robô estremece com o golpe")
	check(player.hit_age < 0.5 and player.hit_from.distance_to(shooter) < 0.01, "o ecrã sabe de onde veio o tiro")

	# Morte: a vida chega a zero e o robô desfaz-se em peças.
	var deaths := [0]
	player.died.connect(func(_p, _f) -> void: deaths[0] += 1)
	var head: Node3D = player.robot.get_node("Head")
	var head_before: Vector3 = head.global_position
	player.take_damage(500.0, shooter)
	check(not player.alive and player.health == 0.0 and deaths[0] == 1, "sem vida: destruído")
	await frames(30)
	check(player.robot.get_node_or_null("Head") == null and player.robot.get_node_or_null("Arm") == null, "a cabeça e os braços saltam do robô")
	check(head.global_position.distance_to(head_before) > 0.4, "as peças voam")
	check(player._collider.disabled, "os destroços não tapam o caminho")
	player.take_damage(10.0, shooter)
	check(deaths[0] == 1, "destruído não volta a morrer")
	await frames(60)
	check(head.global_position.y < head_before.y, "as peças caem para o chão")
	check(player.respawn_left > 0.0 and player.respawn_left < Config.RESPAWN_TIME, "conta o tempo até renascer")

	# Renascimento na base: vida cheia, na torre de menagem, peças a encaixar, protegido.
	var born := [0]
	player.respawned.connect(func(_p) -> void: born[0] += 1)
	for i in int(Config.RESPAWN_TIME * 60.0) + 30:
		await physics_frame
		if born[0] > 0:
			break
	await process_frame
	check(player.alive and born[0] == 1 and player.health == Config.MAX_HEALTH, "renasce com a vida cheia")
	check(player.global_position.distance_to(spawn) < 0.6, "renasce na torre de menagem da base")
	check(player.shield > 0.0, "protegido ao renascer")
	player.take_damage(50.0, shooter)
	check(player.health == Config.MAX_HEALTH, "protegido: o dano não entra")
	check(player.robot.get_node_or_null("Head") != null and player.assembling(), "as peças voltam ao robô e encaixam")
	await frames(60)
	check(not player.assembling(), "o robô fica montado")
	var arms: Node3D = player.robot.get_node_or_null("Arm")
	var gun: Node3D = player.robot.get_node("Gun")
	if arms != null and gun.has_meta("arm_rest"):
		var rel: Transform3D = arms.transform.affine_inverse() * gun.transform
		check(rel.origin.distance_to((gun.get_meta("arm_rest") as Transform3D).origin) < 0.05, "a arma volta ao antebraço")
	await frames(int(Config.SPAWN_SHIELD * 60.0) + 5)
	check(player.shield == 0.0, "o escudo acaba")
	player.take_damage(10.0, shooter)
	check(is_equal_approx(player.health, 90.0), "depois do escudo, o dano volta a contar")
	print("CASTLE SIEGE VIDA OK: mortes ", player.deaths)
	cs.free()
	quit(failures)
