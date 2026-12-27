extends SceneTree
# Combos (combos.gd): the beat they are pressed on, what each pair adds, by whichever order, the third link, and what the new and
# remade powers do on their own.
const Rules = preload("res://scripts/gameplay/arena_rules.gd")
const Powers = preload("res://scripts/gameplay/powers.gd")
const Combos = preload("res://scripts/gameplay/combos.gd")
var failures := 0

func check(ok: bool, what: String) -> void:
	if ok:
		print("PASS: ", what)
	else:
		failures += 1
		push_error("FAIL: " + what)

func _initialize() -> void:
	run.call_deferred()

func playing(kit: Array, other: Array = ["blast", "air", ""]) -> Rules:
	var r = Rules.new()
	r.loadouts = [kit.duplicate(), other.duplicate()]
	r.reset_match()
	r.phase = "play"
	r.timer = 0.0
	for team in 2:
		r.powers[team].charge = [99, 99, 99]
	return r

func press(r, slot: int, team: int = 0, off: float = 0.0) -> bool:
	# On the beat of the frame closing on that key, or `off` seconds away from it.
	var frame: Dictionary = r.combo_beat(team, slot)
	if not frame.is_empty():
		var turn: float = float(frame.beat) + off
		if frame.chain:
			r.powers[team].chain_at = r.elapsed - turn
		else:
			r.powers[team].pressed[Combos.partner(frame.entry, r.key_id(team, slot))] = r.elapsed - turn
	return r.activate_power(team, slot)

func step(r, seconds: float) -> Array:
	var seen: Array = []
	for i in roundi(seconds * 60):
		r.step(1.0 / 60, [{"move": Vector2.ZERO, "fire": false}, {"move": Vector2.ZERO, "fire": false}])
		seen += r.events.duplicate()
		r.events.clear()
	return seen

func combos(r) -> Array:
	return r.events.filter(func(e): return e.kind == "combo").map(func(e): return e.id)

func health(r, team: int) -> int:
	return r.bricks.filter(func(b): return b.team == team).reduce(func(total, b): return total + b.hp, 0)

func run() -> void:
	# ------------------------------------------------ o catálogo
	var known: Array = Powers.all_ids() + Powers.ULTIMATES.map(func(e): return e.id) + Powers.BASIC_ULTIMATES.map(func(e): return e.id)
	check(Combos.LIST.all(func(c): return known.has(c.of[0]) and known.has(c.of[1]) and c.of[0] != c.of[1]), "Every combo is made of two powers that exist")
	check(Combos.LIST.map(func(c): return c.name).all(func(n): return Combos.LIST.filter(func(c): return c.name == n).size() == 1), "Every combo has its own name")
	var Skins = load("res://scripts/progression/skins.gd")
	for i in range(1, 12):
		var ultimate := String(Skins.CATALOG[i].ultimate)
		check(not Combos.with(ultimate).is_empty(), "%s has a signature combo (%s)" % [Skins.CATALOG[i].name, ultimate])
	check(Combos.of("rapid", "ghost") == Combos.of("ghost", "rapid") and not Combos.of("ghost", "rapid").is_empty(), "The order of the pair does not matter")
	check(not Combos.in_kit(Powers.STARTER_KIT).is_empty(), "The free starter kit already makes a combo")
	check(Powers.all_ids().all(func(id): return id == "echo" or not Combos.with(id).is_empty()), "Every power has at least one other half (ECO repeats them all)")
	check(Powers.index_of("slow") < 0 and Powers.index_of("echo") >= 0 and Powers.id_at(Powers.number_of("volley")) == "volley" and Powers.id_at(-1) == "", "The slow field is gone, ECO is in, and every power has a number")

	# ------------------------------------------------ o tempo certo
	var b = playing(["ghost", "rapid", ""])
	b.activate_power(0, 0)
	check(b.combo_beat(0, 1).get("since", -1.0) == 0.0 and b.combo_beat(0, 1).beat == Combos.beat(Combos.entry("ghost_rapid")), "The first key sets the frame going on the second")
	b.activate_power(0, 1)
	check(combos(b).is_empty() and b.powers[0].rapid_time > 0 and b.balls.all(func(x): return x.ghost), "Mashing the two is no combo: the pair still helps itself, and that is all")
	check(b.events.any(func(e): return e.kind == "combo_miss"), "and it says it was out of time")
	for case in [[0.0, 2, "on the dot"], [0.07, 2, "a hair late"], [-0.13, 1, "a little early"], [0.13, 1, "a little late"], [-0.25, 0, "early"], [0.25, 0, "late"]]:
		b = playing(["ghost", "rapid", ""])
		press(b, 0)
		b.events.clear()
		press(b, 1, 0, case[0])
		var made: Array = b.events.filter(func(e): return e.kind == "combo")
		check((made.is_empty() and case[1] == 0) or (made.size() == 1 and made[0].grade == case[1]), "Pressed %s: %s" % [case[2], ["no combo", "a combo", "PERFEITO"][case[1]]])
		if case[1] == 0:
			check(b.events.any(func(e): return e.kind == "combo_miss" and e.late == (case[0] > 0)), "and it says which way it missed")
	b = playing(["ghost", "rapid", ""])
	press(b, 0)
	step(b, Combos.beat(Combos.entry("ghost_rapid")) * 2.0 - 1.0 / 60)
	b.activate_power(0, 1)
	check(combos(b) == ["ghost_rapid"], "The frame closes again on every beat while the first one lasts")
	b = playing(["ghost", "rapid", ""])
	press(b, 0)
	var slow_back: float = b.powers[0].cool[0]
	press(b, 1)
	check(b.powers[0].cool[0] < slow_back * 0.65 and b.powers[0].cool[1] < b.power_wait(0, 1) * 0.65, "PERFEITO brings the two of them back sooner")
	# Cada acerto apressa o seguinte, até um máximo; uma falha volta ao princípio.
	b = playing(["ghost", "rapid", ""])
	var first_beat: float = Combos.beat(Combos.entry("ghost_rapid"))
	var paces: Array = []
	for go in 9:
		b.powers[0] = Rules.new_power_state()
		b.powers[0].charge = [99, 99, 99]
		press(b, 0)
		paces.append(float(b.combo_beat(0, 1).beat))
		press(b, 1)
	check(is_equal_approx(paces[0], first_beat) and paces[1] < paces[0] and paces[2] < paces[1] and b.combo_run[0] == 9, "Every combo made closes the next frame faster (%s)" % ", ".join(paces.map(func(x): return "%.2f" % x)))
	check(is_equal_approx(paces[8], paces[7]) and is_equal_approx(paces[8], first_beat * Combos.FASTEST), "up to a pace that a thumb can still hit (%.2f s)" % paces[8])
	check(Combos.LIST.all(func(c): return Combos.beat(c) * Combos.FASTEST >= 0.42), "no combo ever closes in less than four tenths of a second")
	b.powers[0] = Rules.new_power_state()
	b.powers[0].charge = [99, 99, 99]
	press(b, 0)
	var tight: Dictionary = b.combo_beat(0, 1)
	check(float(tight.good) < Rules.COMBO_GOOD and float(tight.good) >= Rules.COMBO_GOOD_LEAST and float(tight.perfect) >= Rules.COMBO_PERFECT_LEAST, "and the margin tightens with it, never below what is possible")
	press(b, 1, 0, 0.3)
	check(b.combo_run[0] == 0, "A press out of time starts over")
	var guest = playing(["ghost", "rapid", ""])
	guest.catch_up([{"kind": "combo_hit", "team": 0, "run": 3}])
	guest.activate_power(0, 0)
	check(is_equal_approx(float(guest.combo_beat(0, 1).beat), first_beat * Combos.haste(3)), "A guest's phone draws the same pace as the host judges")
	b.reset_match()
	check(b.combo_run == [0, 0], "and a new match begins slow")
	# A terceira.
	b = playing(["ghost", "rapid", "volley"])
	press(b, 0)
	press(b, 1)
	check(b.combo_beat(0, 2).get("chain", false) and b.can_activate_power(0, 2), "A combo opens the third key, on a beat of its own")
	b.events.clear()
	press(b, 2)
	check(b.events.any(func(e): return e.kind == "chain" and e.ids.size() == 3) and b.powers[0].ultimate_strength > 1.4, "COMBO x3: the ultimate comes out half as strong again")
	check(b.powers[0].cool[2] <= b.power_wait(0, 2) * 0.51 and not b.combo_beat(0, 2).get("chain", false), "and the whole kit comes back in half the time")
	b = playing(["ghost", "rapid", "volley"])
	press(b, 0)
	press(b, 1)
	b.events.clear()
	press(b, 2, 0, 0.3)
	check(not b.events.any(func(e): return e.kind == "chain") and is_equal_approx(b.powers[0].ultimate_strength, 1.0), "Out of time, it is just the ultimate")
	# O rival também tem de acertar.
	b = playing(["blast", "air", ""], ["ghost", "rapid", ""])
	b.ai_level = 2
	b.ai_profile = {"move": 1.0, "fire_gap": 0.2, "dodge": false, "combo_skill": 1.0}
	b.activate_power(1, 0)
	var rival := {"move": 1.0, "combo_skill": 1.0}
	check(b.ai_combo(rival) < 0, "The rival waits for the beat")
	b.powers[1].pressed["ghost"] = b.elapsed - Combos.beat(Combos.entry("ghost_rapid"))
	check(b.ai_combo(rival) == 1, "and presses on it")
	b.ai_level = 1
	b.ai_next_combo = 0.0
	check(b.ai_combo(rival) < 0, "Below the hard level it does not know the trick")

	# ------------------------------------------------ quando sai um combo
	var r = playing(["ghost", "rapid", ""])
	press(r, 0)
	check(r.combo_ready(0, 1).get("id", "") == "ghost_rapid", "With the ghost rounds up, the machine gun would close a combo")
	press(r, 1)
	check(combos(r) == ["ghost_rapid"] and r.powers[0].rapid_time > Rules.RAPID_SECONDS, "RAJADA FANTASMA: the burst is longer")
	var burst := step(r, 2.0).filter(func(e): return e.kind == "shot" and e.power == 2).size()
	check(burst >= Rules.RAPID_ROUNDS + 5, "Sixteen rounds instead of ten (%d)" % burst)
	r = playing(["rapid", "ghost", ""])
	press(r, 0)
	step(r, 0.3)
	check(press(r, 1) and combos(r) == ["ghost_rapid"] and r.balls.all(func(b): return b.ghost), "By the other order too: the rounds already flying turn into ghosts")
	r = playing(["laser", "blast", ""])
	press(r, 0)
	check(not r.can_activate_power(0, 1), "What makes no combo still waits its turn")
	r = playing(["weld", "rebuild", ""])
	press(r, 0)
	r.events.clear()
	step(r, Combos.WINDOW + 0.5)
	press(r, 1)
	check(combos(r).is_empty(), "Too late: after %.0f seconds the pair is just two powers" % Combos.WINDOW)

	# ------------------------------------------------ as abilidades que valiam pouco
	r = playing(["ricochet", "sniper", ""])
	press(r, 0)
	var skip: Dictionary = r.balls.back()
	var struck: Dictionary = r.bricks.filter(func(b): return b.team == 1)[0]
	skip.p = struck.p + Vector2(0, 0.9)
	skip.v = Vector2(0, -Rules.BALL_SPEED)
	var before_skip: int = health(r, 1)
	step(r, 0.1)
	check(health(r, 1) < before_skip and r.balls.any(func(b): return int(b.get("hops", 0)) >= 1), "RICOCHETE: the round jumps off the brick instead of dying on it")
	r = playing(["sniper", "blast", ""])
	press(r, 0)
	var straight: Dictionary = r.balls.back()
	var column: Array = r.bricks.filter(func(b): return b.team == 1)
	column.sort_custom(func(a, b): return absf(a.p.x) + absf(a.p.y) * 0.01 < absf(b.p.x) + absf(b.p.y) * 0.01)
	straight.p = Vector2(column[0].p.x, 0.0)
	straight.v = Vector2(0, -Rules.BALL_SPEED * Rules.SNIPER_SPEED)
	# (Worn bricks: a whole one takes the five lives of the shot by itself.)
	for brick in column:
		brick.hp = 3
	var before_shot: int = health(r, 1)
	step(r, 0.5)
	check(before_shot - health(r, 1) > 3, "CERTEIRO: what the first brick does not need goes into the one behind (%d)" % (before_shot - health(r, 1)))
	r = playing(["acid", "blast", ""])
	press(r, 0)
	var eaten: int = r.bricks.find_custom(func(b): return b.team == 1)
	r.damage_brick(eaten, 1, 0, r.bricks[eaten].p)
	step(r, Rules.ACID_BITE_AFTER + 0.2)
	check(r.bricks[eaten].hp == r.brick_lives - 2, "ACIDO: two seconds later the acid takes a life of its own")

	# ------------------------------------------------ os três das abilidades que não tinham par
	r = playing(["stun", "magnet", ""])
	press(r, 0)
	press(r, 1)
	check(combos(r) == ["stun_magnet"] and r.balls.filter(func(b): return b.get("swarm", false)).size() == Rules.STORM_ROUNDS, "TEMPESTADE MAGNETICA: eight hunters leave the pulse")
	r = playing(["freeze", "drain", ""], ["blast", "air", "meteors"])
	press(r, 0)
	press(r, 1)
	check(combos(r) == ["freeze_drain"] and r.powers[1].freeze_time > Rules.FREEZE_SECONDS and r.powers[1].charge[2] == 99 - Rules.DRAIN_STEAL * 2, "HIBERNACAO: a longer frost and twice the theft")
	r = playing(["dome", "weld", ""])
	for brick in r.bricks:
		if brick.team == 0:
			brick.hp = 1
	var worn: int = health(r, 0)
	press(r, 0)
	press(r, 1)
	step(r, Rules.DOME_SECONDS)
	check(health(r, 0) >= worn * 3, "ESTUFA: the wall is whole again before the dome comes down (%d -> %d)" % [worn, health(r, 0)])

	# ------------------------------------------------ o laser
	r = playing(["laser", "ghost", ""])
	r.barriers = [{"a": Vector2(-6, 0), "b": Vector2(6, 0)}]
	r.obstacles = []
	r.players[0].angle = -0.34
	r.players[0].p = Rules.track_position(0, -0.34)
	var before := health(r, 1)
	press(r, 0)
	step(r, 1.0)
	check(health(r, 1) == before, "On its own, the laser dies on the first barrier")
	check(Vector2(r.laser_path(r.players[0].p, r.forward_direction(0, -0.34), 0)[1]).y > -0.1, "and the beam is drawn only as far as that")
	press(r, 1)
	check(combos(r).has("ghost_laser") or r.combo_on(0, "ghost_laser"), "LASER ESPECTRAL with the ghost rounds, the lance already lit")
	step(r, 1.0)
	check(health(r, 1) < before, "and now it goes through the barrier")
	r = playing(["laser", "pierce", ""])
	r.barriers = []
	r.obstacles = []
	r.players[0].angle = -0.34
	r.players[0].p = Rules.track_position(0, -0.34)
	var line: Array = r.laser_bricks(0, r.players[0].p, r.forward_direction(0, -0.34) * 30.0)
	press(r, 0)
	var bitten: int = r.events.filter(func(e): return e.kind in ["brick", "brick_hit"]).size()
	check(line.size() > Rules.LASER_DEPTH and bitten == Rules.LASER_DEPTH, "The lance burns two bricks deep (%d in line)" % line.size())
	r = playing(["pierce", "laser", ""])
	r.barriers = []
	r.obstacles = []
	r.players[0].angle = -0.34
	r.players[0].p = Rules.track_position(0, -0.34)
	press(r, 0)
	press(r, 1)
	bitten = r.events.filter(func(e): return e.kind in ["brick", "brick_hit"]).size()
	check(bitten == line.size() and combos(r) == ["pierce_laser"], "LANCA: with piercing, the whole line (%d)" % bitten)

	# ------------------------------------------------ as novas
	r = playing(["echo", "rapid", "volley"])
	check(not r.can_activate_power(0, 0), "ECO has nothing to repeat at the start")
	press(r, 1)
	step(r, 2.0)
	r.balls.clear()
	check(press(r, 0) and is_equal_approx(r.powers[0].rapid_time, Rules.RAPID_SECONDS * 0.5), "ECO repeats the last power at half strength")
	step(r, 1.0)
	press(r, 2)
	var rockets := step(r, 4.5).filter(func(e): return e.kind == "missile_launch").size()
	r.powers[0].cool[0] = 0.0
	press(r, 0)
	var again := step(r, 3.5).filter(func(e): return e.kind == "missile_launch").size()
	check(rockets == Rules.MISSILE_COUNT and again == Rules.times(Rules.MISSILE_COUNT, Rules.ECHO_STRENGTH), "and an ultimate too: %d missiles, then %d" % [rockets, again])
	r = playing(["drone", "air", ""])
	press(r, 0)
	press(r, 1)
	check(r.balls.size() == Rules.AIR_PELLETS * 2, "The drone throws the same fan from the other side (%d rounds)" % r.balls.size())
	r = playing(["drone", "sniper", ""])
	r.players[0].angle = 0.5
	r.players[0].p = Rules.track_position(0, 0.5)
	press(r, 0)
	press(r, 1)
	check(r.balls.size() == 2 and is_equal_approx(r.balls[0].v.length(), r.balls[1].v.length()) and r.balls[0].p.x * r.balls[1].p.x < 0 and r.balls[1].damage == Rules.SNIPER_DAMAGE, "Its copy is the real round: same speed, same damage, mirrored place")
	r = playing(["acid", "blast", ""])
	press(r, 0)
	var target: int = r.bricks.find(r.bricks.filter(func(b): return b.team == 1)[0])
	r.damage_brick(target, 1, 0, r.bricks[target].p)
	var once: int = r.bricks[target].hp
	r.damage_brick(target, 1, 0, r.bricks[target].p)
	check(once == Rules.BRICK_LIVES - 1 and r.bricks[target].hp == maxi(0, once - 2), "ACIDO: the first hit eats the brick, the second takes double")
	r = playing(["immune", "blast", ""], ["freeze", "blast", ""])
	press(r, 0, 1)
	check(r.powers[0].freeze_time > 0 and press(r, 0) and r.powers[0].freeze_time == 0, "ADRENALINA works frozen, and clears the frost")
	r.shoot(0)
	check(r.players[0].cooldown < Rules.FIRE_INTERVAL * 0.6, "and the pilot fires faster (%.2f s)" % r.players[0].cooldown)

	# ------------------------------------------------ um a um, os outros combos entre abilidades
	r = playing(["blast", "air", ""])
	r.barriers = []
	press(r, 0)
	press(r, 1)
	check(combos(r) == ["air_blast"] and r.balls.filter(func(b): return b.get("burst", false)).size() == Rules.AIR_PELLETS, "FOGO DE ARTIFICIO: the five rounds of the fan carry a blast")
	r = playing(["air", "blast", ""])
	r.barriers = []
	press(r, 0)
	press(r, 1)
	check(r.balls.back().get("fan", false), "and thrown second, it is the shell that opens into a fan")
	r = playing(["ghost", "sniper", ""], ["mirror", "blast", ""])
	press(r, 0)
	press(r, 1)
	press(r, 0, 1)
	var shot: Dictionary = r.balls.back()
	target = r.bricks.find(r.bricks.filter(func(b): return b.team == 1)[0])
	before = health(r, 1)
	shot.p = r.bricks[target].p + Vector2(0, 1.0)
	shot.v = Vector2(0, -Rules.BALL_SPEED)
	r.advance_ball(shot, 0.08)
	check(shot.get("spectral", false) and shot.owner == 0 and health(r, 1) < before, "BALA DO ALEM: not even the mirror turns it back")
	r = playing(["magnet", "rapid", ""])
	press(r, 0)
	press(r, 1)
	step(r, 0.4)
	check(not r.balls.is_empty() and r.balls.all(func(b): return b.get("swarm", false)), "ENXAME: every round of the burst hunts")
	r = playing(["magnet", "ricochet", ""])
	press(r, 0)
	press(r, 1)
	check(r.balls.back().get("cue", false), "BILHAR: the round carries the cue")
	var cue: Dictionary = r.balls.back()
	cue.p = Vector2(Rules.side_x(r.map.outline) - 0.25, 0.5)
	cue.v = Vector2(1, -0.2).normalized() * Rules.BALL_SPEED
	r.balls = [cue]
	r.advance_ball(cue, 0.05)
	check(cue.bounces > -Rules.RICOCHET_EXTRA and r.bricks.any(func(b): return b.alive and b.team == 1 and absf(cue.v.angle_to(b.p - cue.p)) < 0.03), "and off the cushion it goes straight at a brick")
	r = playing(["magnet", "mortar", ""])
	press(r, 0)
	press(r, 1)
	var falls := step(r, 2.0).filter(func(e): return e.kind == "mortar").size()
	check(falls == 3, "BOMBARDEAMENTO: three shells (%d)" % falls)
	r = playing(["pierce", "blast", ""])
	press(r, 0)
	press(r, 1)
	r.explode(r.balls.back())
	check(r.events.back().kind == "explosion" and r.events.back().radius > Rules.EXPLOSION_RADIUS * 1.4, "CARGA OCA: a wider blast")
	r = playing(["freeze", "sniper", ""])
	press(r, 0)
	press(r, 1)
	shot = r.balls.back()
	shot.p = r.players[1].p + Vector2(0, 1.0)
	shot.v = Vector2(0, -Rules.BALL_SPEED)
	r.advance_ball(shot, 0.1)
	check(is_equal_approx(r.players[1].stun, Rules.ICE_STUN), "QUEBRA-GELO: the frozen rival stays down three seconds (%.1f)" % r.players[1].stun)
	r = playing(["mirror", "walls", ""])
	press(r, 0)
	press(r, 1)
	var slab: Dictionary = r.wall_slabs[0][0]
	var back := {"id": 90, "owner": 1, "p": Vector2((slab.a.x + slab.b.x) * 0.5, slab.a.y - 1.0), "v": Vector2(0, Rules.BALL_SPEED), "bounces": 0, "boosted": false, "damage": 1, "ttl": 3.0, "power": 0, "ghost": false}
	r.balls = [back]
	r.advance_ball(back, 0.08)
	check(back.owner == 0 and back.boosted and back.v.y < 0, "SALA DE ESPELHOS: the raised wall hands the round back, turbocharged")
	r = playing(["sponge", "thorns", ""])
	press(r, 0)
	press(r, 1)
	var hp: int = r.players[1].hp
	r.absorb_ball({"owner": 1, "p": Vector2.ZERO}, 0)
	check(r.players[1].hp == hp - 1, "CATO: a swallowed round costs its pilot a life")
	r = playing(["weld", "rebuild", ""])
	press(r, 0)
	press(r, 1)
	check(r.bricks.filter(func(b): return b.team == 0 and b.hp == Rules.BRICK_LIVES + 1).size() == Rules.MASTER_BRICKS, "OBRA-PRIMA: the fourteen weakest bricks gain a life")
	r = playing(["immune", "rapid", ""])
	press(r, 0)
	press(r, 1)
	burst = step(r, 3.0).filter(func(e): return e.kind == "shot" and e.power == 2).size()
	check(burst >= Rules.RAPID_ROUNDS * 2 - 1, "FRENESIM: twice the rounds (%d)" % burst)
	r = playing(["drone", "laser", ""])
	press(r, 0)
	press(r, 1)
	step(r, 0.1)
	r.fire_laser(0)
	check(r.events.filter(func(e): return e.kind == "laser").size() == 2, "FOGO CRUZADO: two beams")
	r = playing(["acid", "rapid", ""])
	press(r, 0)
	press(r, 1)
	r.damage_brick(target, 1, 0, r.bricks[target].p)
	check(r.bricks[target].acid == INF, "CHUVA ACIDA: eaten until the round is over")

	# ------------------------------------------------ e os das ultimates
	var landed := func(id: String, with: String, first: bool) -> Array:
		# `first`: the power goes in before the ultimate; otherwise while it glows.
		var m = playing([with, "air" if with == "blast" else "blast", id], ["blast", "air", ""])
		m.barriers = []
		if true:
			if first:
				press(m, 0)
				step(m, 0.05)
		press(m, 2)
		if not first:
			step(m, 0.5)
			press(m, 0)
		var seen: Array = m.events.duplicate()
		m.events.clear()
		return [m, seen + step(m, 5.0)]
	for pair in [["sun_beam", "rapid"], ["meteors", "magnet"], ["thunder", "emp"], ["singularity", "rapid"], ["sentries", "ghost"], ["bloom", "thorns"], ["plunder", "thorns"],
			["surge", "magnet"], ["volley", "cluster"], ["plating", "mirror"], ["b_forge", "pierce"], ["sun_ray", "laser"],
			["sun_ray", "blast"], ["sun_beam", "ghost"], ["meteors", "cluster"], ["thunder", "rapid"], ["singularity", "magnet"], ["sentries", "rapid"], ["bloom", "rebuild"],
			["plunder", "drain"], ["surge", "rapid"], ["volley", "magnet"], ["plating", "thorns"], ["b_forge", "cluster"]]:
		var id: String = Combos.of(pair[0], pair[1]).id
		for first in [true, false]:
			var got: Array = landed.call(pair[0], pair[1], first)
			var said: int = got[1].filter(func(e): return e.kind == "combo" and e.id == id).size()
			check(said == 1, "%s, the power %s (%d)" % [Combos.entry(id).name, "first" if first else "while the ultimate glows", said])
	var rain: Array = landed.call("meteors", "magnet", true)
	check(rain[1].filter(func(e): return e.kind == "meteor").size() == Rules.METEOR_COUNT + 6, "CHUVA DE ESTRELAS: six more meteors")
	rain = landed.call("sun_beam", "rapid", false)
	check(rain[1].filter(func(e): return e.kind == "sun_ray").size() == 5, "RAIO CONTINUO: five bites (%d)" % rain[1].filter(func(e): return e.kind == "sun_ray").size())
	rain = landed.call("sun_ray", "laser", true)
	check(rain[1].filter(func(e): return e.kind == "sun_ray" and e.width > Rules.SUN_RAY_HALF_WIDTH * 1.35).size() == 3, "DOIS SOIS: a wider ray")
	rain = landed.call("sentries", "ghost", true)
	check(rain[0].turrets.all(func(t): return t.ghost), "NINHO FANTASMA: the miniguns fire ghost rounds")
	rain = landed.call("plunder", "thorns", true)
	check(rain[0].bricks.filter(func(b): return b.team == 1 and b.alive).any(func(b): return b.hp == Rules.BRICK_LIVES - 1), "PRESENTE ENVENENADO: the rival's new wall is a life short")
	rain = landed.call("volley", "cluster", true)
	check(rain[1].filter(func(e): return e.kind == "missile").size() == Rules.MISSILE_COUNT, "CHUVA DE ESTILHACOS keeps its four missiles")
	rain = landed.call("sun_ray", "blast", true)
	check(rain[1].filter(func(e): return e.kind == "meteor").size() == 3, "SOL EXPLOSIVO: three meteors")
	rain = landed.call("sun_beam", "ghost", true)
	check(rain[1].filter(func(e): return e.kind == "sun_ray").all(func(e): return e.width > Rules.SUN_BEAM_HALF_WIDTH * 1.3), "AURORA: a wider beam")
	rain = landed.call("thunder", "rapid", true)
	var bolts: Array = rain[1] + step(rain[0], 1.5)          # os raios contam-se, não o relógio: os últimos caem depois
	check(bolts.filter(func(e): return e.kind == "thunder").size() == Rules.THUNDER_COUNT + 6, "TROVOADA: six more bolts")
	rain = landed.call("volley", "magnet", false)
	check(rain[1].filter(func(e): return e.kind == "missile").size() == Rules.MISSILE_COUNT + 2, "TELEGUIADOS: two more missiles")
	rain = landed.call("sentries", "rapid", true)
	check(rain[0].turrets.all(func(t): return t.hot), "CANOS A FERVER: the miniguns fire twice as fast")
	rain = landed.call("bloom", "rebuild", false)
	check(rain[1].filter(func(e): return e.kind == "rebuild").size() == 2, "PRIMAVERA: the bloom raises bricks too")
	rain = landed.call("surge", "rapid", true)
	check(rain[0].powers[0].surge_time > Rules.SURGE_SECONDS - 3.0, "DOSE DUPLA: four seconds more (%.1f s left)" % rain[0].powers[0].surge_time)
	rain = landed.call("plating", "thorns", true)
	check(rain[0].powers[0].thorns_time > 0, "OURICO: the plating bristles")
	r = playing(["emp", "blast", "thunder"], ["blast", "rapid", ""])
	press(r, 0)
	press(r, 2)
	var cool: float = r.powers[1].cool[0]
	step(r, 2.0)
	step(r, 1.2)
	check(r.powers[1].cool[0] > cool - 3.2 + 2.5, "APAGAO: every bolt holds the rival's kit back")

	# ------------------------------------------------ um ao lado do outro, no pacote de rede
	r = playing(["drone", "acid", "volley"])
	press(r, 0)
	press(r, 1)
	var copy = playing(["drone", "acid", "volley"])
	check(copy.apply_network_snapshot(r.network_snapshot()) and copy.powers[0].drone_time > 0 and copy.powers[0].acid_time > 0 and copy.powers[0].last == "acid", "The drone, the acid and what ECO would repeat travel to the other phone")
	r.reset_round()
	check(r.powers[0].drone_time == 0 and r.powers[0].combo.is_empty() and r.powers[0].used.is_empty(), "A new round starts clean")

	# ------------------------------------------------ a IA
	r = playing(["blast", "air", ""], ["ghost", "rapid", ""])
	r.ai_level = 2
	r.ai_profile = {"move": 1.0, "fire_gap": 0.2, "dodge": false, "combo_skill": 1.0, "power_gap": 0.5}
	var made_by_rival := false
	for i in 60 * 40:
		r.step(1.0 / 60, [{"move": Vector2.ZERO, "fire": false}, r.ai_command()])
		made_by_rival = made_by_rival or r.events.any(func(e): return e.kind == "combo" and int(e.team) == 1)
		r.events.clear()
		if made_by_rival or r.phase != "play":
			break
	check(made_by_rival, "Left to itself, a hard rival closes a combo on the beat")
	print("COMBOS_RESULT failures=", failures)
	quit(failures)
