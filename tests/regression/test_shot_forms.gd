extends SceneTree
# What each robot throws (shot_forms.gd): only the ones with a gun shoot bolts. The ones with a blade cut the air, one side and
# then the other, and it is the cut that flies; the others throw what they carry on the arm. The drone and the sentries are guns
# whoever they belong to.
const Forms = preload("res://scripts/presentation/shot_forms.gd")
const Bolts = preload("res://scripts/presentation/laser_bolts.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
var failures = 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
	else:
		print("PASS: ", message)

func _initialize() -> void:
	call_deferred("run")

func frames(n: int) -> void:
	for i in n:
		await process_frame

func run() -> void:
	var guns: Array = []
	var blades: Array = []
	for skin in 24:
		if Forms.of(skin) == Forms.BURST:
			guns.append(skin)
		elif Forms.blade(Forms.of(skin)):
			blades.append(skin)
	check(guns == [0, 1, 2, 6, 11, 12, 13, 17, 22, 23], "Only BIT, SALVO, ORBITA, ROSCA, MAGNUS and their versions shoot bolts %s" % [guns])
	check(blades == [5, 7, 10, 16, 18, 21], "ECLIPSE, FAÍSCA, HELIO, ECLIPSE RUBRO, FAÍSCA TEMPESTADE and POENTE cut %s" % [blades])
	check(Forms.flies(Forms.of(7)) == Forms.ARROW and Forms.flies(Forms.of(10)) == Forms.CUT, "O golpe da katana solta a flecha no meio")
	for pair in [[3, 14], [4, 15], [7, 18], [8, 19], [9, 20]]:
		check(Forms.of(pair[0]) == Forms.of(pair[1]) and Forms.of(pair[0]) != Forms.BURST, "%s throws the same as its corrupted twin: %s" % [pair, Forms.NAMES[Forms.of(pair[0])]])

	Robots.force_new = Robots.NEW_ROBOTS.values()          # the bodies with joints, as in every build
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await frames(3)
	game.configure_test_access(true)
	game.skins.selected = 10
	game.start_pve(game.Campaign.quick_map("farol"), 0)
	game.pause_ai = true
	await frames(30)
	game.rules.phase = "play"
	var arena = game.arena
	var unit: Node3D = arena.units[0]
	var tip = func() -> float:         # which side of the pilot the end of the blade is: + = its right
		var way: Vector3 = arena.ahead_of(unit)
		return (unit.get_node("Body/Gun/Flash").global_position - unit.global_position).dot(way.cross(Vector3.UP).normalized())
	var sides: Array = []
	for turn in 3:
		var from := 0.0
		var to := 0.0
		game.rules.players[0].cooldown = 0.0
		game.pending_clicks += 1          # a tap, as the player would
		var before: int = game.rules.next_id
		for wait in 20:
			if game.rules.next_id > before:
				break
			await process_frame
		var id: int = game.rules.balls.back().id
		for step in 14:
			await process_frame
			if step == 1:
				from = tip.call()
				var look: Dictionary = arena.lasers.look_of(id)
				check(look.get("form", -1) == Forms.CUT, "What HELIO throws is a cut")
				sides.append(look.get("side", 0.0))
				check(arena.lasers.sweeps.size() >= 1, "and the arc of the blow is in the air")
				check(unit.get_node("Body/Gun/Flash").scale.x < 0.01, "with no flash of a barrel")
			to = tip.call()
		check(signf(to) == -sides.back() and absf(to) > 0.8 and absf(to - from) > 0.8, "The blade ends on the other side (%.2f to %.2f m)" % [from, to])
	check(sides == [1.0, -1.0, 1.0], "One blow from the right, the next from the left %s" % [sides])
	await frames(40)
	check(absf(tip.call()) < 0.75, "and at rest it points ahead again (%.2f)" % tip.call())
	check(arena.lasers.sweeps.is_empty(), "The arcs are gone")
	# Whatever the ability, it is still a cut.
	for power in [1, 2, 3, 4, 5, 6, 7]:
		game.rules.balls.clear()
		game.rules.balls.append({"id": 5000 + power, "owner": 0, "pilot": 0, "p": game.rules.players[0].p + Vector2(0, -1), "v": Vector2(0, -8), "bounces": 0, "boosted": false, "damage": 1, "ttl": 2.0, "power": power, "ghost": false})
		await frames(2)
		var look: Dictionary = arena.lasers.look_of(5000 + power)
		check(look.get("form", -1) == Forms.CUT and look.get("style", -1) == power, "With the ability of kind %d as well" % power)
	# The drone's copies and the sentries' rounds stay bolts.
	game.rules.balls.clear()
	game.rules.balls.append({"id": 6000, "owner": 0, "pilot": 0, "drone": true, "p": Vector2(0, 2), "v": Vector2(0, -8), "bounces": 0, "boosted": false, "damage": 1, "ttl": 2.0, "power": 0, "ghost": false})
	await frames(2)
	check(arena.lasers.look_of(6000).get("form", -1) == Forms.BURST, "The drone at its side is a gun")
	# The rival, without the mark of who fired it (that is how it reaches a guest's phone).
	arena.set_skin(1, 4, false)
	game.rules.balls.clear()
	game.rules.balls.append({"id": 7000, "owner": 1, "p": game.rules.players[1].p + Vector2(0, 1), "v": Vector2(0, 8), "bounces": 0, "boosted": false, "damage": 1, "ttl": 2.0, "power": 0, "ghost": false})
	await frames(2)
	check(arena.lasers.look_of(7000).get("form", -1) == Forms.DRILL, "BIGORNA's drill, seen from the other phone too")
	arena.set_skin(1, 0, false)
	game.rules.shoot(1)
	await frames(2)
	check(arena.lasers.look_of(game.rules.balls.back().id).get("form", -1) == Forms.BURST, "BIT shoots as ever")
	for skin in [3, 4, 5, 7, 8, 9, 10]:
		check(game.tones.has("shot_%d_0" % skin) and game.tones.has("shot_%d_2" % skin), "%s has its own sound" % Forms.NAMES[Forms.of(skin)])

	# All of them in one draw, bending where they ricochet, and gone when they land.
	var lasers = Bolts.new()
	root.add_child(lasers)
	var dt := 1.0 / 60.0
	var born: Dictionary = {}
	for step in 24:
		for id in 120:
			var out := Vector3(1, 0, -1).normalized() if step < 12 else Vector3(-1, 0, -1).normalized()
			var spot := Vector3(id * 0.1, 0.4, 0) + Vector3(1, 0, -1).normalized() * 15.5 * dt * mini(step, 12) + (Vector3(-1, 0, -1).normalized() * 15.5 * dt * maxi(step - 12, 0))
			lasers.fly(id, spot, out * 15.5, 0 if step < 12 else 1, id % 8, Color.WHITE, Color.WHITE, id % 3 == 0, false, dt, 1 + id % 10, 1.0 if id % 2 == 0 else -1.0)
		lasers.settle(dt)
		if step == 2:
			for id in 10:
				born[id] = lasers.look_of(id).radius
	# A cut leaves the blade big and thick and tightens as it goes; what is thrown whole keeps its size.
	for id in 10:
		var now: float = lasers.look_of(id).radius
		if Forms.blade(1 + id % 10):
			check(now < born[id] * 0.85 and lasers.look_of(id).worn > 0.3, "The %s tightens as it goes (%.2f to %.2f m)" % [Forms.NAMES[1 + id % 10], born[id], now])
		else:
			check(is_equal_approx(now, born[id]), "The %s keeps its size" % Forms.NAMES[1 + id % 10])
	check(lasers.multimesh.visible_instance_count <= Bolts.CAPACITY and lasers.multimesh.visible_instance_count >= 240, "A hundred and twenty things in the air are one draw (%d pieces)" % lasers.multimesh.visible_instance_count)
	check(lasers.look_of(1).path.size() >= 3, "Their trail folds where they ricochet")
	for step in 20:
		lasers.settle(dt)
	check(lasers.multimesh.visible_instance_count == 0, "and nothing of them is left behind")
	game.queue_free()
	await frames(3)
	print("shot_forms: ", failures, " failures")
	quit(1 if failures else 0)
