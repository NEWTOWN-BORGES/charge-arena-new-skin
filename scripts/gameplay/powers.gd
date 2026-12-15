extends RefCounted
## Power shop and kit. A pilot takes three powers into a match: two bought here and
## equipped in the kit, plus the ultimate that comes with the skin. Tijolos destroyed in
## any mode are the currency. Progress stays on this device.
const CONFIG_PATH = "user://powers.cfg"
const SecurityGuard = preload("res://systems/security/SecurityGuard.gd")
# charge: enemy bricks to destroy in the match before it can be fired the first time.
# wait: seconds before it can be fired again, once it has been.
# price: tijolos accumulated across matches to buy it in the shop.
const CATALOG = [
	{"id": "blast", "short": "EXPLOSÃO", "name": "EXPLOSÃO", "kind": "ataque", "charge": 4, "wait": 7, "price": 0, "color": "ffb36b",
		"about": "Uma bala que rebenta ao acertar: 2 de dano a tudo o que for inimigo à volta."},
	{"id": "rapid", "short": "METRALHA", "name": "METRALHADORA", "kind": "ataque", "charge": 6, "wait": 13, "price": 120, "color": "ffe978",
		"about": "Uma rajada de 10 balas seguidas, umas atrás das outras, sem tirar o dedo do botão."},
	{"id": "air", "short": "LEQUE", "name": "RAJADA DE AR", "kind": "ataque", "charge": 7, "wait": 10, "price": 0, "color": "90e6ff",
		"about": "Cinco balas de uma vez num leque à frente do piloto, cada uma com 2 de dano."},
	{"id": "ghost", "short": "FANTASMA", "name": "BALAS FANTASMA", "kind": "ataque", "charge": 3, "wait": 11, "price": 150, "color": "c8a8ff",
		"about": "Oito segundos com as balas a atravessar pilares, barreiras e obstáculos. As paredes continuam a reflectir."},
	{"id": "laser", "short": "LASER", "name": "RAIO LASER", "kind": "ataque", "charge": 11, "wait": 19, "price": 420, "color": "ff6b7a",
		"about": "Uma lança contínua durante 3 segundos, que morde a cada meio segundo e **dobra uma vez na parede**: com o ângulo certo apanha a muralha de frente e ainda leva o resto do feixe para outro lado. Atravessa bumpers e barreiras, e enquanto está acesa a pistola cala-se."},
	{"id": "rebuild", "short": "REPOR", "name": "RECONSTRUÇÃO", "kind": "defesa", "charge": 9, "wait": 21, "price": 320, "color": "9fe37a",
		"about": "Sete tijolos teus voltam inteiros ao campo, os mais próximos da baliza primeiro, cada um dentro de um anel de luz."},
	{"id": "mirror", "short": "ESPELHO", "name": "CAPA ESPELHO", "kind": "defesa", "charge": 7, "wait": 15, "price": 360, "color": "7fe6ff",
		"about": "4,5 segundos de capa nos teus tijolos: a bala inimiga volta como bala de boost — mais rápida, 2 de dano e sem ricochete."},
	{"id": "walls", "short": "MURALHA", "name": "MURALHAS", "kind": "defesa", "charge": 6, "wait": 17, "price": 180, "color": "dbdf9a",
		"about": "Muralhas sobem à frente de cada banco de tijolos teus durante 6,5 segundos e voltam à terra. Deixam frestas: o rival ainda acerta, mas tem de apontar."},
	{"id": "stun", "short": "CHOQUE", "name": "PULSO DE CHOQUE", "kind": "defesa", "charge": 9, "wait": 18, "price": 280, "color": "b9e6ff",
		"about": "Uma onda limpa todas as balas do campo e deixa o rival — e os obstáculos móveis — atordoados 4,5 segundos."},
	{"id": "weld", "short": "SOLDA", "name": "SOLDA RÁPIDA", "kind": "vida", "charge": 5, "wait": 15, "price": 200, "color": "8fe0a8",
		"about": "Uma vida de volta em cada tijolo teu que já levou pancada. Não levanta os que caíram — para isso é a Reconstrução — mas é barata e rápida, e uma muralha inteira a meia vida fica outra vez inteira."},
	{"id": "thorns", "short": "ESPINHOS", "name": "ESPINHOS", "kind": "defesa", "charge": 9, "wait": 19, "price": 240, "color": "e8a0ff",
		"about": "Oito segundos de espinhos na tua muralha: cada bala do rival que parta um tijolo teu tira uma vida ao piloto que a disparou. Quanto mais ele insistir, mais caro lhe fica."},
	{"id": "freeze", "short": "GELO", "name": "GELO", "kind": "debuff", "charge": 8, "wait": 17, "price": 300, "color": "a8dcff",
		"about": "Cinco segundos de gelo no rival: anda a menos de metade da velocidade, demora o dobro do tempo entre tiros e não pode usar nenhuma abilidade nem a ultimate enquanto durar. Não o atordoa — deixa-o lento e desarmado, que é pior para quem precisa de apontar."},
	{"id": "magnet", "short": "ÍMAN", "name": "ÍMAN", "kind": "buff", "charge": 8, "wait": 15, "price": 340, "color": "ffd06b",
		"about": "Sete segundos com as tuas balas a curvar na direcção do tijolo inimigo mais próximo da rota delas. Salva o tiro que ia passar de raspão; não dispara por ti, uma bala apontada ao lado errado continua errada."},
	{"id": "pierce", "short": "PERFURA", "name": "PERFURANTE", "kind": "ataque", "charge": 10, "wait": 17, "price": 400, "color": "ff8f6b",
		"about": "Seis segundos com as balas a atravessar o tijolo que partem e a seguir caminho. Contra uma muralha de quatro fileiras, um tiro certeiro abre um corredor em vez de uma mossa."},
	# The second shelf: answers to the ultimates and halves of combinations.
	{"id": "sniper", "short": "CERTEIRO", "name": "TIRO CERTEIRO", "kind": "ataque", "charge": 8, "wait": 14, "price": 260, "color": "f5f07a",
		"about": "Uma bala ao dobro da velocidade que tira 3 vidas ao tijolo e não ricocheteia. Se apanhar o piloto rival, tira-lhe 2 vidas e deixa-o no chão 1,2 segundos — o tempo certo para ele não disparar a ultimate que estava a carregar."},
	{"id": "cluster", "short": "FRAGMENTA", "name": "FRAGMENTAÇÃO", "kind": "ataque", "charge": 7, "wait": 13, "price": 220, "color": "ffa35c",
		"about": "Um obus lento que rebenta no primeiro sítio em que toca e lança seis estilhaços em leque para trás, um ricochete cada. Contra muralhas levantadas, os estilhaços voltam a entrar por cima."},
	{"id": "drain", "short": "DRENO", "name": "DRENO", "kind": "ataque", "charge": 8, "wait": 18, "price": 380, "color": "c46bff",
		"about": "Rouba 4 de carga à ultimate do rival e passa-a para a tua. Usado durante os dois segundos em que ele carrega a ultimate, interrompe-a: perde a ultimate e o tempo de espera."},
	{"id": "ricochet", "short": "RICOCHETE", "name": "RICOCHETE", "kind": "ataque", "charge": 6, "wait": 11, "price": 180, "color": "5cf0c8",
		"about": "Uma bala com quatro ricochetes extra que passa a tirar 2 vidas depois da primeira parede. Com o Íman, curva para os tijolos escondidos atrás dos pilares."},
	{"id": "emp", "short": "EMP", "name": "PULSO EMP", "kind": "ataque", "charge": 10, "wait": 22, "price": 440, "color": "7fb2ff",
		"about": "Desliga tudo o que o rival tem ligado — espelho, muralhas, couraça, espinhos, íman, cúpula, sobrecarga — e atrasa 5 segundos as habilidades dele. A resposta a uma defesa montada."},
	{"id": "mortar", "short": "MORTEIRO", "name": "MORTEIRO", "kind": "ataque", "charge": 9, "wait": 16, "price": 340, "color": "ff7a5c",
		"about": "Um tiro em arco por cima de muralhas, espelho e barreiras que cai no tijolo mais forte do fundo da muralha rival: 2 de dano em área. O espelho não o devolve e as muralhas não o param."},
	{"id": "dome", "short": "CÚPULA", "name": "CÚPULA", "kind": "defesa", "charge": 8, "wait": 20, "price": 360, "color": "8fe8ff",
		"about": "Seis segundos com a tua muralha debaixo de uma cúpula que anula todo o dano das ultimates: sol, meteoros, trovoada e as ondas da singularidade. Não pára as balas normais — é para a hora da ultimate."},
	{"id": "slow", "short": "LENTO", "name": "CAMPO LENTO", "kind": "defesa", "charge": 7, "wait": 17, "price": 300, "color": "a0f0a0",
		"about": "Seis segundos com as balas do rival a andar a metade da velocidade na tua metade do campo. Trava a metralhadora, a rajada e a sobrecarga, e dá tempo para te pores à frente."},
	{"id": "sponge", "short": "ESPONJA", "name": "ESPONJA", "kind": "defesa", "charge": 7, "wait": 18, "price": 320, "color": "ffd35c",
		"about": "Cinco segundos em que a tua muralha absorve as balas do rival em vez de levar dano, e cada bala absorvida carrega +1 em todos os teus botões. Quanto mais ele disparar, mais depressa chega a tua ultimate."},
	{"id": "immune", "short": "IMUNE", "name": "IMUNIDADE", "kind": "defesa", "charge": 6, "wait": 18, "price": 240, "color": "f0f0ff",
		"about": "Limpa o gelo de imediato — é a única habilidade que funciona congelado — e deixa-te imune a gelo e atordoamento durante 6 segundos: pulso de choque, tiro certeiro e o chão das ultimates."},
]
# One ultimate per skin (see Skins.CATALOG["ultimate"]). They are never bought: the skin
# brings its own, in the third slot, and all of them spend two seconds charging up first.
# Thirteen and not twenty: a whole match now destroys thirty to forty-five bricks, and at
# twenty the ultimate was arriving once, near the end, or not at all.
const ULTIMATE_CHARGE = 13
# Every ultimate waits the same long half minute between outings.
const ULTIMATE_WAIT = 34
const ULTIMATES = [
	{"id": "sun_ray", "short": "SOL", "name": "COROA SOLAR", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "ffe45c",
		"about": "Um raio de sol grosso que atravessa a arena e segue para lá dela: 2 de dano em tudo o que apanha, largo o bastante para quatro tijolos em fila."},
	{"id": "sun_beam", "short": "RAIO", "name": "RAIO DE ELITE", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "ffe45c",
		"about": "O raio solar que o HÉLIO ensinou ao BIT: da largura de dois tijolos: em cada fila que atravessa acerta nos dois tijolos mais perto do raio, 2 de dano, e dura tanto como o raio solar original."},
	{"id": "meteors", "short": "METEOROS", "name": "CHUVA DE METEOROS", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "cbb2ff",
		"about": "Um segundo de meteoros roxos e amarelos a cair sobre metade do campo do rival, 1 de dano cada."},
	{"id": "thunder", "short": "TROVOADA", "name": "TROVOADA", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "7fe6ff",
		"about": "Dois segundos de raios a cair ao acaso no campo do rival, 2 de dano cada."},
	{"id": "singularity", "short": "VÓRTICE", "name": "SINGULARIDADE", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "ff4d5e",
		"about": "Três ondas de choque caem do céu e varrem a arena: tudo o que apanham perde o rumo e é arrastado em câmara lenta até ao Eclipse. Quando está tudo compactado, o núcleo larga uma só onda enorme, que corre o mapa todo e sai para lá dele: 3 de dano na primeira fila da muralha do rival, 2 na de trás e 1 nas seguintes."},
	{"id": "sentries", "short": "SENTINELAS", "name": "SENTINELAS", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "ff9b54",
		"about": "Duas miniguns automáticas ficam de pé no meio do ringue. Disparam sozinhas, 2 de dano e sem ricochete, atacam a muralha do rival e metem golo se a baliza já estiver aberta. São resistentes — 5 vidas cada — mas estão expostas."},
	{"id": "bloom", "short": "FLORIR", "name": "FLORESCER", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "9fe37a",
		"about": "Cura 2 de vida em cada tijolo teu; os que já estão inteiros ganham mais 2 e crescem."},
	{"id": "plunder", "short": "PILHAGEM", "name": "PILHAGEM", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "ffcf5a",
		"about": "As duas muralhas cruzam-se no ar, tijolo a tijolo e cada um a sua velocidade, e assentam em espelho do lado contrario. Quando pousam, o que ele tinha passa a ser teu."},
	{"id": "surge", "short": "SOBRECARGA", "name": "SOBRECARGA", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "ff5cc0",
		"about": "Seis segundos com a manopla em sobrecarga: cada tiro teu sai turbinado, com 2 de dano, e a cadencia duplica."},
	{"id": "volley", "short": "MÍSSEIS", "name": "CHUVA DE MÍSSEIS", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "ff8a3d",
		"about": "O casulo do ombro dispara quatro mísseis, um atrás do outro, com fogo e rasto de fumo. Caem ao acaso sobre a muralha do rival e cada um rebenta numa área pequena: 2 de dano."},
	{"id": "plating", "short": "COURACA", "name": "COURACA DE CRISTAL", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "ffc61a",
		"about": "Sete segundos com a tua muralha blindada a cristal: cada pancada que lhe acerta perde uma vida pelo caminho. O tiro normal deixa de lhe fazer nada, o turbinado tira 1 em vez de 2 e uma ultimate de 3 tira 2."},
]
# The pilots between the bosses are nobody in particular: no skin of their own, no name to
# remember. What they bring is one of these - a plain ultimate, built out of what the shop
# already does, tuned down. They are meant to be recognised on sight after the second time,
# not studied.
const BASIC_ULTIMATES = [
	{"id": "b_charge", "short": "CARGA+", "name": "DISPARO AMPLIFICADO", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "ffdf8a", "about": "O disparo potente do kit com mais 15% de velocidade e preparação dourada."},
	{"id": "b_quick", "short": "RÁPIDA+", "name": "CADÊNCIA AMPLIFICADA", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "e9baff", "about": "A habilidade de cadência dura mais 25%, com preparação violeta."},
	{"id": "b_fan", "short": "LEQUE+", "name": "LEQUE AMPLIFICADO", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "b4fff4", "about": "A habilidade de leque ganha dois projéteis e uma preparação luminosa própria."},
	{"id": "b_salvo", "short": "SALVA", "name": "SALVA", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "ffc978",
		"about": "Tres leques seguidos, a metade da rajada do Salvo."},
	{"id": "b_hail", "short": "GRANIZO", "name": "GRANIZO", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "cbb2ff",
		"about": "Cinco pedras pequenas sobre a muralha do rival, uma vida cada."},
	{"id": "b_spark", "short": "FAISCA", "name": "FAISCA", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "7fe6ff",
		"about": "Tres descargas curtas, duas vidas cada, sem a tempestade a volta."},
	{"id": "b_patch", "short": "REMENDO", "name": "REMENDO", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "8fe0a8",
		"about": "A soldadura do kit com reparação extra em um de cada quatro blocos."},
	{"id": "b_bar", "short": "BARREIRA", "name": "BARREIRA", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "dbdf9a",
		"about": "As muralhas do kit com mais 20% de duração e preparação luminosa."},
	{"id": "b_push", "short": "EMPURRAO", "name": "EMPURRAO", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "b9e6ff",
		"about": "Uma onda limpa o campo de balas e atordoa quem estiver do outro lado."},
	{"id": "b_slow", "short": "LASTRO", "name": "LASTRO", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "a8dcff",
		"about": "O gelo do kit com mais 20% de duração e preparação azul-clara."},
	{"id": "b_forge", "short": "BAZUCA", "name": "BAZUCA IMPERIAL", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "7fe6c8",
		"about": "O braço transforma-se numa bazuca e dispara um foguete pela mira: rebenta no primeiro tijolo que encontra e dá 2 de dano numa área grande."},
	{"id": "b_aim", "short": "MIRA", "name": "MIRA", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "ffd06b",
		"about": "A atração do kit dura mais 20%, com preparação dourada."},
	{"id": "b_drill", "short": "FURA", "name": "FURA", "kind": "ultimate", "charge": ULTIMATE_CHARGE, "wait": ULTIMATE_WAIT, "price": 0, "color": "ff8f6b",
		"about": "A perfuração do kit dura mais 20%, com preparação coral."},
]

# The kit every pilot starts with, and how many bought powers it holds. The third slot is
# always the skin's ultimate, so it is neither bought nor equipped.
# Saves written by the old unlocked test builds have everything open and a full wallet.
# The demo refuses to read them: a stored file without this stamp is left behind and the
# run starts from nothing, which is the whole point of a progression build.
const SAVE_VERSION = 3
const STARTER_KIT = ["blast", "air"]
const KIT_SIZE = 2
# Testing build: set to false so all powers except the starter kit are locked until bought.
const UNLOCK_ALL_FOR_TESTS = false
const TEST_WALLET = 0
# Testing build: the ultimate starts a match already charged, so it can be tried out
# without farming twenty bricks first.
const START_WITH_ULTIMATE_FOR_TESTS = false
var config_path = CONFIG_PATH
var unlock_all = UNLOCK_ALL_FOR_TESTS
var bricks = 0
var owned: Array = STARTER_KIT.duplicate()
var kit: Array = STARTER_KIT.duplicate()
# The mini tutorial in the match (a bubble over the first power to light up) ends the first
# time a power is used.
var tutorial_done = false

static func all_ids() -> Array:
	return CATALOG.map(func(entry): return String(entry.id))

static func index_of(id: String) -> int:
	for index in range(CATALOG.size()):
		if CATALOG[index].id == id:
			return index
	return -1

static func wait_of(id: String) -> float:
	# How long this power sits out after being fired.
	var found: Dictionary = entry(id)
	return float(found.get("wait", 0)) if not found.is_empty() else 0.0

# Relics occupy the third slot, but activate a normal power immediately.
static func relic(id: String) -> Dictionary:
	if id.begins_with("relic_") and id.substr(6).is_valid_int():
		var i = int(id.substr(6))
		var skins = preload("res://scripts/progression/skins.gd").CATALOG
		if i >= 24 and i < skins.size() and skins[i].get("ultimate", "") == id:
			return skins[i]
	return {}

static func base_id(id: String) -> String:
	return String(relic(id).get("boost", id)) if id.begins_with("relic_") else id

static func entry(id: String) -> Dictionary:
	if id.begins_with("relic_"):
		var skin = relic(id)
		var base = index_of(String(skin.get("boost", "")))
		if base < 0:
			return {}
		var upgraded: Dictionary = CATALOG[base].duplicate()
		upgraded.id = id
		upgraded.short += " ×2"
		upgraded.color = skin.light
		return upgraded
	# Bought powers first, then the skin ultimates, which share the same shape.
	var index = index_of(id)
	if index >= 0:
		return CATALOG[index]
	for ultimate in ULTIMATES:
		if ultimate.id == id:
			return ultimate
	for basic in BASIC_ULTIMATES:
		if basic.id == id:
			return basic
	return {}

static func is_ultimate(id: String) -> bool:
	return ULTIMATES.any(func(entry_data): return entry_data.id == id) or BASIC_ULTIMATES.any(func(entry_data): return entry_data.id == id)

func affordable() -> Array:
	# Powers the wallet already pays for and the pilot does not own: what the menu points at.
	return CATALOG.filter(func(entry): return int(entry.price) > 0 and not is_owned(String(entry.id)) and bricks >= int(entry.price))

func is_owned(id: String) -> bool:
	return owned.has(id) or (unlock_all and index_of(id) >= 0)

func can_buy(id: String) -> bool:
	var found: Dictionary = entry(id)
	return not found.is_empty() and not is_owned(id) and bricks >= int(found.price)

func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	bricks -= int(entry(id).price)
	owned.append(id)
	return true

func equip(slot: int, id: String) -> bool:
	# A power sits in one slot at a time; equipping it where it already is swaps the two.
	if slot < 0 or slot >= KIT_SIZE or not is_owned(id):
		return false
	var current = kit.find(id)
	if current == slot:
		return false
	if current >= 0:
		kit[current] = kit[slot]
	kit[slot] = id
	return true

func add_bricks(count: int) -> void:
	bricks += maxi(count, 0)

func loadout(ultimate: String) -> Array:
	# The three powers taken into a match, in button order.
	return [kit[0], kit[1], ultimate]

func load_preferences() -> void:
	var config = ConfigFile.new()
	if config.load(config_path) != OK:
		return
	var saved_version = int(config.get_value("powers", "version", 1))
	if saved_version < 2:
		return
	if config.has_section("_security") and not SecurityGuard.verify_config(config, "powers"):
		# Detectado arquivo de save adulterado por mod / hex editor
		return
	# Version 3 closes the shop for new installs, not for earned version-2 saves.
	if saved_version < SAVE_VERSION and not FileAccess.file_exists(config_path + ".before-v3"):
		DirAccess.copy_absolute(config_path, config_path + ".before-v3")
	bricks = maxi(int(config.get_value("powers", "bricks", 0)), 0)
	tutorial_done = bool(config.get_value("powers", "tutorial_done", false))
	owned = all_ids() if unlock_all else STARTER_KIT.duplicate()
	if unlock_all:
		bricks = maxi(bricks, TEST_WALLET)
	for id in Array(config.get_value("powers", "owned", [])):
		if id is String and index_of(id) >= 0 and not owned.has(id):
			owned.append(id)
	var saved = Array(config.get_value("powers", "kit", []))
	for slot in range(KIT_SIZE):
		var id = saved[slot] if slot < saved.size() else ""
		kit[slot] = id if id is String and is_owned(id) and not kit.slice(0, slot).has(id) else STARTER_KIT[slot]

func save_preferences() -> Error:
	var config = ConfigFile.new()
	config.set_value("powers", "version", SAVE_VERSION)
	config.set_value("powers", "bricks", bricks)
	config.set_value("powers", "owned", owned)
	config.set_value("powers", "kit", kit)
	config.set_value("powers", "tutorial_done", tutorial_done)
	SecurityGuard.sign_config(config, "powers")
	return config.save(config_path)
