extends CanvasLayer
## O placar do Castle Siege: em cima, os tijolos que restam a cada castelo (azul à esquerda,
## vermelho à direita), que piscam quando caem, e o relógio da partida ao meio. Ganha quem
## partir o último tijolo do castelo inimigo; se o tempo acabar, quem partiu mais. No fim,
## VITÓRIA, DERROTA ou EMPATE a meio do ecrã, com JOGAR OUTRA VEZ e SAIR.
## Na SOBRECARGA (siege_overload.gd), em vez dos tijolos: os fusíveis de cada núcleo e, por baixo
## do relógio, onde está a Carga (no meio, com quem, no chão, ligada e a contar).

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Config = preload("res://scripts/castle_siege/siege_config.gd")
const SiegeOverload = preload("res://scripts/castle_siege/siege_overload.gd")

signal again
signal leave

var castles: Dictionary = {}      # equipa → BrickField
var overload = null               # a SOBRECARGA (SiegeOverload), quando é o objetivo
var _shown_count: Dictionary = {}
var _flash: Dictionary = {}
var my_team: int = Config.TEAM_BLUE
var spectator := false               # MODO ESPECTADOR: diz que equipa ganhou (não há vitória tua)
var winner: int = -1              # 2 = empate
var timed: bool = false
var time_left: float = -1.0
var panel: Control
var _font: Font
var _title: Font
var _shown := 0.0
var _hits: Array = []

func _ready() -> void:
	layer = 6
	name = "Placar"
	_font = UiKit.strong_font()
	_title = UiKit.title_font()
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	panel.draw.connect(_draw)
	add_child(panel)

func show_winner(team: int, by_time: bool = false) -> void:
	winner = team
	timed = by_time
	_shown = 0.0
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _process(dt: float) -> void:
	if winner >= 0:
		_shown += dt
	for team in _flash:
		_flash[team] = move_toward(float(_flash[team]), 0.0, dt * 3.0)
	panel.queue_redraw()

func _input(event: InputEvent) -> void:
	if winner < 0 or _shown < 1.2:
		return
	var p := Vector2(-1, -1)
	if event is InputEventScreenTouch and event.pressed:
		p = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		p = event.position
	if p.x < 0.0:
		return
	for h in _hits:
		if (h.rect as Rect2).has_point(p):
			get_viewport().set_input_as_handled()
			if h.id == "again":
				again.emit()
			else:
				leave.emit()
			return

func _draw() -> void:
	var s: Vector2 = panel.size
	if overload != null:
		_draw_overload(s)
	for team in ([] if overload != null else [Config.TEAM_BLUE, Config.TEAM_RED]):
		var field = castles.get(team)
		if field == null:
			continue
		var left: bool = team == Config.TEAM_BLUE
		var w: float = 170.0
		var r := Rect2(Vector2(s.x * 0.5 - 24.0 - w, 96.0) if left else Vector2(s.x * 0.5 + 24.0, 96.0), Vector2(w, 12.0))
		var color: Color = Config.team_color(team)
		var count: int = int(field.alive_count)
		var lost: int = _shown_count.get(team, count) - count
		_shown_count[team] = count
		if lost > 0:
			_flash[team] = 1.0
		var hurt: float = float(_flash.get(team, 0.0))
		panel.draw_rect(r.grow(2.0), Color(0.03, 0.04, 0.08, 0.75))
		var fill: float = float(count) / maxf(float(field.count()), 1.0)
		var bar := Rect2(r.position + Vector2(0.0 if left else r.size.x * (1.0 - fill), 0.0), Vector2(r.size.x * fill, r.size.y))
		panel.draw_rect(bar, color.lerp(Color.WHITE, hurt * 0.5))
		var tag: String = "TIJOLOS %d" % count
		var tw0: float = _font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		panel.draw_string(_font, Vector2(r.position.x if left else r.end.x - tw0, r.position.y - 5.0), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(1, 1, 1, 0.85))
		var pct := "%d%%" % int(ceil(fill * 100.0))
		var at := Vector2(r.position.x, r.end.y + 15.0) if left else Vector2(r.end.x - _font.get_string_size(pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x, r.end.y + 15.0)
		panel.draw_string(_font, at, pct, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.85))
	if time_left >= 0.0 and overload == null:
		var clock := "%d:%02d" % [int(time_left) / 60, int(time_left) % 60]
		var cw: float = _font.get_string_size(clock, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		panel.draw_string(_font, Vector2(s.x * 0.5 - cw * 0.5, 108.0), clock, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("ff5a5a") if time_left < 60.0 else Color(1, 1, 1, 0.9))
	_hits.clear()
	if winner < 0:
		return
	var k: float = clampf(_shown / 0.5, 0.0, 1.0)
	panel.draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.03, 0.07, 0.62 * k))
	var won: bool = winner == my_team
	var text: String = "EMPATE" if winner == 2 else ("VITÓRIA!" if won else "DERROTA")
	var col: Color = Color(1, 1, 1) if winner == 2 else (Color("ffcf4a") if won else Color("ff5a5a"))
	if spectator and winner != 2:
		text = "GANHAM OS AZUIS!" if winner == Config.TEAM_BLUE else "GANHAM OS VERMELHOS!"
		col = Config.team_color(winner).lightened(0.3)
	var size: int = int(lerpf(40.0, 92.0, k))
	var tw: float = _title.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	panel.draw_string_outline(_title, Vector2(s.x * 0.5 - tw * 0.5, s.y * 0.42), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 10, Color(0, 0, 0, 0.8 * k))
	panel.draw_string(_title, Vector2(s.x * 0.5 - tw * 0.5, s.y * 0.42), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(col, k))
	var sub: String = "Tempo esgotado: ganha quem partiu mais" if timed else "O castelo %s caiu" % ("vermelho" if winner == Config.TEAM_BLUE else "azul")
	if overload != null:
		if timed:
			sub = "Tempo esgotado: %d contra %d fusíveis" % [overload.blown_by(Config.TEAM_BLUE), overload.blown_by(Config.TEAM_RED)]
		elif bool(overload.sudden):
			sub = "Morte súbita: a última sobrecarga decidiu"
		else:
			sub = "%d SOBRECARGAS: o núcleo %s rebentou" % [SiegeOverload.FUSES, "vermelho" if winner == Config.TEAM_BLUE else "azul"]
	var sw: float = _font.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	panel.draw_string(_font, Vector2(s.x * 0.5 - sw * 0.5, s.y * 0.42 + 44.0), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(1, 1, 1, 0.9 * k))
	if _shown < 1.2:
		return
	var bw := Vector2(250, 62)
	var again_r := Rect2(Vector2(s.x * 0.5 - bw.x - 14.0, s.y * 0.62), bw)
	var leave_r := Rect2(Vector2(s.x * 0.5 + 14.0, s.y * 0.62), bw)
	for b in [[again_r, "JOGAR OUTRA VEZ", "again", Color("ffcf4a")], [leave_r, "SAIR", "leave", Color(1, 1, 1, 0.9)]]:
		var rr: Rect2 = b[0]
		panel.draw_rect(rr, Color(0.08, 0.1, 0.18, 0.95))
		panel.draw_rect(rr, b[3], false, 3.0)
		var lw: float = _font.get_string_size(b[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		panel.draw_string(_font, Vector2(rr.get_center().x - lw * 0.5, rr.get_center().y + 7.0), b[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, b[3])
		_hits.append({"rect": rr, "id": b[2]})

## SOBRECARGA: os fusíveis de cada núcleo dos dois lados do relógio e, por baixo, a Carga.
func _draw_overload(s: Vector2) -> void:
	var cx: float = s.x * 0.5
	var top: float = 88.0
	# O relógio (ou a MORTE SÚBITA).
	var clock: String = "MORTE SÚBITA" if bool(overload.sudden) else "%d:%02d" % [int(time_left) / 60, int(time_left) % 60]
	var csize: int = 16 if bool(overload.sudden) else 20
	var cw: float = _title.get_string_size(clock, HORIZONTAL_ALIGNMENT_LEFT, -1, csize).x
	var plate := Rect2(cx - maxf(cw * 0.5 + 14.0, 44.0), top - 2.0, maxf(cw + 28.0, 88.0), 30.0)
	panel.draw_rect(plate, Color(0.03, 0.04, 0.08, 0.72))
	var ccol: Color = Color("ff5a5a") if bool(overload.sudden) or time_left < 30.0 else Color(1, 1, 1, 0.95)
	panel.draw_string(_title, Vector2(cx - cw * 0.5, top + 21.0), clock, HORIZONTAL_ALIGNMENT_LEFT, -1, csize, ccol)
	# Os fusíveis: os do núcleo azul à esquerda, os do vermelho à direita (apagados os rebentados).
	for team in [Config.TEAM_BLUE, Config.TEAM_RED]:
		var left: bool = team == Config.TEAM_BLUE
		var color: Color = Config.team_color(team)
		var edge: float = plate.position.x - 10.0 if left else plate.end.x + 10.0
		var alarm: bool = int(overload.plugged) == team
		var blink: float = 0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * 0.014)
		for k in SiegeOverload.FUSES:
			var x: float = edge - 18.0 - k * 22.0 if left else edge + 4.0 + k * 22.0
			var r := Rect2(x, top + 1.0, 14.0, 24.0)
			var lit: bool = bool(overload.site_alive[team][k]) if overload.tactical else k < int(overload.fuses[team])
			panel.draw_rect(r.grow(2.0), Color(0.03, 0.04, 0.08, 0.8))
			if lit:
				var c: Color = color.lerp(Color("ff3b2f"), blink) if alarm else color
				panel.draw_rect(r, c)
				panel.draw_rect(Rect2(r.position + Vector2(3, 3), Vector2(3, r.size.y - 6)), Color(1, 1, 1, 0.45))
			else:
				panel.draw_rect(r, Color(0.12, 0.12, 0.16))
				panel.draw_line(r.position + Vector2(2, 2), r.end - Vector2(2, 2), Color(1, 1, 1, 0.35), 2.0)
			if overload.tactical:
				var letter: String = ["A", "B", "C"][k]
				panel.draw_string(_font, r.position + Vector2(3, 17), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
		var name: String = "AZUL" if left else "VERMELHO"
		var nw: float = _font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var nx: float = edge - 18.0 - (SiegeOverload.FUSES - 1) * 22.0 - nw - 8.0 if left else edge + 4.0 + SiegeOverload.FUSES * 22.0 + 4.0
		panel.draw_string(_font, Vector2(nx, top + 18.0), name, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(color.lightened(0.2), 0.95))
	# A Carga: onde está e o que falta.
	var line: Array = status_line()
	var text: String = line[0]
	var col: Color = line[1]
	var tw: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var pill := Rect2(cx - tw * 0.5 - 22.0, top + 34.0, tw + 44.0, 24.0)
	panel.draw_rect(pill, Color(0.03, 0.04, 0.08, 0.72))
	panel.draw_rect(Rect2(pill.position, Vector2(4.0, pill.size.y)), col)
	_diamond(Vector2(pill.position.x + 14.0, pill.get_center().y), 5.0, col)
	panel.draw_string(_font, Vector2(pill.position.x + 26.0, pill.position.y + 17.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1, 1, 1, 0.95))
	if int(overload.state) == SiegeOverload.PLUGGED:
		# A barra do que os defensores já desligaram.
		var bar := Rect2(pill.position.x, pill.end.y + 3.0, pill.size.x, 4.0)
		panel.draw_rect(bar, Color(0.03, 0.04, 0.08, 0.72))
		panel.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(float(overload.unplug) / SiegeOverload.UNPLUG_TIME, 0.0, 1.0), bar.size.y)), Config.team_color(int(overload.plugged)))

## O que a linha da Carga diz agora: [texto, cor].
func status_line() -> Array:
	var sun := Color("ffd23f")
	var st: int = int(overload.state)
	if st == SiegeOverload.HOME:
		return ["CARGA NO MEIO", sun]
	if st == SiegeOverload.RESET:
		return ["A CARGA VOLTA EM %d" % int(ceil(float(overload.timer))), sun]
	if st == SiegeOverload.LOOSE:
		return ["CARGA NO CHÃO · %d" % int(ceil(float(overload.timer))), sun]
	if st == SiegeOverload.CARRIED:
		var c = overload.carrier
		var team: int = int(c.team) if c != null and is_instance_valid(c) else -1
		if team < 0:
			return ["CARGA NO CHÃO", sun]
		if spectator:
			return ["OS %s TÊM A CARGA" % ("AZUIS" if team == Config.TEAM_BLUE else "VERMELHOS"), Config.team_color(team)]
		return ["A TUA EQUIPA TEM A CARGA" if team == my_team else "O INIMIGO TEM A CARGA", Config.team_color(team)]
	if st == SiegeOverload.PLUGGED:
		var core: int = int(overload.plugged)
		var left: int = int(ceil(float(overload.timer)))
		var who: String = ("O NÚCLEO %s" % ("AZUL" if core == Config.TEAM_BLUE else "VERMELHO")) if spectator else ("O TEU NÚCLEO" if core == my_team else "NÚCLEO INIMIGO")
		if bool(overload.contested):
			return ["%s EM SOBRECARGA · %d · EM DISPUTA" % [who, left], Color("ff3b2f")]
		return ["%s EM SOBRECARGA · %d" % [who, left], Color("ff3b2f")]
	return ["", sun]

func _diamond(c: Vector2, r: float, color: Color) -> void:
	panel.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)]), color)
