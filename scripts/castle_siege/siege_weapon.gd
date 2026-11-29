extends Node
## O canhão do robô no Castle Siege: manter o gatilho dispara a eito (4 tiros por segundo), da
## câmara pela mira, com um pouco de desvio a correr e no ar. Cada tiro tira 1 nível a um tijolo
## inimigo (10 de moeda) ou 12 de vida a um robô inimigo; os tijolos da própria equipa travam o
## tiro mas não se partem. O rasto sai do cano, com clarão, recuo e o som do tiro do robô.
##
## As abilidades ligadas mudam o tiro enquanto duram: METRALHA (cadência ×3), SOBRECARGA
## (cadência ×2 e 2 níveis), PERFURANTE (até 3 tijolos em fila), FANTASMA (atravessa o mapa),
## RICOCHETE (ressalta no mapa) e ÍMAN (curva para o tijolo inimigo mais perto da mira).

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Skins = preload("res://scripts/progression/skins.gd")

const MAGNET_CONE := 0.09          # até ~5° da mira
const MIN_INTERVAL := 0.07

var player
var combat
var shots: int = 0
var _wait: float = 0.0
var _sound := ""

func setup(p_player, p_combat) -> void:
	player = p_player
	combat = p_combat
	name = "Arma"
	_sound = "shot_%d_0" % Skins.base_of(int(player.skin))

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
	if bool(player.intent.fire_held) and can_fire() and _wait <= 0.0:
		fire()
		_wait = interval()

## Um tiro, já.
func fire() -> Dictionary:
	shots += 1
	var kit = player.kit
	var spread: float = lerpf(Config.SHOT_SPREAD, Config.SHOT_SPREAD_MOVING, float(player.spread()))
	var dir: Vector3 = player.aim_dir(spread)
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
	var result: Dictionary = combat.shoot(player, dir, 2 if surge else 1, "shot", Config.SHOT_DAMAGE, opts)
	player.recoil(1.0)
	if combat.gfx != null:
		combat.gfx.muzzle_flash(player.muzzle_position(), dir, opts.get("color", Config.team_color(int(player.team)).lerp(Color.WHITE, 0.35)))
	if bool(player.is_local):
		combat.audio.play(_sound, -4.0, randf_range(0.95, 1.05))
	else:
		combat.audio.play_at(_sound, player.muzzle_position(), -6.0, randf_range(0.95, 1.05), 0.06)
	return result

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
