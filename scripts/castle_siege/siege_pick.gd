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
var picks: Array = SiegePowers.STARTER.duplicate()
var slot: int = 0                 # o lugar que a próxima abilidade escolhida ocupa
var focus: String = "gancho"      # a abilidade de que se lê a descrição
var editor                        # o editor de botões, quando aberto
var auto_fire: bool = false       # opção: TIRO AUTOMÁTICO
var fire_ads: bool = true          # opção: MIRAR AO DISPARAR
var nexus_minutes := 10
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
	map_id = String(options.get("map", "arena"))
	twin = bool(options.get("gemeo", false))
	objective = String(options.get("objetivo", "sobrecarga"))
	if not objective in ["sobrecarga", "cerco"]:
		objective = "sobrecarga"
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
	if String(h.id).begins_with("net"):
		_net_act(h)
		return
	if _net_live():
		match String(h.id):
			"map", "twin", "objective", "duration":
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
		"auto", "fire_ads", "twin", "free":
			_ui_sound("toggle_001")
		"robot", "slot", "ability", "map", "objective":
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
		"duration":
			var durations := SiegeOverload.NEXUS_DURATIONS
			nexus_minutes = durations[(durations.find(nexus_minutes) + 1) % durations.size()]
			SiegeControls.save_option("nexus_minutes", nexus_minutes)
			if _net_live() and net.is_host():
				net.set_room(map_id, twin, objective, nexus_minutes)
		"map":
			map_id = String(h.arg)
			SiegeControls.save_option("map", map_id)
			if _net_live() and net.is_host():
				net.set_room(map_id, twin, objective, nexus_minutes)
		"twin":
			twin = not twin
			SiegeControls.save_option("gemeo", twin)
			if _net_live() and net.is_host():
				net.set_room(map_id, twin, objective, nexus_minutes)
		"objective":
			objective = String(h.arg)
			SiegeControls.save_option("objetivo", objective)
			if _net_live() and net.is_host():
				net.set_room(map_id, twin, objective, nexus_minutes)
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
			if not net.is_on():
				net.search()
			if ip_text == "" and net.my_ip.count(".") == 3:
				var p: PackedStringArray = net.my_ip.split(".")
				ip_text = "%s.%s.%s." % [p[0], p[1], p[2]]
		"net_host":
			if not net.is_host() and net.host_room():
				net.set_room(map_id, twin, objective, nexus_minutes)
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
	var list: Array = SiegePowers.INITIAL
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
	if _net_live():
		return "3 CONTRA 3 · PVP NA REDE"
	var game := get_parent()
	var n: int = int(game.get("team_size")) if game != null and game.get("team_size") != null else 2
	match n:
		2:
			return "2 CONTRA 2 · TU E UM BOT CONTRA DOIS BOTS"
		3:
			return "3 CONTRA 3 · TU E DOIS BOTS CONTRA TRÊS BOTS"
	return "%d CONTRA %d" % [n, n]
