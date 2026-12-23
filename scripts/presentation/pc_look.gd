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

## O que se pede ao motor uma vez, ao abrir.
static func start(root: Viewport) -> void:
	if not on():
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
	if not on_match:
		Input.set_custom_mouse_cursor(null)
		return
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
	Input.set_custom_mouse_cursor(_aim, Input.CURSOR_ARROW, Vector2(24, 24))

## Uma janela 3D (o ecrã, a do hangar, a do mapa): sombras das luzes pequenas e a malha sempre inteira.
static func window(view: Viewport) -> void:
	if not on():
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
	var scale := scale_now(view.get_visible_rect().size.y if view is SubViewport else float((view as Window).size.y), quality)
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if scale < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = scale

## Medido de meio em meio segundo, numa partida. O alvo são 58 imagens por segundo: um ecrã mais rápido mostra as que houver.
static func adapt(view: Viewport, measured: float, quality: int) -> bool:
	if not on():
		return false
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
	light.shadow_enabled = cast
	light.light_size = 0.12
	light.shadow_blur = 1.2
	light.shadow_opacity = 0.85
	light.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID
