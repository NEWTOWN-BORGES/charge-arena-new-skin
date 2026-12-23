extends RefCounted
## O desenho de uma abilidade nos combos: a chapa inclinada com o símbolo, na cor dela. É o mesmo no letreiro da partida, no livro
## da LOJA e nos ecrãs de carregamento.
const Powers = preload("res://scripts/gameplay/powers.gd")
const MapKey = preload("res://scripts/ui/map_key.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")

static func hue(id: String) -> Color:
	var color := Color(String(Powers.entry(id).get("color", "ffffff")))
	return Color.from_hsv(color.h, maxf(color.s, 0.55), 1.0)

static func emblem(on: CanvasItem, at: Vector2, side: float, id: String, lit: float = 1.0, solid: float = 1.0) -> void:
	var box := Rect2(at - Vector2.ONE * side * 0.5, Vector2.ONE * side)
	var lean := side * UiKit.KEY_SKEW * 1.2
	UiKit.slab(on, box.grow(maxf(2.0, side * 0.045)), Color(hue(id), lit * solid), lean)
	UiKit.slab(on, box, Color(UiKit.NIGHT, solid), lean)
	MapKey.draw_power(on, at, id, Color(hue(id).lightened(0.25), lit * solid), side * 0.68)

## O maior tamanho de letra, até `big`, em que o texto cabe em `wide`.
static func fitted(font: Font, words: String, wide: float, big: int, least: int = 13) -> int:
	while big > least and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > wide:
		big -= 1
	return big
