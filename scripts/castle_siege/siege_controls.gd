extends CanvasLayer
## Controlos do Castle Siege, para jogar na horizontal.
##
## Ecrã tátil: joystick à esquerda (aparece onde se pousa o dedo e segue-o; empurrado para lá
## da borda, para a frente, corre), arrastar no resto do ecrã para olhar, e os botões SALTAR
## (manter = salto mais alto), AGACHAR (a correr: deslizar), CORRER (fica ligado), CÂMARA
## (1ª/3ª pessoa) e SAIR. Teclado e rato: WASD/setas, Shift, Espaço, C/Ctrl, V, e o rato
## para olhar (clica para o prender, Esc solta). Por cima de tudo: a mira, que abre ao mover,
## e as linhas de velocidade a correr e a deslizar.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")

signal exit_requested

const STICK_RADIUS := 78.0
const KNOB_RADIUS := 34.0
const STICK_DEADZONE := 0.12
const STICK_RUN := 1.12            # para lá da borda (× raio) e para a frente = correr
const STICK_FOLLOW := 1.6          # mais longe do que isto, a base vem atrás do dedo
const LOOK_SENSITIVITY := 3.2      # radianos por altura de ecrã arrastada
const MOUSE_SENSITIVITY := 0.0024  # radianos por píxel
const TOUCH_GLASS := Color(0.06, 0.08, 0.14, 0.34)
const TOUCH_RIM := Color(1, 1, 1, 0.55)
const ACCENT := Color("ffcf4a")

var player
var touch_mode: bool = false
var panel: Control

var _stick_finger: int = -1
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _stick_run: bool = false
var _look_finger: int = -1
var _look_last := Vector2.ZERO
var _button_fingers: Dictionary = {}
var _pressed: Dictionary = {}
var _sprint_latched: bool = false
var _buttons: Array = []
var _font: Font
var _font_title: Font
var _clock := 0.0

func setup(p_player) -> void:
	player = p_player

func _ready() -> void:
	layer = 5
	_font = UiKit.strong_font()
	_font_title = UiKit.title_font()
	panel = Control.new()
	panel.name = "Controlos"
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.draw.connect(_draw_panel)
	add_child(panel)
	touch_mode = DisplayServer.is_touchscreen_available()

# ---------------------------------------------------------------- entrada

func _input(event: InputEvent) -> void:
	if player == null:
		return
	if event is InputEventScreenTouch:
		touch_mode = true
		_touch(event)
	elif event is InputEventScreenDrag:
		_drag(event)
	elif not touch_mode:
		_desktop(event)

func _touch(e: InputEventScreenTouch) -> void:
	var p: Vector2 = e.position
	if e.pressed:
		var id: String = _button_at(p)
		if id != "":
			_button_fingers[e.index] = id
			_press(id)
		elif p.x < panel.size.x * 0.42 and _stick_finger == -1:
			_stick_finger = e.index
			_stick_origin = _clamp_origin(p)
			_stick_pos = p
		elif _look_finger == -1:
			_look_finger = e.index
			_look_last = p
	else:
		if _button_fingers.has(e.index):
			_release(String(_button_fingers[e.index]))
			_button_fingers.erase(e.index)
		if e.index == _stick_finger:
			_stick_finger = -1
			_stick_run = false
		if e.index == _look_finger:
			_look_finger = -1

func _drag(e: InputEventScreenDrag) -> void:
	if e.index == _stick_finger:
		_stick_pos = e.position
		var off: Vector2 = _stick_pos - _stick_origin
		if off.length() > STICK_RADIUS * STICK_FOLLOW:
			_stick_origin = _stick_pos - off.normalized() * STICK_RADIUS * STICK_FOLLOW
	elif e.index == _look_finger:
		var d: Vector2 = e.position - _look_last
		_look_last = e.position
		player.intent.add_look(d * LOOK_SENSITIVITY / maxf(panel.size.y, 1.0))

func _desktop(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			if _button_at(event.position) == "exit":
				exit_requested.emit()
			elif _button_at(event.position) == "camera":
				player.intent.press_camera()
			else:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.intent.add_look(event.screen_relative * MOUSE_SENSITIVITY)
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE:
				player.intent.press_jump()
			KEY_C, KEY_CTRL:
				player.intent.press_crouch()
			KEY_V:
				player.intent.press_camera()
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _press(id: String) -> void:
	_pressed[id] = true
	match id:
		"jump":
			player.intent.press_jump()
			player.intent.jump_held = true
		"crouch":
			player.intent.crouch_toggle = not player.intent.crouch_toggle
			player.intent.press_crouch()
		"sprint":
			_sprint_latched = not _sprint_latched
		"camera":
			player.intent.press_camera()
		"exit":
			exit_requested.emit()

func _release(id: String) -> void:
	_pressed.erase(id)
	if id == "jump":
		player.intent.jump_held = false

## A base do joystick não fica colada à borda do ecrã.
func _clamp_origin(p: Vector2) -> Vector2:
	var m: float = STICK_RADIUS + 18.0
	return Vector2(clampf(p.x, m, panel.size.x - m), clampf(p.y, m, panel.size.y - m))

func _button_at(p: Vector2) -> String:
	for b in _buttons:
		if not touch_mode and not (b.id in ["exit", "camera"]):
			continue
		if p.distance_to(b.c) <= float(b.r) + 10.0:
			return String(b.id)
	return ""

# ---------------------------------------------------------------- cada frame

func _process(dt: float) -> void:
	_clock += dt
	_layout()
	if player != null:
		_feed_intent()
	panel.queue_redraw()

func _feed_intent() -> void:
	var intent = player.intent
	var move := Vector2.ZERO
	var keys_sprint := false
	if not touch_mode:
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			move.y += 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			move.y -= 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			move.x += 1.0
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			move.x -= 1.0
		move = move.limit_length(1.0)
		keys_sprint = Input.is_physical_key_pressed(KEY_SHIFT)
		intent.jump_held = Input.is_physical_key_pressed(KEY_SPACE)
		intent.crouch_held = Input.is_physical_key_pressed(KEY_C) or Input.is_physical_key_pressed(KEY_CTRL)
	elif _stick_finger != -1:
		var off: Vector2 = _stick_pos - _stick_origin
		var n: Vector2 = Vector2(off.x, -off.y) / STICK_RADIUS
		var mag: float = n.length()
		if mag > STICK_DEADZONE:
			move = n.normalized() * clampf((mag - STICK_DEADZONE) / (1.0 - STICK_DEADZONE), 0.0, 1.0)
		_stick_run = off.length() > STICK_RADIUS * STICK_RUN and move.y > 0.6
	if move.length() < 0.05:
		_sprint_latched = _sprint_latched and touch_mode and _stick_finger != -1
	intent.move = move
	intent.sprint = keys_sprint or _stick_run or (_sprint_latched and move.y > 0.35)

func _layout() -> void:
	var s: Vector2 = panel.size
	_buttons = [
		{"id": "jump", "c": Vector2(s.x - 116, s.y - 120), "r": 60.0, "label": "SALTAR"},
		{"id": "crouch", "c": Vector2(s.x - 258, s.y - 76), "r": 44.0, "label": "AGACHAR"},
		{"id": "sprint", "c": Vector2(s.x - 96, s.y - 268), "r": 40.0, "label": "CORRER"},
		{"id": "camera", "c": Vector2(s.x - 62, 62), "r": 32.0, "label": "1ª/3ª"},
		{"id": "exit", "c": Vector2(58, 54), "r": 30.0, "label": "SAIR"},
	]

# ---------------------------------------------------------------- desenho

func _draw_panel() -> void:
	if player == null:
		return
	var s: Vector2 = panel.size
	var centre: Vector2 = s * 0.5
	var alive: bool = bool(player.alive)
	if alive:
		_speed_lines(centre, s)
		if not bool(player.third_person):
			_crosshair(centre)
	_life_overlays(s)
	if touch_mode and alive:
		_stick()
	for b in _buttons:
		if (touch_mode and alive) or b.id in ["exit", "camera"]:
			_button(b)
	if alive:
		_health_bar(s)
	else:
		_death_overlay(s)
	if float(player.respawn_flash) > 0.0:
		panel.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 1, 0.85 * float(player.respawn_flash)))
	if not touch_mode and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		var hint := "CLICA PARA JOGAR  ·  WASD mover  ·  SHIFT correr  ·  ESPAÇO saltar  ·  C agachar (a correr: deslizar)  ·  V câmara  ·  ESC soltar o rato"
		var w: float = _font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		panel.draw_rect(Rect2(centre.x - w * 0.5 - 16, s.y - 58, w + 32, 34), Color(0.03, 0.04, 0.08, 0.6))
		panel.draw_string(_font, Vector2(centre.x - w * 0.5, s.y - 35), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)

## Dano: um clarão vermelho nas margens a cada golpe, a pulsar com pouca vida, e um arco à volta
## da mira a apontar de onde veio o tiro; ao renascer, as margens ficam azuis enquanto protegido.
func _life_overlays(s: Vector2) -> void:
	var age: float = float(player.hit_age)
	var frac: float = float(player.health) / Config.MAX_HEALTH
	var a: float = clampf(1.0 - age / 0.6, 0.0, 1.0) * 0.55
	if bool(player.alive) and frac < Config.LOW_HEALTH:
		a = maxf(a, 0.1 + (0.18 + 0.14 * sin(_clock * 6.0)) * (1.0 - frac / Config.LOW_HEALTH))
	if a > 0.01:
		_vignette(s, Color(0.85, 0.05, 0.08, a))
	if bool(player.alive) and float(player.shield) > 0.0:
		_vignette(s, Color(0.2, 0.85, 1.0, 0.22 * clampf(float(player.shield) / 0.5, 0.0, 1.0)))
	if age < 1.3 and bool(player.alive):
		var rel: Vector3 = player.global_transform.basis.transposed() * (player.hit_from - player.global_position)
		var ang: float = atan2(rel.x, -rel.z) - PI * 0.5
		var fade: float = clampf(1.0 - age / 1.3, 0.0, 1.0)
		panel.draw_arc(s * 0.5, 120.0, ang - 0.38, ang + 0.38, 24, Color(0.05, 0.0, 0.0, 0.5 * fade), 13.0, true)
		panel.draw_arc(s * 0.5, 120.0, ang - 0.38, ang + 0.38, 24, Color(1.0, 0.18, 0.14, 0.9 * fade), 8.0, true)

func _vignette(s: Vector2, col: Color) -> void:
	var w: float = minf(s.x, s.y) * 0.22
	var clear := Color(col, 0.0)
	panel.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x - w, w), Vector2(w, w)]), PackedColorArray([col, col, clear, clear]))
	panel.draw_polygon(PackedVector2Array([Vector2(0, s.y), Vector2(w, s.y - w), Vector2(s.x - w, s.y - w), Vector2(s.x, s.y)]), PackedColorArray([col, clear, clear, col]))
	panel.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, w), Vector2(w, s.y - w), Vector2(0, s.y)]), PackedColorArray([col, clear, clear, col]))
	panel.draw_polygon(PackedVector2Array([Vector2(s.x, 0), Vector2(s.x, s.y), Vector2(s.x - w, s.y - w), Vector2(s.x - w, w)]), PackedColorArray([col, col, clear, clear]))

## A vida, em baixo ao centro: verde, amarela e vermelha conforme baixa.
func _health_bar(s: Vector2) -> void:
	var w := 300.0
	var h := 16.0
	var at := Vector2(s.x * 0.5 - w * 0.5, s.y - 44.0)
	var frac: float = clampf(float(player.health) / Config.MAX_HEALTH, 0.0, 1.0)
	var col: Color = Color("4ade80").lerp(Color("ffcf4a"), clampf((0.7 - frac) / 0.4, 0.0, 1.0)).lerp(Color("ff3b3b"), clampf((0.35 - frac) / 0.25, 0.0, 1.0))
	panel.draw_rect(Rect2(at - Vector2(3, 3), Vector2(w + 6, h + 6)), Color(0.03, 0.04, 0.08, 0.62))
	if frac > 0.0:
		panel.draw_rect(Rect2(at, Vector2(w * frac, h)), col)
	var cross: Vector2 = at + Vector2(-18, h * 0.5)
	panel.draw_rect(Rect2(cross - Vector2(7, 2.5), Vector2(14, 5)), col)
	panel.draw_rect(Rect2(cross - Vector2(2.5, 7), Vector2(5, 14)), col)
	_label(at + Vector2(w * 0.5, h * 0.5 + 1.0), "%d" % ceili(float(player.health)), 14, Color.WHITE)
	if float(player.shield) > 0.0:
		_label(at + Vector2(w * 0.5, -14.0), "PROTEGIDO", 13, Color(0.5, 0.92, 1.0))

## Destruído: o ecrã escurece a vermelho, e conta o tempo até renascer na base.
func _death_overlay(s: Vector2) -> void:
	panel.draw_rect(Rect2(Vector2.ZERO, s), Color(0.25, 0.0, 0.02, 0.38))
	var title := "DESTRUÍDO"
	var size := 64
	var w: float = _font_title.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := Vector2(s.x * 0.5 - w * 0.5, s.y * 0.42)
	panel.draw_string_outline(_font_title, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 12, Color(0.06, 0.02, 0.04))
	panel.draw_string(_font_title, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("ff5a5a"))
	var secs: int = ceili(maxf(float(player.respawn_left), 0.0))
	_label(Vector2(s.x * 0.5, s.y * 0.42 + 46.0), "Renasces na base em %d" % secs, 22, Color.WHITE)

## A mira: quatro traços que se afastam ao mover-se e no ar.
func _crosshair(c: Vector2) -> void:
	var gap: float = 6.0 + 16.0 * float(player.spread())
	var length := 9.0
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var a: Vector2 = c + d * gap
		var b: Vector2 = c + d * (gap + length)
		panel.draw_line(a, b, Color(0, 0, 0, 0.55), 4.0)
		panel.draw_line(a, b, Color.WHITE, 2.0)
	panel.draw_circle(c, 2.4, Color(0, 0, 0, 0.55))
	panel.draw_circle(c, 1.4, Color.WHITE)

## Linhas de velocidade nas margens a correr e a deslizar.
func _speed_lines(c: Vector2, s: Vector2) -> void:
	var speed: float = float(player.horizontal_speed())
	var k: float = clampf((speed - Config.WALK_SPEED - 0.6) / (Config.RUN_SPEED + Config.SLIDE_BOOST - Config.WALK_SPEED), 0.0, 1.0)
	if k <= 0.01:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_clock * 24.0)
	var reach: float = s.length() * 0.5
	for i in 18:
		var ang: float = rng.randf() * TAU
		var dir := Vector2(cos(ang), sin(ang))
		var inner: float = reach * rng.randf_range(0.62, 0.8)
		var outer: float = inner + reach * rng.randf_range(0.12, 0.3)
		panel.draw_line(c + dir * inner, c + dir * outer, Color(1, 1, 1, 0.16 * k + 0.08 * k * rng.randf()), 2.0)

func _stick() -> void:
	var active: bool = _stick_finger != -1
	var base: Vector2 = _stick_origin if active else Vector2(150, panel.size.y - 150)
	var alpha: float = 1.0 if active else 0.55
	panel.draw_circle(base, STICK_RADIUS, Color(TOUCH_GLASS, TOUCH_GLASS.a * alpha))
	panel.draw_arc(base, STICK_RADIUS, 0, TAU, 48, Color(TOUCH_RIM, TOUCH_RIM.a * alpha), 2.5, true)
	# A borda de cima acende quando se está a correr.
	var run_on: bool = _stick_run or bool(player.sprinting)
	panel.draw_arc(base, STICK_RADIUS + 9.0, -PI * 0.78, -PI * 0.22, 24, ACCENT if run_on else Color(1, 1, 1, 0.22 * alpha), 4.0 if run_on else 2.0, true)
	var knob: Vector2 = base
	if active:
		knob = base + (_stick_pos - base).limit_length(STICK_RADIUS)
	panel.draw_circle(knob, KNOB_RADIUS, Color(1, 1, 1, 0.42 * alpha))
	panel.draw_arc(knob, KNOB_RADIUS, 0, TAU, 32, Color(1, 1, 1, 0.8 * alpha), 2.0, true)
	if not active:
		_label(base + Vector2(0, STICK_RADIUS + 24), "MOVER", 12, Color(1, 1, 1, 0.6))

func _button(b: Dictionary) -> void:
	var id: String = b.id
	var on: bool = _pressed.has(id) or (id == "sprint" and _sprint_latched) or (id == "crouch" and bool(player.crouching)) or (id == "camera" and bool(player.third_person))
	var c: Vector2 = b.c
	var r: float = b.r
	panel.draw_circle(c, r, Color(ACCENT, 0.5) if on else TOUCH_GLASS)
	panel.draw_arc(c, r, 0, TAU, 40, ACCENT if on else TOUCH_RIM, 2.5, true)
	_icon(id, c, r)
	_label(c + Vector2(0, r * 0.52), String(b.label), 11 if r < 40 else 13, Color.WHITE)

func _icon(id: String, c: Vector2, r: float) -> void:
	var w := Color.WHITE
	var u: float = r * 0.28
	match id:
		"jump":
			panel.draw_polyline(PackedVector2Array([c + Vector2(-u, -u * 0.1), c + Vector2(0, -u * 1.1), c + Vector2(u, -u * 0.1)]), w, 4.0, true)
			panel.draw_line(c + Vector2(0, -u * 1.0), c + Vector2(0, u * 0.5), w, 4.0, true)
		"crouch":
			panel.draw_polyline(PackedVector2Array([c + Vector2(-u, -u * 0.9), c + Vector2(0, -u * 0.1), c + Vector2(u, -u * 0.9)]), w, 4.0, true)
			panel.draw_line(c + Vector2(-u, u * 0.2), c + Vector2(u, u * 0.2), w, 4.0, true)
		"sprint":
			for k in 2:
				var x: float = (k - 0.5) * u * 1.1
				panel.draw_polyline(PackedVector2Array([c + Vector2(x - u * 0.4, -u * 1.0), c + Vector2(x + u * 0.3, -u * 0.45), c + Vector2(x - u * 0.4, u * 0.1)]), w, 3.5, true)
		"camera":
			panel.draw_arc(c + Vector2(0, -u * 0.5), u * 0.9, 0, TAU, 20, w, 3.0, true)
			panel.draw_circle(c + Vector2(0, -u * 0.5), u * 0.3, w)
		"exit":
			panel.draw_line(c + Vector2(-u, -u * 1.2), c + Vector2(u, u * 0.2), w, 3.5, true)
			panel.draw_line(c + Vector2(u, -u * 1.2), c + Vector2(-u, u * 0.2), w, 3.5, true)

func _label(at: Vector2, text: String, size: int, color: Color) -> void:
	var w: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	panel.draw_string(_font, at + Vector2(-w * 0.5, size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
