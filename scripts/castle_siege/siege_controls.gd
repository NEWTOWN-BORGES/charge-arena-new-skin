extends CanvasLayer
## Controlos do Castle Siege, para jogar na horizontal.
##
## Ecrã tátil: joystick à esquerda (aparece onde se pousa o dedo e segue-o; empurrado para lá
## da borda, para a frente, corre), arrastar no resto do ecrã para olhar, e os botões DISPARAR
## (manter = a eito; arrastar o dedo nele também mexe a mira), as duas ABILIDADES (com a espera
## a esvaziar), a ULTIMATE (o anel enche com a carga e acende quando está pronta) — que se lançam
## como no Wild Rift: tocar lança já; manter mostra no chão onde vai cair (círculo, linha azul,
## leque), arrastar o mesmo dedo aponta, largar lança, e levar o dedo a CANCELAR desiste —, SALTAR
## (manter = salto mais alto), AGACHAR (a correr: deslizar), CORRER (fica ligado), CÂMARA
## (1ª/3ª pessoa), LOJA e SAIR. Em cima, ao meio: a moeda da partida (tijolos), que salta a
## cada tijolo partido. Teclado e rato: WASD/setas, Shift, Espaço, C/Ctrl, V, clique esquerdo
## dispara, Q e E as abilidades e F a ultimate (segurar aponta, largar lança, botão direito
## desiste), B a loja, e o rato para olhar (clica para o prender, Esc solta). Por cima de tudo: a mira, que abre ao mover, e as linhas de velocidade
## a correr e a deslizar.
##
## Corrida travada: empurrar o joystick até ao máximo para cima (acende o cadeado) e largar —
## o robô fica a correr sozinho; tocar outra vez no joystick desliga. Os botões mudam-se de
## sítio e de tamanho no EDITAR BOTÕES do ecrã de escolha (modo de edição: arrastar um botão
## move-o, − e + mudam-lhe o tamanho, REPOR volta ao de origem); fica guardado no telemóvel.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")
const SiegeShop = preload("res://scripts/castle_siege/siege_shop.gd")
const SiegeArsenal = preload("res://scripts/castle_siege/siege_arsenal.gd")
const SiegeOverload = preload("res://scripts/castle_siege/siege_overload.gd")

signal exit_requested
signal edit_done

const STICK_RADIUS := 78.0
const KNOB_RADIUS := 34.0
const STICK_DEADZONE := 0.12
const STICK_RUN := 1.12            # para lá da borda (× raio) e para a frente = correr
const STICK_LOCK := 1.56           # até ao máximo para cima (× raio) = acende o cadeado da corrida travada
const LAYOUT_PATH := "user://castle_siege_botoes.cfg"
const EDIT_IDS := ["stick", "fire", "aim", "jump", "crouch", "ability0", "ability1", "ultimate", "gear", "sprint", "camera", "shop", "exit", "pass"]
const EDIT_NAMES := {"ability0": "ABILIDADE 1", "ability1": "ABILIDADE 2", "ultimate": "ULTIMATE", "stick": "MOVER", "gear": "EQUIPAMENTO"}
const STICK_FOLLOW := 1.6          # mais longe do que isto, a base vem atrás do dedo
const LOOK_SENSITIVITY := 3.2      # radianos por altura de ecrã arrastada
const MOUSE_SENSITIVITY := 0.0024  # radianos por píxel
const TOUCH_GLASS := Color(0.06, 0.08, 0.14, 0.34)
const TOUCH_RIM := Color(1, 1, 1, 0.55)
const ACCENT := Color("ffcf4a")
const DESKTOP_BUTTONS := ["exit", "camera", "shop", "ability0", "ability1", "ultimate", "gear", "card0", "card1", "card2", "pass"]
const KEYS := {"ability0": "Q", "ability1": "E", "ultimate": "F", "shop": "B", "gear": "G", "card0": "1", "card1": "2", "card2": "3"}
const CANCEL_RADIUS := 44.0
const BUFF_NAMES := {"rapid": "METRALHA", "ghost": "FANTASMA", "magnet": "ÍMAN", "pierce": "PERFURANTE", "ricochet": "RICOCHETE", "surge": "SOBRECARGA"}

var player
var shop                     # a loja (SiegeShop): enquanto aberta, os controlos não mexem
var nexus_radar = null

func _has_nexus_map() -> bool:
	return overload != null and overload.view.map_id == "nexus" and not spectator and overload.carrier == player and overload.state == SiegeOverload.CARRIED

func _physics_process(dt: float) -> void:
	if _has_nexus_map():
		if nexus_radar == null:
			nexus_radar = preload("res://scripts/castle_siege/nexus_minimap.gd").new()
		nexus_radar.update(overload.view, player, dt, _clock)
	elif nexus_radar != null and nexus_radar.scan_after != 0:
		nexus_radar.release()

var overload = null          # a SOBRECARGA (SiegeOverload): a Carga, os núcleos e o PASSAR
var aim                      # a mira no chão (SiegeAim)
var touch_mode: bool = false
var panel: Control

var _stick_finger: int = -1
var _stick_origin := Vector2.ZERO
var _stick_pos := Vector2.ZERO
var _stick_run: bool = false
var _look_finger: int = -1
var _look_last := Vector2.ZERO
var _button_fingers: Dictionary = {}
var _pressed: Dictionary = {}
var _sprint_latched: bool = false
var _buttons: Array = []
var _font: Font
var _font_title: Font
var _clock := 0.0
var _icons: Dictionary = {}
var _coin_bump := 0.0
var _coins_shown := 0
var _toast := ""
var _toast_t := 0.0
var _denied: Dictionary = {}
var _aim_button := ""        # a abilidade (ou a ultimate) a ser apontada
var _aim_finger := -1
var editing: bool = false         # a mudar os botões de sítio e de tamanho
var feed: bool = true             # false: os controlos só se desenham (um bot joga por quem joga)
var auto_fire: bool = false       # opção: dispara sozinho com a mira num inimigo
var fire_ads: bool = true          # opção: MIRAR AO DISPARAR (disparar e mirar ao mesmo tempo)
var _cards_area := Rect2()          # onde estão as cartas de melhoria (vazio sem cartas)
var spectator := false              # MODO ESPECTADOR: só a lista de abates e os avisos (do robô seguido)
var _card_fit_key := ""
var _card_fit_val := Vector2.ZERO
var free_mode: bool = false        # MODO LIVRE: aparece o botão VOAR
var _hitmark := 0.0               # a marca de acerto na mira (1 → 0)
var _hit_crit := false
var _hit_robot := false
var _killmark := 0.0
var layout: Dictionary = {}       # id → Vector3(x, y em fração do ecrã, escala)
# O ritmo de shooter: a lista de quem destruiu quem, os avisos de abate (DUPLO, TRIPLO,
# IMPARÁVEL…) e a carta de melhoria por escolher.
var _feed: Array = []             # [{"a", "a_team", "b", "b_team", "t"}]
var _banner := ""
var _banner_t := 0.0
var _banner_big := false
var _multi := 0
var _multi_t := 0.0
var _streak := 0
var _last_victim := ""
var _stick_r: float = STICK_RADIUS
var _stick_rest := Vector2(150, 570)
var _run_locked := false          # corrida travada (o robô corre sozinho)
var _lock_ready := false          # o dedo está no cadeado
var _edit_sel := ""
var _edit_finger := -1
var _edit_grab := Vector2.ZERO
var _edit_hits: Array = []

func setup(p_player) -> void:
	player = p_player
	var arena = player.get_parent()
	if not spectator and arena.get("map_id") == "nexus" and arena.overload != null:
		nexus_radar = preload("res://scripts/castle_siege/nexus_minimap.gd").new()
		nexus_radar.prepare(arena.nexus_layout)
	auto_fire = bool(load_options().get("auto_fire", false))
	fire_ads = bool(load_options().get("fire_ads", true))
	if player.weapon != null:
		player.weapon.auto_fire = auto_fire
		player.weapon.hit.connect(func(kind: String, crit: bool, _killed: bool) -> void:
			_hitmark = 1.0
			_hit_crit = crit
			_hit_robot = kind == "robot")
	if player.kit != null:
		player.kit.killed.connect(_on_kill)
	if player.has_signal("died"):
		player.died.connect(func(_p: Vector3, _f: Vector3) -> void:
			_streak = 0
			_multi = 0)
	if player.kit != null:
		_coins_shown = int(player.kit.coins)
		player.kit.coins_changed.connect(func(_coins: int, delta: int) -> void:
			if delta > 0:
				_coin_bump = 1.0)

## Alguém foi destruído: entra na lista (em cima, à esquerda) e, se fui eu, lembra-se o nome.
func kill_feed(killer, victim) -> void:
	if victim == null:
		return
	var by_me: bool = killer != null and killer == player
	_feed.push_front({"a": _who(killer) if killer != null and is_instance_valid(killer) else "", "a_team": int(killer.team) if killer != null and is_instance_valid(killer) else -1,
		"b": _who(victim), "b_team": int(victim.team), "t": 5.0, "mine": by_me or victim == player})
	if _feed.size() > 5:
		_feed.resize(5)
	if by_me:
		_last_victim = _who(victim)

func _who(r) -> String:
	if r == player and not spectator:
		return "TU"
	return String(Skins.CATALOG[clampi(int(r.skin), 0, Skins.CATALOG.size() - 1)].name).to_upper()

## Um abate meu: a marca na mira, o aviso (ELIMINASTE…, ou DUPLO, TRIPLO, EM SÉRIE…) e a música.
func _on_kill() -> void:
	_killmark = 1.0
	_multi = _multi + 1 if _multi_t > 0.0 else 1
	_multi_t = 4.5
	_streak += 1
	var text := ""
	if _multi == 2:
		text = "ABATE DUPLO!"
	elif _multi == 3:
		text = "ABATE TRIPLO!"
	elif _multi >= 4:
		text = "MASSACRE!"
	elif _streak == 3:
		text = "EM SÉRIE!"
	elif _streak == 5:
		text = "IMPARÁVEL!"
	elif _streak >= 8 and _streak % 4 == 0:
		text = "LENDÁRIO!"
	var view = get_parent()
	if text != "":
		_banner = text
		_banner_big = true
		_banner_t = 1.9
		if view != null and view.get("audio") != null:
			view.audio.play("k:jingles_HIT13", -5.0, 1.12)
	else:
		if spectator:
			_banner = ("%s ABATEU %s" % [_who(player), _last_victim]) if _last_victim != "" else "ABATE!"
		else:
			_banner = ("ELIMINASTE %s" % _last_victim) if _last_victim != "" else "ABATE!"
		_banner_big = false
		_banner_t = 1.4

## Uma mensagem curta em cima, ao meio (2 segundos).
func toast(text: String) -> void:
	_toast = text
	_toast_t = 2.2

func _ready() -> void:
	layer = 11 if editing else 5
	layout = load_layout()
	_font = UiKit.strong_font()
	_font_title = UiKit.title_font()
	panel = Control.new()
	panel.name = "Controlos"
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.draw.connect(_draw_panel)
	add_child(panel)
	touch_mode = DisplayServer.is_touchscreen_available()

# ---------------------------------------------------------------- entrada

func _input(event: InputEvent) -> void:
	if spectator:
		return
	if editing:
		_edit_input(event)
		return
	# Ainda a carregar (o ecrã do carregamento por cima): os toques ainda não são da partida
	# (um toque no SAIR, escondido por baixo, saía do modo).
	if get_parent() != null and get_parent().get("loading") != null:
		return
	if player == null or (shop != null and shop.is_open):
		return
	if nexus_radar != null and _has_nexus_map():
		var toggle: bool = event is InputEventKey and event.keycode == KEY_M and event.pressed and not event.echo
		if event is InputEventScreenTouch and event.pressed:
			toggle = nexus_radar.bounds(panel.size).has_point(event.position)
		if toggle:
			nexus_radar.show_route = not nexus_radar.show_route
			get_viewport().set_input_as_handled()
			return
	if event is InputEventScreenTouch:
		touch_mode = true
		_touch(event)
	elif event is InputEventScreenDrag:
		_drag(event)
	elif not touch_mode:
		_desktop(event)

func _touch(e: InputEventScreenTouch) -> void:
	var p: Vector2 = e.position
	if e.pressed:
		var id: String = _button_at(p)
		if id != "":
			_button_fingers[e.index] = id
			_press(id)
			if id == "fire":
				_look_last = p
			elif id == _aim_button:
				_aim_finger = e.index
				_look_last = p
		elif p.x < panel.size.x * 0.42 and _stick_finger == -1:
			_run_locked = false
			_stick_finger = e.index
			_stick_origin = _clamp_origin(p)
			_stick_pos = p
		elif _look_finger == -1:
			_look_finger = e.index
			_look_last = p
	else:
		if _button_fingers.has(e.index):
			_release(String(_button_fingers[e.index]))
			_button_fingers.erase(e.index)
		if e.index == _stick_finger:
			_stick_finger = -1
			_stick_run = false
			_run_locked = _lock_ready
			_lock_ready = false
		if e.index == _look_finger:
			_look_finger = -1

func _drag(e: InputEventScreenDrag) -> void:
	if e.index == _stick_finger:
		_stick_pos = e.position
		var off: Vector2 = _stick_pos - _stick_origin
		if off.length() > _stick_r * STICK_FOLLOW:
			_stick_origin = _stick_pos - off.normalized() * _stick_r * STICK_FOLLOW
			off = _stick_pos - _stick_origin
		_lock_ready = off.y < -_stick_r * STICK_LOCK and absf(off.x) < _stick_r * 0.9
	elif e.index == _look_finger or e.index == _aim_finger or String(_button_fingers.get(e.index, "")) == "fire":
		# A mira mexe-se a arrastar no ecrã — e também a arrastar o dedo que dispara ou que
		# aponta uma abilidade (e esse, em CANCELAR, desiste).
		var d: Vector2 = e.position - _look_last
		_look_last = e.position
		# Curva de resposta (gestos pequenos mais finos, grandes mais rápidos), a fricção da mira
		# em cima de um inimigo e mais devagar a MIRAR.
		var curve: float = 0.75 + 0.5 * clampf(d.length() / 24.0, 0.0, 1.0)
		var assist: float = player.weapon.friction() if player.weapon != null else 1.0
		var k: float = LOOK_SENSITIVITY / maxf(panel.size.y, 1.0) * curve * assist * lerpf(1.0, Config.AIM_LOOK, float(player.ads))
		player.intent.add_look(d * k)
		if e.index == _aim_finger and aim != null:
			aim.cancelling = e.position.distance_to(_cancel_center()) <= CANCEL_RADIUS + 8.0

func _desktop(event: InputEvent) -> void:
	if event is InputEventKey and not event.pressed:
		# Largar Q, E ou F lança o que estava a ser apontado.
		var released: String = {KEY_Q: "ability0", KEY_E: "ability1", KEY_F: "ultimate"}.get(event.physical_keycode, "")
		if released != "" and released == _aim_button:
			_finish_aim()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and _aim_button != "":
		_finish_aim(true)
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.aiming = not bool(player.aiming)   # botão direito: MIRAR
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		player.intent.fire_held = false
	elif event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			var id: String = _button_at(event.position)
			if id != "":
				_press(id)
				_release(id)
			else:
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_LEFT and _aim_button != "":
			_finish_aim()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			player.intent.fire_held = true
	elif event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.intent.add_look(event.screen_relative * MOUSE_SENSITIVITY * lerpf(1.0, Config.AIM_LOOK, float(player.ads)))
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_SPACE:
				player.intent.press_jump()
			KEY_C, KEY_CTRL:
				player.intent.press_crouch()
			KEY_V:
				player.intent.press_camera()
			KEY_R:
				if overload != null and player.carrying:
					overload.request_pass(player)
			KEY_G:
				if free_mode:
					_press("fly")
				else:
					_press("gear")
			KEY_1, KEY_2, KEY_3:
				_press("card%d" % (int(event.physical_keycode) - KEY_1))
			KEY_Q:
				_press("ability0")
			KEY_E:
				_press("ability1")
			KEY_F:
				_press("ultimate")
			KEY_B, KEY_TAB:
				_press("shop")
			KEY_ESCAPE:
				player.intent.fire_held = false
				if _aim_button != "":
					_finish_aim(true)
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _press(id: String) -> void:
	_pressed[id] = true
	match id:
		"pass":
			if overload != null:
				overload.request_pass(player)
		"fire":
			player.intent.fire_held = true
			player.fire_aim = fire_ads   # dispara e mira ao mesmo tempo
		"ability0", "ability1", "ultimate":
			_begin_aim(id)
		"gear":
			player.intent.cast(3, {})
		"card0", "card1", "card2":
			var offer: Array = player.kit.card_offer if player.kit != null else []
			var k: int = int(id.right(1))
			if k < offer.size():
				player.kit.pick_card(String(offer[k]))
		"shop":
			if shop != null:
				_release_all()
				shop.open()
		"jump":
			player.intent.press_jump()
			player.intent.jump_held = true
		"crouch":
			if bool(player.flying):
				player.intent.crouch_held = true   # a voar: desce enquanto se carrega
			else:
				player.intent.crouch_toggle = not player.intent.crouch_toggle
				player.intent.press_crouch()
		"fly":
			player.flying = not bool(player.flying)
			player.intent.crouch_toggle = false
		"sprint":
			_sprint_latched = not _sprint_latched
		"camera":
			player.intent.press_camera()
		"aim":
			player.aiming = not bool(player.aiming)
		"exit":
			exit_requested.emit()

func _release(id: String) -> void:
	_pressed.erase(id)
	if id == "jump":
		player.intent.jump_held = false
	elif id == "crouch" and bool(player.flying):
		player.intent.crouch_held = false
	elif id == "fire":
		player.intent.fire_held = false
		player.fire_aim = false
	elif id == _aim_button:
		_finish_aim()

static func _slot_of(id: String) -> int:
	return 2 if id == "ultimate" else (0 if id == "ability0" else 1)

## Carregar numa abilidade (ou na ultimate): se não tiver mira, sai logo; se tiver, começa a
## apontar (a mira aparece no chão) e sai quando se largar o botão.
func _begin_aim(id: String) -> void:
	var kit = player.kit
	if kit == null:
		return
	var slot: int = _slot_of(id)
	var power: String = kit.ultimate if slot == 2 else String(kit.slots[slot])
	var ready: bool = kit.ult_ready() if slot == 2 else kit.ready(slot)
	if not ready:
		_denied[id] = 0.35
		return
	if aim == null or String(SiegePowers.cast(power).get("shape", "self")) == "self":
		player.intent.cast(slot)
		return
	if _aim_button != "":
		_finish_aim(true)
	_aim_button = id
	aim.show_for(power)

## Larga o botão: lança onde a mira mostra (ou desiste, em CANCELAR).
func _finish_aim(cancel: bool = false) -> void:
	if _aim_button == "":
		return
	var slot: int = _slot_of(_aim_button)
	if aim != null:
		if not cancel and not aim.cancelling:
			player.intent.cast(slot, aim.current_target())
		aim.hide_aim()
	_aim_button = ""
	_aim_finger = -1

## Onde fica o CANCELAR enquanto se aponta: em cima, por cima dos botões das abilidades.
func _cancel_center() -> Vector2:
	return Vector2(panel.size.x - 0.42 * unit(panel.size), 0.13 * unit(panel.size))

## A medida dos botões: a altura do ecrã deitado (no máximo a de um ecrã 16:9 com esta largura).
static func unit(s: Vector2) -> float:
	return minf(s.y, s.x * 0.5625)

## Larga todos os dedos (ao abrir a loja).
func _release_all() -> void:
	if _aim_button != "":
		_finish_aim(true)
	_button_fingers.clear()
	_pressed.clear()
	_stick_finger = -1
	_look_finger = -1
	_stick_run = false
	_run_locked = false
	_lock_ready = false
	if player != null:
		player.intent.release_all()

## A base do joystick não fica colada à borda do ecrã.
func _clamp_origin(p: Vector2) -> Vector2:
	var m: float = _stick_r + 18.0
	return Vector2(clampf(p.x, m, panel.size.x - m), clampf(p.y, m, panel.size.y - m))

func _button_at(p: Vector2) -> String:
	for k in range(_buttons.size() - 1, -1, -1):
		var b: Dictionary = _buttons[k]
		if not touch_mode and not (b.id in DESKTOP_BUTTONS):
			continue
		if b.has("rect"):
			if (b.rect as Rect2).grow(6.0).has_point(p):
				return String(b.id)
		elif p.distance_to(b.c) <= float(b.r) + 10.0:
			return String(b.id)
	return ""

# ---------------------------------------------------------------- cada frame

func _process(dt: float) -> void:
	_clock += dt
	_banner_t = maxf(_banner_t - dt, 0.0)
	_multi_t = maxf(_multi_t - dt, 0.0)
	for e in _feed.duplicate():
		e.t = float(e.t) - dt
		if float(e.t) <= 0.0:
			_feed.erase(e)
	_hitmark = move_toward(_hitmark, 0.0, dt * 5.0)
	_killmark = move_toward(_killmark, 0.0, dt * 1.4)
	_coin_bump = move_toward(_coin_bump, 0.0, dt * 4.0)
	_toast_t = maxf(_toast_t - dt, 0.0)
	for id in _denied.keys():
		_denied[id] = float(_denied[id]) - dt
		if float(_denied[id]) <= 0.0:
			_denied.erase(id)
	if player != null and player.kit != null:
		# O contador corre até à moeda que se tem (depressa, mas vê-se a subir).
		var target: int = int(player.kit.coins)
		var step: int = maxi(1, ceili(absf(target - _coins_shown) * minf(dt * 9.0, 1.0)))
		_coins_shown = target if absi(target - _coins_shown) <= step else _coins_shown + step * signi(target - _coins_shown)
	_layout()
	if player != null and feed and (shop == null or not shop.is_open):
		_feed_intent()
	panel.queue_redraw()

func _feed_intent() -> void:
	var intent = player.intent
	var move := Vector2.ZERO
	var keys_sprint := false
	if not touch_mode:
		if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
			move.y += 1.0
		if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
			move.y -= 1.0
		if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
			move.x += 1.0
		if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
			move.x -= 1.0
		move = move.limit_length(1.0)
		keys_sprint = Input.is_physical_key_pressed(KEY_SHIFT)
		intent.jump_held = Input.is_physical_key_pressed(KEY_SPACE)
		intent.crouch_held = Input.is_physical_key_pressed(KEY_C) or Input.is_physical_key_pressed(KEY_CTRL)
	elif _stick_finger != -1:
		var off: Vector2 = _stick_pos - _stick_origin
		var n: Vector2 = Vector2(off.x, -off.y) / _stick_r
		var mag: float = n.length()
		if mag > STICK_DEADZONE:
			move = n.normalized() * clampf((mag - STICK_DEADZONE) / (1.0 - STICK_DEADZONE), 0.0, 1.0)
		_stick_run = off.length() > _stick_r * STICK_RUN and move.y > 0.6
	elif _run_locked:
		if not bool(player.alive):
			_run_locked = false
		else:
			move = Vector2(0, 1)
			_stick_run = true
	if move.length() < 0.05:
		_sprint_latched = _sprint_latched and touch_mode and _stick_finger != -1
	intent.move = move
	intent.sprint = keys_sprint or _stick_run or (_sprint_latched and move.y > 0.35)

func _layout() -> void:
	if spectator:
		_buttons = []
		_cards_area = Rect2()
		return
	_buttons = _defaults(panel.size)
	var s: Vector2 = panel.size
	if free_mode:
		var h: float = unit(s)
		_buttons.append({"id": "fly", "c": Vector2(s.x - 0.09 * h, 0.22 * h), "r": 0.055 * h, "label": "VOAR"})
	if editing or (overload != null and player != null and player.carrying):
		var h: float = unit(s)
		_buttons.append({"id": "pass", "c": Vector2(s.x - 0.30 * h, s.y - 0.09 * h), "r": 0.062 * h, "label": "PASSAR" if touch_mode or editing else "PASSAR [R]"})
	for b in _buttons:
		var o = layout.get(String(b.id))
		if o is Vector3:
			b.c = Vector2(o.x * s.x, o.y * s.y)
			b.r = float(b.r) * o.z
	# O entalhe da câmara (no Redmi 15C, uma gota num dos lados com o telemóvel deitado): nenhum
	# botão fica por baixo dele, nem os mudados no editor dos botões.
	var safe: Vector4 = UiKit.safe_margins(s)
	if safe != Vector4.ZERO:
		for b in _buttons:
			b.c = _shift_safe(b.c, float(b.r), s, safe)
	# As cartas de melhoria à escolha: três em cima, grandes, no espaço livre entre os botões
	# (tocar numa escolhe-a). Vêm depois dos botões, para se saber onde eles ficaram.
	_cards_area = Rect2()
	if not editing and player != null and player.kit != null and not (player.kit.card_offer as Array).is_empty():
		var offer: Array = player.kit.card_offer
		var rects: Array = _card_rects(s, offer.size())
		var fit: Vector2 = _card_fit(offer, rects[0])
		for k in rects.size():
			var rc: Rect2 = rects[k]
			rc.size.y = fit.y
			_buttons.append({"id": "card%d" % k, "c": rc.get_center(), "r": rc.size.x * 0.5, "rect": rc, "fs": int(fit.x), "label": ""})
			_cards_area = rc if k == 0 else _cards_area.merge(rc)
	var st = layout.get("stick")
	_stick_rest = Vector2(st.x * s.x, st.y * s.y) if st is Vector3 else Vector2(0.3 * unit(s), s.y - 0.3 * unit(s))
	_stick_r = 0.115 * unit(s) * (st.z if st is Vector3 else 1.0)
	if safe != Vector4.ZERO:
		_stick_rest = _shift_safe(_stick_rest, _stick_r, s, safe)

## Um botão de raio `r` em `c`, longe do entalhe: a faixa de fora do lado do entalhe (os 40% da
## beira) desliza toda por igual (os botões não se juntam uns aos outros; os do meio, como a LOJA,
## ficam onde estão) e, se mesmo assim faltar, fica à beira da zona segura.
static func _shift_safe(c: Vector2, r: float, s: Vector2, safe: Vector4) -> Vector2:
	var x: float = c.x
	if c.x < s.x * 0.4:
		x += safe.x
	elif c.x > s.x * 0.6:
		x -= safe.z
	return Vector2(clampf(x, safe.x + r, maxf(safe.x + r, s.x - safe.z - r)), clampf(c.y, safe.y + r, maxf(safe.y + r, s.y - safe.w - r)))

## Onde ficam as cartas de melhoria: uma fila em cima, entre as barras dos castelos e a mira do
## meio, no espaço livre entre os botões da esquerda e os da direita (não tapam nenhum). Num
## ecrã largo ficam maiores; ao meio sempre que cabem.
func _card_rects(s: Vector2, n: int) -> Array:
	var h: float = unit(s)
	var top: float = maxf(0.225 * h, 150.0)
	var bottom: float = minf(maxf(0.47 * h, top + 0.245 * h), s.y * 0.5 - 0.03 * h)
	var lo: float = 0.03 * h
	var hi: float = s.x - 0.03 * h
	for b in _buttons:
		var c: Vector2 = b.c
		var r: float = float(b.r)
		if c.y + r < top or c.y - r > bottom:
			continue
		if c.x < s.x * 0.5:
			lo = maxf(lo, c.x + r + 0.02 * h)
		else:
			hi = minf(hi, c.x - r - 0.02 * h)
	var gap: float = 0.025 * h
	var w: float = clampf((hi - lo - gap * (n - 1)) / n, 0.27 * h, 0.42 * h)
	var total: float = w * n + gap * (n - 1)
	var x0: float = s.x * 0.5 - total * 0.5
	x0 = clampf(x0, lo, hi - total) if hi - total >= lo else (lo + hi - total) * 0.5
	var out: Array = []
	for k in n:
		out.append(Rect2(Vector2(x0 + k * (w + gap), top), Vector2(w, bottom - top)))
	return out

## A letra do texto das cartas e a altura que precisam (as três iguais): a maior letra que cabe
## no espaço que há, e só a altura que o texto pede (sem cartas vazias a tapar o jogo).
func _card_fit(offer: Array, room: Rect2) -> Vector2:
	var u: float = unit(panel.size) / 720.0
	var foot: bool = not touch_mode
	for id in offer:
		foot = foot or player.kit.count(String(id)) > 0
	var key: String = "%s|%d|%d|%s" % [",".join(offer), int(room.size.x), int(room.size.y), foot]
	if key == _card_fit_key:
		return _card_fit_val
	var head: float = card_head(u)
	var fit := Vector2(round(15.0 * u), room.size.y)
	for size in [21, 20, 19, 18, 17, 16, 15]:
		var ds: int = int(round(float(size) * u))
		var tallest: float = 0.0
		for id in offer:
			var about: String = String(SiegeArsenal.card(String(id)).get("about", ""))
			tallest = maxf(tallest, _font.get_multiline_string_size(about, HORIZONTAL_ALIGNMENT_CENTER, room.size.x - 20.0 * u, ds).y)
		var need: float = head + 10.0 * u + tallest + (38.0 if foot else 14.0) * u
		if need <= room.size.y:
			fit = Vector2(ds, need)
			break
	_card_fit_key = key
	_card_fit_val = fit
	return fit

## A faixa de cima das cartas de melhoria (com o nome).
static func card_head(u: float) -> float:
	return 46.0 * u

## Onde ficam os botões de origem (antes de cada um os mudar), pensados para os polegares com o
## telemóvel deitado. Tudo em frações da altura do ecrã (h), para ter o mesmo tamanho em
## qualquer telemóvel. O polegar direito pousa no canto de baixo (T ≈ 0,05 h da direita, 0,03 h
## de baixo): o DISPARAR (o maior) fica onde ele cai sem esforço, a ~0,4 h de T na diagonal; o
## MIRAR mesmo ao lado (usa-se com o disparo); os outros num arco a ~0,66 h de T, do mais usado
## (SALTAR, em baixo) ao menos usado (ULTIMATE, em cima). O polegar esquerdo fica com o
## joystick (em qualquer sítio da metade esquerda) e o CORRER logo acima. SAIR, LOJA e CÂMARA,
## que quase não se usam, nos cantos de cima.
func _defaults(s: Vector2) -> Array:
	var h: float = unit(s)
	return [
		{"id": "fire", "c": Vector2(s.x - 0.33 * h, s.y - 0.31 * h), "r": 0.12 * h, "label": "DISPARAR"},
		{"id": "aim", "c": Vector2(s.x - 0.13 * h, s.y - 0.37 * h), "r": 0.075 * h, "label": "MIRAR"},
		{"id": "jump", "c": Vector2(s.x - 0.70 * h, s.y - 0.17 * h), "r": 0.088 * h, "label": "SALTAR"},
		{"id": "crouch", "c": Vector2(s.x - 0.61 * h, s.y - 0.38 * h), "r": 0.072 * h, "label": "AGACHAR"},
		{"id": "ability0", "c": Vector2(s.x - 0.457 * h, s.y - 0.55 * h), "r": 0.08 * h, "label": ""},
		{"id": "ability1", "c": Vector2(s.x - 0.265 * h, s.y - 0.654 * h), "r": 0.08 * h, "label": ""},
		{"id": "ultimate", "c": Vector2(s.x - 0.10 * h, s.y - 0.72 * h), "r": 0.085 * h, "label": ""},
		{"id": "gear", "c": Vector2(s.x - 0.83 * h, s.y - 0.33 * h), "r": 0.066 * h, "label": ""},
		{"id": "sprint", "c": Vector2(0.16 * h, s.y - 0.68 * h), "r": 0.065 * h, "label": "CORRER"},
		{"id": "camera", "c": Vector2(s.x - 0.09 * h, 0.09 * h), "r": 0.055 * h, "label": "1ª/3ª"},
		{"id": "shop", "c": Vector2(s.x * 0.5 + 0.2 * h, 0.055 * h), "r": 0.045 * h, "label": "LOJA"},
		{"id": "exit", "c": Vector2(0.09 * h, 0.09 * h), "r": 0.055 * h, "label": "SAIR"},
	]

# ---------------------------------------------------------------- botões à medida

static func load_layout() -> Dictionary:
	var cfg := ConfigFile.new()
	var out: Dictionary = {}
	if cfg.load(LAYOUT_PATH) == OK:
		for id in EDIT_IDS:
			if not cfg.has_section_key("botoes", id):
				continue
			var v = cfg.get_value("botoes", id)
			if v is Vector3:
				out[id] = Vector3(clampf(v.x, 0.0, 1.0), clampf(v.y, 0.0, 1.0), clampf(v.z, 0.6, 1.8))
	return out

static func save_layout(data: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.load(LAYOUT_PATH)
	if cfg.has_section("botoes"):
		cfg.erase_section("botoes")
	for id in data:
		cfg.set_value("botoes", id, data[id])
	cfg.save(LAYOUT_PATH)

## As opções do modo (por agora: o tiro automático).
static func load_options() -> Dictionary:
	var cfg := ConfigFile.new()
	var out: Dictionary = {"auto_fire": false, "fire_ads": true, "map": "arena", "gemeo": false, "objetivo": "sobrecarga", "nexus_minutes": 10, "equipas": 3}
	if cfg.load(LAYOUT_PATH) == OK:
		for key in out:
			if cfg.has_section_key("opcoes", key):
				out[key] = cfg.get_value("opcoes", key)
	return out

static func save_option(key: String, value) -> void:
	var cfg := ConfigFile.new()
	cfg.load(LAYOUT_PATH)
	cfg.set_value("opcoes", key, value)
	cfg.save(LAYOUT_PATH)

func _edit_center(id: String) -> Vector2:
	if id == "stick":
		return _stick_rest
	for b in _buttons:
		if b.id == id:
			return b.c
	return panel.size * 0.5

func _edit_radius(id: String) -> float:
	if id == "stick":
		return _stick_r
	for b in _buttons:
		if b.id == id:
			return float(b.r)
	return 30.0

func _edit_scale(id: String) -> float:
	var o = layout.get(id)
	return o.z if o is Vector3 else 1.0

func _edit_place(id: String, c: Vector2, scale: float) -> void:
	var s: Vector2 = panel.size
	var r: float = _edit_radius(id)
	c = Vector2(clampf(c.x, r, s.x - r), clampf(c.y, r + 74.0, s.y - r))
	layout[id] = Vector3(c.x / s.x, c.y / s.y, clampf(scale, 0.6, 1.8))
	_layout()

func _edit_input(event: InputEvent) -> void:
	var p := Vector2.ZERO
	var index := 0
	var kind := ""
	if event is InputEventScreenTouch:
		p = event.position
		index = event.index
		kind = "down" if event.pressed else "up"
	elif event is InputEventScreenDrag:
		p = event.position
		index = event.index
		kind = "move"
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		p = event.position
		kind = "down" if event.pressed else "up"
	elif event is InputEventMouseMotion and event.device != InputEvent.DEVICE_ID_EMULATION:
		p = event.position
		kind = "move"
	else:
		return
	get_viewport().set_input_as_handled()
	if kind == "down":
		for h in _edit_hits:
			if (h.rect as Rect2).has_point(p):
				_edit_action(String(h.id))
				return
		var best := ""
		var best_d := INF
		for id in EDIT_IDS:
			var d: float = p.distance_to(_edit_center(id))
			if d <= _edit_radius(id) + 14.0 and d < best_d:
				best = id
				best_d = d
		if best != "":
			_edit_sel = best
			_edit_finger = index
			_edit_grab = p - _edit_center(best)
	elif kind == "move" and index == _edit_finger and _edit_sel != "":
		_edit_place(_edit_sel, p - _edit_grab, _edit_scale(_edit_sel))
	elif kind == "up" and index == _edit_finger:
		_edit_finger = -1

func _edit_action(id: String) -> void:
	match id:
		"minus", "plus":
			if _edit_sel != "":
				_edit_place(_edit_sel, _edit_center(_edit_sel), _edit_scale(_edit_sel) + (0.1 if id == "plus" else -0.1))
		"reset":
			layout = {}
			_layout()
		"save":
			save_layout(layout)
			editing = false
			edit_done.emit()

func _draw_edit() -> void:
	var s: Vector2 = panel.size
	panel.draw_rect(Rect2(Vector2.ZERO, s), Color(0.03, 0.05, 0.1, 1.0))
	for x in range(0, int(s.x), 80):
		panel.draw_line(Vector2(x, 0), Vector2(x, s.y), Color(1, 1, 1, 0.04), 1.0)
	for y in range(0, int(s.y), 80):
		panel.draw_line(Vector2(0, y), Vector2(s.x, y), Color(1, 1, 1, 0.04), 1.0)
	var all: Array = [{"id": "stick", "c": _stick_rest, "r": _stick_r, "label": "MOVER"}] + _buttons
	for b in all:
		var id: String = b.id
		var on: bool = id == _edit_sel
		var c: Vector2 = b.c
		var r: float = b.r
		panel.draw_circle(c, r, Color(ACCENT, 0.35) if on else TOUCH_GLASS)
		panel.draw_arc(c, r, 0, TAU, 40, ACCENT if on else TOUCH_RIM, 3.0 if on else 2.0, true)
		if id != "stick" and not id.begins_with("ability") and id != "ultimate":
			_icon(id, c, r)
		var name: String = String(EDIT_NAMES.get(id, b.label))
		_label(c + Vector2(0, r * 0.52 if id in ["fire", "jump", "crouch", "sprint", "camera", "shop", "exit"] else 5.0), name, 11 if r < 40 else 13, Color.WHITE)
	# A barra de cima: tamanho do escolhido, repor e guardar.
	_edit_hits.clear()
	var hint: String = "Arrasta um botão para o mudar de sítio" if _edit_sel == "" else "%s · tamanho %d%%" % [String(EDIT_NAMES.get(_edit_sel, _edit_sel)).replace("FIRE", "DISPARAR"), int(round(_edit_scale(_edit_sel) * 100.0))]
	_label(Vector2(s.x * 0.5, 92), hint, 15, Color(1, 1, 1, 0.85))
	var items: Array = [["minus", "−", 64.0], ["plus", "+", 64.0], ["reset", "REPOR", 130.0], ["save", "GUARDAR", 150.0]]
	var total: float = 0.0
	for it in items:
		total += float(it[2]) + 12.0
	var x: float = s.x * 0.5 - total * 0.5
	for it in items:
		var r := Rect2(Vector2(x, 14), Vector2(float(it[2]), 50))
		var gold: bool = it[0] == "save"
		panel.draw_rect(r, Color(0.1, 0.13, 0.22, 0.95))
		panel.draw_rect(r, ACCENT if gold else TOUCH_RIM, false, 2.5)
		_label(r.get_center() + Vector2(0, 6), String(it[1]), 26 if String(it[1]).length() == 1 else 17, ACCENT if gold else Color.WHITE)
		_edit_hits.append({"rect": r, "id": it[0]})
		x += float(it[2]) + 12.0

# ---------------------------------------------------------------- desenho

func _draw_panel() -> void:
	if editing:
		_draw_edit()
		return
	if player == null:
		return
	var s: Vector2 = panel.size
	if spectator:
		_draw_objective(s)
		_draw_feed(s)
		_draw_banner(s)
		return
	var centre: Vector2 = s * 0.5
	var alive: bool = bool(player.alive)
	if alive:
		_speed_lines(centre, s)
		if not bool(player.third_person):
			_crosshair(centre)
	_life_overlays(s)
	_draw_objective(s)
	if touch_mode and alive:
		_stick()
	for b in _buttons:
		if (touch_mode and alive) or b.id in DESKTOP_BUTTONS:
			if b.id in ["ability0", "ability1", "ultimate"]:
				_power_button(b)
			elif b.id == "gear":
				_gear_button(b)
			elif String(b.id).begins_with("card"):
				_card_button(b)
			else:
				_button(b)
				if b.id == "fire" and player.kit != null and String(player.kit.weapon) != "canhao":
					var st: Dictionary = SiegeArsenal.weapon(String(player.kit.weapon))
					_label(b.c + Vector2(0, -float(b.r) - 16.0), String(st.short), 13, Color(String(st.color)))
	_coins(s)
	_card_bar(s)
	_draw_feed(s)
	_draw_banner(s)
	if _aim_button != "" and alive:
		_cancel_zone()
	if alive:
		_health_bar(s)
		_buffs(s)
		if float(player.get("stunned")) > 0.0:
			_label(Vector2(s.x * 0.5, s.y * 0.5 - 70.0), "ATORDOADO", 26, Color("ffe066"))
	else:
		_death_overlay(s)
	if _toast_t > 0.0:
		var a: float = clampf(_toast_t / 0.4, 0.0, 1.0)
		var w: float = _font.get_string_size(_toast, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		panel.draw_rect(Rect2(s.x * 0.5 - w * 0.5 - 16, 76, w + 32, 34), Color(0.03, 0.04, 0.08, 0.7 * a))
		_label(Vector2(s.x * 0.5, 93), _toast, 18, Color(1, 1, 1, a))
	if float(player.respawn_flash) > 0.0:
		panel.draw_rect(Rect2(Vector2.ZERO, s), Color(1, 1, 1, 0.85 * float(player.respawn_flash)))
	if not touch_mode and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		var hint := "CLICA PARA JOGAR  ·  WASD mover  ·  CLIQUE disparar  ·  Q/E abilidades e F ultimate (segurar aponta, largar lança)  ·  B loja  ·  SHIFT correr  ·  ESPAÇO saltar  ·  C agachar  ·  V câmara"
		var w: float = _font.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		panel.draw_rect(Rect2(centre.x - w * 0.5 - 16, s.y - 58, w + 32, 34), Color(0.03, 0.04, 0.08, 0.6))
		panel.draw_string(_font, Vector2(centre.x - w * 0.5, s.y - 35), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color.WHITE)

## Dano: um clarão vermelho nas margens a cada golpe, a pulsar com pouca vida, e um arco à volta
## da mira a apontar de onde veio o tiro; ao renascer, as margens ficam azuis enquanto protegido.
func _life_overlays(s: Vector2) -> void:
	var age: float = float(player.hit_age)
	var frac: float = float(player.health) / float(player.max_health())
	var a: float = clampf(1.0 - age / 0.6, 0.0, 1.0) * 0.55
	if bool(player.alive) and frac < Config.LOW_HEALTH:
		a = maxf(a, 0.1 + (0.18 + 0.14 * sin(_clock * 6.0)) * (1.0 - frac / Config.LOW_HEALTH))
	if a > 0.01:
		_vignette(s, Color(0.85, 0.05, 0.08, a))
	if bool(player.alive) and float(player.shield) > 0.0:
		_vignette(s, Color(0.2, 0.85, 1.0, 0.22 * clampf(float(player.shield) / 0.5, 0.0, 1.0)))
	if bool(player.alive) and float(player.get("bubble_t")) > 0.0:
		_vignette(s, Color(0.3, 0.86, 1.0, 0.16 + 0.05 * sin(_clock * 8.0)))
	if age < 1.3 and bool(player.alive):
		var rel: Vector3 = player.global_transform.basis.transposed() * (player.hit_from - player.global_position)
		var ang: float = atan2(rel.x, -rel.z) - PI * 0.5
		var fade: float = clampf(1.0 - age / 1.3, 0.0, 1.0)
		panel.draw_arc(s * 0.5, 120.0, ang - 0.38, ang + 0.38, 24, Color(0.05, 0.0, 0.0, 0.5 * fade), 13.0, true)
		panel.draw_arc(s * 0.5, 120.0, ang - 0.38, ang + 0.38, 24, Color(1.0, 0.18, 0.14, 0.9 * fade), 8.0, true)

func _vignette(s: Vector2, col: Color) -> void:
	var w: float = minf(s.x, s.y) * 0.22
	var clear := Color(col, 0.0)
	panel.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(s.x, 0), Vector2(s.x - w, w), Vector2(w, w)]), PackedColorArray([col, col, clear, clear]))
	panel.draw_polygon(PackedVector2Array([Vector2(0, s.y), Vector2(w, s.y - w), Vector2(s.x - w, s.y - w), Vector2(s.x, s.y)]), PackedColorArray([col, clear, clear, col]))
	panel.draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, w), Vector2(w, s.y - w), Vector2(0, s.y)]), PackedColorArray([col, clear, clear, col]))
	panel.draw_polygon(PackedVector2Array([Vector2(s.x, 0), Vector2(s.x, s.y), Vector2(s.x - w, s.y - w), Vector2(s.x - w, w)]), PackedColorArray([col, col, clear, clear]))

## A vida, em baixo ao centro: verde, amarela e vermelha conforme baixa.
func _health_bar(s: Vector2) -> void:
	var w := 300.0
	var h := 16.0
	var at := Vector2(s.x * 0.5 - w * 0.5, s.y - 44.0)
	var frac: float = clampf(float(player.health) / float(player.max_health()), 0.0, 1.0)
	var col: Color = Color("4ade80").lerp(Color("ffcf4a"), clampf((0.7 - frac) / 0.4, 0.0, 1.0)).lerp(Color("ff3b3b"), clampf((0.35 - frac) / 0.25, 0.0, 1.0))
	panel.draw_rect(Rect2(at - Vector2(3, 3), Vector2(w + 6, h + 6)), Color(0.03, 0.04, 0.08, 0.62))
	if frac > 0.0:
		panel.draw_rect(Rect2(at, Vector2(w * frac, h)), col)
	var cross: Vector2 = at + Vector2(-18, h * 0.5)
	panel.draw_rect(Rect2(cross - Vector2(7, 2.5), Vector2(14, 5)), col)
	panel.draw_rect(Rect2(cross - Vector2(2.5, 7), Vector2(5, 14)), col)
	_label(at + Vector2(w * 0.5, h * 0.5 + 1.0), "%d" % ceili(float(player.health)), 14, Color.WHITE)
	if float(player.shield) > 0.0:
		_label(at + Vector2(w * 0.5, -14.0), "PROTEGIDO", 13, Color(0.5, 0.92, 1.0))

## Destruído: o ecrã escurece a vermelho, e conta o tempo até renascer na base.
func _death_overlay(s: Vector2) -> void:
	panel.draw_rect(Rect2(Vector2.ZERO, s), Color(0.25, 0.0, 0.02, 0.38))
	var title := "DESTRUÍDO"
	var size := 64
	var w: float = _font_title.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := Vector2(s.x * 0.5 - w * 0.5, s.y * 0.42)
	panel.draw_string_outline(_font_title, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 12, Color(0.06, 0.02, 0.04))
	panel.draw_string(_font_title, at, title, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("ff5a5a"))
	var secs: int = ceili(maxf(float(player.respawn_left), 0.0))
	var by = player.get("killer")
	var line := 46.0
	if by != null and is_instance_valid(by):
		var who: String = String(Skins.CATALOG[clampi(int(by.skin), 0, Skins.CATALOG.size() - 1)].name)
		_label(Vector2(s.x * 0.5, s.y * 0.42 + line), "ELIMINADO POR %s" % who, 24, Config.team_color(int(by.team)).lightened(0.25))
		line += 34.0
	_label(Vector2(s.x * 0.5, s.y * 0.42 + line), "Renasces na base em %d" % secs, 22, Color.WHITE)

## A mira: quatro traços que se afastam ao mover-se e no ar.
func _crosshair(c: Vector2) -> void:
	# Vermelha com um inimigo na mira (como no Halo e no Destiny); mais fechada a MIRAR.
	var on: bool = player.weapon != null and player.weapon.has_target()
	var tint: Color = Color("ff4a4a") if on else Color.WHITE
	var gap: float = (6.0 + 16.0 * float(player.spread())) * lerpf(1.0, 0.6, float(player.ads))
	var length := 9.0
	for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var a: Vector2 = c + d * gap
		var b: Vector2 = c + d * (gap + length)
		panel.draw_line(a, b, Color(0, 0, 0, 0.55), 4.0)
		panel.draw_line(a, b, tint, 2.0)
	panel.draw_circle(c, 2.4, Color(0, 0, 0, 0.55))
	panel.draw_circle(c, 1.4, tint)
	# A marca de acerto: um X que salta (branco; amarelo na cabeça; pequeno nos tijolos) e, no
	# abate, um X vermelho maior com ABATE.
	if _hitmark > 0.0:
		var pop: float = 1.0 + 0.35 * _hitmark
		var inner: float = (9.0 if _hit_robot else 7.0) * pop
		var outer: float = (17.0 if _hit_robot else 11.0) * pop
		var col: Color = (Color("ffd23f") if _hit_crit else Color.WHITE) if _hit_robot else Color(1, 1, 1, 0.7)
		col.a *= clampf(_hitmark * 1.6, 0.0, 1.0)
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var n: Vector2 = d.normalized()
			panel.draw_line(c + n * inner, c + n * outer, Color(0, 0, 0, col.a * 0.6), 4.5)
			panel.draw_line(c + n * inner, c + n * outer, col, 2.5)
	if _killmark > 0.0:
		var kc := Color(1.0, 0.25, 0.25, clampf(_killmark * 1.5, 0.0, 1.0))
		var big: float = 1.0 + 0.5 * _killmark
		for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
			var n: Vector2 = d.normalized()
			panel.draw_line(c + n * 12.0 * big, c + n * 26.0 * big, Color(0, 0, 0, kc.a * 0.6), 6.0)
			panel.draw_line(c + n * 12.0 * big, c + n * 26.0 * big, kc, 3.5)
		_label(c + Vector2(0, 52), "ABATE", 18, kc)

## Linhas de velocidade nas margens a correr e a deslizar.
func _speed_lines(c: Vector2, s: Vector2) -> void:
	var speed: float = float(player.horizontal_speed())
	var k: float = clampf((speed - Config.WALK_SPEED - 0.6) / (Config.RUN_SPEED + Config.SLIDE_BOOST - Config.WALK_SPEED), 0.0, 1.0)
	if k <= 0.01:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_clock * 24.0)
	var reach: float = s.length() * 0.5
	for i in 18:
		var ang: float = rng.randf() * TAU
		var dir := Vector2(cos(ang), sin(ang))
		var inner: float = reach * rng.randf_range(0.62, 0.8)
		var outer: float = inner + reach * rng.randf_range(0.12, 0.3)
		panel.draw_line(c + dir * inner, c + dir * outer, Color(1, 1, 1, 0.16 * k + 0.08 * k * rng.randf()), 2.0)

func _stick() -> void:
	var active: bool = _stick_finger != -1
	var base: Vector2 = _stick_origin if active else _stick_rest
	var alpha: float = 1.0 if active else 0.55
	panel.draw_circle(base, _stick_r, Color(TOUCH_GLASS, TOUCH_GLASS.a * alpha))
	panel.draw_arc(base, _stick_r, 0, TAU, 48, Color(TOUCH_RIM, TOUCH_RIM.a * alpha), 2.5, true)
	# A borda de cima acende quando se está a correr.
	var run_on: bool = _stick_run or bool(player.sprinting)
	panel.draw_arc(base, _stick_r + 9.0, -PI * 0.78, -PI * 0.22, 24, ACCENT if run_on else Color(1, 1, 1, 0.22 * alpha), 4.0 if run_on else 2.0, true)
	var knob: Vector2 = base
	if active:
		knob = base + (_stick_pos - base).limit_length(_stick_r)
	elif _run_locked:
		knob = base + Vector2(0, -_stick_r * 0.7)
	var kr: float = KNOB_RADIUS * _stick_r / STICK_RADIUS
	panel.draw_circle(knob, kr, Color(1, 1, 1, 0.42 * alpha))
	panel.draw_arc(knob, kr, 0, TAU, 32, Color(1, 1, 1, 0.8 * alpha), 2.0, true)
	# O cadeado da corrida travada, por cima do joystick.
	if active or _run_locked:
		var lock_at: Vector2 = base + Vector2(0, -_stick_r * (STICK_LOCK + 0.35))
		var lit: bool = _lock_ready or _run_locked
		_padlock(lock_at, lit)
	if _run_locked:
		_label(base + Vector2(0, _stick_r + 24), "CORRIDA TRAVADA", 12, ACCENT)
	elif not active:
		_label(base + Vector2(0, _stick_r + 24), "MOVER", 12, Color(1, 1, 1, 0.6))

func _padlock(at: Vector2, lit: bool) -> void:
	var col: Color = ACCENT if lit else Color(1, 1, 1, 0.45)
	panel.draw_circle(at, 22.0, Color(ACCENT, 0.3) if lit else TOUCH_GLASS)
	panel.draw_arc(at + Vector2(0, -3), 6.5, PI, TAU, 12, col, 2.5, true)
	panel.draw_line(at + Vector2(-6.5, -3), at + Vector2(-6.5, 1), col, 2.5)
	panel.draw_line(at + Vector2(6.5, -3), at + Vector2(6.5, 1), col, 2.5)
	panel.draw_rect(Rect2(at + Vector2(-9, 1), Vector2(18, 12)), col)

func _button(b: Dictionary) -> void:
	var id: String = b.id
	var on: bool = _pressed.has(id) or (id == "sprint" and _sprint_latched) or (id == "crouch" and bool(player.crouching)) or (id == "camera" and bool(player.third_person)) or (id == "aim" and bool(player.aiming))
	var c: Vector2 = b.c
	var r: float = b.r
	var passing: bool = id == "pass"
	panel.draw_circle(c, r, Color(ACCENT, 0.5) if on else (Color(ACCENT, 0.24 + 0.08 * sin(_clock * 5.0)) if passing else TOUCH_GLASS))
	panel.draw_arc(c, r, 0, TAU, 40, ACCENT if on or passing else TOUCH_RIM, 3.5 if passing else 2.5, true)
	if passing:
		_pass_icon(c, r)
	else:
		_icon(id, c, r)
	_label(c + Vector2(0, r * 0.52), String(b.label), 12 if r < 45 else (14 if r < 70 else 16), Color.WHITE)

func _icon(id: String, c: Vector2, r: float) -> void:
	var w := Color.WHITE
	var u: float = r * 0.28
	match id:
		"aim":
			panel.draw_arc(c + Vector2(0, -u * 0.6), u * 1.5, 0, TAU, 24, w, 2.0, true)
			panel.draw_line(c + Vector2(-u * 2.1, -u * 0.6), c + Vector2(u * 2.1, -u * 0.6), w, 1.5)
			panel.draw_line(c + Vector2(0, -u * 2.7), c + Vector2(0, u * 1.5), w, 1.5)
		"jump":
			panel.draw_polyline(PackedVector2Array([c + Vector2(-u, -u * 0.1), c + Vector2(0, -u * 1.1), c + Vector2(u, -u * 0.1)]), w, 4.0, true)
			panel.draw_line(c + Vector2(0, -u * 1.0), c + Vector2(0, u * 0.5), w, 4.0, true)
		"crouch":
			panel.draw_polyline(PackedVector2Array([c + Vector2(-u, -u * 0.9), c + Vector2(0, -u * 0.1), c + Vector2(u, -u * 0.9)]), w, 4.0, true)
			panel.draw_line(c + Vector2(-u, u * 0.2), c + Vector2(u, u * 0.2), w, 4.0, true)
		"sprint":
			for k in 2:
				var x: float = (k - 0.5) * u * 1.1
				panel.draw_polyline(PackedVector2Array([c + Vector2(x - u * 0.4, -u * 1.0), c + Vector2(x + u * 0.3, -u * 0.45), c + Vector2(x - u * 0.4, u * 0.1)]), w, 3.5, true)
		"camera":
			panel.draw_arc(c + Vector2(0, -u * 0.5), u * 0.9, 0, TAU, 20, w, 3.0, true)
			panel.draw_circle(c + Vector2(0, -u * 0.5), u * 0.3, w)
		"exit":
			panel.draw_line(c + Vector2(-u, -u * 1.2), c + Vector2(u, u * 0.2), w, 3.5, true)
			panel.draw_line(c + Vector2(u, -u * 1.2), c + Vector2(-u, u * 0.2), w, 3.5, true)
		"fire":
			# Uma mira.
			panel.draw_arc(c + Vector2(0, -u * 0.45), u * 1.05, 0, TAU, 28, w, 3.5, true)
			for d in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
				panel.draw_line(c + Vector2(0, -u * 0.45) + d * u * 0.55, c + Vector2(0, -u * 0.45) + d * u * 1.5, w, 3.0, true)
		"shop":
			SiegeShop.coin_glyph(panel, c + Vector2(0, -u * 0.9), 0.62)

## Abilidade (ou ultimate): o ícone; a espera esvazia por cima como um relógio e conta os
## segundos; pronta, a borda acende na cor do poder. A ultimate tem um anel que enche com a carga.
func _power_button(b: Dictionary) -> void:
	var kit = player.kit
	if kit == null:
		return
	var id: String = b.id
	var c: Vector2 = b.c
	var r: float = b.r
	var ult: bool = id == "ultimate"
	var slot: int = 0 if id == "ability0" else 1
	var power: String = kit.ultimate if ult else String(kit.slots[slot])
	var color: Color = SiegePowers.color(power)
	var ready: bool = kit.ult_ready() if ult else kit.ready(slot)
	var left: float
	var frac: float
	if ult:
		left = float(kit.ult_wait)
		frac = clampf(left / SiegePowers.ULTIMATE_WAIT, 0.0, 1.0) if left > 0.0 else 1.0 - float(kit.ult_progress())
	else:
		left = float(kit.cooldown[slot])
		frac = float(kit.cooldown_progress(slot))
	var shake := Vector2(sin(_clock * 70.0) * 4.0, 0.0) if _denied.has(id) else Vector2.ZERO
	c += shake
	panel.draw_circle(c, r, Color(0.05, 0.06, 0.1, 0.62))
	var tex: Texture2D = _icon_tex(power)
	if tex != null:
		var k: float = r * 0.78
		panel.draw_texture_rect(tex, Rect2(c - Vector2(k, k), Vector2(k, k) * 2.0), false, Color.WHITE if ready else Color(0.55, 0.55, 0.6))
	if frac > 0.001 and not ready:
		# A parte que falta, escura, a esvaziar no sentido dos ponteiros.
		var pts := PackedVector2Array([c])
		var n := 32
		for i in n + 1:
			var a: float = -PI * 0.5 + TAU * (1.0 - frac) + TAU * frac * float(i) / float(n)
			pts.append(c + Vector2(cos(a), sin(a)) * r)
		panel.draw_colored_polygon(pts, Color(0, 0, 0, 0.5))
	if ult:
		var prog: float = 0.0 if float(kit.ult_wait) > 0.0 else float(kit.ult_progress())
		panel.draw_arc(c, r + 7.0, 0, TAU, 48, Color(1, 1, 1, 0.16), 6.0, true)
		if prog > 0.0:
			panel.draw_arc(c, r + 7.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 48, color, 6.0, true)
		if ready:
			var pulse: float = 0.5 + 0.5 * sin(_clock * 6.0)
			panel.draw_arc(c, r + 13.0 + pulse * 4.0, 0, TAU, 48, Color(color, 0.35 + 0.4 * pulse), 4.0, true)
			_label(c + Vector2(0, -r - 26.0), "PRONTA!", 15, color)
		elif float(kit.ult_wait) <= 0.0:
			_label(c + Vector2(0, -r - 24.0), "%d%%" % int(prog * 100.0), 13, Color(1, 1, 1, 0.8))
	panel.draw_arc(c, r, 0, TAU, 40, color if ready else TOUCH_RIM, 3.0 if ready else 2.0, true)
	if left > 0.05 and (not ult or float(kit.ult_wait) > 0.0):
		_label(c, "%d" % ceili(left), 26, Color.WHITE)
	_label(c + Vector2(0, r + 14.0), String(SiegePowers.info(power).get("short", power)).to_upper(), 12, Color.WHITE)
	if not touch_mode:
		var key: String = KEYS.get(id, "")
		panel.draw_circle(c + Vector2(-r * 0.78, -r * 0.78), 11.0, Color(0, 0, 0, 0.7))
		_label(c + Vector2(-r * 0.78, -r * 0.78), key, 12, ACCENT)

## CANCELAR, enquanto se aponta uma abilidade: leva-se o dedo até aqui e larga-se para desistir.
func _cancel_zone() -> void:
	var c: Vector2 = _cancel_center()
	var on: bool = aim != null and bool(aim.cancelling)
	panel.draw_circle(c, CANCEL_RADIUS, Color(0.85, 0.1, 0.12, 0.7) if on else Color(0.06, 0.08, 0.14, 0.55))
	panel.draw_arc(c, CANCEL_RADIUS, 0, TAU, 40, Color("ff5a5a") if on else TOUCH_RIM, 2.5, true)
	var u: float = CANCEL_RADIUS * 0.28
	panel.draw_line(c + Vector2(-u, -u - 6), c + Vector2(u, u - 6), Color.WHITE, 4.0, true)
	panel.draw_line(c + Vector2(u, -u - 6), c + Vector2(-u, u - 6), Color.WHITE, 4.0, true)
	_label(c + Vector2(0, CANCEL_RADIUS * 0.55), "CANCELAR", 11, Color.WHITE)

## A moeda da partida, em cima ao meio: um tijolo dourado e o número, que salta a cada ganho.
func _coins(s: Vector2) -> void:
	if player.kit == null:
		return
	var bump: float = _coin_bump * _coin_bump
	var size: int = int(30.0 + 8.0 * bump)
	var text: String = SiegeShop._number(_coins_shown)
	var w: float = _font_title.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var chip := Rect2(s.x * 0.5 - 104.0, 14.0, 208.0, 48.0)
	panel.draw_rect(chip, Color(0.03, 0.04, 0.08, 0.62))
	panel.draw_rect(chip, Color(ACCENT, 0.35 + 0.5 * bump), false, 2.0)
	SiegeShop.coin_glyph(panel, Vector2(chip.position.x + 30.0, chip.position.y + 26.0), 1.1 + 0.25 * bump)
	var at := Vector2(chip.position.x + 56.0 + (chip.size.x - 66.0 - w) * 0.5, chip.position.y + 24.0 + size * 0.36)
	panel.draw_string_outline(_font_title, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 6, Color(0.12, 0.07, 0.0))
	panel.draw_string(_font_title, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, ACCENT.lerp(Color.WHITE, 0.6 * bump))

## O que está ligado (METRALHA, FANTASMA, …): uma barrinha por baixo da mira a esvaziar.
func _buffs(s: Vector2) -> void:
	var kit = player.kit
	if kit == null:
		return
	var y: float = s.y * 0.5 + 54.0
	for id in kit.buffs:
		var total: float = float(kit.buff_total.get(id, 1.0))
		var frac: float = clampf(kit.buff(id) / maxf(total, 0.01), 0.0, 1.0)
		var color: Color = SiegePowers.color(id)
		var w := 150.0
		panel.draw_rect(Rect2(s.x * 0.5 - w * 0.5, y, w, 6), Color(0, 0, 0, 0.5))
		panel.draw_rect(Rect2(s.x * 0.5 - w * 0.5, y, w * frac, 6), color)
		_label(Vector2(s.x * 0.5, y - 9.0), String(BUFF_NAMES.get(id, id)), 12, color)
		y += 26.0
	if float(kit.ult_wait) <= 0.0 and kit.ult_ready() and int(_clock * 2.0) % 2 == 0:
		_label(Vector2(s.x * 0.5, s.y * 0.5 - 52.0), "ULTIMATE PRONTA", 14, SiegePowers.color(kit.ultimate))

func _icon_tex(id: String) -> Texture2D:
	if not _icons.has(id):
		var path: String = SiegePowers.icon_path(id)
		_icons[id] = load(path) if ResourceLoader.exists(path) else null
	return _icons[id]

func _label(at: Vector2, text: String, size: int, color: Color) -> void:
	var w: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	panel.draw_string(_font, at + Vector2(-w * 0.5, size * 0.35), text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

# ---------------------------------------------------------------- equipamento, cartas, abates

## O equipamento (granada, mina ou choque): o ícone, as cargas e a carga seguinte a encher.
func _gear_button(b: Dictionary) -> void:
	var kit = player.kit
	if kit == null:
		return
	var c: Vector2 = b.c
	var r: float = b.r
	var kind: String = String(kit.gear)
	var color: Color = SiegeArsenal.color(kind)
	var ready: bool = kit.gear_ready()
	panel.draw_circle(c, r, Color(ACCENT, 0.45) if _pressed.has("gear") else Color(0.05, 0.06, 0.1, 0.62))
	var tex: Texture2D = _arsenal_tex(kind)
	if tex != null:
		var k: float = r * 0.8
		panel.draw_texture_rect(tex, Rect2(c - Vector2(k, k), Vector2(k, k) * 2.0), false, Color.WHITE if ready else Color(0.5, 0.5, 0.55))
	else:
		_gear_glyph(kind, c, r, Color.WHITE if ready else Color(0.6, 0.6, 0.65))
	if int(kit.gear_charges) < int(kit.gear_max()):
		var prog: float = 1.0 - clampf(float(kit.gear_t) / maxf(float(kit.gear_recharge()), 0.01), 0.0, 1.0)
		panel.draw_arc(c, r + 5.0, -PI * 0.5, -PI * 0.5 + TAU * prog, 40, Color(color, 0.8), 4.0, true)
	panel.draw_arc(c, r, 0, TAU, 40, color if ready else TOUCH_RIM, 3.0 if ready else 2.0, true)
	var badge: Vector2 = c + Vector2(r * 0.72, -r * 0.72)
	panel.draw_circle(badge, 13.0, Color(0, 0, 0, 0.75))
	_label(badge, "%d" % int(kit.gear_charges), 14, color if ready else Color(1, 1, 1, 0.6))
	_label(c + Vector2(0, r + 14.0), String(SiegeArsenal.gear(kind).short), 12, Color.WHITE)
	if not touch_mode:
		panel.draw_circle(c + Vector2(-r * 0.78, -r * 0.78), 11.0, Color(0, 0, 0, 0.7))
		_label(c + Vector2(-r * 0.78, -r * 0.78), "G", 12, ACCENT)

func _gear_glyph(kind: String, c: Vector2, r: float, col: Color) -> void:
	var u: float = r * 0.32
	match kind:
		"granada":
			panel.draw_circle(c + Vector2(0, u * 0.2), u * 1.1, col)
			panel.draw_rect(Rect2(c + Vector2(-u * 0.35, -u * 1.35), Vector2(u * 0.7, u * 0.5)), col)
			panel.draw_line(c + Vector2(u * 0.35, -u * 1.15), c + Vector2(u * 1.2, -u * 0.5), col, 3.0, true)
		"mina":
			panel.draw_rect(Rect2(c + Vector2(-u * 1.4, -u * 0.1), Vector2(u * 2.8, u * 0.7)), col)
			panel.draw_circle(c + Vector2(0, -u * 0.35), u * 0.4, Color("ff4757"))
		_:
			panel.draw_polyline(PackedVector2Array([c + Vector2(u * 0.3, -u * 1.5), c + Vector2(-u * 0.6, u * 0.1), c + Vector2(u * 0.4, u * 0.1), c + Vector2(-u * 0.3, u * 1.5)]), col, 4.0, true)

## Uma carta de melhoria à escolha, grande e legível: o nome em cima, na cor da carta, e o que
## faz por baixo, em letra grande.
func _card_button(b: Dictionary) -> void:
	var kit = player.kit
	if kit == null:
		return
	var k: int = int(String(b.id).right(1))
	var offer: Array = kit.card_offer
	if k >= offer.size():
		return
	var id: String = offer[k]
	var info: Dictionary = SiegeArsenal.card(id)
	var color := Color(String(info.get("color", "ffffff")))
	var u: float = unit(panel.size) / 720.0     # a letra à escala do ecrã
	var rect: Rect2 = b.rect
	rect = rect.grow(0.012 * rect.size.x * sin(_clock * 5.0 + k))
	var head: float = card_head(u)
	panel.draw_rect(rect, Color(0.035, 0.045, 0.085, 0.93))
	panel.draw_rect(Rect2(rect.position, Vector2(rect.size.x, head)), color.darkened(0.12))
	panel.draw_rect(rect, color.lightened(0.15), false, 3.0)
	# O nome, o maior que couber.
	var name: String = String(info.get("name", id)).to_upper()
	var fs: int = int(round(24.0 * u))
	while fs > 14 and _font_title.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > rect.size.x - 18.0 * u:
		fs -= 1
	var nw: float = _font_title.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var at := Vector2(rect.get_center().x - nw * 0.5, rect.position.y + head * 0.5 + fs * 0.36)
	panel.draw_string_outline(_font_title, at, name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, maxi(int(5.0 * u), 3), Color(0, 0, 0, 0.55))
	panel.draw_string(_font_title, at, name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
	# O que faz.
	var ds: int = int(b.get("fs", round(18.0 * u)))
	panel.draw_multiline_string(_font, rect.position + Vector2(10.0 * u, head + 10.0 * u + _font.get_ascent(ds)), String(info.get("about", "")), HORIZONTAL_ALIGNMENT_CENTER, rect.size.x - 20.0 * u, ds, -1, Color(0.94, 0.96, 1.0))
	# Em baixo: quantas já tens e (no computador) a tecla.
	var foot: Array = []
	var have: int = kit.count(id)
	if have > 0:
		foot.append("tens %d" % have)
	if not touch_mode:
		foot.append("tecla %d" % (k + 1))
	if not foot.is_empty():
		_label(Vector2(rect.get_center().x, rect.end.y - 15.0 * u), " · ".join(foot), int(round(14.0 * u)), Color(color.lightened(0.45), 0.9))
	if k == 0:
		var title := "ESCOLHE UMA MELHORIA"
		var ts: int = int(round(21.0 * u))
		var tw: float = _font_title.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x
		var tp := Vector2(_cards_area.get_center().x - tw * 0.5, _cards_area.position.y - 9.0 * u)
		panel.draw_string_outline(_font_title, tp, title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, maxi(int(6.0 * u), 3), Color(0.06, 0.04, 0.0, 0.85))
		panel.draw_string(_font_title, tp, title, HORIZONTAL_ALIGNMENT_LEFT, -1, ts, ACCENT)

## A barra até à próxima carta de melhoria (por baixo da moeda).
func _card_bar(s: Vector2) -> void:
	var kit = player.kit
	if kit == null or not kit.has_method("card_progress"):
		return
	var frac: float = float(kit.card_progress())
	var w := 208.0
	var at := Vector2(s.x * 0.5 - w * 0.5, 66.0)
	panel.draw_rect(Rect2(at, Vector2(w, 6)), Color(0, 0, 0, 0.5))
	panel.draw_rect(Rect2(at, Vector2(w * frac, 6)), Color("a29bfe"))
	var got: int = (kit.cards as Array).size()
	if got > 0:
		var text: String = "1 CARTA" if got == 1 else "%d CARTAS" % got
		var tw: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		_label(at + Vector2(-10.0 - tw * 0.5, 3.0), text, 13, Color("a29bfe"))

## Quem destruiu quem (em cima, à esquerda): os nomes na cor da equipa.
func _draw_feed(s: Vector2) -> void:
	var h: float = unit(s)
	var y: float = 0.075 * h + (60.0 if spectator else 0.0)    # no espectador, por baixo do SAIR
	for e in _feed:
		var a: float = clampf(float(e.t) / 0.6, 0.0, 1.0)
		var x: float = 16.0 if spectator else 0.18 * h
		var left: String = String(e.a)
		var right: String = String(e.b)
		var wl: float = _font.get_string_size(left, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x if left != "" else 0.0
		var wr: float = _font.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var total: float = wl + wr + (34.0 if left != "" else 22.0)
		panel.draw_rect(Rect2(x - 6.0, y - 15.0, total + 12.0, 22.0), Color(0.03, 0.04, 0.08, 0.55 * a) if not bool(e.mine) else Color(0.25, 0.2, 0.02, 0.6 * a))
		if left != "":
			panel.draw_string(_font, Vector2(x, y), left, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(Config.team_color(int(e.a_team)).lightened(0.3), a))
			x += wl + 8.0
		panel.draw_string(_font, Vector2(x, y), "✖" if left != "" else "☠", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, a))
		x += 20.0
		panel.draw_string(_font, Vector2(x, y), right, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(Config.team_color(int(e.b_team)).lightened(0.3), a))
		y += 26.0

## O aviso do abate, a meio do ecrã, com um salto ao aparecer.
func _draw_banner(s: Vector2) -> void:
	if _banner_t <= 0.0 or _banner == "":
		return
	var total: float = 1.9 if _banner_big else 1.4
	var age: float = total - _banner_t
	var a: float = clampf(_banner_t / 0.35, 0.0, 1.0)
	var pop: float = 1.0 + 0.35 * maxf(0.0, 1.0 - age / 0.18)
	var size: int = int((46.0 if _banner_big else 24.0) * pop)
	var font: Font = _font_title
	var w: float = font.get_string_size(_banner, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var at := Vector2(s.x * 0.5 - w * 0.5, s.y * (0.475 if _banner_big else 0.44))
	if _cards_area.has_area():
		at.y = maxf(at.y, _cards_area.end.y + (46.0 if _banner_big else 24.0) + 0.06 * unit(s))
	panel.draw_string_outline(font, at, _banner, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 10, Color(0.08, 0.04, 0.0, a))
	panel.draw_string(font, at, _banner, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(ACCENT if _banner_big else Color.WHITE, a))

func _arsenal_tex(id: String) -> Texture2D:
	var key := "arsenal:" + id
	if not _icons.has(key):
		var path: String = SiegeArsenal.icon_path(id)
		_icons[key] = load(path) if ResourceLoader.exists(path) else null
	return _icons[key]

# ---------------------------------------------------------------- SOBRECARGA

## O ícone do PASSAR: a Carga e a seta em arco.
func _pass_icon(c: Vector2, r: float) -> void:
	var u: float = r * 0.28
	var w := Color.WHITE
	var o: Vector2 = c + Vector2(u * 0.2, u * 0.5)
	panel.draw_arc(o, u * 1.6, PI * 1.1, PI * 1.82, 18, w, 4.0, true)
	var a: float = PI * 1.82
	var tip: Vector2 = o + Vector2(cos(a), sin(a)) * u * 1.6
	var along := Vector2(-sin(a), cos(a))
	var side := Vector2(cos(a), sin(a))
	panel.draw_colored_polygon(PackedVector2Array([tip + along * u * 0.9, tip + side * u * 0.55, tip - side * u * 0.55]), w)
	panel.draw_circle(o + Vector2(cos(PI * 1.1), sin(PI * 1.1)) * u * 1.6, u * 0.5, Color("ffd23f"))

## Onde está a Carga (um losango por cima dela, mesmo através das paredes, ou uma seta na borda
## do ecrã), o núcleo inimigo quando a levas e o teu quando está ligado; com o teu núcleo em
## sobrecarga, as margens piscam a vermelho.
func _draw_objective(s: Vector2) -> void:
	if overload == null or player == null:
		return
	var cam: Camera3D = get_viewport().get_camera_3d()
	if cam == null:
		return
	var mine: int = int(player.team)
	var st: int = int(overload.state)
	var sun := Color("ffd23f")
	var mine_carry: bool = st == SiegeOverload.CARRIED and overload.carrier == player and not spectator
	if st == SiegeOverload.PLUGGED and int(overload.plugged) == mine and not spectator:
		_vignette(s, Color(1.0, 0.12, 0.08, 0.14 + 0.1 * sin(_clock * 9.0)))
	var my_core_on: bool = st == SiegeOverload.PLUGGED and int(overload.plugged) == mine and not spectator
	var hidden_carrier: bool = overload.view.map_id == "nexus" and st == SiegeOverload.CARRIED and overload.carrier != null and overload.carrier.team != mine and not spectator
	if st != SiegeOverload.RESET and not mine_carry and not my_core_on and not hidden_carrier:
		var col: Color = sun
		var tag := "CARGA"
		if st == SiegeOverload.CARRIED and overload.carrier != null and is_instance_valid(overload.carrier):
			col = Config.team_color(int(overload.carrier.team)).lightened(0.15)
		elif st == SiegeOverload.PLUGGED:
			col = Color("ff3b2f") if fmod(_clock, 0.5) < 0.3 else Color.WHITE
			tag = "SOBRECARGA %d" % int(ceil(float(overload.timer)))
		_marker(s, cam, (overload.at as Vector3) + Vector3(0, 0.6, 0), col, tag)
	if mine_carry:
		if nexus_radar != null and _has_nexus_map():
			nexus_radar.draw(panel, s, _font, overload.view, player)
		if overload.tactical:
			for k in overload.sites[1 - mine].size():
				if overload.site_alive[1 - mine][k]:
					_marker(s, cam, (overload.sites[1 - mine][k] as Vector3) + Vector3(0, 2.3, 0), Config.team_color(1 - mine).lightened(0.15), "NÚCLEO %s" % ["A", "B", "C"][k])
		else:
			_marker(s, cam, (overload.cores[1 - mine] as Vector3) + Vector3(0, 2.3, 0), Config.team_color(1 - mine).lightened(0.15), "NÚCLEO INIMIGO")
		var text := "LEVAS A CARGA  ·  AVANÇA ATÉ AO NÚCLEO"
		var w: float = _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var box := Rect2(s.x * 0.5 - w * 0.5 - 18.0, 160.0, w + 36.0, 30.0)   # por baixo do placar
		panel.draw_rect(box, Color(0.03, 0.04, 0.08, 0.62))
		panel.draw_rect(Rect2(box.position, Vector2(4.0, box.size.y)), sun)
		_label(box.get_center(), text, 15, sun)
	if my_core_on:
		var inside: bool = overload.in_ring(player, mine)
		_marker(s, cam, overload.plugged_point() + Vector3(0, 2.3, 0), Color("ff3b2f"), "A DESLIGAR" if inside else "DESLIGA!")

## Um marcador por cima de `world`: o losango com o nome e a distância, ou, fora do ecrã (ou atrás
## da câmara), uma seta na borda a apontar para lá.
func _marker(s: Vector2, cam: Camera3D, world: Vector3, color: Color, tag: String) -> void:
	# Atrás da câmara (ou no plano dela) não se projeta: a seta aponta pelo lado de onde está.
	var local: Vector3 = cam.global_transform.affine_inverse() * world
	var behind: bool = local.z > -0.1
	var p: Vector2 = cam.unproject_position(world) if not behind else s * 0.5 + Vector2(local.x, -local.y) * 1000.0
	var margin := 52.0
	var top_room := 150.0    # o placar e o relógio, em cima
	var dist: float = cam.global_position.distance_to(world)
	var dark := Color(0.03, 0.04, 0.08, 0.7)
	if not behind and p.x > margin and p.x < s.x - margin and p.y > top_room and p.y < s.y - margin:
		var r: float = 10.0 + 2.0 * sin(_clock * 5.0)
		var pts := PackedVector2Array([p + Vector2(0, -r), p + Vector2(r, 0), p + Vector2(0, r), p + Vector2(-r, 0)])
		panel.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -r - 3), p + Vector2(r + 3, 0), p + Vector2(0, r + 3), p + Vector2(-r - 3, 0)]), dark)
		panel.draw_colored_polygon(pts, color)
		_label(p + Vector2(0, -r - 14.0), tag, 12, color)
		_label(p + Vector2(0, r + 13.0), "%d m" % int(round(dist)), 11, Color(1, 1, 1, 0.85))
		return
	var c: Vector2 = s * 0.5
	var dir: Vector2 = p - c
	if dir.length() < 1.0:
		dir = Vector2(0, 1)
	dir = dir.normalized()
	var half: Vector2 = s * 0.5 - Vector2(margin, margin)
	var k: float = minf(half.x / maxf(absf(dir.x), 0.001), half.y / maxf(absf(dir.y), 0.001))
	var at: Vector2 = c + dir * k
	at.y = maxf(at.y, top_room)
	var side := Vector2(-dir.y, dir.x)
	panel.draw_colored_polygon(PackedVector2Array([at + dir * 18.0, at - dir * 4.0 + side * 13.0, at - dir * 4.0 - side * 13.0]), dark)
	panel.draw_colored_polygon(PackedVector2Array([at + dir * 14.0, at - dir * 2.0 + side * 10.0, at - dir * 2.0 - side * 10.0]), color)
	_label(at - dir * 24.0, "%s %d m" % [tag, int(round(dist))], 11, color)

## Os avisos da SOBRECARGA, do ponto de vista de quem joga (siege_overload.gd → event).
func objective_event(kind: String, team: int, who) -> void:
	if player == null:
		return
	var mine: int = int(player.team)
	var me: bool = who != null and who == player and not spectator
	var ours: bool = team == mine and not spectator
	var side: String = "OS AZUIS" if team == Config.TEAM_BLUE else "OS VERMELHOS"
	var core: String = "AZUL" if team == Config.TEAM_BLUE else "VERMELHO"
	var text := ""
	var big := false
	match kind:
		"pick":
			if me:
				text = "TENS A CARGA!"
				big = true
				toast("Podes disparar ou passar a Carga a um colega")
			elif spectator:
				text = "%s TÊM A CARGA" % side
			else:
				text = "A TUA EQUIPA TEM A CARGA" if ours else "O INIMIGO TEM A CARGA!"
		"steal":
			big = me or not ours
			if me:
				text = "ROUBASTE A CARGA!"
			elif spectator:
				text = "%s ROUBARAM A CARGA!" % side
			else:
				text = "ROUBÁMOS A CARGA!" if ours else "ROUBARAM A CARGA!"
		"throw":
			if me:
				toast("PASSE!")
		"drop":
			text = "A CARGA CAIU!"
		"plug":
			big = true
			if spectator:
				text = "NÚCLEO %s EM SOBRECARGA!" % core
			elif ours:
				text = "O TEU NÚCLEO ESTÁ EM SOBRECARGA!"
				toast("Fica no anel do núcleo para a desligar")
			else:
				text = "SOBRECARGA! PROTEGE O NÚCLEO"
		"unplug":
			if spectator:
				text = "DESLIGARAM A CARGA!"
			else:
				text = "DESLIGADA!" if ours else "DESLIGARAM A CARGA!"
		"boom":
			big = true
			if spectator:
				text = "BOOM! O %s PERDEU UM FUSÍVEL" % core
			else:
				text = "BOOM! PERDESTE UM FUSÍVEL" if ours else "BOOM! O INIMIGO PERDEU UM FUSÍVEL"
		"home":
			text = "A CARGA ESTÁ NO MEIO"
		"sudden":
			big = true
			text = "MORTE SÚBITA!"
		"outside":
			if me:
				toast("A Carga não entra nos castelos: voltou ao meio")
	if text != "":
		_banner = text
		_banner_big = big
		_banner_t = 1.9 if big else 1.4
