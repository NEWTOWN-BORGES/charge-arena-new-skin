extends RefCounted
## Castle Siege — valores afináveis num só sítio. Parte 1: mapa 3v3 reaproveitado
## e as duas fortalezas de tijolos nas pontas.

const TEAM_BLUE := 0
const TEAM_RED := 1
const COLOR_BLUE := Color("00caff")
const COLOR_RED := Color("ff2a4b")
const COLOR_WHITE := Color("f0f5fa")

# Campo (meio-tamanho) herdado do 3v3: o estádio é construído à volta disto.
const FIELD_HALF := Vector2(11.0, 15.0)

# Tijolos: os tijolos padrão do jogo, 3 vidas, encolhem a cada golpe.
const BRICK_LIVES := 3
const BRICK_SIZE := Vector3(0.92, 0.9, 0.92)   # passo tipo Lego entre tijolos

# Fortaleza (grelha de tijolos). W = largura, D = profundidade, H = altura em fiadas.
# Dois andares: rés-do-chão (fiadas 0..2, com portão) e 2º andar (fiadas 3..5, com varanda).
const FORT_W := 12
const FORT_D := 10
const FORT_H := 6
const FORT_GROUND_TOP := 2        # última fiada do rés-do-chão
const FORT_WALL_THICK := 2        # espessura da muralha (pode ir a 3)
const FORT_GATE_WIDTH := 3        # abertura do portão, ao centro da frente

static func team_color(team: int) -> Color:
	return COLOR_BLUE if team == TEAM_BLUE else COLOR_RED
