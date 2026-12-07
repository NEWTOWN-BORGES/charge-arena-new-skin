extends CanvasLayer
## O fim do MATA-MATA: o pódio (1.º, 2.º e 3.º, com os abates), o teu lugar e as teclas JOGAR
## OUTRA VEZ e SAIR. Desenhado à mão, em unidades do ecrã com `k` = altura/720.

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Skins = preload("res://scripts/progression/skins.gd")

signal again
signal leave

var panel: Control
var order: Array = []
var kills: Dictionary = {}
var player
var _hits: Array = []
var _t := 0.0
var _tex: Dictionary = {}

func _ready() -> void:
	layer = 20
	name = "Podio"
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.draw.connect(_draw)
	panel.gui_input.connect(_on_input)
	add_child(panel)
	visible = false

func show_podium(p_order: Array, p_kills: Dictionary, p_player) -> void:
	order = p_order
	kills = p_kills
	player = p_player
	_t = 0.0
	visible = true

func _process(dt: float) -> void:
	if visible:
		_t += dt
		panel.queue_redraw()

func _on_input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if not pressed or _t < 0.8:
		return
	for h in _hits:
		if (h.rect as Rect2).has_point(event.position):
			(again if String(h.id) == "again" else leave).emit()
			return

func _portrait(skin: int) -> Texture2D:
	var path := "res://art/robots/portraits/cast_%d.png" % skin
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]

func _draw() -> void:
	var s: Vector2 = panel.size
	var k: float = s.y / 720.0
	_hits.clear()
	var a: float = clampf(_t / 0.4, 0.0, 1.0)
	panel.draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.03, 0.07, 0.82 * a))
	var title: Font = UiKit.title_font()
	var font: Font = UiKit.strong_font()
	var place: int = order.find(player) + 1
	_center(Vector2(s.x * 0.5, 86 * k), "VENCESTE!" if place == 1 else "ACABOU O TEMPO", int(46 * k), Color(1, 1, 1, a), title)
	# No MODO ESPECTADOR não há "tu": diz quem ganhou.
	var line: String = "Ficaste em %dº lugar com %d abates" % [place, int(kills.get(player, 0))]
	if player == null and not order.is_empty():
		var top = order[0]
		line = "MODO ESPECTADOR · ganhou %s com %d abates" % [String(Skins.CATALOG[int(top.skin)].name), int(kills.get(top, 0))]
	_center(Vector2(s.x * 0.5, 120 * k), line, int(18 * k), Color(UiKit.SUN, a), font)
	# O pódio: o 2.º à esquerda, o 1.º ao meio (mais alto), o 3.º à direita.
	var slots := [[1, -260.0, 150.0], [0, 0.0, 210.0], [2, 260.0, 110.0]]
	for sl in slots:
		var i: int = sl[0]
		if i >= order.size():
			continue
		var r = order[i]
		var cx: float = s.x * 0.5 + float(sl[1]) * k
		var h: float = float(sl[2]) * k
		var base := Rect2(Vector2(cx - 110 * k, s.y - 150 * k - h), Vector2(220 * k, h))
		var col: Color = [UiKit.SUN, Color("c0c7d2"), Color("d08a4e")][i]
		UiKit.flat(Color(col, 0.9 * a), Color.TRANSPARENT, int(16 * k)).draw(panel.get_canvas_item(), base)
		_center(base.get_center() + Vector2(0, 16 * k), "%dº" % (i + 1), int(48 * k), Color(UiKit.INK, a), title)
		var pic: Texture2D = _portrait(int(r.skin))
		if pic != null:
			panel.draw_texture_rect(pic, Rect2(Vector2(cx - 80 * k, base.position.y - 168 * k), Vector2(160, 160) * k), false, Color(1, 1, 1, a))
		var who: String = "TU" if r == player else String(Skins.CATALOG[int(r.skin)].name)
		_center(Vector2(cx, base.position.y - 176 * k), "%s · %d" % [who, int(kills.get(r, 0))], int(20 * k), Color(UiKit.CYAN if r == player else Color.WHITE, a), title)
	# As teclas.
	var again_r := Rect2(Vector2(s.x * 0.5 - 330 * k, s.y - 110 * k), Vector2(320, 76) * k)
	var leave_r := Rect2(Vector2(s.x * 0.5 + 10 * k, s.y - 110 * k), Vector2(320, 76) * k)
	UiKit.flat(UiKit.SUN, Color.TRANSPARENT, int(18 * k)).draw(panel.get_canvas_item(), again_r)
	_center(again_r.get_center() + Vector2(0, 10 * k), "JOGAR OUTRA VEZ", int(26 * k), UiKit.INK, title)
	UiKit.flat(Color(0.08, 0.1, 0.18, 0.97), Color(1, 1, 1, 0.8), int(18 * k)).draw(panel.get_canvas_item(), leave_r)
	_center(leave_r.get_center() + Vector2(0, 10 * k), "SAIR", int(26 * k), Color.WHITE, title)
	_hits.append({"rect": again_r, "id": "again"})
	_hits.append({"rect": leave_r, "id": "leave"})

func _center(at: Vector2, text: String, size: int, color: Color, font: Font) -> void:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	panel.draw_string(font, Vector2(at.x - w * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
