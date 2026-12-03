extends Node3D
## Coordinates in the Blender collision manifest use Godot metres, Y up.
## Only the animated artwork goes through glTF. The simple shapes below also
## feed the navigation bake and match the hulls used to author that artwork.

const NAME := "COMPLEXO NEXUS"
const HALF := Vector2(90, 65)
const CASTLE_X := 78.0
const TARGET_X := 54.0
const TARGET_LANES := [-35.0, 0.0, 35.0]
const LANES_Z := TARGET_LANES
const CHARGE_STATIONS := [Vector3(0, 0, -35), Vector3.ZERO, Vector3(0, 0, 35)]
const COVER_SIZE := Vector3(1, 3, 5)
const NAV_CELL := 0.25
const NAV_Y := Vector2(-7.0, 16.0)
const SKY := true
const COURT := "cidade"
const COURT_TWIN := "cidade_negra"
const KEY := {"color": Color("f7debd"), "energy": 1.15, "angle": Vector3(-52, -32, 0)}
const TWIN := {"name": "NEXUS", "sub": "turno noturno",
	"sky_top": Color("101e34"), "sky_horizon": Color("4a5967"), "ground_bottom": Color("141f26"),
	"fog": Color("334359"), "fog_density": 0.002, "key": Color("aac8ed"), "key_energy": 0.74,
	"key_angle": Vector3(-38, 40, 0), "ambient": Color("8193a6"), "ambient_energy": 0.68,
	"saturation": 1.05, "contrast": 1.06}

var view
var cover_positions: Array[Vector3] = []
var gates: Array[Dictionary] = []
var _lights: Array[Dictionary] = []
var _sensors: Array[Dictionary] = []
var _check_after := 0.0

static func environment(env: Environment, sky: ProceduralSkyMaterial) -> void:
	sky.sky_top_color = Color("586e80")
	sky.sky_horizon_color = Color("c2b9a2")
	sky.ground_bottom_color = Color("354045")
	sky.ground_horizon_color = sky.sky_horizon_color
	env.ambient_light_color = Color("b5c5ce")
	env.ambient_light_energy = 0.72

static func routes() -> Array:
	var paths: Array = []
	for z: float in LANES_Z:
		paths.append([Vector3(-66, 0, z * 0.4), Vector3(-41, 0, z), Vector3(-13, 0, z), Vector3(0, 0, z), Vector3(13, 0, z), Vector3(41, 0, z), Vector3(66, 0, z * 0.4)])
	return paths

static func spawn_exits(team: int) -> Array[Vector3]:
	var facing := 1.0 if team == 0 else -1.0
	var center := Vector3(-CASTLE_X * facing, 0, 0)
	return [center + Vector3(10.2 * facing, 0, 0), center + Vector3(-5 * facing, 0, -10.5), center + Vector3(-5 * facing, 0, 10.5)]

static func vec(coords: Array) -> Vector3:
	return Vector3(coords[0], coords[1], coords[2])

static func build(game) -> void:
	var model := load("res://assets/nexus/nexus.glb") as PackedScene
	var manifest := load("res://assets/nexus/nexus_layout.json") as JSON
	assert(model != null and manifest != null, "NEXUS: arte GLB ou planta em falta")
	game.nexus_layout = manifest.data
	var controller = game.map.new()
	controller.name = "ComplexoNexus"
	controller.view = game
	game.nexus = controller
	game.add_child(controller)
	var architecture := model.instantiate()
	controller.add_child(architecture)
	for player: AnimationPlayer in architecture.find_children("*", "AnimationPlayer", true, false):
		for clip in player.get_animation_list():
			if clip != &"RESET":
				player.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
				player.play(clip)
				break
	for hull: Dictionary in game.nexus_layout.boxes:
		var yaw := deg_to_rad(float(hull.get("yaw", 0.0)))
		game.world.add_shape(game.world._box_shape(vec(hull.s)), Transform3D(Basis(Vector3.UP, yaw), vec(hull.p)))
	for ramp: Dictionary in game.nexus_layout.ramps:
		game.ramp(vec(ramp.a), vec(ramp.b), float(ramp.width))
	for point: Array in game.nexus_layout.covers:
		controller.cover_positions.append(vec(point))
	controller._add_sparks(Vector3(-5.12, 3.3, -2.0), game.weak_device)
	controller._add_sparks(Vector3(5.12, 3.5, 37.0), game.weak_device)
	if game.objective == "sobrecarga" and not game.free_mode:
		controller._build_sectors(game.nexus_layout.sectors)

func _add_sparks(at: Vector3, weak: bool) -> void:
	var emitter := CPUParticles3D.new()
	emitter.amount = 5 if weak else 10
	emitter.lifetime = 0.65
	emitter.explosiveness = 0.94
	emitter.randomness = 0.36
	emitter.direction = Vector3(0.7, 0.45, 0.3)
	emitter.spread = 48.0
	emitter.gravity = Vector3(0, -6.5, 0)
	emitter.initial_velocity_min = 0.7
	emitter.initial_velocity_max = 2.8
	var spark := BoxMesh.new()
	spark.size = Vector3(0.035, 0.075, 0.035)
	spark.material = _material(Color("ffb454"), 2.8)
	emitter.mesh = spark
	emitter.position = at
	add_child(emitter)

func _build_sectors(sectors: Array) -> void:
	for sector: Dictionary in sectors:
		var site := int(sector.site)
		var team := int(sector.team)
		var body := StaticBody3D.new()
		body.name = "Porta_%d_%d" % [team, site]
		body.collision_layer = 5
		body.collision_mask = 0
		add_child(body)
		body.position = vec(sector.p)
		var size := vec(sector.s)
		var shape := CollisionShape3D.new()
		shape.shape = view.world._box_shape(size)
		body.add_child(shape)
		var door_color: Color = [Color("35749b"), Color("535d62"), Color("374452")][site]
		var material := _material(door_color, 0.18 if site == 0 else 0.0)
		if site == 0:
			material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			material.albedo_color.a = 0.65
		var leaf := _box(body, Vector3.ZERO, size, material)
		var stripe := _material([Color("54d7ff"), Color("ffc059"), Color("69dabd")][site], 1.2)
		for y: float in [-0.36, 0.36]:
			_box(leaf, Vector3(0, size.y * y, 0), Vector3(size.x + 0.03, 0.09, size.z + 0.03), stripe)
		gates.append({"team": team, "site": site, "body": body, "shape": shape, "leaf": leaf,
			"bounds": AABB(body.position - size * 0.5, size), "open": false, "height": size.y})
	for team in 2:
		var x := TARGET_X * (-1.0 if team == 0 else 1.0)
		var mat := _material(Color("80e3fa"), 1.8)
		for offset: float in [-6, 6]:
			_box(self, Vector3(x + offset, 3.8, 3), Vector3(0.24, 0.22, 4), mat)
		var light: OmniLight3D
		if not view.weak_device:
			light = OmniLight3D.new()
			light.light_color = mat.emission
			light.light_energy = 0.8
			light.omni_range = 11
			light.position = Vector3(x, 4.7, 0)
			add_child(light)
		_lights.append({"material": mat, "light": light, "failed": false})
		var sensor := _material(Color("4fcfb4"), 1.0)
		var shell := _box(self, Vector3(x, 4.0, TARGET_LANES[2] + 4), Vector3(1, 0.48, 0.8), _material(Color("313a41"), 0))
		_box(shell, Vector3(0, -0.2, -0.3), Vector3(0.56, 0.22, 0.32), sensor)
		_sensors.append({"material": sensor, "origin": shell.position + Vector3.DOWN * 0.5, "alarm": false, "enabled": true})

func _material(color: Color, strength: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.55
	material.emission_enabled = strength > 0
	material.emission = color
	material.emission_energy_multiplier = strength
	return material

func _box(parent: Node3D, at: Vector3, size: Vector3, material: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh.material = material
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = at
	parent.add_child(instance)
	return instance

func _physics_process(dt: float) -> void:
	_check_after -= dt
	if _check_after > 0.0 or view.overload == null:
		return
	_check_after = 0.25
	var changed := false
	for gate in gates:
		var open := not bool(view.overload.site_alive[gate.team][gate.site])
		if open == bool(gate.open):
			continue
		gate.open = open
		(gate.shape as CollisionShape3D).set_deferred("disabled", open)
		var rise := float(gate.height) + 0.16 if open else 0.0
		create_tween().tween_property(gate.leaf, "position:y", rise, 0.55).set_trans(Tween.TRANS_SINE)
		changed = true
	if changed and view.nav != null:
		view.nav.refresh_obstacles()
	for team in _sensors.size():
		var lamp: Dictionary = _lights[team]
		if not view.overload.site_alive[team][1] and not lamp.failed:
			lamp.failed = true
			lamp.material.emission = Color("ff8248")
			lamp.material.emission_energy_multiplier = 0.45
			if lamp.light != null:
				lamp.light.light_color = Color("ff8248")
				lamp.light.light_energy = 0.3
		_monitor_command(team)

func _monitor_command(team: int) -> void:
	var sensor: Dictionary = _sensors[team]
	if not sensor.enabled:
		return
	if not view.overload.site_alive[team][2]:
		sensor.enabled = false
		sensor.material.emission_enabled = false
		sensor.material.albedo_color = Color("253036")
		return
	var alert := false
	for robot in view.robots:
		if robot.team == team or not robot.alive or sensor.origin.distance_squared_to(robot.global_position) > 160.0:
			continue
		var eye: Vector3 = robot.global_position + Vector3.UP
		var query := PhysicsRayQueryParameters3D.create(sensor.origin, eye, 1)
		query.exclude = [robot.get_rid()]
		if get_world_3d().direct_space_state.intersect_ray(query).is_empty():
			alert = true
			break
	if alert != bool(sensor.alarm):
		sensor.alarm = alert
		sensor.material.emission = Color("ff5d53") if alert else Color("4fcfb4")
		if alert:
			view.audio.play_at("ready", sensor.origin, -11.0, 1.18)

func get_navigation_blockers() -> Array[AABB]:
	var blocked: Array[AABB] = []
	for gate in gates:
		if not gate.open:
			blocked.append(gate.bounds)
	return blocked
