extends Control
## O cartão da RANQUEADA no mapa: o emblema do teu escalão, em grande, que se vai transformando nos seguintes até ao SOBERANO e
## volta ao teu. Por baixo, o nome e a escada dos onze, com o teu marcado.
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const RankEmblem = preload("res://scripts/ui/rank_emblem.gd")
const Ranked = preload("res://scripts/progression/ranked.gd")
const HIGH := 520.0
const EMBLEM := 372.0
const FIRST := 2.0                     # quanto se vê o teu antes de começar
const HOLD := 0.75                     # e cada um dos outros

var hud
var emblem: RankEmblem
var picture: Texture2D
var place := ""
var shown := 0                         # o que se vê (muda no instante em que o escudo vira)
var hold := 0.0
var tone := Color.WHITE
var pop := 1.0
var alive := false

func _init() -> void:
	custom_minimum_size.y = HIGH
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	emblem = RankEmblem.new()
	add_child(emblem)
	emblem.turned.connect(func(index: int):
		shown = index
		pop = 0.0)
	emblem.settled.connect(func(index: int):
		hold = FIRST if index == mine() else HOLD
		emblem.prepare(after(index)))

func mine() -> int:
	return clampi(int(hud.ranked.tier), 0, Ranked.TIERS.size() - 1) if hud != null and hud.ranked != null else 0

## A seguir a um escalão vem o de cima; depois do SOBERANO, o teu (e a quem já lá está mostra-se a escada desde o FERRO).
func after(index: int) -> int:
	if index < Ranked.TIERS.size() - 1:
		return index + 1
	return mine() if mine() < Ranked.TIERS.size() - 1 else 0

func start(p_hud, p_picture: Texture2D, p_place: String) -> void:
	hud = p_hud
	picture = p_picture
	place = p_place
	shown = mine()
	tone = RankEmblem.tone_of(shown)
	hold = FIRST
	pop = 1.0
	alive = true
	emblem.show_tier(shown)
	emblem.prepare(after(shown))
	queue_redraw()

func stop() -> void:
	alive = false
	picture = null
	emblem.clear()

func _process(dt: float) -> void:
	if not alive or not is_visible_in_tree():
		return
	emblem.size = Vector2(EMBLEM, EMBLEM)
	emblem.position = Vector2((size.x - EMBLEM) * 0.5, 22.0)
	tone = tone.lerp(RankEmblem.tone_of(shown), 1.0 - exp(-dt * 7.0))
	pop = minf(pop + dt * 3.2, 1.0)
	if not emblem.busy():
		hold -= dt
		if hold <= 0.0:
			emblem.morph_to(after(emblem.tier))
	queue_redraw()

func _draw() -> void:
	var face := Rect2(Vector2.ZERO, size)
	if picture != null:
		UiKit.cover(self, picture, face, 0.5, Color(0.30, 0.31, 0.38), 1.12)
	else:
		draw_rect(face, UiKit.CARD)
	# A luz dele no estádio, e o escuro em baixo onde se lê.
	var c := Vector2(size.x * 0.5, 22.0 + EMBLEM * 0.5)
	draw_texture_rect(RankEmblem.halo(), Rect2(c - Vector2(size.x, 330) * 0.72, Vector2(size.x, 330) * 1.44), false, Color(tone, 0.55))
	var clear := Color(UiKit.PANEL, 0.0)
	draw_polygon(PackedVector2Array([Vector2(0, size.y * 0.52), Vector2(size.x, size.y * 0.52), size, Vector2(0, size.y)]), PackedColorArray([clear, clear, UiKit.PANEL, UiKit.PANEL]))
	draw_string(UiKit.label_font(), Vector2(22, 38), tr("RANQUEADA"), HORIZONTAL_ALIGNMENT_LEFT, -1, 21, tone.lerp(Color.WHITE, 0.25))
	draw_string(UiKit.label_font(), Vector2(22, 62), place, HORIZONTAL_ALIGNMENT_LEFT, size.x * 0.5, 17, Color(UiKit.WHITE, 0.72))
	# O nome: salta quando muda.
	var own: bool = shown == mine()
	var name := String(hud.ranked.title()) if own and hud != null and hud.ranked != null else tr(String(Ranked.TIERS[shown].name))
	var jump := 1.0 + 0.22 * sin(pop * PI) * (1.0 - pop)
	var big := roundi(44 * jump)
	var font := UiKit.title_font()
	var y := 432.0
	draw_string_outline(font, Vector2(0, y), name, HORIZONTAL_ALIGNMENT_CENTER, size.x, big, 10, Color(UiKit.NIGHT, 0.8))
	draw_string(font, Vector2(0, y), name, HORIZONTAL_ALIGNMENT_CENTER, size.x, big, tone.lerp(Color.WHITE, 0.35))
	# A escada.
	var n := Ranked.TIERS.size()
	var wide := (size.x - 24.0) / n
	for index in range(n):
		var on := index == shown
		var at := Vector2(12.0 + wide * (index + 0.5), 478.0)
		var side := wide * (1.30 if on else 0.98)
		var light := Color.WHITE if on or index <= mine() else Color(0.40, 0.42, 0.52)
		draw_texture_rect(RankEmblem.icon(index), Rect2(at - Vector2(side, side) * 0.5, Vector2(side, side)), false, light)
		if index == mine():
			UiKit.slab(self, Rect2(at.x - 17.0, 508.0, 34.0, 6.0), RankEmblem.tone_of(index), 3.0)
