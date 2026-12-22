extends RefCounted
## A prévia da BD nova, em CAPÍTULOS: as 12 páginas aprovadas (docs/bd/paginas/README.md), com os
## balões já montados na imagem. Só se lê: nada daqui começa partidas, dá prémios ou grava.
## Os desenhos limpos (art/story/comic) e as falas (scripts/story/comic/*.json) ficam para a
## integração definitiva.
const Story = preload("res://scripts/story/story_script.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const SOURCE := "res://docs/bd/paginas/%s/%s.webp"
# A pasta docs não entra nos APK: tools/export_apk.sh leva para aqui as páginas desta lista.
const PACKED := "res://art/story/comic/paginas/%s.page"
# Só o que está aprovado, com os números verdadeiros. Um capítulo sem páginas aparece como falta.
const CHAPTERS := [
	{"id": "T1-C01", "chapter": "CAPÍTULO 1", "title": "A MULTA", "pages": 4},
	{"id": "T1-C02", "chapter": "CAPÍTULO 2", "title": "UMA CHAMADA", "pages": 0,
		"note": "É a chamada em que o BIT e a BATIDA combinam o treino. A história continua no capítulo 3."},
	{"id": "T1-C03", "chapter": "CAPÍTULO 3", "title": "O TREINO", "pages": 6}]
const EXTRA := {"id": "T1-C03-D", "chapter": "FINAL ALTERNATIVO", "title": "DERROTA NO TREINO", "pages": 2}

static func words(text: String) -> String:
	return String(TranslationServer.translate(text))

static func file_of(chapter: String, page: String) -> String:
	var source := SOURCE % [chapter, page]
	return source if FileAccess.file_exists(source) else PACKED % page

## As entradas do leitor para um capítulo: uma por página, ou o cartão do que ainda falta.
static func entries(chapter: Dictionary) -> Array:
	var head := words(chapter.chapter) + " · " + words(chapter.title)
	if chapter.pages == 0:
		return [[Story.COMIC, "", {"id": chapter.id, "head": head, "title": words(chapter.title),
			"missing": words("AINDA INDISPONÍVEL"), "note": words(chapter.note)}]]
	var out := []
	for n in range(1, chapter.pages + 1):
		var id := "%s-P%02d" % [chapter.id, n]
		out.append([Story.COMIC, "", {"id": id, "head": head, "count": "%d/%d" % [n, chapter.pages], "file": file_of(chapter.id, id)}])
	return out

## A leitura seguida da história: entre a multa e o treino passa-se pelo capítulo que falta.
static func story() -> Array:
	var out := []
	for chapter in CHAPTERS:
		out += entries(chapter)
	return out

## O que o botão CAPÍTULOS abre: a História de sempre, com a prévia por cima.
static func open_chapters(hud) -> void:
	var stack: Container
	if hud.story_lab:
		hud.city_map.list_chapters()
		stack = hud.city_map.menu.find_children("*", "ScrollContainer", true, false)[0].get_child(0)
	else:
		stack = hud.city_map.open_list(words("CAPÍTULOS"), "")
		var whole = row(hud, words("VER HISTÓRIA  ▶"), true)
		whole.pressed.connect(func(): hud.story_recap_requested.emit(hud.bosses_hard))
		stack.add_child(whole)
	var preview = row(hud, words("Prévia da BD"), true)
	preview.name = "PreviaDaBD"
	preview.pressed.connect(open_list.bind(hud))
	stack.add_child(preview)
	stack.move_child(preview, 0)

static func open_list(hud) -> void:
	var stack: Container = hud.city_map.open_list(words("Prévia da BD"), words("Só para ler: aqui os combates são BD e o teu progresso não muda."))
	back_button(hud).pressed.connect(open_chapters.bind(hud))
	var at := 0
	for chapter in CHAPTERS:
		var there: bool = chapter.pages > 0
		var button = row(hud, words(chapter.chapter) + " · " + words(chapter.title) + "\n" + (words("%d páginas") % chapter.pages if there else words("AINDA INDISPONÍVEL")), there)
		button.disabled = not there
		button.pressed.connect(read.bind(hud, story(), at))
		stack.add_child(button)
		at += maxi(1, chapter.pages)
	# A derrota fica à parte: não é o que vem a seguir ao treino.
	var aside: Label = hud.label(words(EXTRA.chapter), 18, UiKit.CORAL, true)
	aside.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	aside.custom_minimum_size.y = 64
	aside.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	stack.add_child(aside)
	var extra = row(hud, words(EXTRA.title) + "\n" + words("%d páginas") % EXTRA.pages, false)
	extra.pressed.connect(read.bind(hud, entries(EXTRA), 0))
	stack.add_child(extra)

## Abre o leitor da História nestas páginas; ao sair volta-se à lista da prévia.
static func read(hud, pages: Array, from: int) -> void:
	hud.city_map.close_list()
	hud.play_story_talk(pages, open_list.bind(hud))
	hud.story_talk.turn(from)

## O VOLTAR de uma lista do mapa (o último botão).
static func back_button(hud) -> Button:
	return hud.city_map.menu.get_child(0).get_child(-1)

static func row(hud, text: String, primary: bool) -> Button:
	var button = hud.make_button(text, primary)
	button.add_theme_font_size_override("font_size", 18)
	return button
