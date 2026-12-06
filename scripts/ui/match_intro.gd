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
	panel.draw_rect(Rect2(Vector2.ZERO, s), Color(0.035, 0.045, 0.09))
	_k = minf(s.x / W, s.y / H_MIN)
	_h = clampf(s.y / _k, H_MIN, H_MAX)
	_o = Vector2((s.x - W * _k) * 0.5, (s.y - _h * _k) * 0.5)
	panel.draw_set_transform(_o, 0.0, Vector2(_k, _k))
	var arrive: float = 1.0 - pow(1.0 - clampf(_clock / 0.4, 0.0, 1.0), 3.0)
	# A arena, em cima, com o modo por cima da imagem.
	var pic_rect := Rect2(Vector2(20, 24), Vector2(680, 430))
	var pic: Texture2D = _hud.world_picture(String(info.get("world", "aurora"))) if _hud != null else null
	UiKit.cover_round(panel, pic, pic_rect, 22, 0.5, Color.WHITE, 1.0 + _clock * 0.02)
	var dark := Color(0.02, 0.03, 0.07, 0.85)
	panel.draw_polygon(PackedVector2Array([pic_rect.position + Vector2(0, 220), pic_rect.position + Vector2(680, 220), pic_rect.end, Vector2(pic_rect.position.x, pic_rect.end.y)]),
		PackedColorArray([Color(dark, 0.0), Color(dark, 0.0), dark, dark]))
	var title: String = String(info.get("title", ""))
	_text(pic_rect.position + Vector2(28, 380), title, _fit(UiKit.title_font(), title, 38, 620.0), Color.WHITE, UiKit.title_font())
	var line: String = String(info.get("line", ""))
	if line != "":
		_text(pic_rect.position + Vector2(30, 412), line, _fit(UiKit.strong_font(), line, 16, 620.0), Color(1, 1, 1, 0.8), UiKit.strong_font())
	# TU contra o rival: o corpo inteiro de cada um, a entrar dos lados.
	# Num telemóvel mais comprido, os lutadores crescem (e o resto não fica a boiar).
	var mid: float = 470.0 + (_h - H_MIN) * 0.12
	var fh: float = 470.0 + (_h - H_MIN) * 0.55
	var you: int = int(info.get("you", 0))
	var rival: int = int(info.get("rival", 0))
	_fighter(Rect2(Vector2(20 - (1.0 - arrive) * 120.0, mid), Vector2(330, fh)), you, UiKit.CYAN, tr("TU"))
	_fighter(Rect2(Vector2(370 + (1.0 - arrive) * 120.0, mid), Vector2(330, fh)), rival, UiKit.CORAL, tr("RIVAL"))
	var vs := Vector2(360, mid + (fh - 130.0) * 0.55)
	panel.draw_circle(vs, 50.0, Color(0, 0, 0, 0.45))
	panel.draw_circle(vs, 44.0, Color(0.05, 0.06, 0.11))
	panel.draw_arc(vs, 44.0, 0.0, TAU, 48, UiKit.SUN, 4.0, true)
	_center(vs + Vector2(0, 14), tr("VS"), 40, Color.WHITE, UiKit.title_font())
	# Em baixo: a dica e a barra.
	panel.draw_multiline_string(UiKit.strong_font(), Vector2(40, _h - 190), _tip, HORIZONTAL_ALIGNMENT_CENTER, 640, 16, 3, Color(0.7, 0.75, 0.86))
	var bar := Rect2(Vector2(60, _h - 84), Vector2(600, 10))
	UiKit.flat(Color(1, 1, 1, 0.12), Color.TRANSPARENT, 5).draw(panel.get_canvas_item(), bar)
	if progress > 0.01:
		UiKit.flat(UiKit.SUN, Color.TRANSPARENT, 5).draw(panel.get_canvas_item(), Rect2(bar.position, Vector2(maxf(bar.size.x * progress, 10.0), bar.size.y)))
	_center(Vector2(360, _h - 100), tr("A PREPARAR A ARENA… %d%%") % int(progress * 100.0), 15, Color(1, 1, 1, 0.85), UiKit.strong_font())
	panel.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

## Um lutador: o corpo inteiro (ou o retrato, para os pilotos de posto) sobre um brilho na cor da
## equipa, o nome em baixo e quem é (TU ou RIVAL).
func _fighter(r: Rect2, skin: int, color: Color, who: String) -> void:
	UiKit.flat(Color(0.07, 0.09, 0.155, 0.97), Color(color, 0.55), 22).draw(panel.get_canvas_item(), r)
	panel.draw_rect(Rect2(r.position + Vector2(22, 0), Vector2(r.size.x - 44, 5)), color)
	var art_h: float = r.size.y - 130.0
	UiKit.glow(panel, r.position + Vector2(r.size.x * 0.5, art_h * 0.55), 170.0, color)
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
	_center(r.position + Vector2(r.size.x * 0.5, r.size.y - 70.0), robot_name, _fit(UiKit.title_font(), robot_name, 30, r.size.x - 24.0), Color.WHITE, UiKit.title_font())
	_center(r.position + Vector2(r.size.x * 0.5, r.size.y - 38.0), who, 16, color.lightened(0.2), UiKit.strong_font())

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
