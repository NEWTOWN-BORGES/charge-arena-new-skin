extends "res://scripts/fps/fps_hud.gd"
## O ecrã do TÁTICO: parte do ecrã do duelo (mira, andar, olhar) e junta o minimapa, o placar com quem está de pé, o
## núcleo (plantar e desarmar), as três abilidades, a compra, as baixas e o quadro de pontos.

const Rules2 = preload("res://scripts/fps/tactic_rules.gd")
const Map = preload("res://scripts/fps/tactic_map.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const SKILL_TONE := Color("ffd66b")

var board := false
var net_page := ""                   # "", "salas" (à procura) ou "sala"
var _notice := ""
var _shop: Control
var _use_on := false

func place_keys() -> void:
	super.place_keys()
	var safe: Vector4 = UiKit.safe_margins(size)
	var l := safe.x + 3.0 * unit
	var r := size.x - safe.z - 3.0 * unit
	var b := size.y - safe.w - 3.0 * unit
	var u := unit
	for gone in ["frag", "smoke", "leanl", "leanr", "view"]:
		keys.erase(gone)
	if tall():
		keys.q = [Vector2(r - 30 * u, b - 52 * u), 7.4 * u]
		keys.e = [Vector2(r - 26 * u, b - 70 * u), 7.4 * u]
		keys.x = [Vector2(r - 9 * u, b - 76 * u), 8.0 * u]
		keys.board = [Vector2(l + 5 * u, safe.y + 40 * u), 4.6 * u]
	else:
		keys.q = [Vector2(r - 34 * u, b - 44 * u), 7.2 * u]
		keys.e = [Vector2(r - 27 * u, b - 62 * u), 7.2 * u]
		keys.x = [Vector2(r - 9 * u, b - 70 * u), 7.8 * u]
		keys.board = [Vector2(r - 18 * u, safe.y + 8 * u), 5.0 * u]
		keys.turn = [Vector2(r - 31 * u, safe.y + 8 * u), 5.0 * u]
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
	var can := use_word() != ""
	if can != _use_on:
		_use_on = can
		if not can and duel.my_id < duel.info.size():
			duel.info[duel.my_id].using = false
		place_keys()

func _input(event: InputEvent) -> void:
	if _shop != null and (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return                          # a compra trata dos seus botões
	super._input(event)

func _press(key: String, on: bool, wish) -> void:
	match key:
		"q", "e", "x":
			if on:
				duel.abilities.cast(duel.my_id, key)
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
	match event.physical_keycode:
		KEY_Q, KEY_E, KEY_X:
			if on and not event.echo:
				duel.abilities.cast(duel.my_id, {KEY_Q: "q", KEY_E: "e", KEY_X: "x"}[event.physical_keycode])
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
	var fog := 0.0
	for cloud in duel.map.smokes:
		fog = maxf(fog, cloud.around(me.camera.global_position))
	if fog > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.74, 0.69, 0.67, fog * 0.9))
	var weak: float = clampf(1.0 - me.health / 45.0, 0.0, 1.0) * (0.75 + 0.25 * sin(_clock * 6.0)) if me.alive else 0.0
	var red := maxf(_red, weak * 0.75)
	if red > 0.01:
		draw_texture_rect(_edge, Rect2(Vector2.ZERO, size), false, Color(0.85, 0.05, 0.08, red))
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
	_draw_bottom(me, data, u)
	_draw_spike(me, u)
	if _said_t > 0.0 and _shop == null:
		var k := clampf(_said_t / 0.25, 0.0, 1.0)
		words(_said, Vector2(mid.x, size.y * (0.24 if tall() else 0.25)), (7.0 if tall() else 8.0) * u, Color(_said_tone, k), true)
	if duel.phase == "conta" and _shop != null:
		words("%s · %d" % [tr("RONDA %d · %s") % [duel.round_no, tr("ATACAS") if duel.my_team == duel.attack else tr("DEFENDES")], maxi(ceili(duel.clock), 0)], Vector2(mid.x, size.y * 0.12), 4.2 * u, SUN, true)
	elif duel.phase == "conta":
		words(tr("COMPRA %d") % maxi(ceili(duel.clock), 0), Vector2(mid.x, size.y * 0.16), 5 * u, SUN, true)
		if _shop == null:
			words(tr("B ou o botão de baixo para comprar") if not touch else tr("Toca em COMPRAR para comprar"), Vector2(mid.x, size.y * 0.72), 3.2 * u, Color(PALE, 0.9))
	if not me.alive and duel.watching >= 0:
		words(tr("A VER %s") % duel.info[duel.watching].name, Vector2(mid.x, size.y * 0.80), 4.4 * u, PALE, true)
	if touch and duel.phase != "fim" and _shop == null:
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
		var head: Vector3 = p.global_position + Vector3(0, 2.25, 0)
		var at := _screen(head)
		if at.x < -900.0:
			continue
		if not Rect2(Vector2.ZERO, size).grow(20.0 * u).has_point(at):
			continue
		if duel.info[k].team == duel.my_team:
			draw_colored_polygon(PackedVector2Array([at + Vector2(-1.1, -1.2) * u, at + Vector2(1.1, -1.2) * u, at + Vector2(0, 0.4) * u]), Color(BLUE, 0.85))
			if me.global_position.distance_to(p.global_position) < 24.0:
				words(duel.info[k].name, at + Vector2(0, -3.2 * u), 2.4 * u, Color(PALE, 0.8), false, false)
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

func _draw_minimap(u: float) -> void:
	var safe: Vector4 = UiKit.safe_margins(size)
	var side := (24.0 if tall() else 30.0) * u
	var origin := Vector2(safe.x + 2 * u, safe.y + (14 if tall() else 3) * u)
	var scale := side / 76.0
	var to_map := func(x: float, z: float) -> Vector2: return origin + Vector2(x + 38.0, z + 38.0) * scale
	draw_rect(Rect2(origin, Vector2(side, side)), Color(0.05, 0.05, 0.08, 0.55))
	for a in Map.AREAS:
		var p0: Vector2 = to_map.call(a[0], a[2])
		var p1: Vector2 = to_map.call(a[1], a[3])
		draw_rect(Rect2(p0, p1 - p0), Color(0.62, 0.62, 0.68, 0.55))
	for t in Map.TERRACES:
		var p0: Vector2 = to_map.call(t[0], t[2])
		draw_rect(Rect2(p0, to_map.call(t[1], t[3]) - p0), Color(0.93, 0.9, 0.8, 0.28))
	for house in Map.HOUSES:
		var r: Array = house[2]
		var p0: Vector2 = to_map.call(r[0], r[2])
		var box := Rect2(p0, to_map.call(r[1], r[3]) - p0)
		draw_rect(box, Color(Map.HOUSE_TONE[house[0]], 0.55))
		draw_rect(box, Color(PALE, 0.7), false, 0.2 * u)
	for letter in Map.SITES:
		var r: Rect2 = Map.SITES[letter]
		draw_rect(Rect2(to_map.call(r.position.x, r.position.y), r.size * scale), Color(Map.SITE_TONE[letter], 0.45))
		words(letter, to_map.call(r.get_center().x, r.get_center().y), 3.4 * u, PALE, true, false)
	var seen_foes := []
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

func _draw_feed(u: float) -> void:
	var safe: Vector4 = UiKit.safe_margins(size)
	var y := safe.y + (30 if tall() else 16) * u
	for f in duel.feed:
		var killer: int = f[0]
		var text := "%s ▸ %s" % [duel.info[killer].name if killer >= 0 else "☠", duel.info[f[1]].name]
		if f[2]:
			text += " ◎"
		var tone := BLUE if killer >= 0 and duel.info[killer].team == duel.my_team else RED
		var x := size.x - safe.z - 18 * u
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
		var names := {"q": "Q", "e": "E", "x": "X"}
		var n := -1
		for slot in ["q", "e", "x"]:
			_draw_skill(slot, names[slot], keys_at + Vector2(n * 13 * u, 0), 5.2 * u, me, data, u)
			n += 1

func _draw_skill(slot: String, label: String, at: Vector2, r: float, me, data: Dictionary, u: float) -> void:
	var skill: String = Rules2.AGENTS[me.skin][slot]
	var ready: bool = data[slot] > 0 if slot != "x" else data.ult >= Rules2.ULT_COST
	draw_circle(at, r, Color(SKILL_TONE, 0.85) if ready else INK)
	draw_arc(at, r, 0, TAU, 36, Color(PALE, 0.6), 0.35 * u, true)
	var ink := Color("17120a") if ready else Color(PALE, 0.7)
	var name: String = tr(Rules2.SKILLS[skill][0])
	var lines: PackedStringArray = [name]
	if UiKit.key_font().get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(int(r * 0.30), 8)).x > r * 1.7 and name.contains(" "):
		lines = [name.get_slice(" ", 0), name.get_slice(" ", 1)]
	for k in lines.size():
		var word := lines[k] if lines[k].length() < 11 else lines[k].substr(0, 9) + "."
		words(word, at + Vector2(0, 0.3 * u + (k - (lines.size() - 1) * 0.5) * r * 0.34), r * 0.30, ink, false, false)
	words(label, at + Vector2(0, -r * 0.55), r * 0.34, ink, true, false)
	if slot == "x":
		for k in Rules2.ULT_COST:
			var a := -PI * 0.5 + TAU * (k + 0.5) / Rules2.ULT_COST
			draw_circle(at + Vector2(cos(a), sin(a)) * (r + 1.1 * u), 0.55 * u, SKILL_TONE if k < data.ult else Color(PALE, 0.25))
	else:
		draw_circle(at + Vector2(0, r * 0.62), 0.55 * u, ink if data[slot] > 0 else Color(RED, 0.8))

func _draw_keys(me, u: float) -> void:
	var data: Dictionary = duel.info[duel.my_id]
	var held := _roles.values()
	var base := _stick_at if held.has("stick") else stick
	draw_arc(base, stick_r, 0, TAU, 40, Color(PALE, 0.35), 0.5 * u, true)
	var move: Vector2 = me.wish.move
	draw_circle(base + Vector2(move.x, -move.y) * stick_r * 0.8, 5.6 * u, Color(SUN if me.wish.run else PALE, 0.55 if held.has("stick") else 0.28))
	var names := {"fire": "TIRO", "fire2": "TIRO", "aim": "MIRA", "jump": "SALTO", "duck": "BAIXAR", "reload": "CARREGAR", "pause": "II", "turn": "⟳", "board": "≡"}
	for name in keys:
		var at: Vector2 = keys[name][0]
		var r: float = keys[name][1]
		if name in ["q", "e", "x"]:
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
		var text: String = tr(use_word()) if name == "use" else (tr(names[name]) if names[name].length() > 2 else names[name])
		words(text, at, r * (0.34 if text.length() > 6 else (0.44 if text.length() > 4 else (0.55 if text.length() > 2 else 0.8))), ink, false, false)
	if duel.phase == "conta":
		var buy_at := Vector2(size.x * 0.5, size.y - 22 * u)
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
		var skill: Array = Rules2.SKILLS[agent[slot]]
		about.add_child(_line("%s %s — %s" % ["★" if slot == "x" else "•", tr(skill[0]), tr(skill[1])], 2.5 * unit, SKILL_TONE if slot == "x" else PALE))
	_menu.add_child(about)
	var row := _row()
	for k in 3:
		row.add_child(_plate(tr(LEVELS[k]), k == duel.level, func():
			duel.level = k
			open_menu()))
	_menu.add_child(row)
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

func open_buy() -> void:
	close_buy()
	if duel.phase != "conta":
		return
	var data: Dictionary = duel.info[duel.my_id]
	_roles.clear()
	duel.me.wish.clear()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_shop = _sheet(0.55)
	_shop.add_child(_line(tr("COMPRA · $ %d") % data.credits, 5.2 * unit, Color("8dff9a"), true))
	var row := _row()
	for w in Rules2.WEAPONS:
		var mine: bool = data.weapon == w.id
		var can: bool = data.credits + data.spent_weapon >= w.price
		var b := _plate("%s\n$ %d" % [tr(w.name), w.price], mine, func():
			duel.buy(duel.my_id, w.id)
			open_buy(), 3.0 * unit)
		b.disabled = not can and not mine
		b.custom_minimum_size = Vector2(0, 12 * unit)
		row.add_child(b)
	_shop.add_child(row)
	var shields := _row()
	for k in Rules2.SHIELDS.size():
		var s: Dictionary = Rules2.SHIELDS[k]
		var mine: bool = data.shield == k
		var b := _plate("%s\n$ %d" % [tr(s.name), s.price], mine, func():
			duel.buy_shield(duel.my_id, k)
			open_buy(), 3.0 * unit)
		b.disabled = not mine and data.credits + data.spent_shield < s.price
		b.custom_minimum_size = Vector2(0, 11 * unit)
		shields.add_child(b)
	_shop.add_child(shields)
	var agent: Dictionary = Rules2.AGENTS[duel.me.skin]
	for slot in ["q", "e", "x"]:
		var skill: Array = Rules2.SKILLS[agent[slot]]
		_shop.add_child(_line("%s %s — %s" % ["★" if slot == "x" else "•", tr(skill[0]), tr(skill[1])], 2.3 * unit, SKILL_TONE if slot == "x" else Color(PALE, 0.85)))
	_shop.add_child(_plate(tr("PRONTO"), true, func(): close_buy(), 4.6 * unit))

func close_buy() -> void:
	_drop(_shop)
	_shop = null
	if duel != null and duel.phase in ["joga", "conta"] and not duel.paused:
		duel._mouse()

func show_result() -> void:
	_drop(_pause)
	close_buy()
	board = false
	_pause = _sheet(0.7)
	var mine: int = duel.score[duel.my_team]
	var theirs: int = duel.score[1 - duel.my_team]
	_pause.add_child(_line(tr("VITÓRIA") if mine > theirs else tr("DERROTA"), 13 * unit, BLUE if mine > theirs else RED, true))
	_pause.add_child(_line("%d — %d" % [mine, theirs], 8 * unit, PALE, true))
	var d: Dictionary = duel.info[duel.my_id]
	var g = duel.me.gun
	_pause.add_child(_line(tr("Abates %d · baixas %d · na cabeça %d") % [d.kills, d.deaths, g.heads], 3.6 * unit, PALE))
	var last := _row()
	last.add_child(_plate(tr("MENU"), false, func():
		_drop(_pause)
		_pause = null
		duel.back_to_menu()))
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

