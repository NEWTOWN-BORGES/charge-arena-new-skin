extends RefCounted
## The interface's look, in one place: its palette, its type and the shapes everything is cut from.
##
## The picture comes first (the robots, the map, the arena). Over it there is only coal and white, and one colour:
## full on the single action that matters on each screen, and as a thin line under whatever is chosen. The colour is the
## player's (the robot's own, unless one of the PALETTES is picked in the Options). Names and titles
## lean a little, in Anton; captions are Barlow Condensed and the texts Barlow. Keys and cards are plates that lean to
## the right (`slab`, `key_styles`), panels have two corners cut the same way (`flat`, `box`). No round corners, no rims,
## no glow.
##
## "Voltar" is always the same key in the same place: the bottom left corner, under the thumb (SIDE, DOCK, BACK).
##
## Small shapes are drawn from one generated atlas (`atlas()`), so a whole screen of discs, rings and boxes lands in a
## single batch instead of one draw call per shape.
const TITLE_FILE = preload("res://art/fonts/Anton-Regular.ttf")
const BODY_FILE = preload("res://art/fonts/Barlow-Medium.ttf")
const STRONG_FILE = preload("res://art/fonts/Barlow-SemiBold.ttf")
const LABEL_FILE = preload("res://art/fonts/BarlowCondensed-SemiBold.ttf")

# The palettes the player can choose from in the Options: the coal behind every screen, the plates and keys, the colour of
# the action and the ink that reads on it.
const PALETTES = [
	{"id": "ambar", "name": "Âmbar", "night": "12110f", "card": "2b261f", "sun": "f5b83d", "ink": "1c1304"},
	{"id": "laranja", "name": "Laranja", "night": "121214", "card": "29292e", "sun": "ff7b3d", "ink": "1c0c04"},
	{"id": "vermelho", "name": "Vermelho", "night": "0f0f12", "card": "27272d", "sun": "e93c4a", "ink": "ffffff"},
	{"id": "azul", "name": "Azul", "night": "0d1422", "card": "202c44", "sun": "4fa3ff", "ink": "06101f"},
	{"id": "turquesa", "name": "Turquesa", "night": "0b1618", "card": "1b3034", "sun": "38d1be", "ink": "04201c"},
	{"id": "osso", "name": "Osso", "night": "131313", "card": "2c2c2c", "sun": "f1ead9", "ink": "161616"},
]
const PALETTE_FILE = "user://interface.cfg"
# DO ROBÔ, the one the game starts with: the menus wear the colour of the robot you play with, one for each of the 24.
const ROBOT := "robo"
const ROBOT_SUNS := ["35cdb8", "ff9a3c", "a98bff", "8fd85a", "f7b91e", "8a5cff", "4f9bea", "59dcf0", "f04a5e", "e8573a", "ffcf48", "f0303e",
	"ff4a34", "ffc23a", "a2f01e", "ff6a18", "ff2f4f", "3fb0ff", "b45cff", "ff4fb0", "2ee6a0", "ff6a2a", "ffe45c", "ffcf4a"]
static var robot := 0
static var palette := ROBOT
# What the palette paints. NIGHT is the coal, PANEL the plates and CARD the keys; FIELD is a well sunk in a plate and EMPTY
# what is not filled yet; SUN is the action, SUN_INK the same colour for accent words and ON_SUN the ink that goes on it.
static var NIGHT: Color
static var PANEL: Color
static var CARD: Color
static var CARD_HI: Color
static var GLASS: Color
static var FIELD: Color
static var EMPTY: Color
static var SUN: Color
static var SUN_LIP: Color
static var SUN_INK: Color
static var ON_SUN: Color
# The rest is the same whatever the palette. Plates and cards have no rim: the edges are here for whoever asks for one
# with an alpha of its own, and so is the lip that once stood under every key.
const PANEL_EDGE = Color(0.30, 0.32, 0.36, 0.0)
const CARD_EDGE = Color(0.36, 0.38, 0.43, 0.0)
const LIP = Color(0.02, 0.022, 0.028, 0.0)
const INK = Color("101216")
const WHITE = Color("f3f4f1")
const MUTED = Color("a3a4a8")
const MINT = Color("6fd6a6")
const MINT_LIP = Color("2c6b50")
const GOLD = Color("e9b84e")
const DANGER = Color("f4505f")
const CYAN = Color("35bff2")
const CORAL = Color("f4505f")

# How far a plate's top leans to the right: a key by its height, a card by the same few pixels whatever its height.
const KEY_SKEW = 0.16
const CUT = 14.0
# The screens' own measures, on the 720-wide canvas: the side margin, the bar of keys at the bottom, its distance from
# the edge of the screen and the back key that opens it.
const SIDE = 24.0
const DOCK = 86.0
const UNDER = 24.0
const BACK = Vector2(108, 86)

# Where each shape sits in the atlas.
const DISC = Rect2(0, 0, 128, 128)
const RING = Rect2(128, 0, 128, 128)
const BOX = Rect2(0, 128, 64, 64)
const BOX_RIM = Rect2(64, 128, 64, 64)
const SMALL = Rect2(128, 128, 24, 24)
const SMALL_RIM = Rect2(152, 128, 24, 24)
const SOLID = Rect2(242, 130, 4, 4)
const BOX_CORNER = 14.0
const SMALL_CORNER = 8.0

static var _atlas: Texture2D
# The engine's own font stays behind ours for the symbols the game fonts lack (arrows, stars).
static var _symbols: Font
static var _fonts: Dictionary = {}
static var _theme: Theme
# A simulated cutout for tests and screenshots, in interface units (left, top, right, bottom);
# negative means "read the phone".
static var safe_test := Vector4(-1, -1, -1, -1)

# The parts of the screen the camera cutout (a waterdrop notch, like the Redmi 15C's) or the
# gesture bar cover, in interface units of a canvas of size `canvas`: x = left, y = top,
# z = right, w = bottom. Lying down the notch sits on a side; standing up, at the top.
static func safe_margins(canvas: Vector2) -> Vector4:
	if safe_test.x >= 0.0:
		return safe_test
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	var screen: Vector2i = DisplayServer.window_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if screen.x <= 0 or screen.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return Vector4.ZERO
	var kx: float = canvas.x / float(screen.x)
	var ky: float = canvas.y / float(screen.y)
	return Vector4(maxf(0.0, safe.position.x) * kx, maxf(0.0, safe.position.y) * ky, maxf(0.0, screen.x - safe.end.x) * kx, maxf(0.0, screen.y - safe.end.y) * ky)
static var _styles: Dictionary = {}

# --- the palette ----------------------------------------------------------------------------
static func _static_init() -> void:
	# The player's choice, read before anything is built.
	var file := ConfigFile.new()
	if file.load(PALETTE_FILE) == OK:
		robot = int(file.get_value("interface", "robot", 0))
	mix(String(file.get_value("interface", "colour", ROBOT)))

## The palette of the robot you play with: its colour for the action, and a coal and plates that lean towards it.
static func robot_entry() -> Dictionary:
	var sun := Color(String(ROBOT_SUNS[clampi(robot, 0, ROBOT_SUNS.size() - 1)]))
	var ink := sun.darkened(0.88) if sun.get_luminance() > 0.34 else Color.WHITE
	return {"id": ROBOT, "name": "Do robô", "night": Color.from_hsv(sun.h, 0.30, 0.075).to_html(false), "card": Color.from_hsv(sun.h, 0.30, 0.185).to_html(false),
		"sun": sun.to_html(false), "ink": ink.to_html(false)}

## Mixes the colours of a palette (the first one if there is none with that name).
static func mix(id: String) -> void:
	var entry: Dictionary = robot_entry() if id == ROBOT else PALETTES[0]
	for one in PALETTES:
		if one.id == id:
			entry = one
	palette = entry.id
	NIGHT = Color(String(entry.night))
	CARD = Color(String(entry.card))
	PANEL = NIGHT.lerp(CARD, 0.35)
	CARD_HI = CARD.lerp(Color.WHITE, 0.075)
	GLASS = Color(NIGHT.lerp(CARD, 0.2), 0.84)
	FIELD = NIGHT.darkened(0.35)
	EMPTY = CARD.lerp(Color.WHITE, 0.05)
	SUN = Color(String(entry.sun))
	SUN_INK = SUN
	SUN_LIP = SUN.darkened(0.32)
	ON_SUN = Color(String(entry.ink))

static func _shades() -> Array:
	return [NIGHT, PANEL, CARD, CARD_HI, Color(GLASS, 1.0), FIELD, EMPTY, SUN, SUN_LIP, ON_SUN]

## Changes the palette with the game running: the new colours take the place of the old ones in every box already made and in
## everything under `root`. The choice is kept for the next time.
static func use_palette(id: String, root: Node = null) -> void:
	var before := _shades()
	mix(id)
	var after := _shades()
	var file := ConfigFile.new()
	file.load(PALETTE_FILE)
	file.set_value("interface", "colour", palette)
	file.set_value("interface", "robot", robot)
	file.save(PALETTE_FILE)
	var done := {}
	for box in _styles.values():
		_repaint_box(box, before, after, done)
	_styles.clear()            # their names are made from the colours they had
	for kind in _keys:
		var fresh := _key_faces(kind)
		for state in fresh:
			_keys[kind][state].bg_color = fresh[state].bg_color
			_keys[kind][state].border_color = fresh[state].border_color
			done[_keys[kind][state]] = true
	if _theme != null:
		_repaint_theme(_theme, before, after, done)
	if root != null:
		_repaint_tree(root, before, after, done)

static func _swap(color: Color, before: Array, after: Array) -> Color:
	for i in before.size():
		var old: Color = before[i]
		if absf(old.r - color.r) < 0.003 and absf(old.g - color.g) < 0.003 and absf(old.b - color.b) < 0.003:
			return Color(after[i], color.a)
	return color

static func _repaint_box(box, before: Array, after: Array, done: Dictionary) -> void:
	if box is StyleBoxFlat and not done.has(box):
		done[box] = true
		box.bg_color = _swap(box.bg_color, before, after)
		box.border_color = _swap(box.border_color, before, after)

static func _repaint_theme(theme: Theme, before: Array, after: Array, done: Dictionary) -> void:
	for type in theme.get_type_list():
		for name in theme.get_color_list(type):
			theme.set_color(name, type, _swap(theme.get_color(name, type), before, after))
		for name in theme.get_stylebox_list(type):
			_repaint_box(theme.get_stylebox(name, type), before, after, done)

static func _repaint_tree(node: Node, before: Array, after: Array, done: Dictionary) -> void:
	if node is Control:
		for entry in node.get_property_list():
			var name: String = entry.name
			if name.begins_with("theme_override_colors/"):
				var key := name.get_slice("/", 1)
				if node.has_theme_color_override(key):
					node.add_theme_color_override(key, _swap(node.get_theme_color(key), before, after))
			elif name.begins_with("theme_override_styles/"):
				var key := name.get_slice("/", 1)
				if node.has_theme_stylebox_override(key):
					_repaint_box(node.get_theme_stylebox(key), before, after, done)
		if node is ColorRect:
			node.color = _swap(node.color, before, after)
		node.queue_redraw()
	for child in node.get_children(true):
		_repaint_tree(child, before, after, done)

## A 3D window inside the menus, drawn at the screen's own pixels. The menus are laid out 720 wide
## and stretched to the phone (1080 on the S23): a SubViewportContainer drew its 3D at 720 and the
## stretch blurred it. Here the container is `density` times bigger and shown that much smaller.
## Returns the density: points inside the window are the menu's points times it.
static func sharpen(frame: SubViewportContainer, area: Vector2, most: float = 2.0) -> float:
	var density := 1.0
	if frame.is_inside_tree():
		density = clampf(frame.get_viewport().get_final_transform().get_scale().x, 1.0, maxf(most, 1.0))
	frame.size = area * density
	frame.scale = Vector2.ONE / density
	return density

# --- type ----------------------------------------------------------------------------------
static func _prepare(file: FontFile) -> FontFile:
	# Plain rasterised glyphs. A distance-field font looked like the cheaper choice — one
	# atlas for every size — but once the menus had used a few hundred glyphs they spread
	# over many texture pages and the HUD's words broke into a batch every few letters.
	file.multichannel_signed_distance_field = false
	if _symbols == null:
		_symbols = ThemeDB.fallback_font
	file.fallbacks = [_symbols]
	return file

## Names, titles, the score and the big moments: Anton, leaning a little.
static func title_font() -> Font:
	if not _fonts.has("title"):
		var lean := FontVariation.new()
		lean.base_font = _prepare(TITLE_FILE)
		lean.variation_transform = Transform2D(Vector2(1.0, 0.11), Vector2(0.0, 1.0), Vector2.ZERO)
		_fonts["title"] = lean
	return _fonts["title"]

## The words on the keys: Anton standing up (the key itself leans), with a little air between the letters.
static func key_font() -> Font:
	if not _fonts.has("key"):
		var air := FontVariation.new()
		air.base_font = _prepare(TITLE_FILE)
		air.spacing_glyph = 1
		_fonts["key"] = air
	return _fonts["key"]

## Captions on cards and the lines under a title.
static func label_font() -> Font:
	if not _fonts.has("label"):
		var air := FontVariation.new()
		air.base_font = _prepare(LABEL_FILE)
		air.spacing_glyph = 1
		_fonts["label"] = air
	return _fonts["label"]

static func body_font() -> Font:
	if not _fonts.has("body"):
		_fonts["body"] = _prepare(BODY_FILE)
	return _fonts["body"]

## Small capitals: wide and heavy enough to hold up at ten pixels.
static func strong_font() -> Font:
	if not _fonts.has("strong"):
		_fonts["strong"] = _prepare(STRONG_FILE)
	return _fonts["strong"]

# --- shapes ---------------------------------------------------------------------------------
static func atlas() -> Texture2D:
	if _atlas != null:
		return _atlas
	var image = Image.create(256, 256, false, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 0))
	_round(image, DISC, -1.0)
	_round(image, RING, 5.0)
	_cut_box(image, BOX, BOX_CORNER - 1.0, -1.0)
	_cut_box(image, BOX_RIM, BOX_CORNER - 1.0, 2.2)
	_cut_box(image, SMALL, SMALL_CORNER - 3.0, -1.0)
	_cut_box(image, SMALL_RIM, SMALL_CORNER - 3.0, 1.6)
	image.fill_rect(Rect2i(SOLID.grow(2)), Color.WHITE)
	_atlas = ImageTexture.create_from_image(image)
	return _atlas

## Writes one white shape: `reach` gives how far a point is outside it (negative inside); with a `stroke`, just its rim.
static func _stamp(image: Image, area: Rect2, stroke: float, reach: Callable) -> void:
	for y in range(int(area.size.y)):
		for x in range(int(area.size.x)):
			var d: float = reach.call(Vector2(x + 0.5, y + 0.5) - area.size * 0.5)
			var cover = clampf(0.5 - d, 0.0, 1.0)
			if stroke > 0.0:
				cover = minf(cover, clampf(d + stroke + 0.5, 0.0, 1.0))
			if cover > 0.0:
				image.set_pixel(int(area.position.x) + x, int(area.position.y) + y, Color(1, 1, 1, cover))

static func _round(image: Image, area: Rect2, stroke: float) -> void:
	var radius: float = area.size.x * 0.5 - 1.0
	_stamp(image, area, stroke, func(p: Vector2) -> float: return p.length() - radius)

## A box with its top left and bottom right corners cut: the nine-slice of the leaning plates.
static func _cut_box(image: Image, area: Rect2, cut: float, stroke: float) -> void:
	var half = area.size * 0.5 - Vector2.ONE
	var edge: float = half.x + half.y - cut
	_stamp(image, area, stroke, func(p: Vector2) -> float:
		return maxf(maxf(absf(p.x) - half.x, absf(p.y) - half.y), (absf(p.x + p.y) - edge) * 0.7071))

static func slice(canvas: CanvasItem, rect: Rect2, region: Rect2, corner: float, color: Color, scale: float = 1.0) -> void:
	# Nine plain textured rects instead of a nine-patch command, so they batch with the rest.
	var texture = atlas()
	var c = minf(corner * scale, minf(rect.size.x, rect.size.y) * 0.5)
	var xs = [rect.position.x, rect.position.x + c, rect.end.x - c, rect.end.x]
	var ys = [rect.position.y, rect.position.y + c, rect.end.y - c, rect.end.y]
	var us = [region.position.x, region.position.x + corner, region.end.x - corner, region.end.x]
	var vs = [region.position.y, region.position.y + corner, region.end.y - corner, region.end.y]
	for j in range(3):
		if ys[j + 1] <= ys[j]:
			continue
		for i in range(3):
			if xs[i + 1] <= xs[i]:
				continue
			canvas.draw_texture_rect_region(texture, Rect2(xs[i], ys[j], xs[i + 1] - xs[i], ys[j + 1] - ys[j]), Rect2(us[i], vs[j], us[i + 1] - us[i], vs[j + 1] - vs[j]), color)

static func disc(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	canvas.draw_texture_rect_region(atlas(), Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), DISC, color)

static func ring(canvas: CanvasItem, center: Vector2, radius: float, color: Color) -> void:
	# The stroke scales with the ring: about four per cent of its radius.
	canvas.draw_texture_rect_region(atlas(), Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), RING, color)

static func fill(canvas: CanvasItem, rect: Rect2, color: Color) -> void:
	canvas.draw_texture_rect_region(atlas(), rect, SOLID, color)

static func box(canvas: CanvasItem, rect: Rect2, color: Color, rim: Color = Color.TRANSPARENT, small: bool = false) -> void:
	var corner = SMALL_CORNER if small else BOX_CORNER
	slice(canvas, rect, SMALL if small else BOX, corner, color, 1.0 if small else 0.8)
	if rim.a > 0.0:
		slice(canvas, rect, SMALL_RIM if small else BOX_RIM, corner, rim, 1.0 if small else 0.8)

## The house's shape: a plate inside `rect` whose top leans `cut` pixels to the right. `line`, when it has a colour, runs
## along its bottom edge, `thick` pixels tall: the mark of what is chosen.
static func slab(canvas: CanvasItem, rect: Rect2, color: Color, cut: float = CUT, line: Color = Color.TRANSPARENT, thick: int = 4) -> void:
	if rect.size.y <= 0.0 or rect.size.x <= cut:
		return
	var skew: float = snappedf(cut / rect.size.y, 0.002)
	var key := "slab|%s|%s|%s|%d" % [color, skew, line, thick if line.a > 0.0 else 0]
	var s: StyleBoxFlat = _styles.get(key)
	if s == null:
		if _styles.size() > 900:
			_styles.clear()            # colours that breathe leave a box each behind
		s = StyleBoxFlat.new()
		s.bg_color = color
		s.skew = Vector2(skew, 0.0)
		s.anti_aliasing = true
		if line.a > 0.0:
			s.border_width_bottom = thick
			s.border_color = line
		_styles[key] = s
	s.draw(canvas.get_canvas_item(), rect.grow_individual(-cut * 0.5, 0.0, -cut * 0.5, 0.0))

## The four corners of a slab, clockwise from the top left (for pictures and shades cut the same way).
static func slab_points(rect: Rect2, cut: float = CUT) -> PackedVector2Array:
	return PackedVector2Array([rect.position + Vector2(cut, 0.0), Vector2(rect.end.x, rect.position.y),
		rect.end - Vector2(cut, 0.0), Vector2(rect.position.x, rect.end.y)])

## Where `rect` lands on the picture `tex` when it covers it (cropping what is left over, centred at height `focus`):
## the zoom and the corner of the crop.
static func _crop(tex: Texture2D, rect: Rect2, focus: float, zoom: float) -> Array:
	var ts: Vector2 = tex.get_size()
	var fit: float = maxf(rect.size.x / ts.x, rect.size.y / ts.y) * maxf(zoom, 1.0)
	var src := Vector2(rect.size.x / fit, rect.size.y / fit)
	return [fit, Vector2((ts.x - src.x) * 0.5, clampf(ts.y * focus - src.y * 0.5, 0.0, ts.y - src.y)), src]

static func _cover_points(canvas: CanvasItem, tex: Texture2D, rect: Rect2, pts: PackedVector2Array, focus: float, tint: Color, zoom: float) -> void:
	var crop := _crop(tex, rect, focus, zoom)
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append((crop[1] + (p - rect.position) / float(crop[0])) / tex.get_size())
	canvas.draw_polygon(pts, PackedColorArray([tint]), uvs, tex)

## An image filling a slab: the pictures on the cards.
static func cover_slab(canvas: CanvasItem, tex: Texture2D, rect: Rect2, cut: float = CUT, focus: float = 0.5, tint: Color = Color.WHITE, zoom: float = 1.0) -> void:
	if tex != null:
		_cover_points(canvas, tex, rect, slab_points(rect, cut), focus, tint, zoom)

## A shade over a slab's lower part, from nothing at height `from` (0 to 1) to `dark` at the bottom: the words over a
## picture read, and the picture stays.
static func shade_slab(canvas: CanvasItem, rect: Rect2, dark: Color, cut: float = CUT, from: float = 0.45) -> void:
	var lean: float = cut * (1.0 - from)
	var y: float = rect.position.y + rect.size.y * from
	var clear := Color(dark, 0.0)
	canvas.draw_polygon(PackedVector2Array([Vector2(rect.position.x + lean, y), Vector2(rect.end.x - cut + lean, y),
		rect.end - Vector2(cut, 0.0), Vector2(rect.position.x, rect.end.y)]), PackedColorArray([clear, clear, dark, dark]))

## An image filling `rect` (cropping what is left over), centred at height `focus` (0 to 1).
static func cover(canvas: CanvasItem, tex: Texture2D, rect: Rect2, focus: float = 0.5, tint: Color = Color.WHITE, zoom: float = 1.0) -> void:
	if tex == null:
		return
	var crop := _crop(tex, rect, focus, zoom)
	canvas.draw_texture_rect_region(tex, rect, Rect2(crop[1], crop[2]), tint)

## The outline of a panel with its two corners cut (the shape `flat` draws), clockwise: for pictures and shades that must
## keep the corners of the card under them.
static func round_points(rect: Rect2, radius: float, _steps: int = 1) -> PackedVector2Array:
	var c: float = minf(corner_cut(radius), minf(rect.size.x, rect.size.y) * 0.5)
	return PackedVector2Array([rect.position + Vector2(c, 0), Vector2(rect.end.x, rect.position.y), rect.end - Vector2(0, c),
		rect.end - Vector2(c, 0), Vector2(rect.position.x, rect.end.y), rect.position + Vector2(0, c)])

## An image filling a panel (cropping what is left over, centred at height `focus`).
static func cover_round(canvas: CanvasItem, tex: Texture2D, rect: Rect2, radius: float, focus: float = 0.5, tint: Color = Color.WHITE, zoom: float = 1.0) -> void:
	if tex != null:
		_cover_points(canvas, tex, rect, round_points(rect, radius), focus, tint, zoom)

## A shade over a picture, with the same corners: `dark` on the left fading to nothing at
## `reach` of the width, so the words over the picture read.
static func shade_round(canvas: CanvasItem, rect: Rect2, radius: float, dark: Color, reach: float = 0.75) -> void:
	var pts := round_points(rect, radius)
	var colors := PackedColorArray()
	for p in pts:
		var t: float = clampf((p.x - rect.position.x) / maxf(rect.size.x * reach, 1.0), 0.0, 1.0)
		colors.append(Color(dark, dark.a * (1.0 - t)))
	canvas.draw_polygon(pts, colors)

## A portrait `tex` (drawn in `r`) inside the disc of centre `c`: the circle cuts the bottom half
## and the top stays free, so the head and the shoulders rise over the rim.
static func disc_portrait(canvas: CanvasItem, tex: Texture2D, c: Vector2, radius: float, r: Rect2, tint: Color = Color.WHITE) -> void:
	if tex == null:
		return
	var pts := PackedVector2Array([Vector2(c.x - radius, r.position.y), Vector2(c.x + radius, r.position.y)])
	for i in 33:
		var a: float = PI * float(i) / 32.0
		pts.append(c + Vector2(cos(a), sin(a)) * radius)
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append((p - r.position) / r.size)
	canvas.draw_polygon(pts, PackedColorArray([tint]), uvs, tex)

## The tick of what is chosen: a small leaning plate with the check mark in ink.
static func check(canvas: CanvasItem, c: Vector2, color: Color = SUN, radius: float = 15.0) -> void:
	var k: float = radius / 15.0
	slab(canvas, Rect2(c - Vector2(17, 13) * k, Vector2(34, 26) * k), color, 5.0 * k)
	canvas.draw_polyline(PackedVector2Array([c + Vector2(-7, 0) * k, c + Vector2(-2, 5) * k, c + Vector2(8, -6) * k]), ON_SUN if color == SUN else INK, 3.5 * k, true)

## The title of a screen and the line under it. `at` is the title's baseline. Returns how far down the two of them reach.
static func header(canvas: CanvasItem, at: Vector2, title: String, line: String = "", size: int = 40, width: float = -1.0) -> float:
	canvas.draw_string(title_font(), at, canvas.tr(title), HORIZONTAL_ALIGNMENT_LEFT, width, size, WHITE)
	if line == "":
		return at.y + size * 0.25
	var below := at + Vector2(2, size * 0.7)
	canvas.draw_string(label_font(), below, canvas.tr(line), HORIZONTAL_ALIGNMENT_LEFT, width, 18, MUTED)
	return below.y + 6.0

## A quiet caption over a group ("SALA", "ESCOLHE O ROBÔ").
static func section(canvas: CanvasItem, at: Vector2, text: String, size: int = 15) -> void:
	canvas.draw_string(label_font(), at, canvas.tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, size, MUTED)

static func plate(canvas: CanvasItem, rect: Rect2, color: Color = PANEL, rim: Color = PANEL_EDGE, _lip: float = 5.0) -> void:
	# A plate over the picture: one flat see-through face (and a rim only when asked for).
	box(canvas, rect, Color(color, color.a * 0.86), rim)

# --- controls -------------------------------------------------------------------------------
## How much of a corner is cut for a panel asked for with a corner of `radius`.
static func corner_cut(radius: float) -> float:
	return clampf(roundf(radius * 0.55), 2.0, 16.0)

static func flat(color: Color, border: Color = Color.TRANSPARENT, radius: int = 18, lip: int = 0, lip_color: Color = LIP) -> StyleBoxFlat:
	var key = "%s|%s|%d|%d|%s" % [color, border, radius, lip, lip_color]
	if _styles.has(key):
		return _styles[key]
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border if lip == 0 else lip_color
	s.set_border_width_all(2 if border.a > 0.0 and lip == 0 else 0)
	if lip > 0:
		s.border_width_bottom = lip
	s.corner_radius_top_left = int(corner_cut(radius))
	s.corner_radius_bottom_right = int(corner_cut(radius))
	s.corner_detail = 1
	s.anti_aliasing = true
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 12
	s.content_margin_bottom = 12 + lip
	_styles[key] = s
	return s

static func panel_style(color: Color = PANEL, rim: Color = PANEL_EDGE, radius: int = 26) -> StyleBoxFlat:
	# A panel: one flat face. `rim` is kept only when it is a full colour (something chosen).
	var key = "panel|%s|%s|%d" % [color, rim, radius]
	if _styles.has(key):
		return _styles[key]
	var s: StyleBoxFlat = flat(color, rim if rim.a >= 0.9 else Color.TRANSPARENT, radius + 4).duplicate()
	s.content_margin_left = 22
	s.content_margin_right = 22
	s.content_margin_top = 18
	s.content_margin_bottom = 20
	_styles[key] = s
	return s

static var _keys: Dictionary = {}

## The face of a key: a leaning plate that keeps inside the key's own rectangle.
static func key_box(face: Color, line: Color = Color.TRANSPARENT, inset: float = 0.0) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = face
	s.skew = Vector2(KEY_SKEW, 0.0)
	s.anti_aliasing = true
	if line.a > 0.0:
		s.border_width_bottom = 4
		s.border_color = line
	s.content_margin_left = 13
	s.content_margin_right = 13
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	s.expand_margin_left = -6.0 - inset
	s.expand_margin_right = -6.0 - inset
	s.expand_margin_top = -inset
	s.expand_margin_bottom = -inset
	return s

static func key_styles(kind: String) -> Dictionary:
	# A leaning plate that shrinks a hair when it is pressed. `kind` is "primary" (the colour of the action: one per
	# screen), "secondary", "danger", "toggle" (a chosen option: lighter, with the coloured line under it) or "tab" (an
	# option not chosen: no plate at all). Built once per kind: fresh boxes on every call made each repaint count as a
	# theme change.
	if not _keys.has(kind):
		_keys[kind] = _key_faces(kind)
	return _keys[kind]

static func _key_faces(kind: String) -> Dictionary:
	var face = Color(CARD, 0.94)
	var line = Color.TRANSPARENT
	match kind:
		"primary":
			face = SUN
		"toggle":
			face = CARD_HI
			line = SUN
		"tab":
			face = Color(CARD, 0.0)
		"danger":
			face = DANGER
	var lit := Color(face.lightened(0.08), minf(face.a + 0.06, 1.0)) if kind != "tab" else Color(CARD, 0.6)
	var pressed := key_box(face.darkened(0.14) if kind != "tab" else lit, line, 2.0)
	var focus = key_box(Color.TRANSPARENT)
	focus.draw_center = false
	focus.set_border_width_all(2)
	focus.border_color = Color(SUN, 0.8)
	return {"normal": key_box(face, line), "hover": key_box(lit, line), "pressed": pressed, "hover_pressed": pressed,
		"disabled": key_box(Color(CARD, 0.45)), "focus": focus}

static func text_on(kind: String) -> Color:
	return ON_SUN if kind == "primary" else (MUTED if kind == "tab" else WHITE)

static func paint_key(button: Button, kind: String) -> void:
	# Every override is a theme change, and a theme change sends the whole screen back
	# through layout: the HUD asked for the same colours 30 times a second and that alone
	# cost a phone more than the rest of the frame. Paint only when the kind changes.
	if button.get_meta("key_kind", "") == kind:
		return
	button.set_meta("key_kind", kind)
	var styles = key_styles(kind)
	for state in styles:
		button.add_theme_stylebox_override(state, styles[state])
	var ink = text_on(kind)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, ink)
	button.add_theme_color_override("font_disabled_color", Color(MUTED, 0.7))

## A white picture of a leaning plate `size` pixels big, for the icons the engine's own controls ask for (switches and
## the knob of a slider).
static func slab_image(size: Vector2i, cut: float, color: Color) -> Image:
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(color, 0.0))
	for y in size.y:
		var lean: float = cut * (1.0 - (y + 0.5) / float(size.y))
		for x in size.x:
			var cover := clampf(minf(x + 1.0 - lean, size.x - cut + lean - x), 0.0, 1.0)
			if cover > 0.0:
				image.set_pixel(x, y, Color(color, color.a * cover))
	return image

static func theme() -> Theme:
	# Everything that is a Control picks this up from the window: every Button, Label, list,
	# slider and field in the game shares the look without asking for it.
	if _theme != null:
		return _theme
	var t = Theme.new()
	t.default_font = body_font()
	t.default_font_size = 17
	for state in key_styles("secondary").keys():
		t.set_stylebox(state, "Button", key_styles("secondary")[state])
	t.set_font("font", "Button", key_font())
	t.set_font_size("font_size", "Button", 20)
	for state in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(state, "Button", WHITE)
	t.set_color("font_disabled_color", "Button", Color(MUTED, 0.7))
	t.set_color("font_color", "Label", WHITE)
	t.set_stylebox("panel", "PanelContainer", flat(PANEL, PANEL_EDGE, 26))
	t.set_stylebox("panel", "Panel", flat(PANEL, PANEL_EDGE, 26))
	var field = flat(FIELD, CARD_EDGE, 14)
	t.set_stylebox("normal", "LineEdit", field)
	t.set_stylebox("focus", "LineEdit", flat(FIELD, SUN, 14))
	t.set_color("font_color", "LineEdit", WHITE)
	t.set_color("font_placeholder_color", "LineEdit", Color(MUTED, 0.7))
	t.set_color("caret_color", "LineEdit", SUN)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		t.set_stylebox(state, "OptionButton", flat(CARD if state != "hover" else CARD_HI, CARD_EDGE, 14) if state != "focus" else key_styles("secondary").focus)
	t.set_color("font_color", "OptionButton", WHITE)
	t.set_color("font_hover_color", "OptionButton", WHITE)
	t.set_color("font_pressed_color", "OptionButton", WHITE)
	t.set_font("font", "OptionButton", label_font())
	t.set_font_size("font_size", "OptionButton", 18)
	t.set_stylebox("panel", "PopupMenu", flat(PANEL, CARD_EDGE, 14))
	t.set_stylebox("hover", "PopupMenu", flat(CARD_HI, Color.TRANSPARENT, 10))
	t.set_color("font_color", "PopupMenu", WHITE)
	t.set_color("font_hover_color", "PopupMenu", SUN)
	t.set_font("font", "PopupMenu", label_font())
	t.set_font_size("font_size", "PopupMenu", 18)
	var track = flat(FIELD, Color.TRANSPARENT, 4)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", flat(SUN, Color.TRANSPARENT, 4))
	t.set_stylebox("grabber_area_highlight", "HSlider", flat(SUN.lightened(0.1), Color.TRANSPARENT, 4))
	# Slim scroll bars: flat() carries 18 px of padding, which made them as wide as a thumb
	# and pushed over the controls beside them.
	for bar in ["VScrollBar", "HScrollBar"]:
		for part in [["scroll", Color(FIELD, 0.0)], ["grabber", Color(MUTED, 0.28)], ["grabber_highlight", MUTED], ["grabber_pressed", SUN]]:
			var slim = StyleBoxFlat.new()
			slim.bg_color = part[1]
			slim.set_content_margin_all(2)
			t.set_stylebox(part[0], bar, slim)
	t.set_stylebox("panel", "TooltipPanel", flat(PANEL, CARD_EDGE, 10))
	t.set_color("font_color", "TooltipLabel", WHITE)
	t.set_color("font_color", "CheckButton", WHITE)
	t.set_color("font_hover_color", "CheckButton", WHITE)
	t.set_color("font_pressed_color", "CheckButton", WHITE)
	t.set_font("font", "CheckButton", label_font())
	_theme = t
	return t
