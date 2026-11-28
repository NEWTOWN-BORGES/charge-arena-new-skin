extends Node3D
## O mapa fixo em "bloco puro": todos os blocos juntos numa malha por material (poucas chamadas
## de desenho e nenhum nó por bloco) e um só corpo estático com as caixas, as cunhas das
## escadas e as rampas.

const BlockMesh = preload("res://scripts/castle_siege/block_mesh.gd")

var body: StaticBody3D
var box_count: int = 0
var _tools: Dictionary = {}       # Material → SurfaceTool
var _box_shapes: Dictionary = {}  # tamanho → BoxShape3D partilhada

func _init() -> void:
	name = "MapaFixo"
	body = StaticBody3D.new()
	body.name = "Colisao"
	body.set_meta("is_map", true)
	body.collision_layer = 1 | 4   # 4: só o mapa (para os raios que atravessam tijolos)
	add_child(body)

## Bloco com centro `pos`; `solid` = com colisão (os caminhos pintados no chão não têm).
func add_box(pos: Vector3, size: Vector3, material: Material, solid: bool = true) -> void:
	var st: SurfaceTool = _tools.get(material)
	if st == null:
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_tools[material] = st
	var a: Vector3 = pos - size * 0.5
	var b: Vector3 = pos + size * 0.5
	# O fundo de um bloco assente no chão nunca se vê.
	BlockMesh.box(st, a, b, Color.WHITE, a.y > 0.001)
	box_count += 1
	if solid:
		add_shape(_box_shape(size), Transform3D(Basis.IDENTITY, pos))

func add_shape(shape: Shape3D, xform: Transform3D) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.transform = xform
	body.add_child(cs)

## Fecha as malhas: uma MeshInstance3D por material.
func commit() -> void:
	for material in _tools:
		var mi := MeshInstance3D.new()
		mi.name = "Malha%d" % get_child_count()
		mi.mesh = (_tools[material] as SurfaceTool).commit()
		mi.material_override = material
		add_child(mi)
	_tools.clear()

func mesh_count() -> int:
	var n := 0
	for child in get_children():
		if child is MeshInstance3D:
			n += 1
	return n

func _box_shape(size: Vector3) -> BoxShape3D:
	var key := "%.3f:%.3f:%.3f" % [size.x, size.y, size.z]
	if not _box_shapes.has(key):
		var shape := BoxShape3D.new()
		shape.size = size
		_box_shapes[key] = shape
	return _box_shapes[key]
