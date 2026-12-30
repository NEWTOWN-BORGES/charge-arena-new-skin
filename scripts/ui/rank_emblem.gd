extends Control
## O emblema de um escalão da RANQUEADA, montado com as peças de art/ui/ranked (tools/blender/rank_emblems.py), e a
## transformação de um no outro, como no Wild Rift: as asas fecham-se para trás do escudo, a coroa e o espigão recolhem, a roda
## dispara, o escudo vira-se e já é o outro; e o novo abre-se peça a peça, com um clarão na cor dele.
const Ranked = preload("res://scripts/progression/ranked.gd")
const DIR := "res://art/ui/ranked/"
const FRAME := 640.0                   # o quadro em que as peças foram desenhadas
const CELL := 256.0                    # e o de cada emblema na folha da escada
const TURN := 0.54                     # o instante em que o escudo vira
const LENGTH := 1.72                   # quanto dura tudo, com o reflexo do fim

signal started(from: int, to: int)
signal turned(tier: int)
signal settled(tier: int)

static var _parts: Dictionary = {}
static var _ladder: Texture2D

var tier := -1
var going := -1
var t := -1.0                          # o tempo da transformação; menos de zero = parado
var pace := 1.0
var flash := 1.0                       # a força do clarão (a descida de escalão quase não o tem)
var clock := 0.0
var sheets: Dictionary = {}
var under: Control
var body: Control
var shine: Control
var over: Control
var sparks: Array = []
var _pending := {}

static func parts_of(index: int) -> Array:
	if _parts.is_empty():
		var said: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + "emblemas.json"))
		_parts = said if typeof(said) == TYPE_DICTIONARY else {"": []}
	return _parts.get(String(Ranked.TIERS[index].id), [])

## O emblema inteiro, em pequeno: para a escada e para os cartões.
static func icon(index: int) -> AtlasTexture:
	if _ladder == null:
		_ladder = load(DIR + "escada.webp")
	var out := AtlasTexture.new()
	out.atlas = _ladder
	out.region = Rect2(index % 4 * CELL, index / 4 * CELL, CELL, CELL)
	return out

static func tone_of(index: int) -> Color:
	return Color(String(Ranked.TIERS[clampi(index, 0, Ranked.TIERS.size() - 1)].color))

func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var glow := CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var sweep := ShaderMaterial.new()
	sweep.shader = preload("res://shaders/emblema_brilho.gdshader")
	under = layer(draw_under, glow)
	body = layer(draw_body, null)
	shine = layer(draw_shine, sweep)
	over = layer(draw_over, glow)

func layer(painter: Callable, look: Material) -> Control:
	var sheet := Control.new()
	sheet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sheet.set_anchors_preset(Control.PRESET_FULL_RECT)
	sheet.material = look
	sheet.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sheet.draw.connect(painter)
	add_child(sheet)
	return sheet

func path_of(index: int) -> String:
	return DIR + String(Ranked.TIERS[index].id) + ".webp"

## Começa a ler as peças de um escalão sem parar o jogo.
func prepare(index: int) -> void:
	if index >= 0 and not sheets.has(index) and not _pending.has(index) and ResourceLoader.exists(path_of(index)):
		if ResourceLoader.load_threaded_request(path_of(index)) == OK:
			_pending[index] = true

func sheet_of(index: int) -> Texture2D:
	if index < 0:
		return null
	if not sheets.has(index):
		var path := path_of(index)
		sheets[index] = ResourceLoader.load_threaded_get(path) if _pending.erase(index) else load(path)
	return sheets[index]

func _exit_tree() -> void:
	for index in _pending:
		ResourceLoader.load_threaded_get(path_of(index))
	_pending.clear()

func forget_others() -> void:
	# Só ficam na memória o que se vê e aquele em que se transforma.
	for index in sheets.keys():
		if index != tier and index != going:
			sheets.erase(index)

func show_tier(index: int) -> void:
	tier = index
	going = -1
	t = -1.0
	sparks.clear()
	sheet_of(index)
	forget_others()
	refresh()

func busy() -> bool:
	return t >= 0.0

func morph_to(index: int, p_pace: float = 1.0, p_flash: float = 1.0) -> void:
	if tier < 0 or index == tier:
		show_tier(index)
		return
	going = index
	pace = p_pace
	flash = p_flash
	sheet_of(index)
	t = 0.0
	started.emit(tier, index)
	refresh()

func clear() -> void:
	tier = -1
	going = -1
	t = -1.0
	sheets.clear()
	sparks.clear()
	refresh()

func refresh() -> void:
	for sheet in [under, body, shine, over]:
		sheet.queue_redraw()

func _process(dt: float) -> void:
	if tier < 0 or not is_visible_in_tree():
		if not _pending.is_empty():
			for index in _pending.keys():
				if ResourceLoader.load_threaded_get_status(path_of(index)) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					ResourceLoader.load_threaded_get(path_of(index))
					_pending.erase(index)
		return
	clock += dt
	if t >= 0.0:
		var before := t
		t += dt * pace
		if before < TURN and t >= TURN:
			burst()
			turned.emit(going)
		if t >= LENGTH:
			tier = going
			going = -1
			t = -1.0
			forget_others()
			settled.emit(tier)
	for spark in sparks:
		spark.age += dt * pace
	sparks = sparks.filter(func(spark): return spark.age < spark.life)
	refresh()

func burst() -> void:
	for k in range(roundi(30 * flash)):
		sparks.append({"way": Vector2.from_angle(randf() * TAU), "speed": randf_range(430.0, 980.0), "age": 0.0, "life": randf_range(0.28, 0.62), "wide": randf_range(2.5, 6.0)})

# ------------------------------------------------------------------------------------------------- as poses
static func ramp(from: float, to: float, x: float) -> float:
	return clampf((x - from) / (to - from), 0.0, 1.0)

static func back(x: float, much: float = 1.9) -> float:
	return 1.0 + (much + 1.0) * pow(x - 1.0, 3.0) + much * pow(x - 1.0, 2.0)

func feather(place: String) -> int:
	return int(place.trim_prefix("pena")) if place.begins_with("pena") else -1

## Quanto falta a uma peça para estar no lugar: 0 = montada, 1 = recolhida (e um nada menos de zero quando salta).
func away(place: String) -> float:
	if t < 0.0:
		return 0.0
	var k := feather(place)
	if t < TURN:
		var leave := Vector2(0.34, TURN)
		match place:
			"raios": leave = Vector2(0.06, 0.46)
			"roda": leave = Vector2(0.04, TURN)
			"coroa": leave = Vector2(0.10, 0.34)
			"espigao": leave = Vector2(0.12, 0.34)
			"gema": leave = Vector2(0.14, 0.34)
		if k >= 0:
			leave = Vector2(0.08 + 0.022 * k, 0.30 + 0.022 * k)
		return pow(ramp(leave.x, leave.y, t), 2.0)
	var arrive := Vector2(TURN, 0.80)
	match place:
		"raios": arrive = Vector2(0.72, 1.26)
		"roda": arrive = Vector2(TURN, 1.14)
		"coroa": arrive = Vector2(0.88, 1.18)
		"espigao": arrive = Vector2(0.86, 1.12)
		"gema": arrive = Vector2(0.96, 1.22)
	if k >= 0:
		arrive = Vector2(0.70 + 0.05 * k, 1.02 + 0.05 * k)
	return 1.0 - back(ramp(arrive.x, arrive.y, t), 1.2 if place == "roda" else 1.9)

func lay(on: CanvasItem, sheet: Texture2D, part: Dictionary, base: Transform2D, still: bool) -> void:
	var place := String(part.casa)
	var from := Rect2(part.folha[0], part.folha[1], part.folha[2], part.folha[3])
	var rect := Rect2(Vector2(part.em[0], part.em[1]), from.size)
	var gone := 0.0 if still else away(place)
	var pivot := rect.get_center()
	var move := Vector2.ZERO
	var turn := 0.0
	var size_ := Vector2.ONE
	var alpha := 1.0
	var light := 1.0
	var k := feather(place)
	var leaving := t >= 0.0 and t < TURN
	if k >= 0:
		# As penas fecham-se para cima e para trás do escudo; paradas, respiram.
		pivot = Vector2(239, 324)
		turn = gone * (1.25 - 0.13 * k) + (sin(clock * 1.5 - k * 0.42) * 0.014)
		move = Vector2(74, 26) * gone
		size_ = Vector2.ONE * (1.0 - 0.60 * gone)
		alpha = 1.0 - ramp(0.55, 1.0, gone)
	match place:
		"raios":
			pivot = Vector2(320, 324)
			turn = gone * (0.9 if leaving else -0.9) + clock * 0.06
			size_ = Vector2.ONE * (1.0 - 0.65 * gone)
			alpha = 1.0 - ramp(0.5, 1.0, gone)
		"roda":
			pivot = Vector2(320, 331)
			turn = gone * (3.0 if leaving else -3.4) - clock * 0.14
			size_ = Vector2.ONE * (1.0 - 0.40 * gone)
			alpha = 1.0 - ramp(0.86, 1.0, gone)
		"coroa":
			move = Vector2(0, 156 * gone + sin(clock * 1.9) * 1.6)
			size_ = Vector2.ONE * (1.0 - 0.45 * gone)
			alpha = 1.0 - ramp(0.55, 1.0, gone)
		"espigao":
			move = Vector2(0, -150 * gone + sin(clock * 1.9 + 1.0) * 2.0)
			alpha = 1.0 - ramp(0.55, 1.0, gone)
		"gema":
			size_ = Vector2.ONE * maxf(0.0, 1.0 - gone)
			turn = gone * 2.4
			light = 1.0 + 0.14 * sin(clock * 2.6)
		"escudo", "visor":
			pivot = Vector2(320, 331)
			size_ = Vector2(maxf(0.0, cos(clampf(gone, -0.35, 1.0) * PI * 0.5)) if gone > 0.0 else 1.0 - gone * 0.35, 1.0 - gone * 0.06)
			light = 1.0 + maxf(gone, 0.0) * 1.3
	if alpha <= 0.0 or size_.x <= 0.001:
		return
	var pose := Transform2D(turn, size_, 0.0, pivot + move) * Transform2D(0.0, -pivot)
	for side in ([1.0, -1.0] if k >= 0 else [1.0]):
		on.draw_set_transform_matrix(base * Transform2D(Vector2(side, 0), Vector2(0, 1), Vector2(FRAME * 0.5 * (1.0 - side), 0)) * pose)
		on.draw_texture_rect_region(sheet, rect, from, Color(light, light, light, alpha))

## O quadro das peças posto neste controlo, ao meio, com o recuo e o salto da transformação.
func base_of() -> Transform2D:
	var fit := minf(size.x, size.y) / FRAME
	var beat := 1.0
	var jolt := Vector2.ZERO
	if t >= 0.0:
		beat -= 0.07 * sin(ramp(0.0, 0.30, t) * PI)
		if t >= TURN:
			beat += 0.13 * exp(-(t - TURN) * 8.0) * flash
			jolt = Vector2(sin(t * 91.0), cos(t * 77.0)) * 9.0 * exp(-(t - TURN) * 11.0) * flash
	return Transform2D(0.0, Vector2.ONE * fit * beat, 0.0, size * 0.5 + jolt * fit) * Transform2D(0.0, -Vector2(320, 324))

func shown_now() -> int:
	return going if t >= TURN else tier

func draw_body() -> void:
	var now := shown_now()
	if now < 0:
		return
	var sheet := sheet_of(now)
	var base := base_of()
	for part in parts_of(now):
		lay(body, sheet, part, base, false)
	body.draw_set_transform_matrix(Transform2D.IDENTITY)

func draw_shine() -> void:
	# O reflexo passa quando o emblema novo acaba de se montar, e de vez em quando nos que estão parados.
	var at := -1.0
	if t >= 1.16:
		at = ramp(1.16, LENGTH - 0.04, t)
	elif t < 0.0:
		at = ramp(0.0, 0.62, fmod(clock, 5.2) - 3.0)
	if at <= 0.0 or at >= 1.0 or shown_now() < 0:
		return
	(shine.material as ShaderMaterial).set_shader_parameter("faixa", lerpf(-40.0, 1060.0, at))
	var sheet := sheet_of(shown_now())
	for part in parts_of(shown_now()):
		lay(shine, sheet, part, base_of(), true)
	shine.draw_set_transform_matrix(Transform2D.IDENTITY)

static var _halo: GradientTexture2D

static func halo() -> Texture2D:
	if _halo == null:
		_halo = GradientTexture2D.new()
		_halo.fill = GradientTexture2D.FILL_RADIAL
		_halo.fill_from = Vector2(0.5, 0.5)
		_halo.fill_to = Vector2(0.5, 0.0)
		_halo.width = 128
		_halo.height = 128
		_halo.gradient = Gradient.new()
		_halo.gradient.set_color(0, Color(1, 1, 1, 1))
		_halo.gradient.set_color(1, Color(1, 1, 1, 0))
		_halo.gradient.add_point(0.42, Color(1, 1, 1, 0.36))
	return _halo

func draw_under() -> void:
	if tier < 0:
		return
	var tone := tone_of(shown_now())
	var reach := minf(size.x, size.y) * 0.66
	var much := 0.26 + 0.04 * sin(clock * 1.6)
	if t >= 0.0:
		much *= 1.0 - 0.6 * ramp(0.0, 0.4, t) if t < TURN else 1.0 + 3.2 * exp(-(t - TURN) * 4.0) * flash
	under.draw_texture_rect(halo(), Rect2(size * 0.5 - Vector2(reach, reach), Vector2(reach, reach) * 2.0), false, Color(tone, minf(much, 1.0)))

func draw_over() -> void:
	if t < TURN and sparks.is_empty():
		return
	var c := size * 0.5
	var fit := minf(size.x, size.y) / FRAME
	var tone := tone_of(shown_now())
	if t >= TURN:
		var late := t - TURN
		# O clarão, o anel que se abre e as faíscas.
		var blast := exp(-late * 10.0) * flash
		var reach := 300.0 * fit * (0.7 + late * 1.8)
		over.draw_texture_rect(halo(), Rect2(c - Vector2(reach, reach), Vector2(reach, reach) * 2.0), false, Color(tone.lerp(Color.WHITE, 0.6), clampf(blast, 0.0, 1.0)))
		var ring := ramp(0.0, 0.55, late)
		if ring < 1.0:
			over.draw_arc(c, (120.0 + 300.0 * (1.0 - pow(1.0 - ring, 3.0))) * fit, 0.0, TAU, 96, Color(tone, (1.0 - ring) * 0.9 * flash), (22.0 * (1.0 - ring) + 2.0) * fit, true)
	for spark in sparks:
		var life: float = spark.age / spark.life
		var far: float = (90.0 + spark.speed * spark.life * (1.0 - pow(1.0 - life, 2.0))) * fit
		var tail: float = 90.0 * (1.0 - life) * fit
		over.draw_line(c + spark.way * far, c + spark.way * (far - tail), Color(tone.lerp(Color.WHITE, 0.45), 1.0 - life), spark.wide * fit * (1.0 - life * 0.5), true)
