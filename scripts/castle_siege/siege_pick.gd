extends CanvasLayer

const SiegeOverload = preload("res://scripts/castle_siege/siege_overload.gd")
## Antes da partida do Castle Siege, na horizontal: escolhe-se o robô (os que já são teus; os
## outros aparecem a cinzento, com o cadeado) e as duas abilidades iniciais (de graça, ficam já
## no kit). Mostra a ultimate do robô. EDITAR BOTÕES muda os botões do jogo de sítio e de
## tamanho; JOGAR começa (vem o ecrã de carregamento com as duas equipas); VOLTAR sai do modo.

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")
const SiegeControls = preload("res://scripts/castle_siege/siege_controls.gd")
const SiegeNet = preload("res://scripts/castle_siege/siege_net.gd")

signal confirmed(skin: int, abilities: Array)
var free: bool = false             # MODO LIVRE: andar e voar no mapa, sem bots nem tempo
var spectate: bool = false         # MODO ESPECTADOR: ver seis bots a jogar 3 contra 3
signal back

const SHEET := Vector2(1280, 720)
const ACCENT := Color("ffcf4a")
const MUTED := Color(0.62, 0.68, 0.8)
const CARD := Color(0.11, 0.135, 0.22, 1.0)
const BLUE := Color("00caff")
const RED_TAKEN := Color("ff5a6e")       # na rede: o robô que o outro jogador já tem

var skins: Skins
var skin: int = 0
const PAGE_SIZE = 24
var robot_page := 0
var picks: Array = SiegePowers.STARTER.duplicate()
var slot: int = 0                 # o lugar que a próxima abilidade escolhida ocupa
var focus: String = "gancho"      # a abilidade de que se lê a descrição
var editor                        # o editor de botões, quando aberto
var auto_fire: bool = false       # opção: TIRO AUTOMÁTICO
var fire_ads: bool = true          # opção: MIRAR AO DISPARAR
var nexus_minutes := 10
var teams := 3                     # EQUIPAS no NEXUS: 3 contra 3 ou 5 contra 5
var brawl := false                 # o MATA-MATA: só o robô e as abilidades (sempre ao alto)
var map_id: String = "arena"      # o mapa onde se joga
var twin: bool = false             # o gémeo do mapa (outra hora e outro ambiente)
var objective: String = "sobrecarga"   # o objetivo: SOBRECARGA (levar a Carga ao núcleo) ou CERCO (partir o castelo todo)
const MAPS := [["arena", "ARENA", "blocos e escadas", "negra · meia-noite"], ["ilhas", "ILHAS", "ilha jardim", "ao anoitecer"], ["floresta", "FLORESTA", "posto terrestre", "sombria · fim do dia"], ["submarina", "SUBMARINA", "base submarina", "abismo · meia-noite"], ["espaco", "ESPAÇO", "estação orbital", "eclipse · meia-noite"], ["tatico", "TÁTICO", "protótipo", "protótipo"], ["nexus", "NEXUS", "complexo militar", "turno noturno"]]
var panel: Control
var _hits: Array = []
var _font: Font
var _title: Font
var _tex: Dictionary = {}
var _k := 1.0
var _o := Vector2.ZERO
# PvP na rede local (siege_net.gd): a sala, o painel para a criar ou entrar e o IP escrito à mão.
var net = null
var net_open := false
var ip_text := ""
var _msg := ""
var _msg_t := 0.0
var _clock := 0.0
# Ao alto (o telemóvel na vertical, como os menus do jogo): uma folha de 720 de largura que estica
# com o telemóvel; três separadores (ROBÔ, ABILIDADES, MAPA E OBJETIVO), VOLTAR e JOGAR sempre em
# baixo e as opções numa folha que sobe. Deitada fica a folha de 1280×720 de sempre.
const TALL_W := 720.0
const TALL_MIN := 1370.0
const TALL_MAX := 1700.0
const TABS := ["ROBÔ", "ABILIDADES", "MAPA E OBJETIVO"]
var tab := 0                       # ao alto: o separador aberto
var sheet_open := false            # ao alto: a folha das opções
var _tall := false
var _h := TALL_MIN
var _styles: Dictionary = {}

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
	nexus_minutes = SiegeOverload.duration_option(options.get("nexus_minutes", 10))
	teams = 5 if int(options.get("equipas", 3)) == 5 else 3
	map_id = String(options.get("map", "arena"))
	twin = bool(options.get("gemeo", false))
	objective = String(options.get("objetivo", "sobrecarga"))
	if not objective in ["sobrecarga", "cerco"]:
		objective = "sobrecarga"
	if not MAPS.any(func(m): return m[0] == map_id):
		map_id = "arena"
	skin = int(skins.selected)
	robot_page = skin / PAGE_SIZE
	if brawl:
		# O MATA-MATA tem as suas abilidades (SiegePowers.BRAWL): começa com as duas iniciais de lá.
		picks = SiegePowers.BRAWL_STARTER.duplicate()
		focus = String(picks[0])
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	panel.draw.connect(_draw)
	add_child(panel)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var open_net = SiegeNet.find(get_tree())
	if open_net != null:
		_hook_net(open_net)
		_on_net_changed()

func _hook_net(n) -> void:
	if net == n:
		return
	net = n
	net.changed.connect(_on_net_changed)
	var game := get_parent()
	if game != null and game.has_method("use_net"):
		game.use_net(net)

func _net_live() -> bool:
	return net != null and net.is_on()

## Na sala da rede: este robô é da mesma personagem que o do outro jogador? (não se repetem)
func _taken_by_other(i: int) -> bool:
	if not _net_live() or not net.connected:
		return false
	var o: int = int(net.other.skin)
	return o >= 0 and SiegePowers.character_of(i) == SiegePowers.character_of(o)

func _other_name() -> String:
	return "P2" if net != null and net.is_host() else "P1"

func _on_net_changed() -> void:
	if net == null:
		return
	if net.is_client() and net.connected:
		map_id = String(net.room.map)
		twin = bool(net.room.twin)
		net_open = false
	if net.is_host() and net.connected:
		net_open = false
	if panel != null:
		panel.queue_redraw()

func _say(text: String) -> void:
	_msg = text
	_msg_t = 2.6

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
	if h.id in ["robot_prev", "robot_next"]:
		var pages = ceili(float(Skins.CATALOG.size()) / PAGE_SIZE)
		robot_page = posmod(robot_page + (1 if h.id == "robot_next" else -1), pages)
		_ui_sound("click_001")
		return
	if String(h.id).begins_with("net"):
		_net_act(h)
		return
	if _net_live():
		match String(h.id):
			"map", "twin", "objective", "duration", "teams":
				if net.is_client():
					_say("O mapa é escolhido pelo P1 (quem criou a sala)")
					return
			"free":
				_say("O MODO LIVRE é só sem rede")
				return
			"spectate":
				_say("O MODO ESPECTADOR é só sem rede")
				return
			"play":
				if not net.connected:
					_say("Ainda não há P2 na sala (ou sai da sala para jogar sozinho)")
					return
				if net.is_client() and _taken_by_other(skin) and not bool(net.me.ready):
					_say("O P1 já joga com esse robô: escolhe outro")
					return
				_ui_sound("confirmation_001")
				net.set_pick(skin, picks, not bool(net.me.ready))
				return
	match String(h.id):
		"play", "spectate":
			_ui_sound("confirmation_001")
		"back":
			_ui_sound("back_001")
		"auto", "fire_ads", "twin", "free", "teams":
			_ui_sound("toggle_001")
		"robot", "slot", "ability", "map", "objective", "tab":
			_ui_sound("select_001")
		_:
			_ui_sound("click_001")
	match String(h.id):
		"robot":
			if _taken_by_other(int(h.arg)):
				_say("O %s já joga com esse robô: escolhe outro" % _other_name())
			elif skins.is_unlocked(int(h.arg)):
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
			sheet_open = false
			# Os botões são os do jogo, que se joga deitado: edita-se deitado e volta-se ao alto.
			_rotate(true)
			editor = SiegeControls.new()
			editor.editing = true
			add_child(editor)
			editor.edit_done.connect(func() -> void:
				editor.queue_free()
				editor = null
				_rotate(false)
				panel.queue_redraw())
		"teams":
			teams = int(h.arg) if h.arg != null else (3 if teams == 5 else 5)
			SiegeControls.save_option("equipas", teams)
			if _net_live() and net.is_host():
				net.set_room(map_id, twin, objective, nexus_minutes, teams)
		"tab":
			tab = int(h.arg)
		"options":
			sheet_open = true
		"sheet_close":
			sheet_open = false
		"auto":
			auto_fire = not auto_fire
			SiegeControls.save_option("auto_fire", auto_fire)
		"fire_ads":
			fire_ads = not fire_ads
			SiegeControls.save_option("fire_ads", fire_ads)
		"duration":
			var durations := SiegeOverload.NEXUS_DURATIONS
			nexus_minutes = durations[(durations.find(nexus_minutes) + 1) % durations.size()]
			SiegeControls.save_option("nexus_minutes", nexus_minutes)
			if _net_live() and net.is_host():
				net.set_room(map_id, twin, objective, nexus_minutes, teams)
		"map":
			map_id = String(h.arg)
			SiegeControls.save_option("map", map_id)
			if _net_live() and net.is_host():
				net.set_room(map_id, twin, objective, nexus_minutes, teams)
		"twin":
			twin = not twin
			SiegeControls.save_option("gemeo", twin)
			if _net_live() and net.is_host():
				net.set_room(map_id, twin, objective, nexus_minutes, teams)
		"objective":
			objective = String(h.arg)
			SiegeControls.save_option("objetivo", objective)
			if _net_live() and net.is_host():
				net.set_room(map_id, twin, objective, nexus_minutes, teams)
		"back":
			back.emit()
		"play", "free", "spectate":
			free = String(h.id) == "free"
			spectate = String(h.id) == "spectate"
			skins.select(skin)
			skins.save_preferences()
			confirmed.emit(skin, picks.duplicate())
	# Na sala da rede, o outro vê o robô e as abilidades que se escolhem (e deixa de se estar pronto).
	if _net_live() and net.connected and String(h.id) in ["robot", "ability", "slot"]:
		net.set_pick(skin, picks, false)

## Os botões do painel da rede.
func _net_act(h: Dictionary) -> void:
	_ui_sound("click_001" if String(h.id) != "net_key" else "select_001")
	match String(h.id):
		"net":
			if net == null:
				_hook_net(SiegeNet.ensure(get_tree()))
			net_open = true
			sheet_open = false
			if not net.is_on():
				net.search()
			if ip_text == "" and net.my_ip.count(".") == 3:
				var p: PackedStringArray = net.my_ip.split(".")
				ip_text = "%s.%s.%s." % [p[0], p[1], p[2]]
		"net_host":
			if not net.is_host() and net.host_room():
				net.set_room(map_id, twin, objective, nexus_minutes, teams)
				net.set_pick(skin, picks, false)
		"net_room":
			if net.join(String(h.arg)):
				net.set_pick(skin, picks, false)
		"net_key":
			var key: String = String(h.arg)
			if key == "<":
				ip_text = ip_text.left(maxi(ip_text.length() - 1, 0))
			elif ip_text.length() < 15:
				ip_text += key
		"net_join":
			if net.join(ip_text):
				net.set_pick(skin, picks, false)
		"net_leave":
			net.close()
			net.search()
		"net_close":
			net_open = false

func _process(dt: float) -> void:
	_clock += dt
	_msg_t = maxf(_msg_t - dt, 0.0)
	panel.queue_redraw()

# ---------------------------------------------------------------- desenho (numa folha 1280×720)

func _draw() -> void:
	var s: Vector2 = panel.size
	panel.draw_rect(Rect2(Vector2.ZERO, s), Color(0.035, 0.045, 0.09))
	_tall = s.y > s.x or brawl
	if _tall:
		# Ao alto: 720 de largura e a altura do telemóvel, entre o recorte da câmara e a barra de
		# gestos (como o menu da sala de treino).
		var inset: Vector2 = _insets(s)
		var usable: float = maxf(s.y - inset.x - inset.y, 1.0)
		_k = minf(s.x / TALL_W, usable / TALL_MIN)
		_h = clampf(usable / _k, TALL_MIN, TALL_MAX)
		_o = Vector2((s.x - TALL_W * _k) * 0.5, inset.x + (usable - _h * _k) * 0.5)
	else:
		_k = minf(s.x / SHEET.x, s.y / SHEET.y)
		_o = (s - SHEET * _k) * 0.5
	panel.draw_set_transform(_o, 0.0, Vector2(_k, _k))
	_hits.clear()
	if _tall:
		_draw_tall()
	else:
		_draw_wide()
	panel.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Deitada (tablets e janelas largas): a folha de 1280×720 de sempre.
func _robot_page_buttons(at: Vector2, width: float, height: float) -> void:
	var total = ceili(float(Skins.CATALOG.size()) / PAGE_SIZE)
	_button(Rect2(at, Vector2(width,height)), "◀", "robot_prev", ACCENT)
	_center(at + Vector2(width+44,height/2+6), "%d / %d" % [robot_page+1,total], 18, Color.WHITE)
	_button(Rect2(at + Vector2(width+88,0), Vector2(width,height)), "▶", "robot_next", ACCENT)

func _draw_wide() -> void:
	_text(Vector2(36, 54), "MATA-MATA" if brawl else "CASTLE SIEGE", 34, Color.WHITE, _title)
	_text(Vector2(300, 52), _mode_line(), 13, MUTED)
	# Os robôs (6 colunas).
	_text(Vector2(36, 98), "ROBÔ", 16, ACCENT)
	_robot_page_buttons(Vector2(442,510) if _tall else Vector2(253,68), 82 if _tall else 64, 46 if _tall else 36)
	for cell in PAGE_SIZE:
		var i = robot_page * PAGE_SIZE + cell
		if i >= Skins.CATALOG.size():
			break
		var r := Rect2(Vector2(36 + (cell % 6) * 74, 110 + (cell / 6) * 74), Vector2(68, 68))
		var open: bool = skins.is_unlocked(i)
		panel.draw_rect(r, CARD)
		var tex: Texture2D = _portrait(i)
		if tex != null:
			panel.draw_texture_rect(tex, r.grow(-3), false, Color(1, 1, 1) if open else Color(0.25, 0.27, 0.33))
		if i == skin:
			panel.draw_rect(r, ACCENT, false, 3.0)
		if not open:
			_lock(r.get_center())
		elif _taken_by_other(i):
			panel.draw_rect(r, Color(0.02, 0.03, 0.06, 0.62))
			panel.draw_rect(r, RED_TAKEN, false, 2.5)
			_center(r.get_center() + Vector2(0, 7), _other_name(), 20, Color.WHITE, _title)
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
	var shown_objective: String = String(net.room.get("objective", objective)) if _net_live() and net.is_client() else objective
	var overload: bool = not free and shown_objective == "sobrecarga"
	var ult_info: Dictionary = SiegePowers.info(ult, overload)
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
	var list: Array = _ability_list()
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
	var fi: Dictionary = SiegePowers.info(focus, overload)
	_text(Vector2(840, 470), String(fi.get("name", focus)).to_upper(), 17, Color.WHITE)
	panel.draw_multiline_string(_font, Vector2(840, 494), String(fi.get("about", "")), HORIZONTAL_ALIGNMENT_LEFT, 404, 12, 5, MUTED)
	# Os botões de baixo.
	_button(Rect2(Vector2(36, 640), Vector2(170, 56)), "VOLTAR", "back", Color(1, 1, 1, 0.85))
	_button(Rect2(Vector2(226, 640), Vector2(230, 56)), "EDITAR BOTÕES", "edit", Color(1, 1, 1, 0.85))
	_button(Rect2(Vector2(470, 640), Vector2(214, 56)), "TIRO AUTO: %s" % ("SIM" if auto_fire else "NÃO"), "auto", Color("4ade80") if auto_fire else Color(1, 1, 1, 0.6), 15)
	_button(Rect2(Vector2(694, 640), Vector2(276, 56)), "MIRAR AO DISPARAR: %s" % ("SIM" if fire_ads else "NÃO"), "fire_ads", Color("4ade80") if fire_ads else Color(1, 1, 1, 0.6), 15)
	var play_label := "JOGAR"
	if _net_live() and net.connected:
		play_label = ("À ESPERA DO P2" if net.is_host() else "À ESPERA DO P1") if bool(net.me.ready) else ("JOGAR" if net.is_host() else "PRONTO")
	_button(Rect2(Vector2(984, 630), Vector2(260, 70)), play_label, "play", ACCENT, 28 if play_label.length() < 8 else 20)
	var timed_nexus: bool = map_id == "nexus" and shown_objective == "sobrecarga"
	var minutes: int = int(net.room.get("minutes", 10)) if _net_live() and net.is_client() else nexus_minutes
	if _room_map() == "nexus":
		_button(Rect2(Vector2(840, 300), Vector2(404, 54)), "EQUIPAS · %d CONTRA %d" % [_room_teams(), _room_teams()], "teams", ACCENT, 18)
	if timed_nexus:
		_button(Rect2(Vector2(290, 500), Vector2(166, 54)), "TEMPO · %d MIN" % minutes, "duration", ACCENT, 16)
	_button(Rect2(Vector2(36, 500), Vector2(244 if timed_nexus else 420, 54)), "ESPECTADOR 3v3" if timed_nexus else "MODO ESPECTADOR: VER 3 CONTRA 3", "spectate", Color("c084fc") if not _net_live() else Color(1, 1, 1, 0.3), 18)
	_button(Rect2(Vector2(984, 566), Vector2(260, 52)), "MODO LIVRE", "free", Color(1, 1, 1, 0.85) if not _net_live() else Color(1, 1, 1, 0.3), 18)
	# PvP na rede local: o botão da sala e, numa linha por baixo do título, como está a sala.
	var net_label := "PVP NA REDE"
	if _net_live():
		net_label = "SALA ✓" if net.connected else "SALA…"
	_button(Rect2(Vector2(812, 572), Vector2(160, 46)), net_label, "net", BLUE, 17)
	if _net_live():
		_text(Vector2(36, 80), _net_line(), 13, Color("4ade80") if net.connected else Color("ffcf4a"))
	# O mapa onde se joga: um cartão por mapa (o escolhido acende).
	_text(Vector2(640, 30), "MAPA", 13, ACCENT)
	for k in MAPS.size():
		var m: Array = MAPS[k]
		var mr := _map_card(k)
		var on: bool = map_id == String(m[0])
		panel.draw_rect(mr, Color(0.17, 0.21, 0.34) if on else CARD)
		panel.draw_rect(mr, ACCENT if on else Color(1, 1, 1, 0.25), false, 3.0 if on else 1.5)
		var title: String = String(m[1])
		var subtitle: String = String(m[3]) if twin and m.size() > 3 else String(m[2])
		_center(Vector2(mr.get_center().x, mr.position.y + 22), title, _map_text_size(_title, title, 15, mr.size.x - 6.0), Color.WHITE if on else MUTED, _title)
		_center(Vector2(mr.get_center().x, mr.position.y + 41), subtitle, _map_text_size(_font, subtitle, 11, mr.size.x - 6.0), Color("ffb86a") if twin else MUTED)
		_hits.append({"rect": mr, "id": "map", "arg": String(m[0])})
	# O gémeo do mapa: o mesmo mapa, outra hora e outro ambiente.
	var tr := Rect2(Vector2(36, 566), Vector2(420, 52))
	panel.draw_rect(tr, Color(0.27, 0.16, 0.24) if twin else CARD)
	panel.draw_rect(tr, Color("ffb86a") if twin else Color(1, 1, 1, 0.25), false, 2.0 if twin else 1.5)
	_center(Vector2(tr.get_center().x, tr.position.y + 23), "VERSÃO SOMBRIA: SIM" if twin else "VERSÃO SOMBRIA: NÃO", 17, Color.WHITE if twin else MUTED, _title)
	_center(Vector2(tr.get_center().x, tr.position.y + 43), "como o Vale Corrompido do jogo: outra hora, outro ambiente", 11, Color("ffb86a") if twin else MUTED)
	_hits.append({"rect": tr, "id": "twin", "arg": null})
	# O objetivo: SOBRECARGA (levar a Carga ao núcleo inimigo) ou CERCO (partir o castelo todo).
	_text(Vector2(36, 420), "OBJETIVO", 13, ACCENT)
	for k in 2:
		var oid: String = ["sobrecarga", "cerco"][k]
		var orr := Rect2(Vector2(36 + k * 214, 428), Vector2(206, 60))
		var on_o: bool = shown_objective == oid
		panel.draw_rect(orr, Color(0.17, 0.21, 0.34) if on_o else CARD)
		panel.draw_rect(orr, ACCENT if on_o else Color(1, 1, 1, 0.25), false, 3.0 if on_o else 1.5)
		_center(Vector2(orr.get_center().x, orr.position.y + 26), ["SOBRECARGA", "CERCO"][k], 18, Color.WHITE if on_o else MUTED, _title)
		_center(Vector2(orr.get_center().x, orr.position.y + 47), ["leva a Carga ao núcleo · %d min" % (minutes if timed_nexus else 5), "parte o castelo todo · 10 min"][k], 11, ACCENT if on_o else MUTED)
		_hits.append({"rect": orr, "id": "objective", "arg": oid})
	if _msg_t > 0.0:
		var a: float = clampf(_msg_t / 0.4, 0.0, 1.0)
		var w: float = _font.get_string_size(_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		panel.draw_rect(Rect2(Vector2(640 - w * 0.5 - 16, 520), Vector2(w + 32, 36)), Color(0.03, 0.04, 0.08, 0.92 * a))
		_center(Vector2(640, 544), _msg, 17, Color(1, 1, 1, a))
	if net_open and net != null:
		_hits.clear()
		_draw_net()
	panel.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

# ---------------------------------------------------------------- ao alto (720 de largura)

func _draw_tall() -> void:
	var h: float = _h
	var shown_objective: String = String(net.room.get("objective", objective)) if _net_live() and net.is_client() else objective
	var overload: bool = not free and shown_objective == "sobrecarga"
	var timed_nexus: bool = map_id == "nexus" and shown_objective == "sobrecarga"
	var minutes: int = int(net.room.get("minutes", 10)) if _net_live() and net.is_client() else nexus_minutes
	# Em cima: o título, o modo e duas teclas redondas (a sala da rede e as opções).
	_text(Vector2(28, 64), "MATA-MATA" if brawl else "CASTLE SIEGE", 36, Color.WHITE, _title)
	_text(Vector2(30, 92), _mode_line(), 13, MUTED)
	if _net_live():
		_text(Vector2(30, 116), _net_line(), _map_text_size(_font, _net_line(), 12, 500.0), Color("4ade80") if net.connected else ACCENT)
	if not brawl:
		_round_key(Vector2(590, 58), "net", BLUE)
		_round_key(Vector2(666, 58), "options", Color(1, 1, 1, 0.85))
	# Os separadores (três; no MATA-MATA, só ROBÔ e ABILIDADES).
	var tabs: Array = TABS.slice(0, 2) if brawl else TABS
	var tw: float = (680.0 - (tabs.size() - 1) * 10.0) / tabs.size()
	for i in tabs.size():
		var r := Rect2(Vector2(20 + i * (tw + 10.0), 136), Vector2(tw, 60))
		var on: bool = tab == i
		_box(r, ACCENT if on else CARD, Color.TRANSPARENT if on else Color(1, 1, 1, 0.14), 16, 0 if on else 1)
		var label: String = tabs[i]
		_center(r.get_center() + Vector2(0, 7), label, _map_text_size(_title, label, 19, r.size.x - 16.0), UiKit.INK if on else MUTED, _title)
		_hits.append({"rect": r, "id": "tab", "arg": i})
	match tab:
		0:
			_tab_robot(overload)
		1:
			_tab_abilities(overload)
		_:
			_tab_map(shown_objective, timed_nexus, minutes)
	# Em baixo, sempre: o resumo, VOLTAR e JOGAR (onde está o polegar).
	var a0: String = String(SiegePowers.info(String(picks[0])).get("name", picks[0])).to_upper()
	var a1: String = String(SiegePowers.info(String(picks[1])).get("name", picks[1])).to_upper()
	var map_title := ""
	for m in MAPS:
		if String(m[0]) == map_id:
			map_title = String(m[1]) + (" SOMBRIA" if twin else "")
	var summary := "%s · %s + %s · %s · %s" % [String(Skins.CATALOG[skin].name), a0, a1, map_title, "SOBRECARGA" if shown_objective == "sobrecarga" else "CERCO"]
	if brawl:
		summary = "%s · %s + %s · FERRO-VELHO" % [String(Skins.CATALOG[skin].name), a0, a1]
	_text(Vector2(24, h - 160), summary, _map_text_size(_font, summary, 14, 672.0), MUTED)
	if brawl:
		# O MODO ESPECTADOR do MATA-MATA: os 10 são bots e tu só vês.
		_key(Rect2(Vector2(20, h - 244), Vector2(680, 64)), "MODO ESPECTADOR · VER OS 10 BOTS", "spectate", Color("c084fc"), 20)
	_key(Rect2(Vector2(20, h - 140), Vector2(200, 88)), "VOLTAR", "back", Color(1, 1, 1, 0.85), 24)
	var play_label := "JOGAR"
	if _net_live() and net.connected:
		play_label = ("À ESPERA DO P2" if net.is_host() else "À ESPERA DO P1") if bool(net.me.ready) else ("JOGAR" if net.is_host() else "PRONTO")
	var play := Rect2(Vector2(236, h - 140), Vector2(464, 88))
	UiKit.halo(panel, play, _clock, ACCENT, 18)
	_key(play, play_label, "play", ACCENT, 34 if play_label.length() < 8 else 24, true)
	if _msg_t > 0.0:
		var a: float = clampf(_msg_t / 0.4, 0.0, 1.0)
		var size: int = _map_text_size(_font, _msg, 17, 660.0)
		var w: float = _font.get_string_size(_msg, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		_box(Rect2(Vector2(360 - w * 0.5 - 18, h - 232), Vector2(w + 36, 44)), Color(0.03, 0.04, 0.08, 0.94 * a), Color(ACCENT, 0.5 * a), 14, 1)
		_center(Vector2(360, h - 203), _msg, size, Color(1, 1, 1, a))
	if net_open and net != null:
		_hits.clear()
		_draw_net_tall()
	elif sheet_open:
		_hits.clear()
		_draw_sheet()

## ROBÔ: o escolhido em grande (a arma e a ultimate) e, por baixo, a grelha dos 24.
func _tab_robot(overload: bool) -> void:
	var entry: Dictionary = Skins.CATALOG[skin]
	var hero := Rect2(Vector2(20, 214), Vector2(680, 300))
	_box(hero, Color(0.07, 0.09, 0.155, 0.97), Color(BLUE, 0.4), 18, 2)
	UiKit.glow(panel, Vector2(150, 370), 190.0, BLUE)
	var tex: Texture2D = _portrait(skin)
	if tex != null:
		panel.draw_texture_rect(tex, Rect2(Vector2(28, 226), Vector2(256, 256)), false)
	var robot_name := String(entry.name)
	_text(Vector2(300, 266), robot_name, _map_text_size(_title, robot_name, 32, 384.0), Color.WHITE, _title)
	_text(Vector2(302, 292), String(entry.get("weapon", "")), 15, MUTED)
	var ult: String = SiegePowers.ultimate_for_skin(skin)
	var info: Dictionary = SiegePowers.info(ult, overload)
	var ur := Rect2(Vector2(296, 310), Vector2(390, 190))
	_box(ur, CARD, Color(ACCENT, 0.35), 14, 1)
	var icon: Texture2D = _icon(ult)
	if icon != null:
		panel.draw_texture_rect(icon, Rect2(ur.position + Vector2(12, 12), Vector2(56, 56)), false)
	_text(ur.position + Vector2(80, 32), "ULTIMATE", 12, ACCENT)
	var ult_name := String(info.get("name", ult)).to_upper()
	_text(ur.position + Vector2(80, 58), ult_name, _map_text_size(_font, ult_name, 19, 296.0), Color.WHITE)
	panel.draw_multiline_string(_font, ur.position + Vector2(12, 96), String(info.get("about", "")), HORIZONTAL_ALIGNMENT_LEFT, ur.size.x - 24, 13, 5, MUTED)
	_text(Vector2(24, 550), "ESCOLHE O ROBÔ", 15, ACCENT)
	var tile := 106.0
	var gap: float = (680.0 - tile * 6.0) / 5.0
	_robot_page_buttons(Vector2(442,510) if _tall else Vector2(253,68), 82 if _tall else 64, 46 if _tall else 36)
	for cell in PAGE_SIZE:
		var i = robot_page * PAGE_SIZE + cell
		if i >= Skins.CATALOG.size():
			break
		var r := Rect2(Vector2(20 + (cell % 6) * (tile + gap), 562 + (cell / 6) * (tile + gap)), Vector2(tile, tile))
		var open: bool = skins.is_unlocked(i)
		_box(r, Color(0.17, 0.21, 0.34) if i == skin else CARD, ACCENT if i == skin else Color(1, 1, 1, 0.1), 14, 3 if i == skin else 1)
		var pic: Texture2D = _portrait(i)
		if pic != null:
			panel.draw_texture_rect(pic, r.grow(-5), false, Color(1, 1, 1) if open else Color(0.25, 0.27, 0.33))
		if i == skin:
			UiKit.check(panel, r.position + Vector2(r.size.x - 16, 16), ACCENT, 11.0)
		if not open:
			_lock(r.get_center())
		elif _taken_by_other(i):
			_box(r, Color(0.02, 0.03, 0.06, 0.62), RED_TAKEN, 14, 3)
			_center(r.get_center() + Vector2(0, 8), _other_name(), 24, Color.WHITE, _title)
		_hits.append({"rect": r, "id": "robot", "arg": i})

## ABILIDADES: os dois lugares em grande, as cinco para escolher e a descrição da que se lê.
func _tab_abilities(overload: bool) -> void:
	_text(Vector2(24, 244), "ABILIDADES INICIAIS", 15, ACCENT)
	_text(Vector2(24, 268), "Duas de graça, já no kit da partida. Toca num lugar e depois numa abilidade.", 13, MUTED)
	for k in 2:
		var sr := Rect2(Vector2(20 + k * 346, 286), Vector2(334, 120))
		var on: bool = k == slot
		_box(sr, Color(0.17, 0.21, 0.34) if on else CARD, ACCENT if on else Color(1, 1, 1, 0.16), 16, 3 if on else 1)
		var ic: Texture2D = _icon(String(picks[k]))
		if ic != null:
			panel.draw_texture_rect(ic, Rect2(sr.position + Vector2(14, 16), Vector2(88, 88)), false)
		_text(sr.position + Vector2(116, 48), "LUGAR %d" % (k + 1), 13, ACCENT if on else MUTED)
		var pick_name := String(SiegePowers.info(String(picks[k])).get("name", picks[k])).to_upper()
		_text(sr.position + Vector2(116, 82), pick_name, _map_text_size(_title, pick_name, 22, 204.0), Color.WHITE, _title)
		_hits.append({"rect": sr, "id": "slot", "arg": k})
	_text(Vector2(24, 446), "ESCOLHE", 15, ACCENT)
	var list: Array = _ability_list()
	# Uma fila de cinco (Castle Siege) ou três filas de cinco (as 15 do MATA-MATA).
	var cols: int = mini(list.size(), 5)
	var rows: int = int(ceil(list.size() / float(maxi(cols, 1))))
	var tile: float = 126.0 if rows == 1 else 104.0
	var gap: float = (680.0 - tile * cols) / maxf(cols - 1, 1)
	for n in list.size():
		var id: String = list[n]
		var r := Rect2(Vector2(20 + (n % cols) * (tile + gap), 458 + (n / cols) * (tile + 10.0)), Vector2(tile, tile))
		var chosen: bool = picks.has(id)
		_box(r, Color(0.17, 0.21, 0.34) if chosen else CARD, Color.WHITE if id == focus else Color(1, 1, 1, 0.12), 16, 2 if id == focus else 1)
		var ic2: Texture2D = _icon(id)
		if ic2 != null:
			panel.draw_texture_rect(ic2, r.grow(-16), false)
		if chosen:
			var badge := r.position + Vector2(r.size.x - 18, 18)
			panel.draw_circle(badge, 13.0, ACCENT)
			_center(badge + Vector2(0, 6), str(picks.find(id) + 1), 16, UiKit.INK, _title)
		_hits.append({"rect": r, "id": "ability", "arg": id})
	var below: float = 458.0 + rows * (tile + 10.0) - 10.0
	var fi: Dictionary = SiegePowers.info(focus, overload)
	_text(Vector2(24, maxf(640.0, below + 46.0)), String(fi.get("name", focus)).to_upper(), 24, Color.WHITE, _title)
	panel.draw_multiline_string(_font, Vector2(24, maxf(672.0, below + 78.0)), String(fi.get("about", "")), HORIZONTAL_ALIGNMENT_LEFT, 672, 16, 8 if rows == 1 else 5, MUTED)

## As abilidades que se escolhem: as do MATA-MATA (as 15 de lá) ou as iniciais do Castle Siege.
func _ability_list() -> Array:
	return SiegePowers.BRAWL if brawl else SiegePowers.INITIAL

## MAPA E OBJETIVO: os sete mapas em duas colunas, o objetivo, a versão sombria e o tempo (NEXUS).
func _tab_map(shown_objective: String, timed_nexus: bool, minutes: int) -> void:
	_text(Vector2(24, 244), "MAPA", 15, ACCENT)
	for k in MAPS.size():
		var m: Array = MAPS[k]
		var mr := Rect2(Vector2(20 + (k % 2) * 346, 256 + (k / 2) * 96), Vector2(334, 84))
		var on: bool = map_id == String(m[0])
		_box(mr, Color(0.17, 0.21, 0.34) if on else CARD, ACCENT if on else Color(1, 1, 1, 0.14), 14, 3 if on else 1)
		var title: String = String(m[1])
		var subtitle: String = String(m[3]) if twin and m.size() > 3 else String(m[2])
		_text(mr.position + Vector2(18, 38), title, _map_text_size(_title, title, 24, 260.0), Color.WHITE if on else MUTED, _title)
		_text(mr.position + Vector2(18, 64), subtitle, _map_text_size(_font, subtitle, 14, 290.0), Color("ffb86a") if twin else MUTED)
		if on:
			UiKit.check(panel, mr.position + Vector2(mr.size.x - 26, 26), ACCENT, 12.0)
		_hits.append({"rect": mr, "id": "map", "arg": String(m[0])})
	_text(Vector2(24, 668), "OBJETIVO", 15, ACCENT)
	for k in 2:
		var oid: String = ["sobrecarga", "cerco"][k]
		var orr := Rect2(Vector2(20 + k * 346, 680), Vector2(334, 100))
		var on_o: bool = shown_objective == oid
		_box(orr, Color(0.17, 0.21, 0.34) if on_o else CARD, ACCENT if on_o else Color(1, 1, 1, 0.14), 14, 3 if on_o else 1)
		_text(orr.position + Vector2(18, 42), ["SOBRECARGA", "CERCO"][k], 24, Color.WHITE if on_o else MUTED, _title)
		_text(orr.position + Vector2(18, 72), ["leva a Carga ao núcleo · %d min" % (minutes if timed_nexus else 5), "parte o castelo todo · 10 min"][k], 14, ACCENT if on_o else MUTED)
		if on_o:
			UiKit.check(panel, orr.position + Vector2(orr.size.x - 26, 26), ACCENT, 12.0)
		_hits.append({"rect": orr, "id": "objective", "arg": oid})
	# O gémeo do mapa (outra hora e outro ambiente) e, no NEXUS com SOBRECARGA, o tempo.
	var tr := Rect2(Vector2(20, 800), Vector2(334.0 if timed_nexus else 680.0, 96))
	_box(tr, Color(0.27, 0.16, 0.24) if twin else CARD, Color("ffb86a") if twin else Color(1, 1, 1, 0.14), 14, 2 if twin else 1)
	_text(tr.position + Vector2(18, 42), "VERSÃO SOMBRIA: SIM" if twin else "VERSÃO SOMBRIA: NÃO", 22, Color.WHITE if twin else MUTED, _title)
	_text(tr.position + Vector2(18, 70), "outra hora, outro ambiente", 14, Color("ffb86a") if twin else MUTED)
	_hits.append({"rect": tr, "id": "twin", "arg": null})
	if timed_nexus:
		_key(Rect2(Vector2(366, 800), Vector2(334, 96)), "TEMPO · %d MIN" % minutes, "duration", ACCENT, 24)
	if _room_map() == "nexus":
		_text(Vector2(24, 930), "EQUIPAS", 15, ACCENT)
		for k in 2:
			var n: int = [3, 5][k]
			var er := Rect2(Vector2(20 + k * 346, 942), Vector2(334, 90))
			var on_e: bool = _room_teams() == n
			_box(er, Color(0.17, 0.21, 0.34) if on_e else CARD, ACCENT if on_e else Color(1, 1, 1, 0.14), 14, 3 if on_e else 1)
			_text(er.position + Vector2(18, 42), "%d CONTRA %d" % [n, n], 24, Color.WHITE if on_e else MUTED, _title)
			_text(er.position + Vector2(18, 70), ["tu e 2 bots contra 3", "tu e 4 bots contra 5"][k], 14, ACCENT if on_e else MUTED)
			if on_e:
				UiKit.check(panel, er.position + Vector2(er.size.x - 26, 26), ACCENT, 12.0)
			_hits.append({"rect": er, "id": "teams", "arg": n})

## As opções numa folha que sobe de baixo; tocar fora fecha-a.
func _draw_sheet() -> void:
	var h: float = _h
	panel.draw_rect(Rect2(Vector2(-TALL_W, -h), Vector2(TALL_W * 3.0, h * 3.0)), Color(0, 0, 0, 0.6))
	var top: float = h - 560.0
	_box(Rect2(Vector2(0, top), Vector2(TALL_W, 620)), Color(0.06, 0.08, 0.14, 0.99), Color(ACCENT, 0.5), 26, 2)
	_text(Vector2(28, top + 58), "OPÇÕES", 30, Color.WHITE, _title)
	var close_c := Vector2(662, top + 46)
	panel.draw_circle(close_c, 28.0, CARD)
	panel.draw_line(close_c + Vector2(-9, -9), close_c + Vector2(9, 9), Color.WHITE, 3.5, true)
	panel.draw_line(close_c + Vector2(9, -9), close_c + Vector2(-9, 9), Color.WHITE, 3.5, true)
	_hits.append({"rect": Rect2(close_c - Vector2(30, 30), Vector2(60, 60)), "id": "sheet_close", "arg": null})
	var dim := Color(1, 1, 1, 0.3)
	var rows := [
		["EDITAR BOTÕES DO JOGO", "edit", Color(1, 1, 1, 0.85)],
		["TIRO AUTO: %s" % ("SIM" if auto_fire else "NÃO"), "auto", Color("4ade80") if auto_fire else Color(1, 1, 1, 0.6)],
		["MIRAR AO DISPARAR: %s" % ("SIM" if fire_ads else "NÃO"), "fire_ads", Color("4ade80") if fire_ads else Color(1, 1, 1, 0.6)],
		["MODO LIVRE: ANDAR E VOAR NO MAPA", "free", Color(1, 1, 1, 0.85) if not _net_live() else dim],
		["MODO ESPECTADOR: VER 3 CONTRA 3", "spectate", Color("c084fc") if not _net_live() else dim],
	]
	for i in rows.size():
		_key(Rect2(Vector2(20, top + 92 + i * 88), Vector2(680, 76)), String(rows[i][0]), String(rows[i][1]), rows[i][2], 20)
	_hits.append({"rect": Rect2(Vector2(-TALL_W, -h), Vector2(TALL_W * 3.0, h + top)), "id": "sheet_close", "arg": null})

## A sala da rede ao alto: criar a sala (P1) ou entrar numa (P2), pelas salas encontradas ou pelo IP.
func _draw_net_tall() -> void:
	var h: float = _h
	panel.draw_rect(Rect2(Vector2(-TALL_W, -h), Vector2(TALL_W * 3.0, h * 3.0)), Color(0, 0, 0, 0.6))
	var box := Rect2(Vector2(16, 40), Vector2(688, h - 80))
	_box(box, Color(0.05, 0.07, 0.13, 0.99), BLUE, 22, 3)
	var x := 44.0
	var y: float = box.position.y
	_text(Vector2(x, y + 58), "PVP NA REDE LOCAL", 30, Color.WHITE, _title)
	panel.draw_multiline_string(_font, Vector2(x, y + 88), "Os dois telemóveis na mesma rede Wi-Fi · tu e 2 bots (azul) contra o P2 e 2 bots (vermelho)", HORIZONTAL_ALIGNMENT_LEFT, 632, 14, 2, MUTED)
	_key(Rect2(Vector2(x - 4, y + 138), Vector2(640, 80)), "SALA ABERTA ✓" if net.is_host() else "CRIAR SALA", "net_host", Color("4ade80") if net.is_host() else ACCENT, 28)
	var lines: Array = ["Ficas o P1 (azul) e escolhes o mapa.", "O outro telemóvel carrega PVP NA REDE e entra na tua sala."]
	if net.is_host():
		lines = ["O teu IP: %s" % (net.my_ip if net.my_ip != "" else "sem rede Wi-Fi?"), "No outro telemóvel: PVP NA REDE e tocar na sala (ou escrever este IP)."]
	for k in lines.size():
		_text(Vector2(x, y + 256 + k * 26), String(lines[k]), _map_text_size(_font, String(lines[k]), 15, 632.0), Color.WHITE if net.is_host() and k == 0 else MUTED)
	var bottom: float = box.end.y
	if net.is_host():
		_text(Vector2(x, y + 360), "PARA O P2 ENTRAR", 18, ACCENT)
		_text(Vector2(x, y + 390), "No outro telemóvel: PVP NA REDE e tocar na sala.", 15, MUTED)
		_text(Vector2(x, y + 416), "Se não aparecer, escreve lá este IP:", 15, MUTED)
		_text(Vector2(x, y + 488), net.my_ip if net.my_ip != "" else "sem rede Wi-Fi", 52, Color.WHITE, _title)
		var dots: String = ".".repeat(1 + int(_clock * 2.0) % 3)
		_text(Vector2(x, y + 532), ("P2 ligado ✓" if net.connected else "À espera do P2" + dots), 20, Color("4ade80") if net.connected else ACCENT)
	else:
		_text(Vector2(x, y + 360), "ENTRAR NUMA SALA", 18, ACCENT)
		var n := 0
		for ip in net.rooms:
			if n >= 3:
				break
			_key(Rect2(Vector2(x - 4, y + 376 + n * 70), Vector2(640, 60)), "%s · %s" % [ip, String(net.rooms[ip].get("map", "")).to_upper()], "net_room", BLUE, 20, false, ip)
			n += 1
		if n == 0:
			_text(Vector2(x, y + 412), "À procura de salas nesta rede…", 15, MUTED)
		var iy: float = y + 620
		_text(Vector2(x, iy - 12), "OU ESCREVE O IP DO P1:", 14, MUTED)
		var ipr := Rect2(Vector2(x - 4, iy), Vector2(470, 64))
		_box(ipr, CARD, Color(1, 1, 1, 0.45), 14, 2)
		_text(ipr.position + Vector2(16, 44), ip_text + ("|" if int(_clock * 2.0) % 2 == 0 else ""), 28, Color.WHITE)
		_key(Rect2(Vector2(x + 478, iy), Vector2(162, 64)), "LIGAR", "net_join", ACCENT, 22)
		var keys := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", ".", "<"]
		var kw: float = (640.0 - 5.0 * 10.0) / 6.0
		for k in keys.size():
			var kr := Rect2(Vector2(x - 4 + (k % 6) * (kw + 10.0), iy + 80 + (k / 6) * 76), Vector2(kw, 66))
			_key(kr, "⌫" if keys[k] == "<" else String(keys[k]), "net_key", Color(1, 1, 1, 0.85), 26, false, keys[k])
	_text(Vector2(x, bottom - 112), net.status, _map_text_size(_font, String(net.status), 16, 632.0), Color("4ade80") if net.connected else Color("ffcf4a"))
	if net.is_host() or net.is_on():
		_key(Rect2(Vector2(x - 4, bottom - 92), Vector2(312, 68)), "SAIR DA SALA", "net_leave", Color("ff5a5a"), 20)
	_key(Rect2(Vector2(x + 324, bottom - 92), Vector2(316, 68)), "FECHAR", "net_close", Color(1, 1, 1, 0.85), 22)

## Uma tecla de cantos redondos: com aro na cor (ou cheia, como o JOGAR, com o lábio por baixo).
func _key(r: Rect2, label: String, id: String, color: Color, size: int = 20, filled: bool = false, arg = null) -> void:
	if filled:
		_box(Rect2(r.position + Vector2(0, 6), r.size), UiKit.SUN_LIP, Color.TRANSPARENT, 18, 0)
		_box(r, color, Color.TRANSPARENT, 18, 0)
	else:
		_box(r, Color(0.08, 0.1, 0.18, 0.97), color, 18, 2)
	var f: Font = _title if size > 19 else _font
	var fit: int = _map_text_size(f, label, size, r.size.x - 20.0)
	_center(r.get_center() + Vector2(0, fit * 0.36), label, fit, UiKit.INK if filled else color, f)
	_hits.append({"rect": r, "id": id, "arg": arg})

## As duas teclas redondas do topo: a sala da rede (o Wi-Fi, com uma luz quando está aberta) e as opções.
func _round_key(c: Vector2, id: String, color: Color) -> void:
	panel.draw_circle(c, 32.0, Color(0.08, 0.1, 0.18, 0.97))
	panel.draw_arc(c, 31.0, 0.0, TAU, 40, color, 2.5, true)
	if id == "net":
		for i in 3:
			panel.draw_arc(c + Vector2(0, 10), 7.0 + i * 7.0, -PI * 0.78, -PI * 0.22, 14, color, 3.0, true)
		panel.draw_circle(c + Vector2(0, 10), 3.5, color)
		if _net_live():
			panel.draw_circle(c + Vector2(22, -22), 7.0, Color("4ade80") if net.connected else ACCENT)
	else:
		for i in 8:
			var d := Vector2(cos(TAU * i / 8.0), sin(TAU * i / 8.0))
			panel.draw_line(c + d * 9.0, c + d * 17.0, color, 6.0, true)
		panel.draw_circle(c, 11.0, color)
		panel.draw_circle(c, 5.0, Color(0.08, 0.1, 0.18))
	_hits.append({"rect": Rect2(c - Vector2(32, 32), Vector2(64, 64)), "id": id, "arg": null})

## Uma caixa de cantos redondos (StyleBoxFlat), com aro opcional (feitas uma vez cada).
func _box(r: Rect2, fill: Color, rim: Color, radius: int, width: int) -> void:
	var key := "%s|%s|%d|%d" % [fill, rim, radius, width]
	var s: StyleBoxFlat = _styles.get(key)
	if s == null:
		s = StyleBoxFlat.new()
		s.bg_color = fill
		s.set_corner_radius_all(radius)
		s.corner_detail = 8
		s.anti_aliasing = true
		if width > 0 and rim.a > 0.0:
			s.border_color = rim
			s.set_border_width_all(width)
		_styles[key] = s
	s.draw(panel.get_canvas_item(), r)

## O recorte da câmara e a barra de gestos (em unidades do ecrã): x = em cima, y = em baixo.
func _insets(s: Vector2) -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var screen: Vector2i = DisplayServer.window_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if screen.y <= 0 or safe.size.y <= 0:
		return Vector2.ZERO
	return Vector2(maxf(0, safe.position.y), maxf(0, screen.y - safe.end.y)) * (s.y / screen.y)

## O telemóvel deitado (para editar os botões do jogo) ou de volta ao alto.
static func _rotate(landscape: bool) -> void:
	if not OS.has_feature("mobile"):
		return
	DisplayServer.screen_set_orientation(DisplayServer.SCREEN_LANDSCAPE if landscape else int(ProjectSettings.get_setting("display/window/handheld/orientation", DisplayServer.SCREEN_PORTRAIT)))

## O mapa e as equipas que contam: na rede, os da sala (escolhe-os o P1).
func _room_map() -> String:
	return String(net.room.get("map", map_id)) if _net_live() and net.is_client() else map_id

func _room_teams() -> int:
	return int(net.room.get("teams", 3)) if _net_live() and net.is_client() else teams

static func _map_card(index: int) -> Rect2:
	var pitch := 624.0 / MAPS.size()
	return Rect2(Vector2(640.0 + index * pitch, 38), Vector2(pitch - 4.0, 50))

static func _map_text_size(font: Font, value: String, preferred: int, available: float) -> int:
	var size := preferred
	while size > 7 and font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > available:
		size -= 1
	return size

## A linha da sala por baixo do título.
func _net_line() -> String:
	if not net.connected:
		return ("PVP NA REDE · SALA ABERTA (IP %s) · À ESPERA DO P2" % net.my_ip) if net.is_host() else ("PVP NA REDE · %s" % net.status)
	var who: String = "P2" if net.is_host() else "P1"
	var their: String = String(Skins.CATALOG[int(net.other.skin)].name) if int(net.other.skin) >= 0 and int(net.other.skin) < Skins.CATALOG.size() else "?"
	var state: String = "PRONTO" if bool(net.other.ready) else "A ESCOLHER"
	var tail: String = "" if net.is_host() else " · O MAPA É ESCOLHIDO PELO P1"
	return "PVP NA REDE · %s LIGADO: %s · %s%s" % [who, their.to_upper(), state, tail]

## O painel da rede: criar a sala (P1) ou entrar numa (P2), pelas salas encontradas ou pelo IP.
func _draw_net() -> void:
	panel.draw_rect(Rect2(Vector2(-SHEET.x, -SHEET.y), SHEET * 3.0), Color(0, 0, 0, 0.6))
	var box := Rect2(Vector2(170, 64), Vector2(940, 600))
	panel.draw_rect(box, Color(0.05, 0.07, 0.13, 0.99))
	panel.draw_rect(box, BLUE, false, 3.0)
	_text(Vector2(200, 112), "PVP NA REDE LOCAL", 28, Color.WHITE, _title)
	_text(Vector2(200, 140), "Os dois telemóveis na mesma rede Wi-Fi · tu e 2 bots (azul) contra o P2 e 2 bots (vermelho)", 13, MUTED)
	# Esquerda: criar a sala aqui.
	_button(Rect2(Vector2(200, 166), Vector2(400, 72)), "SALA ABERTA ✓" if net.is_host() else "CRIAR SALA", "net_host", Color("4ade80") if net.is_host() else ACCENT, 26)
	var lines: Array = ["Ficas o P1 (azul) e escolhes o mapa.", "O outro telemóvel carrega PVP NA REDE", "e entra na tua sala."]
	if net.is_host():
		lines = ["O teu IP: %s" % (net.my_ip if net.my_ip != "" else "sem rede Wi-Fi?"), "No outro telemóvel: PVP NA REDE e tocar", "na sala (ou escrever este IP)."]
	for k in lines.size():
		_text(Vector2(200, 272 + k * 24), String(lines[k]), 15, Color.WHITE if net.is_host() and k == 0 else MUTED)
	if net.is_host():
		# Com a sala aberta aqui: o IP em grande, para o outro telemóvel o escrever se não a vir.
		_text(Vector2(660, 186), "PARA O P2 ENTRAR", 18, ACCENT)
		_text(Vector2(660, 222), "No outro telemóvel: PVP NA REDE e tocar na sala.", 14, MUTED)
		_text(Vector2(660, 246), "Se não aparecer, escreve lá este IP:", 14, MUTED)
		_text(Vector2(660, 318), net.my_ip if net.my_ip != "" else "sem rede Wi-Fi", 46, Color.WHITE, _title)
		var dots: String = ".".repeat(1 + int(_clock * 2.0) % 3)
		_text(Vector2(660, 372), ("P2 ligado ✓" if net.connected else "À espera do P2" + dots), 18, Color("4ade80") if net.connected else ACCENT)
		_text(Vector2(200, 596), net.status, 16, Color("4ade80") if net.connected else Color("ffcf4a"))
		_button(Rect2(Vector2(700, 600), Vector2(210, 50)), "SAIR DA SALA", "net_leave", Color("ff5a5a"), 16)
		_button(Rect2(Vector2(930, 600), Vector2(160, 50)), "FECHAR", "net_close", Color(1, 1, 1, 0.85), 18)
		return
	# Direita: as salas encontradas na rede e o IP à mão.
	_text(Vector2(660, 186), "ENTRAR NUMA SALA", 18, ACCENT)
	var n := 0
	for ip in net.rooms:
		if n >= 3:
			break
		_button(Rect2(Vector2(660, 200 + n * 54), Vector2(420, 46)), "%s · %s" % [ip, String(net.rooms[ip].get("map", "")).to_upper()], "net_room", BLUE, 17)
		_hits[-1]["arg"] = ip
		n += 1
	if n == 0:
		_text(Vector2(660, 226), "À procura de salas nesta rede…", 14, MUTED)
	_text(Vector2(660, 378), "OU ESCREVE O IP DO P1:", 13, MUTED)
	var ipr := Rect2(Vector2(660, 388), Vector2(300, 46))
	panel.draw_rect(ipr, CARD)
	panel.draw_rect(ipr, Color(1, 1, 1, 0.45), false, 2.0)
	_text(ipr.position + Vector2(12, 32), ip_text + ("|" if int(_clock * 2.0) % 2 == 0 else ""), 22, Color.WHITE)
	_button(Rect2(Vector2(970, 388), Vector2(110, 46)), "LIGAR", "net_join", ACCENT, 18)
	var keys := ["1", "2", "3", "4", "5", "6", "7", "8", "9", "0", ".", "<"]
	for k in keys.size():
		var kr := Rect2(Vector2(660 + (k % 6) * 70, 444 + (k / 6) * 48), Vector2(64, 42))
		_button(kr, "⌫" if keys[k] == "<" else String(keys[k]), "net_key", Color(1, 1, 1, 0.85), 20)
		_hits[-1]["arg"] = keys[k]
	# Em baixo: como está, sair da sala e fechar o painel.
	_text(Vector2(200, 596), net.status, 16, Color("4ade80") if net.connected else Color("ffcf4a"))
	if net.is_on():
		_button(Rect2(Vector2(700, 600), Vector2(210, 50)), "SAIR DA SALA", "net_leave", Color("ff5a5a"), 16)
	_button(Rect2(Vector2(930, 600), Vector2(160, 50)), "FECHAR", "net_close", Color(1, 1, 1, 0.85), 18)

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

## O modo da partida, com os robôs por equipa do jogo que abriu este ecrã (3 contra 3 na cena).
func _mode_line() -> String:
	if brawl:
		return "MATA-MATA · 10 ROBÔS · TODOS CONTRA TODOS"
	if _net_live():
		return "%d CONTRA %d · PVP NA REDE" % [_room_teams(), _room_teams()] if _room_map() == "nexus" else "3 CONTRA 3 · PVP NA REDE"
	var game := get_parent()
	var n: int = int(game.get("team_size")) if game != null and game.get("team_size") != null else 2
	if n >= 2 and _room_map() == "nexus" and teams == 5:
		return "5 CONTRA 5 · TU E QUATRO BOTS CONTRA CINCO BOTS"
	match n:
		2:
			return "2 CONTRA 2 · TU E UM BOT CONTRA DOIS BOTS"
		3:
			return "3 CONTRA 3 · TU E DOIS BOTS CONTRA TRÊS BOTS"
	return "%d CONTRA %d" % [n, n]
