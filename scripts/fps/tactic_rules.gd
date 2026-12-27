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
	"contas": ["CONTAS FEITAS", "Todos os rivais ficam à vista da tua equipa durante 7 segundos."],
	"salva": ["SALVA", "Mísseis sobre os rivais que se veem (desviem-se!)."],
	"meteoros": ["METEOROS", "Chuva de meteoros onde apontas."],
	"florescer": ["FLORESCER", "Levanta um companheiro caído perto de ti."],
	"bigornas": ["BIGORNAS", "A equipa toda fica com escudo pesado."],
	"singularidade": ["SINGULARIDADE", "Um vórtice que puxa e rebenta."],
	"sentinelas": ["SENTINELAS", "Duas torres de miniguns por 18 segundos."],
	"trovoada": ["TROVOADA", "Raios na zona que apontas: ferem e atordoam."],
	"sobrecarga": ["SOBRECARGA", "Tu e os teus disparam e recarregam mais depressa e batem mais forte."],
	"saque": ["SAQUE", "Roubas pontos de ultimate, ganhas créditos e vês os rivais."],
	"raio_sol": ["RAIO DE SOL", "Um raio que atravessa paredes."],
	"bazuca": ["BAZUCA", "Um foguete que rebenta em grande."],
}

static func weapon(id: String) -> Dictionary:
	for w in WEAPONS:
		if w.id == id:
			return w
	return WEAPONS[0]

static func damage_at(w: Dictionary, far: float, part: String) -> float:
	var hit: float = w.damage * lerpf(1.0, w.far_share, clampf((far - w.near) / maxf(w.far - w.near, 0.1), 0.0, 1.0))
	return hit * (w.head if part == "head" else (w.legs if part == "legs" else 1.0))
