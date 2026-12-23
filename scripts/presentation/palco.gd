extends CanvasLayer
## A arena numa janela 3D só dela, esticada para o ecrã: a versão do Samsung A15.
##
## Num telemóvel de GPU pequena o que pesa é o ecrã inteiro: 2,5 milhões de píxeis, 60 vezes por segundo. Aqui o 3D desenha-se
## com menos píxeis do que o ecrã tem (`zoom`), com as arestas limpas (MSAA, que nestas GPU quase não custa), e a cor do jogo
## aplica-se ao pôr a imagem no ecrã (shaders/palco.gdshader), em vez de noutra passagem. Os botões e os textos ficam por cima,
## à resolução do ecrã. Se o telemóvel não segura os 60 FPS, a janela encolhe: a cadência não baixa.
const LOOK := preload("res://shaders/palco.gdshader")
const TABLE := "res://art/color/a15_cor.png"
## A resolução com que se começa e a mais baixa a que se vai, em partes da do ecrã.
const TOP := 0.86
const LOW := 0.56
const STEP := 0.10
## Quantas medidas seguidas (de meio segundo) abaixo dos 60 fazem baixar.
const PATIENCE := 3
## As que se ignoram ao começar.
const GRACE := 8

static var _look: ShaderMaterial

var window := SubViewport.new()
var sheet := TextureRect.new()
var zoom := TOP
var slow := 0
## O que se media antes de baixar um degrau: se baixar não adiantou, o que prende é o processador, e a imagem volta ao que era.
var before := 0.0
var wait := 0
var settled := false
var grace := GRACE
var kept := false                  # a resolução veio guardada da última vez: não se mexe nela antes de se ver

## A cor do jogo numa tabela de 33 x 33 x 33 (tools/a15/cozer_cor.gd), para quem mostra uma janela 3D sem a correção do motor.
static func look() -> ShaderMaterial:
	if _look == null:
		var strip: Image = load(TABLE).get_image()
		strip.convert(Image.FORMAT_RGB8)
		var slices: Array[Image] = []
		for z in 33:
			slices.append(strip.get_region(Rect2i(z * 33, 0, 33, 33)))
		var table := ImageTexture3D.new()
		table.create(Image.FORMAT_RGB8, 33, 33, 33, false, slices)
		_look = ShaderMaterial.new()
		_look.shader = LOOK
		_look.set_shader_parameter("tabela", table)
	return _look

func _init() -> void:
	name = "Palco"
	layer = -10
	window.name = "Janela"
	window.handle_input_locally = false
	window.gui_disable_input = true
	window.audio_listener_enable_3d = true
	window.msaa_3d = Viewport.MSAA_4X
	window.positional_shadow_atlas_size = 0
	window.mesh_lod_threshold = 2.5
	window.size_2d_override_stretch = true
	window.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(window)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet.stretch_mode = TextureRect.STRETCH_SCALE
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.material = look()
	add_child(sheet)

func _ready() -> void:
	sheet.texture = window.get_texture()
	get_window().size_changed.connect(fit)
	fit()

## A janela com os píxeis que lhe cabem; quem lá está dentro continua a medir o ecrã como a interface o mede.
func fit() -> void:
	var glass: Vector2 = get_window().size
	window.size_2d_override = Vector2i(get_window().get_visible_rect().size)
	window.size = Vector2i(maxi(int(glass.x * zoom), 2), maxi(int(glass.y * zoom), 2))

## Por trás de um ecrã que tapa tudo (o mapa, o hangar) a arena não se desenha.
func show_arena(on: bool) -> void:
	sheet.visible = on
	window.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED

## Uma arena nova: recomeça a contar passados os primeiros instantes, em que ainda se monta, e tenta um degrau acima do que a
## última segurou.
func fresh() -> void:
	slow = 0
	wait = 0
	before = 0.0
	settled = false
	grace = GRACE
	if zoom < TOP and not kept:
		zoom = minf(zoom + STEP, TOP)
		fit()
	kept = false

## De meio em meio segundo, os FPS medidos. Devolve true quando a janela mudou de tamanho.
func adapt(measured: float, target: float = 60.0) -> bool:
	if settled:
		return false
	if grace > 0:
		grace -= 1
		return false
	if wait > 0:
		wait -= 1
		if wait == 0 and measured < before + 1.5 and measured < target * 0.95:
			# Menos píxeis e os mesmos FPS: não era a GPU. A imagem volta ao que era.
			zoom = minf(zoom + STEP, TOP)
			settled = true
			fit()
			return true
		return false
	slow = slow + 1 if measured < target * 0.95 else 0
	if slow < PATIENCE or zoom <= LOW + 0.001:
		return false
	slow = 0
	before = measured
	wait = 4
	zoom = maxf(zoom - STEP, LOW)
	fit()
	return true
