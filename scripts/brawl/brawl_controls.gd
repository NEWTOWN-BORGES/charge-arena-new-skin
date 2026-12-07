extends CanvasLayer
## Os controlos do MATA-MATA, ao estilo do Brawl Stars (telemóvel deitado, vista de cima):
## - o joystick da esquerda anda (aparece onde se toca, na metade esquerda);
## - o joystick da direita aponta (a linha no chão mostra para onde) e, ao largar, dispara; um toque
##   rápido dispara ao inimigo mais perto;
## - as duas abilidades e a ultimate ao lado (tocar lança para onde se aponta);
## - em cima: SAIR, o tempo, os teus abates e o teu lugar, o top 3 e a LOJA com as moedas;
## - os abates (quem destruiu quem) e os avisos.
## Desenhado em unidades do ecrã com `k` = altura/720 (o ecrã deitado tem 720 a 1280 de altura).

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")

const STICK := 95.0                 # raio dos joysticks (em unidades de 720)
const TAP := 0.22                   # um toque mais curto do que isto no da direita: tiro automático
const AUTO_RANGE := 24.0            # o tiro automático procura inimigos até aqui (m)

signal exit_requested

var game
var player
var panel: Control
var _k := 1.0
# O joystick da esquerda (andar).
var _move_id := -1
var _move_home := Vector2.ZERO
var _move_vec := Vector2.ZERO
# O joystick da direita (apontar e disparar).
var _aim_id := -1
var _aim_start := 0.0
var _aim_vec := Vector2.ZERO
var aim_world := Vector3.ZERO       # a última direção apontada (no chão)
# O tiro ao largar: o gatilho fica premido até a arma disparar (o braço do BIT, por exemplo, ainda
# pode estar a virar canhão), no máximo SHOT_WAIT segundos.
const SHOT_WAIT := 1.0
var _shot_pending := false
var _shot_from := 0
var _shot_wait := 0.0
var _clock := 0.0
var _feed: Array = []               # [texto, tempo]
var _toast := ""
var _toast_t := 0.0
var _line: MeshInstance3D           # a linha da mira no chão
var _hits: Array = []
var _icons: Dictionary = {}         # id -> Texture2D (carregados fora do desenho: a meio dele saem em branco)
# O entalhe da câmara (no Redmi 15C, uma gota num dos lados com o telemóvel deitado): as margens
# seguras (esquerda, cima, direita, baixo) afastam dele os botões, os joysticks e os textos.
var _safe := Vector4.ZERO

func setup(p_game, p_player) -> void:
	game = p_game
	player = p_player

func _ready() -> void:
	layer = 5
	name = "ControlosMataMata"
	panel = Control.new()
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.draw.connect(_draw)
	add_child(panel)
	# A linha da mira no chão (uma fita fina, por cima do chão).
	_line = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.35, 1.0)
	quad.orientation = PlaneMesh.FACE_Y
	_line.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1, 1, 1, 0.55)
	mat.no_depth_test = true
	_line.material_override = mat
	_line.visible = false
	game.add_child(_line)
	if player != null:
		aim_world = Vector3(-sin(float(player.yaw)), 0, -cos(float(player.yaw)))

# ---------------------------------------------------------------- toques

func _home_aim(s: Vector2) -> Vector2:
	return Vector2(s.x - _safe.z - 190.0 * _k, s.y - _safe.w - 170.0 * _k)

func _buttons(s: Vector2) -> Array:
	# [centro, raio, id]: as duas abilidades e a ultimate à volta do joystick da direita.
	var c: Vector2 = _home_aim(s)
	return [[c + Vector2(-215, 40) * _k, 52.0 * _k, 0], [c + Vector2(-175, -120) * _k, 52.0 * _k, 1], [c + Vector2(-30, -205) * _k, 62.0 * _k, 2]]

func _input(event: InputEvent) -> void:
	if player == null or not is_instance_valid(player):
		return
	var s: Vector2 = panel.size
	var index := -1
	var pos := Vector2.ZERO
	var pressed := false
	var drag := false
	if event is InputEventScreenTouch:
		index = event.index
		pos = event.position
		pressed = event.pressed
	elif event is InputEventScreenDrag:
		index = event.index
		pos = event.position
		drag = true
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		index = 0
		pos = event.position
		pressed = event.pressed
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		index = 0
		pos = event.position
		drag = true
	else:
		return
	if drag:
		if index == _move_id:
			_move_vec = ((pos - _move_home) / (STICK * _k)).limit_length(1.0)
		elif index == _aim_id:
			_aim_vec = ((pos - _home_aim(s)) / (STICK * _k)).limit_length(1.0)
		return
	if pressed:
		# As teclas de cima (SAIR e LOJA) e as abilidades primeiro.
		for h in _hits:
			if (h.rect as Rect2).has_point(pos):
				_press(String(h.id))
				get_viewport().set_input_as_handled()
				return
		for b in _buttons(s):
			if pos.distance_to(b[0]) <= float(b[1]) * 1.15:
				_cast(int(b[2]))
				get_viewport().set_input_as_handled()
				return
		if pos.distance_to(_home_aim(s)) <= STICK * _k * 1.5 and _aim_id < 0:
			_aim_id = index
			_aim_start = _clock
			_aim_vec = Vector2.ZERO
		elif pos.x < s.x * 0.45 and _move_id < 0:
			_move_id = index
			# Um toque junto ao entalhe põe o joystick logo ao lado dele, todo à vista.
			_move_home = Vector2(maxf(pos.x, _safe.x + STICK * 0.6 * _k), pos.y)
			_move_vec = Vector2.ZERO
		get_viewport().set_input_as_handled()
	else:
		if index == _move_id:
			_move_id = -1
			_move_vec = Vector2.ZERO
		elif index == _aim_id:
			_aim_id = -1
			if _clock - _aim_start < TAP or _aim_vec.length() < 0.25:
				_auto_aim()
			else:
				aim_world = Vector3(_aim_vec.x, 0, _aim_vec.y).normalized()
			_shoot()
			_aim_vec = Vector2.ZERO

## Larga o joystick da direita: um ataque para onde se apontou.
func _shoot() -> void:
	_shot_pending = true
	_shot_from = int(player.weapon.shots) if player.weapon != null else 0
	_shot_wait = SHOT_WAIT

func _press(id: String) -> void:
	match id:
		"exit":
			exit_requested.emit()
		"shop":
			if game.shop != null:
				game.shop.open(false)

## Um toque rápido no da direita: vira-se para o inimigo (ou monstro) mais perto e dispara.
func _auto_aim() -> void:
	var best = null
	var best_d := AUTO_RANGE
	for r in game.combat.robots:
		if not is_instance_valid(r) or r == player or not bool(r.alive) or int(r.team) == int(player.team) or game.hidden_from(player, r):
			continue
		var d: float = r.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = r
	if best == null:
		# Sem inimigos perto: o monstro mais perto.
		for m in game.monsters:
			if not is_instance_valid(m) or not bool(m.alive):
				continue
			var dm: float = m.global_position.distance_to(player.global_position)
			if dm < best_d:
				best_d = dm
				best = m
	if best != null:
		var to: Vector3 = best.global_position - player.global_position
		to.y = 0.0
		if to.length() > 0.1:
			aim_world = to.normalized()

func _cast(slot: int) -> void:
	var kit = player.kit
	if kit == null or not bool(player.alive):
		return
	var id: String = String(kit.ultimate) if slot == 2 else String(kit.slots[slot])
	if id == "" or (slot == 2 and not kit.ult_ready()) or (slot < 2 and not kit.ready(slot)):
		return
	_face(aim_world)
	player.intent.cast(slot, game.abilities.aim_target(player, id))

# ---------------------------------------------------------------- todos os frames

func _face(dir: Vector3) -> void:
	if dir.length() > 0.01:
		player.yaw = atan2(-dir.x, -dir.z)
		player.pitch = 0.0

func _process(dt: float) -> void:
	_clock += dt
	_toast_t = maxf(_toast_t - dt, 0.0)
	for f in _feed:
		f[1] -= dt
	_feed = _feed.filter(func(f): return float(f[1]) > 0.0)
	if player == null or not is_instance_valid(player):
		return
	_k = panel.size.y / 720.0
	_safe = UiKit.safe_margins(panel.size)
	_load_icons()
	var intent = player.intent
	var world_move := Vector3(_move_vec.x, 0, _move_vec.y)
	var aiming: bool = _aim_id >= 0 and _aim_vec.length() > 0.25
	if aiming:
		aim_world = Vector3(_aim_vec.x, 0, _aim_vec.y).normalized()
		_face(aim_world)
	elif _shot_pending:
		_face(aim_world)
	elif world_move.length() > 0.2:
		_face(world_move.normalized())
		aim_world = world_move.normalized()
	var local: Vector3 = Basis(Vector3.UP, -float(player.yaw)) * world_move
	intent.move = Vector2(local.x, -local.z).limit_length(1.0)
	intent.sprint = world_move.length() > 0.85 and not aiming
	if _shot_pending:
		_shot_wait -= dt
		var fired: bool = player.weapon != null and int(player.weapon.shots) > _shot_from
		if fired or _shot_wait <= 0.0 or not bool(player.alive):
			_shot_pending = false
	intent.fire_held = _shot_pending and bool(player.alive)
	player.raise_arm = aiming
	if game.top_cam != null:
		game.top_cam.aim = aim_world if aiming else Vector3.ZERO
	# A linha da mira no chão, enquanto se aponta.
	_line.visible = aiming and bool(player.alive)
	if _line.visible:
		var reach := 14.0
		var from: Vector3 = player.global_position + Vector3(0, 0.08, 0)
		_line.global_position = from + aim_world * reach * 0.5
		_line.global_basis = Basis(Vector3.UP, atan2(-aim_world.x, -aim_world.z)) * Basis.from_scale(Vector3(1, 1, reach))
	panel.queue_redraw()

## Os ícones das abilidades e da ultimate que tens agora (a loja pode trocá-los).
func _load_icons() -> void:
	var kit = player.kit
	if kit == null:
		return
	for id in [String(kit.slots[0]) if kit.slots.size() > 0 else "", String(kit.slots[1]) if kit.slots.size() > 1 else "", String(kit.ultimate)]:
		if id != "" and not _icons.has(id):
			var path: String = SiegePowers.icon_path(id)
			_icons[id] = load(path) if ResourceLoader.exists(path) else null

# ---------------------------------------------------------------- avisos

func kill_feed(killer, victim) -> void:
	var who: String = _name_of(killer) if killer != null and is_instance_valid(killer) else "O FERRO-VELHO"
	_feed.push_front(["%s  ✕  %s" % [who, _name_of(victim)], 4.0])
	_feed = _feed.slice(0, 4)

func toast(text: String) -> void:
	_toast = text
	_toast_t = 2.6

func _name_of(r) -> String:
	if r == player:
		return "TU"
	if r != null and r.get("display_name") != null:
		return String(r.display_name)
	return String(Skins.CATALOG[int(r.skin)].name) if int(r.skin) >= 0 and int(r.skin) < Skins.CATALOG.size() else "?"

# ---------------------------------------------------------------- desenho

func _draw() -> void:
	var s: Vector2 = panel.size
	_k = s.y / 720.0
	_safe = UiKit.safe_margins(s)
	_hits.clear()
	var font: Font = UiKit.strong_font()
	var title: Font = UiKit.title_font()
	# Em cima: SAIR, o tempo, os abates e o lugar, a LOJA com as moedas.
	var exit_r := Rect2(Vector2(16 * _k + _safe.x, 14 * _k + _safe.y), Vector2(96, 44) * _k)
	UiKit.flat(Color(0.05, 0.06, 0.11, 0.8), Color(1, 1, 1, 0.3), int(14 * _k)).draw(panel.get_canvas_item(), exit_r)
	_center(exit_r.get_center() + Vector2(0, 6 * _k), "SAIR", int(17 * _k), Color.WHITE, title)
	_hits.append({"rect": exit_r, "id": "exit"})
	var t: int = int(ceil(float(game.time_left)))
	# O tempo, os abates e o lugar numa placa escura (o chão do ferro-velho é claro).
	UiKit.flat(Color(0.05, 0.06, 0.11, 0.72), Color.TRANSPARENT, int(16 * _k)).draw(panel.get_canvas_item(), Rect2(Vector2(s.x * 0.5 - 130 * _k, 12 * _k + _safe.y), Vector2(260, 76) * _k))
	_center(Vector2(s.x * 0.5, 50 * _k + _safe.y), "%d:%02d" % [t / 60, t % 60], int(34 * _k), Color.WHITE, title)
	var order: Array = game.ranking()
	var place: int = order.find(player) + 1
	_center(Vector2(s.x * 0.5, 78 * _k + _safe.y), "%d ABATES · %dº LUGAR" % [int(game.kills.get(player, 0)), place], int(15 * _k), UiKit.SUN, font)
	# Os prémios dos barões que tens agora, com o tempo que falta.
	if player.kit != null:
		var parts: Array = []
		for id in [["titan", "TITÃ +DANO"], ["dragon", "DRAGÃO COURAÇA"], ["herald", "ARAUTO +VELOCIDADE"]]:
			var left: float = float(player.kit.buff(String(id[0])))
			if left > 0.0:
				parts.append("%s %ds" % [id[1], int(ceil(left))])
		if not parts.is_empty():
			_center(Vector2(s.x * 0.5, 108 * _k + _safe.y), " · ".join(parts), int(14 * _k), Color("ffd27a"), font)
	var shop_r := Rect2(Vector2(s.x - _safe.z - 210 * _k, 14 * _k + _safe.y), Vector2(194, 44) * _k)
	UiKit.flat(Color(0.08, 0.07, 0.03, 0.85), UiKit.SUN, int(14 * _k)).draw(panel.get_canvas_item(), shop_r)
	_center(shop_r.get_center() + Vector2(0, 6 * _k), "LOJA · %d" % int(player.kit.coins if player.kit != null else 0), int(17 * _k), UiKit.SUN, title)
	_hits.append({"rect": shop_r, "id": "shop"})
	# O top 3 (por baixo da loja), numa placa escura.
	UiKit.flat(Color(0.05, 0.06, 0.11, 0.72), Color.TRANSPARENT, int(12 * _k)).draw(panel.get_canvas_item(), Rect2(Vector2(s.x - _safe.z - 250 * _k, 66 * _k + _safe.y), Vector2(234, 30 + 24 * mini(3, order.size())) * _k))
	for i in mini(3, order.size()):
		var r = order[i]
		var line := "%dº %s · %d" % [i + 1, _name_of(r), int(game.kills.get(r, 0))]
		var col: Color = UiKit.CYAN if r == player else Color(1, 1, 1, 0.85)
		_right(Vector2(s.x - _safe.z - 18 * _k, (88 + i * 24) * _k + _safe.y), line, int(15 * _k), col, font)
	# Os abates (à esquerda, por baixo do SAIR).
	for i in _feed.size():
		var a: float = clampf(float(_feed[i][1]), 0.0, 1.0)
		var w: float = font.get_string_size(String(_feed[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * _k)).x
		UiKit.flat(Color(0.05, 0.06, 0.11, 0.72 * a), Color.TRANSPARENT, int(8 * _k)).draw(panel.get_canvas_item(), Rect2(Vector2(12 * _k + _safe.x, (74 + i * 24) * _k + _safe.y), Vector2(w + 12 * _k, 22 * _k)))
		panel.draw_string(font, Vector2(18, 91 + i * 24) * _k + Vector2(_safe.x, _safe.y), String(_feed[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * _k), Color(1, 1, 1, a))
	if _toast_t > 0.0:
		_center(Vector2(s.x * 0.5, 150 * _k + _safe.y), _toast, int(20 * _k), Color(1, 1, 1, clampf(_toast_t / 0.4, 0.0, 1.0)), title)
	# Por cima de cada robô: a vida (tu a azul, os outros a vermelho) e o nome, como no Brawl Stars.
	_overheads(s, font)
	# A vida (por cima do joystick da esquerda) e a morte.
	if not bool(player.alive):
		_center(Vector2(s.x * 0.5, s.y * 0.45), "DESTRUÍDO · A RENASCER…", int(28 * _k), Color.WHITE, title)
	var hb := Rect2(Vector2(24 * _k + _safe.x, s.y - _safe.w - 48 * _k), Vector2(260, 16) * _k)
	UiKit.flat(Color(0, 0, 0, 0.5), Color.TRANSPARENT, int(8 * _k)).draw(panel.get_canvas_item(), hb)
	var hp: float = clampf(float(player.health) / maxf(float(player.max_health()), 1.0), 0.0, 1.0)
	if hp > 0.0:
		UiKit.flat(Color("4ade80") if hp > 0.35 else Color("ff5a5a"), Color.TRANSPARENT, int(8 * _k)).draw(panel.get_canvas_item(), Rect2(hb.position, Vector2(hb.size.x * hp, hb.size.y)))
	# O joystick da esquerda (onde se tocou) e o da direita (sempre no sítio).
	if _move_id >= 0:
		_stick(_move_home, _move_vec, UiKit.CYAN)
	else:
		panel.draw_string(font, Vector2(40 * _k + _safe.x, s.y - _safe.w - 70 * _k), "ANDAR", HORIZONTAL_ALIGNMENT_LEFT, -1, int(14 * _k), Color(1, 1, 1, 0.45))
	_stick(_home_aim(s), _aim_vec, UiKit.SUN)
	# As abilidades e a ultimate.
	var kit = player.kit
	for b in _buttons(s):
		var c: Vector2 = b[0]
		var rad: float = b[1]
		var slot: int = b[2]
		var id: String = (String(kit.ultimate) if slot == 2 else String(kit.slots[slot])) if kit != null else ""
		var ready: bool = kit != null and (kit.ult_ready() if slot == 2 else kit.ready(slot))
		panel.draw_circle(c, rad, Color(0.05, 0.06, 0.11, 0.75))
		var icon: Texture2D = _icons.get(id)
		if icon != null:
			panel.draw_texture_rect(icon, Rect2(c - Vector2(rad, rad) * 0.72, Vector2(rad, rad) * 1.44), false, Color(1, 1, 1, 1.0 if ready else 0.4))
		var fill: float = 1.0
		if kit != null:
			fill = clampf(float(kit.ult_charge) / SiegePowers.ULTIMATE_FULL, 0.0, 1.0) if slot == 2 else (1.0 if ready else clampf(float(kit.cooldown_progress(slot)), 0.0, 1.0))
		panel.draw_arc(c, rad, -PI * 0.5, -PI * 0.5 + TAU * fill, 40, UiKit.SUN if slot == 2 else UiKit.CYAN, 4.0 * _k, true)

func _overheads(s: Vector2, font: Font) -> void:
	var cam: Camera3D = game.top_cam
	if cam == null:
		return
	for r in game.robots:
		if not is_instance_valid(r) or not bool(r.alive) or not r.visible:
			continue
		var head: Vector3 = r.global_position + Vector3(0, 2.4, 0)
		if cam.is_position_behind(head):
			continue
		var p: Vector2 = cam.unproject_position(head)
		if p.x < -60.0 or p.y < -40.0 or p.x > s.x + 60.0 or p.y > s.y + 40.0:
			continue
		var mine: bool = r == player
		var bw: float = 74.0 * _k
		var bar := Rect2(p - Vector2(bw * 0.5, 0), Vector2(bw, 10.0 * _k))
		panel.draw_rect(bar.grow(2.0 * _k), Color(0, 0, 0, 0.6))
		var hp: float = clampf(float(r.health) / maxf(float(r.max_health()), 1.0), 0.0, 1.0)
		panel.draw_rect(Rect2(bar.position, Vector2(bw * hp, bar.size.y)), UiKit.CYAN if mine else Color("ff4d5e"))
		var label: String = "TU" if mine else _name_of(r)
		_center(p + Vector2(1.5, -4.5) * _k, label, int(13 * _k), Color(0, 0, 0, 0.75), font)
		_center(p + Vector2(0, -6.0) * _k, label, int(13 * _k), Color.WHITE, font)
	# Os monstros: a vida a laranja (os barões com o nome por cima).
	for m in game.monsters:
		if not is_instance_valid(m) or not bool(m.alive) or not m.visible:
			continue
		var top: Vector3 = m.global_position + Vector3(0, float(m.info.height) * float(m.size_k) + 0.5, 0)
		if cam.is_position_behind(top):
			continue
		var q: Vector2 = cam.unproject_position(top)
		if q.x < -80.0 or q.y < -40.0 or q.x > s.x + 80.0 or q.y > s.y + 40.0:
			continue
		var w: float = (150.0 if m.boss else 56.0) * _k
		var rect := Rect2(q - Vector2(w * 0.5, 0), Vector2(w, (11.0 if m.boss else 8.0) * _k))
		panel.draw_rect(rect.grow(2.0 * _k), Color(0, 0, 0, 0.6))
		var frac: float = clampf(float(m.health) / maxf(float(m.hp_max), 1.0), 0.0, 1.0)
		panel.draw_rect(Rect2(rect.position, Vector2(w * frac, rect.size.y)), Color("ffb020"))
		if m.boss:
			_center(q + Vector2(1.5, -5.5) * _k, m.display_name, int(14 * _k), Color(0, 0, 0, 0.75), font)
			_center(q + Vector2(0, -7.0) * _k, m.display_name, int(14 * _k), Color("ffd27a"), font)

func _stick(c: Vector2, v: Vector2, color: Color) -> void:
	var r: float = STICK * _k
	panel.draw_circle(c, r, Color(0.05, 0.06, 0.11, 0.35))
	panel.draw_arc(c, r, 0.0, TAU, 48, Color(color, 0.6), 3.0 * _k, true)
	panel.draw_circle(c + v * r, r * 0.42, Color(color, 0.85))

func _center(at: Vector2, text: String, size: int, color: Color, font: Font) -> void:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	panel.draw_string(font, Vector2(at.x - w * 0.5, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _right(at: Vector2, text: String, size: int, color: Color, font: Font) -> void:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	panel.draw_string(font, Vector2(at.x - w, at.y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
