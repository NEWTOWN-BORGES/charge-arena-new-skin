extends RefCounted
## A versão para PC (marca "pc_ultra" na exportação, tools/export_exe.sh), com o que os telemóveis não podem pagar: o motor
## Forward+, sombras verdadeiras e suaves do sol e dos tiros, oclusão e luz refletida no ecrã, o chão do campo a espelhar, brilho
## a sério e a imagem desenhada maior do que o ecrã. Numa placa sem Vulkan o jogo abre no motor dos telemóveis e nada disto se
## liga: fica com o aspeto do S23.

## Os testes e as capturas ligam-na e desligam-na: -1 é o que a versão for.
static var force := -1
static var _is := -1

static func build() -> bool:
	return force == 1 if force >= 0 else OS.has_feature("pc_ultra")

## Se é a versão para PC a correr no motor dela.
static func on() -> bool:
	if _is < 0:
		_is = 1 if RenderingServer.get_current_rendering_method() == "forward_plus" else 0
	return _is == 1 and build()

## O cenário pintado (de uma arena ou de um personagem) que recebe as sombras e as luzes dos tiros. Está na sua camada, onde só o
## sol entra: a luz de enchimento contava a dobrar.
const SCENERY := "res://shaders/pc/cenario.gdshader"
const SCENERY_LAYER := 2
## O mapa da cidade, com as sombras do sol (voltara_3d.gd).
const CITY := "res://shaders/pc/voltara_baked.gdshader"

static func scenery(node: VisualInstance3D) -> void:
	if on():
		node.layers = SCENERY_LAYER

static func fill(light: Light3D) -> void:
	if on():
		light.light_cull_mask = 0xFFFFF & ~SCENERY_LAYER

## Em 3.ª pessoa vê-se o horizonte. Os mundos das arenas foram feitos para se verem de cima: aqui ganham à volta o que lhes falta,
## um céu que se vira com a câmara e, conforme o sítio, mar, campo e serras até se perderem na névoa.
## "mar"/"chao": a que altura; "serra"/"monte": a cor e a altura no céu. As cores do céu são as do tema.
const AROUND := {
	"treino": {"chao": [-0.07, "7ab45f", "67a14f"], "arvores": ["699b49", 1.0, Rect2(-16, -26, 32, 50)], "serra": ["86aecb", 0.12], "monte": ["6aa45c", 0.060], "nuvens": 0.9},
	"farol": {"mar": -0.6, "agua": ["177c9e", "62d3cc"], "serra": ["7ba6c6", 0.050], "nuvens": 0.85},
	"recife": {"mar": -3.0, "agua": ["0c7a8c", "45cfc0"], "serra": ["7f9fb4", 0.055], "nuvens": 0.8},
	"estufa": {"chao": [-0.07, "70ae60", "5d9a54"], "arvores": ["5b9850", 1.1, Rect2(-14, -25, 28, 49)], "serra": ["8fb4c4", 0.10], "nuvens": 0.8},
	"coroa": {"chao": [-7.05, "9cc97e", "84b86c"], "arvores": ["6fa552", 1.9, Rect2(-40, -90, 80, 112)], "serra": ["8fb0d0", 0.13], "monte": ["93c084", 0.050], "nuvens": 0.85},
	"posto_05": {"mar": -0.8, "agua": ["16205c", "3f5cc4"], "serra": ["343c70", 0.085], "nuvens": 0.35, "estrelas": 0.5, "sol": 0.0},
	"tempestade": {"abaixo": "0a0f2c", "cidade": 1.0, "nuvens": 0.55, "estrelas": 0.25, "sol": 0.0},
	"observatorio": {"nuvens": 0.0, "estrelas": 1.5, "sol": 0.0},
	"santuario": {"nuvens": 0.0, "estrelas": 1.3, "sol": 0.0},
}

## As paredes do campo vêm cozidas no cenário: quem as sobe é o sombreador dele, que sabe por onde passa o contorno.
static func raise_ring(world: Node3D, outline: Array, times: float) -> void:
	var points := PackedVector2Array(outline.slice(0, 16))
	var count := points.size()
	points.resize(16)
	for piece in world.find_children("*", "MeshInstance3D", true, false):
		if piece.material_override is ShaderMaterial:
			piece.material_override.set_shader_parameter("anel", points)
			piece.material_override.set_shader_parameter("anel_n", count)
			piece.material_override.set_shader_parameter("muro", times)

static func _paint(shader: String, colors: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/pc/%s.gdshader" % shader)
	mat.set_shader_parameter("ruido", load("res://art/voltara/ruido.png"))
	for key in colors:
		mat.set_shader_parameter(key, colors[key])
	return mat

static func _spread(world: Node3D, mat: ShaderMaterial, level: float) -> void:
	var plane := MeshInstance3D.new()
	var flat := PlaneMesh.new()
	flat.size = Vector2(1000, 1000)
	plane.mesh = flat
	plane.material_override = mat
	plane.position.y = level
	plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(plane)

## O arvoredo à volta das arenas ao ar livre: uma só malha repetida, aos grupos, sempre no mesmo sítio e fora do cenário cozido
## (`clear`). `slim` alto dá ciprestes.
static func woods(world: Node3D, level: float, tone: Color, slim: float, clear: Rect2, air: Color, sun_way: Vector3) -> void:
	var tree := SurfaceTool.new()
	tree.begin(Mesh.PRIMITIVE_TRIANGLES)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.09
	trunk.bottom_radius = 0.15
	trunk.height = 1.3
	trunk.radial_segments = 6
	trunk.rings = 0
	tree.append_from(trunk, 0, Transform3D(Basis(), Vector3(0, 0.65, 0)))
	var wide := 1.0 / sqrt(slim)
	for ball in [[0.0, 1.95, 0.0, 1.0], [0.62, 1.62, 0.22, 0.66], [-0.55, 1.72, -0.30, 0.62], [0.08, 2.62, 0.10, 0.62]]:
		var crown := SphereMesh.new()
		crown.radius = 1.0
		crown.height = 2.0
		crown.radial_segments = 10
		crown.rings = 5
		var size := Vector3(wide, minf(slim, 1.5) * 0.92, wide) * float(ball[3])
		tree.append_from(crown, 0, Transform3D(Basis.from_scale(size), Vector3(ball[0] * wide, 0.35 + ball[1] * (0.65 + 0.35 * slim), ball[2] * wide)))
	var forest := MultiMesh.new()
	forest.transform_format = MultiMesh.TRANSFORM_3D
	forest.use_colors = true
	forest.mesh = tree.commit()
	var dice := RandomNumberGenerator.new()
	dice.seed = 77
	var spots: Array[Transform3D] = []
	var keep := clear.grow(11.0)
	for group in 150:
		var way := dice.randf() * TAU
		var middle := Vector2.from_angle(way) * lerpf(30.0, 340.0, pow(dice.randf(), 1.5))
		var spread := dice.randf_range(4.0, 17.0)
		for one in dice.randi_range(3, 15):
			var at := middle + Vector2(dice.randfn(), dice.randfn()) * spread
			var grown := dice.randf_range(1.25, 2.35)
			if not keep.has_point(at):
				spots.append(Transform3D(Basis(Vector3.UP, dice.randf() * TAU).scaled(Vector3(grown, grown * dice.randf_range(0.85, 1.25), grown)), Vector3(at.x, level, at.y)))
	forest.instance_count = spots.size()
	for k in spots.size():
		forest.set_instance_transform(k, spots[k])
		var shade := dice.randf_range(0.80, 1.14)
		forest.set_instance_color(k, Color(shade * dice.randf_range(0.92, 1.12), shade, shade * dice.randf_range(0.80, 1.05)))
	var stand := MultiMeshInstance3D.new()
	stand.name = "Arvoredo"
	stand.multimesh = forest
	stand.material_override = _paint("arvore", {"copa": tone, "ar": air, "sol": sun_way})
	stand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(stand)

## Devolve o céu, que anda com a câmara (arena_view.gd, update_state).
static func world_around(world: Node3D, id: String, theme: Dictionary, sun_way: Vector3) -> MeshInstance3D:
	if not on() or not theme.has("sky_low"):
		return null
	var spec: Dictionary = AROUND.get(id, {"nuvens": 0.0, "sol": 0.0})
	# Os sítios que o ECLIPSE corrompeu são de noite, na cor do néon dele.
	var night: bool = theme.has("corrupted")
	var dim := func(c: String) -> Color:
		var tone := Color(c)
		return tone.darkened(0.72).lerp(theme.sky_low, 0.25) if night else tone
	# A névoa: entre a cor do horizonte e a do céu, para o chão se perder nela sem ficar branco.
	var air: Color = (theme.sky_low as Color).lerp(theme.sky_mid, 0.42)
	var sky := {"alto": theme.sky_top, "meio": theme.sky_mid, "baixo": air, "abaixo": Color(spec.abaixo) if spec.has("abaixo") else air, "sol": sun_way,
		"nuvens": float(spec.get("nuvens", 0.0)) * (0.5 if night else 1.0), "estrelas": maxf(float(spec.get("estrelas", 0.0)), float(theme.get("stars", 0.0)) if night else 0.0),
		"sol_forca": 0.0 if night else float(spec.get("sol", 1.0))}
	if spec.has("cidade"):
		sky["cidade"] = spec.cidade
	if night or float(spec.get("sol", 1.0)) == 0.0:
		sky["nuvem"] = (theme.sky_low as Color).lightened(0.10)
		sky["nuvem_sombra"] = (theme.sky_mid as Color).darkened(0.25)
	for ridge in [["serra", "serra_alta"], ["monte", "monte_alto"]]:
		if spec.has(ridge[0]):
			sky[ridge[0]] = dim.call(spec[ridge[0]][0])
			sky[ridge[1]] = spec[ridge[0]][1]
	if spec.has("mar"):
		var level: float = spec.mar
		_spread(world, _paint("mar", {"fundo": dim.call(spec.agua[0]), "raso": dim.call(spec.agua[1]), "alto": theme.sky_mid, "ar": air, "sol": sun_way, "brilho": 0.0 if night else float(spec.get("sol", 1.0))}), level)
		world.get_child(world.get_child_count() - 1).material_override.render_priority = -20
		# O mar pintado do cenário sai: fica este.
		for piece in world.find_children("*", "MeshInstance3D", true, false):
			if piece.material_override is ShaderMaterial:
				piece.material_override.set_shader_parameter("seco", level + 0.04)
	if spec.has("chao"):
		_spread(world, _paint("longe", {"cor_a": dim.call(spec.chao[1]), "cor_b": dim.call(spec.chao[2]), "ar": air}), float(spec.chao[0]))
		if spec.has("arvores"):
			woods(world, float(spec.chao[0]), dim.call(spec.arvores[0]), spec.arvores[1], spec.arvores[2], air, sun_way)
	var dome := SphereMesh.new()
	dome.radius = 900.0
	dome.height = 1800.0
	dome.radial_segments = 48
	dome.rings = 24
	var far := MeshInstance3D.new()
	far.name = "Ceu"
	far.mesh = dome
	far.material_override = _paint("ceu", sky)
	far.material_override.render_priority = -100          # (não escreve profundidade: vai com os transparentes, antes de todos)
	far.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.custom_aabb = AABB(Vector3.ONE * -900.0, Vector3.ONE * 1800.0)
	world.add_child(far)
	return far

## Em 3.ª pessoa vê-se o campo de baixo: no PC cada tijolo assenta num bloco, os obstáculos e as paredes são mais altos e os tiros
## voam à altura do peito, em vez de rasparem o chão. Só o que se vê: as regras são as de todos.
const STAND := 0.42
const TALL := 1.7           # os obstáculos
const RING := 1.4           # as paredes do campo, com os aceleradores e as balizas
const FLIGHT := 0.72

# ---- 60 imagens por segundo, seja qual for a placa ----
# Só uma placa das maiores aguenta tudo no máximo e a imagem desenhada maior do que o ecrã. As outras (as dos portáteis: GTX 1050,
# 1060, 1650, 1660, RTX 2050 a 3050…) ficam em 60: o mesmo aspeto, com os efeitos a meia resolução, e uma escada por onde se
# desce ou sobe conforme os milissegundos que a placa leva em cada imagem. O degrau aprendido fica guardado de um dia para o outro.
static var _steady := -1
## Por ordem do que menos falta faz: [tamanho da imagem, MSAA, luz refletida, espelho do chão, cantos escuros, lado das sombras do
## sol, beira delas, tiros que fazem sombra]. (MSAA de 4 ou nenhum: com 2 a profundidade perdia-se, e com ela o espelho do chão e
## a lente, que desfocava o próprio robô no início e no hangar.)
const LADDER := [
	[1.00, Viewport.MSAA_4X, true, true, true, 4096, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, 3],
	[1.00, Viewport.MSAA_4X, false, true, true, 4096, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM, 2],
	[0.90, Viewport.MSAA_4X, false, true, true, 4096, RenderingServer.SHADOW_QUALITY_SOFT_LOW, 1],
	[0.80, Viewport.MSAA_4X, false, true, true, 4096, RenderingServer.SHADOW_QUALITY_SOFT_LOW, 0],
	[0.77, Viewport.MSAA_4X, false, false, true, 2048, RenderingServer.SHADOW_QUALITY_SOFT_LOW, 0],
	[0.67, Viewport.MSAA_4X, false, false, true, 2048, RenderingServer.SHADOW_QUALITY_SOFT_LOW, 0],
	[0.59, Viewport.MSAA_DISABLED, false, false, false, 2048, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, 0],
	[0.50, Viewport.MSAA_DISABLED, false, false, false, 1024, RenderingServer.SHADOW_QUALITY_HARD, 0],
]
## O melhor degrau de cada escolha nas opções: Leve, Médio, Máximo.
const BEST := [5, 3, 0]
const LATE := 14.0          # ms por imagem: daqui para cima, a placa está no limite dos 60
const EARLY := 8.6          # e daqui para baixo há folga para subir um degrau
static var rung := 1
static var _views: Array = []
static var _airs: Array = []
static var _spent := 0.0
static var _frames := 0
static var _late_for := 0
static var _early_for := 0
static var _wait := 12
static var _climbed := 99
## O que a placa levou, em média, no último meio segundo (ms), para o contador de imagens.
static var gpu_ms := 0.0

static func steady() -> bool:
	if _steady < 0:
		var card := RenderingServer.get_video_adapter_name()
		_steady = 1 if on() and (OS.has_feature("pc_60") or (card != "" and not strong_card(card))) else 0
		rung = first_rung(card)
	return _steady == 1

static func strong_card(card: String) -> bool:
	return RegEx.create_from_string("(?i)RTX\\s*(2080|30[6-9]0|40[6-9]0|50[6-9]0)|RX\\s*(6[7-9]\\d\\d|7[6-9]\\d\\d|90\\d\\d)|Arc.*[AB](5[78]0|7[5-7]0)|Apple M").search(card) != null

## Por onde se começa, antes de medir: as de portátil quase no topo; as mais antigas, a meio; as do processador, em baixo.
static func first_rung(card: String) -> int:
	if strong_card(card):
		return 0
	if RegEx.create_from_string("(?i)GTX\\s*(10[6-8]0|16\\d0)|RTX|RX\\s*\\d{4}|Arc").search(card) != null:
		return 1
	return 3 if RegEx.create_from_string("(?i)GeForce|Quadro|Radeon (RX|Pro)").search(card) != null else 5

## O degrau em uso, com a qualidade escolhida nas opções.
static func rung_now(quality: int) -> Array:
	return LADDER[clampi(maxi(rung, BEST[clampi(quality, 0, 2)]), 0, LADDER.size() - 1)]

## Em cada imagem: quanto levou a placa, somadas as janelas 3D que estão à vista.
static func sample() -> void:
	if not steady():
		return
	var total := 0.0
	for ref in _views:
		var view: Viewport = ref.get_ref()
		if view == null or not view.is_inside_tree():
			continue
		if view is SubViewport and not (view.get_parent() is CanvasItem and (view.get_parent() as CanvasItem).is_visible_in_tree()):
			continue
		total += RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid())
	_spent += total
	_frames += 1

## Meio segundo depois do outro, em todo o lado (menus também): desce depressa quando a placa não chega, sobe devagar quando há
## folga, e se a subida não se aguenta espera cada vez mais antes de tentar outra vez. Diz se mudou de degrau.
static func pace(fps: float, gpu: float, quality: int) -> bool:
	var low: int = BEST[clampi(quality, 0, 2)]
	rung = clampi(rung, low, LADDER.size() - 1)
	_climbed += 1
	var known: bool = gpu > 0.4
	var late: bool = gpu > LATE or (fps < 55.0 and (not known or gpu > 11.0))
	var early: bool = known and gpu < EARLY and fps > 57.0
	_late_for = _late_for + 1 if late else 0
	_early_for = _early_for + 1 if early else 0
	if _late_for >= 2 and rung < LADDER.size() - 1:
		if _climbed < 14:
			_wait = mini(_wait * 3, 720)          # a subida não se aguentou
		rung = mini(rung + (2 if gpu > 24.0 or (not known and fps < 32.0) else 1), LADDER.size() - 1)
		_late_for = 0
		_early_for = 0
		return true
	if _early_for >= _wait and rung > low:
		rung -= 1
		_early_for = 0
		_climbed = 0
		return true
	return false

## Põe tudo no degrau de agora: o motor, as janelas 3D e o ar de cada cena.
static func refit(quality: int) -> void:
	var now := rung_now(quality)
	RenderingServer.directional_shadow_atlas_set_size(now[5], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(now[6])
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_LOW if now[7] > 0 else RenderingServer.SHADOW_QUALITY_HARD)
	for k in range(_views.size() - 1, -1, -1):
		var view: Viewport = _views[k].get_ref()
		if view == null:
			_views.remove_at(k)
		else:
			sharpen(view, quality)
	for k in range(_airs.size() - 1, -1, -1):
		var env: Environment = _airs[k].get_ref()
		if env == null:
			_airs.remove_at(k)
		else:
			trim(env, quality)

## O que o degrau deixa ligado no ar de uma cena.
static func trim(env: Environment, quality: int) -> void:
	var now := rung_now(quality)
	env.ssil_enabled = now[2]
	env.ssr_enabled = now[3]
	env.ssao_enabled = now[4]
	env.ssr_max_steps = 48

## Para o contador de imagens: a placa, o que ela leva e o tamanho a que se desenha.
static func report(fps: float, quality: int) -> String:
	return "%d FPS · %.1f ms · %d%% · %s" % [roundi(fps), gpu_ms, roundi(float(rung_now(quality)[0]) * 100.0), RenderingServer.get_video_adapter_name().replace("NVIDIA GeForce ", "").replace("(TM)", "").replace("(R)", "")]

## O que se pede ao motor uma vez, ao abrir.
static func start(root: Viewport) -> void:
	if not on():
		return
	if steady():
		RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_MEDIUM, true, 0.5, 2, 50.0, 300.0)
		RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 50.0, 300.0)
		RenderingServer.environment_set_ssr_half_size(true)
		RenderingServer.environment_glow_set_use_bicubic_upscale(true)
		RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_LOW, false)
		window(root)
		refit(2)
		return
	RenderingServer.directional_shadow_atlas_set_size(8192, true)
	RenderingServer.directional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_ULTRA)
	RenderingServer.positional_soft_shadow_filter_set_quality(RenderingServer.SHADOW_QUALITY_SOFT_HIGH)
	RenderingServer.environment_set_ssao_quality(RenderingServer.ENV_SSAO_QUALITY_ULTRA, false, 0.6, 3, 60.0, 400.0)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_HIGH, false, 0.6, 4, 60.0, 400.0)
	RenderingServer.environment_glow_set_use_bicubic_upscale(true)
	RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_HIGH, true)
	RenderingServer.camera_attributes_set_dof_blur_bokeh_shape(RenderingServer.DOF_BOKEH_CIRCLE)
	window(root)

## Ecrã inteiro (sem mudar a resolução do ecrã) ou uma janela com a forma dele, ao centro.
static func place_window(window: Window, full: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if full:
		window.mode = Window.MODE_FULLSCREEN
		return
	window.mode = Window.MODE_WINDOWED
	var room := DisplayServer.screen_get_usable_rect(window.current_screen)
	window.size = Vector2i(Vector2(room.size) * 0.8)
	window.position = room.position + (room.size - window.size) / 2

## O ponteiro do rato numa partida: uma mira, na cor da equipa.
static var _aim: ImageTexture

static func reticle(on_match: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	if on_match:
		Input.set_custom_mouse_cursor(sight_art(), Input.CURSOR_ARROW, Vector2(24, 24))
	else:
		Input.set_custom_mouse_cursor(null)

static func sight_art() -> ImageTexture:
	if _aim == null:
		var art := Image.create(48, 48, false, Image.FORMAT_RGBA8)
		for y in 48:
			for x in 48:
				var from := Vector2(x + 0.5, y + 0.5) - Vector2(24, 24)
				var r := from.length()
				var ring := clampf(2.2 - absf(r - 16.0), 0.0, 1.0)
				var gap := clampf(absf(absf(from.x) - absf(from.y)) * 0.6 - 1.5, 0.0, 1.0)
				var dot := clampf(3.2 - r, 0.0, 1.0)
				var ink := maxf(ring * gap, dot)
				var edge := maxf(clampf(3.8 - absf(r - 16.0), 0.0, 1.0) * gap, clampf(5.0 - r, 0.0, 1.0)) * 0.55
				var tone := Color(0.02, 0.03, 0.06, edge).blend(Color(0.55, 0.92, 1.0, ink))
				art.set_pixel(x, y, tone)
		_aim = ImageTexture.create_from_image(art)
	return _aim

## Uma janela 3D (o ecrã, a do hangar, a do mapa): sombras das luzes pequenas e a malha sempre inteira.
static func window(view: Viewport) -> void:
	if not on():
		return
	if steady():
		view.positional_shadow_atlas_size = 2048
		view.positional_shadow_atlas_16_bits = true
		view.mesh_lod_threshold = 0.5
		view.anisotropic_filtering_level = Viewport.ANISOTROPY_8X
		view.use_debanding = true
		if not _views.any(func(ref): return ref.get_ref() == view):
			_views.append(weakref(view))
			RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(), true)
		sharpen(view, 2)
		return
	view.positional_shadow_atlas_size = 4096
	view.positional_shadow_atlas_16_bits = true
	view.mesh_lod_threshold = 0.0
	view.anisotropic_filtering_level = Viewport.ANISOTROPY_16X
	view.use_debanding = true

## Quantas vezes maior do que o ecrã se desenha: 1080 linhas passam a 1620; num ecrã de 4K já chega o tamanho dele.
static func supersample(lines: float, quality: int) -> float:
	return clampf(1800.0 / maxf(lines, 1.0), 1.0, 1.5) if quality >= 2 else 1.0

## Quando a placa não chega, o que se larga são píxeis, um degrau de cada vez; nem a luz nem as sombras mudam. Abaixo do tamanho
## do ecrã, a imagem é ampliada com FSR.
const STEPS := [1.0, 0.82, 0.67, 0.55, 0.45]
static var step := 0
## Já no último degrau e ainda sem chegar: largam-se a luz refletida e o espelho do chão, que são o mais caro.
static var lean := false
static var _slow := 0
static var _fast := 0
static var _patience := 40

static func scale_now(lines: float, quality: int) -> float:
	return supersample(lines, quality) * float(STEPS[step])

static func sharpen(view: Viewport, quality: int) -> void:
	if not on():
		return
	if steady():
		var now := rung_now(quality)
		view.msaa_3d = now[1]
		view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if now[0] < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
		view.scaling_3d_scale = now[0]
		return
	var scale := scale_now(view.get_visible_rect().size.y if view is SubViewport else float((view as Window).size.y), quality)
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = scale

## Medido de meio em meio segundo, numa partida. O alvo são 58 imagens por segundo: um ecrã mais rápido mostra as que houver.
static func adapt(view: Viewport, measured: float, quality: int) -> bool:
	if not on():
		return false
	if steady():
		gpu_ms = _spent / maxf(_frames, 1.0)
		_spent = 0.0
		_frames = 0
		if not pace(measured, gpu_ms, quality):
			return false
		refit(quality)
		return true
	if measured < 50.0:
		_slow += 1
		_fast = 0
	else:
		_slow = 0
		_fast = _fast + 1 if measured > 75.0 else 0
	if _slow >= 5 and step < STEPS.size() - 1:
		step += 1
		_slow = 0
		_patience = mini(_patience * 2, 400)
	elif _slow >= 8 and step == STEPS.size() - 1 and not lean:
		lean = true
		_slow = 0
	elif _fast >= _patience and step > 0:
		step -= 1
		_fast = 0
	else:
		return false
	sharpen(view, quality)
	return true

## O ar de uma cena 3D, por cima da cor que o jogo já lhe deu (ArenaFinish.environment).
static func environment(env: Environment, quality: int) -> void:
	if not on():
		return
	env.ssao_enabled = quality > 0
	env.ssao_radius = 0.75
	env.ssao_intensity = 2.4
	env.ssao_power = 1.5
	env.ssao_detail = 0.6
	env.ssao_light_affect = 0.12
	env.ssil_enabled = quality > 1 and not lean
	env.ssil_radius = 3.0
	env.ssil_intensity = 0.9
	env.ssil_normal_rejection = 1.0
	env.ssr_enabled = quality > 1 and not lean
	env.ssr_max_steps = 96
	env.ssr_fade_in = 0.12
	env.ssr_fade_out = 1.6
	env.ssr_depth_tolerance = 0.35
	env.glow_enabled = quality > 0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_intensity = 0.62
	env.glow_strength = 1.0
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.05
	env.glow_hdr_scale = 1.6
	for level in 7:
		env.set_glow_level(level, [0.0, 0.7, 1.0, 0.8, 0.5, 0.25, 0.0][level])
	if steady():
		trim(env, quality)
		if not _airs.any(func(ref): return ref.get_ref() == env):
			_airs.append(weakref(env))

## O sol, com sombras de beira suave: nítidas ao pé de quem as faz e mais largas ao longe.
static func sun(light: DirectionalLight3D, reach := 60.0) -> void:
	light.shadow_enabled = true
	light.light_angular_distance = 1.1
	light.shadow_blur = 1.0
	light.shadow_bias = 0.03
	light.shadow_normal_bias = 1.0
	light.shadow_opacity = 0.92
	light.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance = reach
	light.directional_shadow_fade_start = 1.0

## A objetiva do início e do hangar: o robô nítido, e o que está por trás dele a desfazer-se devagar.
static func lens(camera: Camera3D, away: float) -> void:
	if not on():
		return
	if camera.attributes == null:
		camera.attributes = CameraAttributesPractical.new()
	var glass: CameraAttributesPractical = camera.attributes
	glass.dof_blur_far_enabled = true
	glass.dof_blur_far_distance = away + 1.8
	glass.dof_blur_far_transition = 9.0
	glass.dof_blur_amount = 0.045

static func no_lens(camera: Camera3D) -> void:
	if on() and camera != null:
		camera.attributes = null

## A luz de um tiro ou de um impacto também faz sombra, mas só algumas ao mesmo tempo: cada uma desenha a cena outra vez.
const LAMP_SHADOWS := 6
static var _casting := 0

static func lamp(light: OmniLight3D, cast := true) -> void:
	if not on():
		return
	if steady():
		cast = cast and _casting < int(rung_now(2)[7])
		_casting += 1 if cast else 0
	light.shadow_enabled = cast
	light.light_size = 0.12
	light.shadow_blur = 1.2
	light.shadow_opacity = 0.85
	light.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
