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
const FFA_TIPS := ["Todos contra todos: ganha quem tiver mais abates ao fim de 5 minutos.",
	"Arrasta o joystick da direita para apontar e larga para disparar; um toque rápido dispara ao mais perto.",
	"Quem é destruído renasce no nascimento mais longe dos inimigos."]
var ffa := false                   # o MATA-MATA: os dez numa fila, sem VS
const BACKDROP := "res://art/ui/treino/sala_siege.jpg"   # o Castle Siege, em fundo
const BACKDROP_FFA := "res://art/ui/treino/sala_matamata.jpg"   # o MATA-MATA, em fundo
var _base_o := Vector2.ZERO        # a folha no ecrã (para desenhar rodado por cima dela)
var _base_k := 1.0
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
	if ffa:
		tips = FFA_TIPS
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

## O ecrã ainda ao alto (o telemóvel roda daqui a nada: a escolha foi ao alto)?
func turning() -> bool:
	return panel != null and panel.size.y > panel.size.x

## O cartão `i` de uma equipa de `n` (lado 0 = azul, à esquerda; 1 = vermelho), na folha de
## 1280×720: cada equipa cabe na sua metade, seja 1, 2 ou 3; a entrada (`slide` de 0 a 1) sobe um
## pouco no seu lugar, sem sair do ecrã nem passar para cima do VS.
static func card_rect(side: int, i: int, n: int, slide: float = 1.0) -> Rect2:
	var gap := 14.0
	var w: float = minf(190.0, (560.0 - (n - 1) * gap) / maxf(n, 1))
	var total: float = n * w + (n - 1) * gap
	var x0: float = (600.0 - total) if side == 0 else 680.0
	return Rect2(Vector2(x0 + i * (w + gap), 110.0 + (1.0 - slide) * 30.0), Vector2(w, 430))

## O cartão `i` de `n` numa fila só (o MATA-MATA: todos contra todos).
static func ffa_rect(i: int, n: int, slide: float = 1.0) -> Rect2:
	var gap := 10.0
	var w: float = minf(150.0, (1200.0 - (n - 1) * gap) / maxf(n, 1))
	var total: float = n * w + (n - 1) * gap
	return Rect2(Vector2((1280.0 - total) * 0.5 + i * (w + gap), 110.0 + (1.0 - slide) * 30.0), Vector2(w, 300))

func _draw() -> void:
	var s: Vector2 = panel.size
	var a: float = 1.0 - clampf(_fade / 0.45, 0.0, 1.0) if _fade >= 0.0 else 1.0
	panel.draw_rect(Rect2(Vector2.ZERO, s), Color(0.03, 0.04, 0.08, a))
	if turning():
		_base_o = Vector2.ZERO
		_base_k = 1.0
		_draw_turn(s, a)
		return
	# Em fundo, o Castle Siege (escurecido, com um zoom lento), para as cartas e as letras se lerem.
	var bg: Texture2D = _load(BACKDROP_FFA if ffa else BACKDROP)
	if bg != null:
		UiKit.cover(panel, bg, Rect2(Vector2.ZERO, s), 0.6, Color(0.4, 0.44, 0.56, a), 1.0 + minf(_shown, 12.0) * 0.012)
		panel.draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.03, 0.07, 0.4 * a))
	var k: float = minf(s.x / SHEET.x, s.y / SHEET.y)
	_base_o = (s - SHEET * k) * 0.5
	_base_k = k
	panel.draw_set_transform(_base_o, 0.0, Vector2(k, k))
	_center(Vector2(640, 60), "MATA-MATA" if ffa else "CASTLE SIEGE", 34, Color(1, 1, 1, a), _title)
	if ffa:
		for i in lineup.size():
			var slide_f: float = clampf((_shown - 0.05 * i) / 0.35, 0.0, 1.0)
			_card(ffa_rect(i, lineup.size(), slide_f), lineup[i], a * slide_f)
	var blue: Array = lineup.filter(func(e): return int(e.team) == Config.TEAM_BLUE)
	var red: Array = lineup.filter(func(e): return int(e.team) == Config.TEAM_RED)
	for side in (0 if ffa else 2):
		var team_list: Array = blue if side == 0 else red
		var n: int = team_list.size()
		for i in n:
			var slide: float = clampf((_shown - 0.08 * i) / 0.35, 0.0, 1.0)
			_card(card_rect(side, i, n, slide), team_list[i], a * slide)
	if not ffa:
		_center(Vector2(640, 340), "VS", 46, Color(1, 1, 1, a), _title)
	# Nos primeiros segundos, um selo a lembrar que o modo se joga deitado.
	if _shown < 2.4:
		var fade_in: float = clampf(_shown / 0.3, 0.0, 1.0) * clampf((2.4 - _shown) / 0.4, 0.0, 1.0) * a
		var pill := Rect2(Vector2(946, 30), Vector2(300, 46))
		panel.draw_rect(pill, Color(0.08, 0.07, 0.03, 0.9 * fade_in))
		panel.draw_rect(pill, Color(Color("ffcf4a"), fade_in), false, 2.0)
		_phone(pill.position + Vector2(30, 23), 0.32, minf(_shown / 0.8, 1.0) * PI * 0.5, fade_in)
		_center(pill.get_center() + Vector2(18, 6), "RODA O TELEMÓVEL", 16, Color(Color("ffcf4a"), fade_in))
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
	var name_size := 19
	while name_size > 10 and _title.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, name_size).x > r.size.x - 10.0:
		name_size -= 1
	_center(Vector2(r.get_center().x, por.end.y + 28), name, name_size, Color(1, 1, 1, a), _title)
	_center(Vector2(r.get_center().x, por.end.y + 50), String(e.who), 14, Color(color.lightened(0.3), a))
	# A ultimate e as duas abilidades.
	var icons: Array = [String(e.ultimate)] + Array(e.abilities)
	var ks: float = clampf((r.size.x - 24.0) / 160.0, 0.45, 1.0)   # num cartão estreito (5 contra 5), mais pequenos
	for i in icons.size():
		var ic: Texture2D = _load(SiegePowers.icon_path(String(icons[i])))
		var size: float = (46.0 if i == 0 else 38.0) * ks
		var x: float = r.position.x + 12.0 + (0.0 if i == 0 else (56.0 + (i - 1) * 46.0) * ks)
		var y: float = por.end.y + 66.0 + (0.0 if i == 0 else 4.0 * ks)
		if ic != null:
			panel.draw_texture_rect(ic, Rect2(Vector2(x, y), Vector2(size, size)), false, Color(1, 1, 1, a))
		if i == 0:
			panel.draw_rect(Rect2(Vector2(x, y), Vector2(size, size)), Color(Color("ffcf4a"), a), false, 2.0)
	var mine: float = clampf(progress * (1.0 if bool(e.get("local", false)) else 1.6), 0.0, 1.0)
	var pb := Rect2(Vector2(r.position.x + 12, r.end.y - 18), Vector2(r.size.x - 24, 6))
	panel.draw_rect(pb, Color(1, 1, 1, 0.12 * a))
	panel.draw_rect(Rect2(pb.position, Vector2(pb.size.x * mine, pb.size.y)), Color(color, a))

## Ainda ao alto: um telemóvel desenhado a rodar para deitado e o aviso, ao centro.
func _draw_turn(s: Vector2, a: float) -> void:
	var c := Vector2(s.x * 0.5, s.y * 0.44)
	var cycle: float = fmod(_shown, 1.8)
	var turn: float = clampf((cycle - 0.25) / 0.8, 0.0, 1.0)
	turn = turn * turn * (3.0 - 2.0 * turn)
	panel.draw_circle(c, 150.0, Color(Color("ffcf4a"), 0.06 * a))
	panel.draw_arc(c, 128.0, -PI * 0.15, PI * 0.35, 24, Color(Color("ffcf4a"), 0.7 * a), 5.0, true)
	var tip := c + Vector2(cos(PI * 0.35), sin(PI * 0.35)) * 128.0
	panel.draw_colored_polygon(PackedVector2Array([tip + Vector2(-16, -6), tip + Vector2(10, -14), tip + Vector2(2, 14)]), Color(Color("ffcf4a"), 0.7 * a))
	_phone(c, 1.0, turn * PI * 0.5, a)
	_center(Vector2(c.x, c.y + 230), "RODA O TELEMÓVEL", 40, Color(1, 1, 1, a), _title)
	_center(Vector2(c.x, c.y + 268), "O Castle Siege joga-se com o telemóvel deitado.", 17, Color(MUTED, a))
	_center(Vector2(c.x, s.y - 60), "A preparar o campo de batalha… %d%%" % int(progress * 100.0), 15, Color(1, 1, 1, 0.8 * a))

## Um telemóvel (corpo, ecrã e botão) de centro `c`, rodado `angle` (0 = ao alto, PI/2 = deitado).
func _phone(c: Vector2, scale: float, angle: float, a: float) -> void:
	panel.draw_set_transform(_base_o + c * _base_k, angle, Vector2.ONE * scale * _base_k)
	panel.draw_rect(Rect2(Vector2(-62, -110), Vector2(124, 220)), Color(Color("ffcf4a"), a))
	panel.draw_rect(Rect2(Vector2(-54, -96), Vector2(108, 180)), Color(0.05, 0.07, 0.13, a))
	panel.draw_circle(Vector2(0, 96), 6.0, Color(0.05, 0.07, 0.13, a))
	panel.draw_set_transform(_base_o, 0.0, Vector2(_base_k, _base_k))

func _center(at: Vector2, text: String, size: int, color: Color, font: Font = null) -> void:
	var f: Font = font if font != null else _font
	var w: float = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	panel.draw_string(f, Vector2(at.x - w * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _load(path: String) -> Texture2D:
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]
