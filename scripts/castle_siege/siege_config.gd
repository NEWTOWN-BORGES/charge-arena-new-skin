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
# Desenho em lote: blocos de ~4×4 colunas de tijolos, cada um em três níveis de detalhe.
const BRICK_CHUNK := 4                         # colunas de lado de cada bloco
const BRICK_LOD_NEAR := 8.0                    # até aqui: o tijolo do jogo com todo o detalhe
const BRICK_LOD_FAR := 30.0                    # daqui em diante: a versão mais leve

# Jogador na 1ª pessoa: andar, correr, agachar, deslizar e saltar.
const WALK_SPEED := 4.6
const RUN_SPEED := 7.6
const CROUCH_SPEED := 2.6
const GROUND_ACCEL := 46.0          # arranque (m/s²)
const GROUND_FRICTION := 34.0       # travagem ao largar
const AIR_ACCEL := 13.0             # controlo no ar
const GRAVITY := 24.0
const FALL_GRAVITY := 1.35          # cai mais depressa do que sobe (salto com peso)
const JUMP_CUT_GRAVITY := 2.3       # largar o salto cedo = salto mais baixo
const JUMP_HEIGHT := 1.4            # chega para subir caixotes e muretes de 1,3 m
const COYOTE_TIME := 0.12           # ainda salta logo depois de sair da borda
const JUMP_BUFFER := 0.15           # o salto carregado um pouco antes de aterrar conta
const SLIDE_MIN_SPEED := 6.2        # só desliza a correr
const SLIDE_BOOST := 2.6
const SLIDE_TIME := 0.8
const SLIDE_FRICTION := 5.5
const MANTLE_MIN := 0.35            # escalar: bordas entre 0,35 m…
const MANTLE_REACH := 1.75          # …e 1,75 m acima dos pés (a saltar, até ~3,1 m do chão)
const MANTLE_TIME := 0.42           # subida mais alta = mais demorada
const ROLL_FALL_SPEED := 13.0       # queda a partir de ~2,6 m: cambalhota ou aterragem pesada
const ROLL_MIN_SPEED := 3.0         # a cambalhota só a andar para a frente
const ROLL_TIME := 0.55
const HEAVY_STAGGER := 0.35         # aterragem pesada: um instante mais lento, sem saltar
const STAND_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.15
const EYE_STAND := 1.58
const EYE_CROUCH := 1.0
const EYE_SLIDE := 0.86
const CAPSULE_RADIUS := 0.38
# Vida, dano, morte e renascimento na base.
const MAX_HEALTH := 100.0
const RESPAWN_TIME := 4.0           # destruído → renasce na torre de menagem
const SPAWN_SHIELD := 2.0           # ao renascer, protegido durante uns segundos
const LOW_HEALTH := 0.3             # abaixo disto o ecrã pulsa a vermelho
# Arma: o canhão do robô, tiro a tiro (manter carregado dispara a eito).
const SHOT_INTERVAL := 0.25         # 4 tiros por segundo
const SHOT_RANGE := 55.0            # alcance: para chegar ao castelo inimigo é preciso ir ao meio do campo
const SHOT_DAMAGE := 12.0           # dano a um robô por tiro
const SHOT_SPREAD := 0.004          # desvio parado (rad); a correr e no ar abre até…
const SHOT_SPREAD_MOVING := 0.03
const SHOT_KICK := 0.12             # recuo: o cano desliza para trás (m)
const FOV := 100.0                  # horizontal: o mesmo campo de visão em qualquer ecrã
const FOV_RUN := 108.0
const FOV_SLIDE := 112.0

static func team_color(team: int) -> Color:
	return COLOR_BLUE if team == TEAM_BLUE else COLOR_RED
