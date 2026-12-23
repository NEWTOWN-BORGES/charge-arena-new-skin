extends Node3D
## A DOCA 7 dentro do jogo: o que é sólido, o que se vê, por onde o rival anda e onde se esconde.
## Tudo vem de tools/blender/fps_doca.py (art/fps/doca.json, doca.glb e a luz cozida) e de tools/fps/caminhos.gd (doca_nav.res e
## doca_sitios.json). Sem a malha (nos testes, ou antes de a cozer) mostram-se as caixas sólidas.

const Rules = preload("res://scripts/fps/fps_rules.gd")
const PcLook = preload("res://scripts/presentation/pc_look.gd")
const DATA := "res://art/fps/doca.json"
const MESH := "res://art/fps/doca.glb"
const NAV := "res://art/fps/doca_nav.res"
const SPOTS := "res://art/fps/doca_sitios.json"
const ZONES := ["chao", "armazem", "patio", "longe"]
const GREY := {"b": Color("8d929c"), "m": Color("5f7ea6"), "w": Color("b98a55")}

var data: Dictionary = {}
var spots: Array = []                 # [sítio, tapado agachado (16 lados), tapado em pé (16 lados)]
var nav: NavigationMesh
var paint: Array = []                 # os materiais que recebem os clarões
var smokes: Array = []                # as nuvens de fumo no ar (fps_smoke.gd)
var sun_way := Vector3(-0.42, 0.52, 0.74)
var _region := RID()
var _flashes: Array = []

static func read(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null

func build(seen: bool = true) -> void:
	name = "Doca"
	data = read(DATA)
	sun_way = _v(data.sol)
	_make_solid()
	if seen:
		_make_seen()
	_make_paths()

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _make_solid() -> void:
	var bodies := {}
	for item in data.solidos:
		var key := "%s%d" % [item.m, int(item.l)]
		if not bodies.has(key):
			var body := StaticBody3D.new()
			body.name = "Solido_" + key
			body.collision_layer = Rules.WORLD if int(item.l) == 1 else Rules.RAIL
			body.collision_mask = 0
			body.set_meta("som", String(item.m))
			add_child(body)
			bodies[key] = body
		var at := CollisionShape3D.new()
		if item.has("h"):
			var hull := ConvexPolygonShape3D.new()
			var pts := PackedVector3Array()
			for p in item.h:
				pts.append(_v(p))
			hull.points = pts
			at.shape = hull
		else:
			var box := BoxShape3D.new()
			box.size = _v(item.s)
			at.shape = box
			at.transform = Transform3D(Basis(Vector3.UP, float(item.y)), _v(item.c))
		(bodies[key] as StaticBody3D).add_child(at)

func _make_seen() -> void:
	if not ResourceLoader.exists(MESH):
		_make_grey()
		return
	var world: Node3D = (load(MESH) as PackedScene).instantiate()
	world.name = "Malhas"
	add_child(world)
	var look: Shader = load("res://shaders/pc/fps_doca.gdshader" if PcLook.on() else "res://shaders/fps_doca.gdshader")
	for zone in ZONES:
		var piece: MeshInstance3D = world.find_child("malha_" + zone, true, false)
		if piece == null:
			continue
		var mat := ShaderMaterial.new()
		mat.shader = look
		mat.set_shader_parameter("luz", load("res://art/fps/doca_%s.jpg" % zone))
		mat.set_shader_parameter("grao", load("res://art/fps/ruido.png"))
		mat.set_shader_parameter("longe", 1.0 if zone == "longe" else 0.0)
		mat.set_shader_parameter("ar", Color("e9b795"))
		piece.material_override = mat
		piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if PcLook.on() and zone != "longe" else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if zone == "chao":
			piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		PcLook.scenery(piece)
		paint.append(mat)

func _make_grey() -> void:
	for body in get_children():
		if body is StaticBody3D:
			var mat := StandardMaterial3D.new()
			mat.albedo_color = GREY[body.get_meta("som")]
			if body.collision_layer == Rules.RAIL:
				mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mat.albedo_color = Color(1, 0.8, 0.2, 0.25)
			for at in body.get_children():
				if at.shape is BoxShape3D and at.shape.size.y < 11.0:
					var box := MeshInstance3D.new()
					box.mesh = BoxMesh.new()
					box.mesh.size = at.shape.size
					box.transform = at.transform
					box.material_override = mat
					add_child(box)

## Os clarões (tiros, explosões) iluminam o mapa, que é pintado: no telemóvel é o próprio sombreador que os soma.
func flash(at: Vector3, color: Color, reach: float, power: float, life: float) -> void:
	if PcLook.on():
		return
	_flashes.append([at, color, reach, power, life, life])
	if _flashes.size() > 2:
		_flashes.pop_front()

func _process(dt: float) -> void:
	if paint.is_empty() or PcLook.on():
		return
	var where := [Vector4(0, -99, 0, 1), Vector4(0, -99, 0, 1)]
	var tones := [Vector3.ZERO, Vector3.ZERO]
	for k in _flashes.size():
		var f: Array = _flashes[k]
		f[4] -= dt
		var k2: float = clampf(f[4] / f[5], 0.0, 1.0) * float(f[3])
		where[k] = Vector4(f[0].x, f[0].y, f[0].z, f[2])
		tones[k] = Vector3(f[1].r, f[1].g, f[1].b) * k2
	_flashes = _flashes.filter(func(f): return f[4] > 0.0)
	for mat in paint:
		mat.set_shader_parameter("clarao", where)
		mat.set_shader_parameter("clarao_cor", tones)

# ---- os caminhos do rival

func _make_paths() -> void:
	if ResourceLoader.exists(NAV):
		nav = load(NAV)
	var found: Variant = read(SPOTS)
	if found is Array:
		for s in found:
			spots.append([Vector3(s[0], s[1], s[2]), int(s[3]), int(s[4])])
	if nav != null:
		_region = NavigationServer3D.region_create()
		NavigationServer3D.region_set_map(_region, get_world_3d().navigation_map)
		NavigationServer3D.map_set_cell_size(get_world_3d().navigation_map, nav.cell_size)
		NavigationServer3D.map_set_cell_height(get_world_3d().navigation_map, nav.cell_height)
		NavigationServer3D.region_set_navigation_mesh(_region, nav)

func _exit_tree() -> void:
	if _region.is_valid():
		NavigationServer3D.free_rid(_region)
		_region = RID()

## Cozida uma vez por tools/fps/caminhos.gd, a partir do que é sólido.
func bake_paths() -> NavigationMesh:
	var mesh := NavigationMesh.new()
	mesh.cell_size = 0.1
	mesh.cell_height = 0.1
	mesh.agent_radius = 0.4
	mesh.agent_height = 1.8
	mesh.agent_max_climb = 0.3
	mesh.agent_max_slope = 42.0
	mesh.region_min_size = 6.0
	mesh.edge_max_error = 1.1
	var source := NavigationMeshSourceGeometryData3D.new()
	for body in get_children():
		if body is StaticBody3D:
			for at in body.get_children():
				source.add_faces((at.shape as Shape3D).get_debug_mesh().get_faces() if not at.shape is BoxShape3D else _box_faces(at.shape.size), at.transform)
	NavigationServer3D.bake_from_source_geometry_data(mesh, source)
	return mesh

static func _box_faces(size: Vector3) -> PackedVector3Array:
	var box := BoxMesh.new()
	box.size = size
	return box.get_faces()

func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	return NavigationServer3D.map_get_path(get_world_3d().navigation_map, from, to, true)

func near(at: Vector3) -> Vector3:
	return NavigationServer3D.map_get_closest_point(get_world_3d().navigation_map, at)

static func side_of(way: Vector3) -> int:
	return posmod(roundi(atan2(way.x, way.z) / TAU * 16.0), 16)

# ---- perguntas

## O que há entre dois pontos: {} se nada.
func ray(from: Vector3, to: Vector3, mask: int = Rules.WORLD, skip: Array[RID] = []) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(from, to, mask, skip)
	return get_world_3d().direct_space_state.intersect_ray(query)

## Vê-se um ponto do outro? O fumo também tapa.
func clear(from: Vector3, to: Vector3) -> bool:
	return ray(from, to).is_empty() and not fogged(from, to)

func fogged(from: Vector3, to: Vector3) -> bool:
	for cloud in smokes:
		if is_instance_valid(cloud) and cloud.between(from, to):
			return true
	return false

func inside(at: Vector3) -> bool:
	for b in data.dentro:
		if at.x > b[0] and at.y > b[1] - 1.0 and at.z > b[2] and at.x < b[3] and at.y < b[4] and at.z < b[5]:
			return true
	return false

func start_of(side: int) -> Transform3D:
	var s: Dictionary = data.nasce[side]
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(s.y))), _v(s.p))
