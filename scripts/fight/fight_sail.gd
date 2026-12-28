extends Control
## O que se pinta nas velas do navio: uma palavra (a ronda, K.O., o nome de quem ganhou). Sem palavra fica o ferro do capitão.

const UiKit = preload("res://scripts/ui/ui_kit.gd")

var game
var word := ""
var tone := Color("ffcf48")

func _draw() -> void:
	if word == "":
		return
	var font := UiKit.title_font()
	var px := size.y * 0.66
	var wide := font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px)).x
	if wide > size.x * 0.92:
		px *= size.x * 0.92 / wide
		wide = size.x * 0.92
	var at := Vector2(size.x * 0.5 - wide * 0.5, size.y * 0.5 + px * 0.36)
	draw_string_outline(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), int(px * 0.22), Color(0.10, 0.06, 0.05))
	draw_string(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, int(px), tone.lightened(0.12))
