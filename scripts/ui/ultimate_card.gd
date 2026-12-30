extends Control
## O cartão da ultimate: quando alguém a lança, um rasgão corre o ecrã de lado a lado, abre-se, e de lá salta o robô a conjurá-la,
## com o nome dela e uma frase dele. O teu corre da esquerda e fica no teu meio-campo; o do rival vem da direita, ao contrário, no
## dele. Enquanto lá está, a partida quase para (arena_rules.gd, `cinematic`). Desenhado para 720 de largura.

const Skins = preload("res://scripts/progression/skins.gd")
const Powers = preload("res://scripts/gameplay/powers.gd")
const Lines = preload("res://scripts/progression/ultimate_lines.gd")
const Shards = preload("res://scripts/presentation/shards.gd")
const Mark = preload("res://scripts/ui/combo_mark.gd")
const MapKey = preload("res://scripts/ui/map_key.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const BAND = preload("res://shaders/ult_rasgo.gdshader")
const ROBOT = preload("res://shaders/ult_robo.gdshader")
const FLARE = preload("res://shaders/ult_clarao.gdshader")
const ART := "res://art/ui/cards/ult/cast_%d.webp"      # tools/render_ultimates.gd e tools/art/ult_cast.py
const ART_SIZE := Vector2(1200, 1140)
const ART_AXIS := Vector2(640, 1060)                     # onde está a cintura na imagem
const ART_SCALE := 0.60                                  # unidades por ponto da imagem
# Onde cada um junta o poder, na imagem (o que o tools/art/ult_cast.py diz).
const SPOTS := {0: Vector2(0.038, 0.749), 1: Vector2(0.961, 0.573), 2: Vector2(0.103, 0.365), 3: Vector2(0.155, 0.623), 4: Vector2(0.061, 0.415), 5: Vector2(0.778, 0.869), 6: Vector2(0.264, 0.76), 7: Vector2(0.095, 0.414), 8: Vector2(0.095, 0.313), 9: Vector2(0.032, 0.288), 10: Vector2(0.033, 0.035), 11: Vector2(0.013, 0.835), 12: Vector2(0.954, 0.58), 13: Vector2(0.135, 0.406), 14: Vector2(0.144, 0.624), 15: Vector2(0.089, 0.447), 16: Vector2(0.729, 0.885), 17: Vector2(0.256, 0.753), 18: Vector2(0.101, 0.42), 19: Vector2(0.088, 0.319), 20: Vector2(0.028, 0.327), 21: Vector2(0.033, 0.065), 22: Vector2(0.076, 0.701), 23: Vector2(0.02, 0.839)}

# O fundo é a cor do robô, menos nestes, em que ela e a do poder davam uma cor suja.
const DEEPS := {6: "2f6fb0", 17: "1d5594", 8: "128a78", 19: "7a1c66"}

const BOX := Vector2(900, 440)
const TALL := 150.0                  # metade da altura da faixa
const LEAN := -0.095                 # a inclinação de tudo
const AXIS := 396.0                  # onde fica o corpo, do lado de onde vem (do outro lado, ao espelho)
const RUN := 0.11                    # o rasgão a correr
const TEAR := 0.13                   # a abrir-se
const STAY := 1.34                   # quanto tempo está no ecrã, até começar a fechar
const LEAVE := 0.17
const UNSEEN := 0.004                # desenha-se uma vez sem se ver, para não haver um soluço na primeira ultimate

var skin := 0
var id := ""
var words := ""
var title := ""
var who := ""
var mine := true
var age := 10.0
var tone := Color.CYAN
var spot := Vector2.ZERO             # o meio da faixa, no ecrã
var turns: Dictionary = {}           # a vez de cada robô na lista das frases
var pictures: Dictionary = {}        # as imagens desta partida, já carregadas
var _pending := {}
var warming := 0
var blank: ImageTexture

var tilt: Control
var band: ColorRect
var robot: TextureRect
var flare: ColorRect
var ink: Control

func _init() -> void:
	name = "UltimateCard"
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	set_process(false)
	hide()

func _ready() -> void:
	tilt = Control.new()
	tilt.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(tilt)
	band = ColorRect.new()
	band.material = _painted(BAND, {"box": BOX, "tall": TALL})
	band.position = -BOX * 0.5
	band.size = BOX
	robot = TextureRect.new()
	robot.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	robot.stretch_mode = TextureRect.STRETCH_SCALE
	robot.size = ART_SIZE * ART_SCALE
	robot.material = _painted(ROBOT, {"extent": ART_SIZE * ART_SCALE, "tall": TALL})
	flare = ColorRect.new()
	flare.size = Vector2.ONE * 330.0
	flare.material = _painted(FLARE, {})
	ink = Control.new()
	ink.draw.connect(_draw_words)
	MapKey.icon_filter(ink)
	for part in [band, robot, flare, ink]:
		part.mouse_filter = MOUSE_FILTER_IGNORE
		tilt.add_child(part)

func _painted(shader: Shader, values: Dictionary) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	for key in values:
		mat.set_shader_parameter(key, values[key])
	return mat

## As imagens de quem joga esta partida, pedidas antes de fazerem falta; e o cartão desenhado uma vez sem se ver.
func prepare(skins: Array) -> void:
	var kept: Dictionary = {}
	for one in skins:
		var key := int(one)
		if pictures.has(key):
			kept[key] = pictures[key]
		elif _pending.has(key) or (ResourceLoader.exists(ART % key) and ResourceLoader.load_threaded_request(ART % key) == OK):
			_pending[key] = true
			kept[key] = null
	pictures = kept
	if age >= STAY + LEAVE and not skins.is_empty():
		# Os desenhos e as letras ficam prontos agora, e não no instante em que alguém a lança.
		skin = clampi(int(skins[0]), 0, Skins.CATALOG.size() - 1)
		id = String(Skins.CATALOG[skin].get("ultimate", ""))
		id = id if id != "" else "sun_beam"
		title = String(Powers.entry(id).name)
		who = String(Skins.CATALOG[skin].name)
		words = Lines.of(skin, int(turns.get(skin, 0)))
		if blank == null:
			blank = ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
		robot.texture = blank
		warming = 3
		set_process(true)

func picture(key: int) -> Texture2D:
	if pictures.get(key) == null and ResourceLoader.exists(ART % key):
		pictures[key] = ResourceLoader.load_threaded_get(ART % key) if _pending.erase(key) else load(ART % key)
	return pictures.get(key)

## Cada cartão recolhe os pedidos que fez, mesmo que a partida acabe
## sem uma ultimate ou a equipa mude antes de chegar o desenho.
func _collect(wait := false) -> void:
	for key in _pending.keys():
		var path := ART % key
		if wait or ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			var texture := ResourceLoader.load_threaded_get(path)
			_pending.erase(key)
			if pictures.has(key):
				pictures[key] = texture

func _exit_tree() -> void:
	_collect(true)

## A cor do poder de cada um.
static func hue(key: int, power: String) -> Color:
	var base: int = Skins.base_of(key)
	if base == 5:
		return Color(Shards.BLOOD if key == Shards.RUBRO else Shards.VOID)
	var own: Dictionary = Skins.CATALOG[clampi(key, 0, Skins.CATALOG.size() - 1)]
	var said := String(own.get("ult_color", own.get("light", "")))
	return Color(said) if said != "" else (Color("4fe0ff") if key == 0 else Mark.hue(power))

func cast(key: int, power: String, own: bool, at: Vector2) -> void:
	var entry := Powers.entry(power)
	if entry.is_empty() or key < 0 or key >= Skins.CATALOG.size():
		return
	skin = key
	id = power
	mine = own
	spot = at
	title = String(entry.name)
	who = String(Skins.CATALOG[key].name)
	words = Lines.of(key, int(turns.get(key, 0)))
	turns[key] = int(turns.get(key, 0)) + 1
	tone = hue(key, power)
	robot.texture = picture(key)
	dress()
	age = 0.0
	warming = 0
	show()
	set_process(true)
	place()

func dress() -> void:
	var body := String(Skins.CATALOG[skin].get("body", ""))
	var deep: Color = Color(DEEPS[skin]) if DEEPS.has(skin) else (Color(body) if body != "" else tone).lerp(tone, 0.30)
	# (Um amarelo escuro é castanho: os quentes descem para o laranja e para o vermelho.)
	var warm: float = deep.h - 0.050 if deep.h > 0.055 and deep.h < 0.19 else deep.h
	deep = Color.from_hsv(warm, clampf(maxf(deep.s, 0.35) * 1.30, 0.45, 0.92), clampf(deep.v * 0.80, 0.30, 0.66))
	var seed := float((skin * 7 + int(turns.get(skin, 0)) * 3) % 50)
	for part in [band, robot]:
		part.material.set_shader_parameter("seed", seed)
		part.material.set_shader_parameter("tone", tone)
	band.material.set_shader_parameter("deep", deep)
	band.material.set_shader_parameter("side", 1.0 if mine else -1.0)
	robot.material.set_shader_parameter("mirror", 0.0 if mine else 1.0)
	flare.material.set_shader_parameter("tone", tone)

func quiet() -> void:
	age = 10.0
	warming = 0
	hide()
	set_process(not _pending.is_empty())

func busy() -> bool:
	return visible and age < STAY + LEAVE

func _process(dt: float) -> void:
	if not _pending.is_empty():
		_collect()
	if warming > 0:
		# Fora de vista: só para a placa gráfica preparar os três desenhos.
		warming -= 1
		visible = warming > 0
		age = STAY * 0.5
		for part in [band, robot, flare]:
			part.material.set_shader_parameter("solid", UNSEEN)
		ink.modulate.a = UNSEEN
		place(false)
		if warming == 0:
			quiet()
		return
	age += dt
	if age >= STAY + LEAVE:
		quiet()
		return
	place()

static func out(x: float) -> float:                 # chega depressa, passa um nada e assenta
	x = clampf(x, 0.0, 1.0)
	return 1.0 + 2.2 * pow(x - 1.0, 3.0) + 1.2 * pow(x - 1.0, 2.0)

func place(seen: bool = true) -> void:
	var k: float = size.x / 720.0
	var hand := 1.0 if mine else -1.0
	tilt.position = spot
	tilt.rotation = LEAN
	tilt.scale = Vector2.ONE * k * (1.0 if mine else 0.94)
	var going := clampf((age - STAY) / LEAVE, 0.0, 1.0)
	var open := out((age - RUN * 0.8) / TEAR) * (1.0 - going * going)
	var flash := 1.0 - clampf((age - RUN) / 0.16, 0.0, 1.0)
	var come := out((age - RUN) / 0.20)
	var axis := hand * (AXIS - 360.0)
	var slide := -hand * 420.0 * (1.0 - come) + hand * 5.0 * age + hand * 900.0 * going * going
	var waist := Vector2(axis + slide, TALL + 12.0)
	var foot := Vector2(ART_AXIS.x if mine else ART_SIZE.x - ART_AXIS.x, ART_AXIS.y)
	var grow := 1.0 + 0.10 * (1.0 - come) + 0.012 * age
	robot.size = ART_SIZE * ART_SCALE * grow
	robot.position = waist - foot * ART_SCALE * grow
	var point: Vector2 = SPOTS.get(skin, Vector2(0.3, 0.5))
	if not mine:
		point.x = 1.0 - point.x
	var focus: Vector2 = robot.position + point * robot.size
	flare.position = focus - flare.size * 0.5
	# Os raios abrem-se por trás da cabeça dele, um pouco puxados para o poder.
	band.material.set_shader_parameter("focus", (waist - Vector2(0, 250.0)).lerp(focus, 0.22))
	band.material.set_shader_parameter("open", maxf(open, 0.03))
	band.material.set_shader_parameter("wipe", clampf(age / RUN, 0.0, 1.0))
	band.material.set_shader_parameter("clock", age)
	band.material.set_shader_parameter("flash", flash * 0.9)
	robot.material.set_shader_parameter("open", maxf(open, 0.03))
	robot.material.set_shader_parameter("origin", robot.position)
	robot.material.set_shader_parameter("extent", robot.size)
	robot.material.set_shader_parameter("flash", flash)
	flare.material.set_shader_parameter("clock", age)
	robot.visible = robot.texture != null and age > RUN * 0.9 or not seen
	flare.visible = age > RUN + 0.10 or not seen
	if seen:
		band.material.set_shader_parameter("solid", 1.0)
		robot.material.set_shader_parameter("solid", 1.0)
		flare.material.set_shader_parameter("solid", clampf((age - RUN - 0.10) / 0.12, 0.0, 1.0) * (1.0 - going))
		ink.modulate.a = 1.0
	ink.queue_redraw()

## O nome numa placa da cor do poder, por cima da borda rasgada; por baixo, a frase; e o robô, numa etiqueta pequena.
func _draw_words() -> void:
	if title == "" or age < RUN:
		return
	var hand := 1.0 if mine else -1.0
	var going := clampf((age - STAY) / LEAVE, 0.0, 1.0)
	var away := hand * 1000.0 * going * going
	var edge := -hand * 346.0                       # a margem do lado de onde o cartão vem
	var big := UiKit.title_font()
	var name_words := tr(title)
	var letters := 58
	while letters > 26 and big.get_string_size(name_words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > 520.0:
		letters -= 2
	var high := 76.0
	var icon := 88.0
	var run := big.get_string_size(name_words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	var long := run + icon + 44.0
	var plate := Rect2(edge if mine else edge - long, TALL - 40.0, long, high)
	plate.position.x += -hand * 760.0 * (1.0 - out((age - RUN - 0.08) / 0.16)) + away
	var dark := UiKit.INK
	var lean := high * UiKit.KEY_SKEW * 1.5
	UiKit.slab(ink, Rect2(plate.position + Vector2(8, 9), plate.size), Color(dark, 0.92), lean)
	UiKit.slab(ink, plate, tone.lerp(Color.WHITE, 0.12), lean)
	var at := Vector2(plate.position.x + icon * 0.46 if mine else plate.end.x - icon * 0.46, plate.get_center().y)
	Mark.emblem(ink, at, icon, id)
	var from := plate.position.x + icon + 14.0 if mine else plate.position.x + 30.0
	ink.draw_string(big, Vector2(from, plate.get_center().y + letters * 0.36), name_words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, dark)
	# De quem é: uma etiqueta pequena, e a do rival a vermelho.
	var small := UiKit.key_font()
	var tag := tr(who)
	var tag_run := small.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 34.0
	var label := Rect2(plate.position.x + icon * 0.98 if mine else plate.end.x - icon * 0.98 - tag_run, plate.position.y - 31.0, tag_run, 33.0)
	UiKit.slab(ink, label, dark if mine else UiKit.DANGER, label.size.y * UiKit.KEY_SKEW * 1.5)
	ink.draw_string(small, Vector2(label.position.x + 17.0, label.position.y + 24.5), tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, tone.lerp(Color.WHITE, 0.25) if mine else Color.WHITE)
	if words == "" or age < RUN + 0.20:
		return
	var font := UiKit.strong_font()
	var line := "«%s»" % tr(words)
	var tall := 31
	while tall > 20 and font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x > 600.0:
		tall -= 1
	var wide := font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x + 52.0
	var strip := Rect2(plate.position.x + 34.0 if mine else plate.end.x - 34.0 - wide, plate.end.y + 5.0, wide, 52.0)
	strip.position.x += -hand * 260.0 * (1.0 - out((age - RUN - 0.20) / 0.16))
	var seen := clampf((age - RUN - 0.20) / 0.08, 0.0, 1.0)
	UiKit.slab(ink, strip, Color(dark, 0.95 * seen), strip.size.y * UiKit.KEY_SKEW * 1.5)
	ink.draw_string(font, Vector2(strip.position.x + 26.0, strip.position.y + 26.0 + tall * 0.36), line, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, Color(UiKit.WHITE, seen))
