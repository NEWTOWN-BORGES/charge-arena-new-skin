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
const Brain = preload("res://scripts/fps/tactic_brain.gd")
const Sound = preload("res://scripts/fps/tactic_sound.gd")
const Net = preload("res://scripts/fps/tactic_net.gd")
const Hud = preload("res://scripts/fps/tactic_hud.gd")
const Fx = preload("res://scripts/presentation/fx.gd")
const Finish = preload("res://scripts/presentation/arena_finish.gd")
const PcLook = preload("res://scripts/presentation/pc_look.gd")
const Ambience = preload("res://scripts/audio/arena_ambience.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const Video = preload("res://scripts/settings/video_settings.gd")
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
var brains: Array = []                 # o chefe de cada equipa (tactic_brain.gd)
var history: Array = []                # as rondas já jogadas: {attack, site, winner, play}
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
var watch_turn := Vector2.ZERO         # morto: quanto se rodou a câmara à volta dele
var _watch_now := false                # já se escolheu: não se espera pelo fim da queda
var _watch_cut := false
var _bolts: MultiMesh
var _flying: Array = []
var _marks: MultiMesh
var _mark_mat: ShaderMaterial
var _mark_next := 0
var _arc: MultiMeshInstance3D
var _ring: MeshInstance3D
var _core: Node3D
var _time := 0.0
var net                                 # a rede local (tactic_net.gd); net.role "" a jogar sozinho
var replaying := false                  # o convidado está só a mostrar uma abilidade alheia
var _beep := 0.0
var _heart := 0.0
var _last_winner := -1
var _dice := RandomNumberGenerator.new()

func _ready() -> void:
	Video.enter_match(self)
	name = "Tatico"
	get_tree().quit_on_go_back = false
	process_priority = 10              # depois dos pilotos: a câmara de quem vê os outros é a nossa
	_dice.randomize()
	load_choices()
	_scale_was = get_viewport().scaling_3d_scale
	if Video.is_a15_build():
		# O A15 começa um pouco abaixo da definição do ecrã e sobe até onde se aguenta liso.
		quality_level = 1
		get_viewport().scaling_3d_scale = minf(_scale_was, 0.85)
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
	net = Net.new()
	net.name = "Rede"
	net.game = self
	add_child(net)
	net.closed.connect(func(why: String):
		back_to_menu()
		hud.notice(why))
	net.changed.connect(hud.net_changed)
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
	var way: Vector3 = Map._v(Map.planta().sol).normalized()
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
	view.look_at_from_position(Vector3(-9.5, 3.4, 22.5), Vector3(3.0, 5.6, -8.0))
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
		p.puppet = net.role != "" and id != my_id and (net.role == "client" or entry.human)
		var bot = null
		if not entry.human and net.role != "client":
			bot = Bot.new()
			add_child(bot)
			bot.setup_team(p, self, level, id)
		var label := String(Skins.CATALOG[entry.skin].name)
		if net.role != "" and entry.human and id != my_id:
			label += " ★"                      # um amigo, não um bot
		info.append({"team": entry.team, "skin": entry.skin, "bot": bot, "name": label, "credits": Rules.CREDITS, "kills": 0, "deaths": 0,
			"weapon": "pistola", "shield": 0, "armor": 0.0, "q": 1, "e": 1, "ult": 0, "lost": 0, "blind": 0.0, "slow": 0.0, "seen": 0.0, "surge": 0.0, "using": false,
			"died": false, "spent_weapon": 0, "spent_shield": 0, "c": 0, "extra": "", "spent_extra": 0, "last": "", "arm": "", "soak": 0.0, "drunk": 0.0})
		for field in TIMERS:
			info[-1][field] = 0.0
	me = pilots[my_id]
	me.third = third
	brains = [Brain.new(), Brain.new()]
	for team in 2:
		brains[team].setup(self, team)
	history = []

func _drop_players() -> void:
	brains = []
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

## Outra vez, na mesma sala (o anfitrião).
func rematch() -> void:
	hud.close_result()
	new_match()

func new_match() -> void:
	score = [0, 0]
	round_no = 0
	history = []
	paused = false
	feed = []
	chat = []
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
	var ways: RID = get_world_3d().navigation_map
	if NavigationServer3D.map_get_iteration_id(ways) == 0:
		NavigationServer3D.map_force_update(ways)            # os caminhos ainda não tinham acordado
	var slots := [0, 0]
	for id in pilots.size():
		var p = pilots[id]
		var data: Dictionary = info[id]
		if fresh_side:
			data.credits = Rules.CREDITS
			data.weapon = "pistola"
			data.shield = 0
			data.lost = 0
			data.c = 0
			data.extra = ""
			if round_no == 1:
				data.kills = 0
				data.deaths = 0
				data.ult = 0
				p.gun.heads = 0
				p.gun.hits = 0
		elif data.died:
			data.weapon = "pistola"
			data.shield = 0
		data.died = false
		data.spent_weapon = 0
		data.spent_shield = 0
		data.spent_extra = 0
		data.arm = ""
		data.last = ""
		for field in TIMERS:
			data[field] = 0.0
		var side: int = 0 if data.team == attack else 1
		p.place(Map.spawn(side == 0, slots[side]))
		slots[side] += 1
		p.net_at = p.global_position
		p.net_vel = Vector3.ZERO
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
		data.using = false
		equip(id)
	watching = -1
	_watch_now = false
	_reset_spike()
	for id in pilots.size():
		if info[id].bot != null:
			info[id].bot.fresh()
	phase = "conta"                      # antes dos chefes: só se compra na compra
	frozen = true
	# O chefe de cada equipa escolhe a jogada, quem leva o núcleo, o que se compra e quem faz o quê.
	for brain in brains:
		brain.new_round()
	spike.carrier = brains[attack].pick_carrier()
	clock = Rules.BUY_FIRST if fresh_side else Rules.BUY_TIME
	left = Rules.ROUND_TIME
	hud.say(tr("RONDA %d · %s") % [round_no, tr("ATACAS") if my_team == attack else tr("DEFENDES")], 2.2, BLUE)
	if net.role == "host":
		net.others("round_start", [round_no, spike.carrier])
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

## Alguém da equipa `team` viu o rival `id`: conta ao chefe da equipa, que decide se é para rodar.
func spotted(id: int, team: int) -> void:
	brains[team].saw(id)

var _in_red := {}                        # o rival -> os segundos de contorno que lhe restam
var _red_wait := 0.0

## Os rivais que estão mesmo à vista da câmara, sem parede nem fumo no meio, ganham o contorno e a seta vermelha.
func _mark_foes(dt: float) -> void:
	_red_wait -= dt
	var look := _red_wait <= 0.0
	if look:
		_red_wait = 0.1
	for k in pilots.size():
		if info[k].team == my_team:
			continue
		var p = pilots[k]
		var left: float = _in_red.get(k, 0.0) - dt
		if look and p.alive and _in_sight(p):
			left = 0.3
		_in_red[k] = left if p.alive else 0.0
		p.edge(_in_red[k] > 0.0)

func marked(id: int) -> bool:
	return _in_red.get(id, 0.0) > 0.0

func _in_sight(p) -> bool:
	var cam: Camera3D = me.camera
	var chest: Vector3 = p.chest()
	var far := cam.global_position.distance_to(chest)
	if far > 60.0 or (far > 3.0 and not cam.is_position_in_frustum(chest)):
		return false
	var side: Vector3 = cam.global_basis.x * 0.3
	for at in [chest, p.skull() + Vector3(0, 0.08, 0), chest + side, chest - side, p.global_position + Vector3(0, 0.45, 0)]:
		if map.clear(cam.global_position, at):
			return true
	return false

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
	if net.role == "client" and id == my_id:
		net.buy.rpc_id(1, weapon)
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
	if net.role == "client" and id == my_id:
		net.shield.rpc_id(1, which)
	return true

## A abilidade da ronda, das que há na loja do jogo original. Tocar na que já se tem devolve-a.
func buy_extra(id: int, skill: String) -> bool:
	var data: Dictionary = info[id]
	var line: Array = Rules.extra(skill)
	if phase != "conta" or line.is_empty():
		return false
	if data.extra == skill and data.c > 0:
		if data.spent_extra <= 0:
			return false                      # já vinha de outra ronda
		data.credits += data.spent_extra
		data.spent_extra = 0
		data.extra = ""
		data.c = 0
	else:
		if data.credits + data.spent_extra < int(line[2]):
			return false
		data.credits += data.spent_extra - int(line[2])
		data.spent_extra = int(line[2])
		data.extra = skill
		data.c = 1
	if net.role == "client" and id == my_id:
		net.extra.rpc_id(1, skill)
	return true

func equip(id: int) -> void:
	var p = pilots[id]
	var data: Dictionary = info[id]
	var w: Dictionary = Rules.weapon(data.weapon)
	p.gun.w = w
	p.gun.refill()
	p.weapon_fov = w.fov
	data.armor = Rules.SHIELDS[data.shield].armor

## O que um bot compra. `mood`: "poupa" (a equipa junta para a ronda seguinte), "meia" ou "tudo" — quem diz é o chefe da equipa.
func bot_buy(id: int, mood := "tudo", wants: Array = []) -> void:
	var money: int = info[id].credits
	if mood == "poupa":
		if money >= 3600:
			buy(id, "rajada")
	elif mood == "meia":
		if money >= 2300:
			buy(id, "rajada" if _dice.randf() < 0.6 else "cacadeira")
		elif money >= 1600 and _dice.randf() < 0.5:
			buy(id, "rajada")
	elif money >= 4700 + 1000 and _dice.randf() < 0.18:
		buy(id, "precisao")
	elif money >= 2900 + 400:
		buy(id, "fuzil")
	elif money >= 2200 or (round_no > 2 and money >= 1800 and _dice.randf() < 0.6):
		buy(id, "rajada" if _dice.randf() < 0.65 else "cacadeira")
	money = info[id].credits
	if money >= 1000 and info[id].weapon != "pistola":
		buy_shield(id, 2)
	elif money >= 400 and mood != "poupa":
		buy_shield(id, 1)
	if info[id].c <= 0 and mood != "poupa":
		for skill in wants:
			if info[id].credits >= int(Rules.extra(skill)[2]) and buy_extra(id, skill):
				break

func on_skill(id: int, _slot: String, skill: String) -> void:
	if Rules.ULT_ICONS.has(skill):
		hud.ult_card(id, skill)
		sound.here("cartao", 0.5 if id == my_id else 0.32)
	elif id == my_id:
		hud.say(tr(Rules.SKILLS[skill][0]), 0.9, Rules.tone(skill).lightened(0.2))
	if not brains.is_empty():
		for brain in brains:
			brain.heard_skill(id, skill)

# ---- o tempo

func _process(dt: float) -> void:
	_time += dt
	fx.tick(_time)
	abilities.look.tick(dt)
	_mark_mat.set_shader_parameter("agora", _time)
	_fly_bolts(dt)
	_pace(dt)
	for item in chat:
		item[2] -= dt
	chat = chat.filter(func(c): return c[2] > 0.0)
	for item in feed:
		item[3] -= dt
	feed = feed.filter(func(f): return f[3] > 0.0)
	if me == null or (paused and net.role == ""):
		return
	sound.listen(false, dt)
	_mark_foes(dt)
	if net.role == "client":
		_client_tick(dt)
	else:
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
					for brain in brains:
						brain.go()
			"joga":
				if not spike.planted:
					left -= dt
				_states(dt)
				abilities.tick(dt)
				for brain in brains:
					brain.think(dt)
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
	if not me.alive and (me.dead_age > 2.2 or _watch_now):
		_spectate(dt)
	_draw_core(dt)
	_aim_help(dt)
	_draw_arc()

var _scale_was := 1.0                    # a escala do 3D do jogo, para a repor à saída
var _slow_for := 0.0
var _fast_for := 0.0

## A nitidez: o 3D desenha-se à definição do ecrã e só desce se o telemóvel não aguentar mesmo, e pouco. Os soluços de abrir a ronda
## não contam, e volta a subir depressa.
func _pace(dt: float) -> void:
	if not OS.has_feature("mobile"):
		return
	var view := get_viewport()
	var weak := Video.is_a15_build()
	var fps := Engine.get_frames_per_second()
	if phase in ["menu", "conta", "fim"]:
		_slow_for = 0.0
	_slow_for = maxf(_slow_for + (dt if fps < (54.0 if weak else 48.0) else -dt), 0.0)
	_fast_for = _fast_for + dt if fps > (58.0 if weak else 56.0) else 0.0
	var least := 0.70 if weak else 0.85
	if _slow_for > 3.0 and view.scaling_3d_scale > least + 0.01:
		view.scaling_3d_scale = maxf(view.scaling_3d_scale - 0.06, least)
		_slow_for = 0.0
	elif _fast_for > (8.0 if weak else 4.0) and view.scaling_3d_scale < 0.99:
		view.scaling_3d_scale = minf(view.scaling_3d_scale + 0.05, 1.0)
		_fast_for = 0.0

## Os estados que passam com o tempo (segundos que faltam). Vão no retrato da rede pela ordem em que aqui estão.
const TIMERS := ["blind", "slow", "seen", "surge", "stun", "chill", "hush", "mirror", "thorns", "sponge", "rapid", "ghost", "magnet", "pierce", "bounce", "rush", "mend", "laser", "crystal", "acid"]

func _states(dt: float) -> void:
	for id in pilots.size():
		var data: Dictionary = info[id]
		var p = pilots[id]
		for field in TIMERS:
			if data[field] > 0.0:
				data[field] = maxf(data[field] - dt, 0.0)
		if data.mend > 0.0 and p.alive and net.role != "client":
			p.health = minf(p.health + 12.5 * dt, Duel.HEALTH)
		var pace := 1.0
		if data.stun > 0.0:
			pace = 0.12
		elif data.chill > 0.0:
			pace = 0.35
		elif data.slow > 0.0:
			pace = 0.5
		if data.rush > 0.0:
			pace *= 1.25
		if abilities.casting.has(id):
			pace *= 0.4
		elif data.laser > 0.0:
			pace *= 0.6
		p.pace_k = pace
		p.gun.jam = data.stun > 0.0 or data.laser > 0.0 or abilities.casting.has(id)
		p.gun.free = data.rapid > 0.0
		p.gun.rate = (0.72 if data.surge > 0.0 else 1.0) * (0.55 if data.rapid > 0.0 else 1.0) * (0.85 if data.rush > 0.0 else 1.0) * (1.8 if data.chill > 0.0 else 1.0)
		p.gun.haste = 0.6 if data.surge > 0.0 else 1.0

## Atordoado: mal anda, não dispara e perde a ultimate que estava a preparar.
func stun(id: int, seconds: float) -> void:
	if info[id].rush > 0.0 or not pilots[id].alive:
		return
	info[id].stun = maxf(info[id].stun, seconds)
	abilities.interrupt(id)
	if id == my_id:
		me.shake(0.8)
	if info[id].bot != null:
		info[id].bot.seeing = 0.0

## Um abanão que acontece num sítio: ao perto sente-se todo.
func quake(at: Vector3, force: float) -> void:
	if me != null:
		var far: float = me.global_position.distance_to(at)
		if far < 24.0:
			me.shake(force * pow(1.0 - far / 24.0, 1.4))

func _spectate(dt: float) -> void:
	var cut := _watch_cut
	_watch_cut = false
	if watching < 0 or not pilots[watching].alive:
		# Quem se via caiu (ou ainda não se escolheu): passa ao primeiro dos vivos.
		var mates := allies_of(my_id)
		watching = mates[0] if not mates.is_empty() else -1
		watch_turn = Vector2.ZERO
		cut = true
	if watching < 0:
		return
	var p = pilots[watching]
	var eye: Vector3 = p.eye()
	var way: Vector3 = p.aim_way().rotated(Vector3.UP, -watch_turn.x)
	way = way.rotated(way.cross(Vector3.UP).normalized(), clampf(-watch_turn.y, -1.1, 1.1))
	var back: Vector3 = -way * 2.6 + Vector3(0, 0.6, 0)
	var hit: Dictionary = map.ray(eye, eye + back)
	var spot: Vector3 = hit.position + hit.normal * 0.15 if not hit.is_empty() else eye + back
	var cam: Camera3D = me.camera
	cam.global_position = spot if cut else cam.global_position.lerp(spot, minf(dt * 12.0, 1.0))
	cam.look_at(eye + way * 8.0, Vector3.UP)
	cam.fov = lerpf(cam.fov, 66.0, minf(dt * 4.0, 1.0))

## Depois de morrer escolhe-se por quem se vê: um dos vivos da equipa.
func watch(id: int) -> bool:
	if me == null or me.alive or not allies_of(my_id).has(id):
		return false
	_watch_cut = watching != id
	watching = id
	watch_turn = Vector2.ZERO
	_watch_now = true
	return true

## O seguinte (1) ou o anterior (-1) dos vivos.
func watch_next(step: int) -> bool:
	var mates := allies_of(my_id)
	if mates.is_empty():
		return false
	var at := mates.find(watching)
	return watch(mates[posmod(at + step, mates.size())] if at >= 0 else mates[0])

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
			var can: bool = c.alive and data.using and Map.site_at(c.global_position) != "" and c.grounded()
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
					announce("NÚCLEO PLANTADO EM %s", [spike.site], 2.4)
					sound.here("abate", 0.8, 0.6)
					for brain in brains:
						brain.on_planted()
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
			_end_round(1 - attack, "NÚCLEO DESARMADO")
			return
	if spike.timer <= 0.0:
		_blow()
		_end_round(attack, "NÚCLEO REBENTOU")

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
			_end_round(1 - attack, "ATACANTES ELIMINADOS")
		elif def == 0:
			_end_round(attack, "DEFENSORES ELIMINADOS")
		elif left <= 0.0:
			_end_round(1 - attack, "FIM DO TEMPO")
	elif def == 0:
		_end_round(attack, "DEFENSORES ELIMINADOS")

func _end_round(side: int, words: String) -> void:
	if phase != "joga":
		return
	phase = "ronda"
	clock = Rules.AFTER
	score[side] += 1
	_last_winner = side
	for brain in brains:
		brain.round_over(side)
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
	announce(words, [], 3.0, side)
	sound.here("abate" if side == my_team else "cai", 0.9)

# ---- tiros e dano

func floor_under(at: Vector3) -> float:
	var hit: Dictionary = map.ray(at + Vector3(0, 0.5, 0), at + Vector3(0, -9, 0))
	return hit.position.y if not hit.is_empty() else 0.0

## O primeiro inimigo (ou torre) que um raio de `who` apanha: {} ou {t, part, who | turret}. `skip`: os que a bala já furou.
func struck_by(who, from: Vector3, way: Vector3, reach: float, skip: Array = []) -> Dictionary:
	var team: int = info[who.id].team
	var best := {}
	for p in pilots:
		if info[p.id].team == team or not p.alive or skip.has(p.id):
			continue
		var hit: Dictionary = p.struck(from, way, reach)
		if not hit.is_empty() and (best.is_empty() or hit.t < best.t):
			best = {"t": hit.t, "part": hit.part, "who": p}
	for turret in abilities.turrets:
		if turret.team == team or skip.has(turret):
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

func shot_tone(who) -> Color:
	var own := String(Skins.CATALOG[who.skin].shot)
	return Color(own) if own != "" else Color("5fe6ff")

## Um tiro: sai dos olhos pela mira e segue até bater. As abilidades compradas mudam-lhe o caminho (curvar, furar, saltar,
## atravessar paredes) e o que faz quando chega. Uma cúpula para-o sempre.
func fire(who, from: Vector3, way: Vector3, quiet: bool = false) -> void:
	var data: Dictionary = info[who.id]
	var tone := shot_tone(who)
	var mouth: Vector3 = who.mouth()
	var arm := ""
	if not quiet and data.arm != "":
		arm = data.arm
		data.arm = ""
		tone = Rules.tone(arm)
		if arm == "certeiro":
			way = who.aim_way()
	elif data.ghost > 0.0:
		tone = Rules.tone("fantasma")
	elif data.pierce > 0.0:
		tone = Rules.tone("perfurante")
	elif data.bounce > 0.0:
		tone = Rules.tone("ricochete")
	if data.magnet > 0.0:
		way = _bend(who, from, way)
	if not quiet:
		fx.muzzle(mouth, way, tone, 0.05, 2, 0.16 if who == me else 0.42)
		if arm != "":
			fx.star(mouth + way * 0.2, tone, 0.9, 0.12)
			sound.at("tiro", mouth, 1.0, 26.0, 0.55)
		if who == me:
			sound.here("tiro", 0.75, 0.8 if data.weapon in ["cacadeira", "precisao"] else 1.0)
			_buzz(12, 0.25)
		else:
			sound.at("tiro", mouth, 0.9, 16.0)
		for k in pilots.size():
			if info[k].bot != null and info[k].team != data.team:
				info[k].bot.hear(from, 45.0)
	var walls := 2 if data.pierce > 0.0 else 0          # quantas paredes finas ainda fura
	var bounces := 2 if data.bounce > 0.0 else 0
	var ghost: bool = data.ghost > 0.0
	var gone := 0.0                                      # quanto já andou
	var skip: Array = []
	var start := from                                   # de onde se conta o troço de agora
	var show := mouth
	for leg in 7:
		var far: float = Duel.REACH - gone
		if far < 0.5:
			break
		var wall: Dictionary = {} if ghost else map.ray(start, start + way * far)
		var reach: float = start.distance_to(wall.position) if not wall.is_empty() else far
		var hit: Dictionary = struck_by(who, start, way, reach, skip)
		var stop: Vector3 = start + way * (float(hit.t) if not hit.is_empty() else reach)
		var dome: Array = abilities.stopped(start, stop)
		if not dome.is_empty():
			_tracer(who, show, dome[0], tone, quiet, leg)
			abilities.dome_hit(dome)
			if arm == "explosao":
				_shot_blast(who, dome[0] - way * 0.4)
			break
		_tracer(who, show, stop, tone, quiet, leg, not hit.is_empty())
		if not hit.is_empty():
			_land(who, hit, gone + float(hit.t), stop, way, show, arm)
			if arm == "explosao":
				_shot_blast(who, stop)
				break
			if data.pierce > 0.0 or arm == "certeiro":
				skip.append(hit.turret if hit.part == "turret" else hit.who.id)
				gone += float(hit.t)
				start = stop
				show = stop
				continue
			break
		if wall.is_empty():
			break
		gone += reach
		_splat(wall, stop, way, quiet)
		if arm == "explosao":
			_shot_blast(who, stop + wall.normal * 0.15)
			break
		if bounces > 0:
			bounces -= 1
			way = way.bounce(wall.normal)
			start = stop + way * 0.03
			show = stop
			fx.star(stop, tone, 0.5, 0.1)
			sound.at("ricochete", stop, 0.35, 8.0, 1.2)
			continue
		if walls > 0:
			# Fura o que tiver até 1,2 m de grossura: a saída é a parede vista do outro lado.
			walls -= 1
			var back: Dictionary = map.ray(stop + way * 1.3, stop + way * 0.02)
			if back.is_empty() or map.inside(stop + way * 1.3):
				break
			start = back.position + way * 0.03
			show = start
			gone += 1.3
			continue
		break

## A bala curva para o rival mais perto da mira.
func _bend(who, from: Vector3, way: Vector3) -> Vector3:
	var best := 0.17
	var out := way
	for k in enemies_of(who.id):
		var p = pilots[k]
		var to: Vector3 = p.chest() - from
		var off := way.angle_to(to)
		if off < best and to.length() < 60.0 and map.clear(from, p.chest()):
			best = off
			out = to.normalized()
	return out

## O traço de um troço do tiro; em rede, os outros telemóveis também o veem (quando acerta, vai com o dano, em _land).
func _tracer(who, a: Vector3, b: Vector3, tone: Color, quiet: bool, leg: int, landed := false) -> void:
	bolt(a, b, tone, 0.075 if who == me and leg == 0 else 0.12)
	if net.role == "host" and not quiet:
		net.others("tracer", [who.id, a, b])
	elif net.role == "client" and who == me and not quiet and not landed:
		net.shot.rpc_id(1, a, b, -1, 0.0, "body")

func _splat(wall: Dictionary, end: Vector3, way: Vector3, quiet: bool) -> void:
	var what: String = wall.collider.get_meta("som", "b")
	if not quiet or randf() < 0.3:
		fx.impact(end, way, {"b": Color("cfc6ba"), "m": Color("ffd08a"), "w": Color("c99a62")}[what], {"b": "wall", "m": "metal", "w": "brick"}[what], 3, 0.3)
		_mark(end, wall.normal)
		sound.at("bate_" + what, end, 0.45, 5.0)

## A bala chegou a alguém (ou a uma torre).
func _land(who, hit: Dictionary, far: float, end: Vector3, way: Vector3, mouth: Vector3, arm: String) -> void:
	var w: Dictionary = who.gun.w
	var part: String = "body" if hit.part == "turret" else hit.part
	var hurt: float = Rules.damage_at(w, far, part)
	if arm == "certeiro":
		hurt = 150.0
		fx.star(end, Rules.tone(arm), 1.4, 0.16)
	fx.sparks(end, Color("ffe6b0"), 5, 4.0, 0.05, 0.3, -way, 70.0)
	if hit.part == "turret":
		hit.turret.hp -= hurt
		if net.role == "client" and who == me:
			net.shot.rpc_id(1, mouth, end, -2 - abilities.turrets.find(hit.turret), hurt, "body")
		return
	who.gun.hits += 1
	if hit.part == "head":
		who.gun.heads += 1
	if who == me:
		var data: Dictionary = info[hit.who.id]
		hud.hit(hit.part == "head", hit.who.health + data.armor - hurt <= 0.0)
		sound.here("cabeca" if hit.part == "head" else "acerta", 0.8)
	if net.role == "client" and who == me:
		net.shot.rpc_id(1, mouth, end, hit.who.id, hurt, hit.part)
		return
	damage(hit.who.id, hurt, mouth, who.id, hit.part)

## A bala da EXPLOSÃO: rebenta onde acertar.
func show_burst(at: Vector3) -> void:
	abilities.look.explosion(at - Vector3(0, 0.4, 0), 2.6, Rules.tone("explosao"))
	sound.at("explosao", at, 0.9, 26.0, 1.15)

func _shot_blast(who, at: Vector3) -> void:
	show_burst(at)
	if net.role == "client":
		net.blast.rpc_id(1, at)
		return
	if net.role == "host":
		net.others("burst", [at])
	shot_blast_hurts(who.id, at)

func shot_blast_hurts(id: int, at: Vector3) -> void:
	for k in enemies_of(id):
		var p = pilots[k]
		var far: float = p.chest().distance_to(at)
		if far < 2.9 and map.ray(at, p.chest()).is_empty():
			damage(k, lerpf(62.0, 26.0, clampf(far / 2.9, 0.0, 1.0)), at, id, "blast")

var _echo := false                     # o dano devolvido não volta a ser devolvido

## Todo o dano passa por aqui. O escudo leva primeiro; as abilidades de defesa mudam-no pelo caminho.
func damage(id: int, amount: float, from: Vector3, by: int, part: String) -> void:
	if net.role == "client" or phase != "joga" or not pilots[id].alive:
		return
	var data: Dictionary = info[id]
	var bullet: bool = part in ["head", "body", "legs"]
	var foe: bool = by >= 0 and by != id
	if foe and info[by].surge > 0.0:
		amount *= 1.3
	if data.acid > 0.0:
		amount *= 1.3
	if data.crystal > 0.0:
		amount *= 0.6
	if foe and not _echo:
		var back := 0.0
		if data.mirror > 0.0 and bullet:
			back = amount * 0.5
			amount *= 0.5
			abilities.look.aura_hit(id, "espelho", from)
		if data.thorns > 0.0:
			back += amount * 0.4
			abilities.look.aura_hit(id, "espinhos", from)
		if back > 0.5 and pilots[by].alive:
			_echo = true
			damage(by, back, pilots[id].chest(), id, "body")
			_echo = false
	if data.sponge > 0.0 and data.soak > 0.0:
		var drunk := minf(data.soak, amount)
		data.soak -= drunk
		amount -= drunk
		data.drunk += drunk
		abilities.look.aura_hit(id, "esponja", from)
		while data.drunk >= 35.0:
			data.drunk -= 35.0
			data.ult = mini(data.ult + 1, Rules.ULT_COST)
		if data.soak <= 0.0:
			data.sponge = 0.0
		if amount < 0.5:
			return
	var who = pilots[id]
	var attacker = pilots[by] if by >= 0 else null
	var soaked: float = 0.0 if foe and info[by].pierce > 0.0 and bullet else minf(data.armor, amount)
	data.armor -= soaked
	var rest := amount - soaked
	if rest > 0.0:
		who.hurt(rest, from, attacker, part)
	elif amount > 1.0:
		on_hurt(who, amount, from, attacker, part)

func revive(id: int, health: float) -> void:
	if replaying or (pilots[id].alive and net.role == "client"):
		return
	if net.role == "host":
		net.others("revived", [id, health])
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
		_watch_now = false
	fx.blast(at + Vector3(0, 0.8, 0), Color("9dff9a"), 1.4)
	hud.say(tr("%s DE PÉ!") % info[id].name, 1.6, BLUE if info[id].team == my_team else RED)

# ---- o que os pilotos avisam

func on_hurt(who, amount: float, from: Vector3, _by, _part: String) -> void:
	if net.role == "client":
		return                              # chega do anfitrião (remote_hurt)
	if who == me:
		remote_hurt(amount, from)
	elif info[who.id].bot != null:
		info[who.id].bot.hit_from(from)
	elif net.role == "host" and net.peer_of(who.id) > 1:
		net.hurt.rpc_id(net.peer_of(who.id), amount, from)

func on_down(who, by, part: String) -> void:
	var id: int = who.id
	var data: Dictionary = info[id]
	fx.blast(who.global_position + Vector3(0, 1.0, 0), tone_of(data.team), 1.4)
	sound.at("cai", who.global_position, 1.0, 14.0)
	if net.role == "client":
		return                              # o resto vem do anfitrião (remote_down e o retrato)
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
	_tell_down(killer, id, part == "head")
	if net.role == "host":
		net.others("down", [id, killer, part == "head"])
	for brain in brains:
		brain.fell(id, killer, who.global_position)
	if spike.get("carrier", -1) == id:
		spike.carrier = -1
		spike.at = Vector3(who.global_position.x, floor_under(who.global_position), who.global_position.z)
		spike.plant = 0.0
		if data.team == my_team:
			hud.say(tr("NÚCLEO CAÍDO"), 1.2, Color("ff9a4a"))

func _tell_down(killer: int, id: int, head: bool) -> void:
	feed.append([killer, id, head, 4.0])
	if feed.size() > 5:
		feed.pop_front()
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
	Engine.time_scale = 0.0 if on and net.role == "" else 1.0          # em rede o tempo não para
	_mouse()
	hud.show_pause(on)

func _mouse() -> void:
	var play: bool = phase in ["joga", "ronda"] and not paused and not OS.has_feature("mobile")
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if play else Input.MOUSE_MODE_VISIBLE

func back_to_menu() -> void:
	net.leave()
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
	if phase == "menu" and hud.net_page != "":
		hud.leave_net()                  # o botão de trás, na rede, volta ao menu do modo
		return
	net.leave()
	paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if get_parent() != get_tree().root or not ResourceLoader.exists("res://scenes/main.tscn"):
		back_to_menu()
		return
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(int(ProjectSettings.get_setting("display/window/handheld/orientation", DisplayServer.SCREEN_PORTRAIT)))
	get_tree().change_scene_to_file("res://scenes/main.tscn")

# ---- a equipa fala

var chat: Array = []                    # [quem (-1 o plano), texto, segundos]: o que a tua equipa vai dizendo

func radio(id: int, team: int, key: String, args: Array = []) -> void:
	if team == my_team and phase != "menu":
		show_radio(id, key, args)
	if net.role == "host":
		net.others("talk", [id, team, key, args])

func show_radio(id: int, key: String, args: Array) -> void:
	if id >= pilots.size():
		return
	var text := tr(key) % args if not args.is_empty() else tr(key)
	if id < 0:
		chat = chat.filter(func(c): return c[0] >= 0)
	chat.append([id, text, 6.0 if id < 0 else 4.0])
	if chat.size() > 3:
		chat.pop_front()
	sound.here("radio", 0.28, 1.5)

## Tu mandas: um local tocado no minimapa ("A", "B", "C") ou a jogada escolhida na compra.
func order(what: String) -> void:
	if net.role == "client":
		net.order.rpc_id(1, what)
	else:
		take_order(my_id, what)

func take_order(id: int, what: String) -> void:
	var brain = brains[info[id].team]
	if Map.SITES.has(what):
		if phase == "joga":
			brain.ask(what)
	else:
		brain.choose(what)

# ---- em rede (tactic_net.gd)

const PHASES := ["menu", "conta", "joga", "ronda", "fim"]
const LETTERS := ["", "A", "B", "C"]
const SNAP_HEAD := 18
const SNAP_EACH := 25

func begin_net(roster: Array, mine_id: int, p_level: int) -> void:
	level = p_level
	hud.close_all()
	setup_players(roster, mine_id)
	score = [0, 0]
	round_no = 0
	feed = []
	paused = false
	if net.role == "host":
		new_match()
	else:
		phase = "conta"
		frozen = true
		clock = Rules.BUY_FIRST

## Quem saiu deixa o lugar a um bot.
func take_over(id: int) -> void:
	if id >= pilots.size() or info[id].bot != null:
		return
	pilots[id].puppet = false
	var bot = Bot.new()
	add_child(bot)
	bot.setup_team(pilots[id], self, level, id)
	bot.fresh()
	info[id].bot = bot
	brains[info[id].team].joined(id)
	info[id].name = String(Skins.CATALOG[info[id].skin].name)

func announce(key: String, args: Array = [], seconds: float = 2.0, team: int = -1) -> void:
	show_words(key, args, seconds, team)
	if net.role == "host":
		net.others("say", [key, args, seconds, team])

func show_words(key: String, args: Array, seconds: float, team: int) -> void:
	var tone: Color = Color("ff9a4a") if team < 0 else (BLUE if team == my_team else RED)
	hud.say(tr(key) % args if not args.is_empty() else tr(key), seconds, tone)

func _flags(id: int) -> int:
	var p = pilots[id]
	var f := 0
	for pair in [[p.alive, 1], [p.crouched, 2], [p.sliding, 4], [p.running, 8], [p.ads > 0.5 or p.wish.aim, 16], [info[id].using, 32], [p.grounded(), 64], [p.wish.fire, 128], [p.climbing, 256]]:
		if pair[0]:
			f |= pair[1]
	return f

func _pose_puppet(p, f: int) -> void:
	p.crouched = f & 2 != 0
	p.sliding = f & 4 != 0
	p.running = f & 8 != 0
	p.wish.aim = f & 16 != 0
	p._grounded = f & 64 != 0
	p.wish.fire = f & 128 != 0

func my_state() -> PackedFloat32Array:
	var at: Vector3 = me.global_position
	var v: Vector3 = me.velocity
	return PackedFloat32Array([at.x, at.y, at.z, v.x, v.y, v.z, me.yaw, me.pitch, me.lean, _flags(my_id)])

## O anfitrião: onde está e o que faz o robô de um convidado.
func apply_state(id: int, d: PackedFloat32Array) -> void:
	if id >= pilots.size() or not pilots[id].puppet or not pilots[id].alive:
		return
	var p = pilots[id]
	if not frozen:
		p.net_at = Vector3(clampf(d[0], -Map.HALF, Map.HALF), clampf(d[1], -3.0, 26.0), clampf(d[2], -Map.HALF, Map.HALF))
		p.net_vel = Vector3(d[3], d[4], d[5]).limit_length(30.0)
	p.yaw = d[6]
	p.pitch = d[7]
	p.lean = d[8]
	_pose_puppet(p, int(d[9]))
	info[id].using = int(d[9]) & 32 != 0

## O anfitrião: um tiro de um convidado (quem acertou é o telemóvel dele).
func apply_shot(id: int, from: Vector3, end: Vector3, victim: int, amount: float, part: String) -> void:
	if phase != "joga" or not pilots[id].alive:
		return
	show_shot(id, from, end)
	net.others("tracer", [id, from, end], id)
	amount = clampf(amount, 0.0, 200.0)
	if victim >= 0 and victim < pilots.size() and info[victim].team != info[id].team and pilots[victim].alive:
		pilots[id].gun.hits += 1
		if part == "head":
			pilots[id].gun.heads += 1
		damage(victim, amount, from, id, part)
	elif victim <= -2 and -2 - victim < abilities.turrets.size():
		abilities.turrets[-2 - victim].hp -= amount

## Um tiro de outro, visto e ouvido aqui.
func show_shot(id: int, from: Vector3, end: Vector3) -> void:
	if id >= pilots.size():
		return
	var who = pilots[id]
	var tone := shot_tone(who)
	bolt(from, end, tone, 0.12)
	fx.muzzle(from, (end - from).normalized(), tone, 0.05, 2, 0.42)
	sound.at("tiro", from, 0.9, 16.0)
	who.recoil(Vector2.ZERO)
	who.gun.since = 0.0
	for k in pilots.size():
		if info[k].bot != null and info[k].team != info[id].team:
			info[k].bot.hear(from, 45.0)

func replay(id: int, skill: String, point: Vector3, seed_value: int) -> void:
	if id >= pilots.size() or not Rules.SKILLS.has(skill):
		return
	replaying = true
	abilities.play(id, skill, null if point == Vector3.INF else point, seed_value)
	if not Rules.ULT_ICONS.has(skill) and skill != "eco":
		info[id].last = skill
	on_skill(id, "", skill)
	replaying = false

## O convidado: a ultimate de alguém saiu mesmo, e para este sítio.
func released(id: int, skill: String, point: Vector3, seed_value: int) -> void:
	if id >= pilots.size() or not Rules.SKILLS.has(skill):
		return
	replaying = true
	abilities.release(id, skill, null if point == Vector3.INF else point, seed_value)
	replaying = false

func remote_hurt(amount: float, from: Vector3) -> void:
	hud.wound(from, amount)
	_buzz(45, 0.6)
	sound.here("levas", clampf(amount / 26.0, 0.4, 1.0))

func _fall(id: int) -> void:
	var p = pilots[id]
	if not p.alive:
		return
	var was := frozen
	frozen = false
	p.hurt(999.0, p.global_position + p.ahead(), null, "body")
	frozen = was

func remote_down(victim: int, killer: int, head: bool) -> void:
	if victim >= pilots.size():
		return
	_fall(victim)
	_tell_down(killer, victim, head)

## Ronda nova, vinda do anfitrião.
func client_round(number: int, carrier: int) -> void:
	hud.close_result()
	round_no = number - 1
	next_round()
	spike.carrier = carrier

func snapshot() -> PackedFloat32Array:
	var d := PackedFloat32Array([PHASES.find(phase), clock, left, score[0], score[1], round_no, attack, spike.carrier, 1.0 if spike.planted else 0.0,
		maxi(LETTERS.find(spike.site), 0), spike.plant, spike.defuse, 1.0 if spike.half else 0.0, spike.timer, spike.defuser, spike.at.x, spike.at.y, spike.at.z])
	for id in pilots.size():
		var p = pilots[id]
		var i: Dictionary = info[id]
		var at: Vector3 = p.global_position
		var v: Vector3 = p.velocity
		var weapon := 0
		for k in Rules.WEAPONS.size():
			if Rules.WEAPONS[k].id == i.weapon:
				weapon = k
		d.append_array(PackedFloat32Array([at.x, at.y, at.z, v.x, v.y, v.z, p.yaw, p.pitch, p.lean, _flags(id), p.health, i.armor, weapon, i.shield, i.credits,
			i.kills, i.deaths, i.ult, i.q, i.e, i.c, _extra_index(i.extra), 1.0 if abilities.casting.has(id) else 0.0, i.soak, _state_bits(i)]))
	return d

func _extra_index(skill: String) -> int:
	for k in Rules.EXTRAS.size():
		if Rules.EXTRAS[k][0] == skill:
			return k
	return -1

## Que estados tem alguém agora, num número só (quanto lhes falta, contam os outros por si).
func _state_bits(data: Dictionary) -> int:
	var bits := 0
	for k in TIMERS.size():
		if data[TIMERS[k]] > 0.0:
			bits |= 1 << k
	return bits

func apply_snap(d: PackedFloat32Array) -> void:
	if pilots.is_empty() or d.size() != SNAP_HEAD + pilots.size() * SNAP_EACH or int(d[5]) != round_no:
		return
	clock = d[1]
	left = d[2]
	score = [int(d[3]), int(d[4])]
	attack = int(d[6])
	var was_planted: bool = spike.planted
	var was_carrier: int = spike.carrier
	spike.carrier = int(d[7])
	spike.planted = d[8] > 0.5
	spike.site = LETTERS[clampi(int(d[9]), 0, 3)]
	spike.plant = d[10]
	spike.defuse = d[11]
	spike.half = d[12] > 0.5
	spike.timer = d[13]
	spike.defuser = int(d[14])
	spike.at = Vector3(d[15], d[16], d[17])
	if was_carrier < 0 and spike.carrier >= 0 and info[spike.carrier].team == my_team:
		hud.say(tr("NÚCLEO APANHADO"), 1.0, Color("ff9a4a"))
	elif was_carrier >= 0 and spike.carrier < 0 and not spike.planted and info[was_carrier].team == my_team:
		hud.say(tr("NÚCLEO CAÍDO"), 1.2, Color("ff9a4a"))
	if spike.planted and not was_planted:
		_beep = 0.0
	var now: String = PHASES[clampi(int(d[0]), 0, 4)]
	for id in pilots.size():
		var k := SNAP_HEAD + id * SNAP_EACH
		var p = pilots[id]
		var i: Dictionary = info[id]
		var f := int(d[k + 9])
		var up := f & 1 != 0
		i.armor = d[k + 11]
		var weapon: String = Rules.WEAPONS[clampi(int(d[k + 12]), 0, Rules.WEAPONS.size() - 1)].id
		i.shield = int(d[k + 13])
		i.credits = int(d[k + 14])
		i.kills = int(d[k + 15])
		i.deaths = int(d[k + 16])
		i.ult = int(d[k + 17])
		i.q = int(d[k + 18])
		i.e = int(d[k + 19])
		i.c = int(d[k + 20])
		var own := int(d[k + 21])
		i.extra = Rules.EXTRAS[own][0] if own >= 0 and own < Rules.EXTRAS.size() else ""
		if d[k + 22] < 0.5 and abilities.casting.has(id) and abilities.casting[id].left < Rules.WINDUP - 0.4:
			abilities.interrupt(id)
		i.soak = d[k + 23]
		var bits := int(d[k + 24])
		for t in TIMERS.size():
			# O anfitrião diz quem tem o quê; o relógio de cada um já anda aqui, só se acerta.
			i[TIMERS[t]] = maxf(i[TIMERS[t]], 0.25) if bits >> t & 1 else 0.0
		if i.weapon != weapon or p.gun.w.get("id", "") != weapon:
			i.weapon = weapon
			p.gun.w = Rules.weapon(weapon)
			p.weapon_fov = p.gun.w.fov
			p.gun.refill()
		if id != my_id:
			p.net_at = Vector3(d[k], d[k + 1], d[k + 2])
			p.net_vel = Vector3(d[k + 3], d[k + 4], d[k + 5])
			p.yaw = d[k + 6]
			p.pitch = d[k + 7]
			p.lean = d[k + 8]
			_pose_puppet(p, f)
			i.using = f & 32 != 0
		if p.alive and not up and now != "conta":
			_fall(id)
		elif not p.alive and up and now == "joga":
			revive(id, d[k + 10])
			p.net_at = p.global_position
		if p.alive:
			p.health = d[k + 10]
	me.busy = now == "joga" and ((spike.carrier == my_id and spike.plant > 0.0) or spike.defuser == my_id)
	if now != phase:
		_enter_phase(now)

func _enter_phase(now: String) -> void:
	phase = now
	match now:
		"joga":
			frozen = false
			hud.close_buy()
			sound.here("recarrega_b", 0.8)
			hud.say(tr("LUTA!"), 0.7)
			_mouse()
		"fim":
			frozen = true
			_mouse()
			hud.show_result()

## O convidado só faz andar os relógios e o que se vê; o resto chega do anfitrião.
func _client_tick(dt: float) -> void:
	match phase:
		"conta":
			clock = maxf(clock - dt, 0.0)
		"joga":
			if spike.planted:
				spike.timer = maxf(spike.timer - dt, 0.0)
				_beep -= dt
				if _beep <= 0.0:
					_beep = clampf(spike.timer / Rules.SPIKE_TIME, 0.12, 1.0)
					sound.at("vazio", spike.at + Vector3(0, 0.4, 0), 1.0, 30.0, 1.7)
			else:
				left = maxf(left - dt, 0.0)
			_states(dt)
			abilities.tick(dt)
		"ronda":
			clock = maxf(clock - dt, 0.0)
			_states(dt)
