extends RefCounted
## O que os ecrãs de carregamento têm em comum (a entrada do jogo e a abertura do mapa): uma imagem do jogo a encher o ecrã, que se
## aproxima devagar, e em baixo um combo para experimentar e a barra.
const Combos = preload("res://scripts/gameplay/combos.gd")
const Mark = preload("res://scripts/ui/combo_mark.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const PICTURES := ["res://art/ui/entrada/entrada_1.jpg", "res://art/ui/entrada/entrada_2.jpg", "res://art/ui/entrada/entrada_3.jpg", "res://art/ui/entrada/entrada_4.jpg"]
const FACES := [0.44, 0.22, 0.36, 0.22]          # a que altura estão as caras em cada imagem
const CARD := 4.6                                 # quanto tempo fica cada combo
const SWAP := 0.35

var order: Array = Combos.LIST.duplicate()

func _init() -> void:
	order.shuffle()

## Num ecrã deitado (PC) só cabe uma faixa destas imagens ao alto: é a das caras. Ao alto, fica ao meio.
static func focus(picture: Texture2D, s: Vector2) -> float:
	var i: int = PICTURES.find(picture.resource_path) if picture != null else -1
	return float(FACES[i]) if i >= 0 and s.x > s.y else 0.5

## Só o que é preciso para se lerem as letras: um pouco de escuro em cima e o pé do ecrã.
static func shade(on: CanvasItem, s: Vector2, from: float) -> void:
	var clear := Color(UiKit.NIGHT, 0.0)
	var top := Color(UiKit.NIGHT, 0.55)
	var foot := Color(UiKit.NIGHT, 0.96)
	on.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, s.y * 0.20), Vector2(0, s.y * 0.20)]), PackedColorArray([top, top, clear, clear]))
	on.draw_polygon(PackedVector2Array([Vector2(0, from - s.y * 0.16), Vector2(s.x, from - s.y * 0.16), Vector2(s.x, from + 40.0), Vector2(0, from + 40.0)]), PackedColorArray([clear, clear, foot, foot]))
	on.draw_rect(Rect2(0, from + 39.0, s.x, s.y - from), foot)

## O combo que está a passar: as duas metades, o nome e o que faz.
func card(on: CanvasItem, box: Rect2, k: float, clock: float, alpha: float) -> void:
	var t := fmod(clock, CARD)
	var entry: Dictionary = order[int(clock / CARD) % order.size()]
	var seen := alpha * clampf(minf(t, CARD - t) / SWAP, 0.0, 1.0)
	var slide := (1.0 - clampf(t / SWAP, 0.0, 1.0)) * 26.0 * k
	var side := box.size.y * 0.80
	var y := box.get_center().y
	Mark.emblem(on, Vector2(box.position.x + side * 0.56 - slide, y), side, entry.of[0], 1.0, seen)
	Mark.emblem(on, Vector2(box.position.x + side * 1.66 - slide, y), side, entry.of[1], 1.0, seen)
	var left := box.position.x + side * 2.36
	var wide := box.end.x - left
	var title := UiKit.title_font()
	var words := on.tr(String(entry.name))
	var big := Mark.fitted(title, words, wide, int(31 * k), int(15 * k))
	on.draw_string(title, Vector2(left + slide, y - 8.0 * k), words, HORIZONTAL_ALIGNMENT_LEFT, -1, big, Color(UiKit.WHITE, seen))
	on.draw_multiline_string(UiKit.body_font(), Vector2(left + slide, y + 19.0 * k), on.tr(String(entry.about)), HORIZONTAL_ALIGNMENT_LEFT, wide, int(18 * k), 2, Color(UiKit.WHITE, 0.82 * seen))

## A barra: o que se está a fazer, a percentagem em grande e a calha inclinada a encher-se da cor da ação.
static func bar(on: CanvasItem, box: Rect2, k: float, words: String, part: float, alpha: float) -> void:
	var tall := 14.0 * k
	var rail := Rect2(box.position.x, box.end.y - tall, box.size.x, tall)
	var number := "%d%%" % roundi(part * 100.0)
	var big := UiKit.title_font()
	var size := int(40 * k)
	on.draw_string(UiKit.label_font(), Vector2(box.position.x + 4.0 * k, rail.position.y - 14.0 * k), words, HORIZONTAL_ALIGNMENT_LEFT, -1, int(21 * k), Color(UiKit.WHITE, 0.9 * alpha))
	on.draw_string(big, Vector2(box.end.x - big.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x, rail.position.y - 12.0 * k), number, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(UiKit.SUN, alpha))
	UiKit.slab(on, rail, Color(UiKit.WHITE, 0.16 * alpha), tall * 0.6)
	if part > 0.02:
		UiKit.slab(on, Rect2(rail.position, Vector2(maxf(rail.size.x * part, tall * 1.4), tall)), Color(UiKit.SUN, alpha), tall * 0.6)

## A tecla grande que aparece quando está tudo pronto, a respirar.
static func key(on: CanvasItem, box: Rect2, k: float, words: String, age: float) -> void:
	var come := 1.0 - pow(1.0 - clampf(age / 0.30, 0.0, 1.0), 3.0)
	var beat := 0.5 + 0.5 * sin(age * 4.2)
	var face := box.grow(2.5 * k * beat)
	face.position.x += (1.0 - come) * -60.0 * k
	UiKit.slab(on, face.grow(5.0 * k * beat), Color(UiKit.WHITE, 0.28 * come * (1.0 - beat)), face.size.y * UiKit.KEY_SKEW)
	UiKit.slab(on, face, Color(UiKit.SUN.lerp(Color.WHITE, 0.16 * beat), come), face.size.y * UiKit.KEY_SKEW)
	var font := UiKit.title_font()
	var size := Mark.fitted(font, words, face.size.x - 60.0 * k, int(40 * k), int(18 * k))
	on.draw_string(font, Vector2(face.position.x, face.get_center().y + size * 0.36), words, HORIZONTAL_ALIGNMENT_CENTER, face.size.x, size, Color(UiKit.ON_SUN, come))
