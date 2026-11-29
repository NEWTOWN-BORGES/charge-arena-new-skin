extends CanvasLayer
## Antes da partida do Castle Siege, na horizontal: escolhe-se o robô (os que já são teus; os
## outros aparecem a cinzento, com o cadeado) e as duas abilidades iniciais (de graça, ficam já
## no kit). Mostra a ultimate do robô. EDITAR BOTÕES muda os botões do jogo de sítio e de
## tamanho; JOGAR começa (vem o ecrã de carregamento com as duas equipas); VOLTAR sai do modo.

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")
const SiegeControls = preload("res://scripts/castle_siege/siege_controls.gd")

signal confirmed(skin: int, abilities: Array)
var free: bool = false             # MODO LIVRE: andar e voar no mapa, sem bots nem tempo
signal back

const SHEET := Vector2(1280, 720)
const ACCENT := Color("ffcf4a")
const MUTED := Color(0.62, 0.68, 0.8)
const CARD := Color(0.11, 0.135, 0.22, 1.0)
const BLUE := Color("00caff")

var skins: Skins
var skin: int = 0
var picks: Array = ["blast", "air"]
var slot: int = 0                 # o lugar que a próxima abilidade escolhida ocupa
var focus: String = "blast"       # a abilidade de que se lê a descrição
var editor                        # o editor de botões, quando aberto
var auto_fire: bool = false       # opção: TIRO AUTOMÁTICO
var fire_ads: bool = true          # opção: MIRAR AO DISPARAR
var map_id: String = "arena"      # o mapa onde se joga
var twin: bool = false             # o gémeo do mapa (outra hora e outro ambiente)
const MAPS := [["arena", "ARENA", "blocos e escadas", "negra · meia-noite"], ["ilhas", "ILHAS", "ilha jardim", "ao anoitecer"], ["floresta", "FLORESTA", "posto terrestre", "sombria · fim do dia"], ["submarina", "SUBMARINA", "base submarina", "abismo · meia-noite"], ["espaco", "ESPAÇO", "estação orbital", "eclipse · meia-noite"]]
var panel: Control
var _hits: Array = []
var _font: Font
var _title: Font
var _tex: Dictionary = {}
var _k := 1.0
var _o := Vector2.ZERO

func _ready() -> void:
	layer = 9
	name = "Escolha"
	_font = UiKit.strong_font()
	_title = UiKit.title_font()
	skins = Skins.new()
	skins.load_preferences()
	skins.unlock_all = skins.unlock_all or OS.has_feature("open_test")   # versão LAB: tudo desbloqueado
	var options: Dictionary = SiegeControls.load_options()
	auto_fire = bool(options.get("auto_fire", false))
	fire_ads = bool(options.get("fire_ads", true))
	map_id = String(options.get("map", "arena"))
	twin = bool(options.get("gemeo", false))
	if not MAPS.any(func(m): return m[0] == map_id):
		map_id = "arena"
	skin = int(skins.selected)
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	panel.draw.connect(_draw)
	add_child(panel)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _input(event: InputEvent) -> void:
	if editor != null:
		return
	var p := Vector2(-1, -1)
	if event is InputEventScreenTouch and event.pressed:
		p = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		p = event.position
	if p.x < 0.0:
		return
	get_viewport().set_input_as_handled()
	tap(p)

## Um toque em `p` (no ecrã).
func tap(p: Vector2) -> void:
	var q: Vector2 = (p - _o) / _k
	for h in _hits:
		if (h.rect as Rect2).has_point(q):
			_act(h)
			panel.queue_redraw()
			return

func _act(h: Dictionary) -> void:
	match String(h.id):
		"play":
			_ui_sound("confirmation_001")
		"back":
			_ui_sound("back_001")
		"auto", "fire_ads", "twin", "free":
			_ui_sound("toggle_001")
		"robot", "slot", "ability", "map":
			_ui_sound("select_001")
		_:
			_ui_sound("click_001")
	match String(h.id):
		"robot":
			if skins.is_unlocked(int(h.arg)):
				skin = int(h.arg)
		"slot":
			slot = int(h.arg)
			focus = String(picks[slot])
		"ability":
			var id: String = h.arg
			focus = id
			var other: int = 1 - slot
			if picks[other] == id:
				picks[other] = picks[slot]
			picks[slot] = id
			slot = other
		"edit":
			editor = SiegeControls.new()
			editor.editing = true
			add_child(editor)
			editor.edit_done.connect(func() -> void:
				editor.queue_free()
				editor = null
				panel.queue_redraw())
		"auto":
			auto_fire = not auto_fire
			SiegeControls.save_option("auto_fire", auto_fire)
		"fire_ads":
			fire_ads = not fire_ads
			SiegeControls.save_option("fire_ads", fire_ads)
		"map":
			map_id = String(h.arg)
			SiegeControls.save_option("map", map_id)
		"twin":
			twin = not twin
			SiegeControls.save_option("gemeo", twin)
		"back":
			back.emit()
		"play", "free":
			free = String(h.id) == "free"
			skins.select(skin)
			skins.save_preferences()
			confirmed.emit(skin, picks.duplicate())

func _process(_dt: float) -> void:
	panel.queue_redraw()

# ---------------------------------------------------------------- desenho (numa folha 1280×720)

func _draw() -> void:
	var s: Vector2 = panel.size
	panel.draw_rect(Rect2(Vector2.ZERO, s), Color(0.035, 0.045, 0.09))
	_k = minf(s.x / SHEET.x, s.y / SHEET.y)
	_o = (s - SHEET * _k) * 0.5
	panel.draw_set_transform(_o, 0.0, Vector2(_k, _k))
	_hits.clear()
	_text(Vector2(36, 54), "CASTLE SIEGE", 34, Color.WHITE, _title)
	_text(Vector2(300, 52), _mode_line(), 13, MUTED)
	# Os robôs (6 colunas).
	_text(Vector2(36, 98), "ROBÔ", 16, ACCENT)
	for i in Skins.CATALOG.size():
		var r := Rect2(Vector2(36 + (i % 6) * 74, 110 + (i / 6) * 74), Vector2(68, 68))
		var open: bool = skins.is_unlocked(i)
		panel.draw_rect(r, CARD)
		var tex: Texture2D = _portrait(i)
		if tex != null:
			panel.draw_texture_rect(tex, r.grow(-3), false, Color(1, 1, 1) if open else Color(0.25, 0.27, 0.33))
		if i == skin:
			panel.draw_rect(r, ACCENT, false, 3.0)
		if not open:
			_lock(r.get_center())
		_hits.append({"rect": r, "id": "robot", "arg": i})
	# O escolhido, grande, com a arma e a ultimate.
	var big := Rect2(Vector2(500, 84), Vector2(300, 300))
	panel.draw_circle(big.get_center() + Vector2(0, 40), 140, Color(BLUE, 0.12))
	var tex_big: Texture2D = _portrait(skin)
	if tex_big != null:
		panel.draw_texture_rect(tex_big, big, false)
	var entry: Dictionary = Skins.CATALOG[skin]
	_center(Vector2(650, 418), String(entry.name), 30, Color.WHITE, _title)
	_center(Vector2(650, 444), String(entry.get("weapon", "")), 15, MUTED)
	var ult: String = SiegePowers.ultimate_for_skin(skin)
	var ult_info: Dictionary = SiegePowers.info(ult)
	var ur := Rect2(Vector2(500, 462), Vector2(300, 150))
	panel.draw_rect(ur, CARD)
	var icon: Texture2D = _icon(ult)
	if icon != null:
		panel.draw_texture_rect(icon, Rect2(ur.position + Vector2(10, 10), Vector2(54, 54)), false)
	_text(ur.position + Vector2(74, 30), "ULTIMATE", 12, ACCENT)
	_text(ur.position + Vector2(74, 54), String(ult_info.get("name", ult)).to_upper(), 18, Color.WHITE)
	panel.draw_multiline_string(_font, ur.position + Vector2(10, 86), String(ult_info.get("about", "")), HORIZONTAL_ALIGNMENT_LEFT, ur.size.x - 20, 12, 4, MUTED)
	# As duas abilidades iniciais e a lista para escolher.
	_text(Vector2(840, 98), "ABILIDADES INICIAIS", 16, ACCENT)
	for k in 2:
		var sr := Rect2(Vector2(840 + k * 210, 110), Vector2(196, 76))
		panel.draw_rect(sr, CARD)
		panel.draw_rect(sr, ACCENT if k == slot else Color(1, 1, 1, 0.25), false, 3.0 if k == slot else 1.5)
		var ic: Texture2D = _icon(String(picks[k]))
		if ic != null:
			panel.draw_texture_rect(ic, Rect2(sr.position + Vector2(8, 8), Vector2(60, 60)), false)
		_text(sr.position + Vector2(76, 30), "LUGAR %d" % (k + 1), 11, MUTED)
		_text(sr.position + Vector2(76, 54), String(SiegePowers.info(String(picks[k])).get("name", picks[k])).to_upper(), 15, Color.WHITE)
		_hits.append({"rect": sr, "id": "slot", "arg": k})
	var list: Array = SiegePowers.shop_list()
	for n in list.size():
		var id: String = list[n]
		var r := Rect2(Vector2(840 + (n % 5) * 82, 200 + (n / 5) * 82), Vector2(76, 76))
		var chosen: bool = picks.has(id)
		panel.draw_rect(r, Color(0.17, 0.21, 0.34) if chosen else CARD)
		var ic2: Texture2D = _icon(id)
		if ic2 != null:
			panel.draw_texture_rect(ic2, r.grow(-8), false)
		if id == focus:
			panel.draw_rect(r, Color.WHITE, false, 2.0)
		if chosen:
			_center(r.position + Vector2(r.size.x - 11, 15), str(picks.find(id) + 1), 13, ACCENT)
		_hits.append({"rect": r, "id": "ability", "arg": id})
	var fi: Dictionary = SiegePowers.info(focus)
	_text(Vector2(840, 470), String(fi.get("name", focus)).to_upper(), 17, Color.WHITE)
	panel.draw_multiline_string(_font, Vector2(840, 494), String(fi.get("about", "")), HORIZONTAL_ALIGNMENT_LEFT, 404, 12, 5, MUTED)
	# Os botões de baixo.
	_button(Rect2(Vector2(36, 640), Vector2(170, 56)), "VOLTAR", "back", Color(1, 1, 1, 0.85))
	_button(Rect2(Vector2(226, 640), Vector2(230, 56)), "EDITAR BOTÕES", "edit", Color(1, 1, 1, 0.85))
	_button(Rect2(Vector2(470, 640), Vector2(214, 56)), "TIRO AUTO: %s" % ("SIM" if auto_fire else "NÃO"), "auto", Color("4ade80") if auto_fire else Color(1, 1, 1, 0.6), 15)
	_button(Rect2(Vector2(694, 640), Vector2(276, 56)), "MIRAR AO DISPARAR: %s" % ("SIM" if fire_ads else "NÃO"), "fire_ads", Color("4ade80") if fire_ads else Color(1, 1, 1, 0.6), 15)
	_button(Rect2(Vector2(984, 630), Vector2(260, 70)), "JOGAR", "play", ACCENT, 28)
	_button(Rect2(Vector2(984, 566), Vector2(260, 52)), "MODO LIVRE", "free", Color(1, 1, 1, 0.85), 18)
	# O mapa onde se joga: um cartão por mapa (o escolhido acende).
	_text(Vector2(640, 30), "MAPA", 13, ACCENT)
	for k in MAPS.size():
		var m: Array = MAPS[k]
		var mr := Rect2(Vector2(640 + k * 125, 38), Vector2(119, 50))
		var on: bool = map_id == String(m[0])
		panel.draw_rect(mr, Color(0.17, 0.21, 0.34) if on else CARD)
		panel.draw_rect(mr, ACCENT if on else Color(1, 1, 1, 0.25), false, 3.0 if on else 1.5)
		_center(Vector2(mr.get_center().x, mr.position.y + 22), String(m[1]), 15, Color.WHITE if on else MUTED, _title)
		_center(Vector2(mr.get_center().x, mr.position.y + 41), String(m[3]) if twin and m.size() > 3 else String(m[2]), 11, Color("ffb86a") if twin else MUTED)
		_hits.append({"rect": mr, "id": "map", "arg": String(m[0])})
	# O gémeo do mapa: o mesmo mapa, outra hora e outro ambiente.
	var tr := Rect2(Vector2(36, 566), Vector2(420, 52))
	panel.draw_rect(tr, Color(0.27, 0.16, 0.24) if twin else CARD)
	panel.draw_rect(tr, Color("ffb86a") if twin else Color(1, 1, 1, 0.25), false, 2.0 if twin else 1.5)
	_center(Vector2(tr.get_center().x, tr.position.y + 23), "VERSÃO SOMBRIA: SIM" if twin else "VERSÃO SOMBRIA: NÃO", 17, Color.WHITE if twin else MUTED, _title)
	_center(Vector2(tr.get_center().x, tr.position.y + 43), "como o Vale Corrompido do jogo: outra hora, outro ambiente", 11, Color("ffb86a") if twin else MUTED)
	_hits.append({"rect": tr, "id": "twin", "arg": null})
	panel.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _button(r: Rect2, label: String, id: String, color: Color, size: int = 18) -> void:
	panel.draw_rect(r, Color(0.08, 0.1, 0.18, 0.97))
	panel.draw_rect(r, color, false, 3.0)
	_center(r.get_center() + Vector2(0, size * 0.36), label, size, color, _title if size > 20 else _font)
	_hits.append({"rect": r, "id": id, "arg": null})

func _lock(c: Vector2) -> void:
	var col := Color(1, 1, 1, 0.8)
	panel.draw_arc(c + Vector2(0, -4), 7.0, PI, TAU, 12, col, 2.5, true)
	panel.draw_rect(Rect2(c + Vector2(-10, -3), Vector2(20, 14)), col)

func _text(at: Vector2, text: String, size: int, color: Color, font: Font = null) -> void:
	panel.draw_string(font if font != null else _font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _center(at: Vector2, text: String, size: int, color: Color, font: Font = null) -> void:
	var f: Font = font if font != null else _font
	var w: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	panel.draw_string(f, Vector2(at.x - w * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _portrait(i: int) -> Texture2D:
	return _load("res://art/robots/portraits/cast_%d.png" % i)

func _icon(id: String) -> Texture2D:
	return _load(SiegePowers.icon_path(id))

func _load(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]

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

## O modo da partida, com os robôs por equipa do jogo que abriu este ecrã (2 contra 2 na cena).
func _mode_line() -> String:
	var game := get_parent()
	var n: int = int(game.get("team_size")) if game != null and game.get("team_size") != null else 2
	match n:
		2:
			return "2 CONTRA 2 · TU E UM BOT CONTRA DOIS BOTS"
		3:
			return "3 CONTRA 3 · TU E DOIS BOTS CONTRA TRÊS BOTS"
	return "%d CONTRA %d" % [n, n]
