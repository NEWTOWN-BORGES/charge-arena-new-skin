extends Node
## Os caminhos dos bots do Castle Siege: uma malha de navegação feita no arranque, numa thread
## (não prende o jogo, nem num telemóvel fraco), a partir do mapa fixo e dos tijolos dos
## castelos. As portas seladas das torres de menagem ficam de fora da malha: o caminho passa por
## elas e são os bots que partem os tijolos que o tapam.

const Config = preload("res://scripts/castle_siege/siege_config.gd")

signal baked

const CELL := 0.125            # a grelha fina deixa passar pelos corredores de 1 m do mapa
const CELL_HEIGHT := 0.125
const AGENT_RADIUS := 0.375    # um pouco menos do que a cápsula do robô (0,38)
const AGENT_HEIGHT := 1.75
const AGENT_CLIMB := 0.375
const AGENT_SLOPE := 50.0

var navmesh: NavigationMesh
var region: NavigationRegion3D
var map: RID
var done: bool = false
var bake_ms: int = 0
var _source: NavigationMeshSourceGeometryData3D
var _started: int = 0
var _nexus
var _static_source: NavigationMeshSourceGeometryData3D
var _working := false
var _dirty := false
var closing := false

## Prepara a malha a partir do mapa e dos castelos do orquestrador; `wait` = fazê-la já (testes).
func build(view, wait: bool = false) -> void:
	name = "Navegacao"
	navmesh = NavigationMesh.new()
	# O mapa tático tem corredores mais largos e uma área quatro vezes maior.
	# Uma malha menos fina evita multiplicar o tempo e a memória de geração.
	var cell: float = float(view.map.get_script_constant_map().get("NAV_CELL", CELL))
	navmesh.cell_size = cell
	navmesh.cell_height = CELL_HEIGHT
	navmesh.agent_radius = AGENT_RADIUS
	navmesh.agent_height = AGENT_HEIGHT
	navmesh.agent_max_climb = AGENT_CLIMB
	navmesh.agent_max_slope = AGENT_SLOPE
	navmesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	navmesh.geometry_collision_mask = 1 | Config.GUARD_BIT   # a guarda das beiras: os bots não vão à borda
	var half: Vector2 = view.map.HALF
	var span: Vector2 = view.map.get_script_constant_map().get("NAV_Y", Vector2(-1.0, 15.0))
	navmesh.filter_baking_aabb = AABB(Vector3(-half.x - 1.0, span.x, -half.y - 1.0), Vector3(half.x * 2.0 + 2.0, span.y - span.x, half.y * 2.0 + 2.0))
	_source = NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(navmesh, _source, view.world)
	var box := BoxMesh.new()
	box.size = Config.BRICK_SIZE
	var faces: PackedVector3Array = box.get_faces()
	for team in view.castles:
		var field = view.castles[team]
		for i in field.count():
			if not field.door.has(i):
				_source.add_faces(faces, Transform3D(Basis.IDENTITY, field.positions[i]))
	if view.get("map_id") == "nexus":
		_nexus = view
		_static_source = _source
		if view.tactical_cover != null:
			view.tactical_cover.changed.connect(func(_index, _alive): refresh_obstacles())
	map = view.get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, cell)
	NavigationServer3D.map_set_cell_height(map, CELL_HEIGHT)
	_bake(wait)

## Coalesce changes during a bake. Keep the previous region active while rebuilding.
func refresh_obstacles() -> void:
	if _nexus == null or closing:
		return
	_dirty = true
	if not _working:
		call_deferred("_refresh_if_needed")

func _refresh_if_needed() -> void:
	if _dirty and not _working and not closing and is_inside_tree() and not _nexus.is_queued_for_deletion():
		_bake(false)

func stop_updates() -> void:
	closing = true
	_dirty = false

func drain() -> void:
	stop_updates()
	while _working and is_inside_tree():
		await get_tree().process_frame

func _bake(wait: bool) -> void:
	_dirty = false
	_working = true
	if _nexus != null:
		_source = NavigationMeshSourceGeometryData3D.new()
		_source.merge(_static_source)
		var blockers: Array = _nexus.nexus.get_navigation_blockers()
		var cover = _nexus.tactical_cover
		if cover != null:
			for i in cover.positions.size():
				if cover.alive[i]:
					blockers.append(AABB(cover.positions[i] - cover.size * 0.5, cover.size))
		for bounds: AABB in blockers:
			var a := bounds.position
			var b := bounds.end
			_source.add_projected_obstruction(PackedVector3Array([a, Vector3(b.x,a.y,a.z), Vector3(b.x,a.y,b.z), Vector3(a.x,a.y,b.z)]), a.y, bounds.size.y, true)
		if done:
			navmesh = navmesh.duplicate()
	_started = Time.get_ticks_msec()
	if wait:
		NavigationServer3D.bake_from_source_geometry_data(navmesh, _source)
		_finish()
	else:
		# Se o modo fechar antes de a malha ficar pronta, a resposta da thread já não acha ninguém.
		var me: WeakRef = weakref(self)
		NavigationServer3D.bake_from_source_geometry_data_async(navmesh, _source, func() -> void:
			var nav = me.get_ref()
			if nav != null:
				nav.call_deferred("_finish"))

func _finish() -> void:
	if not is_inside_tree():
		return
	bake_ms = Time.get_ticks_msec() - _started
	_source = null
	if region == null:
		region = NavigationRegion3D.new()
		region.name = "Malha"
		add_child(region)
	region.navigation_mesh = navmesh
	_working = false
	var first := not done
	done = true
	if first:
		baked.emit()
	_refresh_if_needed()

## O caminho de `from` a `to` pela malha (vazio enquanto a malha não está pronta).
func path(from: Vector3, to: Vector3) -> PackedVector3Array:
	# O servidor junta a malha ao mapa uns instantes depois (numa thread): até lá, nada.
	if not done or NavigationServer3D.map_get_iteration_id(map) == 0:
		return PackedVector3Array()
	return NavigationServer3D.map_get_path(map, from, to, true)

## O ponto da malha mais perto de `at`.
func closest(at: Vector3) -> Vector3:
	if not done or NavigationServer3D.map_get_iteration_id(map) == 0:
		return at
	return NavigationServer3D.map_get_closest_point(map, at)
