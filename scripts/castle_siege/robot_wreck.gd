extends Node3D
## O robô desfeito em peças, como um brinquedo de encaixar: ao morrer, a cabeça, os braços (com
## a arma), as pernas e o tronco saltam uns dos outros, rodam, caem e ressaltam no chão. Ao
## renascer, as mesmas peças voltam ao robô e encaixam no sítio, a voar de cima, uma a uma.
##
## Trabalha sobre um corpo do Robots.build: as juntas (Head, Arm, Gun, LegL, LegR e, nos robôs novos, a bacia e as ombreiras) e as malhas
## do tronco. As peças guardam o sítio de repouso (o do robô acabado de montar).

const Robots = preload("res://scripts/presentation/robots.gd")

const JOINTS := ["Head", "Arm", "Gun", "LegL", "LegR", "Pelvis", "PadL", "PadR"]
const GRAVITY := 16.0
const ASSEMBLE_TIME := 0.75

var body: Node3D
var broken: bool = false
var assembling: float = -1.0       # 0..1 enquanto as peças voltam (-1 = parado)
var _rest: Dictionary = {}         # peça → Transform3D de repouso (no pai original)
var _parent: Dictionary = {}       # peça → pai original
var _torso: Node3D                 # o tronco (as malhas do corpo) junto numa peça
var _pieces: Array = []            # [{node, vel, axis, spin}]
var _floor_y := 0.0
var _from: Array = []              # posição de partida de cada peça a montar

## Guarda o robô acabado de montar (antes de qualquer animação).
func setup(p_body: Node3D) -> void:
	body = p_body
	name = "Destrocos"
	for joint_name in JOINTS:
		var joint: Node3D = body.get_node_or_null(joint_name)
		if joint != null:
			_rest[joint] = joint.transform
			_parent[joint] = body
	_torso = Node3D.new()
	_torso.name = "Tronco"
	for child in body.get_children():
		if child is MeshInstance3D:
			_rest[child] = child.transform
			_parent[child] = body

## O tronco só está na árvore enquanto o robô está desfeito: se sobrar fora dela, vai com o resto.
func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _torso != null and is_instance_valid(_torso) and _torso.get_parent() == null:
		_torso.free()

func is_busy() -> bool:
	return broken or assembling >= 0.0

## Desfaz o robô. `from`: de onde veio o golpe final (as peças voam para o lado oposto).
func break_apart(from: Vector3, floor_y: float) -> void:
	if broken:
		return
	broken = true
	assembling = -1.0
	_floor_y = floor_y
	_pieces.clear()
	var centre: Vector3 = body.global_position + Vector3(0, 0.9 * body.scale.y, 0)
	var away := Vector3(centre.x - from.x, 0.0, centre.z - from.z)
	away = away.normalized() if away.length() > 0.01 else -body.global_transform.basis.z
	# O tronco: as malhas do corpo passam para uma peça própria, no mesmo sítio.
	add_child(_torso)
	_torso.global_transform = body.global_transform
	for mesh in _rest.keys():
		if mesh is MeshInstance3D and mesh.get_parent() == body:
			mesh.reparent(_torso, true)
	_pieces.append(_piece(_torso, away * 2.2 + Vector3.UP * 2.4, away.cross(Vector3.UP).normalized(), -3.2))
	for joint_name in JOINTS:
		var joint: Node3D = body.get_node_or_null(joint_name)
		if joint == null:
			continue
		joint.reparent(self, true)
		var out: Vector3 = joint.global_position - centre
		out.y = 0.0
		out = out.normalized() if out.length() > 0.01 else away
		var up: float = 5.5 if joint_name == "Head" else randf_range(2.5, 4.5)
		var axis := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)).normalized()
		_pieces.append(_piece(joint, out * randf_range(1.5, 3.2) + away * 1.6 + Vector3.UP * up, axis, randf_range(5.0, 11.0)))

## Volta a montar o robô no sítio do corpo, peça a peça a cair de cima.
func reassemble() -> void:
	if not broken:
		return
	broken = false
	_pieces.clear()
	_from.clear()
	for mesh in _rest.keys():
		if mesh is MeshInstance3D and mesh.get_parent() == _torso:
			mesh.reparent(body, false)
	if _torso.get_parent() == self:
		remove_child(_torso)
	var order := 0
	for piece in _rest.keys():
		var node: Node3D = piece
		if node.get_parent() != body:
			node.reparent(body, false)
		var rest: Transform3D = _rest[piece]
		# Cada peça parte de cima e de lado, rodada, e encaixa no sítio.
		var side := Vector3(randf_range(-1, 1), 0.0, randf_range(-1, 1)).normalized() * randf_range(0.5, 1.1)
		var start := Transform3D(rest.basis.rotated(Vector3(randf_range(-1, 1), 1, randf_range(-1, 1)).normalized(), randf_range(1.5, 3.0)), rest.origin + side + Vector3(0, 1.4 + 0.25 * order, 0))
		_from.append([node, start, rest, 0.12 * order / maxf(_rest.size() - 1, 1)])
		node.transform = start
		order += 1
	assembling = 0.0

## Uma peça a voar: roda à volta do seu meio e assenta no chão pela sua espessura.
func _piece(node: Node3D, vel: Vector3, axis: Vector3, spin: float) -> Dictionary:
	var box := AABB()
	var first := true
	for mesh in node.find_children("*", "MeshInstance3D", true, false):
		var m: MeshInstance3D = mesh
		if m.mesh == null:
			continue
		var b: AABB = node.global_transform.affine_inverse() * m.global_transform * m.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var size: Vector3 = box.size if not first else Vector3.ONE * 0.3
	return {"node": node, "vel": vel, "axis": axis, "spin": spin, "centre": box.get_center() if not first else Vector3.ZERO,
		"r": clampf(minf(size.x, minf(size.y, size.z)) * 0.5, 0.06, 0.4)}

func _physics_process(dt: float) -> void:
	if broken:
		for p in _pieces:
			var node: Node3D = p.node
			var vel: Vector3 = p.vel
			var spin: float = p.spin
			vel.y -= GRAVITY * dt
			node.global_position += vel * dt
			var centre: Vector3 = node.global_transform * (p.centre as Vector3)
			if absf(spin) > 0.01:
				var turn := Basis(p.axis, spin * dt)
				var xf: Transform3D = node.global_transform
				xf.basis = turn * xf.basis
				xf.origin = centre + turn * (xf.origin - centre)
				node.global_transform = xf
			# Bate no chão: ressalta, perde força e acaba por ficar.
			var r: float = p.r
			if centre.y < _floor_y + r:
				node.global_position.y += _floor_y + r - centre.y
				if vel.y < 0.0:
					vel.y = -vel.y * 0.32
					vel.x *= 0.62
					vel.z *= 0.62
					spin *= 0.55
				if absf(vel.y) < 0.6:
					vel.y = 0.0
					vel.x *= 0.9
					vel.z *= 0.9
					spin *= 0.9
			p.vel = vel
			p.spin = spin

func _process(dt: float) -> void:
	if assembling < 0.0:
		return
	assembling = minf(assembling + dt / ASSEMBLE_TIME, 1.0)
	for item in _from:
		var node: Node3D = item[0]
		var delay: float = item[3]
		var t: float = clampf((assembling - delay) / maxf(1.0 - delay, 0.01), 0.0, 1.0)
		node.transform = (item[1] as Transform3D).interpolate_with(item[2], _back(t))
	if assembling >= 1.0:
		for item in _from:
			(item[0] as Node3D).transform = item[2]
		_from.clear()
		assembling = -1.0
		Robots.carry_gun(body)

## Chega ao sítio com um pequeno passo além e volta (encaixe).
static func _back(t: float) -> float:
	var c := 1.6
	var u: float = t - 1.0
	return 1.0 + (c + 1.0) * u * u * u + c * u * u
