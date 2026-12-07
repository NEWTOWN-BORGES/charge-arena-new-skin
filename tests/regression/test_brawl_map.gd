extends SceneTree
# O mapa do MATA-MATA: o layout (10 nascimentos dentro do mapa e afastados, 5 covis com a sua
# patrulha, os 3 fossos dos objetivos, as trilhas e os arbustos) e o GLB com a colisão do chão e
# das paredes, a guarda dos lagos e a vedação à volta (não se sai do mapa).
const BrawlMap = preload("res://scripts/brawl/brawl_map.gd")
const Config = preload("res://scripts/castle_siege/siege_config.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
	else:
		print("PASS: ", message)

func _initialize() -> void:
	call_deferred("run")

func inside(p: Vector3, margin: float) -> bool:
	return absf(p.x) <= BrawlMap.HALF.x - margin and absf(p.z) <= BrawlMap.HALF.y - margin

func run() -> void:
	var lay: Dictionary = BrawlMap.layout()
	var spawns: Array = BrawlMap.spawns()
	var apart := true
	for i in spawns.size():
		for j in range(i + 1, spawns.size()):
			apart = apart and (spawns[i] as Vector3).distance_to(spawns[j]) > 12.0
	check(spawns.size() == 10 and spawns.all(func(p): return inside(p, 3.0)) and apart, "10 nascimentos, dentro do mapa e afastados uns dos outros")
	var camps: Array = lay.get("camps", [])
	var patrols := camps.all(func(c): return (c.patrol as Array).size() >= 4)
	check(camps.size() == 5 and patrols, "5 covis de monstrinhos, cada um com a sua patrulha")
	var objectives: Array = lay.get("objectives", [])
	var ids: Array = objectives.map(func(o): return String(o.id))
	check(objectives.size() == 3 and ids.has("tita") and ids.has("dragao") and ids.has("arauto"), "3 fossos: TITÃ DE SUCATA, DRAGÃO DE FERRO e ARAUTO DA FORJA")
	check((lay.get("trails", []) as Array).size() >= 3 and BrawlMap.trail_points().size() >= 12 and BrawlMap.routes().size() == 3, "trilhas para os bots vaguearem e as três rotas")
	check(BrawlMap.trail_points().all(func(p): return inside(p, 1.0)), "as trilhas ficam dentro da vedação")

	# O GLB: a colisão do mapa e a guarda dos fossos, ligadas pelo build como nas outras partidas.
	var view := Node3D.new()
	root.add_child(view)
	var world := Node3D.new()
	view.add_child(world)
	var holder := WorldHolder.new()
	holder.world = world
	BrawlMap.build_scene(holder)
	var bodies: Array = world.find_children("*", "StaticBody3D", true, false)
	var map_bodies: Array = bodies.filter(func(b): return int(b.collision_layer) & 1 != 0 and b.has_meta("is_map"))
	var guards: Array = bodies.filter(func(b): return int(b.collision_layer) == Config.GUARD_BIT)
	check(not map_bodies.is_empty() and not guards.is_empty(), "o mapa tem colisão (chão e paredes) e a guarda dos lagos")
	var bushes := 0
	for row in (lay.get("bushes", []) as Array):
		bushes += String(row).count("B")
	check(bushes > 200 and BrawlMap.in_bush(Vector3(-100, 0, 0)) == false, "arbustos para esconder (%d ladrilhos)" % bushes)
	for i in 3:
		await physics_frame
	var space := view.get_world_3d().direct_space_state
	var at: Vector3 = spawns[0]
	var down := PhysicsRayQueryParameters3D.create(at + Vector3(0, 10, 0), at + Vector3(0, -5, 0), 1)
	var hit: Dictionary = space.intersect_ray(down)
	check(not hit.is_empty() and absf(float(hit.position.y)) < 0.6, "o chão está à altura 0")
	var north: Vector3 = spawns.reduce(func(a, b): return a if a.z < b.z else b)
	var out := PhysicsRayQueryParameters3D.create(north + Vector3(0, 1.0, 0), north + Vector3(0, 1.0, -40), 1)
	var fence: Dictionary = space.intersect_ray(out)
	check(not fence.is_empty() and float(fence.position.z) < -55.0, "a vedação fecha o mapa (não se sai pela borda)")
	print("BRAWL_MAP_RESULT failures=%d" % failures)
	view.queue_free()
	for i in 3:
		await process_frame
	quit(failures)

## O build pede um orquestrador com `world` (o mundo fixo); aqui basta um objeto com esse nome.
class WorldHolder extends RefCounted:
	var world: Node3D
