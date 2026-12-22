extends Node3D
## As abilidades e as ultimates no Castle Siege: o que cada uma faz quando é lançada.
##
## Lançam-se como no League of Legends: Wild Rift — cada uma tem uma forma de mira
## (SiegePowers.CAST): um círculo no chão onde cai (meteoros, mísseis, trovoada, morteiro,
## fragmentação), uma linha azul no chão por onde vai (raio de sol, laser, certeiro, explosão,
## bazuca, tiro gigante), um leque (LEQUE) ou a muralha fantasma; as outras saem logo. O alvo
## (aim_target) é o que a mira mostra no momento em que se larga o botão.
##
## Os efeitos e as animações são os do jogo (SiegeGameFx, o desenho do modo principal): os
## mesmos meteoros, trovões, raio de sol, laser, mísseis, bazuca, sentinelas, singularidade,
## muralha de aço, florescer, solda, reconstrução, couraça e pilhagem; as ultimates têm a mesma
## preparação de 2 segundos (o selo que se fecha sobre o robô). Tudo o que ataca tira níveis aos
## tijolos inimigos e vida aos robôs inimigos; os nossos, nunca.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const GameFeel = preload("res://scripts/settings/game_feel.gd")
const AnchorShot = preload("res://scripts/presentation/anchor_shot.gd")

const ULT_RANGE := 140.0          # os raios das ultimates atravessam o mapa todo
const BUFF_TIME := {"rapid": 3.0, "ghost": 8.0, "magnet": 7.0, "pierce": 6.0, "ricochet": 6.0}
const SURGE_TIME := 8.0
const WALL_TIME := 10.0
const WALL_HEIGHT := 2.4
const SENTRY_TIME := 20.0
const SENTRY_RELOAD := 0.3
const SENTRY_RANGE := 45.0
const SUN_TIME := 1.5             # como no jogo
const LASER_TIME := 4.0
const WINDUP := 2.0               # a preparação da ultimate, como no jogo
const WAVE_REACH := 120.0         # a onda da singularidade vem de tão longe que varre o mapa
const WAVE_TIME := 1.6
const SHUT := 0.6 * 2.0 + WAVE_TIME      # as três ondas já se fecharam: o núcleo larga a dele
const ULT_SOUND := {"sun_ray": "sun_ray", "sun_beam": "sun_ray", "meteors": "meteor", "thunder": "thunder",
	"singularity": "singularity", "sentries": "sentries", "bloom": "bloom", "plunder": "plunder", "surge": "surge",
	"volley": "volley", "plating": "plating", "b_forge": "boost", "b_charge": "unleash"}

## A câmara de quem lança (só a de quem joga): [segundos depois de lançar, afastamento]. Na
## 1ª pessoa os efeitos grandes tapam o ecrã; assim vê-se o que se faz. Afastamento 0 = 3ª
## pessoa ao ombro, 1 = afastada e alta ("4ª pessoa"). O TIRO CERTEIRO fica na 1ª pessoa.
const CAST_VIEW := {
	"blast": [1.3, 0.0], "air": [1.0, 0.0], "laser": [LASER_TIME + 0.4, 0.0], "walls": [1.8, 0.4],
	"rebuild": [2.0, 0.6], "weld": [1.8, 0.6], "cluster": [2.0, 0.45], "mortar": [2.3, 0.6],
	"magnet": [0.9, 0.0], "rapid": [0.7, 0.0], "ghost": [0.7, 0.0], "pierce": [0.7, 0.0], "ricochet": [0.7, 0.0],
}
const ULT_VIEW := {
	"sun_ray": [SUN_TIME + 0.9, 1.0], "sun_beam": [SUN_TIME + 0.9, 1.0], "meteors": [2.8, 1.0], "thunder": [2.6, 1.0],
	"singularity": [SHUT + 0.7, 1.0], "sentries": [2.0, 0.7], "bloom": [2.4, 1.0], "plunder": [4.6, 1.0],
	"surge": [1.2, 0.35], "volley": [2.6, 1.0], "plating": [1.5, 0.45], "b_forge": [2.2, 0.85], "b_charge": [2.4, 0.85],
}

signal notice(caster, text: String)
signal cast_done(caster, id: String, target: Dictionary)   # na rede, o anfitrião manda-a ao P2
signal ult_begun(caster, id: String, target: Dictionary)
signal sentry_health(id: int, hp: float)

var view
var combat
var gfx
var audio
var windup: float = WINDUP        # os testes encurtam-na
var sentries: Array = []          # metralhadoras em campo
var _sentry_serial := 0
var _sentry_pending: Dictionary = {}
var pads: Array = []              # trampolins no chão
var walls: Array = []             # muralhas levantadas
var _jobs: Array = []
var _rng := RandomNumberGenerator.new()
var _anchors := {}                # GANCHO: a âncora que se está a formar para a PILHAGEM, por robô

## Sem castelos por perto (a SOBRECARGA, o MATA-MATA): as abilidades usam as suas versões de campo aberto.
func _open_field() -> bool:
	return view != null and (view.get("overload") != null or view.get("no_castles") == true)

func setup(p_view, p_combat) -> void:
	view = p_view
	combat = p_combat
	gfx = p_combat.gfx
	audio = p_combat.audio
	name = "Poderes"
	_rng.randomize()

# ---------------------------------------------------------------- a mira

## Para onde vai `id` se for lançada agora: o que a mira mostra no chão. {shape, origin (pés),
## dir (no chão), aim (a mira, em 3D), point (o centro do círculo, ou onde a linha acaba),
## range, radius, width, angle}.
func aim_target(c, id: String) -> Dictionary:
	var cast: Dictionary = SiegePowers.cast(id)
	var shape: String = String(cast.get("shape", "self"))
	var feet: Vector3 = c.global_position
	var flat: Vector3 = c.forward()
	var aim: Vector3 = c.aim_dir(0.0)
	var t := {"id": id, "shape": shape, "origin": feet, "dir": flat, "aim": aim, "point": feet,
		"range": float(cast.get("range", 0.0)), "radius": float(cast.get("radius", 0.0)),
		"width": float(cast.get("width", 0.0)), "angle": float(cast.get("angle", 0.0))}
	match shape:
		"circle":
			# Onde a mira aponta, no chão, até ao alcance.
			var r: Dictionary = combat.trace(c, c.eye(), aim, float(t.range) * 1.6)
			var off := Vector3(r.pos.x - feet.x, 0.0, r.pos.z - feet.z)
			if off.length() > float(t.range):
				off = off.normalized() * float(t.range)
			var spot: Vector3 = feet + off
			var g: float = combat.ground(Vector3(spot.x, 30.0, spot.z), 60.0)
			spot.y = g if g > -999.0 else 0.0
			t.point = spot
		"line", "cone":
			var r: Dictionary = combat.trace(c, c.eye(), aim, float(t.range))
			t.point = r.pos
			if id == "gancho":
				# A mira do gancho acaba no inimigo que ele vai apanhar (vê-se antes de largar).
				var foe = r.get("robot")
				if foe == null or not is_instance_valid(foe) or int(foe.team) == int(c.team) or not bool(foe.alive):
					foe = hook_grab(c, aim)
				if foe != null:
					t.point = foe.global_position + Vector3(0, 1.0, 0)
		"wall":
			var axis := Vector3(signf(flat.x), 0, 0) if absf(flat.x) >= absf(flat.z) else Vector3(0, 0, signf(flat.z))
			t.dir = axis
			var spot: Vector3 = feet + axis * float(t.range)
			var g: float = combat.ground(spot + Vector3.UP * 2.5, 6.0)
			spot.y = g if g > -999.0 else feet.y
			t.point = spot
	return t

# ---------------------------------------------------------------- abilidades

## Lança a abilidade `id` no alvo `t` (vazio = para onde a mira aponta agora). false se não
## fez nada (e então não gasta a espera).
func cast(c, id: String, t: Dictionary = {}) -> bool:
	if not SiegePowers.ABILITIES.has(id) or not SiegePowers.is_ready(id):
		return false
	if t.is_empty():
		t = aim_target(c, id)
	var ok := true
	match id:
		"blast":
			_blast(c, t)
		"air":
			_fan(c, t)
		"rapid", "ghost", "pierce", "ricochet":
			c.kit.set_buff(id, float(BUFF_TIME[id]))
		"magnet":
			c.kit.set_buff(id, float(BUFF_TIME[id]))
			gfx.as_caster(c)
			gfx.at_height(c.global_position.y, func() -> void: gfx.magnet_flash(_flat(c.global_position)))
		"laser":
			_laser(c)
		"rebuild":
			ok = _rebuild(c, 7, false)
		"walls":
			_walls(c, t)
		"weld":
			ok = _weld(c)
		"sniper":
			_sniper(c, t)
		"cluster":
			_cluster(c, t)
		"mortar":
			_mortar(c, t)
		"gancho":
			ok = _hook(c, t)
		"jato":
			_jet(c)
		"ariete":
			_ram(c, t)
		"bolha":
			_bubble(c)
		"trampolim":
			_pad(c, t)
		_:
			# As do MATA-MATA (SiegePowers.BRAWL) vivem no brawl_powers.gd da partida, com os seus
			# próprios efeitos e sons.
			var powers = view.get("powers") if view != null else null
			if powers != null and SiegePowers.BRAWL.has(id):
				ok = powers.cast(c, id, t)
				if ok:
					gfx.shake_level(GameFeel.Level.POWER)
					cast_done.emit(c, id, t)
				return ok
			ok = false
	if ok:
		var team: int = gfx.as_caster(c)
		gfx.at_height(c.global_position.y, func() -> void: gfx.power_flash(_flat(c.global_position), id, gfx.casters[team]))
		gfx.shake_level(GameFeel.Level.POWER)
		_sound(c, "ability_" + id)
		_show(c, CAST_VIEW.get(id, []), 0.0)
		cast_done.emit(c, id, t)
	return ok

## A câmara de quem lança sai para se ver o efeito (ver CAST_VIEW e ULT_VIEW).
func _show(c, view_spec: Array, extra: float) -> void:
	if view_spec.size() == 2 and c.has_method("show_cast"):
		c.show_cast(float(view_spec[0]) + extra, float(view_spec[1]))

## EXPLOSÃO: um tiro carregado voa pela linha e rebenta onde bater (a explosão do jogo).
func _blast(c, t: Dictionary) -> void:
	var color: Color = SiegePowers.color("blast")
	var from: Vector3 = c.muzzle_position()
	var r: Dictionary = combat.trace(c, c.eye(), t.aim, float(t.range))
	var at: Vector3 = r.pos - (t.aim as Vector3) * 0.15
	var seconds: float = maxf(from.distance_to(at) / 42.0, 0.06)
	gfx.siege_shell(from, at, seconds, color, 0.7)
	gfx.muzzle_flash(from, t.aim, color)
	c.recoil(2.0)
	_later(seconds, func() -> void: combat.explode(c, at, 2.0, 2, "power", 35.0, color))

## LEQUE: cinco tiros de uma vez, em leque.
func _fan(c, t: Dictionary) -> void:
	var color: Color = SiegePowers.color("air")
	var base: Vector3 = t.aim
	var half: float = deg_to_rad(float(t.angle) * 0.5)
	for k in 5:
		var dir: Vector3 = base.rotated(Vector3.UP, lerpf(-half, half, k / 4.0))
		dir = (dir + Vector3.UP * _rng.randf_range(-0.012, 0.012)).normalized()
		combat.shoot(c, dir, 1, "power", 10.0, {"color": color, "width": 0.05, "life": 0.16, "range": float(t.range)})
	gfx.muzzle_flash(c.muzzle_position(), base, color)
	c.recoil(2.0)

## CERTEIRO: um tiro sem desvio que parte o tijolo inteiro (ou atordoa um robô).
func _sniper(c, t: Dictionary) -> void:
	var color: Color = SiegePowers.color("sniper")
	var r: Dictionary = combat.shoot(c, t.aim, 3, "power", 45.0, {"color": color, "width": 0.07, "life": 0.4, "stun": 1.0, "range": float(t.range)})
	gfx.as_caster(c)
	gfx.at_height(r.pos.y, func() -> void: gfx.sniper_hit(_flat(r.pos), Vector2(t.aim.x, t.aim.z).normalized()))
	c.recoil(2.5)

## LASER: o raio do jogo, pela mira, durante 4 segundos; dobra numa parede do mapa e corta.
func _laser(c) -> void:
	var job := {"t": 0.0, "end": LASER_TIME, "tick": 0.0, "sound": 0.0}
	job["step"] = func(j: Dictionary, dt: float) -> void:
		if not bool(c.alive):
			j.t = j.end
			return
		var path: Array = _laser_path(c)
		var points: Array = [path[0].from]
		for seg in path:
			points.append(seg.to)
		gfx.set_laser(points, c)
		j.tick -= dt
		if j.tick <= 0.0:
			j.tick += 0.1
			var team: int = gfx.as_caster(c)
			gfx.at_height(c.global_position.y, func() -> void: gfx.laser_beam(_flat(c.global_position), Vector2(c.forward().x, c.forward().z), team))
			for seg in path:
				if _laser_bite(c, seg.r):
					break
		j.sound -= dt
		if j.sound <= 0.0:
			j.sound = 0.2
			audio.play("laser_tick", -10.0, randf_range(0.95, 1.05))
	job["done"] = func() -> void: gfx.set_laser([], c)
	_jobs.append(job)
	c.recoil(1.0)

## O caminho do laser: do cano até à primeira coisa e, se for uma parede do mapa, mais um troço.
func _laser_path(c) -> Array:
	var eye: Vector3 = c.eye()
	var dir: Vector3 = c.aim_dir(0.0)
	var r1: Dictionary = combat.trace(c, eye, dir, 60.0)
	var out: Array = [{"from": c.muzzle_position(), "to": r1.pos, "r": r1}]
	if r1.map:
		var d2: Vector3 = dir.bounce(r1.normal).normalized()
		var r2: Dictionary = combat.trace(c, r1.pos + r1.normal * 0.03, d2, maxf(60.0 - float(r1.distance), 1.0))
		out.append({"from": r1.pos, "to": r2.pos, "r": r2})
	return out

## Uma dentada do laser: 1 nível aos dois primeiros tijolos inimigos, ou 4 de dano a um robô.
func _laser_bite(c, r: Dictionary) -> bool:
	if r.get("sentry") != null:
		hit_sentry(r.sentry, c, 4.0)
		return true
	if r.field != null and r.brick >= 0:
		if int(r.field.team) != int(c.team):
			for i in combat.in_line(r.field, r.brick, r.pos, r.dir, 2):
				combat.strike_brick(c, r.field, i, 1, "power")
		return true
	if r.robot != null:
		combat.strike_robot(c, r.robot, 4.0, c.eye())
		return true
	return r.wall

## RECONSTRUÇÃO (e o FLORESCER): tijolos partidos do teu castelo voltam, os do portão primeiro,
## cada um no anel de luz do jogo.
func _rebuild(c, count: int, quiet: bool) -> bool:
	var field = combat.castle(int(c.team))
	var broken: Array = []
	for i in field.count():
		if not field.is_alive(i) and not _occupied(field.positions[i]):
			broken.append(i)
	if broken.is_empty():
		if not quiet:
			notice.emit(c, "O teu castelo não tem tijolos partidos")
		return false
	var gate: Vector3 = field.gate
	broken.sort_custom(func(a, b): return field.positions[a].distance_squared_to(gate) < field.positions[b].distance_squared_to(gate))
	var pick: Array = broken.slice(0, count)
	for k in pick.size():
		var i: int = pick[k]
		_later(0.08 * k, func() -> void:
			if field.rebuild(i):
				gfx.siege_rebuild([field.positions[i]]))
	return true

## Há um robô onde o tijolo ia voltar? (não se fica preso dentro de um tijolo)
func _occupied(pos: Vector3) -> bool:
	for r in combat.robots:
		if is_instance_valid(r) and bool(r.alive):
			var rel: Vector3 = pos - r.global_position
			if Vector2(rel.x, rel.z).length() < 0.95 and rel.y > -0.6 and rel.y < 2.3:
				return true
	return false

## MURALHA: a muralha de aço do jogo sobe da terra à tua frente e tapa durante 10 segundos.
func _walls(c, t: Dictionary) -> void:
	var axis: Vector3 = t.dir
	var across := Vector3(-axis.z, 0, axis.x)
	var center: Vector3 = t.point
	var half: float = float(t.width) * 0.5
	var flat_center := Vector3(center.x, 0.0, center.z)
	var node: Node3D = gfx.siege_walls(flat_center - across * half, flat_center + across * half, WALL_HEIGHT, int(c.team))
	node.position.y = center.y
	node.scale = Vector3(1, 0.04, 1)
	var body := StaticBody3D.new()
	body.name = "MuralhaColisao"
	body.set_meta("is_siege_wall", true)
	body.set_meta("team", int(c.team))
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(float(t.width), WALL_HEIGHT, 0.5)
	shape.shape = box
	body.add_child(shape)
	add_child(body)
	body.global_transform = Transform3D(Basis(across, Vector3.UP, axis), center + Vector3.UP * WALL_HEIGHT * 0.5)
	walls.append({"node": node, "body": body, "left": WALL_TIME, "total": WALL_TIME, "center": center})
	gfx.dust(center, Color("8a8580"), 8, 1.0, 1.6, 0.8)

## SOLDA: mais uma vida a cada tijolo tocado do teu castelo (o maçarico do jogo em cada um).
func _weld(c) -> bool:
	var field = combat.castle(int(c.team))
	var healed: Array = []
	for i in field.count():
		if field.is_alive(i) and field.lives[i] < Config.BRICK_LIVES and field.heal(i, 1) > 0:
			healed.append(field.positions[i])
	if healed.is_empty():
		# Com tijolos de uma vida não há tijolos tocados: a solda levanta os partidos.
		if _rebuild(c, 6, true):
			return true
		notice.emit(c, "O teu castelo não tem tijolos partidos")
		return false
	gfx.siege_weld(_sample(healed, 24))
	return true

## FRAGMENTAÇÃO: uma granada em arco que rebenta no círculo e lança seis estilhaços à volta.
func _cluster(c, t: Dictionary) -> void:
	var color: Color = SiegePowers.color("cluster")
	var from: Vector3 = c.muzzle_position()
	var target: Vector3 = (t.point as Vector3) + Vector3(0, 0.3, 0)
	var flight := 0.9
	gfx.siege_shell(from, target, flight, color, 0.6, true)
	gfx.muzzle_flash(from, t.aim, color)
	c.recoil(1.5)
	_later(flight, func() -> void: _cluster_burst(c, target, float(t.radius), color))

func _cluster_burst(c, target: Vector3, radius: float, color: Color) -> void:
	gfx.at_height(target.y, func() -> void: gfx.cluster_flash(_flat(target)))
	combat.rain(c, target, 1.4, 2, 1, "power", 20.0)
	audio.play_at("blast", target, -4.0)
	for k in 6:
		var a: float = k * TAU / 6.0 + _rng.randf_range(-0.2, 0.2)
		var spot: Vector3 = target + Vector3(cos(a), 0, sin(a)) * (radius * 0.8)
		gfx.siege_shell(target, spot, 0.25, color, 0.3)
		_later(0.25, func() -> void:
			combat.rain(c, spot, 0.9, 1, 1, "power", 12.0)
			gfx.fx.hit(spot, color, 0.7))

## MORTEIRO: a bomba do jogo, em arco por cima de tudo, cai no círculo (2 níveis na zona).
func _mortar(c, t: Dictionary) -> void:
	var from: Vector3 = c.muzzle_position()
	var target: Vector3 = t.point
	var radius: float = float(t.radius)
	var flight := 1.1
	gfx.as_caster(c)
	gfx.at_height(c.global_position.y, func() -> void: gfx.mortar_shell(_flat(from), _flat(target), flight))
	c.recoil(2.0)
	_later(flight, func() -> void:
		gfx.at_height(target.y, func() -> void: gfx.mortar_impact(_flat(target), radius))
		combat.rain(c, target, radius, 2, 2, "power", 30.0)
		audio.play_at("blast", target))

# ---------------------------------------------------------------- ultimates

## Começa a ultimate: a preparação do jogo (o selo que se fecha sobre o robô, 2 segundos) e
## depois sai no alvo escolhido. false se não houver o que lançar.
func begin_ultimate(c, id: String, t: Dictionary = {}) -> bool:
	if not SiegePowers.ULTIMATES.has(id):
		return false
	if t.is_empty():
		t = aim_target(c, id)
	var ov = view.get("overload")
	if id == "sentries" and not t.has("sentry_id") and (ov == null or not ov.remote):
		t["sentry_id"] = _sentry_serial
		_sentry_serial += 3
	if ov != null and not ov.remote:
		if id == "sentries":
			var spot: Vector3 = c.global_position + (ov.at - c.global_position).limit_length(12.0)
			t["sentry_zone"] = view.nav.closest(spot) if view.nav != null else spot
		elif id == "plunder":
			var carrier = ov.carrier
			t["plunder_target"] = combat.robots.find(carrier) if _can_plunder_carrier(c, carrier) else -1
	gfx.as_caster(c)
	gfx.start_windup(c, id, windup)
	_sound(c, "charging")
	ult_begun.emit(c, id, t)
	if id == "plunder":
		# O GANCHO: o braço-canhão faz-se âncora no fim da preparação, pronta a sair.
		var form: float = minf(0.9, windup)
		_later(maxf(windup - form, 0.0), func() -> void:
			if is_instance_valid(c) and bool(c.alive) and AnchorShot.supports(c.robot) and not _anchors.has(c):
				var shot = AnchorShot.new()
				shot.start(self, c.robot, form)
				_anchors[c] = shot)
	# A preparação (o selo a fechar-se sobre o robô) e a ultimate veem-se de fora.
	_show(c, ULT_VIEW.get(id, [2.0, 1.0]), windup)
	_later(windup, func() -> void:
		gfx.stop_windup(c)
		if is_instance_valid(c) and bool(c.alive):
			cast_ultimate(c, id, t))
	return true

## A ultimate `id`, já: no alvo `t` (vazio = para onde a mira aponta agora).
func cast_ultimate(c, id: String, t: Dictionary = {}) -> bool:
	if t.is_empty():
		t = aim_target(c, id)
	match id:
		"sun_ray", "sun_beam":
			_sun(c, id, t)
		"meteors":
			_meteors(c, t)
		"thunder":
			_thunder(c, t)
		"singularity":
			_singularity(c)
		"sentries":
			_sentries(c, t)
		"bloom":
			_bloom(c)
		"plunder":
			_plunder(c, t)
		"surge":
			c.kit.set_buff("surge", SURGE_TIME)
			if view.get("map_id") in ["tatico", "nexus"]:
				for ally in combat.robots:
					if ally.alive and ally.team == c.team and ally.global_position.distance_to(c.global_position) <= 10.0:
						ally.kit.set_buff("surge_team_speed", SURGE_TIME)
			gfx.as_caster(c)
			gfx.at_height(c.global_position.y, func() -> void: gfx.surge_flash(_flat(c.global_position)))
		"volley":
			_volley(c, t)
		"plating":
			_plating(c)
		"b_forge":
			_bazooka(c, t)
		"b_charge":
			_giant(c, t)
		_:
			return false
	var team: int = gfx.as_caster(c)
	gfx.at_height(c.global_position.y, func() -> void: gfx.ultimate_accent(_flat(c.global_position), id, gfx.casters[team]))
	gfx.shake_level(GameFeel.Level.ULTIMATE)
	_sound(c, "unleash")
	_sound(c, String(ULT_SOUND.get(id, "unleash")))
	return true

## COROA SOLAR / RAIO DE ELITE: o raio de sol do jogo pela linha, de ponta a ponta do mapa.
func _sun(c, id: String, t: Dictionary) -> void:
	var from: Vector3 = c.muzzle_position()
	var dir: Vector3 = t.aim
	var reach: float = combat.map_distance(c.eye(), dir, 55.0) if view.get("map_id") in ["tatico", "nexus"] else ULT_RANGE
	if view.tactical_cover != null:
		var ray: Dictionary = combat.trace(c, c.eye(), dir, 55.0)
		if ray.hit and ray.get("collider") == view.tactical_cover.body:
			view.tactical_cover.destroy_near(ray.pos, 0.5)
	var half: float = float(t.width) * 0.5
	var thin: bool = id == "sun_beam"
	gfx.as_caster(c)
	gfx.start_sun(from, dir, reach, SUN_TIME, thin)
	gfx.at_height(c.global_position.y, func() -> void: gfx.sun_ray(_flat(from), Vector2(dir.x, dir.z).normalized(), half))
	# O raio desenha-se a sair do cano; o dano vai pela linha da mira (dos olhos), como as outras.
	var eye: Vector3 = c.eye()
	combat.sweep(c, eye, dir, reach, half, 2 if thin else 1, "ultimate", 30.0)
	_later(SUN_TIME * 0.5, func() -> void: combat.sweep(c, eye, dir, reach, half, 1, "ultimate", 30.0))
	c.recoil(4.0)

## CHUVA DE METEOROS: catorze meteoros do jogo sobre o círculo.
func _meteors(c, t: Dictionary) -> void:
	var zone: Vector3 = t.point
	var radius: float = float(t.radius)
	if gfx.Robots.use_new("orbita_novo"):          # a ÓRBITA nova abre o mapa do céu por cima da zona
		gfx.StarChart.open(gfx, zone + Vector3.UP * 0.3, radius, 0.11 * 14 + 0.3)
		gfx.whirl_ring(c.robot)
	for k in 14:
		var spot: Vector3 = zone + _in_circle(radius)
		var warm: bool = k % 2 == 0
		_later(0.11 * k, func() -> void:
			gfx.at_height(spot.y, func() -> void: gfx.meteor_fall(_flat(spot), 0.9, warm))
			if warm:
				audio.play_at("meteor", spot, -2.0, _rng.randf_range(0.92, 1.08), 0.1)
			_later(0.34, func() -> void: combat.rain(c, spot, 1.3, 1, 1, "ultimate", 25.0)))

## TROVOADA: doze raios do jogo a cair no círculo (de preferência em cima dos tijolos).
func _thunder(c, t: Dictionary) -> void:
	var zone: Vector3 = t.point
	var radius: float = float(t.radius)
	if view.get("map_id") == "nexus":
		for s in sentries:
			if s.team != c.team and is_instance_valid(s.body) and s.body.global_position.distance_to(zone) <= radius:
				hit_sentry(s.body, c, float(s.hp))
	for k in 12:
		_later(0.25 * k, func() -> void: _thunder_strike(c, zone, radius))

func _thunder_strike(c, zone: Vector3, radius: float) -> void:
	var enemy = combat.enemy_castle(int(c.team))
	var spot: Vector3 = zone + _in_circle(radius)
	if _open_field():
		for foe in combat.enemy_robots(int(c.team)):
			if not combat.protected(foe) and zone.distance_to(foe.global_position) <= radius:
				spot = foe.global_position
				break
	else:
		var tops: PackedInt32Array = combat.top_bricks(enemy, zone, radius, 1)
		if not tops.is_empty() and _rng.randf() < 0.75:
			var p: Vector3 = enemy.positions[tops[_rng.randi_range(0, tops.size() - 1)]]
			spot = Vector3(p.x, zone.y, p.z)
	gfx.at_height(spot.y, func() -> void: gfx.thunder_bolt(_flat(spot), 0.9))
	if is_instance_valid(c):
		gfx.Floater.beat(c.robot)
	audio.play_at("thunder", spot, -3.0, _rng.randf_range(0.9, 1.1), 0.12)
	_later(0.16, func() -> void: combat.rain(c, spot, 1.1, 2, 2, "ultimate", 30.0))

## SINGULARIDADE: o vórtice do jogo abre-se sobre quem a lançou e três ondas de choque, vindas de
## tão longe que varrem o mapa todo, fecham-se sobre ele: os robôs inimigos que apanham são
## arrastados e ficam atordoados. No fim, o núcleo larga uma só onda enorme, que rebenta na fachada
## do castelo inimigo quando lá chega.
func _singularity(c) -> void:
	var at: Vector3 = c.global_position
	gfx.as_caster(c)
	gfx.at_height(at.y, func() -> void: gfx.singularity_open(_flat(at)))
	gfx.start_vortex(at, SHUT)
	gfx.hold_void(c.robot, SHUT)
	for k in 3:
		_later(0.6 * k, func() -> void: _wave(c, at, k))
	var enemy = combat.enemy_castle(int(c.team)) if view.get("overload") == null else null
	var way: float = 0.0
	if enemy != null:
		var front: Vector3 = enemy.front_point()
		way = Vector2(front.x - at.x, front.z - at.z).length()
	var speed: float = maxf(45.0, way / 0.7)
	_later(SHUT, func() -> void:
		gfx.siege_shock(c, at, 18.0 if _open_field() else way + 24.0, speed)
		audio.play("void_burst", -2.0))
	if enemy != null:
		_later(SHUT + way / speed, func() -> void: _facade_burst(c))

func _wave(c, at: Vector3, k: int) -> void:
	var reach: float = 18.0 if _open_field() else WAVE_REACH
	gfx.siege_wave(at, k, WAVE_TIME, reach)
	audio.play("void_wave", -4.0 if k == 2 else -8.0)
	# A frente passa a cada distância d em WAVE_TIME·(1 − d/alcance).
	for r in combat.enemy_robots(int(c.team)):
		var d: float = Vector2(r.global_position.x - at.x, r.global_position.z - at.z).length()
		if d < reach:
			_later(WAVE_TIME * (1.0 - d / reach), func() -> void:
				if is_instance_valid(r) and (view.get("overload") == null or at.distance_to(r.global_position) <= reach):
					_wave_hit(c, r, at))

func _wave_hit(c, r, at: Vector3) -> void:
	if not is_instance_valid(r) or not bool(r.alive) or combat.protected(r):
		return
	combat.strike_robot(c, r, 20.0, at)
	var pull: Vector3 = at - r.global_position
	pull.y = 0.0
	if r.has_method("push"):
		r.push(pull.normalized() * 9.0 + Vector3.UP * 3.0)
	if r.has_method("stun"):
		r.stun(0.6 if _open_field() else 2.0)

## A onda de choque rebenta contra a fachada do castelo inimigo: 1 nível a cada tijolo da frente.
func _facade_burst(c) -> void:
	var enemy = combat.enemy_castle(int(c.team))
	var before: int = int(c.kit.earned)
	for i in enemy.count():
		if enemy.is_alive(i) and enemy.depth(i) >= 0.8:
			combat.strike_brick(c, enemy, i, 1, "ultimate", false)
	var front: Vector3 = enemy.front_point()
	combat.show_coins(c, front + Vector3(0, 3.0, 0), int(c.kit.earned) - before)
	var color: Color = gfx.Rules.power_color("singularity")
	var across := Vector3(-enemy.front.z, 0, enemy.front.x)
	for z in [-8.0, -4.0, 0.0, 4.0, 8.0]:
		gfx.siege_explosion(front + across * z + Vector3(0, 1.5, 0), 2.5, color)
	gfx.at_height(front.y, func() -> void: gfx.singularity_swallow(_flat(front)))
	gfx.shake(0.6)
	audio.play_at("void_burst", front, 2.0)

## SENTINELAS: três sentinelas do jogo aparecem numa zona do lado inimigo escolhida pelo jogo e
## disparam sozinhas durante 20 segundos.
func _sentries(c, t: Dictionary) -> void:
	var base: int = int(t.get("sentry_id", _sentry_serial))
	if not t.has("sentry_id"):
		_sentry_serial += 3
	var zone: Vector3 = t.sentry_zone if t.has("sentry_zone") else sentry_zone(c)
	var enemy_castle = combat.enemy_castle(int(c.team))
	# (sem castelos — o MATA-MATA —, a frente é para quem as lança)
	var out: Vector3 = enemy_castle.front if enemy_castle != null else -Vector3(c.forward().x, 0.0, c.forward().z).normalized()
	var across := Vector3(-out.z, 0.0, out.x)
	var spots: Array = [zone + across * 2.6, zone + out * 1.4, zone - across * 2.6]
	for k in 3:
		var spot: Vector3 = spots[k]
		var g: float = combat.ground(spot + Vector3.UP * 12.0, 20.0)
		if g > -999.0:
			spot.y = g
		var id: int = base + k
		_later(0.15 * k, func() -> void: _place_sentry(c, spot, id))

## A zona: num dos três caminhos, a 14–26 m da frente do castelo inimigo, num sítio de onde se
## vê o castelo. Escolhida ao acaso entre as que servem.
func sentry_zone(c) -> Vector3:
	var enemy = combat.enemy_castle(int(c.team))
	if enemy == null:
		# Sem castelos (o MATA-MATA): uns passos à frente de quem as lança.
		return c.global_position + Vector3(c.forward().x, 0.0, c.forward().z).normalized() * 5.0
	var front: Vector3 = enemy.front_point()
	var out: Vector3 = enemy.front
	var spots: Array = []
	for d in [14.0, 20.0, 26.0]:
		for z in view.map.LANES_Z:
			spots.append(Vector3(front.x + out.x * d, 0.0, z))
	for i in range(spots.size() - 1, 0, -1):
		var j: int = _rng.randi_range(0, i)
		var tmp = spots[i]
		spots[i] = spots[j]
		spots[j] = tmp
	for p in spots:
		var g: float = combat.ground(p + Vector3.UP * 12.0, 20.0)
		if g <= -999.0:
			continue
		var spot := Vector3(p.x, g, p.z)
		var eye: Vector3 = spot + Vector3(0, 1.0, 0)
		for z in [-5.0, 0.0, 5.0]:
			var target: Vector3 = front + Vector3(0, 2.0, z)
			var r: Dictionary = combat.trace(null, eye, (target - eye).normalized(), eye.distance_to(target) + 2.0)
			if r.field == enemy:
				return spot
	return Vector3(front.x + out.x * 20.0, 0.0, 0.0)

func _place_sentry(c, spot: Vector3, id: int = -1) -> void:
	if _open_field():
		for box: AABB in view.footprints.values():
			if box.has_point(spot):
				return
	var team: int = gfx.as_caster(c)
	var node: Node3D = gfx.build_sentry(team)
	node.global_position = spot
	node.scale = Vector3.ONE * 1.2
	var drum: Node3D = node.get_node("Drum")
	var enemy_castle = combat.enemy_castle(int(c.team))
	# (sem castelos — o MATA-MATA —, a torre olha para onde quem a lançou olhava)
	var to: Vector3 = (enemy_castle.front_point() - spot) if enemy_castle != null else Vector3(c.forward().x, 0.0, c.forward().z)
	drum.rotation.y = atan2(to.x, to.z)
	gfx.at_height(spot.y, func() -> void: gfx.spawn_flash(_flat(spot), Config.team_color(int(c.team))))
	audio.play_at("sentry", spot, -2.0)
	var body := StaticBody3D.new()
	body.collision_layer = 1 << 19
	body.collision_mask = 0
	body.set_meta("sentry_id", id)
	body.set_meta("team", int(c.team))
	var collider := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.0, 1.5, 1.0)
	collider.shape = box
	collider.position.y = 0.75
	body.add_child(collider)
	node.add_child(body)
	var hp: float = float(_sentry_pending.get(id, 80.0))
	_sentry_pending.erase(id)
	sentries.append({"node": node, "body": body, "id": id, "hp": hp, "drum": drum, "gun": drum.get_node("Gun"), "caster": c, "team": int(c.team),
		"left": SENTRY_TIME, "reload": 0.6 + _rng.randf_range(0.0, 0.2), "spot": spot, "target": -1, "target_field": null, "retarget": 0.0})

func hit_sentry(body, attacker, damage: float) -> void:
	if view.get("net") != null and view.net.is_client():
		return
	for s in sentries:
		if s.body == body and s.team != attacker.team and s.hp > 0.0:
			s.hp = maxf(s.hp - damage, 0.0)
			sentry_health.emit(int(s.id), float(s.hp))
			return

func set_sentry_health(id: int, hp: float) -> void:
	for s in sentries:
		if s.id == id:
			s.hp = hp
			return
	_sentry_pending[id] = hp

func _sentry_step(s: Dictionary, dt: float) -> void:
	var node: Node3D = s.node
	s.left -= dt
	if s.left <= 0.0 or s.hp <= 0.0 or not is_instance_valid(node):
		sentries.erase(s)
		if is_instance_valid(node):
			gfx.at_height(node.global_position.y, func() -> void: gfx.sentry_down(_flat(node.global_position), int(s.team)))
			node.queue_free()
		return
	var gun: Node3D = s.gun
	var flash: Node3D = gun.get_node("Flash")
	gun.position.z = lerpf(gun.position.z, 0.0, minf(dt * 16.0, 1.0))
	gfx.spin_sentry(gun, dt)
	flash.scale = flash.scale.lerp(Vector3.ONE * 0.001, minf(dt * 20.0, 1.0))
	var muzzle: Vector3 = gun.global_transform * Vector3(0, 0.6, 0.78)
	s.retarget -= dt
	var aim = _sentry_target(s, muzzle)
	if aim == null:
		return
	var to: Vector3 = (aim as Vector3) - node.global_position
	var drum: Node3D = s.drum
	drum.rotation.y = lerp_angle(drum.rotation.y, atan2(to.x, to.z), minf(dt * 10.0, 1.0))
	s.reload -= dt
	if s.reload > 0.0:
		return
	s.reload = SENTRY_RELOAD
	var dir: Vector3 = ((aim as Vector3) - muzzle).normalized()
	dir = (dir + Vector3(_rng.randf_range(-0.01, 0.01), _rng.randf_range(-0.01, 0.01), _rng.randf_range(-0.01, 0.01))).normalized()
	var r: Dictionary = combat.trace(s.caster, muzzle, dir, (25.0 if view.get("map_id") in ["tatico", "nexus"] else SENTRY_RANGE) + 1.0)
	var color: Color = Config.team_color(int(s.team)).lerp(Color.WHITE, 0.4)
	combat.tracer(muzzle, r.pos, color, 0.03, 0.07)
	# O tiro, como no jogo: o cano recua e acende.
	gun.position.z = -0.16
	flash.scale = Vector3.ONE
	gfx.emitter(muzzle, Color("fff2cf"), 8, 0.28, 6.0, 20.0, 0.2, -1.0, dir)
	if r.field != null and r.brick >= 0:
		combat.strike_brick(s.caster, r.field, r.brick, 1, "ultimate")
	elif r.robot != null:
		combat.strike_robot(s.caster, r.robot, 6.0, muzzle)
	elif r.map or r.wall:
		gfx.wall_hit(r.pos, dir, color)
		s.retarget = 0.0
		s.target = -1
	audio.play_at("sentry", muzzle, -9.0, _rng.randf_range(0.95, 1.08), 0.07)

## Para onde aponta a sentinela: o robô inimigo mais perto à vista, ou um tijolo inimigo.
func _sentry_target(s: Dictionary, muzzle: Vector3):
	var best = null
	var best_d: float = 25.0 if view.get("map_id") in ["tatico", "nexus"] else SENTRY_RANGE
	for r in combat.enemy_robots(int(s.team)):
		if combat.protected(r):
			continue
		var chest: Vector3 = r.global_position + Vector3(0, 1.0, 0)
		var d: float = chest.distance_to(muzzle)
		if d < best_d:
			var seen: Dictionary = combat.trace(s.caster, muzzle, (chest - muzzle).normalized(), d + 0.5)
			if seen.robot == r:
				best = chest
				best_d = d
	if best != null or _open_field():
		return best
	var field = s.target_field
	if field == null or s.target < 0 or not field.is_alive(int(s.target)) or float(s.retarget) <= 0.0:
		s.target = -1
		s.retarget = 1.5
		for f in combat.enemy_fields(int(s.team)):
			var i: int = f.nearest_alive(muzzle, SENTRY_RANGE)
			if i >= 0 and (s.target < 0 or f.positions[i].distance_to(muzzle) < s.target_field.positions[s.target].distance_to(muzzle)):
				s.target = i
				s.target_field = f
		if s.target >= 0:
			var p: Vector3 = s.target_field.positions[s.target]
			var seen: Dictionary = combat.trace(s.caster, muzzle, (p - muzzle).normalized(), SENTRY_RANGE)
			if not seen.map:
				return p
			for tries in 8:
				var f = combat.enemy_castle(int(s.team))
				if f == null:
					break   # (sem castelos — o MATA-MATA — só há robôs para atirar)
				var j: int = _rng.randi_range(0, f.count() - 1)
				if f.is_alive(j) and f.positions[j].distance_to(muzzle) < SENTRY_RANGE:
					var look: Dictionary = combat.trace(s.caster, muzzle, (f.positions[j] - muzzle).normalized(), SENTRY_RANGE)
					if look.field == f:
						s.target = j
						s.target_field = f
						return f.positions[j]
			s.target = -1
			return null
	if s.target < 0:
		return null
	return s.target_field.positions[s.target]

## FLORESCER: o castelo cura-se (2 vidas a cada tijolo), seis partidos voltam e tu ganhas vida.
func _bloom(c) -> void:
	if view.tactical_cover != null:
		view.tactical_cover.restore_near(c.global_position, 18.0)
	if _open_field():
		var allies: Array = []
		for r in combat.robots:
			if r.alive and r.team == c.team and r.global_position.distance_to(c.global_position) <= 10.0:
				r.heal(40.0)
				allies.append(r.global_position + Vector3.UP)
		gfx.siege_bloom(allies)
		return
	var field = combat.castle(int(c.team))
	var healed: Array = []
	for i in field.count():
		if field.is_alive(i) and field.heal(i, 2) > 0:
			healed.append(field.positions[i])
	_rebuild(c, 6, true)
	c.heal(40.0)
	gfx.siege_bloom(_sample(healed, 30) if not healed.is_empty() else [c.global_position + Vector3(0, 0.5, 0)])

## PILHAGEM: vinte tijolos da frente do inimigo arrancam-se e voam para os buracos do teu castelo.
## O GANCHO lança a âncora: ela crava-se na frente do castelo inimigo, arranca-os e traz-os
## presos; ao chegar, cada tijolo voa do braço dele para o seu buraco.
func _can_plunder_carrier(c, r) -> bool:
	return is_instance_valid(r) and r.alive and r.team != c.team and c.global_position.distance_to(r.global_position) <= 24.0 and not combat.protected(c) and not combat.protected(r) and _in_sight(c, c.eye(), r)

func _plunder(c, t: Dictionary) -> void:
	var shot = _anchors.get(c)
	_anchors.erase(c)
	if (shot == null or not is_instance_valid(shot)) and AnchorShot.supports(c.robot):
		shot = AnchorShot.new()
		shot.start(self, c.robot, 0.3)
	var index: int = int(t.get("plunder_target", -1))
	if _open_field() and index >= 0 and index < combat.robots.size():
		var victim = combat.robots[index]
		var point: Vector3 = victim.global_position + Vector3.UP
		if is_instance_valid(shot):
			shot.fire(point, 0.3, 0.15, 0.4)
		combat.tracer(c.muzzle_position(), point, SiegePowers.color("plunder"), 0.09, 0.3)
		if view.overload.carrier == victim and _can_plunder_carrier(c, victim):
			view.overload.hooked(victim, c)
		return
	if view.get("map_id") == "nexus" and view.tactical_cover != null:
		var strike: Dictionary = combat.trace(c, c.eye(), t.get("dir", c.aim_dir(0.0)), 32.0)
		if strike.hit and strike.get("collider") == view.tactical_cover.body and (strike.pos.x > 0.0) == (int(c.team) == 0):
			if is_instance_valid(shot):
				shot.fire(strike.pos, 0.3, 0.2, 0.4)
			view.tactical_cover.destroy_near(strike.pos, 1.5, 1 - int(c.team))
			return
	if shot != null and is_instance_valid(shot):
		# A âncora (sem amarra) voa até ao castelo; os tijolos saem como sempre.
		var target: Vector3 = combat.enemy_castle(int(c.team)).front_point()
		var dist: float = c.global_position.distance_to(target)
		shot.fire(target, clampf(dist / 48.0, 0.45, 1.6), 0.2, clampf(dist / 40.0, 0.7, 1.9))
	var enemy = combat.enemy_castle(int(c.team))
	var own = combat.castle(int(c.team))
	var front: Array = []
	for i in enemy.count():
		if enemy.is_alive(i):
			front.append(i)
	front.sort_custom(func(a, b): return enemy.depth(a) > enemy.depth(b) or (enemy.depth(a) == enemy.depth(b) and enemy.positions[a].y > enemy.positions[b].y))
	var pick: Array = front.slice(0, 20)
	var holes: Array = []
	for i in own.count():
		if not own.is_alive(i) and not _occupied(own.positions[i]):
			holes.append(i)
	var gate: Vector3 = own.gate
	holes.sort_custom(func(a, b): return own.positions[a].distance_squared_to(gate) < own.positions[b].distance_squared_to(gate))
	gfx.siege_plunder(enemy.front_point(), own.front_point())
	for k in pick.size():
		var i: int = pick[k]
		var hole: int = holes[k] if k < holes.size() else -1
		_later(0.06 * k, func() -> void: _plunder_one(c, i, hole))

## A pilhagem com a âncora do GANCHO.
func _plunder_anchor(c, shot) -> void:
	var enemy = combat.enemy_castle(int(c.team))
	var target: Vector3 = enemy.front_point()
	var dist: float = c.global_position.distance_to(target)
	var glow: Color = SiegePowers.color("plunder")
	var hooked := func() -> void:
		if not is_instance_valid(c):
			return
		var own = combat.castle(int(c.team))
		var front: Array = []
		for i in enemy.count():
			if enemy.is_alive(i):
				front.append(i)
		front.sort_custom(func(a, b): return enemy.positions[a].distance_squared_to(target) < enemy.positions[b].distance_squared_to(target))
		var holes: Array = []
		for i in own.count():
			if not own.is_alive(i) and not _occupied(own.positions[i]):
				holes.append(i)
		var gate: Vector3 = own.gate
		holes.sort_custom(func(a, b): return own.positions[a].distance_squared_to(gate) < own.positions[b].distance_squared_to(gate))
		gfx.siege_plunder(target, own.front_point())
		if gfx.fx != null:
			gfx.fx.emit("glow", target, Vector3.ZERO, Color(glow, 0.9), 2.5, 0.0, 0.5)
		audio.play_at("blast", target, -2.0)
		var k := 0
		for i in front.slice(0, 20):
			var from: Vector3 = enemy.positions[i]
			combat.strike_brick(c, enemy, i, 3, "ultimate")
			if enemy.is_alive(i):
				continue   # a couraça segurou-o
			var hole: int = holes[k] if k < holes.size() else -1
			k += 1
			var mi := _brick_piece(enemy, from)
			mi.set_meta("hole", hole)
			shot.carry(mi)
	var returned := func() -> void:
		if not is_instance_valid(c):
			return
		var own = combat.castle(int(c.team))
		var arm: Vector3 = c.global_position + Vector3(0, 1.6, 0)
		var n := 0
		for mi in shot.carried:
			if mi == null or not is_instance_valid(mi):
				continue
			var hole: int = int(mi.get_meta("hole", -1))
			var to: Vector3 = own.positions[hole] if hole >= 0 else c.global_position + Vector3(0, 1.6, 0)
			var from: Vector3 = arm + Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(0.0, 0.8), _rng.randf_range(-0.6, 0.6))
			mi.queue_free()
			_later(0.04 * n, func() -> void: _fly_brick(enemy, from, to, func() -> void: _plunder_land(c, hole, to)))
			n += 1
	shot.fire(target, clampf(dist / 48.0, 0.45, 1.6), 0.3, clampf(dist / 40.0, 0.7, 1.9), hooked, returned)

## Um tijolo solto (para ir preso à âncora), no sítio `at`, a rodar devagar.
func _brick_piece(field, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = field.brick_mesh
	mi.material_override = field.brick_material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var size: Vector3 = (field.brick_mesh as Mesh).get_aabb().size
	var fill: Vector3 = Config.BRICK_SIZE * 0.97
	mi.scale = Vector3(fill.x / size.x, fill.y / size.y, fill.z / size.z)
	mi.global_position = at
	mi.rotation = Vector3(_rng.randf_range(-0.6, 0.6), _rng.randf_range(-PI, PI), _rng.randf_range(-0.6, 0.6))
	return mi

func _plunder_one(c, i: int, hole: int) -> void:
	var enemy = combat.enemy_castle(int(c.team))
	var own = combat.castle(int(c.team))
	var from: Vector3 = enemy.positions[i]
	combat.strike_brick(c, enemy, i, 3, "ultimate")
	if enemy.is_alive(i):
		return   # a couraça segurou-o
	var to: Vector3 = own.positions[hole] if hole >= 0 else c.global_position + Vector3(0, 1.6, 0)
	_fly_brick(enemy, from, to, func() -> void: _plunder_land(c, hole, to))

func _plunder_land(c, hole: int, to: Vector3) -> void:
	var own = combat.castle(int(c.team))
	if hole >= 0:
		if own.rebuild(hole):
			gfx.siege_plunder_land([own.positions[hole]])
	else:
		c.kit.earn(30)
		combat.show_coins(c, to, 30)

## Um tijolo a voar em arco de a até b, a rodar.
func _fly_brick(field, a: Vector3, b: Vector3, done: Callable) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = field.brick_mesh
	mi.material_override = field.brick_material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var size: Vector3 = (field.brick_mesh as Mesh).get_aabb().size
	var fill: Vector3 = Config.BRICK_SIZE * 0.97
	var sc := Vector3(fill.x / size.x, fill.y / size.y, fill.z / size.z)
	var mid: Vector3 = (a + b) * 0.5 + Vector3(0, 10.0 + a.distance_to(b) * 0.08, 0)
	var dur: float = 0.9 + a.distance_to(b) / 80.0
	var spin := Vector3(_rng.randf_range(-6, 6), _rng.randf_range(-6, 6), _rng.randf_range(-6, 6))
	var glow: Color = SiegePowers.color("plunder")
	var job := {"t": 0.0, "end": dur}
	job["step"] = func(j: Dictionary, _dt: float) -> void:
		var t: float = clampf(j.t / dur, 0.0, 1.0)
		var p: Vector3 = a * (1.0 - t) * (1.0 - t) + mid * 2.0 * (1.0 - t) * t + b * t * t
		var basis := Basis.from_euler(spin * j.t * (1.0 - t)).scaled(sc)
		mi.transform = Transform3D(basis, p - basis * Vector3(0, size.y * 0.5, 0))
		if gfx.fx != null and Engine.get_process_frames() % 3 == 0:
			gfx.fx.emit("glow", p, Vector3.ZERO, Color(glow, 0.8), 0.5, 0.1, 0.35)
	job["done"] = func() -> void:
		mi.queue_free()
		done.call()
	_jobs.append(job)

## CHUVA DE MÍSSEIS: seis mísseis do jogo, do casulo do ombro, sobre o círculo.
func _volley(c, t: Dictionary) -> void:
	var zone: Vector3 = t.point
	var radius: float = float(t.radius)
	for k in 6:
		var spot: Vector3 = zone + _in_circle(radius)
		_later(0.15 * k, func() -> void: _missile(c, spot))

func _missile(c, spot: Vector3) -> void:
	if not is_instance_valid(c):
		return
	var team: int = gfx.as_caster(c)
	var flight: float = 0.75 + c.global_position.distance_to(spot) / 60.0
	gfx.at_height(spot.y, func() -> void: gfx.missile_launch(team, _flat(spot), flight))
	audio.play_at("volley", c.global_position, -10.0, _rng.randf_range(0.95, 1.1), 0.1)
	_later(flight, func() -> void:
		gfx.at_height(spot.y, func() -> void: gfx.rocket_impact(_flat(spot), 1.2, false))
		combat.rain(c, spot, 1.6, 2, 2, "ultimate", 30.0)
		audio.play_at("blast", spot))

## BAZUCA IMPERIAL: o braço vira a bazuca do jogo e o foguete voa pela linha.
func _bazooka(c, t: Dictionary) -> void:
	var color: Color = SiegePowers.color("b_forge")
	var r: Dictionary = combat.trace(c, c.eye(), t.aim, float(t.range))
	var at: Vector3 = r.pos - (t.aim as Vector3) * 0.2
	var wind := 0.45
	var seconds: float = wind + c.muzzle_position().distance_to(at) / 30.0
	var team: int = gfx.as_caster(c)
	gfx.at_height(at.y, func() -> void: gfx.bazooka_fire(team, _flat(at), seconds, wind))
	_later(seconds, func() -> void:
		gfx.at_height(at.y, func() -> void: gfx.rocket_impact(_flat(at), 3.0, true))
		combat.explode(c, at, 4.0, 2, "ultimate", 70.0, color, "void_burst", false))
	c.recoil(4.0)

## DISPARO AMPLIFICADO: um tiro gigante que atravessa doze tijolos em fila e rebenta no fim.
func _giant(c, t: Dictionary) -> void:
	var eye: Vector3 = c.eye()
	var dir: Vector3 = t.aim
	var color: Color = SiegePowers.color("b_charge")
	var reach: float = 55.0 if view.get("map_id") in ["tatico", "nexus"] else ULT_RANGE
	var limit: float = combat.map_distance(eye, dir, reach)
	var end: Vector3 = eye + dir * limit
	var n := 0
	for f in combat.enemy_fields(int(c.team)):
		for i in f.alive_along(eye, dir, limit, 0.55):
			n += 1
			if n == 12:
				end = f.positions[i]
				break
		if n >= 12:
			break
	var length: float = eye.distance_to(end) + 0.3
	var from: Vector3 = c.muzzle_position()
	var seconds: float = maxf(from.distance_to(end) / 45.0, 0.1)
	gfx.siege_shell(from, end, seconds, color, 1.6)
	gfx.muzzle_flash(from, dir, color)
	_later(seconds, func() -> void:
		combat.sweep(c, eye, dir, length, 0.55, 3, "ultimate", 60.0, 12)
		combat.explode(c, end, 2.0, 2, "ultimate", 40.0, color))
	c.recoil(4.0)

# ---------------------------------------------------------------- as próprias do Castle Siege

const HOOK_TIME := 1.1
const HOOK_GRAB_R := 1.6          # o gancho apanha um inimigo até 1,6 m ao lado da linha da mira
const HOOK_GRAB_GROW := 0.04      # (e mais 4 cm por metro de distância: ao longe é mais fácil)
const HOOK_PULL_SPEED := 26.0     # = PULL_SPEED do fps_player: a que velocidade vem o puxado
const JET_TIME := 2.5
const RAM_LENGTH := 14.0
const RAM_SPEED := 26.0
const BUBBLE_HP := 70.0
const BUBBLE_TIME := 5.0
const PAD_TIME := 20.0
const PAD_LAUNCH := 17.0

## GANCHO: o inimigo que o gancho apanha se sair agora pela mira `aim`, ou null: o que estiver
## mais perto da linha da mira (até HOOK_GRAB_R ao lado), ao alcance e à vista. Com o dedo não
## se acerta em cheio num robô que anda: o raio passava-lhe ao lado e agarrava a muralha de trás.
func hook_grab(c, aim: Vector3):
	var range_m: float = float(SiegePowers.cast("gancho").get("range", 34.0))
	var eye: Vector3 = c.eye()
	var best = null
	var best_k: float = 1.0
	for r in combat.enemy_robots(int(c.team)):
		var chest: Vector3 = r.global_position + Vector3(0, 1.0, 0)
		var to: Vector3 = chest - eye
		var along: float = to.dot(aim)
		if along < 0.8 or along > range_m:
			continue
		var reach: float = HOOK_GRAB_R + along * HOOK_GRAB_GROW
		var k: float = (to - aim * along).length() / reach
		if k > best_k:
			continue
		if not _in_sight(c, eye, r):
			continue   # atrás de uma parede ou de tijolos
		best = r
		best_k = k
	return best

## Vê-se `r` dali? Basta a cabeça, o peito ou as pernas (por cima ou ao lado de uma cobertura baixa).
func _in_sight(c, eye: Vector3, r) -> bool:
	for h in [1.0, 1.55, 0.45]:
		var to: Vector3 = r.global_position + Vector3(0, h, 0) - eye
		var seen: Dictionary = combat.trace(c, eye, to.normalized(), to.length() + 0.6)
		if seen.robot == r:
			return true
	return false

## Na rede: o robô com o índice `idx` (o mesmo nos dois telemóveis), ou null.
func _net_robot(idx: int):
	if idx < 0:
		return null
	for r in combat.robots:
		if is_instance_valid(r) and r.has_meta("net_idx") and int(r.get_meta("net_idx")) == idx:
			return r
	return null

## GANCHO: o gancho voa até onde a mira aponta. Apontado a um inimigo (ou ali ao lado) agarra-o e
## puxa-o até à tua frente, imobilizado, de onde estiver dentro do alcance; apontado a uma parede
## ou a uma torre, puxa-te até lá. Cada robô é puxado no telemóvel que o move.
func _hook(c, t: Dictionary) -> bool:
	var range_m: float = float(SiegePowers.cast("gancho").get("range", 34.0))
	var aim: Vector3 = t.get("aim", c.aim_dir(0.0))
	var r: Dictionary = combat.trace(c, c.eye(), aim, range_m)
	var foe = null
	if t.has("grab"):
		# Na rede, o anfitrião já decidiu quem o gancho apanhou: o P2 repete o mesmo.
		foe = _net_robot(int(t.grab))
	else:
		foe = r.get("robot")
		if foe == null or not is_instance_valid(foe) or int(foe.team) == int(c.team) or not bool(foe.alive):
			foe = hook_grab(c, aim)
		if c.has_meta("net_idx"):
			t["grab"] = int(foe.get_meta("net_idx", -1)) if foe != null else -1
	var color: Color = SiegePowers.color("gancho")
	var from: Vector3 = c.muzzle_position()
	if foe != null and is_instance_valid(foe) and int(foe.team) != int(c.team) and bool(foe.alive):
		# Apanhou um inimigo: puxa-o até à tua frente e vem imobilizado. Quanto mais longe, mais
		# tempo a puxar, com folga para passar por cima do que o travar (chega sempre ao pé de ti).
		var flat := Vector3(foe.global_position.x - c.global_position.x, 0.0, foe.global_position.z - c.global_position.z)
		var stop: Vector3 = c.global_position + flat.normalized() * minf(2.6, flat.length())
		stop.y = c.global_position.y + 0.2
		var pull: float = clampf(maxf(flat.length() - 2.6, 0.0) / HOOK_PULL_SPEED + 0.65, 0.6, 2.3)
		foe.stun(pull + 0.6)
		foe.pull_to(stop, pull, true)
		if view != null and _open_field():
			view.overload.hooked(foe, c)   # SOBRECARGA: se ele levava a Carga, fica para quem lançou o gancho
		var grab := {"t": 0.0, "end": pull}
		grab["step"] = func(_j: Dictionary, _dt: float) -> void:
			if is_instance_valid(c) and is_instance_valid(foe) and bool(c.alive):
				combat.tracer(c.muzzle_position(), foe.global_position + Vector3(0, 1.1, 0), color, 0.025, 0.05)
		_jobs.append(grab)
		combat.tracer(from, foe.global_position + Vector3(0, 1.1, 0), color, 0.03, 0.18)
		_sound(c, "ability_sniper")
		return true
	if not bool(r.hit):
		notice.emit(c, "Nada a que agarrar (aponta a um inimigo, a uma parede ou a uma torre)")
		return false
	var to: Vector3 = (r.pos as Vector3) + (r.normal as Vector3) * 0.9
	combat.tracer(from, r.pos, color, 0.03, 0.18)
	var job := {"t": 0.0, "end": HOOK_TIME}
	job["step"] = func(_j: Dictionary, _dt: float) -> void:
		if is_instance_valid(c) and bool(c.alive):
			combat.tracer(c.muzzle_position(), r.pos, color, 0.025, 0.05)
	_jobs.append(job)
	c.pull_to(to, HOOK_TIME)
	if gfx.fx != null:
		gfx.fx.emit("glow", r.pos, Vector3.ZERO, Color(color, 0.9), 0.9, 0.1, 0.4)
	_sound(c, "ability_sniper")
	return true

## JATO: dois segundos e meio a subir, com chamas por baixo.
func _jet(c) -> void:
	var duration := 1.0 if _open_field() else JET_TIME
	c.jet(duration)
	var job := {"t": 0.0, "end": duration}
	job["step"] = func(_j: Dictionary, _dt: float) -> void:
		if is_instance_valid(c) and bool(c.alive) and gfx.fx != null and Engine.get_process_frames() % 2 == 0:
			var back: Vector3 = c.global_position + Vector3(0, 1.0, 0) - c.forward() * 0.35
			gfx.fx.emit("glow", back, Vector3(randf_range(-0.6, 0.6), -6.0, randf_range(-0.6, 0.6)), Color(1.0, 0.55, 0.18, 0.95), 0.55, 0.08, 0.3)
	_jobs.append(job)
	_sound(c, "boost")

## ARIETE: investe em frente; parte os tijolos inimigos e empurra os robôs que apanhar.
func _ram(c, t: Dictionary) -> void:
	var dir: Vector3 = t.get("dir", c.forward())
	dir = Vector3(dir.x, 0.0, dir.z).normalized() if Vector3(dir.x, 0.0, dir.z).length() > 0.01 else c.forward()
	var start: Vector3 = c.global_position + Vector3(0, 0.9, 0)
	c.launch(dir * RAM_SPEED + Vector3(0, 1.5, 0), RAM_LENGTH / RAM_SPEED)
	var color: Color = SiegePowers.color("ariete")
	var hit: Dictionary = {}
	for k in 4:
		var seg: float = RAM_LENGTH / 4.0
		_later(0.04 + k * seg / RAM_SPEED, func() -> void:
			if not is_instance_valid(c):
				return
			var from: Vector3 = start + dir * seg * k
			combat.sweep(c, from, dir, seg + 0.6, 1.1, 2, "power", 0.0)
			for r in combat.enemy_robots(int(c.team)):
				if hit.has(r):
					continue
				var rel: Vector3 = r.global_position + Vector3(0, 0.9, 0) - from
				var along: float = rel.dot(dir)
				if along >= -0.5 and along <= seg + 1.0 and (rel - dir * along).length() < 1.6:
					hit[r] = true
					combat.strike_robot(c, r, 35.0, from)
					r.push(dir * 10.0 + Vector3.UP * 4.0)
			if gfx != null:
				gfx.dust(from - Vector3(0, 0.8, 0), Color(color, 0.8), 5, 0.8, 1.2, 0.5))
	_sound(c, "ability_blast")

## BOLHA: um escudo de energia à volta do robô que aguenta dano.
func _bubble(c) -> void:
	c.shield_bubble(BUBBLE_HP, BUBBLE_TIME)
	var ov = view.get("overload")
	if ov != null and is_instance_valid(ov.carrier) and ov.carrier != c:
		var ally = ov.carrier
		if ally.team == c.team and ally.global_position.distance_to(c.global_position) <= 7.0:
			_share_shield(ally, 35.0, BUBBLE_TIME)
	if gfx.fx != null:
		for k in 10:
			var a: float = TAU * k / 10.0
			gfx.fx.emit("glow", c.global_position + Vector3(cos(a), 1.0, sin(a)), Vector3(cos(a), 0.5, sin(a)) * 2.0, Color(SiegePowers.color("bolha"), 0.9), 0.5, 0.08, 0.4)
	_sound(c, "shield")

## TRAMPOLIM: uma plataforma de salto no chão onde a mira aponta (dura 20 s).
func _pad(c, t: Dictionary) -> void:
	var at: Vector3 = t.get("point", c.global_position + c.forward() * 3.0)
	var node := Node3D.new()
	node.name = "Trampolim"
	var disc := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 1.0
	mesh.bottom_radius = 1.1
	mesh.height = 0.16
	mesh.radial_segments = 20
	disc.mesh = mesh
	var mat := StandardMaterial3D.new()
	var color: Color = SiegePowers.color("trampolim")
	mat.albedo_color = color.darkened(0.25)
	mat.emission_enabled = true
	mat.emission = color * 0.8
	disc.material_override = mat
	disc.position.y = 0.08
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(disc)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.55
	torus.outer_radius = 0.72
	ring.mesh = torus
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = color.lerp(Color.WHITE, 0.4)
	ring.material_override = glow
	ring.position.y = 0.2
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(ring)
	add_child(node)
	node.global_position = at
	pads.append({"node": node, "ring": ring, "at": at, "left": PAD_TIME, "cool": {}})
	if gfx != null:
		gfx.dust(at, Color(color, 0.8), 6, 0.6, 1.0, 0.5)
	_sound(c, "ability_walls")

## Quem pisa um trampolim voa (só o robô que este telemóvel move; os outros, nos deles).
func _pads_step(dt: float) -> void:
	for pad in pads.duplicate():
		pad.left = float(pad.left) - dt
		var ring: Node3D = pad.ring
		ring.position.y = 0.2 + 0.08 * sin(float(Time.get_ticks_msec()) * 0.01)
		var cool: Dictionary = pad.cool
		for r in cool.keys():
			cool[r] = float(cool[r]) - dt
			if float(cool[r]) <= 0.0:
				cool.erase(r)
		if float(pad.left) <= 0.0:
			pads.erase(pad)
			(pad.node as Node).queue_free()
			continue
		for r in combat.robots:
			if not is_instance_valid(r) or not bool(r.alive) or bool(r.get("remote")) or cool.has(r):
				continue
			var rel: Vector3 = r.global_position - (pad.at as Vector3)
			if Vector2(rel.x, rel.z).length() < 1.15 and rel.y > -0.5 and rel.y < 1.0:
				cool[r] = 0.8
				var hv := Vector3(r.velocity.x, 0.0, r.velocity.z)
				r.launch(hv * 1.25 + r.forward() * 4.0 + Vector3.UP * PAD_LAUNCH, 0.5)
				if gfx != null and gfx.fx != null:
					gfx.fx.emit("glow", pad.at + Vector3(0, 0.4, 0), Vector3.UP * 6.0, Color(SiegePowers.color("trampolim"), 0.9), 0.9, 0.1, 0.35)
				audio.play_at("bounce", pad.at, -2.0, randf_range(0.95, 1.08))

## COURAÇA: todos os tijolos do teu castelo em cristal durante 10 segundos (e os cristais do jogo
## a subir por cima deles).
func _plating(c) -> void:
	if view.get("map_id") == "nexus" and view.tactical_cover != null:
		view.tactical_cover.reinforce_near(c.global_position, 18.0, int(c.team))
	if _open_field():
		var allies: Array = []
		for r in combat.robots:
			if r.alive and r.team == c.team and r.global_position.distance_to(c.global_position) <= 10.0:
				_share_shield(r, 55.0, 6.0)
				allies.append(r.global_position + Vector3.UP)
		gfx.siege_plating(allies)
		return
	var field = combat.castle(int(c.team))
	field.set_armor(10.0)
	var points: Array = []
	for i in field.count():
		if field.is_alive(i):
			points.append(field.positions[i])
	gfx.siege_plating(_sample(points, 60), not gfx.siege_frames(field, 10.0))

func _share_shield(r, hp: float, seconds: float) -> void:
	r.shield_bubble(maxf(r.bubble_hp, hp) if r.bubble_t > 0 else hp, maxf(r.bubble_t, seconds))

# ---------------------------------------------------------------- cada frame

func _process(dt: float) -> void:
	for job in _jobs.duplicate():
		job.t += dt
		# Cada passo recebe o seu trabalho (não o guarda: sem ciclos, nada fica preso no fim).
		var step: Callable = job.get("step", Callable())
		if step.is_valid():
			step.call(job, dt)
		if job.t >= job.end:
			_jobs.erase(job)
			var done: Callable = job.get("done", Callable())
			if done.is_valid():
				done.call()
	for s in sentries.duplicate():
		_sentry_step(s, dt)
	_pads_step(dt)
	for w in walls.duplicate():
		w.left -= dt
		# Sobe da terra no primeiro terço de segundo e volta à terra no fim, como no jogo.
		var elapsed: float = float(w.total) - float(w.left)
		var height: float = clampf(minf(elapsed / 0.3, float(w.left) / 0.45), 0.04, 1.0)
		(w.node as Node3D).scale = Vector3(1, height, 1)
		if w.left <= 0.0:
			walls.erase(w)
			(w.node as Node).queue_free()
			(w.body as Node).queue_free()
			gfx.dust(w.center, Color("8a8580"), 6, 0.8, 1.2, 0.6)

func busy() -> bool:
	return not _jobs.is_empty() or not sentries.is_empty()

# ---------------------------------------------------------------- interno

func _later(delay: float, fn: Callable) -> void:
	_jobs.append({"t": 0.0, "end": delay, "done": fn})

func _sound(caster, sound: String) -> void:
	if bool(caster.get("is_local")):
		audio.play(sound, -2.0)
	else:
		audio.play_at(sound, caster.global_position)

static func _flat(at: Vector3) -> Vector2:
	return Vector2(at.x, at.z)

func _in_circle(radius: float) -> Vector3:
	var a: float = _rng.randf() * TAU
	var r: float = radius * sqrt(_rng.randf())
	return Vector3(cos(a) * r, 0.0, sin(a) * r)

func _sample(points: Array, count: int) -> Array:
	if points.size() <= count:
		return points
	var out: Array = []
	var step: float = float(points.size()) / float(count)
	for k in count:
		out.append(points[int(k * step)])
	return out
