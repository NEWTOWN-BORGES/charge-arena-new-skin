extends RefCounted
## Castle Siege — valores afináveis num só sítio.

const TEAM_BLUE := 0
const TEAM_RED := 1
const COLOR_BLUE := Color("00caff")
const COLOR_RED := Color("ff2a4b")
const COLOR_WHITE := Color("f0f5fa")

# Tijolos: os tijolos do jogo, com 1 vida neste modo (um golpe parte-os: assim cai um castelo
# inteiro numa partida).
const BRICK_LIVES := 1
const BRICK_SIZE := Vector3(0.92, 0.9, 0.92)   # passo de cada tijolo (tipo Lego)
# Desenho em lote: blocos de ~4×4 colunas de tijolos, cada um em três níveis de detalhe.
const BRICK_CHUNK := 4                         # colunas de lado de cada bloco
const BRICK_LOD_NEAR := 8.0                    # até aqui: o tijolo do jogo com todo o detalhe
const BRICK_LOD_FAR := 30.0                    # daqui em diante: a versão mais leve

# Jogador na 1ª pessoa: andar, correr, agachar, deslizar e saltar.
const WALK_SPEED := 5.1
const RUN_SPEED := 8.5
const CROUCH_SPEED := 2.9
const CARRY_SPEED := 0.92           # SOBRECARGA: quem leva a Carga anda um pouco mais devagar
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
const SLIDE_BOOST := 3.2
const SLIDE_TIME := 0.95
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
const RESPAWN_TIME := 3.0           # destruído → renasce na torre de menagem (depressa: ritmo de shooter)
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

# Castelos protegidos: cada castelo tem uma barreira que só trava a equipa contrária (não entra)
# e, lá dentro, a sua equipa não leva dano. Camadas de física 10 (azul) e 11 (vermelho).
const BARRIER_BITS := [1 << 9, 1 << 10]
# A mira, como nos shooters da Bungie: abranda em cima de um inimigo (fricção), acompanha-o um
# pouco (magnetismo) e os tiros que passam rente acertam (balas magnéticas); a cabeça é crítico.
const ASSIST_RANGE := 48.0          # até onde a mira ajuda (m)
const ASSIST_FRICTION_R := 1.15     # raio (m) à volta do peito em que a mira abranda
const ASSIST_BULLET_R := 0.62       # raio (m) em que o tiro curva para o alvo
const ASSIST_FRICTION := 0.4        # sensibilidade em cima do alvo (no centro)
const ASSIST_MAGNET := 1.1          # rad/s, no máximo, a acompanhar o alvo
const ASSIST_FIRE_CONE := 0.21      # a disparar, a mira procura um inimigo até ~12° do centro…
const ASSIST_FIRE_SNAP := 5.5       # …e vai até ele depressa (rad/s): mira automática ao disparar
const CRIT_MULTIPLIER := 1.6        # tiro na cabeça
const AIM_FOV := 0.7                # MIRAR: o zoom (fração do campo de visão)
const AIM_SPEED := 0.62             # MIRAR: anda mais devagar
const AIM_SPREAD := 0.35            # MIRAR: os tiros abrem menos
const AIM_LOOK := 0.6               # MIRAR: a vista mexe-se mais devagar

## A guarda das beiras (mapas no céu): trava os robôs e entra nos caminhos dos bots, mas não
## trava tiros nem a câmara.
const GUARD_BIT := 1 << 11

static func barrier_bit(team: int) -> int:
	return int(BARRIER_BITS[clampi(team, 0, 1)])

static func team_color(team: int) -> Color:
	return COLOR_BLUE if team == TEAM_BLUE else COLOR_RED
