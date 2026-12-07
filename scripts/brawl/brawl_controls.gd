extends CanvasLayer
## Os controlos do MATA-MATA, ao estilo do Brawl Stars (telemóvel deitado, vista de cima):
## - o joystick da esquerda anda (aparece onde se toca, na metade esquerda);
## - o botão de ataque (o joystick da direita), à Wild Rift: segurar sem arrastar prende o alvo (o robô
##   inimigo mais perto no ecrã; sem robôs, o bicho mais perto) e dispara sem parar enquanto seguras;
##   o alvo só se solta quando morre (ou quando o perdes de vista mais de LOCK_LOST s); um toque rápido
##   dá um tiro ao alvo; arrastar aponta à mão (a linha no chão) e dispara ao largar;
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
const HOLD := 0.12                  # segurar o ataque mais do que isto, sem arrastar: prende o alvo e dispara
const LOCK_LOST := 4.0              # o alvo preso fora de vista (fora do ecrã ou num arbusto) mais do que isto: solta-se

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
# A mira presa (à Wild Rift).
var lock = null                     # o alvo preso: um robô ou um bicho; só se solta quando morre
var holding := false                # o ataque está seguro (sem arrastar): dispara ao alvo preso
var _lock_unseen := 0.0
var _ring: MeshInstance3D           # o anel vermelho no chão, debaixo do alvo preso
# O MODO ESPECTADOR: ninguém joga (os 10 são bots). A câmara segue um robô de cada vez; em AUTO muda
# sozinha para onde há luta e, quando o seguido é destruído, passa para quem o destruiu. Em baixo,
# os 10 robôs: tocar num segue-o; ◀ e ▶ passam ao anterior e ao seguinte.
const AUTO_SWITCH := 9.0            # em AUTO, quanto tempo segue um robô antes de procurar outra luta
var spectator := false
var watch = null                    # o robô seguido
var auto := true
var _watch_t := 0.0
var _dead_t := 0.0
var _killers: Dictionary = {}       # vítima -> quem a destruiu (para seguir o assassino)
var _portraits: Dictionary = {}     # skin -> retrato (carregados fora do desenho)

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
	# O anel vermelho do alvo preso.
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.78
	torus.outer_radius = 0.95
	torus.rings = 24
	torus.ring_segments = 4
	_ring.mesh = torus
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color("ff3b3b")
	ring_mat.no_depth_test = true
	ring_mat.render_priority = 2
	_ring.material_override = ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false
	game.add_child(_ring)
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
	# A loja aberta fica com os toques (antes estes controlos ficavam com eles e os botões dela não
	# respondiam).
	if game.shop != null and game.shop.is_open:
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
	if spectator:
		# No MODO ESPECTADOR só há botões: SAIR, AUTO, ◀, ▶ e os 10 robôs.
		if pressed:
			for h in _hits:
				if (h.rect as Rect2).has_point(pos):
					_press(String(h.id))
					get_viewport().set_input_as_handled()
					return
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
			if _aim_vec.length() >= 0.25:
				# Arrastado: a mira à mão, um tiro para onde se apontou (o alvo preso fica).
				aim_world = Vector3(_aim_vec.x, 0, _aim_vec.y).normalized()
				_shoot()
			elif not holding:
				# Um toque rápido: um tiro ao alvo preso (sem alvo, prende o mais perto à vista).
				_auto_aim()
				_shoot()
			# Seguro: já disparou enquanto se segurava; largar só para.
			holding = false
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
		"auto":
			auto = not auto
			_watch_t = 0.0
		"prev", "next":
			_cycle(-1 if id == "prev" else 1)
		_:
			if id.begins_with("watch:"):
				var i: int = int(id.substr(6))
				if i >= 0 and i < game.robots.size():
					_follow(game.robots[i])
					auto = false

## Um toque rápido no da direita: vira-se para o alvo preso, ou prende o mais perto à vista, e dispara.
func _auto_aim() -> void:
	if not _lock_alive():
		lock = _pick_target()
		_lock_unseen = 0.0
	if _lock_visible():
		_aim_at_lock()

## O alvo preso ainda conta (vivo)?
func _lock_alive() -> bool:
	return lock != null and is_instance_valid(lock) and bool(lock.alive)

## O alvo preso à vista para lhe atirar: no ecrã e fora dos arbustos.
func _lock_visible() -> bool:
	return _lock_alive() and game.on_screen(lock.global_position + Vector3(0, 0.8, 0)) and not game.hidden_from(player, lock)

func _aim_at_lock() -> void:
	var to: Vector3 = lock.global_position - player.global_position
	to.y = 0.0
	if to.length() > 0.1:
		aim_world = to.normalized()

## O alvo a prender: o robô inimigo mais perto no teu ecrã (fora dos arbustos); sem nenhum, o bicho
## mais perto no ecrã.
func _pick_target():
	var best = null
	var best_d := INF
	for r in game.combat.robots:
		if not is_instance_valid(r) or r == player or not bool(r.alive) or int(r.team) == int(player.team) or game.hidden_from(player, r):
			continue
		if not game.on_screen(r.global_position + Vector3(0, 0.8, 0)):
			continue
		var d: float = r.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = r
	if best != null:
		return best
	for m in game.monsters:
		if not is_instance_valid(m) or not bool(m.alive) or game.hidden_from(player, m):
			continue
		if not game.on_screen(m.global_position + Vector3(0, 0.6, 0)):
			continue
		var dm: float = m.global_position.distance_to(player.global_position)
		if dm < best_d:
			best_d = dm
			best = m
	return best

func _cast(slot: int) -> void:
	var kit = player.kit
	if kit == null or not bool(player.alive):
		return
	var id: String = String(kit.ultimate) if slot == 2 else String(kit.slots[slot])
	if id == "" or (slot == 2 and not kit.ult_ready()) or (slot < 2 and not kit.ready(slot)):
		return
	# À Wild Rift: com um alvo preso à vista, a abilidade vai para ele.
	if _lock_visible():
		_aim_at_lock()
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
	if spectator:
		_spectate(dt)
		panel.queue_redraw()
		return
	var intent = player.intent
	if game.shop != null and game.shop.is_open:
		# A loja aberta: os joysticks largam-se e o robô para.
		_move_id = -1
		_aim_id = -1
		_move_vec = Vector2.ZERO
		_aim_vec = Vector2.ZERO
		holding = false
		intent.move = Vector2.ZERO
		intent.fire_held = false
		_line.visible = false
		_ring.visible = false
		panel.queue_redraw()
		return
	var world_move := Vector3(_move_vec.x, 0, _move_vec.y)
	var aiming: bool = _aim_id >= 0 and _aim_vec.length() > 0.25
	# A mira presa: segurar sem arrastar prende o alvo e dispara sem parar.
	if not bool(player.alive):
		lock = null
	elif _lock_alive():
		_lock_unseen = 0.0 if _lock_visible() else _lock_unseen + dt
		if _lock_unseen > LOCK_LOST:
			lock = null
	else:
		lock = null
	holding = _aim_id >= 0 and not aiming and _clock - _aim_start >= HOLD and bool(player.alive)
	if holding and lock == null:
		lock = _pick_target()
		_lock_unseen = 0.0
	var firing_lock: bool = holding and _lock_visible()
	if firing_lock:
		_aim_at_lock()
		_face(aim_world)
	elif aiming:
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
	intent.fire_held = (_shot_pending or firing_lock) and bool(player.alive)
	player.raise_arm = aiming
	if game.top_cam != null:
		game.top_cam.aim = aim_world if aiming else Vector3.ZERO
	# O anel vermelho debaixo do alvo preso (só quando está à vista: não denuncia quem se esconde).
	_ring.visible = _lock_visible()
	if _ring.visible:
		var rad: float = 0.75
		if lock.get("info") != null:
			rad = float(lock.info.radius) * float(lock.size_k) + 0.35
		_ring.global_position = lock.global_position + Vector3(0, 0.06, 0)
		_ring.scale = Vector3(rad, 1.0, rad)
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
	if killer != null and is_instance_valid(killer):
		_killers[victim] = killer
	var who: String = _name_of(killer) if killer != null and is_instance_valid(killer) else "O FERRO-VELHO"
	_feed.push_front(["%s  ✕  %s" % [who, _name_of(victim)], 4.0])
	_feed = _feed.slice(0, 4)

func toast(text: String) -> void:
	_toast = text
	_toast_t = 2.6

func _name_of(r) -> String:
	if r == player and not spectator:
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
	if spectator:
		_draw_spectator(s, font, title)
		return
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
		var mine: bool = (r == watch) if spectator else (r == player)
		var bw: float = 74.0 * _k
		var bar := Rect2(p - Vector2(bw * 0.5, 0), Vector2(bw, 10.0 * _k))
		panel.draw_rect(bar.grow(2.0 * _k), Color(0, 0, 0, 0.6))
		if r == lock:
			panel.draw_rect(bar.grow(3.5 * _k), Color("ff3b3b"), false, 2.5 * _k)
		var hp: float = clampf(float(r.health) / maxf(float(r.max_health()), 1.0), 0.0, 1.0)
		panel.draw_rect(Rect2(bar.position, Vector2(bw * hp, bar.size.y)), UiKit.CYAN if mine else Color("ff4d5e"))
		var label: String = "TU" if mine and not spectator else _name_of(r)
		_center(p + Vector2(1.5, -4.5) * _k, label, int(13 * _k), Color(0, 0, 0, 0.75), font)
		_center(p + Vector2(0, -6.0) * _k, label, int(13 * _k), Color.WHITE, font)
	# Os PONTOS DE VIDA prontos: um "+" verde por cima de cada caixa (vê-se mesmo entre os arbustos).
	if game.get("heal_spots") != null:
		for spot in game.heal_spots.spots:
			if not bool(spot.ready):
				continue
			var top3: Vector3 = (spot.pos as Vector3) + Vector3(0, 2.3, 0)
			if cam.is_position_behind(top3):
				continue
			var hp_at: Vector2 = cam.unproject_position(top3)
			if hp_at.x < -30.0 or hp_at.y < -30.0 or hp_at.x > s.x + 30.0 or hp_at.y > s.y + 30.0:
				continue
			panel.draw_circle(hp_at, 15.0 * _k, Color(0, 0, 0, 0.55))
			panel.draw_circle(hp_at, 12.0 * _k, Color("22c55e"))
			panel.draw_rect(Rect2(hp_at - Vector2(7, 2.2) * _k, Vector2(14, 4.4) * _k), Color.WHITE)
			panel.draw_rect(Rect2(hp_at - Vector2(2.2, 7) * _k, Vector2(4.4, 14) * _k), Color.WHITE)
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
		if m == lock:
			panel.draw_rect(rect.grow(3.5 * _k), Color("ff3b3b"), false, 2.5 * _k)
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

# ---------------------------------------------------------------- MODO ESPECTADOR

func _spectate(dt: float) -> void:
	_line.visible = false
	_ring.visible = false
	for r in game.robots:
		if is_instance_valid(r) and not _portraits.has(int(r.skin)):
			var path := "res://art/robots/portraits/cast_%d.png" % int(r.skin)
			_portraits[int(r.skin)] = load(path) if ResourceLoader.exists(path) else null
	if watch == null or not is_instance_valid(watch):
		_follow(_best_to_watch())
		if watch == null:
			return
	_watch_t += dt
	if not bool(watch.alive):
		_dead_t += dt
		if _dead_t > 1.4:
			# O seguido foi destruído: passa para quem o destruiu (ou, em AUTO, para outra luta).
			var k = _killers.get(watch)
			if k != null and is_instance_valid(k) and bool(k.alive) and game.robots.has(k):
				_follow(k)
			elif auto:
				_follow(_best_to_watch())
	else:
		_dead_t = 0.0
		if auto and _watch_t > AUTO_SWITCH:
			var best = _best_to_watch()
			if best != null and best != watch:
				_follow(best)
			else:
				_watch_t = 0.0
	if game.top_cam != null:
		game.top_cam.target = watch
		game.top_cam.aim = Vector3.ZERO

func _follow(r) -> void:
	if r == null:
		return
	watch = r
	_watch_t = 0.0
	_dead_t = 0.0

## Onde há luta: o robô vivo com mais robôs perto (até 14 m); a seguir, o que tem mais abates.
func _best_to_watch():
	var best = null
	var best_s := -1.0
	for r in game.robots:
		if not is_instance_valid(r) or not bool(r.alive):
			continue
		var near := 0
		for o in game.robots:
			if o != r and is_instance_valid(o) and bool(o.alive) and o.global_position.distance_to(r.global_position) < 14.0:
				near += 1
		var score: float = near * 3.0 + float(game.kills.get(r, 0)) + randf() * 0.5
		if score > best_s:
			best_s = score
			best = r
	return best

## ◀ e ▶: o robô vivo anterior ou seguinte.
func _cycle(step: int) -> void:
	var list: Array = game.robots
	if list.is_empty():
		return
	var i: int = maxi(list.find(watch), 0)
	for n in list.size():
		i = posmod(i + step, list.size())
		if is_instance_valid(list[i]) and bool(list[i].alive):
			_follow(list[i])
			auto = false
			return

## A maior letra (até `size`) com que `text` cabe em `width`.
func _fit(font: Font, text: String, size: int, width: float) -> int:
	var fs: int = size
	while fs > 8 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > width:
		fs -= 1
	return fs

## O ecrã do espectador: SAIR, o tempo, o top 3, os abates, quem se segue e os 10 robôs em baixo.
func _draw_spectator(s: Vector2, font: Font, title: Font) -> void:
	var ci: RID = panel.get_canvas_item()
	var exit_r := Rect2(Vector2(16 * _k + _safe.x, 14 * _k + _safe.y), Vector2(96, 44) * _k)
	UiKit.flat(Color(0.05, 0.06, 0.11, 0.8), Color(1, 1, 1, 0.3), int(14 * _k)).draw(ci, exit_r)
	_center(exit_r.get_center() + Vector2(0, 6 * _k), "SAIR", int(17 * _k), Color.WHITE, title)
	_hits.append({"rect": exit_r, "id": "exit"})
	var t: int = int(ceil(float(game.time_left)))
	UiKit.flat(Color(0.05, 0.06, 0.11, 0.72), Color.TRANSPARENT, int(16 * _k)).draw(ci, Rect2(Vector2(s.x * 0.5 - 130 * _k, 12 * _k + _safe.y), Vector2(260, 76) * _k))
	_center(Vector2(s.x * 0.5, 50 * _k + _safe.y), "%d:%02d" % [t / 60, t % 60], int(34 * _k), Color.WHITE, title)
	_center(Vector2(s.x * 0.5, 78 * _k + _safe.y), "MODO ESPECTADOR", int(15 * _k), Color("c084fc"), font)
	# O top 3, à direita.
	var order: Array = game.ranking()
	UiKit.flat(Color(0.05, 0.06, 0.11, 0.72), Color.TRANSPARENT, int(12 * _k)).draw(ci, Rect2(Vector2(s.x - _safe.z - 250 * _k, 14 * _k + _safe.y), Vector2(234, 30 + 24 * mini(3, order.size())) * _k))
	for i in mini(3, order.size()):
		var r = order[i]
		var line := "%dº %s · %d" % [i + 1, _name_of(r), int(game.kills.get(r, 0))]
		_right(Vector2(s.x - _safe.z - 18 * _k, (36 + i * 24) * _k + _safe.y), line, int(15 * _k), UiKit.CYAN if r == watch else Color(1, 1, 1, 0.85), font)
	# Os abates, à esquerda (por baixo do SAIR).
	for i in _feed.size():
		var a: float = clampf(float(_feed[i][1]), 0.0, 1.0)
		var w: float = font.get_string_size(String(_feed[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * _k)).x
		UiKit.flat(Color(0.05, 0.06, 0.11, 0.72 * a), Color.TRANSPARENT, int(8 * _k)).draw(ci, Rect2(Vector2(12 * _k + _safe.x, (74 + i * 24) * _k + _safe.y), Vector2(w + 12 * _k, 22 * _k)))
		panel.draw_string(font, Vector2(18, 91 + i * 24) * _k + Vector2(_safe.x, _safe.y), String(_feed[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * _k), Color(1, 1, 1, a))
	if _toast_t > 0.0:
		_center(Vector2(s.x * 0.5, 150 * _k + _safe.y), _toast, int(20 * _k), Color(1, 1, 1, clampf(_toast_t / 0.4, 0.0, 1.0)), title)
	_overheads(s, font)
	# Quem se segue e os botões AUTO, ◀ e ▶ (por cima da fila dos robôs).
	var ch: float = 104.0 * _k
	var bar_top: float = s.y - _safe.w - 12.0 * _k - ch
	if watch != null and is_instance_valid(watch):
		var info := "A SEGUIR: %s" % _name_of(watch)
		if not bool(watch.alive):
			info += " · DESTRUÍDO"
		UiKit.flat(Color(0.05, 0.06, 0.11, 0.72), Color.TRANSPARENT, int(12 * _k)).draw(ci, Rect2(Vector2(_safe.x + 16 * _k, bar_top - 58 * _k), Vector2(font.get_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, -1, int(19 * _k)).x + 28 * _k, 46 * _k)))
		panel.draw_string(font, Vector2(_safe.x + 30 * _k, bar_top - 27 * _k), info, HORIZONTAL_ALIGNMENT_LEFT, -1, int(19 * _k), UiKit.CYAN)
	var bx: float = s.x - _safe.z - 16 * _k
	for b in [["auto", "AUTO: %s" % ("SIM" if auto else "NÃO"), 176.0], ["next", "▶", 64.0], ["prev", "◀", 64.0]]:
		var bw: float = float(b[2]) * _k
		bx -= bw
		var rr := Rect2(Vector2(bx, bar_top - 58 * _k), Vector2(bw, 46 * _k))
		var lit: bool = String(b[0]) == "auto" and auto
		UiKit.flat(Color("c084fc") if lit else Color(0.05, 0.06, 0.11, 0.85), Color(1, 1, 1, 0.35), int(12 * _k)).draw(ci, rr)
		_center(rr.get_center() + Vector2(0, 7 * _k), String(b[1]), int(18 * _k), Color(0.08, 0.04, 0.12) if lit else Color.WHITE, title)
		_hits.append({"rect": rr, "id": String(b[0])})
		bx -= 10 * _k
	# Os 10 robôs: retrato, nome, abates e vida; tocar num segue-o.
	var list: Array = game.robots
	var x0: float = _safe.x + 16 * _k
	var x1: float = s.x - _safe.z - 16 * _k
	var gap: float = 8 * _k
	var cw: float = (x1 - x0 - gap * (list.size() - 1)) / maxf(float(list.size()), 1.0)
	for i in list.size():
		var r = list[i]
		if not is_instance_valid(r):
			continue
		var rc := Rect2(Vector2(x0 + i * (cw + gap), bar_top), Vector2(cw, ch))
		var on: bool = r == watch
		var alive: bool = bool(r.alive)
		UiKit.flat(Color(0.05, 0.06, 0.11, 0.85 if alive else 0.6), UiKit.CYAN if on else Color(1, 1, 1, 0.18), int(12 * _k)).draw(ci, rc)
		if on:
			panel.draw_rect(rc.grow(2.0 * _k), UiKit.CYAN, false, 3.0 * _k)
		var ps: float = minf(cw - 16 * _k, 52 * _k)
		var tex = _portraits.get(int(r.skin))
		if tex != null:
			panel.draw_texture_rect(tex, Rect2(Vector2(rc.get_center().x - ps * 0.5, rc.position.y + 6 * _k), Vector2(ps, ps)), false, Color(1, 1, 1, 1.0 if alive else 0.35))
		var label := _name_of(r)
		_center(Vector2(rc.get_center().x, rc.position.y + 6 * _k + ps + 17 * _k), label, _fit(font, label, int(14 * _k), cw - 10 * _k), Color.WHITE if alive else Color(1, 1, 1, 0.5), font)
		_right(Vector2(rc.end.x - 8 * _k, rc.position.y + 20 * _k), str(int(game.kills.get(r, 0))), int(16 * _k), UiKit.SUN, title)
		var hb := Rect2(Vector2(rc.position.x + 8 * _k, rc.end.y - 13 * _k), Vector2(cw - 16 * _k, 6 * _k))
		panel.draw_rect(hb, Color(0, 0, 0, 0.6))
		var hp: float = clampf(float(r.health) / maxf(float(r.max_health()), 1.0), 0.0, 1.0) if alive else 0.0
		panel.draw_rect(Rect2(hb.position, Vector2(hb.size.x * hp, hb.size.y)), UiKit.CYAN if on else Color("4ade80"))
		_hits.append({"rect": rc, "id": "watch:%d" % i})
