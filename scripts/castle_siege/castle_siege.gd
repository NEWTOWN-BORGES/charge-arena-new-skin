extends Node3D
## Castle Siege 2v2 — orquestrador. Monta o mapa de 3 rotas e os dois castelos de tijolos,
## coloca o jogador + 1 bot aliado contra 2 bots, simula as balas e as habilidades, e decide
## a vitória pela destruição real dos tijolos (não por uma barra de vida).

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Brick = preload("res://scripts/castle_siege/brick.gd")
const FpsPlayer = preload("res://scripts/castle_siege/fps_player.gd")
const SiegeBot = preload("res://scripts/castle_siege/siege_bot.gd")
const SiegeHud = preload("res://scripts/castle_siege/siege_hud.gd")

const BLUE_SPAWN := Vector3(0, 0.9, 20.0)
const RED_SPAWN := Vector3(0, 0.9, -20.0)

var bullets: Node3D
var hud: SiegeHud
var player: FpsPlayer
var characters: Array = []          # todos os personagens (jogador + bots)

var team_bricks := {Config.TEAM_BLUE: [], Config.TEAM_RED: []}
var team_destroyed := {Config.TEAM_BLUE: [], Config.TEAM_RED: []}  # para a reparação
var team_initial := {Config.TEAM_BLUE: 0, Config.TEAM_RED: 0}

var match_over := false
var elapsed := 0.0
var _missiles: Array = []
var stats := {"bricks": 0, "kills": 0, "repairs": 0, "struct_dmg": 0.0, "player_dmg": 0.0}

func _ready() -> void:
	_setup_environment()
	_build_arena()
	_build_castle(Config.TEAM_BLUE, BLUE_SPAWN)
	_build_castle(Config.TEAM_RED, RED_SPAWN)
	team_initial[Config.TEAM_BLUE] = _alive_valid(Config.TEAM_BLUE)
	team_initial[Config.TEAM_RED] = _alive_valid(Config.TEAM_RED)

	bullets = Node3D.new()
	bullets.name = "Bullets"
	add_child(bullets)

	_spawn_combatants()

	hud = SiegeHud.new()
	add_child(hud)
	hud.setup(self, player)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# ---------------------------------------------------------------- mundo / mapa

func _setup_environment() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("0a111e")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8ea4c4")
	env.ambient_light_energy = 0.9
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff5e6")
	sun.light_energy = 1.2
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.shadow_enabled = true
	add_child(sun)

func _build_arena() -> void:
	var w := Config.ARENA_WIDTH
	var l := Config.ARENA_LENGTH
	# chão (visual + colisão)
	var floor_node := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(w + 6.0, l + 6.0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("141e2e")
	fmat.roughness = 0.6
	floor_node.mesh = pm
	floor_node.material_override = fmat
	add_child(floor_node)

	var fb := StaticBody3D.new()
	var fc := CollisionShape3D.new()
	var fbox := BoxShape3D.new()
	fbox.size = Vector3(w + 8.0, 0.5, l + 8.0)
	fc.shape = fbox
	fc.position.y = -0.25
	fb.add_child(fc)
	add_child(fb)

	var h := 3.5
	# muralhas perimetrais
	_wall(Vector3(0, h * 0.5, -l * 0.5), Vector3(w, h, 1.0), Color("223247"))
	_wall(Vector3(0, h * 0.5, l * 0.5), Vector3(w, h, 1.0), Color("223247"))
	_wall(Vector3(-w * 0.5, h * 0.5, 0), Vector3(1.0, h, l), Color("223247"))
	_wall(Vector3(w * 0.5, h * 0.5, 0), Vector3(1.0, h, l), Color("223247"))
	# divisórias das 3 rotas (com aberturas de transição ao centro)
	for sgn in [-1.0, 1.0]:
		_wall(Vector3(sgn * Config.LANE_X, h * 0.4, -9.0), Vector3(0.8, h * 0.8, 13.0), Color("1e2a3b"))
		_wall(Vector3(sgn * Config.LANE_X, h * 0.4, 9.0), Vector3(0.8, h * 0.8, 13.0), Color("1e2a3b"))
	# coberturas centrais
	_wall(Vector3(0, h * 0.5, 0), Vector3(2.4, h, 2.4), Color("324760"))
	_wall(Vector3(-Config.LANE_X * 0.5, h * 0.4, 0), Vector3(1.4, h * 0.8, 1.4), Color("283b52"))
	_wall(Vector3(Config.LANE_X * 0.5, h * 0.4, 0), Vector3(1.4, h * 0.8, 1.4), Color("283b52"))

func _wall(pos: Vector3, size: Vector3, col: Color) -> void:
	var body := StaticBody3D.new()
	body.position = pos
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.5
	mi.mesh = bm
	mi.material_override = mat
	body.add_child(mi)
	add_child(body)

# ---------------------------------------------------------------- castelos

func _build_castle(team: int, base: Vector3) -> void:
	var color := Config.team_color(team)
	var bw: float = Config.BRICK_SIZE.x
	var bh: float = Config.BRICK_SIZE.y
	var bd: float = Config.BRICK_SIZE.z
	var cols := 8        # largura em blocos
	var rows := 6        # profundidade em blocos
	var floors := 4      # altura em tijolos
	var forward := -1.0 if team == Config.TEAM_BLUE else 1.0
	var half_w := (cols * bw) * 0.5
	var half_d := (rows * bd) * 0.5

	for f in range(floors):
		var y := (f + 0.5) * bh
		var material := _material_for_floor(f, floors)
		# frente (com portão aberto no rés-do-chão) e traseira
		for c in range(cols):
			var x := (c - (cols - 1) * 0.5) * bw
			var is_gate: bool = (c >= cols / 2 - 1 and c <= cols / 2)
			if not (f == 0 and is_gate):
				_add_brick(team, base + Vector3(x, y, forward * half_d), material, color)
			_add_brick(team, base + Vector3(x, y, -forward * half_d), material, color)
		# lados
		for r in range(1, rows - 1):
			var z := (r - (rows - 1) * 0.5) * bd
			_add_brick(team, base + Vector3(-half_w, y, z), material, color)
			_add_brick(team, base + Vector3(half_w, y, z), material, color)

func _material_for_floor(f: int, floors: int) -> String:
	if f == 0:
		return "blindado"
	elif f >= floors - 1:
		return "normal"
	return "reforcado"

func _add_brick(team: int, pos: Vector3, material: String, color: Color) -> void:
	var b: Brick = Brick.new()
	b.position = pos
	add_child(b)
	b.setup(team, material, color, true)
	team_bricks[team].append(b)

func _alive_valid(team: int) -> int:
	var n := 0
	for b in team_bricks[team]:
		if is_instance_valid(b) and b.counts_for_win:
			n += 1
	return n

# ---------------------------------------------------------------- combatentes

func _spawn_combatants() -> void:
	player = FpsPlayer.new()
	player.name = "Player"
	add_child(player)
	player.setup(Config.TEAM_BLUE, BLUE_SPAWN)
	player.fired.connect(_on_player_fired)
	player.ultimate_requested.connect(_on_player_ultimate)
	characters.append(player)

	# aliado de suporte (BROTO): repara o castelo azul
	var ally := _make_bot(Config.TEAM_BLUE, BLUE_SPAWN + Vector3(2.0, 0, 0), "support")
	# inimigos: um atacante, um defensor
	_make_bot(Config.TEAM_RED, RED_SPAWN + Vector3(-2.0, 0, 0), "attacker")
	_make_bot(Config.TEAM_RED, RED_SPAWN + Vector3(2.0, 0, 0), "defender")

func _make_bot(team: int, pos: Vector3, role: String) -> SiegeBot:
	var bot: SiegeBot = SiegeBot.new()
	add_child(bot)
	bot.setup(team, pos, role, self)
	characters.append(bot)
	return bot

# ---------------------------------------------------------------- interface dos bots

func closest_enemy_character(pos: Vector3, team: int) -> Node:
	var best: Node = null
	var best_d := INF
	for c in characters:
		if not is_instance_valid(c):
			continue
		if c.team == team or c.dead:
			continue
		var d := pos.distance_to(c.global_position)
		if d < best_d:
			best_d = d
			best = c
	return best

func closest_enemy_brick(pos: Vector3, team: int) -> Node:
	var enemy := Config.TEAM_RED if team == Config.TEAM_BLUE else Config.TEAM_BLUE
	var best: Node = null
	var best_d := INF
	for b in team_bricks[enemy]:
		if is_instance_valid(b):
			var d := pos.distance_to(b.global_position)
			if d < best_d:
				best_d = d
				best = b
	return best

func own_castle_damaged(team: int) -> bool:
	return team_destroyed[team].size() > 0

# ---------------------------------------------------------------- balas

func _on_player_fired(origin: Vector3, dir: Vector3) -> void:
	spawn_bullet(origin, dir, Config.TEAM_BLUE, "player")

func spawn_bullet(origin: Vector3, dir: Vector3, team: int, owner: String = "bot") -> void:
	var b := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.14
	s.height = 0.28
	b.mesh = s
	var col := Config.team_color(team)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 3.0
	b.material_override = mat
	b.position = origin
	b.set_meta("dir", dir.normalized())
	b.set_meta("team", team)
	b.set_meta("owner", owner)
	b.set_meta("life", Config.BULLET_LIFE)
	bullets.add_child(b)

func _process_bullets(dt: float) -> void:
	var space := get_world_3d().direct_space_state
	for b in bullets.get_children():
		var life: float = b.get_meta("life", 0.0) - dt
		if life <= 0.0:
			b.queue_free()
			continue
		b.set_meta("life", life)
		var dir: Vector3 = b.get_meta("dir")
		var team: int = b.get_meta("team")
		var owner: String = b.get_meta("owner", "bot")
		var from: Vector3 = b.global_position
		var to: Vector3 = from + dir * Config.BULLET_SPEED * dt
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to))
		if hit.is_empty():
			b.global_position = to
			continue
		b.global_position = hit.position
		var collider: Object = hit.collider
		if collider is Brick:
			if collider.team != team:
				_hit_brick(collider, team, owner)
		elif collider != null and collider.has_meta("is_character"):
			if collider.get_meta("team", -1) != team:
				_hit_character(collider, owner)
		b.queue_free()

func _hit_brick(brick: Brick, team: int, owner: String) -> void:
	var dmg := Config.brick_damage(brick.material_kind)
	if owner == "player":
		stats.struct_dmg += dmg
	if brick.take_damage(dmg):
		_destroy_brick(brick)
		if owner == "player":
			stats.bricks += 1
		# a ultimate do jogador carrega com os tijolos inimigos destruídos pela equipa azul
		if team == Config.TEAM_BLUE and is_instance_valid(player):
			player.abilities.add_ult_progress()

func _destroy_brick(brick: Brick) -> void:
	var team: int = brick.team
	if brick.counts_for_win:
		team_destroyed[team].append({"pos": brick.position, "material": brick.material_kind, "color": Config.team_color(team)})
	team_bricks[team].erase(brick)
	brick.queue_free()
	_check_win()

func _hit_character(target: Node, owner: String) -> void:
	var was_dead: bool = target.dead
	target.take_damage(Config.DMG_PLAYER)
	if owner == "player":
		stats.player_dmg += Config.DMG_PLAYER
		if target.dead and not was_dead:
			stats.kills += 1

# ---------------------------------------------------------------- ultimate + reparação

func _on_player_ultimate() -> void:
	if not player.abilities.ult_ready():
		return
	player.abilities.consume_ult()
	_launch_missile_rain(Config.TEAM_RED)

func _launch_missile_rain(target_team: int) -> void:
	var center := RED_SPAWN if target_team == Config.TEAM_RED else BLUE_SPAWN
	for i in range(Config.ULT_MISSILES):
		var offset := Vector3(randf_range(-4.5, 4.5), 0, randf_range(-3.5, 3.5))
		var target := center + offset
		var m := MeshInstance3D.new()
		var cap := CapsuleMesh.new()
		cap.radius = 0.18
		cap.height = 0.9
		m.mesh = cap
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Config.COLOR_GOLD
		mat.emission_enabled = true
		mat.emission = Config.COLOR_GOLD
		mat.emission_energy_multiplier = 4.0
		m.material_override = mat
		m.position = target + Vector3(randf_range(-2, 2), 16.0 + i * 0.6, randf_range(-2, 2))
		add_child(m)
		_missiles.append({"node": m, "target": target, "team": target_team})

func _process_missiles(dt: float) -> void:
	for i in range(_missiles.size() - 1, -1, -1):
		var mi: Dictionary = _missiles[i]
		var node: Node3D = mi.node
		if not is_instance_valid(node):
			_missiles.remove_at(i)
			continue
		node.global_position = node.global_position.move_toward(mi.target, 34.0 * dt)
		if node.global_position.distance_to(mi.target) < 0.4:
			_missile_impact(mi.target, mi.team)
			node.queue_free()
			_missiles.remove_at(i)

func _missile_impact(pos: Vector3, team: int) -> void:
	var r2 := Config.ULT_MISSILE_RADIUS * Config.ULT_MISSILE_RADIUS
	for b in team_bricks[team].duplicate():
		if is_instance_valid(b) and b.global_position.distance_squared_to(pos) <= r2:
			stats.struct_dmg += Config.ULT_MISSILE_DMG
			if b.take_damage(Config.ULT_MISSILE_DMG):
				_destroy_brick(b)
				stats.bricks += 1

func do_repair(team: int) -> void:
	var destroyed: Array = team_destroyed[team]
	if destroyed.is_empty():
		return
	var center := BLUE_SPAWN if team == Config.TEAM_BLUE else RED_SPAWN
	destroyed.sort_custom(func(a, b): return a.pos.distance_to(center) < b.pos.distance_to(center))
	var n: int = mini(Config.REPAIR_COUNT, destroyed.size())
	for i in range(n):
		var rec: Dictionary = destroyed.pop_front()
		var b: Brick = Brick.new()
		b.position = rec.pos
		add_child(b)
		b.setup(team, rec.material, rec.color, true)
		b.hp = b.max_hp * Config.REPAIR_HP_FRACTION
		team_bricks[team].append(b)
	stats.repairs += 1

# ---------------------------------------------------------------- fim de jogo

func _check_win() -> void:
	if match_over:
		return
	if _alive_valid(Config.TEAM_RED) <= 0:
		_end(true)
	elif _alive_valid(Config.TEAM_BLUE) <= 0:
		_end(false)

func _end(player_won: bool) -> void:
	match_over = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	hud.show_end(player_won, stats)

func restart_match() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().reload_current_scene()

# ---------------------------------------------------------------- loop

func _physics_process(dt: float) -> void:
	if match_over:
		return
	elapsed += dt
	_process_bullets(dt)
	_process_missiles(dt)
	_update_hud()

func _update_hud() -> void:
	if hud == null or not is_instance_valid(player):
		return
	if player.dead:
		hud.show_respawn(player.respawn_timer)
	else:
		hud.clear_respawn()
	var bi: int = team_initial[Config.TEAM_BLUE]
	var ri: int = team_initial[Config.TEAM_RED]
	hud.update_live({
		"blue_bricks": _alive_valid(Config.TEAM_BLUE),
		"red_bricks": _alive_valid(Config.TEAM_RED),
		"blue_pct": int(float(_alive_valid(Config.TEAM_BLUE)) / maxf(1.0, bi) * 100.0),
		"red_pct": int(float(_alive_valid(Config.TEAM_RED)) / maxf(1.0, ri) * 100.0),
		"elapsed": elapsed,
		"hp": player.hp,
		"ammo": player.weapon.ammo,
		"reloading": player.weapon.reloading,
		"ult_ready": player.abilities.ult_ready(),
		"ult_frac": player.abilities.ult_fraction(),
	})
