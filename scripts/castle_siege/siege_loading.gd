extends CanvasLayer
## O ecrã de carregamento do Castle Siege, na horizontal: os cartões das duas equipas (a azul à
## esquerda, a vermelha à direita), cada um com o retrato do robô, o nome, quem o joga, a
## ultimate e as duas abilidades iniciais; por baixo, a barra do que falta preparar (mapa,
## castelos, robôs e os caminhos dos bots). Quando acaba, desvanece e começa a partida.

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")
const Config = preload("res://scripts/castle_siege/siege_config.gd")

signal finished

const SHEET := Vector2(1280, 720)
const MUTED := Color(0.62, 0.68, 0.8)
const TIPS := ["Ganha quem partir o último tijolo do castelo inimigo (ou mais, ao fim de 10 minutos).",
	"Empurra o joystick até ao cadeado e larga: o robô corre sozinho.",
	"Cada tijolo inimigo partido dá 30 de moeda. Gasta-a na LOJA.",
	"Dentro do teu castelo não levas dano e o inimigo não entra.",
	"MIRAR: zoom, a arma ao olho e tiros mais certeiros. Na cabeça é crítico.",
	"RECONSTRUÇÃO e SOLDA salvam o teu castelo quando ele está a cair."]

var lineup: Array = []            # [{team, skin, who, abilities, ultimate}]
var progress: float = 0.0
var panel: Control
var _font: Font
var _title: Font
var _tex: Dictionary = {}
var _shown := 0.0
var _fade := -1.0
var _tip := ""
var nexus := false
const NEXUS_TIPS := ["Quem leva a Carga vê a planta do piso. Toca nela para alternar a rota.",
	"Destrói o gerador para abrir atalhos aos restantes objetivos.",
	"Se o inimigo instalar a Carga, tens oito segundos. Defende o anel durante quatro para a desativar.",
	"O túnel de manutenção liga os dois lados do complexo. Procura as escadas no setor A."]
var objective := "cerco"          # na SOBRECARGA, as dicas são as do objetivo novo
const OVERLOAD_TIPS := ["Leva a Carga ao núcleo inimigo e liga-a: 3 sobrecargas ganham a partida.",
	"Levas a Carga? Podes disparar em andamento. Usa PASSAR para a lançar a um colega mais adiantado.",
	"Núcleo ligado no teu castelo? Fica 3 segundos no anel para o desligar.",
	"O GANCHO puxa quem leva a Carga e rouba-a.",
	"Quem leva a Carga vê-se através das paredes: protege-o.",
	"Depois de um boom, o castelo atingido fica 10 segundos com escudo."]

func setup(p_lineup: Array) -> void:
	lineup = p_lineup

func _ready() -> void:
	layer = 12
	name = "Carregamento"
	_font = UiKit.strong_font()
	_title = UiKit.title_font()
	var tips: Array = OVERLOAD_TIPS if objective == "sobrecarga" else TIPS
	if nexus and objective == "sobrecarga":
		tips = NEXUS_TIPS
	_tip = tips[randi() % tips.size()]
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	panel.draw.connect(_draw)
	add_child(panel)

## Há quanto tempo está à vista (s).
func shown() -> float:
	return _shown

## Acaba: desvanece e sai.
func close() -> void:
	if _fade < 0.0:
		_fade = 0.0

func _process(dt: float) -> void:
	_shown += dt
	if _fade >= 0.0:
		_fade += dt
		if _fade >= 0.45:
			finished.emit()
			queue_free()
			return
	panel.queue_redraw()

func _draw() -> void:
	var s: Vector2 = panel.size
	var a: float = 1.0 - clampf(_fade / 0.45, 0.0, 1.0) if _fade >= 0.0 else 1.0
	panel.draw_rect(Rect2(Vector2.ZERO, s), Color(0.03, 0.04, 0.08, a))
	var k: float = minf(s.x / SHEET.x, s.y / SHEET.y)
	panel.draw_set_transform((s - SHEET * k) * 0.5, 0.0, Vector2(k, k))
	_center(Vector2(640, 60), "CASTLE SIEGE", 34, Color(1, 1, 1, a), _title)
	var blue: Array = lineup.filter(func(e): return int(e.team) == Config.TEAM_BLUE)
	var red: Array = lineup.filter(func(e): return int(e.team) == Config.TEAM_RED)
	var w: float = 190.0
	var gap: float = 16.0
	for side in 2:
		var team_list: Array = blue if side == 0 else red
		var n: int = team_list.size()
		var total: float = n * w + (n - 1) * gap
		var x0: float = (590.0 - total) if side == 0 else 690.0
		for i in n:
			var slide: float = clampf((_shown - 0.08 * i) / 0.35, 0.0, 1.0)
			var off: float = (1.0 - slide) * (-60.0 if side == 0 else 60.0)
			_card(Rect2(Vector2(x0 + i * (w + gap) + off, 110), Vector2(w, 430)), team_list[i], a * slide)
	_center(Vector2(640, 340), "VS", 46, Color(1, 1, 1, a), _title)
	# A barra do carregamento e uma dica.
	var bar := Rect2(Vector2(240, 600), Vector2(800, 10))
	panel.draw_rect(bar, Color(1, 1, 1, 0.12 * a))
	panel.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(progress, 0.0, 1.0), bar.size.y)), Color(Color("ffcf4a"), a))
	_center(Vector2(640, 586), "A preparar o campo de batalha… %d%%" % int(progress * 100.0), 15, Color(1, 1, 1, 0.85 * a))
	_center(Vector2(640, 644), _tip, 14, Color(MUTED, a))
	panel.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _card(r: Rect2, e: Dictionary, a: float) -> void:
	var color: Color = Config.team_color(int(e.team))
	panel.draw_rect(r, Color(0.08, 0.1, 0.17, a))
	panel.draw_rect(Rect2(r.position, Vector2(r.size.x, 6)), Color(color, a))
	var por := Rect2(r.position + Vector2(5, 12), Vector2(r.size.x - 10, r.size.x - 10))
	panel.draw_rect(por, Color(color.darkened(0.6), 0.6 * a))
	var tex: Texture2D = _load("res://art/robots/portraits/cast_%d.png" % int(e.skin))
	if tex != null:
		panel.draw_texture_rect(tex, por, false, Color(1, 1, 1, a))
	var name: String = String(Skins.CATALOG[int(e.skin)].name)
	_center(Vector2(r.get_center().x, por.end.y + 28), name, 19, Color(1, 1, 1, a), _title)
	_center(Vector2(r.get_center().x, por.end.y + 50), String(e.who), 14, Color(color.lightened(0.3), a))
	# A ultimate e as duas abilidades.
	var icons: Array = [String(e.ultimate)] + Array(e.abilities)
	for i in icons.size():
		var ic: Texture2D = _load(SiegePowers.icon_path(String(icons[i])))
		var size: float = 46.0 if i == 0 else 38.0
		var x: float = r.position.x + 14.0 + (0.0 if i == 0 else 60.0 + (i - 1) * 50.0)
		var y: float = por.end.y + 66.0 + (0.0 if i == 0 else 4.0)
		if ic != null:
			panel.draw_texture_rect(ic, Rect2(Vector2(x, y), Vector2(size, size)), false, Color(1, 1, 1, a))
		if i == 0:
			panel.draw_rect(Rect2(Vector2(x, y), Vector2(size, size)), Color(Color("ffcf4a"), a), false, 2.0)
	var mine: float = clampf(progress * (1.0 if bool(e.get("local", false)) else 1.6), 0.0, 1.0)
	var pb := Rect2(Vector2(r.position.x + 12, r.end.y - 18), Vector2(r.size.x - 24, 6))
	panel.draw_rect(pb, Color(1, 1, 1, 0.12 * a))
	panel.draw_rect(Rect2(pb.position, Vector2(pb.size.x * mine, pb.size.y)), Color(color, a))

func _center(at: Vector2, text: String, size: int, color: Color, font: Font = null) -> void:
	var f: Font = font if font != null else _font
	var w: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	panel.draw_string(f, Vector2(at.x - w * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _load(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]
