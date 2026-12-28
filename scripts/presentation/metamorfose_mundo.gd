extends Node3D
## O mundo que a forma traz consigo no hangar: quando o robô se transforma, o sítio dele dá lugar ao campo em flor do BROTO ou ao mar de
## nuvens do FAÍSCA, com o céu, a luz e o ar que têm na LUTA (fight_forms.gd); quando volta ao que era, volta também o sítio. Feito para
## se ver de um lado só: a câmara do hangar não anda à volta do robô, ele é que roda.

const Forms = preload("res://scripts/fight/fight_forms.gd")
const Flora = preload("res://scripts/fight/fight_flora.gd")
const LAND := preload("res://shaders/metamorfose_chao.gdshader")
const SKY := preload("res://shaders/metamorfose_ceu.gdshader")
## O céu de cada um: ao fundo, no alto, as nuvens à luz e à sombra, o sol, quantas nuvens a mais; e o ar em que as coisas se perdem.
const SKIES := {
	3: ["ffe9dc", "2f9cf0", "fff8f6", "dcaed0", "ffe9a8", 0.0, "a4d2ee"],
	7: ["cfe9ff", "0f5fdc", "ffffff", "86aeee", "ffdc80", 0.03, "b4d6ff"],
	9: ["fff0cc", "16a0cc", "fffdf6", "a6dfe6", "ffe2a0", 0.02, "bdeef2"],
}
const MEADOW := preload("res://shaders/fight_prado.gdshader")
const DUST := preload("res://shaders/fight_poalha.gdshader")
const RINGS := [0.0, 3.0, 6.0, 8.0, 10.0, 12.0, 14.0, 16.0, 18.0, 20.0, 22.5, 25.0, 28.0, 32.0, 36.0, 40.0, 44.0, 49.0, 55.0, 62.0, 70.0, 78.0, 86.0, 96.0, 110.0, 130.0]
## As cristas de cada terra, da mais perto para a mais longe: [a que distância, que largura, que altura].
const RIDGES := {0: [[22.0, 6.5, 1.8], [42.0, 11.0, 6.2], [84.0, 24.0, 15.5]], 2: [[17.0, 5.0, 0.9], [36.0, 10.0, 3.4], [78.0, 24.0, 10.5]], 3: [[26.0, 7.0, 0.7], [48.0, 10.0, 1.9], [86.0, 16.0, 4.2]]}
const TURNS := 84
## As peças de cada mundo: [malha, onde, tamanho, volta, quanto se perde no ar, quanto boia]. As primeiras veem-se com o telemóvel ao
## alto; as do fim, de lado, só num ecrã deitado.
const PIECES := {
	3: [["gigante1", Vector3(-1.85, 0, -8.2), 0.68, 0.35], ["gigante2", Vector3(1.95, 0, -9.4), 0.80, -0.4], ["folhagem0", Vector3(-1.7, -0.1, -9.6), 0.42, 0.2], ["folhagem1", Vector3(1.9, -0.1, -10.6), 0.42, -0.5],
		["gigante0", Vector3(-2.5, 0, -14.5), 0.95, 0.3], ["gigante1", Vector3(2.9, 0, -16.5), 1.05, -0.35], ["gigante2", Vector3(-0.9, 0, -22.0), 1.05, 0.1], ["gigante0", Vector3(1.9, 0, -27.0), 1.25, -0.1],
		["gigante1", Vector3(5.2, 0, -8.5), 1.0, -0.6], ["folhagem0", Vector3(-4.6, -0.1, -7.0), 0.9, 0.7], ["gigante2", Vector3(-6.4, 0, -10.0), 1.15, 0.5], ["folhagem1", Vector3(4.4, -0.1, -10.5), 0.9, -0.8], ["gigante0", Vector3(7.6, 0, -13.0), 1.3, -0.6], ["gigante0", Vector3(-9.0, 0, -15.0), 1.4, 0.5]],
	9: [["arco0", Vector3(0, -0.2, -10.5), 1.18, 0.0], ["navio0", Vector3(-2.7, 0.05, -17.0), 1.55, 0.95, 0.08, 0.10], ["navio0", Vector3(5.4, 0.3, -40.0), 2.6, -0.8, 0.30, 0.16],
		["onda0", Vector3(-1.72, -0.12, -3.7), 0.62, 0.55, 0.0, 0.03], ["onda2", Vector3(1.85, -0.12, -4.2), 0.60, -0.5, 0.0, 0.03], ["onda1", Vector3(-2.5, -0.2, -7.4), 1.05, 0.35, 0.02, 0.05], ["onda2", Vector3(2.7, -0.2, -8.6), 1.15, -0.4, 0.02, 0.05],
		["medusa0", Vector3(-1.22, 2.75, -4.8), 0.70, 0.4, 0.0, 0.12], ["medusa0", Vector3(1.32, 3.35, -6.4), 0.80, 1.2, 0.0, 0.14], ["medusa0", Vector3(-1.9, 4.7, -10.0), 1.00, 2.0, 0.04, 0.16], ["medusa0", Vector3(1.3, 5.6, -13.0), 1.10, 0.8, 0.06, 0.18],
		["peixe0", Vector3(1.02, 2.25, -3.4), 0.50, 1.9, 0.0, 0.07], ["peixe1", Vector3(-1.10, 1.75, -3.8), 0.52, -1.7, 0.0, 0.07], ["peixe1", Vector3(1.55, 1.55, -5.6), 0.62, 1.4, 0.0, 0.08], ["peixe0", Vector3(-1.75, 3.6, -7.4), 0.70, -1.5, 0.02, 0.10],
		["coral0", Vector3(-0.98, 0, -1.3), 0.80, 0.3], ["coral0", Vector3(1.18, 0, -1.9), 0.95, 1.5], ["concha0", Vector3(0.80, 0, -0.35), 0.62, -0.5], ["estrela0", Vector3(-0.70, 0, 0.42), 0.60, 0.9],
		["onda0", Vector3(0.9, -0.3, -22.0), 2.0, 0.1, 0.10, 0.10], ["onda2", Vector3(-5.4, -0.4, -27.0), 2.7, 0.4, 0.14, 0.12], ["onda1", Vector3(6.4, -0.4, -29.0), 3.1, -0.4, 0.16, 0.12], ["baleia0", Vector3(-6.0, 5.6, -38.0), 9.0, 1.3, 0.26, 0.5],
		["ostra0", Vector3(-4.3, 0, -6.2), 1.15, 0.6], ["ostra0", Vector3(4.3, 0, -6.2), 1.15, -0.6], ["onda0", Vector3(-6.4, -0.3, -9.0), 1.6, 0.7, 0.02, 0.06], ["onda2", Vector3(6.6, -0.3, -9.6), 1.6, -0.7, 0.02, 0.06], ["navio0", Vector3(14.0, 0.2, -31.0), 2.4, -1.2, 0.24, 0.14],
		["medusa0", Vector3(-4.6, 3.6, -8.0), 1.1, 0.0, 0.0, 0.15], ["medusa0", Vector3(4.9, 4.2, -9.0), 1.2, 0.6, 0.0, 0.15], ["peixe0", Vector3(3.6, 2.2, -5.0), 0.8, 1.7, 0.0, 0.09], ["peixe1", Vector3(-3.6, 2.6, -5.4), 0.8, -1.6, 0.0, 0.09]],
	7: [["portal0", Vector3(0, 0.1, -15.5), 1.16, 0.0, 0.12], ["taiko0", Vector3(-1.32, 0.0, -5.4), 0.72, 0.30, 0.0], ["taiko0", Vector3(1.32, 0.0, -5.4), 0.72, -0.30, 0.0],
		["pagode0", Vector3(4.1, 1.7, -47.0), 1.95, -0.25, 0.34, 0.25], ["nuvem2", Vector3(4.1, 0.6, -46.0), 3.2, 0.2, 0.30, 0.25], ["pagode0", Vector3(-6.6, 5.2, -74.0), 1.75, 0.3, 0.52, 0.35], ["nuvem1", Vector3(-6.6, 4.0, -73.0), 5.0, 0.0, 0.48, 0.35],
		["lanterna0", Vector3(-1.18, 3.15, -5.0), 0.62, 0.4, 0.0, 0.10], ["lanterna0", Vector3(1.36, 3.55, -6.8), 0.66, 1.2, 0.0, 0.12], ["lanterna0", Vector3(-1.95, 4.75, -11.0), 0.80, 2.0, 0.05, 0.14], ["lanterna0", Vector3(1.05, 5.55, -13.0), 0.85, 0.7, 0.06, 0.14],
		["lanterna0", Vector3(2.55, 4.30, -15.0), 0.90, 0.1, 0.08, 0.16], ["lanterna0", Vector3(-0.7, 6.9, -18.0), 0.95, 1.6, 0.12, 0.16],
		["nuvem0", Vector3(-1.75, -0.18, -2.9), 0.72, 0.2, 0.0, 0.03], ["nuvem1", Vector3(1.80, -0.12, -3.2), 0.92, -0.4, 0.0, 0.03], ["nuvem2", Vector3(-0.35, -0.42, -4.6), 0.86, 0.1, 0.0, 0.04], ["nuvem2", Vector3(-2.7, -0.3, -7.6), 1.05, 0.5, 0.03, 0.05],
		["nuvem0", Vector3(2.5, -0.3, -8.4), 1.35, -0.3, 0.03, 0.05], ["nuvem1", Vector3(0.2, -0.5, -10.0), 1.8, 0.0, 0.05, 0.05], ["nuvem2", Vector3(-3.4, -0.4, -18.0), 1.7, 0.3, 0.10, 0.08], ["nuvem0", Vector3(3.6, -0.4, -19.0), 2.1, -0.2, 0.10, 0.08],
		["nuvem1", Vector3(-5.2, 3.6, -36.0), 2.6, 0.2, 0.30, 0.3], ["nuvem2", Vector3(1.6, 8.6, -58.0), 2.7, 0.0, 0.44, 0.4], ["nuvem0", Vector3(-1.5, 12.5, -66.0), 2.6, 0.3, 0.50, 0.4],
		["portal0", Vector3(-12.5, 0.1, -26.0), 1.3, 0.35, 0.2], ["lanterna0", Vector3(-4.2, 3.6, -7.0), 0.75, 0.0, 0.0, 0.12], ["lanterna0", Vector3(4.4, 4.0, -8.0), 0.8, 0.5, 0.0, 0.12], ["lanterna0", Vector3(7.8, 5.2, -14.0), 0.95, 1.1, 0.06, 0.14], ["lanterna0", Vector3(-7.4, 5.0, -13.0), 0.9, 1.4, 0.06, 0.14],
		["taiko0", Vector3(-4.4, 0.0, -6.4), 0.95, 0.55, 0.0], ["taiko0", Vector3(4.4, 0.0, -6.4), 0.95, -0.55, 0.0], ["pagode0", Vector3(17.0, 2.5, -52.0), 2.4, -0.4, 0.38, 0.25], ["nuvem2", Vector3(17.0, 1.0, -51.0), 4.0, 0.0, 0.34, 0.25],
		["nuvem0", Vector3(-5.0, -0.3, -5.6), 1.5, 0.4, 0.0, 0.04], ["nuvem2", Vector3(5.2, -0.4, -6.0), 1.3, -0.2, 0.0, 0.04], ["nuvem1", Vector3(9.5, -0.4, -12.0), 2.3, 0.1, 0.05, 0.06], ["nuvem2", Vector3(-9.8, -0.5, -13.0), 2.0, 0.6, 0.05, 0.06]],
}

var game                               # a transformação (metamorfose.gd), que faz de partida para as peças da LUTA
var place := {}
var open := false
var _sky: Array = []
var _noise := FastNoiseLite.new()
var _place_set: Node3D                 # o sítio do robô, escondido enquanto isto se vê
var _air: Environment
var _had := {}                         # a luz ambiente que lá estava
var _land: MeshInstance3D
var _dome: MeshInstance3D
var _lamps: Array = []
var _dust: ShaderMaterial
var _meadow: Array = []
var _things: Array = []                # as peças que crescem: {mat, quando, bate}
var _plants: Array = []
var _t := 0.0
var _bolt := 1.6
var _beat := 0.0

func setup(p_game) -> void:
	game = p_game
	name = "MundoDaForma"
	visible = false
	place = Forms.PLACES.get(game.base, {})
	if place.is_empty():
		var tone: Color = game.tone
		place = {"ceu_a": tone.lerp(Color("20304c"), 0.45).to_html(false), "ceu_b": tone.lerp(Color("0c1430"), 0.84).to_html(false), "key": tone.lerp(Color.WHITE, 0.8).to_html(false), "key_e": 1.35, "fill": tone.lerp(Color.WHITE, 0.45).to_html(false), "fill_e": 0.85,
			"estilo": 1, "chao": [tone.to_html(false), tone.lerp(Color.WHITE, 0.6).to_html(false), tone.lerp(Color.WHITE, 0.45).to_html(false), tone.to_html(false)], "ar": [tone.lerp(Color.WHITE, 0.35).to_html(false), tone.to_html(false)], "sobe": 1.7, "grao": 0.055, "estica": 2.4}
	_make_sky()
	_make_land()
	_make_dust()
	if game.base == 3:
		_make_meadow()
	elif PIECES.has(game.base):
		_make_things()

static func _rgb(hex: String) -> Vector3:
	var c := Color(hex)
	return Vector3(c.r, c.g, c.b)

func _make_sky() -> void:
	var ball := SphereMesh.new()
	ball.radius = 190.0
	ball.height = 380.0
	ball.radial_segments = 32
	ball.rings = 16
	var mat := ShaderMaterial.new()
	mat.shader = SKY
	mat.render_priority = -100
	mat.set_shader_parameter("ruido", Forms.NOISE)
	_sky = SKIES.get(game.base, [place.ceu_a, place.ceu_b, place.ar[0], place.ceu_a, place.key, -0.06, place.ceu_a])
	for k in 5:
		mat.set_shader_parameter(["baixo", "alto", "clara", "sombra", "sol_cor"][k], _rgb(_sky[k]))
	mat.set_shader_parameter("cheio", _sky[5])
	_dome = _show(ball, mat)
	for one in [["key", Vector3(-0.50, 0.72, 0.55), 1.0], ["fill", Vector3(0.55, 0.45, -0.8), 1.25]]:
		var lamp := DirectionalLight3D.new()
		lamp.shadow_enabled = false
		lamp.light_color = Color(String(place[one[0]]))
		lamp.light_energy = float(place[one[0] + "_e"]) * float(one[2]) * 0.86
		lamp.transform = Transform3D(Basis.looking_at(-(one[1] as Vector3).normalized(), Vector3.UP), Vector3.ZERO)
		add_child(lamp)
		_lamps.append(lamp)

func _show(mesh: Mesh, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	return node

## A altura da terra: plana ao pé dele, e depois colinas, ou montes de nuvens.
func _height(noise: FastNoiseLite, x: float, z: float) -> float:
	var r := Vector2(x, z).length()
	if not RIDGES.has(place.estilo):
		return 0.0
	var h := 0.0
	for one: Array in RIDGES[place.estilo]:
		var way := Vector2(x, z) / maxf(r, 0.01) * float(one[0])
		var far: float = float(one[0]) * (1.0 + 0.16 * noise.get_noise_2d(way.x * 1.4 + 90.0, way.y * 1.4))
		var u: float = (r - far) / float(one[1])
		h = maxf(h, exp(-u * u) * float(one[2]) * (0.62 + 0.75 * noise.get_noise_2d(way.x * 2.1 + float(one[0]), way.y * 2.1)))
	if place.estilo == 2:
		h += smoothstep(7.0, 18.0, r) * ((1.0 - 2.6 * absf(noise.get_noise_2d(x * 4.2, z * 4.2))) * (0.42 + 0.026 * r) - 0.55)
	return h

func _make_land() -> void:
	var noise := _noise
	noise.seed = 12
	noise.frequency = 0.022
	noise.fractal_octaves = 2
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: float in RINGS:
		for k in TURNS + 1:
			# Mais apertado à frente da câmara, que é o que se vê.
			var u := 2.0 * k / TURNS - 1.0
			var a := PI * signf(u) * (0.35 * absf(u) + 0.65 * u * u)
			var x := sin(a) * r
			var z := -cos(a) * r
			tool.set_smooth_group(0)
			tool.add_vertex(Vector3(x, _height(noise, x, z) - 0.004, z))
	for i in RINGS.size() - 1:
		for k in TURNS:
			var a := i * (TURNS + 1) + k
			var b := a + TURNS + 1
			for n in [a, b, a + 1, a + 1, b, b + 1]:
				tool.add_index(n)
	tool.generate_normals()
	var mat := ShaderMaterial.new()
	mat.shader = LAND
	mat.set_shader_parameter("ruido", Forms.NOISE)
	mat.set_shader_parameter("estilo", place.estilo)
	for k in 4:
		mat.set_shader_parameter(["cor_a", "cor_b", "cor_c", "cor_d"][k], _rgb(place.chao[k]))
	mat.set_shader_parameter("ar", _rgb(_sky[6]))
	_land = _show(tool.commit(), mat)

func _make_dust() -> void:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	var card := QuadMesh.new()
	card.size = Vector2.ONE * 2.0
	many.mesh = card
	many.instance_count = 60 if game.quality_level > 1 else 26
	for k in many.instance_count:
		many.set_instance_transform(k, Transform3D.IDENTITY)
		many.set_instance_color(k, Color.WHITE)
		many.set_instance_custom_data(k, Color(randf(), randf(), randf(), randf()))
	_dust = ShaderMaterial.new()
	_dust.shader = DUST
	_dust.set_shader_parameter("caixa", Vector3(2.6, 4.2, 4.0))
	_dust.set_shader_parameter("sobe", float(place.sobe) * 0.6)
	_dust.set_shader_parameter("tamanho", float(place.grao) * 0.42)
	_dust.set_shader_parameter("estica", float(place.estica))
	_dust.set_shader_parameter("cor_a", _rgb(place.ar[0]))
	_dust.set_shader_parameter("cor_b", _rgb(place.ar[1]))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = _dust
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-4, -1, -5), Vector3(8, 7, 10))
	add_child(node)

## O prado: a erva e as margaridas da LUTA, aos tufos, mais cerradas ao pé dele; as flores grandes nascem com as outras plantas.
func _make_meadow() -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 78
	for one in [["relva", 760, 0.17, 0.36, 4], ["margarida", 190, 0.17, 0.28, 3]]:
		var many := int(float(one[1]) * (1.0 if game.quality_level > 1 else 0.5))
		var list: Array = []
		while list.size() < many:
			var deep := pow(dice.randf(), 1.5) * 15.0
			var mid := Vector3(dice.randf_range(-1.0, 1.0) * (1.7 + deep * 0.42), 0, 1.7 - deep)
			for k in int(one[4]):
				var at := mid + Vector3(dice.randfn(0.0, 0.26), 0, dice.randfn(0.0, 0.26))
				if at.length() < 0.62 or absf(at.x) < 0.5 and at.z > 0.0:
					continue                     # os pés dele ficam à vista
				var size := dice.randf_range(one[2], one[3]) * (1.0 + deep * 0.05)
				list.append([Transform3D((Basis(Vector3.UP, dice.randf() * TAU) * Basis(Vector3.RIGHT, dice.randf_range(-0.16, 0.16))).scaled(Vector3(size * 1.2, size, size * 1.2)), at), Color(dice.randf(), dice.randf(), dice.randf(), 1.0)])
		var mat := ShaderMaterial.new()
		mat.shader = MEADOW
		_meadow.append(mat)
		var node := MultiMeshInstance3D.new()
		node.multimesh = game.flora._many(one[0], list)
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.custom_aabb = AABB(Vector3(-12, -1, -16), Vector3(24, 5, 20))
		add_child(node)

func _make_things() -> void:
	var list: Array = PIECES[game.base]
	var rich: bool = game.quality_level > 1
	for k in list.size():
		var one: Array = list[k]
		if not rich and (k % 3 == 2 and String(one[0]).begins_with("nuvem") or k > 24):
			continue
		var node: MeshInstance3D = game.world.piece(game.base, one[0])
		node.transform = Transform3D(Basis(Vector3.UP, one[3]).scaled(Vector3.ONE * float(one[2])), one[1])
		add_child(node)
		var mat: ShaderMaterial = node.material_override
		mat.set_shader_parameter("cresce", 0.0)
		mat.set_shader_parameter("boia", float(one[5]) / float(one[2]) if one.size() > 5 else 0.0)
		mat.set_shader_parameter("ar", Color(String(_sky[6])) * Color(1, 1, 1, 0) + Color(0, 0, 0, float(one[4]) if one.size() > 4 else 0.0))
		_things.append({"mat": mat, "quando": 0.10 + minf((one[1] as Vector3).length() / 34.0, 0.9), "bate": String(one[0]).begins_with("taiko") or String(one[0]).begins_with("ostra"), "feito": false})
		if game.base == 9:
			mat.set_shader_parameter("nada", 1.0 if String(one[0]).begins_with("peixe") else -1.0 if String(one[0]).begins_with("baleia") else 0.0)

## Um instante à vista, do tamanho de um grão, para o telemóvel compilar tudo antes de fazer falta.
func warm() -> void:
	visible = true
	for node in [_dome, _land]:
		node.scale = Vector3.ONE * 0.0002
		node.position = Vector3(0, 0.9, 0)
	for lamp in _lamps:
		lamp.visible = false
	var tree := get_tree()
	await tree.process_frame
	await tree.process_frame
	await tree.process_frame
	if not open:
		visible = false
	_settle()

func _settle() -> void:
	for node in [_dome, _land]:
		node.scale = Vector3.ONE
		node.position = Vector3.ZERO
	for lamp in _lamps:
		lamp.visible = true

## O sítio do robô sai de cena e este entra. (Por baixo do clarão: é num só instante.)
func enter(where: Node3D) -> void:
	open = true
	_t = 0.0
	_settle()
	visible = true
	_dust.set_shader_parameter("quanto", 1.0)
	_place_set = where
	_place_set.visible = false
	_place_set.get_node("SkyLayer").visible = false
	_air = _place_set.env
	_had = {"cor": _air.ambient_light_color, "forca": _air.ambient_light_energy, "claro": _air.adjustment_brightness}
	_air.ambient_light_color = Color(String(place.fill)).lerp(Color(String(place.ceu_b)), 0.18)
	_air.ambient_light_energy = 0.66
	_air.adjustment_brightness = 1.05        # ao ar livre há mais luz do que no sítio dele
	for g in _things:
		g.feito = false
		g.mat.set_shader_parameter("cresce", 0.0)
	if game.base == 3:
		for one: Array in PIECES[3].slice(0, 14 if game.quality_level > 1 else 7):
			var at: Vector3 = one[1]
			at.y = _height(_noise, at.x, at.z) - 0.06
			var p: Dictionary = game.flora.grow(one[0], at, float(one[3]), 0.55 + (one[1] as Vector3).length() * 0.045, 0.2, 0.3, one[2], true)
			p.node.reparent(self)
			p.stay = true
			_plants.append(p)

func leave() -> void:
	if not open:
		return
	open = false
	visible = false
	for p in _plants:
		p.stay = false
		p.t = p.up + p.hold + p.down
	_plants = []
	if is_instance_valid(_place_set):
		_place_set.visible = true
		_place_set.get_node("SkyLayer").visible = true
		_air.ambient_light_color = _had.cor
		_air.ambient_light_energy = _had.forca
		_air.adjustment_brightness = _had.claro

## `wave`: até onde já chegou o tapete, que é quando a erva nasce.
func tick(dt: float, wave: float) -> void:
	if not open:
		return
	_t += dt
	for mat in _meadow:
		mat.set_shader_parameter("onda", wave)
		mat.set_shader_parameter("pe_a", Vector3.ZERO)
	_beat = pow(1.0 - fposmod(game.song_at() / (0.66667 if game.base == 9 else 0.41379), 1.0), 5.0) * 0.8
	for g in _things:
		if not g.feito:
			var k := clampf((_t - float(g.quando)) / 0.62, 0.0, 1.0)
			g.mat.set_shader_parameter("cresce", 1.0 - pow(1.0 - k, 2.4))
			g.feito = k >= 1.0
		if g.bate:
			g.mat.set_shader_parameter("bate", _beat)
	if game.base == 7:
		_bolt -= dt
		if _bolt <= 0.0:
			_bolt = randf_range(1.8, 4.2)
			_far_bolt()
	elif game.base == 9:
		_bolt -= dt
		if _bolt <= 0.0:
			_bolt = randf_range(4.0, 7.5)
			var left := randf() < 0.5
			whale(Vector3(-3.4 if left else 3.4, 0, randf_range(-24.0, -13.0)), Vector3.RIGHT if left else Vector3.LEFT, randf_range(4.6, 6.4))

## Uma baleia salta, dá a volta no ar e mergulha.
func whale(at: Vector3, way: Vector3, size: float) -> void:
	var side := Vector3.UP.cross(way).normalized()
	_leap("baleia0", at, 1.9, func(k: float) -> Transform3D:
		var a := lerpf(-0.25, PI + 0.35, k)
		var nose := (way * sin(a) + Vector3.UP * cos(a)).normalized()
		return Transform3D(Basis(side, nose.cross(side), nose) * Basis.from_scale(Vector3.ONE * size), at + way * size * lerpf(-0.18, 0.62, k) + Vector3(0, size * (1.15 * sin(PI * k) - 0.62), 0)))
	game.look.later(0.10, func() -> void:
		game.fx.smoke(at + Vector3(0, 0.2, 0), Color("eafcff"), 6, size * 0.16, 0.9, size * 0.3, 1.0))
	game.sound.at("baleia", at, 0.30, randf_range(0.9, 1.1))

## Um peixe salta da água ao pé dele.
func fish(at: Vector3, way: Vector3, high: float) -> void:
	var side := Vector3.UP.cross(way).normalized()
	_leap("peixe%d" % (randi() % 2), at, 0.85, func(k: float) -> Transform3D:
		var fall := (way * 1.2 + Vector3(0, high * cos(PI * k) * 3.0, 0)).normalized()
		return Transform3D(Basis(side, fall.cross(side), fall) * Basis.from_scale(Vector3.ONE * maxf(0.42 * sin(PI * minf(k * 1.15, 1.0)), 0.003)), at + way * (0.7 * k - 0.35) + Vector3(0, high * sin(PI * k), 0)))
	for k in 2:
		game.look.later(0.80 * k, func() -> void: game.look.ring(at + way * (0.7 * k - 0.35) + Vector3(0, 0.03, 0), 0.05, 0.42, 0.018, Color("eafcff"), 0.45))

func _leap(what: String, _at: Vector3, life: float, where: Callable) -> void:
	var node: MeshInstance3D = game.world.piece(9, what)
	node.material_override.set_shader_parameter("nada", 1.0 if what.begins_with("peixe") else -1.0)
	add_child(node)
	game.look.act(node, life, func(n: Node3D, k: float, _d: float) -> void:
		n.visible = open
		n.global_transform = where.call(k))

## Um raio lá ao fundo, por trás das nuvens.
func _far_bolt() -> void:
	var spot := Vector3(randf_range(-7.0, 7.0), 0, randf_range(-44.0, -30.0))
	var list: Array = []
	var x := 0.0
	for k in 9:
		x += randf_range(-1.0, 1.0)
		list.append(spot + Vector3(x, 19.0 - 19.0 * k / 8.0, 0))
	game.look.bolts.stroke(list, 0.075, Color("fff3c4"), 0.30, 0.45)
	game.sound.at("trovao", spot, 0.20, randf_range(0.62, 0.85))
