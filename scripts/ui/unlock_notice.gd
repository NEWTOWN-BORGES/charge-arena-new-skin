extends Control
## Non-modal, queued reward banners. Only the close button consumes touches.
const UiKit = preload("res://scripts/ui/ui_kit.gd")
var painter
var pending: Array = []
var current: Dictionary = {}
var remaining = 0.0
var card: Panel
var icon: Control
var heading: Label
var title: Label
var close: Button
var badge: Label
var where: Label
# What each kind of notice says, and where in the game it points you.
const KINDS = {
	"skin": ["SKIN DESBLOQUEADA", "Vê-a e veste-a no HANGAR", "NOVO!"],
	"power": ["PODER COMPRADO", "Equipa-o em PODERES", "NOVO!"],
	"afford": ["JÁ PODES COMPRAR", "Vai a PODERES", "LOJA"],
	"look": ["NOVO VISUAL", "Equipa-o na OFICINA (hangar)", "OFICINA"],
}
const CARD_HEIGHT = 104.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	theme = UiKit.theme()
	card = Panel.new()
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# A reward, so it wears the action's colour: the line along the plate's foot and a NOVO! tab.
	card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	card.draw.connect(func(): UiKit.slab(card, Rect2(Vector2.ZERO, card.size), UiKit.PANEL, 12.0, UiKit.SUN, 5))
	add_child(card)
	icon = Control.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.position = Vector2(24, 20)
	icon.size = Vector2(60, 60)
	preload("res://scripts/ui/map_key.gd").icon_filter(icon)
	icon.draw.connect(draw_item)
	card.add_child(icon)
	badge = Label.new()
	badge.text = "NOVO!"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.add_theme_font_override("font", UiKit.key_font())
	badge.add_theme_font_size_override("font_size", 14)
	badge.add_theme_color_override("font_color", UiKit.ON_SUN)
	var tab = UiKit.key_box(UiKit.SUN)
	tab.expand_margin_left = 0.0
	tab.expand_margin_right = 0.0
	tab.content_margin_top = 0
	tab.content_margin_bottom = 0
	tab.content_margin_left = 12
	tab.content_margin_right = 12
	badge.add_theme_stylebox_override("normal", tab)
	card.add_child(badge)
	heading = Label.new()
	heading.position = Vector2(94, 12)
	heading.add_theme_font_override("font", UiKit.label_font())
	heading.add_theme_font_size_override("font_size", 16)
	heading.add_theme_color_override("font_color", UiKit.MUTED)
	card.add_child(heading)
	title = Label.new()
	title.position = Vector2(94, 26)
	title.add_theme_font_override("font", UiKit.title_font())
	title.add_theme_font_size_override("font_size", 25)
	title.add_theme_color_override("font_color", UiKit.WHITE)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.add_child(title)
	where = Label.new()
	where.position = Vector2(94, 68)
	where.add_theme_font_override("font", UiKit.label_font())
	where.add_theme_font_size_override("font_size", 17)
	where.add_theme_color_override("font_color", UiKit.MUTED)
	where.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.add_child(where)
	for label in [heading, title, badge, where]: label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	close = Button.new()
	close.text = "×"
	close.tooltip_text = "Fechar notificação"
	close.flat = true
	close.size = Vector2(44, 44)
	close.add_theme_font_size_override("font_size", 26)
	close.add_theme_color_override("font_color", UiKit.MUTED)
	close.pressed.connect(dismiss)
	card.add_child(close)
	resized.connect(arrange)
	arrange()
	card.hide()
	set_process(false)

func arrange() -> void:
	var width = minf(440, maxf(260, size.x - 24))
	card.size = Vector2(width, CARD_HEIGHT)
	card.position = Vector2((size.x - width) * 0.5, painter.safe_top + 14)
	close.position = Vector2(width - 48, 20)
	title.size = Vector2(width - 148, 38)
	heading.size = Vector2(width - 148, 20)
	where.size = Vector2(width - 110, 22)
	badge.position = Vector2(width - 118, -12)

func enqueue(item: Dictionary) -> void:
	if item == current or pending.has(item): return
	pending.append(item.duplicate())
	if current.is_empty(): show_next()

func show_next() -> void:
	if pending.is_empty():
		current = {}
		card.hide()
		set_process(false)
		return
	current = pending.pop_front()
	var words: Array = KINDS.get(String(current.kind), KINDS.power)
	heading.text = tr(String(words[0]))
	title.text = tr(String(current.name))
	where.text = "›  " + tr(String(current.get("where", words[1])))
	badge.text = tr(String(words[2]))
	remaining = 4.5
	arrange()
	icon.queue_redraw()
	card.show()
	set_process(true)
	# Heard as well as seen: the HUD plays the notification chime.
	if painter.has_signal("notice_shown"):
		painter.notice_shown.emit(String(current.kind))

func dismiss() -> void:
	show_next()

func _process(dt: float) -> void:
	remaining -= dt
	# A short fade with a small drop into place; it never slides across other controls.
	var shown = minf(clampf((4.5 - remaining) / 0.18, 0, 1), clampf(remaining / 0.2, 0, 1))
	card.modulate.a = shown
	card.position.y = painter.safe_top + 14 - (1.0 - shown) * 10.0
	if remaining <= 0: show_next()

func draw_item() -> void:
	if current.is_empty(): return
	UiKit.slab(icon, Rect2(0, 0, 60, 60), UiKit.CARD_HI, 8.0)
	if current.kind == "skin":
		painter.portrait(Vector2(30, 31), UiKit.SUN, false, int(current.id), icon, false, 0.6)
	elif current.kind == "look":
		# The colour of the look itself.
		UiKit.slab(icon, Rect2(13, 16, 34, 28), Color(String(current.get("color", "ffd23f"))), 6.0)
	else:
		painter.power_icon(current.id, Vector2(30, 30), UiKit.SUN, icon, 1.0)
