extends Control
## The lobby around the previewed arena: your profile and wallet on top, the pilot big in the
## middle, and at the bottom the dock (the AI level, the mode you will play and one big PLAY
## key) over a bar of large shortcut keys (hangar, powers, arenas, PvP). On a wide screen the
## shortcuts stand in a rail down the left instead. The mode card opens a sheet with the four
## ways to play; PLAY then starts whichever is chosen.
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const UiMotion = preload("res://scripts/ui/ui_motion.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const Campaign = preload("res://scripts/progression/campaign.gd")
const Powers = preload("res://scripts/gameplay/powers.gd")

# The campaign is the story: the Taça Aurora, round by round. ARENAS keeps the arenas
# already won for free play, with their bosses.
const MODES = [
	# The story mode (the Taça Aurora) is out of the lobby until its new form is decided; its
	# code stays behind the "story" id.
	{"id": "ranked", "name": "RANQUEADA", "about": "1 contra 1 contra bots: sobe de Ferro a Soberano (online em breve)"},
	{"id": "castle_siege", "name": "CASTLE SIEGE 3v3", "about": "Shooter na 1ª pessoa: leva a Carga ao núcleo inimigo — três sobrecargas ganham"},
	{"id": "matamata", "name": "MATA-MATA", "about": "10 robôs, todos contra todos, vistos de cima: ganha quem tiver mais abates"},
	{"id": "quick", "name": "JOGO RÁPIDO", "about": "Uma partida contra a IA, já"},
	{"id": "bosses", "name": "MODO HISTÓRIA", "about": "A aventura do BIT na Taça"},
	{"id": "marathon", "name": "MARATONA", "about": "Rivais seguidos até perderes"},
	{"id": "campaign", "name": "ARENAS", "about": "As arenas que já venceste, em jogo livre"},
	{"id": "pvp", "name": "PvP", "about": "Dois jogadores na mesma rede, ou o Coliseu"},
	{"id": "test", "name": "ARENA DE TESTE", "about": "Mais comprida, mais tijolos, bumpers dourados"},
]
const RAIL_KEY = Vector2(88, 88)
# The shortcut bar under the dock on a phone: four keys the full width of the screen.
const NAV_HEIGHT = 96.0
# The picture behind each mode's card, as the training room shows its rooms: the two rooms' own
# pictures, then the arenas'. `focus` is the height of the picture the card shows (0 to 1).
const MODE_PICTURES = {
	"ranked": ["res://art/ui/treino/sala_arena.jpg", 0.42],
	"castle_siege": ["res://art/ui/treino/sala_siege.jpg", 0.62],
	"matamata": ["res://art/ui/treino/sala_matamata.jpg", 0.5],
	"quick": ["res://art/ui/treino/sala_arena.jpg", 0.42],
	"bosses": ["res://art/ui/maps/aurora_sombria.png", 0.35],
	"marathon": ["res://art/ui/maps/abismo_neon.png", 0.4],
	"campaign": ["res://art/ui/maps/terra.png", 0.55],
	"pvp": ["res://art/ui/maps/cidade.png", 0.45],
	"test": ["res://art/ui/maps/oceano.png", 0.5],
}
const CARD_RADIUS = 18.0
# The cards of the mode sheet: at least this tall, and on a tall phone they grow up to the
# second number, so the pictures read.
const SHEET_CARD = Vector2(82, 128)

var hud
var mode_id = "mapa"
# What the story says right now, filled in by main.sync_story().
var profile: Button
var gear: Button
var rail: VBoxContainer
var navbar: HBoxContainer
var rail_keys: Dictionary = {}
var mode_card: Button
var sheet: ColorRect
var sheet_panel: PanelContainer
var sheet_cards: Dictionary = {}
var chosen_rim: StyleBoxFlat        # the gold rim of the chosen mode (made once)
var mode_textures: Dictionary = {}  # the modes' pictures, by mode id

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	profile = Button.new()
	profile.focus_mode = Control.FOCUS_NONE
	profile.tooltip_text = "Hangar: muda de piloto"
	# Your plate, as the training room draws yours: the dark face and a rim in your team's cyan.
	profile.add_theme_stylebox_override("normal", UiKit.panel_style(Color(UiKit.PANEL, 0.92), Color(UiKit.CYAN, 0.38), 20))
	profile.add_theme_stylebox_override("hover", UiKit.panel_style(Color(UiKit.CARD, 0.95), Color(UiKit.CYAN, 0.6), 20))
	profile.add_theme_stylebox_override("pressed", UiKit.panel_style(UiKit.CARD_HI, UiKit.SUN, 20))
	profile.draw.connect(draw_profile)
	profile.pressed.connect(func(): hud.open_skins())
	add_child(profile)
	gear = Button.new()
	gear.focus_mode = Control.FOCUS_NONE
	gear.tooltip_text = "Opções"
	gear.draw.connect(draw_gear)
	gear.pressed.connect(func(): hud.open_video())
	add_child(gear)
	rail = VBoxContainer.new()
	rail.add_theme_constant_override("separation", 12)
	add_child(rail)
	navbar = HBoxContainer.new()
	navbar.add_theme_constant_override("separation", 10)
	add_child(navbar)
	for entry in [["hangar", "HANGAR"], ["powers", "PODERES"], ["story", "HISTÓRIA"], ["pvp", "PvP"]]:
		var key = Button.new()
		key.custom_minimum_size = RAIL_KEY
		key.focus_mode = Control.FOCUS_NONE
		key.text = entry[1]
		key.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		key.alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.add_theme_font_override("font", UiKit.strong_font())
		key.add_theme_font_size_override("font_size", 14)
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for state in ["normal", "hover", "pressed"]:
			var style: StyleBoxFlat = UiKit.key_styles("secondary")[state].duplicate()
			style.content_margin_top = 58 if state != "pressed" else 62
			style.content_margin_left = 4
			style.content_margin_right = 4
			key.add_theme_stylebox_override(state, style)
		var kind: String = entry[0]
		key.draw.connect(draw_rail_icon.bind(key, kind))
		rail.add_child(key)
		rail_keys[kind] = key
	rail_keys.hangar.pressed.connect(func(): hud.open_skins())
	rail_keys.powers.pressed.connect(func(): hud.open_powers())
	rail_keys.pvp.pressed.connect(func(): hud.open_pvp())
	# The story is one tap away: the twelve bosses, NORMAL and DIFÍCIL. The arenas stay
	# in the mode list.
	rail_keys.story.pressed.connect(func(): hud.bosses_requested.emit())
	build_sheet()

func build_mode_card() -> Button:
	# Lives in the dock (the HUD's menu panel); drawn here because it reads lobby state.
	mode_card = Button.new()
	mode_card.focus_mode = Control.FOCUS_NONE
	mode_card.custom_minimum_size = Vector2(0, 96)
	mode_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mode_card.tooltip_text = "Escolher o modo de jogo"
	for state in ["normal", "hover", "pressed"]:
		mode_card.add_theme_stylebox_override(state, UiKit.flat(UiKit.CARD if state != "hover" else UiKit.CARD_HI, UiKit.CARD_EDGE, 18, 5, UiKit.LIP))
	mode_card.draw.connect(draw_mode_card)
	mode_card.pressed.connect(open_sheet)
	return mode_card

func build_sheet() -> void:
	load_mode_pictures()
	sheet = ColorRect.new()
	sheet.color = Color(UiKit.NIGHT, 0.92)
	sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sheet.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed:
			close_sheet())
	# The training room's backdrop behind the list: a soft cyan glow and a coral one.
	sheet.draw.connect(func():
		UiKit.glow(sheet, Vector2(sheet.size.x * 0.22, sheet.size.y * 0.3), 360.0, UiKit.CYAN, 0.02)
		UiKit.glow(sheet, Vector2(sheet.size.x * 0.8, sheet.size.y * 0.72), 360.0, UiKit.CORAL, 0.02))
	add_child(sheet)
	sheet_panel = PanelContainer.new()
	sheet_panel.add_theme_stylebox_override("panel", UiKit.panel_style(Color(UiKit.PANEL, 0.97), Color(UiKit.SUN, 0.35), 22))
	sheet_panel.draw.connect(func():
		# The stripe on top of the plate, as on the training room's panels.
		sheet_panel.draw_rect(Rect2(Vector2(18, 0), Vector2(sheet_panel.size.x - 36, 5)), UiKit.SUN))
	sheet.add_child(sheet_panel)
	var list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	sheet_panel.add_child(list)
	list.add_child(hud.label("ESCOLHE O MODO", 36, UiKit.WHITE, true))
	list.add_child(hud.label("O modo fica no lobby: depois é só carregar em JOGAR.", 15, UiKit.MUTED))
	for entry in MODES:
		# The test arena belongs to the LAB build only.
		if entry.id == "test" and not (OS.has_feature("open_test") or OS.has_feature("editor")):
			continue
		var card = Button.new()
		card.custom_minimum_size = Vector2(0, SHEET_CARD.x)
		card.focus_mode = Control.FOCUS_NONE
		for state in ["normal", "hover", "pressed"]:
			card.add_theme_stylebox_override(state, UiKit.flat(UiKit.CARD if state == "normal" else UiKit.CARD_HI, UiKit.CARD_EDGE, 18, 5, UiKit.LIP))
		var id: String = entry.id
		card.draw.connect(draw_sheet_card.bind(card, entry))
		card.pressed.connect(func(): choose_mode(id))
		list.add_child(card)
		sheet_cards[id] = card
	var levels = hud.make_button("TODOS OS NÍVEIS", false)
	levels.pressed.connect(func():
		close_sheet()
		hud.open_levels())
	var back = hud.make_button("VOLTAR", false)
	back.pressed.connect(close_sheet)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for button in [levels, back]:
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(button)
	list.add_child(row)
	sheet.hide()

func open_sheet() -> void:
	hud.reset_touch()
	load_mode_pictures()
	arrange()
	sheet.show()
	UiMotion.enter(sheet_panel)
	UiMotion.cascade(sheet_cards.values(), 0.06)
	for card in sheet_cards.values():
		card.queue_redraw()

func close_sheet() -> void:
	sheet.hide()

func choose_mode(id: String) -> void:
	mode_id = id
	close_sheet()
	hud.refresh_menu_level()

func mode_entry() -> Dictionary:
	for entry in MODES:
		if entry.id == mode_id:
			return entry
	return MODES[0]

func arrange() -> void:
	# O emblema da RANQUEADA segue o teu escalão (muda depois das partidas).
	load_mode_pictures()
	var top: float = hud.safe_top + 14.0
	profile.position = Vector2(16, top)
	profile.size = Vector2(minf(380.0, size.x * 0.52), 76)
	gear.position = Vector2(size.x - 88, top)
	gear.size = Vector2(72, 72)
	# A phone keeps the shortcuts in a bar of big keys under the dock, so nothing stands in
	# front of the pilot; a wide screen keeps them in the rail down the left.
	var bar: Container = navbar if hud.vertical else rail
	for kind in ["hangar", "powers", "story", "pvp"]:
		var key: Button = rail_keys[kind]
		if key.get_parent() != bar:
			key.get_parent().remove_child(key)
			bar.add_child(key)
		key.custom_minimum_size = Vector2(0, NAV_HEIGHT) if hud.vertical else RAIL_KEY
	# Os atalhos saíram do menu inicial (JOGAR, HANGAR e OPÇÕES; o resto está no mapa) e a
	# roda das opções também (há o botão OPÇÕES na dock).
	navbar.visible = false
	rail.visible = false
	gear.visible = false
	navbar.position = Vector2(16, size.y - hud.safe_bottom - NAV_HEIGHT - 12)
	navbar.size = Vector2(size.x - 32, NAV_HEIGHT)
	rail.position = Vector2(16, top + 92.0)
	rail.size = Vector2(RAIL_KEY.x, 0)
	# The mode sheet: on a phone nearly the whole screen, its cards growing (up to SHEET_CARD.y)
	# into the height so their pictures read; on a wide screen a column at the thumb.
	var panel_width = minf(size.x - 32, 640)
	for card in sheet_cards.values():
		card.custom_minimum_size.y = SHEET_CARD.x
	sheet_panel.size = Vector2(panel_width, 0)
	if hud.vertical and not sheet_cards.is_empty():
		var least: float = sheet_panel.get_combined_minimum_size().y
		var room: float = size.y - hud.safe_top - hud.safe_bottom - 48.0
		var grow: float = clampf((room - least) / float(sheet_cards.size()), 0.0, SHEET_CARD.y - SHEET_CARD.x)
		for card in sheet_cards.values():
			card.custom_minimum_size.y = SHEET_CARD.x + floorf(grow)
	sheet_panel.size = sheet_panel.get_combined_minimum_size().max(Vector2(panel_width, 0))
	sheet_panel.position = hud.thumb_panel_position(sheet_panel.size)
	queue_redraw()

func refresh() -> void:
	# Counts and dots on the rail keys, the profile and the mode card.
	var skins = hud.skins_progress
	var shop = hud.power_shop
	var fresh = skins != null and not skins.unseen().is_empty()
	var buyable = shop != null and not shop.affordable().is_empty()
	rail_keys.hangar.text = "HANGAR"
	rail_keys.powers.text = "PODERES"
	rail_keys.story.text = "HISTÓRIA"
	rail_keys.hangar.set_meta("dot", fresh)
	rail_keys.powers.set_meta("dot", buyable)
	rail_keys.hangar.set_meta("count", "%d/%d" % [skins.unlocked_count() if skins != null else 0, Skins.CATALOG.size()])
	rail_keys.powers.set_meta("count", "%d/%d" % [shop.owned.size() if shop != null else 0, Powers.CATALOG.size()])
	for key in rail_keys.values():
		key.queue_redraw()
	profile.queue_redraw()
	if mode_card != null:
		mode_card.queue_redraw()
	queue_redraw()

# --- drawing ---------------------------------------------------------------------------------
func _draw() -> void:
	# The wallet: bricks earned in matches, which buy powers.
	var shop = hud.power_shop
	var bricks: int = shop.bricks if shop != null else 0
	var text = str(bricks)
	var f = UiKit.title_font()
	var width = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 62
	var chip = Rect2(gear.position.x - width - 12, gear.position.y + 12, width, 48)
	UiKit.plate(self, chip, Color(UiKit.PANEL, 0.9), UiKit.PANEL_EDGE, 4.0)
	brick_glyph(self, chip.position + Vector2(24, 24), 1.0)
	draw_string(f, chip.position + Vector2(44, 33), tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, UiKit.SUN)

func brick_glyph(c: CanvasItem, at: Vector2, k: float) -> void:
	UiKit.box(c, Rect2(at + Vector2(-11, -6) * k, Vector2(22, 14) * k), UiKit.SUN_LIP, Color.TRANSPARENT, true)
	UiKit.box(c, Rect2(at + Vector2(-11, -9) * k, Vector2(22, 13) * k), UiKit.SUN, Color.TRANSPARENT, true)
	UiKit.fill(c, Rect2(at + Vector2(-1, -9) * k, Vector2(2, 13) * k), UiKit.SUN_LIP)

func draw_profile() -> void:
	# The training room's pilot, small: the portrait rising out of its disc, a cyan rim round it.
	var skins = hud.skins_progress
	var skin: int = skins.selected if skins != null else 0
	var radius := 28.0
	var at = Vector2(42, profile.size.y * 0.5 + 6.0)
	profile.draw_circle(at, radius + 4.0, Color(UiKit.CYAN, 0.16))
	profile.draw_circle(at, radius, Color(0.045, 0.06, 0.11))
	var picture: Texture2D = hud.robot_portrait(skin, false)
	UiKit.disc_portrait(profile, picture, at, radius, Rect2(at - Vector2(radius, radius * 1.3), Vector2(radius, radius) * 2.0))
	profile.draw_arc(at, radius + 1.0, 0.0, TAU, 48, UiKit.CYAN, 2.5, true)
	var name = String(Skins.CATALOG[clampi(skin, 0, Skins.CATALOG.size() - 1)].name)
	profile.draw_string(UiKit.title_font(), Vector2(84, 33), tr(name), HORIZONTAL_ALIGNMENT_LEFT, profile.size.x - 98, 24, UiKit.WHITE)
	var state = hud.campaign_state
	var done: int = state.completed.size() if state != null else 0
	var total: int = Campaign.menu_levels().size()
	var title: String = skins.profile_title() if skins != null else ""
	var subtitle = tr("CAMPANHA %d/%d") % [mini(done, total), total]
	if title != "":
		subtitle = title if title == "PLATINA" else tr(preload("res://scripts/ui/relic_book.gd").band_name(title))
	profile.draw_string(UiKit.strong_font(), Vector2(84, 53), subtitle, HORIZONTAL_ALIGNMENT_LEFT, profile.size.x - 88, 11, UiKit.SUN)
	var bar = Rect2(84, 59, profile.size.x - 102, 7)
	UiKit.box(profile, bar, UiKit.FIELD, Color.TRANSPARENT, true)
	UiKit.box(profile, Rect2(bar.position, Vector2(bar.size.x * clampf(float(done) / maxi(total, 1), 0, 1), bar.size.y)), UiKit.SUN, Color.TRANSPARENT, true)

func draw_gear() -> void:
	# A cog: eight teeth round a ring, drawn from the kit's shapes.
	var c = gear.size * 0.5 + Vector2(0, -2 if not gear.button_pressed else 1)
	for i in range(8):
		var angle = i * TAU / 8.0
		gear.draw_set_transform(c, angle, Vector2.ONE * 1.15)
		UiKit.box(gear, Rect2(-4, -17, 8, 9), UiKit.WHITE, Color.TRANSPARENT, true)
	gear.draw_set_transform(Vector2.ZERO)
	UiKit.disc(gear, c, 14, UiKit.WHITE)
	UiKit.disc(gear, c, 6, UiKit.CARD)

func draw_rail_icon(key: Button, kind: String) -> void:
	var c = Vector2(key.size.x * 0.5, 30 + (3 if key.button_pressed else 0))
	var ink = UiKit.WHITE
	# The icons are drawn at rail size; the phone's bar keys are bigger, so are their icons.
	var grow = 1.35 if key.size.x > RAIL_KEY.x + 20 else 1.0
	if grow > 1.0:
		c.y += 4
		key.draw_set_transform(c * (1.0 - grow), 0.0, Vector2.ONE * grow)
	match kind:
		"hangar":
			# A TV head with two eyes.
			UiKit.box(key, Rect2(c + Vector2(-17, -13), Vector2(34, 26)), UiKit.CYAN, Color.TRANSPARENT, true)
			UiKit.box(key, Rect2(c + Vector2(-13, -9), Vector2(26, 18)), UiKit.INK, Color.TRANSPARENT, true)
			UiKit.disc(key, c + Vector2(-5, 0), 3, UiKit.CYAN)
			UiKit.disc(key, c + Vector2(5, 0), 3, UiKit.CYAN)
			UiKit.fill(key, Rect2(c + Vector2(-1, -19), Vector2(2, 6)), UiKit.CYAN)
			UiKit.disc(key, c + Vector2(0, -20), 3, UiKit.SUN)
		"powers":
			var bolt = PackedVector2Array([c + Vector2(4, -16), c + Vector2(-9, 2), c + Vector2(0, 2), c + Vector2(-4, 16), c + Vector2(10, -3), c + Vector2(1, -3), c + Vector2(6, -16)])
			key.draw_colored_polygon(bolt, UiKit.SUN)
		"story":
			# A cup on a plinth.
			UiKit.box(key, Rect2(c + Vector2(-12, -15), Vector2(24, 18)), UiKit.GOLD, Color.TRANSPARENT, true)
			UiKit.ring(key, c + Vector2(-13, -8), 6, UiKit.GOLD)
			UiKit.ring(key, c + Vector2(13, -8), 6, UiKit.GOLD)
			UiKit.fill(key, Rect2(c + Vector2(-2, 2), Vector2(4, 8)), UiKit.GOLD)
			UiKit.box(key, Rect2(c + Vector2(-10, 9), Vector2(20, 6)), UiKit.GOLD, Color.TRANSPARENT, true)
		"pvp":
			for side in [-1.0, 1.0]:
				key.draw_line(c + Vector2(-13 * side, -13), c + Vector2(13 * side, 13), UiKit.CORAL if side > 0 else UiKit.CYAN, 5.0, true)
			UiKit.disc(key, c, 4, ink)
	key.draw_set_transform(Vector2.ZERO)
	if key.has_meta("count"):
		var count: String = key.get_meta("count")
		var f = UiKit.strong_font()
		var width = f.get_string_size(count, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		key.draw_string(f, Vector2((key.size.x - width) * 0.5, key.size.y - 12), tr(count), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, UiKit.MUTED)
	if key.get_meta("dot", false):
		UiKit.disc(key, Vector2(key.size.x - 12, 12), 7, UiKit.DANGER)
		UiKit.ring(key, Vector2(key.size.x - 12, 12), 7, UiKit.WHITE)

func mode_glyph(c: CanvasItem, at: Vector2, id: String, color: Color) -> void:
	UiKit.disc(c, at, 24, UiKit.FIELD)
	UiKit.ring(c, at, 24, Color(color, 0.7))
	match id:
		"castle_siege":
			# Duas pequenas torres e um portão (estilo castelo/fortaleza)
			UiKit.box(c, Rect2(at + Vector2(-12, -9), Vector2(7, 18)), color, Color.TRANSPARENT, true)
			UiKit.box(c, Rect2(at + Vector2(5, -9), Vector2(7, 18)), color, Color.TRANSPARENT, true)
			UiKit.box(c, Rect2(at + Vector2(-5, 0), Vector2(10, 9)), color, Color.TRANSPARENT, true)
			UiKit.fill(c, Rect2(at + Vector2(-2, 3), Vector2(4, 6)), UiKit.FIELD)
		"matamata":
			# Uma explosão de raios à volta de um ponto: todos contra todos.
			for i in range(8):
				var d := Vector2.from_angle(TAU * float(i) / 8.0)
				c.draw_line(at + d * 7.0, at + d * (13.0 if i % 2 == 0 else 10.0), color, 3.0, true)
			UiKit.disc(c, at, 4, color)
		"campaign":
			UiKit.fill(c, Rect2(at + Vector2(-7, -12), Vector2(3, 24)), color)
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-4, -12), at + Vector2(11, -7), at + Vector2(-4, -1)]), color)
		"quick":
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(3, -13), at + Vector2(-8, 2), at + Vector2(0, 2), at + Vector2(-3, 13), at + Vector2(9, -3), at + Vector2(1, -3)]), color)
		"story", "bosses":
			UiKit.box(c, Rect2(at + Vector2(-8, -11), Vector2(16, 12)), color, Color.TRANSPARENT, true)
			UiKit.fill(c, Rect2(at + Vector2(-1.5, 1), Vector2(3, 6)), color)
			UiKit.box(c, Rect2(at + Vector2(-7, 7), Vector2(14, 4)), color, Color.TRANSPARENT, true)
		"ranked":
			# Um brasão com uma divisa: o escalão.
			c.draw_colored_polygon(PackedVector2Array([at + Vector2(-10, -11), at + Vector2(10, -11), at + Vector2(10, 2), at + Vector2(0, 12), at + Vector2(-10, 2)]), color)
			c.draw_polyline(PackedVector2Array([at + Vector2(-6, -1), at + Vector2(0, -6), at + Vector2(6, -1)]), UiKit.FIELD, 3.0, true)
		"marathon":
			# Three chevrons climbing: one rival after another.
			for step in range(3):
				var y = 9.0 - step * 8.0
				c.draw_polyline(PackedVector2Array([at + Vector2(-9, y + 4), at + Vector2(0, y - 3), at + Vector2(9, y + 4)]), color, 3.0, true)
		"test":
			UiKit.ring(c, at, 11, UiKit.SUN)
			UiKit.disc(c, at, 6, UiKit.SUN)
		"pvp":
			c.draw_line(at + Vector2(-9, -9), at + Vector2(9, 9), UiKit.CORAL, 4.0, true)
			c.draw_line(at + Vector2(9, -9), at + Vector2(-9, 9), UiKit.CYAN, 4.0, true)

## The pictures of the modes, loaded with the sheet: a texture loaded in the middle of a draw
## comes out blank on that draw.
func load_mode_pictures() -> void:
	for id in MODE_PICTURES:
		var path: String = String(MODE_PICTURES[id][0])
		if not mode_textures.has(id) and ResourceLoader.exists(path):
			mode_textures[id] = load(path)
	# O cartão da RANQUEADA mostra o emblema do teu escalão.
	if hud != null and hud.ranked != null:
		var emblem := "res://art/ui/ranked/emblem_%s.png" % String(hud.ranked.tier_info().id)
		if ResourceLoader.exists(emblem):
			mode_textures["ranked_emblem"] = load(emblem)

## The picture of a mode filling a card's face, and the shade from the left that the words sit on
## (the training room's rooms, with the cards' round corners).
func mode_picture(c: CanvasItem, face: Rect2, id: String, light: float) -> void:
	var tex: Texture2D = mode_textures.get(id)
	if tex != null:
		UiKit.cover_round(c, tex, face, CARD_RADIUS, float(MODE_PICTURES[id][1]), Color(light, light, minf(light * 1.05, 1.0)))
	UiKit.shade_round(c, face, CARD_RADIUS, Color(0.02, 0.03, 0.07, 0.93), 0.82)
	if id == "ranked" and mode_textures.has("ranked_emblem"):
		var side := minf(face.size.y * 0.92, face.size.x * 0.42)
		c.draw_texture_rect(mode_textures["ranked_emblem"], Rect2(Vector2(face.end.x - side - 6, face.get_center().y - side * 0.5), Vector2(side, side)), false)

func draw_mode_card() -> void:
	var entry = mode_entry()
	var sink = 3.0 if mode_card.button_pressed else 0.0
	var face = Rect2(Vector2(0, sink), Vector2(mode_card.size.x, mode_card.size.y - 5.0 - sink))
	mode_picture(mode_card, face, String(entry.id), 0.95 if mode_card.is_hovered() else 0.8)
	mode_glyph(mode_card, Vector2(42, 46 + sink), entry.id, UiKit.SUN)
	var f = UiKit.strong_font()
	mode_card.draw_string(f, Vector2(80, 28 + sink), tr("MODO  ▾"), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UiKit.SUN)
	var name: String = tr(String(entry.name))
	var about: String = tr(String(entry.about))
	var room = mode_card.size.x - 84
	if entry.id == "campaign" and hud.campaign_state != null:
		var level: Dictionary = Campaign.LEVELS[hud.menu_level]
		var rival = tr(String(level.name)).to_upper() if int(level.boss) >= 100 else String(Skins.CATALOG[int(level.boss)].name)
		about = (tr("Posto · ") if int(level.boss) >= 100 else tr("Boss · ")) + rival
		# The boss of the level waits at the right of the card.
		var station: bool = int(level.boss) >= 100
		var skins = hud.skins_progress
		var beaten: bool = skins != null and int(level.boss) < Skins.CATALOG.size() and skins.is_unlocked(level.boss)
		var boss_at = Vector2(mode_card.size.x - 42, 38 + sink)
		UiKit.disc(mode_card, boss_at, 30, UiKit.FIELD)
		var picture: Texture2D = hud.robot_portrait(int(level.boss), false)
		if picture != null:
			var tone = Color(UiKit.CORAL.darkened(0.55), 1.0) if station or not beaten else Color.WHITE
			mode_card.draw_texture_rect(picture, Rect2(boss_at - Vector2(36, 40), Vector2(72, 72)), false, tone)
		UiKit.ring(mode_card, boss_at, 30, UiKit.CORAL if not beaten else UiKit.SUN)
		mode_card.draw_string(f, boss_at + Vector2(-16, 40), tr("POSTO" if station else "BOSS"), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, UiKit.CORAL)
		room -= 80
	if entry.id == "marathon" and hud.marathon_record > 0:
		about = tr("Recorde: %d vitórias") % hud.marathon_record
	mode_card.draw_string(UiKit.title_font(), Vector2(80, 56 + sink), tr(name), HORIZONTAL_ALIGNMENT_LEFT, room, 24, UiKit.WHITE)
	mode_card.draw_string(UiKit.body_font(), Vector2(80, 78 + sink), tr(about), HORIZONTAL_ALIGNMENT_LEFT, room, 14, UiKit.MUTED)

func draw_sheet_card(card: Button, entry: Dictionary) -> void:
	# A room of the training room: the mode's picture, the shade, the name and the line under it;
	# the chosen one lit, with the gold rim and its tick.
	var chosen: bool = entry.id == mode_id
	var sink = 3.0 if card.button_pressed else 0.0
	var face = Rect2(Vector2(0, sink), Vector2(card.size.x, card.size.y - 5.0 - sink))
	mode_picture(card, face, String(entry.id), 1.0 if chosen else (0.78 if card.is_hovered() else 0.58))
	var mid: float = face.position.y + face.size.y * 0.5
	mode_glyph(card, Vector2(44, mid), entry.id, UiKit.SUN if chosen else UiKit.WHITE)
	# The line under the name may take two lines (the Castle Siege's does): the name goes up a
	# little to make room for the second.
	var width: float = card.size.x - 84.0 - 76.0
	var about: String = tr(entry.about)
	var lines: int = 2 if UiKit.strong_font().get_string_size(about, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x > width else 1
	var top: float = mid - (8.0 if lines == 2 else 1.0)
	card.draw_string(UiKit.title_font(), Vector2(84, top), tr(entry.name), HORIZONTAL_ALIGNMENT_LEFT, width, 24, UiKit.WHITE if chosen else Color(UiKit.WHITE, 0.85))
	card.draw_multiline_string(UiKit.strong_font(), Vector2(85, top + 23.0), about, HORIZONTAL_ALIGNMENT_LEFT, width, 13, 2, UiKit.MUTED if chosen else Color(UiKit.MUTED, 0.8))
	if chosen:
		if chosen_rim == null:
			chosen_rim = StyleBoxFlat.new()
			chosen_rim.draw_center = false
			chosen_rim.set_border_width_all(3)
			chosen_rim.border_color = UiKit.SUN
			chosen_rim.set_corner_radius_all(int(CARD_RADIUS))
			chosen_rim.corner_detail = 8
			chosen_rim.anti_aliasing = true
		chosen_rim.draw(card.get_canvas_item(), face)
		UiKit.check(card, Vector2(card.size.x - 46, face.position.y + 32), UiKit.SUN, 14.0)
		var f = UiKit.strong_font()
		var word: String = tr("ESCOLHIDO")
		var w: float = f.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		card.draw_string(f, Vector2(card.size.x - 46 - w * 0.5, face.position.y + 62), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, UiKit.SUN)
