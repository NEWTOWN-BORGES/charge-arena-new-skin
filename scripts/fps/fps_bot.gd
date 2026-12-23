extends Node
## O rival: ouve, procura, esconde-se, espreita, dispara em rajadas, recarrega tapado, atira granadas a quem se esconde e foge para
## o fumo. Usa os mesmos comandos que tu (wish) e só sabe o que viu ou ouviu.

const Rules = preload("res://scripts/fps/fps_rules.gd")
const Grenade = preload("res://scripts/fps/fps_grenade.gd")

# [reação, erro da mira (rad), velocidade da mira, rajada, quanto se expõe]
const LEVELS := [[0.55, 0.050, 5.0, 4, 0.9], [0.36, 0.030, 7.5, 6, 0.7], [0.22, 0.017, 11.0, 9, 0.55]]

var me
var foe
var duel
var map
var level := 1
var mood := "procura"                # procura, luta, tapado, foge
var known := Vector3.ZERO            # onde julga que estás
var known_age := 99.0
var seeing := 0.0                    # há quanto tempo te vê
var goal := Vector3.ZERO
var route := PackedVector3Array()
var _leg := 0
var _think := 0.0
var _hold := 0.0
var _burst := 0.0
var _rest := 0.0
var _slip := Vector2.ZERO
var _slip_goal := Vector2.ZERO
var _slip_in := 0.0
var _strafe := 0.0
var _strafe_in := 0.0
var _peek := 0
var _bomb := 0.0
var _toss_in := 6.0
var _stuck := 0.0
var _last := Vector3.ZERO
var _seen := false
var _dice := RandomNumberGenerator.new()

func setup(p_me, p_foe, p_duel, p_level: int) -> void:
	me = p_me
	foe = p_foe
	duel = p_duel
	map = duel.map
	level = clampi(p_level, 0, 2)
	_dice.randomize()

func fresh() -> void:
	mood = "procura"
	known = Vector3.ZERO
	known_age = 99.0
	seeing = 0.0
	route = PackedVector3Array()
	_think = _dice.randf_range(0.0, 0.3)
	_toss_in = _dice.randf_range(5.0, 11.0)
	_bomb = 0.0
	_hold = 0.0

## Ouviu um tiro, um passo a correr, uma queda.
func hear(at: Vector3, loud: float) -> void:
	var far: float = me.global_position.distance_to(at)
	if far > loud or seeing > 0.0:
		return
	var blur := far * 0.10
	known = at + Vector3(_dice.randf_range(-blur, blur), 0, _dice.randf_range(-blur, blur))
	known_age = minf(known_age, 0.5)

func hit_from(at: Vector3) -> void:
	known = at
	known_age = 0.0
	if mood != "luta" or me.health < 45.0:
		_think = 0.0

func _physics_process(dt: float) -> void:
	if me == null or not me.alive or duel.frozen:
		return
	var wish = me.wish
	var numbers: Array = LEVELS[level]
	known_age += dt
	_toss_in -= dt
	_see(dt, numbers)
	_think -= dt
	if _think <= 0.0:
		_think = 0.22
		_decide()
	_walk(dt, wish)
	_aim(dt, wish, numbers)
	_shoot(dt, wish, numbers)
	_grenades(dt, wish)

func _see(dt: float, numbers: Array) -> void:
	_seen = false
	if foe.alive:
		var to: Vector3 = foe.chest() - me.eye()
		var wide: float = me.look_basis().z.angle_to(-to)
		if to.length() < 70.0 and (wide < 1.05 or (to.length() < 4.0 and wide < 2.0)):
			_seen = map.clear(me.eye(), foe.eye()) or map.clear(me.eye(), foe.chest())
	if _seen:
		seeing += dt
		if seeing > float(numbers[0]) * 0.5:
			known = foe.global_position
			known_age = 0.0
	else:
		seeing = maxf(seeing - dt * 2.5, 0.0)

func _decide() -> void:
	var weak: bool = me.health < 38.0
	var empty: bool = me.gun.ammo < 7 or me.gun.reload_t > 0.0
	var fight: bool = known_age < 1.2
	if fight and (weak or (empty and seeing <= 0.0)) and mood != "foge":
		mood = "foge"
		_hide()
		if weak and me.smokes > 0 and seeing > 0.0 and _dice.randf() < 0.5:
			_bomb = 0.5
			wish_throw("smoke")
	elif mood == "foge":
		if arrived():
			mood = "tapado"
			_hold = 2.2 if weak else 1.0
			if me.gun.ammo < 20:
				me.wish.reload()
	elif seeing > float(LEVELS[level][0]) * 0.6:
		if mood != "luta":
			mood = "luta"
			_hold = _dice.randf_range(0.7, 1.8)
			if _dice.randf() > float(LEVELS[level][4]):
				_hide()
	elif mood == "luta":
		if known_age > 1.6:
			mood = "tapado"
			_hold = _dice.randf_range(0.4, 1.8)
	elif mood == "tapado":
		_hold -= 0.22
		if me.gun.ammo < 14 and me.gun.reload_t <= 0.0:
			me.wish.reload()
		if _hold <= 0.0 and me.gun.reload_t <= 0.0 and me.health > 60.0:
			mood = "procura"
			route = PackedVector3Array()
	if mood == "procura" and arrived():
		_seek()

## Para onde ir procurar: ao pé de onde te viu ou ouviu, por um lado que não seja o mais direto; senão, um sítio com vista.
func _seek() -> void:
	var to := Vector3.ZERO
	if known_age < 9.0:
		var a := _dice.randf() * TAU
		to = known + Vector3(cos(a), 0, sin(a)) * _dice.randf_range(1.5, 6.0)
	elif not map.spots.is_empty():
		var best := -INF
		for k in 9:
			var s: Array = map.spots[_dice.randi() % map.spots.size()]
			var worth: float = -me.global_position.distance_to(s[0]) * 0.25 - absf(s[0].x) * 0.2 + _dice.randf() * 8.0 + (3.0 if s[0].y > 2.0 else 0.0)
			if worth > best:
				best = worth
				to = s[0]
	_go(map.near(to))

## O esconderijo mais à mão de onde não me vês.
func _hide() -> void:
	var from := known
	var best := INF
	var pick := Vector3.ZERO
	var tries := 0
	var mine: Vector3 = me.global_position
	var near := []
	for s in map.spots:
		var far: float = mine.distance_to(s[0])
		if far > 15.0:
			continue
		var side: int = map.side_of(from - s[0])
		if int(s[1]) >> side & 1 == 0:
			continue
		near.append([far + (0.0 if int(s[2]) >> side & 1 else 2.5) + maxf(6.0 - from.distance_to(s[0]), 0.0) * 1.5, s[0]])
	near.sort_custom(func(a, b): return a[0] < b[0])
	for item in near:
		tries += 1
		if tries > 7:
			break
		if map.ray(from + Vector3(0, 1.5, 0), item[1] + Vector3(0, 0.9, 0)).is_empty():
			continue
		if item[0] < best:
			best = item[0]
			pick = item[1]
	if best < INF:
		_go(pick)

func _go(to: Vector3) -> void:
	goal = to
	route = map.path(me.global_position, to)
	_leg = 1

func arrived() -> bool:
	return route.is_empty() or _leg >= route.size()

func _walk(dt: float, wish) -> void:
	var here: Vector3 = me.global_position
	var move := Vector3.ZERO
	while _leg < route.size() and Vector2(route[_leg].x - here.x, route[_leg].z - here.z).length() < 0.35:
		_leg += 1
	if not arrived():
		move = route[_leg] - here
		move.y = 0.0
		move = move.normalized()
		_stuck = _stuck + dt if here.distance_to(_last) < 0.6 * dt else 0.0
		if _stuck > 0.5:
			_stuck = 0.0
			wish.jump()
			_go(map.near(here + Vector3(_dice.randf_range(-3, 3), 0, _dice.randf_range(-3, 3))))
	_last = here
	if mood == "luta":
		# Anda de lado enquanto dispara: não é um boneco.
		_strafe_in -= dt
		if _strafe_in <= 0.0:
			_strafe_in = _dice.randf_range(0.35, 1.1)
			_strafe = [-1.0, 1.0, 1.0, -1.0, 0.0][_dice.randi() % 5]
			if _dice.randf() < 0.12:
				wish.jump()
			wish.low = _dice.randf() < 0.22 and seeing > 0.0
		if arrived():
			move = me.look_basis().x * _strafe
			var ahead: Dictionary = map.ray(here + Vector3(0, 0.5, 0), here + Vector3(0, 0.5, 0) + move * 0.9)
			if not ahead.is_empty():
				_strafe = -_strafe
	elif mood == "tapado":
		wish.low = true
	else:
		wish.low = false
	var local: Vector3 = Basis(Vector3.UP, me.yaw).inverse() * move
	wish.move = Vector2(local.x, -local.z)
	wish.run = move.length() > 0.1 and (mood == "foge" or (mood == "procura" and (known_age > 3.5 or known.distance_to(here) > 14.0)))
	wish.lean = 0.0
	if mood == "tapado" and _hold < 0.9 and known_age < 6.0:
		var right: Vector3 = Basis(Vector3.UP, me.yaw).x
		wish.lean = signf((known - here).cross(Vector3.UP).dot(-right) + 0.01)

func _aim(dt: float, wish, numbers: Array) -> void:
	_slip_in -= dt
	if _slip_in <= 0.0:
		_slip_in = _dice.randf_range(0.18, 0.5)
		var wide: float = numbers[1] * (1.7 if foe.flat_speed() > 5.0 else 1.0) * (2.4 if seeing < 0.8 else 1.0)
		_slip_goal = Vector2(_dice.randfn(), _dice.randfn() * 0.7) * wide
	_slip = _slip.lerp(_slip_goal, minf(dt * 5.0, 1.0))
	var at := Vector3.ZERO
	if seeing > 0.0:
		at = foe.chest() + foe.velocity * 0.03
	elif known_age < 7.0:
		at = known + Vector3(0, 1.3, 0)
	elif not arrived():
		at = me.eye() + (route[mini(_leg + 1, route.size() - 1)] - me.global_position).normalized() * 4.0
	else:
		at = me.eye() + me.ahead().rotated(Vector3.UP, sin(Time.get_ticks_msec() * 0.0011) * 0.9)
	var to: Vector3 = at - me.eye()
	if to.length() < 0.05:
		return
	var yaw := atan2(-to.x, -to.z) + _slip.x
	var pitch := atan2(to.y, Vector2(to.x, to.z).length()) + _slip.y
	var quick: float = numbers[2] * (1.0 if seeing > 0.0 else 0.6)
	var turn := wrapf(yaw - me.yaw, -PI, PI)
	var most := quick * 0.75 * dt
	wish.look(Vector2(-clampf(turn * minf(quick * dt, 1.0), -most, most), -clampf((pitch - me.pitch) * minf(quick * dt, 1.0), -most, most)))
	wish.aim = seeing > 0.35 and to.length() > 9.0 and mood != "foge"

func _shoot(dt: float, wish, numbers: Array) -> void:
	_rest -= dt
	var ready: bool = seeing > float(numbers[0]) and _seen
	if ready and _rest <= 0.0 and _burst <= 0.0:
		var to: Vector3 = foe.chest() - me.eye()
		if me.aim_way().angle_to(to) < maxf(0.10, 0.9 / maxf(to.length(), 1.0)):
			_burst = Rules.GAP * _dice.randf_range(0.6, 1.3) * float(numbers[3]) * (2.0 if to.length() < 7.0 else 1.0)
	if _burst > 0.0:
		_burst -= dt
		wish.fire = true
		if _burst <= 0.0:
			_rest = _dice.randf_range(0.12, 0.45) * (2.0 - level * 0.5)
	else:
		wish.fire = false

func wish_throw(kind: String) -> void:
	me.wish.throwing = kind

func _grenades(dt: float, wish) -> void:
	if _bomb > 0.0:
		_bomb -= dt
		if _bomb <= 0.0:
			wish.throwing = ""
		return
	# Sabe onde estás mas não te vê: uma granada tira-te de lá.
	if _toss_in <= 0.0 and me.frags > 0 and seeing <= 0.0 and known_age < 5.0 and mood != "foge":
		var far: float = me.global_position.distance_to(known)
		if far > 6.5 and far < 21.0:
			var lands: PackedVector3Array = Grenade.path(map, me.throw_start(), me.throw_speed())
			var end: Vector3 = lands[lands.size() - 1]
			var miss := far - Vector2(end.x - me.global_position.x, end.z - me.global_position.z).length()
			me.wish.look(Vector2(0, clampf(-miss * 0.05, -0.06, 0.06)))
			if absf(miss) < 3.0 or me.pitch > 0.6:
				_toss_in = _dice.randf_range(9.0, 16.0)
				_bomb = 0.35
				wish.throwing = "frag"
