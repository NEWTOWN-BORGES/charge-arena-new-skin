extends Node3D
## Os tijolos de um castelo, desenhados e colididos em lote.
##
## Desenho: um MultiMesh por bloco de 4×4 colunas, em três níveis de detalhe — o tijolo do
## jogo com todo o detalhe ao perto, uma versão aliviada dele a meia distância e um bloco de
## duas peças (corpo na cor da equipa + almofada) ao longe. As sombras vêm sempre do bloco
## simples, um pouco mais pequeno (não escurece o próprio tijolo). Assim 2000+ tijolos custam
## poucas chamadas de desenho e poucos triângulos. Colisão: direta no servidor de física, um
## corpo por bloco e uma caixa por tijolo, sem nós. Cada tijolo tem 3 vidas, encolhe a cada
## golpe e parte-se ao terceiro.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const BlockMesh = preload("res://scripts/castle_siege/block_mesh.gd")

const VISUAL_FILL := 0.97          # 3% de junta entre tijolos vizinhos
const HIDDEN_SCALE := 0.0001       # um tijolo partido encolhe até desaparecer
const LOD_MARGIN := 1.0            # histerese ao trocar de nível de detalhe
const SHADOW_SHRINK := 0.94        # a sombra vem de um bloco por dentro do tijolo
const TIER_NAMES := ["perto", "meio", "longe", "sombra"]

signal brick_hit(index: int, position: Vector3, lives_left: int)
signal brick_broken(index: int, position: Vector3)

var team: int = 0
var color := Color.WHITE
var positions := PackedVector3Array()   # centro de cada tijolo (mundo)
var lives := PackedInt32Array()
var alive_count: int = 0
## Triângulos de cada nível de detalhe (perto, meio, longe), para testes e diagnóstico.
var tier_triangles: Array = []

var _groups: Array = []                 # grupo (bloco) pedido para cada tijolo
var _chunk_of := PackedInt32Array()     # tijolo → bloco
var _slot_of := PackedInt32Array()      # tijolo → instância/forma dentro do bloco
var _chunk_bricks: Array = []           # bloco → PackedInt32Array de tijolos
var _chunk_meshes: Array = []           # bloco → [MultiMesh perto, meio, longe, sombra]
var _chunk_body: Array = []             # bloco → RID do corpo físico
var _body_chunk: Dictionary = {}        # RID do corpo → bloco
var _shape := RID()
var _scale := Vector3.ONE
var _lift := 0.0

## Junta um tijolo (centro no mundo) ao grupo de desenho/colisão `group`.
func add_brick(pos: Vector3, group: Vector2i) -> int:
	positions.append(pos)
	lives.append(Config.BRICK_LIVES)
	_groups.append(group)
	return positions.size() - 1

func count() -> int:
	return positions.size()

func chunk_count() -> int:
	return _chunk_bricks.size()

func is_alive(index: int) -> bool:
	return index >= 0 and index < lives.size() and lives[index] > 0

## Depois de juntar os tijolos, já na árvore: monta o desenho e a colisão.
func build(view, p_team: int, p_color: Color) -> void:
	team = p_team
	color = p_color
	set_meta("is_brick_field", true)
	set_meta("team", team)
	alive_count = positions.size()
	var tiers: Array = _tiers(view, color)
	var material: Material = tiers[3]
	tier_triangles = [_triangles(tiers[0]), _triangles(tiers[1]), _triangles(tiers[2])]
	# A malha do tijolo tem a base em y=0: escala para encher a célula, descida meia célula.
	var size: Vector3 = (tiers[0] as Mesh).get_aabb().size
	var fill: Vector3 = Config.BRICK_SIZE * VISUAL_FILL
	_scale = Vector3(fill.x / size.x, fill.y / size.y, fill.z / size.z)
	_lift = -fill.y * 0.5
	_group_chunks()
	# Perto, meio e longe só se veem (cada um à sua distância); a sombra só faz sombra.
	var ranges := [[0.0, Config.BRICK_LOD_NEAR], [Config.BRICK_LOD_NEAR, Config.BRICK_LOD_FAR], [Config.BRICK_LOD_FAR, 0.0], [0.0, 0.0]]
	var meshes := [tiers[0], tiers[1], tiers[2], tiers[2]]
	_shape = PhysicsServer3D.box_shape_create()
	PhysicsServer3D.shape_set_data(_shape, Config.BRICK_SIZE * 0.5)
	var space: RID = get_world_3d().space
	for c in _chunk_bricks.size():
		var bricks: PackedInt32Array = _chunk_bricks[c]
		var tier_meshes: Array = []
		for t in 4:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = meshes[t]
			mm.instance_count = bricks.size()
			for s in bricks.size():
				mm.set_instance_transform(s, _xform(bricks[s], SHADOW_SHRINK if t == 3 else 1.0))
			var node := MultiMeshInstance3D.new()
			node.name = "Bloco%d_%s" % [c, TIER_NAMES[t]]
			node.multimesh = mm
			node.material_override = material
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if t == 3 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visibility_range_begin = ranges[t][0]
			node.visibility_range_end = ranges[t][1]
			node.visibility_range_begin_margin = LOD_MARGIN
			node.visibility_range_end_margin = LOD_MARGIN
			add_child(node)
			tier_meshes.append(mm)
		_chunk_meshes.append(tier_meshes)
		var body: RID = PhysicsServer3D.body_create()
		PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
		PhysicsServer3D.body_attach_object_instance_id(body, get_instance_id())
		for s in bricks.size():
			PhysicsServer3D.body_add_shape(body, _shape, Transform3D(Basis.IDENTITY, positions[bricks[s]]))
		PhysicsServer3D.body_set_space(body, space)
		_chunk_body.append(body)
		_body_chunk[body] = c

## Um golpe no tijolo `index`. Devolve true se o partiu.
func hit(index: int, amount: int = 1) -> bool:
	if not is_alive(index):
		return false
	lives[index] = maxi(lives[index] - amount, 0)
	_refresh(index)
	if lives[index] == 0:
		alive_count -= 1
		if _chunk_body.size() > _chunk_of[index]:
			PhysicsServer3D.body_set_shape_disabled(_chunk_body[_chunk_of[index]], _slot_of[index], true)
		brick_broken.emit(index, positions[index])
		return true
	brick_hit.emit(index, positions[index], lives[index])
	return false

## O tijolo atingido por um raio (o resultado de intersect_ray), ou -1.
func brick_from_hit(result: Dictionary) -> int:
	if result.is_empty() or result.get("collider") != self:
		return -1
	var c: int = int(_body_chunk.get(result.get("rid", RID()), -1))
	var shape: int = int(result.get("shape", -1))
	if c < 0 or shape < 0 or shape >= (_chunk_bricks[c] as PackedInt32Array).size():
		return -1
	return _chunk_bricks[c][shape]

func _exit_tree() -> void:
	for body in _chunk_body:
		PhysicsServer3D.free_rid(body)
	_chunk_body.clear()
	_body_chunk.clear()
	if _shape.is_valid():
		PhysicsServer3D.free_rid(_shape)
		_shape = RID()

# ---------------------------------------------------------------- interno

func _xform(i: int, shrink: float = 1.0) -> Transform3D:
	var l: int = lives[i]
	if l <= 0:
		return Transform3D(Basis.from_scale(Vector3.ONE * HIDDEN_SCALE), positions[i])
	# Encolhe a cada golpe, assente no fundo da sua célula.
	var k: float = (0.52 + 0.48 * clampf(float(l) / float(Config.BRICK_LIVES), 0.0, 1.0)) * shrink
	return Transform3D(Basis.from_scale(_scale * k), positions[i] + Vector3(0, _lift, 0))

func _refresh(index: int) -> void:
	if _chunk_meshes.size() <= _chunk_of[index]:
		return
	var tier_meshes: Array = _chunk_meshes[_chunk_of[index]]
	for t in tier_meshes.size():
		(tier_meshes[t] as MultiMesh).set_instance_transform(_slot_of[index], _xform(index, SHADOW_SHRINK if t == 3 else 1.0))

func _group_chunks() -> void:
	var keys: Dictionary = {}
	var lists: Array = []
	_chunk_of.resize(positions.size())
	_slot_of.resize(positions.size())
	for i in positions.size():
		var key: Vector2i = _groups[i]
		if not keys.has(key):
			keys[key] = lists.size()
			lists.append([])
		var c: int = keys[key]
		_chunk_of[i] = c
		_slot_of[i] = (lists[c] as Array).size()
		(lists[c] as Array).append(i)
	for list in lists:
		_chunk_bricks.append(PackedInt32Array(list))

## [perto, meio, longe, material]: o tijolo do jogo, uma versão aliviada e um bloco simples.
static func _tiers(view, p_color: Color) -> Array:
	var holder := Node3D.new()
	Robots.brick(view, holder, -1, p_color, false, "")
	var source: MeshInstance3D = null
	for child in holder.get_children():
		if child is MeshInstance3D and source == null:
			source = child
	var near: Mesh = source.mesh
	var material: Material = source.material_override
	holder.free()
	var arrays: Array = near.surface_get_arrays(0)
	var far: Mesh = _block(arrays)
	var mid: Mesh = _decimated(arrays, 1)
	return [near, mid if mid != null else far, far, material]

## O próprio tijolo do jogo simplificado pelo Godot (~¼ dos triângulos), se houver simplificador.
static func _decimated(arrays: Array, level: int) -> Mesh:
	var im := ImporterMesh.new()
	im.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays)
	im.generate_lods(60.0, 25.0, [])
	if im.get_surface_lod_count(0) <= level:
		return null
	var out: Array = im.get_surface_arrays(0)
	out[Mesh.ARRAY_INDEX] = im.get_surface_lod_indices(0, level)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh

## Ao longe: corpo na cor da equipa e almofada por cima, com as cores do próprio tijolo.
static func _block(arrays: Array) -> Mesh:
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var cols: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var low := 0
	var high := 0
	for i in verts.size():
		if verts[i].y < verts[low].y:
			low = i
		if verts[i].y > verts[high].y:
			high = i
	var body_color: Color = cols[low]
	var top_color: Color = cols[high]
	var all := AABB(verts[0], Vector3.ZERO)
	var top := AABB(verts[high], Vector3.ZERO)
	for i in verts.size():
		all = all.expand(verts[i])
		if cols[i].is_equal_approx(top_color):
			top = top.expand(verts[i])
	var split: float = top.position.y if top.position.y > all.position.y + 0.01 else all.position.y + all.size.y * 0.75
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	BlockMesh.box(st, all.position, Vector3(all.end.x, split, all.end.z), body_color)
	BlockMesh.box(st, Vector3(top.position.x, split, top.position.z), top.end, top_color)
	return st.commit()

static func _triangles(mesh: Mesh) -> int:
	var arrays: Array = mesh.surface_get_arrays(0)
	if arrays[Mesh.ARRAY_INDEX] != null:
		return (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	return (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
