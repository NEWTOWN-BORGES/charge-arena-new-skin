extends SceneTree
# The training room's menu (the training APK): on a phone held upright it is laid out tall (the
# rooms, TU, VS, BOT and JOGAR one under the other, JOGAR at the bottom, where the thumb is); on a
# wide screen as before. Every key is on the screen and apart from the others, the taps choose,
# JOGAR sends the choice once, and while the entry screen is still over it the taps are the
# entry screen's (they used to choose in the dark underneath it).
const Menu = preload("res://scripts/ui/training_menu.gd")
var failures = 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
	else:
		print("PASS: ", message)

func _initialize() -> void:
	call_deferred("run")

func settle() -> void:
	# The menu comes in over 0.3 s; its keys are laid out as it draws.
	await create_timer(0.45).timeout
	for i in 3:
		await process_frame

## The menu's keys in screen units: [{rect, id, arg}].
func screen_hits(menu) -> Array:
	var k: float = menu.get("_k")
	var o: Vector2 = menu.get("_o")
	var out: Array = []
	for h in menu.get("_hits"):
		var r: Rect2 = h.rect
		out.append({"rect": Rect2(o + r.position * k, r.size * k), "id": String(h.id), "arg": str(h.arg)})
	return out

func key(hits: Array, id: String, arg) -> Rect2:
	for h in hits:
		if h.id == id and h.arg == str(arg):
			return h.rect
	return Rect2()

func run() -> void:
	for size in [Vector2i(720, 1600), Vector2i(720, 1280), Vector2i(1280, 720)]:
		root.size = size
		var menu = Menu.new()
		root.add_child(menu)
		await settle()
		var tall: bool = size.y > size.x
		var label := "%dx%d" % [size.x, size.y]
		check(root.content_scale_size == (Vector2i(720, 1280) if tall else Vector2i(1280, 720)), label + ": 720 units on the short side, as the entry screen and the game keep them")
		check(bool(menu.get("_tall")) == tall, label + ": laid out " + ("tall" if tall else "wide"))
		var screen := Rect2(Vector2.ZERO, menu.panel.size)
		var hits := screen_hits(menu)
		check(hits.size() == 2 + 3 + 3 + 1, label + ": two rooms, three robots on each side and JOGAR")
		var inside := true
		var apart := true
		for i in hits.size():
			inside = inside and screen.grow(0.5).encloses(hits[i].rect)
			for j in range(i + 1, hits.size()):
				apart = apart and not (hits[i].rect as Rect2).intersects(hits[j].rect)
		check(inside, label + ": every key is on the screen")
		check(apart, label + ": no key overlaps another")
		var go: Rect2 = key(hits, "go", null)
		if tall:
			check(go.end.y >= screen.size.y * 0.9 and go.size.x >= screen.size.x * 0.85, label + ": JOGAR is as wide as the screen, at the bottom, where the thumb is")
			var rooms_y: float = key(hits, "room", "siege").position.y
			var you_y: float = key(hits, "you", 0).position.y
			var bot_y: float = key(hits, "bot", 0).position.y
			check(rooms_y < you_y and you_y < bot_y and bot_y < go.position.y, label + ": the rooms, TU, BOT and JOGAR one under the other")
			check(key(hits, "you", 0).size.y * 1.0 >= 60.0, label + ": the robot rows are a thumb tall")
		else:
			check(go.position.x > screen.size.x * 0.6 and go.end.y > screen.size.y * 0.8, label + ": JOGAR keeps its corner, bottom right")
		menu.free()
		await process_frame

	# The taps, on a tall phone.
	root.size = Vector2i(720, 1600)
	var menu = Menu.new()
	root.add_child(menu)
	await settle()
	var picked: Array = []
	menu.chosen.connect(func(choice: Array) -> void: picked.append(choice))
	var hits := screen_hits(menu)
	menu.tap(key(hits, "room", "arena").get_center())
	menu.tap(key(hits, "you", 20).get_center())
	menu.tap(key(hits, "bot", 9).get_center())
	check(menu.room == "arena" and menu.you == 20 and menu.bot == 9, "Tapping a room, your robot and the bot's chooses them")

	# The entry screen still over the menu: its tap is not the menu's.
	var entry := Node.new()
	entry.name = "Entrada"
	root.add_child(entry)
	var touch := InputEventScreenTouch.new()
	touch.pressed = true
	touch.position = key(hits, "you", 0).get_center()
	menu._input(touch)
	check(menu.you == 20, "While the entry screen is up, a tap is the entry screen's: nothing changes under it")
	entry.free()
	menu._input(touch)
	check(menu.you == 0, "Once it has gone, the same tap chooses")

	menu.tap(key(hits, "go", null).get_center())
	await create_timer(0.4).timeout
	check(picked.size() == 1 and picked[0] == ["arena", 0, 9], "JOGAR sends the choice: [room, your robot, the bot's]")
	menu.tap(key(hits, "go", null).get_center())
	await create_timer(0.4).timeout
	check(picked.size() == 1, "and only once")
	menu.free()
	await process_frame
	print("TRAINING_MENU_RESULT failures=%d" % failures)
	quit(failures)
