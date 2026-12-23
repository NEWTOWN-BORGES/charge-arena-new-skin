extends CanvasLayer
## O ecrã VS antes de uma partida do jogo original, ao alto: a arena em cima (a imagem do mundo),
## o teu robô contra o rival (corpo inteiro), o modo, uma dica e a barra. Mostra-se logo ao tocar;
## a partida monta-se por baixo dele (main.gd: with_intro) e ele desvanece para a contagem.
## Desenhado numa folha de 720 de largura que estica com o telemóvel (de 1280 a 1700 de altura).

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Skins = preload("res://scripts/progression/skins.gd")

const HOLD := 1.3                   # quanto tempo se vê antes de a partida se montar por baixo
const W := 720.0
const H_MIN := 1280.0
const H_MAX := 1700.0
const TIPS := [
	"Parte a muralha do adversário, lá em cima, e mete a bola na baliza dele. Defende a tua muralha, cá em baixo. Ganha quem marcar 2 golos.",
	"Toca e arrasta no campo: o teu robô vira-se e aponta para onde tocas. As setas saltam de alvo em alvo.",
	"Cada tijolo que partes fica guardado. No lobby, em PODERES, trocas os tijolos por habilidades novas: são elas que fazem a diferença contra os chefes.",
]

var info: Dictionary = {}          # you, rival, world, title, line, tip
var progress := 0.0
var panel: Control
var _hud
var _clock := 0.0
var _fade := -1.0
var _k := 1.0
var _o := Vector2.ZERO
var _h := H_MIN
var _tip := ""

func setup(p_info: Dictionary, hud) -> void:
	info = p_info
	_hud = hud

func _ready() -> void:
	layer = 25
	name = "EcraVS"
	var tip: String = String(info.get("tip", ""))
	_tip = tr(tip) if tip != "" else tr(TIPS[randi() % TIPS.size()])
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.draw.connect(_draw)
	add_child(panel)

## Acaba: desvanece (0,3 s) e sai.
func close() -> void:
	if _fade < 0.0:
		_fade = 0.0
		progress = 1.0

func closing() -> bool:
	return _fade >= 0.0

func _process(dt: float) -> void:
	_clock += dt
	if _fade < 0.0:
		progress = maxf(progress, minf(_clock / HOLD, 0.96))
	else:
		_fade += dt
		if _fade >= 0.3:
			queue_free()
			return
	panel.modulate.a = 1.0 - clampf(_fade / 0.3, 0.0, 1.0) if _fade >= 0.0 else 1.0
	panel.queue_redraw()

func _draw() -> void:
	var s: Vector2 = panel.size
	panel.draw_rect(Rect2(Vector2.ZERO, s), UiKit.NIGHT)
	_k = minf(s.x / W, s.y / H_MIN)
	_h = clampf(s.y / _k, H_MIN, H_MAX)
	_o = Vector2((s.x - W * _k) * 0.5, (s.y - _h * _k) * 0.5)
	panel.draw_set_transform(_o, 0.0, Vector2(_k, _k))
	var arrive: float = 1.0 - pow(1.0 - clampf(_clock / 0.4, 0.0, 1.0), 3.0)
	# A arena, em cima, de um lado ao outro, a desfazer-se no carvão, com o modo por cima da imagem.
	var pic: Texture2D = _hud.world_picture(String(info.get("world", "aurora"))) if _hud != null else null
	var pic_rect := Rect2(Vector2(-_o.x / _k, -_o.y / _k), Vector2(s.x / _k, 500.0 + _o.y / _k))
	UiKit.cover(panel, pic, pic_rect, 0.5, Color.WHITE, 1.0 + _clock * 0.02)
	var clear := Color(UiKit.NIGHT, 0.0)
	panel.draw_polygon(PackedVector2Array([Vector2(pic_rect.position.x, 180), Vector2(pic_rect.end.x, 180), pic_rect.end, Vector2(pic_rect.position.x, pic_rect.end.y)]),
		PackedColorArray([clear, clear, UiKit.NIGHT, UiKit.NIGHT]))
	var title: String = String(info.get("title", ""))
	_text(Vector2(36, 404), title, _fit(UiKit.title_font(), title, 44, 640.0), UiKit.WHITE, UiKit.title_font())
	var line: String = String(info.get("line", ""))
	if line != "":
		_text(Vector2(36, 436), line, _fit(UiKit.label_font(), line, 21, 640.0), Color(UiKit.WHITE, 0.75), UiKit.label_font())
	# TU contra o rival: o corpo inteiro de cada um, a entrar dos lados.
	# Num telemóvel mais comprido, os lutadores crescem (e o resto não fica a boiar).
	var mid: float = 470.0 + (_h - H_MIN) * 0.12
	var fh: float = 500.0 + (_h - H_MIN) * 0.55
	var you: int = int(info.get("you", 0))
	var rival: int = int(info.get("rival", 0))
	_fighter(Rect2(Vector2(22 - (1.0 - arrive) * 120.0, mid), Vector2(356, fh)), you, UiKit.CYAN, tr("TU"))
	_fighter(Rect2(Vector2(342 + (1.0 - arrive) * 120.0, mid), Vector2(356, fh)), rival, UiKit.CORAL, tr("RIVAL"))
	var vs := Vector2(360, mid + fh * 0.46)
	var word := tr("VS")
	var wide: float = UiKit.title_font().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 84).x
	panel.draw_string_outline(UiKit.title_font(), vs + Vector2(-wide * 0.5, 30), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 84, 26, UiKit.NIGHT)
	_center(vs + Vector2(0, 30), word, 84, UiKit.WHITE, UiKit.title_font())
	# Em baixo: a dica e a barra.
	panel.draw_multiline_string(UiKit.body_font(), Vector2(40, _h - 176), _tip, HORIZONTAL_ALIGNMENT_CENTER, 640, 18, 3, UiKit.MUTED)
	var bar := Rect2(Vector2(40, _h - 60), Vector2(640, 6))
	UiKit.fill(panel, bar, Color(UiKit.WHITE, 0.16))
	UiKit.fill(panel, Rect2(bar.position, Vector2(bar.size.x * progress, bar.size.y)), UiKit.SUN)
	_center(Vector2(360, _h - 76), tr("A PREPARAR A ARENA… %d%%") % int(progress * 100.0), 18, Color(UiKit.WHITE, 0.85), UiKit.label_font())
	panel.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Um lutador: o corpo inteiro (ou o retrato, para os pilotos de posto) numa placa inclinada com o traço da cor da equipa, o
## nome em baixo e quem é (TU ou RIVAL).
func _fighter(r: Rect2, skin: int, color: Color, who: String) -> void:
	UiKit.slab(panel, r, UiKit.CARD, 44.0, color, 8)
	var art_h: float = r.size.y - 118.0
	var art: Texture2D = null
	if _hud != null:
		art = _hud.robot_art.get(skin)
		if art == null:
			art = _hud.robot_portrait(skin, false)
	if art != null:
		var ts: Vector2 = art.get_size()
		var box := Rect2(r.position + Vector2(15, 18), Vector2(r.size.x - 30, art_h))
		var fit: float = minf(box.size.x / ts.x, box.size.y / ts.y)
		var size: Vector2 = ts * fit
		panel.draw_texture_rect(art, Rect2(box.position + (box.size - size) * Vector2(0.5, 1.0), size), false)
	var robot_name: String = String(Skins.CATALOG[skin].name) if skin >= 0 and skin < Skins.CATALOG.size() else String(info.get("rival_name", "?"))
	if skin == int(info.get("rival", -1)) and info.has("rival_name"):
		robot_name = String(info.rival_name)
	var foot: float = r.position.x + r.size.x * 0.5 - 14.0
	_center(Vector2(foot, r.end.y - 58.0), robot_name, _fit(UiKit.title_font(), robot_name, 27, r.size.x - 70.0), UiKit.WHITE, UiKit.title_font())
	_center(Vector2(foot, r.end.y - 28.0), who, 18, color, UiKit.label_font())

func _fit(font: Font, text: String, size: int, width: float) -> int:
	var s := size
	while s > 10 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x > width:
		s -= 1
	return s

func _text(at: Vector2, text: String, size: int, color: Color, font: Font) -> void:
	panel.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _center(at: Vector2, text: String, size: int, color: Color, font: Font) -> void:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	panel.draw_string(font, Vector2(at.x - w * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
