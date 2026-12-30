extends Control
## O ecrã do duelo em 1.ª pessoa: a mira, a vida, as balas, o placar e os comandos. No telemóvel há um botão para cada movimento, e
## a mesma disposição refaz-se ao alto e deitado (place_keys). No PC são o rato e o teclado.

const Rules = preload("res://scripts/fps/fps_rules.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const INK := Color(0.05, 0.05, 0.07, 0.62)
const PALE := Color("f3f4f1")
const BLUE := Color("35bff2")
const RED := Color("f4505f")
const SUN := Color("ffcf48")
const FACES := "res://art/ui/cards/robots/cast_%d.png"
const LEVELS := ["RECRUTA", "VETERANO", "ELITE"]

var duel
var touch := false
var auto_on := false
var keys := {}                     # nome -> [centro, raio]
var stick := Vector2.ZERO          # o centro onde o polegar pousou
var stick_r := 90.0
var unit := 7.2                    # um centésimo do lado mais curto
var _roles := {}                   # dedo -> o que faz
var _stick_at := Vector2.ZERO
var _low := false
var _aim_on := false
var _said := ""
var _said_t := 0.0
var _said_tone := PALE
var _hit_t := 0.0
var _hit_head := false
var _hit_kill := false
var _wounds: Array = []
var _red := 0.0
var _edge: GradientTexture2D
var _menu: Control
var _pause: Control
var _hints := 0.0
var _clock := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch = OS.has_feature("mobile") or OS.has_environment("FPS_TOQUE")
	_edge = GradientTexture2D.new()
	_edge.width = 128
	_edge.height = 128
	_edge.fill = GradientTexture2D.FILL_RADIAL
	_edge.fill_from = Vector2(0.5, 0.5)
	_edge.fill_to = Vector2(1.06, 0.5)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.52, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1)])
	_edge.gradient = g
	get_viewport().size_changed.connect(_fit)
	_fit()
	open_menu()

## O ecrã inteiro, à medida que ele vira.
func _fit() -> void:
	size = get_viewport_rect().size
	place_keys()

# ---- onde fica cada comando

func tall() -> bool:
	return size.y > size.x

func place_keys() -> void:
	unit = minf(size.x, size.y) / 100.0
	var safe: Vector4 = UiKit.safe_margins(size)
	var l := safe.x + 3.0 * unit
	var r := size.x - safe.z - 3.0 * unit
	var b := size.y - safe.w - 3.0 * unit
	var u := unit
	stick_r = (13.0 if tall() else 14.0) * u
	if tall():
		stick = Vector2(l + 19 * u, b - 30 * u)
		keys = {
			"fire": [Vector2(r - 13 * u, b - 34 * u), 11.5 * u], "aim": [Vector2(r - 36 * u, b - 24 * u), 8.0 * u],
			"jump": [Vector2(r - 9 * u, b - 58 * u), 7.6 * u], "duck": [Vector2(r - 11 * u, b - 10 * u), 7.6 * u],
			"reload": [Vector2(r - 32 * u, b - 6 * u), 6.4 * u], "frag": [Vector2(r - 31 * u, b - 49 * u), 7.2 * u],
			"smoke": [Vector2(r - 27 * u, b - 68 * u), 7.2 * u], "leanl": [Vector2(l + 8 * u, b - 57 * u), 7.0 * u],
			"leanr": [Vector2(l + 27 * u, b - 57 * u), 7.0 * u],
		}
	else:
		stick = Vector2(l + 22 * u, b - 25 * u)
		keys = {
			"fire": [Vector2(r - 17 * u, b - 27 * u), 11.5 * u], "aim": [Vector2(r - 40 * u, b - 21 * u), 8.0 * u],
			"jump": [Vector2(r - 8 * u, b - 51 * u), 7.4 * u], "duck": [Vector2(r - 22 * u, b - 6 * u), 7.0 * u],
			"reload": [Vector2(r - 58 * u, b - 7 * u), 6.4 * u], "frag": [Vector2(r - 32 * u, b - 47 * u), 7.0 * u],
			"smoke": [Vector2(r - 26 * u, b - 66 * u), 7.0 * u], "leanl": [Vector2(l + 9 * u, b - 56 * u), 7.0 * u],
			"leanr": [Vector2(l + 28 * u, b - 56 * u), 7.0 * u], "fire2": [Vector2(l + 47 * u, b - 52 * u), 7.4 * u],
		}
	keys["pause"] = [Vector2(r - 5 * u, safe.y + 8 * u), 5.4 * u]
	keys["turn"] = [Vector2(r - 18 * u, safe.y + 8 * u), 5.4 * u] if not tall() else [Vector2(r - 5 * u, safe.y + 21 * u), 5.4 * u]
	keys["view"] = [Vector2(r - 31 * u, safe.y + 8 * u), 5.4 * u] if not tall() else [Vector2(r - 5 * u, safe.y + 34 * u), 5.4 * u]
	queue_redraw()

func key_at(at: Vector2) -> String:
	var best := ""
	var near := 1.16
	for name in keys:
		var far: float = at.distance_to(keys[name][0]) / float(keys[name][1])
		if far < near:
			near = far
			best = name
	return best

# ---- os dedos

func _input(event: InputEvent) -> void:
	if duel == null or duel.me == null or duel.paused or duel.phase in ["menu", "fim"]:
		return
	var wish = duel.me.wish
	if event is InputEventScreenTouch and touch:
		if event.pressed:
			var key := key_at(event.position)
			if key == "" and event.position.x < size.x * (0.46 if tall() else 0.42) and event.position.y > size.y * 0.40:
				key = "stick"
				_stick_at = event.position if event.position.distance_to(stick) < stick_r * 2.2 else stick
			elif key == "":
				key = "look"
			_roles[event.index] = key
			_press(key, true, wish)
		else:
			var key: String = _roles.get(event.index, "")
			_roles.erase(event.index)
			_press(key, false, wish)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and touch:
		var key: String = _roles.get(event.index, "")
		if key == "stick":
			_steer(event.position, wish)
		elif not key in ["", "pause", "turn", "view"]:
			# Qualquer dedo do lado direito também vira a vista: dispara-se e aponta-se com o mesmo polegar.
			_turn(event.relative * 0.0052 * (720.0 / maxf(minf(size.x, size.y), 1.0)), wish, true)
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		_turn(event.screen_relative * 0.0021, wish, false)
	elif event is InputEventMouseButton and not touch:
		if event.button_index == MOUSE_BUTTON_LEFT:
			wish.fire = event.pressed
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			wish.aim = event.pressed
	elif event is InputEventKey and not event.echo:
		_key(event, wish)

func _turn(by: Vector2, wish, finger: bool) -> void:
	var slow := lerpf(1.0, 0.58, duel.me.ads)
	if finger and duel.over_target:
		slow *= 0.62
	wish.look(by * duel.look_scale * slow)

func _steer(at: Vector2, wish) -> void:
	var off := (at - _stick_at) / stick_r
	wish.move = Vector2(off.x, -off.y).limit_length(1.0) if off.length() > 0.12 else Vector2.ZERO
	wish.run = off.length() > 1.12 and -off.y > 0.75 * off.length()
	if wish.run and _low:
		_low = false
		wish.low = false

func _press(key: String, on: bool, wish) -> void:
	match key:
		"stick":
			if not on:
				wish.move = Vector2.ZERO
				wish.run = false
		"fire", "fire2":
			wish.fire = on or auto_on or _roles.values().has("fire") or _roles.values().has("fire2")
		"aim":
			if on:
				_aim_on = not _aim_on
				wish.aim = _aim_on
		"jump":
			wish.jump_held = on
			if on:
				_low = false
				wish.low = false
				wish.jump()
		"duck":
			if on:
				if duel.me.flat_speed() > Rules.SLIDE_FROM:
					wish.duck()
				else:
					_low = not _low
					wish.low = _low
		"reload":
			if on:
				wish.reload()
		"frag", "smoke":
			wish.throwing = key if on else ""
		"leanl", "leanr":
			wish.lean = (-1.0 if key == "leanl" else 1.0) if on else 0.0
		"pause":
			if on:
				duel.pause(true)
		"view":
			if on:
				duel.change_view()
		"turn":
			if on:
				_release_inputs()
				duel.turn_screen(not duel.upright)

func _key(event: InputEventKey, wish) -> void:
	var on := event.pressed
	match event.physical_keycode:
		KEY_SPACE:
			wish.jump_held = on
			if on:
				wish.jump()
		KEY_CTRL, KEY_C:
			wish.low = on
			if on:
				wish.duck()
		KEY_SHIFT:
			wish.run = on
		KEY_R:
			if on:
				wish.reload()
		KEY_G:
			wish.throwing = "frag" if on else ""
		KEY_F:
			wish.throwing = "smoke" if on else ""
		KEY_Q:
			wish.lean = -1.0 if on else maxf(wish.lean, 0.0)
		KEY_E:
			wish.lean = 1.0 if on else minf(wish.lean, 0.0)
		KEY_V:
			if on:
				duel.change_view()
		KEY_ESCAPE, KEY_BACK:
			if on:
				duel.pause(true)
		KEY_F11:
			if on:
				var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and duel != null:
		if duel.phase == "menu":
			duel.quit_match()
		elif duel.phase == "fim":
			_back_to_menu()
		elif duel.paused:
			duel.pause(false)
		else:
			duel.pause(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and duel != null and duel.phase in ["conta", "joga"] and OS.has_feature("mobile"):
		duel.pause(true)

func _process(dt: float) -> void:
	_clock += dt
	_said_t -= dt
	_hit_t -= dt
	_hints -= dt
	_red = move_toward(_red, 0.0, dt * 1.1)
	for w in _wounds:
		w[1] -= dt
	_wounds = _wounds.filter(func(w): return w[1] > 0.0)
	if duel != null and duel.me != null and not duel.paused and not touch and duel.phase in ["conta", "joga"]:
		var walk := Vector2(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)), int(Input.is_physical_key_pressed(KEY_W)) - int(Input.is_physical_key_pressed(KEY_S)))
		walk += Vector2(int(Input.is_physical_key_pressed(KEY_RIGHT)) - int(Input.is_physical_key_pressed(KEY_LEFT)), int(Input.is_physical_key_pressed(KEY_UP)) - int(Input.is_physical_key_pressed(KEY_DOWN)))
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			duel.me.wish.move = walk.limit_length(1.0)
	if duel != null and duel.me != null and not duel.paused and duel.auto_fire and touch and duel.phase == "joga":
		# Tiro automático: dispara com a mira em cima do rival.
		if duel.over_target:
			duel.me.wish.fire = true
			auto_on = true
		elif auto_on:
			auto_on = false
			duel.me.wish.fire = _roles.values().has("fire") or _roles.values().has("fire2")
	queue_redraw()

# ---- o que a partida diz

func say(text: String, seconds: float, tone: Color = PALE) -> void:
	_said = text
	_said_t = seconds
	_said_tone = tone
	if duel.round_no == 1 and duel.phase in ["menu", "conta"]:
		_hints = 12.0

func hit(head: bool, kill: bool) -> void:
	_hit_t = 0.34 if kill else 0.17
	_hit_head = head
	_hit_kill = kill

func wound(from: Vector3, amount: float) -> void:
	_wounds.append([from, 1.4])
	_red = minf(_red + amount / 60.0, 0.9)

# ---- desenhar

func words(text: String, at: Vector2, px: float, color: Color, title := false, outline := true) -> void:
	var font := UiKit.title_font() if title else UiKit.key_font()
	var s := maxi(int(px), 8)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	var base := at + Vector2(-wide * 0.5, s * 0.36)
	if outline:
		draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, maxi(int(px * 0.22), 3), Color(0.04, 0.04, 0.06, 0.75 * color.a))
	draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, color)

func _draw() -> void:
	if duel == null or duel.me == null or duel.phase == "menu":
		return
	var me = duel.me
	var mid := size * 0.5
	var u := unit
	# Dentro do fumo não se vê quase nada.
	var fog := 0.0
	for cloud in duel.map.smokes:
		fog = maxf(fog, cloud.around(me.eye()))
	if fog > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.74, 0.69, 0.67, fog * 0.86))
	var weak: float = clampf(1.0 - me.health / 45.0, 0.0, 1.0) * (0.75 + 0.25 * sin(_clock * 6.0)) if me.alive else 0.8
	var red := maxf(_red, weak * 0.75)
	if red > 0.01:
		draw_texture_rect(_edge, Rect2(Vector2.ZERO, size), false, Color(0.85, 0.05, 0.08, red))
	if me.alive:
		_draw_sight(me, mid, u)
	for w in _wounds:
		var way: Vector3 = Basis(Vector3.UP, me.yaw).inverse() * ((w[0] as Vector3) - me.global_position)
		var a := atan2(way.x, -way.z) - PI * 0.5
		draw_arc(mid, 23 * u, a - 0.30, a + 0.30, 14, Color(1.0, 0.22, 0.20, minf(float(w[1]), 1.0) * 0.9), 1.7 * u, true)
	if _hit_t > 0.0:
		var tone := RED if _hit_kill else (SUN if _hit_head else PALE)
		var far := (3.0 if _hit_kill else 2.2) * u
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(mid + d * far * 0.7, mid + d * far * 1.7, tone, 0.55 * u, true)
	_draw_state(me, u)
	if _said_t > 0.0:
		var k := clampf(_said_t / 0.25, 0.0, 1.0)
		words(_said, Vector2(mid.x, size.y * (0.25 if tall() else 0.27)), (9.0 if tall() else 11.0) * u, Color(_said_tone, k), true)
	if duel.phase == "conta":
		words(str(maxi(ceili(duel.clock), 1)), Vector2(mid.x, size.y * 0.40), 17 * u, SUN, true)
	if touch and duel.phase != "fim":
		_draw_keys(me, u)
	elif _hints > 0.0 and not touch:
		var y := size.y - 5 * u
		words(tr("WASD andar · SHIFT correr · CTRL agachar e deslizar · ESPAÇO saltar e trepar · Q E espreitar · V 1.ª ou 3.ª pessoa · R recarregar · G granada · F fumo"), Vector2(mid.x, y), 2.5 * u, Color(PALE, minf(_hints, 1.0)))

func _draw_sight(me, mid: Vector2, u: float) -> void:
	var tone := RED if duel.over_target else PALE
	var ads: float = me.ads
	var fov: float = deg_to_rad(me.camera.fov)
	var open := tan(me.gun.spread()) / tan(fov * 0.5) * size.y * 0.5
	if ads < 0.7 and not me.running and me.held == "":
		var gap := maxf(open, 0.8 * u)
		for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
			draw_line(mid + d * gap, mid + d * (gap + 2.1 * u), Color(0, 0, 0, 0.5), 0.75 * u, true)
			draw_line(mid + d * gap, mid + d * (gap + 2.1 * u), Color(tone, 0.95), 0.40 * u, true)
	if ads > 0.3:
		draw_arc(mid, 3.6 * u, 0, TAU, 36, Color(tone, ads * 0.55), 0.28 * u, true)
	draw_circle(mid, 0.42 * u, Color(tone, 0.95))
	var load: float = me.gun.reload_share()
	if load >= 0.0:
		draw_arc(mid, 5.4 * u, -PI * 0.5, -PI * 0.5 + TAU * load, 40, SUN, 0.7 * u, true)

func _draw_state(me, u: float) -> void:
	var safe: Vector4 = UiKit.safe_margins(size)
	var mid := size.x * 0.5
	var top := safe.y + 4 * u
	# O placar: as rondas de cada um e o tempo ao meio.
	draw_rect(Rect2(mid - 7 * u, top - 1.5 * u, 14 * u, 8 * u), INK)
	var secs := maxi(ceili(duel.left), 0)
	words("%d:%02d" % [secs / 60, secs % 60], Vector2(mid, top + 2.5 * u), 5 * u, SUN if secs <= 15 else PALE, true, false)
	for side in 2:
		for k in Rules.TO_WIN:
			var x := mid + (-1.0 if side == 0 else 1.0) * (10.5 + k * 4.3) * u
			var on: bool = k < duel.score[side]
			var slab := PackedVector2Array([Vector2(x - 1.3 * u, top + 0.2 * u), Vector2(x + 1.9 * u, top + 0.2 * u), Vector2(x + 1.1 * u, top + 4.8 * u), Vector2(x - 2.1 * u, top + 4.8 * u)])
			draw_colored_polygon(slab, (BLUE if side == 0 else RED) if on else INK)
	# A vida e as balas.
	var low_y := size.y - safe.w - 6 * u
	var hx := mid - 21 * u if touch and not tall() else safe.x + 6 * u
	var hy := (size.y - safe.w - 3.5 * u) if touch else low_y
	var wide := 26 * u
	draw_rect(Rect2(hx, hy - 2.2 * u, wide, 2.6 * u), INK)
	draw_rect(Rect2(hx, hy - 2.2 * u, wide * me.health / Rules.HEALTH, 2.6 * u), RED if me.health < 35.0 else PALE)
	words(str(ceili(me.health)), Vector2(hx + 3.2 * u, hy - 5.2 * u), 4.6 * u, PALE, true)
	var ax := hx + wide + 9 * u if touch else size.x - safe.z - 16 * u
	words(str(me.gun.ammo), Vector2(ax, hy - 2.6 * u), 8 * u, RED if me.gun.ammo <= 6 else PALE, true)
	words("/ %d" % Rules.MAG, Vector2(ax + 9 * u, hy - 1.0 * u), 3.4 * u, Color(PALE, 0.75))
	if not touch:
		words("G ×%d   F ×%d" % [me.frags, me.smokes], Vector2(ax, hy - 9.5 * u), 3.2 * u, Color(PALE, 0.85))

func _draw_keys(me, u: float) -> void:
	var held := _roles.values()
	var base := _stick_at if held.has("stick") else stick
	draw_arc(base, stick_r, 0, TAU, 40, Color(PALE, 0.35), 0.5 * u, true)
	var move: Vector2 = me.wish.move
	draw_circle(base + Vector2(move.x, -move.y) * stick_r * 0.8, 5.6 * u, Color(SUN if me.wish.run else PALE, 0.55 if held.has("stick") else 0.28))
	words(tr("CORRER") if me.wish.run else "", base + Vector2(0, -stick_r - 4 * u), 3 * u, SUN)
	var names := {"fire": "TIRO", "fire2": "TIRO", "aim": "MIRA", "view": "1.ª" if duel.third else "3.ª", "jump": "SALTO", "duck": "BAIXAR", "reload": "CARREGAR", "leanl": "◀", "leanr": "▶", "pause": "II", "turn": "⟳"}
	for name in keys:
		var at: Vector2 = keys[name][0]
		var r: float = keys[name][1]
		var on: bool = held.has(name) or (name == "aim" and _aim_on) or (name == "duck" and me.crouched)
		var fill := Color(SUN, 0.80) if on else INK
		if name in ["fire", "fire2"] and not on:
			fill = Color(0.95, 0.31, 0.37, 0.46)
		draw_circle(at, r, fill)
		draw_arc(at, r, 0, TAU, 36, Color(PALE, 0.55), 0.35 * u, true)
		var ink := Color("17120a") if on else PALE
		if name == "frag" or name == "smoke":
			var many: int = me.frags if name == "frag" else me.smokes
			draw_circle(at + Vector2(0, -1.4 * u), 2.0 * u, Color("8fd85a") if name == "frag" else Color("cfd6da"))
			words("×%d" % many, at + Vector2(0, 3.0 * u), 3.2 * u, ink if many > 0 else Color(RED, 0.9), false, false)
		else:
			words(tr(names[name]) if names[name].length() > 2 else names[name], at, r * (0.44 if names[name].length() > 4 else (0.55 if names[name].length() > 2 else 0.8)), ink, false, false)
	if duel.phase == "conta":
		words(tr("O botão ⟳ troca entre horizontal e vertical"), Vector2(size.x * 0.5, size.y * 0.52), 3.2 * u, Color(PALE, 0.9))

# ---- menus

func _plate(text: String, on: bool, act: Callable, px := 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", UiKit.key_font())
	b.add_theme_font_size_override("font_size", int(px if px > 0.0 else 4.2 * unit))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = SUN if on else Color("27272d")
		if state == "hover":
			s.bg_color = s.bg_color.lightened(0.12)
		s.skew = Vector2(0.14, 0)
		s.content_margin_left = 3.5 * unit
		s.content_margin_right = 3.5 * unit
		s.content_margin_top = 1.6 * unit
		s.content_margin_bottom = 1.8 * unit
		b.add_theme_stylebox_override(state, s)
		b.add_theme_color_override("font_%scolor" % ("" if state == "normal" else state + "_"), Color("17120a") if on else PALE)
	b.pressed.connect(act)
	return b

func _sheet(dark: float) -> VBoxContainer:
	var back := ColorRect.new()
	back.color = Color(0.05, 0.05, 0.07, dark)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", int(2.6 * unit))
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(column)
	column.set_meta("fundo", back)
	return column

func _line(text: String, px: float, tone: Color, title := false) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UiKit.title_font() if title else UiKit.key_font())
	l.add_theme_font_size_override("font_size", int(px))
	l.add_theme_color_override("font_color", tone)
	return l

func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(1.6 * unit))
	return row

func _drop(sheet: Control) -> void:
	if sheet != null and is_instance_valid(sheet):
		(sheet.get_meta("fundo") as Node).queue_free()

func open_menu() -> void:
	_drop(_menu)
	_drop(_pause)
	_pause = null
	_menu = _sheet(0.55)
	_menu.add_child(_line(tr("DUELO EM 1.ª PESSOA"), 10 * unit, PALE, true))
	_menu.add_child(_line(tr("DOCA 7 · DEMONSTRAÇÃO"), 4 * unit, SUN))
	var grid := GridContainer.new()
	grid.columns = 4 if tall() else 6
	grid.add_theme_constant_override("h_separation", int(1.2 * unit))
	grid.add_theme_constant_override("v_separation", int(1.2 * unit))
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for k in 12:
		var face := TextureButton.new()
		var path := "res://art/robots/portraits/cast_%d.png" % k
		if ResourceLoader.exists(FACES % k):
			path = FACES % k
		face.texture_normal = load(path) if ResourceLoader.exists(path) else null
		face.ignore_texture_size = true
		face.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_COVERED
		face.custom_minimum_size = Vector2.ONE * (18 if tall() else 15) * unit
		face.clip_contents = true
		face.focus_mode = Control.FOCUS_NONE
		var tone := ColorRect.new()
		tone.color = SUN if k == duel.skin else Color("27272d")
		tone.show_behind_parent = true
		tone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tone.set_anchors_preset(Control.PRESET_FULL_RECT)
		face.add_child(tone)
		face.pressed.connect(func():
			duel.skin = k
			open_menu())
		grid.add_child(face)
	_menu.add_child(grid)
	var row := _row()
	for k in 3:
		row.add_child(_plate(tr(LEVELS[k]), k == duel.level, func():
			duel.level = k
			open_menu()))
	_menu.add_child(row)
	if touch:
		var way := _row()
		for up in [false, true]:
			way.add_child(_plate(tr("VERTICAL") if up else tr("HORIZONTAL"), up == duel.upright, func():
				duel.turn_screen(up)
				await get_tree().create_timer(0.35).timeout
				open_menu()))
		_menu.add_child(way)
	var last := _row()
	last.add_child(_plate(tr("SAIR") if not OS.has_feature("fps_demo") else tr("FECHAR"), false, func(): get_tree().quit() if OS.has_feature("fps_demo") else duel.quit_match()))
	last.add_child(_plate(tr("JOGAR"), true, func():
		_drop(_menu)
		_menu = null
		duel.start(duel.skin, duel.level), 6.5 * unit))
	_menu.add_child(last)

## Os toques largados durante uma pausa já não chegam ao campo.
func _release_inputs() -> void:
	_roles.clear()
	auto_on = false
	_aim_on = false
	_low = false
	if duel != null and duel.me != null:
		duel.me.wish.clear()
		duel.me.wish.low = false

func show_pause(on: bool) -> void:
	_drop(_pause)
	_pause = null
	if not on:
		return
	_release_inputs()
	_pause = _sheet(0.72)
	_pause.add_child(_line(tr("PAUSA"), 10 * unit, PALE, true))
	var feel := _row()
	feel.add_child(_plate("−", false, func():
		duel.look_scale = maxf(duel.look_scale - 0.1, 0.3)
		duel.save_choices()
		show_pause(true)))
	feel.add_child(_line(tr("SENSIBILIDADE %d%%") % roundi(duel.look_scale * 100.0), 4.2 * unit, PALE))
	feel.add_child(_plate("+", false, func():
		duel.look_scale = minf(duel.look_scale + 0.1, 3.0)
		duel.save_choices()
		show_pause(true)))
	_pause.add_child(feel)
	if touch:
		_pause.add_child(_plate(tr("TIRO AUTOMÁTICO: SIM") if duel.auto_fire else tr("TIRO AUTOMÁTICO: NÃO"), duel.auto_fire, func():
			duel.auto_fire = not duel.auto_fire
			duel.save_choices()
			show_pause(true)))
	var last := _row()
	last.add_child(_plate(tr("SAIR"), false, func(): duel.quit_match()))
	last.add_child(_plate(tr("CONTINUAR"), true, func(): duel.pause(false), 6 * unit))
	_pause.add_child(last)

func show_result() -> void:
	_release_inputs()
	_drop(_pause)
	_pause = _sheet(0.66)
	var won: bool = duel.score[0] > duel.score[1]
	_pause.add_child(_line(tr("VITÓRIA") if won else tr("DERROTA"), 15 * unit, BLUE if won else RED, true))
	_pause.add_child(_line("%d — %d" % [duel.score[0], duel.score[1]], 9 * unit, PALE, true))
	var g = duel.me.gun
	_pause.add_child(_line(tr("Pontaria %d%% · na cabeça %d") % [roundi(100.0 * g.hits / maxf(g.shots, 1.0)), g.heads], 4 * unit, PALE))
	var last := _row()
	last.add_child(_plate(tr("MENU"), false, func(): _back_to_menu()))
	last.add_child(_plate(tr("OUTRA VEZ"), true, func():
		_drop(_pause)
		_pause = null
		duel.start(duel.skin, duel.level), 6.5 * unit))
	_pause.add_child(last)

func _back_to_menu() -> void:
	duel.phase = "menu"
	duel.quit_match() if OS.has_feature("fps_demo") else open_menu()
