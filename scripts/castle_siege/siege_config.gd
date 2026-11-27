extends RefCounted
## Castle Siege — todos os valores afináveis num só sítio, para não os espalhar pelo código.
## Os valores são parâmetros de teste; ajusta aqui e o modo inteiro acompanha.

# --- Equipas ---
const TEAM_BLUE := 0
const TEAM_RED := 1
const COLOR_BLUE := Color("00caff")
const COLOR_RED := Color("ff2a4b")
const COLOR_GOLD := Color("ffb703")
const COLOR_WHITE := Color("f0f5fa")

# --- Vida e respawn ---
const PLAYER_MAX_HP := 100.0
const BOT_MAX_HP := 100.0
const RESPAWN_TIME := 7.0
const SPAWN_PROTECT := 3.0   # segundos de imunidade ao renascer (sem poder disparar)

# --- Movimento FPS ---
const MOVE_SPEED := 6.5
const RUN_SPEED := 9.5
const JUMP_SPEED := 5.5
const GRAVITY := 18.0
const LOOK_SENS_MOUSE := 0.003
const LOOK_SENS_TOUCH := 0.005
const PITCH_LIMIT := 80.0     # graus de inclinação vertical da câmara

# --- Arma / balas ---
const BULLET_SPEED := 42.0
const BULLET_LIFE := 2.5
const MAG_SIZE := 30
const FIRE_INTERVAL := 1.0 / 6.0   # 6 disparos por segundo
const RELOAD_TIME := 2.0

# Dano separado: contra jogador e contra cada material de tijolo.
const DMG_PLAYER := 20.0
const DMG_BRICK := {
	"normal": 25.0,
	"reforcado": 15.0,
	"blindado": 8.0,
}

# --- Tijolos (materiais) ---
# Vida de cada material. A destruição é por tijolo, não por barra.
const BRICK_HP := {
	"normal": 25.0,
	"reforcado": 60.0,
	"blindado": 120.0,
}
const BRICK_SIZE := Vector3(1.0, 0.65, 0.6)

# --- Ultimate e habilidade ---
# A ultimate carrega com os tijolos inimigos que a equipa destrói.
const ULT_CHARGE_BRICKS := 18        # tijolos inimigos para encher a ultimate
const ULT_MISSILES := 10             # mísseis da Chuva de Mísseis (SALVO)
const ULT_MISSILE_DMG := 45.0        # dano de cada míssil aos tijolos
const ULT_MISSILE_RADIUS := 2.2      # raio de dano em área

const REPAIR_COOLDOWN := 12.0        # recarga da reparação (BROTO)
const REPAIR_COUNT := 6              # tijolos repostos por uso
const REPAIR_HP_FRACTION := 0.6      # vida com que o tijolo volta

# --- Mapa ---
const ARENA_WIDTH := 28.0
const ARENA_LENGTH := 48.0
const LANE_X := 8.0                  # distância das rotas esquerda/direita ao centro

static func brick_hp(material: String) -> float:
	return BRICK_HP.get(material, BRICK_HP["normal"])

static func brick_damage(material: String) -> float:
	return DMG_BRICK.get(material, DMG_BRICK["normal"])

static func team_color(team: int) -> Color:
	return COLOR_BLUE if team == TEAM_BLUE else COLOR_RED
