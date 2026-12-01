extends CanvasLayer
## A sala de treino do APK de treino: escolhe-se a sala (o Castle Siege ou o jogo original), o
## teu robô e o do bot (BIT, GANCHO ou o GANCHO NEGRO, o corrompido). A ultimate está sempre
## carregada. Desenhado à mão numa folha de 1280×720, como a escolha do Castle Siege
## (siege_pick.gd), com as letras e as cores da casa (ui_kit.gd).

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")

signal chosen(choice: Array)        # [sala ("siege" ou "arena"), a tua skin, a skin do bot]

const SHEET := Vector2(1280, 720)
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

func _input(event: InputEvent) -> void:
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
	if _press >= 0.0:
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

# ---------------------------------------------------------------- desenho (numa folha 1280×720)

func _draw() -> void:
	var s: Vector2 = panel.size
	panel.draw_rect(Rect2(Vector2.ZERO, s), BG)
	_k = minf(s.x / SHEET.x, s.y / SHEET.y)
	_o = (s - SHEET * _k) * 0.5
	# Entra a subir um pouco (e a acender: _process).
	panel.draw_set_transform(_o + Vector2(0, (1.0 - _arrive()) * 14.0 * _k), 0.0, Vector2(_k, _k))
	_hits.clear()
	_glow(Vector2(316, 470), UiKit.CYAN)
	_glow(Vector2(964, 470), UiKit.CORAL)
	_header()
	_rooms()
	_player(Rect2(36, 262, 560, 344), "TU", "A TUA EQUIPA · AZUL", UiKit.CYAN, you, "you", 0.0)
	_player(Rect2(684, 262, 560, 344), "BOT", "O ADVERSÁRIO · VERMELHO", UiKit.CORAL, bot, "bot", 1.7)
	_versus(Vector2(640, 434))
	_footer()

## Um brilho suave por trás de cada painel, na cor da equipa.
func _glow(c: Vector2, color: Color) -> void:
	for i in 6:
		panel.draw_circle(c, 330.0 - i * 45.0, Color(color, 0.018))

func _header() -> void:
	_text(Vector2(36, 66), "SALA DE TREINO", 40, UiKit.WHITE, _title)
	_text(Vector2(38, 94), "Escolhe a sala, o teu robô e o do bot.", 15, UiKit.MUTED, _strong)
	var pill := Rect2(918, 38, 326, 38)
	_box(pill, Color(0.08, 0.07, 0.03, 0.9), UiKit.SUN, 19, 2)
	_bolt(pill.position + Vector2(26, 19), 11.0, UiKit.SUN)
	_center(pill.get_center() + Vector2(10, 6), "ULTIMATE SEMPRE CARREGADA", 15, UiKit.SUN, _strong)

func _rooms() -> void:
	_text(Vector2(36, 128), "SALA", 15, UiKit.SUN, _strong)
	for i in ROOMS.size():
		var info: Dictionary = ROOMS[i]
		var r := Rect2(36 + i * 612, 138, 596, 108)
		var on: bool = room == String(info.id)
		var tex: Texture2D = _load(String(info.image))
		panel.draw_rect(r, ROW_BG)
		if tex != null:
			_cover(tex, r, float(info.focus), Color(1, 1, 1) if on else Color(0.42, 0.45, 0.55))
		# Um gradiente escuro da esquerda, para o texto se ler por cima da imagem.
		var dark := Color(0.02, 0.03, 0.07, 0.9)
		var clear := Color(0.02, 0.03, 0.07, 0.0)
		panel.draw_polygon(PackedVector2Array([r.position, r.position + Vector2(r.size.x * 0.62, 0), r.end - Vector2(r.size.x * 0.38, 0), r.position + Vector2(0, r.size.y)]),
			PackedColorArray([dark, clear, clear, dark]))
		_text(r.position + Vector2(24, 52), String(info.name), 30, UiKit.WHITE if on else Color(UiKit.WHITE, 0.75), _title)
		_text(r.position + Vector2(25, 80), String(info.about), 15, UiKit.MUTED if on else Color(UiKit.MUTED, 0.7), _strong)
		if on:
			panel.draw_rect(r, UiKit.SUN, false, 3.0)
			_check(r.position + Vector2(r.size.x - 30, 30), UiKit.SUN)
		else:
			panel.draw_rect(r, Color(1, 1, 1, 0.12), false, 1.5)
		_hits.append({"rect": r, "id": "room", "arg": String(info.id)})

func _player(r: Rect2, who: String, team_line: String, color: Color, skin: int, id: String, phase: float) -> void:
	_box(r, PANEL_BG, Color(color, 0.5), 16, 2)
	panel.draw_rect(Rect2(r.position + Vector2(16, 0), Vector2(r.size.x - 32, 5)), color)
	_text(r.position + Vector2(24, 44), who, 28, color, _title)
	_right(r.position + Vector2(r.size.x - 24, 40), team_line, 13, UiKit.MUTED, _strong)
	# O escolhido, grande, num disco com o aro na cor da equipa (a flutuar devagar).
	var c := r.position + Vector2(132, 166 + sin(_clock * 1.6 + phase) * 3.0)
	panel.draw_circle(c, 98.0, Color(color, 0.16))
	panel.draw_circle(c, 90.0, Color(0.045, 0.06, 0.11))
	panel.draw_arc(c, 94.0, 0.0, TAU, 72, color, 3.0, true)
	var tex: Texture2D = _portrait(skin)
	if tex != null:
		_disc_portrait(tex, c, 92.0, Rect2(c - Vector2(92, 96), Vector2(184, 184)))
	var entry: Dictionary = Skins.CATALOG[skin]
	_center(r.position + Vector2(132, 294), String(entry.name), 26, UiKit.WHITE, _title)
	_center(r.position + Vector2(132, 318), String(entry.get("weapon", "")), 14, UiKit.MUTED, _strong)
	# A lista: os três robôs, cada um com o retrato, o nome e a ultimate.
	_text(r.position + Vector2(258, 84), "ESCOLHE O ROBÔ", 13, UiKit.SUN, _strong)
	for i in ROBOTS.size():
		var option: int = ROBOTS[i]
		var row := Rect2(r.position + Vector2(254, 100 + i * 80), Vector2(282, 64))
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
	_text(Vector2(36, 652), room_name, 24, UiKit.WHITE, _title)
	var line := "%s contra %s  ·  a ultimate está sempre carregada" % [String(Skins.CATALOG[you].name), String(Skins.CATALOG[bot].name)]
	_text(Vector2(37, 680), line, 15, UiKit.MUTED, _strong)
	# JOGAR: a tecla amarela da casa, com o lábio por baixo; afunda quando se toca.
	var r := Rect2(924, 628, 320, 70)
	var sink: float = 4.0 if _press >= 0.0 else 0.0
	var pulse: float = 0.5 + 0.5 * sin(_clock * 3.0)
	_box(r.grow(6.0 + pulse * 3.0), Color(UiKit.SUN, 0.1 + pulse * 0.08), Color.TRANSPARENT, 24, 0)
	_box(Rect2(r.position + Vector2(0, 7), r.size), UiKit.SUN_LIP, Color.TRANSPARENT, 18, 0)
	var face := Rect2(r.position + Vector2(0, sink), r.size)
	_box(face, UiKit.SUN, Color.TRANSPARENT, 18, 0)
	_center(face.get_center() + Vector2(0, 12), "JOGAR", 36, UiKit.INK, _title)
	_hits.append({"rect": Rect2(r.position, r.size + Vector2(0, 8)), "id": "go", "arg": null})

# ---------------------------------------------------------------- auxiliares

## A entrada do ecrã: de 0 a 1 em 0,3 s, a abrandar no fim.
func _arrive() -> float:
	var t: float = clampf(_clock / 0.3, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 3.0)

## O retrato `tex` (desenhado em `r`) dentro do disco de centro `c`: a metade de baixo fica cortada
## pelo círculo e a de cima fica livre, para a cabeça e os ombros saírem do aro.
func _disc_portrait(tex: Texture2D, c: Vector2, radius: float, r: Rect2) -> void:
	var pts := PackedVector2Array([Vector2(c.x - radius, r.position.y), Vector2(c.x + radius, r.position.y)])
	for i in 33:
		var a: float = PI * float(i) / 32.0
		pts.append(c + Vector2(cos(a), sin(a)) * radius)
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append((p - r.position) / r.size)
	panel.draw_polygon(pts, PackedColorArray([Color.WHITE]), uvs, tex)

## A imagem `tex` a encher `r` (corta o que sobra), centrada na altura `focus` (0 a 1).
func _cover(tex: Texture2D, r: Rect2, focus: float, tint: Color) -> void:
	var ts: Vector2 = tex.get_size()
	var fit: float = maxf(r.size.x / ts.x, r.size.y / ts.y)
	var src := Vector2(r.size.x / fit, r.size.y / fit)
	var at := Vector2((ts.x - src.x) * 0.5, clampf(ts.y * focus - src.y * 0.5, 0.0, ts.y - src.y))
	panel.draw_texture_rect_region(tex, r, Rect2(at, src), tint)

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

## O visto da sala escolhida: um disco com o tique.
func _check(c: Vector2, color: Color) -> void:
	panel.draw_circle(c, 15.0, color)
	panel.draw_polyline(PackedVector2Array([c + Vector2(-7, 0), c + Vector2(-2, 6), c + Vector2(8, -6)]), UiKit.INK, 3.5, true)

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
