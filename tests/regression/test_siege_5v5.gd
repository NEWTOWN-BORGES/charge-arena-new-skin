extends SceneTree
# EQUIPAS on NEXUS: 3 contra 3 or 5 contra 5 (only on NEXUS, also on the network). The pick shows
# the choice only there and keeps it; a 5v5 lineup has ten different characters in places 0 to 4;
# the castles have five places to be born (the first three where they always were); the room of
# the network carries it; the loading cards fit five a side; and a 5v5 NEXUS match runs.
const Game = preload("res://scripts/castle_siege/castle_siege.gd")
const Pick = preload("res://scripts/castle_siege/siege_pick.gd")
const Loading = preload("res://scripts/castle_siege/siege_loading.gd")
const Fortress = preload("res://scripts/castle_siege/fortress.gd")
const SiegeControls = preload("res://scripts/castle_siege/siege_controls.gd")
const SiegeNet = preload("res://scripts/castle_siege/siege_net.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
	else:
		print("PASS: ", message)

func _initialize() -> void:
	call_deferred("run")

func teams_keys(pick) -> int:
	return pick._hits.filter(func(h): return String(h.id) == "teams").size()

func run() -> void:
	check(Game.teams_for("nexus", 5) == 5 and Game.teams_for("arena", 5) == 3 and Game.teams_for("nexus", 3) == 3, "5 contra 5 only on NEXUS; the other maps stay 3 contra 3")

	# The pick: EQUIPAS on NEXUS only, kept for the next visit.
	root.size = Vector2i(720, 1600)
	root.content_scale_size = Vector2i(720, 1280)
	var pick = Pick.new()
	root.add_child(pick)
	pick.tab = 2
	pick.map_id = "arena"
	pick.panel.queue_redraw()
	for i in 3:
		await process_frame
	check(teams_keys(pick) == 0, "No EQUIPAS on the other maps")
	pick.map_id = "nexus"
	pick.panel.queue_redraw()
	for i in 3:
		await process_frame
	check(teams_keys(pick) == 2, "On NEXUS: two cards, 3 CONTRA 3 and 5 CONTRA 5")
	pick._act({"id": "teams", "arg": 5})
	check(pick.teams == 5 and int(SiegeControls.load_options().equipas) == 5 and pick._mode_line().begins_with("5 CONTRA 5"), "Choosing 5 CONTRA 5 is kept and the mode line says it")
	pick.queue_free()
	await process_frame

	# Five places to be born, the first three unchanged.
	var center := Vector3(-40, 0, 0)
	var spots: Array = []
	for slot in 5:
		spots.append(Fortress.spawn_point(center, 1.0, slot))
	var apart := true
	for i in 5:
		for j in range(i + 1, 5):
			apart = apart and (spots[i] as Vector3).distance_to(spots[j]) > 0.8
	var old := [0.0, -1.3, 1.3]
	var same := true
	for slot in 3:
		same = same and (spots[slot] as Vector3).is_equal_approx(Fortress._pos(center, 1.0, 4.0, 0.05, 9.5 + old[slot]))
	check(apart and same, "Five places to be born, apart, the first three where they always were")

	# The room of the network carries the teams.
	var net = SiegeNet.new()
	net.set_room("nexus", false, "sobrecarga", 10, 5)
	check(int(net.room.teams) == 5 and Game.teams_for(String(net.room.map), int(net.room.teams)) == 5, "The network room carries 5 CONTRA 5 to the P2")
	net.free()

	# The loading cards fit five a side.
	var fits := true
	for side in 2:
		for i in 5:
			for slide in [0.0, 1.0]:
				var r: Rect2 = Loading.card_rect(side, i, 5, slide)
				fits = fits and (r.end.x <= 610.0 if side == 0 else r.position.x >= 670.0) and r.position.x >= 20.0 and r.end.x <= 1260.0
	check(fits, "Loading: five cards a side, each team in its half")

	# A 5v5 NEXUS match: ten robots, ten characters, places 0 to 4, and it runs.
	var game = Game.new()
	game.map_id = "nexus"
	game.objective = "sobrecarga"
	game.open_shop_at_start = false
	game.team_size = 5
	root.add_child(game)
	var chars: Array = []
	var slots := {0: [], 1: []}
	for e in game.lineup:
		chars.append(SiegePowers.character_of(int(e.skin)))
		slots[int(e.team)].append(int(e.slot))
	var unique := {}
	for c in chars:
		unique[c] = true
	check(game.lineup.size() == 10 and unique.size() == 10, "5 CONTRA 5: ten robots, ten different characters")
	slots[0].sort()
	slots[1].sort()
	check(slots[0] == [0, 1, 2, 3, 4] and slots[1] == [0, 1, 2, 3, 4], "places 0 to 4 on each side")
	check(game.robots.size() == 10, "ten robots in the match")
	for i in 240:
		await physics_frame
	var alive: bool = game.robots.all(func(r): return is_instance_valid(r) and r.is_inside_tree())
	check(alive, "the match runs with all ten (4 s)")
	print("SIEGE_5V5_RESULT failures=%d" % failures)
	game.queue_free()
	for i in 3:
		await process_frame
	await create_timer(0.2).timeout
	quit(failures)
