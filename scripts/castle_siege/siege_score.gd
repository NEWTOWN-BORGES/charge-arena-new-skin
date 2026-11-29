extends CanvasLayer
## O placar do Castle Siege: em cima, o que resta de cada castelo (azul à esquerda, vermelho à
## direita): primeiro os tijolos; quando já não há tijolos, a vida do coração, que pisca quando
## leva dano. O relógio da partida ao meio. No fim, VITÓRIA, DERROTA ou EMPATE a meio do ecrã,
## com JOGAR OUTRA VEZ e SAIR.

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Config = preload("res://scripts/castle_siege/siege_config.gd")

signal again
signal leave

var hearts: Dictionary = {}       # equipa → SiegeCore
var my_team: int = Config.TEAM_BLUE
var winner: int = -1              # 2 = empate
var timed: bool = false
var time_left: float = -1.0
var panel: Control
var _font: Font
var _title: Font
var _shown := 0.0
var _hits: Array = []

func _ready() -> void:
	layer = 6
	name = "Placar"
	_font = UiKit.strong_font()
	_title = UiKit.title_font()
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	panel.draw.connect(_draw)
	add_child(panel)

func show_winner(team: int, by_time: bool = false) -> void:
	winner = team
	timed = by_time
	_shown = 0.0
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(dt: float) -> void:
	if winner >= 0:
		_shown += dt
	panel.queue_redraw()

func _input(event: InputEvent) -> void:
	if winner < 0 or _shown < 1.2:
		return
	var p := Vector2(-1, -1)
	if event is InputEventScreenTouch and event.pressed:
		p = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		p = event.position
	if p.x < 0.0:
		return
	for h in _hits:
		if (h.rect as Rect2).has_point(p):
			get_viewport().set_input_as_handled()
			if h.id == "again":
				again.emit()
			else:
				leave.emit()
			return

func _draw() -> void:
	var s: Vector2 = panel.size
	for team in [Config.TEAM_BLUE, Config.TEAM_RED]:
		var h = hearts.get(team)
		if h == null:
			continue
		var left: bool = team == Config.TEAM_BLUE
		var w: float = 170.0
		var r := Rect2(Vector2(s.x * 0.5 - 24.0 - w, 96.0) if left else Vector2(s.x * 0.5 + 24.0, 96.0), Vector2(w, 12.0))
		var color: Color = Config.team_color(team)
		var hurt: float = clampf(1.0 - float(h.last_hit) / 0.35, 0.0, 1.0)
		panel.draw_rect(r.grow(2.0), Color(0.03, 0.04, 0.08, 0.75))
		var walls = h.field
		var bricks: bool = walls != null and int(walls.alive_count) > 0
		var fill: float = float(walls.alive_count) / maxf(float(walls.count()), 1.0) if bricks else float(h.fraction())
		if bricks:
			color = color.darkened(0.15)
		var tag: String = "TIJOLOS %d" % int(walls.alive_count) if bricks else "CORAÇÃO"
		var tw0: float = _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		panel.draw_string(_font, Vector2(r.position.x if left else r.end.x - tw0, r.position.y - 5.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.8) if bricks else Color("ffcf4a"))
		var bar := Rect2(r.position + Vector2(0.0 if left else r.size.x * (1.0 - fill), 0.0), Vector2(r.size.x * fill, r.size.y))
		panel.draw_rect(bar, color.lerp(Color.WHITE, hurt * 0.6))
		var gem: Vector2 = r.position + Vector2(-14.0 if left else r.size.x + 14.0, r.size.y * 0.5)
		_gem(gem, 9.0 + hurt * 3.0, color if bool(h.alive) else Color(0.4, 0.4, 0.45))
		var pct := "%d%%" % int(ceil(fill * 100.0))
		var at := Vector2(r.position.x, r.end.y + 15.0) if left else Vector2(r.end.x - _font.get_string_size(pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, r.end.y + 15.0)
		panel.draw_string(_font, at, pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.85))
	if time_left >= 0.0:
		var clock := "%d:%02d" % [int(time_left) / 60, int(time_left) % 60]
		var cw: float = _font.get_string_size(clock, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		panel.draw_string(_font, Vector2(s.x * 0.5 - cw * 0.5, 108.0), clock, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("ff5a5a") if time_left < 60.0 else Color(1, 1, 1, 0.9))
	_hits.clear()
	if winner < 0:
		return
	var k: float = clampf(_shown / 0.5, 0.0, 1.0)
	panel.draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.03, 0.07, 0.62 * k))
	var won: bool = winner == my_team
	var text: String = "EMPATE" if winner == 2 else ("VITÓRIA!" if won else "DERROTA")
	var col: Color = Color(1, 1, 1) if winner == 2 else (Color("ffcf4a") if won else Color("ff5a5a"))
	var size: int = int(lerpf(40.0, 92.0, k))
	var tw: float = _title.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	panel.draw_string_outline(_title, Vector2(s.x * 0.5 - tw * 0.5, s.y * 0.42), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 10, Color(0, 0, 0, 0.8 * k))
	panel.draw_string(_title, Vector2(s.x * 0.5 - tw * 0.5, s.y * 0.42), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(col, k))
	var sub: String = "Tempo esgotado: ganha quem partiu mais" if timed else "O coração %s caiu" % ("vermelho" if winner == Config.TEAM_BLUE else "azul")
	var sw: float = _font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	panel.draw_string(_font, Vector2(s.x * 0.5 - sw * 0.5, s.y * 0.42 + 44.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.9 * k))
	if _shown < 1.2:
		return
	var bw := Vector2(250, 62)
	var again_r := Rect2(Vector2(s.x * 0.5 - bw.x - 14.0, s.y * 0.62), bw)
	var leave_r := Rect2(Vector2(s.x * 0.5 + 14.0, s.y * 0.62), bw)
	for b in [[again_r, "JOGAR OUTRA VEZ", "again", Color("ffcf4a")], [leave_r, "SAIR", "leave", Color(1, 1, 1, 0.9)]]:
		var rr: Rect2 = b[0]
		panel.draw_rect(rr, Color(0.08, 0.1, 0.18, 0.95))
		panel.draw_rect(rr, b[3], false, 3.0)
		var lw: float = _font.get_string_size(b[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		panel.draw_string(_font, Vector2(rr.get_center().x - lw * 0.5, rr.get_center().y + 7.0), b[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, b[3])
		_hits.append({"rect": rr, "id": b[2]})

## Um cristal pequeno (o símbolo do coração).
func _gem(c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array([c + Vector2(0, -r * 1.3), c + Vector2(r * 0.8, -r * 0.1), c + Vector2(0, r * 1.1), c + Vector2(-r * 0.8, -r * 0.1)])
	panel.draw_colored_polygon(pts, color)
	pts.append(pts[0])
	panel.draw_polyline(pts, Color(1, 1, 1, 0.85), 1.5, true)
