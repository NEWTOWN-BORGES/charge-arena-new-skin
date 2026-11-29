extends Node
## O canhão do robô no Castle Siege: manter o gatilho dispara a eito (4 tiros por segundo), da
## câmara pela mira, com um pouco de desvio a correr e no ar (e muito menos a MIRAR). Cada tiro
## parte um tijolo inimigo (30 de moeda) ou tira 12 de vida a um robô inimigo (na cabeça é
## crítico: ×1,6); os tijolos da própria equipa travam o tiro mas não se partem.
##
## A sensação de tiro segue os shooters da Bungie (Destiny, Halo, Marathon): para quem joga
## neste ecrã, a mira abranda em cima de um inimigo (fricção), acompanha-o um pouco
## (magnetismo), os tiros que passam rente acertam (balas magnéticas) e a mira fica vermelha com
## alvo; cada tiro tem clarão (com luz, fora dos telemóveis fracos), recuo que volta depressa,
## um toque de câmara e vibração; cada acerto avisa (sinal `hit`: marca na mira, número do dano,
## som e vibração). Com o TIRO AUTOMÁTICO, dispara sozinho enquanto a mira estiver num inimigo.
##
## As abilidades ligadas mudam o tiro enquanto duram: METRALHA (cadência ×3), SOBRECARGA
## (cadência ×2 e 2 níveis), PERFURANTE (até 3 tijolos em fila), FANTASMA (atravessa o mapa),
## RICOCHETE (ressalta no mapa) e ÍMAN (curva para o tijolo inimigo mais perto da mira).

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Skins = preload("res://scripts/progression/skins.gd")

signal hit(kind: String, crit: bool, killed: bool)

const MAGNET_CONE := 0.09          # até ~5° da mira
const MIN_INTERVAL := 0.07

var player
var combat
var shots: int = 0
var auto_fire: bool = false        # dispara sozinho com a mira num inimigo (só quem joga)
var target: Dictionary = {}        # o inimigo debaixo da mira (para a fricção, a mira vermelha…)
var _wait: float = 0.0
var _sound := ""
var _light: OmniLight3D
var _light_k := 0.0
var net = null                     # na rede (siege_net.gd): os tiros vão ou vêm pela rede

func setup(p_player, p_combat) -> void:
	player = p_player
	combat = p_combat
	name = "Arma"
	_sound = "shot_%d_0" % Skins.base_of(int(player.skin))

func _ready() -> void:
	# O clarão do cano ilumina à volta (só quem joga, e não nos telemóveis fracos).
	if bool(player.is_local) and combat.view != null and not bool(combat.view.get("weak_device")):
		_light = OmniLight3D.new()
		_light.light_color = Color("ffd9a0")
		_light.omni_range = 5.0
		_light.light_energy = 0.0
		_light.shadow_enabled = false
		_light.visible = false
		add_child(_light)
	# O abate: o som de confirmação e uma vibração forte.
	if bool(player.is_local) and player.kit != null:
		player.kit.killed.connect(func() -> void:
			combat.audio.play("cs_kill", -2.0)
			_buzz(60, 0.9))

func interval() -> float:
	var k: float = 1.0
	if player.kit != null:
		if player.kit.buff("rapid") > 0.0:
			k *= 3.0
		if player.kit.buff("surge") > 0.0:
			k *= 2.0
	return maxf(Config.SHOT_INTERVAL / k, MIN_INTERVAL)

func can_fire() -> bool:
	return bool(player.alive) and not player.assembling() and not bool(player.mantling) and not bool(player.rolling) and float(player.stunned) <= 0.0

func _physics_process(dt: float) -> void:
	_wait = maxf(_wait - dt, 0.0)
	if bool(player.is_local):
		_update_target()
		_magnetism(dt)
	var auto: bool = auto_fire and not target.is_empty() and bool(target.bullet)
	if (bool(player.intent.fire_held) or auto) and can_fire() and _wait <= 0.0:
		fire()
		_wait = interval()

func _process(dt: float) -> void:
	if _light != null:
		_light_k = move_toward(_light_k, 0.0, dt * 18.0)
		_light.light_energy = 2.6 * _light_k
		_light.visible = _light_k > 0.01

## A mira está num inimigo? (a mira fica vermelha)
func has_target() -> bool:
	return not target.is_empty()

## Quanto a mira abranda agora (1 = nada; em cima do alvo, menos).
func friction() -> float:
	if target.is_empty():
		return 1.0
	return lerpf(Config.ASSIST_FRICTION, 1.0, clampf(float(target.k), 0.0, 1.0))

## O inimigo mais perto do centro da mira, à vista e ao alcance, dentro do cone da fricção.
func _update_target() -> void:
	target = {}
	if not bool(player.alive):
		return
	var eye: Vector3 = player.eye()
	var aim: Vector3 = player.aim_dir(0.0)
	var best: float = 1e9
	for r in combat.enemy_robots(int(player.team)):
		if combat.protected(r):
			continue
		var chest: Vector3 = r.global_position + Vector3(0, 1.05, 0)
		var to: Vector3 = chest - eye
		var d: float = to.length()
		if d > Config.ASSIST_RANGE or d < 0.6:
			continue
		var ang: float = aim.angle_to(to)
		var cone: float = atan2(Config.ASSIST_FRICTION_R, d) + 0.01
		if bool(player.intent.fire_held):
			cone = maxf(cone, Config.ASSIST_FIRE_CONE)   # a disparar, procura mais longe do centro
		if ang > cone or ang / cone >= best:
			continue
		var seen: Dictionary = combat.trace(player, eye, to / d, d + 0.5)
		if seen.robot != r:
			continue
		best = ang / cone
		var head: Vector3 = r.global_position + Vector3(0, 0.95 if bool(r.get("crouching")) else 1.55, 0)
		target = {"robot": r, "chest": chest, "head": head, "distance": d, "k": best,
			"bullet": ang <= atan2(Config.ASSIST_BULLET_R, d) + 0.006}

## O magnetismo: com o alvo debaixo da mira e a jogar (a disparar, a andar ou em tiro
## automático), a vista acompanha-o um pouco.
func _magnetism(dt: float) -> void:
	if target.is_empty() or not bool(player.alive):
		return
	var busy: bool = bool(player.intent.fire_held) or player.intent.move.length() > 0.2 or auto_fire
	if not busy:
		return
	var to: Vector3 = (target.chest as Vector3) - player.eye()
	var want_yaw: float = atan2(-to.x, -to.z)
	var want_pitch: float = atan2(to.y, Vector2(to.x, to.z).length())
	# A disparar, a mira vai sozinha para o inimigo (depressa); senão, só o acompanha um pouco.
	var firing: bool = bool(player.intent.fire_held)
	var rate: float = (Config.ASSIST_FIRE_SNAP if firing else Config.ASSIST_MAGNET * (1.0 - 0.5 * float(target.k))) * dt
	var gain: float = 14.0 if firing else 5.0
	player.yaw = float(player.yaw) + clampf(wrapf(want_yaw - float(player.yaw), -PI, PI) * gain * dt, -rate, rate)
	player.pitch = float(player.pitch) + clampf((want_pitch - float(player.pitch)) * gain * dt, -rate, rate)

## Um tiro, já.
func fire() -> Dictionary:
	var kit = player.kit
	var spread: float = lerpf(Config.SHOT_SPREAD, Config.SHOT_SPREAD_MOVING, float(player.spread()))
	var dir: Vector3 = player.aim_dir(spread)
	# Balas magnéticas: rente ao alvo, o tiro curva para ele (para a cabeça, se a mira está lá).
	if not target.is_empty() and bool(target.bullet) and is_instance_valid(target.robot) and bool(target.robot.alive):
		var eye: Vector3 = player.eye()
		var aim: Vector3 = player.aim_dir(0.0)
		var head: Vector3 = target.head
		var chest: Vector3 = target.chest
		dir = ((head if aim.angle_to(head - eye) < aim.angle_to(chest - eye) else chest) - eye).normalized()
	if kit != null and kit.buff("magnet") > 0.0:
		dir = _magnet(dir)
	var surge: bool = kit != null and kit.buff("surge") > 0.0
	var opts := {
		"ghost": kit != null and kit.buff("ghost") > 0.0,
		"ricochet": 3 if kit != null and kit.buff("ricochet") > 0.0 else 0,
		"pierce": 3 if kit != null and kit.buff("pierce") > 0.0 else 1,
		"width": 0.05 if surge else 0.035,
	}
	if surge:
		opts["color"] = Color("ffb703")   # como no jogo: a sobrecarga sai em ouro
	elif opts.ghost:
		opts["color"] = Color("c8a8ff")
	var levels: int = 2 if surge else 1
	var from: Vector3 = player.eye()
	var muzzle_at: Vector3 = player.muzzle_position()
	var result: Dictionary = discharge(dir, levels, opts)
	if net != null:
		net.on_fire(player, from, muzzle_at, dir, levels, opts, result)
	return result

## O tiro em si, com o som, o clarão, o recuo e o aviso do acerto: de quem joga aqui, de um bot
## ou (no anfitrião) um tiro do P2 que chegou pela rede.
func discharge(dir: Vector3, levels: int, opts: Dictionary) -> Dictionary:
	shots += 1
	var result: Dictionary = combat.shoot(player, dir, levels, "shot", Config.SHOT_DAMAGE, opts)
	player.recoil(1.0)
	var muzzle: Vector3 = player.muzzle_position()
	if combat.gfx != null:
		combat.gfx.muzzle_flash(muzzle, dir, opts.get("color", Config.team_color(int(player.team)).lerp(Color.WHITE, 0.35)))
	var vfx = combat.view.get("fx") if combat.view != null else null
	if vfx != null:
		vfx.muzzle(muzzle + dir * 0.12, opts.get("color", Config.team_color(int(player.team))))
	var variant: int = shots % 3
	if bool(player.is_local):
		# O tiro: o som do robô (três variantes) com um murro grave por baixo.
		combat.audio.play(_sound.left(_sound.length() - 1) + str(variant), -4.0, randf_range(0.95, 1.05))
		combat.audio.play("cs_punch_%d" % variant, -7.0, randf_range(0.93, 1.07))
		if _light != null:
			_light.global_position = muzzle + dir * 0.3
			_light_k = 1.0
		if combat.gfx != null:
			combat.gfx.shake_focus = 1.0
			combat.gfx.shake_event(0.05, 0.07, 32.0, -dir)
		_buzz(10, 0.25)
		if result.has("damage"):
			var crit: bool = bool(result.get("crit", false))
			# A bala no metal do robô: tinido + estalido da marca (e o sino, na cabeça).
			combat.audio.play("cs_metal_%d" % (shots % 3), -5.0, randf_range(0.94, 1.08), 0.03)
			combat.audio.play("cs_tick", -11.0, 1.0, 0.03)
			if crit:
				combat.audio.play("cs_crit", -5.0, randf_range(0.98, 1.04), 0.05)
			_buzz(25 if crit else 18, 0.6 if crit else 0.45)
			hit.emit("robot", crit, bool(result.get("killed", false)))
		elif int(result.get("taken", 0)) > 0:
			hit.emit("brick", false, false)
		elif result.get("field") != null or bool(result.get("map", false)):
			combat.audio.play_at("hit_%d" % variant, result.pos, -12.0, randf_range(0.8, 0.95), 0.05)
	else:
		combat.audio.play_at(_sound.left(_sound.length() - 1) + str(variant), muzzle, -6.0, randf_range(0.95, 1.05), 0.06)
	return result

## Vibração (telemóvel).
func _buzz(ms: int, amplitude: float) -> void:
	if OS.has_feature("mobile"):
		Input.vibrate_handheld(ms, amplitude)

## O ÍMAN: o tiro curva para o tijolo inimigo mais perto da mira (até ~5°), se o vir.
func _magnet(dir: Vector3) -> Vector3:
	var eye: Vector3 = player.eye()
	var best := -1
	var best_field = null
	var best_cos: float = cos(MAGNET_CONE)
	for f in combat.enemy_fields(int(player.team)):
		for i in f.count():
			if not f.is_alive(i):
				continue
			var to: Vector3 = f.positions[i] - eye
			var d: float = to.length()
			if d > Config.SHOT_RANGE or d < 0.5:
				continue
			var c: float = to.dot(dir) / d
			if c > best_cos:
				best_cos = c
				best = i
				best_field = f
	if best < 0:
		return dir
	var aim: Vector3 = (best_field.positions[best] - eye).normalized()
	var seen: Dictionary = combat.trace(player, eye, aim, Config.SHOT_RANGE)
	return aim if seen.field == best_field else dir

## Na rede (P2): o tiro de outro robô, como o anfitrião o viu (o rasto, o clarão e o som).
func replay(muzzle: Vector3, end: Vector3, what: String, normal: Vector3, color: Color, width: float) -> void:
	shots += 1
	combat.replay_shot(player, muzzle, end, what, normal, color, width)
	player.recoil(1.0)
	var dir: Vector3 = (end - muzzle).normalized() if end.distance_to(muzzle) > 0.01 else player.forward()
	if combat.gfx != null:
		combat.gfx.muzzle_flash(muzzle, dir, color)
	var vfx = combat.view.get("fx") if combat.view != null else null
	if vfx != null:
		vfx.muzzle(muzzle + dir * 0.12, color)
	combat.audio.play_at(_sound.left(_sound.length() - 1) + str(shots % 3), muzzle, -6.0, randf_range(0.95, 1.05), 0.06)

## Na rede (P2): o anfitrião confirmou o tiro (tijolos partidos; o abate chega com a morte).
func net_confirm(c: Dictionary) -> void:
	if int(c.get("taken", 0)) > 0:
		hit.emit("brick", false, false)
