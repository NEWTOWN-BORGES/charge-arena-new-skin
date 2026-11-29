extends CanvasLayer
## A loja de abilidades do Castle Siege. Abre ao nascer na base (para comprar antes de sair)
## e a qualquer momento no botão LOJA. Compra-se com a moeda da partida (10 por nível de tijolo
## inimigo partido, 100 por abate) e o que se compra vai para um dos dois lugares do kit; a
## ultimate é a do robô. As abilidades que dependem de haver robôs inimigos aparecem em baixo,
## a cinzento: chegam com os bots.
##
## Toca numa abilidade para a ver à direita; COMPRAR põe-na no lugar escolhido (toca num lugar
## do kit para o escolher). Teclado: Esc ou B fecha, 1 e 2 põem a escolhida nesse lugar.

const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")

signal closed

const SHEET := Vector2(1240, 690)
const BG := Color(0.05, 0.065, 0.12, 0.97)
const CARD := Color(0.11, 0.135, 0.22, 1.0)
const CARD_ON := Color(0.17, 0.21, 0.34, 1.0)
const MUTED := Color(0.62, 0.68, 0.8)
const ACCENT := Color("ffcf4a")
const GOOD := Color("4ade80")
const BAD := Color("ff5a5a")

var player
var is_open: bool = false
var buy_phase: bool = false      # aberta ao nascer: comprar antes de sair da base
var selected: String = ""
var target_slot: int = 0
var panel: Control

var _hits: Array = []
var _icons: Dictionary = {}
var _font: Font
var _font_title: Font
var _message := ""
var _message_color := Color.WHITE
var _message_t := 0.0
var _clock := 0.0

func setup(p_player) -> void:
	player = p_player

func _ready() -> void:
	layer = 8
	name = "Loja"
	_font = UiKit.strong_font()
	_font_title = UiKit.title_font()
	panel = Control.new()
	panel.name = "Folha"
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	panel.draw.connect(_draw_shop)
	add_child(panel)
	visible = false

func open(at_spawn: bool = false) -> void:
	is_open = true
	buy_phase = at_spawn
	visible = true
	if player != null:
		player.intent.release_all()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if selected == "" and player != null and player.kit != null:
		selected = _first_pick()
	_message = ""
	panel.queue_redraw()

func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	closed.emit()

## A primeira a mostrar: a mais barata que ainda não é tua.
func _first_pick() -> String:
	for id in SiegePowers.shop_list():
		if not player.kit.owned.has(id):
			return id
	return String(player.kit.slots[0])

# ---------------------------------------------------------------- entrada

func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			tap(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton:
		if event.device != InputEvent.DEVICE_ID_EMULATION and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			tap(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE, KEY_B, KEY_TAB:
				close()
			KEY_1:
				_equip(0)
			KEY_2:
				_equip(1)
		get_viewport().set_input_as_handled()

## Um toque (ou clique) em `p`: o que está por baixo.
func tap(p: Vector2) -> void:
	_layout_hits()
	for k in range(_hits.size() - 1, -1, -1):
		var h: Dictionary = _hits[k]
		if (h.rect as Rect2).has_point(p):
			_act(h)
			panel.queue_redraw()
			return

func _act(h: Dictionary) -> void:
	match String(h.action):
		"close":
			_ui_sound("back_001")
		"card", "slot":
			_ui_sound("select_001")
		_:
			_ui_sound("click_001")
	match String(h.action):
		"card":
			selected = String(h.id)
		"slot":
			target_slot = int(h.slot)
			if player.kit.owned.has(selected):
				_equip(target_slot)
		"buy":
			buy(selected)
		"equip":
			_equip(int(h.slot))
		"close":
			close()

## Compra a abilidade escolhida e põe-na no lugar escolhido.
func buy(id: String) -> bool:
	var kit = player.kit
	if kit.owned.has(id):
		return _equip(target_slot)
	if not SiegePowers.is_ready(id):
		_say("Chega com os bots", MUTED)
		return false
	if kit.coins < SiegePowers.price(id):
		_say("Faltam %d de moeda" % (SiegePowers.price(id) - kit.coins), BAD)
		_ui_sound("error_001")
		return false
	if kit.buy(id, target_slot):
		_say("Comprada! Está no LUGAR %d" % (target_slot + 1), GOOD)
		_ui_sound("confirmation_001")
		target_slot = 1 - target_slot
		return true
	return false

func _equip(slot: int) -> bool:
	if not player.kit.owned.has(selected) or not SiegePowers.is_ready(selected):
		return false
	if player.kit.equip(slot, selected):
		_say("No LUGAR %d" % (slot + 1), GOOD)
		target_slot = slot
		return true
	return false

func _say(text: String, color: Color) -> void:
	_message = text
	_message_color = color
	_message_t = 2.2

func _process(dt: float) -> void:
	if not is_open:
		return
	_clock += dt
	_message_t = maxf(_message_t - dt, 0.0)
	panel.queue_redraw()

# ---------------------------------------------------------------- arrumação

func _sheet() -> Rect2:
	var s: Vector2 = panel.size
	var size := Vector2(minf(s.x - 24.0, SHEET.x), minf(s.y - 20.0, SHEET.y))
	return Rect2((s - size) * 0.5, size)

## As zonas de toque (o desenho usa as mesmas contas).
func _layout_hits() -> void:
	_hits.clear()
	var r: Rect2 = _sheet()
	var o: Vector2 = r.position
	_hits.append({"rect": Rect2(o + Vector2(r.size.x - 70, 14), Vector2(56, 56)), "action": "close"})
	for k in 2:
		_hits.append({"rect": _slot_rect(o, k), "action": "slot", "slot": k})
	var ids: Array = SiegePowers.shop_list()
	for k in ids.size():
		_hits.append({"rect": _card_rect(o, k), "action": "card", "id": ids[k]})
	var later: Array = _later_ids()
	for k in later.size():
		_hits.append({"rect": _later_rect(o, k), "action": "card", "id": later[k]})
	var info: Rect2 = _info_rect(r)
	if selected != "" and SiegePowers.is_ready(selected):
		if player.kit.owned.has(selected):
			for k in 2:
				_hits.append({"rect": _equip_rect(info, k), "action": "equip", "slot": k})
		else:
			_hits.append({"rect": _buy_rect(info), "action": "buy"})
	_hits.append({"rect": _play_rect(r), "action": "close"})

func _later_ids() -> Array:
	var out: Array = []
	for id in SiegePowers.shop_list(true):
		if not SiegePowers.is_ready(id):
			out.append(id)
	return out

func _slot_rect(o: Vector2, k: int) -> Rect2:
	return Rect2(o + Vector2(24 + k * 214, 116), Vector2(204, 84))

func _ult_rect(o: Vector2) -> Rect2:
	return Rect2(o + Vector2(24 + 2 * 214, 116), Vector2(272, 84))

func _card_rect(o: Vector2, k: int) -> Rect2:
	var col: int = k % 5
	var row: int = k / 5
	return Rect2(o + Vector2(24 + col * 142, 240 + row * 126), Vector2(132, 116))

func _later_rect(o: Vector2, k: int) -> Rect2:
	return Rect2(o + Vector2(236 + k * 48, 622), Vector2(42, 42))

func _info_rect(r: Rect2) -> Rect2:
	return Rect2(r.position + Vector2(752, 96), Vector2(r.size.x - 752 - 24, r.size.y - 96 - 96))

func _buy_rect(info: Rect2) -> Rect2:
	return Rect2(info.position + Vector2(20, info.size.y - 82), Vector2(info.size.x - 40, 62))

func _equip_rect(info: Rect2, k: int) -> Rect2:
	var w: float = (info.size.x - 52) * 0.5
	return Rect2(info.position + Vector2(20 + k * (w + 12), info.size.y - 82), Vector2(w, 62))

func _play_rect(r: Rect2) -> Rect2:
	return Rect2(r.position + Vector2(r.size.x - 24 - 300, r.size.y - 80), Vector2(300, 60))

# ---------------------------------------------------------------- desenho

func _draw_shop() -> void:
	if not is_open or player == null or player.kit == null:
		return
	var kit = player.kit
	var s: Vector2 = panel.size
	panel.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.55))
	var r: Rect2 = _sheet()
	var o: Vector2 = r.position
	_round(r, BG, 18.0)
	_round_outline(r, Color(ACCENT, 0.5), 18.0, 2.0)
	# Cabeçalho: título, a moeda e fechar.
	_text(o + Vector2(28, 52), "LOJA DE ABILIDADES", 34, Color.WHITE, true)
	if buy_phase:
		var tag := "PREPARA-TE NA BASE"
		var tw: float = _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_round(Rect2(o + Vector2(410, 26), Vector2(tw + 24, 30)), Color(ACCENT, 0.9), 15.0)
		_text(o + Vector2(422, 47), tag, 14, Color(0.1, 0.07, 0.0))
	_text(o + Vector2(28, 80), "Compra com a moeda da partida: 10 por nível de tijolo inimigo partido, 100 por abate.", 15, MUTED)
	var chip := Rect2(o + Vector2(r.size.x - 310, 20), Vector2(222, 50))
	_round(chip, Color(0.0, 0.0, 0.0, 0.45), 25.0)
	coin_glyph(panel, chip.position + Vector2(32, 25), 1.2)
	_text(chip.position + Vector2(58, 37), _number(int(kit.coins)), 30, ACCENT, true)
	var close_c: Vector2 = o + Vector2(r.size.x - 42, 42)
	panel.draw_circle(close_c, 22.0, Color(1, 1, 1, 0.12))
	panel.draw_line(close_c + Vector2(-8, -8), close_c + Vector2(8, 8), Color.WHITE, 3.5, true)
	panel.draw_line(close_c + Vector2(8, -8), close_c + Vector2(-8, 8), Color.WHITE, 3.5, true)

	# O kit: os dois lugares e a ultimate do robô.
	_text(o + Vector2(26, 108), "O TEU KIT", 14, MUTED)
	for k in 2:
		var rect: Rect2 = _slot_rect(o, k)
		var id: String = kit.slots[k]
		var on: bool = k == target_slot
		_round(rect, CARD_ON if on else CARD, 12.0)
		_round_outline(rect, ACCENT if on else Color(1, 1, 1, 0.15), 12.0, 2.5 if on else 1.0)
		_icon(id, Rect2(rect.position + Vector2(12, 12), Vector2(60, 60)))
		_text(rect.position + Vector2(84, 30), "LUGAR %d" % (k + 1), 13, ACCENT if on else MUTED)
		_text(rect.position + Vector2(84, 56), _short(id), 18, Color.WHITE, true)
		_text(rect.position + Vector2(84, 74), "próxima compra aqui" if on else "toca para escolher", 11, MUTED)
	var ult: Rect2 = _ult_rect(o)
	_round(ult, CARD, 12.0)
	_round_outline(ult, Color(SiegePowers.color(kit.ultimate), 0.7), 12.0, 1.5)
	_icon(kit.ultimate, Rect2(ult.position + Vector2(12, 12), Vector2(60, 60)))
	_text(ult.position + Vector2(84, 30), "ULTIMATE DO ROBÔ", 13, SiegePowers.color(kit.ultimate))
	_text(ult.position + Vector2(84, 56), _name(kit.ultimate), 14, Color.WHITE, true, ult.size.x - 92)
	_text(ult.position + Vector2(84, 74), "carregada a %d%%" % int(kit.ult_progress() * 100.0), 11, MUTED)

	# As abilidades à venda.
	_text(o + Vector2(26, 232), "ABILIDADES", 14, MUTED)
	var ids: Array = SiegePowers.shop_list()
	for k in ids.size():
		_card(_card_rect(o, k), ids[k])
	_text(o + Vector2(26, 650), "CHEGAM COM OS BOTS", 13, MUTED)
	var later: Array = _later_ids()
	for k in later.size():
		var rect: Rect2 = _later_rect(o, k)
		var on: bool = later[k] == selected
		_round(rect, CARD_ON if on else Color(1, 1, 1, 0.06), 8.0)
		_icon(later[k], rect.grow(-4), Color(1, 1, 1, 0.35))

	# À direita: a escolhida, em grande.
	_info(_info_rect(r))
	var play: Rect2 = _play_rect(r)
	_round(play, ACCENT, 30.0)
	var label := "SAIR DA BASE" if buy_phase else "VOLTAR AO JOGO"
	var lw: float = _font_title.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 26).x
	_text(play.position + Vector2((play.size.x - lw) * 0.5, 40), label, 26, Color(0.1, 0.07, 0.0), true)
	if _message_t > 0.0:
		var a: float = clampf(_message_t / 0.4, 0.0, 1.0)
		_text(o + Vector2(26, r.size.y - 36), _message, 20, Color(_message_color, a), true)

func _card(rect: Rect2, id: String) -> void:
	var kit = player.kit
	var owned: bool = kit.owned.has(id)
	var on: bool = id == selected
	var slot: int = kit.slots.find(id)
	var price: int = SiegePowers.price(id)
	var afford: bool = owned or int(kit.coins) >= price
	_round(rect, CARD_ON if on else CARD, 12.0)
	_round_outline(rect, ACCENT if on else (Color(SiegePowers.color(id), 0.6) if owned else Color(1, 1, 1, 0.12)), 12.0, 2.5 if on else 1.0)
	var bump: float = 1.0 + (0.04 * sin(_clock * 6.0) if on else 0.0)
	var size: float = 58.0 * bump
	_icon(id, Rect2(rect.position + Vector2((rect.size.x - size) * 0.5, 8), Vector2(size, size)), Color.WHITE if afford else Color(1, 1, 1, 0.45))
	var short: String = _short(id)
	var sw: float = _font.get_string_size(short, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_text(rect.position + Vector2((rect.size.x - sw) * 0.5, 84), short, 14, Color.WHITE)
	var tag: String
	var col: Color
	if slot >= 0:
		tag = "NO LUGAR %d" % (slot + 1)
		col = GOOD
	elif owned:
		tag = "É TUA"
		col = GOOD
	else:
		tag = _number(price)
		col = ACCENT if afford else BAD
	var tw: float = _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	var x: float = rect.position.x + (rect.size.x - tw) * 0.5
	if slot < 0 and not owned:
		x += 9.0
		coin_glyph(panel, Vector2(x - 13, rect.position.y + 101), 0.62)
	_text(Vector2(x, rect.position.y + 106), tag, 14, col)

func _info(rect: Rect2) -> void:
	_round(rect, CARD, 14.0)
	if selected == "":
		return
	var kit = player.kit
	var info: Dictionary = SiegePowers.info(selected)
	var color: Color = SiegePowers.color(selected)
	var o: Vector2 = rect.position
	_icon(selected, Rect2(o + Vector2(20, 20), Vector2(96, 96)))
	_text(o + Vector2(132, 52), String(info.get("name", selected)), 26, Color.WHITE, true, rect.size.x - 150)
	_text(o + Vector2(132, 80), String(info.get("short", "")), 15, color)
	var ready: bool = SiegePowers.is_ready(selected)
	var details: String = "Espera %d s   ·   Mira: %s" % [int(SiegePowers.wait(selected)), SiegePowers.aim_name(selected)]
	if ready and not kit.owned.has(selected):
		details += "   ·   Preço %s" % _number(SiegePowers.price(selected))
	_text(o + Vector2(132, 104), details, 14, MUTED)
	panel.draw_multiline_string(_font, o + Vector2(20, 150), String(info.get("about", "")), HORIZONTAL_ALIGNMENT_LEFT, rect.size.x - 40, 18, 7, Color(0.92, 0.94, 1.0))
	if not ready:
		_text(o + Vector2(20, rect.size.y - 40), "Chega com os bots (precisa de robôs inimigos).", 16, MUTED)
		return
	if kit.owned.has(selected):
		for k in 2:
			var b: Rect2 = _equip_rect(rect, k)
			var here: bool = kit.slots[k] == selected
			_round(b, Color(GOOD, 0.85) if here else Color(1, 1, 1, 0.12), 26.0)
			var label := ("✓ NO LUGAR %d" if here else "PÔR NO LUGAR %d") % (k + 1)
			var lw: float = _font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
			_text(b.position + Vector2((b.size.x - lw) * 0.5, 38), label, 17, Color(0.05, 0.1, 0.05) if here else Color.WHITE, true)
	else:
		var b: Rect2 = _buy_rect(rect)
		var price: int = SiegePowers.price(selected)
		var afford: bool = int(kit.coins) >= price
		_round(b, ACCENT if afford else Color(1, 1, 1, 0.1), 30.0)
		var label: String = ("COMPRAR   %s" % _number(price)) if afford else ("FALTAM %s" % _number(price - int(kit.coins)))
		var lw: float = _font_title.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
		_text(b.position + Vector2((b.size.x - lw) * 0.5, 41), label, 24, Color(0.1, 0.07, 0.0) if afford else MUTED, true)
		_text(o + Vector2(20, b.position.y - o.y - 14), "Vai para o LUGAR %d (toca num lugar do kit para mudar)." % (target_slot + 1), 13, MUTED)

# ---------------------------------------------------------------- peças

## A moeda: um tijolo dourado do jogo, com a almofada por cima.
static func coin_glyph(c: CanvasItem, at: Vector2, k: float = 1.0) -> void:
	var body := Rect2(at + Vector2(-13, -6) * k, Vector2(26, 15) * k)
	c.draw_rect(Rect2(body.position + Vector2(0, 2) * k, body.size), Color(0.35, 0.2, 0.0, 0.6))
	c.draw_rect(body, Color("f4a92a"))
	c.draw_rect(Rect2(body.position, Vector2(body.size.x, 4 * k)), Color("ffd76a"))
	c.draw_rect(Rect2(at + Vector2(-8, -11) * k, Vector2(16, 6) * k), Color("fff1b8"))
	c.draw_rect(Rect2(at + Vector2(-8, -11) * k, Vector2(16, 6) * k), Color("b8740f"), false, 1.0)
	c.draw_rect(body, Color("b8740f"), false, 1.2)

func _icon(id: String, rect: Rect2, tint: Color = Color.WHITE) -> void:
	var tex: Texture2D = icon(id)
	if tex != null:
		panel.draw_texture_rect(tex, rect, false, tint)
	else:
		panel.draw_circle(rect.get_center(), rect.size.x * 0.4, Color(SiegePowers.color(id), tint.a))

func icon(id: String) -> Texture2D:
	if not _icons.has(id):
		var path: String = SiegePowers.icon_path(id)
		_icons[id] = load(path) if ResourceLoader.exists(path) else null
	return _icons[id]

func _short(id: String) -> String:
	return String(SiegePowers.info(id).get("short", id)).to_upper()

func _name(id: String) -> String:
	return String(SiegePowers.info(id).get("name", id))

static func _number(n: int) -> String:
	var t := str(absi(n))
	var out := ""
	while t.length() > 3:
		out = " " + t.substr(t.length() - 3) + out
		t = t.substr(0, t.length() - 3)
	return ("-" if n < 0 else "") + t + out

func _text(at: Vector2, text: String, size: int, color: Color, title: bool = false, width: float = -1.0) -> void:
	var f: Font = _font_title if title else _font
	panel.draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, width, size, color)

func _round(rect: Rect2, color: Color, radius: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	panel.draw_style_box(sb, rect)

func _round_outline(rect: Rect2, color: Color, radius: float, width: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = color
	sb.set_border_width_all(int(ceilf(width)))
	sb.set_corner_radius_all(int(radius))
	sb.anti_aliasing = true
	panel.draw_style_box(sb, rect)

## Um clique do menu (Interface Sounds do Kenney, CC0).
var _ui: AudioStreamPlayer
func _ui_sound(name: String) -> void:
	var path := "res://audio/sfx/kenney/%s.ogg" % name
	if not ResourceLoader.exists(path):
		return
	if _ui == null:
		_ui = AudioStreamPlayer.new()
		_ui.volume_db = -8.0
		add_child(_ui)
	_ui.stream = load(path)
	_ui.play()

