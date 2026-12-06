extends CanvasLayer
## A sala de treino do APK de treino: escolhe-se a sala (o Castle Siege ou o jogo original), o
## teu robô e o do bot (BIT, GANCHO ou o GANCHO NEGRO, o corrompido). A ultimate está sempre
## carregada. Desenhado à mão numa folha de 1280×720 deitada, ou ao alto numa folha de 720 de
## largura que estica com o telemóvel (de 1370 a 1700 de altura): as salas, o TU, o VS, o BOT e o
## JOGAR uns por baixo dos outros, o JOGAR sempre em baixo, onde está o polegar. Como a escolha do
## Castle Siege (siege_pick.gd), com as letras, as cores e as peças da casa (ui_kit.gd).

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")

signal chosen(choice: Array)        # [sala ("siege" ou "arena"), a tua skin, a skin do bot]

const SHEET := Vector2(1280, 720)
const TALL_W := 720.0               # a folha ao alto: a largura…
const TALL_MIN := 1370.0            # …a altura que a disposição precisa…
const TALL_MAX := 1700.0            # …e até onde estica num telemóvel comprido
const PANEL_MIN := 372.0            # a altura de um painel (TU ou BOT) ao alto, e até onde cresce
const PANEL_MAX := 460.0
const ROOM_RADIUS := 14
const ROBOTS := [0, 9, 20]          # BIT, GANCHO, GANCHO NEGRO
const ROOMS := [
	{"id": "siege", "name": "CASTLE SIEGE", "about": "1 contra 1 · o hangar dos dois castelos", "image": "res://art/ui/treino/sala_siege.jpg", "focus": 0.6},
	{"id": "arena", "name": "JOGO ORIGINAL", "about": "1 contra 1 · a arena das balizas", "image": "res://art/ui/treino/sala_arena.jpg", "focus": 0.5},
]
const BG := Color(0.035, 0.045, 0.09)
const PANEL_BG := Color(0.07, 0.09, 0.155, 0.97)
const ROW_BG := Color(0.1, 0.125, 0.2)
const ROW_HI := Color(0.14, 0.18, 0.28)

var room: String = "siege"
var you: int = 9
var bot: int = 0

var panel: Control
var _hits: Array = []
var _k := 1.0
var _o := Vector2.ZERO
var _tall := false                  # o ecrã ao alto (o telemóvel na vertical)
var _h := TALL_MIN                  # a altura da folha ao alto
var _clock := 0.0
var _press := -1.0                  # o JOGAR a afundar (s que faltam), antes de se escolher
var _title: Font
var _strong: Font
var _body: Font
var _tex: Dictionary = {}
var _styles: Dictionary = {}
var _ui: AudioStreamPlayer

func _ready() -> void:
	layer = 60
	name = "SalaDeTreino"
	_title = UiKit.title_font()
	_strong = UiKit.strong_font()
	_body = UiKit.body_font()
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	panel.draw.connect(_draw)
	add_child(panel)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	# 720 unidades no lado curto, para que lado estiver o telemóvel (a regra do ecrã de entrada e
	# do main.gd): as letras saem nítidas, também ao voltar do Castle Siege, que se joga deitado.
	get_window().size_changed.connect(_fit)
	_fit()

func _fit() -> void:
	var window: Window = get_window()
	window.content_scale_size = Vector2i(720, 1280) if window.size.y > window.size.x else Vector2i(1280, 720)

## O ecrã de entrada (boot_screen.gd) ainda por cima: o toque é dele. Este menu lê os toques antes
## da interface (_input) e ficava com o TOCA PARA JOGAR, a escolher às escuras por baixo.
func _entry_up() -> bool:
	return is_inside_tree() and get_tree().root.get_node_or_null("Entrada") != null

func _input(event: InputEvent) -> void:
	if _entry_up():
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
	# A afundar (>= 0) ou já escolhido (-2): a escolha vai uma vez só.
	if _press >= 0.0 or _press <= -2.0:
		return
	var q: Vector2 = (p - _o) / _k
	for h in _hits:
		if (h.rect as Rect2).has_point(q):
			_act(h)
			panel.queue_redraw()
			return

func _act(h: Dictionary) -> void:
	match String(h.id):
		"room":
			if room != String(h.arg):
				room = String(h.arg)
				_ui_sound("select_001")
		"you":
			if you != int(h.arg):
				you = int(h.arg)
				_ui_sound("select_001")
		"bot":
			if bot != int(h.arg):
				bot = int(h.arg)
				_ui_sound("select_001")
		"go":
			_ui_sound("confirmation_001")
			_press = 0.16

func _process(dt: float) -> void:
	_clock += dt
	panel.modulate.a = _arrive()
	if _press >= 0.0:
		_press -= dt
		if _press < 0.0:
			_press = -2.0   # já escolhido: não volta a afundar
			chosen.emit([room, you, bot])
	panel.queue_redraw()

# ---------------------------------------------------------------- desenho (numa folha 1280×720, ou 720 de largura ao alto)

func _draw() -> void:
	var s: Vector2 = panel.size
	panel.draw_rect(Rect2(Vector2.ZERO, s), BG)
	_tall = s.y > s.x
	if _tall:
		# A largura toda; a altura estica com o telemóvel, entre o recorte da câmara e a barra
		# de gestos (o que passar de TALL_MAX fica dividido em cima e em baixo).
		var inset: Vector2 = _insets(s)
		var usable: float = maxf(s.y - inset.x - inset.y, 1.0)
		_k = minf(s.x / TALL_W, usable / TALL_MIN)
		_h = clampf(usable / _k, TALL_MIN, TALL_MAX)
		_o = Vector2((s.x - TALL_W * _k) * 0.5, inset.x + (usable - _h * _k) * 0.5)
	else:
		_k = minf(s.x / SHEET.x, s.y / SHEET.y)
		_o = (s - SHEET * _k) * 0.5
	# Entra a subir um pouco (e a acender: _process).
	panel.draw_set_transform(_o + Vector2(0, (1.0 - _arrive()) * 14.0 * _k), 0.0, Vector2(_k, _k))
	_hits.clear()
	if _tall:
		# O que o telemóvel tem a mais do que os 1370 vai para os dois painéis (até PANEL_MAX);
		# o resto reparte-se pelos três vãos: debaixo das salas, à volta do VS e antes do JOGAR.
		var spare: float = _h - TALL_MIN
		var ph: float = minf(PANEL_MIN + spare * 0.5, PANEL_MAX)
		var gap: float = (spare - (ph - PANEL_MIN) * 2.0) / 3.0
		var top_you: float = 330.0 + gap
		var top_bot: float = top_you + ph + 52.0 + gap
		UiKit.glow(panel, Vector2(190, top_you + ph * 0.5), 330.0, UiKit.CYAN)
		UiKit.glow(panel, Vector2(530, top_bot + ph * 0.5), 330.0, UiKit.CORAL)
		_header()
		_rooms()
		_player(Rect2(32, top_you, 656, ph), "TU", "A TUA EQUIPA · AZUL", UiKit.CYAN, you, "you", 0.0)
		_player(Rect2(32, top_bot, 656, ph), "BOT", "O ADVERSÁRIO · VERMELHO", UiKit.CORAL, bot, "bot", 1.7)
		_versus(Vector2(360, top_you + ph + 26.0 + gap * 0.5))
		_footer()
		return
	UiKit.glow(panel, Vector2(316, 470), 330.0, UiKit.CYAN)
	UiKit.glow(panel, Vector2(964, 470), 330.0, UiKit.CORAL)
	_header()
	_rooms()
	_player(Rect2(36, 262, 560, 344), "TU", "A TUA EQUIPA · AZUL", UiKit.CYAN, you, "you", 0.0)
	_player(Rect2(684, 262, 560, 344), "BOT", "O ADVERSÁRIO · VERMELHO", UiKit.CORAL, bot, "bot", 1.7)
	_versus(Vector2(640, 434))
	_footer()

func _header() -> void:
	_text(Vector2(36, 66), "SALA DE TREINO", 40, UiKit.WHITE, _title)
	_text(Vector2(38, 94), "Escolhe a sala, o teu robô e o do bot.", 15, UiKit.MUTED, _strong)
	var pill := Rect2(36, 118, 326, 38) if _tall else Rect2(918, 38, 326, 38)
	_box(pill, Color(0.08, 0.07, 0.03, 0.9), UiKit.SUN, 19, 2)
	_bolt(pill.position + Vector2(26, 19), 11.0, UiKit.SUN)
	_center(pill.get_center() + Vector2(10, 6), "ULTIMATE SEMPRE CARREGADA", 15, UiKit.SUN, _strong)

func _rooms() -> void:
	_text(Vector2(36, 196 if _tall else 128), "SALA", 15, UiKit.SUN, _strong)
	for i in ROOMS.size():
		var info: Dictionary = ROOMS[i]
		var r := Rect2(32 + i * 336, 206, 320, 106) if _tall else Rect2(36 + i * 612, 138, 596, 108)
		var on: bool = room == String(info.id)
		var tex: Texture2D = _load(String(info.image))
		# Um cartão de cantos redondos com a fotografia da sala, como os do lobby, e um escuro
		# da esquerda para o texto se ler por cima da imagem.
		_box(r, ROW_BG, Color.TRANSPARENT, ROOM_RADIUS, 0)
		UiKit.cover_round(panel, tex, r, ROOM_RADIUS, float(info.focus), Color(1, 1, 1) if on else Color(0.42, 0.45, 0.55))
		UiKit.shade_round(panel, r, ROOM_RADIUS, Color(0.02, 0.03, 0.07, 0.9), 0.62)
		_text(r.position + Vector2(20 if _tall else 24, 50 if _tall else 52), String(info.name), 24 if _tall else 30, UiKit.WHITE if on else Color(UiKit.WHITE, 0.75), _title)
		_text(r.position + Vector2(21 if _tall else 25, 76 if _tall else 80), String(info.about), 12 if _tall else 15, UiKit.MUTED if on else Color(UiKit.MUTED, 0.7), _strong)
		if on:
			_box(r, Color.TRANSPARENT, UiKit.SUN, ROOM_RADIUS, 3)
			UiKit.check(panel, r.position + Vector2(r.size.x - 30, 30), UiKit.SUN)
		else:
			_box(r, Color.TRANSPARENT, Color(1, 1, 1, 0.12), ROOM_RADIUS, 2)
		_hits.append({"rect": r, "id": "room", "arg": String(info.id)})

func _player(r: Rect2, who: String, team_line: String, color: Color, skin: int, id: String, phase: float) -> void:
	_box(r, PANEL_BG, Color(color, 0.5), 16, 2)
	panel.draw_rect(Rect2(r.position + Vector2(16, 0), Vector2(r.size.x - 32, 5)), color)
	_text(r.position + Vector2(24, 44), who, 28, color, _title)
	_right(r.position + Vector2(r.size.x - 24, 40), team_line, 13, UiKit.MUTED, _strong)
	# Ao alto, o disco e a lista descem para o meio do painel quando o telemóvel lhe dá altura.
	var lift: float = (r.size.y - PANEL_MIN) * 0.5 if _tall else 0.0
	# O escolhido, grande, num disco com o aro na cor da equipa (a flutuar devagar).
	var dx: float = 150.0 if _tall else 132.0
	var dy: float = (190.0 if _tall else 166.0) + lift
	var c := r.position + Vector2(dx, dy + sin(_clock * 1.6 + phase) * 3.0)
	panel.draw_circle(c, 98.0, Color(color, 0.16))
	panel.draw_circle(c, 90.0, Color(0.045, 0.06, 0.11))
	panel.draw_arc(c, 94.0, 0.0, TAU, 72, color, 3.0, true)
	var tex: Texture2D = _portrait(skin)
	if tex != null:
		UiKit.disc_portrait(panel, tex, c, 92.0, Rect2(c - Vector2(92, 96), Vector2(184, 184)))
	var entry: Dictionary = Skins.CATALOG[skin]
	_center(r.position + Vector2(dx, dy + 128.0), String(entry.name), 26, UiKit.WHITE, _title)
	_center(r.position + Vector2(dx, dy + 152.0), String(entry.get("weapon", "")), 14, UiKit.MUTED, _strong)
	# A lista: os três robôs, cada um com o retrato, o nome e a ultimate.
	var lx: float = 306.0 if _tall else 254.0
	_text(r.position + Vector2(lx + 4.0, 84 + lift), "ESCOLHE O ROBÔ", 13, UiKit.SUN, _strong)
	for i in ROBOTS.size():
		var option: int = ROBOTS[i]
		var row := Rect2(r.position + Vector2(lx, 100 + lift + i * (84 if _tall else 80)), Vector2(r.size.x - lx - 20.0, 68 if _tall else 64))
		var on: bool = option == skin
		_box(row, ROW_HI if on else ROW_BG, color if on else Color(1, 1, 1, 0.08), 12, 3 if on else 1)
		if on:
			panel.draw_rect(Rect2(row.position + Vector2(0, 12), Vector2(5, row.size.y - 24)), color)
		var thumb := Rect2(row.position + Vector2(10, 7), Vector2(50, 50))
		panel.draw_rect(thumb, Color(0.05, 0.065, 0.11))
		var pic: Texture2D = _portrait(option)
		if pic != null:
			panel.draw_texture_rect(pic, thumb, false, Color(1, 1, 1) if on else Color(0.8, 0.82, 0.9))
		var info: Dictionary = Skins.CATALOG[option]
		_text(row.position + Vector2(72, 29), String(info.name), 19, UiKit.WHITE if on else Color(UiKit.WHITE, 0.8), _title)
		var ult: Dictionary = SiegePowers.info(SiegePowers.ultimate_for_skin(option))
		_text(row.position + Vector2(73, 50), "ULTIMATE · %s" % String(ult.get("name", "")).to_upper(), 11, Color(UiKit.SUN, 0.95 if on else 0.6), _strong)
		if info.has("hard_of"):
			# A etiqueta do corrompido, presa ao aro de cima (como um selo), sem tapar o nome.
			var tag := Rect2(row.position + Vector2(row.size.x - 100, -9), Vector2(86, 18))
			_box(tag, UiKit.CORAL, PANEL_BG, 9, 2)
			_center(tag.get_center() + Vector2(0, 4), "CORROMPIDO", 10, UiKit.WHITE, _strong)
		_hits.append({"rect": row, "id": id, "arg": option})

## O VS ao meio, entre os dois painéis.
func _versus(c: Vector2) -> void:
	panel.draw_circle(c, 40.0, Color(0, 0, 0, 0.35))
	panel.draw_circle(c, 34.0, Color(0.05, 0.06, 0.11))
	panel.draw_arc(c, 34.0, 0.0, TAU, 48, UiKit.SUN, 3.0, true)
	_center(c + Vector2(0, 10), "VS", 28, UiKit.WHITE, _title)

func _footer() -> void:
	var room_name := "CASTLE SIEGE" if room == "siege" else "JOGO ORIGINAL"
	# Ao alto, preso ao fundo da folha: o JOGAR fica onde está o polegar, seja qual for o telemóvel.
	var top: float = _h - 194.0 if _tall else 652.0
	_text(Vector2(36, top), room_name, 24, UiKit.WHITE, _title)
	var line := "%s contra %s  ·  a ultimate está sempre carregada" % [String(Skins.CATALOG[you].name), String(Skins.CATALOG[bot].name)]
	_text(Vector2(37, top + 28.0), line, 15, UiKit.MUTED, _strong)
	# JOGAR: a tecla amarela da casa, com o lábio por baixo e o respirar à volta; afunda quando se
	# toca. Ao alto, a toda a largura.
	var r := Rect2(32, _h - 134.0, 656, 84) if _tall else Rect2(924, 628, 320, 70)
	var sink: float = 4.0 if _press >= 0.0 else 0.0
	UiKit.halo(panel, r, _clock, UiKit.SUN, 18)
	_box(Rect2(r.position + Vector2(0, 7), r.size), UiKit.SUN_LIP, Color.TRANSPARENT, 18, 0)
	var face := Rect2(r.position + Vector2(0, sink), r.size)
	_box(face, UiKit.SUN, Color.TRANSPARENT, 18, 0)
	_center(face.get_center() + Vector2(0, 14 if _tall else 12), "JOGAR", 42 if _tall else 36, UiKit.INK, _title)
	_hits.append({"rect": Rect2(r.position, r.size + Vector2(0, 8)), "id": "go", "arg": null})

# ---------------------------------------------------------------- auxiliares

## A entrada do ecrã: de 0 a 1 em 0,3 s, a abrandar no fim.
func _arrive() -> float:
	var t: float = clampf(_clock / 0.3, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 3.0)

## O recorte da câmara e a barra de gestos (em unidades do ecrã): x = em cima, y = em baixo.
## O mesmo cálculo do game_hud.safe_insets().
func _insets(s: Vector2) -> Vector2:
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var screen: Vector2i = DisplayServer.window_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if screen.y <= 0 or safe.size.y <= 0:
		return Vector2.ZERO
	return Vector2(maxf(0, safe.position.y), maxf(0, screen.y - safe.end.y)) * (s.y / screen.y)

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

## Um raio pequeno (a ultimate carregada).
func _bolt(c: Vector2, h: float, color: Color) -> void:
	panel.draw_colored_polygon(PackedVector2Array([c + Vector2(2, -h), c + Vector2(-6, 2), c + Vector2(-1, 2), c + Vector2(-3, h),
		c + Vector2(6, -2), c + Vector2(1, -2)]), color)

func _text(at: Vector2, text: String, size: int, color: Color, font: Font = null) -> void:
	panel.draw_string(font if font != null else _body, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _center(at: Vector2, text: String, size: int, color: Color, font: Font = null) -> void:
	var f: Font = font if font != null else _body
	var w: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	panel.draw_string(f, Vector2(at.x - w * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _right(at: Vector2, text: String, size: int, color: Color, font: Font = null) -> void:
	var f: Font = font if font != null else _body
	var w: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	panel.draw_string(f, Vector2(at.x - w, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _portrait(skin: int) -> Texture2D:
	return _load("res://art/robots/portraits/cast_%d.png" % skin)

func _load(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]

## Um clique do menu (Interface Sounds do Kenney, CC0).
func _ui_sound(sound: String) -> void:
	var path := "res://audio/sfx/kenney/%s.ogg" % sound
	if not ResourceLoader.exists(path):
		return
	if _ui == null:
		_ui = AudioStreamPlayer.new()
		_ui.volume_db = -8.0
		add_child(_ui)
	_ui.stream = load(path)
	_ui.play()
