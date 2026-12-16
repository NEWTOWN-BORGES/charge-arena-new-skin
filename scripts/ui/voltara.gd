extends Control
## City in map coordinates. Each side street ends in a district with its own episode list.
const Story = preload("res://scripts/story/story_script.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Book = preload("res://scripts/ui/relic_book.gd")
const EXTENT = 2400.0
# Locations in the illustrated city, from the repair district to the power station.
const ROAD = [Vector2(902,1778),Vector2(1500,1720),Vector2(960,1570),Vector2(1310,1390),
	Vector2(1640,1150),Vector2(1120,1130),Vector2(715,1200),Vector2(540,916),
	Vector2(880,778),Vector2(1480,660),Vector2(980,251)]
const BRANCHES = {
	"bit":Vector2(685,2190),"batida":Vector2(1160,1860),"orbita":Vector2(1660,2070),
	"bigorna":Vector2(430,1810),"faisca":Vector2(710,1410),"broto":Vector2(1490,1520),
	"eclipse":Vector2(390,1230),"salvo":Vector2(172,1540),"rosca":Vector2(490,1510),
	"gancho":Vector2(652,1650),"magnus":Vector2(778,478),"helio":Vector2(1340,871)}
# Site, translated name, thumbnail, chapter and label offset.
const LANDMARKS = [
	[Vector2(318,141),"Castle Siege · Ilhas","jardim",8,178],
	[Vector2(200,545),"Castle Siege · Floresta","terra",6,142],
	[Vector2(2110,180),"Estação Orbital","orbita",9,130],
	[Vector2(2070,1540),"Ilha Jardim","jardim",1,150],
	[Vector2(2160,1065),"Base Submarina","oceano",5,160],
	[Vector2(280,860),"Floresta","terra",4,40],
	[Vector2(220,1770),"Ferro-Velho","terra",4,154],
	[Vector2(1190,636),"Cidade Alta","cidade",5,25],
	[Vector2(1005,2252),"Circuito Aurora","aurora",0,16],
	[Vector2(1990,2130),"Posto Terrestre","terra",2,60],
	[Vector2(586,1970),"Arena Aurora","aurora",0,30],
	[Vector2(1940,870),"Praia de Voltara","oceano",5,0]]
const MAX_CLEARINGS = 36
var hud
var entries: Array
var hard := false
var land: TextureRect
var ink: Control
var centre := ROAD[0] as Vector2
var zoom := 0.65
var fingers := {}
var down := Vector2.ZERO
var moved := false
var active := {}
var pins := {}
var photos := {}
var venues := {}
var menu: PanelContainer
var current := 0
var read_chapters := [{}, {}]

func _ready():
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	land = TextureRect.new()
	land.texture = load("res://art/story/voltara.png")
	land.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	land.mouse_filter = MOUSE_FILTER_IGNORE
	land.material = ShaderMaterial.new()
	land.material.shader = preload("res://shaders/voltara_fog.gdshader")
	add_child(land)
	ink = Control.new()
	ink.mouse_filter = MOUSE_FILTER_IGNORE
	ink.draw.connect(paint)
	add_child(ink)
	resized.connect(sync)

func setup(owner_hud, items: Array, season: bool):
	hud = owner_hud
	entries = items
	hard = season
	venues.clear()
	fingers.clear()
	close_list()
	active.clear()
	pins.clear()
	var clearings := PackedVector2Array()
	current = 0
	for i in range(entries.size()):
		var entry: Dictionary = entries[i]
		if i < ROAD.size():
			if entry.open:
				clearings.append(ROAD[i] / EXTENT)
				if i == 0 or entries[i-1].passed:
					current = i
		else:
			if not pins.has(entry.band):
				pins[entry.band] = []
			pins[entry.band].append(i)
			if entry.open and not active.has(entry.band):
				active[entry.band] = Story.ORDER.find(entry.after)
				clearings.append(BRANCHES[entry.band] / EXTENT)
	for site in LANDMARKS:
		if entries[site[3]].open:
			clearings.append(site[0] / EXTENT)
	land.material.set_shader_parameter("count",clearings.size())
	clearings.resize(MAX_CLEARINGS)
	land.material.set_shader_parameter("clearings",clearings)
	centre = ROAD[current]
	sync()

func point(p: Vector2) -> Vector2:
	return (p - centre) * zoom + size / 2

func sync():
	if land == null: return
	var edge = size / (zoom * 2)
	centre = centre.clamp(edge.min(Vector2.ONE*EXTENT/2), (Vector2.ONE*EXTENT-edge).max(Vector2.ONE*EXTENT/2))
	land.position = point(Vector2.ZERO)
	land.size = Vector2.ONE * EXTENT * zoom
	ink.size = size
	ink.queue_redraw()

func magnify(at: Vector2, factor: float):
	var before := zoom
	zoom = clampf(zoom * factor, maxf(0.28, minf(size.x,size.y)/EXTENT), 1.1)
	centre += (at - size/2)*(1.0/before - 1.0/zoom)
	sync()

func _gui_input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		magnify(event.position, 1.18 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 0.85)
		return
	if event is InputEventMagnifyGesture:
		magnify(event.position,event.factor)
		return
	var touch = event is InputEventScreenTouch or event is InputEventScreenDrag
	if not touch and (event.device == InputEvent.DEVICE_ID_EMULATION or not (event is InputEventMouseButton or event is InputEventMouseMotion)):
		return
	var id: int = event.index if touch else -1
	var pos: Vector2 = event.position
	if event is InputEventScreenTouch or event is InputEventMouseButton:
		if event.pressed:
			down = pos
			moved = not fingers.is_empty()
			fingers[id] = pos
		elif fingers.has(id):
			fingers.erase(id)
			if not moved and fingers.is_empty() and down.distance_to(pos) < 12:
				choose(pos)
	elif fingers.has(id):
		var last: Vector2 = fingers[id]
		fingers[id] = pos
		if fingers.size() == 2:
			var ids = fingers.keys()
			var other: Vector2 = fingers[ids[0] if ids[1] == id else ids[1]]
			magnify((pos+other)*0.5,pos.distance_to(other)/maxf(1,last.distance_to(other)))
		else:
			moved = moved or down.distance_to(pos) >= 12
			centre -= (pos-last)/zoom
			sync()
	accept_event()

func play(index: int):
	close_list()
	if hud.story_lab:
		# The map stays underneath the talk, preserving season, position and zoom.
		# No match callback or progression writes, even on Skip or Android Back.
		if index < ROAD.size():
			list_chapters(index)
		else:
			var episode = hud.bosses_entries.episodes[index - ROAD.size()]
			hud.play_story_talk(Story.episode_lines(episode, "intro") + Story.episode_lines(episode, "won"))
		return
	hud.close_bosses()
	hud.story_boss_chosen.emit(index,hard)

func close_list():
	if is_instance_valid(menu):
		menu.queue_free()
	menu = null

func choose(pos: Vector2):
	if is_instance_valid(menu):
		close_list()
		return
	if zoom < 0.54:
		centre += (pos - size/2) / zoom
		zoom = 0.74
		sync()
		return
	for band in active:
		if point(BRANCHES[band]).distance_to(pos) < 62:
			list_band(band)
			return
	for i in range(ROAD.size()):
		var offset = pos - point(ROAD[i])
		var badge = Rect2(Vector2(clampf(zoom * 48, 23, 45)-9,-45), Vector2(72,52))
		if entries[i].open and (offset.length() < 58 or (zoom > 0.60 and badge.has_point(offset))):
			play(i)
			return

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
	centre = ROAD[chapter.step]
	sync()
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

func photo(key: String) -> Texture2D:
	if not photos.has(key):
		var path = "res://art/ui/maps/%s.png" % key
		photos[key] = load(path) if ResourceLoader.exists(path) else null
	return photos[key]

func plaque(at: Vector2, text: String, color: Color):
	var font = UiKit.strong_font()
	var px = 15 if zoom >= 0.62 else 12
	var w = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x + 18
	UiKit.flat(Color("122538f7"),Color("c69d60"),7).draw(ink.get_canvas_item(),Rect2(at-Vector2(w/2,12),Vector2(w,24)))
	ink.draw_string(font,at+Vector2(9-w/2,5),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func paint():
	if entries.is_empty(): return
	if zoom < 0.54:
		# Overview keeps the geography visible without overlapping labels.
		for i in range(ROAD.size()):
			if entries[i].open:
				ink.draw_circle(point(ROAD[i]),12,UiKit.NIGHT)
				ink.draw_circle(point(ROAD[i]),8,UiKit.SUN)
		for band in active:
			ink.draw_circle(point(BRANCHES[band]),8,UiKit.NIGHT)
			ink.draw_circle(point(BRANCHES[band]),5,UiKit.CYAN)
		return
	for i in range(1,ROAD.size()):
		if not entries[i-1].open: break
		var a = point(ROAD[i-1])
		var b = point(ROAD[i])
		ink.draw_line(a,b,Color("152432cc"),8,true)
		ink.draw_dashed_line(a,b,UiKit.GOLD if entries[i].open else UiKit.MUTED,3,10)
	for band in active:
		var start = point(ROAD[active[band]])
		var end = point(BRANCHES[band])
		ink.draw_line(start, end, Color("163d4bb0"), 5, true)
		ink.draw_dashed_line(start, end, Color("9bf0e3"), 2, 8)
	for site in LANDMARKS:
		if not entries[site[3]].open or zoom < 0.54: continue
		var at = point(site[0] + Vector2(0,site[4]))
		if zoom > 0.98:
			ink.draw_texture_rect(photo(site[2]),Rect2(at+Vector2(-32,14),Vector2(64,46)),false)
		plaque(at,tr(site[1]),UiKit.WHITE)
	for i in range(ROAD.size()):
		if not entries[i].open and (i == 0 or not entries[i-1].open): continue
		var at = point(ROAD[i])
		var tone = UiKit.MINT if entries[i].beaten else UiKit.SUN if entries[i].open else UiKit.MUTED
		var r = clampf(zoom * 48, 23, 45)
		ink.draw_circle(at,r+5,Color("4c3826"))
		ink.draw_circle(at,r+3,tone)
		ink.draw_circle(at,r,UiKit.NIGHT)
		var tex = hud.robot_art.get(entries[i].skin) if entries[i].open else hud.robot_dark_art.get(entries[i].skin)
		if tex:
			ink.draw_texture_rect(tex,Rect2(at-Vector2(0.75,1)*r,Vector2(1.5,2)*r),false)
		plaque(at+Vector2(0,r+8),str(i+1)+" · "+tr(entries[i].name),tone)
		if zoom > 0.60 and entries[i].open:
			if not venues.has(i):
				var boss = Story.ORDER_HARD[i] if hard else Story.ORDER[i]
				venues[i] = load("res://art/story/venues/arena_%s%d.jpg" % ["s2_" if hard else "",boss])
			var badge = Rect2(at+Vector2(r-9,-r),Vector2(72,45))
			ink.draw_rect(badge.grow(3),tone)
			ink.draw_texture_rect(venues[i],badge,false)
			plaque(at+Vector2(0,r+34),tr(entries[i].arena),UiKit.WHITE)
	for band in active:
		var at = point(BRANCHES[band])
		var district = Story.DISTRICTS.get(band,[])
		var title = tr(district[1]) if district else tr("FILLER") + (" · GANCHO" if band=="gancho" else " · ECLIPSE")
		var n = pins[band].filter(func(i): return entries[i].beaten).size()
		ink.draw_circle(at,26,Color("51331e"))
		ink.draw_circle(at,24,Color("85e8d5"))
		ink.draw_circle(at,21,UiKit.NIGHT)
		ink.draw_string(UiKit.title_font(),at+Vector2(-20,6),"%d/%d" % [n,pins[band].size()],HORIZONTAL_ALIGNMENT_CENTER,40,16,UiKit.WHITE)
		plaque(at+Vector2(0,33),title,UiKit.CYAN)
