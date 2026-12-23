extends Control
## O letreiro de um COMBO na partida: os símbolos vêm dos lados do ecrã, batem um no outro, e do choque abre-se a faixa com o nome.
## O teu fica no teu meio-campo, da cor da ação (branco, se foi PERFEITO); o do rival, no dele, a vermelho e mais pequeno. O
## COMBO X3 traz os três símbolos por cima da faixa.
const Combos = preload("res://scripts/gameplay/combos.gd")
const Mark = preload("res://scripts/ui/combo_mark.gd")
const MapKey = preload("res://scripts/ui/map_key.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const CLASH := 0.13                               # até baterem
const OPEN := 0.12                                # a faixa a abrir
const STAY := 0.95
const LEAVE := 0.22

var ids: Array = []
var title := ""
var head := ""
var mine := true
var perfect := false
var age := 10.0
var spot := Vector2.ZERO

func _init() -> void:
	name = "ComboSplash"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)
	hide()

func _ready() -> void:
	MapKey.icon_filter(self)

## grade: 1 = no tempo, 2 = no ponto. fresh: é a primeira vez que o fazes.
func announce(id: String, own: bool, at: Vector2, grade: int = 1, fresh: bool = false) -> void:
	var entry := Combos.entry(id)
	if entry.is_empty():
		return
	mine = own
	perfect = own and grade >= 2
	head = "COMBO DO RIVAL" if not own else ("PERFEITO!" if grade >= 2 else ("COMBO NOVO!" if fresh else "COMBO!"))
	begin(entry.of, String(entry.name), at)

func announce_chain(three: Array, own: bool, at: Vector2, grade: int = 1) -> void:
	mine = own
	perfect = own
	head = "COMBO DO RIVAL" if not own else ("PERFEITO!" if grade >= 2 else "ENCADEADO!")
	begin(three, "COMBO X3", at)

func begin(which: Array, words: String, at: Vector2) -> void:
	ids = which.duplicate()
	title = words
	spot = at
	age = 0.0
	show()
	set_process(true)
	queue_redraw()

func quiet() -> void:
	age = 10.0
	hide()
	set_process(false)

func _process(dt: float) -> void:
	age += dt
	if age >= CLASH + OPEN + STAY + LEAVE:
		quiet()
		return
	queue_redraw()

func _draw() -> void:
	if ids.size() < 2:
		return
	var k := 1.0 if mine else 0.74
	var plate := 78.0 * k
	var tone: Color = UiKit.DANGER if not mine else (UiKit.WHITE if perfect else UiKit.SUN)
	var ink: Color = UiKit.WHITE if not mine else (UiKit.INK if perfect else UiKit.ON_SUN)
	var words := tr(title)
	var big := UiKit.title_font()
	var letters := roundi(46 * k)
	while letters > 20 and big.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > size.x - 60.0 - plate * 2.2:
		letters -= 2
	var three: bool = ids.size() > 2
	var wide := big.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x + 64.0 * k + plate * (0.6 if three else 1.5)
	var leaving := clampf((age - CLASH - OPEN - STAY) / LEAVE, 0.0, 1.0)
	var c := spot + Vector2(size.x * 0.9 * leaving * leaving, 0)
	var fade := 1.0 - leaving
	if age < CLASH:
		# A caminho uns dos outros, com um risco de luz atrás.
		var way := pow(age / CLASH, 2.2)
		for n in ids.size():
			var side := (-1.0 if n == 0 else 1.0) if n < 2 else 0.0
			var from := Vector2(side * size.x * 0.62, 0.0 if n < 2 else 300.0 * k)
			var at: Vector2 = c + from.lerp(Vector2(side * plate * 0.42, 0), way)
			var hue: Color = Mark.hue(String(ids[n]))
			draw_line(at, at + (from.normalized() if from != Vector2.ZERO else Vector2.DOWN) * 220.0 * k, Color(hue, 0.55), 10.0 * k)
			Mark.emblem(self, at, plate, String(ids[n]))
		return
	var open := clampf((age - CLASH) / OPEN, 0.0, 1.0)
	var spring := 1.0 + 0.16 * sin(open * PI)
	var band := Rect2(c - Vector2(wide * 0.5 * lerpf(0.30, 1.0, 1.0 - pow(1.0 - open, 3.0)), plate * 0.5), Vector2.ZERO)
	band.size = Vector2((c.x - band.position.x) * 2.0, plate)
	# O clarão do choque, uma vez; no ponto, é maior e fica a brilhar.
	var shine := clampf((age - CLASH) / (OPEN * (3.2 if perfect else 1.0)), 0.0, 1.0)
	if shine < 1.0:
		var rays := 18 if perfect else 10
		for ray in rays:
			var a := TAU * ray / rays + 0.2
			var tip := Vector2(cos(a), sin(a) * 0.55)
			draw_line(c + tip * plate * 0.7, c + tip * plate * lerpf(1.0, 3.8 if perfect else 2.6, shine), Color(UiKit.SUN if perfect else UiKit.WHITE, 0.85 * (1.0 - shine)), (9.0 if perfect else 7.0) * k)
	var lean := plate * UiKit.KEY_SKEW * 1.5
	UiKit.slab(self, Rect2(band.position + Vector2(7, 8) * k, band.size), Color(UiKit.SUN if perfect else UiKit.NIGHT, (0.95 if perfect else 0.55) * fade), lean)
	UiKit.slab(self, band, Color(tone.lerp(UiKit.WHITE, 0.8 * (1.0 - open)), fade), lean)
	if three:
		# Os três em fila, em cima da faixa.
		for n in ids.size():
			Mark.emblem(self, c + Vector2((n - 1) * plate * 0.98, -plate * 1.02), plate * 0.86 * spring, String(ids[n]), 1.0, fade)
	else:
		Mark.emblem(self, Vector2(band.position.x + plate * 0.30, c.y), plate * 1.06 * spring, String(ids[0]), 1.0, fade)
		Mark.emblem(self, Vector2(band.end.x - plate * 0.30, c.y), plate * 1.06 * spring, String(ids[1]), 1.0, fade)
	if open < 0.35:
		return
	var grow := 1.0 + 0.35 * pow(1.0 - clampf((age - CLASH - OPEN * 0.35) / 0.16, 0.0, 1.0), 2.0)
	draw_set_transform(c, 0.0, Vector2.ONE * grow)
	var line := big.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x
	draw_string(big, Vector2(-line * 0.5, letters * 0.36), words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, Color(ink, fade))
	var small := UiKit.key_font()
	var over := tr(head)
	var tall := roundi((30.0 if perfect else 25.0) * k + (0.0 if mine else 3.0))
	var run := small.get_string_size(over, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x
	var foot := plate * 0.5 + 6.0 * k if three else -plate * 0.5 - tall * 1.18
	var top := Rect2(-run * 0.5 - 16, foot, run + 32, tall * 1.30)
	UiKit.slab(self, top, Color(UiKit.NIGHT, 0.92 * fade), top.size.y * UiKit.KEY_SKEW * 1.5)
	draw_string(small, Vector2(-run * 0.5, top.position.y + tall * 1.00), over, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, Color(UiKit.SUN if mine else tone, fade))
	draw_set_transform(Vector2.ZERO)
