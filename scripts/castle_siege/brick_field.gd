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

const TEXTURE_COLOR := "res://art/castle_siege/tijolo_cor.png"
const TEXTURE_NORMAL := "res://art/castle_siege/tijolo_normal.png"
const VISUAL_FILL := 0.94          # 6% de junta entre tijolos vizinhos (vê-se cada tijolo)
const HIDDEN_SCALE := 0.0001       # um tijolo partido encolhe até desaparecer
const LOD_MARGIN := 1.0            # histerese ao trocar de nível de detalhe
const SHADOW_SHRINK := 0.94        # a sombra vem de um bloco por dentro do tijolo
const TIER_NAMES := ["perto", "meio", "longe", "sombra", "couraca"]
const ARMOR_GROW := 1.06           # o cristal da couraça envolve o tijolo por fora
const ARMOR_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
uniform vec4 tint : source_color = vec4(1.0, 0.78, 0.1, 1.0);
uniform float strength = 1.0;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.6);
	float glint = 0.5 + 0.5 * sin((world.x + world.y * 1.7 + world.z * 0.6) * 2.2 + TIME * 5.0);
	ALBEDO = tint.rgb * (0.16 + rim * 0.95 + glint * glint * 0.22) * strength;
}
"""

signal brick_hit(index: int, position: Vector3, lives_left: int)
signal brick_broken(index: int, position: Vector3)
signal brick_restored(index: int, position: Vector3)

var team: int = 0
var color := Color.WHITE
var positions := PackedVector3Array()   # centro de cada tijolo (mundo)
var lives := PackedInt32Array()
var alive_count: int = 0
var sections: Array = [[], [], []]
var center := Vector3.ZERO              # meio do castelo
var front := Vector3.RIGHT              # para onde o castelo olha (o campo)
var gate := Vector3.ZERO                # o portão (as reconstruções começam por aqui)
var door := PackedInt32Array()          # tijolos que a navegação dos bots ignora (nenhum, por agora)
var door_point := Vector3.ZERO          # a porta da torre de menagem
var rewards := true                     # partir estes tijolos dá moeda (as muralhas temporárias não)
var net_locked := false                 # na rede, no P2: os tijolos só mudam com o que o anfitrião manda
var armor_left: float = 0.0             # couraça: segundos que faltam
var brick_mesh: Mesh                    # o tijolo do jogo (para os que voam na pilhagem)
var brick_material: Material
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
var _chunk_armor: Array = []            # bloco → MultiMeshInstance3D da couraça
var _armor_material: ShaderMaterial
var _front_reach := 0.0                 # até onde vai a frente do castelo, a partir do meio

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
	# Os níveis de detalhe de cada cor fazem-se uma vez por partida (as muralhas levantadas
	# a meio do jogo reaproveitam os do castelo).
	var key: String = color.to_html()
	var cache = view.get("brick_tiers")
	var tiers: Array
	if cache is Dictionary and (cache as Dictionary).has(key):
		tiers = cache[key]
	else:
		tiers = _tiers(view, color)
		if cache is Dictionary:
			cache[key] = tiers
	var material: Material = tiers[3]
	brick_mesh = tiers[0]
	brick_material = material
	for i in positions.size():
		_front_reach = maxf(_front_reach, (positions[i] - center).dot(front))
	tier_triangles = [_triangles(tiers[0]), _triangles(tiers[1]), _triangles(tiers[2])]
	# A malha do tijolo tem a base em y=0: escala para encher a célula, descida meia célula.
	var size: Vector3 = (tiers[0] as Mesh).get_aabb().size
	var fill: Vector3 = Config.BRICK_SIZE * VISUAL_FILL
	_scale = Vector3(fill.x / size.x, fill.y / size.y, fill.z / size.z)
	_lift = -fill.y * 0.5
	_group_chunks()
	# Perto, meio e longe só se veem (cada um à sua distância); a sombra só faz sombra.
	var ranges := [[0.0, Config.BRICK_LOD_NEAR], [Config.BRICK_LOD_NEAR, Config.BRICK_LOD_FAR], [Config.BRICK_LOD_FAR, 0.0], [0.0, 0.0], [0.0, 0.0]]
	var meshes := [tiers[2], tiers[2], tiers[2], tiers[2], tiers[2]]
	meshes[0] = tiers[0]
	meshes[1] = tiers[1]
	var armor_shader := Shader.new()
	armor_shader.code = ARMOR_SHADER
	_armor_material = ShaderMaterial.new()
	_armor_material.shader = armor_shader
	_shape = PhysicsServer3D.box_shape_create()
	PhysicsServer3D.shape_set_data(_shape, Config.BRICK_SIZE * 0.5)
	var space: RID = get_world_3d().space
	for c in _chunk_bricks.size():
		var bricks: PackedInt32Array = _chunk_bricks[c]
		var tier_meshes: Array = []
		for t in 5:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = meshes[t]
			mm.instance_count = bricks.size()
			for s in bricks.size():
				mm.set_instance_transform(s, _xform(bricks[s], _tier_scale(t)))
			var node := MultiMeshInstance3D.new()
			node.name = "Bloco%d_%s" % [c, TIER_NAMES[t]]
			node.multimesh = mm
			node.material_override = _armor_material if t == 4 else material
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if t == 3 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if t == 4:
				node.visible = false
				_chunk_armor.append(node)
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
	hit_levels(index, amount)
	return not is_alive(index)

## Tira até `amount` níveis ao tijolo e devolve quantos tirou (cada nível vale moeda).
## kind: "shot" (tiro normal), "power" (abilidade) ou "ultimate". Com a couraça, o tiro normal
## não parte nada e as abilidades e ultimates tiram um nível a menos.
func hit_levels(index: int, amount: int = 1, kind: String = "shot") -> int:
	if net_locked or not is_alive(index) or amount <= 0:
		return 0
	var damage: int = amount
	if armor_left > 0.0:
		damage = 0 if kind == "shot" else amount - 1
		if damage <= 0:
			brick_hit.emit(index, positions[index], lives[index])
			return 0
	var before: int = lives[index]
	lives[index] = maxi(before - damage, 0)
	_refresh(index)
	if lives[index] == 0:
		alive_count -= 1
		if _chunk_body.size() > _chunk_of[index]:
			PhysicsServer3D.body_set_shape_disabled(_chunk_body[_chunk_of[index]], _slot_of[index], true)
		brick_broken.emit(index, positions[index])
	else:
		brick_hit.emit(index, positions[index], lives[index])
	return before - lives[index]

## Repara um tijolo de pé (não levanta os partidos). Devolve as vidas que ganhou.
func heal(index: int, amount: int = 1) -> int:
	if net_locked or not is_alive(index) or lives[index] >= Config.BRICK_LIVES:
		return 0
	var before: int = lives[index]
	lives[index] = mini(before + amount, Config.BRICK_LIVES)
	_refresh(index)
	return lives[index] - before

## Volta a pôr de pé um tijolo partido, inteiro.
func rebuild(index: int) -> bool:
	if net_locked or index < 0 or index >= lives.size() or lives[index] > 0:
		return false
	lives[index] = Config.BRICK_LIVES
	alive_count += 1
	_refresh(index)
	if _chunk_body.size() > _chunk_of[index]:
		PhysicsServer3D.body_set_shape_disabled(_chunk_body[_chunk_of[index]], _slot_of[index], false)
	brick_restored.emit(index, positions[index])
	return true

## Na rede (P2): o tijolo `index` passa a ter `value` vidas (o que o anfitrião diz), com os
## mesmos sinais (e por isso os mesmos efeitos e sons) de um golpe, de partir ou de voltar.
func net_set(index: int, value: int) -> void:
	_set_lives(index, value, true)

func _set_lives(index: int, value: int, notify_break: bool) -> void:
	if index < 0 or index >= lives.size():
		return
	var before: int = lives[index]
	value = clampi(value, 0, Config.BRICK_LIVES)
	if value == before:
		return
	lives[index] = value
	_refresh(index)
	var body_ok: bool = _chunk_body.size() > _chunk_of[index]
	if before > 0 and value == 0:
		alive_count -= 1
		if body_ok:
			PhysicsServer3D.body_set_shape_disabled(_chunk_body[_chunk_of[index]], _slot_of[index], true)
		if notify_break:
			brick_broken.emit(index, positions[index])
	elif before == 0:
		alive_count += 1
		if body_ok:
			PhysicsServer3D.body_set_shape_disabled(_chunk_body[_chunk_of[index]], _slot_of[index], false)
		brick_restored.emit(index, positions[index])
	elif value < before:
		brick_hit.emit(index, positions[index], value)

## Um único desenho por metade da estrutura. As peças que já tinham caído
## ficam de fora, e as colisões saem no mesmo instante que os tijolos de pé.
func collapse_section(stage: int) -> void:
	if stage < 0 or stage >= sections.size():
		return
	var halves: Array = [[], []]
	for i: int in sections[stage]:
		if is_alive(i):
			var side := int(positions[i].z > center.z)
			halves[side].append(_xform(i))
			_set_lives(i, 0, false)
	for side in 2:
		if not halves[side].is_empty():
			_tip_masonry(halves[side], -1.0 if side == 0 else 1.0)

func _tip_masonry(bricks: Array, side: float) -> void:
	var pivot := Vector3.ZERO
	for xf: Transform3D in bricks:
		pivot += xf.origin
	pivot /= bricks.size()
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = brick_mesh
	batch.instance_count = bricks.size()
	for k in bricks.size():
		var xf: Transform3D = bricks[k]
		xf.origin -= pivot
		batch.set_instance_transform(k, xf)
	var chunk := MultiMeshInstance3D.new()
	chunk.name = "MuralhaEmQueda"
	chunk.multimesh = batch
	chunk.material_override = brick_material
	chunk.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(chunk, true)
	chunk.position = pivot
	var fall := chunk.create_tween()
	fall.tween_property(chunk, "position", pivot + front * 1.2 + Vector3(0, 0.45, side * 0.7), 0.20).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	fall.parallel().tween_property(chunk, "rotation:x", 0.18 * side, 0.20)
	var landing := Vector3(chunk.position.x, center.y + 0.5, chunk.position.z + side * 2.0) + front * 2.0
	fall.tween_property(chunk, "position", landing, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.parallel().tween_property(chunk, "rotation:x", 1.42 * side, 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	fall.tween_interval(0.65)
	fall.tween_property(chunk, "position:y", center.y - 6.0, 0.55)
	fall.tween_callback(chunk.queue_free)

## Couraça de cristal: durante `seconds`, envolve todos os tijolos de pé.
func set_armor(seconds: float) -> void:
	armor_left = maxf(armor_left, seconds)
	_show_armor(true)

func _process(dt: float) -> void:
	if armor_left > 0.0:
		armor_left = maxf(armor_left - dt, 0.0)
		var fade: float = clampf(armor_left / 0.6, 0.0, 1.0)
		if _armor_material != null:
			_armor_material.set_shader_parameter("strength", fade * (0.85 + 0.15 * sin(float(Time.get_ticks_msec()) * 0.012)))
		if armor_left <= 0.0:
			_show_armor(false)

func _show_armor(on: bool) -> void:
	for c in _chunk_armor.size():
		(_chunk_armor[c] as MultiMeshInstance3D).visible = on

## Liga ou desliga a colisão de todos os tijolos (a muralha levantada, ao voltar à terra).
func set_collision(on: bool) -> void:
	for c in _chunk_body.size():
		var bricks: PackedInt32Array = _chunk_bricks[c]
		for s in bricks.size():
			PhysicsServer3D.body_set_shape_disabled(_chunk_body[c], s, not on or lives[bricks[s]] <= 0)

## O ponto mais à frente do castelo (a frente das torres do portão), ao nível do chão.
func front_point() -> Vector3:
	return Vector3(center.x, 0.0, center.z) + front * _front_reach

## Quanto à frente do castelo está o tijolo: 0 = fundo, 1 = frente (onde bate o campo).
func depth(index: int) -> float:
	var along: float = (positions[index] - center).dot(front)
	return clampf(along / 17.5 + 0.5, 0.0, 1.0)

## Tijolos de pé a menos de `radius` de `point`.
func alive_within(point: Vector3, radius: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var r2: float = radius * radius
	for i in positions.size():
		if lives[i] > 0 and positions[i].distance_squared_to(point) <= r2:
			out.append(i)
	return out

## Tijolos de pé a menos de `radius` do segmento que parte de `from` na direção `dir`,
## por ordem de distância ao longo dele.
func alive_along(from: Vector3, dir: Vector3, length: float, radius: float) -> PackedInt32Array:
	var found: Array = []
	var r2: float = radius * radius
	for i in positions.size():
		if lives[i] <= 0:
			continue
		var rel: Vector3 = positions[i] - from
		var t: float = rel.dot(dir)
		if t < 0.0 or t > length:
			continue
		if (rel - dir * t).length_squared() <= r2:
			found.append(Vector2(t, i))
	found.sort()
	var out := PackedInt32Array()
	for f in found:
		out.append(int(f.y))
	return out

## O tijolo de pé mais perto de `point` (ou -1).
func nearest_alive(point: Vector3, max_distance: float = INF) -> int:
	var best := -1
	var best_d: float = max_distance * max_distance if max_distance < INF else INF
	for i in positions.size():
		if lives[i] > 0:
			var d: float = positions[i].distance_squared_to(point)
			if d < best_d:
				best_d = d
				best = i
	return best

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
		(tier_meshes[t] as MultiMesh).set_instance_transform(_slot_of[index], _xform(index, _tier_scale(t)))

static func _tier_scale(t: int) -> float:
	return SHADOW_SHRINK if t == 3 else (ARMOR_GROW if t == 4 else 1.0)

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
	# O tijolo deste modo é um retângulo 3D liso, na cor do corpo do tijolo do jogo (sem a
	# almofada branca por cima nem os pinos redondos): o mesmo de perto e de longe, com luz e
	# sombra de verdade (material próprio) e as faces sombreadas na própria peça.
	var holder := Node3D.new()
	Robots.brick(view, holder, -1, p_color, false, "")
	var body: Color = p_color
	for child in holder.get_children():
		if child is MeshInstance3D:
			var arrays: Array = (child as MeshInstance3D).mesh.surface_get_arrays(0)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var cols = arrays[Mesh.ARRAY_COLOR]
			if cols != null and (cols as PackedColorArray).size() == verts.size() and verts.size() > 0:
				var low := 0
				for i in verts.size():
					if verts[i].y < verts[low].y:
						low = i
				body = (cols as PackedColorArray)[low]
			break
	holder.free()
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	# A textura de pedra (tools/compose_brick_texture.py): grão, lascas e o chanfro desenhado.
	mat.albedo_texture = load(TEXTURE_COLOR)
	mat.roughness = 0.82
	if bool(view.get("weak_device")):
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_VERTEX
	else:
		mat.normal_enabled = true
		mat.normal_texture = load(TEXTURE_NORMAL)
		mat.normal_scale = 1.0
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var box: Mesh = _brick_box(body)
	return [box, box, box, mat]

## O tijolo liso: em cima a cor cheia, dos lados um pouco mais escura, por baixo escura; cada
## face com a textura inteira (coordenadas 0..1) e tangentes para o relevo.
static func _brick_box(body: Color) -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var a := Vector3(-0.5, 0.0, -0.5)
	var b := Vector3(0.5, 1.0, 0.5)
	var p := [Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, a.y, b.z), Vector3(a.x, a.y, b.z),
		Vector3(a.x, b.y, a.z), Vector3(b.x, b.y, a.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z)]
	_face(st, [p[4], p[5], p[6], p[7]], Vector3.UP, body)
	_face(st, [p[0], p[1], p[2], p[3]], Vector3.DOWN, body.darkened(0.45))
	_face(st, [p[0], p[1], p[5], p[4]], Vector3.FORWARD, body.darkened(0.16))
	_face(st, [p[3], p[2], p[6], p[7]], Vector3.BACK, body.darkened(0.16))
	_face(st, [p[0], p[3], p[7], p[4]], Vector3.LEFT, body.darkened(0.24))
	_face(st, [p[1], p[2], p[6], p[5]], Vector3.RIGHT, body.darkened(0.24))
	st.generate_tangents()
	return st.commit()

static func _face(st: SurfaceTool, q: Array, n: Vector3, c: Color) -> void:
	var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	if (q[2] - q[0]).cross(q[1] - q[0]).dot(n) < 0.0:
		q = [q[0], q[3], q[2], q[1]]
		uv = [uv[0], uv[3], uv[2], uv[1]]
	for i in [0, 1, 2, 0, 2, 3]:
		st.set_color(c)
		st.set_normal(n)
		st.set_uv(uv[i])
		st.add_vertex(q[i])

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
