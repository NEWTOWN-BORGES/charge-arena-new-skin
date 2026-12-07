extends "res://scripts/castle_siege/siege_bot.gd"
## Um bot do MATA-MATA (todos contra todos, sem castelos): caça o inimigo mais perto que vê, foge
## quando tem pouca vida e está a perder, e sem ninguém à vista vagueia pelas trilhas do ferro-velho.
## O andar pela navmesh, o virar, a visão, o salto, as abilidades e a loja são os do siege_bot.

## As abilidades deste modo: só as 15 do MATA-MATA (SiegePowers.BRAWL, em brawl_powers.gd).
const OPEN_FIELD = SiegePowers.BRAWL

var _wander := Vector3.INF
var _wander_until := 0.0
var _fleeing := false
# A PROVOCAÇÃO de outro robô: durante uns segundos só o ataca a ele.
var _taunted_by = null
var _taunt_until := 0.0

## Provocado por `by` durante `seconds` (brawl_powers).
func taunt(by, seconds: float) -> void:
	_taunted_by = by
	_taunt_until = _t + seconds

func setup(p_player, p_view, p_route: int, p_wants: Array) -> void:
	super.setup(p_player, p_view, p_route, p_wants.filter(func(id): return OPEN_FIELD.has(String(id))))

func _decide() -> void:
	var foe = _spot_enemy()
	if _taunted_by != null and is_instance_valid(_taunted_by) and bool(_taunted_by.alive) and _t < _taunt_until:
		foe = _taunted_by
	if foe == null:
		# Um bicho a perseguir-me (atacam quem passa perto): defendo-me.
		foe = _chasing_monster()
	if foe != null:
		target = foe
		_lost = 0.0
	elif target != null and is_instance_valid(target) and target.get("kit") == null:
		# Um monstro: fica com ele enquanto estiver vivo e por perto.
		if not bool(target.alive) or target.global_position.distance_to(player.global_position) > 34.0:
			target = null
		else:
			_lost = 0.0
	elif target != null:
		_lost += THINK
		if _lost > 1.4 or not is_instance_valid(target) or not bool(target.alive):
			target = null
	# Sem inimigos à vista: farma os covis (com vida) e, forte, disputa os barões.
	if target == null and view.get("mobs") != null and float(player.health) > float(player.max_health()) * 0.5:
		var strong: bool = float(player.health) > float(player.max_health()) * 0.75
		target = view.mobs.nearest(player.global_position, 34.0 if strong else 24.0, strong)
		_lost = 0.0
	objective = ADVANCE
	state = FIGHT if target != null else ADVANCE
	_fleeing = target != null and float(player.health) < float(player.max_health()) * 0.3 and float(target.health) > float(player.health) * 1.2
	_pick_aim()
	_powers()
	_shop()
	var kit = player.kit
	if kit != null and not (kit.card_offer as Array).is_empty():
		kit.pick_card(String(kit.card_offer[_rng.randi() % (kit.card_offer as Array).size()]))

## O inimigo mais perto que se vê (os que estão escondidos num arbusto não contam).
## Justo para quem joga: um bot só te vê se tu o vês a ele (está no teu ecrã, game.on_screen); entre
## bots, até BOT_SIGHT. Antes viam até 34 m e atiravam de fora do teu ecrã.
const BOT_SIGHT := 18.0

func _spot_enemy():
	var eye: Vector3 = player.eye()
	var best = null
	var best_d: float = SIGHT
	# (os ISCOS também contam: é para isso que servem)
	var list: Array = view.combat.robots
	if view.get("powers") != null and not view.powers.decoys.is_empty():
		list = list + view.powers.decoys
	for r in list:
		if not is_instance_valid(r) or r == player or not bool(r.alive) or int(r.team) == int(player.team) or view.combat.protected(r):
			continue
		if view.hidden_from(player, r):
			continue
		if r == view.player and not bool(view.get("spectator")):
			if view.has_method("on_screen") and not view.on_screen(player.global_position + Vector3(0, 1.0, 0)):
				continue
		elif eye.distance_to(r.global_position) > BOT_SIGHT:
			continue
		var chest: Vector3 = r.global_position + Vector3(0, 1.1, 0)
		var d: float = eye.distance_to(chest) - (6.0 if r == target else 0.0)
		if d < best_d:
			var seen: Dictionary = view.combat.trace(player, eye, (chest - eye).normalized(), eye.distance_to(chest) + 0.5)
			if seen.robot == r:
				best = r
				best_d = d
	return best

func _pick_aim() -> void:
	_aim = null
	_clear = false
	if target != null and is_instance_valid(target):
		var eye: Vector3 = player.eye()
		var chest: Vector3 = target.global_position + Vector3(0, 1.05, 0)
		_aim = chest
		_clear = _lost <= 0.0
		_aim_tol = clampf(atan2(0.45, eye.distance_to(chest)), 0.012, 0.25)

func _goal_point() -> Vector3:
	var feet: Vector3 = player.global_position
	# Com pouca vida (sem luta, ou a fugir): vai ao ponto de vida pronto mais perto.
	if (target == null or _fleeing) and float(player.health) < float(player.max_health()) * 0.45 and view.get("heal_spots") != null:
		var spot = view.heal_spots.nearest_ready(feet, 40.0, player)
		if spot != null:
			return spot
	if target != null and is_instance_valid(target):
		if _fleeing:
			var away: Vector3 = (feet - target.global_position)
			away.y = 0.0
			var half: Vector2 = view.map.HALF - Vector2(4, 4)
			var p: Vector3 = feet + away.normalized() * 12.0
			return Vector3(clampf(p.x, -half.x, half.x), 0.0, clampf(p.z, -half.y, half.y))
		return target.global_position
	if not _wander.is_finite() or feet.distance_to(_wander) < 3.0 or _t > _wander_until:
		var pts: Array = view.trail_points
		if not pts.is_empty():
			_wander = pts[_rng.randi() % pts.size()]
		_wander_until = _t + 12.0
	return _wander if _wander.is_finite() else feet

func _worth(id: String, shot: bool, dist: float) -> bool:
	var hp: float = float(player.health) / maxf(float(player.max_health()), 1.0)
	var powers = view.get("powers")
	match id:
		# As 15 do MATA-MATA.
		"bumerangue":
			return shot and dist <= 12.5
		"radar":
			return target == null and _rng.randf() < 0.12
		"arbusto":
			return _fleeing or (state == FIGHT and hp < 0.45)
		"isco":
			return state == FIGHT and (hp < 0.6 or _rng.randf() < 0.1)
		"marca":
			return shot and dist <= 21.0
		"troca":
			return shot and dist >= 5.0 and dist <= 15.0 and (_fleeing or _rng.randf() < 0.25)
		"drone":
			return target != null and dist <= 19.0
		"barril":
			return shot and dist >= 4.0 and dist <= 10.0 and _rng.randf() < 0.35
		"surpresa":
			return _fleeing or (target == null and _rng.randf() < 0.06)
		"eco":
			return state == FIGHT and shot and dist <= 14.0 and hp > 0.5
		"portal":
			return _fleeing or (target != null and dist > 14.0 and dist < 24.0 and _rng.randf() < 0.3)
		"isca":
			return shot and dist <= 14.0 and powers != null and target != null and powers.monsters_near(target.global_position, 12.0) > 0
		"choque_rio":
			return powers != null and powers.enemies_in_water(player, 26.0) > 0
		"domador":
			return powers != null and powers.tameable(player) != null and (state == FIGHT or _rng.randf() < 0.1)
		"provocar":
			return state == FIGHT and hp > 0.6 and dist <= 9.0
		"rapid", "ghost", "pierce", "ricochet", "magnet", "laser", "sniper":
			return shot
		"walls", "bolha":
			return state == FIGHT and float(player.health) < float(player.max_health()) * 0.6
		"jato", "trampolim", "air":
			return _fleeing or (target != null and dist > 14.0 and dist < 26.0)
		"ariete", "gancho":
			return shot and dist <= 13.0
	return shot and dist <= float(SiegePowers.cast(id).get("range", 30.0))

func _ult_worth(id: String, shot: bool, dist: float) -> bool:
	match id:
		"bloom", "plating", "plunder":
			return false
		"singularity", "sentries", "surge":
			return state == FIGHT
	return shot and dist <= float(SiegePowers.cast(id).get("range", 50.0))

## O bicho vivo mais perto que me está a perseguir (até 20 m), ou nada.
func _chasing_monster():
	var best = null
	var best_d := 20.0
	for m in view.get("monsters") if view.get("monsters") != null else []:
		if not is_instance_valid(m) or not bool(m.alive) or m.get("target") != player:
			continue
		var d: float = m.global_position.distance_to(player.global_position)
		if d < best_d:
			best_d = d
			best = m
	return best
