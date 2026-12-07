extends CanvasLayer
## Os controlos do MATA-MATA, ao estilo do Brawl Stars (telemóvel deitado, vista de cima):
## - o joystick da esquerda anda (aparece onde se toca, na metade esquerda);
## - o joystick da direita roda o robô e aponta (a linha no chão); ao largar fica virado para lá e quem
##   estiver nessa linha fica preso — arrastar não dispara. O centro dele é o botão de disparo (com a
##   mira desenhada): tocar dá um tiro ao alvo; segurar o centro dispara sem parar e segue-o.
##   A mira é semi-automática, com prioridade aos robôs (bots e jogadores): o alvo escolhe-se sozinho
##   entre o que está no ecrã (primeiro os robôs, o mais perto da direção para onde apontas; os bichos
##   só sem robôs à vista) e fica enquanto está vivo e à vista; escondido ou fora do ecrã passa logo ao
##   seguinte à vista; um bicho escolhido sozinho dá lugar a um robô que apareça; arrastar o joystick
##   para outro inimigo troca-o, e arrastar para o vazio não o solta. Sem alvo, um anel ténue mostra
##   quem leva o próximo tiro;
## - as duas abilidades e a ultimate ao lado: tocar lança (para o alvo preso ou para onde apontas);
##   segurar e arrastar aponta com o marcador no chão (SiegeAim) e largar lança; voltar ao botão
##   cancela; a recarga escurece o botão em fatia, com os segundos; pronto, pulsa e toca;
## - em cima: SAIR, o tempo, os teus abates e o teu lugar, o top 3, a LOJA com as moedas e a barra da
##   próxima melhoria; as cartas de melhoria, quando as há (tocar escolhe);
## - os abates (quem destruiu quem), os avisos, as letras grandes das sequências (DUPLO!, PRÉMIO!…),
##   a coroa do líder com prémio na cabeça e a beira do ecrã a vermelho com pouca vida.
## Desenhado em unidades do ecrã com `k` = altura/720 (o ecrã deitado tem 720 a 1280 de altura).

const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")
const SiegeArsenal = preload("res://scripts/castle_siege/siege_arsenal.gd")

const STICK := 95.0                 # raio dos joysticks (em unidades de 720)
const TAP := 0.22                   # um toque mais curto do que isto no da direita: tiro automático
const AUTO_RANGE := 24.0            # o tiro automático procura inimigos até aqui (m)
const HOLD := 0.12                  # segurar o ataque mais do que isto, sem arrastar: prende o alvo e dispara
const FIRE_R := 0.45                # o botão de disparo: o centro do joystick da direita (em raios do joystick)
const MANUAL_KEEP := 2.5            # depois de apontar à mão: os toques disparam para lá e o robô fica virado para lá
const LINE_COS := 0.965             # quem está a menos de ~15° da linha apontada fica preso
const BANNER_TIME := 2.2            # as letras grandes (DUPLO!, PRIMEIRO SANGUE…)
const CAST_REACH := 16.0            # os poderes em círculo não caem mais longe do que isto (o que se vê de cima)
const TAP_REACH := 10.0             # um toque num poder em círculo sem alvo preso: cai a esta distância, em frente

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
var _manual_lock := false           # o alvo foi escolhido à mão (arrastando): fica mesmo que seja um bicho
var hint = null                     # sem alvo preso: quem levaria o próximo tiro (o anel ténue)
var _hint_t := 0.0
var _ring: MeshInstance3D           # o anel vermelho no chão, debaixo do alvo preso
var _hint_ring: MeshInstance3D      # o anel ténue, debaixo de quem levaria o próximo tiro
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
# O disparo no centro e a mira à mão.
var _aim_dragged := false           # este toque no da direita já arrastou: é mira, não dispara
var _manual_t := -99.0              # quando se apontou à mão pela última vez
var _shots_seen := 0                # (o recuo da câmara a cada tiro teu)
# Os poderes com mira: segurar e arrastar um botão aponta; largar lança; voltar ao botão cancela.
var _cast_id := -1
var _cast_slot := -1
var _cast_home := Vector2.ZERO
var _cast_rad := 52.0
var _cast_vec := Vector2.ZERO
var _cast_start := 0.0
var _cast_dragged := false
var _was_ready: Array = [true, true, true]
var _pulse: Array = [0.0, 0.0, 0.0]  # o anel que pulsa quando um poder fica pronto
# A sensação: as letras grandes, a beira vermelha, as cartas, a vibração.
var _banner := ""
var _banner_sub := ""
var _banner_t := 0.0
var _banner_color := Color.WHITE
var _hurt := 0.0
var _card_icons: Dictionary = {}
var _card_flash := 0.0
var bounty = null                   # o líder com o prémio na cabeça (posto pelo brawl.gd)
var bounty_coins := 150
var killed_by := ""                 # quem te destruiu ("DESTRUÍDO POR …")
var buzzes := 0                     # quantas vezes vibrou (para os testes)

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
	_hint_ring = MeshInstance3D.new()
	_hint_ring.mesh = torus
	var hint_mat := StandardMaterial3D.new()
	hint_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	hint_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hint_mat.albedo_color = Color(1.0, 0.35, 0.3, 0.38)
	hint_mat.no_depth_test = true
	hint_mat.render_priority = 1
	_hint_ring.material_override = hint_mat
	_hint_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hint_ring.visible = false
	game.add_child(_hint_ring)
	if player != null:
		aim_world = Vector3(-sin(float(player.yaw)), 0, -cos(float(player.yaw)))
		if not spectator:
			player.damaged.connect(_on_hurt)

# ---------------------------------------------------------------- toques

func _home_aim(s: Vector2) -> Vector2:
	return Vector2(s.x - _safe.z - 190.0 * _k, s.y - _safe.w - 170.0 * _k)

## O sítio do joystick de andar quando ninguém lhe toca (o espelho do da direita).
func _home_move(s: Vector2) -> Vector2:
	return Vector2(_safe.x + 190.0 * _k, s.y - _safe.w - 170.0 * _k)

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
			if _aim_vec.length() >= 0.25:
				_aim_dragged = true
		elif index == _cast_id:
			_drag_cast(pos)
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
				if _cast_id < 0:
					_begin_cast(int(b[2]), b[0], float(b[1]), index)
				get_viewport().set_input_as_handled()
				return
		var off: Vector2 = (pos - _home_aim(s)) / (STICK * _k)
		if off.length() <= 1.5 and _aim_id < 0:
			_aim_id = index
			_aim_start = _clock
			# No centro (o botão de disparo): tocar dispara, segurar prende o alvo. Fora dele: aponta logo.
			_aim_dragged = off.length() > FIRE_R
			_aim_vec = off.limit_length(1.0) if _aim_dragged else Vector2.ZERO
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
			if _aim_dragged:
				# Arrastado: só apontou (o robô fica virado para lá; quem estiver na linha fica preso).
				_end_manual_aim()
			elif not holding:
				# Um toque no centro: um tiro ao alvo preso (sem alvo, ao mais perto à vista).
				_auto_aim()
				_shoot()
			# Seguro: já disparou enquanto se segurava; largar só para.
			holding = false
			_aim_vec = Vector2.ZERO
			_aim_dragged = false
		elif index == _cast_id:
			_release_cast()

## Larga o joystick da direita: um ataque para onde se apontou.
func _shoot() -> void:
	_shot_pending = true
	_shot_from = int(player.weapon.shots) if player.weapon != null else 0
	_shot_wait = SHOT_WAIT

func _press(id: String) -> void:
	_sfx("k:click_001", -9.0)
	match id:
		"exit":
			exit_requested.emit()
		"shop":
			_cancel_cast()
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
			elif id.begins_with("card:"):
				pick_card(int(id.substr(5)))

## Escolhe a carta de melhoria `i` das que estão à escolha (com som, vibração e aviso).
func pick_card(i: int) -> void:
	var kit = player.kit
	if kit == null or i < 0 or i >= (kit.card_offer as Array).size():
		return
	var id: String = String(kit.card_offer[i])
	if kit.pick_card(id):
		_sfx("k:confirmation_001", -4.0)
		buzz(35, 0.6)
		_card_flash = 1.0
		toast("MELHORIA: %s" % String(SiegeArsenal.card(id).get("name", id)).to_upper())

## Um toque no centro: vira-se para o alvo (sem alvo, escolhe o melhor à vista; logo depois de apontar
## à mão para o vazio, sem alvo nenhum, dispara para onde se apontou).
func _auto_aim() -> void:
	if not _lock_alive():
		lock = null
		if _clock - _manual_t > MANUAL_KEEP:
			lock = _pick_target()
			_manual_lock = false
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

## O alvo automático (a mira semi-automática, com prioridade aos robôs): um robô inimigo (ou um isco)
## à vista; sem nenhum, o bicho mais perto no ecrã.
func _pick_target():
	var best = _pick_robot()
	if best != null:
		return best
	var best_d := INF
	for m in game.monsters:
		if not _can_target(m):
			continue
		var dm: float = m.global_position.distance_to(player.global_position)
		if dm < best_d:
			best_d = dm
			best = m
	return best

## O robô (ou isco) à vista para a mira: quem te provoca (PROVOCAÇÃO, até 10 m) primeiro; depois o mais
## perto da direção para onde apontas e de ti.
func _pick_robot():
	var best = null
	var best_s := INF
	for r in _robot_targets():
		if not _can_target(r):
			continue
		var to: Vector3 = r.global_position - player.global_position
		to.y = 0.0
		var d: float = to.length()
		if r.get("kit") != null and float(r.kit.buff("provocar")) > 0.0 and d < 10.0:
			return r
		var dot: float = to.normalized().dot(aim_world) if d > 0.1 and aim_world.length() > 0.1 else 1.0
		var score: float = d + (1.0 - dot) * 8.0
		if score < best_s:
			best_s = score
			best = r
	return best

## Os robôs e os iscos (que, para a mira, contam como robôs).
func _robot_targets() -> Array:
	var out: Array = game.combat.robots.duplicate()
	var powers = game.get("powers")
	if powers != null:
		out.append_array(powers.decoys)
	return out

## Pode ser alvo: vivo, de outra equipa (o teu isco e o teu bicho domado são da tua), no teu ecrã e fora
## dos arbustos.
func _can_target(r) -> bool:
	if not is_instance_valid(r) or r == player or not bool(r.alive) or game.hidden_from(player, r):
		return false
	if r.get("team") != null and int(r.team) == int(player.team):
		return false
	return game.on_screen(r.global_position + Vector3(0, 0.7, 0))

## Um bicho (não um robô nem um isco)?
static func _is_monster(t) -> bool:
	return t != null and is_instance_valid(t) and t.get("kit") == null and t.get("decoy") != true

## Larga a mira à mão: o robô fica virado para onde se apontou e quem estiver nessa linha (à vista)
## passa a ser o alvo; para o vazio, o alvo fica (não se solta).
func _end_manual_aim() -> void:
	if _aim_vec.length() >= 0.25:
		aim_world = Vector3(_aim_vec.x, 0, _aim_vec.y).normalized()
	_manual_t = _clock
	var along = _target_along(aim_world)
	if along != null:
		lock = along
		_manual_lock = true

## O inimigo à vista mais perto na linha `dir` (a menos de ~15° dela e até AUTO_RANGE): primeiro os
## robôs (e os iscos), depois os bichos.
func _target_along(dir: Vector3):
	for list in [_robot_targets(), game.monsters]:
		var best = null
		var best_d := INF
		for r in list:
			if not _can_target(r):
				continue
			var to: Vector3 = r.global_position - player.global_position
			to.y = 0.0
			var d: float = to.length()
			if d < 0.4 or d > AUTO_RANGE or to.normalized().dot(dir) < LINE_COS:
				continue
			if d < best_d:
				best_d = d
				best = r
		if best != null:
			return best
	return null

func _slot_id(slot: int) -> String:
	var kit = player.kit
	if kit == null:
		return ""
	if slot == 2:
		return String(kit.ultimate)
	return String(kit.slots[slot]) if slot < kit.slots.size() else ""

func _slot_ready(slot: int) -> bool:
	var kit = player.kit
	return kit != null and (kit.ult_ready() if slot == 2 else kit.ready(slot))

func _cast(slot: int) -> void:
	var kit = player.kit
	if kit == null or not bool(player.alive):
		return
	var id: String = _slot_id(slot)
	if id == "" or not _slot_ready(slot):
		return
	# A abilidade vai para o alvo (sem alvo, para o melhor à vista, que passa a ser o alvo).
	if not _lock_visible() and _clock - _manual_t > MANUAL_KEEP:
		var pick = _pick_target()
		if pick != null:
			lock = pick
			_manual_lock = false
	var locked: bool = _lock_visible()
	if locked:
		_aim_at_lock()
	_face(aim_world)
	var t: Dictionary = game.abilities.aim_target(player, id)
	if not locked and String(t.shape) == "circle" and game.aim != null:
		# Sem alvo, um círculo cai à frente, à vista (não no fim do alcance, fora do ecrã).
		t = game.aim.at_reach(t, minf(1.0, TAP_REACH / maxf(float(t.range), 0.1)))
	_launch(slot, t)

func _launch(slot: int, t: Dictionary) -> void:
	player.intent.cast(slot, t)
	buzz(25, 0.5)

## Carrega num poder: se estiver pronto, espera para ver se é um toque (lança ao largar) ou se arrasta
## (aponta com o marcador no chão). Sem estar pronto, um "não" baixinho.
func _begin_cast(slot: int, center: Vector2, rad: float, index: int) -> void:
	if not bool(player.alive) or _slot_id(slot) == "" or not _slot_ready(slot):
		_sfx("k:error_001", -14.0)
		return
	_cast_id = index
	_cast_slot = slot
	_cast_home = center
	_cast_rad = rad
	_cast_vec = Vector2.ZERO
	_cast_start = _clock
	_cast_dragged = false

## O dedo do poder anda: fora do botão aponta (a direção e, nos círculos, a distância); de volta ao
## botão, a mira fica vermelha e largar cancela.
func _drag_cast(pos: Vector2) -> void:
	var off: Vector2 = pos - _cast_home
	if not _cast_dragged and off.length() > _cast_rad * 1.25:
		_cast_dragged = true
	if not _cast_dragged:
		return
	var aim_node = game.aim
	var back: bool = off.length() <= _cast_rad
	if aim_node != null:
		aim_node.cancelling = back
	if not back:
		_cast_vec = (off / (STICK * _k * 1.6)).limit_length(1.0)
		aim_world = Vector3(off.x, 0, off.y).normalized()
		_face(aim_world)
		if aim_node != null:
			aim_node.reach_max = CAST_REACH
			aim_node.reach_k = clampf((off.length() - _cast_rad) / (STICK * _k * 1.6), 0.12, 1.0)

## Larga o poder: cancelado não faz nada; arrastado lança onde a mira mostra; um toque (ou segurar sem
## arrastar) lança como o toque rápido (para o alvo preso ou para onde apontas).
func _release_cast() -> void:
	var slot: int = _cast_slot
	var aim_node = game.aim
	var cancel: bool = aim_node != null and bool(aim_node.cancelling)
	var t: Dictionary = {}
	if _cast_dragged and aim_node != null and String(aim_node.id) != "" and not cancel:
		_face(aim_world)
		t = aim_node.current_target()
	var dragged: bool = _cast_dragged
	_cancel_cast()
	if cancel:
		_sfx("k:back_001", -10.0)
		return
	if dragged and not t.is_empty():
		if _slot_ready(slot):
			_launch(slot, t)
	else:
		_cast(slot)

func _cancel_cast() -> void:
	_cast_id = -1
	_cast_slot = -1
	_cast_dragged = false
	_cast_vec = Vector2.ZERO
	if game != null and game.aim != null:
		game.aim.reach_k = -1.0
		game.aim.reach_max = -1.0
		game.aim.hide_aim()

## Um som de interface (os botões, as cartas).
func _sfx(sound: String, db: float, pitch: float = 1.0) -> void:
	if game != null and game.audio != null:
		game.audio.play(sound, db, pitch, 0.05)

## Vibra (só no telemóvel e a jogar: no MODO ESPECTADOR não).
func buzz(ms: int, amp: float = 0.6) -> void:
	if spectator:
		return
	buzzes += 1
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, amp)

## Levaste dano: a beira do ecrã a vermelho, um abanão da câmara (do lado de onde veio) e uma vibração.
func _on_hurt(amount: float, from: Vector3) -> void:
	if amount <= 0.0 or player == null or not is_instance_valid(player):
		return
	var frac: float = amount / maxf(float(player.max_health()), 1.0)
	_hurt = clampf(_hurt + 0.35 + frac * 2.0, 0.0, 1.0)
	buzz(int(clampf(30.0 + frac * 160.0, 30.0, 90.0)), clampf(0.35 + frac * 2.0, 0.35, 1.0))
	if game.gfx != null:
		var dir := Vector3.ZERO
		if from.is_finite():
			dir = player.global_position - from
			dir.y = 0.0
		game.gfx.shake_event(clampf(0.1 + frac * 1.2, 0.1, 0.45), 0.18, 24.0, dir.normalized() if dir.length() > 0.01 else Vector3.ZERO)

## As letras grandes ao meio (DUPLO!, PRIMEIRO SANGUE, PRÉMIO!…), com uma linha por baixo.
func banner(big: String, small: String = "", color: Color = Color("ffd23f")) -> void:
	_banner = big
	_banner_sub = small
	_banner_color = color
	_banner_t = BANNER_TIME

# ---------------------------------------------------------------- todos os frames

func _face(dir: Vector3) -> void:
	if dir.length() > 0.01:
		player.yaw = atan2(-dir.x, -dir.z)
		player.pitch = 0.0

func _process(dt: float) -> void:
	_clock += dt
	_toast_t = maxf(_toast_t - dt, 0.0)
	_banner_t = maxf(_banner_t - dt, 0.0)
	_hurt = maxf(_hurt - dt * 1.6, 0.0)
	_card_flash = maxf(_card_flash - dt * 2.0, 0.0)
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
		if _cast_id >= 0:
			_cancel_cast()
		intent.move = Vector2.ZERO
		intent.fire_held = false
		_line.visible = false
		_ring.visible = false
		_hint_ring.visible = false
		panel.queue_redraw()
		return
	_load_cards()
	var world_move := Vector3(_move_vec.x, 0, _move_vec.y)
	var aiming: bool = _aim_id >= 0 and _aim_vec.length() > 0.25
	# A mira semi-automática (prioridade aos robôs): o alvo fica enquanto está vivo e à vista; escondido
	# ou fora do ecrã passa logo ao melhor à vista; um bicho escolhido sozinho dá lugar a um robô que
	# apareça (ou a quem te provoca).
	if not bool(player.alive) or not _lock_alive():
		lock = null
	if lock != null and not _lock_visible():
		var other = _pick_target()
		if other != null:
			lock = other
			_manual_lock = false
	elif lock != null and not _manual_lock and (_is_monster(lock) or (lock.get("kit") != null and float(lock.kit.buff("provocar")) <= 0.0)):
		var robot = _pick_robot()
		if robot != null and (_is_monster(lock) or (robot.get("kit") != null and float(robot.kit.buff("provocar")) > 0.0)):
			lock = robot
	holding = _aim_id >= 0 and not _aim_dragged and _clock - _aim_start >= HOLD and bool(player.alive)
	if holding and lock == null:
		lock = _pick_target()
		_manual_lock = false
	# Sem alvo: quem levaria o próximo tiro (o anel ténue), visto de 0,12 em 0,12 s.
	_hint_t -= dt
	if lock != null:
		hint = null
	elif _hint_t <= 0.0:
		_hint_t = 0.12
		hint = _pick_target() if bool(player.alive) else null
	var firing_lock: bool = holding and _lock_visible()
	# Um poder seguro: sem arrastar, a mira aparece (virada para o alvo preso ou para onde apontas).
	if _cast_id >= 0:
		if not bool(player.alive) or not _slot_ready(_cast_slot):
			_cancel_cast()
		elif game.aim != null and String(game.aim.id) == "" and (_cast_dragged or _clock - _cast_start >= HOLD):
			if not _cast_dragged and _lock_visible():
				_aim_at_lock()
			_face(aim_world)
			game.aim.show_for(_slot_id(_cast_slot))
	var casting: bool = _cast_id >= 0 and game.aim != null and String(game.aim.id) != ""
	# Para onde o robô olha: o poder a apontar; o alvo preso a disparar; a mira à mão (e, logo depois
	# de largar, para onde se apontou: anda de lado); o tiro a sair; senão, para onde anda.
	if casting:
		_face(aim_world)
	elif firing_lock:
		_aim_at_lock()
		_face(aim_world)
	elif aiming:
		aim_world = Vector3(_aim_vec.x, 0, _aim_vec.y).normalized()
		_face(aim_world)
	elif _shot_pending or _clock - _manual_t < MANUAL_KEEP:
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
	# Segurar o centro dispara sem parar (ao alvo preso à vista ou para onde o robô olha).
	intent.fire_held = (_shot_pending or holding) and bool(player.alive)
	# Cada tiro teu: um pequeno recuo da câmara.
	if player.weapon != null:
		var n: int = int(player.weapon.shots)
		if n > _shots_seen and game.gfx != null:
			game.gfx.shake_event(0.05, 0.07, 30.0, -aim_world)
		_shots_seen = n
	# Um poder que fica pronto: o botão pulsa e toca (a ultimate tem o seu toque no SiegeFeel).
	for slot in 3:
		var ok: bool = _slot_ready(slot) and _slot_id(slot) != ""
		if ok and not bool(_was_ready[slot]):
			_pulse[slot] = 1.0
			if slot < 2:
				_sfx("k:select_001", -12.0, 1.25)
		_was_ready[slot] = ok
		_pulse[slot] = maxf(float(_pulse[slot]) - dt * 1.4, 0.0)
	player.raise_arm = aiming
	if game.top_cam != null:
		game.top_cam.aim = aim_world if aiming else Vector3.ZERO
	# O anel vermelho debaixo do alvo preso (só quando está à vista: não denuncia quem se esconde).
	_ring.visible = _lock_visible()
	if _ring.visible:
		_place_ring(_ring, lock)
	_hint_ring.visible = lock == null and hint != null and is_instance_valid(hint) and bool(hint.alive)
	if _hint_ring.visible:
		_place_ring(_hint_ring, hint)
	# A linha da mira no chão, enquanto se aponta.
	_line.visible = aiming and bool(player.alive)
	if _line.visible:
		var reach := 14.0
		var from: Vector3 = player.global_position + Vector3(0, 0.08, 0)
		_line.global_position = from + aim_world * reach * 0.5
		_line.global_basis = Basis(Vector3.UP, atan2(-aim_world.x, -aim_world.z)) * Basis.from_scale(Vector3(1, 1, reach))
	panel.queue_redraw()

## Um anel no chão debaixo de `t` (do tamanho do bicho, nos bichos).
func _place_ring(ring: MeshInstance3D, t) -> void:
	var rad: float = 0.75
	if t.get("info") != null:
		rad = float(t.info.radius) * float(t.size_k) + 0.35
	ring.global_position = t.global_position + Vector3(0, 0.06, 0)
	ring.scale = Vector3(rad, 1.0, rad)

## Os ícones das cartas de melhoria à escolha (carregados fora do desenho).
func _load_cards() -> void:
	var kit = player.kit
	if kit == null:
		return
	for id in kit.card_offer:
		if not _card_icons.has(String(id)):
			var path: String = SiegeArsenal.icon_path(String(id))
			_card_icons[String(id)] = load(path) if ResourceLoader.exists(path) else null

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
	# As beiras do ecrã a vermelho: a pulsar com pouca vida, num relâmpago ao levar dano.
	_edges(s)
	# Por cima de cada robô: a vida (tu a azul, os outros a vermelho) e o nome, como no Brawl Stars
	# (por baixo dos botões e das placas: não os tapam).
	_overheads(s, font)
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
		for id in [["titan", "TITÃ +DANO"], ["dragon", "DRAGÃO COURAÇA"], ["herald", "ARAUTO +VELOCIDADE"],
				["marca", "MARCADO"], ["provocar", "PROVOCAÇÃO"], ["choque", "ELETRIFICADO"]]:
			var left: float = float(player.kit.buff(String(id[0])))
			if left > 0.0:
				parts.append("%s %ds" % [id[1], int(ceil(left))])
		if not parts.is_empty():
			_center(Vector2(s.x * 0.5, 108 * _k + _safe.y), " · ".join(parts), int(14 * _k), Color("ffd27a"), font)
	var shop_r := Rect2(Vector2(s.x - _safe.z - 210 * _k, 14 * _k + _safe.y), Vector2(194, 44) * _k)
	UiKit.flat(Color(0.08, 0.07, 0.03, 0.85), UiKit.SUN, int(14 * _k)).draw(panel.get_canvas_item(), shop_r)
	_center(shop_r.get_center() + Vector2(0, 6 * _k), "LOJA · %d" % int(player.kit.coins if player.kit != null else 0), int(17 * _k), UiKit.SUN, title)
	_hits.append({"rect": shop_r, "id": "shop"})
	# Por baixo da loja: a barra até à próxima carta de melhoria (só quando há cartas: no MATA-MATA, por
	# agora, não há).
	if player.kit != null and bool(player.kit.get("cards_on")):
		var bar := Rect2(Vector2(shop_r.position.x + 70 * _k, shop_r.end.y + 6 * _k), Vector2(shop_r.size.x - 70 * _k, 7 * _k))
		panel.draw_rect(bar, Color(0, 0, 0, 0.55))
		panel.draw_rect(Rect2(bar.position, Vector2(bar.size.x * clampf(float(player.kit.card_progress()), 0.0, 1.0), bar.size.y)), Color("a29bfe").lightened(0.4 * _card_flash))
		_right(Vector2(bar.position.x - 6 * _k, bar.end.y + 1 * _k), "MELHORIA", int(11 * _k), Color("c9c3ff"), font)
	# O top 3 (por baixo da loja), numa placa escura.
	UiKit.flat(Color(0.05, 0.06, 0.11, 0.72), Color.TRANSPARENT, int(12 * _k)).draw(panel.get_canvas_item(), Rect2(Vector2(s.x - _safe.z - 250 * _k, 78 * _k + _safe.y), Vector2(234, 30 + 24 * mini(3, order.size())) * _k))
	for i in mini(3, order.size()):
		var r = order[i]
		var line := "%dº %s · %d" % [i + 1, _name_of(r), int(game.kills.get(r, 0))]
		var col: Color = UiKit.CYAN if r == player else Color(1, 1, 1, 0.85)
		_right(Vector2(s.x - _safe.z - 18 * _k, (100 + i * 24) * _k + _safe.y), line, int(15 * _k), col, font)
	# Os abates (à esquerda, por baixo do SAIR).
	for i in _feed.size():
		var a: float = clampf(float(_feed[i][1]), 0.0, 1.0)
		var w: float = font.get_string_size(String(_feed[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * _k)).x
		UiKit.flat(Color(0.05, 0.06, 0.11, 0.72 * a), Color.TRANSPARENT, int(8 * _k)).draw(panel.get_canvas_item(), Rect2(Vector2(12 * _k + _safe.x, (74 + i * 24) * _k + _safe.y), Vector2(w + 12 * _k, 22 * _k)))
		panel.draw_string(font, Vector2(18, 91 + i * 24) * _k + Vector2(_safe.x, _safe.y), String(_feed[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * _k), Color(1, 1, 1, a))
	# As cartas de melhoria (quando as há, por cima de tudo); o aviso fica por baixo delas.
	var cards_end: float = _draw_cards(s, font, title)
	if _toast_t > 0.0:
		var ty: float = maxf(150 * _k + _safe.y, cards_end + 30 * _k)
		_outlined(Vector2(s.x * 0.5, ty), _toast, int(20 * _k), Color(1, 1, 1, clampf(_toast_t / 0.4, 0.0, 1.0)), title)
	# As letras grandes (abaixo das cartas, se as houver).
	_draw_banner(s, font, title, cards_end)
	# A vida (por cima do joystick da esquerda) e a morte.
	if not bool(player.alive):
		var dead_line: String = "DESTRUÍDO POR %s · A RENASCER…" % killed_by if killed_by != "" else "DESTRUÍDO · A RENASCER…"
		_outlined(Vector2(s.x * 0.5, s.y * 0.45), dead_line, _fit(title, dead_line, int(28 * _k), s.x - 80 * _k), Color.WHITE, title)
	var hb := Rect2(Vector2(24 * _k + _safe.x, s.y - _safe.w - 48 * _k), Vector2(260, 16) * _k)
	UiKit.flat(Color(0, 0, 0, 0.5), Color.TRANSPARENT, int(8 * _k)).draw(panel.get_canvas_item(), hb)
	var hp: float = clampf(float(player.health) / maxf(float(player.max_health()), 1.0), 0.0, 1.0)
	if hp > 0.0:
		UiKit.flat(Color("4ade80") if hp > 0.35 else Color("ff5a5a"), Color.TRANSPARENT, int(8 * _k)).draw(panel.get_canvas_item(), Rect2(hb.position, Vector2(hb.size.x * hp, hb.size.y)))
	# O joystick de andar: sempre desenhado no seu sítio (em baixo, à esquerda); ao tocar na metade
	# esquerda vai para onde se tocou e, ao largar, volta. O da direita está sempre no sítio.
	_move_stick(_move_home if _move_id >= 0 else _home_move(s), _move_vec, _move_id >= 0, font)
	_aim_stick(_home_aim(s))
	# As abilidades e a ultimate.
	var kit = player.kit
	for b in _buttons(s):
		var c: Vector2 = b[0]
		var rad: float = b[1]
		var slot: int = b[2]
		var id: String = _slot_id(slot)
		var ready: bool = _slot_ready(slot)
		var tint: Color = UiKit.SUN if slot == 2 else UiKit.CYAN
		var held: bool = _cast_id >= 0 and _cast_slot == slot
		var cancel: bool = held and _cast_dragged and game.aim != null and bool(game.aim.cancelling)
		panel.draw_circle(c, rad * (1.08 if held else 1.0), Color(0.45, 0.06, 0.06, 0.85) if cancel else Color(0.05, 0.06, 0.11, 0.75))
		var icon: Texture2D = _icons.get(id)
		if icon != null:
			panel.draw_texture_rect(icon, Rect2(c - Vector2(rad, rad) * 0.72, Vector2(rad, rad) * 1.44), false, Color(1, 1, 1, 1.0 if ready else 0.55))
		var fill: float = 1.0
		if kit != null and not ready:
			# A recarga: uma fatia escura que encolhe, com os segundos que faltam (a ultimate: a carga).
			var left: float = 0.0
			var secs: float = 0.0
			if slot == 2:
				fill = clampf(float(kit.ult_charge) / SiegePowers.ULTIMATE_FULL, 0.0, 1.0)
				left = 1.0 - fill
			else:
				left = clampf(float(kit.cooldown_progress(slot)), 0.0, 1.0)
				secs = float(kit.cooldown[slot])
				fill = 1.0 - left
			if left > 0.001:
				_pie(c, rad * 0.97, left, Color(0, 0, 0, 0.58))
			if secs > 0.05:
				var txt: String = str(int(ceil(secs))) if secs >= 1.0 else "%.1f" % secs
				_outlined(c + Vector2(0, 9 * _k), txt, int(26 * _k), Color.WHITE, title)
			elif slot == 2 and fill < 1.0:
				_outlined(c + Vector2(0, 7 * _k), "%d%%" % int(fill * 100.0), int(18 * _k), Color(1, 1, 1, 0.92), font)
		panel.draw_arc(c, rad, -PI * 0.5, -PI * 0.5 + TAU * fill, 40, tint, 4.0 * _k, true)
		if ready:
			# Pronto: o anel que se solta quando fica pronto; a ultimate pronta brilha sempre.
			var pulse: float = float(_pulse[slot])
			if pulse > 0.0:
				panel.draw_arc(c, rad * (1.0 + 0.6 * (1.0 - pulse)), 0.0, TAU, 40, Color(tint, pulse), 5.0 * _k, true)
			if slot == 2:
				panel.draw_arc(c, rad + (5.0 + 2.0 * sin(_clock * 6.0)) * _k, 0.0, TAU, 40, Color(tint, 0.65), 3.0 * _k, true)
		if held:
			panel.draw_arc(c, rad * 1.08 + 3.0 * _k, 0.0, TAU, 40, Color("ff5a5a") if cancel else Color(1, 1, 1, 0.9), 3.0 * _k, true)
			if cancel:
				_outlined(c + Vector2(0, -rad - 14 * _k), "CANCELAR", int(16 * _k), Color("ff8a8a"), title)

func _overheads(s: Vector2, font: Font) -> void:
	var cam: Camera3D = game.top_cam
	if cam == null:
		return
	var powers = game.get("powers")
	# Os robôs e os ISCOS (com o nome do dono: é para enganar).
	var list: Array = game.robots
	if powers != null and not powers.decoys.is_empty():
		list = list + powers.decoys
	for r in list:
		if not is_instance_valid(r) or not bool(r.alive) or not r.visible:
			continue
		var head: Vector3 = r.global_position + Vector3(0, 2.4, 0)
		if cam.is_position_behind(head):
			continue
		var p: Vector2 = cam.unproject_position(head)
		if p.x < -60.0 or p.y < -40.0 or p.x > s.x + 60.0 or p.y > s.y + 40.0:
			continue
		var mine: bool = (r == watch) if spectator else (r == player)
		var mine_decoy: bool = not spectator and r.get("owner_robot") == player
		var bw: float = 74.0 * _k
		var bar := Rect2(p - Vector2(bw * 0.5, 0), Vector2(bw, 10.0 * _k))
		panel.draw_rect(bar.grow(2.0 * _k), Color(0, 0, 0, 0.6))
		if r == lock:
			panel.draw_rect(bar.grow(3.5 * _k), Color("ff3b3b"), false, 2.5 * _k)
		var hp: float = clampf(float(r.health) / maxf(float(r.max_health()), 1.0), 0.0, 1.0)
		panel.draw_rect(Rect2(bar.position, Vector2(bw * hp, bar.size.y)), UiKit.CYAN if mine or mine_decoy else Color("ff4d5e"))
		var label: String = "TU" if mine and not spectator else _name_of(r)
		_center(p + Vector2(1.5, -4.5) * _k, label, int(13 * _k), Color(0, 0, 0, 0.75), font)
		_center(p + Vector2(0, -6.0) * _k, label, int(13 * _k), Color.WHITE, font)
		if r == bounty:
			_crown(p + Vector2(0, -36.0 * _k), font)
		if powers != null and powers.marks.has(r):
			_mark_icon(p + Vector2(bw * 0.5 + 12.0 * _k, 4.0 * _k))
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
			if spot.get("trap") == player and not spectator:
				# A tua CAIXA-SURPRESA: só tu a vês com o contorno vermelho.
				panel.draw_arc(hp_at, 17.0 * _k, 0.0, TAU, 24, Color("ff4757"), 3.0 * _k, true)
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
		if powers != null and powers.marks.has(m):
			_mark_icon(q + Vector2(w * 0.5 + 12.0 * _k, 4.0 * _k))
	# O RADAR (e a MARCA): os revelados fora do ecrã, com uma seta vermelha na beira do ecrã.
	if powers != null and not spectator:
		var center: Vector2 = s * 0.5
		for r in powers.revealed_targets():
			if r == player:
				continue
			var at3: Vector3 = r.global_position + Vector3(0, 1.0, 0)
			if game.on_screen(at3, 0.0) or cam.is_position_behind(at3):
				continue
			var dir2: Vector2 = cam.unproject_position(at3) - center
			if dir2.length() < 1.0:
				continue
			dir2 = dir2.normalized()
			var edge: float = minf((s.x * 0.5 - 46.0 * _k) / maxf(absf(dir2.x), 0.001), (s.y * 0.5 - 46.0 * _k) / maxf(absf(dir2.y), 0.001))
			var tip: Vector2 = center + dir2 * edge
			var side := Vector2(-dir2.y, dir2.x) * 11.0 * _k
			panel.draw_colored_polygon(PackedVector2Array([tip + dir2 * 14.0 * _k, tip + side, tip - side]), Color("ff4757"))

## O joystick de andar: o anel com quatro setas e o botão (ciano); parado, mais ténue e com "ANDAR".
func _move_stick(c: Vector2, v: Vector2, active: bool, font: Font) -> void:
	var r: float = STICK * _k
	var a: float = 1.0 if active else 0.6
	panel.draw_circle(c, r, Color(0.05, 0.06, 0.11, 0.3 * a + 0.1))
	panel.draw_arc(c, r, 0.0, TAU, 48, Color(UiKit.CYAN, 0.7 * a), 3.0 * _k, true)
	for d in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		var tip: Vector2 = c + d * (r - 9.0 * _k)
		var foot: Vector2 = c + d * (r - 25.0 * _k)
		var side := Vector2(-d.y, d.x) * 9.0 * _k
		panel.draw_colored_polygon(PackedVector2Array([tip, foot + side, foot - side]), Color(UiKit.CYAN, 0.55 * a))
	var knob: Vector2 = c + v * r
	panel.draw_circle(knob, r * 0.42, Color(UiKit.CYAN, 0.9 * a))
	panel.draw_arc(knob, r * 0.42, 0.0, TAU, 36, Color(1, 1, 1, 0.8 * a), 2.5 * _k, true)
	panel.draw_circle(knob, r * 0.15, Color(1, 1, 1, 0.4 * a))
	if not active:
		_outlined(Vector2(c.x, c.y + r + 18.0 * _k), "ANDAR", int(14 * _k), Color(1, 1, 1, 0.75), font)

## O joystick da direita: o anel para apontar (com a seta para onde o robô olha) e, ao meio, o botão de
## disparo com a mira desenhada (vermelho enquanto dispara; anda com o dedo quando se aponta).
func _aim_stick(c: Vector2) -> void:
	var r: float = STICK * _k
	panel.draw_circle(c, r, Color(0.05, 0.06, 0.11, 0.35))
	panel.draw_arc(c, r, 0.0, TAU, 48, Color(UiKit.SUN, 0.6), 3.0 * _k, true)
	var look := Vector2(aim_world.x, aim_world.z)
	if look.length() > 0.1:
		var d: Vector2 = look.normalized()
		var tip: Vector2 = c + d * (r + 14.0 * _k)
		var side := Vector2(-d.y, d.x) * 9.0 * _k
		panel.draw_colored_polygon(PackedVector2Array([tip, c + d * (r + 2.0 * _k) + side, c + d * (r + 2.0 * _k) - side]), Color(UiKit.SUN, 0.85))
	var knob: Vector2 = c + _aim_vec * r
	var fr: float = r * FIRE_R
	var firing: bool = holding or (_aim_id >= 0 and not _aim_dragged)
	if holding:
		fr *= 1.0 + 0.07 * sin(_clock * 18.0)
	var hot: Color = Color("ff5a3a") if firing else UiKit.SUN
	panel.draw_circle(knob, fr, Color(hot, 0.92))
	panel.draw_arc(knob, fr, 0.0, TAU, 40, Color(1, 1, 1, 0.8), 2.5 * _k, true)
	var cr: float = fr * 0.42
	var ink := Color(0.12, 0.05, 0.02, 0.9)
	panel.draw_arc(knob, cr, 0.0, TAU, 28, ink, 3.0 * _k, true)
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		panel.draw_line(knob + d * cr * 0.45, knob + d * cr * 1.65, ink, 3.0 * _k, true)

## As letras grandes (DUPLO!, PRIMEIRO SANGUE…): saltam ao aparecer e desvanecem no fim.
func _draw_banner(s: Vector2, font: Font, title: Font, below: float = 0.0) -> void:
	if _banner_t <= 0.0:
		return
	var age: float = BANNER_TIME - _banner_t
	var pop: float = 1.0 + 0.4 * maxf(0.0, 1.0 - age / 0.14)
	var ba: float = clampf(_banner_t / 0.35, 0.0, 1.0)
	var by: float = maxf(s.y * 0.30, below + 70 * _k)
	_outlined(Vector2(s.x * 0.5, by), _banner, int(52 * _k * pop), Color(_banner_color, ba), title)
	if _banner_sub != "":
		_outlined(Vector2(s.x * 0.5, by + 34 * _k), _banner_sub, _fit(font, _banner_sub, int(20 * _k), s.x - 60 * _k), Color(1, 1, 1, ba), font)

## Uma fatia de círculo (de cima, no sentido dos ponteiros): a recarga dos poderes.
func _pie(c: Vector2, r: float, frac: float, color: Color) -> void:
	var f: float = clampf(frac, 0.0, 0.999)
	var n: int = maxi(3, int(40.0 * f))
	var pts := PackedVector2Array([c])
	for i in n + 1:
		var a: float = -PI * 0.5 + TAU * f * float(i) / float(n)
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	panel.draw_colored_polygon(pts, color)

## As beiras do ecrã a vermelho (do vermelho na beira ao transparente para dentro).
func _edges(s: Vector2) -> void:
	var hp: float = clampf(float(player.health) / maxf(float(player.max_health()), 1.0), 0.0, 1.0)
	var low: float = 0.0
	if bool(player.alive) and hp < 0.35:
		low = 0.18 + (0.35 - hp) / 0.35 * (0.45 + 0.25 * sin(_clock * 6.0))
	var a: float = clampf(maxf(low, _hurt * 0.5), 0.0, 0.65)
	if a <= 0.01:
		return
	var red := Color(0.85, 0.05, 0.05, a)
	var clear := Color(0.85, 0.05, 0.05, 0.0)
	var w: float = 0.17 * s.y
	panel.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x - w, w), Vector2(w, w)]), PackedColorArray([red, red, clear, clear]))
	panel.draw_polygon(PackedVector2Array([Vector2(0, s.y), Vector2(w, s.y - w), Vector2(s.x - w, s.y - w), Vector2(s.x, s.y)]), PackedColorArray([red, clear, clear, red]))
	panel.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, w), Vector2(w, s.y - w), Vector2(0, s.y)]), PackedColorArray([red, clear, clear, red]))
	panel.draw_polygon(PackedVector2Array([Vector2(s.x, 0), Vector2(s.x, s.y), Vector2(s.x - w, s.y - w), Vector2(s.x - w, w)]), PackedColorArray([red, red, clear, clear]))

## A marca da MARCA DO CAÇADOR: um losango vermelho ao lado da vida.
func _mark_icon(at: Vector2) -> void:
	var r: float = 8.0 * _k
	var pts := PackedVector2Array([at + Vector2(0, -r), at + Vector2(r, 0), at + Vector2(0, r), at + Vector2(-r, 0)])
	panel.draw_colored_polygon(pts, Color("ff4757"))
	var outline := pts.duplicate()
	outline.append(pts[0])
	panel.draw_polyline(outline, Color(1, 1, 1, 0.9), 1.5 * _k, true)

## A coroa dourada por cima do líder com o prémio na cabeça (e quanto vale).
func _crown(at: Vector2, font: Font) -> void:
	var w: float = 30.0 * _k
	var h: float = 18.0 * _k
	var gold := Color("ffd23f")
	var bob: Vector2 = Vector2(0, sin(_clock * 4.0) * 2.0 * _k)
	var pts := PackedVector2Array([Vector2(-0.5, 0.5), Vector2(-0.5, -0.3), Vector2(-0.25, 0.05), Vector2(0, -0.5), Vector2(0.25, 0.05), Vector2(0.5, -0.3), Vector2(0.5, 0.5)])
	for i in pts.size():
		pts[i] = at + bob + Vector2(pts[i].x * w, pts[i].y * h)
	panel.draw_colored_polygon(pts, gold)
	var outline := pts.duplicate()
	outline.append(pts[0])
	panel.draw_polyline(outline, Color(0.35, 0.2, 0.0, 0.9), 2.0 * _k, true)
	_outlined(at + bob + Vector2(0, -h * 0.6 - 3.0 * _k), "+%d" % bounty_coins, int(13 * _k), gold, font)

## As cartas de melhoria à escolha: três em cima, ao meio (o ícone, o nome e o que fazem); tocar numa
## escolhe-a. Devolve onde acabam (0 sem cartas).
func _draw_cards(s: Vector2, font: Font, title: Font) -> float:
	var kit = player.kit
	if kit == null or (kit.card_offer as Array).is_empty() or not bool(player.alive):
		return 0.0
	var offer: Array = kit.card_offer
	var ci: RID = panel.get_canvas_item()
	var cw: float = 196.0 * _k
	var ch: float = 96.0 * _k
	var gap: float = 12.0 * _k
	var total: float = offer.size() * cw + (offer.size() - 1) * gap
	var y: float = 132.0 * _k + _safe.y
	var x0: float = s.x * 0.5 - total * 0.5
	_outlined(Vector2(s.x * 0.5, y - 10 * _k), "ESCOLHE UMA MELHORIA", int(17 * _k), UiKit.SUN, title)
	for i in offer.size():
		var id: String = String(offer[i])
		var info: Dictionary = SiegeArsenal.card(id)
		var color := Color(String(info.get("color", "ffffff")))
		var rc := Rect2(Vector2(x0 + i * (cw + gap), y), Vector2(cw, ch))
		rc = rc.grow(2.0 * _k * sin(_clock * 5.0 + i))
		UiKit.flat(Color(0.035, 0.045, 0.085, 0.93), color.lightened(0.15), int(12 * _k)).draw(ci, rc)
		var head := Rect2(rc.position + Vector2(3, 3) * _k, Vector2(rc.size.x - 6 * _k, 32 * _k))
		UiKit.flat(color.darkened(0.2), Color.TRANSPARENT, int(10 * _k)).draw(ci, head)
		var icon = _card_icons.get(id)
		var tx: float = head.position.x + 8 * _k
		if icon != null:
			panel.draw_texture_rect(icon, Rect2(Vector2(tx, head.position.y + 3 * _k), Vector2(26, 26) * _k), false)
			tx += 32 * _k
		var cname: String = String(info.get("name", id)).to_upper()
		panel.draw_string(title, Vector2(tx, head.position.y + 23 * _k), cname, HORIZONTAL_ALIGNMENT_LEFT, -1, _fit(title, cname, int(17 * _k), head.end.x - tx - 6 * _k), Color.WHITE)
		panel.draw_multiline_string(font, Vector2(rc.position.x + 10 * _k, head.end.y + 20 * _k), String(info.get("about", "")), HORIZONTAL_ALIGNMENT_CENTER, rc.size.x - 20 * _k, int(14 * _k), 3, Color(0.94, 0.96, 1.0))
		_hits.append({"rect": rc, "id": "card:%d" % i})
	return y + ch

func _stick(c: Vector2, v: Vector2, color: Color) -> void:
	var r: float = STICK * _k
	panel.draw_circle(c, r, Color(0.05, 0.06, 0.11, 0.35))
	panel.draw_arc(c, r, 0.0, TAU, 48, Color(color, 0.6), 3.0 * _k, true)
	panel.draw_circle(c + v * r, r * 0.42, Color(color, 0.85))

## Texto ao meio com contorno escuro (lê-se em cima do chão claro do ferro-velho).
func _outlined(at: Vector2, text: String, size: int, color: Color, font: Font) -> void:
	var w: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var p := Vector2(at.x - w * 0.5, at.y)
	panel.draw_string_outline(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, maxi(int(size * 0.22), 3), Color(0, 0, 0, 0.7 * color.a))
	panel.draw_string(font, p, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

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
	_hint_ring.visible = false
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
	_draw_banner(s, font, title)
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
