extends CharacterBody3D
## O jogador do Castle Siege na 1ª pessoa, com o robô escolhido no jogo.
##
## Movimento: andar com aceleração e travagem, correr, agachar, deslizar a correr (mais
## depressa a descer), saltar (tempo de coiote, salto carregado antes de aterrar, altura
## variável), controlo no ar, escalar bordas (salta contra um bloco e sobe), cambalhota ao
## cair de alto a correr (guarda a velocidade) e aterragem pesada se cair parado (abranda um
## instante). Câmara: balanço dos passos acertado com os pés do robô, inclinação ao andar de
## lado, afundar ao aterrar, a vista acompanha a cambalhota e a subida, e o campo de visão abre
## a correr e a deslizar. O robô anda por baixo de nós (vê-se a sombra a correr) e a arma dele
## está na mão (o canhão inteiro: a caixa do antebraço e o cano). V ou o botão da câmara: 3ª
## pessoa, para ver o robô a mexer-se.
##
## Vida: o dano faz o robô estremecer (e a câmara dar um esticão); a zero, o robô desfaz-se em
## peças e a câmara mostra os destroços; uns segundos depois renasce na torre de menagem da
## base — as peças voam e encaixam — com um escudo curto.
##
## Combate: a arma (SiegeWeapon) dispara pela mira da câmara e o rasto sai do cano; o kit
## (SiegeKit) leva a moeda, as duas abilidades e a ultimate do robô.
##
## Os bots são este mesmo robô sem ecrã (local = false): a câmara fica nos olhos (de onde saem
## os tiros) mas não é a do ecrã, o robô vê-se sempre e não há arma na mão; quem o comanda é o
## SiegeBot, pelo mesmo `intent` que os controlos usam.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const Gait = preload("res://scripts/castle_siege/robot_gait.gd")
const Intent = preload("res://scripts/castle_siege/siege_input.gd")
const Wreck = preload("res://scripts/presentation/robot_wreck.gd")

const PITCH_LIMIT := 1.45
const VIEWMODEL_SCALE := 0.3                       # pequena e colada à câmara: não atravessa paredes
const VIEWMODEL_ANCHOR := Vector3(0.29, -0.3, -0.42)  # traseira do antebraço, em tamanho real
const VIEWMODEL_AIM := Vector3(0.05, 0.1, 0.0)     # o cano aponta para a mira, um pouco de lado
const VIEWMODEL_REACH := 0.575                     # do cotovelo à boca, no BIT novo: um braço mais curto aumenta-se
const VIEWMODEL_SIGHT := Vector3(0.02, -0.35, -0.6) # a MIRAR: ao meio, logo abaixo do olho
const SHOULDER := Vector3(0.34, 0.38, 0.0)         # ombro da câmara em 3ª pessoa (dentro da cápsula)
const THIRD_PERSON_DISTANCE := 3.1
const CAST_FAR_DISTANCE := 7.4                     # ultimate: a câmara afasta-se...
const CAST_FAR_RISE := 2.2                         # ...e sobe ("4ª pessoa"), para se ver tudo
const FALL_LIMIT := -12.0
const DEATH_CAM_DISTANCE := 4.6

signal stepped(position: Vector3, strength: float)
signal jumped(position: Vector3)
signal landed(position: Vector3, impact: float)
signal slide_started(position: Vector3)
signal mantled(position: Vector3, height: float)
signal rolled(position: Vector3)
signal damaged(amount: float, from: Vector3)
signal died(position: Vector3, from: Vector3)
signal respawned(position: Vector3)
signal shoved(impulse: Vector3)      # um empurrão (na SOBRECARGA, um forte faz largar a Carga)

var intent = Intent.new()
var team: int = Config.TEAM_BLUE
var skin: int = 0
var yaw: float = 0.0
var pitch: float = 0.0
var third_person: bool = false
var top_down := false          # o MATA-MATA: visto de cima (o corpo à vista, sem arma de 1.ª pessoa)
var raise_arm := false         # o MATA-MATA: a apontar com o joystick da direita, o braço já vira canhão
var cast_view: float = 0.0     # segundos que a câmara ainda fica de fora a mostrar o que se lançou
var cast_far: float = 0.0      # 0 = 3ª pessoa ao ombro; 1 = afastada e alta
var sprinting: bool = false
var crouching: bool = false
var sliding: bool = false
var mantling: bool = false
var rolling: bool = false
var staggered: float = 0.0      # recuperação de uma aterragem pesada (s)
var mantle_count: int = 0
var roll_count: int = 0
var heavy_landings: int = 0
var health: float = Config.MAX_HEALTH
var alive: bool = true
var shield: float = 0.0          # protegido (s) depois de renascer
var deaths: int = 0
var respawn_left: float = 0.0    # destruído: segundos até renascer
var hit_age: float = 99.0        # há quanto tempo levou o último golpe (s)
var hit_angle: float = 0.0       # de onde veio (rad, 0 = da frente, + = da direita)
var hit_from := Vector3.ZERO     # de onde veio o último golpe (mundo)
var respawn_flash: float = 0.0   # clarão ao renascer (1 → 0)
var killer = null                # quem o destruiu (a câmara vira-se para ele; null: caiu, explodiu…)
var stunned: float = 0.0         # atordoado (s): não anda nem dispara
var is_local: bool = true        # joga neste ecrã (vê a moeda a subir, ouve-se sem posição)
var kit                          # moeda, abilidades e ultimate (SiegeKit)
var aiming: bool = false         # MIRAR: zoom, a arma ao olho, mais certeiro e mais devagar
var fire_aim: bool = false       # MIRAR AO DISPARAR: enquanto se dispara, a arma vai ao olho
var pushed: float = 0.0          # segundos desde um empurrão de abilidade (pode atirar das ilhas)
var flying: bool = false         # MODO LIVRE: a voar (sem gravidade; saltar sobe, agachar desce)
var carrying: bool = false       # O peso da Carga reduz a velocidade de movimento.
# Na rede (PvP local, siege_net.gd): `remote` é um robô de outro telemóvel, que anda pelo que chega
# da rede; `net_locked` (no telemóvel do P2) quer dizer que a vida, a morte e o renascer vêm do
# anfitrião; `net` avisa a rede do que acontece a este robô (empurrões, atordoar, quedas).
var remote: bool = false
var net_locked: bool = false
var net = null
var _net_pos := Vector3.ZERO
var _net_vel := Vector3.ZERO
var _net_yaw := 0.0
var _net_pitch := 0.0
var _net_age := 0.0
var _net_floor := true
var _net_has := false
var _fell_sent := false
# As abilidades próprias do Castle Siege que mexem no robô: a BOLHA (o escudo que aguenta dano),
# o GANCHO (puxa até um ponto), o JATO (sobe e voa) e o ARIETE/TRAMPOLIM (lançado, sem atrito).
var bubble_hp: float = 0.0
var bubble_t: float = 0.0
var _pull_to := Vector3.INF
var _pull_t := 0.0
var _pull_over := false          # puxado pelo GANCHO de um inimigo: passa por cima do que o travar
var _jet_t := 0.0
var _launch_t := 0.0
var _flung := false
const PULL_SPEED := 26.0
const JET_RISE := 6.5
const JET_ACCEL := 40.0
const FLY_SPEED := 9.0
var ads: float = 0.0             # quanto está a mirar (0..1, suave)
var _kick := Vector2.ZERO        # o toque do recuo na câmara (x = para cima, y = de lado)
var _fov_punch := 0.0
var weapon                       # o canhão (SiegeWeapon)

var head: Node3D            # olhar para cima/baixo; balanço e afundar
var rig: Node3D             # inclinação
var arm: SpringArm3D        # 3ª pessoa sem atravessar paredes
var camera: Camera3D
var robot: Node3D
var viewmodel: Node3D
var gait

var _shape: CapsuleShape3D
var _collider: CollisionShape3D
var _vm_pivot: Node3D
var _vm_barrel: Node3D
var _vm_muzzle: Node3D
var _vm_flash: Node3D
var _vm_rig: Array = []          # braço que se transforma (BIT): as peças copiadas para a 1.ª pessoa
var _vm_fore: Node3D             # a cópia do antebraço (raiz das peças), na 1.ª pessoa
var _vm_gun: Node3D              # a cópia do cano, na 1.ª pessoa
var _vm_elbow := Vector3.ZERO    # onde fica o cotovelo na 1.ª pessoa (relativo à âncora)
var deploy: float = 0.0          # BIT: 0 = mão, 1 = canhão (a mão transforma-se para lutar)
var _deploy_calm := 99.0         # há quanto tempo não se luta
var _deploy_shots := 0
var _recoil := 0.0
var _recoil_v := 0.0
var _flash_k := 0.0
var _wreck
var _bubble: MeshInstance3D
var _hurt := Vector2.ZERO
var _hurt_v := Vector2.ZERO
var _mood_time := 0.0
var _idle_t := 0.0               # há quanto tempo está parado (o ecrã do BIT e do GANCHO adormece)
var _death_spin := 0.0
var _probes: Dictionary = {}
var _spawn := Vector3.ZERO
var _spawn_yaw := 0.0
var _coyote := 0.0
var _buffer := 0.0
var _slide_time := 0.0
var _was_on_floor := true
var _fall_speed := 0.0
var _mantle_from := Vector3.ZERO
var _mantle_to := Vector3.ZERO
var _mantle_time := 0.0
var _mantle_length := 1.0
var _mantle_low := false
var _mantle_speed := 0.0
var _roll_time := 0.0
var _roll_dir := Vector3.FORWARD
var _eye: float = Config.EYE_STAND
var _bob := 0.0
var _land := 0.0
var _land_v := 0.0
var _tilt := 0.0
var _dip := 0.0
var _turn_rate := 0.0
var _fov: float = Config.FOV
var _sway := Vector2.ZERO
var _look_rate := Vector2.ZERO
var _run_pose := 0.0
var _slide_pose := 0.0
var _vm_jump := 0.0
var _tp := 0.0
var _far := 0.0
var _last_steps := 0

func setup(view, p_team: int, p_skin: int, team_color: Color, local: bool = true) -> void:
	team = p_team
	skin = p_skin
	is_local = local
	name = "Jogador" if local else "Bot"
	set_meta("team", team)
	floor_max_angle = deg_to_rad(50.0)
	floor_snap_length = 0.35
	floor_constant_speed = true
	floor_block_on_wall = true
	_shape = CapsuleShape3D.new()
	_shape.radius = Config.CAPSULE_RADIUS
	_shape.height = Config.STAND_HEIGHT
	_collider = CollisionShape3D.new()
	_collider.shape = _shape
	_collider.position.y = Config.STAND_HEIGHT * 0.5
	add_child(_collider)
	# O robô do jogo, virado para -Z como o jogador.
	robot = Node3D.new()
	robot.name = "Body"   # como nas unidades da arena: os efeitos do jogo procuram "Body/Gun"
	add_child(robot)
	Robots.build(view, robot, skin, team_color)
	gait = Gait.new(robot)
	# As peças do robô, para se desfazer ao morrer e voltar a montar ao renascer.
	_wreck = Wreck.new()
	_wreck.setup(robot)
	get_parent().add_child(_wreck)
	_bubble = _make_bubble(team_color)
	add_child(_bubble)
	# Câmara: cabeça (inclinação vertical) → balanço → braço de mola → câmara.
	head = Node3D.new()
	head.name = "Cabeca"
	head.position.y = Config.EYE_STAND
	add_child(head)
	rig = Node3D.new()
	rig.name = "Balanco"
	head.add_child(rig)
	arm = SpringArm3D.new()
	arm.name = "BracoCamara"
	arm.spring_length = 0.0
	arm.margin = 0.12
	var probe := SphereShape3D.new()
	probe.radius = 0.22
	arm.shape = probe
	arm.add_excluded_object(get_rid())
	rig.add_child(arm)
	camera = Camera3D.new()
	camera.name = "Camara"
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.fov = Config.FOV
	camera.near = 0.05
	camera.far = 260.0
	arm.add_child(camera)
	top_down = view.get("top_down") == true
	camera.current = local and not top_down
	if local and not top_down:
		_build_viewmodel()
	_show_robot(not local or top_down)

## Põe o jogador num sítio, a olhar para `p_yaw` (0 = -Z).
func spawn_at(pos: Vector3, p_yaw: float) -> void:
	_spawn = pos
	_spawn_yaw = p_yaw
	global_position = pos
	yaw = p_yaw
	pitch = 0.0
	rotation.y = yaw
	velocity = Vector3.ZERO
	mantling = false
	rolling = false
	sliding = false
	staggered = 0.0
	_fall_speed = 0.0
	_pull_t = 0.0
	_jet_t = 0.0
	_launch_t = 0.0
	floor_snap_length = 0.35
	_hurt = Vector2.ZERO
	_hurt_v = Vector2.ZERO

func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()

func forward() -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3(0, 0, -1)

## A câmara sai do robô para se ver a abilidade ou a ultimate que se lança (na 1ª pessoa os
## efeitos grandes tapam o ecrã): `far` 0 = 3ª pessoa ao ombro, 1 = afastada e alta. Volta
## sozinha à vista de antes ao fim de `seconds`. Só para quem joga neste ecrã.
func show_cast(seconds: float, far: float) -> void:
	if not is_local or seconds <= 0.0 or top_down:
		return
	cast_far = far if cast_view <= 0.0 else maxf(cast_far, far)
	cast_view = maxf(cast_view, seconds)

## Os olhos do robô: de onde saem os tiros (na 1ª pessoa é onde está a câmara).
func eye() -> Vector3:
	return head.global_position

## Para onde aponta a mira, com um desvio ao acaso até `spread` radianos. Com a câmara de fora
## (3ª pessoa, ou a mostrar uma abilidade) o tiro sai do robô para o que está ao centro do ecrã.
func aim_dir(spread: float = 0.0) -> Vector3:
	var b: Basis = camera.global_transform.basis.orthonormalized()
	var dir: Vector3 = -b.z
	if _tp > 0.01 and weapon != null and weapon.combat != null:
		var cam: Vector3 = camera.global_position
		var seen: Dictionary = weapon.combat.trace(self, cam, dir, 140.0)
		var to: Vector3 = (seen.pos as Vector3) - eye()
		if to.length() > 1.0 and to.normalized().dot(dir) > 0.0:
			dir = to.normalized()
	if spread > 0.0:
		var a: float = randf() * TAU
		var r: float = spread * sqrt(randf())
		dir = (dir + b.x * cos(a) * r + b.y * sin(a) * r).normalized()
	return dir

## A boca do cano: a da arma na mão em 1ª pessoa, a do robô em 3ª.
func muzzle_position() -> Vector3:
	if viewmodel != null and viewmodel.visible and _vm_muzzle != null:
		return _vm_muzzle.global_position
	var flash: Node3D = robot.get_node_or_null("Gun/Flash")
	return flash.global_position if flash != null else global_position + Vector3(0, 1.3, 0)

## Recuo de um tiro: o cano desliza para trás, a câmara dá um toque para cima e acende o clarão.
func recoil(strength: float = 1.0) -> void:
	var k: float = strength * lerpf(1.0, 0.55, ads)
	gait.kick = Config.SHOT_KICK * clampf(strength, 0.5, 1.6)
	_recoil_v += 1.0 + 0.6 * strength
	_flash_k = 1.0
	# O toque da câmara: sobe um pouco (e de lado, ao acaso) e volta depressa, como num shooter.
	_kick.x += 0.011 * k
	_kick.y += randf_range(-0.0035, 0.0035) * k
	_fov_punch = minf(_fov_punch + 1.3 * k, 4.0)

## Atordoado: uns segundos sem andar nem disparar.
func stun(seconds: float) -> void:
	if net_locked:
		return   # no P2: só o que o anfitrião manda (net_stun)
	if alive and shield <= 0.0:
		stunned = maxf(stunned, seconds)
		if remote and net != null:
			net.forward_stun(self, seconds)

func net_stun(seconds: float) -> void:
	if alive:
		stunned = maxf(stunned, seconds)

## Um empurrão (as ondas da singularidade).
func push(impulse: Vector3) -> void:
	if net_locked:
		return   # no P2: só o que o anfitrião manda (net_push)
	shoved.emit(impulse)
	if remote and net != null:
		net.forward_push(self, impulse)
		return
	if alive:
		velocity += impulse
		pushed = 3.0

func net_push(impulse: Vector3) -> void:
	if alive:
		velocity += impulse
		pushed = 3.0

## Leva o jogador a um sítio sem mudar o ponto de nascimento.
func teleport(pos: Vector3, p_yaw: float) -> void:
	var spawn := _spawn
	var spawn_yaw := _spawn_yaw
	spawn_at(pos, p_yaw)
	_spawn = spawn
	_spawn_yaw = spawn_yaw

## 0 (parado) … 1 (a correr ou no ar): quanto a mira abre.
func spread() -> float:
	if mantling or rolling:
		return 1.0
	var s: float = clampf(horizontal_speed() / Config.RUN_SPEED, 0.0, 1.0)
	if not is_on_floor():
		s = maxf(s, 0.8)
	return s * (0.6 if crouching else 1.0) * lerpf(1.0, Config.AIM_SPREAD, ads)

## Progresso da subida a uma borda (0..1), ou -1.
func mantle_progress() -> float:
	return clampf(_mantle_time / _mantle_length, 0.0, 1.0) if mantling else -1.0

## Progresso da cambalhota (0..1), ou -1.
func roll_progress() -> float:
	return clampf(1.0 - _roll_time / Config.ROLL_TIME, 0.0, 1.0) if rolling else -1.0

# ---------------------------------------------------------------- vida, morte e renascimento

## Leva dano vindo de `from` (um ponto no mundo), de `attacker` (que ganha o abate). A zero, o
## robô é destruído.
func take_damage(amount: float, from: Vector3 = Vector3.INF, attacker = null) -> void:
	if net_locked or not alive or shield > 0.0 or amount <= 0.0:
		return
	if kit != null and kit.has_method("armor_mult"):
		amount *= float(kit.armor_mult())
	if bubble_t > 0.0 and bubble_hp > 0.0:
		var absorbed: float = minf(bubble_hp, amount)
		bubble_hp -= absorbed
		amount -= absorbed
		if bubble_hp <= 0.0:
			bubble_t = 0.0
		if amount <= 0.0:
			return
	health = maxf(health - amount, 0.0)
	var source: Vector3 = from if from != Vector3.INF else global_position - forward() * 3.0
	_react(amount, source)
	if health <= 0.0:
		killer = attacker if attacker != self else null
		die(source)
		if attacker != null and attacker != self and attacker.get("kit") != null:
			attacker.kit.credit_kill()

## O golpe a ver-se e a sentir-se: o robô abana, a câmara dá o esticão, a cara muda.
func _react(amount: float, source: Vector3) -> void:
	var local: Vector3 = global_transform.basis.transposed() * (source - global_position)
	var flat := Vector2(local.x, -local.z)
	hit_angle = atan2(flat.x, flat.y)
	hit_from = source
	hit_age = 0.0
	var strength: float = clampf(amount / 35.0, 0.3, 1.2)
	gait.hit(flat, strength)
	_hurt_v += Vector2(randf_range(-0.6, 0.6), 1.0) * strength * 2.4
	if screen_face():
		emote(15 if health < max_health() * 0.3 else (6 if amount >= 25.0 else 3), 0.9)
	else:
		Robots.set_mood(robot, 3)
		_mood_time = 0.9
	damaged.emit(amount, source)

## Na rede (P2): o anfitrião diz que este robô levou `amount` e ficou com `left` de vida.
func net_hurt(amount: float, from: Vector3, left: float) -> void:
	if not alive:
		return
	health = clampf(left, 0.0, max_health())
	_react(amount, from if from != Vector3.INF else global_position - forward() * 3.0)

## Na rede (P2): destruído por `by` (o anfitrião decidiu).
func net_die(from: Vector3, by) -> void:
	killer = by if by != self else null
	die(from)

## Na rede (P2): renasce onde o anfitrião diz.
func net_respawn(pos: Vector3, p_yaw: float) -> void:
	if alive:
		return
	_spawn = pos
	_spawn_yaw = p_yaw
	respawn()

## Na rede: onde está este robô de outro telemóvel (e como está), para o seguir suavemente.
func net_target(pos: Vector3, vel: Vector3, p_yaw: float, p_pitch: float, flags: int) -> void:
	if not _net_has:
		global_position = pos
		yaw = p_yaw
	_net_has = true
	_net_pos = pos
	_net_vel = vel
	_net_yaw = p_yaw
	_net_pitch = p_pitch
	_net_age = 0.0
	_net_floor = flags & 32 != 0
	crouching = flags & 2 != 0
	sliding = flags & 4 != 0
	sprinting = flags & 8 != 0
	aiming = flags & 16 != 0
	flying = flags & 128 != 0
	_set_height(Config.CROUCH_HEIGHT if crouching else Config.STAND_HEIGHT)

## O estado deste robô para a rede: [pos, velocidade, yaw, pitch, flags].
func net_flags() -> int:
	var f: int = 1 if alive else 0
	if crouching:
		f |= 2
	if sliding:
		f |= 4
	if sprinting:
		f |= 8
	if aiming or fire_aim:
		f |= 16
	if _grounded():
		f |= 32
	if stunned > 0.0:
		f |= 64
	if flying:
		f |= 128
	return f

func _grounded() -> bool:
	return _net_floor if remote else is_on_floor()

## Um robô de outro telemóvel: segue o que chega da rede (com um pouco de previsão pela
## velocidade). No anfitrião, o do P2 também conta o escudo e o tempo até renascer.
func _net_follow(dt: float) -> void:
	pushed = maxf(pushed - dt, 0.0)
	if not net_locked:
		shield = maxf(shield - dt, 0.0)
		if not alive:
			respawn_left -= dt
			if respawn_left <= 0.0:
				respawn()
			return
	if not _net_has or not alive or assembling():
		return
	_net_age += dt
	var want: Vector3 = _net_pos + _net_vel * minf(_net_age, 0.2)
	if global_position.distance_to(want) > 5.0:
		global_position = want
	else:
		global_position = global_position.lerp(want, minf(dt * 14.0, 1.0))
	velocity = _net_vel
	yaw = lerp_angle(yaw, _net_yaw, minf(dt * 18.0, 1.0))
	pitch = lerpf(pitch, _net_pitch, minf(dt * 18.0, 1.0))
	rotation.y = yaw

func heal(amount: float) -> void:
	if alive and not net_locked:
		health = minf(health + amount, max_health())

## A vida máxima (com as cartas de BLINDAGEM).
## O BIT e o GANCHO têm um ecrã a sério na cara: mostram emoções (riso, estrelas, KO, foco…), não só
## olhos; o GANCHO com o seu olho só e a sobrancelha.
func screen_face() -> bool:
	return robot != null and bool(robot.get_meta("screen_face", false))

## Mostra uma emoção no ecrã durante `seconds` (os outros robôs ficam com as caras de sempre).
func emote(mood: int, seconds: float) -> void:
	if robot == null or (mood >= 4 and not screen_face()):
		return
	Robots.set_mood(robot, mood)
	_mood_time = seconds

func max_health() -> float:
	return float(kit.max_health()) if kit != null and kit.has_method("max_health") else Config.MAX_HEALTH

## GANCHO: puxa o robô até `point` (só no telemóvel que o move; no anfitrião, o P2 puxa-se lá).
## `over`: é um inimigo apanhado pelo gancho; se bater numa esquina ou num muro baixo pelo
## caminho, a corrente levanta-o por cima (não fica preso a meio).
func pull_to(point: Vector3, seconds: float, over: bool = false) -> void:
	if remote or not alive:
		return
	_pull_to = point
	_pull_t = seconds
	_pull_over = over
	floor_snap_length = 0.0
	sliding = false

## JATO: `seconds` a subir e a voar.
func jet(seconds: float) -> void:
	if remote or not alive:
		return
	_jet_t = seconds
	floor_snap_length = 0.0

## Lançado (o ARIETE, o TRAMPOLIM): a velocidade `vel` sem o atrito do chão durante `hold` s.
func launch(vel: Vector3, hold: float = 0.4) -> void:
	if remote or not alive:
		return
	velocity = vel
	_launch_t = hold
	_flung = true
	floor_snap_length = 0.0
	sliding = false
	mantling = false

## BOLHA: aguenta `hp` de dano durante `seconds`.
func shield_bubble(hp: float, seconds: float) -> void:
	if alive:
		bubble_hp = hp
		bubble_t = seconds

func jetting() -> bool:
	return _jet_t > 0.0

## Destruído: o robô desfaz-se em peças e a câmara mostra os destroços até renascer.
func die(from: Vector3 = Vector3.INF) -> void:
	if not alive:
		return
	alive = false
	deaths += 1
	health = 0.0
	stunned = 0.0
	respawn_left = float(kit.respawn_time()) if kit != null and kit.has_method("respawn_time") else Config.RESPAWN_TIME
	var arena := get_parent()
	if arena.get("map_id") == "nexus" and not arena.get("free_mode"):
		# All match durations are whole minutes, so the countdown shares the wave phase.
		respawn_left = fposmod(float(arena.time_left), 15.0)
		if respawn_left < 0.001:
			respawn_left = 15.0
	bubble_t = 0.0
	_pull_t = 0.0
	_jet_t = 0.0
	_launch_t = 0.0
	sliding = false
	mantling = false
	rolling = false
	velocity = Vector3.ZERO
	_collider.disabled = true
	var source: Vector3 = from if from != Vector3.INF else global_position - forward() * 3.0
	Robots.set_mood(robot, 9 if screen_face() else 2)
	_mood_time = 0.0
	_death_spin = 0.0
	_show_robot(true)   # as peças veem-se a voar, mesmo em 1ª pessoa
	_wreck.break_apart(source, global_position.y)
	died.emit(global_position, source)

## Renasce na torre de menagem da base: as peças voam e encaixam, com um escudo curto.
func respawn() -> void:
	alive = true
	carrying = false
	health = max_health()
	shield = Config.SPAWN_SHIELD
	crouching = false
	_set_height(Config.STAND_HEIGHT)
	_collider.disabled = false
	spawn_at(_spawn, _spawn_yaw)
	_wreck.reassemble()
	respawn_flash = 1.0
	killer = null
	_fell_sent = false
	Robots.set_mood(robot, 14 if screen_face() else 1)
	_mood_time = 1.6
	respawned.emit(global_position)

func assembling() -> bool:
	return _wreck != null and _wreck.assembling >= 0.0

# ---------------------------------------------------------------- movimento (física)

func _physics_process(dt: float) -> void:
	if remote:
		_net_follow(dt)
		return
	pushed = maxf(pushed - dt, 0.0)
	if intent.take_camera():
		third_person = not third_person
	if not alive:
		respawn_left -= dt
		intent.take_jump()
		intent.take_crouch()
		if respawn_left <= 0.0 and not net_locked:
			respawn()
		return
	if assembling():
		velocity = Vector3.ZERO
		intent.take_jump()
		intent.take_crouch()
		return
	shield = maxf(shield - dt, 0.0)
	if stunned > 0.0:
		stunned = maxf(stunned - dt, 0.0)
		intent.take_jump()
		intent.take_crouch()
	_buffer = Config.JUMP_BUFFER if intent.take_jump() else _buffer - dt
	if mantling:
		_mantle_step(dt)
		return
	var on_floor: bool = is_on_floor()
	_coyote = Config.COYOTE_TIME if on_floor else _coyote - dt
	staggered = maxf(staggered - dt, 0.0)

	var input: Vector2 = Vector2.ZERO if stunned > 0.0 else intent.move.limit_length(1.0)
	var wish: Vector3 = Basis(Vector3.UP, yaw) * Vector3(input.x, 0.0, -input.y)
	if flying:
		# A voar: para onde se anda (à frente é para onde se olha, também para cima e para baixo),
		# saltar sobe e agachar desce; a correr, ao dobro.
		var look := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch)
		var go: Vector3 = look * Vector3(input.x, 0.0, -input.y)
		var rise: float = (1.0 if intent.jump_held else 0.0) - (1.0 if intent.crouch_held or intent.crouch_toggle else 0.0)
		go += Vector3.UP * rise
		var fly_speed: float = FLY_SPEED * (2.0 if intent.sprint else 1.0)
		velocity = velocity.lerp(go.limit_length(1.0) * fly_speed, minf(dt * 8.0, 1.0))
		crouching = false
		_set_height(Config.STAND_HEIGHT)
		sprinting = false
		_fall_speed = 0.0
		move_and_slide()
		return
	var hv := Vector3(velocity.x, 0.0, velocity.z)
	var speed: float = hv.length()

	if rolling:
		_roll_time -= dt
		if _roll_time <= 0.0:
			rolling = false
	else:
		# Correr para a frente desfaz o agachar; agachar a correr é deslizar.
		if intent.sprint and input.y > 0.35 and intent.crouch_toggle and _can_stand():
			intent.crouch_toggle = false
		if intent.take_crouch() and on_floor and not sliding and speed > Config.SLIDE_MIN_SPEED:
			_start_slide(hv)
			hv = Vector3(velocity.x, 0.0, velocity.z)
			intent.crouch_toggle = false
		if sliding:
			_slide_time -= dt
			if _slide_time <= 0.0 or speed < Config.CROUCH_SPEED + 0.4 or (not on_floor and _coyote <= 0.0):
				sliding = false
	var want_low: bool = intent.wants_crouch() or sliding or rolling
	crouching = want_low or (crouching and not _can_stand())
	_set_height(Config.CROUCH_HEIGHT if crouching else Config.STAND_HEIGHT)
	sprinting = intent.sprint and input.y > 0.35 and not crouching and staggered <= 0.0

	if sprinting:
		aiming = false   # correr baixa a arma
	var target_speed: float = Config.CROUCH_SPEED if crouching else (Config.RUN_SPEED if sprinting else Config.WALK_SPEED)
	target_speed *= lerpf(1.0, Config.AIM_SPEED, ads)
	if kit != null and kit.has_method("speed_mult"):
		target_speed *= float(kit.speed_mult())
	if carrying:
		target_speed *= Config.CARRY_SPEED
	if staggered > 0.0:
		target_speed *= 0.4
	if rolling:
		# A cambalhota guarda o embalo, com um pouco de direção.
		if input.length() > 0.1:
			_roll_dir = _roll_dir.lerp(wish.normalized(), minf(2.0 * dt, 1.0)).normalized()
		hv = _roll_dir * maxf(speed, Config.WALK_SPEED)
	elif sliding:
		# Pouco atrito e pouca direção; a descer ganha velocidade e dura mais.
		hv = hv.move_toward(Vector3.ZERO, Config.SLIDE_FRICTION * dt)
		if input.length() > 0.1:
			hv = hv.lerp(wish.normalized() * hv.length(), minf(1.6 * dt, 1.0))
		if on_floor:
			var n: Vector3 = get_floor_normal()
			var downhill := Vector3(n.x, 0.0, n.z)
			if downhill.length() > 0.05 and downhill.dot(hv) > 0.0:
				hv += downhill * Config.GRAVITY * 0.9 * dt
				_slide_time = maxf(_slide_time, 0.2)
	elif on_floor and _launch_t <= 0.0:
		if input.length() > 0.05:
			var target: Vector3 = wish * target_speed
			var rate: float = Config.GROUND_ACCEL
			if hv.dot(target) < 0.0:
				rate += Config.GROUND_FRICTION   # mudar de sentido trava primeiro
			hv = hv.move_toward(target, rate * dt)
		else:
			hv = hv.move_toward(Vector3.ZERO, Config.GROUND_FRICTION * dt)
	elif input.length() > 0.05:
		# No ar: corrige a direção sem perder o embalo.
		var cap: float = maxf(target_speed, speed)
		hv = hv.move_toward(wish * cap, Config.AIR_ACCEL * dt)
	velocity.x = hv.x
	velocity.z = hv.z

	if not on_floor and _jet_t <= 0.0 and _pull_t <= 0.0:
		var g: float = Config.GRAVITY
		if velocity.y < 0.0:
			g *= Config.FALL_GRAVITY
		elif not intent.jump_held and not _flung:
			g *= Config.JUMP_CUT_GRAVITY   # (lançado por um trampolim ou aríete, o voo não se corta)
		velocity.y -= g * dt
		_fall_speed = maxf(_fall_speed, -velocity.y)

	if _buffer > 0.0 and _coyote > 0.0 and not rolling and staggered < Config.HEAVY_STAGGER * 0.5:
		_jump()

	# As abilidades que movem o robô: o GANCHO puxa, o JATO sobe, o lançado guarda o embalo.
	if _pull_t > 0.0:
		_pull_t -= dt
		var to: Vector3 = _pull_to - (global_position + Vector3(0, 1.0, 0))
		if to.length() < 1.4 or _pull_t <= 0.0:
			_pull_t = 0.0
			velocity *= 0.5
		else:
			velocity = to.normalized() * PULL_SPEED
			if _pull_over and is_on_wall():
				velocity.y = maxf(velocity.y, PULL_SPEED * 0.6)
			_fall_speed = 0.0
	if _jet_t > 0.0:
		_jet_t -= dt
		velocity.y = move_toward(velocity.y, JET_RISE, JET_ACCEL * dt)
		_fall_speed = 0.0
	if _launch_t > 0.0:
		_launch_t -= dt
	if _pull_t <= 0.0 and _jet_t <= 0.0 and _launch_t <= 0.0 and floor_snap_length < 0.3 and velocity.y <= 0.0:
		floor_snap_length = 0.35

	# Escalar: no ar, a empurrar para a frente contra uma parede com a borda ao alcance.
	if not is_on_floor() and _try_mantle(input):
		return

	move_and_slide()

	var now_floor: bool = is_on_floor()
	if now_floor and _launch_t <= 0.0:
		_flung = false
	if now_floor and not _was_on_floor:
		_on_land()
	if now_floor:
		_fall_speed = 0.0
	_was_on_floor = now_floor
	if global_position.y < FALL_LIMIT:
		# Caiu do mapa (das ilhas, atirado por uma explosão): destruído, renasce na base. Na rede,
		# o P2 avisa o anfitrião (é ele que decide as mortes).
		if net_locked:
			if not _fell_sent and net != null:
				_fell_sent = true
				net.fell(self)
		else:
			die()

func _on_land() -> void:
	var impact: float = clampf((_fall_speed - 2.5) / 10.0, 0.0, 1.0)
	if _fall_speed >= Config.ROLL_FALL_SPEED:
		var hv := Vector3(velocity.x, 0.0, velocity.z)
		if hv.length() > Config.ROLL_MIN_SPEED and hv.normalized().dot(forward()) > 0.3 and not sliding:
			# A correr: cambalhota, a queda vai-se no rolar.
			_start_roll(hv)
			impact *= 0.5
		else:
			# Parado: aterragem pesada, joelhos ao fundo e um instante mais lento.
			staggered = Config.HEAVY_STAGGER
			heavy_landings += 1
			impact = 1.35
	_land_v -= minf(impact, 1.35) * 3.2
	gait.land(impact)
	landed.emit(global_position, minf(impact, 1.0))

func _jump() -> void:
	_buffer = 0.0
	_coyote = 0.0
	if sliding:
		sliding = false   # saltar a deslizar guarda a velocidade
	if crouching and _can_stand():
		crouching = false
		intent.crouch_toggle = false
		_set_height(Config.STAND_HEIGHT)
	velocity.y = sqrt(2.0 * Config.GRAVITY * Config.JUMP_HEIGHT)
	_vm_jump = 1.0
	jumped.emit(global_position)

func _start_slide(hv: Vector3) -> void:
	sliding = true
	_slide_time = Config.SLIDE_TIME
	var boosted: Vector3 = hv.normalized() * (hv.length() + Config.SLIDE_BOOST)
	velocity.x = boosted.x
	velocity.z = boosted.z
	slide_started.emit(global_position)

func _start_roll(hv: Vector3) -> void:
	rolling = true
	roll_count += 1
	_roll_time = Config.ROLL_TIME
	_roll_dir = hv.normalized()
	var speed: float = maxf(hv.length(), Config.WALK_SPEED)
	velocity.x = _roll_dir.x * speed
	velocity.z = _roll_dir.z * speed
	rolled.emit(global_position)

## Há uma borda ao alcance à frente? Se sim, começa a subir.
func _try_mantle(input: Vector2) -> bool:
	if input.y < 0.3 or sliding or rolling:
		return false
	var fwd: Vector3 = forward()
	if not test_move(global_transform, fwd * 0.3):
		return false   # nada encostado à frente
	var ahead: Vector3 = global_position + fwd * (Config.CAPSULE_RADIUS + 0.4)
	var query := PhysicsRayQueryParameters3D.create(ahead + Vector3.UP * (Config.MANTLE_REACH + 0.3), ahead + Vector3.UP * Config.MANTLE_MIN)
	query.exclude = [get_rid()]
	query.collision_mask = 1   # as barreiras dos castelos não são bordas
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.95:
		return false   # parede alta demais, ou uma rampa (essas sobem-se a andar)
	var ledge: Vector3 = hit.position
	var height: float = ledge.y - global_position.y
	if height < Config.MANTLE_MIN or height > Config.MANTLE_REACH:
		return false
	var target: Vector3 = Vector3(ledge.x, ledge.y + 0.04, ledge.z) + fwd * 0.12
	var low := false
	if not _fits(target, Config.STAND_HEIGHT):
		if not _fits(target, Config.CROUCH_HEIGHT):
			return false   # não cabe lá em cima
		low = true
	# Nada por cima: o corpo sobe encostado à parede até à altura da borda.
	if not _fits(Vector3(global_position.x, ledge.y + 0.04, global_position.z) - fwd * 0.04, Config.CROUCH_HEIGHT):
		return false
	_start_mantle(target, height, low)
	return true

func _start_mantle(target: Vector3, height: float, low: bool) -> void:
	mantling = true
	mantle_count += 1
	sliding = false
	_mantle_from = global_position
	_mantle_to = target
	_mantle_time = 0.0
	_mantle_length = Config.MANTLE_TIME * (0.65 + 0.35 * height / Config.MANTLE_REACH)
	_mantle_low = low
	_mantle_speed = clampf(horizontal_speed(), Config.WALK_SPEED * 0.8, Config.RUN_SPEED)
	velocity = Vector3.ZERO
	_fall_speed = 0.0
	mantled.emit(target, height)

func _mantle_step(dt: float) -> void:
	# Sobe depressa encostado à parede, depois passa por cima da borda.
	_mantle_time += dt
	var t: float = clampf(_mantle_time / _mantle_length, 0.0, 1.0)
	var rise: float = 1.0 - pow(1.0 - minf(t / 0.55, 1.0), 2.0)
	var across: float = smoothstep(0.4, 1.0, t)
	var flat: Vector2 = Vector2(_mantle_from.x, _mantle_from.z).lerp(Vector2(_mantle_to.x, _mantle_to.z), across)
	global_position = Vector3(flat.x, lerpf(_mantle_from.y, _mantle_to.y, rise), flat.y)
	if t >= 1.0:
		mantling = false
		var dir := Vector3(_mantle_to.x - _mantle_from.x, 0.0, _mantle_to.z - _mantle_from.z).normalized()
		velocity = dir * _mantle_speed
		if _mantle_low:
			crouching = true
			_set_height(Config.CROUCH_HEIGHT)
		_was_on_floor = true
		_coyote = Config.COYOTE_TIME
		_fall_speed = 0.0

func _fits(feet: Vector3, h: float) -> bool:
	var shape: CapsuleShape3D = _probes.get(h)
	if shape == null:
		shape = CapsuleShape3D.new()
		shape.radius = Config.CAPSULE_RADIUS - 0.02
		shape.height = h
		_probes[h] = shape
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3(0, h * 0.5 + 0.03, 0))
	query.exclude = [get_rid()]
	query.collision_mask = collision_mask   # a barreira do castelo inimigo também conta
	return get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _can_stand() -> bool:
	if _shape == null or _shape.height >= Config.STAND_HEIGHT - 0.01:
		return true
	return not test_move(global_transform, Vector3(0, Config.STAND_HEIGHT - _shape.height, 0))

func _set_height(h: float) -> void:
	if absf(_shape.height - h) < 0.001:
		return
	_shape.height = h
	_collider.position.y = h * 0.5

# ---------------------------------------------------------------- câmara, corpo e arma

const SHIELD_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
uniform vec4 tint : source_color = vec4(0.0, 0.8, 1.0, 1.0);
uniform float strength = 1.0;
void fragment() {
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	float bands = 0.5 + 0.5 * sin(UV.y * 60.0 + TIME * 6.0);
	ALBEDO = tint.rgb * (0.06 + rim * 1.1 + bands * 0.05) * strength;
}
"""

func _process(dt: float) -> void:
	var look: Vector2 = intent.take_look()
	hit_age += dt
	ads = move_toward(ads, 1.0 if (aiming or fire_aim) and alive and not sprinting and not mantling and not rolling else 0.0, dt * 7.0)
	_kick = _kick.lerp(Vector2.ZERO, minf(dt * 11.0, 1.0))
	_fov_punch = move_toward(_fov_punch, 0.0, dt * 16.0)
	gait.ads = ads
	if robot != null and robot.has_meta("rig") and (robot.get_meta("rig_tracks", []) as Array).has("deploy"):
		_update_deploy(dt)
	respawn_flash = move_toward(respawn_flash, 0.0, dt * 1.8)
	bubble_t = maxf(bubble_t - dt, 0.0)
	# A cara volta ao normal depois de um golpe ou de renascer.
	if _mood_time > 0.0:
		_mood_time -= dt
		if _mood_time <= 0.0 and alive:
			Robots.set_mood(robot, 0)
	# O ecrã do BIT (e do GANCHO) mostra o que sente: a mirar, foco; com pouca vida, bateria fraca; parado muito
	# tempo, adormece.
	_idle_t = _idle_t + dt if horizontal_speed() < 0.3 and not aiming and not fire_aim else 0.0
	if screen_face() and alive and _mood_time <= 0.0:
		var calm := 0
		if ads > 0.5:
			calm = 10
		elif health < max_health() * 0.25:
			calm = 17
		elif _idle_t > 8.0:
			calm = 11
		Robots.set_mood(robot, calm)
	# Esticão da câmara ao levar dano (mola, passo limitado).
	var sdt: float = minf(dt, 0.05)
	_hurt_v += (-_hurt * 220.0 - _hurt_v * 24.0) * sdt
	_hurt += _hurt_v * sdt
	# Recuo: a câmara dá um toque para cima e volta; o cano volta ao sítio; o clarão apaga-se.
	_recoil_v += (-_recoil * 260.0 - _recoil_v * 26.0) * sdt
	_recoil += _recoil_v * sdt
	gait.kick = lerpf(float(gait.kick), 0.0, minf(dt * 16.0, 1.0))
	_flash_k = move_toward(_flash_k, 0.0, dt * 14.0)
	var robot_flash: Node3D = robot.get_node_or_null("Gun/Flash")
	if robot_flash != null:
		robot_flash.scale = Vector3.ONE * maxf(0.01, 0.42 * _flash_k)
	if _vm_flash != null:
		_vm_flash.scale = Vector3.ONE * maxf(0.001, 0.55 * _flash_k)
	# Escudo ao renascer: uma bolha na cor da equipa, a pulsar, que se apaga no fim.
	_bubble.visible = (shield > 0.0 or bubble_t > 0.0) and alive and (_tp > 0.35 or not is_local)
	if _bubble.visible:
		var pulse: float = 0.75 + 0.25 * sin(float(Time.get_ticks_msec()) * 0.02)
		var k: float = maxf(clampf(shield / 0.5, 0.0, 1.0), clampf(bubble_t / 0.5, 0.0, 1.0) * 1.3)
		(_bubble.material_override as ShaderMaterial).set_shader_parameter("strength", k * pulse)
	if not alive:
		_death_camera(dt)
		return

	yaw -= look.x
	pitch = clampf(pitch - look.y, -PITCH_LIMIT, PITCH_LIMIT)
	rotation.y = yaw
	_look_rate = _look_rate.lerp(look / maxf(dt, 0.0001), minf(dt * 14.0, 1.0))
	_turn_rate = lerpf(_turn_rate, -look.x / maxf(dt, 0.0001), minf(dt * 10.0, 1.0))

	var grounded: bool = _grounded() and not mantling
	var local: Vector3 = global_transform.basis.transposed() * velocity
	var speed: float = horizontal_speed()
	var run_k: float = clampf((speed - Config.WALK_SPEED) / (Config.RUN_SPEED - Config.WALK_SPEED), 0.0, 1.0)
	var crouch_k: float = 1.0 if crouching and not sliding and not rolling else 0.0
	var climb: float = mantle_progress()
	var tumble: float = roll_progress()
	# Enquanto as peças encaixam (ao renascer), o robô não anda.
	if not assembling():
		gait.turn_rate = _turn_rate
		gait.mantle_t = climb
		gait.roll_t = tumble
		gait.update(dt, local, grounded, crouch_k, sliding, pitch)
		if gait.steps != _last_steps:
			_last_steps = gait.steps
			if grounded and speed > 1.0:
				stepped.emit(global_position, clampf(speed / Config.RUN_SPEED, 0.0, 1.0))

	# Balanço dos passos, com a passada do robô: mais fundo a correr, curto agachado.
	_bob = lerpf(_bob, clampf(speed / Config.WALK_SPEED, 0.0, 1.0) if grounded and not sliding and not rolling else 0.0, minf(dt * 8.0, 1.0))
	var phase: float = gait.phase
	var amp_y: float = lerpf(0.032, 0.068, run_k) * _bob * (0.55 if crouching else 1.0)
	var amp_x: float = lerpf(0.02, 0.034, run_k) * _bob
	var bob := Vector3(sin(phase) * amp_x, (0.5 - absf(cos(phase))) * amp_y, 0.0)
	# Mola do aterrar (a câmara afunda e volta).
	_land_v += (-_land * 120.0 - _land_v * 21.9) * sdt
	_land = clampf(_land + _land_v * sdt, -0.3, 0.1)
	var eye: float = Config.EYE_SLIDE if sliding or rolling else (Config.EYE_CROUCH if crouching else Config.EYE_STAND)
	_eye = lerpf(_eye, eye, minf(dt * 12.0, 1.0))
	head.position = Vector3(bob.x, _eye + bob.y + _land, 0.0)
	# A vista acompanha a cambalhota (olha o chão e volta) e a subida a uma borda.
	var dip: float = 0.0
	if climb >= 0.0:
		dip -= 0.3 * sin(PI * climb)
	if tumble >= 0.0:
		dip -= 1.25 * sin(PI * tumble)
	_dip = lerpf(_dip, dip, minf(dt * 20.0, 1.0))
	head.rotation.x = pitch + _dip + _hurt.y * 0.1 + _recoil * 0.012 + _kick.x
	rig.rotation.y = _kick.y
	# Inclinação para o lado a que se anda (e mais a deslizar).
	_slide_pose = lerpf(_slide_pose, 1.0 if sliding else 0.0, minf(dt * 10.0, 1.0))
	var tilt: float = -local.x / Config.RUN_SPEED * deg_to_rad(2.4) + _slide_pose * deg_to_rad(3.5)
	if climb >= 0.0:
		tilt += deg_to_rad(4.0) * sin(PI * climb)
	_tilt = lerpf(_tilt, tilt, minf(dt * 8.0, 1.0))
	rig.rotation.z = _tilt + _hurt.x * 0.08
	# Campo de visão: abre a correr e a deslizar.
	var fov: float = Config.FOV_SLIDE if sliding or rolling else (lerpf(Config.FOV, Config.FOV_RUN, run_k) if sprinting else Config.FOV)
	fov *= lerpf(1.0, Config.AIM_FOV, ads * ads * (3.0 - 2.0 * ads))
	_fov = lerpf(_fov, fov, minf(dt * (12.0 if aiming or fire_aim else 6.0), 1.0))
	camera.fov = _fov - _fov_punch

	# 1ª ↔ 3ª pessoa, suave.
	# Ao renascer a câmara fica de fora enquanto as peças encaixam; depois volta à 1ª pessoa.
	# (Os bots têm a câmara sempre nos olhos e o robô sempre à vista.)
	# Ao lançar uma abilidade ou uma ultimate a câmara sai também (show_cast), e volta sozinha.
	cast_view = maxf(cast_view - dt, 0.0)
	var out: bool = third_person or assembling() or cast_view > 0.0
	_tp = move_toward(_tp, 1.0 if out and is_local else 0.0, dt * 4.0)
	_far = move_toward(_far, cast_far if cast_view > 0.0 and is_local else 0.0, dt * 2.2)
	var t: float = _tp * _tp * (3.0 - 2.0 * _tp)
	var f: float = _far * _far * (3.0 - 2.0 * _far)
	arm.position = SHOULDER * t + Vector3(0.0, CAST_FAR_RISE * f * t, 0.0)
	arm.spring_length = lerpf(THIRD_PERSON_DISTANCE, CAST_FAR_DISTANCE, f) * t
	var show_body: bool = _tp > 0.35 or not is_local or top_down
	if show_body != robot.get_meta("shown", false):
		_show_robot(show_body)
	if viewmodel != null:
		viewmodel.visible = _tp < 0.35

	var busy: float = maxf(sin(PI * maxf(climb, 0.0)), sin(PI * maxf(tumble, 0.0)))
	_animate_viewmodel(dt, phase, run_k, busy)

## Destruído: a câmara sai do robô e, por cima dos destroços, vira-se para quem o destruiu (se
## houver; senão roda devagar à volta deles).
func _death_camera(dt: float) -> void:
	if not is_local or top_down:
		return
	if killer != null and is_instance_valid(killer) and killer != self:
		var to: Vector3 = killer.global_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), minf(dt * 2.5, 1.0))
	else:
		_death_spin += dt * 0.35
		rotation.y = yaw + _death_spin
	_tp = move_toward(_tp, 1.0, dt * 3.0)
	head.position = head.position.lerp(Vector3(0, 1.1, 0), minf(dt * 4.0, 1.0))
	head.rotation.x = lerpf(head.rotation.x, -0.55, minf(dt * 3.0, 1.0))
	rig.rotation.z = lerpf(rig.rotation.z, 0.0, minf(dt * 4.0, 1.0))
	arm.position = arm.position.lerp(Vector3(0, 0.3, 0), minf(dt * 4.0, 1.0))
	arm.spring_length = lerpf(arm.spring_length, DEATH_CAM_DISTANCE, minf(dt * 2.5, 1.0))
	camera.fov = lerpf(camera.fov, Config.FOV, minf(dt * 4.0, 1.0))
	viewmodel.visible = false

## BIT: a mão direita vira canhão para lutar (a disparar, a mirar, ou pouco depois de disparar) e
## volta a ser mão a correr sem disparar ou ao fim de uns segundos em paz. ~0,6 s de cada vez.
func _update_deploy(dt: float) -> void:
	var shots: int = int(weapon.shots) if weapon != null else 0
	var fighting: bool = bool(intent.fire_held) or aiming or fire_aim or raise_arm or shots != _deploy_shots
	_deploy_shots = shots
	_deploy_calm = 0.0 if fighting else _deploy_calm + dt
	var target: float = 1.0 if _deploy_calm < 6.0 else 0.0
	if sprinting and not bool(intent.fire_held):
		target = 0.0
	if not alive:
		target = deploy
	# A rapidez: carregar em DISPARAR com a mão transforma depressa (~0,25 s, o primeiro tiro sai
	# logo que o canhão está pronto); só MIRAR (aprontar sem disparar) é devagar (~1,2 s), para se
	# ver a transformação; voltar a ser mão leva ~0,8 s.
	var rate: float = 1.25
	if target > deploy:
		rate = 4.0 if bool(intent.fire_held) else 0.85
	deploy = move_toward(deploy, target, dt * rate)
	robot.set_meta("deploy", deploy)

## Pode disparar? Com o braço que se transforma, só com o canhão pronto: o do BIT a sair da mão,
## o do GANCHO enquanto não for âncora (na PILHAGEM).
func ready_to_fire() -> bool:
	if robot == null or not robot.has_meta("rig"):
		return true
	if bool(robot.get_meta("anchor_busy", false)):
		return false
	if (robot.get_meta("rig_tracks", []) as Array).has("deploy"):
		return deploy >= 0.95
	return true

func _animate_viewmodel(dt: float, phase: float, run_k: float, busy: float) -> void:
	if _vm_pivot == null:
		return
	# A arma fica um pouco para trás quando se olha depressa e balança em "8" com os passos;
	# a correr vai mais em baixo; a escalar ou na cambalhota sai de cena; o cano recua no tiro.
	var sway_target: Vector2 = (-_look_rate * 0.003).limit_length(0.05)
	_sway = _sway.lerp(sway_target, minf(dt * 10.0, 1.0))
	_run_pose = lerpf(_run_pose, run_k if sprinting and is_on_floor() and not sliding else 0.0, minf(dt * 9.0, 1.0))
	_vm_jump = move_toward(_vm_jump, 0.0, dt * 3.0)
	var bob := Vector3(sin(phase) * 0.012, -absf(cos(phase)) * 0.01, 0.0) * _bob
	var pos: Vector3 = VIEWMODEL_ANCHOR + Vector3(_sway.x, _sway.y, 0.0) + bob
	pos += Vector3(-0.03, -0.05, 0.03) * _run_pose
	pos.y += _land * 0.5 + _vm_jump * 0.02 - _slide_pose * 0.03 - 0.24 * busy - _hurt.y * 0.02
	var rot: Vector3 = VIEWMODEL_AIM + Vector3(_sway.y * 1.2, _sway.x * 1.2, 0.0)
	rot += Vector3(-0.22, 0.28, 0.12) * _run_pose
	rot.z += _slide_pose * 0.25 + sin(phase) * 0.015 * _bob + _hurt.x * 0.2
	rot.x += _land * 0.6 - _vm_jump * 0.05 - 0.3 * busy + _hurt.y * 0.15
	# A MIRAR: a arma sobe e vem ao meio, quase à altura do olho, a apontar direita.
	var sight: float = ads * ads * (3.0 - 2.0 * ads)
	pos = pos.lerp(VIEWMODEL_SIGHT, sight)
	rot = rot.lerp(Vector3.ZERO, sight)
	_vm_pivot.position = pos
	_vm_pivot.rotation = rot
	_vm_barrel.position.z = float(gait.kick)
	if _vm_fore != null:
		# O braço que se transforma: as mesmas peças e a mesma hora que o robô.
		var t: float = float(robot.get_meta("deploy", 1.0))
		Robots.pose_rig(robot, t, _vm_rig)
		var oq: Array = Robots.sample_rig(_vm_fore.get_meta("rig_keys"), Robots.track_t(robot, _vm_fore))
		_vm_fore.transform = Transform3D(Basis(oq[1]), _vm_elbow + oq[0])
		var gun: Node3D = robot.get_node_or_null("Gun")
		if gun != null and _vm_gun != null:
			var go: Array = Robots.sample_rig(gun.get_meta("rig_keys"), Robots.track_t(robot, gun))
			var back := Transform3D(Basis.IDENTITY, -(gun.get_meta("rig_axis") as Vector3) * float(gait.kick))
			_vm_gun.transform = _vm_fore.transform * Transform3D(Basis(go[1]), (gun.get_meta("rig_rest") as Vector3) + go[0]) * back
			Robots.show_gun(_vm_gun, Robots.track_t(robot, gun))
			# A metralhadora rotativa: os canos da cópia rodam com os do robô.
			var rotor: Node3D = gun.get_node_or_null("Rotor")
			var vm_rotor: Node3D = _vm_gun.get_node_or_null("Rotor")
			if rotor != null and vm_rotor != null:
				vm_rotor.transform = rotor.transform

## A arma do robô em 1ª pessoa: o canhão inteiro — a caixa do antebraço (recortada da peça dos
## braços) e o cano —, à escala pequena e encostado à câmara, a entrar pelo canto do ecrã.
func _build_viewmodel() -> void:
	viewmodel = Node3D.new()
	viewmodel.name = "ArmaNaMao"
	viewmodel.scale = Vector3.ONE * VIEWMODEL_SCALE
	camera.add_child(viewmodel)
	_vm_pivot = Node3D.new()
	_vm_pivot.name = "Antebraco"
	viewmodel.add_child(_vm_pivot)
	_vm_barrel = Node3D.new()
	_vm_barrel.name = "Cano"
	_vm_pivot.add_child(_vm_barrel)
	_vm_pivot.position = VIEWMODEL_ANCHOR
	_vm_pivot.rotation = VIEWMODEL_AIM
	var gun: Node3D = robot.get_node_or_null("Gun")
	if gun == null:
		return
	var fore: Node3D = robot.get_node_or_null("Arm/RForearm")
	if fore != null and gun.has_meta("rig_keys"):
		_build_rig_viewmodel(gun, fore)
		return
	# O cano, no espaço do corpo do robô.
	var barrel: Array = []
	var box := AABB()
	for child in gun.get_children():
		if child is MeshInstance3D and String(child.name).begins_with("Robot_") and child.mesh != null:
			var at: Transform3D = gun.transform * (child as MeshInstance3D).transform
			var b: AABB = at * (child.mesh as Mesh).get_aabb()
			box = b if barrel.is_empty() else box.merge(b)
			barrel.append([child, at])
	if barrel.is_empty():
		return
	# A traseira do cano (onde entra no antebraço) fica na âncora.
	var anchor := Vector3(box.get_center().x, box.get_center().y, box.end.z)
	# A boca do cano (de onde sai o rasto dos tiros) e o clarão.
	_vm_muzzle = Node3D.new()
	_vm_muzzle.name = "Boca"
	_vm_muzzle.position = Vector3(box.get_center().x, box.get_center().y, box.position.z) - anchor
	_vm_barrel.add_child(_vm_muzzle)
	_vm_flash = _view_sphere(Color("fff1c7"))
	_vm_flash.name = "Clarao"
	_vm_muzzle.add_child(_vm_flash)
	for item in barrel:
		var mi := MeshInstance3D.new()
		mi.mesh = (item[0] as MeshInstance3D).mesh
		mi.material_override = (item[0] as MeshInstance3D).material_override
		mi.transform = (item[1] as Transform3D).translated(-anchor)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_vm_barrel.add_child(mi)
	# A caixa do antebraço: a parte da peça dos braços à volta da traseira do cano.
	var arms: Node3D = robot.get_node_or_null("Arm")
	if arms == null or not gun.has_meta("arm_rest"):
		return
	var region := AABB(Vector3(box.position.x - 0.12, box.position.y - 0.16, box.end.z - 0.1), Vector3(box.size.x + 0.24, box.size.y + 0.32, 0.46))
	for child in arms.get_children():
		if child is MeshInstance3D and child.mesh != null:
			var cut: Mesh = _clip(child.mesh, arms.transform * (child as MeshInstance3D).transform, region, anchor)
			if cut != null:
				var mi := MeshInstance3D.new()
				mi.mesh = cut
				mi.material_override = (child as MeshInstance3D).material_override
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				_vm_pivot.add_child(mi)

## A 1.ª pessoa do BIT: cópias do antebraço que se transforma (todas as peças) e do cano, com o
## cotovelo atrás da âncora; posam-se em cada imagem com a hora do robô (_animate_viewmodel).
func _build_rig_viewmodel(gun: Node3D, fore: Node3D) -> void:
	var arms: Node3D = robot.get_node("Arm")
	var elbow: Vector3 = arms.position + (fore.get_meta("rig_rest") as Vector3)
	var axis: Vector3 = gun.get_meta("rig_axis")
	# A âncora (VIEWMODEL_ANCHOR) é o meio do antebraço. Um braço curto (o BROTO novo) fica maior, para
	# a boca da arma chegar ao mesmo sítio do ecrã que nos outros.
	var mouth: Node3D = gun.get_node_or_null("Flash")
	var reach: float = ((gun.get_meta("rig_rest") as Vector3) + mouth.position).dot(axis) if mouth != null else VIEWMODEL_REACH
	var zoom: float = clampf(VIEWMODEL_REACH / maxf(reach, 0.1), 1.0, 1.7)
	var back: float = 0.32 / zoom
	if robot.has_meta("rig_viewmodel"):      # uma arma com escudo e tambor tapava a mira: mais pequena e à frente
		zoom = (robot.get_meta("rig_viewmodel") as Vector2).x
		back = (robot.get_meta("rig_viewmodel") as Vector2).y
	_vm_pivot.scale = Vector3.ONE * zoom
	var anchor: Vector3 = elbow + axis * back
	_vm_elbow = elbow - anchor
	_vm_fore = fore.duplicate() as Node3D
	_vm_pivot.add_child(_vm_fore)
	_vm_gun = gun.duplicate() as Node3D
	_vm_pivot.add_child(_vm_gun)
	_vm_rig = []
	var originals: Array = robot.get_meta("rig")
	for node in originals:
		var path: String = String(fore.get_path_to(node))
		var copy: Node3D = _vm_fore.get_node_or_null(path) if path != "." else null
		if copy == null:
			copy = _vm_gun.get_node_or_null(String(gun.get_path_to(node)))
		if copy != null:
			_vm_rig.append(copy)
	for root in [_vm_fore, _vm_gun]:
		for g in (root as Node3D).find_children("*", "GeometryInstance3D", true, false):
			(g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var flash: Node3D = _vm_gun.get_node_or_null("Flash")
	if flash != null:
		flash.visible = false
	_vm_muzzle = Node3D.new()
	_vm_muzzle.name = "Boca"
	_vm_muzzle.position = flash.position if flash != null else Vector3.ZERO
	_vm_gun.add_child(_vm_muzzle)
	_vm_flash = _view_sphere(Color("fff1c7"))
	_vm_flash.name = "Clarao"
	_vm_muzzle.add_child(_vm_flash)

## Os triângulos de `mesh` (posto no corpo por `xform`) cujo meio cai em `region`, com os
## vértices relativos a `anchor`; null se não sobrar nenhum.
static func _clip(mesh: Mesh, xform: Transform3D, region: AABB, anchor: Vector3) -> Mesh:
	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] if arrays[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(verts.size()))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var kept := 0
	for t in range(0, index.size() - 2, 3):
		var a: Vector3 = xform * verts[index[t]]
		var b: Vector3 = xform * verts[index[t + 1]]
		var c: Vector3 = xform * verts[index[t + 2]]
		if not region.has_point((a + b + c) / 3.0):
			continue
		for k in 3:
			var vi: int = index[t + k]
			if colors.size() > vi:
				st.set_color(colors[vi])
			st.set_normal((xform.basis * normals[vi]).normalized())
			st.add_vertex(xform * verts[vi] - anchor)
		kept += 1
	return st.commit() if kept > 0 else null

func _view_sphere(color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.5
	sphere.height = 1.0
	sphere.radial_segments = 10
	sphere.rings = 5
	mi.mesh = sphere
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * 0.001
	return mi

func _make_bubble(color: Color) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Escudo"
	var sphere := SphereMesh.new()
	sphere.radius = 1.05
	sphere.height = 2.1
	sphere.radial_segments = 24
	sphere.rings = 12
	mi.mesh = sphere
	mi.position.y = 0.95
	var shader := Shader.new()
	shader.code = SHIELD_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("tint", color)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	return mi

## Em 1ª pessoa o robô só faz sombra; em 3ª pessoa vê-se.
func _show_robot(shown: bool) -> void:
	robot.set_meta("shown", shown)
	for node in robot.find_children("Robot_*", "GeometryInstance3D", true, false):
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shown else GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
