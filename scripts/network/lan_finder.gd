extends Node
## Partidas na mesma rede Wi-Fi, sem ninguém escrever um IP. Quem cria uma partida responde a quem pergunta por ela
## (announce) e também a anuncia; quem procura (seek) pergunta à rede toda e fica com a lista do que ouviu (matches).
##
## Há telemóveis e routers que deitam fora as mensagens para toda a rede (broadcast): por isso quem procura pergunta também,
## um a um, aos 254 endereços da rede dele. Essas perguntas chegam sempre, e a resposta volta pelo mesmo caminho. O ponto de
## acesso de um dos telemóveis serve tão bem como um router.

const HOST_PORT := 27942               # onde quem cria a partida ouve as perguntas
const SEEK_PORT := 27943               # onde quem procura ouve os anúncios
const MARK := "voltara"
const ASK_EVERY := 1.0                 # quanto tempo entre perguntas, e entre anúncios
const SWEEP_EVERY := 4.0               # e entre voltas aos 254 endereços
const SWEEP_STEP := 24                 # quantos por fotograma: a volta demora uma fração de segundo e não entope o Wi-Fi
const FORGET := 4.5                    # uma partida calada há este tempo já não está lá
const MAX_PACKET := 400
const MAX_MATCHES := 8
# Interfaces que não são a rede de casa: dados móveis, VPN e as internas do telemóvel.
const NOT_LAN := ["lo", "rmnet", "ccmni", "pdp", "ppp", "tun", "tap", "clat", "v4-", "dummy", "ipsec", "epdg", "seth", "docker", "veth"]

signal changed                         # a lista mudou: entrou uma partida, saiu outra ou mudou o que ela diz

## O que se ouviu: ip, port, name, skin, arena, phone, id (e `seen`, em ms), a mais antiga primeiro.
var matches: Array[Dictionary] = []
var protocol := 0
var announcing: Dictionary = {}
var seeking := false
## Nos testes: endereços a mais a perguntar (o próprio computador não está nos 254 de rede nenhuma).
var also: Array[String] = []

var _udp: PacketPeerUDP
var _ask_in := 0.0
var _sweep_in := 0.0
var _queue: PackedStringArray = []

## Os endereços IPv4 deste aparelho nas redes de casa (192.168.…, 10.…, 172.16–31.…), o do Wi-Fi primeiro.
static func home_addresses() -> PackedStringArray:
	var wifi: PackedStringArray = []
	var others: PackedStringArray = []
	for face in IP.get_local_interfaces():
		var name := String(face.get("name", "")).to_lower()
		if NOT_LAN.any(func(start): return name.begins_with(start)):
			continue
		for address in face.get("addresses", []):
			if not is_home(String(address)):
				continue
			if name.contains("wlan") or name.begins_with("wl") or name.begins_with("ap") or name.begins_with("swlan"):
				wifi.append(String(address))
			else:
				others.append(String(address))
	wifi.append_array(others)
	return wifi

static func is_home(address: String) -> bool:
	var parts := address.split(".")
	if parts.size() != 4 or not Array(parts).all(func(part): return String(part).is_valid_int()):
		return false
	var first := int(parts[0])
	var second := int(parts[1])
	return first == 10 or (first == 192 and second == 168) or (first == 172 and second >= 16 and second <= 31)

## Quem cria: `card` diz o que os outros vêem (port, name, skin, arena, phone).
func announce(card: Dictionary, p_protocol: int) -> bool:
	stop()
	protocol = p_protocol
	announcing = card.duplicate()
	announcing["id"] = "%08x" % (randi() & 0x7fffffff)
	_udp = PacketPeerUDP.new()
	if _udp.bind(HOST_PORT) != OK:
		# Outra partida deste telemóvel ainda segura a porta: só os anúncios chegam lá.
		_udp.close()
		if _udp.bind(0) != OK:
			stop()
			return false
	# No Android é isto que pede ao Wi-Fi que não deite fora as mensagens para toda a rede.
	_udp.set_broadcast_enabled(true)
	_ask_in = 0.0
	set_process(true)
	return true

## Quem procura: a partir daqui `matches` vai-se enchendo.
func seek(p_protocol: int) -> bool:
	stop()
	protocol = p_protocol
	seeking = true
	_udp = PacketPeerUDP.new()
	if _udp.bind(SEEK_PORT) != OK:
		_udp.close()
		if _udp.bind(0) != OK:
			stop()
			return false
	_udp.set_broadcast_enabled(true)
	_ask_in = 0.0
	_sweep_in = 0.0
	set_process(true)
	return true

func stop() -> void:
	set_process(false)
	if _udp != null:
		_udp.close()
		_udp = null
	announcing = {}
	seeking = false
	_queue = []
	if not matches.is_empty():
		matches.clear()
		changed.emit()

func _ready() -> void:
	set_process(_udp != null)

func _exit_tree() -> void:
	stop()

func _process(dt: float) -> void:
	if _udp == null:
		return
	listen()
	_ask_in -= dt
	if _ask_in <= 0.0:
		_ask_in = ASK_EVERY
		if seeking:
			ask()
		else:
			for address in shout_addresses():
				tell(address, SEEK_PORT)
	if seeking:
		_sweep_in -= dt
		if _sweep_in <= 0.0:
			_sweep_in = SWEEP_EVERY
			_queue = sweep_addresses()
		for k in range(mini(SWEEP_STEP, _queue.size())):
			post(_queue[_queue.size() - 1], HOST_PORT, {"ask": MARK, "v": protocol})
			_queue.remove_at(_queue.size() - 1)
		forget()

func ask() -> void:
	var question := {"ask": MARK, "v": protocol}
	for address in shout_addresses() + PackedStringArray(also):
		post(address, HOST_PORT, question)
	# As partidas que já se conhecem: uma pergunta direta mantém-nas na lista.
	for found in matches:
		post(String(found.ip), HOST_PORT, question)

func shout_addresses() -> PackedStringArray:
	var out: PackedStringArray = ["255.255.255.255"]
	for address in home_addresses():
		out.append(address.get_slice(".", 0) + "." + address.get_slice(".", 1) + "." + address.get_slice(".", 2) + ".255")
	return out

func sweep_addresses() -> PackedStringArray:
	var out: PackedStringArray = []
	var mine := home_addresses()
	var nets: Array = []
	for address in mine:
		var net := address.substr(0, address.rfind(".") + 1)
		if nets.has(net) or nets.size() >= 3:
			continue
		nets.append(net)
		for last in range(254, 0, -1):
			if not mine.has(net + str(last)):
				out.append(net + str(last))
	return out

func tell(address: String, port: int) -> void:
	var card := announcing.duplicate()
	card["game"] = MARK
	card["v"] = protocol
	post(address, port, card)

func post(address: String, port: int, what: Dictionary) -> void:
	if _udp == null or _udp.set_dest_address(address, port) != OK:
		return
	# Uma rede que recusa (sem Wi-Fi, sem saída) não é um erro do jogo: tenta-se outra vez daí a nada.
	_udp.put_packet(JSON.stringify(what).to_utf8_buffer())

func listen() -> void:
	var patience := 64
	while patience > 0 and _udp != null and _udp.get_available_packet_count() > 0:
		patience -= 1
		var raw := _udp.get_packet()
		var from := _udp.get_packet_ip()
		var port := _udp.get_packet_port()
		if raw.size() == 0 or raw.size() > MAX_PACKET or from == "":
			continue
		var reader := JSON.new()
		if reader.parse(raw.get_string_from_utf8()) != OK or typeof(reader.data) != TYPE_DICTIONARY:
			continue
		var said: Dictionary = reader.data
		if not seeking:
			if str(said.get("ask", "")) == MARK and int(number(said.get("v"))) == protocol:
				tell(from, port)
		elif str(said.get("game", "")) == MARK and int(number(said.get("v"))) == protocol:
			hear(from, said)

static func number(value: Variant) -> float:
	return float(value) if typeof(value) in [TYPE_INT, TYPE_FLOAT] and is_finite(float(value)) else -1.0

static func words(value: Variant, longest: int) -> String:
	# O que vem da rede só se mostra depois de limpo: sem quebras de linha nem sinais de controlo, e curto.
	if typeof(value) != TYPE_STRING:
		return ""
	var clean := ""
	for letter in String(value).substr(0, longest * 2):
		if letter.unicode_at(0) >= 32 and letter.unicode_at(0) != 127:
			clean += letter
	return clean.strip_edges().substr(0, longest)

func hear(from: String, said: Dictionary) -> void:
	var port := int(number(said.get("port")))
	var id := words(said.get("id"), 16)
	if port < 1 or port > 65535 or id == "":
		return
	var card := {"ip": from.trim_prefix("::ffff:"), "port": port, "id": id, "skin": maxi(0, int(number(said.get("skin")))),
		"arena": words(said.get("arena"), 24), "phone": words(said.get("phone"), 24), "room": int(number(said.get("room"))), "seen": Time.get_ticks_msec()}
	for found in matches:
		if found.id == id:
			# A mesma partida, por outra porta da rede ou outra vez: fica o endereço por onde se ouviu primeiro.
			var before := [found.skin, found.arena, found.phone]
			found.seen = card.seen
			found.skin = card.skin
			found.arena = card.arena
			found.phone = card.phone
			if before != [found.skin, found.arena, found.phone]:
				changed.emit()
			return
	if matches.size() >= MAX_MATCHES:
		return
	matches.append(card)
	changed.emit()

func forget() -> void:
	var now := Time.get_ticks_msec()
	var before := matches.size()
	matches.assign(matches.filter(func(found): return now - int(found.seen) < FORGET * 1000.0))
	if matches.size() != before:
		changed.emit()
