extends Button
## As teclas com um ícone. "key" é uma placa da barra de baixo (a de voltar, a do menu); "row" é uma linha de uma gaveta, com
## o ícone e o nome; "segment" é uma de duas opções lado a lado; "chevron" é a seta das bordas do ecrã, sem placa, para não
## tapar o robô nem o mapa. Todas são as placas inclinadas do UiKit: a escolhida fica mais clara, com o traço por baixo.
const UiKit = preload("res://scripts/ui/ui_kit.gd")

var look := "key"
var icon_id := "":
	set(value):
		icon_id = value
		queue_redraw()
var caption := "":
	set(value):
		caption = value
		queue_redraw()
var chosen := false:
	set(value):
		chosen = value
		dress()
		queue_redraw()

static func make(kind: String, icon_name: String = "", words: String = "") -> Button:
	var key = load("res://scripts/ui/map_key.gd").new()
	key.look = kind
	key.icon_id = icon_name
	key.caption = words
	key.dress()
	return key

func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	icon_filter(self)

func dress() -> void:
	match look:
		"chevron":
			custom_minimum_size = Vector2(60, 120)
			for state in ["normal", "hover", "pressed", "disabled", "focus"]:
				add_theme_stylebox_override(state, StyleBoxEmpty.new())
		"row":
			custom_minimum_size = Vector2(252, 68)
			UiKit.paint_key(self, "toggle" if chosen else "secondary")
		"segment":
			custom_minimum_size = Vector2(120, UiKit.DOCK)
			UiKit.paint_key(self, "toggle" if chosen else "secondary")
		_:
			custom_minimum_size = UiKit.BACK
			UiKit.paint_key(self, "toggle" if chosen else "secondary")

func _ready() -> void:
	button_down.connect(queue_redraw)
	button_up.connect(queue_redraw)

func _draw() -> void:
	var down := button_pressed or get_draw_mode() == DRAW_PRESSED or get_draw_mode() == DRAW_HOVER_PRESSED
	var ink := Color(UiKit.WHITE, 0.4) if disabled else UiKit.WHITE
	match look:
		"chevron":
			var c := size * 0.5
			glyph(c + Vector2(0, 2), icon_id, Color(0, 0, 0, 0.4), 1.35)
			glyph(c, icon_id, UiKit.SUN if down else Color(UiKit.WHITE, 0.9), 1.35)
		"row":
			glyph(Vector2(42, size.y * 0.5), icon_id, UiKit.SUN if chosen else ink, 0.86)
			var words := tr(caption)
			var font := UiKit.label_font()
			var big := 23
			while big > 15 and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > size.x - 96.0:
				big -= 1
			draw_string(font, Vector2(74, size.y * 0.5 + big * 0.34), words, HORIZONTAL_ALIGNMENT_LEFT, -1, big, ink)
		"segment":
			var words := tr(caption)
			var font := UiKit.key_font()
			var big := 22
			while big > 13 and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > size.x - 30.0:
				big -= 1
			draw_string(font, Vector2(0, size.y * 0.5 + big * 0.40), words, HORIZONTAL_ALIGNMENT_CENTER, size.x, big, ink if chosen else UiKit.MUTED)
		_:
			glyph(size * 0.5, icon_id, ink)

## Os ícones do jogo, todos da mesma família: uma folha branca de quadrados de 128 (art/ui/icones, do conjunto Phosphor,
## licença MIT; as espadas do PvP são nossas).
const SHEET := preload("res://art/ui/icones/icones.png")
const ORDER := ["voltar", "direita", "menu", "pausa", "loja", "caderneta", "capitulos", "grelha", "movimentos", "oficina", "info", "cadeado",
	"sol", "lua", "fechar", "quick", "ranked", "pvp", "marathon", "bosses", "wifi", "ai", "online", "visto"]

func glyph(c: Vector2, id: String, ink: Color, k: float = 1.0) -> void:
	draw_glyph(self, c, id, ink, k)

## Desenha um ícone com o centro em c, na cor `ink`: 34 de lado, vezes k. (Quem desenha pede os mipmaps: icon_filter.)
static func draw_glyph(on: CanvasItem, c: Vector2, id: String, ink: Color, k: float = 1.0) -> void:
	var cell: int = ORDER.find("voltar" if id == "esquerda" else id)
	if cell < 0:
		return
	var side := 34.0 * k
	on.draw_texture_rect_region(SHEET, Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side)), Rect2(cell % 6 * 128, cell / 6 * 128, 128, 128), ink)

# Os símbolos dos poderes (game-icons.net, CC BY 3.0: art/ui/icones/LICENSE-game-icons.txt), brancos, 6 por linha.
const POWER_SHEET := preload("res://art/ui/icones/poderes.png")
const POWER_CELL := 160
const POWER_ORDER := ["blast", "rapid", "air", "ghost", "laser", "rebuild", "mirror", "walls", "stun", "weld", "thorns", "freeze",
	"magnet", "pierce", "sniper", "cluster", "drain", "ricochet", "emp", "mortar", "dome", "slow", "sponge", "immune",
	"sun_ray", "sun_beam", "meteors", "thunder", "singularity", "sentries", "bloom", "plunder", "surge", "volley", "plating", "b_forge"]
# As ultimates simples levam o símbolo do poder de que são feitas.
const POWER_LIKE := {"b_charge": "blast", "b_quick": "rapid", "b_fan": "air", "b_salvo": "volley", "b_hail": "meteors",
	"b_spark": "thunder", "b_patch": "weld", "b_bar": "walls", "b_push": "stun", "b_slow": "freeze", "b_aim": "sniper", "b_drill": "pierce"}

static func power_cell(id: String) -> int:
	return POWER_ORDER.find(String(POWER_LIKE.get(id, id)))

## Desenha o símbolo de um poder com o centro em c, na cor `ink` e com `side` de lado.
static func draw_power(on: CanvasItem, c: Vector2, id: String, ink: Color, side: float) -> void:
	var cell := power_cell(id)
	if cell >= 0:
		on.draw_texture_rect_region(POWER_SHEET, Rect2(c - Vector2(side, side) * 0.5, Vector2(side, side)),
			Rect2(cell % 6 * POWER_CELL, cell / 6 * POWER_CELL, POWER_CELL, POWER_CELL), ink)

## Reduzido, um ícone só fica limpo com os mipmaps da folha.
static func icon_filter(on: CanvasItem) -> void:
	on.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
