extends RefCounted
## O que se vê das abilidades novas e dos combos: o drone que copia as balas, a calda do ácido nos tijolos, o eco, a adrenalina, o
## estoiro de um COMBO e o rasto que cada combo deixa nas balas. arena_view.gd tem um destes (looks): constrói-o com os outros
## efeitos dos poderes e chama `update` a cada quadro.
const Rules = preload("res://scripts/gameplay/arena_rules.gd")
const Combos = preload("res://scripts/gameplay/combos.gd")
const Light = preload("res://scripts/presentation/light_shapes.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const ACID = preload("res://shaders/fx_acid.gdshader")
const DRONE_HEIGHT := 1.30
const DRONE_SCALE := 1.35
const DRONE_ARRIVES := 0.45                       # quanto demora a descer do céu, e a subir quando acaba
const DRONE_HUB := 0.335                          # do centro a cada hélice (tools/blender/drone.py, HUB)
const DRONE_GUN := Vector3(0, -0.165, -0.06)
const DRONE_PAINT := {"shell": "eef2f7", "trim": "39424f", "dark": "20262f", "metal": "aab5c2", "rubber": "14181e", "hazard": "ffb21a", "wear": 0.2}
const ACID_SIZE := Vector3(0.64, 0.60, 0.40)
const ADRENALINE := Color("ff3f72")

var view
var drones: Array = []                            # um por equipa
var goo: ShaderMaterial
var coated: Dictionary = {}                       # tijolo -> a sua calda
var spare: Array = []                             # caldas à espera de tijolo
var beat := 0.0

func _init(owner) -> void:
	view = owner

func build(roots: Array) -> void:
	drones.clear()
	coated.clear()
	spare.clear()
	for team in roots.size():
		drones.append(make_drone(roots[team], team))
		make_pulse(roots[team].get_node("Immune"))

func update(rules, dt: float) -> void:
	for team in mini(drones.size(), rules.powers.size()):
		fly(rules, team, dt)
	coat(rules, dt)

# ------------------------------------------------------------------ o drone
func make_drone(root: Node3D, team: int) -> Node3D:
	var node := Node3D.new()
	node.name = "Drone"
	root.add_child(node)
	var color: Color = view.CYAN if team == 0 else view.CORAL
	var paint := {}
	for role in DRONE_PAINT:
		paint[role] = Color(DRONE_PAINT[role]) if DRONE_PAINT[role] is String else DRONE_PAINT[role]
	paint["team"] = color
	paint["glow"] = color.lightened(0.35)
	var hull := Node3D.new()
	hull.name = "Hull"
	hull.scale = Vector3.ONE * DRONE_SCALE
	node.add_child(hull)
	Robots.prop(view, hull, "drone_corpo", ["drone_corpo"], paint.duplicate())
	for k in 4:
		var rotor := Node3D.new()
		rotor.name = "Rotor%d" % k
		var around := deg_to_rad(45.0 + 90.0 * k)
		rotor.position = Vector3(cos(around), 0, sin(around)) * DRONE_HUB
		hull.add_child(rotor)
		Robots.prop(view, rotor, "drone_helice", ["drone_helice"], paint.duplicate())
	var gun := Node3D.new()
	gun.name = "Gun"
	gun.position = DRONE_GUN
	hull.add_child(gun)
	Robots.prop(view, gun, "drone_canhao", ["drone_canhao"], paint.duplicate())
	var mouth := Node3D.new()
	mouth.name = "Flash"
	mouth.position = Vector3(0, 0, -0.33)
	gun.add_child(mouth)
	# Por baixo, no chão, o anel de quem ele é.
	Light.ring(node, Vector3(0, 0.07, 0), 0.62, 0.030, Color(color, 0.85)).name = "Halo"
	node.hide()
	return node

func fly(rules, team: int, dt: float) -> void:
	var node: Node3D = drones[team]
	var left: float = rules.powers[team].drone_time
	node.visible = left > 0.0
	if left <= 0.0:
		node.set_meta("age", 0.0)
		return
	var age: float = float(node.get_meta("age", 0.0)) + dt
	node.set_meta("age", age)
	var angle: float = rules.drone_angle(team)
	var at: Vector2 = rules.drone_place(team)
	var facing: Vector2 = rules.forward_direction(team, angle)
	var goal := Vector3(at.x, 0, at.y)
	var before: Vector3 = node.position
	node.position = goal if age <= dt * 1.5 else before.lerp(goal, minf(1.0, dt * 14.0))
	var slide: float = (node.position - before).dot(Vector3(-facing.y, 0, facing.x)) / maxf(dt, 0.001) if age > dt * 1.5 else 0.0
	var hull: Node3D = node.get_node("Hull")
	var high: float = 4.0 * (1.0 - smoothstep(0.0, DRONE_ARRIVES, age)) + 4.0 * (1.0 - smoothstep(0.0, 0.35, left))
	hull.position.y = DRONE_HEIGHT + high + sin(view.clock * 3.1 + team * 2.0) * 0.05
	hull.rotation = Vector3(-0.10, atan2(-facing.x, -facing.y), clampf(-slide * 0.10, -0.42, 0.42))
	for k in 4:
		hull.get_node("Rotor%d" % k).rotation.y = view.clock * 34.0 * (1.0 if k % 2 == 0 else -1.0)
	var gun: Node3D = hull.get_node("Gun")
	gun.position.z = lerpf(gun.position.z, DRONE_GUN.z, minf(1.0, dt * 14.0))
	var halo: Node3D = node.get_node("Halo")
	halo.scale = Vector3.ONE * (1.0 + sin(view.clock * 5.0) * 0.06)
	halo.visible = high < 0.4

## De onde saem as balas do drone.
func barrel(team: int) -> Vector3:
	if team >= drones.size():
		return Vector3.ZERO
	var node: Node3D = drones[team].get_node("Hull/Gun/Flash")
	return view.to_local(node.global_position) if node.is_inside_tree() else Vector3.ZERO

func from_drone(rules, ball: Dictionary) -> bool:
	# (Um telemóvel convidado não recebe a marca "drone" na bala: vê de que lado ela saiu.)
	var team := int(ball.owner)
	if ball.get("drone", false):
		return true
	return rules.powers[team].drone_time > 0 and ball.p.distance_to(rules.drone_place(team)) < 0.9 and ball.p.distance_to(rules.players[team].p) > 0.9

func drone_shot(team: int, heading: Vector2) -> void:
	if team >= drones.size() or not drones[team].visible:
		return
	drones[team].get_node("Hull/Gun").position.z = DRONE_GUN.z + 0.09
	if view.fx != null:
		view.fx.muzzle(barrel(team), Vector3(heading.x, 0, heading.y), view.deep(Rules.power_color("drone")), 0.08, 5, 0.7)

func drone_arrives(at: Vector2, team: int) -> void:
	var color: Color = view.CYAN if team == 0 else view.CORAL
	view.floor_mark(at, 2.8, Light.Mark.SEAL, color, 0.8)
	view.schedule(DRONE_ARRIVES * 0.85, func():
		view.floor_mark(at, 3.4, Light.Mark.SHOCK, color, 0.4)
		if view.fx != null:
			view.fx.ring(Vector3(at.x, 0.08, at.y), color, 1.3, 0.4)
			view.fx.embers(Vector3(at.x, 0.2, at.y), color, 10, 2.4, 0.16, 0.6, Vector3.UP, 90.0, 0.5))

# ------------------------------------------------------------------ o ácido
func acid_flash(at: Vector2, pilot: int) -> void:
	# A arma enche-se de verde: salpica e escorre para o chão à volta do robô.
	var color: Color = view.deep(Rules.power_color("acid"))
	var origin: Vector3 = view.cast_origin(at, pilot)
	view.floor_mark(at, 3.4, Light.Mark.BLOSSOM, color, 0.8)
	if view.fx != null:
		view.fx.star(origin, Color("f4ffd0"), 1.8, 0.25)
		for k in 14:
			var way := Vector3(randf_range(-1, 1), randf_range(0.6, 1.6), randf_range(-1, 1)) * 2.6
			view.fx.emit("spark", origin, way, color, 0.22, 0.05, 0.8, -8.0, 0.4, 0.05)
	view.flash(origin, color, 3.0, 0.35, 5.0)

func corrode(event: Dictionary) -> void:
	var index := int(event.get("brick_id", -1))
	if index < 0 or index >= view.brick_nodes.size():
		return
	if not coated.has(index):
		coated[index] = null
	var color: Color = view.deep(Rules.power_color("acid"))
	if view.fx != null:
		var at := Vector3(event.p.x, 0.5, event.p.y)
		view.fx.glow(at, color, 0.8, 0.25)
		for k in 6:
			view.fx.emit("spark", at, Vector3(randf_range(-1.5, 1.5), randf_range(1.2, 2.8), randf_range(-1.5, 1.5)), color.lightened(0.2), 0.16, 0.04, 0.55, -9.0, 0.3, 0.05)

func skin() -> MeshInstance3D:
	if goo == null:
		goo = ShaderMaterial.new()
		goo.shader = ACID
		goo.set_shader_parameter("tint", view.deep(Rules.power_color("acid")))
	var node := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = ACID_SIZE
	node.mesh = box
	node.material_override = goo
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.add_child(node)
	return node

func coat(rules, dt: float) -> void:
	# Um tijolo corroído leva a calda por cima e fumega; quando passa, ou quando ele cai, ela sai.
	if coated.is_empty():
		return
	var bubbling: bool = view.fx != null and fmod(view.clock, 0.12) < dt
	for index in coated.keys():
		var brick: Dictionary = rules.bricks[index] if index < rules.bricks.size() else {}
		if brick.is_empty() or not brick.alive or float(brick.get("acid", 0.0)) <= rules.elapsed:
			if coated[index] != null:
				coated[index].hide()
				spare.append(coated[index])
			coated.erase(index)
			continue
		if coated[index] == null:
			coated[index] = spare.pop_back() if not spare.is_empty() else skin()
			coated[index].show()
		var host: Node3D = view.brick_nodes[index]
		var node: MeshInstance3D = coated[index]
		var size: float = Rules.brick_scale(brick.hp)
		node.position = host.position + Vector3(0, ACID_SIZE.y * 0.5 * size + 0.02, 0)
		node.rotation.y = host.rotation.y
		node.scale = Vector3(host.scale.x, size, host.scale.z)
		if bubbling and randf() < 0.45:
			var over := host.position + Vector3(randf_range(-0.24, 0.24), 0.62 * size, randf_range(-0.14, 0.14))
			view.fx.emit("glow", over, Vector3(0, randf_range(0.5, 0.9), 0), Color(0.80, 1.0, 0.30, 0.85), 0.14, 0.05, 0.6)

# ------------------------------------------------------------------ a adrenalina
func make_pulse(node: Node3D) -> void:
	# O bater do coração, no chão, e dois anéis de velocidade. A bolha só se acende quando ela segura um golpe.
	var heart := Light.ring(node, Vector3(0, 0.08, 0), 1.0, 0.050, Color(ADRENALINE, 0.95))
	heart.name = "Heart"
	var second := Light.ring(node, Vector3(0, 0.55, 0), 0.72, 0.030, Color(ADRENALINE.lightened(0.25), 0.9))
	second.name = "Rush"

func pulse(node: Node3D, state: Dictionary, unit: Node3D, dt: float) -> void:
	beat = fmod(view.clock * 2.3, 1.0)
	node.position = unit.position
	var heart: Node3D = node.get_node("Heart")
	heart.scale = Vector3.ONE * lerpf(0.55, 1.75, 1.0 - pow(1.0 - beat, 2.0))
	heart.material_override.set_shader_parameter("strength", 0.95 * (1.0 - beat))
	node.get_node("Orbit").rotation = Vector3(1.1, view.clock * 7.0, 0)
	node.get_node("Rush").rotation = Vector3(-0.5, -view.clock * 9.0, 0.35)
	var flare: float = maxf(0.0, float(node.get_meta("flare", 0.0)) - dt * 2.4)
	node.set_meta("flare", flare)
	var bubble: Node3D = node.get_node("Bubble")
	bubble.visible = flare > 0.01
	bubble.material_override.set_shader_parameter("strength", flare)
	var last: Vector3 = node.get_meta("was", unit.position)
	node.set_meta("was", unit.position)
	if view.fx == null:
		return
	var moved: Vector3 = unit.position - last
	if fmod(view.clock, 0.05) < dt:
		# Parado, sobe-lhe o calor; a andar, ficam riscos para trás.
		var around := randf() * TAU
		view.fx.emit("glow", unit.position + Vector3(cos(around) * 0.55, 0.15, sin(around) * 0.55), Vector3(0, 2.2, 0), Color(ADRENALINE, 0.9), 0.16, 0.03, 0.55)
		if moved.length() > 0.012:
			for k in 2:
				view.fx.emit("spark", unit.position + Vector3(randf_range(-0.3, 0.3), randf_range(0.2, 1.5), randf_range(-0.3, 0.3)), -moved.normalized() * 6.0, ADRENALINE.lightened(0.2), 0.15, 0.03, 0.30, 0.0, 1.0, 0.16)

# ------------------------------------------------------------------ o eco
func echo_flash(at: Vector2, id: String, pilot: int) -> void:
	# A mesma abilidade outra vez: três ondas que se afastam, da cor do eco para a cor do que ele repete.
	var own: Color = view.deep(Rules.power_color("echo"))
	var other: Color = view.deep(Rules.power_color(id)) if id != "" else own
	var origin: Vector3 = view.cast_origin(at, pilot)
	for k in 3:
		var tint: Color = own.lerp(other, k * 0.5)
		view.schedule(k * 0.12, func():
			view.floor_mark(at, 3.2 + k * 1.5, Light.Mark.SHOCK, tint, 0.45)
			if view.effects.size() < view.effect_limit:
				var ring := Light.ring(view, origin + Vector3(0, 0.25 * k, 0), 1.0, 0.040, Color(tint, 0.95))
				view.effects.append({"node": ring, "v": Vector3.ZERO, "ttl": 0.42, "life": 0.42, "gravity": false, "base": Vector3.ONE * (1.5 + k * 0.7), "grow": true, "tint": tint}))
	if view.fx != null:
		view.fx.star(origin, own.lightened(0.5), 2.2, 0.3)

# ------------------------------------------------------------------ o combo
func combo_burst(event: Dictionary) -> void:
	## O momento do COMBO: duas ondas, uma da cor de cada metade, duas colunas de luz enroscadas e a arena acesa por um instante.
	var entry: Dictionary = Combos.entry(String(event.id))
	if entry.is_empty():
		return
	var first: Color = view.deep(Rules.power_color(entry.of[0]))
	var second: Color = view.deep(Rules.power_color(entry.of[1]))
	var at: Vector2 = event.p
	var origin: Vector3 = view.cast_origin(at, int(event.get("pilot", event.team)))
	view.floor_mark(at, 7.0, Light.Mark.SHOCK, first, 0.55)
	view.schedule(0.10, func(): view.floor_mark(at, 9.5, Light.Mark.SHOCK, second, 0.60))
	view.floor_mark(at, 4.2, Light.Mark.SEAL, first.lerp(second, 0.5), 1.1)
	for k in 2:
		if view.effects.size() >= view.effect_limit:
			break
		var side := Vector3(0.42 if k == 0 else -0.42, 2.6, 0)
		var column := Light.rod(view, Vector3(at.x, 0, at.y) + side, 0.20, 5.2, Color(first if k == 0 else second, 0.95))
		column.material_override.set_shader_parameter("taper", 1.0)
		column.material_override.set_shader_parameter("coil", 0.9)
		view.effects.append({"node": column, "v": Vector3.ZERO, "ttl": 0.65, "life": 0.65, "gravity": false, "base": Vector3.ONE, "keep": true})
	if view.fx != null:
		view.fx.star(origin, Color.WHITE, 4.4, 0.32)
		view.fx.sparks(origin, first, 22, 10.0, 0.15, 0.55, Vector3.UP, 150.0)
		view.fx.sparks(origin, second, 22, 10.0, 0.15, 0.55, Vector3.UP, 150.0)
		view.fx.embers(origin, first.lerp(second, 0.5), 14, 3.4, 0.2, 1.0, Vector3.UP, 60.0, 0.5)
	view.flash(origin, first.lerp(second, 0.5), 6.0, 0.4, 9.5)
	view.hitstop(0.06)
	view.dilate(0.6, 0.20)

func chain_burst(event: Dictionary) -> void:
	## COMBO ×3: as três cores, uma onda atrás da outra, e o campo inteiro a acender-se.
	var at: Vector2 = event.p
	var origin: Vector3 = view.cast_origin(at, int(event.get("pilot", event.team)))
	var ids: Array = event.get("ids", [])
	for n in ids.size():
		var tint: Color = view.deep(Rules.power_color(String(ids[n])))
		view.schedule(n * 0.13, func():
			view.floor_mark(at, 9.0 + n * 4.0, Light.Mark.SHOCK, tint, 0.65)
			view.light_field(tint, 1.0, 0.45)
			if view.fx != null:
				view.fx.sparks(origin, tint, 26, 13.0, 0.17, 0.65, Vector3.UP, 160.0)
				view.fx.ring(Vector3(at.x, 0.1, at.y), tint, 3.0 + n, 0.5))
	if view.fx != null:
		view.fx.star(origin, Color.WHITE, 6.0, 0.4)
	view.hitstop(0.10)
	view.dilate(0.45, 0.35)

## O que cada combo (e o ácido) deixa atrás de uma bala.
func trail(rules, ball: Dictionary, head: Vector3, back: Vector3) -> void:
	var fx = view.fx
	if fx == null or (view.quality_level == 0 and Engine.get_process_frames() % 2 == 0):
		return
	if ball.get("swarm", false):
		fx.emit("glow", head + back * 0.3 + Vector3(randf_range(-0.12, 0.12), randf_range(-0.05, 0.12), randf_range(-0.12, 0.12)), back * 0.6, view.deep(Rules.power_color("magnet")), 0.26, 0.05, 0.35)
	if ball.get("burst", false):
		fx.emit("spark", head + back * 0.4, back * 2.5 + Vector3(randf_range(-1.6, 1.6), randf_range(0, 1.8), randf_range(-1.6, 1.6)), Color("ff9a3d"), 0.17, 0.03, 0.4, -3.0, 1.0, 0.08)
	if ball.get("ice", false):
		fx.emit("glow", head + back * 0.4, back * 0.5 + Vector3(randf_range(-0.5, 0.5), 0.3, randf_range(-0.5, 0.5)), Color("bfeaff"), 0.24, 0.06, 0.5)
	if ball.get("spectral", false):
		fx.emit("glow", head + back * 0.5, Vector3(0, 0.4, 0), view.deep(Rules.power_color("ghost")), 0.34, 0.10, 0.45)
	if ball.get("cue", false):
		fx.emit("spark", head, Vector3(randf_range(-1, 1), randf_range(0, 1), randf_range(-1, 1)) * 2.4, view.deep(Rules.power_color("magnet")), 0.13, 0.02, 0.3, 0.0, 1.0, 0.05)
	if rules.powers[int(ball.owner)].acid_time > 0:
		fx.emit("spark", head + back * 0.35, back * 0.6 + Vector3(0, 0.4, 0), view.deep(Rules.power_color("acid")), 0.16, 0.05, 0.40, -7.0, 0.2, 0.04)
