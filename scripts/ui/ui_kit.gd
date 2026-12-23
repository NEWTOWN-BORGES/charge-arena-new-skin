extends RefCounted
## The interface's look: its palette, its type and the shapes every panel, key and badge is
## cut from. The picture comes first (the robots, the map, the arena) and the interface keeps out of
## its way: flat, see-through shapes with round corners, no rims and no lips, and one yellow key per
## screen for the action that matters.
##
## Shapes are drawn from one small generated atlas (`atlas()`), so a whole screen of discs,
## rings and rounded boxes lands in a single batch instead of one draw call per shape.
const TITLE_FILE = preload("res://art/fonts/LilitaOne-Regular.ttf")
const BODY_FILE = preload("res://art/fonts/Rubik-Variable.ttf")

# The training room's navy (training_menu.gd): deep night behind every screen, dark plates with a
# quiet rim, bright ink for the words, one warm sun for the action that matters and the teams'
# own colours for everything that belongs to a side. The names keep their roles: WHITE is the
# main text colour and PANEL the plates, whatever their tone.
const NIGHT = Color("090c18")
const PANEL = Color("121829")
# Plates and cards have no rim: the edges are here for whoever asks for one with an alpha of its own.
const PANEL_EDGE = Color(0.17, 0.23, 0.37, 0.0)
const CARD = Color("1a2135")
const CARD_HI = Color("252f48")
const CARD_EDGE = Color(0.21, 0.27, 0.42, 0.0)
# The see-through dark of the keys and chips that float over a picture.
const GLASS = Color(0.082, 0.114, 0.204, 0.78)
const FIELD = Color("0d1221")
# The lip that stood under every key and card is gone; with an alpha of its own it is a soft shade.
const LIP = Color(0.02, 0.027, 0.06, 0.0)
const EMPTY = Color("161c2c")
const INK = Color("101b30")
const WHITE = Color("f4f9ff")
const MUTED = Color("a9b6d3")
const SUN = Color("ffd23f")
const SUN_LIP = Color("d7931d")
# The sun as ink: gold that reads on the dark plates, for accent words.
const SUN_INK = Color("ffd05a")
const MINT = Color("38dfa3")
const MINT_LIP = Color("147554")
const GOLD = Color("ffb703")
const DANGER = Color("ff2a4b")
const CYAN = Color("00caff")
const CORAL = Color("ff2a4b")

# Where each shape sits in the atlas.
const DISC = Rect2(0, 0, 128, 128)
const RING = Rect2(128, 0, 128, 128)
const BOX = Rect2(0, 128, 64, 64)
const BOX_RIM = Rect2(64, 128, 64, 64)
const SMALL = Rect2(128, 128, 24, 24)
const SMALL_RIM = Rect2(152, 128, 24, 24)
const SHADOW = Rect2(176, 128, 64, 64)
const SOLID = Rect2(242, 130, 4, 4)
const BOX_CORNER = 14.0
const SMALL_CORNER = 8.0
const SHADOW_CORNER = 28.0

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

static func title_font() -> Font:
	# Chunky rounded capitals for titles, keys, the score and the big moments.
	if not _fonts.has("title"):
		_fonts["title"] = _prepare(TITLE_FILE)
	return _fonts["title"]

static func _weight(value: int) -> Font:
	var key = "body%d" % value
	if not _fonts.has(key):
		var variation = FontVariation.new()
		variation.base_font = _prepare(BODY_FILE)
		variation.variation_opentype = {TextServerManager.get_primary_interface().name_to_tag("wght"): value}
		_fonts[key] = variation
	return _fonts[key]

static func body_font() -> Font:
	return _weight(430)

static func strong_font() -> Font:
	# Captions and small labels in capitals: heavier, so they hold up at ten pixels.
	return _weight(640)

# --- shapes ---------------------------------------------------------------------------------
static func atlas() -> Texture2D:
	if _atlas != null:
		return _atlas
	var image = Image.create(256, 256, false, Image.FORMAT_RGBA8)
	image.fill(Color(1, 1, 1, 0))
	_round_box(image, DISC, 62.0, -1.0)
	_round_box(image, RING, 62.0, 5.0)
	_round_box(image, BOX, BOX_CORNER, -1.0)
	_round_box(image, BOX_RIM, BOX_CORNER, 2.2)
	_round_box(image, SMALL, SMALL_CORNER, -1.0)
	_round_box(image, SMALL_RIM, SMALL_CORNER, 1.6)
	_shadow(image, SHADOW)
	image.fill_rect(Rect2i(SOLID.grow(2)), Color.WHITE)
	_atlas = ImageTexture.create_from_image(image)
	return _atlas

static func _round_box(image: Image, area: Rect2, radius: float, stroke: float) -> void:
	# A white rounded box (a disc when the radius is half the side), or just its rim, with a
	# one pixel antialiased edge. Written once at start-up.
	var half = area.size * 0.5 - Vector2.ONE
	for y in range(int(area.size.y)):
		for x in range(int(area.size.x)):
			var p = Vector2(x + 0.5, y + 0.5) - area.size * 0.5
			var q = (p.abs() - half + Vector2.ONE * radius).max(Vector2.ZERO)
			var d = q.length() + minf(maxf(absf(p.x) - half.x + radius, absf(p.y) - half.y + radius), 0.0) - radius
			var cover = clampf(0.5 - d, 0.0, 1.0)
			if stroke > 0.0:
				cover = minf(cover, clampf(d + stroke + 0.5, 0.0, 1.0))
			if cover > 0.0:
				image.set_pixel(int(area.position.x) + x, int(area.position.y) + y, Color(1, 1, 1, cover))

static func _shadow(image: Image, area: Rect2) -> void:
	var half = area.size * 0.5
	for y in range(int(area.size.y)):
		for x in range(int(area.size.x)):
			var p = (Vector2(x + 0.5, y + 0.5) - half).abs() - half + Vector2.ONE * SHADOW_CORNER
			var d = p.max(Vector2.ZERO).length() - 4.0
			var cover = clampf(1.0 - d / (SHADOW_CORNER - 4.0), 0.0, 1.0)
			image.set_pixel(int(area.position.x) + x, int(area.position.y) + y, Color(1, 1, 1, cover * cover * (3.0 - 2.0 * cover)))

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

## A soft glow behind a panel, in a team's colour (the training room's backdrop).
static func glow(canvas: CanvasItem, center: Vector2, radius: float, color: Color, strength: float = 0.018) -> void:
	for i in 6:
		disc(canvas, center, radius * (1.0 - float(i) * 0.136), Color(color, strength))

## An image filling `rect` (cropping what is left over), centred at height `focus` (0 to 1).
static func cover(canvas: CanvasItem, tex: Texture2D, rect: Rect2, focus: float = 0.5, tint: Color = Color.WHITE, zoom: float = 1.0) -> void:
	if tex == null:
		return
	var ts: Vector2 = tex.get_size()
	var fit: float = maxf(rect.size.x / ts.x, rect.size.y / ts.y) * maxf(zoom, 1.0)
	var src := Vector2(rect.size.x / fit, rect.size.y / fit)
	var at := Vector2((ts.x - src.x) * 0.5, clampf(ts.y * focus - src.y * 0.5, 0.0, ts.y - src.y))
	canvas.draw_texture_rect_region(tex, rect, Rect2(at, src), tint)

# --- the training room's pieces, for every screen ---------------------------------------------

## The outline of a rounded box as one polygon, clockwise (for pictures and shades that must keep
## the round corners of the card under them).
static func round_points(rect: Rect2, radius: float, steps: int = 6) -> PackedVector2Array:
	var r: float = minf(radius, minf(rect.size.x, rect.size.y) * 0.5)
	var centers := [Vector2(rect.end.x - r, rect.position.y + r), rect.end - Vector2(r, r),
		Vector2(rect.position.x + r, rect.end.y - r), rect.position + Vector2(r, r)]
	var pts := PackedVector2Array()
	for k in 4:
		var start: float = -PI * 0.5 + float(k) * PI * 0.5
		for i in steps + 1:
			var a: float = start + PI * 0.5 * float(i) / float(steps)
			pts.append(centers[k] + Vector2(cos(a), sin(a)) * r)
	return pts

## An image filling `rect` with round corners (cropping what is left over, centred at height
## `focus`): the pictures on the cards.
static func cover_round(canvas: CanvasItem, tex: Texture2D, rect: Rect2, radius: float, focus: float = 0.5, tint: Color = Color.WHITE, zoom: float = 1.0) -> void:
	if tex == null:
		return
	var ts: Vector2 = tex.get_size()
	var fit: float = maxf(rect.size.x / ts.x, rect.size.y / ts.y) * maxf(zoom, 1.0)
	var src := Vector2(rect.size.x / fit, rect.size.y / fit)
	var at := Vector2((ts.x - src.x) * 0.5, clampf(ts.y * focus - src.y * 0.5, 0.0, ts.y - src.y))
	var pts := round_points(rect, radius)
	var uvs := PackedVector2Array()
	for p in pts:
		uvs.append((at + (p - rect.position) / fit) / ts)
	canvas.draw_polygon(pts, PackedColorArray([tint]), uvs, tex)

## A shade over a picture, with the same round corners: `dark` on the left fading to nothing at
## `reach` of the width, so the words over the picture read (the training room's rooms).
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

## The tick of what is chosen: a disc with the check mark in ink.
static func check(canvas: CanvasItem, c: Vector2, color: Color = SUN, radius: float = 15.0) -> void:
	var k: float = radius / 15.0
	canvas.draw_circle(c, radius, color)
	canvas.draw_polyline(PackedVector2Array([c + Vector2(-7, 0) * k, c + Vector2(-2, 6) * k, c + Vector2(8, -6) * k]), INK, 3.5 * k, true)

## The title of a screen and the line under it (the training room's header). `at` is the
## title's baseline. Returns how far down the two of them reach.
static func header(canvas: CanvasItem, at: Vector2, title: String, line: String = "", size: int = 40, width: float = -1.0) -> float:
	canvas.draw_string(title_font(), at, canvas.tr(title), HORIZONTAL_ALIGNMENT_LEFT, width, size, WHITE)
	if line == "":
		return at.y + size * 0.25
	var below := at + Vector2(2, size * 0.7)
	canvas.draw_string(strong_font(), below, canvas.tr(line), HORIZONTAL_ALIGNMENT_LEFT, width, 15, MUTED)
	return below.y + 6.0

## A gold caption over a group ("SALA", "ESCOLHE O ROBÔ").
static func section(canvas: CanvasItem, at: Vector2, text: String, size: int = 13) -> void:
	canvas.draw_string(strong_font(), at, canvas.tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, size, SUN)

## The breath round the house's yellow key (JOGAR): a soft band just outside `rect` that swells
## and fades with `clock`. Only the band is drawn, so it can go over the key itself.
static func halo(canvas: CanvasItem, rect: Rect2, clock: float, color: Color = SUN, radius: int = 22) -> void:
	var pulse: float = 0.5 + 0.5 * sin(clock * 3.0)
	for i in 2:
		var width: float = 5.0 + pulse * 3.0 + float(i) * 4.0
		var key := "halo|%d|%d" % [radius, i]
		var s: StyleBoxFlat = _styles.get(key)
		if s == null:
			s = StyleBoxFlat.new()
			s.draw_center = false
			s.corner_detail = 8
			s.anti_aliasing = true
			_styles[key] = s
		s.set_corner_radius_all(radius + int(width))
		s.set_border_width_all(int(ceil(width)))
		s.set_expand_margin_all(width)
		s.border_color = Color(color, (0.16 + pulse * 0.1) * (1.0 - float(i) * 0.55))
		s.draw(canvas.get_canvas_item(), rect)

static func plate(canvas: CanvasItem, rect: Rect2, color: Color = PANEL, rim: Color = PANEL_EDGE, _lip: float = 5.0) -> void:
	# A plate over the picture: one flat see-through face (and a rim only when asked for).
	box(canvas, rect, Color(color, color.a * 0.86), rim)

# --- controls -------------------------------------------------------------------------------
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
	s.set_corner_radius_all(radius)
	s.corner_detail = 8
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
const KEY_RADIUS = 28

static func key_styles(kind: String) -> Dictionary:
	# A flat round key that shrinks a hair when it is pressed. `kind` is "primary"
	# (the sun: one per screen), "toggle" (a chosen option) or "secondary". Built once per
	# kind: fresh boxes on every call made each repaint count as a theme change.
	if _keys.has(kind):
		return _keys[kind]
	var face = GLASS
	match kind:
		"primary":
			face = SUN
		"toggle":
			face = Color(0.93, 0.96, 1.0)
		"danger":
			face = DANGER
	var normal = flat(face, Color.TRANSPARENT, KEY_RADIUS)
	var hover = flat(Color(face.lightened(0.10), minf(face.a + 0.08, 1.0)), Color.TRANSPARENT, KEY_RADIUS)
	var pressed: StyleBoxFlat = flat(face.darkened(0.12), Color.TRANSPARENT, KEY_RADIUS).duplicate()
	pressed.set_expand_margin_all(-2)
	var disabled = flat(Color(GLASS, 0.45), Color.TRANSPARENT, KEY_RADIUS)
	var focus = flat(Color.TRANSPARENT, Color(SUN, 0.8), KEY_RADIUS + 2)
	focus.set_border_width_all(3)
	focus.draw_center = false
	_keys[kind] = {"normal": normal, "hover": hover, "pressed": pressed, "hover_pressed": pressed, "disabled": disabled, "focus": focus}
	return _keys[kind]

static func text_on(kind: String) -> Color:
	return INK if kind == "primary" or kind == "toggle" else WHITE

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

static func theme() -> Theme:
	# Everything that is a Control picks this up from the window: every Button, Label, list,
	# slider and field in the game shares the look without asking for it.
	if _theme != null:
		return _theme
	var t = Theme.new()
	t.default_font = body_font()
	t.default_font_size = 16
	for state in key_styles("secondary").keys():
		t.set_stylebox(state, "Button", key_styles("secondary")[state])
	t.set_font("font", "Button", title_font())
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
	t.set_font("font", "OptionButton", strong_font())
	t.set_font_size("font_size", "OptionButton", 15)
	t.set_stylebox("panel", "PopupMenu", flat(PANEL, CARD_EDGE, 14))
	t.set_stylebox("hover", "PopupMenu", flat(CARD_HI, Color.TRANSPARENT, 10))
	t.set_color("font_color", "PopupMenu", WHITE)
	t.set_color("font_hover_color", "PopupMenu", SUN)
	t.set_font("font", "PopupMenu", strong_font())
	t.set_font_size("font_size", "PopupMenu", 16)
	var track = flat(FIELD, Color.TRANSPARENT, 8)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", flat(SUN, Color.TRANSPARENT, 8))
	t.set_stylebox("grabber_area_highlight", "HSlider", flat(SUN.lightened(0.1), Color.TRANSPARENT, 8))
	# Slim scroll bars: flat() carries 18 px of padding, which made them as wide as a thumb
	# and pushed over the controls beside them.
	for bar in ["VScrollBar", "HScrollBar"]:
		for part in [["scroll", Color(FIELD, 0.0)], ["grabber", Color(MUTED, 0.28)], ["grabber_highlight", MUTED], ["grabber_pressed", SUN]]:
			var slim = StyleBoxFlat.new()
			slim.bg_color = part[1]
			slim.set_corner_radius_all(4)
			slim.set_content_margin_all(3)
			t.set_stylebox(part[0], bar, slim)
	t.set_stylebox("panel", "TooltipPanel", flat(PANEL, CARD_EDGE, 10))
	t.set_color("font_color", "TooltipLabel", WHITE)
	t.set_color("font_color", "CheckButton", WHITE)
	t.set_color("font_hover_color", "CheckButton", WHITE)
	t.set_color("font_pressed_color", "CheckButton", WHITE)
	t.set_font("font", "CheckButton", strong_font())
	_theme = t
	return t
