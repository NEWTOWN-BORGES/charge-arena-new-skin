extends Control
## Uma folha da BD de cada vez, já montada (o desenho e os balões na mesma imagem), à largura do
## ecrã. Um toque na folha traz a seguinte e arrastar desliza-a; em baixo, ANTERIOR, VOLTAR e
## SEGUINTE. Um capítulo que falta é um cartão com aviso.
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const PAPER := Color("0c1629")
const TURN_SECONDS := 0.22
# O segundo toque de quem saltou o título ou uma fala não vira a primeira folha antes de se ver.
const SETTLE_SECONDS := 0.5

signal turned(step: int)
signal left

var page := {}
var first := true
var last := true
var place: Label
var scroll: ScrollContainer
var sheet: Control
var paper: TextureRect
var card: VBoxContainer
var card_title: Label
var card_state: Label
var card_note: Label
var strip: Control
var previous: Button
var back: Button
var next: Button
var pressed_at := Vector2.INF
var arriving := 0.0
var settling := 0.0
var side := 1.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	add_child(scroll)
	sheet = Control.new()
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scroll.add_child(sheet)
	paper = TextureRect.new()
	paper.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	paper.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.add_child(paper)
	card = VBoxContainer.new()
	card.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_theme_constant_override("separation", 14)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(card)
	card_title = words(46, UiKit.WHITE, UiKit.title_font(), card)
	card_state = words(24, UiKit.SUN, UiKit.title_font(), card)
	card_note = words(20, UiKit.MUTED, UiKit.body_font(), card)
	for line in [card_title, card_state, card_note]:
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	strip = Control.new()
	# Entre os botões não se vira a folha sem querer.
	strip.mouse_filter = Control.MOUSE_FILTER_STOP
	strip.draw.connect(func(): strip.draw_style_box(UiKit.flat(Color(UiKit.NIGHT, 0.94), Color.TRANSPARENT, 24), Rect2(Vector2.ZERO, strip.size)))
	add_child(strip)
	place = words(15, UiKit.MINT, UiKit.strong_font(), strip)
	previous = key("ANTERIOR", "secondary", func(): turned.emit(-1))
	back = key("VOLTAR", "secondary", func(): left.emit())
	next = key("SEGUINTE", "primary", func(): turned.emit(1))

func words(px: int, colour: Color, font: Font, parent: Node) -> Label:
	var line = Label.new()
	line.add_theme_font_override("font", font)
	line.add_theme_font_size_override("font_size", px)
	line.add_theme_color_override("font_color", colour)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)
	return line

func key(text: String, kind: String, pressed: Callable) -> Button:
	var button = Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 17)
	UiKit.paint_key(button, kind)
	button.pressed.connect(pressed)
	strip.add_child(button)
	return button

func open(new_page: Dictionary, is_first: bool, is_last: bool, forward: bool) -> void:
	page = new_page
	first = is_first
	last = is_last
	place.text = page.head + ("  ·  " + page.count if page.has("count") else "")
	paper.texture = picture(page.get("file", ""))
	scroll.visible = paper.texture != null
	card.visible = not scroll.visible
	if card.visible:
		card_title.text = page.get("title", page.get("id", ""))
		card_state.text = page.get("missing", tr("Esta página não abriu."))
		card_note.text = page.get("note", "")
	previous.disabled = first
	next.disabled = last
	scroll.scroll_vertical = 0
	pressed_at = Vector2.INF
	# A folha nova entra do lado para onde se vai.
	arriving = 0.0 if visible else TURN_SECONDS
	settling = 0.0 if visible else SETTLE_SECONDS
	side = 1.0 if forward else -1.0
	show()

## Larga a imagem (uma folha aberta ocupa 13 MB).
func clear() -> void:
	paper.texture = null
	hide()

## As folhas leem-se do próprio ficheiro: em docs/ não há recursos importados.
static func picture(path: String) -> Texture2D:
	var image := Image.new()
	if path == "" or not FileAccess.file_exists(path) or image.load_webp_from_buffer(FileAccess.get_file_as_bytes(path)) != OK:
		return null
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

func _process(delta: float) -> void:
	arriving = minf(TURN_SECONDS, arriving + delta)
	settling = maxf(0.0, settling - delta)

## Um toque (sem arrastar) traz a folha seguinte; na última, volta-se à lista.
func _gui_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	accept_event()
	if event.pressed:
		pressed_at = event.position if settling == 0.0 else Vector2.INF
		return
	var tapped: bool = pressed_at.distance_to(event.position) < 10.0
	pressed_at = Vector2.INF
	if tapped and last:
		left.emit()
	elif tapped:
		turned.emit(1)

func arrange(safe_bottom: float) -> void:
	var away := pow(1.0 - arriving / TURN_SECONDS, 3.0) * size.x * side
	# À largura do ecrã; num monitor deitado, a coluna fica do tamanho de um telemóvel.
	var wide := size.x if size.y >= size.x else minf(size.x, 720.0)
	var foot := safe_bottom + 96.0
	scroll.position = Vector2(away, 0)
	scroll.size = size
	if paper.texture != null:
		var tall := wide * paper.texture.get_height() / paper.texture.get_width()
		# Com espaço por baixo da folha, para o fim dela subir acima dos botões.
		sheet.custom_minimum_size = Vector2(size.x, tall + foot)
		paper.position = Vector2((size.x - wide) * 0.5, 0)
		paper.size = Vector2(wide, tall)
	card.position = Vector2(40 + away, 0)
	card.size = Vector2(size.x - 80, size.y - foot)
	strip.size = Vector2(minf(size.x, 720.0) - 24.0, 84)
	strip.position = Vector2((size.x - strip.size.x) * 0.5, size.y - safe_bottom - 90.0)
	place.position = Vector2(8, 5)
	place.size = Vector2(strip.size.x - 16, 20)
	var room := (strip.size.x - 32.0) / 3.0
	for i in 3:
		var button: Button = [previous, back, next][i]
		button.position = Vector2(8.0 + i * (room + 8.0), 29)
		button.size = Vector2(room, 48)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), PAPER)
