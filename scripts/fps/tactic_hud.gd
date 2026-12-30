extends "res://scripts/fps/fps_hud.gd"
## O ecrã do TÁTICO: parte do ecrã do duelo (mira, andar, olhar) e junta o minimapa (tocar num local manda a equipa para lá), o
## placar com quem está de pé, o núcleo, as quatro abilidades com os seus ícones, o cartão das ultimates, o que a equipa diz, a
## compra (armas, escudos, abilidades e a jogada da ronda), as baixas e o quadro de pontos.

const Rules2 = preload("res://scripts/fps/tactic_rules.gd")
const Map = preload("res://scripts/fps/tactic_map.gd")
const Brain = preload("res://scripts/fps/tactic_brain.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const MapKey = preload("res://scripts/ui/map_key.gd")
const SKILL_TONE := Color("ffd66b")
const SHEET := preload("res://art/ui/icones/taticos.png")
const CELL := 160.0
const CELLS := ["visor", "salto", "molotov", "fumo", "orbital", "gravidade", "muro_vivo", "cura", "muro_ferro", "couraca", "piscar", "armadilha", "torre", "clarao", "arpeu", "barril", "abalo", "contas"]
# O que se está a passar contigo: o estado -> a abilidade que o dá (o ícone e a cor).
const GOOD := {"surge": "sobrecarga", "rapid": "metralhadora", "ghost": "fantasma", "magnet": "iman", "pierce": "perfurante", "bounce": "ricochete", "rush": "adrenalina", "mend": "solda", "crystal": "bigornas", "mirror": "espelho", "thorns": "espinhos", "sponge": "esponja", "laser": "laser"}
const BAD := {"stun": "choque", "chill": "gelo", "hush": "emp", "acid": "acido", "slow": "gravidade"}

var board := false
var net_page := ""                   # "", "salas" (à procura) ou "sala"
var _notice := ""
var _shop: Control
var _use_on := false
var _c_on := false
var _look_at := ""                   # a abilidade tocada na compra, para se ler o que faz
var _card := {}                      # a ultimate que acabou de sair: {id, skill, left}

func _ready() -> void:
	super._ready()
	MapKey.icon_filter(self)

## O ícone de uma abilidade: os dos robôs têm folha própria, os da loja são os da loja.
func icon(on: CanvasItem, skill: String, at: Vector2, ink: Color, side: float) -> void:
	var id: String = Rules2.icon(skill)
	var cell := CELLS.find(id)
	if cell >= 0:
		on.draw_texture_rect_region(SHEET, Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), Rect2(cell % 6 * CELL, cell / 6 * CELL, CELL, CELL), ink)
	else:
		MapKey.draw_power(on, at, id, ink, side)

func place_keys() -> void:
	super.place_keys()
	var safe: Vector4 = UiKit.safe_margins(size)
	var l := safe.x + 3.0 * unit
	var r := size.x - safe.z - 3.0 * unit
	var b := size.y - safe.w - 3.0 * unit
	var u := unit
	for gone in ["frag", "smoke", "leanl", "leanr"]:
		keys.erase(gone)
	if tall():
		keys.q = [Vector2(r - 30 * u, b - 52 * u), 7.4 * u]
		keys.e = [Vector2(r - 26 * u, b - 70 * u), 7.4 * u]
		keys.x = [Vector2(r - 9 * u, b - 76 * u), 8.0 * u]
		keys.board = [Vector2(l + 5 * u, safe.y + 42 * u), 4.6 * u]
		keys.view = [Vector2(l + 5 * u, safe.y + 56 * u), 4.6 * u]
		if _c_on:
			keys.c = [Vector2(r - 47 * u, b - 42 * u), 6.8 * u]
	else:
		keys.q = [Vector2(r - 34 * u, b - 44 * u), 7.2 * u]
		keys.e = [Vector2(r - 27 * u, b - 62 * u), 7.2 * u]
		keys.x = [Vector2(r - 9 * u, b - 70 * u), 7.8 * u]
		keys.board = [Vector2(r - 18 * u, safe.y + 8 * u), 5.0 * u]
		keys.turn = [Vector2(r - 31 * u, safe.y + 8 * u), 5.0 * u]
		keys.view = [Vector2(r - 44 * u, safe.y + 8 * u), 5.0 * u]
		if _c_on:
			keys.c = [Vector2(r - 49.5 * u, b - 37 * u), 6.6 * u]
	if _use_on:
		keys.use = [Vector2(size.x * 0.5 + (0.0 if tall() else 22.0) * u, b - (44 if tall() else 30) * u), 8.6 * u]
	queue_redraw()

## Há núcleo para plantar ou desarmar aqui e agora?
func use_word() -> String:
	if duel == null or duel.me == null or not duel.me.alive or duel.phase != "joga":
		return ""
	var spike: Dictionary = duel.spike
	var me = duel.me
	if not spike.planted:
		if spike.carrier == duel.my_id and Map.site_at(me.global_position) != "":
			return "PLANTAR"
	elif duel.my_team != duel.attack:
		if Vector2(me.global_position.x - spike.at.x, me.global_position.z - spike.at.z).length() < 1.7 and absf(me.global_position.y - spike.at.y) < 1.2:
			return "DESARMAR"
	return ""

func _process(dt: float) -> void:
	super._process(dt)
	if duel == null or duel.me == null:
		return
	if not _card.is_empty():
		_card.left -= dt
		if _card.left <= 0.0:
			_card = {}
	var can := use_word() != ""
	var bought: bool = duel.info[duel.my_id].extra != "" or duel.phase == "conta"
	if can != _use_on or bought != _c_on:
		_use_on = can
		_c_on = bought
		if not can and duel.my_id < duel.info.size():
			duel.info[duel.my_id].using = false
		place_keys()

func _input(event: InputEvent) -> void:
	if _shop != null and (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return                          # a compra trata dos seus botões
	if watching() and not duel.paused:
		# Morto, o dedo (ou o rato) roda a câmara à volta de quem se vê.
		if event is InputEventScreenDrag and touch and _roles.get(event.index, "") in ["look", "stick", ""]:
			duel.watch_turn += event.relative * 0.0052 * (720.0 / maxf(minf(size.x, size.y), 1.0))
			return
		if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			duel.watch_turn += event.screen_relative * 0.0021
			return
		if event is InputEventMouseButton and not touch and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			duel.watch_next(1 if event.button_index == MOUSE_BUTTON_LEFT else -1)
			return
	super._input(event)

## Morto, com a ronda ainda a correr: escolhe-se por quem se vê.
func watching() -> bool:
	return duel != null and duel.me != null and not duel.me.alive and duel.phase in ["joga", "ronda"]

## Os cartões dos vivos da equipa: [quem, onde].
func watch_cards() -> Array:
	var mates: Array = duel.allies_of(duel.my_id)
	var w := (15.0 if not tall() else 17.0) * unit
	var y := size.y - UiKit.safe_margins(size).w - (21.0 if not tall() else 30.0) * unit
	var out := []
	for n in mates.size():
		out.append([mates[n], Rect2(size.x * 0.5 + (n - mates.size() * 0.5) * (w + 1.2 * unit) + 0.6 * unit, y, w, 17.0 * unit)])
	return out

## As setas ao lado dos cartões: [centro, raio, passo].
func watch_arrows() -> Array:
	var cards := watch_cards()
	if cards.size() < 2:
		return []
	var first: Rect2 = cards[0][1]
	var last: Rect2 = cards[-1][1]
	var r := 5.6 * unit
	return [[Vector2(first.position.x - r - 1.6 * unit, first.get_center().y), r, -1], [Vector2(last.end.x + r + 1.6 * unit, last.get_center().y), r, 1]]

## Um local debaixo do dedo, no minimapa.
func key_at(at: Vector2) -> String:
	if watching():
		for card in watch_cards():
			if (card[1] as Rect2).grow(0.6 * unit).has_point(at):
				return "vivo%d" % card[0]
		for arrow in watch_arrows():
			if at.distance_to(arrow[0]) < float(arrow[1]) * 1.25:
				return "seguinte" if arrow[2] > 0 else "anterior"
	if duel != null and duel.phase == "joga":
		var plan := _map_box()
		for letter in Map.SITES:
			var r: Rect2 = Map.SITES[letter]
			var k := plan.size.x / (Map.HALF * 2.0)
			if Rect2(plan.position + (r.position + Vector2.ONE * Map.HALF) * k, r.size * k).grow(1.2 * unit).has_point(at):
				return "local" + letter
	var key: String = super.key_at(at)
	return key if not watching() or key in ["pause", "board", "turn"] else ""

func _use(slot: String) -> void:
	if duel.phase == "conta" and slot == "c":
		open_buy()
	elif duel.abilities.cast(duel.my_id, slot):
		_buzz_key()

func _buzz_key() -> void:
	if touch and OS.has_feature("android"):
		Input.vibrate_handheld(18, 0.35)

func _press(key: String, on: bool, wish) -> void:
	if key.begins_with("local"):
		if on:
			duel.order(key.right(1))
		return
	if key.begins_with("vivo"):
		if on and duel.watch(int(key.trim_prefix("vivo"))):
			_buzz_key()
		return
	match key:
		"seguinte", "anterior":
			if on and duel.watch_next(1 if key == "seguinte" else -1):
				_buzz_key()
		"q", "e", "c", "x":
			if on:
				_use(key)
		"use":
			duel.info[duel.my_id].using = on
		"board":
			if on:
				board = not board
		"shop":
			if on:
				open_buy()
		_:
			super._press(key, on, wish)

func _key(event: InputEventKey, wish) -> void:
	var on := event.pressed
	if on and watching() and event.physical_keycode in [KEY_A, KEY_D, KEY_LEFT, KEY_RIGHT]:
		duel.watch_next(1 if event.physical_keycode in [KEY_D, KEY_RIGHT] else -1)
		return
	match event.physical_keycode:
		KEY_Q, KEY_E, KEY_X, KEY_C:
			if on and not event.echo:
				_use({KEY_Q: "q", KEY_E: "e", KEY_X: "x", KEY_C: "c"}[event.physical_keycode])
		KEY_1, KEY_2, KEY_3:
			if on:
				duel.order({KEY_1: "A", KEY_2: "B", KEY_3: "C"}[event.physical_keycode])
		KEY_F, KEY_4:
			duel.info[duel.my_id].using = on
		KEY_B:
			if on and duel.phase == "conta":
				if _shop == null:
					open_buy()
				else:
					close_buy()
		KEY_TAB:
			board = on
		KEY_G:
			pass
		_:
			super._key(event, wish)

# ---- desenho

func _draw() -> void:
	if duel == null or duel.me == null or duel.phase == "menu":
		return
	var me = duel.me
	var u := unit
	var mid := size * 0.5
	var data: Dictionary = duel.info[duel.my_id]
	if _shop != null:
		# Na compra só fica a ronda e o tempo que falta.
		words("%s · %d" % [tr("RONDA %d · %s") % [duel.round_no, tr("ATACAS") if duel.my_team == duel.attack else tr("DEFENDES")], maxi(ceili(duel.clock), 0)], Vector2(mid.x, UiKit.safe_margins(size).y + 4.6 * u), 3.8 * u, SUN, true)
		return
	var fog := 0.0
	for cloud in duel.map.smokes:
		fog = maxf(fog, cloud.around(me.camera.global_position))
	if fog > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.74, 0.69, 0.67, fog * 0.9))
	var weak: float = clampf(1.0 - me.health / 45.0, 0.0, 1.0) * (0.75 + 0.25 * sin(_clock * 6.0)) if me.alive else 0.0
	var red := maxf(_red, weak * 0.75)
	if red > 0.01:
		draw_texture_rect(_edge, Rect2(Vector2.ZERO, size), false, Color(0.85, 0.05, 0.08, red))
	if me.alive:
		_draw_edges(data)
	_draw_markers(me, u)
	if data.blind > 0.0 and me.alive:
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 0.99, 0.95, clampf(data.blind, 0.0, 1.0)))
	if me.alive and data.blind < 0.8:
		_draw_sight(me, mid, u)
	for w in _wounds:
		var way: Vector3 = Basis(Vector3.UP, me.yaw).inverse() * ((w[0] as Vector3) - me.global_position)
		var a := atan2(way.x, -way.z) - PI * 0.5
		draw_arc(mid, 23 * u, a - 0.30, a + 0.30, 14, Color(1.0, 0.22, 0.20, minf(float(w[1]), 1.0) * 0.9), 1.7 * u, true)
	if _hit_t > 0.0:
		var tone := RED if _hit_kill else (SUN if _hit_head else PALE)
		var far := (3.0 if _hit_kill else 2.2) * u
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			draw_line(mid + d * far * 0.7, mid + d * far * 1.7, tone, 0.55 * u, true)
	_draw_top(u)
	_draw_minimap(u)
	_draw_feed(u)
	_draw_chat(u)
	_draw_card(u)
	if not watching():
		_draw_bottom(me, data, u)
	_draw_states(data, u)
	_draw_spike(me, u)
	if _said_t > 0.0:
		var k := clampf(_said_t / 0.25, 0.0, 1.0)
		words(_said, Vector2(mid.x, size.y * (0.24 if tall() else 0.25) + (0.0 if _card.is_empty() else 9.0 * u)), (7.0 if tall() else 8.0) * u, Color(_said_tone, k), true)
	if duel.phase == "conta":
		words(tr("COMPRA %d") % maxi(ceili(duel.clock), 0), Vector2(mid.x, size.y * 0.16), 5 * u, SUN, true)
		if not touch:
			words(tr("B ou o botão de baixo para comprar"), Vector2(mid.x, size.y * 0.72), 3.2 * u, Color(PALE, 0.9))
	if watching():
		_draw_watch(u)
	if touch and duel.phase != "fim":
		_draw_keys(me, u)
	if board:
		_draw_board(u)

func _screen(at: Vector3) -> Vector2:
	var cam: Camera3D = duel.me.camera
	if cam.is_position_behind(at):
		return Vector2(-999, -999)
	return cam.unproject_position(at) * (size / Vector2(get_viewport().get_visible_rect().size))

func _draw_markers(me, u: float) -> void:
	for k in duel.pilots.size():
		var p = duel.pilots[k]
		if k == duel.my_id or not p.alive:
			continue
		var head: Vector3 = p.crown()
		var at := _screen(head)
		if at.x < -900.0:
			continue
		if not Rect2(Vector2.ZERO, size).grow(20.0 * u).has_point(at):
			continue
		if duel.info[k].team == duel.my_team:
			draw_colored_polygon(PackedVector2Array([at + Vector2(-1.1, -1.2) * u, at + Vector2(1.1, -1.2) * u, at + Vector2(0, 0.4) * u]), Color(BLUE, 0.85))
			if me.global_position.distance_to(p.global_position) < 24.0:
				words(duel.info[k].name, at + Vector2(0, -3.2 * u), 2.4 * u, Color(PALE, 0.8), false, false)
			continue
		if duel.marked(k) and duel.info[duel.my_id].blind < 0.5:
			var tip := at + Vector2(0, 0.6 * u)
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-1.9, -2.6) * u, tip + Vector2(1.9, -2.6) * u, tip + Vector2(0, 0.5) * u]), Color(0.06, 0.0, 0.01, 0.75))
			draw_colored_polygon(PackedVector2Array([tip + Vector2(-1.45, -2.3) * u, tip + Vector2(1.45, -2.3) * u, tip]), Color("ff2436"))
		elif duel.info[k].seen > 0.0:
			var c := _screen(p.chest())
			draw_polyline(PackedVector2Array([c + Vector2(0, -2.4) * u, c + Vector2(1.7, 0) * u, c + Vector2(0, 2.4) * u, c + Vector2(-1.7, 0) * u, c + Vector2(0, -2.4) * u]), Color(RED, 0.95), 0.5 * u, true)
	for turret in duel.abilities.turrets:
		if turret.team != duel.my_team:
			var at := _screen(turret.at + Vector3(0, 1.4, 0))
			if at.x > -900.0:
				draw_circle(at, 0.7 * u, Color(RED, 0.8))

func _draw_top(u: float) -> void:
	var safe: Vector4 = UiKit.safe_margins(size)
	var mid := size.x * 0.5
	var top := safe.y + 2.5 * u
	var spike: Dictionary = duel.spike
	draw_rect(Rect2(mid - 7 * u, top, 14 * u, 7.4 * u), INK)
	if spike.planted:
		words("%d" % maxi(ceili(spike.timer), 0), Vector2(mid, top + 3.6 * u), 5.4 * u, Color("ff6a3a"), true, false)
	else:
		var secs := maxi(ceili(duel.left if duel.phase != "conta" else Rules2.ROUND_TIME), 0)
		words("%d:%02d" % [secs / 60, secs % 60], Vector2(mid, top + 3.6 * u), 4.8 * u, SUN if secs <= 15 else PALE, true, false)
	for side in 2:
		var team: int = duel.my_team if side == 0 else 1 - duel.my_team
		var tone := BLUE if side == 0 else RED
		var dir := -1.0 if side == 0 else 1.0
		var x := mid + dir * 10.5 * u
		draw_rect(Rect2(x - 3.2 * u, top, 6.4 * u, 7.4 * u), Color(tone, 0.85))
		words(str(duel.score[team]), Vector2(x, top + 3.6 * u), 5.2 * u, PALE, true, false)
		var members: Array = range(duel.pilots.size()).filter(func(k): return duel.info[k].team == team)
		for n in members.size():
			var k: int = members[n]
			var px := mid + dir * (16.0 + n * 5.0) * u
			var alive: bool = duel.pilots[k].alive
			draw_rect(Rect2(px - 2.0 * u, top + 0.6 * u, 4.0 * u, 5.0 * u), Color(tone, 0.8) if alive else Color(0.2, 0.2, 0.22, 0.7))
			var face := _face(duel.info[k].skin)
			if face != null:
				draw_texture_rect(face, Rect2(px - 2.0 * u, top + 0.6 * u, 4.0 * u, 5.0 * u), false, Color.WHITE if alive else Color(0.3, 0.3, 0.3, 0.7))
			if duel.spike.carrier == k and team == duel.my_team:
				draw_circle(Vector2(px, top + 6.6 * u), 0.8 * u, Color("ff9a3a"))
	words(tr("ATACAS") if duel.my_team == duel.attack else tr("DEFENDES"), Vector2(mid, top + 9.2 * u), 2.4 * u, Color(PALE, 0.85), false, false)

var _faces := {}
func _face(skin: int) -> Texture2D:
	if not _faces.has(skin):
		var path := "res://art/robots/portraits/cast_%d.png" % skin
		_faces[skin] = load(path) if ResourceLoader.exists(path) else null
	return _faces[skin]

var _plan: Texture2D
func _planta() -> Texture2D:
	if _plan == null:
		_plan = load("res://art/fps/estufa/planta.png")
	return _plan

func _map_box() -> Rect2:
	var safe: Vector4 = UiKit.safe_margins(size)
	var side := (24.0 if tall() else 30.0) * unit
	return Rect2(safe.x + 2 * unit, safe.y + (14 if tall() else 3) * unit, side, side)

func _draw_minimap(u: float) -> void:
	var box := _map_box()
	var origin := box.position
	var scale := box.size.x / (Map.HALF * 2.0)
	var to_map := func(x: float, z: float) -> Vector2: return origin + Vector2(x + Map.HALF, z + Map.HALF) * scale
	draw_texture_rect(_planta(), box, false, Color(1, 1, 1, 0.92))
	var plan := ""
	if duel.net.role != "client" and not duel.brains.is_empty() and duel.phase in ["conta", "joga"]:
		var brain = duel.brains[duel.my_team]
		if brain.play != "controlo" and brain.attacking():
			plan = brain.site
	for letter in Map.SITES:
		var r: Rect2 = Map.SITES[letter]
		draw_rect(Rect2(to_map.call(r.position.x, r.position.y), r.size * scale), Color(Map.SITE_TONE[letter], 0.30))
		var mid: Vector2 = to_map.call(r.get_center().x, r.get_center().y)
		if letter == plan:
			draw_arc(mid, (3.0 + 0.4 * sin(_clock * 4.0)) * u, 0, TAU, 28, SUN, 0.45 * u, true)
		words(letter, mid, 3.4 * u, PALE, true, false)
	for z in duel.abilities.zones:
		if z.kind in ["fire", "acid", "ice", "slow", "garden"]:
			draw_circle(to_map.call(z.at.x, z.at.z), z.radius * scale, Color(Rules2.tone({"fire": "molotov", "acid": "acido", "ice": "gelo", "slow": "gravidade", "garden": "florescer"}[z.kind]), 0.55))
	for cloud in duel.map.smokes:
		if is_instance_valid(cloud):
			draw_circle(to_map.call(cloud.global_position.x, cloud.global_position.z), 3.4 * scale, Color(0.92, 0.92, 0.92, 0.55))
	for k in duel.pilots.size():
		var p = duel.pilots[k]
		if not p.alive:
			continue
		var at: Vector2 = to_map.call(p.global_position.x, p.global_position.z)
		if duel.info[k].team == duel.my_team:
			var way: Vector3 = p.ahead()
			draw_line(at, at + Vector2(way.x, way.z) * 2.2 * u, Color(PALE if k == duel.my_id else BLUE, 0.9), 0.35 * u, true)
			draw_circle(at, 0.95 * u, PALE if k == duel.my_id else BLUE)
		elif duel.info[k].seen > 0.0 or (Engine.get_process_frames() % 12 == 0 and duel.seen_by_team(k, duel.my_team)):
			draw_circle(at, 0.95 * u, RED)
	var spike: Dictionary = duel.spike
	if spike.planted or (spike.carrier < 0 and duel.my_team == duel.attack):
		draw_circle(to_map.call(spike.at.x, spike.at.z), 1.1 * u, Color("ff9a3a"))

## O que te está a acontecer vê-se nas bordas do ecrã: o gelo azul, o ácido verde, a sobrecarga cor-de-rosa.
func _draw_edges(data: Dictionary) -> void:
	for field in BAD:
		if data[field] > 0.0 and field != "slow":
			var tone: Color = Rules2.tone(BAD[field])
			draw_texture_rect(_edge, Rect2(Vector2.ZERO, size), false, Color(tone, minf(data[field] * 1.2, 0.5) * (0.75 + 0.25 * sin(_clock * 14.0))))
			return
	for field in GOOD:
		if data[field] > 0.0:
			draw_texture_rect(_edge, Rect2(Vector2.ZERO, size), false, Color(Rules2.tone(GOOD[field]), minf(data[field], 0.17)))
			return

## Os estados que tens agora, em pequeno, por cima da vida.
func _draw_states(data: Dictionary, u: float) -> void:
	if not duel.me.alive:
		return
	var safe: Vector4 = UiKit.safe_margins(size)
	var x := (size.x * 0.5 - 21 * u if touch and not tall() else safe.x + 6 * u) + 2.0 * u
	var y := size.y - safe.w - 14.5 * u
	var list := []
	if data.arm != "":
		list.append(data.arm)
	for group in [BAD, GOOD]:
		for field in group:
			if data[field] > 0.0:
				list.append(group[field])
	for skill in list.slice(0, 6):
		draw_circle(Vector2(x, y), 2.5 * u, INK)
		icon(self, skill, Vector2(x, y), Rules2.tone(skill), 3.9 * u)
		x += 5.4 * u
	if duel.abilities.casting.has(duel.my_id):
		var c: Dictionary = duel.abilities.casting[duel.my_id]
		var share := 1.0 - clampf(c.left / Rules2.WINDUP, 0.0, 1.0)
		draw_arc(size * 0.5, 7.0 * u, -PI * 0.5, -PI * 0.5 + TAU * share, 44, Rules2.tone(c.skill), 1.0 * u, true)

## A ultimate que alguém soltou: a cara, o nome e o ícone, do lado e na cor da equipa.
func ult_card(id: int, skill: String) -> void:
	_card = {"id": id, "skill": skill, "left": 1.7}

func _draw_card(u: float) -> void:
	if _card.is_empty():
		return
	var data: Dictionary = duel.info[_card.id]
	var mine: bool = data.team == duel.my_team
	var way := -1.0 if mine else 1.0
	var age: float = 1.7 - _card.left
	var k := 1.0 - pow(1.0 - clampf(age / 0.22, 0.0, 1.0), 3.0)
	var gone := clampf(_card.left / 0.25, 0.0, 1.0)
	var tone: Color = BLUE if mine else RED
	var glow: Color = Rules2.tone(_card.skill)
	var w := 46.0 * u
	var h := 9.6 * u
	var at := Vector2(size.x * 0.5 - w * 0.5 + way * (1.0 - k) * size.x * 0.4, size.y * (0.17 if tall() else 0.155))
	var skew := 2.2 * u
	var box := func(x0: float, x1: float, grow: float) -> PackedVector2Array:
		return PackedVector2Array([at + Vector2(x0 + skew, -grow), at + Vector2(x1 + skew, -grow), at + Vector2(x1 - skew, h + grow), at + Vector2(x0 - skew, h + grow)])
	draw_colored_polygon(box.call(-0.8 * u, w + 0.8 * u, 0.7 * u), Color(glow, 0.95 * gone))
	draw_colored_polygon(box.call(0.0, w, 0.0), Color(tone.darkened(0.62), 0.94 * gone))
	draw_colored_polygon(box.call(0.0, 11.5 * u, 0.0), Color(tone, gone))
	var face := _face(data.skin)
	if face != null:
		var part := face.get_size()
		draw_texture_rect_region(face, Rect2(at + Vector2(1.0 * u, -1.6 * u), Vector2(9.6 * u, 11.2 * u)), Rect2(part.x * 0.14, 0.0, part.x * 0.72, part.x * 0.84), Color(1, 1, 1, gone))
	icon(self, _card.skill, at + Vector2(w - 6.0 * u, h * 0.5), Color(glow, gone), 7.4 * u)
	var font := UiKit.title_font()
	var text := tr(Rules2.SKILLS[_card.skill][0])
	var px := 4.6 * u
	var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x
	if wide > 23.0 * u:
		px *= 23.0 * u / wide
	draw_string(font, at + Vector2(13.4 * u, h * 0.68), text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), Color(PALE, gone))
	draw_string(UiKit.key_font(), at + Vector2(13.9 * u, h * 0.28), data.name, HORIZONTAL_ALIGNMENT_LEFT, -1, int(2.1 * u), Color(glow.lightened(0.3), gone))

## O que a equipa vai dizendo, debaixo do minimapa.
func _draw_chat(u: float) -> void:
	var box := _map_box()
	var x := box.position.x
	var y := box.end.y + (9.5 if tall() else 3.4) * u
	var font := UiKit.key_font()
	for line in duel.chat:
		var gone: float = minf(line[2], 1.0)
		var px := int(2.5 * u)
		var wide := font.get_string_size(line[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_rect(Rect2(x, y - 2.1 * u, wide + 7.0 * u, 4.2 * u), Color(0.04, 0.05, 0.08, 0.55 * gone))
		var face := _face(duel.info[line[0]].skin) if line[0] >= 0 else null
		if face != null:
			draw_texture_rect(face, Rect2(x + 0.3 * u, y - 2.0 * u, 3.4 * u, 4.0 * u), false, Color(1, 1, 1, gone))
		else:
			draw_circle(Vector2(x + 2.0 * u, y), 0.9 * u, Color(SUN, gone))
		draw_string(font, Vector2(x + 4.8 * u, y + 0.9 * u), line[1], HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(SUN if line[0] < 0 else PALE, gone))
		y += 4.7 * u

func _draw_feed(u: float) -> void:
	var safe: Vector4 = UiKit.safe_margins(size)
	var y := safe.y + (30 if tall() else 16) * u
	for f in duel.feed:
		var killer: int = f[0]
		var text := "%s ▸ %s" % [duel.info[killer].name if killer >= 0 else "☠", duel.info[f[1]].name]
		if f[2]:
			text += " ◎"
		var tone := BLUE if killer >= 0 and duel.info[killer].team == duel.my_team else RED
		var x := size.x - safe.z - (46 if touch and not tall() else 18) * u     # deitado, os botões ficam do lado direito
		draw_rect(Rect2(x - 14 * u, y - 2.2 * u, 30 * u, 4.4 * u), Color(0.05, 0.05, 0.08, 0.6 * minf(f[3], 1.0)))
		words(text, Vector2(x, y), 2.6 * u, Color(tone.lightened(0.3), minf(f[3], 1.0)), false, false)
		y += 4.8 * u

func _draw_bottom(me, data: Dictionary, u: float) -> void:
	var safe: Vector4 = UiKit.safe_margins(size)
	var mid := size.x * 0.5
	var hy := size.y - safe.w - 3.5 * u
	var hx := mid - 21 * u if touch and not tall() else safe.x + 6 * u
	var wide := 26 * u
	draw_rect(Rect2(hx, hy - 2.2 * u, wide, 2.6 * u), INK)
	draw_rect(Rect2(hx, hy - 2.2 * u, wide * clampf(me.health / 100.0, 0.0, 1.0), 2.6 * u), RED if me.health < 35.0 else PALE)
	if data.armor > 0.0:
		draw_rect(Rect2(hx, hy - 3.6 * u, wide * clampf(data.armor / 60.0, 0.0, 1.0), 1.1 * u), Color("7fd8ff"))
	words(str(ceili(me.health)), Vector2(hx + 3.2 * u, hy - 6.2 * u), 4.6 * u, PALE, true)
	var ax := hx + wide + 9 * u if touch else size.x - safe.z - 16 * u
	words(str(me.gun.ammo), Vector2(ax, hy - 2.6 * u), 7 * u, RED if me.gun.ammo <= 3 else PALE, true)
	words("/ %d" % int(me.gun.w.mag), Vector2(ax + 8 * u, hy - 1.0 * u), 3.0 * u, Color(PALE, 0.75))
	words(tr(Rules2.weapon(data.weapon).name), Vector2(ax + 3 * u, hy - 8.2 * u), 2.8 * u, Color(SUN, 0.95))
	words("$ %d" % data.credits, Vector2(hx + wide - 3 * u, hy - 6.2 * u), 3.2 * u, Color("8dff9a"))
	if not touch:
		var keys_at := Vector2(mid, size.y - safe.w - 13 * u)
		var row := ["q", "e", "c", "x"] if data.extra != "" else ["q", "e", "x"]
		for n in row.size():
			_draw_skill(row[n], String(row[n]).to_upper(), keys_at + Vector2((n - (row.size() - 1) * 0.5) * 13 * u, 0), 5.0 * u, me, data, u)

func _draw_skill(slot: String, label: String, at: Vector2, r: float, me, data: Dictionary, u: float) -> void:
	var skill: String = data.extra if slot == "c" else Rules2.AGENTS[me.skin][slot]
	if skill == "":
		# Na compra: o lugar da abilidade que ainda não se comprou.
		draw_circle(at, r, INK)
		draw_arc(at, r, 0, TAU, 36, Color("8dff9a"), 0.4 * u, true)
		words("+", at, r * 0.9, Color("8dff9a"), false, false)
		return
	var tone: Color = Rules2.tone(skill)
	var full: bool = data.ult >= Rules2.ULT_COST if slot == "x" else data[slot] > 0
	var shut: bool = data.hush > 0.0 or data.stun > 0.0
	var ready: bool = full and not shut
	if slot == "x" and ready:
		draw_circle(at, r * (1.16 + 0.06 * sin(_clock * 5.0)), Color(tone, 0.28))
	draw_circle(at, r, Color(tone, 0.92) if ready else INK)
	draw_arc(at, r, 0, TAU, 36, Color(PALE, 0.75) if ready else Color(PALE, 0.35), 0.35 * u, true)
	icon(self, skill, at, Color("120d08") if ready else Color(PALE, 0.42), r * 1.32)
	if shut and full:
		draw_line(at + Vector2(-r, r) * 0.6, at + Vector2(r, -r) * 0.6, RED, 0.6 * u, true)
	if slot == "x":
		for k in Rules2.ULT_COST:
			var a := -PI * 0.5 + TAU * (k + 0.08) / Rules2.ULT_COST
			draw_arc(at, r + 1.1 * u, a, a + TAU * 0.84 / Rules2.ULT_COST, 10, tone if k < data.ult else Color(PALE, 0.22), 0.75 * u, true)
	if label != "":
		words(label, at + Vector2(0, -r - 2.4 * u), 2.8 * u, PALE, true)
	if duel.phase == "conta":
		words(tr(Rules2.SKILLS[skill][0]), at + Vector2(0, r + (2.6 if slot == "x" else 1.8) * u), 1.9 * u, PALE)

## Quem está vivo, para se escolher a câmara: a cara, o nome e a vida; o que se está a ver, em amarelo.
func _draw_watch(u: float) -> void:
	var cards := watch_cards()
	if cards.is_empty():
		return
	var first: Rect2 = cards[0][1]
	words(tr("ESCOLHE QUEM QUERES VER"), Vector2(size.x * 0.5, first.position.y - 3.2 * u), 3.0 * u, PALE, true)
	for card in cards:
		var id: int = card[0]
		var r: Rect2 = card[1]
		var on: bool = duel.watching == id
		draw_rect(r, Color(SUN, 0.92) if on else INK)
		var pic := Rect2(r.position + Vector2(0.7, 0.7) * u, Vector2(r.size.x - 1.4 * u, 11.0 * u))
		draw_rect(pic, Color(BLUE, 0.55))
		var face := _face(duel.info[id].skin)
		if face != null:
			var part := face.get_size()
			draw_texture_rect_region(face, pic, Rect2(part.x * 0.08, 0, part.x * 0.84, part.x * 0.84 * pic.size.y / pic.size.x))
		words(String(duel.info[id].name), Vector2(r.get_center().x, r.position.y + 13.6 * u), 2.5 * u, Color("17120a") if on else PALE, true, false)
		var bar := Rect2(r.position + Vector2(0.7 * u, 15.5 * u), Vector2(r.size.x - 1.4 * u, 0.9 * u))
		draw_rect(bar, Color(0, 0, 0, 0.45))
		var health: float = clampf(duel.pilots[id].health / 100.0, 0.0, 1.0)
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * health, bar.size.y)), RED if health < 0.35 else Color("4fd06a"))
	for arrow in watch_arrows():
		var at: Vector2 = arrow[0]
		var far: float = arrow[1]
		var way := float(arrow[2])
		draw_circle(at, far, INK)
		draw_arc(at, far, 0, TAU, 32, Color(PALE, 0.55), 0.35 * u, true)
		draw_polyline(PackedVector2Array([at + Vector2(-way * 0.18, -0.42) * far, at + Vector2(way * 0.26, 0) * far, at + Vector2(-way * 0.18, 0.42) * far]), PALE, 1.1 * u, true)

func _draw_keys(me, u: float) -> void:
	if watching():
		for name in ["pause", "board", "turn"]:
			if keys.has(name):
				draw_circle(keys[name][0], keys[name][1], INK)
				draw_arc(keys[name][0], keys[name][1], 0, TAU, 36, Color(PALE, 0.55), 0.35 * u, true)
				words({"pause": "II", "board": "≡", "turn": "⟳"}[name], keys[name][0], float(keys[name][1]) * 0.8, PALE, false, false)
		return
	var data: Dictionary = duel.info[duel.my_id]
	var held := _roles.values()
	var base := _stick_at if held.has("stick") else stick
	draw_arc(base, stick_r, 0, TAU, 40, Color(PALE, 0.35), 0.5 * u, true)
	var move: Vector2 = me.wish.move
	draw_circle(base + Vector2(move.x, -move.y) * stick_r * 0.8, 5.6 * u, Color(SUN if me.wish.run else PALE, 0.55 if held.has("stick") else 0.28))
	var names := {"fire": "TIRO", "fire2": "TIRO", "aim": "MIRA", "jump": "SALTO", "duck": "BAIXAR", "reload": "CARREGAR", "pause": "II", "turn": "⟳", "board": "≡", "view": ""}
	for name in keys:
		if name == "shop":
			continue
		var at: Vector2 = keys[name][0]
		var r: float = keys[name][1]
		if name in ["q", "e", "c", "x"]:
			_draw_skill(name, "", at, r, me, data, u)
			continue
		var on: bool = held.has(name) or (name == "aim" and _aim_on) or (name == "duck" and me.crouched) or (name == "board" and board)
		var fill := Color(SUN, 0.80) if on else INK
		if name in ["fire", "fire2"] and not on:
			fill = Color(0.95, 0.31, 0.37, 0.46)
		if name == "use":
			fill = Color("ff9a3a") if not on else SUN
		draw_circle(at, r, fill)
		draw_arc(at, r, 0, TAU, 36, Color(PALE, 0.55), 0.35 * u, true)
		var ink := Color("17120a") if on or name == "use" else PALE
		if name == "view":
			# O que se passa a ver ao tocar.
			var two := tr("1.ª PESSOA" if duel.third else "3.ª PESSOA").split(" ", false, 1)
			words(two[0], at - Vector2(0, r * 0.18), r * (0.72 if two[0].length() < 4 else 0.40), ink, false, false)
			words(two[1], at + Vector2(0, r * 0.42), r * 0.40, ink, false, false)
			continue
		var text: String = tr(use_word()) if name == "use" else (tr(names[name]) if names[name].length() > 2 else names[name])
		words(text, at, r * (0.34 if text.length() > 6 else (0.44 if text.length() > 4 else (0.55 if text.length() > 2 else 0.8))), ink, false, false)
	if duel.phase == "conta":
		var buy_at := Vector2(size.x * 0.5, size.y - (64 if tall() else 22) * u)
		keys.shop = [buy_at, 7.0 * u]
		draw_circle(buy_at, 7.0 * u, Color("8dff9a"))
		words(tr("COMPRAR"), buy_at, 2.6 * u, Color("17120a"), false, false)
	else:
		keys.erase("shop")

func _draw_spike(me, u: float) -> void:
	var spike: Dictionary = duel.spike
	var mid := size * 0.5
	var share := -1.0
	var text := ""
	if not spike.planted and spike.plant > 0.0 and spike.carrier >= 0:
		if spike.carrier == duel.my_id:
			share = spike.plant / Rules2.PLANT_TIME
			text = tr("A PLANTAR")
	elif spike.planted and spike.defuser >= 0:
		share = spike.defuse / Rules2.DEFUSE_TIME
		text = tr("A DESARMAR") if duel.info[spike.defuser].team == duel.my_team else tr("ESTÃO A DESARMAR!")
	if share >= 0.0:
		var w := 34 * u
		var at := Vector2(mid.x - w * 0.5, size.y * 0.62)
		draw_rect(Rect2(at, Vector2(w, 2.0 * u)), INK)
		draw_rect(Rect2(at, Vector2(w * clampf(share, 0.0, 1.0), 2.0 * u)), Color("ff9a3a"))
		draw_line(at + Vector2(w * 0.5, -0.5 * u), at + Vector2(w * 0.5, 2.5 * u), PALE, 0.3 * u)
		words(text, at + Vector2(w * 0.5, -2.6 * u), 3.0 * u, PALE, true, false)
	elif spike.carrier == duel.my_id and duel.phase == "joga":
		words(tr("LEVAS O NÚCLEO"), Vector2(mid.x, size.y * 0.74), 2.8 * u, Color("ff9a3a"), false, false)
	if not touch and use_word() != "":
		words(tr("F para %s") % tr(use_word()), Vector2(mid.x, size.y * 0.68), 3.4 * u, SUN, true)

func _draw_board(u: float) -> void:
	var w := minf(size.x * 0.86, 120 * u)
	var h: float = 16.0 * u + duel.pilots.size() * 4.6 * u
	var at := Vector2((size.x - w) * 0.5, (size.y - h) * 0.5)
	draw_rect(Rect2(at, Vector2(w, h)), Color(0.04, 0.04, 0.07, 0.92))
	words(tr("QUADRO"), at + Vector2(w * 0.5, 4 * u), 4.2 * u, PALE, true, false)
	var cols := [at.x + w * 0.20, at.x + w * 0.48, at.x + w * 0.62, at.x + w * 0.76, at.x + w * 0.9]
	var y := at.y + 10 * u
	for k in cols.size():
		words([tr("ROBÔ"), tr("ABATES"), tr("BAIXAS"), tr("$"), tr("ULT")][k], Vector2(cols[k], y), 2.4 * u, SUN, false, false)
	y += 5 * u
	for team in [duel.my_team, 1 - duel.my_team]:
		for k in duel.pilots.size():
			var d: Dictionary = duel.info[k]
			if d.team != team:
				continue
			var tone := BLUE if team == duel.my_team else RED
			draw_rect(Rect2(at.x + 2 * u, y - 2.0 * u, w - 4 * u, 4.0 * u), Color(tone, 0.22 if duel.pilots[k].alive else 0.08))
			var name := "%s%s" % [d.name, "  (TU)" if k == duel.my_id else ""]
			words(name, Vector2(cols[0], y), 2.6 * u, PALE, false, false)
			words(str(d.kills), Vector2(cols[1], y), 2.6 * u, PALE, false, false)
			words(str(d.deaths), Vector2(cols[2], y), 2.6 * u, PALE, false, false)
			words(str(d.credits) if team == duel.my_team else "—", Vector2(cols[3], y), 2.6 * u, Color("8dff9a"), false, false)
			words("%d/%d" % [d.ult, Rules2.ULT_COST], Vector2(cols[4], y), 2.6 * u, SKILL_TONE, false, false)
			y += 4.6 * u

# ---- menus

## Escolher o robô (com o que faz cada um), a dificuldade e jogar.
func open_menu() -> void:
	_drop(_menu)
	_drop(_pause)
	_drop(_shop)
	_shop = null
	_pause = null
	_menu = _sheet(0.62)
	_menu.add_child(_line(tr("TÁTICO 5 CONTRA 5"), 8 * unit, PALE, true))
	_menu.add_child(_line(tr("PLANTA O NÚCLEO EM A, B OU C — OU IMPEDE-O"), 3.2 * unit, SUN))
	var grid := GridContainer.new()
	grid.columns = 4 if tall() else 6
	grid.add_theme_constant_override("h_separation", int(1.0 * unit))
	grid.add_theme_constant_override("v_separation", int(1.0 * unit))
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	for k in 12:
		var face := TextureButton.new()
		face.texture_normal = _face(k)
		face.ignore_texture_size = true
		face.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_COVERED
		face.custom_minimum_size = Vector2.ONE * (17 if tall() else 13) * unit
		face.clip_contents = true
		face.focus_mode = Control.FOCUS_NONE
		var tone := ColorRect.new()
		tone.color = SUN if k == duel.skin else Color("27272d")
		tone.show_behind_parent = true
		tone.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tone.set_anchors_preset(Control.PRESET_FULL_RECT)
		face.add_child(tone)
		face.pressed.connect(func():
			duel.skin = k
			open_menu())
		grid.add_child(face)
	_menu.add_child(grid)
	var agent: Dictionary = Rules2.AGENTS[duel.skin]
	var about := VBoxContainer.new()
	about.add_child(_line("%s · %s" % [String(preload("res://scripts/progression/skins.gd").CATALOG[duel.skin].name), tr(agent.role)], 3.8 * unit, PALE, true))
	for slot in ["q", "e", "x"]:
		about.add_child(_told(agent[slot], 2.5 * unit, slot == "x"))
	_menu.add_child(about)
	var row := _row()
	for k in 3:
		row.add_child(_plate(tr(LEVELS[k]), k == duel.level, func():
			duel.level = k
			open_menu()))
	_menu.add_child(row)
	# Deitado, a vista fica na linha da dificuldade: noutra, o JOGAR saía do ecrã.
	var views := _row() if tall() else row
	if views == row:
		var gap := Control.new()
		gap.custom_minimum_size.x = 4.0 * unit
		row.add_child(gap)
	else:
		_menu.add_child(views)
	for k in 2:
		views.add_child(_plate(tr("3.ª PESSOA") if k == 1 else tr("1.ª PESSOA"), duel.third == (k == 1), func():
			if duel.third != (k == 1):
				duel.change_view()
			open_menu()))
	if _notice != "":
		_menu.add_child(_line(tr(_notice), 3.2 * unit, RED))
		_notice = ""
	var last := _row()
	last.add_child(_plate(tr("SAIR"), false, func(): duel.quit_match()))
	last.add_child(_plate(tr("REDE LOCAL"), false, func(): open_net(), 4.6 * unit))
	last.add_child(_plate(tr("JOGAR CONTRA BOTS"), true, func():
		_drop(_menu)
		_menu = null
		duel.start(duel.skin, duel.level), 5.5 * unit))
	_menu.add_child(last)

## Uma linha com o ícone de uma abilidade, o nome e o que faz.
func _told(skill: String, px: float, ult := false) -> Control:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", int(px * 0.6))
	var mark := Control.new()
	mark.custom_minimum_size = Vector2.ONE * px * 1.7
	mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mark.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mark.draw.connect(func(): icon(mark, skill, mark.size * 0.5, Rules2.tone(skill), px * 1.7))
	row.add_child(mark)
	var text := _line("%s — %s" % [tr(Rules2.SKILLS[skill][0]), tr(Rules2.SKILLS[skill][1])], px, SKILL_TONE if ult else PALE)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var wide: float = UiKit.key_font().get_string_size(text.text, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x + 2.0
	text.custom_minimum_size.x = minf(wide, size.x * 0.84)
	row.add_child(text)
	return row

## Uma abilidade na compra: o ícone e o preço. Tocar compra; tocar outra vez devolve.
func _tile(skill: String, data: Dictionary, side: float) -> Button:
	var price: int = Rules2.extra(skill)[2]
	var mine: bool = data.extra == skill and data.c > 0
	var can: bool = mine or data.credits + data.spent_extra >= price
	var b := Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(side, side)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var tone: Color = Rules2.tone(skill)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var box := StyleBoxFlat.new()
		box.bg_color = tone if mine else Color("22222a")
		box.border_color = PALE if _look_at == skill else Color(tone, 0.0)
		box.set_border_width_all(int(0.3 * unit))
		box.set_corner_radius_all(int(0.9 * unit))
		b.add_theme_stylebox_override(state, box)
	b.draw.connect(func():
		var ink := Color("120d08") if mine else (tone if can else Color(PALE, 0.25))
		icon(b, skill, Vector2(side * 0.5, side * 0.40), ink, side * 0.66)
		var font := UiKit.key_font()
		var px := int(side * 0.22)
		var text := str(price)
		var wide := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		b.draw_string(font, Vector2((side - wide) * 0.5, side * 0.93), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink))
	b.pressed.connect(func():
		_look_at = skill
		if can:
			duel.buy_extra(duel.my_id, skill)
		open_buy())
	return b

func _release_inputs() -> void:
	super._release_inputs()
	board = false
	if duel != null and duel.my_id >= 0 and duel.my_id < duel.info.size():
		duel.info[duel.my_id].using = false

func open_buy() -> void:
	close_buy()
	if duel.phase != "conta":
		return
	var data: Dictionary = duel.info[duel.my_id]
	_release_inputs()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_shop = _sheet(0.62)
	_shop.add_theme_constant_override("separation", int(1.5 * unit))
	_shop.add_child(_line(tr("COMPRA · $ %d") % data.credits, 4.6 * unit, Color("8dff9a"), true))
	var row := _row()
	for w in Rules2.WEAPONS:
		var mine: bool = data.weapon == w.id
		var can: bool = data.credits + data.spent_weapon >= w.price
		var b := _plate("%s\n$ %d" % [tr(w.name), w.price], mine, func():
			duel.buy(duel.my_id, w.id)
			open_buy(), (2.3 if tall() else 2.8) * unit)
		b.disabled = not can and not mine
		b.custom_minimum_size = Vector2(0, 9.5 * unit)
		row.add_child(b)
	_shop.add_child(row)
	var shields := _row()
	for k in Rules2.SHIELDS.size():
		var s: Dictionary = Rules2.SHIELDS[k]
		var mine: bool = data.shield == k
		var b := _plate("%s · $ %d" % [tr(s.name), s.price], mine, func():
			duel.buy_shield(duel.my_id, k)
			open_buy(), (2.2 if tall() else 2.7) * unit)
		b.disabled = not mine and data.credits + data.spent_shield < s.price
		shields.add_child(b)
	_shop.add_child(shields)
	# As abilidades do jogo original: uma por ronda.
	var grid := GridContainer.new()
	grid.columns = 7 if tall() else 13
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", int(0.9 * unit))
	grid.add_theme_constant_override("v_separation", int(0.9 * unit))
	for e in Rules2.EXTRAS:
		grid.add_child(_tile(e[0], data, (12.0 if tall() else 10.4) * unit))
	_shop.add_child(grid)
	_shop.add_child(_told(_look_at if _look_at != "" else (data.extra if data.extra != "" else Rules2.EXTRAS[0][0]), 2.5 * unit))
	# A jogada da ronda.
	var brain = duel.brains[duel.my_team]
	var names: Dictionary = Brain.ATTACKS if duel.my_team == duel.attack else Brain.DEFENCES
	var plays := _row()
	plays.add_theme_constant_override("separation", int(0.9 * unit))
	plays.add_child(_line(tr("PLANO"), 2.4 * unit, SUN))
	for what in ["auto"] + names.keys():
		plays.add_child(_plate(tr("AUTO") if what == "auto" else tr(names[what]), _plan_picked() == what, func():
			_picked = what
			duel.order(what)
			open_buy(), (1.7 if tall() else 2.3) * unit))
	_shop.add_child(plays)
	if duel.net.role != "client":
		_shop.add_child(_line(brain.plan_name(), 2.6 * unit, SUN))
	var ready := _plate(tr("PRONTO"), true, func(): close_buy(), 4.2 * unit)
	ready.custom_minimum_size.x = 46 * unit
	ready.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_shop.add_child(ready)

var _picked := "auto"

## A jogada escolhida vale só para o lado em que se está (as do ataque não servem a defender).
func _plan_picked() -> String:
	var names: Dictionary = Brain.ATTACKS if duel.my_team == duel.attack else Brain.DEFENCES
	return _picked if names.has(_picked) else "auto"

func close_buy() -> void:
	_drop(_shop)
	_shop = null
	if duel != null and duel.phase in ["joga", "conta"] and not duel.paused:
		duel._mouse()

func _back_to_menu() -> void:
	_drop(_pause)
	_pause = null
	duel.back_to_menu()

func show_result() -> void:
	_release_inputs()
	_drop(_pause)
	close_buy()
	_pause = _sheet(0.7)
	var mine: int = duel.score[duel.my_team]
	var theirs: int = duel.score[1 - duel.my_team]
	_pause.add_child(_line(tr("VITÓRIA") if mine > theirs else tr("DERROTA"), 13 * unit, BLUE if mine > theirs else RED, true))
	_pause.add_child(_line("%d — %d" % [mine, theirs], 8 * unit, PALE, true))
	var d: Dictionary = duel.info[duel.my_id]
	var g = duel.me.gun
	_pause.add_child(_line(tr("Abates %d · baixas %d · na cabeça %d") % [d.kills, d.deaths, g.heads], 3.6 * unit, PALE))
	var last := _row()
	last.add_child(_plate(tr("MENU"), false, _back_to_menu))
	if duel.net.role == "client":
		_pause.add_child(_line(tr("O anfitrião pode começar outra"), 3.2 * unit, SUN))
	else:
		last.add_child(_plate(tr("OUTRA VEZ"), true, func():
			if duel.net.role == "host":
				duel.rematch()
			else:
				_drop(_pause)
				_pause = null
				duel.start(duel.skin, duel.level), 6.0 * unit))
	_pause.add_child(last)

# ---- rede local

func notice(text: String) -> void:
	_notice = text
	net_page = ""
	if duel.phase == "menu":
		open_menu()

func close_all() -> void:
	_drop(_menu)
	_menu = null
	_drop(_pause)
	_pause = null
	close_buy()
	net_page = ""

func close_result() -> void:
	_drop(_pause)
	_pause = null
	board = false

func open_net() -> void:
	net_page = ""
	duel.net.seek()
	net_page = "salas"
	_show_rooms()

func leave_net() -> void:
	net_page = ""
	duel.net.leave()
	open_menu()

func net_changed() -> void:
	if duel.phase != "menu":
		return
	if net_page == "salas":
		_show_rooms()
	elif net_page == "sala":
		_show_room()

func _show_rooms() -> void:
	_drop(_menu)
	_menu = _sheet(0.66)
	_menu.add_child(_line(tr("REDE LOCAL"), 8 * unit, PALE, true))
	_menu.add_child(_line(tr("Todos na mesma Wi-Fi, ou no ponto de acesso de um dos telemóveis"), 3.0 * unit, SUN))
	if duel.net.finder.matches.is_empty():
		_menu.add_child(_line(tr("À procura de salas…"), 3.4 * unit, Color(PALE, 0.75)))
	for room in duel.net.finder.matches:
		_menu.add_child(_plate("%s · %s (%d)" % [tr("ENTRAR"), room.phone, room.room], false, func():
			if duel.net.join(room.ip, room.port, duel.skin):
				net_page = "sala"
				_show_room(), 4.4 * unit))
	var last := _row()
	last.add_child(_plate(tr("VOLTAR"), false, func(): leave_net()))
	last.add_child(_plate(tr("CRIAR SALA"), true, func():
		if duel.net.host(duel.skin):
			net_page = "sala"
			_show_room(), 5.0 * unit))
	_menu.add_child(last)

func _show_room() -> void:
	_drop(_menu)
	_menu = _sheet(0.72)
	var net = duel.net
	_menu.add_child(_line(tr("SALA"), 8 * unit, PALE, true))
	var mine: Dictionary = net.my_seat()
	if not net.inside:
		_menu.add_child(_line(tr("A ligar…"), 3.6 * unit, SUN))
	else:
		for own in [true, false]:
			var team: int = mine.team if own else 1 - int(mine.team)
			var row := _row()
			row.add_child(_line(tr("A TUA EQUIPA") if own else tr("OS RIVAIS"), 3.2 * unit, BLUE if own else RED, true))
			var people: Array = net.seats.filter(func(p): return p.team == team)
			for seat in people:
				var face := TextureRect.new()
				face.texture = _face(seat.skin)
				face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
				face.custom_minimum_size = Vector2.ONE * 8 * unit
				row.add_child(face)
				row.add_child(_line(String(seat.name), 2.6 * unit, PALE))
			if people.size() < 5:
				row.add_child(_line(tr("+ %d bots") % (5 - people.size()), 2.8 * unit, Color(PALE, 0.6)))
			_menu.add_child(row)
		var grid := GridContainer.new()
		grid.columns = 6
		grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		grid.add_theme_constant_override("h_separation", int(1.0 * unit))
		grid.add_theme_constant_override("v_separation", int(1.0 * unit))
		for k in 12:
			var face := TextureButton.new()
			face.texture_normal = _face(k)
			face.ignore_texture_size = true
			face.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_COVERED
			face.custom_minimum_size = Vector2.ONE * 9 * unit
			face.focus_mode = Control.FOCUS_NONE
			face.modulate = Color.WHITE if k == int(mine.skin) else Color(0.55, 0.55, 0.6)
			face.pressed.connect(func():
				duel.skin = k
				duel.save_choices()
				net.choose(k, mine.team))
			grid.add_child(face)
		_menu.add_child(grid)
		_menu.add_child(_plate(tr("MUDAR DE EQUIPA"), false, func(): net.choose(mine.skin, 1 - int(mine.team)), 3.6 * unit))
		if net.role == "host":
			var row := _row()
			for k in 3:
				row.add_child(_plate(tr(LEVELS[k]), k == duel.level, func():
					duel.level = k
					duel.save_choices()
					_show_room(), 3.4 * unit))
			_menu.add_child(row)
		else:
			_menu.add_child(_line(tr("O anfitrião começa a partida"), 3.2 * unit, SUN))
	var last := _row()
	last.add_child(_plate(tr("VOLTAR"), false, func(): open_net()))
	if net.role == "host":
		last.add_child(_plate(tr("COMEÇAR"), true, func(): net.begin(duel.level), 5.5 * unit))
	_menu.add_child(last)

