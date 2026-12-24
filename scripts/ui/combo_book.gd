extends ScrollContainer
## O livro dos combos, na LOJA: em cima, como se fazem (o aro que se fecha no segundo botão); depois os trinta e um, cada um com
## os dois símbolos, o ritmo, o que faz e o que falta para o levar. Um toque leva as duas metades para a partida (ou abre a que
## falta comprar). Também desenha as fichas de «combina com» da folha de cada abilidade.
const Combos = preload("res://scripts/gameplay/combos.gd")
const Powers = preload("res://scripts/gameplay/powers.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const MapKey = preload("res://scripts/ui/map_key.gd")
const Mark = preload("res://scripts/ui/combo_mark.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const ROW := 118.0
const HOW := 172.0
const CHIP := Vector2(316, 104)

signal carry(ids: Array)                          # levar estas duas para a partida
signal wanted(id: String)                         # falta esta: abrir a folha dela

var hud
var rows: Array = []
var how: Control                                  # o cartão de cima, a mostrar o aro a fechar-se
var clock := 0.0

func _process(dt: float) -> void:
	if is_visible_in_tree():
		clock += dt
		how.queue_redraw()

func _init(owner) -> void:
	hud = owner
	name = "ComboBook"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	custom_minimum_size.y = 170
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	add_child(list)
	how = Control.new()
	how.custom_minimum_size.y = HOW
	how.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MapKey.icon_filter(how)
	how.draw.connect(draw_how)
	list.add_child(how)
	for entry in Combos.LIST:
		var row := bare_button()
		row.custom_minimum_size.y = ROW
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		list.add_child(row)
		var face: Control = row.get_child(0)
		face.draw.connect(func(): draw_row(face, entry))
		row.pressed.connect(func(): pick(entry))
		rows.append(row)

static func bare_button() -> Button:
	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var face := Control.new()
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MapKey.icon_filter(face)
	button.add_child(face)
	return button

func refresh() -> void:
	for row in rows:
		row.get_child(0).queue_redraw()

## As três coisas com que se entra na partida: as duas da mochila e a ultimate do robô escolhido.
static func carried(shop, ultimate: String) -> Array:
	return ([] if shop == null else shop.kit.slice(0, Powers.KIT_SIZE)) + ([ultimate] if ultimate != "" else [])

## O que falta para este combo: as abilidades por comprar, e a ultimate se for de outro robô.
static func missing(entry: Dictionary, shop, ultimate: String) -> Dictionary:
	var buy: Array = []
	var robot := -1
	for id in entry.of:
		if Powers.is_ultimate(id):
			if id != ultimate:
				robot = owner_of(id)
		elif shop == null or not shop.is_owned(id):
			buy.append(id)
	return {"buy": buy, "robot": robot}

static func owner_of(ultimate: String) -> int:
	for index in Skins.CATALOG.size():
		if String(Skins.CATALOG[index].get("ultimate", "")) == ultimate:
			return index
	return -1

func pick(entry: Dictionary) -> void:
	var need := missing(entry, hud.power_shop, hud.own_ultimate())
	if not need.buy.is_empty():
		wanted.emit(String(need.buy[0]))
		return
	carry.emit(entry.of.filter(func(id): return not Powers.is_ultimate(id)))

# ------------------------------------------------------------------ desenho
## Um texto partido em linhas que cabem em `wide`, no máximo `most`.
static func write(on: CanvasItem, font: Font, at: Vector2, words: String, wide: float, size: int, color: Color, most: int = 2) -> void:
	on.draw_multiline_string(font, at, words, HORIZONTAL_ALIGNMENT_LEFT, wide, size, most, color)

func draw_how() -> void:
	# Um ensaio em ponto pequeno: a primeira toca-se, o aro fecha-se na segunda, e no momento certo ela acende-se.
	var s: Vector2 = how.size
	UiKit.slab(how, Rect2(Vector2(3, 0), s - Vector2(6, 0)), UiKit.CARD, 16.0)
	var turn := 1.6
	var t := fmod(clock, turn * 2.0)
	var pressed: bool = t < 0.18
	var beat := t / turn
	var made: bool = t > turn and t < turn + 0.55
	var a := Vector2(74, s.y * 0.5)
	var b := Vector2(196, s.y * 0.5)
	var side := 66.0
	var first := Rect2(a - Vector2.ONE * side * 0.5, Vector2.ONE * side).grow(-3.0 if pressed else 0.0)
	var second := Rect2(b - Vector2.ONE * side * 0.5, Vector2.ONE * side).grow(4.0 * (1.0 - (t - turn) / 0.55) if made else 0.0)
	UiKit.slab(how, first, UiKit.SUN_LIP if pressed else UiKit.SUN, first.size.y * UiKit.KEY_SKEW)
	MapKey.draw_power(how, a, "ghost", UiKit.ON_SUN, side * 0.66)
	UiKit.slab(how, second, UiKit.WHITE if made else UiKit.SUN, second.size.y * UiKit.KEY_SKEW)
	MapKey.draw_power(how, b, "rapid", UiKit.INK if made else UiKit.ON_SUN, side * 0.66)
	if beat <= 1.0:
		var edge := second.grow(4.0 + 44.0 * (1.0 - beat))
		var points := UiKit.slab_points(edge, edge.size.y * UiKit.KEY_SKEW)
		points.append(points[0])
		how.draw_polyline(points, Color(UiKit.WHITE, 0.35 + 0.65 * beat), 3.0 + 2.0 * beat, true)
	elif made:
		var font := UiKit.key_font()
		var up := (t - turn) / 0.55
		how.draw_string(font, Vector2(b.x - 60.0, b.y - side * 0.62 - 10.0 * up), how.tr("PERFEITO"), HORIZONTAL_ALIGNMENT_CENTER, 120.0, 19, Color(UiKit.SUN_INK, 1.0 - up * up))
	var left := 272.0
	var wide := s.x - left - 24.0
	var title := UiKit.title_font()
	var words := how.tr("COMBO É NO TEMPO CERTO")
	how.draw_string(title, Vector2(left, 42), words, HORIZONTAL_ALIGNMENT_LEFT, -1, Mark.fitted(title, words, wide, 25, 14), UiKit.WHITE)
	write(how, UiKit.body_font(), Vector2(left, 66), how.tr("Usa a primeira. No botão da segunda fecha-se um aro: carrega quando ele lhe tocar. No ponto é PERFEITO, e as duas voltam mais depressa. A cada acerto, o aro fecha-se mais rápido. Encadeia a terceira e sai o COMBO X3."), wide, 15, Color(UiKit.WHITE, 0.82), 6)

static func star(on: CanvasItem, at: Vector2, r: float, color: Color) -> void:
	var points := PackedVector2Array()
	for k in 10:
		var reach := r if k % 2 == 0 else r * 0.44
		points.append(at + Vector2(sin(k * TAU / 10.0), -cos(k * TAU / 10.0)) * reach)
	on.draw_colored_polygon(points, color)

func draw_row(face: Control, entry: Dictionary) -> void:
	var s: Vector2 = face.size
	if s.x < 10.0:
		return
	var ultimate: String = hud.own_ultimate()
	var need := missing(entry, hud.power_shop, ultimate)
	var kit := carried(hud.power_shop, ultimate)
	var held: bool = kit.has(entry.of[0]) and kit.has(entry.of[1])
	var able: bool = need.buy.is_empty() and need.robot < 0
	var done: bool = hud.power_shop != null and hud.power_shop.combos_done.has(entry.id)
	var down: bool = (face.get_parent() as Button).button_pressed
	var plate := Rect2(Vector2(3, 0), s - Vector2(6, 0)).grow(-2.0 if down else 0.0)
	UiKit.slab(face, plate, UiKit.CARD_HI if held else UiKit.CARD, 16.0, UiKit.SUN if held else Color.TRANSPARENT, 5)
	var middle := s.y * 0.5
	Mark.emblem(face, Vector2(66, middle), 72.0, entry.of[0], 1.0 if able else 0.55)
	Mark.emblem(face, Vector2(146, middle), 72.0, entry.of[1], 1.0 if able else 0.55)
	var left := 204.0
	var tail := 116.0
	var wide := s.x - left - tail - 14.0
	var words := face.tr(String(entry.name))
	var title := UiKit.title_font()
	var big := Mark.fitted(title, words, wide - (28.0 if done else 0.0), 25, 15)
	face.draw_string(title, Vector2(left, 42), words, HORIZONTAL_ALIGNMENT_LEFT, -1, big, UiKit.SUN if held else UiKit.WHITE)
	if done:
		# Já o fizeste numa partida; com estrela, se foi no ponto.
		var after := Vector2(left + title.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x + 18.0, 33)
		if hud.power_shop.combos_perfect.has(entry.id):
			star(face, after, 11.0, UiKit.SUN_INK)
		else:
			MapKey.draw_glyph(face, after, "visto", UiKit.SUN_INK, 0.62)
	# O ritmo do aro: um, dois ou três riscos.
	for n in 3:
		UiKit.slab(face, Rect2(left + n * 20.0, s.y - 19.0, 17.0, 6.0), UiKit.SUN if n < int(entry.pace) else Color(UiKit.WHITE, 0.16), 3.0)
	write(face, UiKit.body_font(), Vector2(left, 63), face.tr(String(entry.about)), wide, 15, Color(UiKit.WHITE, 0.80), 2)
	# À direita, o que falta: nada (um toque e levas os dois), os tijolos, ou o robô a quem a ultimate pertence.
	var key := Rect2(s.x - tail - 6.0, middle - 24.0, tail - 14.0, 48.0)
	var small := UiKit.key_font()
	if held:
		draw_key_words(face, key, small, face.tr("NO KIT"), UiKit.SUN)
	elif able:
		UiKit.slab(face, key, UiKit.SUN, key.size.y * UiKit.KEY_SKEW)
		draw_key_words(face, key, small, face.tr("LEVAR"), UiKit.ON_SUN)
	elif not need.buy.is_empty():
		var price := 0
		for id in need.buy:
			price += int(Powers.entry(id).price)
		var rich: bool = hud.power_shop != null and hud.power_shop.bricks >= price
		var run := small.get_string_size(str(price), HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		var from := key.get_center().x - (run + 28.0) * 0.5
		UiKit.slab(face, Rect2(from, middle - 6.0, 21, 12), UiKit.SUN if rich else Color(UiKit.MUTED, 0.6), 3.0)
		face.draw_string(small, Vector2(from + 28.0, middle + 7.0), str(price), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, UiKit.WHITE if rich else UiKit.MUTED)
	else:
		var picture: Texture2D = hud.robot_portrait(need.robot, false)
		if picture != null:
			face.draw_texture_rect(picture, Rect2(key.get_center() - Vector2(34, 44), Vector2(68, 68)), false)
		var who := face.tr(String(Skins.CATALOG[need.robot].name))
		var label := UiKit.label_font()
		var letters := Mark.fitted(label, who, tail, 15, 10)
		face.draw_string(label, Vector2(key.get_center().x - tail * 0.5, middle + 42.0), who, HORIZONTAL_ALIGNMENT_CENTER, tail, letters, UiKit.MUTED)

static func draw_key_words(on: CanvasItem, key: Rect2, font: Font, words: String, ink: Color) -> void:
	var letters := Mark.fitted(font, words, key.size.x - 18.0, 19, 11)
	on.draw_string(font, Vector2(key.position.x, key.get_center().y + letters * 0.36), words, HORIZONTAL_ALIGNMENT_CENTER, key.size.x, letters, ink)

## Uma ficha de «combina com»: a outra metade, o nome do combo e o que ele faz.
func draw_chip(face: Control, entry: Dictionary, id: String) -> void:
	var s: Vector2 = face.size
	var other := Combos.partner(entry, id)
	var ultimate: String = hud.own_ultimate()
	var held: bool = carried(hud.power_shop, ultimate).has(other)
	var down: bool = (face.get_parent() as Button).button_pressed
	UiKit.slab(face, Rect2(Vector2(2, 0), s - Vector2(4, 0)).grow(-2.0 if down else 0.0), UiKit.CARD_HI if held else UiKit.CARD, 14.0, UiKit.SUN if held else Color.TRANSPARENT, 4)
	Mark.emblem(face, Vector2(50, s.y * 0.46), 58.0, other)
	var label := UiKit.label_font()
	var short := face.tr(String(Powers.entry(other).get("short", "")))
	face.draw_string(label, Vector2(8, s.y - 8.0), short, HORIZONTAL_ALIGNMENT_CENTER, 84.0, Mark.fitted(label, short, 84.0, 14, 9), Color(UiKit.WHITE, 0.75))
	var title := UiKit.title_font()
	var words := face.tr(String(entry.name))
	face.draw_string(title, Vector2(98, 30), words, HORIZONTAL_ALIGNMENT_LEFT, -1, Mark.fitted(title, words, s.x - 116.0, 20, 12), UiKit.SUN if held else UiKit.WHITE)
	write(face, UiKit.body_font(), Vector2(98, 51), face.tr(String(entry.about)), s.x - 114.0, 14, Color(UiKit.WHITE, 0.78), 3)
