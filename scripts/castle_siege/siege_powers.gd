extends RefCounted
## As abilidades e ultimates do jogo adaptadas ao Castle Siege (1ª pessoa, castelos de tijolos).
## Nomes, cores e ícones são os do jogo (Powers); aqui ficam o que fazem neste modo, o preço em
## moeda da partida e o tempo de espera.
##
## As ultimates têm a preparação do jogo (2 s, o selo a fechar-se sobre o robô) antes de sair.
##
## Moeda (tijolos da partida): cada nível de tijolo inimigo partido dá 10 (um tijolo tem três:
## grande, pequeno e muito pequeno), cada abate dá 100. Todos começam a partida iguais: as duas
## abilidades de base e 500 de moeda. A loja abre ao nascer na base (para comprar antes de
## sair) e a qualquer momento durante a partida; os preços cabem numa partida (o canhão dá
## ~40 por segundo a acertar no castelo inimigo).

const Powers = preload("res://scripts/gameplay/powers.gd")
const Skins = preload("res://scripts/progression/skins.gd")

const COINS_PER_LEVEL := 30
const COINS_PER_KILL := 100
const START_COINS := 700
const STARTER := ["gancho", "bolha"]       # as duas que todos trazem, de graça
# As do MATA-MATA (todos contra todos, arbustos, rio, bichos e barões): lá só há estas; ficam fora de
# ACTIVE, por isso o Castle Siege não as mostra. Funcionam em scripts/brawl/brawl_powers.gd.
const BRAWL := ["bumerangue", "radar", "arbusto", "isco", "marca", "troca", "drone", "barril",
	"surpresa", "eco", "portal", "isca", "choque_rio", "domador", "provocar"]
const BRAWL_STARTER := ["bumerangue", "radar"]
const INITIAL := ["gancho", "jato", "ariete", "bolha", "trampolim"]
# Apenas poderes com funcionamento efetivo no conjunto de regras atual.
const ACTIVE := ["gancho", "jato", "ariete", "bolha", "trampolim", "blast", "air", "rapid",
	"laser", "rebuild", "walls", "magnet", "pierce", "sniper", "cluster", "ricochet", "mortar"]
const ULTIMATE_FULL := 100.0               # carga da ultimate
const ULTIMATE_PER_LEVEL := 3.0            # cada nível de tijolo inimigo partido (não pelas ultimates)
const ULTIMATE_PER_KILL := 20.0
const ULTIMATE_PER_SECOND := 0.4           # e devagar, sozinha
const ULTIMATE_WAIT := 30.0                # espera depois de usada (sem carregar)
const NO_ULTIMATE_SKIN := "b_charge"       # o BIT não tem ultimate no jogo: leva o Disparo Amplificado
const ICON_OF := {"b_charge": "blast", "b_forge": "surge", "sun_beam": "sun_ray"}

# ready: já funciona neste modo. As que dependem de haver robôs inimigos (atordoar, gelar,
# roubar carga, devolver tiros…) chegam com os bots.
const ABILITIES := {
	"blast": {"price": 0, "wait": 7.0, "ready": true,
		"about": "Um tiro carregado voa pela linha e rebenta onde bater (a explosão do jogo): 2 níveis aos tijolos num raio de 2 m e 35 de dano aos robôs."},
	"air": {"price": 0, "wait": 8.0, "ready": true,
		"about": "Cinco tiros de uma vez, em leque à frente, como uma caçadeira: 1 nível a cada tijolo e 10 de dano a cada robô que apanharem."},
	"rapid": {"price": 360, "wait": 14.0, "ready": true,
		"about": "Três segundos de cadência a triplicar, sem perder pontaria."},
	"ghost": {"price": 450, "wait": 16.0, "ready": true,
		"about": "Oito segundos com os tiros a atravessar os blocos do mapa (não os tijolos): acerta no castelo escondido atrás de uma parede."},
	"laser": {"price": 1260, "wait": 20.0, "ready": true,
		"about": "Quatro segundos do raio laser do jogo pela mira (segue-a), que dobra uma vez na primeira parede do mapa e corta: a cada décimo de segundo 1 nível aos dois primeiros tijolos e 4 de dano aos robôs."},
	"rebuild": {"price": 600, "wait": 22.0, "ready": true,
		"about": "Sete tijolos partidos do teu castelo voltam inteiros, os mais perto do portão primeiro, cada um num anel de luz."},
	"mirror": {"price": 1080, "wait": 18.0, "ready": false,
		"about": "Quatro segundos e meio com os tiros inimigos que batem no teu castelo a voltar para trás, contra quem os disparou."},
	"walls": {"price": 450, "wait": 16.0, "ready": true,
		"about": "Levanta à tua frente a muralha de aço do jogo (5 m de largo, 2,4 m de alto), que tapa os tiros dos dois lados durante 10 segundos e volta à terra."},
	"stun": {"price": 840, "wait": 18.0, "ready": false,
		"about": "Uma onda à tua volta (8 m) que atordoa 2 segundos os robôs inimigos que apanhar."},
	"weld": {"price": 900, "wait": 22.0, "ready": true,
		"about": "Mais uma vida a cada tijolo do teu castelo que já levou pancada (não levanta os partidos)."},
	"thorns": {"price": 720, "wait": 20.0, "ready": false,
		"about": "Oito segundos de espinhos no teu castelo: quem partir um tijolo teu perde 6 de vida."},
	"freeze": {"price": 900, "wait": 18.0, "ready": false,
		"about": "Um tiro gelado: o robô que apanhar fica a metade da velocidade e sem abilidades nem ultimate durante 4 segundos."},
	"magnet": {"price": 600, "wait": 16.0, "ready": true,
		"about": "Sete segundos com os tiros a curvar para o tijolo inimigo mais perto da mira: salva o tiro que ia passar de raspão."},
	"pierce": {"price": 1200, "wait": 18.0, "ready": true,
		"about": "Seis segundos com cada tiro a atravessar até três tijolos em fila: abre um corredor na muralha em vez de uma mossa."},
	"sniper": {"price": 480, "wait": 14.0, "ready": true,
		"about": "Um tiro certeiro, já, sem desvio: tira 3 níveis ao tijolo (parte-o inteiro), ou 45 de vida a um robô e deixa-o atordoado 1 segundo."},
	"cluster": {"price": 660, "wait": 14.0, "ready": true,
		"about": "Uma granada em arco cai no círculo que escolhes, rebenta e lança seis estilhaços à volta: 1 nível em cada sítio e dano aos robôs."},
	"drain": {"price": 1140, "wait": 20.0, "ready": false,
		"about": "Um tiro que rouba um quarto da carga da ultimate do robô inimigo que acertar e a passa para a tua."},
	"ricochet": {"price": 540, "wait": 12.0, "ready": true,
		"about": "Seis segundos com os tiros a ressaltar até três vezes nos blocos do mapa, e a tirar 2 níveis depois do primeiro ressalto."},
	"emp": {"price": 1320, "wait": 24.0, "ready": false,
		"about": "Desliga as defesas ligadas do inimigo (couraça, espelho, muralhas, cúpula, escudo) e atrasa-lhe 5 segundos as abilidades."},
	"mortar": {"price": 720, "wait": 16.0, "ready": true,
		"about": "A bomba do jogo, em arco por cima de tudo, cai no círculo que escolhes: 2 níveis aos tijolos de cima e 30 de dano aos robôs."},
	"dome": {"price": 1080, "wait": 22.0, "ready": false,
		"about": "Oito segundos com o teu castelo debaixo de uma cúpula que anula o dano das ultimates inimigas."},
	"slow": {"price": 900, "wait": 18.0, "ready": false,
		"about": "Seis segundos de um campo à tua volta (10 m) onde os tiros e os robôs inimigos andam a metade da velocidade."},
	"sponge": {"price": 960, "wait": 20.0, "ready": false,
		"about": "Cinco segundos em que o teu castelo absorve os tiros inimigos, e cada tiro absorvido carrega as tuas abilidades e a ultimate."},
	"immune": {"price": 720, "wait": 18.0, "ready": false,
		"about": "Limpa o gelo e o atordoamento e deixa-te imune a eles durante 6 segundos."},
	# As próprias do Castle Siege (para o cerco: subir, voar, arrombar, aguentar e saltar).
	"gancho": {"price": 420, "wait": 9.0, "ready": true,
		"about": "Um gancho voa até onde apontas (34 m) e puxa-te até lá num instante: sobe às muralhas, às torres e às plataformas, ou foge de uma luta."},
	"jato": {"price": 480, "wait": 12.0, "ready": true,
		"about": "Dois segundos e meio de mochila a jato: sobes e voas por cima das muralhas, a disparar lá de cima."},
	"ariete": {"price": 560, "wait": 11.0, "ready": true,
		"about": "Investes 14 m em frente como um aríete: 2 níveis a cada tijolo inimigo no caminho e 35 de dano (e um empurrão) a quem apanhares."},
	"bolha": {"price": 520, "wait": 16.0, "ready": true,
		"about": "Uma bolha de energia à tua volta durante 5 segundos que aguenta 70 de dano antes de rebentar."},
	"trampolim": {"price": 380, "wait": 14.0, "ready": true,
		"about": "Uma plataforma de salto no chão (20 s): quem lhe passar por cima (tu, a tua equipa ou o inimigo) voa alto e longe."},
	# As do MATA-MATA (BRAWL).
	"bumerangue": {"price": 450, "wait": 8.0, "ready": true,
		"about": "Uma serra de sucata voa 13 m e volta: cada inimigo que apanha leva 22 de dano à ida e 22 à volta."},
	"radar": {"price": 380, "wait": 12.0, "ready": true,
		"about": "Uma onda mostra todos os inimigos até 20 m durante 5 segundos, mesmo dentro dos arbustos."},
	"arbusto": {"price": 420, "wait": 14.0, "ready": true,
		"about": "Nasce à tua volta um arbusto (2,5 m) durante 6 segundos: quem lá está fica escondido, como nos arbustos do mapa."},
	"isco": {"price": 480, "wait": 15.0, "ready": true,
		"about": "Uma cópia holográfica tua corre 10 m para onde apontas e fica 5 segundos (60 de vida): os bots e a mira automática dos outros atiram-lhe."},
	"marca": {"price": 500, "wait": 12.0, "ready": true,
		"about": "Marca o inimigo para onde apontas (22 m) durante 6 segundos: não se consegue esconder e leva mais 30% de dano. Destruído marcado, dá-te +80 moedas."},
	"troca": {"price": 560, "wait": 14.0, "ready": true,
		"about": "Trocas de lugar com o primeiro inimigo na linha (16 m), robô ou bicho: atira-o para um covil ou para o rio."},
	"drone": {"price": 520, "wait": 12.0, "ready": true,
		"about": "Um drone caçador voa até ao inimigo mais perto (até 20 m, mesmo escondido) e rebenta: 35 de dano."},
	"barril": {"price": 420, "wait": 12.0, "ready": true,
		"about": "Pousas um barril explosivo: quando alguém lhe acerta, rebenta (3,5 m, 45 de dano) e o abate é de quem o fez rebentar."},
	"surpresa": {"price": 460, "wait": 16.0, "ready": true,
		"about": "Pousas uma caixa de vida falsa, igual às verdes (30 s): o primeiro inimigo que lhe toca leva uma explosão de 40 e fica atordoado 1 segundo."},
	"eco": {"price": 580, "wait": 15.0, "ready": true,
		"about": "Deixas um eco onde estás: 3 segundos depois voltas a ele e recuperas 40% do dano que levaste nesse tempo."},
	"portal": {"price": 600, "wait": 18.0, "ready": true,
		"about": "Abre dois portais ligados, aos teus pés e 14 m à frente, durante 8 segundos: quem entra num sai no outro."},
	"isca": {"price": 540, "wait": 18.0, "ready": true,
		"about": "Atiras sucata para o círculo: os bichos até 12 m dela atacam o robô mais perto da isca (nunca tu) durante 6 segundos."},
	"choque_rio": {"price": 520, "wait": 16.0, "ready": true,
		"about": "Eletrifica a água durante 3 segundos: os inimigos no rio e nos lagos levam 12 de dano por segundo e andam a metade da velocidade."},
	"domador": {"price": 640, "wait": 22.0, "ready": true,
		"about": "O bicho pequeno mais perto (até 9 m) passa a ser teu durante 15 segundos: segue-te e ataca robôs e bichos; os abates dele contam para ti."},
	"provocar": {"price": 600, "wait": 18.0, "ready": true,
		"about": "Durante 3 segundos, os bots e os bichos até 10 m só te atacam a ti e levas menos 40% de dano; a mira automática dos jogadores também te escolhe."},
}
## O nome, o curto e a cor das que não vêm do jogo (as próprias do Castle Siege).
const MODE_INFO := {
	"gancho": {"name": "Gancho", "short": "Gancho", "color": "ffa502"},
	"jato": {"name": "Mochila a Jato", "short": "Jato", "color": "ff6348"},
	"ariete": {"name": "Aríete", "short": "Aríete", "color": "c0392b"},
	"bolha": {"name": "Bolha de Energia", "short": "Bolha", "color": "48dbfb"},
	"trampolim": {"name": "Trampolim", "short": "Trampolim", "color": "2ed573"},
	"bumerangue": {"name": "Bumerangue de Sucata", "short": "Bumerangue", "color": "ffa502"},
	"radar": {"name": "Radar", "short": "Radar", "color": "7bed9f"},
	"arbusto": {"name": "Arbusto de Bolso", "short": "Arbusto", "color": "3fae5a"},
	"isco": {"name": "Isco Holográfico", "short": "Isco", "color": "48dbfb"},
	"marca": {"name": "Marca do Caçador", "short": "Marca", "color": "ff4757"},
	"troca": {"name": "Troca", "short": "Troca", "color": "a29bfe"},
	"drone": {"name": "Drone Caçador", "short": "Drone", "color": "eccc68"},
	"barril": {"name": "Barril Explosivo", "short": "Barril", "color": "ff6348"},
	"surpresa": {"name": "Caixa-Surpresa", "short": "Surpresa", "color": "2ed573"},
	"eco": {"name": "Eco", "short": "Eco", "color": "70a1ff"},
	"portal": {"name": "Portal", "short": "Portal", "color": "c56cf0"},
	"isca": {"name": "Isca de Bichos", "short": "Isca", "color": "e1b12c"},
	"choque_rio": {"name": "Choque no Rio", "short": "Choque", "color": "4facfe"},
	"domador": {"name": "Domador", "short": "Domador", "color": "ff9f43"},
	"provocar": {"name": "Provocação", "short": "Provocação", "color": "ff4d6d"},
}

const ULTIMATES := {
	"sun_ray": {"about": "O raio de sol do jogo pela linha que escolhes, de ponta a ponta do mapa (atravessa tudo), quatro tijolos de largo: 2 níveis e 60 de dano aos robôs."},
	"sun_beam": {"about": "O raio de sol do BIT de Elite pela linha que escolhes: mais estreito (dois tijolos de largo), mas parte de vez tudo o que apanha (3 níveis), de ponta a ponta do mapa."},
	"meteors": {"about": "Catorze meteoros do jogo caem no círculo que escolhes: cada um tira 1 nível aos tijolos de cima e 25 de vida aos robôs."},
	"thunder": {"about": "Doze raios do jogo caem no círculo que escolhes, de preferência em cima dos tijolos: 2 níveis aos dois de cima de cada sítio e 30 de dano aos robôs."},
	"singularity": {"about": "Abre-se o vórtice do jogo sobre ti e três ondas de choque, vindas de tão longe que varrem o mapa todo, fecham-se sobre ti: os robôs inimigos que apanham levam 20, são arrastados e ficam atordoados 2 s; a última rebenta na fachada do castelo inimigo: 1 nível a cada tijolo da frente."},
	"sentries": {"about": "Três sentinelas do jogo aparecem juntas numa zona do lado inimigo escolhida pelo jogo e disparam sozinhas durante 20 segundos contra os tijolos e os robôs inimigos."},
	"bloom": {"about": "O teu castelo floresce: mais 2 vidas a cada tijolo teu e seis tijolos partidos voltam inteiros; tu recuperas 40 de vida."},
	"plunder": {"about": "Vinte tijolos da frente do castelo inimigo arrancam-se e voam para o teu, a tapar os buracos (ou a ganhar moeda, se não houver buracos)."},
	"surge": {"about": "Oito segundos com a arma em sobrecarga: a cadência dobra, os tiros saem em ouro e cada um tira 2 níveis."},
	"volley": {"about": "Seis mísseis do jogo saem do casulo do ombro e caem no círculo que escolhes: 2 níveis aos tijolos de cima e 30 de dano aos robôs em cada um."},
	"plating": {"about": "Dez segundos com todos os tijolos do teu castelo envolvidos em cristal dourado: o tiro normal deixa de os partir e abilidades e ultimates tiram um nível a menos."},
	"b_forge": {"about": "O braço vira a bazuca do jogo e o foguete voa pela linha que escolhes: rebenta no primeiro sítio em que toca, numa área grande (4 m): 2 níveis e 70 de dano."},
	"b_charge": {"about": "Um tiro carregado gigante: atravessa até doze tijolos em fila e parte-os de vez, e rebenta no fim (2 níveis num raio de 2 m)."},
}

# Como se lança (como no League of Legends: Wild Rift): tocar no botão lança logo para onde a
# mira aponta; manter o dedo e arrastar mostra no chão onde vai cair — um círculo nas que caem
# numa zona, uma linha azul ténue nos raios e tiros, um leque no LEQUE, a muralha fantasma — e
# largar lança. As outras ("self") não têm mira: saem logo.
#   range: até onde chega (m); radius: raio do círculo; width: largura da linha (m).
const CAST := {
	"blast": {"shape": "line", "range": 55.0, "width": 0.6},
	"air": {"shape": "cone", "range": 30.0, "angle": 26.0},
	"sniper": {"shape": "line", "range": 70.0, "width": 0.3},
	"laser": {"shape": "line", "range": 60.0, "width": 0.35},
	"cluster": {"shape": "circle", "range": 32.0, "radius": 3.0},
	"mortar": {"shape": "circle", "range": 45.0, "radius": 2.0},
	"walls": {"shape": "wall", "range": 2.6, "width": 5.0},
	"gancho": {"shape": "line", "range": 34.0, "width": 0.25},
	"ariete": {"shape": "line", "range": 14.0, "width": 1.4},
	"trampolim": {"shape": "circle", "range": 14.0, "radius": 1.6},
	"bumerangue": {"shape": "line", "range": 13.0, "width": 1.0},
	"isco": {"shape": "line", "range": 10.0, "width": 1.0},
	"marca": {"shape": "line", "range": 22.0, "width": 0.4},
	"troca": {"shape": "line", "range": 16.0, "width": 0.5},
	"portal": {"shape": "line", "range": 14.0, "width": 1.2},
	"barril": {"shape": "circle", "range": 10.0, "radius": 1.0},
	"surpresa": {"shape": "circle", "range": 8.0, "radius": 1.0},
	"isca": {"shape": "circle", "range": 14.0, "radius": 2.0},
	"sun_ray": {"shape": "line", "range": 140.0, "width": 3.7},
	"sun_beam": {"shape": "line", "range": 140.0, "width": 1.9},
	"meteors": {"shape": "circle", "range": 50.0, "radius": 5.5},
	"thunder": {"shape": "circle", "range": 60.0, "radius": 6.0},
	"volley": {"shape": "circle", "range": 55.0, "radius": 3.0},
	"b_forge": {"shape": "line", "range": 60.0, "width": 0.8},
	"b_charge": {"shape": "line", "range": 140.0, "width": 1.1},
}

## Como se lança `id`: {shape, range, radius, width, angle}; sem mira = {"shape": "self"}.
static func cast(id: String) -> Dictionary:
	return CAST.get(id, {"shape": "self"})

const SHAPE_NAMES := {"circle": "círculo no chão", "line": "linha no chão", "cone": "leque", "wall": "muralha", "self": "sai logo"}

## Como se aponta, por palavras (para a loja).
static func aim_name(id: String) -> String:
	return String(SHAPE_NAMES.get(String(cast(id).get("shape", "self")), ""))

const OVERLOAD_ABOUT := {
	"gancho": "Agarra um inimigo à vista até 34 m. Se for o portador, roubas a Carga. Aponta ao cenário para te puxares até lá.",
	"ariete": "Investe 14 m. O impacto empurra adversários, abre espaço no anel e pode fazer cair a Carga.",
	"jato": "Um impulso vertical de 1 s para vencer obstáculos ou escapar com a Carga. Podes disparar durante o voo.",
	"bolha": "Absorve 70 de dano durante 5 s. Se escoltares o portador aliado a até 7 m, ele também ganha um escudo de 35.",
	"trampolim": "Põe uma plataforma de salto no percurso. Dura 20 s e também pode ser usada pelo adversário.",
	"bloom": "Recuperas 40 de vida e curas cada aliado a até 10 m pelo mesmo valor.",
	"plating": "Tu e os aliados a até 10 m recebem um escudo de 55 durante 6 s.",
	"sentries": "Três sentinelas cobrem o caminho da Carga durante 20 s. São colocadas até 12 m à tua frente na direção do objetivo e visam robôs.",
	"singularity": "Três ondas puxam os adversários a até 18 m. Cada onda causa 20 de dano e atordoa durante 0,6 s.",
	"thunder": "Doze raios caem na zona marcada. Têm preferência pelos robôs que permanecem dentro dela.",
	"plunder": "A âncora rouba a Carga ao portador inimigo se ele se mantiver à vista e a até 24 m durante a preparação. Sem portador ao alcance ao ativar, pilha a muralha.",
}

static func info(id: String, overload: bool = false) -> Dictionary:
	# O que o jogo diz deste poder (nome, curto, cor) mais o que ele faz neste modo.
	var base: Dictionary = Powers.entry(id)
	var out: Dictionary = base.duplicate()
	for key in MODE_INFO.get(id, {}):
		out[key] = MODE_INFO[id][key]
	var mode: Dictionary = ABILITIES.get(id, ULTIMATES.get(id, {}))
	for key in mode:
		out[key] = mode[key]
	if overload and OVERLOAD_ABOUT.has(id):
		out["about"] = OVERLOAD_ABOUT[id]
	out["id"] = id
	out["ultimate"] = ULTIMATES.has(id)
	if not out.has("ready"):
		out["ready"] = ULTIMATES.has(id)
	return out

## A personagem de um robô: as versões difíceis (SALVO BLINDADO, BIT DE ELITE…) são a mesma
## personagem que a de série. Numa partida não se repete nenhuma personagem.
static func character_of(skin: int) -> int:
	if skin < 0 or skin >= Skins.CATALOG.size():
		return skin
	return int(Skins.CATALOG[skin].get("hard_of", skin))

static func ultimate_for_skin(skin: int) -> String:
	if skin < 0 or skin >= Skins.CATALOG.size():
		return NO_ULTIMATE_SKIN
	var id := String(Skins.CATALOG[skin].get("ultimate", ""))
	return id if id != "" and ULTIMATES.has(id) else NO_ULTIMATE_SKIN

## As abilidades da loja: primeiro as que já funcionam neste modo (das mais baratas às mais
## caras), depois as que chegam com os bots.
static func shop_list(include_later: bool = false) -> Array:
	var ready_ids: Array = []
	var later: Array = []
	for id in ABILITIES:
		if not ACTIVE.has(id):
			continue
		if bool(ABILITIES[id].ready):
			ready_ids.append(id)
		else:
			later.append(id)
	var by_price := func(a, b): return int(ABILITIES[a].price) < int(ABILITIES[b].price) or (int(ABILITIES[a].price) == int(ABILITIES[b].price) and String(a) < String(b))
	ready_ids.sort_custom(by_price)
	later.sort_custom(by_price)
	return ready_ids + later if include_later else ready_ids

## As do MATA-MATA na loja de lá: das mais baratas às mais caras.
static func brawl_list() -> Array:
	var out: Array = BRAWL.duplicate()
	out.sort_custom(func(a, b): return int(ABILITIES[a].price) < int(ABILITIES[b].price) or (int(ABILITIES[a].price) == int(ABILITIES[b].price) and String(a) < String(b)))
	return out

static func price(id: String) -> int:
	return int(ABILITIES.get(id, {}).get("price", 0))

static func wait(id: String) -> float:
	return float(ABILITIES.get(id, {}).get("wait", 10.0))

static func is_ready(id: String) -> bool:
	return ULTIMATES.has(id) or bool(ABILITIES.get(id, {}).get("ready", false))

static func icon_id(id: String) -> String:
	return String(ICON_OF.get(id, id))

static func icon_path(id: String) -> String:
	if MODE_INFO.has(id):
		return "res://art/castle_siege/icons/%s.png" % id
	return "res://art/ui/powers/%s.png" % icon_id(id)

static func color(id: String) -> Color:
	if MODE_INFO.has(id):
		return Color(String(MODE_INFO[id].color))
	var hex := String(Powers.entry(id).get("color", "ffffff"))
	return Color(hex)
