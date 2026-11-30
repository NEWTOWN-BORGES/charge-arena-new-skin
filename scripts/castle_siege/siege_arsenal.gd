extends RefCounted
## O arsenal do Castle Siege para lá das abilidades:
## - as ARMAS que se compram na loja da partida (trocam o canhão até ao fim da partida);
## - o EQUIPAMENTO, num botão próprio com cargas que voltam com o tempo: granadas, minas e
##   armadilhas de choque;
## - as CARTAS DE MELHORIA: a moeda ganha na partida (tijolos e abates) vai enchendo a barra e,
##   a cada degrau, escolhe-se uma de três cartas; ficam até ao fim (algumas somam-se).

const WEAPONS := {
	"canhao": {"name": "Canhão", "short": "CANHÃO", "price": 0, "color": "8fe3ff",
		"interval": 0.25, "damage": 12.0, "levels": 1, "spread": 1.0, "range": 55.0,
		"about": "O canhão do robô: 4 tiros por segundo, 12 de dano (na cabeça ×1,6) e 1 nível a cada tijolo."},
	"rajada": {"name": "Fuzil de Rajada", "short": "RAJADA", "price": 650, "color": "ffd166",
		"interval": 0.4, "burst": 3, "burst_gap": 0.07, "damage": 14.0, "levels": 1, "spread": 0.4, "range": 68.0,
		"about": "Rajadas de três tiros certeiros (pouco desvio e mais alcance): 14 de dano cada e três tijolos de uma vez."},
	"metralhadora": {"name": "Metralhadora Pesada", "short": "METRALHADORA", "price": 800, "color": "ff9f43",
		"interval": 0.085, "damage": 7.0, "levels": 1, "spread": 1.8, "range": 50.0,
		"about": "Quase 12 tiros por segundo, a abrir um pouco: 7 de dano cada. Derrete muralhas e robôs de perto."},
	"cacadeira": {"name": "Caçadeira", "short": "CAÇADEIRA", "price": 700, "color": "ff6b6b",
		"interval": 0.72, "pellets": 8, "pellet_spread": 0.085, "damage": 8.0, "levels": 1, "range": 26.0,
		"about": "Oito chumbos de uma vez, de perto: até 64 de dano e uma cratera na muralha. Ao longe abre muito."},
	"granadas": {"name": "Lança-Granadas", "short": "LANÇA-GRANADAS", "price": 950, "color": "7bed9f",
		"interval": 0.8, "projectile": true, "damage": 45.0, "levels": 2, "radius": 2.6, "speed": 30.0, "range": 60.0,
		"about": "Granadas em arco que rebentam ao bater: 2 níveis aos tijolos num raio de 2,6 m e 45 de dano aos robôs."},
	"railgun": {"name": "Railgun", "short": "RAILGUN", "price": 1100, "color": "70a1ff",
		"interval": 1.2, "damage": 60.0, "levels": 2, "pierce": 6, "spread": 0.15, "range": 95.0, "width": 0.09, "life": 0.32,
		"about": "Um raio que atravessa até seis tijolos em fila (2 níveis cada) e tira 60 de vida: lento, mas certeiro ao longe."},
}
const WEAPON_ORDER := ["canhao", "rajada", "cacadeira", "metralhadora", "granadas", "railgun"]

const GEAR := {
	"granada": {"name": "Granadas", "short": "GRANADA", "price": 0, "refill": 120, "color": "7bed9f",
		"charges": 2, "recharge": 15.0, "radius": 3.4, "damage": 60.0, "levels": 2, "fuse": 1.7,
		"about": "Atira-se em arco para onde apontas: ressalta e rebenta ao fim de 1,7 s (ou logo, se bater num robô): 60 de dano e 2 níveis aos tijolos à volta."},
	"mina": {"name": "Minas", "short": "MINA", "price": 300, "refill": 150, "color": "ff4757",
		"charges": 2, "recharge": 18.0, "radius": 3.0, "damage": 75.0, "levels": 2, "life": 60.0,
		"about": "Fica no chão à tua frente e arma-se num segundo: rebenta quando um inimigo passa por cima (75 de dano). Perto do castelo inimigo, parte tijolos."},
	"choque": {"name": "Armadilha de Choque", "short": "CHOQUE", "price": 300, "refill": 150, "color": "eccc68",
		"charges": 2, "recharge": 18.0, "radius": 2.4, "damage": 15.0, "stun": 2.4, "life": 40.0,
		"about": "Uma placa elétrica no chão: quem lhe passar por cima fica atordoado 2,4 s (sem andar nem disparar) e leva 15."},
}
const GEAR_ORDER := ["granada", "mina", "choque"]

const CARDS := {
	"dano": {"name": "Mais Dano", "about": "+20% de dano dos tiros.", "color": "ff6b6b", "max": 3},
	"cadencia": {"name": "Cadência", "about": "+20% de tiros por segundo.", "color": "ffa502", "max": 3},
	"vida": {"name": "Blindagem", "about": "+30 de vida máxima.", "color": "2ed573", "max": 3},
	"veloz": {"name": "Turbo", "about": "+12% de velocidade a andar e a correr.", "color": "1e90ff", "max": 2},
	"mira": {"name": "Mira Firme", "about": "-40% de desvio dos tiros.", "color": "eccc68", "max": 2},
	"renascer": {"name": "Renascer Rápido", "about": "Renasces 1 segundo mais depressa.", "color": "a29bfe", "max": 2},
	"vampiro": {"name": "Vampiro", "about": "Cada tiro num robô devolve-te 20% do dano em vida.", "color": "e84393", "max": 2},
	"explosivas": {"name": "Balas Explosivas", "about": "Cada tiro rebenta onde bate: 1 nível aos tijolos à volta (1,2 m).", "color": "ff7f50", "max": 1},
	"ouro": {"name": "Tijolos de Ouro", "about": "+50% de moeda por tijolo partido.", "color": "f9ca24", "max": 2},
	"ultimate": {"name": "Carga Rápida", "about": "A ultimate carrega 40% mais depressa.", "color": "6c5ce7", "max": 2},
	"granadeiro": {"name": "Granadeiro", "about": "+1 carga de equipamento e cargas 30% mais rápidas.", "color": "7bed9f", "max": 2},
	"couraca": {"name": "Couraça", "about": "-15% de dano recebido.", "color": "95a5a6", "max": 2},
}
const CARD_STEPS := [300, 800, 1500, 2400, 3500, 4800, 6400, 8300, 10500]

static func weapon(id: String) -> Dictionary:
	return WEAPONS.get(id, WEAPONS.canhao)

static func gear(id: String) -> Dictionary:
	return GEAR.get(id, GEAR.granada)

static func card(id: String) -> Dictionary:
	return CARDS.get(id, {})

static func color(id: String) -> Color:
	var d: Dictionary = WEAPONS.get(id, GEAR.get(id, CARDS.get(id, {})))
	return Color(String(d.get("color", "ffffff")))

static func icon_path(id: String) -> String:
	return "res://art/castle_siege/icons/%s.png" % id

## Três cartas diferentes ao acaso (das que ainda não estão no máximo).
static func offer(have: Array, rng: RandomNumberGenerator) -> Array:
	var pool: Array = []
	for id in CARDS:
		if have.count(id) < int(CARDS[id].get("max", 1)):
			pool.append(id)
	var out: Array = []
	while out.size() < 3 and not pool.is_empty():
		var k: int = rng.randi_range(0, pool.size() - 1)
		out.append(pool[k])
		pool.remove_at(k)
	return out
