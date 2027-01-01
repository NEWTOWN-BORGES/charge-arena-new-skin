extends RefCounted
## A LUTA 1 contra 1 (scripts/fight/fight_match.gd): só um de cada equipa está a lutar, os outros dois são suportes. Todos os
## números e o que cada robô sabe fazer. Metros, segundos, pontos de vida.

const Moves = preload("res://scripts/fight/fight_moves.gd")

const LIFE := 1250.0
const DUMMY := 99                     # a skin do boneco de testes (robots.gd, DUMMY_SKIN): não é de ninguém
const TO_WIN := 2                     # rondas
const ROUND_TIME := 99.0
const FIGHT_SPEED := 0.72             # tempo da luta por segundo real, igual no treino e nos dois telemóveis
const OPENING := 0.18                 # pelo menos 250 ms reais para ler o primeiro golpe no chão
const LINK_DELAY := 0.115             # deixa ver o fim do golpe antes de o encadear
const RADIUS := 17.2                  # o ringue é redondo: até onde se pode ir
const GRAVITY := 31.5                 # subida
const FALL_GRAVITY := 43.0           # queda, sem mudar o tempo dos golpes
const DOWN_TIME := 0.235
const QUICK_RISE := 0.105
const RISE_TIME := 0.255
const JUMP := 10.4
const DASH := 25.0                    # a investida corre para o rival
const DASH_COST := 7.0
const ENERGY := 100.0
const ENERGY_START := 40.0
const CHARGE := 36.0                  # por segundo, a carregar
const GAIN_HIT := 3.2                 # energia por golpe dado
const GAIN_HURT := 1.8
const ULT_COST := 85.0
# As quatro saídas de um combo: a troca (gasta um losango), a libertação (energia), o resgate (os assistentes) e, no ar, o salto.
const SWAPS := 4
const SWAP_BACK := 8.0                # segundos para voltar cada troca
const REFLEX := 0.14                  # carregar este tempo antes do golpe ainda conta como fuga
const LOST := 0.42                    # quem te estava a bater fica este tempo à tua procura
const FREE_COST := 45.0               # a libertação: a energia rebenta à tua volta e atira-o para longe
const FREE_WAIT := 9.0                # segundos até se poder outra vez
const RESCUE_WAIT := 16.0             # o resgate gasta os dois assistentes
const AIR_BACK := 0.42                # no ar, sem levar durante isto, um salto endireita-te
const WEARY_MOST := 14.0              # um combo não passa disto: o golpe seguinte atira o rival para longe e livra-o
const GUARD := 100.0
const GUARD_BACK := 22.0              # por segundo, sem levar
const PERFECT := 0.15                 # defender mesmo em cima do golpe atira o rival para trás
const SUPPORT_WAIT := 10.0
const LEAD_WAIT := 6.0                # entre mudanças de líder
const AWAKE_AT := 0.60                # com esta fração da vida ou menos já se pode despertar
const AWAKE_TIME := 35.0             # segundos do relógio da luta, mesmo entre rondas
const AWAKE_FORCE := 1.25              # quanto mais bate quem se transformou
const PRICKS := 3.0                    # quantos golpes aparados fartam o escudo do BROTO EM FLOR
const PRICK := 14.0                    # e quanto pica quem lhe bate
## As transformações: a skin FORM + o robô de origem. São versões melhoradas dele, nunca as corrompidas: outro corpo, outras cores,
## o campo e a música mudam com ele (fight_forms.gd) e, em quem já tem a sua, os golpes também (OWN). O BIT, o ECLIPSE, o HÉLIO e o
## MAGNUS transformam-se nas de elite.
const FORM := 80
const FORMS := {
	81: {"tom": "ff9a3c"}, 82: {"tom": "8fdcff"}, 83: {"tom": "ff8cc4", "nome": "BROTO EM FLOR"}, 84: {"tom": "ff8a2a"},
	86: {"tom": "6fe8cc"}, 87: {"tom": "ffd23c", "nome": "FAÍSCA CELESTE"}, 88: {"tom": "ff8ac0"}, 89: {"tom": "3cc8f5", "nome": "REI DOS MARES", "ultimate": "A ARMADA DO REI"},
}
const TEAM_COST := 100.0              # a barra da equipa cheia: a ultimate dos três
const COMBO_GAP := 1.05               # sem acertar durante isto, o combo acaba

const SEIVA := Color("c4f25a")
const PETALA := Color("ffa6cc")

# Os golpes. tipo: leve, medio (cambaleia), lanca (para cima), varre (tira os pés do chão), cai (contra o chão), longe (voa para
# trás), ar (mantém no ar). alcance em metros, avanca = a corridinha até ao rival, para = quanto o mundo pára no impacto.
# Os golpes próprios de cada robô estão em fight_moves.gd.
static var HITS: Dictionary = FIRST_HITS.merged(Moves.HITS)
const FIRST_HITS := {
	"jab": {"clip": "jab", "dano": 15.0, "tipo": "leve", "alcance": 1.75, "avanca": 5.0, "para": 0.045},
	"direto": {"clip": "direto", "dano": 17.0, "tipo": "leve", "alcance": 1.85, "avanca": 5.0, "para": 0.05},
	"gancho_e": {"clip": "gancho_e", "dano": 19.0, "tipo": "leve", "alcance": 1.75, "avanca": 5.0, "para": 0.055},
	"gancho_d": {"clip": "gancho_d", "dano": 20.0, "tipo": "leve", "alcance": 1.75, "avanca": 5.0, "para": 0.055},
	"joelho": {"clip": "joelho", "dano": 21.0, "tipo": "medio", "alcance": 1.6, "avanca": 5.5, "para": 0.06},
	"pontape": {"clip": "pontape", "dano": 24.0, "tipo": "medio", "alcance": 2.0, "avanca": 4.5, "para": 0.07},
	"upper": {"clip": "upper", "dano": 30.0, "tipo": "lanca", "alcance": 1.8, "avanca": 5.0, "para": 0.10, "forte": true},
	"palma": {"clip": "palma", "dano": 40.0, "tipo": "longe", "alcance": 2.1, "avanca": 6.0, "para": 0.12, "forte": true},
	"giro": {"clip": "giro", "dano": 36.0, "tipo": "longe", "alcance": 2.1, "avanca": 5.0, "para": 0.11, "forte": true},
	"martelo": {"clip": "martelo", "dano": 38.0, "tipo": "cai", "alcance": 1.9, "avanca": 4.0, "para": 0.12, "forte": true},
	"rasteira": {"clip": "rasteira", "dano": 22.0, "tipo": "varre", "alcance": 2.0, "avanca": 5.0, "para": 0.07},
	"voadora": {"clip": "voadora", "dano": 28.0, "tipo": "medio", "alcance": 2.1, "avanca": 7.0, "para": 0.08, "forte": true},
	"ar_direto": {"clip": "direto", "dano": 15.0, "tipo": "ar", "alcance": 2.0, "avanca": 4.0, "para": 0.045},
	"ar_gancho": {"clip": "gancho_e", "dano": 16.0, "tipo": "ar", "alcance": 2.0, "avanca": 4.0, "para": 0.05},
	"ar_pontape": {"clip": "pontape", "dano": 20.0, "tipo": "ar", "alcance": 2.1, "avanca": 4.0, "para": 0.06},
	"pisao": {"clip": "pisao", "dano": 38.0, "tipo": "cai", "alcance": 2.2, "avanca": 3.0, "para": 0.13, "forte": true},
	# lâminas
	"corte_d": {"clip": "corte_d", "dano": 18.0, "tipo": "leve", "alcance": 2.4, "avanca": 5.0, "para": 0.05, "lamina": true},
	"corte_e": {"clip": "corte_e", "dano": 18.0, "tipo": "leve", "alcance": 2.4, "avanca": 5.0, "para": 0.05, "lamina": true},
	"estocada": {"clip": "estocada", "dano": 26.0, "tipo": "medio", "alcance": 2.8, "avanca": 7.0, "para": 0.08, "lamina": true},
	"corte_sobe": {"clip": "corte_sobe", "dano": 30.0, "tipo": "lanca", "alcance": 2.3, "avanca": 5.0, "para": 0.10, "forte": true, "lamina": true},
	"corte_desce": {"clip": "corte_desce", "dano": 38.0, "tipo": "cai", "alcance": 2.4, "avanca": 4.0, "para": 0.12, "forte": true, "lamina": true},
	"corte_giro": {"clip": "corte_giro", "dano": 38.0, "tipo": "longe", "alcance": 2.5, "avanca": 4.0, "para": 0.11, "forte": true, "lamina": true},
	"ar_corte_d": {"clip": "corte_d", "dano": 15.0, "tipo": "ar", "alcance": 2.5, "avanca": 4.0, "para": 0.045, "lamina": true},
	"ar_corte_e": {"clip": "corte_e", "dano": 15.0, "tipo": "ar", "alcance": 2.5, "avanca": 4.0, "para": 0.045, "lamina": true},
	"ar_corte_giro": {"clip": "corte_giro", "dano": 20.0, "tipo": "ar", "alcance": 2.6, "avanca": 4.0, "para": 0.06, "lamina": true},
	# pesados
	"marreta_d": {"clip": "marreta_d", "dano": 28.0, "tipo": "medio", "alcance": 2.0, "avanca": 5.0, "para": 0.085},
	"marreta_e": {"clip": "marreta_e", "dano": 28.0, "tipo": "medio", "alcance": 2.0, "avanca": 5.0, "para": 0.085},
	"cabecada": {"clip": "cabecada", "dano": 31.0, "tipo": "medio", "alcance": 1.8, "avanca": 6.0, "para": 0.10},
	"ombrada": {"clip": "ombrada", "dano": 44.0, "tipo": "longe", "alcance": 2.0, "avanca": 8.0, "para": 0.14, "forte": true},
	"esmaga": {"clip": "esmaga", "dano": 50.0, "tipo": "cai", "alcance": 2.3, "avanca": 4.0, "para": 0.16, "forte": true},
	"pisada": {"clip": "pisada", "dano": 32.0, "tipo": "varre", "alcance": 2.7, "avanca": 2.0, "para": 0.10, "forte": true},
	"rodopio": {"clip": "rodopio", "dano": 46.0, "tipo": "longe", "alcance": 2.4, "avanca": 5.0, "para": 0.13, "forte": true},
	"ar_marreta_d": {"clip": "marreta_d", "dano": 22.0, "tipo": "ar", "alcance": 2.2, "avanca": 4.0, "para": 0.07},
	"ar_marreta_e": {"clip": "marreta_e", "dano": 22.0, "tipo": "ar", "alcance": 2.2, "avanca": 4.0, "para": 0.07},
	"ar_esmaga": {"clip": "esmaga", "dano": 44.0, "tipo": "cai", "alcance": 2.4, "avanca": 3.0, "para": 0.15, "forte": true},
	# As plantas do BROTO (fight_flora.gd): batem ao longe, onde o rival estiver. planta = o que nasce; cresce = quantos segundos antes
	# de bater; raio = de quanto o rival tem de sair dali para ela falhar; vezes = pancadas seguidas; lado = atira para o lado.
	"raiz": {"clip": "rege_sobe", "planta": "espeto", "dano": 17.0, "tipo": "leve", "alcance": 10.5, "cresce": 0.11, "raio": 1.15, "para": 0.05, "tom": SEIVA, "som": "madeira", "de_longe": true},
	"raiz_cruz": {"clip": "rege_cruza", "planta": "cruz", "dano": 11.0, "vezes": 2, "tipo": "leve", "alcance": 10.5, "cresce": 0.11, "raio": 1.35, "para": 0.04, "tom": SEIVA, "som": "madeira", "de_longe": true},
	"folhas": {"clip": "rege_gira", "planta": "folhas", "dano": 7.0, "vezes": 4, "tipo": "leve", "alcance": 10.5, "cresce": 0.20, "raio": 1.4, "para": 0.025, "tom": SEIVA, "som": "folha", "de_longe": true, "alto": 4.0},
	"tronco": {"clip": "rege_empurra", "planta": "tronco", "dano": 32.0, "tipo": "medio", "alcance": 10.5, "cresce": 0.13, "raio": 1.3, "para": 0.10, "forte": true, "tom": SEIVA, "som": "madeira", "de_longe": true},
	"arvore": {"clip": "rege_ergue", "planta": "arvore", "dano": 46.0, "tipo": "longe", "alcance": 10.5, "cresce": 0.15, "raio": 1.6, "para": 0.15, "forte": true, "tom": PETALA, "som": "madeira", "de_longe": true, "alto": 4.2},
	"raiz_mola": {"clip": "rege_lanca", "planta": "mola", "dano": 30.0, "tipo": "lanca", "alcance": 10.5, "cresce": 0.11, "raio": 1.3, "para": 0.10, "forte": true, "tom": SEIVA, "som": "madeira", "de_longe": true},
	"tronco_martelo": {"clip": "rege_esmaga", "planta": "martelo", "dano": 42.0, "tipo": "cai", "alcance": 10.5, "cresce": 0.17, "raio": 1.5, "para": 0.14, "forte": true, "tom": SEIVA, "som": "madeira", "de_longe": true, "alto": 3.4},
	"laca": {"clip": "rege_laca", "planta": "laca", "dano": 38.0, "tipo": "longe", "alcance": 9.5, "cresce": 0.17, "raio": 1.4, "para": 0.11, "forte": true, "lado": true, "tom": SEIVA, "som": "madeira", "de_longe": true, "alto": 3.0},
	"sopro": {"clip": "rege_sopra", "planta": "sopro", "dano": 16.0, "tipo": "medio", "alcance": 3.6, "cresce": 0.08, "raio": 2.4, "para": 0.06, "empurra": 4.4, "forte": true, "tom": Color("ffe9a8"), "som": "folha"},
	"onda_raiz": {"clip": "rege_empurra", "planta": "onda", "dano": 30.0, "tipo": "varre", "alcance": 3.6, "cresce": 0.09, "raio": 2.4, "para": 0.10, "forte": true, "tom": SEIVA, "som": "madeira"},
	"ar_vinha_d": {"clip": "rege_ar_d", "planta": "chicote_d", "dano": 15.0, "tipo": "ar", "alcance": 9.0, "cresce": 0.10, "raio": 1.5, "para": 0.045, "tom": SEIVA, "som": "folha", "de_longe": true, "alto": 9.0},
	"ar_vinha_e": {"clip": "rege_ar_e", "planta": "chicote_e", "dano": 15.0, "tipo": "ar", "alcance": 9.0, "cresce": 0.10, "raio": 1.5, "para": 0.045, "tom": SEIVA, "som": "folha", "de_longe": true, "alto": 9.0},
	"ar_folhas": {"clip": "rege_gira", "planta": "folhas", "dano": 6.0, "vezes": 4, "tipo": "ar", "alcance": 9.0, "cresce": 0.20, "raio": 1.7, "para": 0.02, "tom": SEIVA, "som": "folha", "de_longe": true, "alto": 9.0},
	# O FAÍSCA, ninja. some = de que lado reaparece antes de bater; vezes e cada = cortes seguidos no mesmo gesto; passa = atravessa o
	# rival e fica do outro lado; fim = o golpe que só se sente um instante depois; clones = as sombras cortam com ele; mortal = voltas
	# do corpo no ar (entre os dois instantes).
	"nin_saca": {"clip": "nin_saca", "dano": 12.0, "tipo": "leve", "alcance": 2.6, "avanca": 9.0, "para": 0.03, "lamina": true},
	"nin_volta": {"clip": "nin_volta", "dano": 12.0, "tipo": "leve", "alcance": 2.6, "avanca": 8.0, "para": 0.03, "lamina": true},
	"nin_pe": {"clip": "nin_pe", "dano": 16.0, "tipo": "leve", "alcance": 2.3, "avanca": 7.0, "para": 0.05},
	"nin_x": {"clip": "nin_x", "dano": 9.0, "vezes": 2, "cada": 0.06, "tipo": "leve", "alcance": 2.5, "avanca": 8.0, "para": 0.025, "lamina": true},
	"nin_atras": {"clip": "nin_atras", "dano": 18.0, "tipo": "leve", "alcance": 2.6, "avanca": 6.0, "para": 0.05, "lamina": true, "some": "atras"},
	"nin_giro": {"clip": "nin_giro", "dano": 8.0, "vezes": 3, "cada": 0.075, "tipo": "leve", "alcance": 2.6, "avanca": 7.0, "para": 0.02, "lamina": true},
	"nin_fim": {"clip": "nin_fim", "dano": 10.0, "tipo": "medio", "alcance": 3.0, "avanca": 4.0, "para": 0.04, "lamina": true, "passa": 2.5, "atordoa": 0.75, "fim": {"espera": 0.34, "dano": 34.0, "tipo": "longe", "para": 0.14}},
	"nin_sobe": {"clip": "nin_sobe", "dano": 28.0, "tipo": "lanca", "alcance": 2.2, "avanca": 7.0, "para": 0.09, "forte": true, "mortal": [1.0, 0.09, 0.44]},
	"nin_desce": {"clip": "nin_desce", "dano": 38.0, "tipo": "cai", "alcance": 2.5, "avanca": 4.0, "para": 0.12, "forte": true, "lamina": true, "some": "cima", "mortal": [-1.0, 0.05, 0.19]},
	"nin_sombra": {"clip": "nin_sombra", "dano": 11.0, "vezes": 2, "cada": 0.07, "tipo": "leve", "alcance": 2.8, "avanca": 6.0, "para": 0.03, "lamina": true, "some": "lado", "clones": true, "fim": {"espera": 0.16, "dano": 26.0, "tipo": "longe", "para": 0.11, "lado": true}},
	"nin_ar_d": {"clip": "nin_ar_d", "dano": 11.0, "tipo": "ar", "alcance": 2.6, "avanca": 5.0, "para": 0.03, "lamina": true},
	"nin_ar_e": {"clip": "nin_ar_e", "dano": 11.0, "tipo": "ar", "alcance": 2.6, "avanca": 5.0, "para": 0.03, "lamina": true},
	"nin_ar_volta": {"clip": "nin_ar_d", "dano": 12.0, "tipo": "ar", "alcance": 2.6, "avanca": 5.0, "para": 0.035, "lamina": true, "some": "atras"},
	"nin_ar_giro": {"clip": "nin_ar_giro", "dano": 7.0, "vezes": 3, "cada": 0.085, "tipo": "ar", "alcance": 2.6, "avanca": 5.0, "para": 0.02, "lamina": true, "mortal": [-2.0, 0.05, 0.38]},
	"nin_ar_cai": {"clip": "nin_desce", "dano": 36.0, "tipo": "cai", "alcance": 2.6, "avanca": 3.0, "para": 0.13, "forte": true, "lamina": true, "some": "cima", "mortal": [-1.0, 0.05, 0.19]},
	"nin_rasto": {"clip": "nin_rasto", "dano": 24.0, "tipo": "medio", "alcance": 3.3, "avanca": 16.0, "para": 0.07, "lamina": true, "passa": 1.9, "atordoa": 0.70},
	"nin_raio": {"clip": "nin_raio", "dano": 44.0, "tipo": "lanca", "alcance": 2.7, "avanca": 6.0, "para": 0.12, "forte": true, "lamina": true},
	# A foice do ECLIPSE RUBRO (fight_reaper.gd): larga e longa. puxa = a lâmina apanha o rival por trás e trá-lo até esta distância;
	# roda = voltas da foice no pulso, como uma serra (entre os dois instantes); lanca = a foice sai da mão, serra o rival e volta.
	"foi_ceifa": {"clip": "foi_ceifa", "dano": 17.0, "tipo": "leve", "alcance": 3.5, "avanca": 5.0, "para": 0.055, "lamina": true},
	"foi_volta": {"clip": "foi_volta", "dano": 16.0, "tipo": "leve", "alcance": 3.5, "avanca": 5.0, "para": 0.055, "lamina": true},
	"foi_puxa": {"clip": "foi_puxa", "dano": 14.0, "tipo": "leve", "alcance": 4.2, "avanca": 4.0, "para": 0.08, "lamina": true, "puxa": 1.75, "atordoa": 0.62},
	"foi_roda": {"clip": "foi_roda", "dano": 6.0, "vezes": 5, "cada": 0.075, "tipo": "leve", "alcance": 3.4, "avanca": 5.0, "para": 0.02, "lamina": true, "roda": [3.0, 0.03, 0.50]},
	"foi_lua": {"clip": "foi_lua", "dano": 24.0, "tipo": "medio", "alcance": 3.3, "avanca": 6.0, "para": 0.10, "forte": true, "lamina": true, "atordoa": 0.80, "mortal": [-1.0, 0.07, 0.33]},
	"foi_sentenca": {"clip": "foi_sentenca", "dano": 46.0, "tipo": "longe", "alcance": 3.8, "avanca": 5.0, "para": 0.17, "forte": true, "lamina": true},
	"foi_colhe": {"clip": "foi_colhe", "dano": 28.0, "tipo": "lanca", "alcance": 3.4, "avanca": 5.0, "para": 0.10, "forte": true, "lamina": true},
	"foi_rasa": {"clip": "foi_rasa", "dano": 20.0, "tipo": "varre", "alcance": 3.6, "avanca": 4.0, "para": 0.08, "lamina": true, "empurra": 1.2},
	"foi_crava": {"clip": "foi_crava", "dano": 36.0, "tipo": "cai", "alcance": 3.4, "avanca": 4.0, "para": 0.14, "forte": true, "lamina": true},
	"foi_lanca": {"clip": "foi_lanca", "dano": 8.0, "tipo": "leve", "alcance": 9.0, "avanca": 0.0, "para": 0.03, "lamina": true, "lanca": true, "de_longe": true},
	"foi_passa": {"clip": "foi_passa", "dano": 12.0, "tipo": "medio", "alcance": 3.6, "avanca": 14.0, "para": 0.06, "lamina": true, "passa": 2.3, "atordoa": 0.80, "fim": {"espera": 0.24, "dano": 18.0, "tipo": "medio", "para": 0.10}},
	"foi_ar_d": {"clip": "foi_ar_d", "dano": 14.0, "tipo": "ar", "alcance": 3.3, "avanca": 4.0, "para": 0.045, "lamina": true},
	"foi_ar_e": {"clip": "foi_ar_e", "dano": 14.0, "tipo": "ar", "alcance": 3.3, "avanca": 4.0, "para": 0.045, "lamina": true},
	"foi_ar_roda": {"clip": "foi_ar_roda", "dano": 6.0, "vezes": 4, "cada": 0.075, "tipo": "ar", "alcance": 3.3, "avanca": 4.0, "para": 0.02, "lamina": true, "roda": [-2.5, 0.03, 0.42]},
	"foi_ar_cai": {"clip": "foi_ar_cai", "dano": 40.0, "tipo": "cai", "alcance": 3.3, "avanca": 3.0, "para": 0.14, "forte": true, "lamina": true, "mortal": [-1.0, 0.04, 0.24]},
	"vagem": {"clip": "rege_ar_cai", "planta": "vagem", "dano": 42.0, "tipo": "cai", "alcance": 9.0, "cresce": 0.17, "raio": 1.7, "para": 0.15, "forte": true, "tom": PETALA, "som": "madeira", "de_longe": true, "alto": 9.0},
}

# As abilidades: duas por robô, pagas com energia. at = os instantes em que acontece alguma coisa (fight_powers.gd, fire).
# longe = até onde vale a pena usá-la; perto = a partir de onde.
const POWERS := {
	"explosao": {"nome": "EXPLOSÃO", "icone": "blast", "tom": "ffb36b", "custo": 28.0, "clip": "aponta", "len": 0.75, "at": [0.38], "longe": 16.0, "arma": true},
	"laser": {"nome": "RAIO LASER", "icone": "laser", "tom": "ff6b7a", "custo": 36.0, "clip": "aponta", "len": 1.35, "at": [0.30], "longe": 13.0, "arma": true},
	"morteiro": {"nome": "MORTEIRO", "icone": "mortar", "tom": "ff7a5c", "custo": 32.0, "clip": "aponta", "len": 0.90, "at": [0.28, 0.42, 0.56], "longe": 18.0, "perto": 4.0, "arma": true},
	"metralhadora": {"nome": "METRALHADORA", "icone": "rapid", "tom": "ffe978", "custo": 28.0, "clip": "aponta", "len": 1.15, "at": [0.22, 0.29, 0.36, 0.43, 0.50, 0.57, 0.64, 0.71, 0.78, 0.85, 0.92, 0.99], "longe": 11.0, "arma": true},
	"gravidade": {"nome": "GRAVIDADE", "icone": "gravidade", "tom": "9a7bff", "custo": 36.0, "clip": "ergue", "len": 0.75, "at": [0.30], "longe": 14.0},
	"orbes": {"nome": "TRÊS LUAS", "icone": "slow", "tom": "cbb2ff", "custo": 28.0, "clip": "abre", "len": 0.80, "at": [0.24, 0.36, 0.48], "longe": 18.0},
	"raizes": {"nome": "RAÍZES", "icone": "thorns", "tom": "9fe37a", "custo": 30.0, "clip": "ground", "len": 0.95, "at": [0.22], "longe": 11.0},
	"cura": {"nome": "CURA", "icone": "cura", "tom": "8dff9a", "custo": 40.0, "clip": "abre", "len": 1.10, "at": [0.35, 0.60, 0.85], "longe": 99.0, "perto": 7.0},
	"abalo": {"nome": "ABALO", "icone": "abalo", "tom": "ffc61a", "custo": 30.0, "clip": "esmaga", "len": 0.95, "at": [0.31], "longe": 9.0},
	"couraca": {"nome": "COURAÇA", "icone": "couraca", "tom": "ffd27a", "custo": 34.0, "clip": "energia", "len": 0.55, "at": [0.22], "longe": 99.0},
	"lunar": {"nome": "CORTE LUNAR", "icone": "mirror", "tom": "ff4d5e", "custo": 28.0, "clip": "corte_d", "len": 0.62, "at": [0.13], "longe": 15.0},
	"piscar": {"nome": "PISCAR", "icone": "piscar", "tom": "b45cff", "custo": 28.0, "clip": "corte_e", "len": 0.60, "at": [0.02, 0.16], "longe": 14.0},
	"broca": {"nome": "BROCA", "icone": "pierce", "tom": "ff9b54", "custo": 30.0, "clip": "estocada", "len": 1.0, "at": [0.18], "longe": 9.0, "arma": true},
	"torre": {"nome": "MINI-TORRE", "icone": "torre", "tom": "ffb36b", "custo": 34.0, "clip": "ground", "len": 0.75, "at": [0.28], "longe": 99.0},
	# O FAÍSCA: atravessa o rival quatro vezes, e a última só se sente quando ele pára. A kunai do trovão leva-o até onde acertar.
	"relampago": {"nome": "RELÂMPAGO", "icone": "thunder", "tom": "7fe6ff", "custo": 30.0, "clip": "nin_prepara", "len": 1.02, "at": [0.15, 0.24, 0.33, 0.42, 0.74], "longe": 12.0},
	"kunai": {"nome": "KUNAI DO TROVÃO", "icone": "kunai", "tom": "b9e6ff", "custo": 28.0, "clip": "nin_kunai_b", "len": 0.62, "at": [0.08], "longe": 13.0, "perto": 2.0},
	"dreno": {"nome": "DRENO", "icone": "drain", "tom": "ff5cc0", "custo": 28.0, "clip": "aponta", "len": 0.95, "at": [0.22, 0.36, 0.50, 0.64], "longe": 9.0, "arma": true},
	"onda": {"nome": "ONDA CARDÍACA", "icone": "surge", "tom": "ff8ad4", "custo": 26.0, "clip": "abre", "len": 0.70, "at": [0.20], "longe": 4.8},
	"arpeu": {"nome": "ARPÉU", "icone": "arpeu", "tom": "ffcf5a", "custo": 26.0, "clip": "aponta", "len": 0.90, "at": [0.22], "longe": 13.0, "arma": true},
	"barril": {"nome": "BARRIL", "icone": "barril", "tom": "ff9a3c", "custo": 28.0, "clip": "dispara", "len": 0.60, "at": [0.12], "longe": 14.0, "perto": 3.0},
	"solar": {"nome": "ASCENSÃO SOLAR", "icone": "sun_beam", "tom": "ffd84a", "custo": 32.0, "clip": "corte_sobe", "len": 0.85, "at": [0.16], "longe": 5.5},
	"clarao": {"nome": "CLARÃO", "icone": "clarao", "tom": "fff3c0", "custo": 28.0, "clip": "ergue", "len": 0.70, "at": [0.22], "longe": 7.0},
	"iman": {"nome": "ÍMAN", "icone": "magnet", "tom": "ff8a3c", "custo": 30.0, "clip": "aponta", "len": 0.95, "at": [0.24], "longe": 14.0, "perto": 3.0},
	"sucata": {"nome": "SUCATA", "icone": "cluster", "tom": "ffa35c", "custo": 30.0, "clip": "abre", "len": 0.75, "at": [0.24], "longe": 16.0},
}

# As ultimates (fight_cinema.gd): se o primeiro golpe entra, é uma cena; se não, fica-se à mercê do rival.
const ULTS := {
	"contas": {"nome": "CONTAS FEITAS", "icone": "sun_beam", "tom": "5fe6ff"}, "salva": {"nome": "SALVA", "icone": "volley", "tom": "ff8a3d"}, "meteoros": {"nome": "METEOROS", "icone": "meteors", "tom": "cbb2ff"},
	"florescer": {"nome": "FLORESCER", "icone": "bloom", "tom": "9fe37a"}, "bigorna": {"nome": "BIGORNA GIGANTE", "icone": "plating", "tom": "ffc61a"}, "singularidade": {"nome": "SINGULARIDADE", "icone": "singularity", "tom": "ff4d5e"},
	"sentinelas": {"nome": "SENTINELAS", "icone": "sentries", "tom": "ff9b54"}, "trovoada": {"nome": "TROVOADA", "icone": "thunder", "tom": "7fe6ff"}, "sobrecarga": {"nome": "SOBRECARGA", "icone": "surge", "tom": "ff5cc0"},
	"saque": {"nome": "SAQUE", "icone": "plunder", "tom": "ffcf5a"}, "raio_sol": {"nome": "RAIO DE SOL", "icone": "sun_ray", "tom": "ffd84a"}, "bazuca": {"nome": "BAZUCA", "icone": "b_forge", "tom": "ff8a3c"},
}

# Cada robô (pela ordem das skins). escola: a guarda e os golpes. ritmo: quanto acelera os golpes. forca: quanto dói.
# base: carregar em ATAQUE; ao terceiro golpe, a alavanca muda o fim: cima (lança para o ar), baixo (contra o chão), lado (longe).
# ar: os golpes no ar. choque: o golpe no fim de uma investida. tiro: de longe. apoio: o que faz como suporte. desperta: a forma
# em que se transforma quando desperta (FORMS, ou as versões de elite).
# ritmo_ataque regula os golpes do líder. ritmo_base afina só a sequência normal no chão,
# compensando a duração das animações, pausas e rajadas de cada escola.
# Salvo, Bigorna e Magnus são os pesados, por ordem crescente de dano médio por ataque.
const KITS := [
	# O BIT boxeia e acaba com o canhão encostado ao rival.
	{"escola": "boxe", "vel": 8.9, "ritmo": 1.12, "ritmo_base": 1.25, "forca": 0.98, "base": ["bit_um", "bit_dois", "bit_joelho", "bit_cano", "bit_mortal", "bit_mega"], "cima": ["bit_foguete"], "baixo": ["bit_bomba"], "lado": ["bit_desliza"], "ar": ["bit_ar_um", "bit_ar_dois", "bit_ar_giro", "bit_ar_cano"],
		"choque": "bit_voa", "a": "explosao", "b": "laser", "ult": "contas", "apoio": "explosao", "desperta": 22},                                  # BIT
	# O SALVO luta como num assalto: coronhada, cotovelo, rajada, bota e uma granada colada ao peito.
	{"escola": "trincheira", "vel": 8.2, "ritmo": 1.10, "ritmo_ataque": 1.16, "ritmo_base": 0.99, "forca": 1.16, "alcance": 2.5, "base": ["sal_coronha", "sal_cotovelo", "sal_rajada", "sal_bota", "sal_granada"], "cima": ["sal_mina"], "baixo": ["sal_bombardeio"], "lado": ["sal_varre"], "ar": ["sal_ar_coronha", "sal_ar_rajada", "sal_ar_botas"],
		"choque": "sal_carga", "a": "morteiro", "b": "metralhadora", "ult": "salva", "apoio": "morteiro", "desperta": 81},                            # SALVO
	# A ÓRBITA paira e não toca em ninguém: três luas batem por ela, e no fim cai um meteoro.
	{"escola": "astros", "vel": 8.0, "ritmo": 0.97, "ritmo_ataque": 1.17, "ritmo_base": 1.08, "forca": 0.96, "alcance": 3.5, "base": ["orb_um", "orb_dois", "orb_tres", "orb_poco", "orb_fim"], "cima": ["orb_sobe"], "baixo": ["orb_esmaga"], "lado": ["orb_anel"], "ar": ["orb_ar_um", "orb_ar_dois", "orb_ar_tres", "orb_ar_cai"],
		"choque": "orb_cometa", "a": "orbes", "b": "gravidade", "ult": "meteoros", "apoio": "gravidade", "desperta": 82},                                # ÓRBITA
	# O BROTO é pequeno: luta de longe e são as plantas que batem. distancia = de onde gosta de lutar; perto = afasta quem lhe chega.
	{"escola": "jardim", "vel": 7.8, "ritmo": 1.04, "ritmo_base": 1.44, "forca": 0.94, "distancia": 7.0, "base": ["raiz", "raiz_cruz", "folhas", "tronco", "arvore"], "cima": ["raiz_mola"], "baixo": ["tronco_martelo"], "lado": ["laca"], "perto": ["sopro"], "ar": ["ar_vinha_d", "ar_vinha_e", "ar_folhas", "vagem"],
		"choque": "onda_raiz", "a": "raizes", "b": "cura", "ult": "florescer", "apoio": "cura", "desperta": 83},                                    # BROTO
	# O BIGORNA faz luta livre: agarra, levanta e deita ao chão.
	{"escola": "luta", "vel": 7.2, "ritmo": 0.95, "ritmo_ataque": 1.22, "ritmo_base": 1.13, "forca": 1.04, "base": ["big_d", "big_e", "big_barriga", "big_agarra"], "cima": ["big_ergue"], "baixo": ["big_punhos"], "lado": ["big_roda"], "ar": ["big_ar_d", "big_ar_e", "big_pilao"],
		"choque": "big_touro", "a": "abalo", "b": "couraca", "ult": "bigorna", "apoio": "abalo", "desperta": 84},                                     # BIGORNA
	# O ECLIPSE intercala cortes rápidos com a mão do vazio que traz o rival para perto.
	{"escola": "vazio", "vel": 8.2, "ritmo": 1.0, "ritmo_base": 1.40, "forca": 1.10, "alcance": 3.0, "base": ["ecl_a", "ecl_mao", "ecl_b", "ecl_pisca", "ecl_fim"], "cima": ["ecl_espinhos"], "baixo": ["ecl_julga"], "lado": ["ecl_lua"], "ar": ["ecl_ar_a", "ecl_ar_b", "ecl_ar_cai"],
		"choque": "ecl_vulto", "a": "lunar", "b": "piscar", "ult": "singularidade", "apoio": "lunar", "desperta": 16},                                # ECLIPSE
	# O ROSCA conserta à pancada: a chave, a testa, a broca, e aperta o rival como um parafuso.
	{"escola": "oficina", "vel": 7.9, "ritmo": 1.06, "ritmo_ataque": 1.16, "ritmo_base": 1.06, "forca": 1.06, "base": ["ros_d", "ros_e", "ros_testa", "ros_broca", "ros_aperta"], "cima": ["ros_parafuso"], "baixo": ["ros_porca"], "lado": ["ros_helice"], "ar": ["ros_ar_d", "ros_ar_e", "ros_ar_broca"],
		"choque": "ros_fura", "a": "broca", "b": "torre", "ult": "sentinelas", "apoio": "torre", "desperta": 86},                                   # ROSCA
	# O FAÍSCA é ninja: só luta em cima do rival. Corta, desaparece e aparece-lhe nas costas; as kunais são para lá chegar.
	{"escola": "ninja", "vel": 10.6, "ritmo": 1.22, "ritmo_base": 1.46, "forca": 1.03, "base": ["nin_saca", "nin_volta", "nin_pe", "nin_x", "nin_atras", "nin_giro", "nin_fim"], "cima": ["nin_sobe"], "baixo": ["nin_desce"], "lado": ["nin_sombra"], "costas": ["nin_atras"], "raio": ["nin_raio"],
		"ar": ["nin_ar_d", "nin_ar_e", "nin_ar_volta", "nin_ar_e", "nin_ar_giro", "nin_ar_cai"], "choque": "nin_rasto", "a": "relampago", "b": "kunai", "ult": "trovoada", "apoio": "relampago", "desperta": 87},          # FAÍSCA
	# A BATIDA luta ao ritmo do coração: palmas a pares, capoeira, e o desfibrilhador a fechar.
	{"escola": "ritmo", "vel": 8.8, "ritmo": 1.14, "ritmo_base": 1.23, "forca": 1.10, "base": ["bat_tum", "bat_ta", "bat_meia", "bat_armada", "bat_choque"], "cima": ["bat_au"], "baixo": ["bat_injeta"], "lado": ["bat_onda"], "ar": ["bat_ar_um", "bat_ar_dois", "bat_ar_machado"],
		"choque": "bat_arraia", "a": "dreno", "b": "onda", "ult": "sobrecarga", "apoio": "dreno", "desperta": 88},                                     # BATIDA
	# O GANCHO luta a meia distância: roda a âncora na corrente, puxa com o arpéu e acaba à canhonada.
	{"escola": "corrente", "vel": 8.2, "ritmo": 1.0, "ritmo_ataque": 1.20, "ritmo_base": 1.07, "forca": 1.11, "alcance": 3.4, "base": ["gan_d", "gan_e", "gan_arpeu", "gan_bota", "gan_roda", "gan_salva"], "cima": ["gan_ica"], "baixo": ["gan_ancora"], "lado": ["gan_barril"], "ar": ["gan_ar_d", "gan_ar_e", "gan_ar_cai"],
		"choque": "gan_aborda", "a": "arpeu", "b": "barril", "ult": "saque", "apoio": "arpeu", "desperta": 89},                                        # GANCHO
	# O HÉLIO é um cavaleiro: espada longa, estocadas a direito e a luz do sol no último golpe.
	{"escola": "cavaleiro", "vel": 8.4, "ritmo": 1.04, "ritmo_base": 1.30, "forca": 1.06, "alcance": 2.9, "base": ["hel_a", "hel_b", "hel_tres", "hel_giro", "hel_sol"], "cima": ["hel_sobe"], "baixo": ["hel_crava"], "lado": ["hel_onda"], "ar": ["hel_ar_a", "hel_ar_b", "hel_ar_cai"],
		"choque": "hel_passa", "a": "solar", "b": "clarao", "ult": "raio_sol", "apoio": "solar", "desperta": 21},                                    # HÉLIO
	# O MAGNUS não toca no rival: a sucata faz de punho, de prensa e de bloco, e o íman puxa-o e atira-o.
	{"escola": "iman", "vel": 7.8, "ritmo": 0.98, "ritmo_ataque": 1.18, "ritmo_base": 0.93, "forca": 1.03, "alcance": 3.9, "base": ["mag_d", "mag_e", "mag_puxa", "mag_esmaga", "mag_repele"], "cima": ["mag_ergue"], "baixo": ["mag_bloco"], "lado": ["mag_anel"], "ar": ["mag_ar_d", "mag_ar_e", "mag_ar_bloco"],
		"choque": "mag_carga", "a": "iman", "b": "sucata", "ult": "bazuca", "apoio": "iman", "desperta": 23},                                         # MAGNUS
]

# Quem desperta e passa a lutar de outra maneira: o que muda no kit, por skin.
const OWN := {
	# O POENTE: a lança chega mais longe do que a espada e nunca está quieta.
	21: {"escola": "lanceiro", "vel": 8.8, "ritmo": 1.10, "forca": 1.22, "alcance": 3.3, "base": ["poe_rajada", "poe_varre", "poe_cabo", "poe_helice", "poe_salto", "poe_fim"], "cima": ["poe_sobe"], "baixo": ["poe_rasa"], "lado": ["poe_dardo"], "ar": ["poe_ar_um", "poe_ar_helice", "poe_ar_cai"], "choque": "poe_carga"},
	# O ECLIPSE RUBRO troca a espada pela foice: apanha de longe, puxa para si e ceifa.
	16: {"escola": "foice", "vel": 8.2, "ritmo": 0.98, "alcance": 3.4, "base": ["foi_ceifa", "foi_volta", "foi_puxa", "foi_roda", "foi_lua", "foi_sentenca"], "cima": ["foi_colhe"], "baixo": ["foi_rasa", "foi_crava"], "lado": ["foi_lanca"],
		"ar": ["foi_ar_d", "foi_ar_e", "foi_ar_roda", "foi_ar_cai"], "choque": "foi_passa"},
	# O BROTO EM FLOR dança: as lâminas são de pétalas, o girassol dispara o sol e o lótus fecha-se sobre o rival (fight_garden.gd).
	83: {"escola": "florido", "vel": 8.6, "ritmo": 1.10, "forca": 0.89, "distancia": 6.2, "base": ["flo_corte", "flo_volta", "flo_rosas", "flo_danca", "flo_sol", "flo_lotus"], "cima": ["flo_rosa"], "baixo": ["flo_folhona"], "lado": ["flo_vento"],
		"perto": ["flo_saia"], "ar": ["flo_ar_d", "flo_ar_e", "flo_ar_danca", "flo_ar_sol"], "choque": "flo_onda"},
	# O FAÍSCA CELESTE paira e corta com eco; cada golpe acende um dos oito tambores e ao oitavo cai o raio (forms/form_7.gd).
	87: {"escola": "trovao", "vel": 11.2, "ritmo": 1.20, "forca": 0.95, "alcance": 3.5, "base": ["tro_corta", "tro_leque", "tro_passa", "tro_tambor", "tro_chuva", "tro_some", "tro_juizo"], "cima": ["tro_sobe"], "baixo": ["tro_cai"], "lado": ["tro_danca"], "costas": ["tro_some"],
		"raio": ["tro_raio"], "ar": ["tro_ar_a", "tro_ar_b", "tro_ar_x", "tro_ar_roda", "tro_ar_cai"], "choque": "tro_rasto"},
	# O REI DOS MARES luta com tridente, gancho e perna de pau; cada golpe sobe a maré, e com ela cheia sai uma baleia (forms/form_9.gd).
	89: {"escola": "mare", "vel": 8.8, "ritmo": 1.06, "ritmo_ataque": 1.06, "forca": 1.0, "alcance": 3.6, "base": ["mar_fura", "mar_gancho", "mar_volta", "mar_pau", "mar_ferve", "mar_ralo", "mar_vaga"], "cima": ["mar_tromba"], "baixo": ["mar_crava"], "lado": ["mar_linha", "mar_surfa"],
		"ar": ["mar_ar_a", "mar_ar_b", "mar_ar_roda", "mar_ar_cai"], "choque": "mar_carga"},
	# O boneco da sala de treino: quase não bate, e quando bate são os golpes de sempre, devagar.
	DUMMY: {"escola": "boneco", "vel": 6.0, "ritmo": 0.90, "forca": 0.8, "alcance": 2.3, "base": ["jab", "direto", "pontape"], "cima": ["upper"], "baixo": ["rasteira"], "lado": ["giro"], "ar": ["ar_direto", "ar_gancho", "ar_pontape"], "choque": "voadora"},
}

const LEVELS := ["RECRUTA", "VETERANO", "ELITE"]
# O rival por nível: reação (s), defende, foge de um combo, castiga o erro, quanto pensa entre decisões, dano que faz.
const BRAINS := [
	{"reage": 0.42, "defende": 0.22, "troca": 0.16, "castiga": 0.35, "pausa": 0.75, "dano": 0.75},
	{"reage": 0.26, "defende": 0.45, "troca": 0.46, "castiga": 0.65, "pausa": 0.38, "dano": 1.0},
	{"reage": 0.13, "defende": 0.70, "troca": 0.78, "castiga": 0.95, "pausa": 0.12, "dano": 1.12},
]

static func tone(id: String) -> Color:
	if POWERS.has(id):
		return Color(POWERS[id].tom)
	return Color(ULTS[id].tom) if ULTS.has(id) else Color.WHITE

## O que uma skin sabe fazer: o do robô de origem, com o que for só dela.
static func kit_of(skin: int) -> Dictionary:
	var kit: Dictionary = KITS[0 if skin == DUMMY else base_of(skin)]
	return (OWN[skin] as Dictionary).merged(kit) if OWN.has(skin) else kit

## O robô de origem de uma skin (as de elite lutam como ele, menos as de OWN).
static func base_of(skin: int) -> int:
	if skin == DUMMY:
		return skin
	if FORMS.has(skin):
		return skin - FORM
	return [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 0, 11][skin]
