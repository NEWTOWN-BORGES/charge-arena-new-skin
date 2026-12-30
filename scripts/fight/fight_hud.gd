extends Control
## O ecrã da LUTA: a vida das duas equipas, a energia, as trocas, o combo e os comandos. No telemóvel, a alavanca à esquerda (aparece
## onde pousas o polegar) e os botões à direita, com o ataque ao meio; ao alto e deitado. Tocar num suporte chama-o; mantê-lo carregado
## faz dele o líder. No PC, o teclado: WASD, J ataque, K salto, L investida, I disparo, U e O abilidades, P ultimate, H guarda, N energia,
## Q e E suportes (com SHIFT, muda de líder), R desperta. Na sala de treino, T a ultimate dos três e B o que o boneco faz.

const Rules = preload("res://scripts/fight/fight_rules.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const MapKey = preload("res://scripts/ui/map_key.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const INK := Color(0.05, 0.05, 0.08, 0.62)
const PALE := Color("f3f4f1")
const BLUE := Color("35bff2")
const RED := Color("f4505f")
const SUN := Color("ffcf48")
const SHEET := preload("res://art/ui/icones/taticos.png")
const CELL := 160.0
const CELLS := ["visor", "salto", "molotov", "fumo", "orbital", "gravidade", "muro_vivo", "cura", "muro_ferro", "couraca", "piscar", "armadilha", "torre", "clarao", "arpeu", "barril", "abalo", "contas",
	"soco", "pontape", "guarda", "troca", "corrida", "aura", "suporte", "mudar", "pulo", "poder", "cadeia", "coroa", "kunai"]
const HOLD_LEAD := 0.42                # segundos a carregar num suporte para ele passar a líder
const HURT := 0.85                     # quanto dura um número a saltar

var game
var touch := false
var unit := 7.2
var keys := {}                         # nome -> [centro, raio]
var stick := Vector2.ZERO
var stick_r := 90.0
var _roles := {}                       # dedo -> o que faz
var _stick_at := Vector2.ZERO
var _push := Vector2.ZERO
var _press_t := {}                     # suporte carregado -> há quanto tempo
var _menu: Control
var _faces := {}
var _clock := 0.0
var _said := ""
var _said_t := 0.0
var _words: Array = [["", 0.0], ["", 0.0]]        # por equipa: a palavra curta (TROCA!, GUARDA QUEBRADA) e o tempo
var _names: Array = [["", 0.0, Color.WHITE], ["", 0.0, Color.WHITE]]
var _combo_kick := 0.0
var _card := {}
var _round := 0
var _round_t := 0.0
var _poor_t := 0.0
var _flash := Color(1, 1, 1, 0)
var _night := 0.0
var _pulse := 0.0
var _pulse_tone := Color.WHITE
var _bars := 0.0                       # as barras de cinema
var _mark_kick := 0.0
var _hold := -1.0                      # há quanto tempo se mantém o ATAQUE (-1: não)
var _film := 0.0                       # e as finas, de um plano a meio da luta: segundos que faltam
var _in_scene := false
var _help_t := [0.0, 0.0, 0.0]
var _dazzle := 0.0
var _edge: GradientTexture2D
var _slot := 0                         # no menu: qual dos três se está a escolher
var _hurts: Array = []                 # na sala de treino, os números que saltam do boneco: {at, text, t, big, x}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	touch = OS.has_feature("mobile") or OS.has_environment("FPS_TOQUE")
	MapKey.icon_filter(self)
	_edge = GradientTexture2D.new()
	_edge.width = 128
	_edge.height = 128
	_edge.fill = GradientTexture2D.FILL_RADIAL
	_edge.fill_from = Vector2(0.5, 0.5)
	_edge.fill_to = Vector2(1.06, 0.5)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.5, 1.0])
	g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 1)])
	_edge.gradient = g
	get_viewport().size_changed.connect(_fit)
	_fit()

func _fit() -> void:
	if size != get_viewport_rect().size and not _roles.is_empty():
		release_inputs()
	size = get_viewport_rect().size
	place_keys()
	if game == null or _menu == null:
		return
	if game.phase == "menu":
		room_changed()
	elif game.phase == "fim":
		show_result(game._winner == game.my_team)
	elif game.paused or game.netted():
		show_pause(true, _menu.has_meta("ajuda"))

func tall() -> bool:
	return size.y > size.x

func place_keys() -> void:
	unit = minf(size.x, size.y) / 100.0
	var u := unit
	var safe: Vector4 = UiKit.safe_margins(size)
	var l := safe.x + 3.0 * u
	var r := size.x - safe.z - 3.0 * u
	var b := size.y - safe.w - 3.0 * u
	stick_r = 13.0 * u
	if tall():
		stick = Vector2(l + 20 * u, b - 34 * u)
		keys = {
			"ataque": [Vector2(r - 15 * u, b - 30 * u), 11.0 * u], "salto": [Vector2(r - 9 * u, b - 52 * u), 7.4 * u], "investida": [Vector2(r - 30 * u, b - 50 * u), 7.4 * u],
			"disparo": [Vector2(r - 39 * u, b - 33 * u), 6.8 * u], "guarda": [Vector2(r - 35 * u, b - 14 * u), 7.8 * u], "energia": [Vector2(r - 14 * u, b - 8 * u), 7.0 * u],
			"a": [Vector2(r - 14 * u, b - 70 * u), 7.4 * u], "b": [Vector2(r - 33 * u, b - 68 * u), 7.4 * u], "ult": [Vector2(r - 22 * u, b - 88 * u), 8.6 * u],
			"desperta": [Vector2(l + 20 * u, b - 62 * u), 9.0 * u],
		}
	else:
		stick = Vector2(l + 23 * u, b - 27 * u)
		keys = {
			"ataque": [Vector2(r - 19 * u, b - 25 * u), 11.5 * u], "salto": [Vector2(r - 8 * u, b - 48 * u), 7.4 * u], "investida": [Vector2(r - 27 * u, b - 48 * u), 7.4 * u],
			"disparo": [Vector2(r - 41 * u, b - 33 * u), 6.8 * u], "guarda": [Vector2(r - 41 * u, b - 13 * u), 8.0 * u], "energia": [Vector2(r - 5 * u, b - 8 * u), 6.6 * u],
			"a": [Vector2(r - 58 * u, b - 22 * u), 7.2 * u], "b": [Vector2(r - 57 * u, b - 41 * u), 7.2 * u], "ult": [Vector2(r - 44 * u, b - 55 * u), 8.6 * u],
			"desperta": [Vector2(l + 50 * u, b - 14 * u), 9.0 * u],
		}
	keys["pausa"] = [Vector2(size.x * 0.5, safe.y + 20.0 * u), 4.2 * u]
	if game != null and game.drill:
		# Sem relógio, a pausa sobe para o lugar dele; o despertar e a ultimate dos três estão sempre à mão.
		keys["pausa"][0].y = safe.y + 6.4 * u
		keys["desperta"][1] = 6.8 * u
		keys["equipa"] = [keys["ult"][0] + (Vector2(-17.0, -1.0) if tall() else Vector2(-15.5, -4.5)) * u, 5.8 * u]
		keys["habito"] = [_habit_spot(u), 6.6 * u]
	if game != null and not game.sides.is_empty():
		var n := 0
		for slot in 3:
			if slot != game.sides[game.my_team].lead:
				keys["s%d" % slot] = [Vector2(l + (7 + n * 15) * u, (safe.y + 33 * u) if tall() else (safe.y + 30 * u)), 6.4 * u]
				n += 1
	queue_redraw()

func key_at(at: Vector2) -> String:
	if keys.has("habito"):
		var distance := (at - _habit_spot(unit)).abs()
		if distance.x <= 10.0 * unit and distance.y <= 3.2 * unit:
			return "habito"
	var best := ""
	var near := 1.18
	for name_ in keys:
		if name_ == "desperta" and not game.can_awake(game.my_team):
			continue
		var far: float = at.distance_to(keys[name_][0]) / float(keys[name_][1])
		if far < near:
			near = far
			best = name_
	return best

# ---- os dedos e as teclas

## Uma mudança de ecrã pode consumir o evento de largar o dedo.
func release_inputs() -> void:
	_roles.clear()
	_press_t.clear()
	_hold = -1.0
	_push = Vector2.ZERO
	if game == null or game.pilots.is_empty():
		return
	if game.netted():
		game.net.stick(Vector3.ZERO, Vector2.ZERO, false, false)
	elif game.brain_of(game.my_team) == null:
		var f = game.leader(game.my_team)
		f.go = Vector3.ZERO
		f.lean = Vector2.ZERO
		f.guarding = false
		f.charging = false

## Os avisos e as imagens do golpe pertencem à ronda anterior, mesmo que se
## tenha saído a meio da animação. Os relógios das formas vivem na equipa.
func reset_round() -> void:
	release_inputs()
	_hurts.clear()
	_card.clear()
	_round_t = 0.0
	_said_t = 0.0
	_poor_t = 0.0
	_flash.a = 0.0
	_night = 0.0
	_dazzle = 0.0
	_pulse = 0.0
	_mark_kick = 0.0
	_combo_kick = 0.0
	_film = 0.0
	_bars = 0.0
	_in_scene = false
	_help_t.fill(0.0)
	for team in 2:
		_words[team][1] = 0.0
		_names[team][1] = 0.0

func _input(event: InputEvent) -> void:
	if game == null or game.phase in ["menu", "fim"] or game.pilots.is_empty():
		return
	if game.paused or (_menu != null and game.netted()):
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE, KEY_BACK]:
			game.pause(false)
			get_viewport().set_input_as_handled()
		return
	if _in_scene:
		if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode in [KEY_ESCAPE, KEY_BACK]:
			game.pause(true)
			get_viewport().set_input_as_handled()
		return
	if event is InputEventScreenTouch and touch:
		if event.pressed and not event.canceled:
			var key := key_at(event.position)
			# Um segundo toque ao lado do polegar não pode roubar a alavanca.
			if key == "" and not _roles.values().has("alavanca") and event.position.x < size.x * 0.48 and event.position.y > size.y * 0.36:
				key = "alavanca"
				_stick_at = event.position if event.position.distance_to(stick) < stick_r * 2.4 else stick
			var held := _roles.values().has(key)
			_roles[event.index] = key
			if not held or key not in ["s0", "s1", "s2", "guarda", "energia"]:
				_do(key, true)
		else:
			var key: String = _roles.get(event.index, "")
			_roles.erase(event.index)
			if not _roles.values().has(key):
				if event.canceled and key in ["s0", "s1", "s2"]:
					_press_t.erase(int(key.right(1)))
				else:
					_do(key, false)
		get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and touch:
		if _roles.get(event.index, "") == "alavanca":
			var off: Vector2 = (event.position - _stick_at) / stick_r
			_push = Vector2(off.x, -off.y).limit_length(1.0) if off.length() > 0.14 else Vector2.ZERO
	elif event is InputEventKey and not event.echo:
		_key(event)

func _do(key: String, on: bool) -> void:
	var f = game.leader(game.my_team)
	match key:
		"alavanca":
			if not on:
				_push = Vector2.ZERO
		"guarda":
			if not game.netted():
				f.guarding = on
			if on:
				game.order("guarda")
		"energia":
			if not game.netted():
				f.charging = on
			if on:
				game.order("energia")
		"pausa":
			if on:
				game.pause(true)
		"desperta":
			if on:
				game.order("desperta")
		"equipa":
			if on and game.drill:
				game.crown()
		"habito":
			if on and game.drill:
				game.teach(game.habit + 1)
		"s0", "s1", "s2":
			if on:
				# A levar, um toque basta: ele vem buscar-te.
				if game.netted() and f.trapped():
					game.order("resgate" + key.right(1))
				elif game.netted() or not game.rescue(game.my_team, int(key.right(1))):
					_press_t[int(key.right(1))] = 0.0
			elif _press_t.has(int(key.right(1))):
				_press_t.erase(int(key.right(1)))
				game.order("apoio" + key.right(1))
		"":
			pass
		_:
			if key == "ataque":
				_hold = 0.0 if on else -1.0
			if on:
				game.order(key)
				if OS.has_feature("android"):
					Input.vibrate_handheld(8, 0.2)

func _key(event: InputEventKey) -> void:
	var on := event.pressed
	var what: String = {KEY_J: "ataque", KEY_K: "salto", KEY_SPACE: "salto", KEY_L: "investida", KEY_I: "disparo", KEY_U: "a", KEY_O: "b", KEY_P: "ult", KEY_H: "guarda", KEY_N: "energia", KEY_R: "desperta", KEY_T: "equipa", KEY_B: "habito"}.get(event.physical_keycode, "")
	if what != "":
		_do(what, on)
		return
	match event.physical_keycode:
		KEY_Q, KEY_E:
			if on:
				var free: Array = [0, 1, 2].filter(func(k): return k != game.sides[game.my_team].lead)
				var slot: int = free[0 if event.physical_keycode == KEY_Q else 1]
				if event.shift_pressed:
					game.order("lider%d" % slot)
				else:
					game.order("apoio%d" % slot)
		KEY_ESCAPE, KEY_BACK:
			if on:
				game.pause(true)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and game != null:
		if game.phase == "menu" and (_rooms or game.net.role != ""):
			_leave_room()
		elif game.phase in ["menu", "fim"]:
			game.quit_match()
		else:
			game.pause(_menu == null)
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and game != null and not game.pilots.is_empty():
		release_inputs()
		if game.phase in ["luta", "cena", "entra"] and OS.has_feature("mobile") and _menu == null:
			game.pause(true)

# ---- o braço de ferro

func lock_starts() -> void:
	_mark_kick = 1.0

## Quem está a ganhar, e o ATAQUE a pedir dedos.
func _draw_lock(u: float) -> void:
	var lean: float = game.lock.lean * (1.0 if game.my_team == 0 else -1.0)
	var w := (62.0 if not tall() else 74.0) * u
	var h := 4.6 * u
	var at := Vector2(size.x * 0.5 - w * 0.5, size.y * (0.76 if not touch else 0.25))
	if touch and keys.has("pausa"):
		at.y = maxf(at.y, keys.pausa[0].y + 13.0 * u)
	var beat := 1.0 + 0.10 * sin(_clock * 26.0)
	_slab(at.x - 0.8 * u, at.y - 0.8 * u, w + 1.6 * u, h + 1.6 * u, h * 0.4, Color(0.03, 0.04, 0.08, 0.85))
	var cut := w * (0.5 + 0.5 * lean)
	_slab(at.x, at.y, cut, h, h * 0.35, BLUE)
	_slab(at.x + cut, at.y, w - cut, h, h * 0.35, RED)
	draw_circle(at + Vector2(cut, h * 0.5), h * 0.72 * beat, Color.WHITE)
	words(tr("CARREGA NO ATAQUE!"), at + Vector2(w * 0.5, -4.2 * u), 5.4 * u * beat, SUN, true)
	if touch and keys.has("ataque"):
		var spot: Array = keys["ataque"]
		draw_arc(spot[0], float(spot[1]) * (1.12 + 0.12 * absf(sin(_clock * 13.0))), 0.0, TAU, 40, SUN, 0.9 * u, true)

## A última marca que cabia já lá está.
func marked(_team: int) -> void:
	_mark_kick = 1.0

func finisher(team: int, many: int, kinds: int) -> void:
	_hold = -1.0
	_word(team, tr("REMATE") if kinds < 2 else (tr("REMATE A DOIS") if kinds == 2 else tr("REMATE A TRÊS")))
	_combo_kick = 0.4 + 0.2 * many

func _word(team: int, text: String) -> void:
	flash_word(team, text)

func _process(dt: float) -> void:
	if game != null and game.paused:
		return
	_clock += dt
	_mark_kick = maxf(_mark_kick - dt * 2.0, 0.0)
	if _hold >= 0.0 and game != null and not game.paused and game.phase == "luta" and not game.pilots.is_empty():
		# Manter o ATAQUE: o próximo golpe que entrar dá passagem ao REMATE.
		_hold += dt
		if _hold > game.marks.HOLD and game.marks.many(game.leader(1 - game.my_team)) > 0:
			game.order("remate")
	_said_t -= dt
	_round_t -= dt
	_poor_t -= dt
	_combo_kick = maxf(_combo_kick - dt * 5.0, 0.0)
	_flash.a = maxf(_flash.a - dt * 3.4, 0.0)
	_night = maxf(_night - dt, 0.0)
	_pulse = maxf(_pulse - dt * 2.2, 0.0)
	_dazzle = maxf(_dazzle - dt, 0.0)
	_film = maxf(_film - dt, 0.0)
	_bars = move_toward(_bars, 1.0 if _in_scene else (0.62 if _film > 0.16 else 0.0), dt * 6.0)
	for k in 2:
		_words[k][1] -= dt
		_names[k][1] -= dt
	for k in 3:
		_help_t[k] = maxf(_help_t[k] - dt, 0.0)
	if not _hurts.is_empty():
		for h in _hurts:
			h.t += dt
		_hurts = _hurts.filter(func(h): return h.t < HURT)
	if not _card.is_empty():
		_card.t += dt
		if _card.t > 1.6:
			_card = {}
	if game != null and not _in_scene and _menu == null and not game.pilots.is_empty():
		var f = game.leader(game.my_team)
		if not touch:
			_push = Vector2(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)), int(Input.is_physical_key_pressed(KEY_W)) - int(Input.is_physical_key_pressed(KEY_S))).limit_length(1.0)
		if game.netted():
			game.net.stick(game.stick_world(_push), _push, _roles.values().has("guarda") or Input.is_physical_key_pressed(KEY_H), _roles.values().has("energia") or Input.is_physical_key_pressed(KEY_N))
		elif game.brain_of(game.my_team) == null:
			f.go = game.stick_world(_push)
			f.lean = _push
			f.guarding = _roles.values().has("guarda") or Input.is_physical_key_pressed(KEY_H)
			f.charging = _roles.values().has("energia") or Input.is_physical_key_pressed(KEY_N)
		for slot in _press_t.keys():
			_press_t[slot] += dt
			if _press_t[slot] > HOLD_LEAD:
				_press_t.erase(slot)
				game.order("lider%d" % slot)
	queue_redraw()

## As saídas que tens à mão enquanto levas: botão -> ícone.
func ways_out() -> Dictionary:
	var out := {}
	var f = game.leader(game.my_team)
	var s: Dictionary = game.sides[game.my_team]
	if game.phase != "luta" or not f.trapped() or game.brain_of(game.my_team) != null:
		return out
	if s.swaps >= 1.0:
		out["guarda"] = "troca"
	if s.free_wait <= 0.0 and s.energy >= Rules.FREE_COST:
		out["energia"] = "orbital"
	for slot in 3:
		if slot != s.lead and s.wait[slot] <= 0.0 and game.pilots[s.crew[slot]].state == "fora":
			out["s%d" % slot] = "suporte"
	return out

# ---- o que a partida diz

func shout(text: String, seconds := 0.9) -> void:
	_said = text
	_said_t = seconds

func flash_word(team: int, text: String) -> void:
	_words[team] = [text, 1.1]

func named(team: int, what: String) -> void:
	_names[team] = [tr(Rules.POWERS[what].nome), 1.2, Rules.tone(what)]

func helped(team: int, slot: int) -> void:
	if team == game.my_team:
		_help_t[slot] = 0.35

func new_leader(_team: int) -> void:
	place_keys()

func struck(team: int, _combo: int, _hurt: float) -> void:
	if team == game.my_team:
		_combo_kick = 1.0

## Quanto doeu este golpe, a saltar do sítio onde bateu.
func number(at: Vector3, hurt: float, big: bool) -> void:
	if _hurts.size() >= 16:
		_hurts.pop_front()
	_hurts.append({"at": at, "text": str(maxi(roundi(hurt), 1)), "t": 0.0, "big": big, "x": randf_range(-1.0, 1.0)})

func poor() -> void:
	_poor_t = 0.5

func round_card(number: int) -> void:
	_round = number
	_round_t = 2.3
	_card = {}

func ult_card(team: int, id: String, skin: int) -> void:
	_card = {"team": team, "id": id, "skin": skin, "t": 0.0}

func scene(on: bool) -> void:
	_in_scene = on
	if on:
		release_inputs()

func film(seconds: float) -> void:
	_film = seconds

func flash(color: Color, much: float) -> void:
	_flash = Color(color, much)

func night(seconds: float) -> void:
	_night = seconds

func pulse(tone: Color) -> void:
	_pulse = 1.0
	_pulse_tone = tone

func dazzle(seconds: float) -> void:
	_dazzle = seconds

# ---- desenho

func words(text: String, at: Vector2, px: float, color: Color, title := false, outline := true, side := 0) -> void:
	var font := UiKit.title_font() if title else UiKit.key_font()
	var s := maxi(int(px), 8)
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
	var base := at + Vector2([-wide * 0.5, 0.0, -wide][side], s * 0.36)
	if outline:
		draw_string_outline(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, maxi(int(px * 0.24), 3), Color(0.04, 0.04, 0.06, 0.8 * color.a))
	draw_string(font, base, text, HORIZONTAL_ALIGNMENT_LEFT, -1, s, color)

func icon(on: CanvasItem, id: String, at: Vector2, ink: Color, side: float) -> void:
	var cell := CELLS.find(id)
	if cell >= 0:
		on.draw_texture_rect_region(SHEET, Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), Rect2(cell % 6 * CELL, cell / 6 * CELL, CELL, CELL), ink)
	else:
		MapKey.draw_power(on, at, id, ink, side)

func _face(skin: int) -> Texture2D:
	if not _faces.has(skin):
		var path := "res://art/robots/portraits/cast_%d.png" % skin
		if Rules.FORMS.has(skin) and not ResourceLoader.exists(path):
			path = "res://art/robots/portraits/cast_%d.png" % Rules.base_of(skin)
		var face: Texture2D = load(path) if ResourceLoader.exists(path) else null
		# Alguns retratos do Faísca têm o topo quase todo transparente. Mede
		# uma só vez, sem recortar as antenas do modelo antigo.
		if face != null and skin in [7, 87]:
			var image := face.get_image()
			if image != null and (not image.is_compressed() or image.decompress() == OK):
				var used := image.get_used_rect()
				if used.position.y > image.get_height() * 0.24:
					var edge := image.get_height() - used.position.y + image.get_height() * 0.05
					var portrait := AtlasTexture.new()
					portrait.atlas = face
					portrait.region = Rect2((image.get_width() - edge) * 0.5, image.get_height() - edge, edge, edge)
					face = portrait
		_faces[skin] = face
	return _faces[skin]

## Uma moldura que se vai gastando à volta de um retângulo, a partir do meio de cima.
func _lap(r: Rect2, share: float, color: Color, thick: float) -> void:
	var top := Vector2(r.get_center().x, r.position.y)
	var path := [top, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y), r.position, top]
	var left := 2.0 * (r.size.x + r.size.y) * clampf(share, 0.0, 1.0)
	for k in 5:
		var long: float = path[k].distance_to(path[k + 1])
		if left > 0.0:
			draw_line(path[k], path[k].lerp(path[k + 1], minf(left / long, 1.0)), color, thick)
		left -= long

func _slab(x: float, y: float, w: float, h: float, skew: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x + skew, y), Vector2(x + w + skew, y), Vector2(x + w, y + h), Vector2(x, y + h)]), color)

func _draw() -> void:
	if game == null or game.phase == "menu" or game.pilots.is_empty():
		return
	var u := unit
	var mid := size * 0.5
	if _night > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.02, 0.0, 0.05, 0.62 * minf(_night * 3.0, 1.0)))
	if _pulse > 0.0:
		draw_texture_rect(_edge, Rect2(Vector2.ZERO, size), false, Color(_pulse_tone, _pulse * 0.8))
	var mine: Dictionary = game.sides[game.my_team]
	if mine.life < Rules.LIFE * 0.25 and game.phase == "luta":
		draw_texture_rect(_edge, Rect2(Vector2.ZERO, size), false, Color(0.9, 0.05, 0.1, 0.30 + 0.15 * sin(_clock * 6.0)))
	if game.me != null and game.me.state == "investida":
		_speed_lines(u)
	# As barras de cinema.
	if _bars > 0.0:
		var h := size.y * (0.10 if not tall() else 0.13) * _bars
		draw_rect(Rect2(0, 0, size.x, h), Color.BLACK)
		draw_rect(Rect2(0, size.y - h, size.x, h), Color.BLACK)
	if _flash.a > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), _flash)
	if _dazzle > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.99, 0.94, minf(_dazzle * 1.6, 0.92)))
	if not _in_scene and game.phase != "fim":
		_draw_side(game.my_team, 0, u)
		_draw_side(1 - game.my_team, 1, u)
		if game.drill:
			_draw_hurts(u)
			_draw_habit(u)
		else:
			_draw_clock(u)
		if touch and _menu == null and game.phase in ["luta", "entra", "ronda", "ko"]:
			_draw_keys(u)
		elif not touch:
			_draw_ways(u)
	if game.drill:
		_draw_tally(u)
	else:
		_draw_combo(u)
	_draw_words(u)
	if game.lock.on():
		_draw_lock(u)
	_draw_card(u)
	if _round_t > 0.0:
		_draw_round(u)
	if game.netted() and game.net.stall > 0.8:
		words(tr("À ESPERA DO RIVAL…"), Vector2(mid.x, size.y * 0.30), 5.0 * u, PALE, true)
	if _said_t > 0.0:
		var k := clampf(_said_t / 0.2, 0.0, 1.0)
		words(_said, Vector2(mid.x, size.y * 0.42), (17.0 if not tall() else 15.0) * u * (1.0 + 0.4 * (1.0 - k)), Color(SUN, k), true)

func _speed_lines(u: float) -> void:
	# Direções estáveis. Cada risco atravessa a margem e desaparece antes de voltar.
	var mid := size * 0.5
	var power := smoothstep(0.0, 0.075, game.me.t)
	for k in 18:
		var angle := TAU * (k + 0.24 * sin(k * 13.1)) / 18.0
		var ray := Vector2(cos(angle), sin(angle))
		var edge := minf(mid.x / maxf(absf(ray.x), 0.001), mid.y / maxf(absf(ray.y), 0.001))
		var phase := fposmod(game.me.t * 4.2 + k * 0.618, 1.0)
		var distance := edge * lerpf(0.77, 1.0, phase)
		var alpha := 0.16 * power * sin(PI * phase)
		draw_line(mid + ray * distance, mid + ray * edge, Color(1, 1, 1, alpha), (0.25 + 0.10 * cos(k * 3.8)) * u, true)

## Uma equipa: o líder, a vida (com o que acabou de perder a branco), a energia, as trocas e a barra da equipa.
func _draw_side(team: int, side: int, u: float) -> void:
	var s: Dictionary = game.sides[team]
	var f = game.leader(team)
	var safe: Vector4 = UiKit.safe_margins(size)
	var dir := 1.0 if side == 0 else -1.0
	var edge := safe.x + 2.0 * u if side == 0 else size.x - safe.z - 2.0 * u
	var top := safe.y + 2.4 * u
	var face_w := (12.0 if not tall() else 10.0) * u
	var wide := (size.x * 0.5 - 9.0 * u - (edge if side == 0 else size.x - edge) - face_w - 1.6 * u)
	var tone: Color = BLUE if team == game.my_team else RED
	# A cara do líder.
	var fx := edge if side == 0 else edge - face_w
	draw_rect(Rect2(fx, top, face_w, face_w * 1.12), Color(tone, 0.92))
	var face := _face(f.skin)
	if face != null:
		var part := face.get_size()
		draw_texture_rect_region(face, Rect2(fx, top, face_w, face_w * 1.12), Rect2(part.x * 0.12, 0, part.x * 0.76, part.x * 0.85), Color.WHITE)
	# As marcas do remate ficam no retrato em vez de taparem quem luta.
	var count: int = game.marks.many(f)
	for k in count:
		var dot := Vector2(fx + face_w * 0.5 + (k - (count - 1) * 0.5) * 2.8 * u, top + face_w * 1.12 - 1.65 * u)
		draw_circle(dot, 1.32 * u, Color("101629"), true, -1.0, true)
		draw_circle(dot, 0.94 * u, game.marks.colour(f, k), true, -1.0, true)
	if f.awake:
		# A moldura acesa é o tempo que a forma ainda dura; no fim pisca.
		var left: float = float(s.awake_t) / Rules.AWAKE_TIME
		_lap(Rect2(fx, top, face_w, face_w * 1.12), left, Color(f.shot.lerp(SUN, 0.35), 1.0 if left > 0.2 else 0.65 + 0.35 * sin(_clock * 14.0)), 0.9 * u)
	var x0 := edge + dir * (face_w + 1.6 * u)
	# A vida.
	var h := 4.0 * u
	var bar := func(y: float, tall_: float, share: float, color: Color, w: float) -> void:
		var skew := 1.2 * u * dir
		var len_: float = w * clampf(share, 0.0, 1.0)
		if len_ > 0.5:
			_slab(x0 if side == 0 else x0 - len_, y, len_, tall_, skew, color)
	bar.call(top, h, 1.0, Color(0.06, 0.06, 0.09, 0.78), wide)
	bar.call(top, h, s.shown / Rules.LIFE, Color(1, 1, 1, 0.85), wide)
	var life: float = s.life / Rules.LIFE
	bar.call(top, h, life, (Color("6fe37a") if life > 0.5 else (Color("ffc93a") if life > 0.25 else RED)), wide)
	bar.call(top, h * 0.36, life, Color(1, 1, 1, 0.26), wide)
	if not s.awoke and not f.awake and life > 0.0 and not game.drill:
		var ax: float = x0 + dir * wide * Rules.AWAKE_AT
		var peak := Vector2(ax + 1.2 * u * dir, top)
		var foot := Vector2(ax, top + h)
		draw_line(peak, foot, INK, 0.85 * u, true)
		draw_line(peak, foot, SUN, 0.44 * u, true)
	var label: String = game.called(f.skin)
	if f.awake and not game.drill:
		label += "  ·  %d s" % ceili(s.awake_t)
	var label_px := 2.7 * u
	var available := wide - 1.2 * u
	var measured := UiKit.title_font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, int(label_px)).x
	label_px *= minf(1.0, available / maxf(measured, 1.0))
	var strip := minf(wide, measured + 2.2 * u)
	_slab(x0 if side == 0 else x0 - strip, top + h, strip, 4.1 * u, 0.7 * u * dir, INK)
	words(label, Vector2(x0 + dir * 0.9 * u, top + h + 2.0 * u), label_px, PALE, true, true, 1 if side == 0 else 2)
	if game.drill and side == 1:
		return                                    # o boneco só tem vida
	# A energia, com a marca do que a ultimate custa.
	var ey := top + h + 4.4 * u
	bar.call(ey, 2.0 * u, 1.0, Color(0.06, 0.06, 0.09, 0.72), wide * 0.72)
	var full: bool = s.energy >= Rules.ULT_COST
	var poor: bool = team == game.my_team and _poor_t > 0.0 and fmod(_poor_t, 0.16) < 0.08
	bar.call(ey, 2.0 * u, s.energy / Rules.ENERGY, RED if poor else (Color("5fd4ff").lerp(Color.WHITE, 0.3 + 0.3 * sin(_clock * 7.0)) if full else Color("3aa8f0")), wide * 0.72)
	var ux: float = x0 + dir * wide * 0.72 * Rules.ULT_COST / Rules.ENERGY
	draw_line(Vector2(ux, ey), Vector2(ux, ey + 2.0 * u), Color(PALE, 0.8), 0.3 * u)
	# As trocas: quatro losangos.
	for k in Rules.SWAPS:
		var c := Vector2(x0 + dir * (1.2 + k * 3.0) * u, ey + 4.6 * u)
		var have: float = clampf(s.swaps - k, 0.0, 1.0)
		var r := 1.25 * u
		draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), Color("ffb84a") if have >= 1.0 else Color(0.35, 0.3, 0.22, 0.85))
		if have > 0.0 and have < 1.0:
			draw_arc(c, r * 1.2, -PI * 0.5, -PI * 0.5 + TAU * have, 14, Color("ffb84a", 0.8), 0.3 * u, true)
	# A barra dos três.
	var tx := x0 + dir * 15.0 * u
	var tw := wide * 0.72 - 15.0 * u
	if tw > 4.0 * u:
		var ready: bool = s.bar >= Rules.TEAM_COST
		_slab(tx if side == 0 else tx - tw, ey + 3.9 * u, tw, 1.3 * u, 0.5 * u * dir, Color(0.06, 0.06, 0.09, 0.72))
		var tl: float = tw * clampf(s.bar / Rules.TEAM_COST, 0.0, 1.0)
		if tl > 0.5:
			_slab(tx if side == 0 else tx - tl, ey + 3.9 * u, tl, 1.3 * u, 0.5 * u * dir, Color("ff8ad4") if not ready else Color("ff8ad4").lerp(Color.WHITE, 0.4 + 0.4 * sin(_clock * 9.0)))
	# As rondas ganhas.
	for k in Rules.TO_WIN if not game.drill else 0:
		var c := Vector2(size.x * 0.5 + (-1.0 if side == 0 else 1.0) * (2.4 + k * 3.4) * u, top + 11.0 * u)
		draw_circle(c, 1.2 * u, tone if k < s.wins else Color(0.1, 0.1, 0.12, 0.8))
		draw_arc(c, 1.2 * u, 0, TAU, 18, Color(PALE, 0.7), 0.25 * u, true)
	# Os suportes do rival, em pequeno.
	if side == 1:
		var n := 0
		for slot in 3:
			if slot == s.lead:
				continue
			var c := Vector2(edge - (4.0 + n * 8.0) * u, top + 18.5 * u)
			_draw_helper(team, slot, c, 3.4 * u, u)
			n += 1
	elif not touch:
		var n := 0
		for slot in 3:
			if slot == s.lead:
				continue
			_draw_helper(team, slot, Vector2(edge + (5.0 + n * 11.0) * u, top + face_w * 1.12 + 6.5 * u), 4.8 * u, u)
			words(["Q", "E"][n], Vector2(edge + (5.0 + n * 11.0) * u, top + face_w * 1.12 + 13.0 * u), 2.6 * u, PALE)
			n += 1

## Um suporte: a cara numa roda, que se enche à medida que ele fica pronto.
func _draw_helper(team: int, slot: int, at: Vector2, r: float, u: float) -> void:
	var s: Dictionary = game.sides[team]
	var f = game.pilots[s.crew[slot]]
	var tone: Color = BLUE if team == game.my_team else RED
	var ready: bool = s.wait[slot] <= 0.0 and f.state == "fora"
	var kick: float = 1.0 + 0.25 * _help_t[slot] / 0.35 if team == game.my_team else 1.0
	draw_circle(at, r * kick, Color(tone, 0.85) if ready else INK)
	var face := _face(f.skin)
	if face != null:
		var part := face.get_size()
		var w := r * 1.42 * kick
		draw_texture_rect_region(face, Rect2(at - Vector2(w, w) * 0.5, Vector2(w, w)), Rect2(part.x * 0.16, part.x * 0.04, part.x * 0.68, part.x * 0.68), Color.WHITE if ready else Color(0.42, 0.42, 0.48))
	draw_arc(at, r * kick, 0, TAU, 32, Color(PALE, 0.35), 0.4 * u, true)
	var share := support_progress(s, slot)
	if share > 0.0:
		draw_arc(at, r * kick, -PI * 0.5, -PI * 0.5 + TAU * share, 32, SUN if ready else tone, 0.6 * u, true)
	if s.wait[slot] > 0.0 and not game.drill:
		words(str(ceili(s.wait[slot])), at, r * 1.1, PALE, true)
	var badge := at + Vector2(r, r) * 0.75
	draw_circle(badge, r * 0.44, Color("101629"))
	icon(self, String(Rules.POWERS[f.kit.apoio].icone), badge, Rules.tone(f.kit.apoio), r * 0.78)

func support_progress(side: Dictionary, slot: int) -> float:
	return clampf(1.0 - float(side.wait[slot]) / float(side.wait_total[slot]), 0.0, 1.0)

func _draw_clock(u: float) -> void:
	var safe: Vector4 = UiKit.safe_margins(size)
	var mid := size.x * 0.5
	var secs := maxi(ceili(game.clock), 0)
	draw_rect(Rect2(mid - 6.4 * u, safe.y + 1.6 * u, 12.8 * u, 9.0 * u), INK)
	words(str(secs), Vector2(mid, safe.y + 6.0 * u), 7.4 * u, RED if secs <= 10 else PALE, true)

## As marcas que o rival tem, à volta do ATAQUE: três arcos. Cheios, batem: é manter.
func _draw_marks(at: Vector2, r: float, u: float) -> void:
	var n: int = game.marks.many(game.leader(1 - game.my_team))
	if n == 0:
		return
	var tone: Color = game.leader(game.my_team).shot.lightened(0.25)
	var beat := 0.5 + 0.5 * sin(_clock * 11.0) if n == game.marks.MOST else 0.0
	if n == game.marks.MOST:
		draw_circle(at, r * (1.26 + 0.05 * beat), Color(tone, 0.20 + 0.16 * beat))
	for k in 3:
		var from := -PI * 0.5 + TAU * k / 3.0 + 0.10
		draw_arc(at, r * 1.20, from, from + TAU / 3.0 - 0.20, 14, tone if k < n else Color(PALE, 0.18), (1.1 + 0.5 * beat + 1.2 * _mark_kick) * u if k < n else 0.5 * u, true)
	if _hold > 0.02:
		draw_arc(at, r * 1.38, -PI * 0.5, -PI * 0.5 + TAU * minf(_hold / game.marks.HOLD, 1.0), 32, Color.WHITE, 0.9 * u, true)

func _draw_combo(u: float) -> void:
	var s: Dictionary = game.sides[game.my_team]
	if s.combo >= 2:
		var at := Vector2(size.x * (0.21 if touch else 0.14), size.y * 0.44) if not tall() else Vector2(size.x * 0.80, size.y * 0.27)
		if _in_scene:
			at = Vector2(size.x * 0.14, size.y * 0.26)
		var px := (10.0 + 5.0 * _combo_kick) * u
		var tone := SUN if s.combo < 10 else (Color("ff9a3a") if s.combo < 20 else Color("ff5a6a"))
		words(str(s.combo), at, px, tone, true)
		words(tr("GOLPES"), at + Vector2(0, 7.2 * u), 3.2 * u, PALE, true)
		words(str(int(s.combo_hurt)), at + Vector2(0, 10.8 * u), 2.8 * u, Color(PALE, 0.8))
		if not touch:
			for k in game.marks.many(game.leader(1 - game.my_team)):
				draw_circle(at + Vector2((k - 1) * 3.2 * u, 14.6 * u), (1.0 + 0.5 * _mark_kick) * u, game.leader(game.my_team).shot.lightened(0.25))
	var his: Dictionary = game.sides[1 - game.my_team]
	if his.combo >= 3 and not _in_scene:
		words("%d" % his.combo, Vector2(size.x * 0.5, size.y * 0.30), 6.0 * u, Color(RED, 0.9), true)

## Na sala de treino: o combo de agora (ou o último, mais apagado) e o melhor até aqui.
func _draw_tally(u: float) -> void:
	var log: Dictionary = game.tally
	if log.golpes < 1:
		return
	var live: bool = game.sides[game.my_team].combo > 0
	var at := Vector2(size.x * (0.21 if touch else 0.14), size.y * 0.42) if not tall() else Vector2(size.x * 0.82, size.y * 0.27)
	if _in_scene:
		at = Vector2(size.x * 0.14, size.y * 0.26)
	var k := 1.0 if live else 0.74
	var tone := SUN if log.golpes < 10 else (Color("ff9a3a") if log.golpes < 20 else Color("ff5a6a"))
	words(str(int(log.golpes)), at, (10.0 + 5.0 * _combo_kick) * u if live else 9.0 * u, Color(tone, k), true)
	words(tr("GOLPES"), at + Vector2(0, 7.2 * u), 3.0 * u, Color(PALE, k), true)
	words("%s %d" % [tr("DANO"), roundi(log.dano)], at + Vector2(0, 11.2 * u), 3.4 * u, Color(PALE, k), true)
	words("%s %d" % [tr("MELHOR"), roundi(log.melhor)], at + Vector2(0, 15.0 * u), 2.6 * u, Color("7df0c8"), true)

func _draw_hurts(u: float) -> void:
	var cam: Camera3D = game.camera
	for h in _hurts:
		if cam.is_position_behind(h.at):
			continue
		var k: float = h.t / HURT
		var at: Vector2 = cam.unproject_position(h.at) + Vector2(h.x * (2.0 + 6.0 * k), -3.0 - 11.0 * (1.0 - pow(1.0 - k, 2.0))) * u
		var px: float = (6.2 if h.big else 4.0) * u * (1.0 + 0.7 * maxf(1.0 - h.t / 0.12, 0.0))
		words(h.text, at, px, Color(SUN if h.big else PALE, 1.0 - smoothstep(0.55, 1.0, k)), true)

## Debaixo do nome do boneco.
func _habit_spot(u: float) -> Vector2:
	var safe: Vector4 = UiKit.safe_margins(size)
	return Vector2(size.x - safe.z - (23.0 if tall() else 25.0) * u, safe.y + 15.6 * u)

## O que o boneco está a fazer: um toque muda-o.
func _draw_habit(u: float) -> void:
	var at := _habit_spot(u)
	var on: bool = _roles.values().has("habito")
	_slab(at.x - 10.0 * u, at.y - 2.5 * u, 20.0 * u, 5.0 * u, 0.9 * u, Color(SUN, 0.9) if on else INK)
	icon(self, "mudar", at + Vector2(-7.0 * u, 0), Color("120d08") if on else SUN, 3.8 * u)
	words(tr(game.Dummy.HABITS[game.habit]), at + Vector2(2.0 * u, 0), 2.9 * u, Color("120d08") if on else PALE, true, not on)
	if not touch:
		words("B", at + Vector2(12.6 * u, 0), 2.4 * u, PALE)

func _draw_words(u: float) -> void:
	for team in 2:
		var mine: bool = team == game.my_team
		var at := Vector2(size.x * (0.33 if mine else 0.66), size.y * (0.27 if not tall() else 0.33))
		if _words[team][1] > 0.0:
			var k := clampf(float(_words[team][1]) / 0.25, 0.0, 1.0)
			words(_words[team][0], at + Vector2(0, -4.0 * u * (1.0 - k)), 5.4 * u, Color(BLUE.lightened(0.35) if mine else RED.lightened(0.25), k), true)
		if _names[team][1] > 0.0:
			var k := clampf(float(_names[team][1]) / 0.25, 0.0, 1.0)
			words(_names[team][0], at + Vector2(0, 5.6 * u), 3.8 * u, Color(_names[team][2], k), true)

func _draw_card(u: float) -> void:
	if _card.is_empty():
		return
	var mine: bool = _card.team == game.my_team
	var way := -1.0 if mine else 1.0
	var k := 1.0 - pow(1.0 - clampf(_card.t / 0.18, 0.0, 1.0), 3.0)
	var gone := clampf((1.6 - _card.t) / 0.25, 0.0, 1.0)
	var team_card: bool = _card.id == "equipa"
	var glow: Color = Color("ff8ad4") if team_card else Rules.tone(_card.id)
	var tone: Color = BLUE if mine else RED
	var h := 21.0 * u
	var y := size.y * (0.70 if not tall() else 0.66)
	var x := way * (1.0 - k) * size.x
	draw_colored_polygon(PackedVector2Array([Vector2(x, y + 3.0 * u), Vector2(x + size.x, y - 3.0 * u), Vector2(x + size.x, y + h - 3.0 * u), Vector2(x, y + h + 3.0 * u)]), Color(glow, 0.95 * gone))
	draw_colored_polygon(PackedVector2Array([Vector2(x, y + 4.4 * u), Vector2(x + size.x, y - 1.6 * u), Vector2(x + size.x, y + h - 4.4 * u), Vector2(x, y + h + 1.6 * u)]), Color(tone.darkened(0.68), 0.96 * gone))
	for n in 12:
		var ly := y + h * (n + 0.5) / 12.0
		var shift := fmod(_clock * 900.0 + n * 170.0, size.x * 1.4) - size.x * 0.2
		draw_line(Vector2(x + shift, ly), Vector2(x + shift + 26.0 * u, ly - 0.8 * u), Color(glow, 0.35 * gone), 0.5 * u)
	var faces: Array = [_card.skin]
	if team_card:
		faces = game.sides[_card.team].crew.map(func(id): return game.pilots[id].skin)
	for n in faces.size():
		var face := _face(faces[n])
		if face == null:
			continue
		var part := face.get_size()
		var w := h * 1.12
		var fx := size.x * (0.20 if mine else 0.80) - w * 0.5 + (n - (faces.size() - 1) * 0.5) * w * 0.72 + x * 0.6
		draw_texture_rect_region(face, Rect2(fx, y - h * 0.10, w, h * 1.06), Rect2(0, 0, part.x, part.x * 0.95), Color(1, 1, 1, gone))
	var text: String = tr("ULTIMATE DE EQUIPA") if team_card else tr(Rules.ULTS[_card.id].nome)
	var tx := size.x * ((0.66 if mine else 0.34) if not tall() else (0.70 if mine else 0.30)) + x * 0.8
	var px := (9.0 if not tall() else 6.6) * u
	var wide: float = UiKit.title_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x
	px *= minf(size.x * (0.56 if not tall() else 0.52) / maxf(wide, 1.0), 1.0)
	words(text, Vector2(tx, y + h * 0.5), px, Color(PALE, gone), true)
	if not team_card:
		icon(self, String(Rules.ULTS[_card.id].icone), Vector2(tx + way * (minf(wide * px / maxf(px, 1.0), size.x * 0.5) * 0.5 + 7.0 * u), y + h * 0.5), Color(glow, gone), 9.0 * u)

func _draw_round(u: float) -> void:
	var k := clampf(_round_t / 0.3, 0.0, 1.0)
	words(tr("RONDA %d") % _round, Vector2(size.x * 0.5, size.y * (0.80 if not tall() else 0.72)), 9.0 * u, Color(PALE, k), true)
	for team in 2:
		var mine: bool = team == game.my_team
		var show_it: bool = (_round_t < 1.35) if mine else (_round_t >= 1.35)
		if show_it:
			var names := " · ".join(game.sides[team].crew.map(func(id): return game.called(game.pilots[id].skin)))
			words(names, Vector2(size.x * 0.5, size.y * (0.90 if not tall() else 0.78)), 4.4 * u, BLUE if mine else RED, true)

## No PC: as teclas com que podes fugir do combo que estás a levar.
func _draw_ways(u: float) -> void:
	var ways := ways_out()
	var free: Array = [0, 1, 2].filter(func(k): return k != game.sides[game.my_team].lead)
	var letters := {"guarda": "H", "energia": "N", "s%d" % free[0]: "Q", "s%d" % free[1]: "E"}
	var n := 0
	for name_ in ways:
		var at := Vector2(size.x * 0.5 + (n - (ways.size() - 1) * 0.5) * 15.0 * u, size.y - 13.0 * u)
		var beat := 1.0 + 0.08 * sin(_clock * 16.0)
		draw_circle(at, 5.0 * u * beat, _way_tone(name_))
		icon(self, ways[name_], at, Color("1a1206"), 6.6 * u)
		words(letters[name_], at + Vector2(0, 8.0 * u), 3.4 * u, PALE, true)
		n += 1

func _way_tone(name_: String) -> Color:
	return {"guarda": Color("ffb84a"), "energia": Color("8fe9ff")}.get(name_, SUN)

## O aro da guarda fecha-se até ao contacto. Dourado na janela de defesa
## perfeita. Não se anuncia uma defesa contra agarrões nem ataques à distância.
func _guard_hint(f, at: Vector2, r: float, u: float) -> void:
	if game.phase != "luta" or f.state != "livre" or not f.grounded():
		return
	var other = f.foe()
	if other.state != "ataque" or other.hit.get("tipo", "") == "agarra":
		return
	for kind in ["planta", "lanca", "remate", "raio"]:
		if other.hit.has(kind):
			return
	var left: float = (other.hit_at() - other.clip_t) / other.rate
	if left <= 0.0 or left > 0.36 or f.far() > maxf(float(other.hit.alcance) + 0.35, 5.2):
		return
	var radius := r * (1.05 + left)
	var tone := SUN if left <= Rules.PERFECT else PALE
	draw_arc(at, radius, 0, TAU, 36, Color(tone, 0.90), 0.78 * u, true)

func _draw_keys(u: float) -> void:
	var held := _roles.values()
	var ways := ways_out()
	var f = game.leader(game.my_team)
	var s: Dictionary = game.sides[game.my_team]
	var base := _stick_at if held.has("alavanca") else stick
	draw_arc(base, stick_r, 0, TAU, 40, Color(PALE, 0.30), 0.5 * u, true)
	draw_circle(base + Vector2(_push.x, -_push.y) * stick_r * 0.8, 5.4 * u, Color(PALE, 0.55 if held.has("alavanca") else 0.24))
	for name_ in keys:
		var at: Vector2 = keys[name_][0]
		var r: float = keys[name_][1]
		var on: bool = held.has(name_)
		if ways.has(name_):
			# Estás a levar e este botão tira-te dali: salta à vista, com o ícone do que vai fazer.
			var beat := 1.0 + 0.10 * sin(_clock * 16.0)
			draw_circle(at, r * 1.36 * beat, Color(_way_tone(name_), 0.38))
			if not String(name_).begins_with("s"):
				draw_circle(at, r * 1.08, _way_tone(name_))
				draw_arc(at, r * 1.08, 0, TAU, 36, Color.WHITE, 0.7 * u, true)
				icon(self, ways[name_], at, Color("1a1206"), r * 1.45)
				continue
		match name_:
			"s0", "s1", "s2":
				_draw_helper(game.my_team, int(name_.right(1)), at, r, u)
				if _press_t.has(int(name_.right(1))):
					draw_arc(at, r * 1.28, -PI * 0.5, -PI * 0.5 + TAU * minf(_press_t[int(name_.right(1))] / HOLD_LEAD, 1.0), 32, SUN, 1.0 * u, true)
			"desperta":
				if game.drill:
					var form: bool = s.awake_t > 0.0          # já transformado: o mesmo botão desfaz
					draw_circle(at, r, Color(SUN, 0.92) if form or on else INK)
					draw_arc(at, r, 0, TAU, 32, SUN, 0.5 * u, true)
					icon(self, "aura", at, Color("1a1206") if form or on else SUN, r * 1.3)
					if form:
						draw_arc(at, r * 1.16, -PI * 0.5, -PI * 0.5 + TAU * clampf(float(s.awake_t) / Rules.AWAKE_TIME, 0.0, 1.0), 40, PALE, 0.8 * u, true)
				elif game.can_awake(game.my_team):
					var beat := 1.0 + 0.10 * sin(_clock * 9.0)
					draw_circle(at, r * 1.25 * beat, Color(SUN, 0.35))
					draw_circle(at, r, SUN)
					icon(self, "aura", at, Color("1a1206"), r * 1.35)
			"equipa":
				draw_circle(at, r, Color("ff8ad4", 0.92))
				draw_arc(at, r, 0, TAU, 32, Color(PALE, 0.7), 0.4 * u, true)
				icon(self, "coroa", at, Color("120d08"), r * 1.3)
			"habito":
				pass                                  # _draw_habit, que também se vê no PC
			"pausa":
				draw_circle(at, r, INK)
				words("II", at, r * 0.9, PALE, false, false)
			"a", "b":
				var p: Dictionary = Rules.POWERS[f.kit[name_]]
				var ready: bool = s.energy >= float(p.custo)
				draw_circle(at, r, Color(Rules.tone(f.kit[name_]), 0.92) if ready else INK)
				draw_arc(at, r, 0, TAU, 32, Color(PALE, 0.7 if ready else 0.3), 0.4 * u, true)
				icon(self, String(p.icone), at, Color("120d08") if ready else Color(PALE, 0.45), r * 1.3)
				if not ready:
					draw_arc(at, r, -PI * 0.5, -PI * 0.5 + TAU * s.energy / float(p.custo), 32, Color(Rules.tone(f.kit[name_]), 0.8), 0.7 * u, true)
			"ult":
				var team_ready: bool = s.bar >= Rules.TEAM_COST and s.energy >= Rules.ULT_COST * 0.5 and not game.drill
				var ready: bool = team_ready or s.energy >= Rules.ULT_COST
				var tone: Color = Color("ff8ad4") if team_ready else Rules.tone(f.kit.ult)
				if ready:
					draw_circle(at, r * (1.2 + 0.06 * sin(_clock * 6.0)), Color(tone, 0.32))
				draw_circle(at, r, Color(tone, 0.95) if ready else INK)
				draw_arc(at, r, 0, TAU, 36, Color(PALE, 0.8 if ready else 0.3), 0.5 * u, true)
				icon(self, "coroa" if team_ready else String(Rules.ULTS[f.kit.ult].icone), at, Color("120d08") if ready else Color(PALE, 0.4), r * 1.35)
				if not ready:
					draw_arc(at, r, -PI * 0.5, -PI * 0.5 + TAU * s.energy / Rules.ULT_COST, 36, Color(tone, 0.85), 0.8 * u, true)
			_:
				var fill := Color(SUN, 0.85) if on else INK
				if name_ == "ataque" and not on:
					fill = Color(0.95, 0.31, 0.37, 0.62)
				elif name_ == "energia" and not on and s.energy < 40.0:
					fill = Color(0.20, 0.55, 0.9, 0.55 + 0.2 * sin(_clock * 6.0))
				draw_circle(at, r, fill)
				draw_arc(at, r, 0, TAU, 36, Color(PALE, 0.55), 0.4 * u, true)
				if name_ == "ataque":
					_draw_marks(at, r, u)
					if f.state == "ataque" and f.connected and not f.hit.has("remate"):
						draw_arc(at, r * 0.91, 0, TAU, 36, SUN, u * 0.8, true)
				elif name_ == "guarda":
					_guard_hint(f, at, r, u)
				var ink := Color("120d08") if on else PALE
				icon(self, {"ataque": "soco" if not f.blade() else "pierce", "salto": "pulo", "investida": "corrida", "disparo": "poder" if not f.ninja() else "kunai", "guarda": "guarda", "energia": "aura"}[name_], at, ink, r * 1.3)

# ---- menus

func _plate(text: String, on: bool, act: Callable, px := 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", UiKit.key_font())
	b.add_theme_font_size_override("font_size", int(px if px > 0.0 else 4.0 * unit))
	for state in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = SUN if on else Color("27272d")
		if state == "hover":
			s.bg_color = s.bg_color.lightened(0.12)
		s.skew = Vector2(0.14, 0)
		s.content_margin_left = 3.4 * unit
		s.content_margin_right = 3.4 * unit
		s.content_margin_top = 1.5 * unit
		s.content_margin_bottom = 1.7 * unit
		b.add_theme_stylebox_override(state, s)
		b.add_theme_color_override("font_%scolor" % ("" if state == "normal" else state + "_"), Color("17120a") if on else PALE)
	b.pressed.connect(act)
	return b

func _sheet(dark: float) -> VBoxContainer:
	var back := ColorRect.new()
	back.color = Color(0.05, 0.05, 0.08, dark)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", int(2.0 * unit))
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(column)
	column.set_meta("fundo", back)
	return column

func _line(text: String, px: float, tone: Color, title := false) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_override("font", UiKit.title_font() if title else UiKit.key_font())
	l.add_theme_font_size_override("font_size", int(px))
	l.add_theme_color_override("font_color", tone)
	return l

func _row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(1.5 * unit))
	return row

func _drop(sheet: Control) -> void:
	if sheet != null and is_instance_valid(sheet):
		(sheet.get_meta("fundo") as Node).queue_free()

func _tile(skin: int, side: float, ring: Color, act: Callable, mark := "") -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(side, side)
	b.clip_contents = true
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("22222a") if ring.a < 0.5 else Color(ring, 0.55)
		box.border_color = ring
		box.set_border_width_all(int(0.5 * unit) if ring.a > 0.5 else 0)
		box.set_corner_radius_all(int(1.0 * unit))
		b.add_theme_stylebox_override(state, box)
	b.draw.connect(func():
		var face := _face(skin)
		if face != null:
			var part := face.get_size()
			b.draw_texture_rect_region(face, Rect2(Vector2.ONE * side * 0.04, Vector2.ONE * side * 0.92), Rect2(part.x * 0.08, 0, part.x * 0.84, part.x * 0.84))
		if mark != "":
			b.draw_rect(Rect2(0, side * 0.78, side, side * 0.22), Color(0.04, 0.04, 0.07, 0.78))
			var font := UiKit.key_font()
			var px := int(side * 0.17)
			var wide := font.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
			b.draw_string(font, Vector2((side - wide) * 0.5, side * 0.95), mark, HORIZONTAL_ALIGNMENT_LEFT, -1, px, PALE))
	b.pressed.connect(act)
	return b

## Um campo de batalha: a imagem dele com o nome por baixo; o escolhido tem a moldura acesa.
func _field(id: String, side: float) -> Button:
	var b := Button.new()
	var on: bool = id == (game.net.there if _guest() else game.place)
	var tall_ := side * 0.50
	b.name = "campo_" + id
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(side, tall_)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for state in ["normal", "hover", "pressed", "disabled"]:
		b.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var look: Texture2D = load("res://art/fight/campo_%s.jpg" % id)
	var text := tr(game.PLACES[id])
	b.draw.connect(func():
		var edge := 0.55 * unit
		b.draw_rect(Rect2(0, 0, side, tall_), SUN if on else Color("27272d"))
		var part := look.get_size()
		var high := part.x * (tall_ - edge * 2.0) / (side - edge * 2.0)
		b.draw_texture_rect_region(look, Rect2(edge, edge, side - edge * 2.0, tall_ - edge * 2.0), Rect2(0, (part.y - high) * 0.5, part.x, high), Color.WHITE if on else Color(0.62, 0.62, 0.68))
		var font := UiKit.key_font()
		var px := int(tall_ * 0.24)
		var wide_ := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		b.draw_rect(Rect2(edge, tall_ - edge - px * 1.25, side - edge * 2.0, px * 1.25), Color(0.04, 0.04, 0.07, 0.72))
		b.draw_string(font, Vector2((side - wide_) * 0.5, tall_ - edge - px * 0.30), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, SUN if on else PALE))
	b.pressed.connect(func():
		if _guest():
			return                               # o campo é de quem criou a sala
		game.change_place(id)
		game.net.field(id)
		open_menu())
	return b

## O painel do menu: metade do ecrã (à esquerda ou em baixo); na outra metade está a equipa.
func _half_sheet() -> VBoxContainer:
	var back := TextureRect.new()
	var shade := GradientTexture2D.new()
	shade.width = 64
	shade.height = 64
	shade.fill_to = Vector2(1, 0) if not tall() else Vector2(0, 0)
	shade.fill_from = Vector2.ZERO if not tall() else Vector2(0, 1)
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.72, 1.0])
	g.colors = PackedColorArray([Color(0.05, 0.05, 0.08, 0.86), Color(0.05, 0.05, 0.08, 0.74), Color(0.05, 0.05, 0.08, 0.0)])
	shade.gradient = g
	back.texture = shade
	back.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	back.stretch_mode = TextureRect.STRETCH_SCALE
	back.anchor_right = 1.0 if tall() else 0.60
	back.anchor_top = minf(0.42, maxf(0.0, 1.0 - (122.0 * unit + UiKit.safe_margins(size).w) / size.y)) if tall() else 0.0
	back.anchor_bottom = 1.0
	add_child(back)
	var safe: Vector4 = UiKit.safe_margins(size)
	var center := CenterContainer.new()
	center.anchor_right = 1.0 if tall() else 0.86
	center.anchor_top = 0.06 if tall() else 0.0
	center.anchor_bottom = 1.0
	center.offset_left = safe.x
	center.offset_bottom = -safe.w
	back.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", int((1.2 if not tall() else 1.7) * unit))
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	center.add_child(column)
	column.set_meta("fundo", back)
	return column

# ---- a dois, na mesma Wi-Fi

var _rooms := false                      # a folha das salas está aberta

func _guest() -> bool:
	return game.net != null and game.net.role == "client"

## As salas que há por perto. Quem cria uma volta ao menu da equipa e espera lá.
func show_rooms() -> void:
	_drop(_menu)
	_rooms = true
	_menu = _sheet(0.82)
	_menu.add_child(_line(tr("2 JOGADORES"), 8.0 * unit, PALE, true))
	_menu.add_child(_line(tr("Todos na mesma Wi-Fi, ou no ponto de acesso de um dos telemóveis"), 2.6 * unit, SUN))
	if game.net.finder.matches.is_empty():
		_menu.add_child(_line(tr("À procura de salas…"), 3.4 * unit, Color(PALE, 0.75)))
	for room in game.net.finder.matches:
		var row := _row()
		row.add_child(_tile(clampi(int(room.skin), 0, 11), 12.0 * unit, BLUE, _enter.bind(room)))
		row.add_child(_plate(String(room.phone), true, _enter.bind(room), 4.4 * unit))
		_menu.add_child(row)
	var last := _row()
	last.add_child(_plate(tr("VOLTAR"), false, _leave_room, 3.8 * unit))
	last.add_child(_plate(tr("CRIAR SALA"), true, func():
		_rooms = false
		if not game.net.host():
			_rooms = true
			return
		open_menu(), 4.8 * unit))
	_menu.add_child(last)

func _enter(room: Dictionary) -> void:
	_rooms = false
	game.net.join(String(room.ip), int(room.port))
	open_menu()

func _leave_room() -> void:
	_rooms = false
	game.net.leave()
	open_menu()

func room_changed() -> void:
	if game.phase == "menu":
		if _rooms:
			show_rooms()
		else:
			open_menu()
	elif game.phase == "fim" and _menu != null:
		show_result(game._winner == game.my_team)

func room_closed(why: String) -> void:
	if game.phase == "menu":
		_rooms = false
		open_menu()
		shout_menu(why)
	elif game.phase == "fim":
		show_result(game._winner == game.my_team)

## Uma frase por baixo do título do menu, por uns segundos.
func shout_menu(text: String) -> void:
	var line := _line(text, 3.0 * unit, RED)
	_menu.add_child(line)
	_menu.move_child(line, 1)

## Escolher a equipa: três lugares em cima (o primeiro entra a lutar) e os doze robôs em baixo.
func open_menu() -> void:
	_drop(_menu)
	_menu = _half_sheet()
	var wide := not tall()
	_menu.add_child(_line(tr("LUTA 1v1"), (6.0 if wide else 7.2) * unit, PALE, true))
	var net = game.net
	var duo: bool = net != null and net.role != ""
	var about := tr("SALA DE TREINO") if game.place == "treino" else tr("1 CONTRA 1 · COM 2 ASSISTENTES")
	if duo:
		about = "%s · %s" % [tr("SALA"), net.rival] if net.inside else (tr("À ESPERA DE UM RIVAL…") if net.role == "host" else tr("A ENTRAR NA SALA…"))
	_menu.add_child(_line(about, 2.6 * unit, SUN))
	var team := _row()
	for k in 3:
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", int(0.4 * unit))
		column.add_child(_tile(game.picks[k], ((15.6 if k == 0 else 13.0) if wide else (19.0 if k == 0 else 16.0)) * unit, SUN if k == _slot else Color(BLUE, 0.6), func():
			_slot = k
			open_menu(), String(Skins.CATALOG[game.picks[k]].name)))
		column.add_child(_line(tr("LÍDER") if k == 0 else tr("ASSISTENTE"), 2.0 * unit, Color(PALE, 0.8)))
		column.size_flags_vertical = Control.SIZE_SHRINK_END
		team.add_child(column)
	_menu.add_child(team)
	var grid := GridContainer.new()
	grid.columns = 6
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", int(1.0 * unit))
	grid.add_theme_constant_override("v_separation", int(1.0 * unit))
	for skin in 12:
		var where: int = game.picks.find(skin)
		grid.add_child(_tile(skin, (13.6 if tall() else 11.2) * unit, BLUE if where >= 0 else Color(1, 1, 1, 0), func():
			if where >= 0:
				# Já lá está: trocam de lugar.
				game.picks[where] = game.picks[_slot]
			game.picks[_slot] = skin
			if net != null and net.ready_here:
				net.want(false)                    # mudaste de equipa: já não estás pronto
			_slot = (_slot + 1) % 3
			game.save_choices()
			game.show_team()
			open_menu()))
	_menu.add_child(grid)
	var kit: Dictionary = Rules.KITS[game.picks[_slot]]
	var knows := _row()
	for id in [kit.a, kit.b, kit.ult]:
		var ult: bool = Rules.ULTS.has(id)
		var data: Dictionary = Rules.ULTS[id] if ult else Rules.POWERS[id]
		var mark := Control.new()
		mark.custom_minimum_size = Vector2.ONE * 5.0 * unit
		mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		mark.draw.connect(func(): icon(mark, String(data.icone), mark.size * 0.5, Color(data.tom), 5.0 * unit))
		knows.add_child(mark)
		knows.add_child(_line(tr(data.nome), 2.3 * unit, SUN if ult else PALE))
	_menu.add_child(knows)
	var row := _row()
	var drill: bool = game.place == "treino"
	if duo:
		var both: String = tr("O RIVAL ESTÁ PRONTO") if net.ready_there else (tr("O RIVAL ESTÁ A ESCOLHER") if net.inside else " ")
		row.add_child(_line(both, 2.9 * unit, SUN if net.ready_there else Color(PALE, 0.8)))
	elif drill:
		_habits(row, open_menu, 2.7 * unit)
	else:
		for k in 3:
			row.add_child(_plate(tr(Rules.LEVELS[k]), k == game.level, func():
				game.level = k
				game.save_choices()
				open_menu(), 2.7 * unit))
	_menu.add_child(row)
	var fields := _row()
	for id in game.PLACES:
		if not duo or id != "treino":
			fields.add_child(_field(id, (18.0 if wide else 25.0) * unit))
	_menu.add_child(fields)
	var last := _row()
	last.add_child(_plate(tr("SAIR"), false, func():
		if duo:
			_leave_room()
		else:
			game.quit_match(), 3.2 * unit))
	if touch and not duo:
		last.add_child(_plate(tr("DEITADO") if tall() else tr("AO ALTO"), false, func(): game.turn_screen(not game.upright), 3.2 * unit))
	if duo:
		last.add_child(_plate(tr("PRONTO"), net.ready_here, func(): net.want(not net.ready_here), 4.6 * unit))
		_menu.add_child(last)
		return
	last.add_child(_plate(tr("2 JOGADORES"), false, func():
		game.net.seek()
		show_rooms(), 3.2 * unit))
	last.add_child(_plate(tr("TREINAR") if drill else tr("LUTAR"), true, func():
		_drop(_menu)
		_menu = null
		game.start(game.picks, game.level), 4.6 * unit))
	_menu.add_child(last)

## O que o boneco faz: parado, a defender-se ou a atacar.
func _habits(row: Control, after: Callable, px: float) -> void:
	for k in game.Dummy.HABITS.size():
		row.add_child(_plate(tr(game.Dummy.HABITS[k]), k == game.habit, func():
			game.teach(k)
			after.call(), px))

func close_menu() -> void:
	_drop(_menu)
	_menu = null

func show_pause(on: bool, help := false) -> void:
	_drop(_menu)
	_menu = null
	if not on:
		return
	if game.drill and not help:
		_drill_pause()
		return
	_menu = _sheet(0.88)
	if help:
		_menu.set_meta("ajuda", true)
	_menu.add_child(_line(tr("PAUSA") if not game.netted() else tr("AJUDA"), 8.0 * unit, PALE, true))
	var how := GridContainer.new()
	how.columns = 2
	how.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	how.add_theme_constant_override("h_separation", int(3.0 * unit))
	how.add_theme_constant_override("v_separation", int(0.7 * unit))
	for pair in [[tr("ATAQUE"), tr("Carrega seguido. Com a alavanca para o rival lança-o ao ar, para trás espeta-o no chão, para o lado atira-o longe: cada uma, uma vez por combo, e o combo continua.")],
			[tr("REMATE"), tr("Os golpes deixam marcas no rival (os arcos à volta do ATAQUE). Acerta e MANTÉM o ATAQUE: viras-lhe as costas e elas rebentam. Marcas de robôs diferentes doem mais.")],
			[tr("GUARDA"), tr("Defende.")],
			[tr("FUGIR DE UM COMBO"), tr("GUARDA: apareces atrás dele (um losango). ENERGIA: afasta-o (45). Assistente: vem buscar-te. SALTO: no ar, endireita-te.")],
			[tr("INVESTIDA"), tr("Corre para o rival, por cima dos disparos.")], [tr("ENERGIA"), tr("Mantém para carregar. Usa energia nas habilidades, na investida e na ultimate.")],
			[tr("ASSISTENTES"), tr("Toca para os chamar: a meio de um combo, continuam-no com golpes deles. Mantém para trocar de líder.")], [tr("DESPERTAR"), tr("Sempre que quiseres. Outro toque desfaz.") if game.drill else tr("Com %d%% de vida ou menos, transforma-te uma vez por ronda. Dos %d s de combate, o que sobrar passa para a ronda seguinte.") % [roundi(Rules.AWAKE_AT * 100.0), int(Rules.AWAKE_TIME)]]]:
		how.add_child(_line(pair[0], 2.8 * unit, SUN, true))
		var l := _line(pair[1], 2.3 * unit, PALE)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = (58.0 if tall() else 112.0) * unit
		how.add_child(l)
	_menu.add_child(how)
	var last := _row()
	if game.drill:
		last.add_child(_plate(tr("VOLTAR"), false, func(): show_pause(true), 3.8 * unit))
	else:
		last.add_child(_plate(tr("SAIR"), false, _leave_match, 3.8 * unit))
	last.add_child(_plate(tr("CONTINUAR"), true, func(): game.pause(false), 5.2 * unit))
	_menu.add_child(last)

func _leave_match() -> void:
	game.paused = false
	if game.netted():
		game.net.leave()
	close_menu()
	game.open_menu()

## A pausa da sala de treino: trocar de robô num toque e dizer ao boneco o que há de fazer.
func _drill_pause() -> void:
	_menu = _sheet(0.76)
	_menu.add_child(_line(tr("TREINO"), 7.0 * unit, PALE, true))
	var grid := GridContainer.new()
	grid.columns = 6
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", int(1.2 * unit))
	grid.add_theme_constant_override("v_separation", int(1.2 * unit))
	for skin in 12:
		grid.add_child(_tile(skin, (14.0 if tall() else 17.0) * unit, SUN if skin == game.me.base else Color(1, 1, 1, 0), func():
			close_menu()
			game.train(skin)))
	_menu.add_child(grid)
	_menu.add_child(_line(tr("BONECO"), 2.6 * unit, Color(PALE, 0.8)))
	var row := _row()
	_habits(row, func(): show_pause(true), 3.2 * unit)
	_menu.add_child(row)
	var last := _row()
	last.add_child(_plate(tr("SAIR"), false, _leave_match, 3.8 * unit))
	last.add_child(_plate(tr("AJUDA"), false, func(): show_pause(true, true), 3.8 * unit))
	last.add_child(_plate(tr("CONTINUAR"), true, func(): game.pause(false), 5.2 * unit))
	_menu.add_child(last)

func show_result(won: bool) -> void:
	_drop(_menu)
	_menu = _sheet(0.0)
	_menu.alignment = BoxContainer.ALIGNMENT_END
	var spare := Control.new()
	spare.custom_minimum_size.y = size.y * 0.52
	_menu.add_child(spare)
	_menu.add_child(_line(tr("VITÓRIA") if won else tr("DERROTA"), 13.0 * unit, BLUE if won else RED, true))
	var s: Dictionary = game.sides[game.my_team]
	_menu.add_child(_line(tr("Maior combo: %d golpes") % s.best, 3.4 * unit, PALE))
	var last := _row()
	last.add_child(_plate(tr("EQUIPA"), false, func():
		close_menu()
		game.open_menu(), 4.0 * unit))
	if game.net.inside:
		# A dois: começa quando os dois quiserem.
		var wait: bool = game.net.ready_here
		_menu.add_child(_line(tr("À ESPERA DO RIVAL…") if wait else (tr("O RIVAL QUER OUTRA") if game.net.ready_there else " "), 3.0 * unit, SUN))
		last.add_child(_plate(tr("OUTRA VEZ"), not wait, func(): game.net.want(not wait), 5.4 * unit))
		_menu.add_child(last)
		return
	last.add_child(_plate(tr("OUTRA VEZ"), true, func():
		close_menu()
		game.start(game.picks, game.level), 5.4 * unit))
	_menu.add_child(last)
