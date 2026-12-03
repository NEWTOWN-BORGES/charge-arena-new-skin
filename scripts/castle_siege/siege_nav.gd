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
	map = view.get_world_3d().navigation_map
	NavigationServer3D.map_set_cell_size(map, cell)
	NavigationServer3D.map_set_cell_height(map, CELL_HEIGHT)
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
	if done or not is_inside_tree():
		return
	bake_ms = Time.get_ticks_msec() - _started
	_source = null
	region = NavigationRegion3D.new()
	region.name = "Malha"
	region.navigation_mesh = navmesh
	add_child(region)
	done = true
	baked.emit()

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
