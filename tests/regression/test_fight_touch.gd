extends "res://tests/regression/test_fight.gd"
## Os dedos têm dono até serem levantados, mesmo quando outro botão interrompe a jogada.

func finger(id: int, pos: Vector2, down: bool, cancelled := false) -> void:
	var event := InputEventScreenTouch.new()
	event.index = id
	event.position = pos
	event.pressed = down
	event.canceled = cancelled
	g.hud._input(event)

func drag(id: int, pos: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = id
	event.position = pos
	g.hud._input(event)

func run() -> void:
	await process_frame
	g = load("res://scenes/fight.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	var hud = g.hud
	hud.set_process(false)
	hud.touch = true
	g.open_menu()
	g.change_place("estadio")
	fresh([0, 7, 3], [9, 2, 1], 5.0)
	var me = g.leader(0)
	hud.size = Vector2(2340, 1080)
	hud.place_keys()
	var stick: Vector2 = hud.stick
	finger(0, stick, true)
	drag(0, stick + Vector2.RIGHT * hud.stick_r)
	finger(1, stick + Vector2.DOWN * hud.stick_r, true)
	drag(1, stick + Vector2.LEFT * hud.stick_r)
	finger(1, stick, false)
	hud._process(0.01)
	check(hud._push.is_equal_approx(Vector2.RIGHT) and not me.go.is_zero_approx(), "A second touch cannot take control of the stick")
	var attack: Vector2 = hud.keys.ataque[0]
	finger(1, attack, true)
	finger(2, attack, true)
	finger(2, attack, false)
	check(hud._hold >= 0.0, "Lifting the second finger preserves the held attack")
	finger(1, attack, false)
	check(hud._hold < 0.0, "The last finger releases the attack")
	var helper: Vector2 = hud.keys.s1[0]
	finger(2, helper, true)
	finger(2, helper, false, true)
	check(g.sides[0].wait[1] == 0.0 and hud._press_t.is_empty(), "A cancelled gesture does not call an assist")
	finger(3, hud.keys.guarda[0], true)
	hud._process(0.01)
	hud.dazzle(0.8)
	g.pause(true)
	hud._process(1.0)
	check(me.go.is_zero_approx() and not me.guarding and hud._roles.is_empty(), "Pause clears the fighter's direction and guard immediately")
	check(is_equal_approx(hud._dazzle, 0.8), "Pausing cannot consume a flash effect")
	var escape := InputEventKey.new()
	escape.pressed = true
	escape.physical_keycode = KEY_ESCAPE
	hud._input(escape)
	check(not g.paused and hud._menu == null, "Escape resumes the fight")
	me.forget()
	hud.scene(true)
	finger(1, attack, true)
	check(hud._roles.is_empty() and not me.wants("ataque"), "Hidden buttons during a cutscene do not queue attacks")
	hud.scene(false)
	finger(0, stick, true)
	hud._fit()
	check(hud._roles.is_empty(), "A screen resize releases the old controls")
	var s: Dictionary = g.sides[0]
	me.take_hit("medio", Vector3.ZERO, 0.4)
	check(g.rescue(0, 1), "Assist rescues the leader")
	check(is_zero_approx(hud.support_progress(s, 2)), "The rescue cooldown starts with an empty ring")
	s.wait[2] = Rules.RESCUE_WAIT * 0.5
	check(is_equal_approx(hud.support_progress(s, 2), 0.5), "The cooldown ring reflects the rescue duration")
	s.wait[2] = 0.0
	check(g.call_support(0, 2) and is_zero_approx(hud.support_progress(s, 2)), "An ordinary assist switches back to its own duration")
	hud.night(2.0)
	hud.flash(Color.RED, 0.5)
	hud.pulse(Color.BLUE)
	hud.number(Vector3.ZERO, 10.0, true)
	hud.flash_word(1, "test")
	hud.film(2.0)
	g.next_round()
	check(hud._flash.a == 0.0 and hud._pulse == 0.0 and hud._night == 0.0 and hud._dazzle == 0.0 and hud._film == 0.0, "The next round clears the previous scene's lighting")
	check(hud._words[1][1] == 0.0 and hud._hurts.is_empty(), "Damage numbers and messages stay with their own round")
	g.open_menu()
	hud.show_rooms()
	hud._fit()
	check(hud._rooms and hud._menu.get_child(0).text == hud.tr("2 JOGADORES"), "Resizing keeps the room browser open")
	hud._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not hud._rooms and g.phase == "menu", "Back returns to team selection from the room browser")
	g.change_place("treino")
	fresh([0, 1, 2], [3, 4, 5], 5.0)
	for direction in [-1, 1]:
		var edge: Vector2 = hud.keys.habito[0] + Vector2.RIGHT * (direction * 9.6 * hud.unit)
		check(hud.key_at(edge) == "habito", "The whole training selector is touchable, edge %d" % direction)
	g.open_menu()
	await frames(3)
	g.queue_free()
	await create_timer(1.0).timeout
	quit(1 if failures else 0)
