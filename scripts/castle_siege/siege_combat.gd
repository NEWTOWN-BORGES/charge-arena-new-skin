extends Node3D
## Combate do Castle Siege: o que um tiro, uma explosão, um raio ou uma chuva fazem aos tijolos e
## aos robôs, e a moeda que isso dá a quem o fez (10 por nível de tijolo inimigo, 100 por
## abate). Os tijolos da própria equipa travam os tiros mas não se partem; os robôs da própria
## equipa não levam dano.
##
## Os efeitos são os do jogo (SiegeGameFx); aqui ficam só os do tiro do canhão (o rasto de cada
## tiro, que no jogo não há — lá as balas voam) e os números da moeda que sobem de onde se
## partiu o tijolo, sempre legíveis.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")

const MAP_LAYER := 4      # o mapa fixo também está nesta camada (raios só contra o mapa)
const TRACERS := 28
const POPUPS := 16
const COIN_COLOR := Color("ffcf4a")
const DAMAGE_POPUPS := 12
const CRIT_COLOR := Color("ffd23f")
const MOB_COLOR := Color("ffa53a")   # o dano nos bichos do MATA-MATA

signal combat_noise(team: int, point: Vector3, reach: float)
signal coins_shown(amount: int)
signal dealt(caster, target, amount: float)   # dano feito a um robô ou a um bicho (as contas do fim do MATA-MATA)

var view                 # o orquestrador (castle_siege): castelos e mapa
var gfx                  # os efeitos do jogo (SiegeGameFx)
var audio
var fields: Array = []   # todos os BrickField em jogo (castelos)
var robots: Array = []   # os robôs em jogo (quem joga e os bots)
var net = null           # na rede, no anfitrião: a moeda que o P2 ganha aparece no telemóvel dele

var _tracers: Array = []
var _numbers: Array = []
var _popups: Array = []
var _next: Dictionary = {}
var _cylinder: CylinderMesh

func setup(p_view, p_gfx, p_audio) -> void:
	view = p_view
	gfx = p_gfx
	audio = p_audio
	name = "Combate"

func _ready() -> void:
	_cylinder = CylinderMesh.new()
	_cylinder.top_radius = 0.5
	_cylinder.bottom_radius = 0.5
	_cylinder.height = 1.0
	_cylinder.radial_segments = 6
	_cylinder.rings = 1
	_cylinder.cap_top = false
	_cylinder.cap_bottom = false
	for i in TRACERS:
		_tracers.append(_make_tracer())
	for i in POPUPS:
		_popups.append(_make_popup())
	for i in DAMAGE_POPUPS:
		var n: Label3D = _make_popup()
		n.pixel_size = 0.0009
		n.outline_modulate = Color(0, 0, 0, 0.85)
		_numbers.append(n)

# ---------------------------------------------------------------- quem é quem

func enemy_fields(team: int) -> Array:
	var out: Array = []
	for f in fields:
		if is_instance_valid(f) and int(f.team) != team:
			out.append(f)
	return out

func castle(team: int):
	return view.castles.get(team)

func enemy_castle(team: int):
	return view.castles.get(1 - team)

## Está dentro do seu castelo? (lá dentro, a equipa contrária não lhe faz dano)
func protected(r) -> bool:
	return view != null and view.has_method("in_own_castle") and view.in_own_castle(r)

func enemy_robots(team: int) -> Array:
	var out: Array = []
	for r in robots:
		if is_instance_valid(r) and int(r.team) != team and bool(r.alive):
			out.append(r)
	# O MATA-MATA: os monstros dos covis e os barões também levam (explosões, abilidades).
	if view != null and view.get("monsters") != null:
		for m in view.monsters:
			if is_instance_valid(m) and bool(m.alive) and int(m.team) != team:
				out.append(m)
	return out

# ---------------------------------------------------------------- raios

## Um raio de `from` na direção `dir`: o que atinge primeiro (tijolo, robô, muralha ou mapa).
## ghost: atravessa os blocos do mapa (não os tijolos).
func trace(caster, from: Vector3, dir: Vector3, length: float, ghost: bool = false, skip_robots: bool = false) -> Dictionary:
	var out := {"hit": false, "pos": from + dir * length, "normal": -dir, "dir": dir, "distance": length,
		"field": null, "brick": -1, "robot": null, "sentry": null, "map": false, "wall": false}
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * length)
	query.collision_mask = 0xFFFFFFFF & ~(Config.barrier_bit(0) | Config.barrier_bit(1) | Config.GUARD_BIT)   # as barreiras e a guarda das beiras não travam tiros
	var exclude: Array[RID] = []
	if caster is CollisionObject3D:
		exclude.append((caster as CollisionObject3D).get_rid())
	if ghost and view.world != null:
		exclude.append(view.world.body.get_rid())
	if skip_robots:
		for r in robots:
			if is_instance_valid(r) and r is CollisionObject3D:
				exclude.append((r as CollisionObject3D).get_rid())
	query.exclude = exclude
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return out
	out.hit = true
	out.pos = hit.position
	out.normal = hit.normal
	out.distance = from.distance_to(hit.position)
	var c = hit.collider
	out["collider"] = c
	if c != null and c.has_meta("is_brick_field"):
		out.field = c
		out.brick = c.brick_from_hit(hit)
	elif c != null and c.has_meta("sentry_id"):
		out.sentry = c
	elif c != null and c.has_method("take_damage"):
		out.robot = c
	elif c != null and c.has_meta("is_siege_wall"):
		out.wall = true
	else:
		out.map = true
	return out

## Até onde vai um raio sem bater no mapa fixo (atravessa tijolos e robôs).
func map_distance(from: Vector3, dir: Vector3, length: float) -> float:
	var query := PhysicsRayQueryParameters3D.create(from, from + dir * length)
	query.collision_mask = MAP_LAYER
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return length if hit.is_empty() else from.distance_to(hit.position)

## Altura do chão por baixo de `from` (até `depth` m), ou -1000 se não houver.
func ground(from: Vector3, depth: float = 30.0) -> float:
	var query := PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * depth)
	query.collision_mask = MAP_LAYER
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty() or (hit.normal as Vector3).y < 0.7:
		return -1000.0
	return (hit.position as Vector3).y

# ---------------------------------------------------------------- dano

## Tira níveis a um tijolo inimigo e dá a moeda a quem o fez. Devolve os níveis tirados.
func strike_brick(caster, field, index: int, levels: int, kind: String = "shot", popup: bool = true) -> int:
	if field == null or index < 0 or int(field.team) == int(caster.team):
		return 0
	var taken: int = field.hit_levels(index, levels, kind)
	if taken > 0 and bool(field.rewards) and caster.get("kit") != null:
		var coins: int = caster.kit.credit_levels(taken, kind)
		if popup:
			show_coins(caster, field.positions[index], coins)
	return taken

## Dano a um robô inimigo (os da própria equipa não levam).
func strike_robot(caster, robot, damage: float, from: Vector3) -> bool:
	if robot == null or robot == caster or not bool(robot.alive) or int(robot.team) == int(caster.team):
		return false
	if protected(robot):
		if gfx != null:
			gfx.wall_hit(robot.global_position + Vector3(0, 1.1, 0), Vector3.ZERO, Config.team_color(int(robot.team)))
		return false
	robot.take_damage(damage, from, caster)
	dealt.emit(caster, robot, damage)
	if gfx != null:
		gfx.robot_hit(robot.global_position + Vector3(0, 1.1, 0), Config.team_color(int(robot.team)))
	return true

## O tiro do canhão (e os tiros das abilidades): sai da câmara pela mira; o rasto, do cano.
## opts: ghost, ricochet (ressaltos), pierce (tijolos em fila), color, width, life, stun, range.
## Na rede: from e muzzle (de onde saiu no telemóvel do P2) e claim (o robô em que o P2 acertou,
## {robot, crit, pos}: no anfitrião conta o que o P2 viu; sem claim, os robôs não travam o tiro).
func shoot(caster, dir: Vector3, levels: int, kind: String, robot_damage: float, opts: Dictionary = {}) -> Dictionary:
	var from: Vector3 = opts.get("from", caster.eye())
	var visual: Vector3 = opts.get("muzzle", caster.muzzle_position())
	var networked: bool = opts.has("from")
	if opts.has("claim"):
		return _claimed(caster, from, visual, dir, robot_damage, opts)
	var remaining: float = float(opts.get("range", Config.SHOT_RANGE))
	var bounces: int = int(opts.get("ricochet", 0))
	var ghost: bool = bool(opts.get("ghost", false))
	var pierce: int = int(opts.get("pierce", 1))
	var color: Color = opts.get("color", Config.team_color(int(caster.team)).lerp(Color.WHITE, 0.35))
	var width: float = float(opts.get("width", 0.035))
	var life: float = float(opts.get("life", 0.09))
	var lv: int = levels
	var result: Dictionary = {}
	var taken := 0
	for b in bounces + 1:
		result = trace(caster, from, dir, remaining, ghost, networked)
		var end: Vector3 = result.pos
		if result.field != null and result.brick >= 0:
			if int(result.field.team) != int(caster.team):
				var list: PackedInt32Array = PackedInt32Array([result.brick])
				if pierce > 1:
					list = in_line(result.field, result.brick, result.pos, dir, pierce)
					end = result.field.positions[list[list.size() - 1]]
				for i in list:
					taken += strike_brick(caster, result.field, i, lv, kind)
			elif gfx != null:
				gfx.wall_hit(result.pos, dir, color)
		elif result.sentry != null:
			if view.abilities != null:
				view.abilities.hit_sentry(result.sentry, caster, robot_damage)
			if gfx != null:
				gfx.wall_hit(result.pos, dir, color)
		elif result.robot != null:
			# Na cabeça é crítico (como nos shooters da Bungie: número amarelo e outro som).
			var r = result.robot
			var head_y: float = 0.88 if r.get("crouching") == true else 1.38   # (os bichos e os iscos não se agacham)
			var crit: bool = float(result.pos.y) - float(r.global_position.y) > head_y
			var dmg: float = robot_damage * (1.4 if lv > levels else 1.0) * (Config.CRIT_MULTIPLIER if crit else 1.0)
			if strike_robot(caster, r, dmg, from):
				result["damage"] = dmg
				result["crit"] = crit
				result["killed"] = not bool(r.alive)
				show_damage(caster, result.pos, dmg, crit, r.get("boss") != null)
				if float(opts.get("stun", 0.0)) > 0.0 and r.has_method("stun"):
					r.stun(float(opts.stun))
		elif result.map or result.wall:
			if gfx != null:
				gfx.wall_hit(result.pos, dir, color)
			var vfx = view.get("fx") if view != null else null
			if vfx != null:
				vfx.impact(result.pos, result.get("normal", -dir))
			if result.map and b < bounces:
				tracer(visual, end, color, width, life)
				visual = end
				dir = dir.bounce(result.normal).normalized()
				from = result.pos + result.normal * 0.03
				remaining -= result.distance
				lv = maxi(lv, 2)   # depois do primeiro ressalto, o tiro vem mais forte
				if gfx != null:
					gfx.ricochet_spark(Vector2(end.x, end.z), Vector2(dir.x, dir.z))
				audio.play_at("ricochet", end, -8.0, randf_range(0.9, 1.15), 0.05)
				continue
		tracer(visual, end, color, width, life)
		_whiz(caster, from, end, result.robot)
		result["end"] = end
		break
	result["taken"] = taken
	result["muzzle"] = visual
	return result

## Um tiro do P2 que, no telemóvel dele, acertou num robô: conta-se o que ele viu.
func _claimed(caster, from: Vector3, visual: Vector3, dir: Vector3, robot_damage: float, opts: Dictionary) -> Dictionary:
	var claim: Dictionary = opts.claim
	var r = claim.get("robot")
	var at: Vector3 = claim.get("pos", from + dir * 10.0)
	var crit: bool = bool(claim.get("crit", false))
	var color: Color = opts.get("color", Config.team_color(int(caster.team)).lerp(Color.WHITE, 0.35))
	var result := {"hit": true, "pos": at, "normal": -dir, "dir": dir, "robot": r, "field": null, "brick": -1,
		"map": false, "wall": false, "taken": 0, "muzzle": visual, "end": at}
	var dmg: float = robot_damage * (Config.CRIT_MULTIPLIER if crit else 1.0)
	if r != null and is_instance_valid(r) and strike_robot(caster, r, dmg, from):
		result["damage"] = dmg
		result["crit"] = crit
		result["killed"] = not bool(r.alive)
		if float(opts.get("stun", 0.0)) > 0.0 and r.has_method("stun"):
			r.stun(float(opts.stun))
	tracer(visual, at, color, float(opts.get("width", 0.035)), float(opts.get("life", 0.09)))
	return result

## Na rede (P2): o tiro de outro robô, como o anfitrião o viu: o rasto do cano até onde bateu e o
## que lá se vê (faíscas no mapa ou num tijolo; no robô, o anfitrião manda o golpe à parte).
func replay_shot(caster, muzzle: Vector3, end: Vector3, what: String, normal: Vector3, color: Color, width: float) -> void:
	var dir: Vector3 = (end - muzzle).normalized() if end.distance_to(muzzle) > 0.01 else Vector3.FORWARD
	if what == "map" or what == "wall" or what == "brick_own":
		if gfx != null:
			gfx.wall_hit(end, dir, color)
		var vfx = view.get("fx") if view != null else null
		if vfx != null and what != "brick_own":
			vfx.impact(end, normal)
	tracer(muzzle, end, color, width, 0.09)
	_whiz(caster, muzzle, end, null)

## Um tiro inimigo que passa rente à cabeça de quem joga (e não lhe acerta) estala e assobia ao
## passar, do lado por onde passa: sente-se que se está debaixo de fogo.
func _whiz(caster, from: Vector3, to: Vector3, struck) -> void:
	var me = view.get("player") if view != null else null
	if me == null or not bool(me.alive) or me == caster or struck == me or int(me.team) == int(caster.team):
		return
	var eye: Vector3 = me.eye()
	var seg: Vector3 = to - from
	var t: float = clampf((eye - from).dot(seg) / maxf(seg.length_squared(), 0.0001), 0.0, 1.0)
	var near: Vector3 = from + seg * t
	if t > 0.05 and t < 0.99 and near.distance_to(eye) < 1.6:
		audio.play_at("cs_whiz_%d" % randi_range(0, 2), near, -3.0, randf_range(0.92, 1.1), 0.08)

## Os tijolos em fila a partir do atingido, pela direção do tiro (o perfurante).
func in_line(field, first: int, at: Vector3, dir: Vector3, count: int) -> PackedInt32Array:
	var out := PackedInt32Array([first])
	for i in field.alive_along(at - dir * 0.2, dir, float(count) * 1.2, 0.52):
		if out.size() >= count:
			break
		if i != first:
			out.append(i)
	return out

## Explosão: tira níveis a todos os tijolos inimigos no raio e dano aos robôs (menos ao longe).
## visual: a explosão do jogo (false quando o próprio efeito do jogo já a desenha).
func explode(caster, at: Vector3, radius: float, levels: int, kind: String, robot_damage: float, color: Color, sound: String = "blast", visual: bool = true) -> int:
	if view.get("map_id") == "nexus":
		combat_noise.emit(int(caster.team), at, 40.0)
	if kind == "ultimate" and view.tactical_cover != null:
		view.tactical_cover.destroy_near(at, radius)
	_damage_sentries(caster, at, radius, robot_damage)
	var before: int = _earned(caster)
	var taken := 0
	for f in enemy_fields(int(caster.team)):
		for i in f.alive_within(at, radius):
			taken += strike_brick(caster, f, i, levels, kind, false)
	for r in enemy_robots(int(caster.team)):
		var d: float = (r.global_position + Vector3(0, 0.9, 0)).distance_to(at)
		if d <= radius + 0.6:
			var hurt: float = robot_damage * clampf(1.25 - d / (radius + 0.6), 0.35, 1.0)
			if strike_robot(caster, r, hurt, at):
				show_damage(caster, r.global_position + Vector3(0, 1.6, 0), hurt, false, r.get("boss") != null)
	show_coins(caster, at, _earned(caster) - before)
	if visual and gfx != null:
		gfx.siege_explosion(at, radius, color)
	if sound != "":
		audio.play_at(sound, at, 0.0, randf_range(0.92, 1.08), 0.04)
	return taken

## O que cai do céu numa zona (meteoro, míssil, raio, granada de morteiro): bate nos tijolos de
## cima de cada coluna dentro do círculo (os `rows` de cima) e nos robôs inimigos no círculo.
func rain(caster, center: Vector3, radius: float, rows: int, levels: int, kind: String, robot_damage: float) -> int:
	_damage_sentries(caster, center, radius, robot_damage)
	var before: int = _earned(caster)
	var taken := 0
	var top := Vector3(center.x, center.y, center.z)
	for f in enemy_fields(int(caster.team)):
		for i in top_bricks(f, center, radius, rows):
			taken += strike_brick(caster, f, i, levels, kind, false)
			top.y = maxf(top.y, f.positions[i].y)
	for r in enemy_robots(int(caster.team)):
		var rel: Vector3 = r.global_position - center
		if Vector2(rel.x, rel.z).length() <= radius + 0.5:
			strike_robot(caster, r, robot_damage, center + Vector3(0, 6, 0))
	show_coins(caster, top + Vector3(0, 0.5, 0), _earned(caster) - before)
	return taken

func _damage_sentries(caster, center: Vector3, radius: float, damage: float) -> void:
	if view.abilities == null or damage <= 0.0:
		return
	for sentry in view.abilities.sentries:
		if sentry.team == caster.team or not is_instance_valid(sentry.body):
			continue
		var point: Vector3 = sentry.body.global_position + Vector3.UP * 0.8
		var delta: Vector3 = point - center
		if delta.length() > radius + 0.8:
			continue
		if delta.length() < 0.5:
			view.abilities.hit_sentry(sentry.body, caster, damage)
			continue
		var hit: Dictionary = trace(caster, center, delta.normalized(), delta.length() + 0.1)
		if hit.sentry == sentry.body:
			view.abilities.hit_sentry(sentry.body, caster, damage)

## Os tijolos de pé de cima de cada coluna a menos de `radius` (na horizontal) de `center`.
func top_bricks(field, center: Vector3, radius: float, rows: int) -> PackedInt32Array:
	var columns: Dictionary = {}
	var r2: float = radius * radius
	for i in field.count():
		if not field.is_alive(i):
			continue
		var p: Vector3 = field.positions[i]
		var dx: float = p.x - center.x
		var dz: float = p.z - center.z
		if dx * dx + dz * dz > r2:
			continue
		var key := Vector2i(roundi(p.x * 4.0), roundi(p.z * 4.0))
		if not columns.has(key):
			columns[key] = []
		(columns[key] as Array).append(i)
	var out := PackedInt32Array()
	for key in columns:
		var list: Array = columns[key]
		list.sort_custom(func(a, b): return field.positions[a].y > field.positions[b].y)
		for k in mini(rows, list.size()):
			out.append(list[k])
	return out

## Um raio largo de `from` pela direção `dir`: tira níveis a todos os tijolos inimigos a menos de
## `radius` da linha (até `max_bricks`) e dano aos robôs que apanhar.
func sweep(caster, from: Vector3, dir: Vector3, length: float, radius: float, levels: int, kind: String, robot_damage: float, max_bricks: int = -1) -> int:
	var before: int = _earned(caster)
	var taken := 0
	var where := Vector3.ZERO
	var n := 0
	for f in enemy_fields(int(caster.team)):
		for i in f.alive_along(from, dir, length, radius):
			if max_bricks >= 0 and n >= max_bricks:
				break
			taken += strike_brick(caster, f, i, levels, kind, false)
			where += f.positions[i]
			n += 1
	for r in enemy_robots(int(caster.team)):
		var rel: Vector3 = r.global_position + Vector3(0, 0.9, 0) - from
		var t: float = rel.dot(dir)
		if t >= 0.0 and t <= length and (rel - dir * t).length() <= radius + 0.5:
			strike_robot(caster, r, robot_damage, from)
	if n > 0:
		show_coins(caster, where / float(n), _earned(caster) - before)
	return taken

func _earned(caster) -> int:
	return int(caster.kit.earned) if caster.get("kit") != null else 0

# ---------------------------------------------------------------- moeda à vista

## O número da moeda sobe de onde se partiu o tijolo (só para quem joga neste ecrã). Tiros
## seguidos no mesmo sítio somam-se num só número (+10, +20, +30…), em vez de se taparem.
func show_coins(caster, at: Vector3, amount: int) -> void:
	if amount > 0 and net != null and bool(caster.get("remote")):
		net.coins_for(caster, at, amount)
		return
	if amount <= 0 or not bool(caster.get("is_local")):
		return
	for near in _popups:
		if near.visible and float(near.get_meta("age")) < 0.45 and (near.get_meta("at") as Vector3).distance_to(at) < 1.6:
			var total: int = int(near.get_meta("amount")) + amount
			near.set_meta("amount", total)
			near.text = "+%d" % total
			near.font_size = _popup_size(total)
			near.set_meta("age", 0.1)
			coins_shown.emit(amount)
			return
	var label: Label3D = _take(_popups, "popup")
	label.set_meta("at", at)
	label.set_meta("amount", amount)
	label.text = "+%d" % amount
	label.font_size = _popup_size(amount)
	label.global_position = at + Vector3(randf_range(-0.45, 0.45), randf_range(0.3, 0.7), randf_range(-0.45, 0.45))
	label.set_meta("from", label.global_position)
	label.set_meta("age", 0.0)
	label.visible = true
	coins_shown.emit(amount)

## O número do dano, de onde o tiro bateu (branco; amarelo e maior se foi na cabeça; laranja num
## bicho do MATA-MATA).
func show_damage(caster, at: Vector3, amount: float, crit: bool, mob: bool = false) -> void:
	if not bool(caster.get("is_local")) or amount < 0.5:
		return
	var label: Label3D = _take(_numbers, "number")
	label.text = str(int(round(amount)))
	label.font_size = 58 if crit else 46
	label.global_position = at + Vector3(randf_range(-0.2, 0.2), 0.25, randf_range(-0.2, 0.2))
	label.set_meta("from", label.global_position)
	label.set_meta("age", 0.0)
	label.set_meta("crit", crit)
	label.set_meta("mob", mob)
	label.visible = true

static func _popup_size(amount: int) -> int:
	return 64 if amount < 100 else (80 if amount < 1000 else 96)

# ---------------------------------------------------------------- o rasto dos tiros

## Rasto de um tiro de a a b, que desvanece em `life` segundos.
func tracer(a: Vector3, b: Vector3, color: Color, width: float = 0.04, life: float = 0.09) -> void:
	if a.distance_to(b) < 0.05:
		return
	var mi: MeshInstance3D = _take(_tracers, "tracer")
	mi.transform = segment(a, b, width)
	mi.set_meta("width", width)
	mi.set_meta("a", a)
	mi.set_meta("b", b)
	mi.set_meta("life", life)
	mi.set_meta("age", 0.0)
	mi.set_meta("color", color)
	(mi.material_override as StandardMaterial3D).albedo_color = color
	mi.visible = true

## Transformação que estica um cilindro de 1 m de a a b com a grossura `width`.
static func segment(a: Vector3, b: Vector3, width: float) -> Transform3D:
	var d: Vector3 = b - a
	var length: float = maxf(d.length(), 0.001)
	var y: Vector3 = d / length
	var x: Vector3 = y.cross(Vector3.UP)
	if x.length() < 0.01:
		x = y.cross(Vector3.RIGHT)
	x = x.normalized()
	var z: Vector3 = x.cross(y).normalized()
	return Transform3D(Basis(x * width, y * length, z * width), (a + b) * 0.5)

func _process(dt: float) -> void:
	for mi in _tracers:
		if not mi.visible:
			continue
		var age: float = float(mi.get_meta("age")) + dt
		mi.set_meta("age", age)
		var k: float = 1.0 - age / float(mi.get_meta("life"))
		if k <= 0.0:
			mi.visible = false
			continue
		mi.transform = segment(mi.get_meta("a"), mi.get_meta("b"), float(mi.get_meta("width")) * (0.4 + 0.6 * k))
		(mi.material_override as StandardMaterial3D).albedo_color = (mi.get_meta("color") as Color) * k
	for label in _numbers:
		if not label.visible:
			continue
		var n_age: float = float(label.get_meta("age")) + dt
		label.set_meta("age", n_age)
		if n_age >= 0.7:
			label.visible = false
			continue
		label.global_position = (label.get_meta("from") as Vector3) + Vector3(0, 0.9 * (1.0 - pow(1.0 - n_age / 0.7, 2.0)), 0)
		var na: float = clampf((0.7 - n_age) / 0.25, 0.0, 1.0)
		var tint: Color = CRIT_COLOR if bool(label.get_meta("crit")) else (MOB_COLOR if bool(label.get_meta("mob", false)) else Color(1, 1, 1))
		label.modulate = Color(tint, na)
		label.outline_modulate = Color(0, 0, 0, 0.85 * na)
		label.scale = Vector3.ONE * (1.0 + 0.5 * maxf(0.0, 1.0 - n_age / 0.12))
	for label in _popups:
		if not label.visible:
			continue
		var age: float = float(label.get_meta("age")) + dt
		label.set_meta("age", age)
		if age >= 1.0:
			label.visible = false
			continue
		label.global_position = (label.get_meta("from") as Vector3) + Vector3(0, 1.3 * (1.0 - pow(1.0 - age, 2.0)), 0)
		var a: float = clampf((1.0 - age) / 0.4, 0.0, 1.0)
		label.modulate = Color(COIN_COLOR, a)
		label.outline_modulate = Color(0.1, 0.06, 0.0, a)

# ---------------------------------------------------------------- interno

func _take(pool: Array, key: String):
	var i: int = int(_next.get(key, 0))
	_next[key] = (i + 1) % pool.size()
	return pool[i]

func _make_tracer() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _cylinder
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.disable_receive_shadows = true
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi

func _make_popup() -> Label3D:
	var label := Label3D.new()
	label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.fixed_size = true      # o mesmo tamanho no ecrã, perto ou longe: lê-se sempre
	label.pixel_size = 0.0011
	label.font = UiKit.title_font()
	label.font_size = 64
	label.outline_size = 14
	label.modulate = COIN_COLOR
	label.outline_modulate = Color(0.1, 0.06, 0.0)
	label.render_priority = 10
	label.outline_render_priority = 9
	label.visible = false
	add_child(label)
	return label
