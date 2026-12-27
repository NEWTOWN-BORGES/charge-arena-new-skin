extends Node
## O TÁTICO em rede local (a mesma Wi-Fi). O anfitrião manda: bots, regras, dano, dinheiro e núcleo. Cada telemóvel mexe o seu
## robô e diz onde está, o que dispara e o que usa; o anfitrião diz a todos, 20 vezes por segundo, como está a partida.
## As salas encontram-se sozinhas (scripts/network/lan_finder.gd), sem escrever endereços.

const LanFinder = preload("res://scripts/network/lan_finder.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const PROTOCOL := 62
const PORT := 27950
const MAX_PEOPLE := 10
const SNAP_EVERY := 0.05
const STATE_EVERY := 0.033

signal changed                  # a lista de salas ou de quem está na sala mudou
signal closed(why: String)

var game                        # tactic_match.gd
var finder: LanFinder
var role := ""                  # "", "host", "client"
var seats: Array = []           # na sala: {peer, name, skin, team}
var inside := false             # já na sala (o convidado: ligado ao anfitrião)
var port := PORT
var _peer_of := {}              # id do robô -> peer
var _snap_in := 0.0
var _state_in := 0.0

func _ready() -> void:
	finder = LanFinder.new()
	add_child(finder)
	finder.changed.connect(func(): changed.emit())
	multiplayer.peer_disconnected.connect(_on_peer_gone)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): _fail("Não consegui ligar à sala"))
	multiplayer.server_disconnected.connect(func(): _fail("A sala fechou"))

func _exit_tree() -> void:
	leave()

static func my_name() -> String:
	var model := OS.get_model_name()
	return model if model != "" and model != "GenericDevice" else "Jogador"

func host(skin: int) -> bool:
	leave()
	var peer := ENetMultiplayerPeer.new()
	port = PORT
	while peer.create_server(port, MAX_PEOPLE - 1) != OK:
		port += 1
		if port > PORT + 4:
			return false
	multiplayer.multiplayer_peer = peer
	role = "host"
	inside = true
	seats = [{"peer": 1, "name": my_name(), "skin": skin, "team": 0}]
	finder.announce({"port": port, "skin": skin, "phone": my_name(), "arena": "estufa", "room": 1}, PROTOCOL)
	changed.emit()
	return true

func seek() -> void:
	leave()
	finder.seek(PROTOCOL)

func join(ip: String, p_port: int, skin: int) -> bool:
	leave()
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip, p_port) != OK:
		return false
	multiplayer.multiplayer_peer = peer
	role = "client"
	inside = false
	seats = [{"peer": 0, "name": my_name(), "skin": skin, "team": 0}]
	changed.emit()
	return true

func leave() -> void:
	if finder != null:
		finder.stop()
	if role != "" and multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	role = ""
	inside = false
	seats = []
	_peer_of = {}

func _fail(why: String) -> void:
	if role == "":
		return
	leave()
	closed.emit(why)

func my_seat() -> Dictionary:
	var mine := multiplayer.get_unique_id() if role != "" else 1
	for seat in seats:
		if seat.peer == mine:
			return seat
	return seats[0] if not seats.is_empty() else {}

func _on_connected() -> void:
	var seat: Dictionary = seats[0]
	hello.rpc_id(1, my_name(), seat.skin)

func _on_peer_gone(id: int) -> void:
	if role != "host":
		return
	seats = seats.filter(func(s): return s.peer != id)
	for pilot in _peer_of.keys():
		if _peer_of[pilot] == id:
			_peer_of.erase(pilot)
			game.take_over(pilot)          # um bot fica no lugar de quem saiu
	_share_lobby()

func _share_lobby() -> void:
	lobby.rpc(seats)
	if finder.announcing.has("room"):
		finder.announcing["room"] = seats.size()
	changed.emit()

## O meu robô ou a minha equipa mudaram, ainda na sala.
func choose(skin: int, team: int) -> void:
	if role == "host":
		_pick(1, skin, team)
	elif inside:
		pick.rpc_id(1, skin, team)

func _pick(peer: int, skin: int, team: int) -> void:
	var side := clampi(team, 0, 1)
	if seats.filter(func(s): return s.team == side and s.peer != peer).size() >= 5:
		side = 1 - side
	for seat in seats:
		if seat.peer == peer:
			seat.skin = clampi(skin, 0, 11)
			seat.team = side
	_share_lobby()

## O anfitrião começa: os lugares que sobram são bots, com robôs diferentes em cada equipa.
func begin(level: int) -> void:
	if role != "host":
		return
	finder.stop()
	var roster := []
	var ids := {}
	for team in 2:
		var people := seats.filter(func(s): return s.team == team)
		var taken: Array = people.map(func(s): return s.skin)
		var spare: Array = range(12).filter(func(k): return not taken.has(k))
		spare.shuffle()
		for k in 5:
			if k < people.size():
				ids[people[k].peer] = roster.size()
				roster.append({"team": team, "skin": people[k].skin, "human": true, "peer": people[k].peer, "name": people[k].name})
			else:
				roster.append({"team": team, "skin": spare.pop_back(), "human": false, "peer": 0, "name": ""})
	_peer_of = {}
	for peer in ids:
		_peer_of[ids[peer]] = peer
		if peer != 1:
			start.rpc_id(peer, roster, ids[peer], level)
	game.begin_net(roster, ids[1], level)

# ---- da sala

@rpc("any_peer", "reliable")
func hello(who: String, skin: int) -> void:
	if role != "host":
		return
	var peer := multiplayer.get_remote_sender_id()
	if game.phase != "menu" or seats.size() >= MAX_PEOPLE:
		multiplayer.multiplayer_peer.disconnect_peer(peer)      # já começou, ou a sala está cheia
		return
	var team := 0 if seats.filter(func(s): return s.team == 0).size() < seats.filter(func(s): return s.team == 1).size() else 1
	seats.append({"peer": peer, "name": LanFinder.words(who, 18), "skin": clampi(skin, 0, 11), "team": team})
	_share_lobby()

@rpc("any_peer", "reliable")
func pick(skin: int, team: int) -> void:
	if role == "host":
		_pick(multiplayer.get_remote_sender_id(), skin, team)

@rpc("authority", "reliable")
func lobby(list: Array) -> void:
	seats = list
	inside = true
	changed.emit()

@rpc("authority", "reliable")
func start(roster: Array, mine: int, level: int) -> void:
	finder.stop()
	game.begin_net(roster, mine, level)

# ---- em jogo: do convidado para o anfitrião

func _pilot_of_sender() -> int:
	var peer := multiplayer.get_remote_sender_id()
	for id in _peer_of:
		if _peer_of[id] == peer:
			return id
	return -1

@rpc("any_peer", "unreliable_ordered")
func state(data: PackedFloat32Array) -> void:
	var id := _pilot_of_sender()
	if role == "host" and id >= 0 and data.size() == 10:
		game.apply_state(id, data)

@rpc("any_peer", "reliable")
func shot(from: Vector3, end: Vector3, victim: int, amount: float, part: String) -> void:
	var id := _pilot_of_sender()
	if role == "host" and id >= 0:
		game.apply_shot(id, from, end, victim, amount, part)

@rpc("any_peer", "reliable")
func cast(slot: String, point: Vector3, seed_value: int) -> void:
	var id := _pilot_of_sender()
	if role == "host" and id >= 0 and slot in ["q", "e", "c", "x"]:
		game.abilities.cast(id, slot, null if point == Vector3.INF else point, absi(seed_value))

@rpc("any_peer", "reliable")
func buy(weapon: String) -> void:
	var id := _pilot_of_sender()
	if role == "host" and id >= 0:
		game.buy(id, weapon)

@rpc("any_peer", "reliable")
func shield(which: int) -> void:
	var id := _pilot_of_sender()
	if role == "host" and id >= 0 and which >= 0 and which < 3:
		game.buy_shield(id, which)

## Uma abilidade comprada (ou devolvida).
@rpc("any_peer", "reliable")
func extra(skill: String) -> void:
	var id := _pilot_of_sender()
	if role == "host" and id >= 0:
		game.buy_extra(id, skill)

## A bala da EXPLOSÃO de um convidado rebentou aqui.
@rpc("any_peer", "reliable")
func blast(at: Vector3) -> void:
	var id := _pilot_of_sender()
	if role == "host" and id >= 0:
		game.show_burst(at)
		others("burst", [at], id)
		game.shot_blast_hurts(id, at)

@rpc("any_peer", "reliable")
func order(what: String) -> void:
	var id := _pilot_of_sender()
	if role == "host" and id >= 0:
		game.take_order(id, what)

# ---- do anfitrião para os convidados

## Uma ultimate acabou de se preparar e sai, para este sítio.
@rpc("authority", "reliable")
func released(id: int, skill: String, point: Vector3, seed_value: int) -> void:
	if role == "client":
		game.released(id, skill, point, seed_value)

@rpc("authority", "reliable")
func burst(at: Vector3) -> void:
	if role == "client":
		game.show_burst(at)

## O que um colega diz (só a sua equipa o ouve).
@rpc("authority", "reliable")
func talk(id: int, team: int, key: String, args: Array) -> void:
	if role == "client" and team == game.my_team:
		game.show_radio(id, key, args)

@rpc("authority", "unreliable_ordered")
func snap(data: PackedFloat32Array) -> void:
	if role == "client":
		game.apply_snap(data)

@rpc("authority", "unreliable")
func tracer(id: int, from: Vector3, end: Vector3) -> void:
	if role == "client":
		game.show_shot(id, from, end)

@rpc("authority", "reliable")
func replay(id: int, skill: String, point: Vector3, seed_value: int) -> void:
	if role == "client":
		game.replay(id, skill, point, seed_value)

@rpc("authority", "reliable")
func round_start(number: int, carrier: int) -> void:
	if role == "client":
		game.client_round(number, carrier)

@rpc("authority", "reliable")
func down(victim: int, killer: int, head: bool) -> void:
	if role == "client":
		game.remote_down(victim, killer, head)

@rpc("authority", "reliable")
func hurt(amount: float, from: Vector3) -> void:
	if role == "client":
		game.remote_hurt(amount, from)

@rpc("authority", "reliable")
func say(key: String, args: Array, seconds: float, team: int) -> void:
	if role == "client":
		game.show_words(key, args, seconds, team)

@rpc("authority", "reliable")
func revived(id: int, health: float) -> void:
	if role == "client":
		game.revive(id, health)

## Para quem não sou eu (o anfitrião manda a todos os outros telemóveis).
func others(method: StringName, args: Array, except: int = -1) -> void:
	if role != "host":
		return
	for id in _peer_of:
		var peer: int = _peer_of[id]
		if peer != 1 and id != except:
			rpc_id.callv([peer, method] + args)

func peer_of(pilot: int) -> int:
	return int(_peer_of.get(pilot, 0))

func _physics_process(dt: float) -> void:
	if game == null or role == "" or game.phase == "menu":
		return
	if role == "host":
		_snap_in -= dt
		if _snap_in <= 0.0:
			_snap_in = SNAP_EVERY
			others("snap", [game.snapshot()])
	elif inside and game.me != null:
		_state_in -= dt
		if _state_in <= 0.0:
			_state_in = STATE_EVERY
			state.rpc_id(1, game.my_state())
