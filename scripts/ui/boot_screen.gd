extends Node
## O ecrã de entrada, a seguir ao ecrã do Godot: imagens do jogo a passar em fundo (a aproximar
## devagar e a trocar a cada poucos segundos), o logótipo, a barra de carregamento com uma dica e,
## quando o jogo está pronto, TOCA PARA JOGAR. Carrega o jogo (main.tscn) numa thread; o lobby
## monta-se por baixo deste ecrã, que só se apaga quando se toca. Ao alto, como os menus (e também
## se vê bem deitado, no computador).

const UiKit = preload("res://scripts/ui/ui_kit.gd")

const MAIN := "res://scenes/main.tscn"
const IMAGES := ["res://art/ui/entrada/entrada_1.jpg", "res://art/ui/entrada/entrada_2.jpg",
	"res://art/ui/entrada/entrada_3.jpg", "res://art/ui/entrada/entrada_4.jpg", "res://art/ui/entrada/entrada_5.jpg"]
const SLIDE := 3.8                 # cada imagem (s)
const FADE := 0.9                  # a passagem de uma para a outra
const TIPS := ["SOBRECARGA: leva a Carga ao núcleo inimigo. Três sobrecargas ganham.",
	"No hangar, o braço de cada robô mostra a mecânica: o BIT faz mão, o GANCHO faz âncora.",
	"Parte os tijolos do castelo inimigo: cada um dá moedas para a loja.",
	"O gancho do GANCHO puxa quem leva a Carga e fica com ela.",
	"Com a Carga, o botão PASSAR atira-a a um colega.",
	"Escolhe duas abilidades e a ultimate do teu robô antes de entrar."]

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
var _tip := 0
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
	_tip = randi() % TIPS.size()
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
	# O escuro em cima e em baixo, para se lerem o logótipo e a barra.
	var top := Color(UiKit.NIGHT, 0.78)
	var clear := Color(UiKit.NIGHT, 0.0)
	var bottom := Color(UiKit.NIGHT, 0.94)
	panel.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, s.y * 0.36), Vector2(0, s.y * 0.36)]), PackedColorArray([top, top, clear, clear]))
	panel.draw_polygon(PackedVector2Array([Vector2(0, s.y * 0.5), Vector2(s.x, s.y * 0.5), Vector2(s.x, s.y), Vector2(0, s.y)]), PackedColorArray([clear, clear, bottom, bottom]))
	var arrive: float = 1.0 - pow(1.0 - clampf(_clock / 0.6, 0.0, 1.0), 3.0)
	var k: float = clampf(minf(s.x / 720.0, s.y / 1100.0), 0.6, 1.6)
	_logo(Vector2(s.x * 0.5, s.y * 0.17 + (1.0 - arrive) * 20.0 * k), k, arrive)
	# Em baixo: a barra e a dica; pronto, o TOCA PARA JOGAR.
	var w: float = minf(s.x - 64.0 * k, 560.0 * k)
	var bar := Rect2(Vector2(s.x * 0.5 - w * 0.5, s.y - 150.0 * k), Vector2(w, 10.0 * k))
	if _ready_at < 0.0:
		UiKit.box(panel, bar.grow(3.0 * k), Color(UiKit.PANEL, 0.9), Color(UiKit.PANEL_EDGE, 0.9), true)
		if _bar > 0.01:
			UiKit.box(panel, Rect2(bar.position, Vector2(maxf(bar.size.x * _bar, 10.0 * k), bar.size.y)), UiKit.SUN, Color.TRANSPARENT, true)
		_center(Vector2(s.x * 0.5, bar.position.y - 16.0 * k), tr("A PREPARAR A ARENA… %d%%") % int(round(_bar * 100.0)), int(16 * k), Color(UiKit.WHITE, 0.9 * arrive), _strong)
	else:
		var pulse: float = 0.5 + 0.5 * sin((_clock - _ready_at) * 4.0)
		var t: float = clampf((_clock - _ready_at) / 0.35, 0.0, 1.0)
		var size: int = int(36.0 * k)
		_center(Vector2(s.x * 0.5, bar.position.y + 4.0 * k), tr("TOCA PARA JOGAR"), size, Color(UiKit.SUN.lerp(Color.WHITE, 0.25 * pulse), t), _title)
	# The pictures' dots: which of them is showing.
	if _tex.size() > 1:
		var n: int = _tex.size()
		var shown: int = int(_clock / SLIDE) % n
		for i in n:
			var dot := Vector2(s.x * 0.5 + (float(i) - float(n - 1) * 0.5) * 16.0 * k, bar.position.y + 28.0 * k)
			panel.draw_circle(dot, (4.0 if i == shown else 3.0) * k, Color(UiKit.SUN, 0.95 * arrive) if i == shown else Color(UiKit.WHITE, 0.35 * arrive))
	panel.draw_multiline_string(_strong, Vector2(s.x * 0.5 - w * 0.5, bar.position.y + 58.0 * k), tr(TIPS[_tip]), HORIZONTAL_ALIGNMENT_CENTER, w, int(15 * k), 2, Color(UiKit.MUTED, 0.85 * arrive))
	var version: String = String(ProjectSettings.get_setting("application/config/version", ""))
	if version != "":
		_center(Vector2(s.x * 0.5, s.y - 22.0 * k), "v%s" % version + ("" if _ready_at >= 0.0 else " · " + _step), int(12 * k), Color(UiKit.MUTED, 0.45), _strong)

## As imagens do jogo: cada uma aproxima-se devagar; a seguinte aparece por cima a acender.
func _slides(s: Vector2) -> void:
	if _tex.is_empty():
		UiKit.glow(panel, s * 0.5, s.length() * 0.45, UiKit.CYAN, 0.03)
		return
	var n: int = _tex.size()
	var i: int = int(_clock / SLIDE) % n
	var t: float = fmod(_clock, SLIDE)
	UiKit.cover(panel, _tex[i], Rect2(Vector2.ZERO, s), 0.5, Color.WHITE, 1.0 + 0.07 * (t / SLIDE))
	if t > SLIDE - FADE:
		var a: float = (t - (SLIDE - FADE)) / FADE
		UiKit.cover(panel, _tex[(i + 1) % n], Rect2(Vector2.ZERO, s), 0.5, Color(1, 1, 1, a), 1.0)

## O logótipo: o raio no ecrã redondo e CHARGE ARENA, como no jogo, em grande.
func _logo(c: Vector2, k: float, a: float) -> void:
	var r: float = 34.0 * k
	UiKit.glow(panel, c + Vector2(0, 6.0 * k), 200.0 * k, UiKit.SUN, 0.03 * a)
	UiKit.disc(panel, c + Vector2(0, -52.0 * k), r, Color(UiKit.PANEL, 0.95 * a))
	UiKit.ring(panel, c + Vector2(0, -52.0 * k), r, Color(UiKit.SUN, 0.9 * a))
	var b: Vector2 = c + Vector2(0, -52.0 * k)
	var kk: float = r / 14.0
	panel.draw_polyline(PackedVector2Array([b + Vector2(4, -10) * kk, b + Vector2(-5, 1) * kk, b + Vector2(3, 1) * kk, b + Vector2(-3, 10) * kk]), Color(UiKit.SUN, a), 2.6 * kk, true)
	var size: int = int(58.0 * k)
	var w: float = _title.get_string_size("CHARGE ARENA", HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	panel.draw_string_outline(_title, Vector2(c.x - w * 0.5, c.y + 30.0 * k), "CHARGE ARENA", HORIZONTAL_ALIGNMENT_LEFT, -1, size, int(10 * k), Color(UiKit.NIGHT, 0.85 * a))
	panel.draw_string(_title, Vector2(c.x - w * 0.5, c.y + 30.0 * k), "CHARGE ARENA", HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(UiKit.WHITE, a))
	_center(Vector2(c.x, c.y + 60.0 * k), tr("ROBÔS · TIJOLOS · CASTELOS"), int(15 * k), Color(UiKit.SUN, 0.95 * a), _strong)

func _center(at: Vector2, text: String, size: int, color: Color, font: Font) -> void:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	panel.draw_string(font, Vector2(at.x - w * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
