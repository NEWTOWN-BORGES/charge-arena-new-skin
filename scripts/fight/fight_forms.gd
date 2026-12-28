extends Node3D
## As transformações: quem desperta traz o seu mundo consigo. Uma onda parte dos pés dele e muda o chão, o céu, a luz, o ar e a música,
## e tudo volta a ser o que era quando a forma acaba. O BROTO tem o seu jardim (fight_garden.gd); os outros, por enquanto, um campo de
## energia da cor deles. Se os dois estiverem transformados, manda o último.

const Rules = preload("res://scripts/fight/fight_rules.gd")
const CARPET := preload("res://shaders/fight_tapete.gdshader")
const DUST := preload("res://shaders/fight_poalha.gdshader")
const Robots = preload("res://scripts/presentation/robots.gd")
const NOISE := preload("res://art/fps/ruido.png")
const SPEED := 15.0                    # metros por segundo a que o mundo muda
const REACH := 44.0

## O mundo de cada robô base. `clima` é a cor que os cenários apanham e quanto dela, por campo.
const PLACES := {
	3: {"ceu_a": "ffeef0", "ceu_b": "78cdf4", "key": "fff2d8", "key_e": 1.45, "fill": "ffe0ec", "fill_e": 0.75, "estilo": 0, "musica": "musica_flor",
		"chao": ["84b860", "b3d882", "ffe290", "ffa8d2"], "ar": ["ffef9c", "ffbfe0"], "sobe": 0.35, "grao": 0.075, "estica": 1.0,
		"clima": {"navio": [1.08, 1.04, 0.98, 0.45], "estadio": [1.75, 1.62, 1.55, 0.70], "treino": [1.04, 1.05, 0.96, 0.45]}},
}

var game
var who = null                         # quem manda no campo
var place := {}
var reach := 0.0                       # até onde a onda já chegou
var much := 0.0                        # quanto do mundo dele se vê (0..1)
var _at := Vector3.ZERO
var _now := {}                         # as cores que se veem agora, a caminho das que se querem
var _base := {}                        # e as do campo
var _busy := 0.0
var _of = null                         # o campo a que isto está agarrado
var _floor: MeshInstance3D
var _paint: ShaderMaterial
var _motes: MultiMeshInstance3D
var _air: ShaderMaterial

func _init(p_game) -> void:
	game = p_game
	name = "Transformacoes"

func on() -> bool:
	return who != null

## O mundo de quem ainda não tem um só seu: escuro no alto e aceso na cor dele.
static func place_of(f) -> Dictionary:
	if PLACES.has(f.base):
		return PLACES[f.base]
	var tone: Color = f.shot
	var soft := tone.lerp(Color.WHITE, 0.55)
	var tint := [soft.r * 0.96, soft.g * 0.96, soft.b * 0.96]
	return {"ceu_a": tone.lerp(Color("20304c"), 0.45), "ceu_b": tone.lerp(Color("0c1430"), 0.84), "key": tone.lerp(Color.WHITE, 0.80), "key_e": 1.35, "fill": tone.lerp(Color.WHITE, 0.45), "fill_e": 0.85,
		"estilo": 1, "musica": "musica_final", "chao": [tone, tone.lerp(Color.WHITE, 0.60), tone.lerp(Color.WHITE, 0.45), tone], "ar": [tone.lerp(Color.WHITE, 0.35), tone], "sobe": 1.7, "grao": 0.055, "estica": 2.4,
		"clima": {"navio": tint + [0.55], "estadio": tint + [0.45], "treino": tint + [0.50]}}

func _build() -> void:
	if _of == game.map:
		return
	_of = game.map
	for node in [_floor, _motes]:
		if node != null:
			node.queue_free()
	_base = {"clima": Color(1, 1, 1, 0), "ceu_a": Color.WHITE, "ceu_b": Color.WHITE, "key": game.key_light.light_color, "key_e": game.key_light.light_energy,
		"fill": game.fill_light.light_color, "fill_e": game.fill_light.light_energy}
	_now = _base.duplicate()
	var wide: float = game.map.wall
	var flat := PlaneMesh.new()
	flat.size = Vector2.ONE * wide * 2.0
	_paint = ShaderMaterial.new()
	_paint.shader = CARPET
	_paint.render_priority = -2
	_paint.set_shader_parameter("ruido", NOISE)
	_paint.set_shader_parameter("fim", wide)
	_floor = MeshInstance3D.new()
	_floor.name = "Tapete"
	_floor.mesh = flat
	_floor.material_override = _paint
	_floor.position.y = 0.014
	_floor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor.visible = false
	add_child(_floor)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	var card := QuadMesh.new()
	card.size = Vector2.ONE * 2.0
	many.mesh = card
	many.instance_count = 90 if game.quality_level > 1 else 36
	for k in many.instance_count:
		many.set_instance_transform(k, Transform3D.IDENTITY)
		many.set_instance_color(k, Color.WHITE)
		many.set_instance_custom_data(k, Color(randf(), randf(), randf(), randf()))
	_air = ShaderMaterial.new()
	_air.shader = DUST
	var half := minf(wide, 13.0)
	_air.set_shader_parameter("caixa", Vector3(half, 5.5, half))
	_motes = MultiMeshInstance3D.new()
	_motes.name = "Poalha"
	_motes.multimesh = many
	_motes.material_override = _air
	_motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_motes.custom_aabb = AABB(Vector3(-14, -1, -14), Vector3(28, 9, 28))
	_motes.visible = false
	add_child(_motes)

## Prepara tudo na entrada, para nada engasgar quando alguém se transformar. `forms` são as skins das formas que podem aparecer.
func warm(bases: Array) -> void:
	_build()
	_floor.visible = true                  # um instante, já sem onda: é só para o telemóvel compilar os sombreadores
	_motes.visible = true
	_busy = 0.2
	if 3 in bases:
		game.garden.warm()
		# O corpo novo lê-se do disco já aqui: quando ele florir é só vestir.
		var doll := Node3D.new()
		Robots.build(game, doll, Rules.FORM + 3, Color.WHITE)
		doll.free()

static func _vec(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

## `f` acabou de se transformar: o mundo passa a ser o dele. `music` fica de fora quando é a própria cena que a põe a tocar.
func begin(f, music := true) -> void:
	_build()
	who = f
	place = place_of(f)
	_at = f.position * Vector3(1, 0, 1)
	reach = 0.0
	_busy = 2.5
	_paint.set_shader_parameter("estilo", place.estilo)
	_paint.set_shader_parameter("centro", Vector2(_at.x, _at.z))
	for k in 4:
		_paint.set_shader_parameter(["cor_a", "cor_b", "cor_c", "cor_d"][k], _vec(Color(place.chao[k])))
	_air.set_shader_parameter("cor_a", _vec(Color(place.ar[0])))
	_air.set_shader_parameter("cor_b", _vec(Color(place.ar[1])))
	_air.set_shader_parameter("sobe", place.sobe)
	_air.set_shader_parameter("tamanho", place.grao)
	_air.set_shader_parameter("estica", place.estica)
	_floor.visible = true
	_motes.visible = true
	if f.base == 3:
		game.garden.open(_at)
	else:
		game.garden.shut()
	if music:
		game.sound.tune(place.musica, true)

## A forma acabou. Se o rival também estiver transformado, o campo passa a ser dele.
func finish(f) -> void:
	if who != f:
		return
	for other in game.pilots:
		if other != f and other.awake:
			begin(other)
			return
	who = null
	_busy = 2.5
	game.garden.shut()
	game.play_tune()

## Entre rondas e à saída: tudo como o campo é, de uma vez.
func clear() -> void:
	who = null
	reach = 0.0
	much = 0.0
	game.garden.shut()
	if _floor == null or _of != game.map:
		return
	_now = _base.duplicate()
	_busy = 0.0
	_spread()
	_floor.visible = false
	_motes.visible = false

func tick(dt: float) -> void:
	if _busy <= 0.0 and who == null or _floor == null or _of != game.map:
		return
	_busy -= dt
	if who != null:
		reach = minf(reach + dt * SPEED * (0.35 + minf(reach / 5.0, 1.0)), REACH)
	much = move_toward(much, 1.0 if who != null else 0.0, dt * (1.4 if who != null else 1.1))
	if _busy > 0.0:
		var goal := _base
		if who != null:
			var c: Array = place.clima[game.place]
			goal = {"clima": Color(c[0], c[1], c[2], c[3]), "ceu_a": Color(place.ceu_a), "ceu_b": Color(place.ceu_b), "key": Color(place.key), "key_e": place.key_e, "fill": Color(place.fill), "fill_e": place.fill_e}
		var go := 1.0 - exp(-dt * 4.0)
		for what in goal:
			# Sem céu próprio (a força a zero) as cores do céu entram já certas, sem passar pelo branco.
			if what in ["ceu_a", "ceu_b"] and (who == null or _now.clima.a < 0.02):
				_now[what] = goal[what] if who != null else _now[what]
			else:
				_now[what] = lerp(_now[what], goal[what], go)
		_spread()
	var night: float = game.map._night
	_paint.set_shader_parameter("onda", reach * much)
	_paint.set_shader_parameter("noite", night)
	_air.set_shader_parameter("quanto", much)
	game.garden.bloom(_at, reach, much, night, dt)
	if who == null and much <= 0.0 and _busy <= 0.0:
		_floor.visible = false
		_motes.visible = false

## Leva as cores aos materiais do campo e às luzes.
func _spread() -> void:
	for mat in game.map._moody:
		mat.set_shader_parameter("clima", _now.clima)
		mat.set_shader_parameter("ceu_a", _vec(_now.ceu_a))
		mat.set_shader_parameter("ceu_b", _vec(_now.ceu_b))
	game.key_light.light_color = _now.key
	game.key_light.light_energy = _now.key_e
	game.fill_light.light_color = _now.fill
	game.fill_light.light_energy = _now.fill_e
