extends Node3D
## A LUTA 1 contra 1: duas equipas de três robôs num ringue redondo, e só um de cada lado a lutar de cada vez. Os outros dois são
## suportes: chama-se por eles a meio do combate, e troca-se de líder. A vida, a energia e as trocas são da equipa. Aqui estão as
## regras, as rondas, a câmara e o que um golpe faz; os lutadores são fight_robot.gd, as abilidades fight_powers.gd, as ultimates
## fight_cinema.gd, o rival fight_brain.gd e o ecrã fight_hud.gd.

const Rules = preload("res://scripts/fight/fight_rules.gd")
const Fighter = preload("res://scripts/fight/fight_robot.gd")
const Arena = preload("res://scripts/fight/fight_arena.gd")
const Ship = preload("res://scripts/fight/fight_ship.gd")
const Lab = preload("res://scripts/fight/fight_lab.gd")
const Powers = preload("res://scripts/fight/fight_powers.gd")
const Flora = preload("res://scripts/fight/fight_flora.gd")
const Garden = preload("res://scripts/fight/fight_garden.gd")
const Forms = preload("res://scripts/fight/fight_forms.gd")
const Ninja = preload("res://scripts/fight/fight_ninja.gd")
const Reaper = preload("res://scripts/fight/fight_reaper.gd")
const Arts = preload("res://scripts/fight/fight_arts.gd")
const Net = preload("res://scripts/fight/fight_net.gd")
const Lock = preload("res://scripts/fight/fight_lock.gd")
const Marks = preload("res://scripts/fight/fight_marks.gd")
const Eye = preload("res://scripts/fight/fight_eye.gd")
const Steel = preload("res://scripts/fight/fight_steel.gd")
const Show = preload("res://scripts/fight/fight_show.gd")
const Props = preload("res://scripts/fight/fight_props.gd")
const Cinema = preload("res://scripts/fight/fight_cinema.gd")
const Brain = preload("res://scripts/fight/fight_brain.gd")
const Dummy = preload("res://scripts/fight/fight_dummy.gd")
const Sound = preload("res://scripts/fight/fight_sound.gd")
const Hud = preload("res://scripts/fight/fight_hud.gd")
const Look = preload("res://scripts/fps/tactic_fx.gd")
const Fx = preload("res://scripts/presentation/fx.gd")
const Finish = preload("res://scripts/presentation/arena_finish.gd")
const PcLook = preload("res://scripts/presentation/pc_look.gd")
const Video = preload("res://scripts/settings/video_settings.gd")
const Wreck = preload("res://scripts/presentation/robot_wreck.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const Wings = preload("res://scripts/presentation/wings.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const BLUE := Color("35bff2")
const RED := Color("f4505f")
const SAVE := "user://fight.cfg"
const PLACES := {"navio": "NAVIO", "estadio": "ESTÁDIO", "treino": "TREINO"}      # os campos de batalha e o nome no menu

# O que os robôs e as peças do jogo pedem a quem os mostra.
var materials := {}
var shapes := {}
var theme := {"sky_low": Color("dfeaf2"), "sky_mid": Color("86c2ee"), "sky_top": Color("3f8edb")}
var quality_level := 2
var key_light: DirectionalLight3D
var fill_light: DirectionalLight3D
var shadows := false

var map
var fx
var look
var sound
var hud
var powers
var flora                              # as plantas do BROTO
var props                              # os objetos: barris, âncoras, mísseis, sucata, o chão partido
var garden                             # o que só o BROTO EM FLOR faz, e o jardim dele (fight_garden.gd)
var forms                              # o mundo de quem se transforma: chão, céu, luz, ar e música (fight_forms.gd)
var ninja                              # as kunais e as sombras do FAÍSCA
var reaper
var marks                             # o que um combo deixa no rival, e o REMATE que o faz rebentar (fight_marks.gd)
var arts                              # o que os golpes próprios de cada robô fazem (fight_arts.gd)
var steel                              # o peso dos golpes de lâmina
var grand                              # os efeitos grandes (fight_show.gd)
var cinema
var pilots: Array = []                 # os seis, por esta ordem: três da equipa 0, três da 1
var models: Array = []                 # a tua equipa em pose, por trás do menu
var info: Array = []
var sides: Array = []                  # o que é de cada equipa
var me                                 # o teu líder
var my_team := 0
var lock                               # o braço de ferro (fight_lock.gd)
var net                                # a dois, na mesma Wi-Fi (fight_net.gd)
var dice := RandomNumberGenerator.new() # o acaso que conta para a luta (a dois, sai igual nos dois telemóveis)
var phase := "menu"                    # menu, entra, luta, cena, ko, ronda, fim
var time := 0.0                        # o tempo do combate: pára nos impactos e abranda nas cenas
var clock := Rules.ROUND_TIME
var round_no := 0
var level := 1
var place := "navio"                   # o campo de batalha: "navio" (pequeno, o do GANCHO), "estadio" (grande) ou "treino" (a sala do boneco)
var drill := false                     # na sala de treino: sem rondas nem relógio, com um boneco em vez do rival
var habit := 0                         # o que o boneco faz (fight_dummy.gd): 0 está parado, 1 defende, 2 ataca
var tally := {"golpes": 0, "dano": 0.0, "melhor": 0.0, "mais": 0}      # na sala: o combo de agora (ou o último) e o melhor
var _crown := 0.0                      # segundos em que a ultimate pedida é a da equipa
var _calm := 0.0                       # há quanto tempo ninguém bate no boneco
var picks := [0, 7, 10]                # a tua equipa (skins), o líder primeiro
var paused := false
var upright := false
var camera: Camera3D
var wreck
var beat := 0.0                        # o tempo a sério desta imagem, mesmo com o mundo parado
var _stop := 0.0                       # quanto falta do impacto
var _drag := 1.0                       # a câmara lenta
var _drag_left := 0.0
var _phase_t := 0.0
var eye                                # a câmara (fight_eye.gd)
var _slow_wait := 0.0                  # segundos até um golpe grande poder voltar a abrandar o tempo
var _winner := -1
var _models_were: Array = []

func _ready() -> void:
	Video.enter_match(self)
	name = "Luta"
	# Os golpes pedem o corpo articulado: fora dos APKs (que já os trazem) pede-se aqui os modelos novos.
	_models_were = Robots.force_new
	if not Robots.use_new("bit_novo"):
		Robots.force_new = Robots.NEW_ROBOTS.values()
	get_tree().quit_on_go_back = false
	load_choices()
	if Video.is_a15_build():
		quality_level = 1
	_make_air()
	_make_map()
	fx = Fx.new()
	fx.quality = 2 if PcLook.on() else 1
	add_child(fx)
	sound = Sound.new()
	sound.game = self
	add_child(sound)
	sound.settle(place)
	look = Look.new()
	look.name = "Efeitos"
	add_child(look)
	look.burns = func(at: Vector3) -> bool: return at.y < 0.6 and not forms.sea(at)      # nem no ar, nem na água
	look.setup(self)
	props = Props.new()
	props.name = "Objetos"
	props.game = self
	add_child(props)
	props.setup()
	powers = Powers.new()
	powers.game = self
	add_child(powers)
	flora = Flora.new()
	flora.name = "Plantas"
	flora.game = self
	add_child(flora)
	garden = Garden.new()
	garden.name = "Jardineiro"
	garden.game = self
	add_child(garden)
	forms = Forms.new(self)
	add_child(forms)
	reaper = Reaper.new(self)
	add_child(reaper)
	arts = Arts.new(self)
	add_child(arts)
	marks = Marks.new(self)
	add_child(marks)
	lock = Lock.new(self)
	add_child(lock)
	ninja = Ninja.new()
	ninja.name = "Ninja"
	ninja.game = self
	Ninja._paint = Robots.paint_material(self, 0.25)
	add_child(ninja)
	steel = Steel.new()
	steel.game = self
	add_child(steel)
	grand = Show.new()
	grand.game = self
	add_child(grand)
	cinema = Cinema.new()
	cinema.game = self
	add_child(cinema)
	camera = Camera3D.new()
	camera.name = "Camara"
	camera.fov = 56.0
	camera.near = 0.08
	camera.far = 460.0
	add_child(camera)
	camera.make_current()
	eye = Eye.new()
	eye.game = self
	Show.stage(fx)
	Show.stage(steel)
	grand.warm()
	hud = Hud.new()
	hud.game = self
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	layer.add_child(hud)
	net = Net.new()
	net.name = "Rede"
	net.game = self
	add_child(net)
	net.changed.connect(hud.room_changed)
	net.closed.connect(hud.room_closed)
	turn_screen(upright)
	open_menu()

func _exit_tree() -> void:
	Robots.force_new = _models_were
	if wreck != null and is_instance_valid(wreck) and wreck.get_parent() == null:
		wreck.free()

func load_choices() -> void:
	var saved := ConfigFile.new()
	if saved.load(SAVE) == OK:
		var list = saved.get_value("luta", "equipa", picks)
		if list is Array and list.size() == 3 and list.all(func(k): return k is int and k >= 0 and k < 12):
			picks = list
		level = clampi(int(saved.get_value("luta", "nivel", 1)), 0, 2)
		upright = bool(saved.get_value("luta", "alto", false))
		place = String(saved.get_value("luta", "campo", place))
		if not PLACES.has(place):
			place = PLACES.keys()[0]
		habit = clampi(int(saved.get_value("luta", "boneco", 0)), 0, Dummy.HABITS.size() - 1)

func save_choices() -> void:
	var saved := ConfigFile.new()
	saved.load(SAVE)
	saved.set_value("luta", "equipa", picks)
	saved.set_value("luta", "nivel", level)
	saved.set_value("luta", "alto", upright)
	saved.set_value("luta", "campo", place)
	saved.set_value("luta", "boneco", habit)
	saved.save(SAVE)

func turn_screen(up: bool) -> void:
	upright = up
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_PORTRAIT if up else DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	save_choices()

## O campo de batalha escolhido, com a luz dele.
func _make_map() -> void:
	map = {"navio": Ship, "treino": Lab}.get(place, Arena).new()
	add_child(map)
	move_child(map, 0)
	map.build(self)
	map.light(key_light, fill_light)

## Muda de campo no menu: o outro sai de cena e a equipa fica onde está.
func change_place(to: String) -> void:
	if to == place or phase != "menu" or not PLACES.has(to):
		return
	place = to
	save_choices()
	remove_child(map)
	map.queue_free()
	_make_map()
	sound.settle(place)
	props.setup()

func _make_air() -> void:
	key_light = DirectionalLight3D.new()
	key_light.shadow_enabled = false
	if PcLook.on():
		PcLook.sun(key_light, 46.0)
		shadows = true
	add_child(key_light)
	fill_light = DirectionalLight3D.new()
	PcLook.fill(fill_light)
	add_child(fill_light)
	var air := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = theme.sky_mid
	Finish.environment(env, quality_level)
	air.environment = env
	add_child(air)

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

func open_menu() -> void:
	phase = "menu"
	my_team = 0
	if net != null:
		net.live = false
	sound.quiet()
	sound.rest()
	sound.say("voz_escolhe", 0.7, 45.0)
	_drop()
	map.clean()
	map.board("")
	show_team()
	if net != null:
		net.invite()
	hud.open_menu()

## A equipa escolhida posa no ringue enquanto se escolhe: o líder à frente, os suportes ao lado.
func show_team() -> void:
	for k in 3:
		var fresh := false
		if models.size() <= k:
			var f = Fighter.new()
			add_child(f)
			f.setup(self, 90 + k, my_team, k, picks[k])
			models.append(f)
			fresh = true
		var f = models[k]
		if f.skin != picks[k]:
			f.dress(picks[k])
			fresh = true
			look.tower(f.position, 0.3, 1.3, 2.4, f.shot, 0.4)
		if fresh:
			var spot: Vector3 = [Vector3(0, 0, 0.9), Vector3(-1.45, 0, -0.5), Vector3(1.45, 0, -0.5)][k]
			f.place(spot, spot + Vector3(-spot.x * 0.12, 0, 5))
			f.enter("vence")
			f.play(["heroi", "cruza", "cruza"][k] if not f.blade() or f.ninja() else "heroi", 1.0, 0.15)

## Começa: a tua equipa contra três dos outros robôs.
func start(mine: Array, p_level: int, theirs: Array = []) -> void:
	picks = mine.duplicate()
	level = p_level
	save_choices()
	if theirs.is_empty():
		var rest: Array = range(12).filter(func(k): return not mine.has(k))
		rest.shuffle()
		theirs = rest.slice(0, 3)
	_drop()
	drill = place == "treino"
	tally = {"golpes": 0, "dano": 0.0, "melhor": 0.0, "mais": 0}
	_crown = 0.0
	_calm = 0.0
	for team in 2:
		sides.append({"team": team, "crew": [], "lead": 0, "life": Rules.LIFE, "shown": Rules.LIFE, "energy": Rules.ENERGY_START, "guard": Rules.GUARD, "guard_wait": 0.0, "swaps": float(Rules.SWAPS), "free_wait": 0.0, "bar": 0.0,
			"wait": [0.0, 0.0, 0.0], "lead_wait": 0.0, "wins": 0, "combo": 0, "weary": 0.0, "combo_hurt": 0.0, "combo_t": 0.0, "best": 0, "awake_t": 0.0, "awoke": false, "brain": null})
	for team in 2:
		for slot in 3:
			if drill and team != my_team:
				if slot > 0:
					sides[team].crew.append(sides[team].crew[0])      # o boneco está sozinho: é ele os três
					continue
				theirs = [Rules.DUMMY]
			var id := team * 3 + slot
			info.append({"team": team, "name": ""})
			var f = Fighter.new()
			add_child(f)
			f.setup(self, id, team, slot, (mine if team == my_team else theirs)[slot])
			info[id].name = called(f.skin)
			pilots.append(f)
			sides[team].crew.append(id)
	var brain = (Dummy if drill else Brain).new()
	brain.setup(self, 1 - my_team, level)
	sides[1 - my_team].brain = brain
	wreck = Wreck.new()
	props.expect(pilots)
	if pilots.any(func(f): return f.base == 3):
		flora.warm()
	round_no = 0
	next_round()
	forms.warm(pilots.map(func(f): return f.base))

func _drop() -> void:
	hud.reset_round()
	powers.clear()
	flora.clear()
	garden.clear()
	forms.clear()
	ninja.clear()
	reaper.clear()
	arts.clear()
	marks.clear()
	lock.clear()
	steel.clear()
	grand.clear()
	props.clear()
	look.clear()
	cinema.stop()
	for f in pilots + models:
		f.queue_free()
	models = []
	if wreck != null and is_instance_valid(wreck):
		if wreck.get_parent() == null:
			wreck.free()
		else:
			wreck.queue_free()
	wreck = null
	pilots = []
	info = []
	sides = []
	me = null

func next_round() -> void:
	hud.reset_round()
	round_no += 1
	powers.clear()
	flora.clear()
	garden.clear()
	forms.clear()
	ninja.clear()
	reaper.clear()
	arts.clear()
	marks.clear()
	lock.clear()
	steel.clear()
	grand.clear()
	props.clear()
	look.clear()
	if wreck != null and wreck.get_parent() != null:
		# O que caiu na ronda anterior volta a montar-se por inteiro.
		wreck.queue_free()
		wreck = Wreck.new()
		for f in pilots:
			if not f.alive:
				f.dress(f.skin)
				f.alive = true
	for side in sides:
		side.life = Rules.LIFE
		side.shown = Rules.LIFE
		side.energy = Rules.ENERGY_START if round_no == 1 else maxf(side.energy, Rules.ENERGY_START)
		side.guard = Rules.GUARD
		side.guard_wait = 0.0
		side.swaps = float(Rules.SWAPS)
		side.free_wait = 0.0
		side.wait = [0.0, 0.0, 0.0]
		side.wait_total = [Rules.SUPPORT_WAIT, Rules.SUPPORT_WAIT, Rules.SUPPORT_WAIT]
		side.lead_wait = 0.0
		side.combo = 0
		side.combo_hurt = 0.0
		side.weary = 0.0
		side.combo_t = 0.0
		# A forma pertence ao líder. O tempo só corre em _run_sides, durante
		# a luta. A ativação da nova ronda fica disponível depois de expirar.
		side.awoke = false
	clock = Rules.ROUND_TIME
	_slow_wait = 0.0
	_stop = 0.0
	_drag = 1.0
	_drag_left = 0.0
	for team in 2:
		var way := 1.0 if team == 0 else -1.0
		for slot in 3:
			var f = pilots[sides[team].crew[slot]]
			f.place(Vector3([0.0, -2.2, 2.2][slot], 0, way * (apart() + (1.5 if slot > 0 else 0.0))), Vector3([0.0, -2.2, 2.2][slot], 0, 0))
			f.enter("entra")
			f.play("cruza" if slot > 0 else ("energia" if not f.ninja() else "nin_selos"), 1.0, 0.2)
	me = leader(my_team)
	eye.reset()
	phase = "entra"
	_phase_t = 0.0
	map.clean()
	_resume_forms()
	if drill:
		# O boneco está na marca, a meio do ringue, e começa-se logo: nem ronda, nem apresentações.
		var dummy = leader(1 - my_team)
		dummy.place(Vector3.ZERO, me.position)
		dummy.enter("entra")
		sides[my_team].energy = Rules.ENERGY         # tudo pronto a usar desde o primeiro instante
		sides[my_team].bar = Rules.TEAM_COST
		map.board("")
		sound.here("transforma", 0.5)
		if hud.touch:
			hud.place_keys()
		return
	map.board(tr("RONDA %d") % round_no, Color("ffcf48"), 2.6)
	hud.round_card(round_no)
	var last: bool = sides.all(func(s): return s.wins == Rules.TO_WIN - 1)
	sound.here("vs", 0.9)
	sound.say("voz_ultima" if last else "voz_ronda_%d" % mini(round_no, 2), 0.75)
	if hud.touch:
		hud.place_keys()

## O K.O. limpa toda a arena. Reconstrói só os mundos ainda ativos, do mais
## antigo para o mais recente. Não repete a cena nem volta a encher a energia.
func _resume_forms() -> void:
	var active := []
	for side in sides:
		var f = leader(side.team)
		if side.awake_t > 0.0 and f.awake:
			active.append(f)
	if active.is_empty():
		play_tune()
		return
	if active.size() == 2 and sides[0].awake_t > sides[1].awake_t:
		active.reverse()
	for f in active:
		forms.begin(f, f == active.back(), false)

## A música de agora: a do campo, ou a da ronda que decide. Quem se transforma traz a sua (fight_forms.gd).
func play_tune() -> void:
	if not drill and sides.size() == 2 and sides.all(func(s): return s.wins == Rules.TO_WIN - 1):
		sound.tune(sound.LAST_TUNE)
	else:
		sound.rest()

## O nome de quem veste uma skin.
func called(skin: int) -> String:
	if Rules.FORMS.has(skin):
		return tr(Rules.FORMS[skin].nome) if Rules.FORMS[skin].has("nome") else called(Rules.base_of(skin))
	return tr("BONECO") if skin == Rules.DUMMY else String(Skins.CATALOG[skin].name)

## Quanto dura a entrada: na sala de treino é só a câmara a assentar.
func entry() -> float:
	return 0.9 if drill else 2.6

## A que distância do meio cada equipa entra: mais perto no ringue pequeno.
func apart() -> float:
	return minf(5.2, map.radius * 0.5)

func leader(team: int):
	return pilots[sides[team].crew[sides[team].lead]]

func brain_of(team: int):
	return sides[team].brain

func tone_of(team: int) -> Color:
	return BLUE if team == my_team else RED

func floor_under(_at: Vector3) -> float:
	return 0.0

func _process(real: float) -> void:
	if net != null and net.live:
		net.run(minf(real, 0.05))
	else:
		step(real)

## A luta abranda por inteiro, incluindo animações e projéteis. A rede, o toque,
## os menus e as sequências com música mantêm os seus relógios.
func _fight_delta(real: float) -> float:
	var fighting: bool = phase == "luta" and not lock.on()
	var speed := Rules.FIGHT_SPEED if fighting else 1.0
	# Amortece o impacto sem imobilizar os dois corpos. Amostra a meio do
	# passo para não acrescentar um fotograma inteiro a cada pausa no A15.
	var scale := 1.0
	if _stop > 0.0:
		if fighting:
			scale = lerpf(1.0, 0.22, smoothstep(0.0, 0.06, _stop - real * 0.5))
		else:
			scale = 0.04
		_stop = maxf(_stop - real, 0.0)
	if _drag_left > 0.0:
		var drag := lerpf(1.0, _drag, smoothstep(0.0, 0.10, _drag_left - real * 0.5))
		scale = minf(scale, drag) if fighting else scale * _drag
		_drag_left = maxf(_drag_left - real, 0.0)
	return real * speed * scale

## Um passo da luta.
func step(real: float) -> void:
	real = minf(real, 0.05)
	if paused:
		return
	beat = real
	var dt := _fight_delta(real)
	time += dt
	fx.tick(time)
	look.tick(dt)
	_slow_wait = maxf(_slow_wait - real, 0.0)
	if phase == "menu" or pilots.is_empty():
		for f in models:
			f.tick(dt)
			f.draw_body(dt)
		grand.tick(dt, real)
		eye.tick(real)
		map.follow(camera)
		return
	_phase_t += dt
	match phase:
		"entra":
			if _phase_t > entry():
				phase = "luta"
				_phase_t = 0.0
				for team in 2:
					for id in sides[team].crew:
						if pilots[id] == leader(team):
							pilots[id].loose()
						else:
							_leave(pilots[id])
				map.board("")
				if not drill:
					hud.shout(tr("LUTA!"))
					map.cheer(0.8)
					sound.here("solta", 0.7)
					sound.say("voz_luta")
		"luta":
			# Resolver as duas guardas antes de qualquer golpe, independentemente
			# da ordem dos pilotos. Um toque já largado continua a pedir troca.
			for team in 2:
				leader(team).prepare_guard()
			if drill:
				_refill(dt)
			else:
				clock = maxf(clock - dt, 0.0)
			_run_sides(dt)
			powers.tick(dt)
			if clock <= 0.0 and phase == "luta":
				_time_over()
		"cena":
			cinema.tick(dt)
			powers.tick(dt)
		"ko":
			if _phase_t > 1.7:
				_after_ko()
		"ronda":
			if _phase_t > 2.4:
				next_round()
	if phase == "luta" and brain_of(1 - my_team) != null:
		brain_of(1 - my_team).think(dt)
	if phase == "luta" and brain_of(my_team) != null:
		brain_of(my_team).think(dt)
	for f in pilots:
		f.tick(dt)
	if phase != "luta":
		powers.clear_shots()
	flora.tick(dt)
	garden.tick(dt)
	forms.step(dt)
	props.tick(dt)
	ninja.tick(dt)
	reaper.tick(dt)
	arts.tick(dt)
	marks.tick(dt)
	lock.tick(dt)
	steel.tick(dt, real)
	grand.tick(dt, real)
	_part_them()
	if phase == "cena":
		_keep_in()
	for f in pilots:
		f.draw_body(dt)
	arts.carry(dt)
	# O rasto termina na posição do objeto nesta imagem, mesmo a 30 FPS.
	for f in pilots:
		f._trail.tick(dt)
	forms.carry(dt)
	for side in sides:
		# A faixa branca acumula os danos que esta equipa recebeu no combo do rival.
		if phase != "luta" or sides[1 - side.team].combo_t <= 0.0:
			side.shown = move_toward(side.shown, side.life, real * 90.0)
	me = leader(my_team)
	eye.tick(real)
	map.follow(camera)
	forms.tick(real)
	if OS.has_feature("mobile"):
		_pace(real, Engine.get_frames_per_second())

var _slow_for := 0.0
var _fast_for := 0.0

## No Android com GL Compatibility, reduzir a escala do ecrã pode encolher o ringue.
## Ajustar só partículas e reflexos, dando mais tempo à recuperação para evitar oscilações.
func _pace(dt: float, fps: float) -> void:
	if fps <= 0.0:
		return
	var ceiling := 120.0 if Video.is_s23_120_build() else 60.0
	var target := minf(Engine.max_fps, ceiling) if Engine.max_fps > 0 else ceiling
	if fx.quality > 0:
		_slow_for = maxf(_slow_for + (dt if fps < target * 0.86 else -dt), 0.0)
		if _slow_for >= 2.5:
			fx.quality = 0
			_slow_for = 0.0
	else:
		_fast_for = _fast_for + dt if fps >= target * 0.96 else 0.0
		if _fast_for >= 8.0:
			fx.quality = 1
			_fast_for = 0.0

func _run_sides(dt: float) -> void:
	for side in sides:
		side.swaps = minf(side.swaps + dt / Rules.SWAP_BACK, float(Rules.SWAPS))
		side.free_wait = maxf(side.free_wait - dt, 0.0)
		side.guard_wait = maxf(side.guard_wait - dt, 0.0)
		if side.guard_wait <= 0.0:
			side.guard = minf(side.guard + Rules.GUARD_BACK * dt, Rules.GUARD)
		side.lead_wait = maxf(side.lead_wait - dt, 0.0)
		for k in 3:
			side.wait[k] = maxf(side.wait[k] - dt, 0.0)
		if side.combo_t > 0.0:
			side.combo_t -= dt
			if side.combo_t <= 0.0:
				side.best = maxi(side.best, side.combo)
				side.combo = 0
				side.weary = 0.0
				side.combo_hurt = 0.0
		if side.awake_t > 0.0 and not drill:
			side.awake_t -= dt
			side.energy = minf(side.energy + 7.0 * dt, Rules.ENERGY)
			if side.awake_t <= 0.0:
				_sleep(side)

## Na sala de treino não falta nada: a energia, as trocas e os assistentes voltam num instante. A vida do boneco volta quando o
## combo acaba, e a tua quando ele deixa de te bater.
func _refill(dt: float) -> void:
	_crown = maxf(_crown - dt, 0.0)
	for side in sides:
		side.energy = minf(side.energy + 170.0 * dt, Rules.ENERGY)
		side.swaps = minf(side.swaps + 2.0 * dt, float(Rules.SWAPS))
		side.free_wait = maxf(side.free_wait - dt * 6.0, 0.0)
		side.bar = Rules.TEAM_COST
		side.lead_wait = maxf(side.lead_wait - dt * 6.0, 0.0)
		for k in 3:
			side.wait[k] = maxf(side.wait[k] - dt * 6.0, 0.0)
	_calm = _calm + dt if sides[my_team].combo_t <= 0.0 else 0.0
	if _calm > 1.0:
		_heal(sides[1 - my_team], dt)
	if leader(my_team).hurt_age > 1.6:
		_heal(sides[my_team], dt)

func _heal(side: Dictionary, dt: float) -> void:
	side.life = minf(side.life + Rules.LIFE * 1.6 * dt, Rules.LIFE)
	side.shown = maxf(side.shown, side.life)

## O que um golpe teu tirou, para os ecrãs da sala e para os números que saltam (em `at`; sem sítio, só conta).
func count(team: int, hurt: float, at: Vector3, big: bool) -> void:
	if not drill or team != my_team:
		return
	var own: Dictionary = sides[team]
	tally.golpes = own.combo
	tally.dano = own.combo_hurt
	tally.melhor = maxf(tally.melhor, tally.dano)
	tally.mais = maxi(tally.mais, tally.golpes)
	if at != Vector3.INF:
		hud.number(at, hurt, big)

## O que o boneco faz a partir de agora.
func teach(what: int) -> void:
	habit = wrapi(what, 0, Dummy.HABITS.size())
	save_choices()

## Trocar de robô a meio do treino, sem ir ao menu.
func train(skin: int) -> void:
	var where: int = picks.find(skin)
	if where > 0:
		picks[where] = picks[0]
	picks[0] = skin
	paused = false
	start(picks, level)

## Os dois líderes não se atravessam.
func _part_them() -> void:
	if phase != "luta":
		return
	var a = leader(0)
	var b = leader(1)
	if a.state in ["investida", "preso"] or b.state in ["investida", "preso"] or absf(a.position.y - b.position.y) > 1.5:
		return
	var d := Vector2(b.position.x - a.position.x, b.position.z - a.position.z)
	var far := d.length()
	const HALF_GAP := 0.475
	if far < HALF_GAP * 2.0:
		var way := d / far if far > 0.0001 else Vector2(0, 1)
		# Conservar a distância mesmo junto à barreira. O ponto médio tem de
		# deixar espaço para os dois corpos ao longo desta corda do ringue.
		var mid := Vector2(a.position.x, a.position.z) + d * 0.5
		var square: float = map.radius * map.radius
		var along := mid.dot(way)
		var across := (mid - way * along).limit_length(sqrt(square - HALF_GAP * HALF_GAP))
		var room := maxf(0.0, sqrt(maxf(0.0, square - across.length_squared())) - HALF_GAP)
		mid = across + way * clampf(along, -room, room)
		var offset := way * HALF_GAP
		a.position = Vector3(mid.x - offset.x, a.position.y, mid.y - offset.y)
		b.position = Vector3(mid.x + offset.x, b.position.y, mid.y + offset.y)

## Nas cenas das ultimates ninguém sai do ringue, por mais pequeno que seja o campo.
func _keep_in() -> void:
	for f in pilots:
		if f.state in ["preso", "ult"]:
			var flat := Vector2(f.position.x, f.position.z).limit_length(map.radius - 0.25)
			f.position = Vector3(flat.x, f.position.y, flat.y)

# ---- o que um golpe faz

## Um golpe de `att` (ou de uma coisa dele) chega a `vic`. Devolve: nada, acerta, defende, perfeita, quebra.
func strike(att, vic, h: Dictionary, from := Vector3.INF) -> String:
	if phase != "luta" or vic.safe > 0.0 or vic != leader(vic.team) or vic.state in ["fora", "entra", "sai", "preso", "ult", "esquiva", "levanta", "chao"]:
		return "nada"
	var own: Dictionary = sides[att.team]
	var his: Dictionary = sides[vic.team]
	var origin: Vector3 = att.position if from == Vector3.INF else from
	var way := Vector3(vic.position.x - origin.x, 0, vic.position.z - origin.z)
	way = way.normalized() if way.length() > 0.05 else att.ahead()
	if from == Vector3.INF and att.state == "ataque" and vic.state == "ataque" and own.combo == 0 and his.combo == 0 and h.tipo != "agarra" and not vic._struck \
			and vic.hit_at() - vic.clip_t < 0.16 * vic.rate and att.position.distance_to(vic.position) < 2.7 and lock.meet(att, vic):
		return "nada"                            # bateram um no outro ao mesmo tempo
	var big: bool = h.get("forte", false)
	var tone: Color = h.get("tom", att.shot)
	var at: Vector3 = vic.chest() - way * 0.35 + Vector3(randf_range(-0.15, 0.15), randf_range(-0.2, 0.3), 0)
	var kind: String = h.tipo
	if vic.state == "guarda" and vic.ahead().dot(way) < 0.2 and kind != "agarra":
		if vic.t < Rules.PERFECT and from == Vector3.INF and vic.skin != Rules.DUMMY:
			# Um efeito retardado ainda pode ser aparado, mas não traz de volta
			# um assistente que já saiu da arena.
			if att.state != "fora":
				att.vel = -way * 8.0
				att.enter("atingido")
				att.stun = 0.75
				att.play("leva_a", 1.0, 0.03)
			his.energy = minf(his.energy + 10.0, Rules.ENERGY)
			impact(at, -way, Color("fff2b8"), 1.1, 0.10)
			slow_motion(0.35, 0.22)
			eye.pop(-9.0)
			eye.tilt(-5.0)
			if forms.mod(vic) != null:
				forms.mod(vic).shield_burst(vic, att)
			elif vic.gardener() and vic.awake:
				garden.shield_burst(vic)
			elif vic.gardener():
				flora.petals(at, 14, -way * 4.0, 3.0)
			elif vic.ninja():
				ninja.slash(at, way.cross(Vector3.UP), Color("fff2b8"), 1.8, 0.22)
			look.ring(at, 0.3, 2.4, 0.06, Color("fff2b8"), 0.35)
			sound.at("perfeita", at, 1.0)
			sound.duck(6.0)
			grand.pages([{"t": 0.050, "fundo": Show.NIGHT, "risco": Color("fff2b8"), "quantos": 0.30, "perto": 0.18,
				"corpos": {vic: [Color("ffcf5a"), Color.WHITE], att: [Color("1c1430"), tone]}}], at)
			hud.flash_word(vic.team, tr("DEFESA PERFEITA"))
			return "perfeita"
		his.guard -= float(h.dano) * (1.05 if big else 0.62)
		his.guard_wait = 1.1
		his.life = maxf(his.life - float(h.dano) * 0.08, 1.0)
		vic.vel = way * (6.5 if big else 3.2)
		if his.guard <= 0.0:
			his.guard = Rules.GUARD * 0.65
			vic.break_guard(1.55)
			impact(at, way, Color("ff9a5a"), 1.8, 0.16)
			eye.tilt(6.0)
			look.ring(vic.position + Vector3(0, 0.1, 0), 0.4, 3.4, 0.08, Color("ff9a5a"), 0.5)
			fx.debris(at, [Color("fff2d8"), tone_of(vic.team)], 14, 6.0, 0.16, 0.9)
			sound.at("quebra", at, 1.0)
			sound.duck(8.0)
			hud.flash_word(att.team, tr("GUARDA QUEBRADA"))
			return "quebra"
		impact(at, way, Color("bfe4ff"), 0.6, 0.03)
		if vic.gardener():
			flora.bud_hit(vic, at, way)
			_prick(vic, att, own, h, way)
		elif forms.mod(vic) != null:
			_prick(vic, att, own, h, way)
			forms.mod(vic).shield_hit(vic, at, way)
			return "defende"
		if vic.ninja():
			# A lâmina desvia: faíscas para o lado.
			fx.sparks(at, Color("ffe2a0"), 12, 9.0, 0.07, 0.35, way.cross(Vector3.UP) * (1.0 if randf() < 0.5 else -1.0) + Vector3(0, 0.4, 0), 40.0, -9.0)
			sound.at("aco", at, 1.0)
		elif vic.blade():
			sound.at("aco", at, 1.1, 0.82)
		else:
			sound.at("defende", at, 1.0)
		return "defende"
	if phase != "luta":
		return "nada"
	if vic.state == "investida" and h.get("de_longe", false) and not big:
		impact(at, way, tone, 0.4, 0.0)            # quem investe passa por cima dos disparos
		return "nada"
	own.combo += 1
	var share := maxf(1.0 / float(h.get("vezes", 1)), 0.2)    # uma rajada cansa (e rende) como um golpe, não como um por bala
	marks.struck(att, vic, h, own.weary, own.weary + share)
	own.weary += share
	own.combo_t = Rules.COMBO_GAP + (0.6 if kind in ["lanca", "longe"] else 0.0)
	var hurt := float(h.dano) * float(att.kit.forca) * maxf(1.0 - 0.055 * maxf(own.weary - 3.0, 0.0), 0.34)
	if att.awake:
		hurt *= Rules.AWAKE_FORCE
	if own.brain != null:
		hurt *= float(Rules.BRAINS[own.brain.level].dano)
	if vic.state == "energia":
		hurt *= 1.15
	if vic.armor > 0.0:
		hurt *= 0.6
	own.combo_hurt += hurt
	own.energy = minf(own.energy + Rules.GAIN_HIT * share * float(h.get("ganha", 1.0)), Rules.ENERGY)
	his.energy = minf(his.energy + Rules.GAIN_HURT * share, Rules.ENERGY)
	own.bar = minf(own.bar + hurt * 0.10, Rules.TEAM_COST)
	his.bar = minf(his.bar + hurt * 0.06, Rules.TEAM_COST)
	var edge: bool = h.get("lamina", false) and att.blade()
	var halt := float(h.get("para", 0.05))
	if edge:
		halt = maxf(halt * 1.4, 0.13) if big else maxf(halt * 1.4, 0.06)
	impact(at, way, tone, (1.5 if big else 0.85) * float(h.get("brilho", 1.0)), halt, edge)
	if from == Vector3.INF and not h.get("de_longe", false):
		att.flow.thud(1.0 if big else 0.55)
	forms.push(att.team, big)
	if forms.mod(att) != null:
		forms.mod(att).landed(att, vic, h, at, way, big)
	if edge:
		steel.punch(att, vic, way, big, clampf(float(h.get("brilho", 1.0)), 0.6, 1.2))
		if big and from == Vector3.INF:
			grand.arc(att, way, clampf(float(h.get("brilho", 1.0)), 0.85, 1.15))
	if h.has("som"):
		sound.at(String(h.som) + ("_forte" if big else ""), at, 1.0, randf_range(0.94, 1.06))
		if att.gardener():
			flora.hit(at, way, big, att.awake)
	elif att.ninja() and h.get("lamina", false):
		sound.at("talho_forte" if big else "talho", at, 1.0, randf_range(0.96, 1.08))
	else:
		sound.at(("corta_forte" if big else "corta") if h.get("lamina", false) else ("soco_forte" if big else "soco"), at, 1.0)
	if big:
		sound.duck(5.0)
	sound.moan(vic, big)
	if vic.armor > 0.0:
		sound.at("placa", at)
		props.plate_hit(vic)
	if own.combo in [10, 25]:
		sound.say("voz_combo", 0.0, 5.0)
	if att == me or vic == me:
		_buzz(40 if big else 18, 0.7 if big else 0.35)
	count(att.team, hurt, at, big)
	hud.struck(att.team, own.combo, own.combo_hurt)
	map.cheer(0.5 if big else 0.2)
	if big:
		map.big_hit(tone_of(att.team), 0.55)
		if own.combo >= 7 and kind in ["lanca", "longe", "cai"] and _slow_wait <= 0.0:
			# O golpe que fecha uma sequência comprida: o tempo abranda um instante e a câmara chega-se.
			_slow_wait = 2.4
			_flourish(att, vic, h)
			slow_motion(0.28, 0.26)
			eye.film(att, vic, kind, 0.66)
	his.life = maxf(his.life - hurt, 1.0) if drill else his.life - hurt
	if his.life <= 0.0:
		his.life = 0.0
		_knock_out(vic, way, att if edge else null)
		return "acerta"
	if vic.armor > 0.0 and not big:
		look.aura_hit(vic.id, "couraca", at)
		return "acerta"
	var up: bool = not vic.grounded()
	if up and kind in ["leve", "medio"]:
		kind = "ar"
	if vic.juggled >= 9 and kind in ["ar", "lanca", "varre"]:
		kind = "cai"                                # no ar não se fica para sempre
	var enough: bool = own.weary > Rules.WEARY_MOST and kind != "agarra"
	if enough:
		kind = "longe"                              # nem num combo: este golpe já o livra
	var plant: bool = h.has("planta") or h.get("fim_planta", false)
	var push := way
	var seconds := 0.44
	match kind:
		"leve":
			push = way * 2.4
		"medio":
			push = way * 4.2
			seconds = 0.58
		"lanca":
			push = way * 1.6 + Vector3(0, 12.2, 0)
		"varre":
			push = way * 3.0 + Vector3(0, 6.4, 0)
		"cai":
			var slam: bool = vic.position.y > 0.6 if plant else up
			push = way * 2.5 + Vector3(0, -24.0 if slam else 5.0, 0)
		"longe":
			push = way * 17.5 + Vector3(0, 5.6, 0)
		"ar":
			# Só o contacto volta a dar impulso. As últimas pancadas sustentam cada vez menos.
			var lift := 3.4 if plant else lerpf(4.85, 3.5, smoothstep(2.0, 8.0, float(vic.juggled)))
			push = way * 1.8 + Vector3.UP * lift
		"agarra":
			push = way * 0.5
			seconds = 0.9
			kind = "medio"
	if h.has("puxa") and not enough and kind != "cai":
		# A lâmina apanhou-o por trás: vem de rastos até ficar a esta distância de quem bateu.
		var room := Vector2(vic.position.x - att.position.x, vic.position.z - att.position.z).length() - float(h.puxa)
		push = (att.position - vic.position) * Vector3(1, 0, 1)
		push = push.normalized() * clampf(room, 0.0, 6.0) * 6.2 + Vector3(0, 2.0 if up else 0.0, 0)
	# Quanto mais comprido vai o combo, menos cada golpe o segura.
	var hold := clampf(1.0 - 0.035 * (own.weary - 5.0), 0.72, 1.0)
	vic.take_hit(kind, push * float(h.get("empurra", 1.0)), float(h.get("atordoa", seconds)) * hold, plant)
	if enough:
		vic.safe = 0.9
	return "acerta"

## O escudo de quem se transformou farta-se: o do BROTO EM FLOR tem espinhos, os tambores do FAÍSCA CELESTE batem todos ao mesmo tempo.
## Ao terceiro golpe aparado de perto, quem bate vai para trás, magoado e aberto a um combo.
func _prick(vic, att, own: Dictionary, h: Dictionary, way: Vector3) -> void:
	if not vic.awake or vic.state != "guarda":
		return
	vic.pricks += maxf(1.0 / float(h.get("vezes", 1)), 0.2)
	if vic.pricks < Rules.PRICKS or att.position.distance_to(vic.position) > 3.6 or not att.state in ["ataque", "investida", "livre", "salto"]:
		return
	vic.pricks = 0.0
	own.life = maxf(own.life - Rules.PRICK, 1.0)
	att.vel = -way * 9.5
	att.enter("atingido")
	att.stun = 0.62
	att.play("leva_a", 1.0, 0.03)
	if forms.mod(vic) != null:
		forms.mod(vic).shield_burst(vic, att)
	else:
		garden.shield_burst(vic)
	impact(att.chest(), -way, Color("ff9cc8") if vic.gardener() else vic.shot, 1.2, 0.09)
	eye.pop(-6.0)

## Um golpe de planta que chega: pode bater várias vezes seguidas, e o laço atira para o lado.
func sown(att, vic, h: Dictionary) -> String:
	var from := Vector3.INF
	if h.get("lado", false):
		var way := Vector3(vic.position.x - att.position.x, 0, vic.position.z - att.position.z).normalized()
		from = vic.position - way.cross(Vector3.UP) * (1.6 if att.lean.x <= 0.0 else -1.6) - way * 0.4
	var got := strike(att, vic, h, from)
	if got in ["acerta", "defende"]:
		for n in range(1, int(h.get("vezes", 1))):
			flora.later(float(h.get("cada", 0.055)) * n, func() -> void:
				if vic == leader(vic.team) and att == leader(att.team):
					strike(att, vic, h, from))
	if got == "acerta" and h.has("fim"):
		var last: Dictionary = {"de_longe": true, "tom": att.shot, "fim_planta": true}
		last.merge(h.fim, true)
		flora.later(float(last.espera), func() -> void:
			var still: bool = vic == leader(vic.team) and att == leader(att.team) and vic.state in ["atingido", "voa"]
			if last.has("planta"):
				flora.cast(att, last.planta, vic.position, (vic.position - att.position).normalized())
			if still:
				sown(att, vic, last))
	return got

## O que se vê e se sente num impacto: faíscas, uma estrela, a onda, a câmara a abanar e o mundo parado um instante.
func impact(at: Vector3, way: Vector3, tone: Color, size: float, stop: float, edge := false) -> void:
	_stop = maxf(_stop, stop)
	grand.contact(at, way, tone, size, edge)
	if edge:
		# Uma lâmina: o branco é o do rival e as faíscas são as lascas (fight_steel.gd); aqui só a câmara.
		fx.glow(at, tone, 1.1 * size, 0.14, 1.4)
		eye.blow(way, size, size > 1.2)
		return
	# A cor do ataque continua visível depois do núcleo branco ter desaparecido.
	fx.star(at, tone.lightened(0.38), 1.18 * size, 0.10)
	fx.glow(at, tone, 1.04 * size, 0.16, 1.4)
	var count := int((6.0 if quality_level < 2 else 9.0) * size)
	fx.sparks(at, tone.lightened(0.18), count, 8.0, 0.08, 0.32, way + Vector3(0, 0.25, 0), 54.0, -9.0)
	if size > 1.0 and quality_level >= 2 and fx.quality > 0:
		fx.embers(at, tone, 6, 4.0, 0.13, 0.42, way + Vector3.UP, 68.0)
	eye.blow(way, size, size > 1.2)

## O remate de um combo comprido: cada um tem o seu.
func _flourish(att, vic, h: Dictionary) -> void:
	if h.has("arte"):
		return                                       # o golpe já traz o seu
	var tones: Array = Steel.ramp(att.skin, att.shot)
	var ground: Vector3 = vic.position * Vector3(1, 0, 1)
	match int(att.base):
		7:
			grand.bolt(ground, tones, 1.6)
			sound.at("trovao", ground, 0.9, 1.1)
		0:
			grand.black_star(vic.chest(), 1.9, att.shot, 0.18)
		_:
			grand.rocks(ground, Powers._around(6, att.yaw), 2.5, tones, {"vida": 1.2, "tamanho": 0.72, "pedra": map.rubble(), "corre": 0.05})
			sound.at("tabuas" if props.wood() else "pedras", ground, 0.9)

func shake(much: float) -> void:
	eye.shake(much)

func quake(at: Vector3, force: float) -> void:
	eye.quake(at, force)

## O mundo está parado num impacto?
func frozen() -> bool:
	return _stop > 0.0

func slow_motion(share: float, seconds: float) -> void:
	_drag = share
	_drag_left = seconds

func _buzz(ms: int, force: float) -> void:
	if OS.has_feature("android"):
		Input.vibrate_handheld(ms, force)

# ---- o que os lutadores pedem

func spend(team: int, much: float) -> bool:
	if sides[team].energy < much:
		if team == my_team:
			hud.poor()
		return false
	sides[team].energy -= much
	return true

func start_power(f, what: String) -> bool:
	if phase != "luta" or not spend(f.team, float(Rules.POWERS[what].custo)):
		return false
	f.begin_power(what)
	hud.named(f.team, what)
	sound.at("abilidade", f.chest(), 1.0)
	look.ring(f.position + Vector3(0, 0.1, 0), 0.3, 1.6, 0.07, Rules.tone(what), 0.35)
	return true

func start_ult(f) -> bool:
	if phase != "luta" or f != leader(f.team):
		return false
	var side: Dictionary = sides[f.team]
	if side.bar >= Rules.TEAM_COST and side.energy >= Rules.ULT_COST * 0.5 and (not drill or _crown > 0.0):
		_crown = 0.0
		side.bar = 0.0
		side.energy -= Rules.ULT_COST * 0.5
		cinema.team_ult(f)
		return true
	if not spend(f.team, Rules.ULT_COST):
		return false
	cinema.ult(f)
	return true

## A ultimate dos três: na sala de treino tem o seu próprio botão.
func crown() -> void:
	_crown = 0.3
	leader(my_team).press("ult")

func charge_starts(f) -> void:
	if f.gardener():
		f._garden = flora.grow("canteiro", f.position, randf() * TAU, 0.75, 0.05, 0.35, 1.0, f.awake)
		f._garden.stay = true
		sound.at("flor_abre", f.position, 1.0, 0.85)
	if f.ninja():
		ninja.seals(f, true)
	sound.at("carrega", f.chest(), 1.0, 0.95)
	look.mark(f.position, 3.0, look.Light.Mark.SEAL, f.shot, 0.7)

func charge(f, dt: float) -> void:
	var side: Dictionary = sides[f.team]
	side.energy = minf(side.energy + Rules.CHARGE * smoothstep(0.0, 0.5, f.t) * dt, Rules.ENERGY)
	if fmod(time, 0.06) < dt:
		var a := randf() * TAU
		var r := randf_range(0.5, 1.3)
		var at: Vector3 = f.position + Vector3(cos(a) * r, randf_range(0.0, 0.4), sin(a) * r)
		fx.emit("glow", at, Vector3(-cos(a) * 0.6, randf_range(3.0, 6.0), -sin(a) * 0.6), f.shot.lightened(0.2), 0.30, 0.05, 0.45)
		look.bolts.stroke([at, at + Vector3(0, randf_range(1.0, 1.9), 0)], 0.028, f.shot, 0.16)
	if f.t > 0.9 and fmod(f.t, 1.05) < dt:
		sound.at("carrega", f.chest(), 0.9, minf(1.0 + 0.07 * f.t, 1.35))      # quanto mais carrega, mais agudo
	if fmod(time, 0.28) < dt:
		look.ring(f.position + Vector3(0, 0.08, 0), 0.4, 1.9, 0.06, f.shot, 0.4)
		fx.debris(f.position + Vector3(0, 0.05, 0), [Color("d8d2c4")], 2, 2.6, 0.08, 0.6)
		shake(0.03)

func charge_ends(_f) -> void:
	pass

func jumped(f, twice: bool) -> void:
	sound.at("salto", f.position, 1.0, 1.2 if twice else 1.0)
	if forms.mod(f) != null:
		forms.mod(f).jumped(f)
	if twice:
		look.ring(f.position, 0.2, 1.3, 0.08, f.shot, 0.3)
		if f.ninja():
			ninja.shade(f, 0.22, 0.8)
	else:
		fx.smoke(f.position + Vector3(0, 0.1, 0), Color("e6dfd2"), 4, 0.6, 0.45, 0.4, 0.2)

func landed(f, fall: float) -> void:
	if fall > 7.0:
		fx.smoke(f.position + Vector3(0, 0.1, 0), Color("e6dfd2"), int(minf(fall * 0.5, 12.0)), 0.8, 0.6, 0.7, 0.3)
		sound.at("cai", f.position, clampf(fall / 16.0, 0.4, 1.2), clampf(1.0 / f.big, 0.8, 1.25))
	elif fall > 1.0:
		sound.step(f)
	if fall > 15.0:
		look.mark(f.position, 4.6, look.Light.Mark.SHOCK, Color("fff0d8"), 0.5)
		look.mark(f.position, 3.2, look.Light.Mark.BURN, Color("d8b890"), 1.6)
		fx.debris(f.position + Vector3(0, 0.1, 0), [Color("d8d2c4"), Color("a39a8a")], 12, 7.0, 0.17, 1.0)
		shake(0.5)

func stepped(f) -> void:
	sound.step(f)
	if f.vel.length() > 7.0:
		fx.smoke(f.position + Vector3(0, 0.05, 0), Color("e6dfd2"), 1, 0.45, 0.35, 0.2, 0.2)

## Arranca a correr: o pó fica no sítio de onde saiu.
func started(f) -> void:
	fx.smoke(f.position + Vector3(0, 0.08, 0) - f.vel.normalized() * 0.25, Color("e6dfd2"), 5, 0.7, 0.5, 0.45, 0.25)
	sound.at("salto", f.position, 0.55, 0.85)

## Trava a fundo: os pés à frente a levantar pó.
func braked(f) -> void:
	fx.smoke(f.position + Vector3(0, 0.08, 0) + f.vel.normalized() * 0.45, Color("e6dfd2"), 7, 0.8, 0.6, 0.5, 0.25)
	sound.at("investida", f.position, 0.35, 0.7)

## A investida vai rente ao chão e deixa um risco de pó.
func skimmed(f) -> void:
	fx.smoke(f.position + Vector3(0, 0.06, 0), Color("e6dfd2"), 2, 0.55, 0.45, 0.3, 0.2)

func swung(f, h: Dictionary) -> void:
	if h.has("planta"):
		sound.at("gira", f.chest(), 0.8, 1.3)
		return
	if f.ninja():
		sound.at("lamina" if h.get("lamina", false) else "gira", f.chest(), 1.0, 1.2)
		return
	sound.at("lamina" if h.get("lamina", false) else ("gira_forte" if h.get("forte", false) else "gira"), f.chest(), 1.0, f.pace())
	if randf() < 0.45:
		sound.at("servo", f.chest(), 0.9, 1.1 * f.pace())

## O impulso fica nos pés. Um anel vertical atravessava a câmara ao arrancar.
func _dash_start(f) -> void:
	look.ring(f.position + Vector3.UP * 0.08, 0.22, 0.88, 0.046, f.shot, 0.19)
	fx.sparks(f.position + Vector3.UP * 0.24, f.shot, 6, 4.5, 0.06, 0.18, -f.ahead() + Vector3.UP * 0.24, 35.0, -6.0)

func dashed(f) -> void:
	if f.gardener():
		flora.ride(f, true, -f.ahead() if f._away else f.ahead())
		return
	if f.ninja():
		ninja.shade(f, 0.30, 0.9)
		sound.at("some", f.chest(), 1.0, 0.95)
		if f._away:
			fx.smoke(f.position + Vector3(0, 0.3, 0), Ninja.PUFF, 12, 1.0, 0.7, 0.6, 0.3)
			sound.at("fumo", f.position, 0.8, 1.1)
		elif f._side == 0.0:
			_dash_start(f)
		return
	sound.at("investida", f.chest(), 1.0, clampf(1.0 / f.big, 0.8, 1.2))
	_dash_start(f)
	fx.smoke(f.position + Vector3(0, 0.15, 0), Color("e6dfd2"), 7, 0.8, 0.5, 0.5, 0.2)

func chased(f) -> void:
	if f.gardener():
		# Uma raiz em mola leva-o para cima atrás do rival.
		flora.grow("mola", f.position * Vector3(1, 0, 1), f.yaw, 0.12, 0.30, 0.30, 0.95, f.awake)
		flora.dirt(f.position * Vector3(1, 0, 1), 1.0, f.awake)
	if f.ninja():
		ninja.shade(f, 0.28, 0.9)
	sound.at("salto", f.position, 1.2, 1.25)
	sound.at("investida", f.chest(), 0.7, 1.2)
	look.ring(f.position + Vector3(0, 0.1, 0), 0.3, 2.0, 0.08, f.shot, 0.35)

## As duas investidas uma contra a outra: ninguém ganha, saltam os dois para trás.
func clash(a, b) -> void:
	var at: Vector3 = (a.chest() + b.chest()) * 0.5
	var way: Vector3 = (b.position - a.position)
	way.y = 0.0
	way = way.normalized() if way.length() > 0.05 else Vector3.FORWARD
	impact(at, way, Color("fff2b8"), 2.0, 0.18)
	look.mark(Vector3(at.x, 0, at.z), 7.0, look.Light.Mark.SHOCK, Color("fff2b8"), 0.6)
	look.tower(Vector3(at.x, 0, at.z), 0.5, 3.6, 1.8, Color("fff2b8"), 0.4)
	sound.at("embate", at, 1.0)
	sound.duck(9.0)
	for pair in [[a, -1.0], [b, 1.0]]:
		pair[0].enter("esquiva")
		pair[0].play("esquiva", 1.0, 0.04)
		pair[0].vel = way * pair[1] * 12.0

func shoot(f) -> void:
	powers.bolt(f)
	if f.gardener():
		sound.at("folha", f.mouth(), 0.8, randf_range(1.2, 1.4))
	elif f.blade():
		if not f.ninja():                           # o corte que voa
			sound.at("lamina", f.mouth(), 1.5, 0.9)
			sound.at("gira_forte", f.mouth(), 0.9, 1.25)
	else:
		sound.at("tiro_" + String(f.kit.a), f.mouth(), 1.0, randf_range(0.96, 1.05))

## Contra a borda do ringue: uma barreira de luz devolve quem lá bate com força.
func at_edge(f, out: Vector3, speed: float) -> void:
	if f.state == "voa" and speed > 9.0 and phase == "luta":
		var at: Vector3 = f.chest() + out * 0.4
		f.vel = -out * 6.5 + Vector3(0, 6.2, 0)
		f.spin = 3.0
		impact(at, -out, Color("9fe8ff"), 1.4, 0.09)
		map.ring_hit(at, 1.0)
		sound.at("barreira", at, 1.0)
		sound.duck(4.0)
		var side: Dictionary = sides[f.team]
		side.life = maxf(side.life - 14.0, 1.0)
		sides[1 - f.team].combo_t = maxf(sides[1 - f.team].combo_t, 0.9)
	elif speed > 5.0:
		map.ring_hit(f.chest() + out * 0.4, 0.35)

# ---- fugir a meio de um combo

## A troca. Fica um boneco de sucata no sítio, e o robô aparece atrás de quem o estava a bater.
func swap(f) -> bool:
	var side: Dictionary = sides[f.team]
	if phase != "luta" or side.swaps < 1.0 or f != leader(f.team):
		return false
	side.swaps -= 1.0
	arts.slipped(f)
	marks.drop(f)
	var enemy = f.foe()
	var was: Vector3 = f.position
	if f.gardener():
		flora.log_at(f)
	elif f.ninja():
		ninja.dummy(f)
	else:
		powers.decoy(f)
	var behind: Vector3 = enemy.position - enemy.ahead() * 2.0
	behind.y = maxf(enemy.position.y, 0.0) if enemy.position.y > 0.8 else 0.0
	f.position = map.near(behind) + Vector3(0, behind.y, 0)
	f.vel = Vector3.ZERO
	f.safe = 0.40
	f.juggled = 0
	f.spin = 0.0
	f._tilt = 0.0
	f.loose()
	f.face(enemy.position)
	look.blink(was, f.position, f.shot)
	if enemy.state in ["ataque", "investida", "disparo", "abilidade"]:
		enemy.lose_sight(Rules.LOST)
	f.clear_trails()
	eye.pop(8.0)
	eye.whip((f.position - was).normalized())
	eye.tilt(5.0 if randf() < 0.5 else -5.0)
	sound.at("troca", f.chest(), 1.0)
	if sides[enemy.team].combo >= 4:
		sound.say("voz_troca", 0.0, 9.0)
	sides[enemy.team].combo_t = 0.01
	hud.flash_word(f.team, tr("TROCA!"))
	return true

## A libertação: paga-se com energia e o rival é atirado para longe. De guarda posta, ele aguenta-se: quem a adivinha castiga-a.
func break_free(f) -> bool:
	var side: Dictionary = sides[f.team]
	if phase != "luta" or side.free_wait > 0.0 or f != leader(f.team) or not f.trapped() or not spend(f.team, Rules.FREE_COST):
		return false
	side.free_wait = Rules.FREE_WAIT
	arts.slipped(f)
	marks.drop(f)
	f.burst_out()
	var enemy = f.foe()
	var out: Vector3 = (enemy.position - f.position) * Vector3(1, 0, 1)
	var near: bool = out.length() < 6.0 and absf(enemy.position.y - f.position.y) < 4.0
	out = out.normalized() if out.length() > 0.1 else -f.ahead()
	if near and enemy.state == "guarda":
		enemy.vel = out * 7.0
	elif near and enemy.safe <= 0.0 and not enemy.state in ["fora", "entra", "sai", "preso", "ult"]:
		enemy.take_hit("longe", out * 13.0 + Vector3(0, 5.0, 0), 0.5)
		enemy.juggled = 0
		enemy.hurt_age = 1.5                         # isto não é um combo: não tem de que fugir
	sides[enemy.team].combo_t = minf(sides[enemy.team].combo_t, 0.01)
	var at: Vector3 = f.chest()
	var ground: Vector3 = f.position * Vector3(1, 0, 1)
	var tones: Array = Steel.ramp(f.skin, f.shot)
	impact(at, out, f.shot.lightened(0.3), 2.0, 0.12)
	look.ring(at, 0.4, 5.6, 0.10, f.shot, 0.42)
	look.ring(ground + Vector3(0, 0.1, 0), 0.5, 6.4, 0.09, Color("fff6dc"), 0.5)
	look.mark(ground, 6.4, look.Light.Mark.SHOCK, f.shot.lightened(0.4), 0.55)
	grand.column(ground, 1.15, 5.6, tones, 0.5)
	grand.star(at, 2.4, Color.WHITE, f.shot, 0.20)
	if f.gardener():
		flora.petals(at, 22, Vector3(0, 2.0, 0), 6.0, f.awake)
	elif f.ninja():
		grand.bolt(ground, tones, 1.5)
	elif f.position.y < 1.0:
		grand.rocks(ground, Powers._around(8, f.yaw), 2.4, tones, {"vida": 1.0, "tamanho": 0.60, "pedra": map.rubble(), "corre": 0.04})
	slow_motion(0.40, 0.20)
	eye.slam(0.55)
	eye.pop(9.0)
	sound.at("solta", at, 1.1)
	sound.at("embate", at, 0.8, 1.15)
	sound.duck(8.0)
	hud.flash(f.shot.lightened(0.6), 0.35)
	hud.flash_word(f.team, tr("LIVRE!"))
	_buzz(45, 0.7)
	return true

## O resgate: um assistente salta para o meio, afasta quem batia e fica ele a lutar. Gasta os dois assistentes.
func rescue(team: int, slot: int) -> bool:
	var side: Dictionary = sides[team]
	var old = leader(team)
	if phase != "luta" or slot == side.lead or side.wait[slot] > 0.0 or not old.trapped():
		return false
	var f = pilots[side.crew[slot]]
	if f.state != "fora":
		return false
	arts.slipped(old)
	marks.drop(old)
	var enemy = old.foe()
	var way: Vector3 = (old.position - enemy.position) * Vector3(1, 0, 1)
	way = way.normalized() if way.length() > 0.1 else (enemy.ahead() as Vector3)
	var high: float = maxf(enemy.position.y, 0.0)
	side.lead = slot
	side.lead_wait = Rules.LEAD_WAIT
	for k in 3:
		side.wait[k] = maxf(side.wait[k], Rules.RESCUE_WAIT)
		side.wait_total[k] = Rules.RESCUE_WAIT
	if side.awake_t > 0.0:
		_sleep(side)
	f.place(map.near(enemy.position + way.rotated(Vector3.UP, 1.15) * 2.0), enemy.position)
	f.position.y = high
	f.safe = 0.60
	look.blink(old.position, f.position, f.shot)
	_leave(old)
	me = leader(my_team)
	sides[enemy.team].combo_t = minf(sides[enemy.team].combo_t, 0.01)
	if enemy.state in ["ataque", "investida", "disparo", "abilidade", "livre", "salto"]:
		enemy.lose_sight(0.40)
	f.start_attack("choque", 0)
	look.tower(f.position, 0.4, 2.2, 2.8, f.shot, 0.4)
	eye.pop(8.0)
	eye.tilt(-6.0)
	sound.at("lider", f.chest(), 1.0)
	sound.at("suporte", f.chest(), 1.0)
	hud.new_leader(team)
	hud.flash_word(team, tr("RESGATE!"))
	return true

## Endireitou-se no ar: o combo acabou.
func recovered(f) -> void:
	var his: Dictionary = sides[1 - f.team]
	his.combo_t = minf(his.combo_t, 0.01)
	look.ring(f.chest(), 0.3, 1.8, 0.07, f.shot, 0.3)
	sound.at("salto", f.position, 1.0, 1.25)

# ---- os suportes e a mudança de líder

## Um suporte entra, faz o que sabe e sai. Devolve se veio.
func call_support(team: int, slot: int) -> bool:
	var side: Dictionary = sides[team]
	if phase != "luta" or slot == side.lead or side.wait[slot] > 0.0:
		return false
	var f = pilots[side.crew[slot]]
	var boss = leader(team)
	if boss.trapped():
		return rescue(team, slot)
	if f.state != "fora" or boss.state in ["preso", "ult"]:
		return false
	side.wait[slot] = Rules.SUPPORT_WAIT
	side.wait_total[slot] = Rules.SUPPORT_WAIT
	side.bar = minf(side.bar + 6.0, Rules.TEAM_COST)
	var enemy = boss.foe()
	var what: String = f.kit.apoio
	var way: Vector3 = (enemy.position - boss.position)
	way.y = 0.0
	way = way.normalized() if way.length() > 0.1 else boss.ahead()
	var across := way.cross(Vector3.UP) * (1.6 if slot == 1 else -1.6)
	if side.combo_t > 0.0 and enemy.trapped():
		# A meio de um combo: entra do outro lado dele e continua-o à sua maneira, com a marca dele.
		f.place(map.near(enemy.position + way * 1.9 + across * 0.35), enemy.position)
		f.position.y = maxf(enemy.position.y, 0.0)
		side.combo_t = maxf(side.combo_t, 0.9)
		f.begin_link()
		look.blink(boss.position, f.position, f.shot)
		eye.whip(across.normalized() * 0.5)
		sound.at("suporte", f.chest(), 1.0)
		hud.helped(team, slot)
		return true
	# Quem bate ao perto aparece ao pé do rival; quem ajuda de longe, ao lado do líder.
	var at: Vector3 = boss.position + across + way * 0.4
	if float(Rules.POWERS[what].longe) < 12.5:
		at = enemy.position - way * 3.0 + across * 0.6
	at.y = 0.0
	f.place(map.near(at), enemy.position)
	f.begin_power(what, true)
	look.blink(boss.position + across * 2.0, f.position, f.shot)
	sound.at("suporte", f.chest(), 0.9)
	hud.helped(team, slot)
	return true

func support_done(f) -> void:
	_leave(f)

func _leave(f) -> void:
	if f.ninja():
		ninja.shade(f, 0.32, 1.0)
		fx.smoke(f.position + Vector3(0, 0.8, 0), Ninja.PUFF, 9, 1.0, 0.5, 0.6, 0.3)
	look.tower(f.position, 0.9, 0.2, 2.3, f.shot, 0.3)
	fx.sparks(f.chest(), f.shot, 8, 5.0, 0.07, 0.35)
	f.enter("fora")
	f.visible = false
	f.power = ""
	f.forget()

## O suporte passa a líder. A meio de um combo que está a entrar, chega já a bater.
func change_leader(team: int, slot: int) -> bool:
	var side: Dictionary = sides[team]
	if phase != "luta" or slot == side.lead or side.lead_wait > 0.0:
		return false
	var old = leader(team)
	var f = pilots[side.crew[slot]]
	if f.state != "fora" or old.state in ["preso", "ult", "quebrada", "voa", "chao", "levanta", "atingido"]:
		return false
	var hitting: bool = old.state == "ataque" and old.connected
	marks.drop(old)
	side.lead_wait = Rules.LEAD_WAIT
	var enemy = old.foe()
	var at: Vector3 = old.position
	var look_at: Vector3 = enemy.position
	side.lead = slot
	if hitting:
		var way: Vector3 = enemy.position - old.position
		at = map.near(enemy.position + Vector3(way.x, 0, way.z).normalized().rotated(Vector3.UP, 0.9) * 2.2)
		at.y = enemy.position.y
	f.place(at, look_at)
	f.position.y = at.y
	if side.awake_t > 0.0:
		_sleep(side)
	_leave(old)
	me = leader(my_team)
	look.blink(old.position, f.position, f.shot)
	look.tower(f.position, 0.3, 1.6, 2.6, f.shot, 0.4)
	sound.at("lider", f.chest(), 1.0)
	hud.new_leader(team)
	map.board("")
	f.safe = 0.25
	if hitting:
		side.combo_t = maxf(side.combo_t, 0.8)
		f.start_attack("ar" if at.y > 0.5 else "base", 0)
	return true

# ---- o despertar

func can_awake(team: int) -> bool:
	var side: Dictionary = sides[team]
	if drill:
		return phase == "luta" and team == my_team and leader(team).state in ["livre", "salto", "guarda", "energia"]
	return phase == "luta" and side.awake_t <= 0.0 and not side.awoke and side.life > 0.0 and side.life <= Rules.LIFE * Rules.AWAKE_AT and leader(team).state in ["livre", "salto", "guarda", "energia"]

func awaken(team: int) -> bool:
	if not can_awake(team):
		return false
	if drill and sides[team].awake_t > 0.0:
		_sleep(sides[team])                          # na sala, o mesmo botão desfaz
		return true
	sides[team].awoke = true
	cinema.awaken(leader(team))
	return true

## Chamado a meio da cena: já transformado.
func awoken(f) -> void:
	var side: Dictionary = sides[f.team]
	side.awake_t = Rules.AWAKE_TIME
	side.energy = Rules.ENERGY
	f.awake = true
	f.dress(int(f.kit.desperta))
	forms.begin(f)

func _sleep(side: Dictionary) -> void:
	side.awake_t = 0.0
	for id in side.crew:
		var f = pilots[id]
		if f.awake:
			# A meio de uma defesa, o escudo-flor dá lugar ao botão.
			var shut: bool = f.gardener() and f.state == "guarda"
			if shut:
				flora.bud(f, false)
			if forms.mod(f) != null:
				forms.mod(f).shield(f, false)
				forms.mod(f).finish(f)
			f.awake = false
			f.dress(f.base)
			if shut:
				flora.bud(f, true)
			forms.finish(f)
			look.tower(f.position, 0.3, 1.4, 2.2, f.shot, 0.35)

# ---- o fim das rondas

func _knock_out(vic, way: Vector3, blade = null) -> void:
	phase = "ko"
	_phase_t = 0.0
	sound.quiet()
	sound.duck(22.0)
	_winner = 1 - vic.team
	marks.clear()
	lock.clear()
	sides[_winner].wins += 1
	sides[_winner].best = maxi(sides[_winner].best, sides[_winner].combo)
	vic.alive = false
	vic.take_hit("longe", way * 9.0 + Vector3(0, 6.0, 0), 1.0)
	shake(0.9)
	impact(vic.chest(), way, Color("fff0d0"), 2.6, 0.25, blade != null)
	grand.blow(blade if blade != null else leader(_winner), vic, vic.chest(), tone_of(_winner))
	eye.slam(1.0)
	if blade != null:
		steel.pop(vic, way, blade)
	else:
		slow_motion(0.22, 1.5)
		_stop = 0.25
		look.explosion(vic.position, 3.0, tone_of(vic.team), true)
		sound.here("ko", 1.0)
	hud.shout(tr("K.O."), 1.6)
	map.cheer(1.0)
	map.big_hit(tone_of(_winner), 1.0)
	map.board("K.O.", tone_of(_winner), 2.6)
	wreck.setup(vic.robot)
	add_child(wreck)
	if blade == null:
		look.later(0.12, burst_robot.bind(vic, way))  # em tempo do combate, que aqui corre devagar

## O corpo de quem perdeu desfaz-se em peças.
func burst_robot(vic, way: Vector3) -> void:
	if is_instance_valid(vic) and phase == "ko" and is_instance_valid(wreck) and wreck.get_parent() != null:
		vic.clear_trails()
		vic.broken = true
		wreck.break_apart(vic.position - way * 2.0, 0.0)

func _time_over() -> void:
	var gap: float = sides[0].life - sides[1].life
	_winner = 0 if gap >= 0.0 else 1
	sides[_winner].wins += 1
	phase = "ko"
	_phase_t = 0.6
	hud.shout(tr("TEMPO!"), 1.4)
	sound.here("ko", 0.6)
	sound.say("voz_tempo")

func _after_ko() -> void:
	hud.release_inputs()
	powers.clear()
	flora.clear()
	garden.clear()
	forms.clear()
	ninja.clear()
	reaper.clear()
	arts.clear()
	marks.clear()
	lock.clear()
	steel.clear()
	grand.clear()
	props.clear()
	var f = leader(_winner)
	f.forget()
	f.vel = Vector3.ZERO
	f.enter("vence")
	f.play(["festejar", "heroi", "provocar"][randi() % 3] if not f.ninja() else ["nin_embainha", "nin_vence"][randi() % 2], 1.0, 0.2)
	if f.ninja():
		sound.at("embainha", f.chest(), 0.9, 0.85)
	map.salute(tone_of(_winner))
	var whole: bool = sides[_winner].life >= Rules.LIFE - 0.5
	if whole:
		sound.say("voz_perfeita", 0.35)
	if sides[_winner].wins >= Rules.TO_WIN:
		phase = "fim"
		_phase_t = 0.0
		for slot in 3:
			var g = pilots[sides[_winner].crew[slot]]
			if g != f:
				g.place(map.near(f.position + Vector3(-1.9 if slot % 2 == 0 else 1.9, 0, 0.8).rotated(Vector3.UP, f.yaw)), f.position + f.ahead() * 9.0)
				g.enter("vence")
				g.play(["heroi", "festejar", "cruza"][randi() % 3], 1.0, 0.2)
		sound.here("vitoria" if _winner == my_team else "derrota", 1.0)
		sound.say("voz_vence" if _winner == my_team else "voz_perde", 2.8 if whole else 0.8)
		map.confetti(tone_of(_winner))
		map.board(called(f.skin), tone_of(_winner), 60.0)
		hud.show_result(_winner == my_team)
	else:
		phase = "ronda"
		_phase_t = 0.0

## A cara de quem leva, nas cenas.
func mood(f, which: int) -> void:
	Robots.set_mood(f.robot, which)

## A alavanca (x = direita, y = para cima no ecrã) em direção no mundo, conforme a câmara está.
func stick_world(stick: Vector2) -> Vector3:
	var ahead: Vector3 = eye.front if phase == "luta" and eye.front != Vector3.ZERO else -camera.global_basis.z
	ahead.y = 0.0
	ahead = ahead.normalized()
	var side := ahead.cross(Vector3.UP)
	return ahead * stick.y + side * stick.x

# ---- os teus comandos

func netted() -> bool:
	return net != null and net.live

## Um comando teu: entra já; a dois, segue para os dois telemóveis e entra no mesmo passo nos dois.
func order(what: String) -> void:
	if netted():
		net.press(what)
	else:
		obey(my_team, what)

func obey(team: int, what: String) -> void:
	if what == "desperta":
		awaken(team)
	elif what.begins_with("apoio"):
		call_support(team, int(what.right(1)))
	elif what.begins_with("lider"):
		change_leader(team, int(what.right(1)))
	elif what.begins_with("resgate"):
		rescue(team, int(what.right(1)))
	else:
		leader(team).press(what)

# ---- pausa e saída

func pause(on: bool) -> void:
	if phase in ["menu", "fim"]:
		return
	if on:
		hud.release_inputs()
	paused = on and not netted()             # a dois não se pára: o outro continua a jogar
	if paused:
		grand.rest()
	hud.show_pause(on)

func quit_match() -> void:
	paused = false
	if get_parent() != get_tree().root or not ResourceLoader.exists("res://scenes/main.tscn"):
		open_menu()
		return
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(int(ProjectSettings.get_setting("display/window/handheld/orientation", DisplayServer.SCREEN_PORTRAIT)))
	get_tree().change_scene_to_file("res://scenes/main.tscn")
