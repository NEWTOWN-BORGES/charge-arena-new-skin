extends RefCounted
## O TÁTICO 5 contra 5 (scripts/fps/tactic_match.gd): todos os números num só sítio. Metros, segundos, créditos.

const TEAM := 5
const TO_WIN := 7
const HALF := 6                       # ao fim de tantas rondas trocam de lado
const BUY_TIME := 12.0
const BUY_FIRST := 15.0
const ROUND_TIME := 100.0
const PLANT_TIME := 4.0
const SPIKE_TIME := 40.0
const DEFUSE_TIME := 7.0
const DEFUSE_HALF := 3.5             # largar depois disto guarda o que já se fez
const AFTER := 4.0
const BLAST_RADIUS := 17.0

const CREDITS := 800
const CREDITS_MAX := 9000
const WIN := 3000
const LOSS := 1900
const LOSS_STEP := 500
const LOSS_MAX := 2900
const KILL := 200
const PLANT := 300

const ULT_COST := 6                  # um ponto por abate, por morte, por plantar e por desarmar
const WINDUP := 0.75                 # a ultimate prepara-se: vê-se e ouve-se, e um choque ou um dreno param-na

const WEAPONS := [
	{"id": "pistola", "name": "PISTOLA", "price": 0, "mag": 12, "gap": 0.16, "reload": 1.4, "damage": 24.0, "head": 2.6, "legs": 0.8, "near": 14.0, "far": 32.0, "far_share": 0.7, "spread": 0.010, "move": 0.018, "aim": 0.002, "kick": 0.7, "pellets": 1, "fov": 44.0},
	{"id": "rajada", "name": "METRALHA", "price": 1600, "mag": 30, "gap": 0.075, "reload": 1.9, "damage": 17.0, "head": 2.0, "legs": 0.8, "near": 10.0, "far": 28.0, "far_share": 0.6, "spread": 0.018, "move": 0.012, "aim": 0.004, "kick": 0.7, "pellets": 1, "fov": 44.0},
	{"id": "cacadeira", "name": "CAÇADEIRA", "price": 1800, "mag": 5, "gap": 0.8, "reload": 2.3, "damage": 13.0, "head": 1.5, "legs": 0.8, "near": 6.0, "far": 18.0, "far_share": 0.25, "spread": 0.055, "move": 0.012, "aim": 0.038, "kick": 2.2, "pellets": 9, "fov": 48.0},
	{"id": "fuzil", "name": "FUZIL", "price": 2900, "mag": 25, "gap": 0.105, "reload": 2.2, "damage": 35.0, "head": 4.4, "legs": 0.8, "near": 30.0, "far": 60.0, "far_share": 0.85, "spread": 0.012, "move": 0.028, "aim": 0.0015, "kick": 1.1, "pellets": 1, "fov": 38.0},
	{"id": "precisao", "name": "PRECISÃO", "price": 4700, "mag": 5, "gap": 1.35, "reload": 3.0, "damage": 110.0, "head": 2.2, "legs": 0.85, "near": 60.0, "far": 90.0, "far_share": 0.9, "spread": 0.070, "move": 0.05, "aim": 0.0004, "kick": 3.0, "pellets": 1, "fov": 17.0},
]
const SHIELDS := [
	{"id": "", "name": "SEM ESCUDO", "price": 0, "armor": 0.0},
	{"id": "leve", "name": "ESCUDO LEVE", "price": 400, "armor": 25.0},
	{"id": "pesado", "name": "ESCUDO PESADO", "price": 1000, "armor": 50.0},
]

# Os 12 robôs como agentes (pela ordem das skins): duas abilidades (uma carga por ronda) e a ultimate (por pontos).
# A terceira abilidade é de quem a comprar (EXTRAS).
const AGENTS := [
	{"role": "BATEDOR", "q": "visor", "e": "salto", "x": "contas"},                  # BIT
	{"role": "ASSALTO", "q": "molotov", "e": "fumo", "x": "salva"},                  # SALVO
	{"role": "CONTROLO", "q": "orbital", "e": "gravidade", "x": "meteoros"},         # ÓRBITA
	{"role": "SUPORTE", "q": "muro_vivo", "e": "cura", "x": "florescer"},            # BROTO
	{"role": "DEFESA", "q": "muro_ferro", "e": "couraca", "x": "bigornas"},          # BIGORNA
	{"role": "CONTROLO", "q": "piscar", "e": "fumo", "x": "singularidade"},          # ECLIPSE
	{"role": "DEFESA", "q": "armadilha", "e": "torre", "x": "sentinelas"},           # ROSCA
	{"role": "ASSALTO", "q": "salto", "e": "clarao", "x": "trovoada"},               # FAÍSCA
	{"role": "SUPORTE", "q": "cura", "e": "clarao", "x": "sobrecarga"},              # BATIDA
	{"role": "BATEDOR", "q": "arpeu", "e": "barril", "x": "saque"},                  # GANCHO
	{"role": "ASSALTO", "q": "clarao", "e": "molotov", "x": "raio_sol"},             # HÉLIO
	{"role": "DEFESA", "q": "abalo", "e": "fumo", "x": "bazuca"},                    # MAGNUS
]

# As abilidades da loja do jogo original, compradas na ronda: uma de cada vez, e dura até se usar. [abilidade, ícone e som, preço].
const EXTRAS := [
	["explosao", "blast", 300], ["metralhadora", "rapid", 300], ["certeiro", "sniper", 500], ["fantasma", "ghost", 400], ["iman", "magnet", 300], ["perfurante", "pierce", 300], ["ricochete", "ricochet", 300],
	["morteiro", "mortar", 400], ["fragmentacao", "cluster", 300], ["laser", "laser", 500], ["acido", "acid", 300], ["gelo", "freeze", 400], ["choque", "stun", 500], ["emp", "emp", 400],
	["rajada_ar", "air", 200], ["dreno", "drain", 400], ["drone", "drone", 500], ["eco", "echo", 400], ["adrenalina", "immune", 300],
	["solda", "weld", 200], ["reconstrucao", "rebuild", 300], ["muralhas", "walls", 300], ["cupula", "dome", 500], ["espelho", "mirror", 400], ["espinhos", "thorns", 300], ["esponja", "sponge", 400],
]

const ULT_ICONS := {"contas": "contas", "salva": "volley", "meteoros": "meteors", "florescer": "bloom", "bigornas": "plating", "singularidade": "singularity", "sentinelas": "sentries", "trovoada": "thunder", "sobrecarga": "surge",
	"saque": "plunder", "raio_sol": "sun_ray", "bazuca": "b_forge"}

# A cor de cada abilidade e de cada ultimate (as da loja, com as cores da loja).
const TONES := {
	"visor": "6fe0ff", "salto": "bfe8ff", "molotov": "ff7a2a", "fumo": "d8d4ce", "orbital": "c9b6ff", "gravidade": "9a7bff", "muro_vivo": "7fd35a", "cura": "8dff9a", "muro_ferro": "9fb4cc", "couraca": "ffd27a",
	"piscar": "b45cff", "armadilha": "ffd23f", "torre": "ff9b54", "clarao": "fff3c0", "arpeu": "ffcf5a", "barril": "ff9a3c", "abalo": "ff6a4a",
	"contas": "5fe6ff", "salva": "ff8a3d", "meteoros": "cbb2ff", "florescer": "9fe37a", "bigornas": "ffc61a", "singularidade": "ff4d5e", "sentinelas": "ff9b54", "trovoada": "7fe6ff", "sobrecarga": "ff5cc0", "saque": "ffcf5a",
	"raio_sol": "ffd84a", "bazuca": "ff8a3c",
	"explosao": "ffb36b", "metralhadora": "ffe978", "certeiro": "f5f07a", "fantasma": "c8a8ff", "iman": "ffd06b", "perfurante": "ff8f6b", "ricochete": "5cf0c8", "morteiro": "ff7a5c", "fragmentacao": "ffa35c", "laser": "ff6b7a",
	"acido": "b8f23a", "gelo": "a8dcff", "choque": "b9e6ff", "emp": "7fb2ff", "rajada_ar": "90e6ff", "dreno": "c46bff", "drone": "6fb4ff", "eco": "f3a6ff", "adrenalina": "ff9ec4", "solda": "8fe0a8", "reconstrucao": "9fe37a",
	"muralhas": "dbdf9a", "cupula": "8fe8ff", "espelho": "7fe6ff", "espinhos": "e8a0ff", "esponja": "ffd35c",
}

# O nome e a linha de cada abilidade e de cada ultimate.
const SKILLS := {
	"visor": ["VISOR", "Mostra os rivais à tua frente durante 3 segundos."],
	"salto": ["IMPULSO", "Um impulso rápido para onde te mexes."],
	"molotov": ["MOLOTOV", "Põe uma poça de fogo onde apontas."],
	"fumo": ["FUMO", "Uma nuvem onde apontas (até 22 m): ninguém vê através dela."],
	"orbital": ["FUMO ORBITAL", "Fumo caído do céu, até 45 m."],
	"gravidade": ["GRAVIDADE", "Um campo que abranda quem lá está."],
	"muro_vivo": ["MURO VIVO", "Um muro de trepadeiras onde apontas, por 18 segundos."],
	"cura": ["CURA", "Devolve 45 de vida a ti e aos teus por perto."],
	"muro_ferro": ["MURO DE FERRO", "Um muro de aço onde apontas, por 18 segundos."],
	"couraca": ["COURAÇA", "Ganhas 35 de escudo."],
	"piscar": ["PISCAR", "Saltas de um sítio para outro, até 8 m."],
	"armadilha": ["ARMADILHA", "Um fio no chão: abranda e denuncia quem o pisar."],
	"torre": ["MINI-TORRE", "Uma torre pequena que dispara nos rivais."],
	"clarao": ["CLARÃO", "Cega quem estiver a olhar."],
	"arpeu": ["ARPÉU", "Puxa-te para onde apontas."],
	"barril": ["BARRIL", "Atira um barril que rebenta."],
	"abalo": ["ABALO", "Uma onda à tua frente que empurra e abranda."],
	"contas": ["CONTAS FEITAS", "Um varrimento mostra todos os rivais durante 7 segundos, e as tuas balas curvam para eles."],
	"salva": ["SALVA", "Mísseis do ombro sobre cada rival à vista; se não houver nenhum, caem onde apontas."],
	"meteoros": ["METEOROS", "O mapa do céu abre-se onde apontas e chovem meteoros."],
	"florescer": ["FLORESCER", "Levanta um companheiro caído perto de ti e deixa um jardim que cura os teus."],
	"bigornas": ["COURAÇA DE CRISTAL", "A equipa toda ganha escudo pesado e leva menos dano durante 8 segundos."],
	"singularidade": ["SINGULARIDADE", "Um buraco negro que puxa os rivais e rebenta."],
	"sentinelas": ["SENTINELAS", "Duas torres de miniguns por 18 segundos."],
	"trovoada": ["TROVOADA", "Uma nuvem de raios na zona que apontas: ferem e atordoam."],
	"sobrecarga": ["SOBRECARGA", "Tu e os teus disparam e recarregam mais depressa e batem mais forte."],
	"saque": ["SAQUE", "A âncora voa até onde apontas, puxa os rivais para ti e rouba-lhes a ultimate."],
	"raio_sol": ["RAIO DE SOL", "Um raio que arde mais de um segundo e atravessa paredes."],
	"bazuca": ["BAZUCA", "Um foguete que rebenta em grande."],
	# ---- compradas na ronda
	"explosao": ["EXPLOSÃO", "A tua próxima bala rebenta onde acertar."],
	"metralhadora": ["METRALHADORA", "4 segundos a disparar muito mais depressa, sem gastar balas."],
	"certeiro": ["TIRO CERTEIRO", "A próxima bala vai direita à mira e fere 150."],
	"fantasma": ["BALAS FANTASMA", "5 segundos em que as tuas balas atravessam paredes."],
	"iman": ["ÍMAN", "6 segundos em que as tuas balas curvam para o rival mais perto da mira."],
	"perfurante": ["PERFURANTE", "6 segundos em que as balas ignoram o escudo e furam muros e robôs."],
	"ricochete": ["RICOCHETE", "8 segundos em que as balas saltam duas vezes nas paredes."],
	"morteiro": ["MORTEIRO", "Um obus em arco que cai onde apontas, por cima de tudo."],
	"fragmentacao": ["FRAGMENTAÇÃO", "Um obus que rebenta e lança seis estilhaços à volta."],
	"laser": ["RAIO LASER", "Um feixe que arde 2,5 segundos e segue a tua mira."],
	"acido": ["ÁCIDO", "Uma poça que corrói o escudo; quem a pisa leva mais dano."],
	"gelo": ["GELO", "Gela uma zona: quem lá está mal anda e não usa abilidades."],
	"choque": ["PULSO DE CHOQUE", "Uma onda à tua volta que atordoa os rivais."],
	"emp": ["PULSO EMP", "Desliga torres, armadilhas, muros e cúpulas, e cala as abilidades dos rivais."],
	"rajada_ar": ["RAJADA DE AR", "Empurra quem está à tua frente e limpa o fumo e o fogo."],
	"dreno": ["DRENO", "Rouba 2 pontos de ultimate ao rival da mira e interrompe-o."],
	"drone": ["DRONE", "Um drone voa contigo 12 segundos: denuncia e dispara nos rivais."],
	"eco": ["ECO", "Repete a última abilidade que usaste."],
	"adrenalina": ["ADRENALINA", "6 segundos mais rápido, e nada te cega, abranda ou atordoa."],
	"solda": ["SOLDA RÁPIDA", "Recuperas 50 de vida em 4 segundos."],
	"reconstrucao": ["RECONSTRUÇÃO", "25 de escudo para ti e para os teus por perto."],
	"muralhas": ["MURALHAS", "Três blocos com frestas: dá para disparar por entre eles."],
	"cupula": ["CÚPULA", "7 segundos de cúpula: nem balas nem ultimates entram ou saem."],
	"espelho": ["CAPA ESPELHO", "4 segundos em que metade do dano volta para quem disparou."],
	"espinhos": ["ESPINHOS", "7 segundos em que quem te fere também se fere."],
	"esponja": ["ESPONJA", "5 segundos a absorver tiros, que te carregam a ultimate."],
}

static func tone(skill: String) -> Color:
	return Color(TONES.get(skill, "ffffff"))

## A linha da compra de uma abilidade ([abilidade, ícone, preço]), ou [] se não se compra.
static func extra(skill: String) -> Array:
	for e in EXTRAS:
		if e[0] == skill:
			return e
	return []

## O ícone de uma abilidade: os da loja têm o seu; os dos robôs estão em art/ui/powers com o nome da abilidade.
static func icon(skill: String) -> String:
	var e := extra(skill)
	return e[1] if not e.is_empty() else ULT_ICONS.get(skill, skill)

static func weapon(id: String) -> Dictionary:
	for w in WEAPONS:
		if w.id == id:
			return w
	return WEAPONS[0]

static func damage_at(w: Dictionary, far: float, part: String) -> float:
	var hit: float = w.damage * lerpf(1.0, w.far_share, clampf((far - w.near) / maxf(w.far - w.near, 0.1), 0.0, 1.0))
	return hit * (w.head if part == "head" else (w.legs if part == "legs" else 1.0))
