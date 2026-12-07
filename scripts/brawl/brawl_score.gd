extends CanvasLayer
## O fim do MATA-MATA: o pódio (1.º, 2.º e 3.º, com os abates), o teu lugar, o resumo da tua partida
## (abates, vezes destruído, a melhor sequência, bichos, moedas e dano), os teus recordes (com NOVO
## RECORDE! quando caem) e as teclas JOGAR OUTRA VEZ e SAIR. Desenhado à mão, em unidades do ecrã com
## `k` = altura/720.

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Skins = preload("res://scripts/progression/skins.gd")

signal again
signal leave

var panel: Control
var order: Array = []
var kills: Dictionary = {}
var player
var _hits: Array = []
var _t := 0.0
var _tex: Dictionary = {}
var summary: Dictionary = {}        # {stats, records, beaten} (vazio no MODO ESPECTADOR)

func _ready() -> void:
	layer = 20
	name = "Podio"
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.draw.connect(_draw)
	panel.gui_input.connect(_on_input)
	add_child(panel)
	visible = false

func show_podium(p_order: Array, p_kills: Dictionary, p_player, p_summary: Dictionary = {}) -> void:
	order = p_order
	kills = p_kills
	player = p_player
	summary = p_summary
	_t = 0.0
	visible = true

func _process(dt: float) -> void:
	if visible:
		_t += dt
		panel.queue_redraw()

func _on_input(event: InputEvent) -> void:
	var pressed: bool = (event is InputEventScreenTouch and event.pressed) or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT)
	if not pressed or _t < 0.8:
		return
	for h in _hits:
		if (h.rect as Rect2).has_point(event.position):
			(again if String(h.id) == "again" else leave).emit()
			return

func _portrait(skin: int) -> Texture2D:
	var path := "res://art/robots/portraits/cast_%d.png" % skin
	if not _tex.has(path):
		_tex[path] = load(path) if ResourceLoader.exists(path) else null
	return _tex[path]

func _draw() -> void:
	var s: Vector2 = panel.size
	var k: float = s.y / 720.0
	_hits.clear()
	var a: float = clampf(_t / 0.4, 0.0, 1.0)
	panel.draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.03, 0.07, 0.82 * a))
	var title: Font = UiKit.title_font()
	var font: Font = UiKit.strong_font()
	var place: int = order.find(player) + 1
	_center(Vector2(s.x * 0.5, 86 * k), "VENCESTE!" if place == 1 else "ACABOU O TEMPO", int(46 * k), Color(1, 1, 1, a), title)
	# No MODO ESPECTADOR não há "tu": diz quem ganhou.
	var line: String = "Ficaste em %dº lugar com %d abates" % [place, int(kills.get(player, 0))]
	if player == null and not order.is_empty():
		var top = order[0]
		line = "MODO ESPECTADOR · ganhou %s com %d abates" % [String(Skins.CATALOG[int(top.skin)].name), int(kills.get(top, 0))]
	_center(Vector2(s.x * 0.5, 120 * k), line, int(18 * k), Color(UiKit.SUN, a), font)
	# O pódio: o 2.º à esquerda, o 1.º ao meio (mais alto), o 3.º à direita.
	var slots := [[1, -260.0, 150.0], [0, 0.0, 210.0], [2, 260.0, 110.0]]
	for sl in slots:
		var i: int = sl[0]
		if i >= order.size():
			continue
		var r = order[i]
		var cx: float = s.x * 0.5 + float(sl[1]) * k
		var h: float = float(sl[2]) * k
		var base := Rect2(Vector2(cx - 110 * k, s.y - 150 * k - h), Vector2(220 * k, h))
		var col: Color = [UiKit.SUN, Color("c0c7d2"), Color("d08a4e")][i]
		UiKit.flat(Color(col, 0.9 * a), Color.TRANSPARENT, int(16 * k)).draw(panel.get_canvas_item(), base)
		_center(base.get_center() + Vector2(0, 16 * k), "%dº" % (i + 1), int(48 * k), Color(UiKit.INK, a), title)
		var pic: Texture2D = _portrait(int(r.skin))
		if pic != null:
			panel.draw_texture_rect(pic, Rect2(Vector2(cx - 80 * k, base.position.y - 168 * k), Vector2(160, 160) * k), false, Color(1, 1, 1, a))
		var who: String = "TU" if r == player else String(Skins.CATALOG[int(r.skin)].name)
		_center(Vector2(cx, base.position.y - 176 * k), "%s · %d" % [who, int(kills.get(r, 0))], int(20 * k), Color(UiKit.CYAN if r == player else Color.WHITE, a), title)
	_draw_summary(s, k, a, font, title)
	# As teclas.
	var again_r := Rect2(Vector2(s.x * 0.5 - 330 * k, s.y - 110 * k), Vector2(320, 76) * k)
	var leave_r := Rect2(Vector2(s.x * 0.5 + 10 * k, s.y - 110 * k), Vector2(320, 76) * k)
	UiKit.flat(UiKit.SUN, Color.TRANSPARENT, int(18 * k)).draw(panel.get_canvas_item(), again_r)
	_center(again_r.get_center() + Vector2(0, 10 * k), "JOGAR OUTRA VEZ", int(26 * k), UiKit.INK, title)
	UiKit.flat(Color(0.08, 0.1, 0.18, 0.97), Color(1, 1, 1, 0.8), int(18 * k)).draw(panel.get_canvas_item(), leave_r)
	_center(leave_r.get_center() + Vector2(0, 10 * k), "SAIR", int(26 * k), Color.WHITE, title)
	_hits.append({"rect": again_r, "id": "again"})
	_hits.append({"rect": leave_r, "id": "leave"})

## O resumo da tua partida (à esquerda) e os teus recordes (à direita); num ecrã estreito, em duas
## linhas por cima do pódio.
func _draw_summary(s: Vector2, k: float, a: float, font: Font, title: Font) -> void:
	if summary.is_empty():
		return
	var st: Dictionary = summary.get("stats", {})
	var rec: Dictionary = summary.get("records", {})
	var beaten: Array = summary.get("beaten", [])
	var mine := [["ABATES", str(int(st.get("kills", 0)))], ["VEZES DESTRUÍDO", str(int(st.get("deaths", 0)))],
		["MELHOR SEQUÊNCIA", str(int(st.get("streak", 0)))], ["BICHOS DESTRUÍDOS", str(int(st.get("mobs", 0)))],
		["MOEDAS GANHAS", str(int(st.get("coins", 0)))], ["DANO FEITO", str(int(st.get("damage", 0)))]]
	var best_place: int = int(rec.get("best_place", 0))
	var bests := [["MAIS ABATES", str(int(rec.get("best_kills", 0))), "best_kills"],
		["MELHOR SEQUÊNCIA", str(int(rec.get("best_streak", 0))), "best_streak"],
		["MELHOR LUGAR", ("%dº" % best_place) if best_place > 0 else "—", "best_place"],
		["PARTIDAS", str(int(rec.get("matches", 0))), ""], ["VITÓRIAS", str(int(rec.get("wins", 0))), ""]]
	var glow: float = 0.6 + 0.4 * sin(_t * 6.0)
	var w: float = minf(380.0 * k, (s.x - 760.0 * k) * 0.5 - 40.0 * k)
	if w < 250.0 * k:
		# Estreito: duas linhas por baixo do teu lugar.
		var l1: Array = mine.map(func(e): return "%s %s" % [e[0], e[1]])
		var l2: Array = bests.map(func(e): return "%s %s" % [e[0], e[1]])
		_center(Vector2(s.x * 0.5, 148 * k), " · ".join(l1), _fit(font, " · ".join(l1), int(15 * k), s.x - 40 * k), Color(1, 1, 1, a), font)
		var head: String = "NOVO RECORDE! · " if not beaten.is_empty() else "RECORDES · "
		_center(Vector2(s.x * 0.5, 172 * k), head + " · ".join(l2), _fit(font, head + " · ".join(l2), int(15 * k), s.x - 40 * k), Color(UiKit.SUN, a * (glow if not beaten.is_empty() else 1.0)), font)
		return
	var ci: RID = panel.get_canvas_item()
	var top: float = 156.0 * k
	var row: float = 40.0 * k
	for side in 2:
		var lines: Array = mine if side == 0 else bests
		var x: float = 24.0 * k if side == 0 else s.x - 24.0 * k - w
		var box := Rect2(Vector2(x, top), Vector2(w, 62.0 * k + row * lines.size()))
		UiKit.flat(Color(0.05, 0.07, 0.13, 0.92 * a), Color(1, 1, 1, 0.16 * a), int(16 * k)).draw(ci, box)
		var head: String = "A TUA PARTIDA" if side == 0 else "OS TEUS RECORDES"
		_center(Vector2(box.get_center().x, top + 38.0 * k), head, int(22 * k), Color(UiKit.CYAN if side == 0 else UiKit.SUN, a), title)
		for i in lines.size():
			var y: float = top + 62.0 * k + row * i + 26.0 * k
			var e: Array = lines[i]
			var new_one: bool = side == 1 and String(e[2]) != "" and beaten.has(String(e[2]))
			panel.draw_string(font, Vector2(x + 20.0 * k, y), String(e[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(17 * k), Color(1, 1, 1, 0.82 * a))
			var vw: float = title.get_string_size(String(e[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(22 * k)).x
			panel.draw_string(title, Vector2(x + w - 20.0 * k - vw, y + 2.0 * k), String(e[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(22 * k), Color(UiKit.SUN if new_one else Color.WHITE, a))
			if new_one:
				panel.draw_string(font, Vector2(x + w - 30.0 * k - vw - font.get_string_size("NOVO!", HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k)).x, y), "NOVO!", HORIZONTAL_ALIGNMENT_LEFT, -1, int(13 * k), Color(UiKit.SUN, a * glow))
		if side == 1 and not beaten.is_empty():
			var badge := Rect2(Vector2(box.get_center().x - 130.0 * k, box.end.y + 12.0 * k), Vector2(260.0 * k, 48.0 * k))
			UiKit.flat(Color(UiKit.SUN, a * glow), Color.TRANSPARENT, int(14 * k)).draw(ci, badge)
			_center(badge.get_center() + Vector2(0, 9.0 * k), "NOVO RECORDE!", int(24 * k), Color(UiKit.INK, a), title)

## A maior letra (até `size`) com que `text` cabe em `width`.
func _fit(font: Font, text: String, size: int, width: float) -> int:
	var fs: int = size
	while fs > 8 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	return fs

func _center(at: Vector2, text: String, size: int, color: Color, font: Font) -> void:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	panel.draw_string(font, Vector2(at.x - w * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
