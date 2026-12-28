extends Node3D
## A transformação de um robô no hangar, peça a peça. O corpo de sempre e o da forma estão os dois no prato, na mesma pose, e uma
## onda troca um pelo outro, dos pés à cabeça; depois nascem, um a um, os adereços que só a forma tem, e o sítio à volta muda com ele.
## No clarão final o próprio hangar dá lugar ao mundo da forma (metamorfose_mundo.gd). Ao contrário é o mesmo, mais depressa. Os efeitos são os da LUTA (as plantas, as pétalas, os raios, as nuvens): esta classe faz de
## partida para eles, e por isso tem os campos que eles pedem. Quem manda é o hangar (scripts/ui/game_hud.gd).

const Robots = preload("res://scripts/presentation/robots.gd")
const Motion = preload("res://scripts/presentation/robot_motion.gd")
const Floater = preload("res://scripts/presentation/floater.gd")
const Fx = preload("res://scripts/presentation/fx.gd")
const Look = preload("res://scripts/fps/tactic_fx.gd")
const Rules = preload("res://scripts/fight/fight_rules.gd")
const Flow = preload("res://scripts/fight/fight_flow.gd")
const Show = preload("res://scripts/fight/fight_show.gd")
const Flora = preload("res://scripts/fight/fight_flora.gd")
const Garden = preload("res://scripts/fight/fight_garden.gd")
const World = preload("res://scripts/fight/fight_world.gd")
const Forms = preload("res://scripts/fight/fight_forms.gd")
const Stage = preload("res://scripts/presentation/metamorfose_mundo.gd")
const Pecas = preload("res://scripts/presentation/pecas.gd")

## `faixas`: quando troca cada faixa do corpo (pés, canelas, coxas, bacia, tronco, ombros, braços, cabeça); `adornos`: quando nasce o
## primeiro adereço e quanto espera cada um pelo anterior (a ordem está em Robots.AWAKE); `auge`: quando tudo se abre; `fim`: quando fica na guarda.
const SCENE := {"faixas": [0.50, 0.65, 0.80, 0.95, 1.10, 1.25, 1.40, 1.60], "adornos": [1.85, 0.09], "auge": 2.75, "fim": 3.70}
const SCENES := {
	3: {"faixas": [0.55, 0.70, 0.85, 1.00, 1.14, 1.30, 1.46, 1.66], "adornos": [1.90, 0.085], "auge": 3.00, "fim": 4.00},
	7: {"faixas": [0.46, 0.53, 0.60, 0.98, 1.05, 1.13, 1.50, 1.60], "adornos": [2.10, 0.062], "auge": 2.98, "fim": 4.05},
	9: {"faixas": [0.56, 0.68, 0.80, 1.06, 1.18, 1.30, 1.58, 1.70], "adornos": [2.00, 0.072], "auge": 3.02, "fim": 4.10},
}
const BACK := 0.95                     # voltar atrás, ao todo
const WIDE := 11.0                     # até onde vai o tapete
const TURN := 0.40                     # a voltar atrás, quando volta o sítio de sempre
const FINE := 2.0                      # e quantas vezes mais miúdo é o desenho dele do que no campo da LUTA
const FIELDS := ["at", "hips", "chest", "head", "arm_l", "arm_r", "bend_l", "bend_r", "hand_l", "foot_l", "foot_r", "sole_l", "sole_r", "toe_l", "toe_r", "whirl"]
## Encolhido sobre si, de braços fechados: o instante antes de se abrir.
const SHUT := {"len": 0.5, "tracks": {
	"at": [[0.0, Vector3(0, -0.10, 0)], [0.32, Vector3(0, -0.34, 0)], [0.5, Vector3(0, -0.36, 0)]], "chest": [[0.0, Vector3(-0.2, 0, 0)], [0.32, Vector3(-0.62, 0, 0)], [0.5, Vector3(-0.66, 0, 0)]],
	"head": [[0.0, Vector3.ZERO], [0.32, Vector3(-0.40, 0, 0)], [0.5, Vector3(-0.42, 0, 0)]], "hips": [[0.0, Vector3.ZERO], [0.5, Vector3.ZERO]],
	"arm_l": [[0.0, Vector3(1.6, 0.3, 0.5)], [0.32, Vector3(0.95, 0.95, 0.04)], [0.5, Vector3(0.95, 1.0, 0.02)]], "arm_r": [[0.0, Vector3(1.6, 0.3, 0.5)], [0.32, Vector3(1.05, 0.95, 0.04)], [0.5, Vector3(1.05, 1.0, 0.02)]],
	"bend_l": [[0.0, 1.0], [0.32, 1.75], [0.5, 1.8]], "bend_r": [[0.0, 1.0], [0.32, 1.65], [0.5, 1.7]],
	"foot_l": [[0.0, Vector3(-0.08, 0, 0)], [0.5, Vector3(-0.08, 0, 0)]], "foot_r": [[0.0, Vector3(0.08, 0, 0)], [0.5, Vector3(0.08, 0, 0)]]}}

## Os sons da LUTA (art/fight/sons.json), sem a mistura dela: aqui só se ouve a cena.
class Voice extends Node:
	const LIST := "res://art/fight/sons.json"
	const DIR := "res://audio/sfx/fight/%s.%s"
	const LOUD := -9.0
	var _list := {}
	var _players: Array[AudioStreamPlayer] = []
	var _next := 0

	func _ready() -> void:
		var raw = JSON.parse_string(FileAccess.get_file_as_string(LIST)) if FileAccess.file_exists(LIST) else null
		_list = raw if raw is Dictionary else {}
		for k in 7:
			var player := AudioStreamPlayer.new()
			player.bus = preload("res://scripts/audio/combat_audio.gd").prepare_bus()
			add_child(player)
			_players.append(player)

	func here(what: String, loud := 1.0, pitch := 1.0) -> void:
		if not _list.has(what):
			return
		var many := int(_list[what][0])
		var k := randi() % many
		var kinds: PackedStringArray = String(_list[what][1]).split(",")
		var path := DIR % [what if many == 1 else "%s_%d" % [what, k], kinds[mini(k, kinds.size() - 1)]]
		if not ResourceLoader.exists(path):
			return
		var player := _players[_next]
		_next = (_next + 1) % _players.size()
		player.stream = load(path)
		player.volume_db = LOUD + linear_to_db(maxf(loud, 0.01))
		player.pitch_scale = pitch
		player.play()

	func at(what: String, _where: Vector3, loud := 1.0, pitch := 1.0) -> void:
		here(what, loud, pitch)

	func quiet() -> void:
		for player in _players:
			player.stop()

## Quem a guarda viva das formas julga que está a mexer (fight_flow.gd).
class Puppet:
	var kit := {}
	var game
	var id := 0

var hud
var base := 0
var skin := 0                          # a forma
var tone := Color.WHITE
var state := ""                        # "vai", "esta", "volta"
var t := 0.0
var spin := 0.0                        # quanto o prato roda a mais
var push := 1.0                        # a câmara: quanto se afasta (1 = como sempre), quanto sobe e quanto treme
var tilt := 0.0
var jolt := Vector2.ZERO
var old: Node3D                        # o corpo de sempre
var fresh: Node3D                      # o da forma
# O que os efeitos da LUTA procuram numa partida.
var fx
var look
var grand
var flora
var garden
var world
var stage                              # o mundo da forma, que toma o lugar do hangar
var sound: Voice
var camera: Camera3D
var quality_level := 2
var time := 0.0
var map = self
var wall := WIDE
var phase := "hangar"
var pilots: Array = []
var me = null
var forms = null

var _scene := {}
var _beats: Array = []                 # [quando, o quê, e se também se faz ao saltar para o fim]
var _olds: Array = []                  # as peças de cada corpo, por articulação: {sitio, pecas, faixa, adorno, quando, brilho, feito}
var _news: Array = []
var _going: Array = []                 # as que saem e as que entram (a voltar, trocam)
var _coming: Array = []
var _flow
var _shown = Motion.Pose.new()
var _from = Motion.Pose.new()
var _fade := 1.0
var _fade_long := 0.3
var _clip := ""
var _clip_data := {}
var _clip_t := 0.0
var _rate := 1.0
var _posed := -1                       # o último fotograma em que a pose foi nossa
var _frame := 0
var _lift := 0.0
var _hop := 0.0
var _hop_t := 9.0
var _trauma := 0.0
var _low := 0.0                        # no mundo da forma a câmara fica mais baixa, para se ver o céu
var _aim := Vector3(1, 0, 3)           # para onde vai a câmara: afastamento, subida, com que pressa
var _size := Vector2.ONE               # altura e largura de um e do outro
var _size_new := Vector2.ONE
var _carpet: MeshInstance3D
var _wave := 0.0
var _wave_to := 0.0
var _kept: Array = []                  # as plantas que ficam
var _puffs: Array = []                 # as nuvens que ficam: [peça, tamanho, quando nasceu]
var _rain = null
var _dusk := 0.0
var _dusk_to := 0.0
var _flash: ColorRect
var _spark := 0.0
var _spear: MeshInstance3D             # o tridente, na mão dele
var _spear_k := 0.0
var _bud: Array = []                   # as ondas que o fecham mesmo antes do fim

func setup(p_hud, index: int) -> void:
	hud = p_hud
	base = index
	skin = Robots.form_of(index)
	name = "Metamorfose"
	tone = Color(Rules.FORMS[skin].tom)
	_scene = SCENES.get(base, SCENE)
	camera = hud.viewer_camera
	quality_level = clampi(int(hud.arena_view.quality_level), 1, 2)
	fx = Fx.new()
	fx.quality = quality_level
	add_child(fx)
	sound = Voice.new()
	add_child(sound)
	look = Look.new()
	add_child(look)
	look.setup(self)
	flora = Flora.new()
	flora.game = self
	add_child(flora)
	garden = Garden.new()
	garden.game = self
	add_child(garden)
	world = World.new(self)
	add_child(world)
	if base == 7:
		grand = Show.new()
		grand.game = self
		add_child(grand)
	var who := Puppet.new()
	who.kit = {"escola": String(Rules.OWN[skin].escola)}
	who.game = self
	_flow = Flow.new(who)
	_lay_carpet()
	stage = Stage.new()
	add_child(stage)
	stage.setup(self)
	_flash = ColorRect.new()
	_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_flash.name = "Clarao"
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.color = Color(1, 1, 1, 0)
	hud.viewer.add_child(_flash)

func _exit_tree() -> void:
	if is_instance_valid(_flash):
		_flash.queue_free()

func busy() -> bool:
	return state == "vai" or state == "volta"

## Está transformado, ou a caminho disso?
func on() -> bool:
	return state == "vai" or state == "esta"

# ---- as ordens do hangar

func begin() -> void:
	old = hud.viewer_pilot
	fresh = hud.build_form(skin)
	_size = Vector2(hud.viewer_tall, hud.viewer_wide)
	_size_new = hud.size_of(fresh)
	state = "vai"
	t = 0.0
	_play("", {}, 1.0, 0.2)
	_olds = Pecas.of(old.get_node("Body"), tone)
	_news = Pecas.of(fresh.get_node("Body"), tone, Robots.AWAKE[base][2])
	_going = _olds
	_coming = _news
	_time_pieces()
	_warm()
	_beats = []
	match base:
		3: _bloom()
		7: _thunder()
		9: _tide()
		_: _plain()
	_beats.sort_custom(func(a, b): return a[0] < b[0])

## A tecla outra vez: a meio salta para o fim; no fim volta atrás.
func tap() -> void:
	if state == "vai":
		t = float(_scene.auge)
		for beat in _beats:
			if beat[0] < t and beat.size() > 2:
				beat[1].call()
		_beats = _beats.filter(func(b): return b[0] >= t)
	elif state == "esta":
		_return()

## Acaba já, sem cena nenhuma: o robô de sempre fica no prato.
func drop() -> void:
	state = ""
	sound.quiet()
	stage.leave()
	_dim(0.0)
	if is_instance_valid(old):
		for g in _olds:
			Pecas.rest(g)
		old.visible = true
		old.process_mode = Node.PROCESS_MODE_INHERIT
		var mover = Motion.of(old.get_node("Body"))
		if mover != null:
			mover.stage = Callable()
		hud.viewer_pilot = old
	if is_instance_valid(fresh):
		fresh.queue_free()
	hud.viewer_tall = _size.x
	hud.viewer_wide = _size.y

func _return() -> void:
	state = "volta"
	t = 0.0
	old.visible = true
	old.process_mode = Node.PROCESS_MODE_INHERIT
	_going = _news
	_coming = _olds
	for g in _going + _coming:
		g.feito = false
		# Os adereços primeiro, e depois da cabeça para os pés.
		g.quando = 0.05 if g.adorno >= 0 else 0.16 + 0.055 * (7 - g.faixa)
	for g in _coming:
		Pecas.seed(g)
	_play("", {}, 1.0, 0.45)
	_wave_to = 0.0
	for p in _kept:
		p.stay = false
		p.t = p.up
		p.hold = randf() * 0.2
		p.down = 0.35
	_kept = []
	_aim = Vector3(1, _low, 4)
	sound.here("some", 0.8, 1.1)
	fx.glow(Vector3(0, 0.9, 0), tone, 2.0, 0.25, 1.4)
	hud.form_named(false)

# ---- o tempo

func tick(dt: float) -> void:
	dt = minf(dt, 0.05)                 # construir o corpo novo demora: a cena não salta esse bocado
	time += dt
	_frame += 1
	if busy():
		t += dt
		while not _beats.is_empty() and t >= float(_beats[0][0]):
			var beat: Array = _beats.pop_front()
			beat[1].call()
		for g in _going:
			Pecas.leave(g, t)
		for g in _coming:
			if Pecas.enter(g, t) and state == "vai":
				_born(g)
	_move_lens(dt)
	_live(dt)
	fx.tick(time)
	look.tick(dt)
	flora.tick(dt)
	garden.tick(dt)
	if grand != null:
		grand.tick(dt, dt)
	var k := smoothstep(0.0, 1.0, clampf((t - 0.8) / 2.0, 0.0, 1.0)) if state == "vai" else 1.0 if state == "esta" else 1.0 - smoothstep(0.0, BACK, t)
	hud.viewer_tall = lerpf(_size.x, _size_new.x, k)
	hud.viewer_wide = lerpf(_size.y, _size_new.y, k)
	if state == "vai" and t >= float(_scene.fim):
		_settle()
	elif state == "volta" and t >= BACK:
		hud.drop_form()

func _settle() -> void:
	state = "esta"
	spin = 0.0
	for g in _going:
		Pecas.hide(g, true)
	for g in _coming:
		Pecas.rest(g)
	old.visible = false
	old.process_mode = Node.PROCESS_MODE_DISABLED
	hud.viewer_pilot = fresh
	_play("guarda", {}, 1.0, 0.45)
	_aim = Vector3(1, _low, 2.2)

## Os dois corpos na mesma pose. Quem manda é o que está no prato; o outro imita-o.
func pose(dt: float) -> void:
	var lead: Node3D = hud.viewer_pilot
	for robot: Node3D in [lead, fresh if lead == old else old]:
		if not is_instance_valid(robot) or not robot.visible:
			continue
		var body: Node3D = robot.get_node("Body")
		var mover = Motion.of(body)
		if mover == null:
			continue
		var before: Callable = mover.stage
		if before.is_valid() and before.get_object() == self:
			before = Callable()
		mover.stage = _stage.bind(before, robot == lead)
		body.set_meta("deploy", move_toward(float(body.get_meta("deploy", 1.0)), 0.0, dt * 2.6))
		if robot != lead:
			body.set_meta("deploy", lead.get_node("Body").get_meta("deploy", 0.0))
		mover.update(dt, Vector3.ZERO, true, 0.0, false, 0.0)
		mover.stage = Callable()
		body.position.y += _lift

func _stage(p, dt: float, mover, before: Callable, leads: bool) -> void:
	if before.is_valid():
		before.call(p, dt, mover)        # o que ele estava a fazer no mundo dele acaba-se devagar
	if not leads:
		_copy(p, _shown)
		return
	if _posed < _frame - 1:
		_copy(_from, p)
		_fade = 0.0
		_fade_long = 0.4
	_posed = _frame
	_clip_t += dt * _rate
	if _clip == "guarda":
		_flow._stance(p, 1.0)
		_flow._groove(p, 1.0)
	elif _clip != "":
		_flow._lay(p, _clip, _clip_data, _clip_t)
	_fade = minf(_fade + dt / _fade_long, 1.0)
	if _fade < 1.0:
		p.mix(_from, 1.0 - _fade * _fade * (3.0 - 2.0 * _fade))
	_copy(_shown, p)

static func _copy(to, from) -> void:
	for field: String in FIELDS:
		to.set(field, from.get(field))

## Passa a este gesto, a partir da pose em que está. "" é a pose de sempre e "guarda" a da forma.
func _play(clip: String, data := {}, rate := 1.0, fade := 0.14) -> void:
	_copy(_from, _shown)
	_clip = clip
	_clip_data = data if not data.is_empty() else Flow.Fight.CLIPS.get(clip, {})
	_clip_t = 0.0
	_rate = rate
	_fade = 0.0
	_fade_long = fade

# ---- as peças

## Quando sai e quando entra cada uma: as do corpo com a sua faixa; os adereços, que só a forma tem, um a um no fim.
func _time_pieces() -> void:
	for g in _olds:
		g.quando = _scene.faixas[g.faixa]
	for g in _news:
		g.quando = float(_scene.faixas[g.faixa]) + 0.05 if g.adorno < 0 else float(_scene.adornos[0]) + float(_scene.adornos[1]) * g.adorno
		Pecas.seed(g)

## Uma peça nova acaba de aparecer.
func _born(g: Dictionary) -> void:
	var at := Pecas.spot(g)
	var extra: bool = g.adorno >= 0
	match base:
		3:
			if extra:
				flora.petals(at, 5, Vector3.UP * 0.6, 1.6, true, 0.09)
				fx.glow(at, Color("ffd6ea"), 0.55, 0.22, 1.5)
				sound.here("folha" if g.adorno % 2 == 0 else "flor_abre", 0.55, 1.15 + 0.06 * g.adorno)
			elif randf() < 0.55:
				flora.petals(at, 3, Vector3.UP * 0.4, 1.3, true, 0.08)
		7:
			if extra:
				if String(g.sitio).contains("RDrum"):
					var drum = g.pecas[0][0].get_parent()
					drum.lit = true
					drum.strike()
					look.bolts.stroke([Vector3(0, 1.05, 0), at], 0.035, Color("ffe98a"), 0.16, 0.10)
					fx.glow(at, Color("ffe98a"), 0.7, 0.16, 1.4)
					sound.here("taiko", 0.75, 0.85 + 0.07 * g.adorno)
			elif randf() < 0.6:
				fx.sparks(at, Color("ffe98a"), 4, 2.4, 0.035, 0.28, Vector3.UP, 120.0, -5.0)
		9:
			if extra:
				_spray(at, Vector3.UP, 6, 2.0)
				fx.glow(at, Color("a8f4ff"), 0.6, 0.20, 1.5)
				look.ring(at, 0.05, 0.34, 0.02, Color("a8f4ff"), 0.24)
				sound.here("bolha", 0.75, 0.85 + 0.06 * g.adorno)
			elif randf() < 0.6:
				_spray(at, Vector3.UP, 2, 1.4)
		_:
			fx.sparks(at, tone, 3 if not extra else 8, 2.0, 0.035, 0.3, Vector3.UP, 120.0, -4.0)
			if extra:
				fx.glow(at, tone, 0.6, 0.2, 1.5)
				sound.here("poe_placa", 0.6, 1.0 + 0.05 * g.adorno)

## Em que ponto vai a música dele (para o compasso dos tambores).
func song_at() -> float:
	var tape: AudioStreamPlayer = hud.viewer_tape
	return tape.get_playback_position() if is_instance_valid(tape) and tape.playing else time

# ---- a câmara e o ar

func shake(much: float) -> void:
	_trauma = minf(_trauma + much, 1.0)

func quake(_at: Vector3, force: float) -> void:
	shake(force * 0.5)

func _move_lens(dt: float) -> void:
	var fast := 1.0 - exp(-dt * _aim.z)
	push = lerpf(push, _aim.x, fast)
	tilt = lerpf(tilt, _aim.y, fast)
	_trauma = move_toward(_trauma, 0.0, dt * 1.9)
	var much := _trauma * _trauma * 0.020
	jolt = Vector2(sin(time * 71.0) + 0.6 * sin(time * 47.0 + 1.3), sin(time * 63.0 + 0.7) + 0.6 * sin(time * 39.0)) * much

func _flash_of(color: Color, much: float) -> void:
	_flash.color = Color(color, much)

func _dim(much: float) -> void:
	_dusk = much
	if is_instance_valid(hud.viewer_set) and hud.viewer_set.has_method("dim"):
		hud.viewer_set.dim(much)

func _live(dt: float) -> void:
	if _flash.color.a > 0.0:
		_flash.color.a = move_toward(_flash.color.a, 0.0, dt * 2.6)
	if state == "volta" and stage.open and t >= TURN:
		_flash_of(tone.lerp(Color.WHITE, 0.7), 1.0)
		stage.leave()
		_wave = 0.02
		_aim = Vector3(1, 0, 6)
		_low = 0.0
	stage.tick(dt, _wave)
	if _dusk != _dusk_to:
		_dim(move_toward(_dusk, _dusk_to, dt * 2.4))
	# O tapete: abre-se do meio para fora e recolhe-se da mesma maneira.
	if _wave != _wave_to:
		_wave = move_toward(_wave, _wave_to, dt * (7.0 if _wave_to > 0.0 else 9.0))
		_carpet.visible = _wave > 0.02
		(_carpet.material_override as ShaderMaterial).set_shader_parameter("onda", _wave * FINE)
	for k in range(_puffs.size() - 1, -1, -1):
		var o: Array = _puffs[k]
		var size: float = o[1]
		if state == "volta":
			o[3] = move_toward(float(o[3]), 0.0, dt * 2.6)
		else:
			o[2] += dt
			var u := clampf(float(o[2]) / 0.55, 0.0, 1.0) - 1.0
			o[3] = maxf(1.0 + 2.6 * u * u * u + 1.6 * u * u, 0.0)
		o[0].scale = Vector3.ONE * maxf(size * float(o[3]), 0.002)
	if _rain != null and state == "volta":
		(_rain as ShaderMaterial).set_shader_parameter("quanto", clampf(1.0 - t / (BACK * 0.8), 0.0, 1.0))
	_hop_t += dt
	_lift = 0.0
	if base == 3:
		var auge: float = _scene.auge
		if state == "vai":
			_lift = 0.15 * smoothstep(0.35, 1.0, t) * (1.0 - smoothstep(auge - 0.45, auge - 0.10, t))
			spin = TAU * smoothstep(0.0, 1.0, clampf((t - 0.45) / 1.95, 0.0, 1.0))
	if _hop_t < 1.05:
		_lift += _hop * sin(PI * pow(_hop_t / 1.05, 0.52))
	if state == "esta" and base == 7:
		# Um tambor de cada vez dá sinal de vida, com um raio até ao do lado.
		_spark -= dt
		if _spark <= 0.0:
			_spark = randf_range(1.3, 2.4)
			var drums := Floater.drums(fresh)
			if drums.size() > 1:
				var k: int = randi() % drums.size()
				drums[k].strike()
				look.bolts.stroke([drums[k].global_position, drums[(k + 1) % drums.size()].global_position], 0.022, Color("ffe98a"), 0.18, 0.16)
	if base == 9:
		_hold_spear(dt)
		if state == "esta":
			_spark -= dt
			if _spark <= 0.0:
				_spark = randf_range(1.6, 3.2)
				var spot := Vector3([-1.0, 1.0][randi() % 2] * randf_range(0.7, 1.1), 0, randf_range(-1.4, -0.5))
				stage.fish(spot, Vector3.FORWARD.rotated(Vector3.UP, randf() * TAU), randf_range(0.55, 0.95))
				sound.here("bolha", 0.35, randf_range(0.9, 1.3))

func _lay_carpet() -> void:
	var place: Dictionary = Forms.PLACES.get(base, {})
	var paint := ShaderMaterial.new()
	paint.shader = Forms.CARPET
	paint.render_priority = -2
	paint.set_shader_parameter("ruido", Forms.NOISE)
	paint.set_shader_parameter("nuvens", Forms.CLOUDS)
	paint.set_shader_parameter("fim", WIDE * FINE)
	paint.set_shader_parameter("miudo", FINE)
	paint.set_shader_parameter("estilo", int(place.get("estilo", 1)))
	var tones: Array = place.get("chao", [tone, tone.lerp(Color.WHITE, 0.60), tone.lerp(Color.WHITE, 0.45), tone])
	for k in 4:
		var c := Color(tones[k])
		paint.set_shader_parameter(["cor_a", "cor_b", "cor_c", "cor_d"][k], Vector3(c.r, c.g, c.b))
	var flat := PlaneMesh.new()
	flat.size = Vector2.ONE * WIDE * 2.0
	_carpet = MeshInstance3D.new()
	_carpet.name = "Tapete"
	_carpet.mesh = flat
	_carpet.material_override = paint
	_carpet.position.y = 0.014
	_carpet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_carpet.visible = false
	add_child(_carpet)

## Um grão de cada efeito no primeiro fotograma: o telemóvel compila os sombreadores agora, antes de o robô se mexer.
func _warm() -> void:
	var at := Vector3(0, 0.5, -0.3)
	look.ring(at, 0.01, 0.01, 0.005, tone, 0.05)
	look.tower(at, 0.01, 0.01, 0.01, tone, 0.05)
	stage.warm()
	look.mark(at, 0.02, Look.Light.Mark.BLOSSOM, tone, 0.05)
	fx.glow(at, tone, 0.01, 0.05)
	_carpet.visible = true
	match base:
		3:
			flora.petals(at, 2, Vector3.ZERO, 0.0, true, 0.01)
			flora.grow("raizinha", at, 0.0, 0.05, 0.05, 0.05, 0.01, true)
			garden.storm(1, at, Vector3.FORWARD, 4, 0.01, 0.01, 0.06, 0.005)
		9:
			for what in ["onda0", "tridente0", "tromba0", "baleia0"]:
				_water(what, 0.05, func(node: Node3D, _k: float, _d: float) -> void: node.transform = Transform3D(Basis.from_scale(Vector3.ONE * 0.004), at))
			fx.smoke(at, Color.WHITE, 1, 0.01, 0.05)
		7:
			grand.thunder([at], [Color.WHITE, tone, tone, tone], 0.01, 0.05)
			fx.smoke(at, Color.WHITE, 1, 0.01, 0.05)

# ---- as cenas

func _beat(when: float, what: Callable, always := false) -> void:
	_beats.append([when, what, true] if always else [when, what])

## O fim de todas: o clarão, o tapete, a música e o nome.
func _crown(color: Color) -> void:
	_flash_of(color, 1.0)
	_dusk_to = 0.0
	_dim(0.0)
	if is_instance_valid(hud.viewer_set) and hud.viewer_set.has_node("SkyLayer"):
		stage.enter(hud.viewer_set)
		_low = -0.07
		tilt = _low
	_wave_to = WIDE + 2.0
	_aim = Vector3(1.13, _low, 15)
	shake(0.9)
	hud.form_named(true)
	hud.form_sung()

## BROTO: ergue os braços ao sol no meio de um remoinho de pétalas, fecha-se como um botão e abre-se em flor.
func _bloom() -> void:
	var low := Vector3.ZERO
	var pink := Color("ff8cc4")
	var auge: float = _scene.auge
	var rich := quality_level > 1
	_beat(0.0, func():
		_play("energia_flor", {}, 0.8, 0.30)
		_aim = Vector3(0.89, 0.02, 2.2)
		_dusk_to = 0.55
		sound.here("inspira", 0.9, 0.8)
		fx.embers(low, Color("ffe08a"), 14, 0.9, 0.04, 1.4, Vector3.UP, 60.0, 0.3))
	for n: int in (3 if rich else 2):
		_beat(0.08 + 0.17 * n, func():
			sound.here("folha", 0.5, 1.25 - 0.10 * n)
			var many := 6 + 2 * n
			for k in many:
				# (à frente fica aberto, para se verem os pés)
				var out := Vector3.BACK.rotated(Vector3.UP, 0.42 + (TAU - 0.84) * (k + 0.5) / many)
				var p: Dictionary = flora.grow("raizinha", low + out * (0.52 + 0.30 * n), Flora.yaw_of(out), 0.30, 0.2, 0.35, 0.24 + 0.05 * n + 0.04 * randf(), true)
				p.stay = true
				_kept.append(p), true)
	_beat(0.32, func(): garden.storm(1, low, Vector3.FORWARD, 52, 0.92, 2.0, 2.65, 0.105))
	_beat(0.70, func(): sound.here("folhas", 0.8, 0.85))
	for n in 8:
		_beat(float(_scene.faixas[n]) + 0.04, func(): sound.here("folha", 0.45, 0.95 + 0.07 * n))
	for k in 2:
		_beat(1.55 + 0.55 * k, func():
			fx.glow(low + Vector3(0, 1.0, 0), pink, 1.5 + 0.7 * k, 0.24, 1.5)
			look.ring(low + Vector3(0, 0.05, 0), 0.3, 1.3 + 0.4 * k, 0.04, pink, 0.4)
			sound.here("coracao", 0.9, 1.1 + 0.15 * k))
	_beat(auge - 0.48, func():
		_play("meta_fecha", SHUT, 1.0, 0.18)
		_aim = Vector3(0.80, 0.02, 5.0)
		sound.here("aspira", 0.55, 1.2))
	_beat(auge, func():
		_play("abre", {}, 0.8, 0.05)
		_crown(Color("fff0f6"))
		_hop = 0.20
		_hop_t = 0.0
		garden.storm(3, low, Vector3.FORWARD, 110 if rich else 70, 1.5, 2.2, 1.05, 0.12)
		garden.storm(3, low, Vector3.FORWARD, 60, 2.6, 1.6, 1.3, 0.15)
		for k in 2:
			flora.petals(low + Vector3(0, 0.8 + 0.5 * k, 0), 14, Vector3.UP * 1.4, 4.2, true, 0.12)
		look.tower(low, 0.3, 2.2, 3.4, pink, 0.6)
		look.ring(low + Vector3(0, 0.06, 0), 0.3, 2.8, 0.07, Color("ffe08a"), 0.55)
		look.mark(low, 4.2, Look.Light.Mark.BLOSSOM, pink, 1.0)
		sound.here("flor_abre", 1.1, 0.75)
		sound.here("arvore", 0.7, 1.3)
		sound.here("desperta", 0.9)
		# Um ramo de roseira de cada lado, a abrir para fora, e a chuva de pétalas que fica.
		for k in 2:
			var out := Vector3.FORWARD.rotated(Vector3.UP, 1.15 if k == 0 else -1.15)
			var p: Dictionary = flora.grow("ramo%d" % k, low + out * 0.62 + Vector3(0, 0, -0.55), Flora.yaw_of(out), 0.42, 0.2, 0.35, 0.60, true)
			p.stay = true
			_kept.append(p)
		garden.storm(0, low, Vector3.FORWARD, 30 if rich else 18, 1.9, 3.0, 1e6, 0.075)
		_rain = garden._storms[-1].mat, true)
	_beat(auge + 0.55, func(): _aim = Vector3(1, _low, 2.6))

## FAÍSCA: de joelhos, três pancadas de tambor e a cada uma um raio troca-lhe parte do corpo; ergue a espada, os oito tambores vêm
## um a um, e o trovão cai-lhe em cima.
func _thunder() -> void:
	var low := Vector3.ZERO
	var gold := [Color("fffdf2"), Color("ffe98a"), Color("ffc21e"), Color("2b7be0")]
	var auge: float = _scene.auge
	_beat(0.0, func():
		_play("tro_ajoelha", {}, 1.0, 0.18)
		_aim = Vector3(0.96, 0.0, 2.4)
		_dusk_to = 0.70
		sound.here("inspira", 0.8, 0.7)
		fx.embers(low, gold[1], 12, 1.0, 0.035, 1.4, Vector3.UP, 60.0, 0.3))
	for k in 3:
		_beat(0.46 + 0.52 * k, func():
			sound.here("taiko", 1.2, 0.72 + 0.06 * k)
			sound.here("raio", 0.6, 1.0 + 0.1 * k)
			var spots := []
			for n in 3:
				var out := Vector3.FORWARD.rotated(Vector3.UP, 1.15 * (n - 1.0) + 0.30 * (k - 1.0)) * (1.0 + 0.15 * k)
				spots.append(out)
				fx.sparks(out + Vector3(0, 0.05, 0), gold[1], 5, 3.0, 0.035, 0.3, Vector3.UP, 70.0, -7.0)
			grand.thunder(spots, gold, 0.30 + 0.08 * k, 0.34, [0.0, 0.03, 0.06])
			look.ring(low + Vector3(0, 0.04, 0), 0.25, 1.4 + 0.5 * k, 0.045, gold[1], 0.42)
			fx.glow(low + Vector3(0, 0.3 + 0.4 * k, 0), gold[1], 1.3 + 0.3 * k, 0.20, 1.3)
			_flash_of(gold[0], 0.16 + 0.06 * k)
			shake(0.42 + 0.10 * k))
	_beat(1.98, func():
		_play("tro_ergue", {}, 1.0, 0.12)
		_aim = Vector3(0.96, -0.06, 4.0)
		sound.here("lamina", 0.8, 0.9))
	for k in 3:
		_beat(2.18 + 0.11 * k, func():
			var tip := _tip()
			grand.thunder([tip], gold, 0.22 + 0.10 * k, 0.24, [0.01])
			fx.glow(tip, gold[1], 0.55 + 0.2 * k, 0.16, 1.5)
			fx.sparks(tip, gold[1], 6, 2.6, 0.03, 0.3, Vector3.UP, 120.0, -6.0))
	_beat(auge, func():
		_play("tro_desperta", {}, 1.0, 0.05)
		_crown(gold[0])
		_hop = 0.26
		_hop_t = 0.0
		grand.thunder([Vector3(0, 0, -0.75)], gold, 1.3, 0.80)
		grand.thunder([Vector3(-1.7, 0, -4.0), Vector3(1.8, 0, -5.0), Vector3(-3.2, 0, -8.0), Vector3(3.6, 0, -9.0)], gold, 0.8, 0.5, [0.14, 0.22, 0.30, 0.38])
		look.tower(low, 0.3, 2.4, 3.8, gold[1], 0.6)
		look.ring(low + Vector3(0, 0.05, 0), 0.3, 2.9, 0.07, gold[2], 0.5)
		look.mark(low, 4.2, Look.Light.Mark.WEB, gold[2], 0.9, -1.0, 10.0)
		fx.smoke(low + Vector3(0, 0.12, 0), Color("fff6e4"), 9, 1.1, 1.2, 1.1, 0.3)
		sound.here("trovao_grande", 1.1)
		sound.here("desperta", 0.9)
		for drum in Floater.drums(fresh):
			drum.lit = true
			drum.strike()
		# As nuvens a que ele sobe: pequenas à frente, maiores dos lados e atrás.
		for k: int in (9 if quality_level > 1 else 6):
			var around := 0.35 + (TAU - 0.70) * (k + 0.5) / (9.0 if quality_level > 1 else 6.0)
			var out := Vector3.BACK.rotated(Vector3.UP, around)
			var node: MeshInstance3D = world.piece(7, ["nuvem1", "tufo0", "nuvem0"][k % 3])
			node.position = low + out * randf_range(0.92, 1.25) + Vector3(0, 0.03, 0)
			node.rotation.y = around + randf_range(-0.5, 0.5)
			(node.material_override as ShaderMaterial).set_shader_parameter("boia", 0.03)
			node.scale = Vector3.ONE * 0.002
			add_child(node)
			_puffs.append([node, (0.26 if out.z > 0.3 else 0.36) * randf_range(0.85, 1.15), -0.05 * (k % 3), 0.0]), true)
	_beat(auge + 0.60, func(): _aim = Vector3(1, _low, 2.6))

# ---- GANCHO: a maré sobe-lhe pelo corpo

## Uma peça do mar dele, que vive `life` segundos.
func _water(what: String, life: float, step: Callable) -> void:
	var node: MeshInstance3D = world.piece(9, what)
	add_child(node)
	look.act(node, life, step)

func _spray(at: Vector3, way: Vector3, many: int, speed: float) -> void:
	fx.embers(at, Color("eafcff"), many, speed, 0.035, 0.5, way, 50.0, -7.0)

## Ondas a correr em círculo à roda dele, da altura `from` à altura `to`: por onde passam, ele muda.
func _swirl(many: int, size: float, wide: float, from: float, to: float, life: float) -> void:
	for n in many:
		_water("onda%d" % (n % 2), life, func(node: Node3D, k: float, _d: float) -> void:
			var a := TAU * n / many + 7.5 * k * life
			var out := Vector3(sin(a), 0, cos(a))
			var up := smoothstep(0.0, 0.24, k) * (1.0 - smoothstep(0.68, 1.0, k))
			node.transform = Transform3D(Basis.looking_at(-(Vector3(cos(a), 0, -sin(a)) - out * 0.35).normalized()) * Basis.from_scale(Vector3(size, maxf(size * 1.15 * up, 0.004), size) * (0.7 + 0.3 * up)), out * wide + Vector3(0, lerpf(from, to, k) - 0.06, 0)))

## De cabeça baixa, a mão na aba do chapéu. Toca o sino e o mar sobe-lhe pelo corpo em três voltas: as botas, o casaco, a cara; os
## adereços saltam um a um, como bolhas; as ondas fecham-se por cima dele... e abrem-se: está de tridente na mão, no meio do mar.
func _tide() -> void:
	var low := Vector3.ZERO
	var foam := Color("eafcff")
	var blue := Color("a8f4ff")
	var auge: float = _scene.auge
	_beat(0.0, func():
		_play("mar_vigia", {}, 1.0, 0.22)
		_aim = Vector3(0.97, 0.0, 2.4)
		_dusk_to = 0.62
		sound.here("sino_navio", 1.0)
		fx.smoke(low + Vector3(0, 0.1, 0), Color("a9cde0"), 8, 0.9, 1.4, 0.4, 0.05))
	for k in 3:
		_beat([0.44, 0.94, 1.46][k], func():
			_swirl(5 if quality_level > 1 else 4, [0.44, 0.38, 0.34][k], [0.72, 0.66, 0.56][k], [0.0, 0.52, 1.06][k], [0.16, 0.74, 1.30][k], 0.66)
			_spray(low + Vector3(0, [0.15, 0.8, 1.4][k], 0), Vector3.UP, 14, 3.4)
			look.ring(low + Vector3(0, 0.04, 0), 0.25, 1.5 + 0.4 * k, 0.045, blue, 0.45)
			sound.here("onda_mar", 0.85 + 0.1 * k, 1.25 - 0.08 * k)
			sound.here("agua_corte", 0.6, 0.9 + 0.1 * k)
			if k == 2:
				sound.here("sino_navio", 0.9, 0.9)
			shake(0.26 + 0.08 * k))
	_beat(1.96, func():
		_play("mar_ergue", {}, 1.0, 0.16)
		_aim = Vector3(1.0, -0.05, 3.0)
		sound.here("mar_abre", 1.0))
	_beat(2.46, func():
		# Fecham-se por cima dele: sobem até lhe passarem a cabeça.
		for n in 6:
			_water("onda%d" % (n % 2), auge - 2.46 + 0.16, func(node: Node3D, k: float, _d: float) -> void:
				var a := TAU * n / 6.0 + 0.4 + 3.4 * k * k
				var out := Vector3(sin(a), 0, cos(a))
				var up := smoothstep(0.0, 0.85, k)
				node.transform = Transform3D(Basis.looking_at(-(Vector3(cos(a), 0, -sin(a)) - out * 0.35).normalized()) * Basis.from_scale(Vector3(0.52, maxf((1.45 + 0.35 * (n % 2)) * up, 0.004), 0.60)), out * lerpf(1.9, 0.86, up) + Vector3(0, -0.10, 0)))
		sound.here("onda_mar", 1.0, 0.95))
	_beat(auge, func():
		_play("mar_desperta", {}, 1.0, 0.05)
		_crown(foam)
		_hop = 0.10
		_hop_t = 0.0
		for n in 7:
			# Para todos os lados, menos para o da câmara.
			var out := Vector3.FORWARD.rotated(Vector3.UP, (n - 3) * 0.62)
			_water("onda%d" % (n % 2), 0.95, func(node: Node3D, k: float, _d: float) -> void:
				var up := smoothstep(0.0, 0.18, k) * (1.0 - smoothstep(0.5, 1.0, k))
				node.transform = Transform3D(Basis.looking_at(-out) * Basis.from_scale(Vector3(0.75, maxf(0.95 * up, 0.004), 0.75)), out * (0.7 + 3.4 * (1.0 - pow(1.0 - k, 1.8))) + Vector3(0, -0.12, 0)))
		for n in 2:
			var spot := Vector3(-1.5 + 3.0 * n, 0, -2.6)
			_water("tromba0", 1.0 + 0.1 * n, func(node: Node3D, k: float, _d: float) -> void:
				var up := (1.0 - pow(1.0 - minf(k / 0.25, 1.0), 3.0)) * (1.0 - smoothstep(0.6, 1.0, k))
				node.transform = Transform3D(Basis(Vector3.UP, k * 13.0) * Basis.from_scale(Vector3(0.9, maxf(2.9 * up, 0.004), 0.9) * maxf(1.0 - smoothstep(0.75, 1.0, k), 0.01)), spot))
		look.ring(low + Vector3(0, 0.05, 0), 0.3, 3.2, 0.07, blue, 0.5)
		look.mark(low, 4.2, Look.Light.Mark.SHOCK, Color("22a8ea"), 0.9)
		_spray(low + Vector3(0, 0.3, 0), Vector3.UP, 26, 5.0)
		sound.here("agua_bate", 1.1, 0.75)
		sound.here("onda_mar", 1.1, 0.8)
		sound.here("desperta", 0.9), true)
	_beat(auge + 0.32, func(): stage.whale(Vector3(-2.6, 0, -11.0), Vector3.RIGHT, 5.6))
	_beat(auge + 0.62, func(): _aim = Vector3(1, _low, 2.6))

## O tridente vai-lhe na mão direita, de pé, com o cabo no chão; quando ele volta ao que era, some-se.
func _hold_spear(dt: float) -> void:
	var on := state == "esta" or state == "vai" and t >= float(_scene.auge)
	_spear_k = move_toward(_spear_k, 1.0 if on else 0.0, dt * (5.0 if on else 7.0))
	if _spear_k <= 0.0:
		if _spear != null:
			_spear.visible = false
		return
	if _spear == null:
		_spear = world.piece(9, "tridente0")
		add_child(_spear)
	var fore := fresh.find_child("RForearm", true, false) as Node3D
	var palm := fresh.find_child("RPalm", true, false) as Node3D
	if palm == null or fore == null:
		return
	var way := (palm.global_position - fore.global_position).normalized()
	var fist := palm.global_position + way * 0.055
	var frame := fresh.global_transform.basis.orthonormalized()
	var up := (frame * Vector3(0.05, 0.985, -0.14)).normalized()
	var side := frame * Vector3.RIGHT
	side = (side - up * side.dot(up)).normalized()
	var size := 0.72 * (1.0 - pow(1.0 - _spear_k, 3.0))
	_spear.visible = true
	_spear.global_transform = Transform3D(Basis(side, up, side.cross(up)) * Basis.from_scale(Vector3.ONE * maxf(size, 0.002)), fist - up * maxf(fist.y / up.y, 0.05))

## As que ainda não têm cena só sua: luz na cor delas, dos pés à cabeça.
func _plain() -> void:
	var low := Vector3.ZERO
	var auge: float = _scene.auge
	_beat(0.0, func():
		_play("meta_fecha", SHUT, 0.25, 0.4)
		_aim = Vector3(0.88, 0.02, 2.2)
		_dusk_to = 0.6
		sound.here("inspira", 0.9, 0.8)
		fx.embers(low, tone, 14, 1.0, 0.04, 1.4, Vector3.UP, 60.0, 0.3))
	for n in 8:
		_beat(float(_scene.faixas[n]), func():
			sound.here("transforma" if n == 0 else "servo", 0.6, 0.9 + 0.05 * n)
			look.ring(low + Vector3(0, 0.05 + 0.19 * n, 0), 0.75, 0.45, 0.03, tone, 0.3))
	_beat(auge, func():
		_play("abre", {}, 0.8, 0.05)
		_crown(tone.lerp(Color.WHITE, 0.75))
		_hop = 0.16
		_hop_t = 0.0
		look.tower(low, 0.3, 2.2, 3.4, tone, 0.6)
		look.ring(low + Vector3(0, 0.05, 0), 0.3, 2.8, 0.07, tone, 0.5)
		look.mark(low, 4.2, Look.Light.Mark.SHOCK, tone, 0.9)
		sound.here("desperta", 1.0), true)
	_beat(auge + 0.55, func(): _aim = Vector3(1, _low, 2.6))

## A ponta da mão direita dele, que é onde o raio lhe toca.
func _tip() -> Vector3:
	var hand := fresh.find_child("RPalm", true, false) as Node3D
	return hand.global_position + Vector3(0, 0.05, 0) if hand != null else Vector3(0, 1.8, 0)
