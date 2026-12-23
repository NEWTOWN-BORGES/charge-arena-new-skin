extends Button
## Um cartão das listas da História (os capítulos, a BD): a imagem dele, inclinada como as placas do jogo, o nome pequeno e,
## à direita, a seta de abrir, o visto do que já se leu ou o cadeado do que ainda não se abre.
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const MapKey = preload("res://scripts/ui/map_key.gd")
const HIGH := 108.0
const WIDE := 178.0                   # a imagem

var info: Dictionary = {}

## info: picture e, se for só um pedaço dela, region; tag, title, note, tone; mark ("direita", "visto" ou "cadeado").
static func make(what: Dictionary) -> Button:
	var row = load("res://scripts/ui/story_row.gd").new()
	row.info = what
	# O texto está lá para quem o lê sem ver (e para os testes); quem o desenha é o cartão.
	row.text = " · ".join([String(what.get("tag", "")), String(what.get("title", ""))].filter(func(part): return part != ""))
	if String(what.get("note", "")) != "":
		row.text += "\n" + String(what.note)
	row.disabled = what.get("mark", "") == "cadeado"
	return row

func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(0, HIGH)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clip_text = true
	UiKit.paint_key(self, "secondary")
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "font_disabled_color"]:
		add_theme_color_override(state, Color.TRANSPARENT)
	MapKey.icon_filter(self)
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)

func _draw() -> void:
	var down := get_draw_mode() == DRAW_PRESSED or get_draw_mode() == DRAW_HOVER_PRESSED
	var tone: Color = info.get("tone", UiKit.SUN)
	var lean := size.y * UiKit.KEY_SKEW
	var frame := Rect2(0, 0, WIDE + lean, size.y)
	var dim := Color(0.34, 0.36, 0.42) if disabled else Color.WHITE.lerp(tone, 0.12 if down else 0.0)
	_draw_picture(frame, lean, dim)
	# O traço na cor dele separa a imagem das palavras.
	draw_colored_polygon(PackedVector2Array([Vector2(frame.end.x, 0), Vector2(frame.end.x + 6.0, 0), Vector2(frame.end.x - lean + 6.0, size.y), Vector2(frame.end.x - lean, size.y)]),
		Color(tone, 0.30 if disabled else 1.0))
	var x := frame.end.x + 22.0
	var room := size.x - x - 64.0
	var ink := Color(UiKit.WHITE, 0.45 if disabled else 1.0)
	var tag := String(info.get("tag", ""))
	var note := String(info.get("note", ""))
	var y := size.y * 0.5 + 9.0 - (0.0 if (tag == "") == (note == "") else 9.0 if tag == "" else -9.0)
	if tag != "":
		draw_string(UiKit.label_font(), Vector2(x, y - 27.0), tag, HORIZONTAL_ALIGNMENT_LEFT, room, 18, Color(tone, 0.55 if disabled else 1.0))
	var big := 25
	var title := String(info.get("title", ""))
	while big > 15 and UiKit.key_font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > room:
		big -= 1
	draw_string(UiKit.key_font(), Vector2(x - 3.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, room, big, ink)
	if note != "":
		draw_string(UiKit.strong_font(), Vector2(x - 7.0, y + 24.0), note, HORIZONTAL_ALIGNMENT_LEFT, room, 16, Color(UiKit.MUTED, 0.7 if disabled else 1.0))
	MapKey.draw_glyph(self, Vector2(size.x - 40.0, size.y * 0.5), String(info.get("mark", "direita")), Color(UiKit.WHITE, 0.5) if disabled else UiKit.SUN, 0.92)

func _draw_picture(frame: Rect2, lean: float, tint: Color) -> void:
	var points := UiKit.slab_points(frame, lean)
	var picture: Texture2D = info.get("picture")
	if picture == null:
		draw_colored_polygon(points, UiKit.CARD_HI)
		return
	var region: Rect2 = info.get("region", Rect2(Vector2.ZERO, picture.get_size()))
	var fit := maxf(frame.size.x / region.size.x, frame.size.y / region.size.y)
	var from := region.position + (region.size - frame.size / fit) * 0.5
	var uvs := PackedVector2Array()
	for p in points:
		uvs.append((from + p / fit) / picture.get_size())
	draw_polygon(points, PackedColorArray([tint]), uvs, picture)
