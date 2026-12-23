extends Button
## Os botões por cima do mapa e do hangar: todos da mesma família, em vidro escuro, sem os blocos dos
## menus. "round" é um círculo com um ícone (e a legenda por baixo; aceso, o ícone fica dourado);
## "segment" é uma metade de um seletor de duas opções (a escolhida fica dourada); "arrow" é a seta
## das bordas do ecrã e "chevron" a mesma seta sem disco, para não tapar o robô.
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const GLASS := Color("0d1426")

var look := "round"
var icon_id := ""
var caption := ""
var chosen := false:
	set(value):
		chosen = value
		queue_redraw()

static func make(kind: String, icon_name: String = "", words: String = "") -> Button:
	var key = load("res://scripts/ui/map_key.gd").new()
	key.look = kind
	key.icon_id = icon_name
	key.caption = words
	return key

func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())

func _ready() -> void:
	match look:
		"round":
			custom_minimum_size = Vector2(70, 86 if caption != "" else 64)
		"arrow":
			custom_minimum_size = Vector2(64, 92)
		"chevron":
			custom_minimum_size = Vector2(64, 110)
		"segment":
			var wide: float = UiKit.strong_font().get_string_size(tr(caption), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			custom_minimum_size = Vector2(maxf(custom_minimum_size.x, wide + (62 if icon_id != "" else 40)), maxf(custom_minimum_size.y, 46))
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)

func _draw() -> void:
	var down := button_pressed or get_draw_mode() == DRAW_PRESSED or get_draw_mode() == DRAW_HOVER_PRESSED
	match look:
		"round":
			var c := Vector2(size.x * 0.5, 32.0)
			glass_disc(c, 30.0, down or chosen)
			glyph(c, icon_id, UiKit.SUN if down or chosen else UiKit.WHITE)
			if caption != "":
				var font := UiKit.strong_font()
				var at := Vector2(0, 80)
				draw_string_outline(font, at, tr(caption), HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, 6, Color(UiKit.NIGHT, 0.9))
				draw_string(font, at, tr(caption), HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, UiKit.WHITE)
		"arrow":
			var c := size * 0.5
			glass_disc(c, 29.0, down)
			glyph(c, icon_id, UiKit.SUN)
		"chevron":
			var c := size * 0.5
			glyph(c + Vector2(0, 2), icon_id, Color(0, 0, 0, 0.35), 1.35)
			glyph(c, icon_id, UiKit.SUN if down else Color(UiKit.WHITE, 0.72), 1.35)
		"segment":
			var area := Rect2(Vector2(4, 4), size - Vector2(8, 8))
			if chosen:
				UiKit.flat(UiKit.SUN, Color.TRANSPARENT, int(area.size.y * 0.5)).draw(get_canvas_item(), area)
			elif down:
				UiKit.flat(Color(UiKit.WHITE, 0.12), Color.TRANSPARENT, int(area.size.y * 0.5)).draw(get_canvas_item(), area)
			var ink: Color = UiKit.INK if chosen else Color(UiKit.WHITE, 0.82)
			var font := UiKit.strong_font()
			var wide: float = font.get_string_size(tr(caption), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			var x := (size.x - wide - (26.0 if icon_id != "" else 0.0)) * 0.5
			if icon_id != "":
				glyph(Vector2(x + 9.0, size.y * 0.5), icon_id, ink, 0.62)
				x += 26.0
			draw_string(font, Vector2(x, size.y * 0.5 + 6.0), tr(caption), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, ink)

## O vidro: um disco escuro meio transparente, com um aro fino e uma sombra leve.
func glass_disc(c: Vector2, r: float, down: bool) -> void:
	draw_circle(c + Vector2(0, 3), r + 1.5, Color(0, 0, 0, 0.28))
	draw_circle(c, r, Color(GLASS, 0.92 if down else 0.78))
	draw_arc(c, r - 0.5, 0, TAU, 48, Color(UiKit.SUN, 0.95) if down else Color(UiKit.WHITE, 0.34), 1.6, true)

## O fundo de um seletor ou da carteira: uma pílula do mesmo vidro.
static func pill(canvas: CanvasItem, area: Rect2) -> void:
	UiKit.flat(Color(0, 0, 0, 0.26), Color.TRANSPARENT, int(area.size.y * 0.5)).draw(canvas.get_canvas_item(), Rect2(area.position + Vector2(0, 3), area.size))
	UiKit.flat(Color(GLASS, 0.78), Color(UiKit.WHITE, 0.3), int(area.size.y * 0.5)).draw(canvas.get_canvas_item(), area)

## Os ícones, a traço (num quadrado de 26 à volta de c).
func glyph(c: Vector2, id: String, ink: Color, k: float = 1.0) -> void:
	var w := 3.0 * maxf(k, 0.75)
	match id:
		"voltar", "esquerda":
			draw_polyline(PackedVector2Array([c + Vector2(5, -11) * k, c + Vector2(-6, 0) * k, c + Vector2(5, 11) * k]), ink, w + 1.0, true)
		"direita":
			draw_polyline(PackedVector2Array([c + Vector2(-5, -11) * k, c + Vector2(6, 0) * k, c + Vector2(-5, 11) * k]), ink, w + 1.0, true)
		"loja":
			# Um saco de compras.
			draw_polyline(PackedVector2Array([c + Vector2(-10, -5) * k, c + Vector2(10, -5) * k, c + Vector2(12, 12) * k, c + Vector2(-12, 12) * k, c + Vector2(-10, -5) * k]), ink, w, true)
			draw_arc(c + Vector2(0, -5) * k, 5.5 * k, PI, TAU, 14, ink, w, true)
		"caderneta":
			# Um caderno com um cromo.
			draw_polyline(PackedVector2Array([c + Vector2(-9, -12) * k, c + Vector2(10, -12) * k, c + Vector2(10, 12) * k, c + Vector2(-9, 12) * k, c + Vector2(-9, -12) * k]), ink, w, true)
			draw_line(c + Vector2(-4.5, -12) * k, c + Vector2(-4.5, 12) * k, ink, w * 0.7, true)
			draw_rect(Rect2(c + Vector2(-0.5, -6) * k, Vector2(6.5, 8) * k), ink, false, w * 0.7)
		"capitulos":
			# Uma página de BD: três quadros.
			draw_rect(Rect2(c + Vector2(-11, -12) * k, Vector2(22, 10) * k), ink, false, w * 0.85)
			draw_rect(Rect2(c + Vector2(-11, 2) * k, Vector2(9, 10) * k), ink, false, w * 0.85)
			draw_rect(Rect2(c + Vector2(2, 2) * k, Vector2(9, 10) * k), ink, false, w * 0.85)
		"modos":
			# Quatro cartões: os modos à escolha.
			for i in 4:
				UiKit.flat(ink, Color.TRANSPARENT, int(3.0 * k)).draw(get_canvas_item(), Rect2(c + Vector2(-11.0 + 12.5 * (i % 2), -11.0 + 12.5 * (i / 2)) * k, Vector2(9.5, 9.5) * k))
		"grelha":
			# A coleção: nove quadradinhos.
			for i in 9:
				UiKit.flat(ink, Color.TRANSPARENT, int(2.0 * k)).draw(get_canvas_item(), Rect2(c + Vector2(-11.0 + 8.0 * (i % 3), -11.0 + 8.0 * (i / 3)) * k, Vector2(6, 6) * k))
		"movimentos":
			# Um boneco a correr.
			draw_circle(c + Vector2(4.5, -10.5) * k, 3.4 * k, ink)
			draw_polyline(PackedVector2Array([c + Vector2(3, -5) * k, c + Vector2(-1.5, 2) * k, c + Vector2(4, 5.5) * k, c + Vector2(2.5, 12) * k]), ink, w, true)
			draw_polyline(PackedVector2Array([c + Vector2(-1.5, 2) * k, c + Vector2(-4, 8) * k, c + Vector2(-10.5, 8.5) * k]), ink, w, true)
			draw_polyline(PackedVector2Array([c + Vector2(-9, -1) * k, c + Vector2(-5, -5.5) * k, c + Vector2(3, -5) * k, c + Vector2(6.5, 0) * k, c + Vector2(11, -1) * k]), ink, w, true)
		"oficina":
			# Um pincel e uma gota de tinta.
			draw_line(c + Vector2(11, -12) * k, c + Vector2(1.5, -1.5) * k, ink, w + 0.6, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(2.6, 1.6) * k, c + Vector2(-1.6, -2.6) * k, c + Vector2(-6, 0) * k, c + Vector2(-8, 5) * k, c + Vector2(-12, 9.5) * k, c + Vector2(-5, 10) * k, c + Vector2(0.5, 7) * k]), ink)
			draw_circle(c + Vector2(8.5, 8) * k, 2.8 * k, ink)
		"info":
			draw_circle(c + Vector2(0, -9) * k, 2.4 * k, ink)
			draw_line(c + Vector2(0, -3) * k, c + Vector2(0, 10) * k, ink, w + 1.2, true)
		"mais":
			for i in 3:
				draw_circle(c + Vector2(-8.5 + 8.5 * i, 0) * k, 2.5 * k, ink)
		"historia":
			# Um balão de fala.
			draw_polyline(PackedVector2Array([c + Vector2(-11, -9) * k, c + Vector2(11, -9) * k, c + Vector2(11, 5) * k, c + Vector2(0, 5) * k, c + Vector2(-6, 11) * k, c + Vector2(-6, 5) * k, c + Vector2(-11, 5) * k, c + Vector2(-11, -9) * k]), ink, w, true)
		"sol":
			draw_circle(c, 5.5 * k, ink)
			for i in 8:
				var d := Vector2.from_angle(TAU * i / 8.0)
				draw_line(c + d * 8.5 * k, c + d * 12.0 * k, ink, w * 0.8, true)
		"lua":
			# Dois arcos que se encontram nas pontas: o de fora (raio 11) e o de dentro, que o morde.
			var moon := PackedVector2Array()
			var tip := Vector2.from_angle(1.15) * 11.0
			var bite := Vector2(6.5, 0)
			var inner := (tip - bite).length()
			var edge := (tip - bite).angle()
			for i in 17:
				moon.append(c + Vector2.from_angle(lerpf(1.15, TAU - 1.15, i / 16.0) - 0.5) * 11.0 * k)
			for i in range(1, 12):
				moon.append(c + (bite + Vector2.from_angle(lerpf(TAU - edge, edge, i / 12.0)) * inner).rotated(-0.5) * k)
			draw_colored_polygon(moon, ink)
		"fechar":
			draw_line(c + Vector2(-8, -8) * k, c + Vector2(8, 8) * k, ink, w + 0.5, true)
			draw_line(c + Vector2(8, -8) * k, c + Vector2(-8, 8) * k, ink, w + 0.5, true)
