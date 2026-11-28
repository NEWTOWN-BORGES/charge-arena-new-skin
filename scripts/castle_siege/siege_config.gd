extends RefCounted
## Castle Siege — valores afináveis num só sítio.

const TEAM_BLUE := 0
const TEAM_RED := 1
const COLOR_BLUE := Color("00caff")
const COLOR_RED := Color("ff2a4b")
const COLOR_WHITE := Color("f0f5fa")

# Tijolos: os tijolos padrão do jogo, 3 vidas, encolhem a cada golpe.
const BRICK_LIVES := 3
const BRICK_SIZE := Vector3(0.92, 0.9, 0.92)   # passo de cada tijolo (tipo Lego)

static func team_color(team: int) -> Color:
	return COLOR_BLUE if team == TEAM_BLUE else COLOR_RED
