extends SceneTree

const Nav = preload("res://scripts/castle_siege/siege_nav.gd")
const Cover = preload("res://scripts/castle_siege/tactical_cover.gd")
const World = preload("res://scripts/castle_siege/static_world.gd")

class Arena extends Node3D:
	const HALF := Vector2(16.0, 10.0)
	const NAV_CELL := 0.25
	var map_id := "nexus"
	var map = get_script()
	var castles := {}
	var gates: Array = []
	var world
	var nexus = self
	var tactical_cover
	func get_navigation_blockers() -> Array:
		return gates.duplicate()

func _initialize() -> void:
	call_deferred("_test")

func _settle(nav) -> void:
	for i in 180:
		await physics_frame
		if not nav._working and not nav._dirty and not nav.path(Vector3(-9, 0, 0), Vector3(9, 0, 0)).is_empty():
			break
	for i in 3:
		await physics_frame

func _test() -> void:
	var arena := Arena.new()
	root.add_child(arena)
	arena.world = World.new()
	arena.add_child(arena.world)
	arena.world.add_shape(arena.world._box_shape(Vector3(32, 1, 20)), Transform3D(Basis.IDENTITY, Vector3.DOWN * 0.5))
	arena.world.commit()
	arena.tactical_cover = Cover.new()
	arena.add_child(arena.tactical_cover)
	arena.tactical_cover.setup([Vector3(-1, 1.5, 0)], Vector3(1, 3, 10))
	var nav = Nav.new()
	arena.add_child(nav)
	nav.build(arena, true)
	await _settle(nav)
	var start := Vector3(-9, 0, 0)
	var goal := Vector3(9, 0, 0)
	var blocked: PackedVector3Array = nav.path(start, goal)
	arena.tactical_cover.reinforce_near(start, 15, 0)
	arena.tactical_cover.destroy_near(Vector3(-1, 1, 0), 2)
	var reinforced: bool = arena.tactical_cover.alive[0]
	arena.tactical_cover._physics_process(10.1)
	arena.tactical_cover.destroy_near(Vector3(-1, 1, 0), 2)
	await _settle(nav)
	var open: PackedVector3Array = nav.path(start, goal)
	arena.tactical_cover.restore_near(Vector3(-1, 1, 0), 2)
	await _settle(nav)
	var restored: PackedVector3Array = nav.path(start, goal)
	var ok := reinforced and _flanks(blocked) and open.size() >= 2 and not _flanks(open) and _flanks(restored)
	if not ok:
		push_error("NEXUS paths: %s -> %s -> %s (reinforced %s)" % [blocked, open, restored, reinforced])
	arena.queue_free()
	await process_frame
	print("FAILURES: %d" % int(not ok))
	quit(0 if ok else 1)

func _flanks(path: PackedVector3Array) -> bool:
	for point in path:
		if absf(point.z) >= 4.8:
			return true
	return false
