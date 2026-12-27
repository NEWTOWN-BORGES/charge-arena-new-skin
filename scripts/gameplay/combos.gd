extends RefCounted
## Os combos: duas abilidades, ou uma abilidade e a ultimate, carregadas com o tempo certo. Usar as duas ao mesmo tempo já é uma
## combinação (as balas fantasma passam barreiras, a metralhadora dispara-as). O COMBO é mais: depois da primeira, um aro fecha-se
## no botão da segunda, e torna a fechar-se a cada batida enquanto a primeira durar (ou até WINDOW segundos depois dela). Só sai
## para quem carrega quando ele toca no botão. O ritmo de cada um (pace: 1 lento, 2 médio, 3 rápido), o nome e a linha que o
## explica moram aqui; o que cada um faz e como se julga a batida estão em arena_rules.gd (combo, judge).
const WINDOW := 4.0
const BEATS := {1: 1.15, 2: 0.95, 3: 0.75}
# A terceira do kit, encadeada num combo: uma batida só dela, mais rápida, durante três voltas.
const CHAIN_BEAT := 0.70
const CHAIN_TURNS := 3
# Cada acerto apressa o seguinte: o aro fecha-se mais depressa e a margem aperta com ele, até um ritmo que ainda se consegue. Uma
# falha volta ao princípio.
const HURRY := 0.90
const FASTEST := 0.58
const LIST := [
	{"id": "air_blast", "pace": 1, "of": ["air", "blast"], "name": "FOGO DE ARTIFÍCIO", "about": "As cinco balas do leque rebentam ao acertar."},
	{"id": "ghost_rapid", "pace": 1, "of": ["ghost", "rapid"], "name": "RAJADA FANTASMA", "about": "Mais seis balas, e nenhuma pára nas barreiras."},
	{"id": "ghost_laser", "pace": 2, "of": ["ghost", "laser"], "name": "LASER ESPECTRAL", "about": "O laser passa barreiras e pilares e dura mais um segundo."},
	{"id": "ghost_sniper", "pace": 3, "of": ["ghost", "sniper"], "name": "BALA DO ALÉM", "about": "Passa barreiras e muralhas, e nem o espelho a devolve."},
	{"id": "magnet_rapid", "pace": 2, "of": ["magnet", "rapid"], "name": "ENXAME", "about": "A rajada inteira persegue os tijolos."},
	{"id": "magnet_ricochet", "pace": 2, "of": ["magnet", "ricochet"], "name": "BILHAR", "about": "A cada parede, a bala aponta ao tijolo mais perto."},
	{"id": "magnet_mortar", "pace": 3, "of": ["magnet", "mortar"], "name": "BOMBARDEAMENTO", "about": "Três morteiros nos três tijolos mais fortes."},
	{"id": "pierce_laser", "pace": 2, "of": ["pierce", "laser"], "name": "LANÇA", "about": "O laser fura a muralha inteira, com o dobro da largura."},
	{"id": "pierce_blast", "pace": 3, "of": ["pierce", "blast"], "name": "CARGA OCA", "about": "A explosão apanha quase o dobro do espaço."},
	{"id": "freeze_sniper", "pace": 3, "of": ["freeze", "sniper"], "name": "QUEBRA-GELO", "about": "A bala rebenta em gelo e deixa o rival gelado três segundos no chão."},
	{"id": "mirror_walls", "pace": 1, "of": ["mirror", "walls"], "name": "SALA DE ESPELHOS", "about": "As muralhas também devolvem as balas, turbinadas."},
	{"id": "sponge_thorns", "pace": 1, "of": ["sponge", "thorns"], "name": "CATO", "about": "Cada bala que a esponja engole pica quem a disparou."},
	{"id": "rebuild_weld", "pace": 1, "of": ["rebuild", "weld"], "name": "OBRA-PRIMA", "about": "Os catorze tijolos teus mais fracos ganham mais uma vida."},
	{"id": "immune_rapid", "pace": 3, "of": ["immune", "rapid"], "name": "FRENESIM", "about": "A metralhadora dispara o dobro das balas."},
	{"id": "drone_laser", "pace": 3, "of": ["drone", "laser"], "name": "FOGO CRUZADO", "about": "O drone acende um segundo laser do outro lado."},
	{"id": "acid_rapid", "pace": 1, "of": ["acid", "rapid"], "name": "CHUVA ÁCIDA", "about": "Os tijolos que a rajada apanha ficam corroídos até ao fim da ronda."},
	{"id": "stun_magnet", "pace": 3, "of": ["stun", "magnet"], "name": "TEMPESTADE MAGNÉTICA", "about": "O choque larga oito balas que perseguem os tijolos."},
	{"id": "freeze_drain", "pace": 2, "of": ["freeze", "drain"], "name": "HIBERNAÇÃO", "about": "O dreno rouba o dobro e o gelo dura mais dois segundos."},
	{"id": "dome_weld", "pace": 1, "of": ["dome", "weld"], "name": "ESTUFA", "about": "Debaixo da cúpula, cada tijolo ferido ganha uma vida a cada dois segundos."},
	# Dois por cada ultimate: o de assinatura de cada robô (os primeiros doze) e um segundo, com outra abilidade.
	{"id": "sun_ray_laser", "pace": 2, "of": ["sun_ray", "laser"], "name": "DOIS SÓIS", "about": "O raio de sol fica muito mais largo."},
	{"id": "sun_beam_rapid", "pace": 2, "of": ["sun_beam", "rapid"], "name": "RAIO CONTÍNUO", "about": "O raio dura mais e morde mais duas vezes."},
	{"id": "meteors_magnet", "pace": 2, "of": ["meteors", "magnet"], "name": "CHUVA DE ESTRELAS", "about": "Caem mais seis meteoros."},
	{"id": "thunder_emp", "pace": 2, "of": ["thunder", "emp"], "name": "APAGÃO", "about": "Cada raio atrasa as abilidades do rival um segundo."},
	{"id": "singularity_rapid", "pace": 3, "of": ["singularity", "rapid"], "name": "SUPERNOVA", "about": "Cada bala engolida faz a onda bater com mais força."},
	{"id": "sentries_ghost", "pace": 2, "of": ["sentries", "ghost"], "name": "NINHO FANTASMA", "about": "As miniguns disparam através das barreiras."},
	{"id": "bloom_thorns", "pace": 1, "of": ["bloom", "thorns"], "name": "ROSEIRAL", "about": "A muralha floresce com espinhos que duram o dobro."},
	{"id": "plunder_thorns", "pace": 2, "of": ["plunder", "thorns"], "name": "PRESENTE ENVENENADO", "about": "A muralha que o rival recebe chega com menos uma vida por tijolo."},
	{"id": "surge_magnet", "pace": 2, "of": ["surge", "magnet"], "name": "DOSE CERTA", "about": "Os tiros turbinados perseguem os tijolos."},
	{"id": "volley_cluster", "pace": 3, "of": ["volley", "cluster"], "name": "CHUVA DE ESTILHAÇOS", "about": "Cada míssil larga três estilhaços ao rebentar."},
	{"id": "plating_mirror", "pace": 2, "of": ["plating", "mirror"], "name": "DIAMANTE", "about": "A couraça também devolve as balas."},
	{"id": "b_forge_pierce", "pace": 3, "of": ["b_forge", "pierce"], "name": "BROCA IMPERIAL", "about": "O foguete fura mais fundo e rebenta num raio maior."},
	{"id": "sun_ray_blast", "pace": 3, "of": ["sun_ray", "blast"], "name": "SOL EXPLOSIVO", "about": "O raio de sol solta três meteoros sobre a muralha."},
	{"id": "sun_beam_ghost", "pace": 2, "of": ["sun_beam", "ghost"], "name": "AURORA", "about": "O raio sai um terço mais largo."},
	{"id": "meteors_cluster", "pace": 3, "of": ["meteors", "cluster"], "name": "ESTRELAS PARTIDAS", "about": "Cada meteoro larga dois estilhaços ao cair."},
	{"id": "thunder_rapid", "pace": 3, "of": ["thunder", "rapid"], "name": "TROVOADA", "about": "Caem mais seis raios."},
	{"id": "singularity_magnet", "pace": 2, "of": ["singularity", "magnet"], "name": "HORIZONTE", "about": "Quando o vórtice rebenta, solta seis balas caçadoras."},
	{"id": "sentries_rapid", "pace": 2, "of": ["sentries", "rapid"], "name": "CANOS A FERVER", "about": "As miniguns disparam ao dobro e levam mais balas."},
	{"id": "bloom_rebuild", "pace": 1, "of": ["bloom", "rebuild"], "name": "PRIMAVERA", "about": "A muralha floresce e ainda se levantam tijolos caídos."},
	{"id": "plunder_drain", "pace": 2, "of": ["plunder", "drain"], "name": "SAQUE TOTAL", "about": "O saque leva também carga à ultimate do rival."},
	{"id": "surge_rapid", "pace": 2, "of": ["surge", "rapid"], "name": "DOSE DUPLA", "about": "A sobrecarga dura mais quatro segundos."},
	{"id": "volley_magnet", "pace": 2, "of": ["volley", "magnet"], "name": "TELEGUIADOS", "about": "Saem mais dois mísseis."},
	{"id": "plating_thorns", "pace": 1, "of": ["plating", "thorns"], "name": "OURIÇO", "about": "A couraça vem com espinhos."},
	{"id": "b_forge_cluster", "pace": 3, "of": ["b_forge", "cluster"], "name": "CHUVA IMPERIAL", "about": "O foguete larga seis estilhaços ao rebentar."},
]

## O combo destas duas, por qualquer ordem, ou vazio.
static func of(a: String, b: String) -> Dictionary:
	for entry in LIST:
		if (entry.of[0] == a and entry.of[1] == b) or (entry.of[0] == b and entry.of[1] == a):
			return entry
	return {}

## A parte do tempo que sobra depois de `run` acertos seguidos: 1 ao princípio, FASTEST no máximo.
static func haste(run: int) -> float:
	return maxf(pow(HURRY, run), FASTEST)

## De quanto em quanto tempo o aro deste combo se fecha.
static func beat(found: Dictionary) -> float:
	return float(BEATS[int(found.get("pace", 2))])

static func entry(id: String) -> Dictionary:
	for found in LIST:
		if found.id == id:
			return found
	return {}

## Todos os combos em que esta entra.
static func with(id: String) -> Array:
	return LIST.filter(func(found): return found.of.has(id))

static func partner(found: Dictionary, id: String) -> String:
	return String(found.of[1] if found.of[0] == id else found.of[0])

## Os que cabem num kit de três botões (as duas abilidades e a ultimate).
static func in_kit(kit: Array) -> Array:
	return LIST.filter(func(found): return kit.has(found.of[0]) and kit.has(found.of[1]))
