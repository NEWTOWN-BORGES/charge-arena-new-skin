extends SceneTree
# The build for computers (pc_look.gd): the field lies along a wide screen, you on the left; the mouse and the keys lead the
# pilot; the powers keep clear of the field; the pages fit; and the phones' builds do not change.
const VideoSettings = preload("res://scripts/settings/video_settings.gd")
const PcLook = preload("res://scripts/presentation/pc_look.gd")
var failures := 0
var game

func check(ok: bool, description: String) -> void:
	if ok:
		print("PASS: ", description)
	else:
		failures += 1
		push_error("FAIL: " + description)

func _initialize() -> void:
	call_deferred("run")

## Where a point of the arena is seen, in the interface's units.
func seen(at: Vector3) -> Vector2:
	return game.arena.camera.unproject_position(at)

## Where the lowest key of a page ends (the tiles of a list may scroll).
func lowest(page: Node) -> float:
	var low := 0.0
	for key in page.find_children("*", "Button", true, false):
		if key.is_visible_in_tree() and not key.get_parent() is GridContainer:
			low = maxf(low, key.get_global_rect().end.y)
	return low

func slide(by: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.relative = by
	move.screen_relative = by
	game.computer_input(move)

func press(key: int) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	game._unhandled_key_input(event)

func run() -> void:
	check(not PcLook.build() and not PcLook.on(), "The other builds are not the computer's")
	check(VideoSettings.fps_options() == [30, 45, 60, 90] and VideoSettings.new().quality == (0 if OS.has_feature("mobile") else 2), "And keep their choices")
	PcLook.force = 1
	check(PcLook.build() and not PcLook.on(), "Without its own renderer the computer's build keeps the phones' look")
	var video = VideoSettings.new()
	check(video.shadows and video.quality == 2 and video.fps == 240 and video.fps in VideoSettings.fps_options(), "It starts with everything at the top")
	check(is_equal_approx(PcLook.supersample(1080, 2), 1.5) and is_equal_approx(PcLook.supersample(2160, 2), 1.0) and is_equal_approx(PcLook.supersample(1080, 1), 1.0), "Drawn larger than the screen, but not on a 4K one")
	root.size = Vector2i(1280, 720)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.game_settings.tutorial_lobby = true
	game.game_settings.tutorial_match = true
	if game.hud.tutorial_running():
		game.hud.tutorial.close(true)
	game.skins.unlock_all = true
	game.skins.selected = 10          # (BIT has no ultimate)
	game.start_pve(game.Campaign.quick_map("farol"), 6)
	game.rules.phase = "play"
	for k in 3:
		await process_frame
	var hud = game.hud
	var arena = game.arena
	# The seat it opens on: over the pilot's shoulder.
	check(hud.desk() and arena.chase and arena.chase_seat == arena.Seat.SHOULDER and not arena.sideways, "A match opens behind the pilot, with the field standing")
	await create_timer(1.6).timeout
	var me: Vector3 = arena.units[0].global_position
	var eye: Vector3 = arena.camera.global_position
	check(eye.z > me.z + 3.0 and eye.y > 4.0 and eye.distance_to(me) < 9.0, "The camera is up behind it (%s)" % (eye - me))
	var them := seen(arena.units[1].global_position + Vector3.UP)
	check(them.y > hud.score_rect.end.y and them.y < hud.size.y * 0.5 and seen(me).y > hud.size.y * 0.6, "The rival's half is in sight, under the names, and the pilot stands low (%s, %s)" % [them, seen(me)])
	check(hud.sight != null and hud.sight.visible and hud.sight.position.y < hud.size.y * 0.55, "With a sight where its fire goes")
	game.mouse_goal = game.rules.players[0].angle
	slide(Vector2(90, 0))
	check(game.mouse_leads and game.goal_pull() > 0.5 and arena.chase_lead >= 0.0, "The mouse to the right sends the pilot right")
	slide(Vector2(5000, 0))
	game.goal_pull()
	check(game.mouse_goal <= game.rules.players[0].angle + game.MOUSE_AHEAD + 0.001, "Never far ahead of it")
	slide(Vector2(-9000, 0))
	check(game.goal_pull() == -1.0, "And left")
	var tilt: float = arena.chase_tilt
	slide(Vector2(0, -80))
	check(arena.chase_tilt > tilt and is_equal_approx(game.game_settings.pc_tilt, arena.chase_tilt), "Up tilts the view, and it is kept")
	arena.view_team = 1
	game.mouse_goal = game.rules.players[0].angle
	slide(Vector2(90, 0))
	check(game.goal_pull() < -0.5, "For the guest of a duel, who looks from the other end, right is right too")
	arena.view_team = 0
	press(KEY_V)
	check(arena.chase and arena.chase_seat == arena.Seat.EYES, "V: through its eyes")
	await create_timer(1.2).timeout
	check(not arena.unseen.is_empty() and arena.camera.global_position.distance_to(arena.units[0].global_position + Vector3(0, arena.EYE_HEIGHT, 0)) < 0.8, "The camera is where its head was, and the head only casts its shadow")
	press(KEY_V)
	await process_frame
	await process_frame
	check(arena.unseen.is_empty() and not arena.chase, "V again: its head is back")
	check(hud.desk() and arena.sideways, "On a wide screen the whole field lies down")
	var mine := seen(Vector3(0, 0, game.Rules.HALF_LENGTH))
	var theirs := seen(Vector3(0, 0, -game.Rules.HALF_LENGTH))
	check(mine.x < 260 and theirs.x > hud.size.x - 260 and absf(mine.y - theirs.y) < 4.0, "You on the left, the rival on the right (%s, %s)" % [mine, theirs])
	check(seen(Vector3(-4, 0, 0)).y < seen(Vector3(4, 0, 0)).y, "Up the screen is up the pilot's track")
	var inside := true
	for mark in arena.stadium_marks():
		inside = inside and Rect2(Vector2(-2, 84), hud.size + Vector2(4, -80)).has_point(seen(mark))
	check(inside, "The whole field is in the picture, under the band of names")
	check(hud.card_rects[0].end.x <= hud.score_rect.position.x and hud.score_rect.end.x <= hud.card_rects[1].position.x and hud.card_rects[1].end.x <= hud.back.position.x, "Names, score and pause stand side by side")
	var clear := true
	for index in 3:
		var r: float = hud.power_button_radius(index)
		var at: Vector2 = hud.power_centers[index]
		clear = clear and at.x + r < hud.size.x and at.y + r + 20 < hud.size.y and (index == 0 or at.x - r > hud.power_centers[index - 1].x + hud.power_button_radius(index - 1))
	check(clear, "The three powers fit in the corner")
	# The mouse leads.
	var pilot: Vector3 = arena.units[0].global_position
	game.mouse_at = seen(Vector3(pilot.x - 3.0, pilot.y, pilot.z))
	check(game.mouse_pull() < -0.9, "The pilot runs up to the mouse")
	game.mouse_at = seen(Vector3(pilot.x + 3.0, pilot.y, 0.0))
	check(game.mouse_pull() > 0.9, "And down to it, wherever along the field it is")
	game.mouse_at = seen(pilot)
	check(is_zero_approx(game.mouse_pull()), "And stands still under it")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = hud.power_centers[1]
	check(game.computer_input(click) and hud.power_request == 1, "A click on a power is that power, not a shot")
	hud.power_request = -1
	click.position = hud.size * 0.5
	check(not game.computer_input(click), "Anywhere else it is a shot")
	# With the mouse alone, its other buttons are the powers and the pause.
	game.change_mouse_only(true)
	hud.power_request = -1
	click.button_index = MOUSE_BUTTON_RIGHT
	check(game.computer_input(click) and hud.power_request == 2, "Mouse only: the right button is the ultimate")
	for slot in 2:
		hud.power_request = -1
		game.rules.powers[0].charge[slot] = 0
		for k in 4:
			await process_frame
		click.button_index = [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN][slot]
		check(game.computer_input(click) and hud.power_request == -1, "Rolling the wheel does nothing while ability %d charges" % (slot + 1))
		game.rules.powers[0].charge[slot] = 999
		for k in 4:
			await process_frame
		var primed: bool = hud.power_ready(slot)
		game.computer_input(click)
		check(primed and hud.power_request == slot, "And is ability %d once it is ready" % (slot + 1))
	hud.power_request = -1
	click.button_index = MOUSE_BUTTON_MIDDLE
	game.computer_input(click)
	check(game.pve_paused, "The wheel's click pauses")
	game.resume_pve()
	game.change_mouse_only(false)
	click.button_index = MOUSE_BUTTON_LEFT
	# Seen from the other end, the same.
	arena.set_view_team(1)
	game.frame_arena()
	await process_frame
	check(seen(Vector3(0, 0, -game.Rules.HALF_LENGTH)).x < 260 and seen(Vector3(4, 0, 0)).y < seen(Vector3(-4, 0, 0)).y, "The guest of a duel is on the left too")
	arena.set_view_team(0)
	press(KEY_V)
	await process_frame
	check(arena.chase and arena.chase_seat == arena.Seat.SHOULDER and not arena.sideways, "V once more: behind the pilot, where it started")
	press(KEY_V)
	press(KEY_V)
	await process_frame
	# A tall window is a phone's.
	root.size = Vector2i(720, 1280)
	await process_frame
	await process_frame
	check(not hud.desk() and not arena.sideways, "A tall window stands the field up again")
	root.size = Vector2i(1280, 720)
	await process_frame
	await process_frame
	game.return_to_menu()
	await process_frame
	# The duel's room and the ranks fit, on every shape of screen a computer has.
	var room = hud.room()
	for screen in [Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1920, 1080), Vector2i(1920, 1200), Vector2i(3440, 1440)]:
		root.size = screen
		await process_frame
		await process_frame
		var bad := []
		room.open(true, 6, ["laser", "freeze"], "farol")
		for step in ["robo", "poderes", "duelo", "mapa"]:
			room.sent = false
			room.go(step)
			await create_timer(0.35).timeout
			var ends := lowest(room.pages[step])
			if ends < hud.size.y * 0.8 or ends > hud.size.y + 1.0:
				bad.append("%s %d" % [step, ends])
		room.close()
		hud.open_ranked()
		await create_timer(0.35).timeout
		var end := lowest(hud.ranked_screen)
		if end < hud.size.y * 0.8 or end > hud.size.y + 1.0:
			bad.append("ranks %d" % end)
		hud.ranked_screen.close(true)
		check(bad.is_empty(), "%s: the duel's pages and the ranks end on the screen (%s of %d)" % [screen, bad, hud.size.y])
	# A card that struggles gives up pixels one step at a time, then the dearest lights.
	check(PcLook.STEPS[0] == 1.0 and PcLook.STEPS[-1] < 0.5, "There is room to give")
	sixty()
	# The woods round an arena in the open are one mesh, however many trees.
	var open := Node3D.new()
	root.add_child(open)
	PcLook.woods(open, 0.0, Color("699b49"), 1.0, Rect2(-16, -26, 32, 50), Color.WHITE, Vector3.UP)
	check(open.get_child_count() == 1 and open.get_node("Arvoredo").multimesh.instance_count > 400, "Woods stand round an open arena (%d trees)" % open.get_node("Arvoredo").multimesh.instance_count)
	PcLook.force = -1
	print("RESULT failures=%d" % failures)
	quit(1 if failures else 0)

## Sixty frames a second on a laptop's card: the ladder of pc_look.gd against a card that takes a given time for the full picture.
func sixty() -> void:
	var cards := {"NVIDIA GeForce RTX 4070": 0, "AMD Radeon RX 7800 XT": 0, "NVIDIA GeForce GTX 1060 6GB": 1, "NVIDIA GeForce GTX 1650": 1, "NVIDIA GeForce GTX 1660 Ti": 1,
		"NVIDIA GeForce RTX 3050 Laptop GPU": 1, "NVIDIA GeForce GTX 1050": 3, "NVIDIA GeForce MX250": 3, "Intel(R) UHD Graphics 630": 5}
	for card in cards:
		check(PcLook.first_rung(card) == cards[card], "%s starts at step %d (%d)" % [card, cards[card], PcLook.first_rung(card)])
	check(PcLook.strong_card("NVIDIA GeForce RTX 3080") and not PcLook.strong_card("NVIDIA GeForce GTX 1660") and not PcLook.strong_card("NVIDIA GeForce RTX 3050"), "Only the biggest cards draw it all, larger than the screen")
	# What each step takes on a card that needs `full` ms for the first one.
	var cost := func(full: float, at: int) -> float:
		var now: Array = PcLook.LADDER[at]
		var pixels: float = now[0] * now[0]
		return full * (pixels * (0.42 + (0.08 if now[1] == Viewport.MSAA_4X else 0.0) + (0.15 if now[2] else 0.0) + (0.12 if now[3] else 0.0) + (0.10 if now[4] else 0.0)) + 0.13 * now[5] / 4096.0)
	for full in [6.0, 12.0, 18.0, 26.0, 40.0]:
		PcLook.rung = 1
		PcLook._wait = 12
		PcLook._late_for = 0
		PcLook._early_for = 0
		PcLook._climbed = 99
		var moves := 0
		var settled := 0
		for half in 1200:          # ten minutes, half a second at a time
			var gpu: float = cost.call(full, PcLook.rung)
			if PcLook.pace(minf(60.0, 1000.0 / gpu), gpu, 2):
				moves += 1
				settled = half
		var at_last: float = cost.call(full, PcLook.rung)
		check(at_last <= 16.6 or PcLook.rung == PcLook.LADDER.size() - 1, "A card that takes %.0f ms ends at step %d with %.1f ms" % [full, PcLook.rung, at_last])
		check(moves <= 12, "without going up and down all the time (%d changes in ten minutes, the last after %d s)" % [moves, settled / 2])
	PcLook.rung = 1

