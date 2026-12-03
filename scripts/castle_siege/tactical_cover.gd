extends Node3D

signal changed(index: int, intact: bool)

var positions: Array
var size: Vector3
var alive: Array = []
var body: StaticBody3D
var mesh: MultiMesh
var robots: Array = []
var remote := false
var armor: Dictionary = {}

func _physics_process(dt: float) -> void:
	for i in armor.keys():
		armor[i] -= dt
		if armor[i] <= 0.0:
			armor.erase(i)
	if armor.is_empty():
		set_physics_process(false)

func reinforce_near(point: Vector3, radius: float, team: int) -> void:
	for i in positions.size():
		if alive[i] and belongs_to(i, team) and point.distance_to(positions[i]) <= radius:
			armor[i] = 10.0
	if not armor.is_empty():
		set_physics_process(true)

func belongs_to(index: int, team: int) -> bool:
	return positions[index].x < 0.0 if team == 0 else positions[index].x > 0.0

func setup(points: Array, dimensions: Vector3) -> void:
	set_physics_process(false)
	positions = points.duplicate()
	size = dimensions
	body = StaticBody3D.new()
	body.collision_layer = 1 | 4
	body.collision_mask = 0
	body.set_meta("tactical_cover", true)
	add_child(body)
	var box := BoxShape3D.new()
	box.size = size
	var box_mesh := BoxMesh.new()
	box_mesh.size = size
	mesh = MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.mesh = box_mesh
	mesh.instance_count = positions.size()
	var visual := MultiMeshInstance3D.new()
	visual.multimesh = mesh
	var material := StandardMaterial3D.new()
	material.albedo_color = Color("b19466")
	material.roughness = 0.9
	visual.material_override = material
	add_child(visual)
	for i in positions.size():
		alive.append(true)
		var shape := CollisionShape3D.new()
		shape.shape = box
		shape.position = positions[i]
		body.add_child(shape)
		mesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, positions[i]))

func set_intact(index: int, intact: bool, broadcast: bool = true) -> void:
	if index < 0 or index >= alive.size() or alive[index] == intact:
		return
	if intact and broadcast:
		var bounds := AABB(positions[index] - size * 0.5 - Vector3(0.5, 0, 0.5), size + Vector3(1, 0, 1))
		for robot in robots:
			if is_instance_valid(robot) and robot.alive and bounds.has_point(robot.global_position + Vector3.UP):
				return
	alive[index] = intact
	(body.get_child(index) as CollisionShape3D).set_deferred("disabled", not intact)
	mesh.set_instance_transform(index, Transform3D(Basis.IDENTITY if intact else Basis.from_scale(Vector3.ONE * 0.001), positions[index]))
	if broadcast and not remote:
		changed.emit(index, intact)

func destroy_near(point: Vector3, radius: float, defending_team: int = -1) -> void:
	if remote:
		return
	for i in positions.size():
		var nearest: Vector3 = (point as Vector3).clamp(positions[i] - size * 0.5, positions[i] + size * 0.5)
		if not armor.has(i) and (defending_team < 0 or belongs_to(i, defending_team)) and point.distance_to(nearest) <= radius:
			set_intact(i, false)

func restore_near(point: Vector3, radius: float) -> void:
	if remote:
		return
	for i in positions.size():
		if point.distance_to(positions[i]) <= radius:
			set_intact(i, true)
