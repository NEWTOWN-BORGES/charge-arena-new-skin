extends Node
## A LUTA a dois, na mesma Wi-Fi. Os dois telemóveis fazem a mesma luta ao mesmo tempo, passo a passo (60 por segundo): cada um
## manda só os seus comandos, e os de um passo entram nesse passo nos dois lados. Se os do outro ainda não chegaram, espera-se.
## De meio em meio segundo quem criou a sala diz como está a luta dele, e o outro acerta-se se alguma coisa não bater certo.
## As salas encontram-se sozinhas (scripts/network/lan_finder.gd), sem escrever endereços.

const LanFinder = preload("res://scripts/network/lan_finder.gd")
const Rules = preload("res://scripts/fight/fight_rules.gd")
const Brain = preload("res://scripts/fight/fight_brain.gd")
const VERSION := 4                     # ritmo, defesa e encadeamento têm de coincidir nos dois telemóveis
const PORT := 27960
const STEP := 1.0 / 60.0
const LATE := 4                        # passos entre carregares e acontecer: o tempo de chegar ao outro telemóvel
const MOST := 48                       # passos que cabem num pacote
const CHECK := 30                      # de quantos em quantos passos se confere
const QUIET := 9.0                     # segundos sem se ouvir o outro até se dar por saído
const KEYS := ["ataque", "salto", "investida", "disparo", "a", "b", "ult", "guarda", "energia", "remate", "desperta", "apoio0", "apoio1", "apoio2",
	"lider0", "lider1", "lider2", "resgate0", "resgate1", "resgate2"]
const GUARDS := 1 << 20                # os dois botões que se mantêm
const CHARGES := 1 << 21
const PHASES := ["menu", "entra", "luta", "cena", "ko", "ronda", "fim"]

signal changed                         # a lista de salas, quem está na sala ou quem está pronto
signal closed(why: String)

var game                               # fight_match.gd
var finder: LanFinder
var role := ""                         # "", "host", "client"
var inside := false                    # há alguém do outro lado
var rival := ""                        # o nome do telemóvel dele
var there := "estadio"                 # o campo que o anfitrião escolheu
var ready_here := false
var ready_there := false
var live := false                      # a luta que corre é a dois
var stall := 0.0                       # há quanto tempo se espera pelo outro
var tick := 0                          # o próximo passo
var fixes := 0                         # quantas vezes foi preciso acertar (para os testes)
var lossy := 0.0                       # parte dos pacotes que se perdem de propósito (só nos testes)

var _peer := 0
var _port := PORT
var _picks: Array = []                 # a equipa do outro (só o anfitrião a sabe antes de começar)
var _seed := 0
var _mine := {}                        # passo -> [botões, alavanca]
var _theirs := {}
var _newest := -1                      # o último passo meu já escrito
var _got := -1                         # até onde tenho os dele, seguidos
var _acked := -1                       # até onde ele tem os meus
var _spare_there := 0
var _bits := 0
var _held := 0
var _lean := Vector2.ZERO
var _go := Vector3.ZERO
var _late := 0.0
var _send_in := 0.0
var _sent := 0
var _quiet := 0.0
var _seen := {}                        # passo conferido -> como estava aqui
var _due := {}                         # e como estava no anfitrião
var _bad := 0
var _again := -1                       # o passo em que a ronda recomeça, se os dois já não se entendem
var _again_with: Array = []

func _ready() -> void:
	finder = LanFinder.new()
	add_child(finder)
	finder.changed.connect(func(): changed.emit())
	multiplayer.peer_disconnected.connect(func(id: int) -> void:
		if role == "host" and id == _peer:
			_gone())
	multiplayer.connected_to_server.connect(func() -> void: hello.rpc_id(1, my_name()))
	multiplayer.connection_failed.connect(func() -> void: _fail(tr("Não consegui ligar à sala")))
	multiplayer.server_disconnected.connect(func() -> void: _fail(tr("A sala fechou")))

func _exit_tree() -> void:
	leave()

static func my_name() -> String:
	var model := OS.get_model_name()
	return model if model != "" and model != "GenericDevice" else "Jogador"

## Só se encontram telemóveis que fazem as mesmas contas: a mesma versão da luta e os mesmos golpes.
static func protocol() -> int:
	return 700000 + VERSION * 10000 + (hash(str(Rules.HITS) + str(Rules.KITS) + str(Rules.OWN)) & 0xffff) % 10000

# ---- a sala

func host() -> bool:
	leave()
	var link := ENetMultiplayerPeer.new()
	var port := PORT
	while link.create_server(port, 1) != OK:
		port += 1
		if port > PORT + 4:
			return false
	multiplayer.multiplayer_peer = link
	role = "host"
	if game.place == "treino":
		game.change_place("estadio")         # a sala de treino é só para um
	there = game.place
	_port = port
	invite()
	changed.emit()
	return true

## A sala anuncia-se enquanto lhe faltar alguém.
func invite() -> void:
	if role == "host" and not inside and finder.announcing.is_empty():
		finder.announce({"port": _port, "skin": game.picks[0], "phone": my_name(), "arena": there, "room": 1}, protocol())

func seek() -> void:
	leave()
	finder.seek(protocol())

func join(ip: String, port: int) -> bool:
	leave()
	var link := ENetMultiplayerPeer.new()
	if link.create_client(ip, port) != OK:
		return false
	multiplayer.multiplayer_peer = link
	role = "client"
	_peer = 1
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
	live = false
	rival = ""
	ready_here = false
	ready_there = false
	_peer = 0

func _fail(why: String) -> void:
	if role == "":
		return
	_alone()
	leave()
	closed.emit(why)

## O convidado foi-se embora: a sala fica aberta para outro.
func _gone() -> void:
	_alone()
	inside = false
	rival = ""
	ready_here = false
	ready_there = false
	_peer = 0
	if game.phase in ["menu", "fim"]:
		invite()
	changed.emit()

## Quem fica a meio de uma luta acaba-a contra o jogo.
func _alone() -> void:
	if not live:
		return
	live = false
	if game.phase in ["menu", "fim"] or game.sides.is_empty():
		return
	var brain := Brain.new()
	brain.setup(game, 1 - game.my_team, game.level)
	game.sides[1 - game.my_team].brain = brain
	game.hud.shout(tr("O RIVAL SAIU"), 1.6)

## Pronto, ou afinal não: na sala e no fim de uma luta. Quando os dois estão, começa.
func want(on: bool) -> void:
	ready_here = on
	if inside:
		wants.rpc_id(_peer, on, game.picks)
	changed.emit()
	_launch()

## O anfitrião mudou de campo.
func field(id: String) -> void:
	there = id
	if role == "host" and inside:
		room.rpc_id(_peer, my_name(), there)

func _launch() -> void:
	if role != "host" or not inside or not ready_here or not ready_there or _picks.size() != 3:
		return
	var number := randi()
	go.rpc_id(_peer, number, there, game.picks, _picks)
	_begin(number, there, 0, game.picks, _picks)

func _begin(number: int, place: String, team: int, mine: Array, theirs: Array) -> void:
	finder.stop()
	ready_here = false
	ready_there = false
	_seed = number
	seed(number)
	game.dice.seed = number
	if game.place != place:
		game.phase = "menu"
		game.change_place(place)
	game.hud.close_menu()
	game.my_team = team
	game.start(mine, game.level, theirs)
	for side in game.sides:
		side.brain = null
	tick = 0
	_mine = {}
	_theirs = {}
	for k in LATE:
		_mine[k] = [0, 0]
		_theirs[k] = [0, 0]
	_newest = LATE - 1
	_got = LATE - 1
	_acked = LATE - 1
	_spare_there = LATE
	_bits = 0
	_held = 0
	_late = 0.0
	_quiet = 0.0
	_seen = {}
	_due = {}
	_bad = 0
	_again = -1
	_again_with = []
	stall = 0.0
	live = true

@rpc("any_peer", "reliable")
func hello(who: String) -> void:
	if role != "host":
		return
	var id := multiplayer.get_remote_sender_id()
	if inside or game.phase not in ["menu", "fim"]:
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return
	_peer = id
	inside = true
	rival = LanFinder.words(who, 18)
	finder.stop()
	room.rpc_id(id, my_name(), there)
	if ready_here:
		wants.rpc_id(id, true, [])
	changed.emit()

@rpc("authority", "reliable")
func room(who: String, place: String) -> void:
	inside = true
	rival = LanFinder.words(who, 18)
	if game.PLACES.has(place) and place != "treino":
		there = place
	finder.stop()
	changed.emit()

@rpc("any_peer", "reliable")
func wants(on: bool, picks: Array) -> void:
	if multiplayer.get_remote_sender_id() != _peer:
		return
	ready_there = on
	if role == "host":
		_picks = picks.slice(0, 3).map(func(v): return clampi(int(v), 0, 11))
		var twice: bool = [0, 1, 2].any(func(k): return _picks.find(_picks[k]) != k) if _picks.size() == 3 else true
		if twice:
			_picks = []
			ready_there = false
	changed.emit()
	_launch()

@rpc("authority", "reliable")
func go(number: int, place: String, theirs: Array, mine: Array) -> void:
	_begin(number, place if game.PLACES.has(place) else "estadio", 1, mine, theirs)

# ---- os comandos

## Um botão teu: entra na luta daqui a LATE passos, nos dois lados.
func press(what: String) -> void:
	_bits |= 1 << KEYS.find(what)

func stick(go_: Vector3, lean: Vector2, guards: bool, charges: bool) -> void:
	_go = go_
	_lean = lean
	_held = (GUARDS if guards else 0) | (CHARGES if charges else 0)

func _write() -> Array:
	var turn := int(roundf(fposmod(atan2(_go.z, _go.x), TAU) / TAU * 4096.0)) & 0xfff
	var much := clampi(roundi(_go.length() * 15.0), 0, 15)
	var out := [_bits | _held, (roundi(_lean.x * 100.0) + 128) | ((roundi(_lean.y * 100.0) + 128) << 8) | (turn << 16) | (much << 28)]
	_bits = 0
	return out

func _obey(team: int, cmd: Array) -> void:
	var f = game.leader(team)
	var bits: int = cmd[0]
	var arm: int = cmd[1] & 0xffffffff
	if arm != 0:
		f.lean = Vector2(((arm & 0xff) - 128) / 100.0, (((arm >> 8) & 0xff) - 128) / 100.0)
		var turn := ((arm >> 16) & 0xfff) / 4096.0 * TAU
		f.go = Vector3(cos(turn), 0, sin(turn)) * (((arm >> 28) & 0xf) / 15.0)
	f.guarding = bits & GUARDS != 0
	f.charging = bits & CHARGES != 0
	for k in KEYS.size():
		if bits & (1 << k):
			game.obey(team, KEYS[k])

# ---- passo a passo

## Quanto tenho dele à minha frente.
func spare() -> int:
	return _got + 1 - tick

func run(real: float) -> void:
	# Quem vai à frente abranda um nada e quem vai atrás apressa-se, até andarem os dois a par.
	_late = minf(_late + real * (1.0 + clampf((spare() - _spare_there) * 0.01, -0.05, 0.05)), STEP * 3.0)
	var done := 0
	while live and _late >= STEP and done < 2:
		if _newest < tick + LATE:
			_newest = tick + LATE
			_mine[_newest] = _write()
		if not _theirs.has(tick) or (_again == tick and role == "client" and _again_with.is_empty()):
			break
		_late -= STEP
		done += 1
		_step()
	stall = 0.0 if done > 0 or _late < STEP else stall + real
	_talk(real, done > 0)

func _step() -> void:
	seed(_seed + tick * 7919)
	game.dice.seed = _seed + tick * 104729
	if _again == tick:
		_remake()
	_obey(0, _mine[tick] if game.my_team == 0 else _theirs[tick])
	_obey(1, _theirs[tick] if game.my_team == 0 else _mine[tick])
	game.step(STEP)
	if tick % CHECK == 0:
		_seen[tick] = pack()
		if role == "host":
			check.rpc_id(_peer, tick, _seen[tick])
			_seen.erase(tick)
		elif _due.has(tick):
			_compare(tick)
		_seen.erase(tick - CHECK * 10)
	_theirs.erase(tick)
	tick += 1
	if game.phase == "fim":
		live = false                         # acabou: cada um fica com a sua festa (os últimos comandos ainda seguem, em _process)

func _process(dt: float) -> void:
	if role == "" or not inside:
		return
	if not live:
		if _newest > _acked and _peer != 0:
			_talk(dt, false)
		return
	_quiet += dt
	if _quiet > QUIET:
		if role == "host":
			multiplayer.multiplayer_peer.disconnect_peer(_peer)
			_gone()
		else:
			_fail(tr("A ligação caiu"))

func _talk(real: float, fresh: bool) -> void:
	_send_in -= real
	if not fresh and _send_in > 0.0:
		return
	_send_in = STEP
	for old in _mine.keys():
		if old <= _acked and old < tick:
			_mine.erase(old)
	var data := PackedInt32Array()
	var first := _acked + 1
	for k in range(first, mini(_newest, first + MOST - 1) + 1):
		var cmd: Array = _mine[k]
		data.append(cmd[0])
		data.append(cmd[1] if cmd[1] < 0x80000000 else cmd[1] - 0x100000000)
	_sent += 1
	if fmod(_sent * 0.618, 1.0) < lossy:
		return
	cmds.rpc_id(_peer, first, _got, spare(), data)

@rpc("any_peer", "unreliable")
func cmds(first: int, ack: int, his_spare: int, data: PackedInt32Array) -> void:
	if multiplayer.get_remote_sender_id() != _peer or data.size() > MOST * 2:
		return
	_quiet = 0.0
	_acked = clampi(ack, _acked, _newest)
	_spare_there = his_spare
	for k in data.size() / 2:
		var at := first + k
		if at >= tick and at <= tick + 600 and not _theirs.has(at):
			_theirs[at] = [data[k * 2], data[k * 2 + 1]]
	while _theirs.has(_got + 1):
		_got += 1

# ---- conferir

const SIDE_FIELDS := 13
const ROUND_FIELDS := 7

func pack() -> PackedFloat32Array:
	var out := PackedFloat32Array([PHASES.find(game.phase), game.round_no, game.clock])
	for side in game.sides:
		var f = game.leader(side.team)
		out.append_array(PackedFloat32Array([side.lead, side.wins, side.life, side.energy, side.guard, side.swaps, side.bar, float(hash(f.state) & 0xfff), f.position.x, f.position.y, f.position.z, side.awake_t, float(side.awoke)]))
	return out

@rpc("authority", "unreliable")
func check(at: int, data: PackedFloat32Array) -> void:
	if not live or data.size() != 3 + 2 * SIDE_FIELDS:
		return
	_due[at] = data
	if _seen.has(at):
		_compare(at)

func _compare(at: int) -> void:
	var his: PackedFloat32Array = _due[at]
	var own: PackedFloat32Array = _seen[at]
	_due.erase(at)
	_seen.erase(at)
	var same := his[0] == own[0] and his[1] == own[1]
	for team in 2:
		var o := 3 + team * SIDE_FIELDS
		if absf(his[o] - own[o]) > 0.5 or absf(his[o + 7] - own[o + 7]) > 0.5:
			same = false
		for k in [2, 3, 4, 5, 6, 8, 9, 10, 11, 12]:
			if absf(his[o + k] - own[o + k]) > 0.02:
				same = false
	if same:
		_bad = 0
		return
	_bad += 1
	fixes += 1
	if his[0] == own[0] and his[1] == own[1]:
		# Pouca coisa: encosta-se ao que o anfitrião diz, e o resto acerta-se sozinho.
		for team in 2:
			var o := 3 + team * SIDE_FIELDS
			var side: Dictionary = game.sides[team]
			side.life = clampf(side.life + his[o + 2] - own[o + 2], 0.0, Rules.LIFE)
			side.energy = clampf(side.energy + his[o + 3] - own[o + 3], 0.0, Rules.ENERGY)
			side.guard = side.guard + his[o + 4] - own[o + 4]
			side.swaps = side.swaps + his[o + 5] - own[o + 5]
			side.bar = side.bar + his[o + 6] - own[o + 6]
			if his[o] == own[o] and int(side.lead) == int(own[o]) and game.phase == "luta":
				game.leader(team).position += Vector3(his[o + 8] - own[o + 8], his[o + 9] - own[o + 9], his[o + 10] - own[o + 10])
	if _bad >= 5 and _again < tick:
		lost.rpc_id(1)

## O convidado já não se entende: a ronda recomeça nos dois, com a vida que cada equipa tem no anfitrião.
@rpc("any_peer", "reliable")
func lost() -> void:
	if role == "host" and live and _again < tick:
		_again = tick + LATE + 30
		again.rpc_id(_peer, _again)

@rpc("authority", "reliable")
func again(at: int) -> void:
	_again = at
	_again_with = []

@rpc("authority", "reliable")
func again_with(data: Array) -> void:
	if data.size() == 2 + 2 * ROUND_FIELDS:
		_again_with = data

func _remake() -> void:
	if role == "host":
		_again_with = [game.round_no, game.clock]
		for side in game.sides:
			_again_with.append_array([side.wins, side.life, side.energy, side.bar, side.lead, side.awake_t, side.awoke])
		again_with.rpc_id(_peer, _again_with)
	var d := _again_with
	game.round_no = int(d[0]) - 1
	# Ressincronizar a mesma ronda também repõe o líder e o relógio de cada forma.
	for team in 2:
		var offset := 2 + team * ROUND_FIELDS
		var side: Dictionary = game.sides[team]
		side.wins = int(d[offset])
		side.lead = clampi(int(d[offset + 4]), 0, 2)
		side.awake_t = clampf(float(d[offset + 5]), 0.0, Rules.AWAKE_TIME)
		for id in side.crew:
			var f = game.pilots[id]
			var active: bool = f.slot == side.lead and side.awake_t > 0.0
			if f.awake != active:
				f.awake = active
				f.dress(int(Rules.KITS[f.base].desperta) if active else f.base)
	game.next_round()
	game.clock = float(d[1])
	for team in 2:
		var offset := 2 + team * ROUND_FIELDS
		var side: Dictionary = game.sides[team]
		side.life = maxf(float(d[offset + 1]), 1.0)
		side.energy = float(d[offset + 2])
		side.bar = float(d[offset + 3])
		side.awoke = bool(d[offset + 6])
	_bad = 0
	_due = {}
	_seen = {}
	_again_with = []
