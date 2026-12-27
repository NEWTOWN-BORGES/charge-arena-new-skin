extends Node3D
## TÁTICO 5 CONTRA 5, na 1.ª pessoa: atacantes plantam o NÚCLEO em A, B ou C; defensores impedem-no ou desarmam-no.
## Junta o mapa (tactic_map), dez pilotos (fps_pilot) com armas (fps_gun) e abilidades (tactic_abilities), os bots
## (tactic_bot), o ecrã (tactic_hud), e usa as granadas, o fumo e o som do duelo. Os números: tactic_rules.gd.

const Rules = preload("res://scripts/fps/tactic_rules.gd")
const Duel = preload("res://scripts/fps/fps_rules.gd")
const Map = preload("res://scripts/fps/tactic_map.gd")
const Pilot = preload("res://scripts/fps/fps_pilot.gd")
const Gun = preload("res://scripts/fps/fps_gun.gd")
const Grenade = preload("res://scripts/fps/fps_grenade.gd")
const Smoke = preload("res://scripts/fps/fps_smoke.gd")
const Bot = preload("res://scripts/fps/tactic_bot.gd")
const Abilities = preload("res://scripts/fps/tactic_abilities.gd")
const Sound = preload("res://scripts/fps/fps_sound.gd")
const Hud = preload("res://scripts/fps/tactic_hud.gd")
const Fx = preload("res://scripts/presentation/fx.gd")
const Finish = preload("res://scripts/presentation/arena_finish.gd")
const PcLook = preload("res://scripts/presentation/pc_look.gd")
const Ambience = preload("res://scripts/audio/arena_ambience.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const BLUE := Color("35bff2")
const RED := Color("f4505f")
const BOLTS := 48
const MARKS := 90
const SAVE := "user://tactic.cfg"

# O que os robôs pedem a quem os mostra (robots.gd, view).
var materials := {}
var shapes := {}
var theme := {"sky_low": Color("deefe8"), "sky_mid": Color("8fc9ec"), "sky_top": Color("4f9fdc")}
var quality_level := 2
var key_light: DirectionalLight3D

var map
var fx
var sound
var hud
var abilities
var pilots: Array = []
var info: Array = []
var me
var my_id := 0
var my_team := 0
var attack := 0                        # a equipa que ataca nesta ronda
var phase := "menu"                    # menu, conta (compra), joga, ronda, fim
var frozen := true
var clock := 0.0
var left := Rules.ROUND_TIME
var score := [0, 0]
var round_no := 0
var level := 1
var skin := 0
var paused := false
var look_scale := 1.0
var auto_fire := false
var third := false
var upright := false
var over_target := false
var spike := {}
var feed: Array = []                   # [quem, a quem, na cabeça, segundos]
var watching := -1                     # morto: a ver por quem
var _sky: MeshInstance3D
var _bolts: MultiMesh
var _flying: Array = []
var _marks: MultiMesh
var _mark_mat: ShaderMaterial
var _mark_next := 0
var _arc: MultiMeshInstance3D
var _ring: MeshInstance3D
var _core: Node3D
var _time := 0.0
var _spots := {}                        # atacante visto pelos defensores -> [quando, local]
var _called := ""                       # o local para onde os defensores já rodaram
var _beep := 0.0
var _heart := 0.0
var _last_winner := -1
var _dice := RandomNumberGenerator.new()

func _ready() -> void:
	name = "Tatico"
	get_tree().quit_on_go_back = false
	process_priority = 10              # depois dos pilotos: a câmara de quem vê os outros é a nossa
	_dice.randomize()
	load_choices()
	_scale_was = get_viewport().scaling_3d_scale
	_make_air()
	_make_ambience()
	map = Map.new()
	add_child(map)
	map.build()
	fx = Fx.new()
	fx.quality = 2 if PcLook.on() else 1
	add_child(fx)
	sound = Sound.new()
	add_child(sound)
	abilities = Abilities.new()
	abilities.game = self
	add_child(abilities)
	_make_bolts()
	_make_arc()
	_make_core()
	_reset_spike()
	hud = Hud.new()
	hud.duel = self
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	layer.add_child(hud)
	turn_screen(upright)
	_wide_camera()

func _exit_tree() -> void:
	Engine.time_scale = 1.0
	get_viewport().scaling_3d_scale = _scale_was
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func load_choices() -> void:
	var saved := ConfigFile.new()
	if saved.load(SAVE) == OK:
		skin = clampi(int(saved.get_value("tatico", "skin", 0)), 0, 11)
		level = clampi(int(saved.get_value("tatico", "level", 1)), 0, 2)
		look_scale = clampf(float(saved.get_value("tatico", "look", 1.0)), 0.3, 3.0)
		auto_fire = bool(saved.get_value("tatico", "auto", OS.has_feature("mobile")))
		upright = bool(saved.get_value("tatico", "upright", false))
		third = bool(saved.get_value("tatico", "third", false))
	else:
		auto_fire = OS.has_feature("mobile")

func save_choices() -> void:
	var saved := ConfigFile.new()
	for pair in [["skin", skin], ["level", level], ["look", look_scale], ["auto", auto_fire], ["upright", upright], ["third", third]]:
		saved.set_value("tatico", pair[0], pair[1])
	saved.save(SAVE)

func change_view() -> void:
	third = not third
	if me != null:
		me.third = third
	save_choices()

func turn_screen(up: bool) -> void:
	upright = up
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_PORTRAIT if up else DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	save_choices()

# ---- o ar e a câmara do menu

func _make_air() -> void:
	var way := Vector3(-0.42, 0.52, 0.74).normalized()
	key_light = DirectionalLight3D.new()
	key_light.basis = Basis.looking_at(-way)
	key_light.light_color = Color("fff0d8")
	key_light.light_energy = 1.2
	key_light.shadow_enabled = false
	PcLook.sun(key_light, 46.0) if PcLook.on() else null
	add_child(key_light)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-30, 145, 0)
	fill.light_color = Color("d6eedd")
	fill.light_energy = 0.45
	PcLook.fill(fill)
	add_child(fill)
	var air := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("deefe8")
	Finish.environment(env, quality_level)
	env.ambient_light_color = Color("c4d4c2")
	air.environment = env
	add_child(air)
	# O céu lá fora e a cúpula de vidro da estufa, numa só esfera à volta de quem vê.
	var dome := SphereMesh.new()
	dome.radius = 290.0
	dome.height = 580.0
	dome.radial_segments = 32
	dome.rings = 16
	_sky = MeshInstance3D.new()
	_sky.mesh = dome
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/tactic_dome.gdshader")
	mat.set_shader_parameter("sol", way)
	mat.set_shader_parameter("ruido", load("res://art/fps/ruido.png"))
	mat.render_priority = -100
	_sky.material_override = mat
	_sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky.custom_aabb = AABB(Vector3.ONE * -290.0, Vector3.ONE * 580.0)
	add_child(_sky)

## O som da estufa (água, pássaros), com o volume do som das arenas das Opções.
func _make_ambience() -> void:
	var saved := ConfigFile.new()
	var place := Ambience.new()
	add_child(place)
	place.volume = clampf(float(saved.get_value("game", "place_volume", 0.5)), 0.0, 1.0) if saved.load("user://game_settings.cfg") == OK else 0.5
	place.alone = true
	place.visit("estufa")

func _wide_camera() -> void:
	var view: Camera3D = get_node_or_null("Vista")
	if view == null:
		view = Camera3D.new()
		view.name = "Vista"
		view.fov = 50.0
		view.far = 320.0
		add_child(view)
	view.look_at_from_position(Vector3(-23.0, 31.0, 27.0), Vector3(1.0, -3.0, -5.0))
	view.make_current()

func sphere(parent: Node3D, pos: Vector3, scale_value: Vector3, color: Color, luminous: bool = false) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 14
	ball.rings = 7
	out.mesh = ball
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	if luminous:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	out.material_override = mat
	out.position = pos
	out.scale = scale_value
	parent.add_child(out)
	return out

# ---- a partida

## Começa: tu e quatro bots contra cinco bots. `p_skin`: o teu robô.
func start(p_skin: int, p_level: int) -> void:
	skin = p_skin
	level = p_level
	save_choices()
	var others: Array = range(12).filter(func(k): return k != skin)
	others.shuffle()
	var mine: Array = [skin] + others.slice(0, Rules.TEAM - 1)
	var theirs: Array = range(12)
	theirs.shuffle()
	theirs = theirs.slice(0, Rules.TEAM)
	var roster := []
	for k in Rules.TEAM:
		roster.append({"team": 0, "skin": mine[k], "human": k == 0})
	for k in Rules.TEAM:
		roster.append({"team": 1, "skin": theirs[k], "human": false})
	setup_players(roster, 0)
	new_match()

func setup_players(roster: Array, mine_id: int) -> void:
	_drop_players()
	my_id = mine_id
	my_team = roster[mine_id].team
	for id in roster.size():
		var entry: Dictionary = roster[id]
		var p = Pilot.new()
		add_child(p)
		p.setup(self, id, entry.skin, BLUE if entry.team == my_team else RED, id == my_id)
		p.name = "Piloto%d" % id
		p.id = id
		p.heals = false
		p.gun = Gun.new(p, self)
		pilots.append(p)
		var bot = null
		if not entry.human:
			bot = Bot.new()
			add_child(bot)
			bot.setup_team(p, self, level, id)
		info.append({"team": entry.team, "skin": entry.skin, "bot": bot, "name": String(Skins.CATALOG[entry.skin].name), "credits": Rules.CREDITS, "kills": 0, "deaths": 0,
			"weapon": "pistola", "shield": 0, "armor": 0.0, "q": 1, "e": 1, "ult": 0, "lost": 0, "blind": 0.0, "slow": 0.0, "seen": 0.0, "surge": 0.0, "using": false,
			"died": false, "spent_weapon": 0, "spent_shield": 0})
	me = pilots[my_id]
	me.third = third

func _drop_players() -> void:
	for p in pilots:
		if p._wreck != null and is_instance_valid(p._wreck):
			p._wreck.queue_free()
		p.queue_free()
	for data in info:
		if data.bot != null:
			data.bot.queue_free()
	pilots = []
	info = []
	me = null

func new_match() -> void:
	score = [0, 0]
	round_no = 0
	paused = false
	feed = []
	next_round()

func next_round() -> void:
	round_no += 1
	attack = 0 if round_no <= Rules.HALF or round_no > Rules.HALF * 2 else 1
	var fresh_side: bool = round_no == 1 or round_no == Rules.HALF + 1
	abilities.clear()
	for thing in get_children():
		if thing.get_script() == Grenade or thing.get_script() == Smoke:
			thing.queue_free()
	map.smokes.clear()
	var slots := [0, 0]
	for id in pilots.size():
		var p = pilots[id]
		var data: Dictionary = info[id]
		if fresh_side:
			data.credits = Rules.CREDITS
			data.weapon = "pistola"
			data.shield = 0
			data.lost = 0
		elif data.died:
			data.weapon = "pistola"
			data.shield = 0
		data.died = false
		data.spent_weapon = 0
		data.spent_shield = 0
		var side: int = 0 if data.team == attack else 1
		p.place(Map.spawn(side == 0, slots[side]))
		slots[side] += 1
		p.frags = 0
		p.smokes = 0
		p.busy = false
		p.pace_k = 1.0
		p.shove_t = 0.0
		p.gun.rate = 1.0
		p.gun.haste = 1.0
		p._show_body(id != my_id or third)
		if id == my_id:
			p.hand.visible = not third
			p._out = 1.0 if third else 0.0
			p.camera.make_current()
		data.q = 1
		data.e = 1
		data.blind = 0.0
		data.slow = 0.0
		data.seen = 0.0
		data.surge = 0.0
		data.using = false
		equip(id)
	watching = -1
	_spots = {}
	_called = ""
	_reset_spike()
	var attackers: Array = team_of_side(true)
	var carrier: int = attackers[_dice.randi() % attackers.size()]
	if my_id in attackers and _dice.randf() < 0.35:
		carrier = my_id
	spike.carrier = carrier
	var site: String = ["A", "B", "C"][_dice.randi() % 3]
	var guard := 0
	for id in pilots.size():
		var bot = info[id].bot
		if bot != null:
			bot.fresh()
			bot.plan(site, guard)
			if info[id].team != attack:
				guard += 1
			bot_buy(id)
	phase = "conta"
	frozen = true
	clock = Rules.BUY_FIRST if fresh_side else Rules.BUY_TIME
	left = Rules.ROUND_TIME
	hud.say(tr("RONDA %d · %s") % [round_no, tr("ATACAS") if my_team == attack else tr("DEFENDES")], 2.2, BLUE)
	hud.open_buy()
	_mouse()

func team_of(id: int) -> Array:
	return range(pilots.size()).filter(func(k): return info[k].team == info[id].team)

func allies_of(id: int) -> Array:
	return team_of(id).filter(func(k): return pilots[k].alive)

func enemies_of(id: int) -> Array:
	return range(pilots.size()).filter(func(k): return info[k].team != info[id].team and pilots[k].alive)

func team_of_side(attackers: bool) -> Array:
	return range(pilots.size()).filter(func(k): return (info[k].team == attack) == attackers)

func alive_of(team: int) -> int:
	return range(pilots.size()).filter(func(k): return info[k].team == team and pilots[k].alive).size()

func tone_of(team: int) -> Color:
	return BLUE if team == my_team else RED

## Algum da equipa `team` vê agora o piloto `id`.
func seen_by_team(id: int, team: int) -> bool:
	var target = pilots[id]
	for k in pilots.size():
		var p = pilots[k]
		if info[k].team == team and p.alive and p.eye().distance_to(target.chest()) < 60.0:
			var to: Vector3 = target.chest() - p.eye()
			if p.ahead().angle_to(Vector3(to.x, 0, to.z)) < 1.0 and map.clear(p.eye(), target.chest()):
				return true
	return false

## Um defensor viu um atacante: com dois vistos à volta do mesmo local, os colegas rodam para lá (fica um a guardar o mais longe).
func spotted(id: int) -> void:
	if spike.planted or info[id].team != attack:
		return
	var at: Vector3 = pilots[id].global_position
	var near := ""
	for key in Map.SITES:
		if Vector2(at.x, at.z).distance_to((Map.SITES[key] as Rect2).get_center()) < 17.0:
			near = key
	if near == "":
		return
	_spots[id] = [_time, near]
	var seen := _spots.values().filter(func(v): return v[1] == near and _time - v[0] < 6.0).size()
	if seen < 2 or near == _called:
		return
	_called = near
	var center: Vector2 = (Map.SITES[near] as Rect2).get_center()
	var movers := team_of_side(false).filter(func(k): return info[k].bot != null and pilots[k].alive and info[k].bot.site != near)
	movers.sort_custom(func(a, b): return Vector2(pilots[a].global_position.x, pilots[a].global_position.z).distance_to(center) < Vector2(pilots[b].global_position.x, pilots[b].global_position.z).distance_to(center))
	if movers.size() > 1:
		movers.pop_back()
	for k in movers:
		info[k].bot.rotate(near)

func reveal(id: int, seconds: float) -> void:
	info[id].seen = maxf(info[id].seen, seconds)

func blind(id: int, seconds: float) -> void:
	info[id].blind = maxf(info[id].blind, seconds)
	if info[id].bot != null:
		info[id].bot.blinded(seconds)

# ---- dinheiro e armas

## Só na compra. Devolve se comprou.
func buy(id: int, weapon: String) -> bool:
	var data: Dictionary = info[id]
	if phase != "conta" or data.weapon == weapon:
		return false
	var price: int = Rules.weapon(weapon).price
	if data.credits + data.spent_weapon < price:
		return false
	data.credits += data.spent_weapon - price
	data.spent_weapon = price
	data.weapon = weapon
	equip(id)
	return true

func buy_shield(id: int, which: int) -> bool:
	var data: Dictionary = info[id]
	if phase != "conta" or data.shield == which:
		return false
	var price: int = Rules.SHIELDS[which].price
	if data.credits + data.spent_shield < price:
		return false
	data.credits += data.spent_shield - price
	data.spent_shield = price
	data.shield = which
	data.armor = Rules.SHIELDS[which].armor
	return true

func equip(id: int) -> void:
	var p = pilots[id]
	var data: Dictionary = info[id]
	var w: Dictionary = Rules.weapon(data.weapon)
	p.gun.w = w
	p.gun.refill()
	p.weapon_fov = w.fov
	data.armor = Rules.SHIELDS[data.shield].armor

func bot_buy(id: int) -> void:
	var money: int = info[id].credits
	if money >= 4700 + 1000 and _dice.randf() < 0.18:
		buy(id, "precisao")
	elif money >= 2900 + 400:
		buy(id, "fuzil")
	elif money >= 2200 or (round_no > 2 and money >= 1800 and _dice.randf() < 0.6):
		buy(id, "rajada" if _dice.randf() < 0.65 else "cacadeira")
	money = info[id].credits
	if money >= 1000 and info[id].weapon != "pistola":
		buy_shield(id, 2)
	elif money >= 400:
		buy_shield(id, 1)

func on_skill(id: int, _slot: String, skill: String) -> void:
	if id == my_id:
		hud.say(tr(Rules.SKILLS[skill][0]), 0.9, Color("ffd66b"))
	if Rules.AGENTS[pilots[id].skin]["x"] == skill:
		var near: bool = pilots[id].global_position.distance_to(me.global_position) < 30.0
		if info[id].team != my_team:
			hud.say(tr("ULTIMATE RIVAL: %s") % tr(Rules.SKILLS[skill][0]), 1.6, RED)
		sound.here("zumbido", 0.35 if near else 0.2, 1.6)

# ---- o tempo

func _process(dt: float) -> void:
	_time += dt
	fx.tick(_time)
	_mark_mat.set_shader_parameter("agora", _time)
	var eyes := get_viewport().get_camera_3d()
	if eyes != null:
		_sky.global_position = eyes.global_position
	_fly_bolts(dt)
	_pace(dt)
	for item in feed:
		item[3] -= dt
	feed = feed.filter(func(f): return f[3] > 0.0)
	if me == null or paused:
		return
	sound.listen(false, dt)
	match phase:
		"conta":
			var before := ceili(clock)
			clock -= dt
			if ceili(clock) != before and clock > 0.0 and clock < 4.0:
				sound.here("vazio", 0.8, 0.8)
			if clock <= 0.0:
				phase = "joga"
				frozen = false
				hud.close_buy()
				sound.here("recarrega_b", 0.8)
				hud.say(tr("LUTA!"), 0.7)
				_mouse()
		"joga":
			if not spike.planted:
				left -= dt
			_states(dt)
			abilities.tick(dt)
			_spike(dt)
			if phase == "joga":
				_check_end()
		"ronda":
			clock -= dt
			_states(dt)
			if clock <= 0.0:
				if maxi(score[0], score[1]) >= Rules.TO_WIN:
					phase = "fim"
					frozen = true
					_mouse()
					hud.show_result()
				else:
					next_round()
	if me.alive and me.health < 35.0:
		_heart -= dt
		if _heart <= 0.0:
			_heart = lerpf(0.55, 1.0, me.health / 35.0)
			sound.here("coracao", 0.9)
	if not me.alive and me.dead_age > 2.2:
		_spectate(dt)
	_draw_core(dt)
	_aim_help(dt)
	_draw_arc()

var _scale_was := 1.0                    # a escala do 3D do jogo, para a repor à saída
var _slow_for := 0.0
var _fast_for := 0.0

func _pace(dt: float) -> void:
	if not OS.has_feature("mobile"):
		return
	var view := get_viewport()
	var fps := Engine.get_frames_per_second()
	_slow_for = _slow_for + dt if fps < 50.0 else 0.0
	_fast_for = _fast_for + dt if fps > 58.0 else 0.0
	if _slow_for > 1.2 and view.scaling_3d_scale > 0.56:
		view.scaling_3d_scale = maxf(view.scaling_3d_scale - 0.12, 0.55)
		_slow_for = 0.0
	elif _fast_for > 9.0 and view.scaling_3d_scale < 0.99:
		view.scaling_3d_scale = minf(view.scaling_3d_scale + 0.06, 1.0)
		_fast_for = 0.0

func _states(dt: float) -> void:
	for id in pilots.size():
		var data: Dictionary = info[id]
		var p = pilots[id]
		data.blind = maxf(data.blind - dt, 0.0)
		data.slow = maxf(data.slow - dt, 0.0)
		data.seen = maxf(data.seen - dt, 0.0)
		data.surge = maxf(data.surge - dt, 0.0)
		p.pace_k = 0.5 if data.slow > 0.0 else 1.0
		p.gun.rate = 0.72 if data.surge > 0.0 else 1.0
		p.gun.haste = 0.6 if data.surge > 0.0 else 1.0

func _spectate(dt: float) -> void:
	if watching < 0 or not pilots[watching].alive:
		var mates := allies_of(my_id)
		watching = mates[0] if not mates.is_empty() else -1
	if watching < 0:
		return
	var p = pilots[watching]
	var eye: Vector3 = p.eye()
	var back: Vector3 = -p.aim_way() * 2.6 + Vector3(0, 0.6, 0)
	var hit: Dictionary = map.ray(eye, eye + back)
	var spot: Vector3 = hit.position + hit.normal * 0.15 if not hit.is_empty() else eye + back
	var cam: Camera3D = me.camera
	cam.global_position = cam.global_position.lerp(spot, minf(dt * 12.0, 1.0))
	cam.look_at(eye + p.aim_way() * 8.0, Vector3.UP)
	cam.fov = lerpf(cam.fov, 66.0, minf(dt * 4.0, 1.0))

# ---- o núcleo

func _reset_spike() -> void:
	spike = {"carrier": -1, "at": Vector3.ZERO, "planted": false, "site": "", "plant": 0.0, "defuse": 0.0, "half": false, "timer": Rules.SPIKE_TIME, "defuser": -1}
	_beep = 0.0

func _spike(dt: float) -> void:
	if not spike.planted:
		if spike.carrier >= 0:
			var c = pilots[spike.carrier]
			spike.at = c.global_position
			var data: Dictionary = info[spike.carrier]
			var can: bool = c.alive and data.using and Map.site_at(c.global_position) != "" and c.is_on_floor()
			c.busy = can
			if can:
				if spike.plant == 0.0:
					sound.at("pino", c.global_position, 1.0, 16.0, 0.8)
				spike.plant += dt
				_tick_sound(dt, c.global_position, 0.25)
				if spike.plant >= Rules.PLANT_TIME:
					c.busy = false
					spike.planted = true
					spike.site = Map.site_at(c.global_position)
					spike.at = Vector3(c.global_position.x, floor_under(c.global_position), c.global_position.z)
					data.credits = mini(data.credits + Rules.PLANT, Rules.CREDITS_MAX)
					data.ult = mini(data.ult + 1, Rules.ULT_COST)
					spike.carrier = -1
					_beep = 0.0
					hud.say(tr("NÚCLEO PLANTADO EM %s") % spike.site, 2.4, Color("ff9a4a"))
					sound.here("abate", 0.8, 0.6)
					for id in pilots.size():
						if info[id].bot != null:
							info[id].bot.on_planted()
			else:
				spike.plant = 0.0
		else:
			for id in team_of_side(true):
				var p = pilots[id]
				if p.alive and p.global_position.distance_to(spike.at) < 1.3:
					spike.carrier = id
					if info[id].team == my_team:
						hud.say(tr("NÚCLEO APANHADO"), 1.0, Color("ff9a4a"))
					break
		return
	spike.timer -= dt
	_beep -= dt
	if _beep <= 0.0:
		_beep = clampf(spike.timer / Rules.SPIKE_TIME, 0.12, 1.0)
		sound.at("vazio", spike.at + Vector3(0, 0.4, 0), 1.0, 30.0, 1.7)
	var defuser := -1
	for id in team_of_side(false):
		var p = pilots[id]
		if p.alive and info[id].using and Vector2(p.global_position.x - spike.at.x, p.global_position.z - spike.at.z).length() < 1.7 and absf(p.global_position.y - spike.at.y) < 1.2:
			defuser = id
			break
	if defuser != spike.defuser:
		if spike.defuser >= 0:
			pilots[spike.defuser].busy = false
		spike.defuser = defuser
		spike.defuse = Rules.DEFUSE_HALF if spike.half else 0.0
		if defuser >= 0:
			sound.at("recarrega_a", spike.at, 1.0, 20.0, 0.7)
	if defuser >= 0:
		pilots[defuser].busy = true
		spike.defuse += dt
		if spike.defuse >= Rules.DEFUSE_HALF:
			spike.half = true
		if spike.defuse >= Rules.DEFUSE_TIME:
			pilots[defuser].busy = false
			info[defuser].ult = mini(info[defuser].ult + 1, Rules.ULT_COST)
			_end_round(1 - attack, tr("NÚCLEO DESARMADO"))
			return
	if spike.timer <= 0.0:
		_blow()
		_end_round(attack, tr("NÚCLEO REBENTOU"))

func _tick_sound(dt: float, at: Vector3, every: float) -> void:
	_beep -= dt
	if _beep <= 0.0:
		_beep = every
		sound.at("vazio", at, 0.7, 14.0, 1.3)

func _blow() -> void:
	var at: Vector3 = spike.at
	for k in 4:
		fx.blast(at + Vector3(randf_range(-3, 3), 1.0 + k, randf_range(-3, 3)), Color("ff9a3a"), 6.0 - k)
	fx.smoke(at + Vector3(0, 2, 0), Color("4d4643"), 16, 3.0, 3.0, 3.0, 1.6)
	sound.at("explosao", at, 1.0, 60.0, 0.6)
	sound.here("zumbido", 0.3)
	me.shake(1.2)
	for p in pilots:
		if p.alive and p.global_position.distance_to(at) < Rules.BLAST_RADIUS:
			p.hurt(999.0, at, null, "blast")

func _check_end() -> void:
	var atk := alive_of(attack)
	var def := alive_of(1 - attack)
	if not spike.planted:
		if atk == 0:
			_end_round(1 - attack, tr("ATACANTES ELIMINADOS"))
		elif def == 0:
			_end_round(attack, tr("DEFENSORES ELIMINADOS"))
		elif left <= 0.0:
			_end_round(1 - attack, tr("FIM DO TEMPO"))
	elif def == 0:
		_end_round(attack, tr("DEFENSORES ELIMINADOS"))

func _end_round(side: int, words: String) -> void:
	if phase != "joga":
		return
	phase = "ronda"
	clock = Rules.AFTER
	score[side] += 1
	_last_winner = side
	for id in pilots.size():
		var data: Dictionary = info[id]
		data.using = false
		pilots[id].busy = false
		pilots[id].wish.fire = false
		if data.team == side:
			data.lost = 0
			data.credits = mini(data.credits + Rules.WIN, Rules.CREDITS_MAX)
		else:
			data.lost += 1
			data.credits = mini(data.credits + mini(Rules.LOSS + Rules.LOSS_STEP * (data.lost - 1), Rules.LOSS_MAX), Rules.CREDITS_MAX)
	hud.say(words, 3.0, BLUE if side == my_team else RED)
	sound.here("abate" if side == my_team else "cai", 0.9)

# ---- tiros e dano

func floor_under(at: Vector3) -> float:
	var hit: Dictionary = map.ray(at + Vector3(0, 0.5, 0), at + Vector3(0, -9, 0))
	return hit.position.y if not hit.is_empty() else 0.0

## O primeiro inimigo (ou torre) que um raio de `who` apanha: {} ou {t, part, who | turret}.
func struck_by(who, from: Vector3, way: Vector3, reach: float) -> Dictionary:
	var team: int = info[who.id].team
	var best := {}
	for p in pilots:
		if info[p.id].team == team or not p.alive:
			continue
		var hit: Dictionary = p.struck(from, way, reach)
		if not hit.is_empty() and (best.is_empty() or hit.t < best.t):
			best = {"t": hit.t, "part": hit.part, "who": p}
	for turret in abilities.turrets:
		if turret.team == team:
			continue
		var mid: Vector3 = turret.at + Vector3(0, 0.6, 0)
		var along: float = (mid - from).dot(way)
		if along > 0.0 and along <= reach and (from + way * along).distance_to(mid) < 0.55 and (best.is_empty() or along < best.t):
			best = {"t": along, "part": "turret", "turret": turret}
	return best

func foe_of(who):
	var list := enemies_of(who.id)
	var best = null
	for k in list:
		if best == null or pilots[k].global_position.distance_to(who.global_position) < best.global_position.distance_to(who.global_position):
			best = pilots[k]
	return best if best != null else who

func fire(who, from: Vector3, way: Vector3, quiet: bool = false) -> void:
	var wall: Dictionary = map.ray(from, from + way * Duel.REACH)
	var reach: float = from.distance_to(wall.position) if not wall.is_empty() else Duel.REACH
	var hit: Dictionary = struck_by(who, from, way, reach)
	var end: Vector3 = from + way * (float(hit.t) if not hit.is_empty() else reach)
	var tone: Color = Color(Skins.CATALOG[who.skin].shot) if String(Skins.CATALOG[who.skin].shot) != "" else Color("5fe6ff")
	var mouth: Vector3 = who.mouth()
	bolt(mouth, end, tone, 0.075 if who == me else 0.12)
	if not quiet:
		fx.muzzle(mouth, way, tone, 0.05, 2, 0.16 if who == me else 0.42)
		if who == me:
			sound.here("tiro", 0.75, 0.8 if info[my_id].weapon in ["cacadeira", "precisao"] else 1.0)
			_buzz(12, 0.25)
		else:
			sound.at("tiro", mouth, 0.9, 16.0)
		for k in pilots.size():
			if info[k].bot != null and info[k].team != info[who.id].team:
				info[k].bot.hear(from, 45.0)
	if not hit.is_empty():
		var w: Dictionary = who.gun.w
		var hurt: float = Rules.damage_at(w, float(hit.t), "body" if hit.part == "turret" else hit.part)
		fx.sparks(end, Color("ffe6b0"), 5, 4.0, 0.05, 0.3, -way, 70.0)
		if hit.part == "turret":
			hit.turret.hp -= hurt
			return
		who.gun.hits += 1
		if hit.part == "head":
			who.gun.heads += 1
		if who == me:
			var data: Dictionary = info[hit.who.id]
			hud.hit(hit.part == "head", hit.who.health + data.armor - hurt <= 0.0)
			sound.here("cabeca" if hit.part == "head" else "acerta", 0.8)
		damage(hit.who.id, hurt, from, who.id, hit.part)
	elif not wall.is_empty():
		var what: String = wall.collider.get_meta("som", "b")
		if not quiet or randf() < 0.3:
			fx.impact(end, way, {"b": Color("cfc6ba"), "m": Color("ffd08a"), "w": Color("c99a62")}[what], {"b": "wall", "m": "metal", "w": "brick"}[what], 3, 0.3)
			_mark(end, wall.normal)
			sound.at("bate_" + what, end, 0.45, 5.0)

## Todo o dano passa por aqui: o escudo leva primeiro.
func damage(id: int, amount: float, from: Vector3, by: int, part: String) -> void:
	if phase != "joga" or not pilots[id].alive:
		return
	var data: Dictionary = info[id]
	if by >= 0 and info[by].surge > 0.0:
		amount *= 1.3
	var soaked: float = minf(data.armor, amount)
	data.armor -= soaked
	var rest := amount - soaked
	var who = pilots[id]
	var attacker = pilots[by] if by >= 0 else null
	if rest > 0.0:
		who.hurt(rest, from, attacker, part)
	elif amount > 1.0:
		on_hurt(who, amount, from, attacker, part)

func revive(id: int, health: float) -> void:
	var p = pilots[id]
	var at: Vector3 = p.global_position
	var yaw: float = p.yaw
	p.place(Transform3D(Basis(Vector3.UP, yaw), at + Vector3(0, 0.05, 0)))
	p.health = health
	p.frags = 0
	p.smokes = 0
	info[id].died = false
	info[id].armor = 0.0
	equip(id)
	p._show_body(id != my_id or third)
	if id == my_id:
		p.hand.visible = not third
		p.camera.make_current()
		watching = -1
	fx.blast(at + Vector3(0, 0.8, 0), Color("9dff9a"), 1.4)
	hud.say(tr("%s DE PÉ!") % info[id].name, 1.6, BLUE if info[id].team == my_team else RED)

# ---- o que os pilotos avisam

func on_hurt(who, amount: float, from: Vector3, _by, _part: String) -> void:
	if who == me:
		hud.wound(from, amount)
		_buzz(45, 0.6)
		sound.here("levas", clampf(amount / 26.0, 0.4, 1.0))
	elif info[who.id].bot != null:
		info[who.id].bot.hit_from(from)

func on_down(who, by, part: String) -> void:
	var id: int = who.id
	var data: Dictionary = info[id]
	data.deaths += 1
	data.died = true
	data.using = false
	who.busy = false
	data.ult = mini(data.ult + 1, Rules.ULT_COST)
	var killer := -1
	if by != null and by != who and info[by.id].team != data.team:
		killer = by.id
		info[killer].kills += 1
		info[killer].credits = mini(info[killer].credits + Rules.KILL, Rules.CREDITS_MAX)
		info[killer].ult = mini(info[killer].ult + 1, Rules.ULT_COST)
	feed.append([killer, id, part == "head", 4.0])
	if feed.size() > 5:
		feed.pop_front()
	fx.blast(who.global_position + Vector3(0, 1.0, 0), tone_of(data.team), 1.4)
	sound.at("cai", who.global_position, 1.0, 14.0)
	if spike.get("carrier", -1) == id:
		spike.carrier = -1
		spike.at = Vector3(who.global_position.x, floor_under(who.global_position), who.global_position.z)
		spike.plant = 0.0
		if data.team == my_team:
			hud.say(tr("NÚCLEO CAÍDO"), 1.2, Color("ff9a4a"))
	if killer == my_id:
		sound.here("abate", 0.9)

func on_step(who, loud: float) -> void:
	var what := "passo_" + _ground_of(who)
	if who == me:
		sound.here(what, 0.3 * loud)
	elif who.global_position.distance_to(me.global_position) < 26.0:
		sound.at(what, who.global_position, 1.0 * loud, 8.0)
	_hear(who, 15.0 if loud > 0.8 else (6.0 if loud > 0.4 else 0.0))

func _ground_of(who) -> String:
	var hit: Dictionary = map.ray(who.global_position + Vector3(0, 0.3, 0), who.global_position + Vector3(0, -0.6, 0))
	return hit.collider.get_meta("som", "b") if not hit.is_empty() else "b"

func _hear(who, loud: float) -> void:
	if loud <= 0.0:
		return
	for k in pilots.size():
		if info[k].bot != null and info[k].team != info[who.id].team:
			info[k].bot.hear(who.global_position, loud)

func on_slide(who) -> void:
	sound.here("desliza", 0.6) if who == me else sound.at("desliza", who.global_position, 0.9, 8.0)

func on_jump(who) -> void:
	sound.here("atira", 0.25, 0.8) if who == me else sound.at("atira", who.global_position, 0.4, 6.0)

func on_land(who, weight: float) -> void:
	var what := "passo_" + _ground_of(who)
	sound.here(what, 0.35 + 0.6 * weight, 0.8) if who == me else sound.at(what, who.global_position, 0.6 + weight, 9.0, 0.8)
	_hear(who, 6.0 + 10.0 * weight)

func on_climb(who) -> void:
	sound.here("trepa", 0.6) if who == me else sound.at("trepa", who.global_position, 0.8, 7.0)

func on_reload(who) -> void:
	sound.here("recarrega_a", 0.6) if who == me else sound.at("recarrega_a", who.global_position, 0.7, 6.0)

func on_loaded(who) -> void:
	sound.here("recarrega_b", 0.6) if who == me else sound.at("recarrega_b", who.global_position, 0.7, 6.0)

func on_throw(who) -> void:
	sound.here("pino", 0.7) if who == me else sound.at("pino", who.global_position, 0.8, 8.0)

func _buzz(ms: int, force: float) -> void:
	if OS.has_feature("android"):
		Input.vibrate_handheld(ms, force)

# ---- granadas, fumo, raios

func throw_from(who, kind: String) -> void:
	Grenade.launch(self, who, kind, who.throw_start(), who.throw_speed())

func explode(at: Vector3, by) -> void:
	fx.blast(at + Vector3(0, 0.2, 0), Color("ffb05a"), 3.2)
	fx.sparks(at + Vector3(0, 0.2, 0), Color("ffd28a"), 30, 12.0, 0.07, 0.7, Vector3.UP, 80.0, -14.0)
	fx.smoke(at + Vector3(0, 0.6, 0), Color("4d4643"), 8, 1.5, 2.4, 0.9, 0.9)
	sound.at("explosao", at, 1.0, 26.0)
	for p in pilots:
		var far: float = p.chest().distance_to(at)
		if p == me and far < 12.0:
			me.shake(clampf(1.5 - far / 14.0, 0.0, 1.2))
		if far > Duel.BLAST or not p.alive or (by != null and p != by and info[p.id].team == info[by.id].team):
			continue
		if not map.ray(at + Vector3(0, 0.25, 0), p.chest()).is_empty() and not map.ray(at + Vector3(0, 0.25, 0), p.eye()).is_empty():
			continue
		var hurt: float = Duel.BLAST_DAMAGE * pow(1.0 - far / Duel.BLAST, 1.15) * (0.5 if p == by else 1.0)
		damage(p.id, hurt, at, by.id if by != null else -1, "blast")

func pour_smoke(at: Vector3) -> void:
	var cloud := Smoke.new()
	add_child(cloud)
	cloud.start(map, at, PcLook.on())
	sound.at("fumo", at, 0.9, 9.0)

func _make_bolts() -> void:
	_bolts = MultiMesh.new()
	_bolts.transform_format = MultiMesh.TRANSFORM_3D
	_bolts.use_colors = true
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	_bolts.mesh = card
	_bolts.instance_count = BOLTS
	_bolts.custom_aabb = AABB(Vector3(-70, -20, -70), Vector3(140, 60, 140))
	var node := MultiMeshInstance3D.new()
	node.multimesh = _bolts
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/fps_raio.gdshader")
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	for k in BOLTS:
		_bolts.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))
	_marks = MultiMesh.new()
	_marks.transform_format = MultiMesh.TRANSFORM_3D
	_marks.use_custom_data = true
	var spot := QuadMesh.new()
	spot.size = Vector2(0.17, 0.17)
	_marks.mesh = spot
	_marks.instance_count = MARKS
	_marks.custom_aabb = AABB(Vector3(-70, -20, -70), Vector3(140, 60, 140))
	for k in MARKS:
		_marks.set_instance_transform(k, Transform3D(Basis(), Vector3(0, -50, 0)))
	var stain := MultiMeshInstance3D.new()
	stain.multimesh = _marks
	_mark_mat = ShaderMaterial.new()
	_mark_mat.shader = load("res://shaders/fps_marca.gdshader")
	stain.material_override = _mark_mat
	stain.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stain)

## Um risco de luz de um ponto ao outro.
func bolt(from: Vector3, to: Vector3, color: Color, width: float) -> void:
	_flying.append({"a": from, "b": to, "go": 0.0, "far": from.distance_to(to), "c": color, "w": width})
	if _flying.size() > BOLTS:
		_flying.pop_front()

func _fly_bolts(dt: float) -> void:
	for f in _flying:
		f.go += dt * 190.0
	_flying = _flying.filter(func(f): return f.go - 4.0 < f.far)
	for k in BOLTS:
		if k >= _flying.size():
			_bolts.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0, -50, 0)))
			continue
		var f: Dictionary = _flying[k]
		var way: Vector3 = (f.b - f.a) / maxf(f.far, 0.01)
		var head: float = minf(f.go, f.far)
		var tail: float = clampf(f.go - 4.0, 0.0, f.far)
		var body: Vector3 = way * maxf(head - tail, 0.02)
		_bolts.set_instance_transform(k, Transform3D(Basis(Vector3(f.w, 0, 0), body, Vector3(0, 0, 1)), f.a + way * tail))
		_bolts.set_instance_color(k, f.c)

func _mark(at: Vector3, normal: Vector3) -> void:
	var up := Vector3.UP if absf(normal.y) < 0.9 else Vector3.RIGHT
	_marks.set_instance_transform(_mark_next, Transform3D(Basis.looking_at(-normal, up).rotated(normal, randf() * TAU).scaled_local(Vector3.ONE * randf_range(0.8, 1.2)), at + normal * 0.006))
	_marks.set_instance_custom_data(_mark_next, Color(_time, randf(), 0, 0))
	_mark_next = (_mark_next + 1) % MARKS

func _make_arc() -> void:
	var dots := MultiMesh.new()
	dots.transform_format = MultiMesh.TRANSFORM_3D
	var ball := SphereMesh.new()
	ball.radius = 0.035
	ball.height = 0.07
	ball.radial_segments = 8
	ball.rings = 4
	dots.mesh = ball
	dots.instance_count = 44
	dots.custom_aabb = AABB(Vector3(-70, -20, -70), Vector3(140, 60, 140))
	_arc = MultiMeshInstance3D.new()
	_arc.multimesh = dots
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("fff3d0")
	_arc.material_override = mat
	_arc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_arc.visible = false
	add_child(_arc)
	_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.42
	ring.outer_radius = 0.50
	_ring.mesh = ring
	_ring.material_override = mat
	_ring.visible = false
	add_child(_ring)

func _draw_arc() -> void:
	var show: bool = me.alive and me.held != ""
	_arc.visible = show
	_ring.visible = show
	if not show:
		return
	var way: PackedVector3Array = Grenade.path(map, me.throw_start(), me.throw_speed())
	for k in _arc.multimesh.instance_count:
		var at: Vector3 = way[k] if k < way.size() else Vector3(0, -50, 0)
		_arc.multimesh.set_instance_transform(k, Transform3D(Basis(), at))
	_ring.global_position = way[way.size() - 1]

## O núcleo: um cristal que gira, no chão (caído ou plantado).
func _make_core() -> void:
	_core = Node3D.new()
	add_child(_core)
	var gem := MeshInstance3D.new()
	var shape := PrismMesh.new()
	shape.size = Vector3(0.34, 0.3, 0.34)
	gem.mesh = shape
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color("ff9a3a")
	gem.material_override = mat
	gem.position.y = 0.45
	_core.add_child(gem)
	var under := gem.duplicate()
	under.rotation_degrees.x = 180.0
	under.position.y = 0.16
	_core.add_child(under)
	var halo := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.30
	ring.outer_radius = 0.36
	halo.mesh = ring
	halo.material_override = mat
	halo.position.y = 0.06
	_core.add_child(halo)
	_core.visible = false

func _draw_core(dt: float) -> void:
	var down: bool = spike.planted or (spike.carrier < 0 and round_no > 0)
	_core.visible = down and phase in ["joga", "ronda"]
	if not _core.visible:
		return
	_core.global_position = spike.at
	_core.rotate_y(dt * (6.0 if spike.planted else 1.6))
	if spike.planted:
		_core.scale = Vector3.ONE * (1.0 + 0.18 * maxf(0.0, sin(_time * TAU / clampf(spike.timer / Rules.SPIKE_TIME, 0.12, 1.0))))
	else:
		_core.scale = Vector3.ONE

# ---- a ajuda à mira, só com os dedos

func _aim_help(dt: float) -> void:
	over_target = false
	if not me.alive or info[my_id].blind > 0.0:
		return
	var best = null
	var near := 9.0
	for k in enemies_of(my_id):
		var p = pilots[k]
		var to: Vector3 = p.chest() - me.eye()
		var off: float = me.shoot_way().angle_to(to)
		var wide := atan2(0.42, maxf(to.length(), 0.5))
		if off < wide * 3.5 and off / wide < near and map.clear(me.eye(), p.chest()):
			near = off / wide
			best = p
	if best == null:
		me.wish.fire = me.wish.fire and not hud.auto_on
		return
	over_target = not me.duel_struck().is_empty()
	if not hud.touch:
		return
	var to: Vector3 = best.chest() - me.eye()
	var off: float = me.shoot_way().angle_to(to)
	if (me.ads > 0.3 or me.wish.fire) and off > atan2(0.42, maxf(to.length(), 0.5)) * 0.25:
		var flat := wrapf(atan2(-to.x, -to.z) - me.yaw, -PI, PI)
		var most := 0.75 * dt
		me.wish.look(Vector2(-clampf(flat * 3.0 * dt, -most, most), 0))

# ---- pausa e saída

func pause(on: bool) -> void:
	if phase in ["menu", "fim"]:
		return
	paused = on
	Engine.time_scale = 0.0 if on else 1.0
	_mouse()
	hud.show_pause(on)

func _mouse() -> void:
	var play: bool = phase in ["joga", "ronda"] and not paused and not OS.has_feature("mobile")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if play else Input.MOUSE_MODE_VISIBLE

func back_to_menu() -> void:
	paused = false
	Engine.time_scale = 1.0
	phase = "menu"
	frozen = true
	abilities.clear()
	_drop_players()
	_reset_spike()
	_core.visible = false
	_wide_camera()
	_mouse()
	hud.open_menu()

func quit_match() -> void:
	paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if get_parent() != get_tree().root or not ResourceLoader.exists("res://scenes/main.tscn"):
		back_to_menu()
		return
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(int(ProjectSettings.get_setting("display/window/handheld/orientation", DisplayServer.SCREEN_PORTRAIT)))
	get_tree().change_scene_to_file("res://scenes/main.tscn")
