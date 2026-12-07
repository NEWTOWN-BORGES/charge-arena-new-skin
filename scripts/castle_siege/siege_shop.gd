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
const SiegeArsenal = preload("res://scripts/castle_siege/siege_arsenal.gd")
const TABS := [["abilities", "ABILIDADES"], ["weapons", "ARMAS"], ["gear", "EQUIPAMENTO"]]

var player
var catalog: Array = []          # as abilidades desta loja (o MATA-MATA põe as suas); vazio: as do Castle Siege
var is_open: bool = false
var buy_phase: bool = false      # aberta ao nascer: comprar antes de sair da base
var selected: String = ""
var target_slot: int = 0
var tab: String = "abilities"     # o separador: abilidades, armas ou equipamento
var panel: Control

var _hits: Array = []
var _icons: Dictionary = {}
var _font: Font
var _font_title: Font
var _message := ""
var _message_color := Color.WHITE
# A folha cresce por igual num ecrã largo de telemóvel (num de 1600×720, cerca de 1,25): desenha-se
# nas medidas de sempre e passa para o ecrã com esta escala e este canto.
var _u := 1.0
var _origin := Vector2.ZERO
var _cols := 7                   # as cartas por fila (num ecrã largo, 20:9, cabem 9 mais estreitas: menos
var _pitch := 102.0              # filas, e a folha fica maior); o passo de uma carta à seguinte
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
	for id in _abilities():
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
	p = (p - _origin) / _u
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
		"tab":
			tab = String(h.id)
			selected = _tab_first()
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

## O primeiro a mostrar num separador: a arma na mão, o equipamento que se tem, ou a abilidade.
func _tab_first() -> String:
	match tab:
		"weapons":
			return String(player.kit.weapon)
		"gear":
			return String(player.kit.gear)
	return _first_pick()

func _tab_ids() -> Array:
	match tab:
		"weapons":
			return SiegeArsenal.WEAPON_ORDER
		"gear":
			return SiegeArsenal.GEAR_ORDER
	return _abilities()

## As abilidades à venda: as desta loja (o MATA-MATA) ou as do Castle Siege.
func _abilities() -> Array:
	return catalog if not catalog.is_empty() else SiegePowers.shop_list()

## Compra a arma ou o equipamento escolhido (ou pega na arma, ou mais uma carga).
func _buy_arsenal(id: String) -> bool:
	var kit = player.kit
	if tab == "weapons":
		if kit.weapons.has(id):
			if kit.equip_weapon(id):
				_say("Na mão: %s" % String(SiegeArsenal.weapon(id).name), GOOD)
				return true
			return false
		var cost: int = int(SiegeArsenal.weapon(id).price)
		if kit.coins < cost:
			_say("Faltam %d de moeda" % (cost - kit.coins), BAD)
			_ui_sound("error_001")
			return false
		if kit.buy_weapon(id):
			_say("Comprada! %s na mão" % String(SiegeArsenal.weapon(id).name), GOOD)
			_ui_sound("confirmation_001")
			return true
		return false
	var d: Dictionary = SiegeArsenal.gear(id)
	var price: int = int(d.refill) if id == kit.gear else int(d.price)
	if id == kit.gear and kit.gear_charges >= kit.gear_max():
		_say("Já tens as cargas todas", MUTED)
		return false
	if kit.coins < price:
		_say("Faltam %d de moeda" % (price - kit.coins), BAD)
		_ui_sound("error_001")
		return false
	if kit.buy_gear(id):
		_say(("Mais uma carga de %s" if id == kit.gear and price == int(d.refill) else "Equipado: %s") % String(d.name), GOOD)
		_ui_sound("confirmation_001")
		return true
	return false

## Compra a abilidade escolhida e põe-na no lugar escolhido.
func buy(id: String) -> bool:
	if tab != "abilities":
		return _buy_arsenal(id)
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

## A folha: ocupa o ecrã (menos a zona segura e uma margem) e cresce por igual até caber; devolve-a
## nas medidas do desenho (com o canto em 0,0). A altura segue as filas de cartas.
func _sheet() -> Rect2:
	var s: Vector2 = panel.size
	var safe: Vector4 = UiKit.safe_margins(s)
	var area := Rect2(Vector2(safe.x, safe.y) + Vector2(10, 10), s - Vector2(safe.x + safe.z, safe.y + safe.w) - Vector2(20, 20))
	var wide: bool = area.size.x >= area.size.y * 2.0
	_cols = 9 if wide else 7
	_pitch = 92.0 if wide else 102.0
	var need := Vector2(SHEET.x, _sheet_height())
	_u = clampf(minf(area.size.x / need.x, area.size.y / need.y), 0.45, 1.4)
	_origin = area.position
	return Rect2(Vector2.ZERO, area.size / _u)

## A altura que a folha precisa: a coluna das cartas (com a fila das que chegam com os bots e a linha
## dos avisos) ou a da escolhida, a que for maior.
func _sheet_height() -> float:
	var rows: int = 1
	for ids in [_abilities(), SiegeArsenal.WEAPON_ORDER, SiegeArsenal.GEAR_ORDER]:
		rows = maxi(rows, int(ceil((ids as Array).size() / float(_cols))))
	var later: float = 50.0 if not _later_ids().is_empty() else 0.0
	return maxf(258.0 + rows * 108.0 + 8.0 + later + 44.0, 556.0)

## Um ponto da folha (nas medidas do desenho) no ecrã.
func to_screen(p: Vector2) -> Vector2:
	_sheet()
	return _origin + p * _u

## Onde fica a fila das que chegam com os bots: logo a seguir às cartas.
func _later_y() -> float:
	return 258.0 + ceil(_abilities().size() / float(_cols)) * 108.0 + 8.0

## As zonas de toque (o desenho usa as mesmas contas).
func _layout_hits() -> void:
	_hits.clear()
	var r: Rect2 = _sheet()
	var o: Vector2 = r.position
	_hits.append({"rect": Rect2(o + Vector2(r.size.x - 70, 14), Vector2(56, 56)), "action": "close"})
	for k in 2:
		_hits.append({"rect": _slot_rect(o, k), "action": "slot", "slot": k})
	for k in TABS.size():
		_hits.append({"rect": _tab_rect(o, k), "action": "tab", "id": TABS[k][0]})
	var ids: Array = _tab_ids()
	for k in ids.size():
		_hits.append({"rect": _card_rect(o, k), "action": "card", "id": ids[k]})
	if tab == "abilities":
		var later: Array = _later_ids()
		for k in later.size():
			_hits.append({"rect": _later_rect(o, k), "action": "card", "id": later[k]})
	var info: Rect2 = _info_rect(r)
	if tab != "abilities":
		if selected != "":
			_hits.append({"rect": _buy_rect(info), "action": "buy"})
	elif selected != "" and SiegePowers.is_ready(selected):
		if player.kit.owned.has(selected):
			for k in 2:
				_hits.append({"rect": _equip_rect(info, k), "action": "equip", "slot": k})
		else:
			_hits.append({"rect": _buy_rect(info), "action": "buy"})
	_hits.append({"rect": _play_rect(r), "action": "close"})

func _later_ids() -> Array:
	var out: Array = []
	if not catalog.is_empty():
		return out
	for id in SiegePowers.shop_list(true):
		if not SiegePowers.is_ready(id):
			out.append(id)
	return out

func _slot_rect(o: Vector2, k: int) -> Rect2:
	return Rect2(o + Vector2(24 + k * 214, 116), Vector2(204, 84))

func _ult_rect(o: Vector2) -> Rect2:
	return Rect2(o + Vector2(24 + 2 * 214, 116), Vector2(272, 84))

func _card_rect(o: Vector2, k: int) -> Rect2:
	var col: int = k % _cols
	var row: int = k / _cols
	return Rect2(o + Vector2(24 + col * _pitch, 258 + row * 108), Vector2(_pitch - 6.0, 100))

func _tab_rect(o: Vector2, k: int) -> Rect2:
	return Rect2(o + Vector2(24 + k * 196, 214), Vector2(186, 34))

func _later_rect(o: Vector2, k: int) -> Rect2:
	return Rect2(o + Vector2(236 + k * 48, _later_y()), Vector2(42, 42))

func _info_rect(r: Rect2) -> Rect2:
	var x: float = 38.0 + _cols * _pitch
	return Rect2(r.position + Vector2(x, 96), Vector2(r.size.x - x - 24, r.size.y - 96 - 20))

func _buy_rect(info: Rect2) -> Rect2:
	return Rect2(info.position + Vector2(20, info.size.y - 82), Vector2(info.size.x - 40, 62))

func _equip_rect(info: Rect2, k: int) -> Rect2:
	var w: float = (info.size.x - 52) * 0.5
	return Rect2(info.position + Vector2(20 + k * (w + 12), info.size.y - 82), Vector2(w, 62))

## VOLTAR AO JOGO: no cabeçalho, entre as moedas e o fechar (a coluna da escolhida fica com a altura toda).
func _play_rect(r: Rect2) -> Rect2:
	return Rect2(r.position + Vector2(r.size.x - 82 - 260, 20), Vector2(260, 50))

# ---------------------------------------------------------------- desenho

func _draw_shop() -> void:
	if not is_open or player == null or player.kit == null:
		return
	var kit = player.kit
	var s: Vector2 = panel.size
	panel.draw_set_transform(Vector2.ZERO)
	panel.draw_rect(Rect2(Vector2.ZERO, s), Color(0, 0, 0, 0.55))
	var r: Rect2 = _sheet()
	var o: Vector2 = r.position
	panel.draw_set_transform(_origin, 0.0, Vector2(_u, _u))
	_round(r, BG, 18.0)
	_round_outline(r, Color(ACCENT, 0.5), 18.0, 2.0)
	# Cabeçalho: título, a moeda e fechar.
	_text(o + Vector2(28, 52), "LOJA", 34, Color.WHITE, true)
	if buy_phase:
		var tag := "PREPARA-TE NA BASE"
		var tw: float = _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		_round(Rect2(o + Vector2(410, 26), Vector2(tw + 24, 30)), Color(ACCENT, 0.9), 15.0)
		_text(o + Vector2(422, 47), tag, 14, Color(0.1, 0.07, 0.0))
	_text(o + Vector2(28, 80), "Compra com a moeda da partida: 10 por nível de tijolo inimigo partido, 100 por abate.", 15, MUTED)
	var chip := Rect2(o + Vector2(r.size.x - 82 - 260 - 12 - 222, 20), Vector2(222, 50))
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

	# Os separadores e o que há à venda em cada um.
	for k in TABS.size():
		var tr: Rect2 = _tab_rect(o, k)
		var on_tab: bool = tab == TABS[k][0]
		_round(tr, ACCENT if on_tab else Color(1, 1, 1, 0.08), 17.0)
		var tl: String = TABS[k][1]
		var tw: float = _font.get_string_size(tl, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		_text(tr.position + Vector2((tr.size.x - tw) * 0.5, 23), tl, 15, Color(0.1, 0.07, 0.0) if on_tab else Color.WHITE, true)
	var ids: Array = _tab_ids()
	for k in ids.size():
		_card(_card_rect(o, k), ids[k])
	if tab == "abilities" and not _later_ids().is_empty():
		_text(o + Vector2(26, _later_y() + 28), "CHEGAM COM OS BOTS", 13, MUTED)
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
	var lw: float = _font_title.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	_text(play.position + Vector2((play.size.x - lw) * 0.5, 34), label, 22, Color(0.1, 0.07, 0.0), true)
	if _message_t > 0.0:
		var a: float = clampf(_message_t / 0.4, 0.0, 1.0)
		_text(o + Vector2(26, r.size.y - 14), _message, 20, Color(_message_color, a), true)
	panel.draw_set_transform(Vector2.ZERO)

func _card(rect: Rect2, id: String) -> void:
	var kit = player.kit
	var owned: bool
	var slot: int = -1
	var price: int
	var color: Color
	var on_tag := ""
	if tab == "weapons":
		owned = kit.weapons.has(id)
		price = int(SiegeArsenal.weapon(id).price)
		color = SiegeArsenal.color(id)
		if String(kit.weapon) == id:
			on_tag = "NA MÃO"
	elif tab == "gear":
		owned = String(kit.gear) == id
		price = int(SiegeArsenal.gear(id).price)
		color = SiegeArsenal.color(id)
		if owned:
			on_tag = "%d/%d CARGAS" % [int(kit.gear_charges), int(kit.gear_max())]
	else:
		owned = kit.owned.has(id)
		slot = kit.slots.find(id)
		price = SiegePowers.price(id)
		color = SiegePowers.color(id)
	var on: bool = id == selected
	var afford: bool = owned or int(kit.coins) >= price
	_round(rect, CARD_ON if on else CARD, 12.0)
	_round_outline(rect, ACCENT if on else (Color(color, 0.6) if owned else Color(1, 1, 1, 0.12)), 12.0, 2.5 if on else 1.0)
	var bump: float = 1.0 + (0.04 * sin(_clock * 6.0) if on else 0.0)
	var size: float = 52.0 * bump
	_icon(id, Rect2(rect.position + Vector2((rect.size.x - size) * 0.5, 6), Vector2(size, size)), Color.WHITE if afford else Color(1, 1, 1, 0.45))
	var short: String = _short(id)
	var fs: int = 13 if short.length() <= 10 else 11
	var sw: float = _font.get_string_size(short, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	_text(rect.position + Vector2((rect.size.x - sw) * 0.5, 72), short, fs, Color.WHITE)
	var tag: String
	var col: Color
	if on_tag != "":
		tag = on_tag
		col = GOOD
	elif slot >= 0:
		tag = "LUGAR %d" % (slot + 1)
		col = GOOD
	elif owned:
		tag = "É TUA" if tab != "gear" else "EQUIPADO"
		col = GOOD
	elif price == 0:
		tag = "GRÁTIS"
		col = GOOD
	else:
		tag = _number(price)
		col = ACCENT if afford else BAD
	var tw: float = _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var x: float = rect.position.x + (rect.size.x - tw) * 0.5
	if slot < 0 and not owned and on_tag == "" and price > 0:
		x += 8.0
		coin_glyph(panel, Vector2(x - 12, rect.position.y + 88), 0.55)
	_text(Vector2(x, rect.position.y + 92), tag, 12, col)

func _info(rect: Rect2) -> void:
	_round(rect, CARD, 14.0)
	if selected == "":
		return
	if tab != "abilities":
		_info_arsenal(rect)
		return
	var kit = player.kit
	var info: Dictionary = SiegePowers.info(selected, kit.effects.view.get("overload") != null)
	var color: Color = SiegePowers.color(selected)
	var o: Vector2 = rect.position
	_icon(selected, Rect2(o + Vector2(20, 20), Vector2(96, 96)))
	_text(o + Vector2(132, 52), String(info.get("name", selected)), 26, Color.WHITE, true, rect.size.x - 150)
	_text(o + Vector2(132, 80), String(info.get("short", "")), 15, color)
	var ready: bool = SiegePowers.is_ready(selected)
	var details: String = "Espera %d s   ·   Mira: %s" % [int(SiegePowers.wait(selected)), SiegePowers.aim_name(selected)]
	if ready and not kit.owned.has(selected):
		details += "   ·   Preço %s" % _number(SiegePowers.price(selected))
	_text(o + Vector2(132, 104), details, _fit_size(details, 14, rect.size.x - 150), MUTED)
	_multiline(o + Vector2(20, 150), String(info.get("about", "")), rect.size.x - 40, 18, 7, Color(0.92, 0.94, 1.0))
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

## A arma ou o equipamento escolhido, em grande, com o botão de comprar (ou pegar, ou carregar).
func _info_arsenal(rect: Rect2) -> void:
	var kit = player.kit
	var o: Vector2 = rect.position
	var weapon: bool = tab == "weapons"
	var d: Dictionary = SiegeArsenal.weapon(selected) if weapon else SiegeArsenal.gear(selected)
	var color := Color(String(d.get("color", "ffffff")))
	_icon(selected, Rect2(o + Vector2(20, 20), Vector2(96, 96)))
	_text(o + Vector2(132, 52), String(d.get("name", selected)), 26, Color.WHITE, true, rect.size.x - 150)
	var line: String
	if weapon:
		var per_s: float = 1.0 / maxf(float(d.get("interval", 0.25)), 0.01) * float(d.get("burst", 1))
		line = "%d de dano · %.1f tiros/s · alcance %d m" % [int(d.get("damage", 12)) * maxi(int(d.get("pellets", 1)), 1), per_s, int(d.get("range", 55))]
	else:
		line = "%d cargas · uma nova a cada %d s" % [int(kit.gear_max()) if selected == kit.gear else int(d.get("charges", 2)), int(d.get("recharge", 15))]
	_text(o + Vector2(132, 80), line, _fit_size(line, 15, rect.size.x - 150), color)
	_multiline(o + Vector2(20, 150), String(d.get("about", "")), rect.size.x - 40, 18, 7, Color(0.92, 0.94, 1.0))
	var b: Rect2 = _buy_rect(rect)
	var label: String
	var price := 0
	var active := true
	if weapon:
		if String(kit.weapon) == selected:
			label = "✓ NA MÃO"
			active = false
		elif kit.weapons.has(selected):
			label = "PEGAR NELA"
		else:
			price = int(d.get("price", 0))
			label = "COMPRAR   %s" % _number(price)
	else:
		if String(kit.gear) == selected:
			if int(kit.gear_charges) >= int(kit.gear_max()):
				label = "✓ CARGAS CHEIAS"
				active = false
			else:
				price = int(d.get("refill", 150))
				label = "+1 CARGA   %s" % _number(price)
		else:
			price = int(d.get("price", 0))
			label = ("TROCAR   %s" % _number(price)) if price > 0 else "TROCAR"
	var afford: bool = int(kit.coins) >= price
	if active and not afford:
		label = "FALTAM %s" % _number(price - int(kit.coins))
	_round(b, (ACCENT if afford else Color(1, 1, 1, 0.1)) if active else Color(GOOD, 0.85), 30.0)
	var lw: float = _font_title.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	_text(b.position + Vector2((b.size.x - lw) * 0.5, 41), label, 24, Color(0.1, 0.07, 0.0) if (afford or not active) else MUTED, true)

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
		var path: String = SiegeArsenal.icon_path(id) if (SiegeArsenal.WEAPONS.has(id) or SiegeArsenal.GEAR.has(id)) else SiegePowers.icon_path(id)
		_icons[id] = load(path) if ResourceLoader.exists(path) else null
	return _icons[id]

func _short(id: String) -> String:
	if SiegeArsenal.WEAPONS.has(id):
		return String(SiegeArsenal.weapon(id).short)
	if SiegeArsenal.GEAR.has(id):
		return String(SiegeArsenal.gear(id).short)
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

## A maior letra (até `size`, nunca abaixo de 10) com que `text` cabe em `width`.
func _fit_size(text: String, size: int, width: float) -> int:
	var fs: int = size
	while fs > 10 and _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	return fs

## O texto escreve-se já do tamanho do ecrã (com a escala da folha, sem esticar a letra: fica nítido).
func _text(at: Vector2, text: String, size: int, color: Color, title: bool = false, width: float = -1.0) -> void:
	var f: Font = _font_title if title else _font
	panel.draw_set_transform(Vector2.ZERO)
	panel.draw_string(f, _origin + at * _u, text, HORIZONTAL_ALIGNMENT_LEFT, width * _u if width > 0.0 else -1.0, maxi(roundi(size * _u), 1), color)
	panel.draw_set_transform(_origin, 0.0, Vector2(_u, _u))

func _multiline(at: Vector2, text: String, width: float, size: int, lines: int, color: Color) -> void:
	panel.draw_set_transform(Vector2.ZERO)
	panel.draw_multiline_string(_font, _origin + at * _u, text, HORIZONTAL_ALIGNMENT_LEFT, width * _u, maxi(roundi(size * _u), 1), lines, color)
	panel.draw_set_transform(_origin, 0.0, Vector2(_u, _u))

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

