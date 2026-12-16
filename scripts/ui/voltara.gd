extends Control
## City in map coordinates. Each side street ends in a district with its own episode list.
const Story = preload("res://scripts/story/story_script.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const Book = preload("res://scripts/ui/relic_book.gd")
const EXTENT = 2400.0
const ROAD = [Vector2(890,1900),Vector2(1320,2020),Vector2(1500,1650),Vector2(1060,1560),
	Vector2(650,1400),Vector2(940,1130),Vector2(1390,1230),Vector2(1680,970),
	Vector2(1260,790),Vector2(930,560),Vector2(1340,330)]
const BRANCHES = {
	"bit":Vector2(550,2100),"batida":Vector2(630,1770),"orbita":Vector2(1660,2170),
	"bigorna":Vector2(1810,1810),"faisca":Vector2(2080,1570),"broto":Vector2(900,1310),
	"eclipse":Vector2(340,1610),"salvo":Vector2(230,1330),"rosca":Vector2(660,970),
	"gancho":Vector2(1000,880),"magnus":Vector2(1700,620),"helio":Vector2(610,420)}
const LANDMARKS = [
	[Vector2(420,370),"Castle Siege · Ilhas","jardim",8],
	[Vector2(500,770),"Castle Siege · Floresta","terra",6],
	[Vector2(1540,275),"Estação Orbital","orbita",9],
	[Vector2(2030,2080),"Ilha Jardim","jardim",1],
	[Vector2(2110,1320),"Base Submarina","oceano",5],
	[Vector2(290,901),"Floresta","terra",4],
	[Vector2(355,1830),"Ferro-Velho","terra",4],
	[Vector2(1160,1040),"Cidade Alta","cidade",5],
	[Vector2(1080,2170),"Circuito Aurora","aurora",0],
	[Vector2(1510,1440),"Posto Terrestre","terra",2],
	[Vector2(750,2055),"Arena Aurora","aurora",0]]
var hud
var entries: Array
var hard := false
var land: TextureRect
var ink: Control
var centre := ROAD[0] as Vector2
var zoom := 0.81
var fingers := {}
var down := Vector2.ZERO
var moved := false
var active := {}
var pins := {}
var photos := {}
var venues := {}
var menu: PanelContainer
var current := 0

func _ready():
	clip_contents = true
	mouse_filter = MOUSE_FILTER_STOP
	land = TextureRect.new()
	land.texture = load("res://art/story/voltara.jpg")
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
	land.material.set_shader_parameter("count",clearings.size())
	clearings.resize(24)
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
	zoom = clampf(zoom * factor, maxf(0.35, maxf(size.x,size.y)/EXTENT), 1.55)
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
	for band in active:
		if point(BRANCHES[band]).distance_to(pos) < 62:
			list_band(band)
			return
	for i in range(ROAD.size()):
		var offset = pos - point(ROAD[i])
		var badge = Rect2(Vector2(clampf(zoom * 48, 23, 45)-9,-45), Vector2(72,52))
		if entries[i].open and (offset.length() < 58 or (zoom > 0.68 and badge.has_point(offset))):
			play(i)
			return

func list_band(band: String):
	menu = PanelContainer.new()
	add_child(menu)
	menu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	menu.add_theme_stylebox_override("panel",UiKit.flat(UiKit.NIGHT,UiKit.CYAN,16))
	var col = VBoxContainer.new()
	menu.add_child(col)
	var title = hud.label(tr(Book.band_name(band)),22,UiKit.SUN,true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var hint = hud.label(tr(Story.DISTRICTS[band][3]) if Story.DISTRICTS.has(band) else tr("FILLER"),16,UiKit.WHITE)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(hint)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	col.add_child(scroll)
	var stack = VBoxContainer.new()
	stack.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(stack)
	for index in pins[band]:
		var entry: Dictionary = entries[index]
		var button = hud.make_button(("✓ " if entry.beaten else "") + tr(entry.name), entry.open)
		button.icon = hud.robot_art.get(entry.skin) if entry.open else hud.robot_dark_art.get(entry.skin)
		button.add_theme_constant_override("icon_max_width",42)
		button.add_theme_font_size_override("font_size",18)
		button.disabled = not entry.open
		button.pressed.connect(play.bind(index))
		stack.add_child(button)
	var back = hud.make_button("VOLTAR",false)
	back.pressed.connect(close_list)
	col.add_child(back)

func photo(key: String) -> Texture2D:
	if not photos.has(key):
		var path = "res://art/ui/maps/%s.png" % key
		photos[key] = load(path) if ResourceLoader.exists(path) else null
	return photos[key]

func plaque(at: Vector2, text: String, color: Color):
	var font = UiKit.strong_font()
	var px = 15 if zoom >= 0.66 else 11
	var w = font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x + 18
	UiKit.flat(Color("101d32"),color,9).draw(ink.get_canvas_item(),Rect2(at-Vector2(w/2,12),Vector2(w,24)))
	ink.draw_string(font,at+Vector2(9-w/2,5),text,HORIZONTAL_ALIGNMENT_LEFT,-1,px,color)

func paint():
	if entries.is_empty(): return
	for i in range(1,ROAD.size()):
		if not entries[i-1].open: break
		var a = point(ROAD[i-1])
		var b = point(ROAD[i])
		ink.draw_line(a,b,UiKit.NIGHT,13,true)
		ink.draw_dashed_line(a,b,UiKit.GOLD if entries[i].open else UiKit.MUTED,5,12)
	for band in active:
		var start = point(ROAD[active[band]])
		var end = point(BRANCHES[band])
		ink.draw_line(start, end, Color("235371"), 7, true)
		ink.draw_dashed_line(start, end, UiKit.CYAN, 4, 10)
	for site in LANDMARKS:
		if not entries[site[3]].open or zoom < 0.75: continue
		var at = point(site[0])
		ink.draw_texture_rect(photo(site[2]),Rect2(at-Vector2(32,23),Vector2(64,46)),false)
		plaque(at + Vector2(0,27),tr(site[1]),UiKit.WHITE)
	for i in range(ROAD.size()):
		if not entries[i].open and (i == 0 or not entries[i-1].open): continue
		var at = point(ROAD[i])
		var tone = UiKit.MINT if entries[i].beaten else UiKit.SUN if entries[i].open else UiKit.MUTED
		var r = clampf(zoom * 48, 23, 45)
		ink.draw_circle(at,r+5,tone)
		ink.draw_circle(at,r,UiKit.NIGHT)
		var tex = hud.robot_art.get(entries[i].skin) if entries[i].open else hud.robot_dark_art.get(entries[i].skin)
		if tex:
			ink.draw_texture_rect(tex,Rect2(at-Vector2(0.75,1)*r,Vector2(1.5,2)*r),false)
		plaque(at+Vector2(0,r+8),str(i+1)+" · "+tr(entries[i].name),tone)
		if zoom > 0.68 and entries[i].open:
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
		ink.draw_circle(at,25,UiKit.CYAN)
		ink.draw_circle(at,21,UiKit.NIGHT)
		ink.draw_string(UiKit.title_font(),at+Vector2(-20,6),"%d/%d" % [n,pins[band].size()],HORIZONTAL_ALIGNMENT_CENTER,40,16,UiKit.WHITE)
		plaque(at+Vector2(0,33),title,UiKit.CYAN)
