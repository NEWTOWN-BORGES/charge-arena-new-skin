extends SceneTree
# The laser bolts of the shots (laser_bolts.gd): a bolt grows out of the muzzle, folds where it ricochets, pours into the
# impact when it lands, never outlives its ball for long, and everything the arena draws of it is one batch.
const Bolts = preload("res://scripts/presentation/laser_bolts.gd")
const Light = preload("res://scripts/presentation/light_shapes.gd")
var failures = 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
	else:
		print("PASS: ", message)

func _initialize() -> void:
	call_deferred("run")

func long(path: PackedVector3Array) -> float:
	var total := 0.0
	for k in path.size() - 1:
		total += path[k].distance_to(path[k + 1])
	return total

func run() -> void:
	var lasers = Bolts.new()
	root.add_child(lasers)
	var dt := 1.0 / 60.0
	var speed := 15.5
	var at := Vector3(0, 0.3, 0)
	for step in 3:
		lasers.fly(1, at, Vector3(0, 0, -speed), 0, 0, Color("6fe3d0"), Color.CYAN, false, false, dt)
		lasers.settle(dt)
		at.z -= speed * dt
	check(long(lasers.look_of(1).path) < 0.6, "A bolt grows out of the muzzle instead of appearing whole")
	for step in 20:
		lasers.fly(1, at, Vector3(0, 0, -speed), 0, 0, Color("6fe3d0"), Color.CYAN, false, false, dt)
		lasers.settle(dt)
		at.z -= speed * dt
	check(lasers.multimesh.visible_instance_count == 2, "In a straight line it is one piece and its light on the floor")
	# Off a wall on the right: the path bends exactly at the wall.
	var wall := 2.0
	var way := Vector3(1, 0, -1).normalized()
	at = Vector3(0, 0.3, 0)
	var bounces := 0
	for step in 14:
		lasers.fly(2, at, way * speed, bounces, 0, Color.RED, Color.RED, false, false, dt)
		lasers.settle(dt)
		at += way * speed * dt
		if at.x > wall and bounces == 0:
			at.x = 2.0 * wall - at.x
			way.x = -way.x
			bounces = 1
	var path: PackedVector3Array = lasers.look_of(2).path
	check(path.size() >= 3 and absf(path[1].x - wall) < 0.02, "It folds at the wall it hit (%.3f)" % path[1].x)
	# Straight back at a wall: no crossing of lines to find, and still no hole in it.
	check(absf(Bolts.corner(Vector3(0, 0, -1), Vector3(0, 0, -1), Vector3(0, 0, -1.1), Vector3(0, 0, 1), 0.3).z + 1.2) < 0.01, "Head on, it turns where the wall is")
	# The ball is gone: the bolt pours into the impact and is over.
	lasers.settle(dt)
	check(lasers.look_of(2).is_empty() and not lasers.dying.is_empty(), "When its ball is gone the bolt goes on into the impact")
	for step in 20:
		lasers.settle(dt)
	check(lasers.dying.is_empty() and lasers.multimesh.visible_instance_count == 0, "and then it is over")
	# Many at once never pass what the batch holds.
	for id in 300:
		lasers.fly(id, Vector3(id * 0.1, 0.3, 0), Vector3(0, 0, -speed), 0, id % 8, Color.WHITE, Color.WHITE, id % 2 == 0, false, dt)
	lasers.stroke([Vector3.ZERO, Vector3(0, 0, 6)], 0.1, Color.AQUA, 0.4, 0.3)
	lasers.settle(dt)
	check(lasers.multimesh.visible_instance_count <= Bolts.CAPACITY, "Three hundred bolts and a stroke of lightning still fit in one draw (%d)" % lasers.multimesh.visible_instance_count)
	lasers.clear()
	for step in 60:
		lasers.stroke([Vector3.ZERO, Vector3(0, 0, 6)], 0.1, Color.AQUA, 0.4, 0.3)
	check(lasers.strokes.size() == Bolts.MAX_STROKES, "A storm keeps only its last %d strokes" % Bolts.MAX_STROKES)

	# The floor marks cover a lot of screen: only so many burn at once.
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.start_pve()
	await process_frame
	for i in 40:
		game.arena.floor_mark(Vector2(i * 0.1, 0), 3.0, i % 8, Color.AQUA, 2.0)
	for i in 3:
		game.arena.update_state(game.rules, 0, dt)
	var lit: int = game.arena.effects.filter(func(e): return e.has("mark")).size()
	check(lit > 0 and lit <= 14, "Forty marks on the floor leave at most fourteen burning (%d)" % lit)
	# Every piece of a power carries a light material the effect can fade.
	check(Light.is_light(game.arena.power_nodes[0].get_node("Vortex/Rim").material_override) and Light.is_light(game.arena.power_nodes[0].get_node("SlowField/Honey").material_override), "The standing powers are made of light")
	game.queue_free()
	for i in 3: await process_frame
	print("LASERS_RESULT failures=%d" % failures)
	quit(failures)
