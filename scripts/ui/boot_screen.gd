extends Node
## O ecrã de entrada, a seguir ao ecrã do Godot: os robôs do jogo em imagens que passam em fundo (a aproximar
## devagar e a trocar a cada poucos segundos), o logótipo, e em baixo um combo para experimentar com a barra de
## carregamento; quando o jogo está pronto, a barra dá lugar à tecla TOCA PARA JOGAR (loading_art.gd). Carrega o
## jogo (main.tscn) numa thread; o lobby monta-se por baixo deste ecrã, que só se apaga quando se toca. Ao alto,
## como os menus (e também se vê bem deitado, no computador).

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const LoadingArt = preload("res://scripts/ui/loading_art.gd")

const MAIN := "res://scenes/main.tscn"
const IMAGES := LoadingArt.PICTURES
const SLIDE := 4.6                 # cada imagem (s)
const FADE := 0.7                  # a passagem de uma para a outra

var layer: CanvasLayer
var panel: Control
var game: Node = null              # o jogo, depois de carregado (fica na raiz)
var _clock := 0.0
var _progress := 0.0               # o que já está carregado (0 a 1)
var _bar := 0.0                    # o que a barra mostra (anda atrás do progresso)
var _ready_at := -1.0              # quando ficou pronto para tocar
var _leaving := -1.0               # a apagar-se (s), depois do toque
var _tex: Array = []
var _pending: Array = []           # as imagens que ainda estão a carregar (numa thread)
var art := LoadingArt.new()
var _step := "1/3"                 # o passo do arranque (pequeno, em baixo: se prender, vê-se onde)
var _title: Font
var _strong: Font

func _ready() -> void:
	name = "Entrada"
	# The menus' units from the first frame: 720 on the short side, whichever way the screen is
	# held (main.gd keeps it so once the game is up).
	var window: Window = get_window()
	window.content_scale_size = Vector2i(720, 1280) if window.size.y > window.size.x else Vector2i(1280, 720)
	layer = CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	panel.draw.connect(_draw)
	panel.gui_input.connect(_on_input)
	layer.add_child(panel)
	_title = UiKit.title_font()
	_strong = UiKit.strong_font()
	# The first picture now, so the screen opens on it; the others load beside the game and join
	# the show as they arrive (long before the first one has had its turn).
	for path in IMAGES:
		if not ResourceLoader.exists(path):
			continue
		if _tex.is_empty():
			_tex.append(load(path))
		elif ResourceLoader.load_threaded_request(path) == OK:
			_pending.append(path)
	if ResourceLoader.load_threaded_request(MAIN, "", true) != OK:
		_open_game(load(MAIN))

func _process(dt: float) -> void:
	_clock += dt
	for path in _pending.duplicate():
		var status: int = ResourceLoader.load_threaded_get_status(path)
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			var tex = ResourceLoader.load_threaded_get(path)
			if tex is Texture2D:
				_tex.append(tex)
			_pending.erase(path)
		elif status != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_pending.erase(path)
	if game == null:
		var got: Array = []
		var status: int = ResourceLoader.load_threaded_get_status(MAIN, got)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_progress = 0.85 * float(got[0]) if not got.is_empty() else _progress
		elif status == ResourceLoader.THREAD_LOAD_LOADED:
			_progress = 0.9
			if _bar >= 0.86:
				# A barra chegou lá: monta-se o jogo (o lobby) por baixo deste ecrã.
				# O passo escreve-se um fotograma antes, para se ver se prender aqui.
				if _step != "2/3":
					_step = "2/3"
				else:
					_open_game(ResourceLoader.load_threaded_get(MAIN))
		else:
			_open_game(load(MAIN))
	elif _ready_at < 0.0 and _bar >= 0.999:
		_ready_at = _clock
	_bar = move_toward(_bar, _progress, dt * (1.4 if game != null else 0.9))
	if _leaving >= 0.0:
		_leaving += dt
		panel.modulate.a = 1.0 - clampf(_leaving / 0.4, 0.0, 1.0)
		if _leaving >= 0.4:
			queue_free()
			return
	panel.queue_redraw()

func _open_game(scene: PackedScene) -> void:
	if game != null or scene == null:
		return
	game = scene.instantiate()
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	_progress = 1.0
	_step = "3/3"

func _on_input(event: InputEvent) -> void:
	var touched: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed) or (event is InputEventKey and event.pressed)
	if touched and _ready_at >= 0.0 and _clock - _ready_at > 0.25 and _leaving < 0.0:
		_leaving = 0.0
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		_on_input(event)

## Pronto a tocar (para os testes e para quem quer saltar a entrada).
func ready_to_play() -> bool:
	return _ready_at >= 0.0

func dismiss() -> void:
	if _leaving < 0.0:
		_leaving = 0.0

# ---------------------------------------------------------------- desenho

func _draw() -> void:
	var s: Vector2 = panel.size
	panel.draw_rect(Rect2(Vector2.ZERO, s), UiKit.NIGHT)
	_slides(s)
	var arrive: float = 1.0 - pow(1.0 - clampf(_clock / 0.6, 0.0, 1.0), 3.0)
	var k: float = clampf(minf(s.x / 720.0, s.y / 1100.0), 0.6, 1.6)
	var safe: Vector4 = UiKit.safe_margins(s)
	# Em baixo, sempre no mesmo sítio: o combo que está a passar e, por baixo, a barra ou a tecla.
	var wide: float = minf(s.x - 48.0 * k, 660.0 * k)
	var foot := Rect2(s.x * 0.5 - wide * 0.5, s.y - safe.w - 46.0 * k - 84.0 * k, wide, 84.0 * k)
	var card := Rect2(foot.position.x, foot.position.y - 22.0 * k - 96.0 * k, wide, 96.0 * k)
	LoadingArt.shade(panel, s, card.position.y)
	_logo(Vector2(s.x * 0.5, safe.y + 96.0 * k - (1.0 - arrive) * 24.0 * k), k, arrive)
	art.card(panel, card, k, _clock, arrive)
	if _ready_at < 0.0:
		LoadingArt.bar(panel, foot.grow_individual(0, -10.0 * k, 0, -10.0 * k), k, tr("A PREPARAR A ARENA…"), _bar, arrive)
	else:
		LoadingArt.key(panel, foot, k, tr("TOCA PARA JOGAR"), _clock - _ready_at)
	var version: String = String(ProjectSettings.get_setting("application/config/version", ""))
	if version != "":
		_center(Vector2(s.x * 0.5, s.y - safe.w - 18.0 * k), "v%s" % version + ("" if _ready_at >= 0.0 else " · " + _step), int(12 * k), Color(UiKit.MUTED, 0.55), _strong)

## As imagens do jogo: cada uma aproxima-se devagar; a seguinte aparece por cima a acender.
func _slides(s: Vector2) -> void:
	if _tex.is_empty():
		return
	var n: int = _tex.size()
	var i: int = int(_clock / SLIDE) % n
	var t: float = fmod(_clock, SLIDE)
	UiKit.cover(panel, _tex[i], Rect2(Vector2.ZERO, s), LoadingArt.focus(_tex[i], s), Color.WHITE, 1.0 + 0.07 * (t / SLIDE))
	if t > SLIDE - FADE:
		var a: float = (t - (SLIDE - FADE)) / FADE
		UiKit.cover(panel, _tex[(i + 1) % n], Rect2(Vector2.ZERO, s), LoadingArt.focus(_tex[(i + 1) % n], s), Color(1, 1, 1, a), 1.0)

## O logótipo numa linha só, para a imagem ficar à vista, com o traço da cor da ação e o lema por baixo.
func _logo(c: Vector2, k: float, a: float) -> void:
	var size: int = int(104.0 * k)
	var word := "CHARGE ARENA"
	var w: float = _title.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var most: float = panel.size.x - 72.0 * k
	if w > most:
		size = int(size * most / w)
		w = _title.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := Vector2(c.x - w * 0.5, c.y + size * 0.30)
	panel.draw_string_outline(_title, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, size, int(14 * k), Color(UiKit.NIGHT, 0.75 * a))
	panel.draw_string(_title, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(UiKit.WHITE, a))
	UiKit.slab(panel, Rect2(at.x, at.y + 16.0 * k, w, 9.0 * k), Color(UiKit.SUN, a), 5.0 * k)
	var motto := tr("ROBÔS · TIJOLOS · COMBOS")
	var small: Font = UiKit.label_font()
	var line: float = small.get_string_size(motto, HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * k)).x
	panel.draw_string_outline(small, Vector2(c.x - line * 0.5, at.y + 52.0 * k), motto, HORIZONTAL_ALIGNMENT_LEFT, -1, int(20 * k), int(7 * k), Color(UiKit.NIGHT, 0.7 * a))
	_center(Vector2(c.x, at.y + 52.0 * k), motto, int(20 * k), Color(UiKit.WHITE, 0.95 * a), small)

func _center(at: Vector2, text: String, size: int, color: Color, font: Font) -> void:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	panel.draw_string(font, Vector2(at.x - w * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
