extends RefCounted
## As folhas novas da BD na História jogada, no lugar das vinhetas antigas: a multa, o treino e a
## derrota no treino. O prólogo e a chamada (capítulo 2) ficam como estavam até haver folhas.
## Os balões estão em português: noutra língua, ou sem os ficheiros, corre a História de sempre,
## que continua inteira em CAPÍTULOS → VER HISTÓRIA.
const Story = preload("res://scripts/story/story_script.gd")
const Preview = preload("res://scripts/story/comic_preview.gd")

static func ready() -> bool:
	return TranslationServer.get_locale().begins_with("pt") \
		and FileAccess.file_exists(Preview.file_of("T1-C01", "T1-C01-P01"))

## As folhas de um capítulo, da primeira à última pedidas (a contar de 1).
static func sheets(chapter: Dictionary, from: int, to: int) -> Array:
	var out := Preview.entries(chapter).slice(from - 1, to)
	for entry in out:
		entry[2]["story"] = true
	return out

## Antes do treino: no lugar das falas da multa e da chegada à arena, as folhas delas. O capítulo 3
## para no «Vamos a isso»: os golos só se veem depois de jogar.
static func intro() -> Array:
	if not ready():
		return Story.INTRO
	var out := []
	var drawn := false
	for line in Story.INTRO:
		if line[0] != Story.SCENE:
			if not drawn: out.append(line)
			continue
		drawn = line[1] in ["A MULTA", "O TREINO"]
		out.append(line)
		match line[1]:
			"A MULTA": out += sheets(Preview.CHAPTERS[0], 1, 4)
			"O TREINO": out += sheets(Preview.CHAPTERS[2], 1, 2)
	return out

## Depois do treino: a luta que o BIT ganhou, ou a derrota; nos dois casos a BATIDA inscreve-o.
static func after_training(won: bool) -> Array:
	if not ready():
		return (Story.TRAINING_WON if won else Story.TRAINING_LOST) + Story.TRAINING_AFTER
	if won:
		return sheets(Preview.CHAPTERS[2], 3, 6)
	var out := sheets(Preview.EXTRA, 1, 2) + sheets(Preview.CHAPTERS[2], 6, 6)
	for entry in out:
		entry[2].head = out[-1][2].head
		entry[2].erase("count")
	return out
