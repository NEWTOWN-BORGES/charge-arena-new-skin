extends Node3D
## As transformações: quem desperta traz o seu mundo consigo. Uma onda parte dos pés dele e muda o chão, o céu, a luz, o ar e a música,
## e tudo volta a ser o que era quando a forma acaba. O BROTO tem o seu jardim (fight_garden.gd); o que nasce à volta do campo dos outros
## está em fight_world.gd; e o que cada um faz de só seu (artes, defesa, mecânica e a cena em que desperta) em forms/form_N.gd. Quem ainda
## não tem nada seu fica com um campo de energia da cor dele.
##
## Com os dois transformados o campo parte-se: cada um tem o seu mundo do seu lado, e o céu também se divide. A fronteira fica entre eles e
## anda com a luta: quem está a ganhar empurra o mundo do outro, cada golpe forte dá-lhe um encontrão, e numa ultimate o campo inteiro é
## de quem a faz. Nada disto conta para a luta: é só o que se vê.

const Rules = preload("res://scripts/fight/fight_rules.gd")
const CARPET := preload("res://shaders/fight_tapete.gdshader")
const DUST := preload("res://shaders/fight_poalha.gdshader")
const Robots = preload("res://scripts/presentation/robots.gd")
const World = preload("res://scripts/fight/fight_world.gd")
const Pecas = preload("res://scripts/presentation/pecas.gd")
const NOISE := preload("res://art/fps/ruido.png")
const CLOUDS := preload("res://art/fight/nuvens.png")
## O que cada forma tem de só seu, por robô base.
const MODS := {7: preload("res://scripts/fight/forms/form_7.gd"), 9: preload("res://scripts/fight/forms/form_9.gd")}
const SPEED := 15.0                    # metros por segundo a que o mundo muda
const REACH := 44.0
const SKIES := [preload("res://shaders/fight_ceu.gdshader"), preload("res://shaders/fight_ceu_mar.gdshader")]

## O mundo de cada robô base. `clima` é a cor que os cenários apanham e quanto dela, por campo.
const PLACES := {
	3: {"ceu_a": "ffeef0", "ceu_b": "78cdf4", "key": "fff2d8", "key_e": 1.45, "fill": "ffe0ec", "fill_e": 0.75, "estilo": 0, "musica": "musica_flor",
		"chao": ["84b860", "b3d882", "ffe290", "ffa8d2"], "ar": ["ffef9c", "ffbfe0"], "sobe": 0.35, "grao": 0.075, "estica": 1.0,
		"clima": {"navio": [1.08, 1.04, 0.98, 0.45], "estadio": [1.75, 1.62, 1.55, 0.70], "treino": [1.04, 1.05, 0.96, 0.45]}},
	7: {"ceu_a": "c4e6ff", "ceu_b": "2f7fe4", "key": "fff0c8", "key_e": 1.50, "fill": "cfe4ff", "fill_e": 0.85, "estilo": 2, "musica": "musica_trovao",
		"chao": ["6fb9f7", "ffffff", "ffe9a6", "f2b632"], "ar": ["fff2b0", "ffffff"], "sobe": 0.9, "grao": 0.050, "estica": 1.6,
		"clima": {"navio": [1.12, 1.06, 0.96, 0.95], "estadio": [1.70, 1.62, 1.50, 0.95], "treino": [1.10, 1.06, 0.98, 0.95]}},
	9: {"ceu_a": "ffd6a0", "ceu_b": "1fa9c4", "key": "ffe4b8", "key_e": 1.50, "fill": "b8f2f6", "fill_e": 0.85, "estilo": 3, "musica": "musica_mar",
		"chao": ["2cc3d0", "8defe2", "f2ffff", "fff0b4"], "ar": ["f2ffff", "9af4ff"], "sobe": 0.55, "grao": 0.060, "estica": 1.0,
		"clima": {"navio": [1.10, 1.06, 1.00, 0.95], "estadio": [1.62, 1.64, 1.58, 0.95], "treino": [1.06, 1.06, 1.02, 0.95]}},
}

var game
var who = null                         # o último a transformar-se
var other = null                       # o outro, quando os dois o estão
var place := {}
var reach: float:                      # até onde a onda do último já chegou
	get: return _lays[0].reach if not _lays.is_empty() else 0.0
var much := 0.0                        # quanto do mundo deles se vê (0..1)
## Os mundos que se veem, do mais novo para o mais velho: {f, base, place, at, reach, floor, paint, gone (a sair, varrido pelo outro),
## met (a onda já bateu na fronteira), cut e foe (a fronteira e a onda do outro, como os sombreadores as querem)}.
var _lays: Array = []
var _floors: Array = []
var _yaw := 0.0                        # para que lado fica o mundo de `who`, visto do meio
var _lost := 0.0                       # há quanto tempo os dois estão de lados trocados
var _turning := false
var _edge := 0.0                       # a que distância do meio do campo está a fronteira, para o lado de `who`
var _dome := 0.0                       # e a do céu, que chega um pouco depois
var _knock := 0.0                      # o encontrão dos últimos golpes
var _spark := 0.0
var _skies: Array = []
var _now := {}                         # as cores que se veem agora, a caminho das que se querem
var _base := {}                        # e as do campo
var _busy := 0.0
var _mounts: Array = []                # os corpos que se estão a montar: {pecas, tom, t}
var _of = null                         # o campo a que isto está agarrado
var _motes: MultiMeshInstance3D
var _air: ShaderMaterial
var world
var _mods := {}

func _init(p_game) -> void:
	game = p_game
	name = "Transformacoes"
	world = World.new(p_game)
	add_child(world)
	for base in MODS:
		_mods[base] = MODS[base].new(p_game)
		_mods[base].name = "Forma%d" % base
		add_child(_mods[base])

## O que `f` tem de só seu, se estiver transformado (null: nada).
func mod(f):
	return _mods.get(f.base) if f.awake else null

func on() -> bool:
	return who != null

## Uma arte de um golpe que só uma das formas conhece (quem procura é fight_arts.gd).
func act(what: String, args: Array) -> bool:
	for base in _mods:
		if _mods[base].act(what, args):
			return true
	return false

## A cena em que `f` desperta, se tiver uma só sua: [[[segundo, o que acontece], ...], quando acaba].
func scene(f, cinema) -> Array:
	return _mods[f.base].scene(cinema) if _mods.has(f.base) else []

## Uma cena acabou: o que as formas lá puseram sai com ela.
func hush() -> void:
	for base in _mods:
		_mods[base].hush()

func knows(what: String) -> bool:
	return _mods.values().any(func(m): return m.has_method("_" + what))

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
	for node in _floors + [_motes]:
		if node != null:
			node.queue_free()
	_floors = []
	_lays = []
	_skies = game.map._moody.filter(func(m): return m.shader in SKIES)
	_base = {"clima": Color(1, 1, 1, 0), "ceu_a": Color.WHITE, "ceu_b": Color.WHITE, "key": game.key_light.light_color, "key_e": game.key_light.light_energy,
		"fill": game.fill_light.light_color, "fill_e": game.fill_light.light_energy, "ceu_c": Color.WHITE, "ceu_d": Color.WHITE}
	_now = _base.duplicate()
	var wide: float = game.map.wall
	var flat := PlaneMesh.new()
	flat.size = Vector2.ONE * wide * 2.0
	for k in 2:
		var paint := ShaderMaterial.new()
		paint.shader = CARPET
		paint.render_priority = -2
		paint.set_shader_parameter("ruido", NOISE)
		paint.set_shader_parameter("nuvens", CLOUDS)
		paint.set_shader_parameter("fim", wide)
		var node := MeshInstance3D.new()
		node.name = "Tapete%d" % k
		node.mesh = flat
		node.material_override = paint
		node.position.y = 0.014 + 0.002 * k
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = false
		add_child(node)
		_floors.append(node)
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
	_floors[0].material_override.set_shader_parameter("onda", -4.0)
	_air.set_shader_parameter("quanto", 0.0)
	_floors[0].visible = true              # um instante, já sem onda: é só para o telemóvel compilar os sombreadores
	_motes.visible = true
	_busy = 0.6                            # mais do que o jardim e os mundos precisam para se mostrarem e se esconderem outra vez
	if 3 in bases:
		game.garden.warm()
	for base in [3] + _mods.keys():
		if not base in bases:
			continue
		if _mods.has(base):
			world.warm(base)
			_mods[base].warm()
		# O corpo novo lê-se do disco já aqui: quando ele se transformar é só vestir.
		var doll := Node3D.new()
		Robots.build(game, doll, Rules.FORM + base, Color.WHITE)
		doll.free()

static func _vec(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

## `f` acabou de se transformar: o mundo passa a ser o dele, ou metade dele se o outro também já o estiver. `music` fica de fora quando é a
## própria cena que a põe a tocar.
func begin(f, music := true, assemble_body := true) -> void:
	_build()
	var before = who
	who = f
	place = place_of(f)
	_busy = 2.5
	if assemble_body:
		assemble(f)
	if mod(f) != null:
		mod(f).begin(f)
	if music:
		game.sound.tune(place.musica, true)
	_motes.visible = true
	if before != null and before != f and _lays[0].base == f.base:
		other = before                         # dois iguais: o mundo é o mesmo para os dois
		_lays[0].f = f
		return
	other = before if before != f else null
	while _lays.size() > (1 if other != null else 0):
		_drop(_lays[-1])
	var at: Vector3 = f.position * Vector3(1, 0, 1)
	var used: Array = _lays.map(func(o): return o.floor)
	var floor_: MeshInstance3D = _floors.filter(func(n): return not n in used)[0]
	var lay := {"f": f, "base": f.base, "place": place, "at": at, "reach": 0.0, "floor": floor_, "paint": floor_.material_override, "gone": false, "met": false, "cut": Vector4.ZERO, "foe": Vector3.ZERO}
	_lays.push_front(lay)
	lay.paint.set_shader_parameter("estilo", place.estilo)
	lay.paint.set_shader_parameter("centro", Vector2(at.x, at.z))
	for k in 4:
		lay.paint.set_shader_parameter(["cor_a", "cor_b", "cor_c", "cor_d"][k], _vec(Color(place.chao[k])))
	floor_.visible = true
	_now.ceu_c = _now.ceu_a                    # o céu que lá estava fica com o outro
	_now.ceu_d = _now.ceu_b
	if other != null:
		var line: Vector3 = (at - other.position) * Vector3(1, 0, 1)
		_yaw = atan2(line.x, line.z)
		_edge = _middle()
		_dome = 32.0
		_lost = 0.0
		_knock = 0.0
		_turning = false
	if f.base == 3:
		game.garden.open(at)
	else:
		world.open(f.base)
	_tones()

## A forma acabou. Se o rival também estiver transformado, o mundo dele varre o que resta.
func finish(f) -> void:
	if who == null or not f in [who, other]:
		return
	var stays = null
	for one in game.pilots:
		if one != f and one.awake:
			stays = one
	_busy = 2.5
	if stays == null:
		who = null
		other = null
		game.garden.shut()
		world.shut()
		game.play_tune()
		return
	var was = who
	who = stays
	other = null
	place = place_of(stays)
	if was == f:
		game.sound.tune(place.musica, true)
	if _lays[0].base == stays.base and _lays[0].f == f:
		_lays[0].f = stays                      # o mundo era dos dois
	for lay in _lays:
		if lay.f == f:
			lay.gone = true
	if _lays.size() > 1 and _lays[0].gone:
		# Quem fica passa para a frente: a fronteira é a mesma, vista do outro lado.
		_lays.reverse()
		_yaw += PI
		_edge = -_edge
		_dome = -_dome
		for pair in [["ceu_a", "ceu_c"], ["ceu_b", "ceu_d"]]:
			var keep: Color = _now[pair[0]]
			_now[pair[0]] = _now[pair[1]]
			_now[pair[1]] = keep
	_tones()

## Tira uma camada de vez.
func _drop(lay: Dictionary) -> void:
	lay.floor.visible = false
	lay.paint.set_shader_parameter("onda", 0.0)
	_lays.erase(lay)
	if lay.base == 3:
		game.garden.shut(true)
	else:
		world.shut(lay.base)

## As cores do ar: as de cada mundo do seu lado.
func _tones() -> void:
	var a: Dictionary = _lays[0].place
	var b: Dictionary = _lays[-1].place
	for pair in [["cor_a", a.ar[0]], ["cor_b", a.ar[1]], ["cor_c", b.ar[0]], ["cor_d", b.ar[1]]]:
		_air.set_shader_parameter(pair[0], _vec(Color(pair[1])))
	_air.set_shader_parameter("sobe", a.sobe)
	_air.set_shader_parameter("tamanho", a.grao)
	_air.set_shader_parameter("estica", a.estica)

## Entre rondas e à saída: tudo como o campo é, de uma vez.
func clear() -> void:
	finish_mounts()
	who = null
	other = null
	place = {}
	much = 0.0
	_busy = 0.0
	_spark = 0.0
	game.garden.shut(true)
	world.clear()
	for base in _mods:
		_mods[base].clear()
	_lays.clear()
	# A preparação pode ser interrompida antes de se criar sequer uma camada.
	for floor_ in _floors:
		floor_.visible = false
		floor_.material_override.set_shader_parameter("onda", -4.0)
		floor_.material_override.set_shader_parameter("corte", Vector4.ZERO)
	if _motes != null:
		_motes.visible = false
		_air.set_shader_parameter("quanto", 0.0)
	if _floors.is_empty() or _of != game.map:
		return
	for sky in _skies:
		sky.set_shader_parameter("corte", Vector4.ZERO)
	_now = _base.duplicate()
	_spread()

## A decoração da borda deixa livre a linha de visão para cada líder, mesmo durante uma assistência.
func fighters() -> Array:
	var feet := []
	for team in 2:
		var f = game.leader(team)
		if f.visible and f.state != "fora":
			feet.append(f.position)
	return feet

static func unobstructed(eye: Vector3, at: Vector3, feet: Array, radius: float, near: float) -> bool:
	if eye.distance_squared_to(at) <= near * near:
		return false
	for foot: Vector3 in feet:
		foot.y = 0.0
		if at.distance_squared_to(Geometry3D.get_closest_point_to_segment(at, eye, foot)) <= radius * radius:
			return false
	return true

## Se o chão da transformação ainda se vê.
func seen() -> bool:
	return _floors.any(func(n): return n.visible)

## O campo está partido em dois mundos.
func halved() -> bool:
	return _lays.size() > 1

## Se o sítio `at` já é, e ainda é, do mundo desta camada.
static func holds(lay: Dictionary, at: Vector3) -> bool:
	if lay.is_empty() or float(lay.reach) < Vector2(at.x - lay.at.x, at.z - lay.at.z).length() - 1.0:
		return false
	var cut: Vector4 = lay.cut
	if cut.w == 0.0 or at.x * cut.x + at.z * cut.y - cut.z > 0.2:
		return true
	return lay.foe.z < Vector2(at.x - lay.foe.x, at.z - lay.foe.y).length() - 1.0

## Se em `at` o chão é o mar do REI DOS MARES: aí nada parte, salta água.
func sea(at: Vector3) -> bool:
	return _lays.any(func(lay): return lay.base == 9 and holds(lay, at))

## Um golpe forte da equipa `team` empurra a fronteira.
func push(team: int, big: bool) -> void:
	if halved() and who != null and other != null:
		_knock = clampf(_knock + (1.5 if big else 0.35) * (-1.0 if team == who.team else 1.0), -3.0, 3.0)

func _middle() -> float:
	var way := Vector3(sin(_yaw), 0, cos(_yaw))
	return ((game.leader(0).position + game.leader(1).position) * 0.5).dot(way)

## A fronteira: entre os dois, a ceder para o lado de quem está a perder.
func _border(dt: float) -> void:
	var cut := Vector4.ZERO
	if halved():
		var a: Dictionary = _lays[0]
		var b: Dictionary = _lays[-1]
		var goal := 0.0
		var pace := 34.0
		if b.gone or other == null:
			goal = -REACH                          # o que fica varre o campo
		else:
			var line: Vector3 = (game.leader(who.team).position - game.leader(other.team).position) * Vector3(1, 0, 1)
			if line.length() > 0.5 and game.phase == "luta":
				# Uma passagem para trás do outro não vira o mundo: só se ficarem trocados algum tempo.
				var want := atan2(line.x, line.z)
				var off := absf(angle_difference(_yaw, want))
				_lost = _lost + dt if off > 0.9 else maxf(_lost - dt * 2.0, 0.0)
				_turning = _lost > 1.3 or (_turning and off > 0.15)
				_yaw = lerp_angle(_yaw, want, 1.0 - exp(-dt * (2.4 if _turning else 0.35)))
			_knock = move_toward(_knock, 0.0, dt * 1.6)
			var lead: float = (game.sides[who.team].life - game.sides[other.team].life) / Rules.LIFE
			goal = clampf(_middle(), -4.0, 4.0) - clampf(lead * 5.0, -3.0, 3.0) + _knock
			pace = 1.5 + 5.0 * absf(goal - _edge)
			if game.phase == "cena" and game.cinema._kind == "ult" and game.cinema._f != null:
				# Uma ultimate é num mundo só: o de quem a faz.
				goal = -REACH if game.cinema._f.team == who.team else REACH
				pace = 46.0
			elif absf(_edge) > game.map.wall:
				pace = 46.0
		_edge = move_toward(_edge, goal, dt * pace)
		_dome = move_toward(_dome, _edge, dt * 60.0)
		var way := Vector2(sin(_yaw), cos(_yaw))
		cut = Vector4(way.x, way.y, _edge, 1.0)
		a.cut = cut
		b.cut = Vector4(-way.x, -way.y, -_edge, -1.0)
		a.foe = Vector3(b.at.x, b.at.z, b.reach)
		b.foe = Vector3(a.at.x, a.at.z, a.reach)
		if not a.met and other != null and a.reach > absf(a.at.x * way.x + a.at.z * way.y - _edge) + 1.0:
			a.met = true
			_clash(a, b, way)
		_sparks(a, b, way, dt)
		if (b.gone or other == null) and _edge <= -REACH + 0.1:
			_drop(b)
			cut = Vector4.ZERO
			a.cut = cut
	elif not _lays.is_empty():
		_lays[0].cut = cut
	for lay in _lays:
		lay.paint.set_shader_parameter("corte", lay.cut)
		lay.paint.set_shader_parameter("outra", lay.foe)
	_air.set_shader_parameter("corte", cut)
	for sky in _skies:
		sky.set_shader_parameter("corte", Vector4(cut.x, cut.y, _dome, cut.w))
		sky.set_shader_parameter("ceu_c", _vec(_now.ceu_c))
		sky.set_shader_parameter("ceu_d", _vec(_now.ceu_d))

## Os dois mundos batem um no outro.
func _clash(a: Dictionary, b: Dictionary, way: Vector2) -> void:
	var spot := Vector3(way.x, 0, way.y) * _edge
	var along := Vector3(-way.y, 0, way.x)
	var tones := [Color(a.place.chao[2]), Color(b.place.chao[2])]
	for k in 2:
		game.look.ring(spot + Vector3(0, 0.12, 0), 0.6, 9.0 + 3.0 * k, 0.16, tones[k], 0.7 + 0.15 * k)
		game.fx.embers(spot + Vector3(0, 0.3, 0), tones[k], 26, 6.0, 0.09, 1.0, Vector3.UP, 70.0, 0.5)
	for k in 7:
		var at := spot + along * (k - 3.0) * 2.4
		game.look.later(0.05 * absf(k - 3.0), func() -> void:
			game.look.tower(at, 0.25, 0.9, 3.4, tones[k % 2], 0.45))
	game.sound.at("estoira", spot, 0.8, 0.85)
	game.shake(0.7)
	game.look.later(2.2, func() -> void:
		if halved():
			game.map.board(tr("CHOQUE DE MUNDOS"), tones[0], 2.2))

## Na fronteira saltam faíscas de uma cor e da outra.
func _sparks(a: Dictionary, b: Dictionary, way: Vector2, dt: float) -> void:
	_spark -= dt
	if _spark > 0.0 or not a.met or absf(_edge) > game.map.wall or game.phase == "ko":
		return
	_spark = randf_range(0.10, 0.32) * (1.0 if game.quality_level > 1 else 2.0)
	var wide: float = sqrt(maxf(game.map.wall * game.map.wall - _edge * _edge, 1.0)) - 1.0
	var along := Vector3(-way.y, 0, way.x)
	var across := Vector3(way.x, 0, way.y)
	var spot := across * _edge + along * randf_range(-wide, wide)
	var tone := Color((a if randf() < 0.5 else b).place.chao[2])
	if randf() < 0.55:
		game.look.bolts.stroke([spot + Vector3(0, 0.08, 0), spot + along * randf_range(-1.6, 1.6) + across * randf_range(-0.5, 0.5) + Vector3(0, randf_range(0.1, 1.2), 0)], 0.030, tone, 0.18, 0.30)
	else:
		game.fx.embers(spot, tone, 5, 2.4, 0.055, 0.7, Vector3.UP, 40.0, 0.3)

## O corpo de quem acaba de despertar monta-se peça a peça por baixo do clarão, dos pés à cabeça, com os adereços no fim. É só o que se
## vê: para a luta ele já está inteiro.
func assemble(f) -> void:
	finish_mounts()
	var list := Pecas.of(f.robot, f.shot, Robots.AWAKE[f.base][2] if Robots.AWAKE.has(f.base) else [])
	for g in list:
		g.quando = 0.10 + 0.060 * float(g.faixa) if g.adorno < 0 else 0.66 + 0.034 * float(g.adorno)
		Pecas.seed(g)
	_mounts.append({"pecas": list, "tom": f.shot, "t": 0.0})

func _mount(dt: float) -> void:
	for k in range(_mounts.size() - 1, -1, -1):
		var one: Dictionary = _mounts[k]
		one.t += dt
		var left := false
		for g in one.pecas:
			if g.feito:
				continue
			left = true
			var part = g.pecas[0][0]
			if not is_instance_valid(part) or not part.is_inside_tree():     # já não é o corpo dele
				g.feito = true
			elif Pecas.enter(g, one.t):
				if g.adorno >= 0:
					game.fx.glow(Pecas.spot(g), one.tom, 0.7, 0.18, 1.4)
				elif randf() < 0.4:
					game.fx.sparks(Pecas.spot(g), one.tom, 3, 3.0, 0.045, 0.3, Vector3.UP, 120.0, -5.0)
		if not left:
			_mounts.remove_at(k)

## Acaba já o que estiver a meio.
func finish_mounts() -> void:
	for one in _mounts:
		for g in one.pecas:
			Pecas.rest(g)
	_mounts.clear()

## O que é de cada forma e conta para a luta: anda ao passo do jogo, como os golpes.
func step(dt: float) -> void:
	for base in _mods:
		_mods[base].tick(dt)

func carry(dt: float) -> void:
	for base in _mods:
		_mods[base].carry(dt)

func tick(dt: float) -> void:
	_mount(dt)
	if _busy <= 0.0 and who == null or _floors.is_empty() or _of != game.map:
		return
	_busy -= dt
	if who != null:
		for lay in _lays:
			lay.reach = minf(lay.reach + dt * SPEED * (0.35 + minf(lay.reach / 5.0, 1.0)), REACH)
	much = move_toward(much, 1.0 if who != null else 0.0, dt * (1.4 if who != null else 1.1))
	if _busy > 0.0:
		var goal := _base
		if who != null:
			goal = _colours(_lays[0].place)
			if halved() and other != null:
				# A luz é uma para os dois: fica a meio caminho.
				var his := _colours(_lays[-1].place)
				for what in ["clima", "key", "key_e", "fill", "fill_e"]:
					goal[what] = lerp(goal[what], his[what], 0.5)
				goal.ceu_c = his.ceu_a
				goal.ceu_d = his.ceu_b
		var go := 1.0 - exp(-dt * 4.0)
		for what in goal:
			# Sem céu próprio (a força a zero) as cores do céu entram já certas, sem passar pelo branco.
			if String(what).begins_with("ceu_") and (who == null or _now.clima.a < 0.02 or halved()):
				_now[what] = goal[what] if who != null else _now[what]
			else:
				_now[what] = lerp(_now[what], goal[what], go)
		_spread()
	_border(dt)
	var night: float = game.map._night
	var feet := [Vector3(99, 99, 0), Vector3(99, 99, 0)]
	for f in game.pilots:
		if f.visible and f.state != "fora" and f == game.leader(f.team):
			feet[f.team] = Vector3(f.position.x, f.position.z, clampf(1.0 - f.position.y * 1.6, 0.0, 1.0))
	for lay in _lays:
		if lay.place.estilo == 3:
			lay.paint.set_shader_parameter("pe_a", feet[0])
			lay.paint.set_shader_parameter("pe_b", feet[1])
		lay.paint.set_shader_parameter("onda", lay.reach * much)
		lay.paint.set_shader_parameter("noite", night)
	_air.set_shader_parameter("quanto", much)
	var lays := {}
	for lay in _lays:
		lays[lay.base] = lay
	game.garden.bloom(lays.get(3, {}), much, night, dt)
	world.bloom(lays, night, dt)
	if who == null and much <= 0.0 and _busy <= 0.0:
		for lay in _lays.duplicate():
			_drop(lay)
		for node in _floors:
			node.visible = false
		_motes.visible = false

func _colours(from: Dictionary) -> Dictionary:
	var c: Array = from.clima[game.place]
	return {"clima": Color(c[0], c[1], c[2], c[3]), "ceu_a": Color(from.ceu_a), "ceu_b": Color(from.ceu_b), "key": Color(from.key), "key_e": from.key_e, "fill": Color(from.fill), "fill_e": from.fill_e}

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
