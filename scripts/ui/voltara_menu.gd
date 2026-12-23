extends Control
## O que os dois mapas de Voltara partilham (o 2D, scripts/ui/voltara.gd, e o 3D,
## scripts/ui/voltara_3d.gd): jogar um passo ou um episódio, a lista de um bando, os capítulos
## da História e o leitor. Cada mapa só diz onde fica cada coisa (focus_step).
const Story = preload("res://scripts/story/story_script.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Book = preload("res://scripts/ui/relic_book.gd")
const StoryRow = preload("res://scripts/ui/story_row.gd")
# As caras dos rivais (tools/art/rival_badges.py): quadrados de 192, seis por linha, pela ordem de Skins.CATALOG.
const FACES := preload("res://art/ui/icones/rivais.png")

var hud
var entries: Array
var hard := false
var active := {}
var pins := {}
var menu: PanelContainer
var current := 0
var read_chapters := [{}, {}]

## Mostra o sítio de um passo da História (cada mapa à sua maneira).
func focus_step(_step: int) -> void:
	pass

## Recolhe os episódios por bando e os bandos abertos (a mesma regra nos dois mapas).
func gather_bands() -> void:
	active.clear()
	pins.clear()
	for i in range(Story.ORDER.size(), entries.size()):
		var entry: Dictionary = entries[i]
		if not pins.has(entry.band):
			pins[entry.band] = []
		pins[entry.band].append(i)
		if entry.open and not active.has(entry.band):
			active[entry.band] = Story.ORDER.find(entry.after)

func play(index: int):
	close_list()
	# No fim da partida o jogo volta ao mapa, ao sítio de onde se partiu.
	if hud.has_method("remember_world"):
		hud.remember_world()
	hud.close_bosses()
	hud.story_boss_chosen.emit(index,hard)

## Escolhe um passo ou uma missão: no 3D abre o seu cartão, no 2D joga logo.
func pick(index: int) -> void:
	play(index)

## Salta a batalha (só no LAB): a BD corre por cima do mapa e a história segue.
func skip(index: int) -> void:
	close_list()
	hud.remember_world()
	hud.story_skip_chosen.emit(index, hard)

func close_list():
	if is_instance_valid(menu):
		menu.queue_free()
	menu = null
	if hud != null and hud.has_method("cover_hub"):
		hud.cover_hub(false)

func open_list(heading: String, description: String) -> VBoxContainer:
	close_list()
	menu = PanelContainer.new()
	add_child(menu)
	menu.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.PANEL, Color.TRANSPARENT, 30))
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	menu.add_child(col)
	col.add_child(hud.label(heading,26,UiKit.WHITE,true))
	var hint = hud.label(description,17,UiKit.MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.visible = not description.is_empty()
	col.add_child(hint)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(scroll)
	if hud.story_lab:
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var stack = VBoxContainer.new()
	stack.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(stack)
	# (Fecha-se com o voltar da barra do mapa.)
	if hud.has_method("cover_hub"):
		hud.cover_hub(true)
	fit_list.call_deferred(scroll, stack)
	return stack

## A lista é uma folha em baixo, como o cartão dos sítios: da altura do que tem, e nunca por
## baixo da barra do mapa (que lhe tapava as primeiras linhas).
func fit_list(scroll: ScrollContainer, stack: Control) -> void:
	if not is_instance_valid(menu) or not is_instance_valid(scroll):
		return
	var top: float = get("safe_top") if "safe_top" in self else 0.0
	var bottom: float = get("safe_bottom") if "safe_bottom" in self else 0.0
	var side := maxf(UiKit.SIDE, (size.x - 760.0) * 0.5)
	menu.set_anchors_preset(PRESET_BOTTOM_WIDE)
	menu.grow_vertical = GROW_DIRECTION_BEGIN
	menu.offset_left = side
	menu.offset_right = -side
	menu.offset_bottom = -(bottom + 14.0)
	menu.offset_top = menu.offset_bottom
	scroll.custom_minimum_size.y = maxf(120.0, minf(stack.get_combined_minimum_size().y, size.y - top - bottom - 150.0))

func list_chapters(step: int = -1):
	var chapters: Array = hud.bosses_entries.chapters[int(hard)]
	var matches = []
	for i in chapters.size():
		if step < 0 or chapters[i].step == step:
			matches.append(i)
	if matches.size() == 1:
		read_chapter(matches[0])
		return
	var stack = open_list(tr("CAPÍTULOS") + " · " + tr("TEMPORADA %d") % (2 if hard else 1), "")
	for i in matches:
		var chapter = chapters[i]
		var title = tr(chapter.lines[0][1])
		var seen = read_chapters[int(hard)].has(i)
		# A cara de quem é o capítulo: o rival do passo dele.
		var who := int(entries[clampi(int(chapter.step), 0, entries.size() - 1)].skin) if not entries.is_empty() else 0
		var button = StoryRow.make({"tag": tr("CAPÍTULO %d") % (i + 1), "title": title, "mark": "visto" if seen else "direita",
			"tone": Color(UiKit.ROBOT_SUNS[who]), "picture": FACES, "region": Rect2(who % 6 * 192, who / 6 * 192, 192, 192)})
		button.pressed.connect(read_chapter.bind(i))
		stack.add_child(button)

func read_chapter(i: int):
	close_list()
	var chapter = hud.bosses_entries.chapters[int(hard)][i]
	focus_step(chapter.step)
	hud.play_story_talk(chapter.lines)
	hud.story_talk.finished.connect(mark_read.bind(int(hard), i), CONNECT_ONE_SHOT)

func mark_read(skipped: bool, season: int, chapter: int):
	if not skipped:
		read_chapters[season][chapter] = true

func list_band(band: String):
	var hint = tr(Story.DISTRICTS[band][3]) if Story.DISTRICTS.has(band) else tr("FILLER")
	var stack = open_list(tr(Book.band_name(band)), hint)
	for index in pins[band]:
		var entry: Dictionary = entries[index]
		var button = hud.make_button(("✓ " if entry.beaten else "") + tr(entry.name), entry.open)
		button.icon = hud.robot_art.get(entry.skin) if entry.open else hud.robot_dark_art.get(entry.skin)
		button.add_theme_constant_override("icon_max_width",42)
		button.add_theme_font_size_override("font_size",18)
		button.disabled = not entry.open
		button.pressed.connect(pick.bind(index))
		stack.add_child(button)
