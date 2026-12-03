extends CanvasLayer
## MODO ESPECTADOR: seis bots jogam 3 contra 3 e tu só vês. A câmara segue um robô de cada vez
## (PERTO, por trás; LONGE; ou DE CIMA). Em AUTO muda sozinha para onde há luta e, quando o
## robô seguido é destruído, passa para quem o destruiu. Em baixo estão os seis robôs, com a
## vida: tocar num segue-o. As setas passam ao anterior e ao seguinte.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")

const VIEWS := ["PERTO", "LONGE", "DE CIMA"]
const ACCENT := Color("ffcf4a")
const GLASS := Color(0.03, 0.04, 0.08, 0.72)
const RIM := Color(1, 1, 1, 0.55)

var game                       # o Castle Siege (castle_siege.gd)
var camera: Camera3D
var panel: Control
var target = null              # o robô seguido
var auto := true               # a câmara escolhe sozinha quem seguir
var view := 0                  # PERTO, LONGE ou DE CIMA
var _hold := 0.0               # há quanto tempo se segue este robô
var _dead_t := 0.0             # há quanto tempo o seguido está destruído
var _check_t := 0.0
var _look := Vector3.ZERO
var _collapse_time := 0.0
var _last_cast := {}
var _hits: Array = []
var _font: Font
var _font_title: Font

func setup(p_game) -> void:
	game = p_game

func _ready() -> void:
	layer = 6
	camera = Camera3D.new()
	camera.name = "CamaraEspectador"
	camera.fov = 72.0
	camera.near = 0.1
	camera.far = 320.0
	game.add_child(camera)
	camera.current = true
	_font = UiKit.strong_font()
	_font_title = UiKit.title_font()
	panel = Control.new()
	panel.name = "Espectador"
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.draw.connect(_draw_panel)
	add_child(panel)
	game.abilities.cast_done.connect(_power_used)
	game.abilities.ult_begun.connect(_power_used)
	follow(_best(), true)

func _power_used(r, id: String, _aim: Dictionary) -> void:
	var ult := SiegePowers.ULTIMATES.has(id)
	var label: String = ("ULT · " if ult else "") + String(SiegePowers.info(id).get("short", id)).to_upper()
	_last_cast[r] = {"label": label, "until": Time.get_ticks_msec() + (3200 if ult else 1800), "color": SiegePowers.color(id)}

# ---------------------------------------------------------------- quem seguir

## Segue `r` (com `cut`, a câmara salta logo para lá; sem ele, voa até lá).
func follow(r, cut: bool = false) -> void:
	if r == null or not is_instance_valid(r):
		return
	target = r
	_hold = 0.0
	_dead_t = 0.0
	if cut or camera.global_position.distance_to(r.global_position) > 40.0:
		_place(0.0, true)

## Onde há mais ação: um robô vivo perto de inimigos (quanto mais perto, mais) ou ao pé do
## castelo inimigo; o que já se segue tem um pouco de vantagem (a câmara não salta à toa).
func _score(r) -> float:
	if r == null or not is_instance_valid(r) or not bool(r.alive):
		return -100.0
	var s: float = randf() * 0.4
	var p: Vector3 = r.global_position
	for o in game.robots:
		if int(o.team) != int(r.team) and bool(o.alive):
			var d: float = p.distance_to(o.global_position)
			if d < 22.0:
				s += 1.0 + 3.0 * (1.0 - d / 22.0)
	var foe = game.castles.get(1 - int(r.team))
	if foe != null and p.distance_to(foe.center) < 28.0:
		s += 1.5
	# SOBRECARGA: quem leva a Carga, quem está perto dela e quem luta no anel de um núcleo ligado.
	var ov = game.get("overload")
	if ov != null:
		if ov.carrier == r:
			s += 6.0
		elif p.distance_to(ov.at) < 14.0:
			s += 2.0
		if int(ov.plugged) >= 0 and ov.in_ring(r, int(ov.plugged)):
			s += 3.0
	if r == target:
		s += 0.8
	return s

func _best():
	var best = null
	var top := -1000.0
	for r in game.robots:
		var s: float = _score(r)
		if s > top:
			top = s
			best = r
	return best

func _step_target(d: int) -> void:
	var list: Array = game.robots
	if list.is_empty():
		return
	var i: int = maxi(list.find(target), 0)
	auto = false
	follow(list[(i + d + list.size()) % list.size()])

func _process(dt: float) -> void:
	if game == null or game.robots.is_empty():
		return
	if auto and _collapse_time > 0.0:
		_collapse_time -= dt
		panel.queue_redraw()
		return
	_collapse_time = 0.0
	if target == null or not is_instance_valid(target):
		follow(_best(), true)
		if target == null:
			return
	if game.controls != null and game.controls.player != target:
		game.controls.player = target   # os avisos de abate (DUPLO, TRIPLO…) são do robô seguido
	_hold += dt
	_check_t -= dt
	if not bool(target.alive):
		_dead_t += dt
		if auto and _dead_t > 1.6:
			var k = target.killer
			follow(k if k != null and is_instance_valid(k) and bool(k.alive) else _best())
	else:
		_dead_t = 0.0
		var ov = game.get("overload")
		if auto and ov != null and ov.carrier != null and is_instance_valid(ov.carrier) and ov.carrier != target and _hold > 1.5:
			follow(ov.carrier)   # na SOBRECARGA, a câmara vai atrás de quem apanha a Carga
		elif auto and _hold > 7.0 and _check_t <= 0.0:
			_check_t = 1.5
			var b = _best()
			if b != target and _score(b) > _score(target) + 1.0:
				follow(b)
	_place(dt)
	panel.queue_redraw()

# ---------------------------------------------------------------- a câmara

func show_collapse(team: int, _stage: int) -> void:
	if not auto:
		return
	var field = game.castles[team]
	_look = field.center + Vector3.UP * 2.8
	camera.global_position = _look + field.front * 22.0 + Vector3(0.0, 13.0, 11.0)
	camera.look_at(_look, Vector3.UP)
	_collapse_time = 1.6

func _place(dt: float, snap: bool = false) -> void:
	var r = target
	if r == null or not is_instance_valid(r):
		return
	var p: Vector3 = r.global_position
	var yaw: float = float(r.yaw)
	var fwd := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var want: Vector3
	var look: Vector3
	match view:
		0:
			want = p + Vector3.UP * 2.4 - fwd * 4.6
			look = p + Vector3.UP * 1.3 + fwd * 6.0
		1:
			want = p + Vector3.UP * 6.5 - fwd * 10.5
			look = p + Vector3.UP * 0.8 + fwd * 5.0
		_:
			want = p + Vector3(0.0, 26.0, 15.0)
			look = p
	if view != 2:
		# Sem atravessar paredes: fica do lado de cá do que houver entre o robô e a câmara.
		var head: Vector3 = p + Vector3.UP * 1.6
		var q := PhysicsRayQueryParameters3D.create(head, want, 1)
		var skip: Array[RID] = []
		for o in game.robots:
			skip.append(o.get_rid())
		q.exclude = skip
		var hit: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			want = (hit.position as Vector3) + (head - want).normalized() * 0.35
	var k: float = 1.0 if snap else 1.0 - exp(-dt * 5.0)
	camera.global_position = camera.global_position.lerp(want, k)
	_look = look if snap else _look.lerp(look, 1.0 - exp(-dt * 7.0))
	if camera.global_position.distance_to(_look) > 0.1:
		camera.look_at(_look, Vector3.UP)

# ---------------------------------------------------------------- toques e teclas

func _input(event: InputEvent) -> void:
	var at := Vector2(-1, -1)
	if event is InputEventScreenTouch and event.pressed:
		at = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		at = event.position
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_LEFT, KEY_Q:
				_step_target(-1)
			KEY_RIGHT, KEY_E:
				_step_target(1)
			KEY_A:
				auto = not auto
			KEY_V:
				view = (view + 1) % VIEWS.size()
		return
	if at.x < 0.0:
		return
	for h in _hits:
		if (h.rect as Rect2).has_point(at):
			_act(h)
			get_viewport().set_input_as_handled()
			return

func _act(h: Dictionary) -> void:
	match String(h.id):
		"exit":
			game.leave()
		"auto":
			auto = not auto
			_hold = 99.0
		"view":
			view = (view + 1) % VIEWS.size()
		"prev":
			_step_target(-1)
		"next":
			_step_target(1)
		"robot":
			auto = false
			follow(h.arg)

# ---------------------------------------------------------------- desenho

func _draw_panel() -> void:
	_hits.clear()
	if target == null or not is_instance_valid(target):
		return
	var s: Vector2 = panel.size
	_button(Rect2(16, 16, 110, 48), "SAIR", "exit", Color.WHITE)
	_button(Rect2(s.x - 206, 16, 190, 48), "AUTO: %s" % ("SIM" if auto else "NÃO"), "auto", Color("4ade80") if auto else Color(1, 1, 1, 0.7))
	_button(Rect2(s.x - 206, 72, 190, 48), "VISTA: %s" % VIEWS[view], "view", ACCENT)
	_button(Rect2(16, s.y * 0.5 - 44, 64, 88), "◀", "prev", Color.WHITE, 30)
	_button(Rect2(s.x - 80, s.y * 0.5 - 44, 64, 88), "▶", "next", Color.WHITE, 30)
	# Quem se segue: o nome, a equipa e a vida.
	var color: Color = Config.team_color(int(target.team)).lightened(0.25)
	var name: String = _name(target)
	var y: float = 156.0       # por baixo das barras dos castelos (não tapa o robô seguido)
	_center(Vector2(s.x * 0.5, y), "MODO ESPECTADOR · %s" % ("A CÂMARA ESCOLHE" if auto else "TU ESCOLHES"), 14, Color(1, 1, 1, 0.75), _font)
	_center(Vector2(s.x * 0.5, y + 32.0), name, 30, color, _font_title, true)
	if not bool(target.alive):
		_center(Vector2(s.x * 0.5, y + 56.0), "DESTRUÍDO", 16, Color("ff5a5a"), _font)
	# Os seis robôs (azuis à esquerda, vermelhos à direita): tocar num segue-o.
	var list: Array = game.robots
	var n: int = list.size()
	if n == 0:
		return
	var gap := 8.0
	var w: float = minf(196.0, (s.x - 32.0 - gap * (n - 1) - 24.0) / n)
	var total: float = w * n + gap * (n - 1) + 24.0
	var x: float = s.x * 0.5 - total * 0.5
	var prev_team := -1
	for r in list:
		if prev_team >= 0 and int(r.team) != prev_team:
			x += 24.0
		prev_team = int(r.team)
		var rc := Rect2(x, s.y - 66.0, w, 54.0)
		_chip(rc, r)
		_hits.append({"rect": rc, "id": "robot", "arg": r})
		x += w + gap

func _chip(rc: Rect2, r) -> void:
	var team_color: Color = Config.team_color(int(r.team))
	var on: bool = r == target
	panel.draw_rect(rc, Color(team_color.darkened(0.7), 0.85))
	panel.draw_rect(rc, ACCENT if on else Color(team_color, 0.8), false, 3.0 if on else 1.5)
	var recent: Dictionary = _last_cast.get(r, {})
	if not recent.is_empty() and Time.get_ticks_msec() < int(recent.until):
		var badge := Rect2(rc.position - Vector2(0, 23), Vector2(rc.size.x, 23))
		panel.draw_rect(badge, GLASS)
		var size := 13
		while size > 9 and _font.get_string_size(recent.label, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > badge.size.x - 4.0:
			size -= 1
		_center(badge.get_center() + Vector2(0, 4), recent.label, size, Color(recent.color).lightened(0.35), _font)
	var fs: int = 15
	var name: String = _name(r)
	while fs > 10 and _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > rc.size.x - 12.0:
		fs -= 1
	_center(Vector2(rc.get_center().x, rc.position.y + 22.0), name, fs, Color.WHITE if bool(r.alive) else Color(1, 1, 1, 0.45), _font)
	var bar := Rect2(rc.position + Vector2(8, 34), Vector2(rc.size.x - 16, 8))
	panel.draw_rect(bar, Color(0, 0, 0, 0.6))
	var frac: float = clampf(float(r.health) / maxf(float(r.max_health()), 1.0), 0.0, 1.0) if bool(r.alive) else 0.0
	panel.draw_rect(Rect2(bar.position, Vector2(bar.size.x * frac, bar.size.y)), Color("4ade80") if frac > 0.35 else Color("ff5a5a"))

func _name(r) -> String:
	return String(Skins.CATALOG[clampi(int(r.skin), 0, Skins.CATALOG.size() - 1)].name).to_upper()

func _button(rc: Rect2, label: String, id: String, color: Color, size: int = 17) -> void:
	panel.draw_rect(rc, GLASS)
	panel.draw_rect(rc, Color(color, 0.8), false, 2.0)
	_center(rc.get_center() + Vector2(0, size * 0.36), label, size, color, _font)
	_hits.append({"rect": rc, "id": id})

func _center(at: Vector2, text: String, size: int, color: Color, font: Font, outline: bool = false) -> void:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := Vector2(at.x - w * 0.5, at.y)
	if outline:
		panel.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 8, Color(0, 0, 0, 0.7))
	panel.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
