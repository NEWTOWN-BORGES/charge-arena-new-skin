extends CharacterBody3D
## Um monstro do MATA-MATA:
## - os robôs de lata dos covis: LATA, MOLA, PARAFUSO, PISTÃO e ENGRENAGEM;
## - os barões dos fossos: TITÃ DE SUCATA, DRAGÃO DE FERRO e ARAUTO DA FORJA.
##
## São feitos como os robôs: a biblioteca art/robots/monstros.glb, pintada pelo Robots e com o
## contorno; aqui são animados peça a peça.
##
## Como na jungle:
## - quieto, ou a patrulhar o covil;
## - quando lhe acertam, persegue quem lhe bateu até ao fim da trela;
## - se o alvo foge para longe (ou morre, ou se esconde num arbusto), volta ao covil e regenera
##   (enquanto volta não leva dano);
## - destruído, renasce mais tarde no covil.
## Quem dá o último golpe fica com a recompensa (brawl_monsters.gd).
##
## Os tiros acertam-lhe como num robô (tem `take_damage`); as explosões e as abilidades também
## (siege_combat.enemy_robots junta os monstros).

const Robots = preload("res://scripts/presentation/robots.gd")
const Config = preload("res://scripts/castle_siege/siege_config.gd")

signal died(monster, killer)

const NEUTRAL := 99
const KINDS := {
	"lata": {"name": "LATA", "hp": 150.0, "speed": 3.4, "reach": 1.9, "damage": 8.0, "every": 1.1, "coins": 45, "ult": 5.0, "radius": 0.42, "height": 1.2, "respawn": 45.0, "color": "9dff5a"},
	"mola": {"name": "MOLA", "hp": 130.0, "speed": 4.2, "reach": 2.1, "damage": 7.0, "every": 0.9, "coins": 45, "ult": 5.0, "radius": 0.38, "height": 1.4, "respawn": 45.0, "color": "4fe3ff"},
	"parafuso": {"name": "PARAFUSO", "hp": 140.0, "speed": 3.8, "reach": 1.9, "damage": 9.0, "every": 1.2, "coins": 45, "ult": 5.0, "radius": 0.42, "height": 1.1, "respawn": 45.0, "color": "ff6b7d"},
	"pistao": {"name": "PISTÃO", "hp": 190.0, "speed": 3.0, "reach": 2.3, "damage": 11.0, "every": 1.4, "coins": 55, "ult": 6.0, "radius": 0.7, "height": 1.2, "respawn": 45.0, "color": "9dff5a"},
	"engrenagem": {"name": "ENGRENAGEM", "hp": 240.0, "speed": 4.0, "reach": 2.1, "damage": 6.0, "every": 1.2, "coins": 90, "ult": 12.0, "radius": 0.62, "height": 1.4, "respawn": 60.0, "color": "ffd23f"},
	"tita": {"name": "TITÃ DE SUCATA", "boss": true, "hp": 1800.0, "speed": 2.4, "reach": 4.6, "damage": 26.0, "every": 3.2, "coins": 400, "ult": 40.0, "radius": 1.3, "height": 4.4, "respawn": 150.0, "color": "ff3b4e"},
	"dragao": {"name": "DRAGÃO DE FERRO", "boss": true, "hp": 1600.0, "speed": 2.8, "reach": 8.0, "damage": 6.0, "every": 3.8, "coins": 320, "ult": 30.0, "radius": 1.25, "height": 3.0, "respawn": 150.0, "color": "4fe3ff"},
	"arauto": {"name": "ARAUTO DA FORJA", "boss": true, "hp": 1400.0, "speed": 3.2, "reach": 10.0, "damage": 28.0, "every": 4.6, "coins": 320, "ult": 100.0, "radius": 1.35, "height": 2.8, "respawn": 150.0, "color": "ffb020"},
}
## As cores de cada um (papéis do kit dos robôs).
const PAINT := {
	"lata": {"shell": "c9ced6", "label": "d8463c", "metal": "9aa3ad", "dark": "36404f", "trim": "e07a3a", "glow": "9dff5a", "rubber": "15171c"},
	"mola": {"shell": "e8c33a", "trim": "3f88c5", "metal": "b9c2cc", "dark": "36404f", "glow": "4fe3ff", "rubber": "15171c", "label": "3f88c5"},
	"parafuso": {"shell": "8fa0b0", "trim": "ffb020", "metal": "c9ced6", "dark": "36404f", "glow": "ff6b7d"},
	"pistao": {"shell": "c0392b", "trim": "f2c230", "metal": "b9c2cc", "dark": "36404f", "glow": "9dff5a", "rubber": "15171c"},
	"engrenagem": {"shell": "d4a24a", "trim": "7d4a2b", "metal": "b9c2cc", "dark": "36404f", "glow": "ffd23f"},
	"tita": {"shell": "7d3a2e", "label": "3f88c5", "team": "e8c33a", "trim": "ff7a3c", "metal": "9aa3ad", "dark": "2b2f38", "glow": "ff3b4e", "rubber": "15171c"},
	"dragao": {"shell": "4c5a6a", "trim": "2fc4a5", "metal": "b9c2cc", "dark": "1f2630", "glow": "4fe3ff"},
	"arauto": {"shell": "b07a3c", "trim": "6b3f1d", "metal": "c9ced6", "dark": "2b2f38", "glow": "ffb020"},
}
## As peças de cada um: [nome no jogo, peça do kit, pivô, escala].
const RIGS := {
	"lata": [["body", "mob_lata_body", Vector3.ZERO, Vector3.ONE], ["leg_l", "mob_lata_leg", Vector3(-0.14, 0.38, 0), Vector3.ONE], ["leg_r", "mob_lata_leg", Vector3(0.14, 0.38, 0), Vector3.ONE]],
	"mola": [["spring", "mob_mola_spring", Vector3.ZERO, Vector3.ONE], ["body", "mob_mola_body", Vector3(0, 0.55, 0), Vector3.ONE]],
	"parafuso": [["body", "mob_parafuso_body", Vector3.ZERO, Vector3.ONE]],
	"pistao": [["body", "mob_pistao_body", Vector3.ZERO, Vector3.ONE], ["rod", "mob_pistao_rod", Vector3(0, 0.86, 0), Vector3.ONE]],
	"engrenagem": [["wheel", "mob_engrenagem_roda", Vector3(0, 0.68, 0), Vector3.ONE], ["body", "mob_engrenagem_body", Vector3(0, 0.68, 0), Vector3.ONE]],
	"tita": [["body", "boss_tita_torso", Vector3(0, 1.62, 0), Vector3.ONE], ["leg_l", "boss_tita_leg", Vector3(-0.5, 1.62, 0), Vector3.ONE],
		["leg_r", "boss_tita_leg", Vector3(0.5, 1.62, 0), Vector3.ONE], ["arm_l", "boss_tita_arm", Vector3(-1.3, 3.5, 0), Vector3.ONE],
		["arm_r", "boss_tita_arm", Vector3(1.3, 3.5, 0), Vector3.ONE]],
	"dragao": [["body", "boss_dragao_body", Vector3(0, 1.4, 0), Vector3.ONE], ["head", "boss_dragao_head", Vector3(0, 1.7, -1.35), Vector3.ONE],
		["wing_r", "boss_dragao_wing", Vector3(0.7, 2.0, -0.4), Vector3.ONE], ["wing_l", "boss_dragao_wing", Vector3(-0.7, 2.0, -0.4), Vector3(-1, 1, 1)],
		["tail", "boss_dragao_tail", Vector3(0, 1.5, 1.5), Vector3.ONE]],
	"arauto": [["body", "boss_arauto_body", Vector3.ZERO, Vector3.ONE]],
}

enum {WAIT, IDLE, CHASE, RETURN, DEAD}

var game                            # a partida (brawl.gd)
var kind := "lata"
var info: Dictionary = {}
var boss := false
var display_name := ""
var team := NEUTRAL
var alive := false
var state := WAIT
var health := 100.0
var hp_max := 100.0
var size_k := 1.0                   # o chefe do covil é maior (e vale mais)
var reward_k := 1.0
var home := Vector3.ZERO
var leash := 9.0
var patrol: Array = []
var target = null
# Os sons do bicho: os bips quando está quieto, os passos (metálicos; graves nos barões).
var _chirp_t := randf_range(2.0, 9.0)
var _stride := 0.0
var _steps := 0
var respawn_left := 0.0
var skin := -1                      # (não é um robô do elenco)
# O que o código dos robôs lê de um alvo (um monstro não se agacha nem desliza, não é da rede).
var crouching := false
var sliding := false
var is_local := false
var remote := false
var stunned := 0.0
var bubble_t := 0.0
var shield := 0.0
var pieces: Dictionary = {}
var _patrol_i := 0
var _clock := 0.0
# A vida só volta depois de REGEN_AFTER segundos sem levar dano, devagar (antes voltava a 30% por
# segundo a caminho do covil e cheia ao lá chegar: os bichos fugiam e regressavam como novos).
const REGEN_AFTER := 10.0
const REGEN_RATE := 0.05              # da vida máxima por segundo
var _last_hit := -99.0
# As abilidades do MATA-MATA (brawl_powers): o DOMADOR faz do bicho um ajudante de um robô durante um
# tempo (segue-o e ataca os inimigos dele); a ISCA e a PROVOCAÇÃO mandam-no atrás de alguém, sem trela.
var tamer = null
var tame_left := 0.0
var lure_left := 0.0
var _pet_t := 0.0
var _tame_ring: MeshInstance3D
var _attack_t := 1.0
var _windup := 0.0
var _breath := 0.0
var _breath_tick := 0.0
var _charge_left := 0.0
var _charge_dir := Vector3.FORWARD
var _charge_hit: Dictionary = {}
var _stun := 0.0
var _push := Vector3.ZERO
var _path := PackedVector3Array()
var _path_t := 0.0
var _path_goal := Vector3(INF, 0, INF)   # o destino do último caminho pedido
# Quieto no covil e sem nenhum robô a menos de AWAKE_RANGE (fora do ecrã de todos): descansa, sem
# andar nem animar (num telemóvel fraco, 16 monstros a patrulhar sem ninguém ver pesavam).
const AWAKE_RANGE := 30.0
var asleep := false
var _wake_check := 0.0
var _hidden_t := 0.0
# Os ERRANTES: andam pelo mapa todo (pelas trilhas), sem covil; atacam quem passa perto e dão moedas.
# A trela conta a partir de onde a luta começou; destruídos, renascem noutro sítio, longe dos robôs.
const ROAM_NOTICE := 6.0
var roamer := false
var respawn_time := -1.0            # (> 0: renasce passado este tempo, em vez do do tipo)
var _roam_to := Vector3.INF
var _roam_t := 0.0
var _tele: MeshInstance3D           # o aviso no chão (anel, cone ou linha) antes de um golpe grande
var _shape: CollisionShape3D

func setup(p_game, p_kind: String, at: Vector3, p_patrol: Array = [], p_size: float = 1.0) -> void:
	game = p_game
	kind = p_kind
	info = KINDS[kind]
	boss = bool(info.get("boss", false))
	display_name = String(info.name)
	size_k = p_size
	reward_k = 1.0 + (p_size - 1.0) * 2.0
	hp_max = float(info.hp) * (1.0 + (p_size - 1.0) * 2.0)
	health = hp_max
	home = at
	patrol = p_patrol
	leash = 9.0 if not boss else 13.0
	name = "Monstro_" + kind

func _ready() -> void:
	collision_layer = 1
	collision_mask = 1 | Config.GUARD_BIT
	_shape = CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = float(info.radius) * size_k
	cap.height = maxf(float(info.height) * size_k, cap.radius * 2.0 + 0.05)
	_shape.shape = cap
	_shape.position = Vector3(0, cap.height * 0.5, 0)
	add_child(_shape)
	var model := Node3D.new()
	model.name = "Modelo"
	model.scale = Vector3.ONE * size_k
	add_child(model)
	var paint := {}
	for role in PAINT[kind]:
		paint[role] = Color(String(PAINT[kind][role]))
	for e in RIGS[kind]:
		var pivot := Node3D.new()
		pivot.name = String(e[0])
		pivot.position = e[2]
		pivot.scale = e[3]
		model.add_child(pivot)
		Robots.prop(game, pivot, "monstro:" + String(e[1]), [String(e[1])], paint.duplicate())
		pieces[String(e[0])] = pivot
	_tele = MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(1.0, 0.2, 0.15, 0.32)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_tele.material_override = mat
	_tele.visible = false
	game.add_child(_tele)
	global_position = home
	if boss:
		_hide(true)
	else:
		alive = true
		state = IDLE

func _exit_tree() -> void:
	if _tele != null and is_instance_valid(_tele):
		_tele.queue_free()

# ---------------------------------------------------------------- o que o combate lhe pede

func max_health() -> float:
	return hp_max

func eye() -> Vector3:
	return global_position + Vector3(0, float(info.height) * size_k * 0.7, 0)

func forward() -> Vector3:
	return -global_transform.basis.z

func take_damage(amount: float, from: Vector3 = Vector3.INF, attacker = null) -> void:
	if not alive or state == RETURN or amount <= 0.0:
		return
	if game != null and game.get("powers") != null:
		amount *= float(game.powers.damage_mult(self))
	health = maxf(health - amount, 0.0)
	_last_hit = _clock
	if tamer == null and attacker != null and is_instance_valid(attacker) and attacker != self and attacker.get("kit") != null:
		if roamer and state != CHASE:
			home = global_position          # a trela conta de onde a luta começou
		if target == null or not is_instance_valid(target) or not bool(target.alive):
			target = attacker
		if state != CHASE and health > 0.0:
			_aggro_sound()
		state = CHASE
		_hidden_t = 0.0
	if health <= 0.0:
		_die(attacker)

func push(impulse: Vector3) -> void:
	_push += Vector3(impulse.x, 0.0, impulse.z) * (0.2 if boss else 0.8)

func launch(vel: Vector3, _hold: float = 0.4) -> void:
	push(vel)

func stun(seconds: float) -> void:
	_stun = maxf(_stun, seconds * (0.3 if boss else 1.0))

# ---------------------------------------------------------------- nascer e morrer

## DOMADOR: passa a ser de `owner` durante `seconds` (da equipa dele: os tiros dele não lhe tocam).
func tame(owner, seconds: float) -> void:
	tamer = owner
	tame_left = seconds
	team = int(owner.team)
	target = null
	lure_left = 0.0
	state = IDLE
	asleep = false
	if _tame_ring == null:
		_tame_ring = MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = float(info.radius) * size_k + 0.15
		torus.outer_radius = float(info.radius) * size_k + 0.32
		torus.rings = 20
		torus.ring_segments = 3
		_tame_ring.mesh = torus
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color("4fc3ff") if owner == game.get("player") and not bool(game.get("spectator")) else Color("ff9f43")
		_tame_ring.material_override = mat
		_tame_ring.position.y = 0.08
		_tame_ring.scale = Vector3(1, 0.3, 1)
		_tame_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(_tame_ring)

## Acaba o DOMADOR: volta a ser um bicho do covil (e volta para lá).
func untame() -> void:
	tamer = null
	tame_left = 0.0
	team = NEUTRAL
	target = null
	if alive:
		state = RETURN
	if _tame_ring != null:
		_tame_ring.queue_free()
		_tame_ring = null

## ISCA / PROVOCAÇÃO: persegue `victim` durante `seconds`, sem trela nem perder o rasto.
func lure(victim, seconds: float) -> void:
	if not alive or tamer != null or victim == null or not is_instance_valid(victim):
		return
	target = victim
	state = CHASE
	_hidden_t = 0.0
	lure_left = seconds
	asleep = false
	if roamer:
		home = global_position
	_aggro_sound()

## O passo de um bicho domado: ataca o inimigo do dono mais perto (até 10 m do dono) ou segue-o.
func _pet_step(dt: float) -> void:
	tame_left -= dt
	if tame_left <= 0.0 or not is_instance_valid(tamer) or not bool(tamer.alive):
		untame()
		return
	asleep = false
	_stun = maxf(_stun - dt, 0.0)
	_attack_t = maxf(_attack_t - dt, 0.0)
	_pet_t -= dt
	if _pet_t <= 0.0 or not _valid(target):
		_pet_t = 0.4
		target = _pet_target()
	var goal: Vector3
	if _valid(target):
		state = CHASE
		goal = target.global_position
		_attack(dt)
	else:
		state = IDLE
		var back: Vector3 = tamer.forward()
		back.y = 0.0
		goal = tamer.global_position - (back.normalized() if back.length() > 0.05 else Vector3.FORWARD) * 2.2
	_update_strikes(dt)
	_move(goal, 0.0 if _stun > 0.0 else float(info.speed) * 1.15, dt)
	_animate(dt)

## O inimigo do dono mais perto deste bicho, a menos de 10 m do dono (robôs, iscos e bichos).
func _pet_target():
	var powers = game.get("powers")
	if powers == null:
		return null
	var best = null
	var best_d := INF
	for r in powers._enemies(tamer):
		if r == self or r.global_position.distance_to(tamer.global_position) > 10.0 or game.hidden_from(tamer, r):
			continue
		var d: float = r.global_position.distance_to(global_position)
		if d < best_d:
			best_d = d
			best = r
	return best

## O barão aparece (ou o monstrinho renasce) no seu covil.
func appear() -> void:
	alive = true
	state = IDLE
	health = hp_max
	target = null
	global_position = home
	velocity = Vector3.ZERO
	_push = Vector3.ZERO
	_hide(false)
	if game.fx != null:
		game.fx.respawn_beam(global_position, Color(String(info.color)))

func _hide(hidden: bool) -> void:
	visible = not hidden
	_shape.disabled = hidden
	if hidden:
		_tele.visible = false

func _die(killer) -> void:
	if tamer != null:
		untame()
	alive = false
	state = DEAD
	respawn_left = respawn_time if respawn_time > 0.0 else float(info.respawn)
	_windup = 0.0
	_breath = 0.0
	_charge_left = 0.0
	var pos: Vector3 = global_position + Vector3(0, float(info.height) * size_k * 0.4, 0)
	if game.fx != null:
		game.fx.robot_burst(pos, Color(String(info.color)))
		game.fx.explosion(pos)
	if game.audio != null:
		game.audio.play_at("k:explosionCrunch_%03d" % randi_range(0, 4), pos, 0.0 if boss else -3.0, randf_range(0.85, 1.0) if boss else randf_range(1.1, 1.3))
	_hide(true)
	died.emit(self, killer)

# ---------------------------------------------------------------- os sons

## Um som deste bicho, de onde ele está (os barões mais graves, os pequenos mais agudos).
func _say(sound: String, db: float, pitch: float = 1.0) -> void:
	if game == null or game.audio == null:
		return
	var voice: float = 0.72 if boss else 1.15 / sqrt(maxf(size_k, 0.5))
	game.audio.play_at(sound, global_position + Vector3(0, 0.8, 0), db, pitch * voice * randf_range(0.94, 1.06), 0.06)

## Começou a perseguir: um bip mecânico (nos barões, um rugido grave).
func _aggro_sound() -> void:
	if boss:
		_say("power", -2.0, 0.85)
	else:
		_say("k:select_001", -6.0, 0.62)

## Quem ouve (o robô que a câmara segue) está a menos de `reach` m?
func _heard(reach: float) -> bool:
	var cam = game.get("top_cam")
	var ears = cam.target if cam != null and is_instance_valid(cam) else game.get("player")
	return ears != null and is_instance_valid(ears) and (ears as Node3D).global_position.distance_to(global_position) < reach

# ---------------------------------------------------------------- a cabeça

## Quem entrou no covil: o robô vivo mais perto a menos de LAIR_RADIUS do covil (nos barões, dentro do
## fosso) ou a menos de NOTICE do bicho, que não esteja escondido num arbusto.
const LAIR_RADIUS := 6.0
const NOTICE := 3.5

func _intruder():
	if game == null:
		return null
	var lair: float = maxf(leash - 1.5, 2.0) if boss else (0.0 if roamer else LAIR_RADIUS)
	var notice: float = ROAM_NOTICE if roamer else NOTICE
	var best = null
	var best_d := INF
	for r in game.robots:
		if not is_instance_valid(r) or not bool(r.alive) or game.hidden_from(self, r):
			continue
		var d_me: float = global_position.distance_to(r.global_position)
		var d_home: float = Vector2(r.global_position.x - home.x, r.global_position.z - home.z).length()
		if (d_home <= lair or d_me <= notice) and d_me < best_d:
			best_d = d_me
			best = r
	return best

## O ERRANTE a passear: um ponto das trilhas por perto; muda quando lá chega (ou ao fim de 14 s).
func _roam_goal(dt: float) -> Vector3:
	_roam_t += dt
	var flat := Vector2(_roam_to.x - global_position.x, _roam_to.z - global_position.z)
	if not _roam_to.is_finite() or flat.length() < 1.5 or _roam_t > 14.0:
		_roam_t = 0.0
		_roam_to = game.mobs.roam_point(global_position) if game.get("mobs") != null else home
	return _roam_to

## Algum robô vivo a menos de `reach` metros?
func _robot_near(reach: float) -> bool:
	if game == null:
		return true
	var here: Vector3 = global_position
	for r in game.robots:
		if is_instance_valid(r) and bool(r.alive) and here.distance_squared_to(r.global_position) < reach * reach:
			return true
	return false

func _valid(r) -> bool:
	return r != null and is_instance_valid(r) and bool(r.alive)

func _physics_process(dt: float) -> void:
	_clock += dt
	if not alive:
		if state == DEAD:
			respawn_left -= dt
			if respawn_left <= 0.0:
				if roamer and game.get("mobs") != null:
					home = game.mobs.roam_spawn()
				appear()
		return
	# Passados REGEN_AFTER segundos sem dano, a vida volta devagar (levar dano para-a).
	if health < hp_max and _clock - _last_hit >= REGEN_AFTER:
		health = minf(hp_max, health + hp_max * REGEN_RATE * dt)
	if tamer != null:
		_pet_step(dt)
		return
	lure_left = maxf(lure_left - dt, 0.0)
	if state == IDLE:
		_wake_check -= dt
		if _wake_check <= 0.0:
			_wake_check = 0.25
			asleep = not _robot_near(AWAKE_RANGE)
			if not asleep:
				# Atacam quem passa perto: quem entra no covil (ou no fosso) é perseguido.
				var intruder = _intruder()
				if intruder != null:
					if roamer:
						home = global_position      # a trela conta daqui
					target = intruder
					state = CHASE
					_hidden_t = 0.0
					_aggro_sound()
		if asleep:
			return
		_chirp_t -= dt
		if _chirp_t <= 0.0:
			_chirp_t = randf_range(4.0, 9.0)
			if _heard(16.0):
				_say("k:click_002", -15.0, 0.6)
	else:
		asleep = false
	_stun = maxf(_stun - dt, 0.0)
	_attack_t = maxf(_attack_t - dt, 0.0)
	var goal: Vector3 = global_position
	var speed: float = float(info.speed)
	match state:
		IDLE:
			if roamer:
				goal = _roam_goal(dt)
				speed *= 0.45
			elif not patrol.is_empty():
				goal = patrol[_patrol_i]
				if Vector2(goal.x - global_position.x, goal.z - global_position.z).length() < 0.9:
					_patrol_i = (_patrol_i + 1) % patrol.size()
				speed *= 0.35
			else:
				goal = home
				speed *= 0.5
		CHASE:
			if _valid(target) and game.hidden_from(self, target):
				_hidden_t += dt
			else:
				_hidden_t = 0.0
			if not _valid(target) or (lure_left <= 0.0 and (home.distance_to(target.global_position) > leash or _hidden_t > 1.2)):
				target = null
				state = RETURN
			else:
				goal = target.global_position
				_attack(dt)
		RETURN:
			goal = home
			speed *= 1.6
			if Vector2(home.x - global_position.x, home.z - global_position.z).length() < 1.0:
				state = IDLE
	_update_strikes(dt)
	if _stun > 0.0 or _windup > 0.0 or _breath > 0.0:
		speed = 0.0
	if _charge_left > 0.0:
		_charge(dt)
	else:
		_move(goal, speed, dt)
	_animate(dt)

func _move(goal: Vector3, speed: float, dt: float) -> void:
	var to: Vector3 = goal - global_position
	to.y = 0.0
	var stop: float = (float(info.reach) * 0.7) if state == CHASE else 0.3
	var dir := Vector3.ZERO
	if speed > 0.0 and to.length() > stop:
		var next: Vector3 = goal
		_path_t -= dt
		if to.length() > 2.5 and game.nav != null:
			# Um caminho novo a cada 0,6 s, ou logo que o destino mude (o ponto seguinte da patrulha,
			# o alvo que fugiu). Sem caminho (fora da malha) segue a direito e não volta a perguntar a
			# cada passo: isso custava meio milissegundo por monstro em cada passo da física.
			if _path_t <= 0.0 or (goal.distance_to(_path_goal) > 1.5 and _path_t <= 0.45):
				_path = game.nav.path(global_position, goal)
				_path_goal = goal
				_path_t = 0.6
			while _path.size() > 1 and Vector2(_path[0].x - global_position.x, _path[0].z - global_position.z).length() < 0.7:
				_path.remove_at(0)
			if not _path.is_empty():
				next = _path[0]
		dir = next - global_position
		dir.y = 0.0
		dir = dir.normalized()
	var face: Vector3 = dir
	if state == CHASE and _valid(target):
		face = target.global_position - global_position
		face.y = 0.0
	if face.length() > 0.05:
		rotation.y = lerp_angle(rotation.y, atan2(-face.x, -face.z), minf(dt * 6.0, 1.0))
	velocity.x = dir.x * speed + _push.x
	velocity.z = dir.z * speed + _push.z
	velocity.y = velocity.y - 18.0 * dt if not is_on_floor() else -0.5
	_push = _push.lerp(Vector3.ZERO, minf(dt * 5.0, 1.0))
	move_and_slide()
	# Os passos: metálicos, graves e espaçados nos barões, curtos e agudos nos pequenos (só perto de
	# quem ouve: poupa as vozes dos passos dos robôs).
	_stride += Vector2(velocity.x, velocity.z).length() * dt
	var stride: float = 2.4 if boss else 1.1 * size_k
	if _stride >= stride:
		_stride = 0.0
		_steps += 1
		if game.audio != null and _heard(18.0 if boss else 12.0):
			game.audio.play_step("cs_step_metal_%d" % (_steps % 3), global_position, -6.0 if boss else -15.0, (0.6 if boss else 1.3) * randf_range(0.94, 1.06))

# ---------------------------------------------------------------- os golpes

func _attack(_dt: float) -> void:
	if _attack_t > 0.0 or _windup > 0.0 or _breath > 0.0 or _charge_left > 0.0 or _stun > 0.0:
		return
	var to: Vector3 = target.global_position - global_position
	to.y = 0.0
	if to.length() > float(info.reach):
		return
	match kind:
		"tita":
			_windup = 0.8
			_show_ring(float(info.reach))
			_say("charging", -3.0, 0.8)
		"dragao":
			_windup = 0.55
			_show_cone(float(info.reach))
			_say("charging", -4.0, 1.1)
		"arauto":
			_windup = 0.7
			_charge_dir = to.normalized()
			_show_line(_charge_dir, float(info.reach))
			_say("charging", -4.0, 1.3)
		_:
			_bite()

func _bite() -> void:
	_attack_t = float(info.every)
	var amount: float = float(info.damage) * (1.0 + (size_k - 1.0))
	target.take_damage(amount, global_position + Vector3(0, 0.8, 0), self)
	_say(("cs_punch_%d" if randf() < 0.6 else "cs_metal_%d") % randi_range(0, 2), -5.0)
	if game.fx != null:
		game.fx.hit_sparks(target.global_position + Vector3(0, 1.0, 0), Color(String(info.color)))
	if pieces.has("body"):
		var body: Node3D = pieces.body
		body.scale = Vector3.ONE * 1.12

func _update_strikes(dt: float) -> void:
	if _windup > 0.0:
		_windup -= dt
		if _windup <= 0.0:
			_tele.visible = false
			match kind:
				"tita":
					_slam()
				"dragao":
					_breath = 1.3
					_breath_tick = 0.0
					_say("sun_ray", -1.0, 0.75)
				"arauto":
					_charge_left = 0.65
					_charge_hit.clear()
					_say("boost", -2.0, 0.8)
	if _breath > 0.0:
		_breath -= dt
		_breath_tick -= dt
		if _breath_tick <= 0.0:
			_breath_tick = 0.18
			_breathe()
		if _breath <= 0.0:
			_attack_t = float(info.every)

func _robots_near(center: Vector3, radius: float) -> Array:
	var out: Array = []
	for r in game.robots:
		if _valid(r):
			var rel: Vector3 = r.global_position - center
			if Vector2(rel.x, rel.z).length() <= radius:
				out.append(r)
	return out

## O TITÃ: os punhos no chão — tudo o que está à volta leva e é atirado para longe.
func _slam() -> void:
	_attack_t = float(info.every)
	var at: Vector3 = global_position
	for r in _robots_near(at, float(info.reach)):
		var away: Vector3 = r.global_position - at
		away.y = 0.0
		r.take_damage(float(info.damage), at + Vector3(0, 0.5, 0), self)
		if r.has_method("push"):
			r.push(away.normalized() * 9.0 + Vector3.UP * 4.0)
	if game.fx != null:
		game.fx.explosion(at + Vector3(0, 0.3, 0))
		game.fx.land(at, 1.0)
	if game.gfx != null:
		game.gfx.shake_event(0.6, 0.45, 18.0)
	if game.audio != null:
		game.audio.play_at("k:explosionCrunch_00%d" % randi_range(0, 4), at, 2.0, 0.7)
		game.audio.play_at("blast", at, 0.0, 0.7)

## O DRAGÃO: um sopro de fogo num cone à frente (vários golpes pequenos).
func _breathe() -> void:
	var at: Vector3 = global_position + Vector3(0, 1.4, 0)
	var fwd: Vector3 = forward()
	fwd.y = 0.0
	fwd = fwd.normalized()
	for r in _robots_near(global_position, float(info.reach)):
		var to: Vector3 = r.global_position - global_position
		to.y = 0.0
		if to.length() < 0.5 or fwd.angle_to(to.normalized()) < deg_to_rad(32.0):
			r.take_damage(float(info.damage), at, self)
	if game.fx != null:
		for k in 3:
			var d: float = randf_range(2.0, float(info.reach))
			var side: Vector3 = fwd.cross(Vector3.UP) * randf_range(-0.45, 0.45) * d
			game.fx.hit_sparks(global_position + fwd * d + side + Vector3(0, 0.6, 0), Color("ff8a2a"))

## O ARAUTO: a investida em linha reta (quem estiver no caminho leva uma vez e é atirado).
func _charge(dt: float) -> void:
	_charge_left -= dt
	velocity = _charge_dir * 16.0
	velocity.y = -0.5
	rotation.y = atan2(-_charge_dir.x, -_charge_dir.z)
	move_and_slide()
	for r in _robots_near(global_position, float(info.radius) + 1.0):
		if _charge_hit.has(r):
			continue
		_charge_hit[r] = true
		r.take_damage(float(info.damage), global_position, self)
		if r.has_method("push"):
			r.push(_charge_dir * 10.0 + Vector3.UP * 3.0)
	if _charge_left <= 0.0:
		_attack_t = float(info.every)
		if game.gfx != null:
			game.gfx.shake_event(0.35, 0.3, 16.0)

# ---------------------------------------------------------------- os avisos no chão

func _show_ring(radius: float) -> void:
	var m := CylinderMesh.new()
	m.top_radius = radius
	m.bottom_radius = radius
	m.height = 0.04
	m.radial_segments = 32
	_tele.mesh = m
	_tele.global_transform = Transform3D(Basis.IDENTITY, global_position + Vector3(0, 0.06, 0))
	_tele.visible = true

func _show_cone(length: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := deg_to_rad(32.0)
	var steps := 10
	for k in steps:
		var a0: float = -half + 2.0 * half * k / steps
		var a1: float = -half + 2.0 * half * (k + 1) / steps
		st.add_vertex(Vector3.ZERO)
		st.add_vertex(Vector3(sin(a0), 0, -cos(a0)) * length)
		st.add_vertex(Vector3(sin(a1), 0, -cos(a1)) * length)
	_tele.mesh = st.commit()
	_tele.global_transform = Transform3D(Basis(Vector3.UP, rotation.y), global_position + Vector3(0, 0.06, 0))
	_tele.visible = true

func _show_line(dir: Vector3, length: float) -> void:
	var m := BoxMesh.new()
	m.size = Vector3(float(info.radius) * 2.0, 0.04, length)
	_tele.mesh = m
	_tele.global_transform = Transform3D(Basis(Vector3.UP, atan2(-dir.x, -dir.z)), global_position + dir * length * 0.5 + Vector3(0, 0.06, 0))
	_tele.visible = true

# ---------------------------------------------------------------- a animação, peça a peça

func _animate(dt: float) -> void:
	var t: float = _clock
	var moving: bool = Vector2(velocity.x, velocity.z).length() > 0.3
	var gait: float = sin(t * 10.0) if moving else 0.0
	if pieces.has("body"):
		var body: Node3D = pieces.body
		body.scale = body.scale.lerp(Vector3.ONE, minf(dt * 8.0, 1.0))
	match kind:
		"lata":
			pieces.body.position.y = absf(gait) * 0.06
			pieces.leg_l.rotation.x = gait * 0.6
			pieces.leg_r.rotation.x = -gait * 0.6
			pieces.body.rotation.z = gait * 0.06
		"mola":
			var hop: float = absf(sin(t * 7.0)) * (0.35 if moving else 0.06)
			pieces.body.position.y = 0.55 + hop
			pieces.spring.scale = Vector3(1, 1.0 + hop * 0.9, 1)
		"parafuso":
			pieces.body.rotation.y += dt * (10.0 if moving else 1.5)
			pieces.body.position.y = absf(sin(t * 6.0)) * 0.05
		"pistao":
			pieces.rod.position.y = 0.86 + sin(t * 14.0) * 0.08
			pieces.body.rotation.z = gait * 0.04
		"engrenagem":
			pieces.wheel.rotation.x -= Vector2(velocity.x, velocity.z).length() * dt / 0.68
		"tita":
			var lift: float = 0.0
			if _windup > 0.0:
				lift = -2.4 * (1.0 - _windup / 0.8)
			pieces.arm_l.rotation.x = lift + gait * 0.35
			pieces.arm_r.rotation.x = lift - gait * 0.35
			pieces.leg_l.rotation.x = gait * 0.4
			pieces.leg_r.rotation.x = -gait * 0.4
			pieces.body.position.y = 1.62 + absf(gait) * 0.06
		"dragao":
			var flap: float = 0.25 + 0.3 * sin(t * (6.0 if moving else 2.5))
			pieces.wing_r.rotation.z = flap
			pieces.wing_l.rotation.z = -flap
			pieces.head.rotation.x = (-0.35 if _breath > 0.0 else 0.0) + sin(t * 2.0) * 0.08
			pieces.tail.rotation.y = sin(t * 2.3) * 0.35
		"arauto":
			pieces.body.position.y = absf(sin(t * 8.0)) * 0.05 if moving else 0.0
			pieces.body.rotation.x = -0.12 if _windup > 0.0 or _charge_left > 0.0 else 0.0
