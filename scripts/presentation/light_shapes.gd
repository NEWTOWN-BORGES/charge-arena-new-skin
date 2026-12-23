extends RefCounted
## As formas de luz de que são feitos os poderes e as ultimates: anéis, feixes, bolas (shaders/fx_light.gdshader) e marcas de energia
## no chão (shaders/fx_floor.gdshader). Cada peça leva o seu material, para se poder apagar sozinha (`fade`).

const LIGHT = preload("res://shaders/fx_light.gdshader")
const FLOOR = preload("res://shaders/fx_floor.gdshader")
const SPREAD := 4.2                         # a carta tem esta largura, em meias larguras do corpo: o resto é halo
const STEPS := 72
enum Mark {SHOCK, FROST, SEAL, BURN, VORTEX, WEB, FIELD, BLOSSOM, ACID}

static var meshes: Dictionary = {}

static func paint(shape: int, color: Color) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = LIGHT
	mat.set_shader_parameter("shape", shape)
	mat.set_shader_parameter("tint", Color(color, 1.0))
	mat.set_shader_parameter("strength", color.a)
	mat.set_shader_parameter("body", 1.0 / SPREAD)
	return mat

static func _node(parent: Node3D, mesh: Mesh, at: Vector3, mat: ShaderMaterial) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = at
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

## Um anel deitado (no plano XZ do nó).
static func ring(parent: Node3D, at: Vector3, radius: float, thickness: float, color: Color) -> MeshInstance3D:
	var key := "ring%.3f/%.3f" % [radius, thickness]
	if not meshes.has(key):
		var half := minf(thickness * SPREAD, radius * 0.95)
		var points := PackedVector3Array()
		var uvs := PackedVector2Array()
		var index := PackedInt32Array()
		for k in STEPS + 1:
			var way := Vector3(cos(k * TAU / STEPS), 0, sin(k * TAU / STEPS))
			for side in [-1.0, 0.0, 1.0]:
				points.append(way * (radius + half * side))
				uvs.append(Vector2(side, k / float(STEPS)))
		for k in STEPS:
			for lane in 2:
				var a := k * 3 + lane
				index.append_array([a, a + 1, a + 4, a, a + 4, a + 3])
		meshes[key] = _mesh(points, uvs, index)
	return _node(parent, meshes[key], at, paint(0, color))

## Um feixe ao longo do Y do nó, com `length` de comprimento e centrado nele.
static func rod(parent: Node3D, at: Vector3, radius: float, length: float, color: Color) -> MeshInstance3D:
	var key := "rod%.3f/%.3f" % [radius, length]
	if not meshes.has(key):
		var half := radius * SPREAD * 0.62
		var points := PackedVector3Array()
		var uvs := PackedVector2Array()
		var index := PackedInt32Array()
		for row in 2:
			for side in [-1.0, 0.0, 1.0]:
				points.append(Vector3(half * side, (row - 0.5) * length, 0))
				uvs.append(Vector2(side, row))
		index.append_array([0, 1, 4, 0, 4, 3, 1, 2, 5, 1, 5, 4])
		var mesh := _mesh(points, uvs, index)
		# (A carta vira-se no shader: a caixa tem de a apanhar de todos os lados.)
		mesh.custom_aabb = AABB(Vector3(-half, -length * 0.5, -half), Vector3(half * 2.0, length, half * 2.0))
		meshes[key] = mesh
	var mat := paint(1, color)
	mat.set_shader_parameter("body", 1.0 / (SPREAD * 0.62))
	return _node(parent, meshes[key], at, mat)

## Um feixe de um ponto ao outro.
static func bar(parent: Node3D, a: Vector3, b: Vector3, radius: float, color: Color) -> MeshInstance3D:
	var length := maxf(a.distance_to(b), 0.001)
	var node := rod(parent, (a + b) * 0.5, radius, 1.0, color)
	var along := (b - a) / length
	var side := along.cross(Vector3.FORWARD if absf(along.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	node.basis = Basis(side, along * length, side.cross(along))
	return node

## Uma bola de energia, sempre virada para a câmara; o diâmetro é o do corpo.
static func ball(parent: Node3D, at: Vector3, diameter: float, color: Color) -> MeshInstance3D:
	if not meshes.has("ball"):
		var card := QuadMesh.new()
		card.size = Vector2.ONE
		card.custom_aabb = AABB(Vector3.ONE * -0.7, Vector3.ONE * 1.4)
		var points := PackedVector3Array([Vector3(-0.5, -0.5, 0), Vector3(0.5, -0.5, 0), Vector3(0.5, 0.5, 0), Vector3(-0.5, 0.5, 0)])
		var mesh := _mesh(points, PackedVector2Array([Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]), PackedInt32Array([0, 1, 2, 0, 2, 3]))
		mesh.custom_aabb = card.custom_aabb
		meshes["ball"] = mesh
	var mat := paint(2, color)
	mat.set_shader_parameter("body", 0.42)
	var node := _node(parent, meshes["ball"], at, mat)
	node.scale = Vector3.ONE * diameter * 2.2
	return node

## Uma cortina de luz de pé, ao longo do X do nó, a subir do chão e a desfazer-se.
static func curtain(parent: Node3D, at: Vector3, span: float, tall: float, color: Color) -> MeshInstance3D:
	if not meshes.has("curtain"):
		meshes["curtain"] = _mesh(PackedVector3Array([Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0.5, 1, 0), Vector3(-0.5, 1, 0)]),
			PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), PackedInt32Array([0, 1, 2, 0, 2, 3]))
	var node := _node(parent, meshes["curtain"], at, paint(3, color))
	node.scale = Vector3(span, tall, 1.0)
	return node

## Uma marca de energia no chão, com `size` de largura e de fundo.
static func mark(parent: Node3D, at: Vector3, size: Vector2, style: int, color: Color, cells: float = 9.0) -> MeshInstance3D:
	if not meshes.has("mark"):
		var card := PlaneMesh.new()
		card.size = Vector2.ONE
		meshes["mark"] = card
	var mat := ShaderMaterial.new()
	mat.shader = FLOOR
	mat.set_shader_parameter("style", style)
	mat.set_shader_parameter("tint", Color(color, 1.0))
	mat.set_shader_parameter("strength", color.a)
	mat.set_shader_parameter("cells", cells)
	mat.set_shader_parameter("seed", randf())
	mat.set_shader_parameter("aspect", size / maxf(size.x, size.y))
	mat.set_shader_parameter("progress", 0.0)
	var node := _node(parent, meshes["mark"], at, mat)
	node.scale = Vector3(size.x, 1.0, size.y)
	return node

static func is_light(mat) -> bool:
	return mat is ShaderMaterial and (mat.shader == LIGHT or mat.shader == FLOOR)

static func _mesh(points: PackedVector3Array, uvs: PackedVector2Array, index: PackedInt32Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
