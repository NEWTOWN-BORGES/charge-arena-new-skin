extends Control
## O que se vê nos dois ecrãs gigantes do estádio: os líderes de cada lado, as rondas e o que acabou de acontecer.

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const Rules = preload("res://scripts/fight/fight_rules.gd")

var game
var word := ""                         # K.O., LUTA!, o nome de uma ultimate…
var tone := Color("ffcf48")
var _faces := {}

func _face(skin: int) -> Texture2D:
	if not _faces.has(skin):
		var path := "res://art/robots/portraits/cast_%d.png" % skin
		_faces[skin] = load(path) if ResourceLoader.exists(path) else null
	return _faces[skin]

func _text(text: String, at: Vector2, px: float, color: Color, most := 0.0) -> void:
	var font := UiKit.title_font()
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x
	if most > 0.0 and wide > most:
		px *= most / wide
		wide = most
	draw_string_outline(font, at + Vector2(-wide * 0.5, px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), int(px * 0.2), Color(0.03, 0.04, 0.08))
	draw_string(font, at + Vector2(-wide * 0.5, px * 0.36), text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), color)

func _draw() -> void:
	var w := size.x
	var h := size.y
	draw_rect(Rect2(Vector2.ZERO, size), Color("0b1226"))
	if game == null or game.sides.is_empty():
		_text("TAÇA DE VOLTARA", size * 0.5, h * 0.26, Color("ffcf48"), w * 0.9)
		return
	for k in 2:
		var team: int = game.my_team if k == 0 else 1 - game.my_team
		var side := -1.0 if k == 0 else 1.0
		var ink: Color = game.tone_of(team)
		var mid := w * 0.5
		var far := 0.0 if k == 0 else w
		draw_colored_polygon(PackedVector2Array([Vector2(far, 0), Vector2(mid + side * w * 0.015 + w * 0.05, 0), Vector2(mid + side * w * 0.015 - w * 0.05, h), Vector2(far, h)]), ink.darkened(0.45))
		for n in 5:
			var x := far - side * w * (0.06 + n * 0.09)
			draw_line(Vector2(x + h * 0.1, 0), Vector2(x - h * 0.1, h), Color(ink, 0.16), w * 0.02)
		var f = game.leader(team)
		var face := _face(f.skin)
		if face != null:
			var part := face.get_size()
			var tall := h * 1.02
			draw_texture_rect_region(face, Rect2(w * (0.25 if k == 0 else 0.75) - tall * 0.5, h * 0.02, tall, tall), Rect2(0, 0, part.x, part.x))
		_text(String(Skins.CATALOG[f.skin].name), Vector2(w * (0.25 if k == 0 else 0.75), h * 0.88), h * 0.17, Color.WHITE, w * 0.42)
		for n in Rules.TO_WIN:
			draw_circle(Vector2(mid + side * w * (0.045 + n * 0.05), h * 0.10), h * 0.045, ink if n < game.sides[team].wins else Color(0.2, 0.22, 0.3))
	if word != "":
		draw_rect(Rect2(0, h * 0.34, w, h * 0.34), Color(0.03, 0.04, 0.08, 0.86))
		_text(word, size * 0.5, h * 0.34, tone, w * 0.94)
	else:
		_text("VS", Vector2(w * 0.5, h * 0.52), h * 0.34, Color("ffcf48"))
