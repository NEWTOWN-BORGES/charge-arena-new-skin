extends Node
## PvP na rede local do Castle Siege: dois telemóveis na mesma rede Wi-Fi, tu e dois bots (azul)
## contra o P2 e dois bots (vermelho).
##
## Quem cria a sala (o anfitrião, P1) faz a partida toda: os bots, o dano, os tijolos, a moeda,
## as mortes e o tempo. O P2 anda e aponta no seu telemóvel (o movimento é dele, sem atraso) e
## manda os tiros (com o robô em que acertou, como o viu), as abilidades, a ultimate e as compras;
## recebe onde estão os outros robôs, os tijolos partidos ou levantados, os tiros e as abilidades
## dos outros (só para se verem: o que conta é o que o anfitrião fez), a vida, as mortes, os
## renasceres e a moeda dele.
##
## A sala encontra-se sozinha (anúncios UDP na rede) ou pelo IP do anfitrião. Este nó vive na
## raiz (/root/SiegeNet) enquanto se está no modo: "jogar outra vez" mantém a ligação.

const Config = preload("res://scripts/castle_siege/siege_config.gd")

const GAME_PORT := 47811
const BEACON_PORT := 47810       # o P2 ouve aqui os anúncios das salas
const QUERY_PORT := 47812        # o anfitrião ouve aqui as perguntas "há salas?"
const MAGIC := "CSIEGE1"
const SNAP_RATE := 20.0          # o estado dos robôs, por segundo (anfitrião → P2)
const ME_RATE := 30.0            # o robô do P2, por segundo (P2 → anfitrião)
const KIT_RATE := 6.0            # a moeda, as esperas e os efeitos do P2, por segundo

enum { NONE, HOST, CLIENT }

signal changed                      # a sala mudou: ligou, desligou, o outro escolheu, salas novas
signal both_ready                   # (anfitrião) os dois carregaram JOGAR
signal start(config: Dictionary)    # (P2) o anfitrião começou a partida
signal go                           # os dois carregaram o mapa: a partida começa
signal lost                         # o outro saiu a meio da partida

var role: int = NONE
var connected := false
var status := ""
var rooms: Dictionary = {}          # IP → {"name", "map", "seen"} (as salas encontradas na rede)
var searching := false
var my_ip := ""
var host_ip := ""
var me := {"skin": 0, "picks": [], "ready": false}
var other := {"skin": -1, "picks": [], "ready": false}
var room := {"map": "arena", "twin": false, "objective": "sobrecarga", "teams": 3}   # o mapa e o objetivo (escolhe-os o anfitrião)
var cs = null                       # a partida a decorrer
var me_idx := -1                    # o meu robô em cs.robots
var other_idx := -1                 # o robô do outro humano
var in_match := false
var went := false

var _peer: ENetMultiplayerPeer
var _api: SceneMultiplayer
var _udp: PacketPeerUDP
var _udp_t := 0.0
var _snap_t := 0.0
var _kit_t := 0.0
var _me_t := 0.0
var _bricks: Dictionary = {}         # equipa → {tijolo: vidas} por mandar
var _loaded_me := false
var _loaded_other := false
var _clock := 0.0

# ---------------------------------------------------------------- encontrar / criar

## O SiegeNet da árvore (cria-o se ainda não há).
static func ensure(tree: SceneTree):
	var n = tree.root.get_node_or_null("SiegeNet")
	if n == null:
		n = (load("res://scripts/castle_siege/siege_net.gd") as GDScript).new()
		n.name = "SiegeNet"
		tree.root.add_child(n)
	return n

static func find(tree: SceneTree):
	return tree.root.get_node_or_null("SiegeNet")

## O IP deste telemóvel na rede local (o primeiro 192.168…, 10… ou 172.16-31…).
static func local_ip() -> String:
	var best := ""
	for a in IP.get_local_addresses():
		var s := String(a)
		if s.contains(":"):
			continue
		if s.begins_with("192.168."):
			return s
		if s.begins_with("10.") or (s.begins_with("172.") and int(s.split(".")[1]) >= 16 and int(s.split(".")[1]) <= 31):
			best = s
	return best

func _ready() -> void:
	process_physics_priority = 10
	_api = SceneMultiplayer.new()
	_api.server_relay = false
	get_tree().set_multiplayer(_api, get_path())
	_api.peer_connected.connect(_on_peer_connected)
	_api.peer_disconnected.connect(_on_peer_disconnected)
	_api.connected_to_server.connect(_on_connected)
	_api.connection_failed.connect(_on_failed)
	_api.server_disconnected.connect(_on_server_gone)
	my_ip = local_ip()

func is_on() -> bool:
	return role != NONE

func is_host() -> bool:
	return role == HOST

func is_client() -> bool:
	return role == CLIENT

## Abre uma sala neste telemóvel (fica o P1, azul).
func host_room() -> bool:
	close()
	my_ip = local_ip()
	_peer = ENetMultiplayerPeer.new()
	if _peer.create_server(GAME_PORT, 1) != OK:
		_peer = null
		status = "Não deu para abrir a sala nesta rede"
		changed.emit()
		return false
	_api.multiplayer_peer = _peer
	role = HOST
	status = "Sala aberta: à espera do P2"
	_udp = PacketPeerUDP.new()
	_udp.set_broadcast_enabled(true)
	_udp.bind(QUERY_PORT)
	changed.emit()
	return true

## Liga-se à sala de `ip` (fica o P2, vermelho).
func join(ip: String) -> bool:
	ip = ip.strip_edges()
	if not ip.is_valid_ip_address():
		status = "IP inválido: %s" % ip
		changed.emit()
		return false
	close(false)
	_peer = ENetMultiplayerPeer.new()
	if _peer.create_client(ip, GAME_PORT) != OK:
		_peer = null
		status = "Não deu para ligar a %s" % ip
		changed.emit()
		return false
	_api.multiplayer_peer = _peer
	role = CLIENT
	host_ip = ip
	status = "A ligar a %s…" % ip
	changed.emit()
	return true

## Procura salas na rede (anúncios dos anfitriões e perguntas a toda a rede).
func search() -> void:
	searching = true
	my_ip = local_ip()
	if _udp == null:
		_udp = PacketPeerUDP.new()
		_udp.set_broadcast_enabled(true)
		_udp.bind(BEACON_PORT)
	_udp_t = 0.0

## Fecha a sala ou sai dela.
func close(stop_search: bool = true) -> void:
	if _api != null:
		_api.multiplayer_peer = null
	if _peer != null:
		_peer.close()
	_peer = null
	if stop_search or role == HOST:
		if _udp != null:
			_udp.close()
		_udp = null
		searching = false
	role = NONE
	connected = false
	in_match = false
	went = false
	other = {"skin": -1, "picks": [], "ready": false}
	me["ready"] = false
	status = ""
	changed.emit()

func _exit_tree() -> void:
	if _peer != null:
		_peer.close()
	if _udp != null:
		_udp.close()

# ---------------------------------------------------------------- ligações

func _on_peer_connected(_id: int) -> void:
	if role != HOST:
		return
	connected = true
	status = "P2 ligado"
	_send_lobby()
	changed.emit()

func _on_connected() -> void:
	connected = true
	searching = false
	status = "Ligado à sala de %s" % host_ip
	_send_lobby()
	changed.emit()

func _on_failed() -> void:
	status = "Não deu para ligar a %s (mesma rede Wi-Fi?)" % host_ip
	role = NONE
	connected = false
	changed.emit()

func _on_peer_disconnected(_id: int) -> void:
	if role != HOST:
		return
	connected = false
	other = {"skin": -1, "picks": [], "ready": false}
	status = "O P2 saiu: à espera de outro P2"
	if in_match:
		lost.emit()
	changed.emit()

func _on_server_gone() -> void:
	connected = false
	var was: bool = in_match
	role = NONE
	status = "O anfitrião fechou a sala"
	if was:
		lost.emit()
	changed.emit()

func _other_peer() -> int:
	if role == CLIENT:
		return 1
	var peers: PackedInt32Array = _api.get_peers()
	return peers[0] if peers.size() > 0 else 0

# ---------------------------------------------------------------- a sala (antes da partida)

## O que escolhi (robô, as duas abilidades) e se já carreguei JOGAR.
func set_pick(skin: int, picks: Array, ready: bool) -> void:
	me = {"skin": skin, "picks": picks.duplicate(), "ready": ready}
	_send_lobby()
	if role == HOST:
		_try_start()
	changed.emit()

## (anfitrião) o mapa, a versão sombria e o objetivo (SOBRECARGA ou CERCO).
func set_room(map: String, twin: bool, objective: String = "sobrecarga", minutes: int = 10, teams: int = 3) -> void:
	room = {"map": map, "twin": twin, "objective": objective, "minutes": minutes, "teams": teams}
	_send_lobby()
	changed.emit()

func _send_lobby() -> void:
	if not connected or _other_peer() == 0:
		return
	var d := {"skin": int(me.skin), "picks": me.picks, "ready": bool(me.ready)}
	if role == HOST:
		d["map"] = room.map
		d["twin"] = room.twin
		d["minutes"] = room.get("minutes", 10)
		d["teams"] = int(room.get("teams", 3))
		d["objective"] = String(room.get("objective", "sobrecarga"))
	_lobby.rpc_id(_other_peer(), d)

@rpc("any_peer", "call_remote", "reliable")
func _lobby(d: Dictionary) -> void:
	other = {"skin": int(d.get("skin", -1)), "picks": Array(d.get("picks", [])), "ready": bool(d.get("ready", false))}
	if role == CLIENT and d.has("map"):
		room = {"map": String(d.map), "twin": bool(d.get("twin", false)), "objective": String(d.get("objective", "sobrecarga")), "minutes": int(d.get("minutes", 10)), "teams": int(d.get("teams", 3))}
	changed.emit()
	if role == HOST:
		_try_start()

func _try_start() -> void:
	if role == HOST and connected and not in_match and bool(me.ready) and bool(other.ready):
		both_ready.emit()

## (anfitrião) a partida começa: manda ao P2 o mapa e as equipas.
func send_start(config: Dictionary) -> void:
	in_match = true
	went = false
	_loaded_me = false
	_loaded_other = false
	me["ready"] = false
	other["ready"] = false
	_start.rpc_id(_other_peer(), config)

@rpc("authority", "call_remote", "reliable")
func _start(config: Dictionary) -> void:
	in_match = true
	went = false
	me["ready"] = false
	other["ready"] = false
	start.emit(config)

## Este telemóvel acabou de montar o mapa.
func loaded_here() -> void:
	if role == CLIENT:
		_loaded.rpc_id(1)
		return
	_loaded_me = true
	_maybe_go()

@rpc("any_peer", "call_remote", "reliable")
func _loaded() -> void:
	_loaded_other = true
	_maybe_go()

func _maybe_go() -> void:
	if role == HOST and _loaded_me and _loaded_other and not went:
		went = true
		_go.rpc_id(_other_peer())
		go.emit()

@rpc("authority", "call_remote", "reliable")
func _go() -> void:
	went = true
	go.emit()

# ---------------------------------------------------------------- a partida: ligar tudo

## A partida está montada: liga os robôs, os tijolos, as abilidades e o combate à rede.
func attach(p_cs) -> void:
	cs = p_cs
	in_match = true
	_bricks.clear()
	me_idx = -1
	other_idx = -1
	var mine: String = "host" if role == HOST else "client"
	for i in cs.lineup.size():
		var n: String = String(cs.lineup[i].get("net", "bot"))
		if n == mine:
			me_idx = i
		elif n != "bot":
			other_idx = i
	for i in cs.robots.size():
		var r = cs.robots[i]
		r.set_meta("net_idx", i)
		if r.weapon != null:
			r.weapon.net = self if role == HOST or i == me_idx else null
	if role == HOST:
		cs.combat.net = self
		var p2 = _robot(other_idx)
		if p2 != null:
			p2.net = self
		for i in cs.robots.size():
			var r = cs.robots[i]
			var idx: int = i
			r.damaged.connect(func(amount: float, from: Vector3) -> void:
				if in_match and connected:
					_hurt.rpc_id(_other_peer(), idx, amount, from, float(r.health)))
			r.died.connect(func(_pos: Vector3, from: Vector3) -> void:
				if in_match and connected:
					_die.rpc_id(_other_peer(), idx, from, _index(r.killer)))
			r.respawned.connect(func(pos: Vector3) -> void:
				if in_match and connected:
					_respawn.rpc_id(_other_peer(), idx, pos, float(r.get("_spawn_yaw"))))
		for team in cs.castles:
			var field = cs.castles[team]
			var t: int = int(team)
			field.brick_hit.connect(func(i: int, _p: Vector3, left: int) -> void: _queue_brick(t, i, left))
			field.brick_broken.connect(func(i: int, _p: Vector3) -> void: _queue_brick(t, i, 0))
			field.brick_restored.connect(func(i: int, _p: Vector3) -> void: _queue_brick(t, i, int(field.lives[i])))
		cs.abilities.cast_done.connect(func(c, id: String, t: Dictionary) -> void:
			if in_match and connected:
				_cast.rpc_id(_other_peer(), _index(c), id, t))
		cs.abilities.ult_begun.connect(func(c, id: String, t: Dictionary) -> void:
			if in_match and connected:
				_ult.rpc_id(_other_peer(), _index(c), id, t))
		cs.abilities.sentry_health.connect(func(id: int, hp: float) -> void:
			if in_match and connected:
				_sentry_health.rpc_id(_other_peer(), id, hp))
		if cs.tactical_cover != null:
			cs.tactical_cover.changed.connect(func(index: int, intact: bool) -> void:
				if in_match and connected:
					_cover_set.rpc_id(_other_peer(), index, intact))
		cs.abilities.notice.connect(func(c, text: String) -> void:
			if in_match and connected and c == _robot(other_idx):
				_notice.rpc_id(_other_peer(), text))
		if cs.get("overload") != null:
			cs.overload.castle_collapsing.connect(func(team: int, stage: int) -> void:
				if in_match and connected:
					_flush_bricks()
					_collapse_section.rpc_id(_other_peer(), team, stage))
			# SOBRECARGA: o que acontece à Carga (o estado vai com o dos robôs).
			cs.overload.event.connect(func(kind: String, team: int, who) -> void:
				if in_match and connected:
					_ov_event.rpc_id(_other_peer(), kind, team, _index(who), int(cs.overload.active_site), int(cs.overload.station_index)))
		if cs.gear != null:
			cs.gear.spawned.connect(func(c, kind: String, t: Dictionary, id: int) -> void:
				if in_match and connected:
					_gear_spawn.rpc_id(_other_peer(), _index(c), kind, t, id))
			cs.gear.boomed.connect(func(id: int, pos: Vector3) -> void:
				if in_match and connected:
					_gear_boom.rpc_id(_other_peer(), id, pos))
	else:
		for team in cs.castles:
			var field = cs.castles[team]
			field.net_locked = true
			# Os tijolos que o anfitrião levanta (reconstruir, pilhagem) acendem-se aqui também.
			field.brick_restored.connect(func(_i: int, pos: Vector3) -> void:
				if cs != null and cs.gfx != null:
					cs.gfx.siege_rebuild([pos]))
		if cs.gear != null:
			cs.gear.visual_only = true
		var mine_r = _robot(me_idx)
		if mine_r != null:
			mine_r.net = self
			mine_r.net_locked = true
			mine_r.kit.net_locked = true
			mine_r.kit.net = self

func _robot(idx: int):
	if cs == null or idx < 0 or idx >= cs.robots.size():
		return null
	var r = cs.robots[idx]
	return r if is_instance_valid(r) else null

func _index(r) -> int:
	if r == null or not is_instance_valid(r) or not r.has_meta("net_idx"):
		return -1
	return int(r.get_meta("net_idx"))

## A partida acabou ou saiu-se dela.
func detach() -> void:
	in_match = false
	cs = null
	me_idx = -1
	other_idx = -1
	_bricks.clear()

# ---------------------------------------------------------------- cada imagem

func _process(dt: float) -> void:
	_clock += dt
	_udp_t -= dt
	if _udp != null:
		_poll_udp()
		if _udp_t <= 0.0:
			_udp_t = 1.0
			if role == HOST and not connected:
				_broadcast(BEACON_PORT, _beacon())
			elif searching and not connected:
				_broadcast(QUERY_PORT, MAGIC + "?")
		for ip in rooms.keys():
			if _clock - float(rooms[ip].seen) > 4.0:
				rooms.erase(ip)
				changed.emit()

func _physics_process(dt: float) -> void:
	if not in_match or not connected or cs == null or not is_instance_valid(cs):
		return
	if role == HOST:
		_flush_bricks()
		_snap_t -= dt
		if _snap_t <= 0.0:
			_snap_t = 1.0 / SNAP_RATE
			_send_snapshot()
		_kit_t -= dt
		if _kit_t <= 0.0:
			_kit_t = 1.0 / KIT_RATE
			var p2 = _robot(other_idx)
			if p2 != null and p2.kit != null:
				var k: Dictionary = p2.kit.net_state()
				k["health"] = float(p2.health)
				_kit.rpc_id(_other_peer(), k)
	else:
		_me_t -= dt
		if _me_t <= 0.0:
			_me_t = 1.0 / ME_RATE
			var r = _robot(me_idx)
			if r != null:
				var p: Vector3 = r.global_position
				var v: Vector3 = r.velocity
				_me.rpc_id(1, PackedFloat32Array([p.x, p.y, p.z, v.x, v.y, v.z, r.yaw, r.pitch, r.net_flags()]))

# ---------------------------------------------------------------- anúncios na rede

func _beacon() -> String:
	return "%s|%s|%s" % [MAGIC, OS.get_model_name() if OS.get_model_name() != "" else "Telemóvel", String(room.map)]

func _broadcast(port: int, text: String) -> void:
	var data: PackedByteArray = text.to_utf8_buffer()
	var targets: Array = ["255.255.255.255"]
	if my_ip.count(".") == 3:
		var p: PackedStringArray = my_ip.split(".")
		targets.append("%s.%s.%s.255" % [p[0], p[1], p[2]])
	for t in targets:
		_udp.set_dest_address(t, port)
		_udp.put_packet(data)

func _poll_udp() -> void:
	while _udp != null and _udp.get_available_packet_count() > 0:
		var pkt: PackedByteArray = _udp.get_packet()
		var ip: String = _udp.get_packet_ip()
		var text: String = pkt.get_string_from_utf8()
		if role == HOST:
			if text == MAGIC + "?" and not connected:
				_udp.set_dest_address(ip, BEACON_PORT)
				_udp.put_packet(_beacon().to_utf8_buffer())
		elif text.begins_with(MAGIC + "|") and ip != my_ip and ip != "":
			var parts: PackedStringArray = text.split("|")
			var fresh: bool = not rooms.has(ip)
			rooms[ip] = {"name": parts[1] if parts.size() > 1 else "Sala", "map": parts[2] if parts.size() > 2 else "", "seen": _clock}
			if fresh:
				changed.emit()

# ---------------------------------------------------------------- anfitrião → P2

func _send_snapshot() -> void:
	var data := PackedFloat32Array([float(cs.time_left)])
	for i in cs.robots.size():
		if i == other_idx:
			continue
		var r = _robot(i)
		if r == null:
			continue
		var p: Vector3 = r.global_position
		var v: Vector3 = r.velocity
		data.append_array(PackedFloat32Array([i, p.x, p.y, p.z, v.x, v.y, v.z, r.yaw, r.pitch, r.net_flags(), r.health, r.shield]))
	_snap.rpc_id(_other_peer(), data)
	if cs.get("overload") != null:
		_ov.rpc_id(_other_peer(), cs.overload.net_state())

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _snap(data: PackedFloat32Array) -> void:
	if cs == null or not is_instance_valid(cs) or data.is_empty():
		return
	cs.time_left = data[0]
	if cs.score != null:
		cs.score.time_left = data[0]
	var k := 1
	while k + 11 < data.size():
		var r = _robot(int(data[k]))
		if r != null and int(data[k]) != me_idx:
			r.net_target(Vector3(data[k + 1], data[k + 2], data[k + 3]), Vector3(data[k + 4], data[k + 5], data[k + 6]), data[k + 7], data[k + 8], int(data[k + 9]))
			if bool(r.alive):
				r.health = data[k + 10]
				r.shield = data[k + 11]
		k += 12

func _queue_brick(team: int, index: int, lives: int) -> void:
	if not in_match or not connected:
		return
	if not _bricks.has(team):
		_bricks[team] = {}
	_bricks[team][index] = lives

func _flush_bricks() -> void:
	for team in _bricks.keys():
		var d: Dictionary = _bricks[team]
		if d.is_empty():
			continue
		var pairs := PackedInt32Array()
		for i in d:
			pairs.append(int(i))
			pairs.append(int(d[i]))
		_brick_set.rpc_id(_other_peer(), int(team), pairs)
	_bricks.clear()

@rpc("authority", "call_remote", "reliable")
func _brick_set(team: int, pairs: PackedInt32Array) -> void:
	if cs == null or not cs.castles.has(team):
		return
	var field = cs.castles[team]
	for k in range(0, pairs.size() - 1, 2):
		field.net_set(pairs[k], pairs[k + 1])

@rpc("authority", "call_remote", "reliable")
func _hurt(idx: int, amount: float, from: Vector3, left: float) -> void:
	var r = _robot(idx)
	if r != null:
		r.net_hurt(amount, from, left)

@rpc("authority", "call_remote", "reliable")
func _die(idx: int, from: Vector3, by: int) -> void:
	var r = _robot(idx)
	if r == null:
		return
	r.net_die(from, _robot(by))   # o abate (marca e som) chega com o kit, logo a seguir

@rpc("authority", "call_remote", "reliable")
func _respawn(idx: int, pos: Vector3, p_yaw: float) -> void:
	var r = _robot(idx)
	if r != null:
		r.net_respawn(pos, p_yaw)

@rpc("authority", "call_remote", "reliable")
func _cast(idx: int, id: String, t: Dictionary) -> void:
	var r = _robot(idx)
	if r != null and cs != null and cs.abilities != null:
		cs.abilities.cast(r, id, t)

@rpc("authority", "call_remote", "reliable")
func _ult(idx: int, id: String, t: Dictionary) -> void:
	var r = _robot(idx)
	if r != null and cs != null and cs.abilities != null:
		cs.abilities.begin_ultimate(r, id, t)

@rpc("authority", "call_remote", "reliable")
func _sentry_health(id: int, hp: float) -> void:
	if cs != null and cs.abilities != null:
		cs.abilities.set_sentry_health(id, hp)

@rpc("authority", "call_remote", "reliable")
func _cover_set(index: int, intact: bool) -> void:
	if cs != null and cs.tactical_cover != null:
		cs.tactical_cover.set_intact(index, intact, false)
		if cs.nav != null and cs.map_id == "nexus":
			cs.nav.refresh_obstacles()

@rpc("authority", "call_remote", "reliable")
func _kit(d: Dictionary) -> void:
	var r = _robot(me_idx)
	if r == null or r.kit == null:
		return
	r.kit.net_apply(d)
	if bool(r.alive) and d.has("health"):
		r.health = float(d.health)

@rpc("authority", "call_remote", "reliable")
func _notice(text: String) -> void:
	if cs != null and cs.controls != null:
		cs.controls.toast(text)

@rpc("authority", "call_remote", "reliable")
func _coins(at: Vector3, amount: int) -> void:
	var r = _robot(me_idx)
	if r != null and cs != null and cs.combat != null:
		cs.combat.show_coins(r, at, amount)

@rpc("authority", "call_remote", "reliable")
func _confirm(c: Dictionary) -> void:
	var r = _robot(me_idx)
	if r != null and r.weapon != null:
		r.weapon.net_confirm(c)

@rpc("authority", "call_remote", "reliable")
func _push(impulse: Vector3) -> void:
	var r = _robot(me_idx)
	if r != null:
		r.net_push(impulse)

@rpc("authority", "call_remote", "reliable")
func _stun(seconds: float) -> void:
	var r = _robot(me_idx)
	if r != null:
		r.net_stun(seconds)

@rpc("authority", "call_remote", "reliable")
func _end(team: int, timed: bool) -> void:
	if cs != null and is_instance_valid(cs):
		cs.net_finish(team, timed)

@rpc("authority", "call_remote", "reliable")
func _shot(idx: int, muzzle: Vector3, end: Vector3, what: String, normal: Vector3, color: Color, width: float) -> void:
	var r = _robot(idx)
	if r != null and r.weapon != null:
		r.weapon.replay(muzzle, end, what, normal, color, width)

## (anfitrião) um tiro de um robô daqui: o P2 vê-o.
func on_fire(r, from: Vector3, muzzle: Vector3, dir: Vector3, levels: int, opts: Dictionary, result: Dictionary) -> void:
	if not in_match or not connected:
		return
	if role == CLIENT:
		# P2: o anfitrião faz o tiro a sério (com o robô em que acertei aqui, se acertei).
		var claim := -1
		var crit := false
		var at: Vector3 = result.get("pos", from + dir * 10.0)
		if result.has("damage") and result.get("robot") != null:
			claim = _index(result.robot)
			crit = bool(result.get("crit", false))
		var o: Dictionary = opts.duplicate()
		o.erase("claim")
		_fire.rpc_id(1, from, muzzle, dir, levels, o, claim, crit, at)
		return
	var what := "none"
	if result.get("robot") != null:
		what = "robot"
	elif result.get("field") != null:
		what = "brick" if int(result.field.team) != int(r.team) else "brick_own"
	elif bool(result.get("map", false)):
		what = "map"
	elif bool(result.get("wall", false)):
		what = "wall"
	var color: Color = opts.get("color", Config.team_color(int(r.team)).lerp(Color.WHITE, 0.35))
	_shot.rpc_id(_other_peer(), _index(r), result.get("muzzle", muzzle), result.get("end", result.get("pos", muzzle)), what,
		result.get("normal", -dir), color, float(opts.get("width", 0.035)))

## (anfitrião) a moeda que o P2 ganhou, para aparecer no telemóvel dele.
func coins_for(_r, at: Vector3, amount: int) -> void:
	if in_match and connected:
		_coins.rpc_id(_other_peer(), at, amount)

# ---------------------------------------------------------------- SOBRECARGA

## (anfitrião → P2) onde está a Carga, quem a leva, os tempos, os fusíveis e os escudos.
@rpc("authority", "call_remote", "reliable")
func _collapse_section(team: int, stage: int) -> void:
	if is_instance_valid(cs) and cs.castles.has(team):
		cs.castles[team].collapse_section(stage)

@rpc("authority", "call_remote", "unreliable_ordered", 2)
func _ov(state: Array) -> void:
	if cs != null and is_instance_valid(cs) and cs.get("overload") != null:
		cs.overload.net_apply(state, _robot)

## (anfitrião → P2) um acontecimento da Carga: os sons, os efeitos e os avisos.
@rpc("authority", "call_remote", "reliable")
func _ov_event(kind: String, team: int, who: int, site: int, station: int) -> void:
	if cs != null and is_instance_valid(cs) and cs.get("overload") != null:
		if cs.overload.tactical:
			cs.overload.active_site = clampi(site, 0, 2)
			cs.overload.station_index = clampi(station, 0, 2)
			cs.overload.home = cs.overload.stations[cs.overload.station_index]
			if kind == "boom" and team >= 0 and team < 2:
				cs.overload.site_alive[team][cs.overload.active_site] = false
				cs.overload.fuses[team] = mini(int(cs.overload.fuses[team]), cs.overload.site_alive[team].count(true))
		cs.overload.remote_event(kind, team, _robot(who))

## (P2) o PASSAR: o anfitrião atira a Carga para onde o P2 aponta.
func send_pass(dir: Vector3) -> void:
	if in_match and connected and role == CLIENT:
		_ov_pass.rpc_id(1, dir)

@rpc("any_peer", "call_remote", "reliable")
func _ov_pass(dir: Vector3) -> void:
	if role != HOST or cs == null or not is_instance_valid(cs) or cs.get("overload") == null:
		return
	var p2 = _robot(other_idx)
	if p2 != null:
		cs.overload.throw(p2, dir.normalized() if dir.length() > 0.1 else Vector3.ZERO)

## (anfitrião) o robô do P2 foi empurrado / atordoado: quem o move é o telemóvel dele.
func forward_push(_r, impulse: Vector3) -> void:
	if in_match and connected:
		_push.rpc_id(_other_peer(), impulse)

func forward_stun(_r, seconds: float) -> void:
	if in_match and connected:
		_stun.rpc_id(_other_peer(), seconds)

## (anfitrião) acabou: o P2 vê o mesmo fim.
func on_finish(team: int, timed: bool) -> void:
	if in_match and connected:
		_flush_bricks()   # os tijolos deste instante chegam antes do fim
		_end.rpc_id(_other_peer(), team, timed)

# ---------------------------------------------------------------- P2 → anfitrião

@rpc("any_peer", "call_remote", "unreliable_ordered", 2)
func _me(s: PackedFloat32Array) -> void:
	var r = _robot(other_idx)
	if r == null or s.size() < 9:
		return
	r.net_target(Vector3(s[0], s[1], s[2]), Vector3(s[3], s[4], s[5]), s[6], s[7], int(s[8]))

@rpc("any_peer", "call_remote", "reliable")
func _fire(from: Vector3, muzzle: Vector3, dir: Vector3, levels: int, opts: Dictionary, claim: int, crit: bool, at: Vector3) -> void:
	var r = _robot(other_idx)
	if r == null or not bool(r.alive) or r.weapon == null:
		return
	opts["from"] = from
	opts["muzzle"] = muzzle
	if claim >= 0 and _robot(claim) != null:
		opts["claim"] = {"robot": _robot(claim), "crit": crit, "pos": at}
	var result: Dictionary = r.weapon.discharge(dir, levels, opts)
	var c := {"taken": int(result.get("taken", 0)), "damage": float(result.get("damage", 0.0)),
		"crit": bool(result.get("crit", false)), "killed": bool(result.get("killed", false))}
	if int(c.taken) > 0 or float(c.damage) > 0.0:
		_confirm.rpc_id(_other_peer(), c)

func ask_cast(slot: int, t: Dictionary) -> void:
	_ask_cast.rpc_id(1, slot, t)

func ask_ultimate(t: Dictionary) -> void:
	_ask_ult.rpc_id(1, t)

func ask_buy(id: String, slot: int) -> void:
	_ask_buy.rpc_id(1, id, slot)

func ask_equip(slot: int, id: String) -> void:
	_ask_equip.rpc_id(1, slot, id)

func fell(_r) -> void:
	_fell.rpc_id(1)

@rpc("any_peer", "call_remote", "reliable")
func _ask_cast(slot: int, t: Dictionary) -> void:
	var r = _robot(other_idx)
	if r != null and r.kit != null:
		r.kit.use(slot, t)

@rpc("any_peer", "call_remote", "reliable")
func _ask_ult(t: Dictionary) -> void:
	var r = _robot(other_idx)
	if r != null and r.kit != null:
		r.kit.use_ultimate(t)

@rpc("any_peer", "call_remote", "reliable")
func _ask_buy(id: String, slot: int) -> void:
	var r = _robot(other_idx)
	if r != null and r.kit != null:
		r.kit.buy(id, slot)

@rpc("any_peer", "call_remote", "reliable")
func _ask_equip(slot: int, id: String) -> void:
	var r = _robot(other_idx)
	if r != null and r.kit != null:
		r.kit.equip(slot, id)

@rpc("any_peer", "call_remote", "reliable")
func _fell() -> void:
	var r = _robot(other_idx)
	if r != null and bool(r.alive):
		r.die()

# ---------------------------------------------------------------- o arsenal na rede

## (P2) uma compra ou escolha do kit: arma, equipamento, carta.
func ask_kit(action: String, arg: String) -> void:
	_ask_kit.rpc_id(1, action, arg)

func ask_gear(t: Dictionary) -> void:
	_ask_gear.rpc_id(1, t)

func ask_lob(from: Vector3, vel: Vector3) -> void:
	_ask_lob.rpc_id(1, from, vel)

@rpc("any_peer", "call_remote", "reliable")
func _ask_kit(action: String, arg: String) -> void:
	var r = _robot(other_idx)
	if r == null or r.kit == null:
		return
	match action:
		"card":
			r.kit.pick_card(arg)
		"buy_weapon":
			r.kit.buy_weapon(arg)
		"weapon":
			r.kit.equip_weapon(arg)
		"gear":
			r.kit.buy_gear(arg)

@rpc("any_peer", "call_remote", "reliable")
func _ask_gear(t: Dictionary) -> void:
	var r = _robot(other_idx)
	if r != null and r.kit != null:
		r.kit.use_gear(t)

@rpc("any_peer", "call_remote", "reliable")
func _ask_lob(from: Vector3, vel: Vector3) -> void:
	var r = _robot(other_idx)
	if r != null and bool(r.alive) and cs != null and cs.gear != null:
		cs.gear.lob(r, from, vel)

@rpc("authority", "call_remote", "reliable")
func _gear_spawn(idx: int, kind: String, t: Dictionary, id: int) -> void:
	var r = _robot(idx)
	if r != null and cs != null and cs.gear != null:
		cs.gear.throw(r, kind, t, id)

@rpc("authority", "call_remote", "reliable")
func _gear_boom(id: int, pos: Vector3) -> void:
	if cs != null and cs.gear != null:
		cs.gear.boom(id, pos)
