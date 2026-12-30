extends SceneTree
## Voltar e pausa com várias páginas abertas. Os dedos largados durante
## a pausa nunca devem deixar o robô a correr ou a disparar quando se volta.
var failures := 0

func check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + what)
	else:
		print("PASS: ", what)

func _initialize() -> void:
	call_deferred("run")

func back(game) -> void:
	game._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)

func shooters() -> void:
	for script in [preload("res://scripts/fps/fps_hud.gd"), preload("res://scripts/fps/tactic_hud.gd")]:
		var hud = script.new()
		var wish = preload("res://scripts/fps/fps_rules.gd").Wish.new()
		hud.duel = {"me": {"wish": wish}, "auto_fire": true, "paused": true, "phase": "joga", "over_target": true,
			"look_scale": 1.0, "my_id": 0, "info": [{"using": true}]}
		hud.touch = true
		hud._roles = {1: "stick", 2: "fire2"}
		hud._press("fire", false, wish)
		check(wish.fire, "A second finger still holds the other fire button")
		wish.move = Vector2.RIGHT
		wish.fire = true
		hud.show_pause(true)
		check(hud._roles.is_empty() and not wish.fire and wish.move.is_zero_approx(), "Pause stops movement and fire")
		if "board" in hud:
			check(not hud.duel.info[0].using, "Pause releases the tactical objective")
		else:
			hud._process(0.0)
			check(not wish.fire, "Auto-fire cannot restart while paused")
		hud.free()

func run() -> void:
	shooters()
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var hud = game.hud
	var gesture = hud.get_node("ScrollGestures")
	gesture.target = ScrollContainer.new()
	gesture.finger = 2
	gesture.target.free()
	gesture._process(0.01)
	check(gesture.finger == -2, "A removed scroll panel cannot trap the next gesture")
	gesture.finger = 3
	gesture._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(gesture.finger == -2, "Backgrounding releases a scroll gesture")
	game.game_settings.tutorial_lobby = true
	game.game_settings.tutorial_match = true
	game.game_settings.tutorial_shop = true
	if hud.privacy_prompt_open():
		hud.answer_privacy(false)
	check(not quit_on_go_back, "Android Back is handled inside the game")
	hud.open_video()
	hud.open_credits()
	back(game)
	check(hud.video_overlay.visible and not hud.credits_overlay.visible, "Back closes credits before options")
	back(game)
	check(not hud.video_overlay.visible, "Back works before first opening the map")
	hud.open_powers()
	hud.open_power_sheet()
	back(game)
	check(hud.powers_overlay.visible and not hud.power_sheet.visible, "Back closes the power detail before the shop")
	back(game)
	check(not hud.powers_overlay.visible, "Back leaves the shop")
	game.start_pve()
	back(game)
	check(game.pve_paused and hud.pause_overlay.visible, "Back pauses a match")
	hud.open_video()
	check(gesture.surface.call() == hud.video_overlay, "Options scroll above pause")
	back(game)
	check(not hud.video_overlay.visible and hud.pause_overlay.visible and game.pve_paused, "Back from options keeps the match paused")
	back(game)
	check(not hud.pause_overlay.visible and not game.pve_paused, "Back from pause resumes play")
	game.return_to_menu()
	await create_timer(1.3).timeout
	game.queue_free()
	await create_timer(0.5).timeout
	quit(1 if failures else 0)
