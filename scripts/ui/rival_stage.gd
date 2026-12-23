extends Control
## A imagem do cartão de um rival: a arena dele e, à frente, ele em meio corpo, na cor dele, com a cabeça a sair por cima do
## cartão. Numa batalha da História, em cima diz qual é; em baixo, o nome, o lugar e a linha das batalhas: as que já venceste,
## esta e as que faltam. Numa arena dos MODOS, o nome dela e o de quem lá espera. As imagens chegam de outra thread
## (voltara_3d.gd): ele entra quando a dele chega.
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const MapKey = preload("res://scripts/ui/map_key.gd")
const SCENE := "res://art/story/scenes/%s.png"
const ART := "res://art/ui/cards/vs/cast_%d.png"
const BODY := 0.553                  # onde está o corpo do lutador na largura da imagem
const OVER := 58.0                   # quanto ele sai por cima do cartão
const HIGH := 316.0
const PAD := 22.0

var tone := Color.WHITE
var fighter: Texture2D
var scene: Texture2D
var tag := ""
var done := false
var number := 0
var beaten: Array = []               # de cada batalha, se já foi vencida
var retry := false
var title := ""
var place := ""
var note := ""
var enter := 1.0:                    # a entrada dele, de 0 a 1
	set(value):
		enter = value
		queue_redraw()
var _slide: Tween

func _init() -> void:
	custom_minimum_size.y = HIGH
	mouse_filter = MOUSE_FILTER_IGNORE
	MapKey.icon_filter(self)

func _ready() -> void:
	resized.connect(queue_redraw)

## Um rival novo: as imagens do anterior saem já.
func show_rival(skin: int, info: Dictionary) -> void:
	tone = Color(UiKit.ROBOT_SUNS[clampi(skin, 0, UiKit.ROBOT_SUNS.size() - 1)])
	tag = String(info.tag)
	number = int(info.get("number", 0))
	beaten = info.get("beaten", [])
	done = number >= 1 and number <= beaten.size() and bool(beaten[number - 1])
	retry = bool(info.get("retry", false))
	title = String(info.title)
	place = String(info.place)
	note = String(info.get("note", ""))
	clear_pictures()

func clear_pictures() -> void:
	fighter = null
	scene = null
	queue_redraw()

func fighter_ready(picture: Texture2D) -> void:
	fighter = picture
	if _slide != null:
		_slide.kill()
	enter = 0.0
	_slide = create_tween()
	_slide.tween_property(self, "enter", 1.0, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func scene_ready(picture: Texture2D) -> void:
	scene = picture
	queue_redraw()

func _draw() -> void:
	var w := size.x
	var h := size.y
	var dark := UiKit.PANEL
	# A arena, escurecida na cor dele: está lá atrás.
	if scene != null:
		var wide := float(scene.get_width())
		var from := scene.get_height() * 0.16
		draw_texture_rect_region(scene, Rect2(0, 0, w, h), Rect2(0, from, wide, wide * h / w), Color(0.84, 0.86, 0.90).lerp(tone, 0.10))
	else:
		draw_rect(Rect2(0, 0, w, h), dark.lerp(tone, 0.18))
	# A placa inclinada por trás dele e a sombra para o lado do nome.
	var lean := h * UiKit.KEY_SKEW * 2.0
	draw_polygon(PackedVector2Array([Vector2(w * 0.47 + lean, 0), Vector2(w, 0), Vector2(w, h), Vector2(w * 0.47 - lean, h)]),
		PackedColorArray([Color(tone, 0.78), Color(tone, 0.60), Color(tone, 0.12), Color(tone, 0.24)]))
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(w * 0.60, 0), Vector2(w * 0.60, h), Vector2(0, h)]),
		PackedColorArray([Color(dark, 0.34), Color(dark, 0.0), Color(dark, 0.0), Color(dark, 0.78)]))
	_draw_fighter(w, h)
	# Em baixo, a imagem perde-se no cartão: é aí que se lê o nome.
	var low := h * 0.52
	draw_polygon(PackedVector2Array([Vector2(0, low), Vector2(w, low), Vector2(w, h), Vector2(0, h)]),
		PackedColorArray([Color(dark, 0.0), Color(dark, 0.0), Color(dark, 0.86), Color(dark, 1.0)]))
	_draw_words(w, h)

func _draw_fighter(w: float, h: float) -> void:
	if fighter == null:
		return
	var tall := h + OVER
	var zoom := tall / float(fighter.get_height())
	var wide := fighter.get_width() * zoom
	var left := w * 0.67 - wide * BODY + (1.0 - enter) * 90.0
	# O que passaria da borda do cartão corta-se (só a cabeça sai, e por cima).
	var a := maxf(0.0, left)
	var b := minf(w, left + wide)
	if b <= a:
		return
	var from := Rect2((a - left) / zoom, 0.0, (b - a) / zoom, fighter.get_height())
	var seen := clampf(enter * 1.6, 0.0, 1.0)
	var shade := minf(w - 1.0, b)
	draw_texture_rect_region(fighter, Rect2(a - 12.0, -OVER + 8.0, shade - a, tall - 8.0), from, Color(0, 0, 0, 0.36 * seen))
	draw_texture_rect_region(fighter, Rect2(a, -OVER, b - a, tall), from, Color(1, 1, 1, seen))

func _draw_words(w: float, h: float) -> void:
	# A batalha, numa placa; vencida, com o visto; perdida há pouco, a vermelho.
	var font := UiKit.key_font()
	var wide := font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x + 40.0
	var plate := Rect2(PAD - 4.0, 18.0, wide, 36.0)
	UiKit.slab(self, plate, UiKit.DANGER if retry else UiKit.SUN, 8.0)
	draw_string(font, Vector2(plate.position.x, plate.position.y + 26.0), tag, HORIZONTAL_ALIGNMENT_CENTER, wide, 20, UiKit.WHITE if retry else UiKit.ON_SUN)
	if done:
		var seal := Rect2(plate.end.x + 1.0, plate.position.y, 46.0, 36.0)
		UiKit.slab(self, seal, Color(UiKit.NIGHT, 0.9), 8.0)
		MapKey.draw_glyph(self, seal.get_center(), "visto", UiKit.SUN, 0.72)
	# O nome, pequeno, e o lugar.
	var y := h - (34.0 if not beaten.is_empty() else 14.0)
	if note != "":
		var room := w * 0.56
		var tall := UiKit.strong_font().get_multiline_string_size(note, HORIZONTAL_ALIGNMENT_LEFT, room, 16, 3).y
		var line := UiKit.strong_font().get_height(16)
		draw_multiline_string(UiKit.strong_font(), Vector2(PAD, y - tall + line), note, HORIZONTAL_ALIGNMENT_LEFT, room, 16, 3, Color(UiKit.WHITE, 0.76))
		y -= tall + 6.0
	draw_string(UiKit.label_font(), Vector2(PAD, y), place, HORIZONTAL_ALIGNMENT_LEFT, w * 0.55, 19, tone.lerp(UiKit.WHITE, 0.35))
	var big := 30
	while big > 20 and UiKit.title_font().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > w * 0.56:
		big -= 1
	draw_string(UiKit.title_font(), Vector2(PAD, y - 25.0), title, HORIZONTAL_ALIGNMENT_LEFT, w * 0.58, big, UiKit.WHITE)
	# A linha das batalhas.
	if beaten.is_empty():
		return
	var gap := 5.0
	var long := (w - PAD * 2.0 - gap * (beaten.size() - 1)) / beaten.size()
	for i in beaten.size():
		var here := i == number - 1
		var bar := Rect2(PAD + i * (long + gap), h - (15.0 if here else 12.0), long, 9.0 if here else 5.0)
		UiKit.slab(self, bar, UiKit.WHITE if here else UiKit.SUN if beaten[i] else Color(UiKit.WHITE, 0.20), 3.0)
