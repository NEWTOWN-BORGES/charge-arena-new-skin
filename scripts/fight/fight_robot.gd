extends Node3D
## Um lutador da LUTA 1 contra 1: anda, salta, investe, encadeia golpes, defende, carrega energia, usa as abilidades e leva. Não sabe
## quem o comanda: tu (fight_match.gd) e o rival (fight_brain.gd) carregam nos mesmos botões, press() e hold(). Quem decide o que um
## golpe faz é a partida (strike). O corpo é o do jogo (robots.gd e robot_motion.gd) com as poses de fight_clips.gd por cima.

const EDGED := ["nin", "corte", "foi", "estocada", "hel", "poe", "ecl", "mar"]      # os golpes de lâmina (o princípio do nome)
const Rules = preload("res://scripts/fight/fight_rules.gd")
const Fight = preload("res://scripts/fight/fight_clips.gd")
const Gestures = preload("res://scripts/presentation/robot_clips.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const Motion = preload("res://scripts/presentation/robot_motion.gd")
const Trail = preload("res://scripts/fight/fight_trail.gd")
const Edge = preload("res://scripts/fight/fight_edge.gd")
const Steel = preload("res://scripts/fight/fight_steel.gd")
const Stature = preload("res://scripts/presentation/robot_stature.gd")
const Smear = preload("res://scripts/presentation/robot_smear.gd")
const Wake = preload("res://scripts/fight/fight_wake.gd")
const Flow = preload("res://scripts/fight/fight_flow.gd")
const TALL := 1.95                     # o BIT; os outros à proporção (robot_stature.gd)
const CEILING := 10.0                  # mais alto do que isto não se sobe, por muito que se leve
const BUFFER := 0.24                   # um botão carregado um pouco antes do tempo ainda conta

var game
var id := 0
var team := 0
var slot := 0
var skin := 0
var base := 0
var kit: Dictionary
var robot: Node3D
var motion
var pivot: Node3D
var alive := true
var broken := false                    # desfeito em peças (K.O.): já não há corpo para mexer
var third := true                      # para os efeitos do TÁTICO: vê-se sempre de fora
var shot := Color("5fe6ff")
var big := 1.0                         # a altura deste ao pé do BIT

var vel := Vector3.ZERO
var yaw := 0.0
var state := "fora"
var t := 0.0
var stun := 0.0
var pricks := 0.0                      # quantos golpes o escudo-flor já aparou (só o BROTO EM FLOR)
var go := Vector3.ZERO                 # para onde quer andar, no mundo (0 a 1)
var lean := Vector2.ZERO               # a alavanca vista do rival: y = para ele, x = para o lado
var guarding := false
var charging := false
var hurt_age := 99.0
var safe := 0.0                        # segundos em que não leva
var armor := 0.0                       # COURAÇA: não cambaleia e leva menos
var awake := false
var floaty := 0.0                      # suspensão temporária num remate ou perseguição
var _plant_launch := false             # trajetória de quem recebeu um golpe do Broto
var hit := {}
var route := ""
var idx := 0
var connected := false
var power := ""
var fired := 0
var jumps := 0
var spin := 0.0                        # a cambalhota no ar de quem leva
var held_by = null
var clip := ""
var clip_t := 0.0
var rate := 1.0
var _after_windup := 0.0
var juggled := 0
var _buf := {}
var _struck := false
var _tilt := 0.0
var _trail                            # objetos dos golpes, em fight_arts.gd
var _smear: Smear                     # arcos cor da armadura, no espaço do corpo
var _wake                             # trajetórias do próprio lutador
var flow                               # como se mexe: liga as poses umas às outras (fight_flow.gd)
var _deploy := 0.0
var _shots := 0
var _shot_in := 0.0
var aim := Vector3.ZERO                # onde nasce a planta de um golpe do BROTO
var _links: Array = []                  # os golpes que faltam a um assistente que veio continuar um combo
var _turned := {}                      # as direções (e a perseguição) já gastas neste combo
var _sown := false
var _away := false                     # a investida para trás (BROTO e FAÍSCA)
var _lift := 0.0                       # quanto vai acima do chão, em cima da raiz
var _garden = null
var sheathed := false                  # o FAÍSCA de katana na bainha: a fazer os selos, a entrar e a ganhar
var _kunai: Node3D                     # a que ele traz na mão esquerda
var _gone := false                     # neste golpe já desapareceu
var _bites := 0                        # os cortes que faltam do mesmo gesto
var blind := 0.0                       # segundos em que, na guarda, perdeu o rival de vista e não se vira para ele
var _side := 0.0                       # a investida dele de lado: o passo de sombra (-1, 1)
var _hops := 0
var _next_shade := 0.0
var _hush := 0.0                       # segundos sem arcos dos membros: mudou de pose sem ter feito o caminho
var _flip := [0.0, 99.0, 0.36]         # o salto mortal: voltas, há quanto tempo, quanto dura
var white := 0.0                       # segundos todo branco, depois de levar com uma lâmina
var swell := 0.0                       # quanto incha antes de rebentar
var _edge                              # o rasto da lâmina
var _form := 0.0                       # esticado (mais) ou agachado (menos), a balançar como uma mola
var _form_v := 0.0
var _kick := Vector3.ZERO              # o corpo fora do sítio: empurrado por um golpe, ou a ressaltar do que deu
var _kick_v := Vector3.ZERO
var _was_white := -1.0
var _both := 0.0                       # quanto a mão esquerda ampara a arma
var hang := 0.7                        # preso nas mãos de outro: quanto está deitado para trás
var _acts := 0                         # quantas vezes a arte deste golpe já saiu
var _miss := 99.0                      # quando acaba um agarrão que falhou
var blows := 0                          # quantos golpes já começou: diz a que golpe pertence o que ele traz na mão

func setup(p_game, p_id: int, p_team: int, p_slot: int, p_skin: int) -> void:
	game = p_game
	id = p_id
	team = p_team
	slot = p_slot
	name = "Lutador%d" % id
	pivot = Node3D.new()
	pivot.name = "Eixo"
	add_child(pivot)
	_wake = Wake.new()
	add_child(_wake)
	_trail = Trail.new()
	add_child(_trail)
	_edge = Edge.new()
	add_child(_edge)
	flow = Flow.new(self)
	dress(p_skin)
	visible = false

## Veste-se de uma skin (e muda de forma quando desperta).
func dress(p_skin: int) -> void:
	clear_trails()
	skin = p_skin
	broken = false
	if robot != null:
		game.reaper.recall(self)
	base = Rules.base_of(skin)
	kit = Rules.kit_of(skin)
	if robot != null:
		pivot.remove_child(robot)
		robot.queue_free()
	robot = Node3D.new()
	robot.name = "Body"
	pivot.add_child(robot)
	Robots.build(game, robot, skin, game.tone_of(team))
	motion = Motion.of(robot)
	motion.own = 1.0
	motion.snap = false                    # a passada contínua: a corrida da luta é a de fight_flow.gd
	motion.stage = _stage
	flow.reset()
	robot.scale = Vector3.ONE * Stature.scale_for(robot, TALL)
	big = clampf(Stature.head_box(robot).end.y * robot.scale.y / (Stature.BIT_HEAD * TALL / Stature.BIT_TALL), 0.8, 1.05)
	_deploy = 1.0 if blade() and not polearm() else 0.0
	robot.set_meta("deploy", _deploy)
	var own: String = String(Rules.FORMS[skin].tom) if Rules.FORMS.has(skin) else (String(game.Skins.CATALOG[skin].shot) if skin != Rules.DUMMY else "ffc42a")
	shot = Color(own) if own != "" else Color("5fe6ff")
	_smear = Smear.new()
	if gardener():
		_smear.tone = Color("ff9ccb", 0.75) if awake else Color("a6d64f", 0.66)
	elif ninja():
		_smear.tone = Color(shot.darkened(0.12), 0.68)
	_wake.paint(shot)
	_trail.paint(shot.lightened(0.15))
	_trail.width = 0.62 if blade() else 0.5
	if blade():
		_edge.paint(Steel.ramp(skin, shot))
		_edge.width = 0.58 if ninja() else (1.05 if scythe() else 0.78)
	for node in robot.find_children("*", "GeometryInstance3D", true, false):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if not game.shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if ninja():
		_kunai = game.Ninja.make(1.25)
		_kunai.name = "FlashKunai"
		motion._hand_l.add_child(_kunai)
		# Agarrada ao contrário, com a lâmina a sair do lado do dedo mindinho.
		_kunai.transform = Transform3D((Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.15)).scaled(Vector3.ONE * 1.25), Vector3(0.0, -0.095, -0.01))
	_light_armor()
	game.map.reflect(robot)
	game.Show.stage(self)

# ---- a luz da armadura. O rasto é independente da malha do robô.
const LIGHTS := """
uniform float clarao = 0.0;             // 1 = todo branco, no instante em que uma lâmina acerta
uniform vec3 orla : source_color = vec3(0.6, 0.95, 1.0);      // a borda do branco, na cor de quem bateu
uniform vec3 luz_borda : source_color = vec3(0.6, 0.82, 1.0);
uniform float chapa = 0.0;              // 1 = duas cores lisas, nas imagens de impacto (fight_show.gd)
uniform vec3 chapa_a : source_color = vec3(0.05, 0.04, 0.09);
uniform vec3 chapa_b : source_color = vec3(1.0, 0.95, 0.84);
"""
# No fim do sombreador: todo branco, com uma ponta de sombra para se ler o corpo.
const WHITE := """
	float de_frente = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float borda = 1.0 - de_frente;
	EMISSION += luz_borda * (0.25 * borda * borda * smoothstep(-0.45, 0.65, NORMAL.y));
	if (clarao > 0.001) {
		// Deixa ler as placas no clarão, com a cor da lâmina nos lados.
		ALBEDO *= 1.0 - 0.72 * clarao;
		EMISSION = mix(EMISSION, mix(orla * 0.55, vec3(0.94), smoothstep(0.14, 0.90, de_frente)), clarao);
		METALLIC *= 1.0 - clarao;
		SPECULAR *= 1.0 - clarao;
	}
	if (chapa > 0.5) {
		ALBEDO = vec3(0.0);
		METALLIC = 0.0;
		SPECULAR = 0.0;
		ROUGHNESS = 1.0;
		EMISSION = dot(normalize(NORMAL), normalize(vec3(-0.62, 0.70, 0.20))) > 0.62 ? chapa_b : chapa_a;
	}
"""
const WHITE_FLAT := """
	ALBEDO = mix(mix(ALBEDO, vec3(1.0), clarao), chapa_b, step(0.5, chapa));
"""
static var _armor_shaders := {}
var _skins: Array = []
var _drag := Vector3.ZERO

func _light_armor() -> void:
	_skins = []
	_drag = Vector3.ZERO
	_was_white = -1.0
	var own := {}
	for node in robot.find_children("*", "GeometryInstance3D", true, false):
		var mat: Material = node.material_override
		if not (mat is ShaderMaterial) or mat.shader == null or String(node.name) == "Smear":
			continue
		if not own.has(mat):
			var key: int = mat.shader.get_instance_id()
			if not _armor_shaders.has(key):
				var code: String = mat.shader.code
				var made := Shader.new()
				var flat := RegEx.create_from_string("render_mode[^;]*unshaded").search(code) != null
				made.code = _append(code, "void fragment()", WHITE_FLAT if flat else WHITE).replace("void fragment() {", LIGHTS + "void fragment() {")
				_armor_shaders[key] = made
			var copy: ShaderMaterial = mat.duplicate()
			copy.shader = _armor_shaders[key]
			copy.set_shader_parameter("luz_borda", shot.lerp(Color("bfe4ff"), 0.55))
			own[mat] = copy
			_skins.append(copy)
		node.material_override = own[mat]

## Junta `more` mesmo antes de fechar a função que começa em `head`.
static func _append(code: String, head: String, more: String) -> String:
	var from := code.find(head)
	var k := code.find("{", from)
	if from < 0 or k < 0:
		return code
	var deep := 0
	while k >= 0:
		var opens := code.find("{", k)
		var shuts := code.find("}", k)
		if shuts < 0:
			return code
		if opens >= 0 and opens < shuts:
			deep += 1
			k = opens + 1
		else:
			deep -= 1
			if deep == 0:
				return code.substr(0, shuts) + more + code.substr(shuts)
			k = shuts + 1
	return code

## Fica todo branco durante `seconds` do combate (com o mundo parado o tempo não conta), com a borda na cor de quem bateu.
func blaze(seconds: float, rim: Color) -> void:
	white = seconds
	for mat in _skins:
		mat.set_shader_parameter("orla", rim)

## Pinta o corpo de duas cores lisas, `dark` e, onde a luz bate, `light`: as silhuetas das imagens de impacto.
func plate(dark: Color, light: Color, on: bool) -> void:
	for mat in _skins:
		mat.set_shader_parameter("chapa", 1.0 if on else 0.0)
		if on:
			mat.set_shader_parameter("chapa_a", dark)
			mat.set_shader_parameter("chapa_b", light)

## Um golpe mexe com o corpo: `push` atira-o para fora do sítio, `tall` estica-o (e volta, com balanço).
func jolt(push: Vector3, tall: float) -> void:
	_kick_v += push
	_form_v += tall

func _bounce(dt: float) -> void:
	white = maxf(white - dt, 0.0)
	# Quem vai dar um golpe de lâmina agacha-se antes e estica-se no golpe.
	var want := 0.0
	if state == "ataque" and blade() and Fight.CLIPS.has(clip):
		var at := hit_at()
		var much: float = 1.0 if hit.get("forte", false) else 0.7
		if clip_t < at * 0.55:
			want = -0.15 * much
		elif clip_t < at + 0.05:
			want = 0.13 * much
	var left := dt
	while left > 0.0:
		var d := minf(left, 0.010)
		left -= d
		_form_v += (-560.0 * (_form - want) - 21.0 * _form_v) * d
		_form += _form_v * d
		_kick_v += (-250.0 * _kick - 23.0 * _kick_v) * d
		_kick += _kick_v * d
	_form = clampf(_form, -0.24, 0.24)
	_kick = _kick.limit_length(0.6)

## Uma mudança instantânea nunca deve ligar duas posições do lutador.
func clear_trails() -> void:
	_drag = Vector3.ZERO
	if _smear != null:
		_smear.forget()
	_wake.clear()
	_edge.clear()
	_trail.clear()

## Quanto ar desloca o corpo, sem esticar as juntas da armadura.
func _blur(dt: float) -> void:
	var speed := vel.length()
	var much := 0.0
	match state:
		"investida":
			much = 0.032
		"voa":
			much = 0.024 * smoothstep(7.0, 15.0, speed)
		"ataque":
			much = 0.025 * smoothstep(6.0, 14.0, speed)
		"salto":
			much = 0.022 * smoothstep(7.0, 10.0, speed)
		"livre":
			much = lerpf(0.012, 0.022, flow.rush) * smoothstep(5.0, 8.0, speed)
	var want := (-vel * much).limit_length(0.70)
	var rate := 41.6 if want.length_squared() > _drag.length_squared() else 13.4
	_drag = _drag.lerp(want, 1.0 - exp(-dt * rate))
	if game.frozen():
		_drag *= exp(-game.beat * 26.0)            # parados no choque, os corpos ficam nítidos: os riscos são os do ar
	var lit := smoothstep(0.0, 0.036, white)
	if lit != _was_white:
		for mat in _skins:
			mat.set_shader_parameter("clarao", lit)
		_was_white = lit

func blade() -> bool:
	return kit.escola in ["lamina", "ninja", "trovao", "foice", "vazio", "cavaleiro", "lanceiro", "mare"]

## O REI DOS MARES: a lâmina é um tridente que traz na mão (forms/form_9.gd); o braço não se transforma.
func polearm() -> bool:
	return kit.escola == "mare"

## O ECLIPSE RUBRO: a foice é larga, apanha de longe e puxa (fight_reaper.gd).
func scythe() -> bool:
	return kit.escola == "foice"

## O FAÍSCA: só bate de perto, mas está sempre noutro sítio (fight_ninja.gd).
func ninja() -> bool:
	return kit.escola in ["ninja", "trovao"]

## O BROTO: rege as plantas em vez de bater com as mãos.
func gardener() -> bool:
	return kit.escola in ["jardim", "florido"]

## De quão longe este começa a bater.
func reach() -> float:
	return float(kit.get("alcance", 9.4 if gardener() else (3.4 if ninja() or scythe() else 2.6)))

# ---- perguntas

func foe():
	return game.leader(1 - team)

func grounded() -> bool:
	return position.y <= 0.02 and vel.y <= 0.0

func chest() -> Vector3:
	return global_position + Vector3(0, 1.15 * big, 0)

func eye() -> Vector3:
	return global_position + Vector3(0, 1.6 * big, 0)

func ahead() -> Vector3:
	return Basis(Vector3.UP, yaw) * Vector3.FORWARD

func aim_way() -> Vector3:
	var to: Vector3 = foe().chest() - chest()
	return to.normalized() if to.length() > 0.1 else ahead()

func look_basis() -> Basis:
	var way := aim_way()
	return Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.RIGHT)

func mouth() -> Vector3:
	var flash: Node3D = robot.get_node_or_null("Gun/Flash")
	return flash.global_position if flash != null else chest() + ahead() * 0.7

func far() -> float:
	var d: Vector3 = foe().position - position
	return Vector2(d.x, d.z).length()

func busy() -> bool:
	return not state in ["livre", "salto", "guarda", "energia"]

func down() -> bool:
	return state in ["voa", "chao", "levanta", "atingido", "quebrada", "preso"]

## Nas mãos de quem o agarrou.
func held() -> bool:
	return state == "preso" and game.arts.held(self)

func pace() -> float:
	var base_rate := float(kit.get("ritmo_ataque", kit.ritmo)) if state == "ataque" else float(kit.ritmo)
	if state == "ataque" and route == "base" and not Rules.OWN.has(skin):
		base_rate = float(kit.ritmo_base)
	return base_rate * (1.12 if awake else 1.0)

# ---- os botões

func press(what: String) -> void:
	# Um toque novo ao levantar fica guardado até ao primeiro instante livre.
	if state in ["chao", "levanta"] and what in ["salto", "ataque"]:
		_buf[what] = Rules.QUICK_RISE + Rules.RISE_TIME + 0.10
	else:
		_buf[what] = BUFFER
	if what == "ataque" and game.lock.on():
		game.lock.tap(team)
	if trapped():
		_escape(what)

## A levar, ou nas mãos de quem o agarrou: é quando pode fugir.
func trapped() -> bool:
	return held() or state in ["atingido", "voa"] and hurt_age < 1.4

## GUARDA troca de sítio, ENERGIA rebenta e atira o rival para longe. Devolve se fugiu.
func _escape(what: String) -> bool:
	if what == "guarda" and game.swap(self) or what == "energia" and game.break_free(self):
		_buf[what] = 0.0
		return true
	return false

func take(what: String) -> bool:
	if float(_buf.get(what, 0.0)) > 0.0:
		_buf[what] = 0.0
		return true
	return false

func wants(what: String) -> bool:
	return float(_buf.get(what, 0.0)) > 0.0

func forget() -> void:
	_buf = {}
	go = Vector3.ZERO
	lean = Vector2.ZERO
	guarding = false
	charging = false

# ---- os estados

func enter(what: String) -> void:
	_plant_launch = false
	if what in ["fora", "chao", "preso", "atingido", "voa", "quebrada", "vence", "entra"]:
		clear_trails()
	# Se o próximo golpe ou uma pancada interrompe o mortal, a pose nova
	# parte da inclinação que já se via, em vez de saltar para a vertical.
	if (state == "ataque" and hit.has("mortal")) or (ninja() and what in ["voa", "chao", "preso", "quebrada"]):
		_tilt = wrapf(_tilt + _somersault(), -PI, PI)
		_flip[1] = 99.0
	if gardener() and what != state:
		_leave_plants(what)
	if awake and what != state and "guarda" in [state, what] and game.forms.mod(self) != null:
		game.forms.mod(self).shield(self, what == "guarda")
	if ninja():
		if state == "energia" and what != state:
			game.ninja.seals(self, false)
		sheathed = what in ["energia", "entra", "vence"] and kit.escola == "ninja"
	state = what
	t = 0.0
	if what != "ataque":
		hit = {}

## O que estava a crescer à volta do BROTO recolhe quando ele muda de estado: a raiz em que ia, o botão, o canteiro.
func _leave_plants(next: String) -> void:
	if game.flora == null:
		return
	if state == "investida":
		game.flora.ride(self, false)
	if state == "guarda" or next == "guarda":
		game.flora.bud(self, next == "guarda")
	if _garden != null:
		_garden.stay = false
		_garden = null

func play(name_: String, speed := 1.0, fade := 0.06) -> void:
	if state == "ataque":
		_trail.clear()
	clip = String(Fight.AS_SCYTHE.get(name_, name_)) if scythe() else name_
	clip_t = 0.0
	rate = speed
	_after_windup = 0.0
	flow.cut(fade, float(Fight.CLIPS[clip].get("hit", 0.0)) / maxf(speed, 0.1) if Fight.CLIPS.has(clip) else 0.0)

func stop_clip(fade := 0.12) -> void:
	if clip != "":
		play("", 1.0, fade)

func loose() -> void:
	enter("livre" if grounded() else "salto")
	floaty = 0.0
	stop_clip()

func face(point: Vector3, dt := 1.0, quick := 60.0) -> void:
	var to := point - position
	if Vector2(to.x, to.z).length() > 0.05:
		yaw = lerp_angle(yaw, atan2(-to.x, -to.z), minf(quick * dt, 1.0))

func place(at: Vector3, look: Vector3) -> void:
	clear_trails()
	_hush = 0.0
	white = 0.0
	swell = 0.0
	_form = 0.0
	_form_v = 0.0
	_kick = Vector3.ZERO
	_kick_v = Vector3.ZERO
	flow.reset()
	position = at
	vel = Vector3.ZERO
	yaw = 0.0
	face(look)
	spin = 0.0
	juggled = 0
	jumps = 0
	blind = 0.0
	_shot_in = 0.0
	_struck = false
	connected = false
	safe = 0.0
	armor = 0.0
	floaty = 0.0
	hurt_age = 99.0
	_flip[1] = 99.0
	visible = true
	forget()
	loose()
	_tilt = 0.0

func tick(dt: float) -> void:
	if state == "fora":
		return
	t += dt
	hurt_age += dt
	blind = maxf(blind - dt, 0.0)
	safe = maxf(safe - dt, 0.0)
	armor = maxf(armor - dt, 0.0)
	_shot_in = maxf(_shot_in - dt, 0.0)
	for key in _buf:
		_buf[key] = maxf(float(_buf[key]) - dt, 0.0)
	if clip != "":
		clip_t += dt * rate
		if _after_windup > 0.0 and clip_t >= hit_at():
			# Só o balanço abranda. A recuperação e as rajadas ficam à velocidade própria.
			clip_t = hit_at() + (clip_t - hit_at()) * _after_windup / rate
			rate = _after_windup
			_after_windup = 0.0
	if hurt_age < Rules.REFLEX and trapped():
		# Quem carregou um instante antes de levar também foge.
		for what in ["guarda", "energia"]:
			if float(_buf.get(what, 0.0)) > BUFFER - Rules.REFLEX and _escape(what):
				break
	match state:
		"livre", "salto":
			_free_move(dt)
		"ataque":
			_attacking(dt)
		"investida":
			_dashing(dt)
		"disparo":
			_shooting(dt)
		"guarda":
			_guarding(dt)
		"energia":
			_charging(dt)
		"abilidade", "apoio":
			_powering(dt)
		"atingido":
			_slow(dt, 5.5)
			if t >= stun:
				# Uma defesa perfeita interrompe o apoio antes da saída habitual.
				if game.leader(team) == self:
					loose()
				else:
					game.support_done(self)
		"quebrada":
			_slow(dt, 6.0)
			motion.stun = move_toward(motion.stun, 1.0, dt * 6.0)
			if t >= stun:
				loose()
		"voa":
			if hurt_age > (0.50 if _plant_launch else Rules.AIR_BACK) and position.y > 0.5 and take("salto"):
				_upright()
		"perdido":
			_slow(dt, 8.0)
			if t >= stun:
				loose()
		"solta":
			_slow(dt, 6.0)
			if t > 0.36:
				loose()
		"chao":
			_slow(dt, 7.0)
			var quick: bool = go.length() > 0.2 or guarding or wants("salto") or wants("ataque") or game.leader(team) != self
			if t >= (Rules.QUICK_RISE if quick else Rules.DOWN_TIME):
				enter("levanta")
				play("levanta", float(Fight.CLIPS.levanta.len) / Rules.RISE_TIME, 0.055)
				safe = Rules.RISE_TIME + 0.14
		"levanta":
			_slow(dt, 9.0)
			if t >= Rules.RISE_TIME:
				_calm_down()
				loose()
		"esquiva":
			if t > 0.30:
				loose()
		"entra", "sai", "vence", "perde", "preso", "ult":
			pass
	if state != "quebrada":
		motion.stun = move_toward(motion.stun, 0.0, dt * 5.0)
	_travel(dt)

func _slow(dt: float, much: float) -> void:
	var k := exp(-much * dt)
	vel.x *= k
	vel.z *= k

func prepare_guard() -> void:
	if state != "livre" or not grounded() or not guarding:
		return
	take("guarda")
	enter("guarda")
	pricks = 0.0
	play({"jardim": "bloqueia_flor", "florido": "bloqueia_florido", "ninja": "bloqueia_ninja", "trovao": "bloqueia_trovao", "mare": "bloqueia_mare"}.get(kit.escola, "bloqueia_lamina" if blade() else "bloqueia"), 1.0, 0.04)

func _free_move(dt: float) -> void:
	var enemy = foe()
	var ground := grounded()
	if ground and state == "salto" and t > 0.08:
		enter("livre")
		jumps = 0
	elif not ground and state == "livre":
		enter("salto")
	# Pela ordem de quem tem mais pressa.
	if take("ult") and game.start_ult(self):
		return
	if take("a") and game.start_power(self, kit.a):
		return
	if take("b") and game.start_power(self, kit.b):
		return
	if take("investida") and dash():
		return
	if take("salto") and jump():
		return
	if take("ataque"):
		start_attack("base" if ground else "ar", 0)
		return
	if _shot_in <= 0.0 and take("disparo"):
		# Um golpe anterior pode ter acertado ou sido interrompido. O tiro é novo.
		_struck = false
		_shots = 0
		enter("disparo")
		play(_shot_clip(), 1.25 * pace(), 0.05)
		return
	if ground and guarding:
		prepare_guard()
		return
	if ground and charging:
		enter("energia")
		play({"jardim": "energia_flor", "florido": "energia_flor", "ninja": "nin_selos", "trovao": "energia_trovao", "mare": "energia_mare"}.get(kit.escola, "energia"), 1.0, 0.10)
		game.charge_starts(self)
		return
	var most: float = float(kit.vel) * (1.12 if awake else 1.0)
	# Ao longe corre para onde vai; ao perto não tira os olhos do rival, e anda à volta dele com mais cuidado.
	var gap := far()
	var want := go.limit_length(1.0) * most * lerpf(0.74, 1.0, smoothstep(2.6, 5.0, gap))
	var grip := 18.0
	if ground:
		# Arranca com força, e quando larga a alavanca a correr trava em meio passo, a escorregar.
		grip = 54.0 if go.length() > 0.15 else (30.0 if flow.skid > 0.0 else 46.0)
	var now := Vector2(vel.x, vel.z).move_toward(Vector2(want.x, want.z), grip * dt)
	vel.x = now.x
	vel.z = now.y
	if go.length() > 0.15 and gap > 3.6 and ground:
		var turn := atan2(-go.x, -go.z)
		yaw = lerp_angle(yaw, turn, minf(12.0 * dt, 1.0))
	else:
		face(enemy.position, dt, 14.0)

func jump() -> bool:
	if jumps >= 2:
		return false
	jumps += 1
	vel.y = Rules.JUMP * (1.0 if jumps == 1 else 0.92)
	var run := go.limit_length(1.0) * float(kit.vel)
	vel.x = lerpf(vel.x, run.x, 0.6)
	vel.z = lerpf(vel.z, run.z, 0.6)
	enter("salto")
	position.y = maxf(position.y, 0.03)
	stop_clip(0.06)
	game.jumped(self, jumps == 2)
	if gardener() and jumps == 2:
		game.flora.spin(self)
	if ninja() and jumps == 2:
		_flip = [-1.0, 0.0, 0.36]
	return true

func dash() -> bool:
	if not game.spend(team, Rules.DASH_COST):
		return false
	_away = (gardener() or ninja()) and lean.y < -0.35
	_side = signf(lean.x) if ninja() and not _away and absf(lean.x) > 0.55 and far() < 7.5 else 0.0
	_hops = 0
	_next_shade = 0.0
	enter("investida")
	play("surfa" if gardener() else ("nin_mortal" if ninja() and _away else "investida"), 1.0, 0.05)
	if ninja() and _away:
		_flip = [1.0, 0.0, 0.36]
		vel.y = 6.0
		position.y = maxf(position.y, 0.03)
		safe = 0.12
	game.dashed(self)
	return true

func _dashing(dt: float) -> void:
	var enemy = foe()
	face(enemy.position)
	var to: Vector3 = enemy.position - position
	var gap := Vector2(to.x, to.z).length()
	var way := to.normalized()
	if _away:
		# Com a alavanca para trás, o BROTO foge a surfar.
		var out := -Vector3(way.x, 0, way.z).normalized()
		var edge := Vector2(position.x, position.z)
		if ninja():
			_backflip(out, dt)
			return
		if edge.length() > game.map.radius - 3.0:
			var round := Vector3(-edge.y, 0, edge.x).normalized()
			out = (out + round * (3.0 if round.dot(out) >= 0.0 else -3.0)).normalized()
		vel = out * 16.0 + Vector3.UP * vel.y
		if take("salto") and jump():
			return
		if t > 0.18 and wants("ataque") or t > 0.34 or gap > 10.5:
			vel *= 0.35
			loose()
		return
	if ninja():
		_shadow_dash(dt, enemy, to, gap, way)
		return
	vel = way * Rules.DASH * (1.12 if awake else 1.0) * lerpf(0.35, 1.0, smoothstep(0.0, 0.11, t))
	if absf(to.y) < 0.4:
		vel.y = 0.0
	if grounded():
		_next_shade -= dt
		if _next_shade <= 0.0:
			_next_shade = 0.07
			game.skimmed(self)
	if take("salto") and jumps < 2:
		vel *= 0.4
		jump()
		return
	if gap < 1.9 and absf(to.y) < 1.6:
		vel = way * 5.0
		if enemy.state == "investida":
			if not game.lock.meet(self, enemy):
				game.clash(self, enemy)
		elif wants("ataque") or game.brain_of(team) == null:
			# O golpe da investida sai sozinho: quem investe quer bater.
			take("ataque")
			start_attack("choque", 0)
		else:
			loose()
	elif t > 1.0:
		loose()

## O mortal para trás do FAÍSCA: a meio, três kunais.
func _backflip(out: Vector3, dt: float) -> void:
	vel.x = out.x * 13.0
	vel.z = out.z * 13.0
	if _hops == 0 and t > 0.15:
		_hops = 1
		game.ninja.scatter(self)
	if t > 0.36 and (grounded() or t > 0.6):
		vel *= 0.3
		loose()

## A investida dele: aos ziguezagues, a deixar sombras, e passa pelo rival a cortar. Com a alavanca de lado, dois passos de sombra
## põem-no nas costas do rival.
func _shadow_dash(dt: float, enemy, to: Vector3, gap: float, way: Vector3) -> void:
	var flat := Vector3(way.x, 0, way.z).normalized() if gap > 0.05 else ahead()
	if _side != 0.0:
		vel = Vector3.ZERO
		if _hops == 0 and t > 0.02:
			_hops = 1
			enemy.blind = 0.36
			game.ninja.vanish(self, enemy.position + flat.cross(Vector3.UP) * _side * 2.2 - flat * 0.2, enemy.position, 0.8)
		elif _hops == 1 and t > 0.10:
			_hops = 2
			game.ninja.vanish(self, enemy.position + flat.cross(Vector3.UP) * _side * -0.4 - (enemy.ahead() as Vector3) * 1.6, enemy.position, 0.8)
		elif _hops == 2 and t > 0.15:
			var go_on := wants("ataque")
			loose()
			if go_on:
				take("ataque")
				start_attack("base", 0)
		return
	vel = way * Rules.DASH * 1.18 * (1.12 if awake else 1.0)
	if gap > 4.2:
		vel += flat.cross(Vector3.UP) * cos(t * 30.0) * 15.0 * (1.0 if id % 2 == 0 else -1.0)
	if absf(to.y) < 0.4:
		vel.y = 0.0
	_next_shade -= dt
	if _next_shade <= 0.0:
		_next_shade = 0.055
		game.ninja.shade(self, 0.20, 0.8)
	if take("salto") and jumps < 2:
		vel *= 0.4
		jump()
		return
	if gap < 3.0 and absf(to.y) < 1.6:
		vel = way * 5.0
		if enemy.state == "investida" and not enemy._away:
			if not game.lock.meet(self, enemy):
				game.clash(self, enemy)
		elif wants("ataque") or game.brain_of(team) == null:
			take("ataque")
			start_attack("choque", 0)
		else:
			loose()
	elif t > 1.0:
		loose()

# ---- os golpes

func start_attack(p_route: String, p_idx: int) -> void:
	if game.sides[team].combo == 0:
		_turned = {}
	route = p_route
	idx = p_idx
	if route == "base" and idx == 0 and kit.has("perto") and far() < 2.7 and foe().position.y < 1.6:
		route = "perto"                       # quem lhe chega ao pé é soprado para longe
	var key: String = kit.choque if route == "choque" else kit[route][idx]
	enter("ataque")
	hit = Rules.HITS[key]
	connected = false
	_struck = false
	_sown = false
	_gone = false
	_bites = 0
	_acts = 0
	_miss = 99.0
	blows += 1
	face(foe().position)
	var speed := pace() * (1.0 if not hit.get("forte", false) else 0.94)
	play(hit.clip, speed, 0.045)
	if idx == 0 and route in ["base", "perto", "choque"] and game.sides[team].combo == 0 and hit_at() > 0.0 and hit_at() < speed * Rules.OPENING:
		_after_windup = speed
		rate = hit_at() / Rules.OPENING
	if hit.clip == "foi_sentenca":
		game.reaper.moonrise(self)
	if scythe() and not hit.has("lanca"):
		game.reaper.recall(self)
	if blade() and hit.get("forte", false) and hit_at() > 0.16:
		game.grand.glint(func() -> Vector3: return limb_ends("r")[1], shot.lightened(0.15))
	if gardener() and route == "ar":
		floaty = 0.5
	if hit.has("prepara"):
		game.arts.act(hit.prepara, [self, hit, hit_at() / rate])
	game.swung(self, hit)

## O rival foi pelos ares: corre atrás dele e apanha-o antes de cair, uma vez por combo.
func _chase() -> bool:
	var enemy = foe()
	if _turned.has("corre") or enemy.state != "voa" or enemy.safe > 0.0 or not dash():
		return false
	_turned["corre"] = true
	_away = false
	_side = 0.0
	_buf["ataque"] = 1.0
	enemy.floaty = maxf(enemy.floaty, 0.14)
	enemy.vel.y = maxf(enemy.vel.y, 5.3)
	game.chased(self)
	return true

## O REMATE: vira as costas ao rival e faz o seu sinal (fight_marks.gd).
func finisher() -> bool:
	if not game.marks.ready(self):
		return false
	enter("ataque")
	route = "remate"
	idx = 0
	hit = {"clip": game.marks.SIGN[kit.escola], "tipo": "medio", "dano": 0.0, "alcance": 99.0, "avanca": 0.0, "remate": true}
	connected = false
	_struck = false
	_bites = 0
	blows += 1
	_buf = {}
	face(foe().position)
	play(hit.clip, 1.0, 0.07)
	game.marks.begin(self, hit_at())
	return true

func hit_at() -> float:
	return float(Fight.CLIPS[clip].get("hit", 0.1)) if Fight.CLIPS.has(clip) else 0.1

func _attacking(dt: float) -> void:
	var enemy = foe()
	var at := hit_at()
	var to: Vector3 = enemy.position - position
	var gap := Vector2(to.x, to.z).length()
	var way := Vector3(to.x, 0, to.z).normalized()
	if hit.has("remate"):
		_slow(dt, 14.0)
		if not _struck and clip_t >= at:
			_struck = true
			sheathed = ninja()
			connected = game.marks.fire(self)
		if clip_t >= float(Fight.CLIPS[clip].len):
			loose()
		return
	if hit.has("planta"):
		_sowing(dt, enemy, at)
		return
	if hit.has("lanca"):
		# A foice atirada: quem bate é ela.
		face(enemy.position, dt, 14.0)
		_slow(dt, 9.0)
		if not _struck and clip_t >= at:
			_struck = true
			connected = true
			game.reaper.throw(self, hit)
		_follow_up(at + 0.42)
		return
	if _miss < 99.0:
		# Agarrou o ar: fica um instante desequilibrado.
		_slow(dt, 9.0)
		if t > _miss:
			loose()
		return
	if hit.has("some") and not _gone and clip_t >= at - (0.155 if hit.some == "cima" else 0.09):
		_gone = true
		if gap < 7.0 and enemy.state != "preso":
			_out_of_nowhere(enemy, way, at)
			to = enemy.position - position
			gap = Vector2(to.x, to.z).length()
			way = Vector3(to.x, 0, to.z).normalized() if gap > 0.05 else ahead()
	if clip_t < at:
		face(enemy.position, dt, 22.0)
		# Uma corridinha até ficar à distância certa: um soco a dois passos ainda chega.
		var left := maxf((at - clip_t) / rate, 0.02)
		var want := 0.0
		if gap < 5.2:
			# Um bote: quase não anda no balanço e larga-se todo no fim.
			want = clampf((gap - float(hit.alcance) * 0.62) / left * Flow.lunge(clip_t / at), -2.0, 32.0 if ninja() else 23.0)
		else:
			want = float(hit.avanca)
		vel.x = way.x * want
		vel.z = way.z * want
		if route == "ar" and not grounded() and gap < 5.2:
			if hit.get("some", "") == "cima" and _gone:
				vel.y = clampf((to.y + 0.7) / left, -22.0, 0.0)
			elif absf(to.y) < 3.0 and not enemy.grounded():
				# Acompanhar o arco do adversário sem o fixar à altura do golpe.
				var target := clampf(enemy.vel.y + to.y * 6.0, -14.0, 10.0)
				vel.y = move_toward(vel.y, target, 48.0 * dt)
			elif enemy.grounded() and to.y < -0.5:
				vel.y = move_toward(vel.y, minf(vel.y, maxf(-11.0, (to.y + 0.5) / left)), 36.0 * dt)
	else:
		_slow(dt, 15.0 if grounded() else 11.0)
	var mine: Dictionary = hit                   # se um golpe acabar a ronda, `hit` já é outro
	if not _struck and clip_t >= at:
		# A janela em que o golpe fere.
		if _touches(enemy, 0.35, 1.8):
			_struck = true
			var got: String = game.strike(self, enemy, mine)
			connected = got in ["acerta", "defende"]
			_art(mine, 0, enemy, way, got)
			if got != "nada":
				_after_hit(enemy, way, got, mine)
			if scythe():
				if mine.has("puxa") and got == "acerta":
					game.reaper.pulled(self, enemy)
				elif mine.clip in ["foi_lua", "foi_crava", "foi_ar_cai"] and position.y < 1.2:
					game.reaper.planted(self, 1.2 if mine.clip == "foi_crava" else 0.8)
		else:
			_art(mine, 0, enemy, way, "")
			if clip_t > at + 0.07:
				_struck = true
				if mine.has("arte"):
					_bites = int(mine.get("vezes", 1)) - 1      # uma rajada que falha sai na mesma
				if mine.has("agarra"):
					# De mãos vazias: não faz a cena toda sozinho.
					_miss = t + 0.34
					play("", 1.0, 0.24)
					return
	elif _bites > 0 and clip_t >= at + float(mine.cada) * (int(mine.vezes) - _bites):
		_bites -= 1
		var one: Dictionary = mine.merged(mine.ultimo, true) if _bites == 0 and mine.has("ultimo") else mine
		var got: String = game.strike(self, enemy, one) if _touches(enemy, 0.5, 2.0) else ""
		if got == "acerta":
			connected = true
			_air_impact(enemy, one)
		elif got in ["perfeita", "quebra"]:
			_bites = 0
		_art(one, int(mine.vezes) - 1 - _bites, enemy, way, got)
	if state != "ataque" or hit != mine:
		return
	if mine.has("agarra"):
		if clip_t >= float(mine.agarra) and not game.arts.holding(self).is_empty():
			connected = game.arts.finish(self) == "acerta"
		_follow_up(float(mine.agarra) if connected else at)
		return
	_follow_up(at + float(mine.get("cada", 0.0)) * (int(mine.get("vezes", 1)) - 1))

## O golpe chega ao rival? Com `raio`, conta a distância ao sítio onde cai (aim), não a quem o deu.
func _touches(enemy, more: float, high: float) -> bool:
	if hit.has("raio"):
		return Vector2(enemy.position.x - aim.x, enemy.position.z - aim.z).length() < float(hit.raio) and enemy.position.y < high
	return far() < float(hit.alcance) + more and absf(enemy.position.y - position.y) < high

## O que o golpe faz para lá do murro, uma vez por pancada.
func _art(h: Dictionary, n: int, enemy, way: Vector3, got: String) -> void:
	if _acts > n:
		return
	_acts = n + 1
	if h.has("coice"):
		vel -= way * float(h.coice)
	if h.has("arte") and not h.has("agarra"):
		game.arts.act(h.arte, [self, enemy, way, got if got != "nada" else "", h, n])

## O FAÍSCA já não está ali: aparece nas costas do rival, ao lado dele ou por cima.
func _out_of_nowhere(enemy, way: Vector3, at: float) -> void:
	var spot: Vector3 = enemy.position + way * 1.55
	match String(hit.some):
		"atras":
			spot = enemy.position - (enemy.ahead() as Vector3) * 1.55
			if spot.distance_to(position) < 1.6:
				spot = enemy.position + way * 1.55      # já lá estava: passa para o outro lado
		"lado":
			spot = enemy.position - way.rotated(Vector3.UP, -1.75 if lean.x >= 0.0 else 1.75) * 2.0
		"cima":
			spot = enemy.position - way * 0.75
	spot.y = maxf(enemy.position.y, 0.0) if hit.some != "cima" else enemy.position.y + 2.5
	game.ninja.vanish(self, spot, enemy.position)
	game.eye.whip((spot - position).limit_length(0.6))
	if hit.some == "cima":
		var left := maxf((at - clip_t) / rate, 0.04)
		vel.y = -(2.5 if enemy.position.y < 0.6 else 1.8) / left

## O impulso pertence ao contacto, não ao botão. Um golpe falhado continua a cair.
func _air_impact(enemy, blow: Dictionary) -> void:
	if route != "ar" or grounded() or enemy.state != "voa":
		return
	if blow.tipo == "ar" and enemy.vel.y > 0.0:
		vel.y = clampf(enemy.vel.y + (enemy.position.y - position.y) * 2.5, 0.0, 5.4)
	elif blow.tipo == "cai":
		vel.y = minf(vel.y, -6.5)

## Depois de tocar: as pancadas que faltam, os clones, agarrar, atravessar o rival e o golpe que só se sente depois.
func _after_hit(enemy, way: Vector3, got: String, mine: Dictionary) -> void:
	_bites = int(mine.get("vezes", 1)) - 1
	if got in ["perfeita", "quebra"]:
		_bites = 0
		return
	if mine.get("clones", false):
		game.ninja.clones(self, enemy)
	if got != "acerta":
		return
	_air_impact(enemy, mine)
	if mine.has("agarra"):
		if enemy.state in ["atingido", "voa"]:          # quem tem a couraça não se deixa agarrar
			game.arts.grab(self, enemy, mine)
		return
	if mine.has("passa"):
		var was: Vector3 = position
		position = game.map.near(enemy.position + way * float(mine.passa)) + Vector3(0, position.y, 0)
		clear_trails()
		if blade() and not polearm():
			game.ninja.shade(self, 0.22, 0.9)
			game.look.bolts.stroke([was + Vector3(0, 1.0, 0), position + Vector3(0, 1.0, 0)], 0.06, shot, 0.22, 0.12)
			game.ninja.slash(enemy.chest(), way.rotated(Vector3.UP, 0.5), shot, 1.5, 0.16)
		else:
			face(enemy.position)
			game.fx.smoke(was.lerp(position, 0.5) + Vector3(0, 0.15, 0), Color("e6dfd2"), 10, 0.8, 0.6, 1.0, 0.2)
	if mine.has("fim"):
		var last: Dictionary = {"tom": shot, "forte": true, "lamina": blade()}
		last.merge(mine.fim, true)
		game.arts.later(float(last.espera), func() -> void:
			if enemy == game.leader(enemy.team) and self == game.leader(team) and enemy.state in ["atingido", "voa"]:
				var done: String = game.strike(self, enemy, last)
				if last.has("arte"):
					game.arts.act(last.arte, [self, enemy, ahead(), done, last, 0])
				elif done == "acerta" and blade():
					var over: Vector3 = (enemy.position - position) * Vector3(1, 0, 1)
					for a in [0.35, -0.8]:
						game.ninja.slash(enemy.chest(), over.normalized().rotated(Vector3.UP, 1.4 + a), shot, 2.6, 0.24))

## Um golpe do BROTO: não sai do sítio. Rege, e a planta nasce onde o rival vai estar; se ele sair dali a tempo, falha.
func _sowing(dt: float, enemy, at: float) -> void:
	_slow(dt, 9.0)
	if route == "ar":
		floaty = 0.25                            # paira enquanto rege
		vel.y = maxf(vel.y, -1.2)
	var to: Vector3 = enemy.position - position
	var way := Vector3(to.x, 0, to.z).normalized() if Vector2(to.x, to.z).length() > 0.05 else ahead()
	if not _sown:
		face(enemy.position, dt, 26.0)
		if clip_t >= at - float(hit.cresce) * rate:
			_sown = true
			aim = enemy.position + Vector3(enemy.vel.x, 0, enemy.vel.z) * 0.06
			if Vector2(aim.x - position.x, aim.z - position.z).length() > float(hit.alcance):
				aim = position + way * float(hit.alcance) + Vector3(0, aim.y - position.y, 0)
			game.flora.cast(self, hit.planta, aim, way)
	if not _struck and clip_t >= at:
		_struck = true
		var gap := Vector2(enemy.position.x - aim.x, enemy.position.z - aim.z).length()
		if gap < float(hit.raio) and enemy.position.y < float(hit.get("alto", 2.4)):
			connected = game.sown(self, enemy, hit) in ["acerta", "defende"]
	if state == "ataque":
		_follow_up(at)

## Depois do golpe: se acertou, o que vem a seguir; se não, a recuperação.
func _follow_up(at: float) -> void:
	var ready := at + (Rules.LINK_DELAY if connected else 0.17)
	if clip_t >= ready:
		if connected:
			# Depois de acertar, um golpe pode passar a uma abilidade, à ultimate, a uma investida ou a um salto.
			if take("ult") and game.start_ult(self):
				return
			if take("remate") and finisher():
				return
			if take("a") and game.start_power(self, kit.a):
				return
			if take("b") and game.start_power(self, kit.b):
				return
			if take("investida") and dash():
				return
			if take("salto") and jump():
				return
		if wants("ataque") and _next():
			return
	if clip_t >= float(Fight.CLIPS[clip].len):
		loose()

func _next() -> bool:
	take("ataque")
	if route == "choque":
		start_attack("base", 1 if kit.base.size() > 1 else 0)
		return true
	if route == "raio" and not connected:
		return false
	if route in ["perto", "costas"]:
		start_attack("base", 0)
		return true
	if hit.tipo == "lanca" and connected and (gardener() or (foe().state == "voa" and foe().vel.y > 0.0)):
		# Lançado para o ar: salta atrás dele.
		var enemy = foe()
		vel.y = 9.5 if gardener() else 10.7
		position.y = maxf(position.y, 0.05)
		jumps = 2
		face(enemy.position)
		start_attack("ar", 0)
		game.chased(self)
		return true
	var list: Array = kit[route] if route != "choque" else []
	if route == "base" and idx >= 1 or route in ["baixo", "lado"]:
		# Cada direção vale uma vez por combo; depois de uma, o ATAQUE volta à sequência.
		var turn := ""
		if lean.y > 0.55:
			turn = "cima"
		elif lean.y < -0.55:
			turn = "baixo"
		elif absf(lean.x) > 0.55:
			turn = "lado"
		if turn != "" and not _turned.has(turn):
			start_attack(turn, 0)
			_turned[turn] = true
			return true
	if idx + 1 < list.size():
		start_attack(route, idx + 1)
		return true
	if not connected:
		return false
	if hit.tipo == "longe" and _chase():
		return true
	if route in ["baixo", "lado"]:
		start_attack("base", mini(2, kit.base.size() - 1))
		return true
	return false

func _shooting(dt: float) -> void:
	if gardener():
		floaty = 0.1
	face(foe().position, dt, 25.0)
	_slow(dt, 6.0 if grounded() else 1.0)
	if not _struck and clip_t >= hit_at():
		_struck = true
		_shots += 1
		game.shoot(self)
	if clip_t >= 0.17 and _struck:
		if _shots < 4 and take("disparo"):
			play(_shot_clip(), 1.25 * pace(), 0.03)
			_struck = false
			return
		if wants("ataque") or wants("investida") or wants("salto"):
			_struck = false
			loose()
			return
	if clip_t >= float(Fight.CLIPS[clip].len):
		_struck = false
		_shot_in = 0.35 if _shots < 4 else 1.1
		loose()

func _shot_clip() -> String:
	return "dispara" if not ninja() else ("nin_kunai" if _shots % 2 == 0 else "nin_kunai_b")

func _guarding(dt: float) -> void:
	if blind <= 0.0:
		face(foe().position, dt, 25.0)
	_slow(dt, 9.0)
	if take("investida") and dash():
		return
	if not guarding and t > 0.12:
		loose()

func _charging(dt: float) -> void:
	face(foe().position, dt, 12.0)
	_slow(dt, 12.0)
	game.charge(self, dt)
	if not charging or wants("investida") or wants("salto") or guarding:
		game.charge_ends(self)
		loose()

# ---- as abilidades: a pose corre e, nos instantes marcados, a partida faz o que ela faz

func begin_power(what: String, helping := false) -> void:
	power = what
	fired = 0
	enter("apoio" if helping else "abilidade")
	face(foe().position)
	play(Rules.POWERS[what].clip, 1.0, 0.06)

## Um assistente chamado a meio de um combo: cai do outro lado do rival e continua-o com dois golpes dele.
func begin_link() -> void:
	power = ""
	enter("apoio")
	_links = []
	for key in (kit.base if gardener() or grounded() else kit.ar):
		var h: Dictionary = Rules.HITS[key]
		if not h.has("agarra") and not h.has("some") and h.tipo != "longe":
			_links.append(key)
	_links = _links.slice(-2)
	_link()

func _link() -> void:
	hit = Rules.HITS[_links.pop_front()]
	_struck = false
	_sown = false
	blows += 1
	face(foe().position)
	play(hit.clip, pace() * 1.1, 0.045)
	if hit.has("prepara"):
		game.arts.act(hit.prepara, [self, hit, hit_at() / rate])
	game.swung(self, hit)

func _linking(dt: float) -> void:
	var enemy = foe()
	var at := hit_at()
	var to: Vector3 = enemy.position - position
	var gap := Vector2(to.x, to.z).length()
	var way := Vector3(to.x, 0, to.z).normalized() if gap > 0.05 else ahead()
	face(enemy.position, dt, 22.0)
	if clip_t < at:
		var left := maxf((at - clip_t) / rate, 0.02)
		var want := clampf((gap - minf(float(hit.alcance) * 0.62, 2.0)) / left * Flow.lunge(clip_t / at), -2.0, 24.0) if not gardener() else 0.0
		vel = Vector3(way.x * want, clampf(to.y / left, -14.0, 14.0) if absf(to.y) > 0.4 else vel.y, way.z * want)
		if gardener():
			floaty = 0.2
		if hit.has("planta") and not _sown and clip_t >= at - float(hit.cresce) * rate:
			_sown = true
			game.flora.cast(self, hit.planta, enemy.position, way)
	else:
		_slow(dt, 14.0)
	if not _struck and clip_t >= at:
		_struck = true
		if enemy.trapped() and gap < float(hit.alcance) + 1.4 and (gardener() or absf(to.y) < 2.2):
			var last: bool = _links.is_empty()
			var got: String = game.strike(self, enemy, hit.merged({"tipo": "medio", "forte": last, "vezes": 1, "atordoa": 0.85, "empurra": 0.35, "dano": minf(float(hit.dano) * maxi(int(hit.get("vezes", 1)), 1), 26.0)}, true))
			if hit.has("arte"):
				game.arts.act(hit.arte, [self, enemy, way, got, hit, 0])
	if state != "apoio":
		return
	if not _links.is_empty() and clip_t >= at + 0.13:
		_link()
	elif _links.is_empty() and clip_t >= maxf(at + 0.30, float(Fight.CLIPS[clip].len) * 0.85):
		game.support_done(self)

func _powering(dt: float) -> void:
	if power == "":
		_linking(dt)
		return
	var data: Dictionary = Rules.POWERS[power]
	if fired < 1:
		face(foe().position, dt, 14.0)
	_slow(dt, 8.0 if grounded() else 2.0)
	while fired < data.at.size() and t >= float(data.at[fired]):
		fired += 1
		game.powers.fire(self, power, fired - 1)
		if state != "abilidade" and state != "apoio":
			return
	if t >= float(data.len):
		if state == "apoio":
			game.support_done(self)
		else:
			loose()

# ---- levar

## Levou um golpe. `push`: para onde vai. A partida já fez as contas do dano.
func take_hit(kind: String, push: Vector3, seconds: float, plant := false) -> void:
	hurt_age = 0.0
	power = ""
	floaty = 0.0
	var ground := grounded()
	face(position - Vector3(push.x, 0, push.z) if Vector2(push.x, push.z).length() > 0.3 else foe().position)
	vel = push
	Robots.set_mood(robot, 3)
	motion.hit(Vector2(randf_range(-0.5, 0.5), 1.0), 0.9)
	flow.knock(-ahead(), {"leve": 0.75, "medio": 1.0}.get(kind, 1.25), randf_range(-0.4, 1.0) if kind != "varre" else -1.0)
	if kind in ["leve", "medio"] and ground:
		enter("atingido")
		stun = seconds
		play(["leva_a", "leva_b", "leva_c"][game.dice.randi() % 3] if kind == "leve" else ["leva_b", "leva_c"][game.dice.randi() % 2], 1.0, 0.03)
	else:
		enter("voa")
		_plant_launch = plant
		if plant and kind == "ar":
			floaty = 0.55
		juggled += 1
		position.y = maxf(position.y, 0.05)
		if clip != "voa":
			play("voa", 1.0, 0.05)
		spin = {"longe": 9.0, "lanca": 1.5, "varre": 6.0, "cai": 0.0, "ar": 0.6}.get(kind, 1.0)

## Perdeu o rival de vista: fica um instante à procura dele, sem poder fazer mais nada.
func lose_sight(seconds: float) -> void:
	enter("perdido")
	stun = seconds
	power = ""
	play("procura", 1.0, 0.07)

## A libertação: abre os braços e a energia sai de dentro dele.
func burst_out() -> void:
	enter("solta")
	power = ""
	vel = Vector3(0, 3.2 if position.y > 0.3 else 0.0, 0)
	floaty = 0.0
	safe = 0.55
	_calm_down()
	play("solta", 1.0, 0.04)

## No ar, ao fim de um instante sem levar: uma cambalhota e fica de pé.
func _upright() -> void:
	enter("salto")
	jumps = 1
	vel = go.limit_length(1.0) * float(kit.vel) * 0.8 + Vector3(0, 6.0, 0)
	safe = 0.28
	_calm_down()
	_flip = [-1.0, 0.0, 0.36]
	stop_clip(0.08)
	game.recovered(self)

## Já não anda aos trambolhões.
func _calm_down() -> void:
	juggled = 0
	spin = 0.0

func break_guard(seconds: float) -> void:
	enter("quebrada")
	stun = seconds
	play("leva_c", 0.8, 0.05)

## Preso por uma ultimate ou por um gancho: quem manda na posição é o outro.
func seize(pose := "voa") -> void:
	enter("preso")
	vel = Vector3.ZERO
	power = ""
	play(pose, 1.0, 0.08)

# ---- mexer-se

## O arco do salto e das videiras da versão 0.35.6. A trajetória também
## se aplica ao alvo lançado, até aterrar ou receber outro golpe.
func _garden_travel(dt: float) -> void:
	if position.y > 0.0 or vel.y > 0.0:
		var pull := 27.0
		if floaty > 0.0:
			pull *= 0.22
			vel.y = maxf(vel.y, -2.2) if state != "voa" or spin > 0.0 else vel.y
		if gardener() and state == "salto" and jumps >= 2 and vel.y < 0.0:
			pull *= 0.36                          # as folhas da cabeça a rodar
		vel.y -= pull * dt
		floaty = maxf(floaty - dt, 0.0) if state == "voa" else floaty
	position += vel * dt

func _normal_travel(dt: float) -> void:
	# A investida para a frente tem direção própria. A fuga e o mortal
	# continuam sujeitos à gravidade, tal como os disparos e as habilidades.
	var step := vel * dt
	if (position.y > 0.0 or vel.y > 0.0) and (state != "investida" or _away):
		var weight := 0.25 if floaty > 0.0 else 1.0
		var up := Rules.GRAVITY * weight
		var down := Rules.FALL_GRAVITY * weight
		# Separar a subida da descida no vértice da parábola, mesmo a 30 FPS.
		var rising := clampf(vel.y / up, 0.0, dt)
		var falling := dt - rising
		step.y = (vel.y - 0.5 * up * rising) * rising
		vel.y -= up * rising
		step.y += (vel.y - 0.5 * down * falling) * falling
		vel.y -= down * falling
	floaty = maxf(floaty - dt, 0.0)
	position += step

func _travel(dt: float) -> void:
	if state in ["preso", "fora"]:
		return
	if _plant_launch or (gardener() and (state in ["salto", "ataque", "disparo"] or (state == "apoio" and power == ""))):
		_garden_travel(dt)
	else:
		_normal_travel(dt)
	if position.y > CEILING:
		position.y = CEILING
		vel.y = minf(vel.y, 0.0)
	if position.y <= 0.0:
		var fall := -vel.y
		position.y = 0.0
		if vel.y < 0.0:
			vel.y = 0.0
			_land(fall)
	var flat := Vector2(position.x, position.z)
	var edge: float = game.map.radius
	if flat.length() > edge:
		var out := flat.normalized()
		var speed := Vector2(vel.x, vel.z).dot(out)
		position.x = out.x * edge
		position.z = out.y * edge
		if speed > 0.0:
			vel.x -= out.x * speed
			vel.z -= out.y * speed
			game.at_edge(self, Vector3(out.x, 0, out.y), speed)

func _land(fall: float) -> void:
	floaty = 0.0
	jumps = 0
	match state:
		"voa":
			if take("salto") and juggled < 9:
				# Aterra a rebolar e volta logo.
				enter("esquiva")
				play("esquiva", 1.0, 0.05)
				vel = go * 7.0
				safe = 0.45
				juggled = 0
				game.landed(self, 3.0)
				return
			game.landed(self, fall)
			if fall > (15.0 if _plant_launch else 17.0):
				vel.y = 5.2 if _plant_launch else minf(2.65, fall * 0.10)
				position.y = 0.05 if _plant_launch else 0.025
				vel.x *= 0.4
				vel.z *= 0.4
				spin = 2.0
				return
			enter("chao")
			play("chao", 1.0, 0.08)
			spin = 0.0
		"salto", "livre":
			motion.land(clampf(fall / 14.0, 0.2, 1.0))
			if fall > 4.0:
				game.landed(self, fall)

# ---- o que se vê

func draw_body(dt: float) -> void:
	if state == "fora" or broken:
		return
	var armed: bool = not sheathed and (blade() and not polearm() or kit.get("armado", false) or state == "ataque" and hit.get("arma", false) or state in ["abilidade", "apoio", "disparo", "ult"] and not (polearm() and power == "") and (state == "disparo" or power == "" or bool(Rules.POWERS.get(power, {}).get("arma", false))))
	_deploy = move_toward(_deploy, 1.0 if armed else 0.0, dt * (9.0 if armed else 4.0))
	robot.set_meta("deploy", _deploy)
	rotation.y = yaw
	# De costas para o chão quando voa ou está caído.
	if state == "voa" and spin > 0.0:
		_tilt = minf(7.6, move_toward(_tilt, maxf(_tilt, 0.35), 5.0 * dt) + spin * dt)
	else:
		var want := 0.0
		var settle := 11.0
		if state == "voa":
			want = 1.25
			settle = 18.0
		elif state == "chao":
			want = PI * 0.5
			settle = 16.0
		elif state == "preso" and clip == "voa":
			want = hang
			settle = 26.0
		elif state == "ataque":
			settle = 24.0
		_tilt = wrapf(lerp_angle(_tilt, want, 1.0 - exp(-settle * dt)), -PI, PI)
	var mid := Vector3(0, 0.95 * big, 0)
	# O centro desce com o peso do corpo quando assenta. Ao levantar,
	# a projeção vertical das pernas mantém os pés acima do chão.
	var low := 0.0
	if state in ["chao", "levanta"]:
		low = (0.23 - mid.y) * (1.0 - absf(cos(_tilt)))
		if state == "chao":
			low *= smoothstep(0.0, 0.10, t)
	_lift = move_toward(_lift, (0.20 if awake else 0.40) if gardener() and state == "investida" else 0.0, dt * 4.5)
	_flip[1] += dt
	if _kunai != null and is_instance_valid(_kunai):
		_kunai.visible = not sheathed and not (state == "disparo" and _struck and clip_t < 0.17)
	_bounce(dt)
	var turn := Basis(Vector3.RIGHT, _tilt + _somersault() - flow.lean.x) * Basis(Vector3.BACK, -flow.lean.y)
	var form := Vector3(1.0 - _form * 0.55, 1.0 + _form, 1.0 - _form * 0.55) * (1.0 + swell)
	var root := mid if swell > 0.0 or state in ["voa", "chao"] else Vector3.ZERO      # agacha-se sobre os pés; no ar, à volta do meio
	var off := _kick
	if white > 0.0 and game.frozen():
		off += ahead().cross(Vector3.UP) * sin(game.eye.clock() * 150.0) * 0.045      # parado no impacto, ainda vibra
	pivot.transform = Transform3D(turn * Basis.from_scale(form), mid - turn * mid + turn * (root - form * root) + Vector3(0, low + _lift, 0) + Basis(Vector3.UP, yaw).inverse() * off)
	var flat := vel if state in ["livre", "salto", "esquiva"] else vel * 0.0
	if scythe():
		motion.loose = 1.0
	motion.update(dt, Basis(Vector3.UP, yaw).inverse() * flat, position.y < 0.05 or state in ["ataque", "abilidade", "apoio", "disparo", "preso", "voa", "investida", "ult"], 0.0, false, 0.0)
	_two_hands(dt)
	_blur(dt)
	if hurt_age > 0.7 and hurt_age < 0.7 + dt:
		Robots.set_mood(robot, 0)
	_leave_trail(dt)

## A outra mão ampara a arma nos instantes que o golpe disser (`duas`); a roda da foice gira no pulso.
func _two_hands(dt: float) -> void:
	var gun: Node3D = robot.get_node_or_null("Gun")
	if gun == null:
		return
	var busy_ := state == "ataque" and Fight.CLIPS.has(clip)
	if busy_ and hit.has("roda"):
		var turns: Array = hit.roda
		gun.transform = gun.transform * Transform3D(Basis(Vector3.RIGHT, float(turns[0]) * TAU * smoothstep(float(turns[1]) - 0.05, float(turns[2]) + 0.05, clip_t)), Vector3.ZERO)
	var want := 0.0
	if Fight.CLIPS.has(clip) and Fight.CLIPS[clip].has("duas"):
		var from: Array = Fight.CLIPS[clip].duas
		want = 1.0 if clip_t >= float(from[0]) and clip_t <= float(from[1]) else 0.0
	_both = move_toward(_both, want, dt * 9.0)
	if _both > 0.01:
		var grip: Vector3 = gun.global_transform * Vector3(0, -0.05, 0.03)
		if polearm():
			grip = (limb_ends("r")[0] as Vector3).lerp(limb_ends("r")[1], 0.30)
		elif not blade():
			var fore := limb_ends("r")                # por baixo do antebraço que dispara
			grip = (fore[0] as Vector3).lerp(fore[1], 0.42) + Vector3(0, -0.10 * big, 0)
		motion._reach(0, grip, smoothstep(0.0, 1.0, _both))

## Quanto vai o corpo à roda sobre si: um salto mortal, para trás se for positivo.
func _somersault() -> float:
	if state == "ataque" and hit.has("mortal"):
		return float(hit.mortal[0]) * TAU * smoothstep(float(hit.mortal[1]), float(hit.mortal[2]), clip_t)
	return _flip[0] * TAU * smoothstep(0.0, 1.0, _flip[1] / _flip[2]) if _flip[1] < _flip[2] else 0.0

func _leave_trail(dt: float) -> void:
	if _hush > 0.0:
		_hush = maxf(_hush - dt, 0.0)
		clear_trails()
		return
	var cutting := _cutting()
	_edge.tick(dt, game.beat)
	if cutting:
		var ends := limb_ends("r")
		# A roda da foice desenha-se à volta do pulso, os cortes à volta do ombro.
		_edge.add(chest() if not hit.has("roda") or state != "ataque" else (robot.get_node("Gun") as Node3D).global_position, ends[0], ends[1])
	_edge.show_arcs()
	# As ferramentas e os punhos magnéticos têm o seu próprio caminho, em carry().
	var arm := ""
	if state == "ataque" and Fight.CLIPS.has(clip) and not cutting and not hit.has("mao") and not hit.has("fio") and kit.escola not in ["iman", "astros"]:
		var at := hit_at()
		var last := at + float(hit.get("cada", 0.0)) * (int(hit.get("vezes", 1)) - 1)
		if clip_t > at * 0.28 and clip_t < last + 0.12:
			arm = String(Fight.CLIPS[clip].get("arm", "r"))
	# O arco acompanha a pose final, já com a segunda mão na arma. Não usa
	# motion.smear, que trata dos estalos da corrida fora da luta.
	var stride := state == "livre" and vel.length_squared() > 2.25
	if stride or state in ["ataque", "investida", "esquiva", "salto", "abilidade", "apoio", "ult"]:
		_smear.trail(motion, dt, 0.086 if stride else 0.074, 3 if cutting else -1)
	else:
		_smear.forget()
	_wake.trace(self, maxf(dt, game.beat * 0.5), arm, cutting)

## Para onde vai a lâmina.
func edge_way() -> Vector3:
	return _edge.way() if _cutting() else Vector3.ZERO

## A lâmina vai a meio de um corte: é quando deixa o crescente.
func _cutting() -> bool:
	if not blade() or sheathed or not state in ["ataque", "abilidade", "ult", "apoio"] or not Fight.CLIPS.has(clip):
		return false
	var data: Dictionary = Fight.CLIPS[clip]
	if not data.has("hit") or not String(data.get("arm", "")) in ["r", "both"] or clip.get_slice("_", 0) not in EDGED:
		return false
	if data.has("corta"):
		return clip_t > float(data.corta[0]) and clip_t < float(data.corta[1])
	var at := float(data.hit)
	var last := at
	if state == "ataque":
		last += float(hit.get("cada", 0.0)) * (int(hit.get("vezes", 1)) - 1)
	if scythe() and game.reaper.away(self):
		return false
	return clip_t > at * (0.40 if at < 0.30 else 0.80) and clip_t < last + 0.11

## Onde começa e acaba o que bate: a lâmina, o antebraço ou a canela.
func limb_ends(limb: String) -> Array:
	match limb:
		"r":
			var fore: Node3D = motion._fore_r
			var from: Vector3 = fore.global_position if fore != null else chest()
			if polearm() and fore != null:                # do punho à ponta do tridente
				var run: Vector3 = (fore.global_transform.basis * motion._barrel).normalized()
				var wrist: float = (motion._hand_l.position.length() + motion._tall * 0.045) * robot.scale.y
				return [from + run * wrist, from + run * (wrist + 1.62 * big)]
			if blade():
				var tip := mouth()
				return [from.lerp(tip, 0.35), tip + (tip - from).normalized() * 0.25]
			var way: Vector3 = (fore.global_transform.basis * motion._barrel).normalized() if fore != null else ahead()
			return [from, from + way * 0.62]
		"l":
			return [motion._fore_l.global_position, motion._hand_l.global_transform * Vector3(0, -0.12, 0)]
		"leg_r":
			return [motion._knees[1].global_position, motion._feet[1].global_transform * Vector3(0, -0.05, -0.18)]
		"leg_l":
			return [motion._knees[0].global_position, motion._feet[0].global_transform * Vector3(0, -0.05, -0.18)]
	return [chest(), chest()]

## A pose de cada imagem: a passada, a guarda, o golpe e o peso, ligados uns aos outros (fight_flow.gd).
func _stage(p, dt: float, _m) -> void:
	flow.stage(p, dt)
