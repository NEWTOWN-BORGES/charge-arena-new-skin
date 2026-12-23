extends SceneTree
# The entry screen after Godot's: it opens on a picture of the game, loads the game beneath
# itself, says TOCA PARA JOGAR once the lobby is ready, and a tap leaves the lobby in charge.
var failures = 0
func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
	else: print("PASS: ", message)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	check(String(ProjectSettings.get_setting("application/run/main_scene", "")) == "res://scenes/boot.tscn", "The game opens on the entry screen")
	var boot = load("res://scenes/boot.tscn").instantiate()
	root.add_child(boot)
	current_scene = boot
	await process_frame
	check(boot.layer != null and boot.layer.layer > 100, "The entry screen covers everything")
	check(not boot.get("_tex").is_empty(), "It opens on a picture of the game")
	check(not boot.ready_to_play(), "It does not ask for a tap before the game is there")
	var waited := 0.0
	while not boot.ready_to_play() and waited < 30.0:
		await create_timer(0.1).timeout
		waited += 0.1
	check(boot.ready_to_play(), "The game loads beneath it and it asks for a tap (%.1f s)" % waited)
	var game = current_scene
	check(game != boot and game != null and game.get("hud") != null, "The game is the current scene")
	check(game != null and game.get("hud") != null and game.hud.lobby.visible, "and the lobby is up under the entry screen")
	check(int(boot.get("_tex").size()) == boot.IMAGES.size() and boot.IMAGES.size() >= 3, "All the pictures joined the show")
	check(boot.art.order.size() == load("res://scripts/gameplay/combos.gd").LIST.size(), "and the combos pass under them")
	# A tap: it fades out and goes away.
	var tap := InputEventMouseButton.new()
	tap.button_index = MOUSE_BUTTON_LEFT
	tap.pressed = true
	tap.position = Vector2(200, 300)
	await create_timer(0.3).timeout
	boot.panel.gui_input.emit(tap)
	await create_timer(0.7).timeout
	check(not is_instance_valid(boot), "A tap fades the entry screen away")
	check(is_instance_valid(game) and game.is_inside_tree(), "and the game stays")
	print("BOOT_SCREEN_RESULT failures=%d" % failures)
	# The lobby's music is playing: let its players leave the tree before quitting, or the audio
	# thread can still hold the stream at exit.
	if is_instance_valid(game):
		game.queue_free()
	for i in 3:
		await process_frame
	await create_timer(0.2).timeout
	quit(failures)
