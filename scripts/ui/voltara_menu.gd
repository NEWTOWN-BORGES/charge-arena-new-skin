extends Control
## O que os dois mapas de Voltara partilham (o 2D, scripts/ui/voltara.gd, e o 3D,
## scripts/ui/voltara_3d.gd): jogar um passo ou um episódio, a lista de um bando, os capítulos
## da História e o leitor. Cada mapa só diz onde fica cada coisa (focus_step).
const Story = preload("res://scripts/story/story_script.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Book = preload("res://scripts/ui/relic_book.gd")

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
	if hud.story_lab:
		# The map stays underneath the talk, preserving season, position and zoom.
		# No match callback or progression writes, even on Skip or Android Back.
		if index < Story.ORDER.size():
			list_chapters(index)
		else:
			var episode = hud.bosses_entries.episodes[index - Story.ORDER.size()]
			hud.play_story_talk(Story.episode_lines(episode, "intro") + Story.episode_lines(episode, "won"))
		return
	# No fim da partida o jogo volta ao mapa, ao sítio de onde se partiu.
	if hud.has_method("remember_world"):
		hud.remember_world()
	hud.close_bosses()
	hud.story_boss_chosen.emit(index,hard)

func close_list():
	if is_instance_valid(menu):
		menu.queue_free()
	menu = null

func open_list(heading: String, description: String) -> VBoxContainer:
	close_list()
	menu = PanelContainer.new()
	add_child(menu)
	menu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	menu.add_theme_stylebox_override("panel",UiKit.flat(UiKit.NIGHT,UiKit.CYAN,16))
	var col = VBoxContainer.new()
	menu.add_child(col)
	var title = hud.label(heading,22,UiKit.SUN,true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var hint = hud.label(description,16,UiKit.WHITE)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	var back = hud.make_button("VOLTAR",false)
	back.pressed.connect(close_list)
	col.add_child(back)
	return stack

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
		var button = hud.make_button("%02d   %s%s" % [i + 1, title, "   ✓" if seen else ""], not seen)
		button.custom_minimum_size.y = 56
		button.add_theme_font_size_override("font_size", 18)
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
		button.pressed.connect(play.bind(index))
		stack.add_child(button)
