extends Control
var cup_difficulty: OptionButton
var options_scroll: ScrollContainer
const Skins = preload("res://scripts/progression/skins.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const GameSettings = preload("res://scripts/settings/game_settings.gd")
const Campaign = preload("res://scripts/progression/campaign.gd")
const Rules = preload("res://scripts/gameplay/arena_rules.gd")
const STICK_RADIUS = 62.0
# The camera stick, a small one up by the rival's card: sideways turns the camera round the
# arena, up pulls it in, down pulls it back; a double tap puts it back where it started.
const CAMERA_RADIUS = 34.0
# Power buttons sit in the free band between the two thumb controls, above the FPS line.
# The two bought powers, and then the ultimate, which is the one you are waiting for all
# match and deserves to look like it.
const POWER_RADIUS = 48.0
const ULTIMATE_RADIUS = 62.0

func power_button_radius(index: int) -> float:
	return ULTIMATE_RADIUS if index == Rules.POWER_SLOTS - 1 else POWER_RADIUS
const POWER_GAP = 100.0
const POWER_RISE = 176.0
const Powers = preload("res://scripts/gameplay/powers.gd")
signal powers_opened
signal pvp_ai_requested
# Online PvP: "" quick match, Online.NEW_ROOM a room for a friend, or a room code.
signal online_requested(room: String)
signal squad_requested(watch: bool)
signal play_requested
signal host_requested
signal join_requested(address: String)
signal menu_requested
signal resume_requested
signal quit_requested
signal replay_requested
signal video_changed(fps: int, quality: int, sync: bool, counter: bool, shadows: bool)
signal battery_saver_changed(on: bool)
signal comic_style_changed(on: bool)
signal video_opened
signal audio_changed(enabled: bool, volume: float)
signal layout_changed
signal skin_selected(index: int)
# OFICINA: buy a look with bricks, or wear one ("paint" for the previewed skin, "shot").
signal cosmetic_bought(id: String)
signal cosmetic_equipped(kind: String, id: String, skin: int)
signal skin_previewed(index: int)
signal skin_preview_closed
var skin_strip: ScrollContainer
var skin_music_note: Label
signal difficulty_changed(level: int)
signal guide_changed(on: bool)
signal sensitivity_changed(level: int)
signal feedback_changed(camera: int, haptics: bool, automatic: bool, volume: float)
signal effects_changed(full: bool)
signal feel_tuning_requested
# JOGAR in the story mode: straight to the next round's versus card.
signal bosses_requested
signal marathon_requested
signal ranked_play_requested
signal ranked_sound(name: String)
signal tutorial_finished(kind: String, skipped: bool)
signal tutorials_reset
# The player's privacy choice: gameplay statistics and error reports, each on its own.
signal privacy_chosen(analytics: bool, errors: bool, source: String)
signal language_chosen(code: String)
signal notice_shown(kind: String)
signal story_boss_chosen(step: int, hard: bool)
signal story_skip_chosen(step, hard)
signal story_recap_requested(hard: bool)
var camera_choice: OptionButton
var effects_choice: OptionButton
var haptic_choice: CheckButton
var automatic_choice: CheckButton
var sfx_slider: HSlider
signal fire_layout_changed(control: int, radius_scale: float, x: float, y: float)
var fire_preview: Control
var fire_control_choice: OptionButton
var fire_size_slider: HSlider
var fire_x_slider: HSlider
var fire_y_slider: HSlider
var fire_control = 1
var fire_size = 1.0
var fire_x = 0.95
var fire_y = 0.99
var auto_fire = false
var fire_id = -1
# Taps on the fire key since the match last read them: every one is a shot.
var fire_taps = 0
var fire_tap: bool:
	set(value):
		if value:
			fire_taps += 1
		else:
			fire_taps = 0
	get:
		return fire_taps > 0
var fire_age = 1.0
var fire_center = Vector2.ZERO
var defense_notice = ""
var defense_notice_time = 0.0
signal level_selected(index: int)
signal next_level_requested
signal levels_requested
signal power_bought(id: String)
signal power_equipped(slot: int, id: String)
signal menu_level_changed(step: int)
# Dragging across the lobby's stage turns the pilot on its pedestal.
signal showroom_spun(amount: float)
# The map picker before quick play: a world tapped (preview behind), played or closed.
signal map_previewed(world: String)
signal map_chosen(world: String)
signal map_picker_closed
signal map_orbited(dx: float, dy: float)
signal map_zoomed(factor: float)
const Wings = preload("res://scripts/presentation/wings.gd")
const Shards = preload("res://scripts/presentation/shards.gd")
const MapGuard = preload("res://scripts/ui/map_guard.gd")
const MapKey = preload("res://scripts/ui/map_key.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
# Every menu comes in like the training room's: rising out of the dark (scripts/ui/ui_motion.gd).
const UiMotion = preload("res://scripts/ui/ui_motion.gd")
const Online = preload("res://scripts/network/online.gd")
const AnalyticsConfig = preload("res://systems/analytics/AnalyticsConfig.gd")
const Localization = preload("res://systems/localization/Localization.gd")
const Cosmetics = preload("res://scripts/progression/cosmetics.gd")
const INK = UiKit.INK
const BRASS = UiKit.GOLD
const CERAMIC = Color("e6e3f5")
const MUTED = UiKit.MUTED
const WHITE = UiKit.WHITE
const CYAN = UiKit.CYAN
const CORAL = UiKit.CORAL
# The one warm colour: the main action, chosen options and the good news.
const SUN = UiKit.SUN
const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
var menu: PanelContainer
var menu_status: Label
var lobby
var level_strip: HBoxContainer
var level_label: Control
var ip: LineEdit
var room_code: LineEdit
var privacy_overlay: ColorRect
var privacy_panel: PanelContainer
var analytics_choice: CheckButton
var errors_choice: CheckButton
var privacy_id_label: Label
var language_choice: OptionButton
var battery_choice: CheckButton
var comic_choice: CheckButton
# Set by main: this match is online, and the queue has waited long enough to offer the AI.
var online = false
var offer_ai = false
var back: Button
var host_ai_button: Button
var replay: Button
var match_data: Dictionary = {}
var team = 0
var mode = "menu"
# 3 contra 3: the six robots play each other and the player watches - no stick, no fire
# button, no powers; the camera gestures still work.
var spectating := false
var network_status = ""
var touches: Dictionary = {}
var move_id = -1
# The camera is steered on the map itself: one finger dragged across the arena turns it
# (sideways) and pulls it in or out (up and down), two fingers pinch the zoom, a double tap
# puts it back. main.gd reads what the fingers did since the last frame.
var camera_id = -1
var camera_home = Vector2.ZERO
var camera_vector = Vector2.ZERO
var camera_reset = false
var camera_moved = false
var camera_tap_ms = -1000
var camera_touches: Dictionary = {}
var camera_drag = Vector2.ZERO
var camera_zoom = 1.0
# Each one-finger gesture is locked to the axis it starts along - sideways turns, up and
# down zooms - so a turn that drifts a little never zooms (or leaves third person).
var camera_axis = ""
var camera_travel = Vector2.ZERO
var camera_press_ms = 0
var camera_press_at = Vector2.ZERO
const CAMERA_AXIS_LOCK = 14.0
const CAMERA_TAP_MS = 260
const CAMERA_TAP_MOVE = 18.0
var move_vector = Vector2.ZERO
var move_center = Vector2.ZERO
var power_centers: Array = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
# One-shot request, read once by the match loop; the flash is only the press animation.
var power_request = -1
var power_flash: Array = [0.0, 0.0, 0.0]
var difficulty_buttons: Array = []
var guide_choice: CheckButton
var sensitivity_choice: OptionButton
var viewer_audio: AudioStreamPlayer
var viewer_sound_pending = false
var font: Font
# Soft edges on every little circle and arc cost one draw call each. Kept on the roomier
# profiles, dropped on the light one, where the frame budget matters more than the edges.
var smooth = true
# The HUD redraws at most thirty times a second. Dragging the stick used to redraw it on
# every frame, and the HUD is over half the draw calls in a frame.
const REDRAW_INTERVAL = 1.0 / 30.0
var redraw_wait = 0.0
var redraw_asked = false
var font_bold: Font
# Chunky capitals for anything big: titles, keys, the score, the goal banner.
var font_title: Font
var video_overlay: ColorRect
var video_panel: PanelContainer
var video_button: Button
var fps_choice: OptionButton
var quality_choice: OptionButton
var sync_choice: CheckButton
var counter_choice: CheckButton
var shadow_choice: CheckButton
var video_note: Label
var fps_label: Label
var style_cache: Dictionary = {}
var music_choice: CheckButton
var music_volume: HSlider
# Layout results shared by _draw, touch input and the camera framing in main.gd.
var vertical = false
var arena_rect = Rect2()
var arena_aspect = 16.06 / 13.68
var safe_top = 0.0
var safe_bottom = 0.0
var touch_top = 0.0
var move_home = Vector2.ZERO
var score_rect = Rect2()
var card_rects: Array = [Rect2(), Rect2()]
var message_center = Vector2.ZERO
var pause_overlay: ColorRect
var campaign_state = null
# Level being played ({} outside the campaign) and how it ended: "", "won" or "lost".
var level_info: Dictionary = {}
# The best MARATONA run, shown on the lobby card.
var marathon_record = 0
# O RANQUEADO: o progresso (scripts/progression/ranked.gd, posto pelo main) e o ecrã dele, feito
# quando se abre pela primeira vez.
var ranked = null
var ranked_screen = null
var level_result = ""
var level_opened = false
# Name of the skin this win unlocked, for the result card.
var level_skin = ""
var campaign_button: Button
var quick_button: Button
var hangar_key: Button
var options_key: Button
var next_button: Button
var levels_button: Button
var pvp_overlay: ColorRect
var pvp_panel: PanelContainer
var levels_overlay: ColorRect
var levels_panel: PanelContainer
var levels_grid: GridContainer
var levels_scroll: ScrollContainer
var levels_progress: Label
var level_cards: Array = []
# Menu carousel: the level previewed behind the menu, and where a swipe started.
var menu_level = 0
var swipe_start = Vector2.INF
const SWIPE_DISTANCE = 70.0
var skins_overlay: ColorRect
var skins_panel: PanelContainer
var skins_button: Button
var powers_button: Button
var news_text = ""
const MENU_HINT = "Toca no joystick para disparar · arrasta para mover · PC: A/D"
var powers_overlay: ColorRect
var powers_panel: PanelContainer
var powers_wallet: Label
var powers_detail: Label
var power_cards: Array = []
var power_slot_buttons: Array = []
var power_buy: Button
var power_actions: GridContainer
# The shop is a page of cards (the backpack on top, the kinds, the grid); a card opens the
# power's sheet from the bottom: the coin, the lesson and COMPRAR / SLOT 1 / SLOT 2.
var power_sheet: PanelContainer
var power_sheet_shade: ColorRect
var power_backpack: Control
var power_tabs: Array = []
var power_filter := 0
const POWER_KINDS = ["", "ataque", "defesa"]
var power_shop = null
var shop_index = 0
var power_demo: Control
var skin_ultimate_name: Label
var skin_ultimate_about: Label
var skin_ultimate_demo: Control
var viewer_column: VBoxContainer
var viewer_zoom = 1.0
var skins_scroll: ScrollContainer
# Seconds into the looping demonstration of the previewed power.
var demo_clock = 0.0
var skins_total: Label
var skins_body: BoxContainer
var skin_name: Label
var skin_weapon: Label
var skin_bricks: Label
var skin_about: Label
var skin_state: Label
var skin_progress: ProgressBar
var skin_swatches: Control
var skin_thumbs: Array = []
# The hangar opens on its collection: every pilot in a card, two to a row on a phone, the robot
# whole and in high resolution (art/ui/cards/robots, tools/render_robot_cards.gd). A card opens
# that pilot's page (skins_panel: the turntable, EQUIPAR and the workshop).
var hangar_grid: Control
var hangar_column: VBoxContainer
var hangar_scroll: ScrollContainer
var hangar_box: GridContainer
var hangar_cards: Array = []
var hangar_tabs: Array = []
var hangar_count: Label
var hangar_empty: Label
var hangar_filter := 0
var robot_art: Dictionary = {}
var robot_dark_art: Dictionary = {}   # the locked twins: the silhouette with its neon lit
var robot_card_rim: StyleBoxFlat
var skin_action: Button
var skins_progress = null
var preview_index = 0
# 3D turntable: its own world, built with the arena's pilot factory.
var arena_view: Node3D
var viewer: SubViewportContainer
var viewer_backdrop: ColorRect
var viewer_stage: Node3D
var viewer_turntable: Node3D
var viewer_pilot: Node3D
var viewer_skin = -1
var viewer_locked = false
# OFICINA state: the looks owned (set by main), the item being looked at, the open mode.
var cosmetics_state = null
var workshop_mode = false
var workshop_pick = {"kind": "paint", "id": ""}
var workshop_scroll: ScrollContainer
var workshop_title: Label
var workshop_wallet: Label
var workshop_paints: HFlowContainer
var workshop_shots: HFlowContainer
var workshop_bricks: HFlowContainer
var viewer_brick_style = ""
# The brick showcase: while the workshop browses wall bricks, the pedestal shows one big brick
# turning on its own instead of the pilot.
var viewer_brick_mode = false
var viewer_showcase: Node3D
const SHOWCASE_SCALE = 2.8
var workshop_action: Button
var workshop_note: Label
var workshop_button: Button
var viewer_paint: Dictionary = {}
var viewer_camera: Camera3D
var viewer_viewport: SubViewport
var viewer_shadow: MeshInstance3D
# The pedestal's base and top: light in the studio, dark again for a locked pilot (tint_backdrop).
var viewer_pedestal: Array = []
# The pilot faces the camera (it looks down -Z, the camera sits on +Z), turned a little so
# its shape reads; a drag turns it, and it comes back to face you when let go.
const VIEWER_FRONT = PI - 0.45
const VIEWER_SETTLE = 2.0
var viewer_yaw = VIEWER_FRONT
# Tilt of the hangar camera (drag up and down) and the fingers on the viewer, for the pinch.
var viewer_pitch = 0.0
var viewer_touches: Dictionary = {}
var viewer_pinch = 0.0
var viewer_idle = 9.0
var viewer_clock = 0.0
var viewer_fire_timer = 0.6
# The transforming arm on the turntable (BIT: cannon to hand and back; GANCHO: cannon to anchor
# and back): every VIEWER_RIG_CYCLE seconds it shows its mechanism, piece by piece, turning the
# turntable a little so the arm shows best: BIT's hand and gears from the side, GANCHO's anchor
# from the front (side on, it points at the camera).
const VIEWER_RIG_CYCLE = 8.0
const VIEWER_RIG_SPAN = 1.6       # de canhão a mão (e outro tanto para voltar)
const VIEWER_RIG_TURN = {"deploy": -0.4, "anchor": 0.55}
var viewer_rig_t = 0.0
var viewer_rig_k = 0.0
var viewer_rig_turn = 0.0
var viewer_shots: Array = []
var viewer_sparks: Array = []
var viewer_bricks: Array = []
# Skin worn by each team; main.gd shares the arena's own array.
var team_skins: Array = [0, 0]
var team_tints: Array = [false, false]
var team_hues: Array = ["", ""]
var wall_health = [-1, -1]
var wall_display = [-1.0, -1.0]
var wall_trail = [-1.0, -1.0]
var wall_delta = [0, 0]
var wall_delta_time = [0.0, 0.0]
var unlock_notice: Control
var pause_panel: PanelContainer
var map_overlay: Control
var map_panel: PanelContainer
var map_title: Label
var map_tiles: Dictionary = {}
var chosen_world = "aurora"
var map_touches: Dictionary = {}
var map_pinch = 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiKit.theme()
	build_icon_sheet()
	font = UiKit.body_font()
	font_bold = UiKit.strong_font()
	font_title = UiKit.title_font()
	build_menu()
	back = make_button("MENU", false)
	add_child(back)
	back.pressed.connect(func(): menu_requested.emit())
	replay = make_button("JOGAR NOVAMENTE", true)
	add_child(replay)
	replay.pressed.connect(func(): replay_requested.emit())
	replay.hide()
	next_button = make_button("PRÓXIMO NÍVEL  →", true)
	add_child(next_button)
	next_button.pressed.connect(func(): next_level_requested.emit())
	next_button.hide()
	levels_button = make_button("NÍVEIS", false)
	add_child(levels_button)
	levels_button.pressed.connect(func(): levels_requested.emit())
	levels_button.hide()
	host_ai_button = make_button("JOGAR COM IA AGORA", true)
	add_child(host_ai_button)
	host_ai_button.pressed.connect(func(): pvp_ai_requested.emit())
	host_ai_button.hide()
	build_video_menu()
	build_pause_menu()
	build_skins_menu()
	build_pvp_menu()
	build_levels_menu()
	build_powers_menu()
	build_map_picker()
	build_privacy_prompt()
	resized.connect(layout)
	layout()

func style(color: Color, border: Color = Color.TRANSPARENT, radius: int = 16) -> StyleBoxFlat:
	return UiKit.flat(color, border, radius)

## A menu on the training room's plate: the dark face, a rim in `accent` and the stripe of that
## colour on top (the hangar and the options in your cyan, the shops and arenas in gold, the
## rivals in coral).
func sheet_style(panel: PanelContainer, accent: Color = SUN) -> void:
	panel.add_theme_stylebox_override("panel", UiKit.panel_style(Color(UiKit.PANEL, 0.97), Color(accent, 0.38), 22))
	panel.draw.connect(func():
		panel.draw_rect(Rect2(Vector2(18, 0), Vector2(panel.size.x - 36, 5)), accent))

## The training room's backdrop behind a menu: the night with two soft glows, cyan and coral.
func sheet_backdrop(overlay: ColorRect) -> void:
	overlay.draw.connect(func():
		UiKit.glow(overlay, Vector2(overlay.size.x * 0.22, overlay.size.y * 0.3), 360.0, CYAN, 0.02)
		UiKit.glow(overlay, Vector2(overlay.size.x * 0.8, overlay.size.y * 0.72), 360.0, CORAL, 0.02))

func build_pause_menu() -> void:
	pause_overlay = ColorRect.new()
	pause_overlay.color = Color(UiKit.NIGHT, 0.88)
	pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(pause_overlay)
	pause_panel = PanelContainer.new()
	sheet_backdrop(pause_overlay)
	sheet_style(pause_panel, SUN)
	pause_overlay.add_child(pause_panel)
	var list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 18)
	pause_panel.add_child(list)
	list.add_child(label("JOGO EM PAUSA", 32, WHITE, true))
	var resume = make_button("VOLTAR AO JOGO", true)
	resume.custom_minimum_size.y = 84
	resume.add_theme_font_size_override("font_size", 28)
	list.add_child(resume)
	resume.pressed.connect(func(): resume_requested.emit())
	# The options are one tap away from the pause (the same screen as the lobby's).
	var settings = make_button("OPÇÕES", false)
	list.add_child(settings)
	settings.pressed.connect(open_video)
	var leave = make_button("TERMINAR E IR AO MENU", false)
	list.add_child(leave)
	leave.pressed.connect(func(): quit_requested.emit())
	# The big pause sign in the middle of the dimmed match; the keys wait under the thumb.
	pause_overlay.draw.connect(func():
		var c := Vector2(pause_overlay.size.x * 0.5, pause_overlay.size.y * 0.36)
		UiKit.glow(pause_overlay, c, 220.0, SUN, 0.03)
		pause_overlay.draw_circle(c, 74.0, Color(UiKit.PANEL, 0.95))
		pause_overlay.draw_arc(c, 74.0, 0.0, TAU, 64, SUN, 4.0, true)
		for side in [-1.0, 1.0]:
			UiKit.flat(SUN, Color.TRANSPARENT, 6).draw(pause_overlay.get_canvas_item(), Rect2(c + Vector2(side * 18.0 - 9.0, -30.0), Vector2(18, 60))))
	pause_overlay.hide()

func build_skins_menu() -> void:
	skins_overlay = ColorRect.new()
	# Opaque: while the hangar is open the arena behind it is not drawn at all (see _process).
	skins_overlay.color = Color(UiKit.NIGHT, 1.0)
	skins_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(skins_overlay)
	skins_panel = PanelContainer.new()
	sheet_backdrop(skins_overlay)
	sheet_style(skins_panel, CYAN)
	skins_overlay.add_child(skins_panel)
	var list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	skins_panel.add_child(list)
	var header = HBoxContainer.new()
	list.add_child(header)
	var titles = VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(titles)
	titles.add_child(label("HANGAR · PILOTOS", 32, WHITE, true))
	titles.add_child(label("Arrasta para girar · dois dedos para zoom.", 17, MUTED))
	skins_total = label("", 16, CYAN, true)
	titles.add_child(skins_total)
	skins_body = BoxContainer.new()
	skins_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	skins_body.add_theme_constant_override("separation", 16)
	list.add_child(skins_body)
	build_skin_viewer()
	viewer_column = VBoxContainer.new()
	viewer_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	viewer_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	skins_body.add_child(viewer_column)
	viewer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# The viewer stands in front of a quiet backdrop of its own (shaders/hangar_backdrop).
	var stage_holder = MarginContainer.new()
	stage_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	viewer_column.add_child(stage_holder)
	viewer_backdrop = ColorRect.new()
	viewer_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var backdrop_mat = ShaderMaterial.new()
	backdrop_mat.shader = preload("res://shaders/hangar_backdrop.gdshader")
	viewer_backdrop.material = backdrop_mat
	viewer_backdrop.resized.connect(func(): backdrop_mat.set_shader_parameter("aspect", viewer_backdrop.size.x / maxf(viewer_backdrop.size.y, 1.0)))
	stage_holder.add_child(viewer_backdrop)
	stage_holder.add_child(viewer)
	var zoom_controls = HBoxContainer.new()
	zoom_controls.add_theme_constant_override("separation", 8)
	viewer_column.add_child(zoom_controls)
	for item in [["−", 0.16], ["ENQUADRAR", 0.0], ["+", -0.16]]:
		var zoom_button = make_button(item[0], false)
		zoom_button.custom_minimum_size.y = 44
		zoom_button.add_theme_font_size_override("font_size", 16)
		zoom_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		zoom_button.pressed.connect(func(): zoom_viewer(item[1]))
		zoom_controls.add_child(zoom_button)
	build_moves()
	# Name, weapon, palette, ultimate and the thumbnail grid: more than a phone screen
	# holds, so the column scrolls inside the panel.
	skins_scroll = ScrollContainer.new()
	skins_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	skins_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	skins_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skins_scroll.custom_minimum_size.y = 420
	skins_body.add_child(skins_scroll)
	var details = VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 6)
	skins_scroll.add_child(details)
	build_workshop()
	skin_name = label("", 32, WHITE, true)
	details.add_child(skin_name)
	skin_weapon = label("", 16, UiKit.SUN_INK, true)
	details.add_child(skin_weapon)
	skin_bricks = label("", 16, CYAN, true)
	details.add_child(skin_bricks)
	skin_about = label("", 17, MUTED)
	skin_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skin_about.custom_minimum_size.x = 320
	details.add_child(skin_about)
	skin_swatches = Control.new()
	skin_swatches.custom_minimum_size = Vector2(320, 50)
	skin_swatches.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skin_swatches.draw.connect(draw_swatches)
	details.add_child(skin_swatches)
	skin_progress = ProgressBar.new()
	skin_progress.show_percentage = false
	skin_progress.custom_minimum_size.y = 8
	for part in [["background", UiKit.FIELD], ["fill", SUN]]:
		var bar = StyleBoxFlat.new()
		bar.bg_color = part[1]
		bar.set_corner_radius_all(4)
		skin_progress.add_theme_stylebox_override(part[0], bar)
	details.add_child(skin_progress)
	skin_state = label("", 12, MUTED, true)
	details.add_child(skin_state)
	var thumbs = GridContainer.new()
	thumbs.columns = Skins.CATALOG.size()
	thumbs.add_theme_constant_override("h_separation", 10)
	thumbs.add_theme_constant_override("v_separation", 10)
	skin_strip = ScrollContainer.new()
	skin_strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	skin_strip.custom_minimum_size.y = 150
	list.add_child(skin_strip)
	list.move_child(skin_strip, 1)
	skin_strip.add_child(thumbs)
	for index in range(Skins.CATALOG.size()):
		var thumb = Button.new()
		thumb.custom_minimum_size = Vector2(126, 134)
		thumb.focus_mode = Control.FOCUS_NONE
		thumb.add_theme_stylebox_override("hover", style(UiKit.CARD_HI, UiKit.PANEL_EDGE, 16))
		thumb.add_theme_stylebox_override("pressed", style(UiKit.CARD_HI, SUN, 16))
		thumbs.add_child(thumb)
		var face = Control.new()
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.draw.connect(func(): draw_thumb(face, index))
		thumb.add_child(face)
		thumb.pressed.connect(func(): preview_skin(index))
		skin_thumbs.append(thumb)
	# The ultimate this skin brings, outside the scrolling column: it is the reason a player
	# opens this page, and it used to be the one thing you had to scroll to reach.
	skin_ultimate_name = label("", 19, BRASS, true)
	details.add_child(skin_ultimate_name)
	skin_ultimate_about = label("", 16, MUTED)
	skin_ultimate_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(skin_ultimate_about)
	skin_ultimate_demo = Control.new()
	skin_ultimate_demo.clip_contents = true
	skin_ultimate_demo.custom_minimum_size = Vector2(320, 160)
	skin_ultimate_demo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skin_ultimate_demo.draw.connect(func(): draw_demo(skin_ultimate_demo, Powers.base_id(String(Skins.CATALOG[preview_index].ultimate))))
	details.add_child(skin_ultimate_demo)
	skin_music_note = label("PRÉ-ESCUTA · tema próprio do piloto", 15, BRASS)
	list.add_child(skin_music_note)
	var actions = HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	list.add_child(actions)
	skin_action = make_button("", true)
	skin_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	skin_action.add_theme_stylebox_override("disabled", style(UiKit.FIELD, UiKit.CARD_EDGE))
	skin_action.add_theme_color_override("font_disabled_color", MUTED)
	skin_action.pressed.connect(func(): skin_selected.emit(preview_index))
	actions.add_child(skin_action)
	# In the workshop the big button buys or wears the look being shown instead.
	workshop_action = make_button("", true)
	workshop_action.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	workshop_action.add_theme_stylebox_override("disabled", style(UiKit.FIELD, UiKit.CARD_EDGE))
	workshop_action.add_theme_color_override("font_disabled_color", MUTED)
	workshop_action.pressed.connect(workshop_act)
	workshop_action.hide()
	actions.add_child(workshop_action)
	# OFICINA: paints for this pilot and the colour of every shot, bought with bricks.
	workshop_button = make_button("OFICINA", false)
	workshop_button.custom_minimum_size.x = 140
	workshop_button.pressed.connect(func(): set_workshop(not workshop_mode))
	actions.add_child(workshop_button)
	var done = make_button("VOLTAR", false)
	done.custom_minimum_size.x = 120
	done.pressed.connect(func():
		# The workshop goes back to the pilot, the pilot to the collection.
		if not hangar_back():
			close_skins())
	actions.add_child(done)
	build_hangar_grid()
	skins_overlay.hide()

func build_skin_viewer() -> void:
	viewer = SubViewportContainer.new()
	viewer.stretch = true
	viewer.mouse_filter = Control.MOUSE_FILTER_STOP
	viewer.gui_input.connect(viewer_input)
	viewer.resized.connect(func(): frame_viewer(measure_viewer_pilot()))      # the width the wings need is only known here
	# O fundo é transparente, e a cor chega já multiplicada pela transparência: misturada outra vez, o
	# vidro (o capacete da ÓRBITA nova) escurecia.
	var blend := CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	viewer.material = blend
	var viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.msaa_3d = preload("res://scripts/settings/video_settings.gd").antialiasing(1)
	viewer_viewport = viewport
	viewer.add_child(viewport)
	viewer_stage = Node3D.new()
	viewport.add_child(viewer_stage)
	var environment = WorldEnvironment.new()
	environment.environment = Environment.new()
	environment.environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.environment.ambient_light_color = Color("b0c6c5")
	preload("res://scripts/presentation/arena_finish.gd").environment(environment.environment, 2)
	# In the light studio the pilots came out washed out, their whites burning: the hangar takes a
	# little less exposure and a little more colour than the arenas.
	environment.environment.tonemap_exposure = HANGAR_EXPOSURE
	environment.environment.adjustment_saturation = HANGAR_SATURATION
	viewer_stage.add_child(environment)
	# The studio of the Blender renders (tools/blender/design_sheet.py, studio()): three big white
	# lights as strong as they are there - the key from the front, a fill from the other side and a
	# rim from behind - so the pilots look here as they do in the mockups.
	for rig in STUDIO_RIG:
		var light = DirectionalLight3D.new()
		light.transform = Transform3D(Basis(), rig[0]).looking_at(Vector3(0, 1, 0), Vector3.UP)
		light.light_color = Color.WHITE
		light.light_energy = rig[1]
		light.set_meta("energy", rig[1])
		viewer_stage.add_child(light)
		viewer_lights.append(light)
	viewer_environment = environment.environment
	viewer_environment.set_meta("ambient", viewer_environment.ambient_light_energy)
	viewer_camera = Camera3D.new()
	viewer_camera.fov = 30
	viewer_camera.current = true
	viewer_stage.add_child(viewer_camera)
	frame_viewer(1.7)
	viewer_turntable = Node3D.new()
	viewer_stage.add_child(viewer_turntable)
	viewer_audio = AudioStreamPlayer.new()
	viewer_audio.bus = preload("res://scripts/audio/combat_audio.gd").prepare_bus()
	viewer_audio.volume_db = -18
	add_child(viewer_audio)

var viewer_lights: Array = []
var viewer_environment: Environment
## The Blender studio's area lights (design_sheet.studio: 900, 420 and 700 W, aimed at the chest),
## as directional lights of the same strength (P / (π² r²): what each one gives a white surface
## facing it), turned by -145.5° so the render's 3/4 camera lands on the hangar camera. Measured
## against the renders, the pilots come out as bright as there (SALVO, BIT, SALVO BLINDADO).
const STUDIO_RIG = [[Vector3(5.433, 5.5, 1.726), 1.73], [Vector3(-2.575, 3.0, 4.197), 1.51], [Vector3(-3.244, 3.5, -3.837), 2.25]]
## The light grey behind the pilots in the Blender renders (the design sheets' background, about
## 159/163/167 on screen), a hair darker at the top and lighter on the floor, like a photo studio's
## curved backdrop: the pilot stands out against it as in the mockups.
const STUDIO_BACKDROP_TOP = Color8(150, 154, 159)
const STUDIO_BACKDROP_BOTTOM = Color8(170, 174, 178)
## The pedestal in that studio: a pale grey base and a light grey top, not white, so it does not
## glare (the gold rings and studs, the soft shadow and the exhibition bricks stay as they are).
const PEDESTAL_BASE = Color("c4c9cf")
const PEDESTAL_TOP = Color("cfd4d9")
## The hangar's light: a little less exposure than the arenas (1.1) so the whites keep their shading,
## and a little more colour, so the pilots do not look washed out against the light grey.
const HANGAR_EXPOSURE = 0.85
const HANGAR_SATURATION = 1.2

# ---- os movimentos, no hangar ----
const Motion = preload("res://scripts/presentation/robot_motion.gd")
## Os movimentos que se podem ver: [chave, nome no botão]. Dos gestos em diante são os de robot_clips.gd.
const MOVES := [["andar", "ANDAR"], ["correr", "CORRER"], ["lado", "DE LADO"], ["agachar", "AGACHAR"], ["saltar", "SALTO"],
	["deslizar", "DESLIZAR"], ["rebolar", "CAMBALHOTA"], ["escalar", "ESCALAR"], ["disparar", "DISPARAR"], ["mirar", "MIRAR"],
	["acenar", "ACENAR"], ["festejar", "FESTEJAR"], ["provocar", "PROVOCAR"], ["danca_robo", "DANÇA DO ROBÔ"], ["danca_passo", "DANÇA"],
	["danca_gira", "PIRUETA"], ["sentar", "SENTAR"]]
const HANDS_FREE := ["andar", "correr", "saltar", "deslizar", "rebolar", "escalar"]      # com a mão, para se verem os braços a bombear
var viewer_moves: ScrollContainer
var viewer_move_keys: Dictionary = {}
var viewer_move := ""
var viewer_move_t := 0.0
var viewer_hop := 0.0            # a que altura vai o salto
var viewer_hop_t := -1.0         # e há quanto tempo saltou (-1 = no chão)

func build_moves() -> void:
	# Uma fila de botões que se arrasta com o dedo: tocar num mostra esse movimento, tocar outra vez pára.
	viewer_moves = ScrollContainer.new()
	viewer_moves.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	viewer_moves.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	viewer_moves.custom_minimum_size.y = 48
	viewer_column.add_child(viewer_moves)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	viewer_moves.add_child(row)
	for item in MOVES:
		var key = make_button(item[1], false)
		key.custom_minimum_size.y = 44
		key.add_theme_font_size_override("font_size", 15)
		key.mouse_filter = Control.MOUSE_FILTER_PASS      # arrastar por cima de um botão também arrasta a fila
		key.pressed.connect(func(): show_move("" if viewer_move == item[0] else String(item[0])))
		row.add_child(key)
		viewer_move_keys[item[0]] = key

## Mostra um movimento no pedestal ("" = parado, com as manias dele).
func show_move(move: String) -> void:
	viewer_move = move
	viewer_move_t = 0.0
	viewer_hop = 0.0
	viewer_hop_t = -1.0
	for key in viewer_move_keys:
		paint_button(viewer_move_keys[key], key == move)
		(viewer_move_keys[key] as Button).add_theme_font_size_override("font_size", 15)
	for brick in viewer_bricks:      # com o robô a correr, os tijolos da exposição saem do caminho
		brick.visible = move == ""
	var mover = Motion.of(viewer_pilot.get_node("Body")) if is_instance_valid(viewer_pilot) else null
	if mover == null:
		return
	mover.mantle_t = -1.0
	mover.roll_t = -1.0
	mover.ads = 0.0
	mover.play(move if Motion.Clips.EMOTES.has(move) else "", true)

## Um robô novo no pedestal: o movimento escolhido, em cima de uma passadeira que não se vê.
func drive_viewer(mover, body: Node3D, dt: float) -> void:
	viewer_move_t += dt
	var t: float = viewer_move_t
	var flow := Vector3.ZERO
	var crouch := 0.0
	var slide := false
	var pitch := 0.0
	mover.roll_t = -1.0
	mover.mantle_t = -1.0
	mover.ads = move_toward(mover.ads, 1.0 if viewer_move == "mirar" else 0.0, dt * 4.0)
	match viewer_move:
		"andar": flow.z = -mover.speed_at(0.50)
		"correr": flow.z = -mover.speed_at(lerpf(1.35, 2.6, smoothstep(1.6, 2.6, fposmod(t, 5.2)) - smoothstep(4.4, 5.2, fposmod(t, 5.2))))
		"lado": flow.x = mover.speed_at(1.30) * (1.0 if fposmod(t, 4.4) < 2.2 else -1.0)
		"agachar":
			crouch = 1.0
			if fposmod(t, 4.4) > 1.5:
				flow.z = -mover.speed_at(0.62)
		"saltar":
			flow.z = -mover.speed_at(1.10)
			if viewer_hop_t < 0.0 and fposmod(t, 1.6) < dt and t > 0.3:
				viewer_hop_t = 0.0
		"deslizar":
			flow.z = -mover.speed_at(2.4)
			slide = fposmod(t, 2.7) > 1.55
		"rebolar":
			flow.z = -mover.speed_at(1.5)
			var roll: float = (fposmod(t, 2.2) - 1.2) / 0.72
			mover.roll_t = roll if roll > 0.0 and roll < 1.0 else -1.0
		"escalar":
			var climb: float = (fposmod(t, 2.4) - 0.9) / 1.0
			mover.mantle_t = climb if climb > 0.0 and climb < 1.0 else -1.0
		"mirar": pitch = 0.22 * sin(t * 1.3)
	if viewer_hop_t >= 0.0:
		viewer_hop_t += dt
		viewer_hop = 5.2 * viewer_hop_t - 9.0 * viewer_hop_t * viewer_hop_t
		flow.y = 5.2 - 18.0 * viewer_hop_t
		if viewer_hop <= 0.0:
			viewer_hop = 0.0
			viewer_hop_t = -1.0
			flow.y = 0.0
			mover.land(0.75)
	if viewer_move != "" and not mover.playing() and Motion.Clips.EMOTES.has(viewer_move):
		mover.play(viewer_move, true)
	if viewer_move != "":            # a mão ou a arma, conforme o movimento
		var open: bool = HANDS_FREE.has(viewer_move) or mover.wants_hand()
		body.set_meta("deploy", move_toward(float(body.get_meta("deploy", 1.0)), 0.0 if open else 1.0, dt * 1.6))
	elif mover.wants_hand():         # uma mania que pede a mão
		body.set_meta("deploy", move_toward(float(body.get_meta("deploy", 1.0)), 0.0, dt * 1.6))
	mover.update(dt, flow, viewer_hop_t < 0.0, crouch, slide, pitch)
	body.position.y += viewer_hop

func frame_viewer(tall: float) -> void:
	# Pull the camera back until the whole pilot fits, however tall this one is. A crown, a
	# lantern mast or a tricorne used to walk straight out of the top of the frame.
	if not is_instance_valid(viewer_camera):
		return
	var middle: float = tall * 0.5
	# What half an image has to cover, plus a little air, converted into a distance.
	var reach: float = maxf(middle + 0.12, 0.85)
	# The new HÉLIO is as wide as his wings, the new ECLIPSE as the blades around him: they fit too.
	if not viewer_brick_mode and is_instance_valid(viewer) and viewer.size.x > 1.0:
		var span: float = Wings.SPAN if not Wings.of(viewer_pilot).is_empty() else Shards.SPAN if Shards.of(viewer_pilot) != null else 0.0
		reach = maxf(reach, span * viewer.size.y / viewer.size.x)
	var back: float = reach / tan(deg_to_rad(viewer_camera.fov) * 0.5)
	var distance = (back + 0.15) * viewer_zoom
	var tilt = 0.18 + viewer_pitch
	viewer_camera.transform = Transform3D(Basis(), Vector3(0, middle + sin(tilt) * distance, cos(tilt) * distance)).looking_at(Vector3(0, middle, 0), Vector3.UP)

func measure_viewer_pilot() -> float:
	# How tall the model standing on the turntable actually is, in world units.
	if viewer_brick_mode and is_instance_valid(viewer_showcase):
		return 0.82 * SHOWCASE_SCALE
	if not is_instance_valid(viewer_pilot):
		return 1.7
	var tall := 0.0
	for node in viewer_pilot.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = node.transform * node.get_aabb()
		var walk: Node3D = node.get_parent()
		while walk != null and walk != viewer_pilot:
			box = walk.transform * box
			walk = walk.get_parent()
		tall = maxf(tall, box.end.y)
	return clampf(tall, 1.2, 4.0)

func build_viewer_pilot() -> void:
	if not is_instance_valid(arena_view):
		return
	var locked = skins_progress != null and not skins_progress.is_unlocked(preview_index)
	var paint: Dictionary = {} if locked else workshop_preview_paint()
	var brick_style: String = "" if locked else workshop_preview_brick()
	var showcase = workshop_mode and workshop_pick.kind == "brick" and not locked
	if viewer_skin == preview_index and viewer_locked == locked and viewer_paint == paint and viewer_brick_style == brick_style and viewer_brick_mode == showcase and is_instance_valid(viewer_pilot):
		return
	viewer_paint = paint
	viewer_brick_style = brick_style
	viewer_brick_mode = showcase
	if viewer_turntable.get_child_count() == 0:
		# Pedestal with brass studs, so the turn is visible even on a symmetric pose; light, like
		# the studio behind it (STUDIO_BACKDROP_*).
		viewer_pedestal = [
			arena_view.cylinder(viewer_turntable, Vector3(0, -0.1, 0), 1.08, 0.2, PEDESTAL_BASE),
			arena_view.cylinder(viewer_turntable, Vector3(0, 0.005, 0), 0.99, 0.03, PEDESTAL_TOP),
		]
		arena_view.torus(viewer_turntable, Vector3(0, 0.02, 0), 0.99, 0.014, arena_view.CREAM, false)
		arena_view.torus(viewer_turntable, Vector3(0, 0.0, 0), 1.08, 0.02, arena_view.GOLD, false)
		for i in range(6):
			var angle = i * TAU / 6
			arena_view.cylinder(viewer_turntable, Vector3(cos(angle) * 1.03, -0.05, sin(angle) * 1.03), 0.05, 0.12, arena_view.GOLD, false, 8)
	clear_viewer_shots()
	if is_instance_valid(viewer_pilot):
		viewer_pilot.queue_free()
	# A locked pilot is a dark silhouette: only a hard skin's neon glows faintly through.
	Robots.shadow_build = locked
	viewer_pilot = arena_view.build_player(CYAN, 0, preview_index, viewer_turntable, false, paint)
	Robots.shadow_build = false
	viewer_pilot.position = Vector3(0, 0.02, 0)
	viewer_pilot.visible = not showcase
	if is_instance_valid(viewer_showcase):
		viewer_showcase.queue_free()
	if showcase:
		# One big brick in the middle of the pedestal, standing on it.
		viewer_showcase = arena_view.make_brick(viewer_turntable, {"team": 0, "p": Vector2.ZERO, "rotation": 0.0}, preview_index, false, brick_style)
		viewer_showcase.scale = Vector3.ONE * SHOWCASE_SCALE
		viewer_showcase.position.y = 0.02
	if not is_instance_valid(viewer_shadow):
		# A soft contact shadow, so the pilot stands on the plate instead of floating over it.
		viewer_shadow = MeshInstance3D.new()
		var plane = PlaneMesh.new()
		plane.size = Vector2(1.5, 1.5)
		viewer_shadow.mesh = plane
		viewer_shadow.material_override = arena_view.soft_disc_material(Color(0.02, 0.03, 0.06, 0.75))
		viewer_shadow.position = Vector3(0, 0.024, 0)
		viewer_turntable.add_child(viewer_shadow)
	frame_viewer(measure_viewer_pilot())
	for brick in viewer_bricks:
		brick.queue_free()
	viewer_bricks.clear()
	# Two exhibition bricks of the skin's theme; the second shows a lost life.
	for side in ([] if showcase else [-1, 1]):
		# Beside the pilot and a step behind, so they never stand in front of it, and all of
		# it on the pedestal (radius 0.99): out at 1.05 half the brick hung in the air.
		var data = {"team": 1 if locked else 0, "p": Vector2(side * 0.6, -0.36), "rotation": side * 0.6}
		# Its own themed brick; locked, a dark shape like the pilot (a hard skin keeps its neon).
		Robots.shadow_build = locked
		viewer_bricks.append(arena_view.make_brick(viewer_turntable, data, preview_index, false, brick_style))
		Robots.shadow_build = false
		# Standing on the pedestal's top, not sunk into it.
		viewer_bricks[-1].position.y = 0.02
	if viewer_bricks.size() > 1:
		viewer_bricks[1].scale = Vector3.ONE * arena_view.Rules.brick_scale(2)
		viewer_bricks[1].get_node("HP2").hide()
		if viewer_bricks[1].has_node("HP2b"):
			viewer_bricks[1].get_node("HP2b").hide()
	viewer_skin = preview_index
	viewer_locked = locked
	if is_instance_valid(viewer_moves):      # só os robôs em juntas têm movimentos para mostrar
		viewer_moves.visible = not locked and not showcase and Motion.can(viewer_pilot.get_node("Body"))
		show_move("")
	tint_backdrop()
	viewer_fire_timer = 0.35
	viewer_rig_t = 0.6
	viewer_rig_k = 0.0

func zoom_viewer(amount: float) -> void:
	if is_zero_approx(amount):
		viewer_zoom = 1.0
		viewer_pitch = 0.0
	else:
		viewer_zoom = clampf(viewer_zoom + amount, 0.35, 1.6)
	frame_viewer(measure_viewer_pilot())

func viewer_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: zoom_viewer(-0.1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom_viewer(0.1)
	# Two fingers pinch the zoom; one finger (or the mouse) turns the pilot and tilts the view.
	if event is InputEventScreenTouch:
		if event.pressed:
			viewer_touches[event.index] = event.position
		else:
			viewer_touches.erase(event.index)
		viewer_pinch = pinch_span()
		return
	if event is InputEventScreenDrag:
		viewer_touches[event.index] = event.position
		if viewer_touches.size() >= 2:
			var span = pinch_span()
			if viewer_pinch > 1.0 and span > 1.0:
				viewer_zoom = clampf(viewer_zoom * viewer_pinch / span, 0.35, 1.6)
				frame_viewer(measure_viewer_pilot())
			viewer_pinch = span
			viewer_idle = 0.0
		return
	if event is InputEventMagnifyGesture:
		viewer_zoom = clampf(viewer_zoom / event.factor, 0.35, 1.6)
		frame_viewer(measure_viewer_pilot())
		return
	# Touch also arrives as emulated mouse motion, so one path serves phones and PC.
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and viewer_touches.size() < 2:
		viewer_yaw += event.relative.x * 0.012
		viewer_pitch = clampf(viewer_pitch + event.relative.y * 0.006, -0.35, 1.1)
		viewer_idle = 0.0
		frame_viewer(measure_viewer_pilot())

func pinch_span() -> float:
	if viewer_touches.size() < 2:
		return 0.0
	var points = viewer_touches.values()
	return (points[0] as Vector2).distance_to(points[1])

func animate_viewer(dt: float) -> void:
	viewer_clock += dt
	viewer_idle += dt
	if viewer_brick_mode:
		# The brick turns on its own, like a showroom piece, until a finger turns it.
		if viewer_idle > VIEWER_SETTLE:
			viewer_yaw += dt * 0.6
		viewer_fire_timer = 1.0
	elif viewer_idle > VIEWER_SETTLE:
		viewer_yaw = lerp_angle(viewer_yaw, VIEWER_FRONT + viewer_rig_turn * smoothstep(0.0, 0.35, viewer_rig_k), minf(dt * 2.5, 1.0))
	viewer_turntable.rotation.y = viewer_yaw
	var body: Node3D = viewer_pilot.get_node("Body")
	var mover = Motion.of(body)
	if mover == null or (viewer_move == "" and not mover.wants_hand()):
		viewer_rig_k = animate_viewer_rig(body, dt)
	else:
		viewer_rig_k = 1.0 - clampf(float(body.get_meta("deploy", 1.0)) * 1.02, 0.0, 1.0)
		viewer_rig_turn = 0.0
	arena_view.spin_parts(body, viewer_clock)
	if mover != null:
		drive_viewer(mover, body, dt)
	else:
		body.position.y = sin(viewer_clock * 2.2) * 0.02
	# Alive on the turntable: the head looks about, the free arm breathes.
	var head: Node3D = body.get_node_or_null("Head") if mover == null else null
	if head != null:
		head.rotation.y = sin(viewer_clock * 0.7) * 0.3
		head.rotation.x = sin(viewer_clock * 1.3) * 0.05
	var arm: Node3D = body.get_node_or_null("Arm") if mover == null else null
	if arm != null:
		arm.rotation.x = sin(viewer_clock * 1.1) * 0.12
	var gun: Node3D = body.get_node("Gun")
	var flash: Node3D = gun.get_node("Flash")
	viewer_fire_timer -= dt
	if viewer_fire_timer <= 0 and viewer_rig_k <= 0.0 and (mover == null or not mover.playing()):
		viewer_fire_timer = 0.36 if viewer_move == "disparar" else 1.6
		# The barrel slides back into its housing (Robots.carry_gun).
		gun.set_meta("kick", 0.13)
		if mover != null:
			mover.kick = 0.13
		flash.scale = Vector3.ONE * 0.34
		spawn_viewer_shot(flash.global_position, -body.global_transform.basis.z)
		if viewer_sound_pending:
			# Only the first demo shot after choosing a skin is heard, so the loop stays quiet.
			viewer_sound_pending = false
			viewer_audio.stream = load(Skins.SHOT_SOUND % Skins.base_of(viewer_skin))
			viewer_audio.play()
	if mover != null:
		mover.kick = lerpf(mover.kick, 0.0, minf(dt * 16.0, 1.0))
	else:
		gun.set_meta("kick", lerpf(float(gun.get_meta("kick", 0.0)), 0.0, minf(dt * 18, 1)))
		# The arms breathe with the gun in the forearm: the barrel goes where they go.
		Robots.carry_gun(body)
	flash.scale = flash.scale.lerp(Vector3.ONE * 0.001, minf(dt * 22, 1))
	var shot_color: Color = viewer_palette().shot
	for shot in viewer_shots.duplicate():
		shot.ttl -= dt
		shot.node.position += shot.v * dt
		shot.spark -= dt
		if shot.spark <= 0 and shot.ttl > 0:
			shot.spark = 0.04
			var spark = arena_view.sphere(viewer_stage, shot.node.position, Vector3.ONE * 0.12, Color(shot_color, 0.7), true)
			viewer_sparks.append({"node": spark, "ttl": 0.25})
		if shot.ttl <= 0:
			shot.node.queue_free()
			viewer_shots.erase(shot)
	for spark in viewer_sparks.duplicate():
		spark.ttl -= dt
		spark.node.scale = Vector3.ONE * 0.12 * clampf(spark.ttl / 0.25, 0.001, 1)
		if spark.ttl <= 0:
			spark.node.queue_free()
			viewer_sparks.erase(spark)

## The transforming arm shows its mechanism: rests as the cannon, turns into the hand (BIT, SALVO)
## or the anchor (GANCHO) piece by piece, holds it, and turns back. SALVO also opens his missile
## pod (lid up, rack raised) while he rests as the cannon. Returns how far from the cannon it is
## (0 = the cannon, ready to fire; 1 = all the way).
func animate_viewer_rig(body: Node3D, dt: float) -> float:
	if not body.has_meta("rig") or viewer_locked:
		return 0.0
	# Uma transformação com muitas peças (o BROTO novo) pede mais tempo ("show_seconds" do rig) e vai
	# a passo certo: cada peça já tem a sua entrada e a sua chegada suaves.
	var slow: bool = body.has_meta("rig_show_seconds")
	var span: float = float(body.get_meta("rig_show_seconds", VIEWER_RIG_SPAN))
	viewer_rig_t = fmod(viewer_rig_t + dt, VIEWER_RIG_CYCLE + 2.0 * (span - VIEWER_RIG_SPAN))
	var phase: float = viewer_rig_t
	var out: float = clampf((phase - 2.4) / span, 0.0, 1.0)
	var back: float = clampf((phase - 4.0 - span) / span, 0.0, 1.0)
	var k: float = out - back if slow else smoothstep(0.0, 1.0, out) - smoothstep(0.0, 1.0, back)
	var tracks: Array = body.get_meta("rig_tracks", [])
	if tracks.has("volley"):
		body.set_meta("volley", smoothstep(0.3, 0.9, phase) - smoothstep(1.6, 2.2, phase))
	if tracks.has("deploy"):
		body.set_meta("deploy", 1.0 - k)
		Robots.pose_rig(body, 1.0 - k)
		viewer_rig_turn = float(VIEWER_RIG_TURN.deploy)
	elif tracks.has("anchor"):
		body.set_meta("anchor", k)
		Robots.pose_rig(body, 1.0)
		viewer_rig_turn = float(VIEWER_RIG_TURN.anchor)
	return k

func spawn_viewer_shot(origin: Vector3, direction: Vector3) -> void:
	var shot_color: Color = viewer_palette().shot
	var root = Node3D.new()
	viewer_stage.add_child(root)
	root.position = origin
	arena_view.sphere(root, Vector3.ZERO, Vector3.ONE * 0.2, Color("fff3d5"), true)
	arena_view.sphere(root, Vector3.ZERO, Vector3.ONE * 0.32, Color(shot_color, 0.3), true)
	viewer_shots.append({"node": root, "v": direction.normalized() * 3.2, "ttl": 1.0, "spark": 0.0})

func clear_viewer_shots() -> void:
	for item in viewer_shots + viewer_sparks:
		item.node.queue_free()
	viewer_shots.clear()
	viewer_sparks.clear()

func sync_skins(skins) -> void:
	skins_progress = skins
	refresh_skins()
	refresh_news()

func refresh_news() -> void:
	# A pilot who has just won a skin, or saved enough for a power, should not have to go
	# looking: the button that holds it says so, and a line underneath names it.
	if menu_status == null:
		return
	var lines: Array = []
	var fresh_skins: Array = []
	if skins_progress != null:
		fresh_skins = skins_progress.unseen()
	var buyable: Array = []
	if power_shop != null:
		buyable = power_shop.affordable()
	var cheapest: Dictionary = {}
	for entry in buyable:
		if cheapest.is_empty() or int(entry.price) < int(cheapest.price):
			cheapest = entry
	# One line has to hold this, so with news on both sides each half says less.
	var crowded: bool = not fresh_skins.is_empty() and not buyable.is_empty()
	if not fresh_skins.is_empty():
		var names: Array = fresh_skins.map(func(i): return String(Skins.CATALOG[i].name))
		if crowded:
			lines.append(tr("Skin nova: %s") % String(names[0]) if names.size() == 1 else tr("%d skins novas") % names.size())
		else:
			lines.append(tr("Skin nova: %s — abre SKINS") % " · ".join(names))
	if not buyable.is_empty():
		if crowded:
			lines.append(tr("%d poderes ao teu alcance") % buyable.size() if buyable.size() > 1 else tr("%s ao teu alcance") % tr(String(cheapest.name)))
		else:
			var tail = "" if buyable.size() == 1 else tr(" (e mais %d)") % (buyable.size() - 1)
			lines.append(tr("Podes comprar %s por %d tijolos%s — abre PODERES") % [tr(String(cheapest.name)), int(cheapest.price), tail])
	news_text = "  ·  ".join(lines)
	# Shown in the row the menu already keeps for its hint, so nothing grows and the
	# main action stays where the thumb rests.
	menu_status.text = news_text if news_text != "" else MENU_HINT
	menu_status.add_theme_color_override("font_color", UiKit.SUN_INK if news_text != "" else MUTED)
	# With nothing new to say the line goes away instead of repeating the controls.
	menu_status.visible = news_text != ""
	# The rail keys carry the counts, and a red dot while something waits behind them.
	if lobby != null:
		lobby.refresh()
	show_level_strip()

func show_level_strip() -> void:
	# The strip adds a row to the dock: when it comes or goes the dock has to be laid out
	# again, or the row lands on top of the mode card and the PLAY key.
	if not is_instance_valid(level_strip):
		return
	# O menu inicial já não escolhe níveis nem modos: o mapa de Voltara é a entrada do jogo.
	var wanted := false
	if level_strip.visible != wanted:
		level_strip.visible = wanted
		call_deferred("layout")
	level_label.queue_redraw()

func tint_backdrop() -> void:
	# The halo and the floor rings take the colour of the pilot on show.
	if is_instance_valid(viewer_backdrop):
		var body: Color = viewer_palette().get("light", CYAN)
		# A locked pilot stands in the dark: the backdrop goes almost black, so the black
		# body melts into it and only its neon traces the shape.
		var dark = viewer_locked
		var backdrop: ShaderMaterial = viewer_backdrop.material
		backdrop.set_shader_parameter("accent", Color("15161c") if dark else body)
		# Unlocked, the pilot stands in the light studio of the Blender renders: no halo (on the
		# light grey it glowed around the pilot and washed it out), seams a hair darker than the
		# grey and a light vignette.
		backdrop.set_shader_parameter("top", Color("0b0c10") if dark else STUDIO_BACKDROP_TOP)
		backdrop.set_shader_parameter("bottom", Color("040405") if dark else STUDIO_BACKDROP_BOTTOM)
		backdrop.set_shader_parameter("halo_strength", 0.42 if dark else 0.0)
		backdrop.set_shader_parameter("seam_shade", 0.03 if dark else -0.025)
		backdrop.set_shader_parameter("vignette", 0.4 if dark else 0.15)
		# The pedestal follows: light in the studio, its old dark colours for a locked pilot.
		if viewer_pedestal.size() == 2 and arena_view != null:
			viewer_pedestal[0].material_override = arena_view.material(arena_view.DARK if dark else PEDESTAL_BASE)
			viewer_pedestal[1].material_override = arena_view.material(UiKit.CARD_HI if dark else PEDESTAL_TOP)
		# The lights of the stage go down too: the pedestal and its props fade into the dark.
		for light in viewer_lights:
			light.light_energy = float(light.get_meta("energy")) * (0.12 if dark else 1.0)
		if viewer_environment != null:
			viewer_environment.ambient_light_energy = float(viewer_environment.get_meta("ambient")) * (0.1 if dark else 1.0)

func viewer_palette() -> Dictionary:
	return Skins.colors(viewer_skin, CORAL, true) if viewer_locked else Skins.colors(viewer_skin, CYAN)

func build_workshop() -> void:
	workshop_scroll = ScrollContainer.new()
	workshop_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	workshop_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	workshop_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	skins_body.add_child(workshop_scroll)
	var column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	workshop_scroll.add_child(column)
	workshop_title = label("OFICINA", 30, WHITE, true)
	column.add_child(workshop_title)
	workshop_wallet = label("", 17, UiKit.SUN_INK, true)
	column.add_child(workshop_wallet)
	# Jumps to each section; TIJOLOS turns the pedestal into the brick showcase.
	var tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	column.add_child(tabs)
	for tab in [["PINTURA", "paint"], ["DISPAROS", "shot"], ["TIJOLOS", "brick"]]:
		var jump = make_button(tab[0], false)
		jump.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		jump.custom_minimum_size.y = 52
		var kind: String = tab[1]
		jump.pressed.connect(func(): jump_workshop(kind))
		tabs.add_child(jump)
	column.add_child(label("PINTURA", 18, WHITE, true))
	workshop_paints = HFlowContainer.new()
	workshop_paints.add_theme_constant_override("h_separation", 8)
	workshop_paints.add_theme_constant_override("v_separation", 8)
	column.add_child(workshop_paints)
	column.add_child(label("COR DOS DISPAROS", 18, WHITE, true))
	workshop_shots = HFlowContainer.new()
	workshop_shots.add_theme_constant_override("h_separation", 8)
	workshop_shots.add_theme_constant_override("v_separation", 8)
	column.add_child(workshop_shots)
	column.add_child(label("TIJOLOS DA MURALHA", 18, WHITE, true))
	workshop_bricks = HFlowContainer.new()
	workshop_bricks.add_theme_constant_override("h_separation", 8)
	workshop_bricks.add_theme_constant_override("v_separation", 8)
	column.add_child(workshop_bricks)
	workshop_note = label("", 15, MUTED)
	workshop_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	workshop_note.custom_minimum_size.x = 300
	column.add_child(workshop_note)
	workshop_scroll.hide()

func set_workshop(on: bool) -> void:
	# The workshop takes the details column; the pilot stays on its pedestal above.
	workshop_mode = on and skins_progress != null and skins_progress.is_unlocked(preview_index)
	skins_scroll.visible = not workshop_mode
	workshop_scroll.visible = workshop_mode
	skin_action.visible = not workshop_mode
	workshop_action.visible = workshop_mode
	workshop_button.text = tr("PILOTO") if workshop_mode else tr("OFICINA")
	if workshop_mode:
		var current = cosmetics_state.paint_of(preview_index) if cosmetics_state != null else ""
		workshop_pick = {"kind": "paint", "id": current}
	refresh_workshop()
	build_viewer_pilot()
	layout()

func workshop_preview_paint() -> Dictionary:
	# In the workshop the pedestal shows the paint being looked at; elsewhere the one worn.
	if cosmetics_state == null:
		return {}
	if workshop_mode and workshop_pick.kind == "paint":
		return Cosmetics.paint_entry(String(workshop_pick.id)).get("palette", {})
	return cosmetics_state.palette_for(preview_index)

func workshop_preview_brick() -> String:
	# The brick style beside the pilot: the one being looked at in the workshop, else the worn one.
	if cosmetics_state == null:
		return ""
	if workshop_mode and workshop_pick.kind == "brick":
		return String(Cosmetics.brick_entry(String(workshop_pick.id)).get("part", ""))
	return cosmetics_state.brick_part()

func workshop_chip(text: String, colors: Array, chosen: bool, on_press: Callable) -> Button:
	var chip = Button.new()
	chip.text = text
	chip.custom_minimum_size = Vector2(132, 74)
	chip.focus_mode = Control.FOCUS_NONE
	chip.alignment = HORIZONTAL_ALIGNMENT_CENTER
	chip.vertical_icon_alignment = VERTICAL_ALIGNMENT_BOTTOM
	chip.add_theme_font_override("font", font_title)
	chip.add_theme_font_size_override("font_size", 14)
	UiKit.paint_key(chip, "primary" if chosen else "secondary")
	# The colours themselves, as dots along the top of the chip.
	chip.draw.connect(func():
		for i in range(colors.size()):
			var c: Color = colors[i]
			var at = Vector2(chip.size.x * 0.5 + (i - (colors.size() - 1) * 0.5) * 20.0, 14)
			chip.draw_circle(at, 7.5, c)
			chip.draw_arc(at, 7.5, 0, TAU, 20, Color(0, 0, 0, 0.5), 1.5, true))
	chip.pressed.connect(on_press)
	return chip

func workshop_status(id: String) -> String:
	# What a chip says under its name: worn, owned, earned elsewhere, or its price.
	if id == "" or cosmetics_state.owns(id):
		return tr("TEU")
	var entry = Cosmetics.entry_of(id)
	if entry.has("earn"):
		return "PLATINA" if id == "platina" else tr("MARATONA 15")
	return tr("%d tijolos") % int(entry.price)

func refresh_workshop() -> void:
	if not is_instance_valid(workshop_scroll) or cosmetics_state == null:
		return
	var skin = preview_index
	workshop_title.text = tr("OFICINA · %s") % String(Skins.CATALOG[skin].name)
	workshop_wallet.text = tr("Tijolos: %d") % (int(power_shop.bricks) if power_shop != null else 0)
	for holder in [workshop_paints, workshop_shots, workshop_bricks]:
		for child in holder.get_children():
			child.queue_free()
	var worn_paint = cosmetics_state.paint_of(skin)
	var original = Robots.colors(skin, CYAN)
	workshop_paints.add_child(workshop_chip(tr("Original") + "\n" + (tr("EQUIPADA") if worn_paint == "" else tr("TEU")),
		[original.shell, original.trim, original.glow], workshop_pick.kind == "paint" and workshop_pick.id == "",
		func(): pick_workshop("paint", "")))
	for entry in Cosmetics.paints_for(skin, Skins.CATALOG):
		var id: String = entry.id
		var tones = [Color(entry.palette.shell), Color(entry.palette.trim), Color(entry.palette.glow)]
		var status = tr("EQUIPADA") if worn_paint == id else workshop_status(id)
		workshop_paints.add_child(workshop_chip(tr(String(entry.name)) + "\n" + status, tones,
			workshop_pick.kind == "paint" and workshop_pick.id == id, func(): pick_workshop("paint", id)))
	var worn_shot = cosmetics_state.shot
	workshop_shots.add_child(workshop_chip(tr("Original") + "\n" + (tr("EQUIPADA") if worn_shot == "" else tr("TEU")),
		[Robots.colors(skin, CYAN).glow], workshop_pick.kind == "shot" and workshop_pick.id == "", func(): pick_workshop("shot", "")))
	for entry in Cosmetics.SHOTS:
		var id: String = entry.id
		var tones = [Color("ff4a4a"), Color("ffe14a"), Color("4adfff")] if entry.color == "rainbow" else [Color(entry.color)]
		var status = tr("EQUIPADA") if worn_shot == id else workshop_status(id)
		workshop_shots.add_child(workshop_chip(tr(String(entry.name)) + "\n" + status, tones,
			workshop_pick.kind == "shot" and workshop_pick.id == id, func(): pick_workshop("shot", id)))
	var worn_brick = cosmetics_state.brick
	var own_colors = Robots.colors(skin, CYAN)
	workshop_bricks.add_child(workshop_chip(tr("Original") + "\n" + (tr("EQUIPADA") if worn_brick == "" else tr("TEU")),
		[own_colors.shell, own_colors.trim], workshop_pick.kind == "brick" and workshop_pick.id == "", func(): pick_workshop("brick", "")))
	for entry in Cosmetics.BRICKS:
		var id: String = entry.id
		var status = tr("EQUIPADA") if worn_brick == id else workshop_status(id)
		workshop_bricks.add_child(workshop_chip(tr(String(entry.name)) + "\n" + status, [Color(entry.palette.shell), Color(entry.palette.trim), Color(entry.palette.glow)],
			workshop_pick.kind == "brick" and workshop_pick.id == id, func(): pick_workshop("brick", id)))
	# The action under the rows: buy what is picked, wear it, or say it is worn.
	var id: String = String(workshop_pick.id)
	var kind: String = String(workshop_pick.kind)
	var worn_id = worn_paint if kind == "paint" else (worn_shot if kind == "shot" else worn_brick)
	var worn = worn_id == id
	workshop_note.text = ""
	if worn:
		workshop_action.text = tr("EQUIPADA")
		workshop_action.disabled = true
	elif id == "" or cosmetics_state.owns(id):
		workshop_action.text = tr("EQUIPAR")
		workshop_action.disabled = false
	elif not cosmetics_state.can_buy(id):
		workshop_action.text = tr("BLOQUEADA")
		workshop_action.disabled = true
		workshop_note.text = tr("PLATINA · Reúne os 72 robôs.") if id == "platina" else tr("Ganha-se com 15 vitórias seguidas na MARATONA.")
	else:
		var cost = cosmetics_state.price(id)
		var money = int(power_shop.bricks) if power_shop != null else 0
		workshop_action.text = tr("COMPRAR · %d TIJOLOS") % cost
		workshop_action.disabled = money < cost
		if money < cost:
			workshop_note.text = tr("Faltam %d tijolos. Ganha-os a destruir tijolos nas partidas.") % (cost - money)
	if kind == "shot" and id != "":
		workshop_note.text = (workshop_note.text + " " if workshop_note.text != "" else "") + tr("A cor dos disparos vale para todos os pilotos.")
	if kind == "brick" and id != "":
		workshop_note.text = (workshop_note.text + " " if workshop_note.text != "" else "") + tr("O tijolo da muralha vale para todos os pilotos.")

func jump_workshop(kind: String) -> void:
	# Show the worn look of that kind and bring its row into view.
	var worn = ""
	if cosmetics_state != null:
		worn = cosmetics_state.paint_of(preview_index) if kind == "paint" else (cosmetics_state.shot if kind == "shot" else cosmetics_state.brick)
	pick_workshop(kind, worn)
	var row: Control = workshop_paints if kind == "paint" else (workshop_shots if kind == "shot" else workshop_bricks)
	await get_tree().process_frame
	workshop_scroll.scroll_vertical = maxi(int(row.position.y) - 40, 0)

func pick_workshop(kind: String, id: String) -> void:
	workshop_pick = {"kind": kind, "id": id}
	refresh_workshop()
	build_viewer_pilot()

func workshop_act() -> void:
	var id: String = String(workshop_pick.id)
	var kind: String = String(workshop_pick.kind)
	if id != "" and not cosmetics_state.owns(id):
		cosmetic_bought.emit(id)
	if id == "" or cosmetics_state.owns(id):
		cosmetic_equipped.emit(kind, id, preview_index)
	refresh_workshop()
	build_viewer_pilot()

func preview_skin(index: int) -> void:
	preview_index = clampi(index, 0, Skins.CATALOG.size() - 1)
	if skins_overlay.visible:
		skin_music_note.text = tr("PRÉ-ESCUTA · ") + String(Skins.CATALOG[preview_index].name)
		skin_previewed.emit(preview_index)
	viewer_sound_pending = true
	refresh_skins()
	if workshop_mode:
		# Another pilot on the pedestal: its own paints (and its own corrupted set).
		if skins_progress.is_unlocked(preview_index):
			workshop_pick = {"kind": "paint", "id": cosmetics_state.paint_of(preview_index) if cosmetics_state != null else ""}
			refresh_workshop()
		else:
			set_workshop(false)
	build_viewer_pilot()

func refresh_skins() -> void:
	if skins_progress == null:
		return
	var entry: Dictionary = Skins.CATALOG[preview_index]
	var level: int = entry.level
	var open: bool = skins_progress.is_unlocked(preview_index)
	var bosses = Skins.CATALOG.size() - 1
	skins_total.text = tr("COLEÇÃO: %d / %d") % [skins_progress.unlocked_count(), Skins.CATALOG.size()]
	var secret: bool = not open and entry.has("secret")      # o MAGNUS IMPERADOR, até a história o mostrar
	skin_name.text = "???" if secret else String(entry.name)
	skin_weapon.text = tr("ARMA  ·  ") + tr(String(entry.weapon)).to_upper()
	# The wall this pilot defends: its own themed brick (a hard skin's with neon).
	var brick_name = tr(String(Skins.CATALOG[preview_index].get("bricks", ""))).to_upper()
	skin_bricks.text = tr("TIJOLOS  ·  ") + brick_name + (tr("  ·  COM NÉON") if Skins.CATALOG[preview_index].has("hard_of") else "")
	skin_about.text = tr("Só se sabe quem é depois da primeira batalha da história difícil.") if secret else tr(String(entry.about))
	# The bar tracks the whole boss collection.
	skin_progress.visible = level > 0
	skin_progress.max_value = bosses
	skin_progress.value = skins_progress.unlocked_count() - 1
	if entry.has("relic_of"):
		skin_state.text = tr("RELÍQUIA DESBLOQUEADA") if open else tr("RELÍQUIA · MODO HISTÓRIA")
	elif entry.has("hard_of"):
		var base_name = String(Skins.CATALOG[int(entry.hard_of)].name)
		skin_state.text = tr("POR VENCER · HISTÓRIA DIFÍCIL") if secret else (tr("DESBLOQUEADA  ·  SKIN DIFÍCIL DE ") + base_name) if open else (tr("BLOQUEADA  ·  VENCE ") + base_name + tr(" NO MODO HISTÓRIA DIFÍCIL"))
	elif level == 0:
		skin_state.text = "DE SÉRIE"
	elif open:
		skin_state.text = tr("DESBLOQUEADA  ·  BOSS DO NÍVEL %d") % level
	else:
		skin_state.text = "BLOQUEADA  ·  VENCE ESTE CHEFE NO MODO HISTÓRIA"
	skin_state.add_theme_color_override("font_color", UiKit.SUN_INK if open else MUTED)
	var ultimate: Dictionary = Powers.entry(String(entry.ultimate))
	skin_ultimate_name.text = (tr("ULTIMATE  ·  ") + tr(String(ultimate.name))) if not ultimate.is_empty() else tr("ULTIMATE  ·  EM BREVE")
	skin_ultimate_about.text = tr(String(ultimate.about)) if not ultimate.is_empty() else tr("Esta skin ainda não tem ultimate; o terceiro slot fica por preencher.")
	skin_ultimate_name.add_theme_color_override("font_color", BRASS if not ultimate.is_empty() else MUTED)
	if entry.has("boost"):
		skin_ultimate_name.text = tr("HABILIDADE APRIMORADA") + " · " + tr(String(ultimate.name)) + " ×2"
		skin_ultimate_about.text = tr("O dobro da força ou da duração da habilidade normal.")
	skin_ultimate_demo.queue_redraw()
	if skins_progress.selected == preview_index:
		skin_action.text = "EQUIPADA"
	elif open:
		skin_action.text = "EQUIPAR"
	else:
		skin_action.text = "VENCE ESTE PILOTO"
	skin_action.disabled = skins_progress.selected == preview_index or not open
	for index in range(skin_thumbs.size()):
		var thumb: Button = skin_thumbs[index]
		thumb.add_theme_stylebox_override("normal", style(UiKit.CARD_HI if index == preview_index else UiKit.CARD, SUN if index == preview_index else UiKit.CARD_EDGE, 16))
		thumb.get_child(0).queue_redraw()
	skin_swatches.queue_redraw()
	refresh_hangar_grid()
	if skins_overlay.visible:
		# A boss beaten while the panel is open swaps to its true colours.
		build_viewer_pilot()

func draw_swatches() -> void:
	var entry: Dictionary = Skins.CATALOG[preview_index]
	var locked = skins_progress != null and not skins_progress.is_unlocked(preview_index)
	var palette = Skins.colors(preview_index, CORAL, true) if locked else Skins.colors(preview_index, CYAN)
	var items = [[tr("CORPO"), palette.body], [tr("LUZ"), palette.light], [tr("DISPARO"), palette.shot]]
	for i in range(items.size()):
		var at = Vector2(11 + i * 106, 13)
		skin_swatches.draw_circle(at, 10, items[i][1], true, -1, smooth)
		skin_swatches.draw_arc(at, 10, 0, TAU, 32, Color(WHITE, 0.3), 1, smooth)
		skin_swatches.draw_string(font_bold, at + Vector2(17, 5), tr(items[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, WHITE)
	var note = "Paleta própria · ombros na cor da equipa"
	if locked:
		note = "Roda o piloto para veres todos os detalhes"
	elif entry.body == "" and entry.shot == "":
		note = "Cores da equipa: jade ou coral"
	elif entry.body == "":
		note = "Casaco da equipa · luz e disparo próprios"
	skin_swatches.draw_string(font, Vector2(0, 45), tr(note), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, MUTED)

func draw_thumb(canvas: Control, index: int) -> void:
	var locked = skins_progress != null and not skins_progress.is_unlocked(index)
	portrait(Vector2(canvas.size.x * 0.5, 56), CORAL if locked else CYAN, false, index, canvas, locked)
	if skins_progress == null:
		return
	var short_name = "???" if locked and Skins.CATALOG[index].has("secret") else String(Skins.CATALOG[index].name).replace("PILOTO ", "")
	canvas.draw_string(font_bold, Vector2(5, 113), tr(short_name), HORIZONTAL_ALIGNMENT_CENTER, canvas.size.x - 10, 12, WHITE)
	var caption = ""
	var color = MUTED
	if locked:
		canvas.draw_circle(Vector2(canvas.size.x * 0.5, 56), 47, Color(0.02, 0.05, 0.06, 0.45), true, -1, smooth)
		caption = tr("HISTÓRIA · DIFÍCIL") if Skins.CATALOG[index].has("hard_of") else tr("HISTÓRIA · NORMAL")
	elif skins_progress.selected == index:
		caption = tr("EQUIPADA")
		color = SUN
	if caption != "":
		var width = font_bold.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		canvas.draw_string(font_bold, Vector2((canvas.size.x - width) * 0.5, 129), tr(caption), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, color)

func open_skins() -> void:
	reset_touch()
	if skins_progress != null:
		# Opening the panel is what marks them as seen; the dot goes out.
		skins_progress.mark_seen()
		skins_progress.save_preferences()
		refresh_news()
	# The viewer's antialiasing is set once, when it is made, and never changed: on a phone
	# (OpenGL) changing MSAA on a transparent viewport that has already drawn could leave it
	# drawing nothing at all - the hangar came back with an empty pedestal.
	if is_instance_valid(viewer_viewport):
		viewer_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if is_instance_valid(viewer_camera):
		viewer_camera.current = true
	if not (is_finite(viewer_zoom) and is_finite(viewer_pitch) and is_finite(viewer_yaw)):
		viewer_zoom = 1.0
		viewer_pitch = 0.0
		viewer_yaw = VIEWER_FRONT
	# Built afresh every time the hangar opens, whatever the last visit left on the turntable.
	viewer_skin = -1
	skins_overlay.show()
	viewer_yaw = VIEWER_FRONT
	preview_skin(skins_progress.selected if skins_progress != null else 0)
	show_hangar_grid()

func close_skins() -> void:
	if workshop_mode:
		set_workshop(false)
	skins_overlay.hide()
	skin_preview_closed.emit()
	clear_viewer_shots()

## The round back key of a full-screen menu, top left: an arrow on the plate, a thumb wide.
func make_back_button() -> Button:
	var b = Button.new()
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(62, 62)
	b.tooltip_text = "Voltar"
	var styles: Dictionary = UiKit.key_styles("secondary")
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var s: StyleBoxFlat = (styles[state] as StyleBoxFlat).duplicate()
		s.set_corner_radius_all(31)
		s.content_margin_left = 0
		s.content_margin_right = 0
		b.add_theme_stylebox_override(state, s)
	b.draw.connect(func():
		var c := Vector2(b.size.x * 0.5 - 2.0, (b.size.y - 6.0) * 0.5 + (3.0 if b.button_pressed else 0.0))
		b.draw_polyline(PackedVector2Array([c + Vector2(7, -12), c + Vector2(-6, 0), c + Vector2(7, 12)]), WHITE, 5.0, true))
	return b

func build_hangar_grid() -> void:
	hangar_grid = Control.new()
	hangar_grid.name = "HangarGrid"
	hangar_grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hangar_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skins_overlay.add_child(hangar_grid)
	hangar_column = VBoxContainer.new()
	hangar_column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hangar_column.add_theme_constant_override("separation", 14)
	hangar_grid.add_child(hangar_column)
	# The top bar: back, the title and how much of the collection is yours.
	var bar = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	hangar_column.add_child(bar)
	var back = make_back_button()
	back.pressed.connect(close_skins)
	bar.add_child(back)
	var titles = VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	bar.add_child(titles)
	titles.add_child(label("HANGAR", 38, WHITE, true))
	titles.add_child(label("Toca num piloto para o veres de perto.", 15, MUTED))
	hangar_count = label("", 20, CYAN, true)
	hangar_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(hangar_count)
	# The filter, three keys a thumb wide: everyone, yours, still to beat.
	var tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	hangar_column.add_child(tabs)
	var group = ButtonGroup.new()
	var chosen: Dictionary = UiKit.key_styles("toggle")
	for i in range(3):
		var tab = make_button("", false)
		tab.toggle_mode = true
		tab.button_group = group
		tab.focus_mode = Control.FOCUS_NONE
		tab.custom_minimum_size.y = 54
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.add_theme_font_size_override("font_size", 15)
		tab.add_theme_stylebox_override("pressed", chosen.pressed)
		tab.add_theme_stylebox_override("hover_pressed", chosen.pressed)
		tab.add_theme_color_override("font_pressed_color", INK)
		tab.add_theme_color_override("font_hover_pressed_color", INK)
		tab.pressed.connect(func(): set_hangar_filter(i))
		tabs.add_child(tab)
		hangar_tabs.append(tab)
	hangar_tabs[0].button_pressed = true
	hangar_scroll = ScrollContainer.new()
	hangar_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hangar_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hangar_column.add_child(hangar_scroll)
	hangar_box = GridContainer.new()
	hangar_box.columns = 2
	hangar_box.add_theme_constant_override("h_separation", 12)
	hangar_box.add_theme_constant_override("v_separation", 12)
	hangar_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hangar_scroll.add_child(hangar_box)
	# A filter with nothing in it says so instead of leaving the page blank.
	hangar_empty = label("", 18, MUTED, true)
	hangar_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hangar_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hangar_empty.custom_minimum_size.y = 120
	hangar_column.add_child(hangar_empty)
	hangar_column.move_child(hangar_empty, hangar_scroll.get_index())
	var empty := StyleBoxEmpty.new()
	for index in range(Skins.CATALOG.size()):
		var path := "res://art/ui/cards/robots/cast_%d.png" % index
		robot_art[index] = load(path) if ResourceLoader.exists(path) else null
		var dark_path := "res://art/ui/cards/robots/cast_%d_dark.png" % index
		robot_dark_art[index] = load(dark_path) if ResourceLoader.exists(dark_path) else null
		var card = Button.new()
		card.focus_mode = Control.FOCUS_NONE
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			card.add_theme_stylebox_override(state, empty)
		card.draw.connect(func(): draw_robot_card(card, index))
		card.pressed.connect(func(): open_skin_detail(index))
		hangar_box.add_child(card)
		hangar_cards.append(card)

## The collection on screen (the pilot's page out of the way), its numbers brought up to date.
func show_hangar_grid() -> void:
	if workshop_mode:
		set_workshop(false)
	skins_panel.hide()
	hangar_grid.show()
	# The turntable is not seen from here: it draws again when a pilot is opened.
	if is_instance_valid(viewer_viewport):
		viewer_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_PARENT_VISIBLE
	refresh_hangar_grid()
	UiMotion.enter(hangar_column)
	var shown: Array = hangar_cards.filter(func(c): return c.visible)
	UiMotion.cascade(shown.slice(0, 6), 0.05)

## A card tapped: that pilot's page, on the turntable.
func open_skin_detail(index: int) -> void:
	reset_touch()
	hangar_grid.hide()
	skins_panel.show()
	if is_instance_valid(viewer_viewport):
		viewer_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewer_yaw = VIEWER_FRONT
	preview_skin(index)
	UiMotion.enter(skins_panel)

## Back inside the hangar: the workshop to its pilot, the pilot to the collection. False when the
## collection itself is showing (back then closes the hangar).
func hangar_back() -> bool:
	if not skins_overlay.visible:
		return false
	if workshop_mode:
		set_workshop(false)
		return true
	if skins_panel.visible:
		show_hangar_grid()
		return true
	return false

func set_hangar_filter(index: int) -> void:
	hangar_filter = index
	if index < hangar_tabs.size() and not hangar_tabs[index].button_pressed:
		hangar_tabs[index].button_pressed = true
	refresh_hangar_grid()
	hangar_scroll.scroll_vertical = 0
	UiMotion.cascade(hangar_cards.filter(func(c): return c.visible).slice(0, 6), 0.0)

func refresh_hangar_grid() -> void:
	if hangar_grid == null or skins_progress == null:
		return
	var mine: int = skins_progress.unlocked_count()
	var total: int = Skins.CATALOG.size()
	hangar_count.text = "%d/%d" % [mine, total]
	var names := [tr("TODOS · %d") % total, tr("TEUS · %d") % mine, tr("POR VENCER · %d") % (total - mine)]
	for i in range(hangar_tabs.size()):
		hangar_tabs[i].text = names[i]
	for index in range(hangar_cards.size()):
		var open: bool = skins_progress.is_unlocked(index)
		var card: Button = hangar_cards[index]
		card.visible = hangar_filter == 0 or (hangar_filter == 1 and open) or (hangar_filter == 2 and not open)
		card.queue_redraw()
	var none: bool = hangar_cards.all(func(c): return not c.visible)
	hangar_empty.visible = none
	hangar_empty.text = tr("Já venceste todos os pilotos: a coleção está completa!") if hangar_filter == 2 else tr("Ainda não tens pilotos desta lista.")

## Sizes the cards to the screen: two to a row on a phone, four on a wide screen.
func layout_hangar_grid() -> void:
	if hangar_grid == null:
		return
	hangar_column.offset_left = 16
	hangar_column.offset_right = -16
	hangar_column.offset_top = safe_top + 14
	hangar_column.offset_bottom = -(safe_bottom + 12)
	var width: float = size.x - 32.0
	hangar_box.columns = 2 if width < 900.0 else 4
	var gap := 12.0
	var card_w: float = floorf((width - gap * float(hangar_box.columns - 1)) / float(hangar_box.columns))
	for card in hangar_cards:
		card.custom_minimum_size = Vector2(card_w, floorf(card_w * 1.3) + 6.0)

func draw_robot_card(card: Button, index: int) -> void:
	var locked: bool = skins_progress != null and not skins_progress.is_unlocked(index)
	var worn: bool = skins_progress != null and skins_progress.selected == index
	var entry: Dictionary = Skins.CATALOG[index]
	var sink: float = 3.0 if card.button_pressed else 0.0
	var face := Rect2(Vector2(0, sink), Vector2(card.size.x, card.size.y - 6.0))
	var tone: Color = SUN if worn else (CORAL if locked else CYAN)
	# The lip under the card, then its face: the toy keys' look, a card you press.
	UiKit.flat(UiKit.LIP, Color.TRANSPARENT, 20).draw(card.get_canvas_item(), Rect2(Vector2(0, 6), face.size))
	UiKit.flat(UiKit.CARD_HI if card.is_hovered() else UiKit.CARD, Color(tone, 0.35) if not worn else Color.TRANSPARENT, 20).draw(card.get_canvas_item(), face)
	# Light behind the robot in the card's colour, a floor under its feet.
	var feet := Vector2(face.get_center().x, face.position.y + face.size.y * 0.79)
	UiKit.glow(card, Vector2(feet.x, face.position.y + face.size.y * 0.42), face.size.x * 0.5, tone, 0.03 if locked else 0.045)
	card.draw_set_transform(feet, 0.0, Vector2(1.0, 0.24))
	card.draw_circle(Vector2.ZERO, face.size.x * 0.34, Color(tone, 0.16))
	card.draw_set_transform(Vector2.ZERO)
	# A pilot still to beat stands in the dark with its neon lit (its own dark render); without
	# one, its picture dimmed.
	var dark: Texture2D = robot_dark_art.get(index) if locked else null
	var tex: Texture2D = dark if dark != null else robot_art.get(index)
	if tex != null:
		var room := Rect2(face.position + Vector2(face.size.x * 0.04, 10.0), Vector2(face.size.x * 0.92, face.size.y * 0.78))
		var scale: float = minf(room.size.x / tex.get_width(), room.size.y / tex.get_height())
		var shown: Vector2 = tex.get_size() * scale
		var at := Vector2(room.get_center().x - shown.x * 0.5, room.end.y - shown.y)
		var tint := Color.WHITE if (dark != null or not locked) else Color(0.13, 0.15, 0.22)
		card.draw_texture_rect(tex, Rect2(at, shown), false, tint)
	# The words sit on a shade at the bottom of the card.
	var band_top: float = face.position.y + face.size.y * 0.7
	var clear := Color(UiKit.NIGHT, 0.0)
	var shade := Color(UiKit.NIGHT, 0.9)
	card.draw_polygon(PackedVector2Array([Vector2(face.position.x + 2, band_top), Vector2(face.end.x - 2, band_top), Vector2(face.end.x - 2, face.end.y - 14), Vector2(face.position.x + 2, face.end.y - 14)]),
		PackedColorArray([clear, clear, shade, shade]))
	UiKit.flat(shade, Color.TRANSPARENT, 20).draw(card.get_canvas_item(), Rect2(Vector2(face.position.x, face.end.y - 30), Vector2(face.size.x, 30)))
	var name := "???" if locked and entry.has("secret") else tr(String(entry.name))
	var size: int = fit_font_size(name, face.size.x - 24.0, 21, 14)
	card.draw_string(UiKit.title_font(), Vector2(12, face.end.y - 30), name, HORIZONTAL_ALIGNMENT_LEFT, face.size.x - 24.0, size, MUTED if locked else WHITE)
	var line: String
	var ink: Color
	if locked:
		line = tr("POR VENCER · HISTÓRIA DIFÍCIL") if entry.has("hard_of") else tr("POR VENCER · MODO HISTÓRIA")
		ink = Color(CORAL, 0.9)
	else:
		line = tr(String(entry.weapon)).to_upper()
		ink = UiKit.SUN_INK
	card.draw_string(UiKit.strong_font(), Vector2(13, face.end.y - 11), line, HORIZONTAL_ALIGNMENT_LEFT, face.size.x - 26.0, 11, ink)
	# The badges: yours in gold, a lock for the ones to beat, the corrupted mark.
	if worn:
		if robot_card_rim == null:
			robot_card_rim = StyleBoxFlat.new()
			robot_card_rim.draw_center = false
			robot_card_rim.set_border_width_all(3)
			robot_card_rim.border_color = SUN
			robot_card_rim.set_corner_radius_all(20)
			robot_card_rim.corner_detail = 8
			robot_card_rim.anti_aliasing = true
		robot_card_rim.draw(card.get_canvas_item(), face)
		var word := tr("EQUIPADO")
		var pill := Rect2(face.position + Vector2(10, 10), Vector2(UiKit.strong_font().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 22.0, 24))
		UiKit.flat(SUN, Color.TRANSPARENT, 12).draw(card.get_canvas_item(), pill)
		card.draw_string(UiKit.strong_font(), pill.position + Vector2(11, 17), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK)
	if locked:
		var c := Vector2(face.end.x - 26, face.position.y + 26)
		card.draw_circle(c, 17, Color(UiKit.NIGHT, 0.85))
		card.draw_arc(c + Vector2(0, -3), 6.0, PI, TAU, 16, MUTED, 2.5, true)
		UiKit.flat(MUTED, Color.TRANSPARENT, 3).draw(card.get_canvas_item(), Rect2(c + Vector2(-8, -2), Vector2(16, 12)))
	elif entry.has("hard_of") and not entry.has("secret"):      # (o IMPERADOR é o que se livrou da corrupção)
		var word := tr("CORROMPIDO")
		var w: float = UiKit.strong_font().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 18.0
		var tag := Rect2(Vector2(face.end.x - w - 10, face.position.y + 10), Vector2(w, 22))
		UiKit.flat(CORAL, Color.TRANSPARENT, 11).draw(card.get_canvas_item(), tag)
		card.draw_string(UiKit.strong_font(), tag.position + Vector2(9, 15), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, WHITE)

func prepare_unlock_notice() -> void:
	if is_instance_valid(unlock_notice): return
	var layer = CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	unlock_notice = preload("res://scripts/ui/unlock_notice.gd").new()
	unlock_notice.painter = self
	layer.add_child(unlock_notice)

func announce_unlock(names: Array) -> void:
	prepare_unlock_notice()
	for item_name in names:
		for index in range(Skins.CATALOG.size()):
			if Skins.CATALOG[index].name == item_name:
				unlock_notice.enqueue({"kind": "skin", "id": index, "name": item_name})
				break

func announce_look(item_name: String, color: String) -> void:
	prepare_unlock_notice()
	unlock_notice.enqueue({"kind": "look", "id": "", "name": item_name, "color": color})

func announce_power(id: String, item_name: String) -> void:
	prepare_unlock_notice()
	unlock_notice.enqueue({"kind": "power", "id": id, "name": item_name})

func announce_affordable(id: String, item_name: String, price: int) -> void:
	# The wallet has just reached a power's price: say so, and where to buy it.
	prepare_unlock_notice()
	unlock_notice.enqueue({"kind": "afford", "id": id, "name": item_name, "where": tr("Compra em PODERES · %d tijolos") % price})

func ask_redraw() -> void:
	# Marks the HUD dirty; the repaint happens on the next slot of the redraw clock.
	redraw_asked = true

func _process(dt: float) -> void:
	for t in range(2):
		if wall_health[t] >= 0 and wall_display[t] >= 0:
			var target = float(wall_health[t])
			wall_display[t] = lerpf(wall_display[t], target, 1.0 - exp(-dt * 7.0))
			if wall_delta_time[t] < 1.0 or wall_delta[t] >= 0:
				wall_trail[t] = lerpf(wall_trail[t], target, 1.0 - exp(-dt * 3.5))
			if absf(wall_display[t] - target) > 0.01 or absf(wall_trail[t] - target) > 0.01:
				ask_redraw()
		if wall_delta_time[t] > 0:
			wall_delta_time[t] = maxf(0, wall_delta_time[t] - dt)
			ask_redraw()
	if ready_pulse > 0.0:
		ready_pulse = maxf(0.0, ready_pulse - dt * 5.0)
		ask_redraw()
	if not auto_fire and fire_control == 0 and was_cooling:
		ask_redraw()
	if fire_age < 0.24 or defense_notice_time > 0:
		fire_age += dt
		defense_notice_time = maxf(0.0, defense_notice_time - dt)
		queue_redraw()
	redraw_wait += dt
	if redraw_asked and redraw_wait >= REDRAW_INTERVAL:
		redraw_wait = 0.0
		redraw_asked = false
		queue_redraw()
	for index in range(power_flash.size()):
		if power_flash[index] > 0:
			power_flash[index] = maxf(power_flash[index] - dt, 0)
			queue_redraw()
	if skins_overlay.visible and is_instance_valid(viewer_pilot):
		animate_viewer(dt)
	# The hangar covers the whole screen: drawing the arena underneath it every frame was half
	# of what a weaker phone spent in there.
	var hide_world = skins_overlay.visible or levels_overlay.visible
	if arena_view != null and is_instance_valid(arena_view) and arena_view.visible == hide_world:
		# The stadium is hidden, not the whole 3D of the window: switching the window's 3D
		# off could take the hangar's own viewer with it on a phone.
		arena_view.visible = not hide_world
	if coach_at.x >= 0:
		queue_redraw()
	if powers_overlay != null and powers_overlay.visible:
		demo_clock += dt
		animate_shop(dt)
	elif skins_overlay.visible and skin_ultimate_demo != null:
		demo_clock += dt
		skin_ultimate_demo.queue_redraw()
	# In the lobby the JOGAR key breathes, as in the training room; only the key is redrawn.
	if mode == "menu" and is_instance_valid(campaign_button) and campaign_button.is_visible_in_tree() and not menu_overlay_open():
		campaign_button.queue_redraw()

func show_pause(value: bool) -> void:
	reset_touch()
	pause_overlay.visible = value
	if value:
		UiMotion.enter(pause_panel)
	queue_redraw()

var credits_overlay: ColorRect

const CREDITS_TEXT = """CHARGE ARENA
Jogo, código, robôs, cenários, música e sons: equipa Charge Arena.

Feito com o motor Godot Engine (godotengine.org), licença MIT:
%s

Tipos de letra, licença SIL Open Font License 1.1 (scripts.sil.org/OFL):
- Rubik - Copyright 2015 The Rubik Project Authors
- Lilita One - Copyright 2011 Juan Montoreano

Componentes de terceiros incluídos no Godot Engine:
%s"""

func open_credits() -> void:
	# The licences the engine and the fonts ask to be shown to players.
	if credits_overlay == null:
		credits_overlay = ColorRect.new()
		credits_overlay.color = Color(UiKit.NIGHT, 1.0)
		credits_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sheet_backdrop(credits_overlay)
		add_child(credits_overlay)
		var column = VBoxContainer.new()
		column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		column.offset_left = 20
		column.offset_right = -20
		column.offset_top = 40 + safe_top
		column.offset_bottom = -24 - safe_bottom
		column.add_theme_constant_override("separation", 14)
		credits_overlay.add_child(column)
		var bar = HBoxContainer.new()
		bar.add_theme_constant_override("separation", 14)
		column.add_child(bar)
		var back_key = make_back_button()
		back_key.pressed.connect(func(): credits_overlay.hide())
		bar.add_child(back_key)
		var title = label("CRÉDITOS E LICENÇAS", 32, WHITE, true)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		bar.add_child(title)
		# The text on a card of its own, scrolling under the finger.
		var sheet = PanelContainer.new()
		var box: StyleBoxFlat = UiKit.flat(Color(UiKit.CARD, 0.8), UiKit.CARD_EDGE, 20).duplicate()
		box.set_content_margin_all(16)
		sheet.add_theme_stylebox_override("panel", box)
		sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
		column.add_child(sheet)
		var scroll = ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		sheet.add_child(scroll)
		var parts: Array = []
		for info in Engine.get_copyright_info():
			parts.append("- " + String(info.get("name", "")))
		var body = label(CREDITS_TEXT % [Engine.get_license_text(), "\n".join(parts)], 14, Color(WHITE, 0.85))
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(body)
		var close = make_button("FECHAR", true)
		close.pressed.connect(func(): credits_overlay.hide())
		column.add_child(close)
	move_child(credits_overlay, -1)
	credits_overlay.show()
	if credits_overlay.get_child_count() > 0 and credits_overlay.get_child(0) is Control:
		UiMotion.enter(credits_overlay.get_child(0))

func make_button(text: String, primary: bool) -> Button:
	# 72 px: a big, easy thumb target on a phone, and it still reads well on a monitor.
	var b = Button.new()
	b.text = text
	b.custom_minimum_size.y = 72
	b.add_theme_font_override("font", font_title)
	b.add_theme_font_size_override("font_size", 24)
	paint_button(b, primary)
	return b

func paint_button(b: Button, primary: bool) -> void:
	UiKit.paint_key(b, "primary" if primary else "secondary")

func label(text: String, font_size: int, color: Color, bold: bool = false) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_font_override("font", (font_title if font_size >= 18 else font_bold) if bold else font)
	l.add_theme_color_override("font_color", color)
	return l

func build_menu() -> void:
	menu = PanelContainer.new()
	# Your panel in the training room: the dark plate, a rim in your cyan and the stripe on top.
	menu.add_theme_stylebox_override("panel", UiKit.panel_style(Color(UiKit.PANEL, 0.97), Color(UiKit.CYAN, 0.42), 22))
	menu.draw.connect(func():
		menu.draw_rect(Rect2(Vector2(18, 0), Vector2(menu.size.x - 36, 5)), UiKit.CYAN))
	add_child(menu)
	var list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 13)
	menu.add_child(list)
	# The dock: a line of news, the AI level, then the mode and one big PLAY key, low on the
	# screen where the thumb already rests. Everything else lives in the lobby around it.
	lobby = preload("res://scripts/ui/lobby.gd").new()
	lobby.hud = self
	menu_status = label(MENU_HINT, 13, MUTED)
	menu_status.clip_text = true
	menu_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	list.add_child(menu_status)
	# The level strip: which level the campaign plays, stepped with the two round keys.
	level_strip = HBoxContainer.new()
	level_strip.add_theme_constant_override("separation", 8)
	list.add_child(level_strip)
	for step in [-1, 1]:
		var arrow = make_button("‹" if step < 0 else "›", false)
		arrow.custom_minimum_size = Vector2(56, 52)
		arrow.focus_mode = Control.FOCUS_NONE
		arrow.add_theme_font_size_override("font_size", 30)
		arrow.pressed.connect(func(): menu_level_changed.emit(step))
		level_strip.add_child(arrow)
		if step < 0:
			level_label = Control.new()
			level_label.custom_minimum_size = Vector2(0, 52)
			level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			level_label.draw.connect(draw_level_strip)
			level_strip.add_child(level_label)
	var level_row = HBoxContainer.new()
	level_row.add_theme_constant_override("separation", 6)
	# A dificuldade da IA está nas OPÇÕES (JOGO · Idioma e IA); a fila fica escondida.
	level_row.visible = false
	list.add_child(level_row)
	var level_caption = label("IA", 15, UiKit.SUN, true)
	level_caption.custom_minimum_size.x = 30
	level_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	level_row.add_child(level_caption)
	var levels = ButtonGroup.new()
	for level in range(GameSettings.DIFFICULTIES.size()):
		var pick = make_button(GameSettings.DIFFICULTIES[level], false)
		pick.custom_minimum_size.y = 56
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.toggle_mode = true
		pick.button_group = levels
		pick.focus_mode = Control.FOCUS_NONE
		pick.add_theme_font_size_override("font_size", 19)
		# The chosen level is a mint key sunk into its lip; the others stand up.
		var chosen: Dictionary = UiKit.key_styles("toggle")
		pick.add_theme_stylebox_override("pressed", chosen.pressed)
		pick.add_theme_stylebox_override("hover_pressed", chosen.pressed)
		pick.add_theme_color_override("font_pressed_color", INK)
		pick.add_theme_color_override("font_hover_pressed_color", INK)
		pick.pressed.connect(func(): difficulty_changed.emit(level))
		level_row.add_child(pick)
		difficulty_buttons.append(pick)
	var play_row = HBoxContainer.new()
	play_row.add_theme_constant_override("separation", 12)
	list.add_child(play_row)
	# O menu inicial: JOGAR (o mapa de Voltara, onde cada sítio tem o seu modo), HANGAR e
	# OPÇÕES. O cartão do modo fica escondido (os modos estão no mapa).
	play_row.add_child(lobby.build_mode_card())
	lobby.mode_card.visible = false
	campaign_button = make_button("JOGAR", true)
	campaign_button.custom_minimum_size = Vector2(220, 104)
	campaign_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	campaign_button.add_theme_font_size_override("font_size", 40)
	# The training room's key: the sun face on its lip, breathing while the lobby waits.
	campaign_button.draw.connect(func():
		if mode == "menu":
			UiKit.halo(campaign_button, Rect2(Vector2.ZERO, campaign_button.size), Time.get_ticks_msec() / 1000.0))
	play_row.add_child(campaign_button)
	campaign_button.pressed.connect(open_world)
	var side_row = HBoxContainer.new()
	side_row.add_theme_constant_override("separation", 12)
	list.add_child(side_row)
	hangar_key = make_button("HANGAR", false)
	options_key = make_button("OPÇÕES", false)
	for key in [hangar_key, options_key]:
		key.custom_minimum_size = Vector2(0, 72)
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key.add_theme_font_size_override("font_size", 24)
		side_row.add_child(key)
	hangar_key.pressed.connect(open_skins)
	options_key.pressed.connect(open_video)
	# Nas versões de teste, a versão à vista: vê-se logo se o APK novo entrou.
	var version := String(ProjectSettings.get_setting("application/config/version", ""))
	if version != "" and OS.has_feature("open_test"):
		var tag := Label.new()
		tag.name = "Version"
		tag.text = "v" + version
		tag.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.add_theme_font_size_override("font_size", 15)
		tag.add_theme_color_override("font_color", Color(WHITE, 0.75))
		list.add_child(tag)
	add_child(lobby)
	skins_button = lobby.rail_keys.hangar
	powers_button = lobby.rail_keys.powers
	quick_button = lobby.sheet_cards.quick

func draw_level_strip() -> void:
	if campaign_state == null:
		return
	var c: Control = level_label
	var level: Dictionary = Campaign.LEVELS[menu_level]
	var visible_levels = Campaign.menu_levels()
	var open = campaign_state.is_unlocked(menu_level)
	var done = campaign_state.is_completed(menu_level)
	UiKit.box(c, Rect2(Vector2.ZERO, c.size), UiKit.FIELD, UiKit.CARD_EDGE)
	var tag = tr("NÍVEL %02d / %02d") % [visible_levels.find(menu_level) + 1, visible_levels.size()]
	c.draw_string(font_bold, Vector2(14, 21), tr(tag), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, SUN if done else (CYAN if open else CORAL))
	var name = tr(String(level.name)).to_upper() + ("" if open else tr("  ·  BLOQUEADO"))
	c.draw_string(font_title, Vector2(14, 42), tr(name), HORIZONTAL_ALIGNMENT_LEFT, c.size.x - 28, 18, WHITE if open else MUTED)
	if done:
		c.draw_string(font_bold, Vector2(c.size.x - 70, 21), tr("✓ VENCIDO"), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, SUN)

## JOGAR: o mapa de Voltara em ecrã inteiro (main.gd junta a História e abre-o).
func open_world() -> void:
	bosses_requested.emit()

func play_chosen_mode() -> void:
	match lobby.mode_id:
		"castle_siege":
			get_tree().change_scene_to_file("res://scenes/castle_siege/castle_siege.tscn")
		"quick":
			open_map_picker()
		"bosses":
			bosses_requested.emit()
		"marathon":
			marathon_requested.emit()
		"ranked":
			open_ranked()
		"pvp":
			open_pvp()
		_:
			open_world()

func build_map_picker() -> void:
	# Before quick play: the five worlds as tiles along the bottom, the chosen one flying
	# past behind them (the arena camera tours it), its name on top, then JOGAR.
	map_overlay = Control.new()
	map_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(map_overlay)
	map_overlay.hide()
	# The stage over the map: drag to turn and tilt, pinch to zoom.
	var stage = Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_STOP
	stage.gui_input.connect(map_stage_input)
	map_overlay.add_child(stage)
	map_title = label("", 34, WHITE, true)
	map_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_title.add_theme_color_override("font_outline_color", UiKit.NIGHT)
	map_title.add_theme_constant_override("outline_size", 10)
	map_overlay.add_child(map_title)
	map_panel = PanelContainer.new()
	sheet_style(map_panel, SUN)
	map_overlay.add_child(map_panel)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	map_panel.add_child(column)
	column.add_child(label("ESCOLHE O MAPA", 26, WHITE, true))
	var strip = ScrollContainer.new()
	strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	strip.custom_minimum_size.y = 188
	column.add_child(strip)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	strip.add_child(row)
	for world in ArenaTheme.WORLDS:
		var tile = Button.new()
		tile.custom_minimum_size = Vector2(220, 176)
		tile.focus_mode = Control.FOCUS_NONE
		row.add_child(tile)
		var picture = TextureRect.new()
		picture.texture = world_picture(world)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.position = Vector2(7, 7)
		picture.size = Vector2(206, 128)
		tile.add_child(picture)
		var name = label(String(ArenaTheme.theme(world).name).to_upper().replace("ARENA ", ""), 12, WHITE, true)
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name.position = Vector2(4, 138)
		name.size = Vector2(212, 34)
		tile.add_child(name)
		tile.pressed.connect(func(): pick_world(world))
		map_tiles[world] = tile
	var buttons = HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	column.add_child(buttons)
	var back_button = make_button("VOLTAR", false)
	back_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_button.custom_minimum_size.y = 58
	back_button.pressed.connect(close_map_picker)
	buttons.add_child(back_button)
	var play_button = make_button("JOGAR", true)
	play_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_button.custom_minimum_size.y = 58
	play_button.pressed.connect(func(): map_chosen.emit(chosen_world))
	buttons.add_child(play_button)

func map_stage_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: map_zoomed.emit(0.9)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: map_zoomed.emit(1.1)
	if event is InputEventScreenTouch:
		if event.pressed:
			map_touches[event.index] = event.position
		else:
			map_touches.erase(event.index)
		map_pinch = touch_span(map_touches)
		return
	if event is InputEventScreenDrag:
		map_touches[event.index] = event.position
		if map_touches.size() >= 2:
			var span = touch_span(map_touches)
			if map_pinch > 1.0 and span > 1.0:
				map_zoomed.emit(map_pinch / span)
			map_pinch = span
		return
	if event is InputEventMagnifyGesture:
		map_zoomed.emit(1.0 / event.factor)
		return
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and map_touches.size() < 2:
		map_orbited.emit(event.relative.x, event.relative.y)

func touch_span(touches: Dictionary) -> float:
	if touches.size() < 2:
		return 0.0
	var points = touches.values()
	return (points[0] as Vector2).distance_to(points[1])

func open_map_picker() -> void:
	reset_touch()
	lobby.hide()
	menu.hide()
	map_overlay.show()
	UiMotion.enter(map_panel)
	layout()
	pick_world(chosen_world)

func close_map_picker() -> void:
	map_overlay.hide()
	lobby.show()
	menu.show()
	layout()
	map_picker_closed.emit()

func pick_world(world: String) -> void:
	chosen_world = world
	map_title.text = String(ArenaTheme.theme(world).name).to_upper()
	for key in map_tiles:
		var chosen: bool = key == world
		var tile: Button = map_tiles[key]
		for state in ["normal", "hover", "pressed"]:
			tile.add_theme_stylebox_override(state, style(UiKit.CARD_HI if chosen else UiKit.CARD, SUN if chosen else UiKit.PANEL_EDGE, 16))
	map_previewed.emit(world)

func build_pvp_menu() -> void:
	# Three tabs, one question each: play a friend on the same Wi-Fi, play the AI, or play
	# online. Each page shows only what that choice needs, in the order it is done.
	pvp_overlay = ColorRect.new()
	pvp_overlay.color = Color(UiKit.NIGHT, 0.93)
	pvp_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(pvp_overlay)
	pvp_panel = PanelContainer.new()
	sheet_backdrop(pvp_overlay)
	sheet_style(pvp_panel, CORAL)
	pvp_overlay.add_child(pvp_panel)
	var list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 14)
	pvp_panel.add_child(list)
	var bar = HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	list.add_child(bar)
	var back_key = make_back_button()
	back_key.pressed.connect(close_pvp)
	bar.add_child(back_key)
	var titles = VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -2)
	bar.add_child(titles)
	titles.add_child(label("PvP", 38, WHITE, true))
	titles.add_child(label("Joga contra outra pessoa ou contra a IA.", 15, MUTED))
	# Three big cards instead of tabs: a picture and a line for each way to play.
	var tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	list.add_child(tabs)
	var pages: Array = []
	var tab_buttons: Array = []
	var show_page = func(index: int):
		for k in range(pages.size()):
			pages[k].visible = k == index
			tab_buttons[k].set_meta("on", k == index)
			tab_buttons[k].queue_redraw()
		UiMotion.enter(pages[index])
	var cards := [["wifi", "AMIGO · WI-FI", "Na mesma rede"], ["ai", "CONTRA A IA", "Duelo e 3 contra 3"], ["online", "ONLINE", "Pelo servidor"]]
	for info in cards:
		var tab = Button.new()
		tab.focus_mode = Control.FOCUS_NONE
		tab.custom_minimum_size = Vector2(0, 148)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			tab.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		tab.draw.connect(func(): draw_pvp_card(tab, String(info[0]), String(info[1]), String(info[2])))
		tabs.add_child(tab)
		tab_buttons.append(tab)
	for _card in cards:
		var page = VBoxContainer.new()
		page.add_theme_constant_override("separation", 12)
		list.add_child(page)
		pages.append(page)
	for k in range(tab_buttons.size()):
		var index = k
		tab_buttons[k].pressed.connect(func(): show_page.call(index))
	# 1. A friend on the same Wi-Fi: one creates, the other joins with the IP shown.
	var wifi: VBoxContainer = pages[0]
	wifi.add_child(pvp_note("Os dois telemóveis na mesma rede Wi-Fi e com esta versão do jogo."))
	wifi.add_child(pvp_step("1", "Um de vocês cria a partida e vê o seu IP no ecrã."))
	var host = make_button("CRIAR PARTIDA", true)
	host.custom_minimum_size.y = 64
	wifi.add_child(host)
	host.pressed.connect(func(): close_pvp(); host_requested.emit())
	wifi.add_child(pvp_step("2", "O outro escreve esse IP aqui e entra."))
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	wifi.add_child(row)
	ip = LineEdit.new()
	ip.placeholder_text = "IP (ex.: 192.168.1.20)"
	ip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ip.custom_minimum_size = Vector2(210, 60)
	ip.add_theme_stylebox_override("normal", style(UiKit.FIELD, UiKit.CARD_EDGE))
	ip.add_theme_color_override("font_color", WHITE)
	ip.add_theme_font_size_override("font_size", 18)
	row.add_child(ip)
	var join = make_button("ENTRAR", false)
	join.custom_minimum_size = Vector2(140, 60)
	row.add_child(join)
	join.pressed.connect(func(): close_pvp(); join_requested.emit(ip.text.strip_edges()))
	wifi.add_child(pvp_step("3", "A partida começa quando os dois estiverem ligados."))
	# 2. Against the AI: the colosseum duel, and the 3 v 3 arena in the LAB build.
	var ai: VBoxContainer = pages[1]
	var duel = make_button("COLISEU · 1 CONTRA 1", true)
	duel.custom_minimum_size.y = 64
	ai.add_child(duel)
	ai.add_child(pvp_note("Um duelo contra a IA na arena do PvP."))
	duel.pressed.connect(func(): close_pvp(); pvp_ai_requested.emit())
	if OS.has_feature("open_test") or OS.has_feature("editor"):
		var squad_play = make_button("3 CONTRA 3 · JOGAR", true)
		squad_play.custom_minimum_size.y = 64
		ai.add_child(squad_play)
		ai.add_child(pvp_note("Tu e duas IA contra três IA, num estádio cheio."))
		squad_play.pressed.connect(func(): close_pvp(); squad_requested.emit(false))
		var squad = make_button("3 CONTRA 3 · VER", false)
		squad.custom_minimum_size.y = 60
		ai.add_child(squad)
		ai.add_child(pvp_note("Seis IA jogam umas contra as outras; tu assistes."))
		squad.pressed.connect(func(): close_pvp(); squad_requested.emit(true))
	# 3. Online, through the game's server.
	var online: VBoxContainer = pages[2]
	var online_ready = Online.available()
	var server_addr = Online.server_address()
	var server_status_text = ("Ligado a: %s:%d" % [server_addr.host, server_addr.port]) if online_ready else "Servidor online ainda não configurado."
	var online_status_label = pvp_note(server_status_text if online_ready else "Joga online: insere o IP do servidor ou usa 127.0.0.1 para testar localmente.")
	online.add_child(online_status_label)

	var srv_row = HBoxContainer.new()
	srv_row.add_theme_constant_override("separation", 8)
	online.add_child(srv_row)
	var srv_input = LineEdit.new()
	srv_input.placeholder_text = "IP do servidor (ex.: 127.0.0.1)"
	srv_input.text = String(server_addr.host) if String(server_addr.host) != "" else ""
	srv_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	srv_input.custom_minimum_size = Vector2(180, 50)
	srv_input.add_theme_stylebox_override("normal", style(UiKit.FIELD, UiKit.CARD_EDGE))
	srv_input.add_theme_color_override("font_color", WHITE)
	srv_input.add_theme_font_size_override("font_size", 16)
	srv_row.add_child(srv_input)

	var srv_btn = make_button("LIGAR IP", false)
	srv_btn.custom_minimum_size = Vector2(110, 50)
	srv_row.add_child(srv_btn)

	var quick = make_button("PARTIDA RÁPIDA ONLINE", true)
	quick.custom_minimum_size.y = 64
	quick.disabled = not online_ready
	online.add_child(quick)
	quick.pressed.connect(func(): close_pvp(); online_requested.emit(""))
	var make_room = make_button("CRIAR SALA PARA UM AMIGO", false)
	make_room.custom_minimum_size.y = 56
	make_room.disabled = not online_ready
	online.add_child(make_room)
	make_room.pressed.connect(func(): close_pvp(); online_requested.emit(Online.NEW_ROOM))
	var room_row = HBoxContainer.new()
	room_row.add_theme_constant_override("separation", 8)
	online.add_child(room_row)
	room_code = LineEdit.new()
	room_code.placeholder_text = "Código da sala"
	room_code.max_length = Online.CODE_LENGTH
	room_code.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_code.custom_minimum_size = Vector2(150, 56)
	room_code.add_theme_stylebox_override("normal", style(UiKit.FIELD, UiKit.CARD_EDGE))
	room_code.add_theme_color_override("font_color", WHITE)
	room_code.add_theme_font_size_override("font_size", 18)
	room_code.editable = online_ready
	room_row.add_child(room_code)
	var enter_room = make_button("ENTRAR NA SALA", false)
	enter_room.custom_minimum_size.y = 56
	enter_room.disabled = not online_ready
	room_row.add_child(enter_room)
	enter_room.pressed.connect(func():
		var code = Online.clean_code(room_code.text)
		if code.length() == Online.CODE_LENGTH:
			close_pvp()
			online_requested.emit(code))

	srv_btn.pressed.connect(func():
		var target_ip = srv_input.text.strip_edges()
		if target_ip == "":
			target_ip = "127.0.0.1"
			srv_input.text = target_ip
		Online.save_custom_server(target_ip)
		var fresh_ready = Online.available()
		quick.disabled = not fresh_ready
		make_room.disabled = not fresh_ready
		room_code.editable = fresh_ready
		enter_room.disabled = not fresh_ready
		var fresh_addr = Online.server_address()
		online_status_label.text = "Ligado a: %s:%d" % [fresh_addr.host, fresh_addr.port]
	)
	var leave = make_button("VOLTAR", false)
	list.add_child(leave)
	leave.pressed.connect(close_pvp)
	show_page.call(0)
	pvp_overlay.hide()

## A way to play PvP as a big card: its picture drawn on a plate, the name and a line; the
## chosen one lit with the gold rim.
func draw_pvp_card(card: Button, kind: String, title: String, line: String) -> void:
	var on: bool = card.get_meta("on", false)
	var sink: float = 3.0 if card.button_pressed else 0.0
	var face := Rect2(Vector2(0, sink), Vector2(card.size.x, card.size.y - 6.0))
	var tone: Color = CYAN if kind == "wifi" else (CORAL if kind == "ai" else SUN)
	UiKit.flat(UiKit.LIP, Color.TRANSPARENT, 18).draw(card.get_canvas_item(), Rect2(Vector2(0, 6), face.size))
	UiKit.flat(UiKit.CARD_HI if on else UiKit.CARD, SUN if on else Color(tone, 0.4), 18).draw(card.get_canvas_item(), face)
	var c := Vector2(face.get_center().x, face.position.y + face.size.y * 0.34)
	UiKit.glow(card, c, 60.0, tone, 0.04 if on else 0.02)
	var ink: Color = tone if on else Color(tone, 0.75)
	match kind:
		"wifi":
			for i in range(3):
				var r := 10.0 + i * 9.0
				card.draw_arc(c + Vector2(0, 14), r, -PI * 0.78, -PI * 0.22, 16, ink, 4.0, true)
			card.draw_circle(c + Vector2(0, 14), 4.5, ink)
		"ai":
			UiKit.flat(ink, Color.TRANSPARENT, 7).draw(card.get_canvas_item(), Rect2(c + Vector2(-20, -16), Vector2(40, 32)))
			UiKit.flat(UiKit.INK, Color.TRANSPARENT, 5).draw(card.get_canvas_item(), Rect2(c + Vector2(-15, -11), Vector2(30, 22)))
			card.draw_circle(c + Vector2(-6, 0), 3.5, ink)
			card.draw_circle(c + Vector2(6, 0), 3.5, ink)
			card.draw_line(c + Vector2(0, -16), c + Vector2(0, -24), ink, 3.0, true)
			card.draw_circle(c + Vector2(0, -26), 3.5, SUN)
		_:
			card.draw_arc(c, 20.0, 0.0, TAU, 32, ink, 3.5, true)
			card.draw_set_transform(c, 0.0, Vector2(0.45, 1.0))
			card.draw_arc(Vector2.ZERO, 20.0, 0.0, TAU, 32, ink, 3.5 / 0.45 * 0.5, true)
			card.draw_set_transform(Vector2.ZERO)
			card.draw_line(c + Vector2(-20, 0), c + Vector2(20, 0), ink, 3.0, true)
	var name := tr(title)
	var size: int = fit_font_size(name, face.size.x - 12.0, 18, 11)
	var w: float = font_title.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var title_y: float = face.position.y + face.size.y * 0.7
	card.draw_string(font_title, Vector2((face.size.x - w) * 0.5, title_y), name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, WHITE if on else Color(WHITE, 0.8))
	var sub := tr(line)
	var sub_size: int = fit_font_size(sub, face.size.x - 12.0, 12, 9)
	var sw: float = font_bold.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_size).x
	card.draw_string(font_bold, Vector2((face.size.x - sw) * 0.5, title_y + 21.0), sub, HORIZONTAL_ALIGNMENT_LEFT, face.size.x - 8.0, sub_size, MUTED)

func pvp_note(text: String) -> Label:
	var note = label(text, 15, MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 400
	return note

func pvp_step(number: String, text: String) -> Control:
	# A numbered step: a gold disc with the number, then the instruction.
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var disc = label(number, 18, UiKit.INK, true)
	disc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	disc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	disc.custom_minimum_size = Vector2(34, 34)
	var badge = PanelContainer.new()
	badge.add_theme_stylebox_override("panel", style(SUN, SUN))
	badge.add_child(disc)
	row.add_child(badge)
	var text_label = label(text, 16, WHITE)
	text_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_label.custom_minimum_size.x = 340
	row.add_child(text_label)
	return row

const RankedScreen = preload("res://scripts/ui/ranked_screen.gd")

## O ecrã do RANQUEADO (feito na primeira vez): o emblema, o escalão e os botões.
func ensure_ranked_screen() -> void:
	if ranked_screen == null and ranked != null:
		ranked_screen = RankedScreen.new()
		add_child(ranked_screen)
		ranked_screen.setup(self, ranked)
		ranked_screen.play_offline.connect(func(): ranked_play_requested.emit())
		ranked_screen.sound.connect(func(name: String): ranked_sound.emit(name))

func open_ranked() -> void:
	ensure_ranked_screen()
	if ranked_screen != null:
		ranked_screen.open()

## O que uma ranqueada mudou, numa linha (para o ecrã dos resultados).
func rank_event_text(change: Dictionary) -> String:
	ensure_ranked_screen()
	return ranked_screen.event_text(change) if ranked_screen != null else ""

## Depois de uma ranqueada: uma subida ou descida de escalão abre o ecrã com a animação do emblema.
func show_rank_change(change: Dictionary) -> void:
	if ranked == null:
		return
	if String(change.get("event", "")) in ["promoted", "demoted"]:
		ensure_ranked_screen()
		# Primeiro a VITÓRIA (ou a DERROTA) no meio do ecrã; depois o emblema a transformar-se.
		await get_tree().create_timer(2.4).timeout
		if ranked_screen != null:
			ranked_screen.celebrate(change)

func open_pvp() -> void:
	reset_touch()
	pvp_overlay.show()
	UiMotion.enter(pvp_panel)

func close_pvp() -> void:
	pvp_overlay.hide()

func build_powers_menu() -> void:
	# The shop: the chosen power big at the top (spin it with a finger, tap it to flip it), a
	# three-step lesson of how it works (charge, tap, effect), the buttons, then every power.
	powers_overlay = ColorRect.new()
	powers_overlay.color = Color(UiKit.NIGHT, 0.94)
	powers_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(powers_overlay)
	powers_panel = PanelContainer.new()
	sheet_backdrop(powers_overlay)
	sheet_style(powers_panel, SUN)
	powers_overlay.add_child(powers_panel)
	var list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	powers_panel.add_child(list)
	var header = HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	list.add_child(header)
	var back_key = make_back_button()
	back_key.pressed.connect(close_powers)
	header.add_child(back_key)
	var titles = VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(titles)
	titles.add_child(label("PODERES", 36, WHITE, true))
	titles.add_child(label("Compra com os tijolos que destruíres e leva dois para a partida.", 14, MUTED))
	# The wallet: a gold chip with the brick and the balance, big.
	powers_wallet = label("", 24, UiKit.SUN_INK, true)
	powers_wallet.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	powers_wallet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var chip: StyleBoxFlat = UiKit.flat(Color(UiKit.SUN, 0.12), Color(UiKit.SUN, 0.7), 24).duplicate()
	chip.content_margin_left = 50
	chip.content_margin_right = 18
	chip.content_margin_top = 8
	chip.content_margin_bottom = 8
	powers_wallet.add_theme_stylebox_override("normal", chip)
	powers_wallet.draw.connect(func(): lobby.brick_glyph(powers_wallet, Vector2(26, powers_wallet.size.y * 0.5 + 2), 1.0))
	header.add_child(powers_wallet)
	# The chosen power, big, next to its name, numbers and story.
	# The backpack: the two powers you take into a match, big, on top.
	list.add_child(label("A TUA MOCHILA", 14, SUN, true))
	power_backpack = Control.new()
	power_backpack.custom_minimum_size = Vector2(0, 96)
	power_backpack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	power_backpack.draw.connect(draw_power_backpack)
	list.add_child(power_backpack)
	# The kinds, three keys a thumb wide.
	var kinds = HBoxContainer.new()
	kinds.add_theme_constant_override("separation", 8)
	list.add_child(kinds)
	var group = ButtonGroup.new()
	var chosen: Dictionary = UiKit.key_styles("toggle")
	for i in range(POWER_KINDS.size()):
		var tab = make_button(["TODOS", "ATAQUE", "DEFESA"][i], false)
		tab.toggle_mode = true
		tab.button_group = group
		tab.focus_mode = Control.FOCUS_NONE
		tab.custom_minimum_size.y = 54
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.add_theme_font_size_override("font_size", 15)
		tab.add_theme_stylebox_override("pressed", chosen.pressed)
		tab.add_theme_stylebox_override("hover_pressed", chosen.pressed)
		tab.add_theme_color_override("font_pressed_color", INK)
		tab.add_theme_color_override("font_hover_pressed_color", INK)
		tab.pressed.connect(func(): set_power_filter(i))
		kinds.add_child(tab)
		power_tabs.append(tab)
	power_tabs[0].button_pressed = true
	# The sheet of one power, over a shade, rising from the bottom.
	power_sheet_shade = ColorRect.new()
	power_sheet_shade.color = Color(UiKit.NIGHT, 0.7)
	power_sheet_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	power_sheet_shade.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed:
			close_power_sheet())
	power_sheet_shade.hide()
	powers_overlay.add_child(power_sheet_shade)
	power_sheet = PanelContainer.new()
	sheet_style(power_sheet, SUN)
	power_sheet.hide()
	powers_overlay.add_child(power_sheet)
	var sheet_list = VBoxContainer.new()
	sheet_list.add_theme_constant_override("separation", 10)
	power_sheet.add_child(sheet_list)
	var hero_row = HBoxContainer.new()
	hero_row.add_theme_constant_override("separation", 12)
	sheet_list.add_child(hero_row)
	power_hero = Control.new()
	power_hero.custom_minimum_size = Vector2(200, 200)
	power_hero.mouse_filter = Control.MOUSE_FILTER_STOP
	power_hero.draw.connect(draw_power_hero)
	power_hero.gui_input.connect(hero_input)
	hero_row.add_child(power_hero)
	var info = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	hero_row.add_child(info)
	power_hero_name = label("", 30, WHITE, true)
	info.add_child(power_hero_name)
	power_hero_stats = label("", 13, Color("d9822b"), true)
	info.add_child(power_hero_stats)
	powers_detail = label("", 15, MUTED)
	powers_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	powers_detail.custom_minimum_size = Vector2(300, 40)
	info.add_child(powers_detail)
	# A round X in the corner closes the sheet (as does a tap outside it).
	var shut = make_back_button()
	shut.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for d in shut.draw.get_connections():
		shut.draw.disconnect(d.callable)
	shut.draw.connect(func():
		var c := Vector2(shut.size.x * 0.5, (shut.size.y - 6.0) * 0.5 + (3.0 if shut.button_pressed else 0.0))
		shut.draw_line(c + Vector2(-9, -9), c + Vector2(9, 9), WHITE, 5.0, true)
		shut.draw_line(c + Vector2(9, -9), c + Vector2(-9, 9), WHITE, 5.0, true))
	shut.pressed.connect(close_power_sheet)
	hero_row.add_child(shut)
	# How it works: a tap on the panel moves on to the next step.
	power_demo = Control.new()
	power_demo.clip_contents = true
	power_demo.custom_minimum_size = Vector2(600, 196)
	power_demo.mouse_filter = Control.MOUSE_FILTER_STOP
	power_demo.draw.connect(draw_power_demo)
	power_demo.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			tutorial_step = (tutorial_step + 1) % TUTORIAL_STEPS.size()
			step_clock = 0.0
			demo_clock = 0.0)
	sheet_list.add_child(power_demo)
	# A grid and not a row: four buttons at this type size do not fit across a phone, and
	# the panel used to grow wider than the screen to hold them.
	power_actions = GridContainer.new()
	power_actions.columns = 4
	power_actions.add_theme_constant_override("h_separation", 8)
	power_actions.add_theme_constant_override("v_separation", 8)
	power_actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var actions = power_actions
	sheet_list.add_child(actions)
	power_buy = make_button("COMPRAR", true)
	power_buy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	power_buy.add_theme_stylebox_override("disabled", style(UiKit.FIELD, UiKit.CARD_EDGE))
	power_buy.add_theme_color_override("font_disabled_color", MUTED)
	power_buy.pressed.connect(func(): power_bought.emit(String(shop_entries()[shop_index].id)))
	power_buy.custom_minimum_size.y = 72
	power_buy.add_theme_font_size_override("font_size", 26)
	sheet_list.add_child(power_buy)
	sheet_list.move_child(power_buy, actions.get_index())
	for slot in range(Powers.KIT_SIZE):
		var equip = make_button(tr("SLOT %d") % (slot + 1), false)
		equip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		equip.add_theme_stylebox_override("disabled", style(UiKit.FIELD, UiKit.CARD_EDGE))
		equip.add_theme_color_override("font_disabled_color", MUTED)
		equip.pressed.connect(func():
			power_equipped.emit(slot, String(shop_entries()[shop_index].id))
			hero_pop = 1.0)
		actions.add_child(equip)
		power_slot_buttons.append(equip)
	var leave = make_button("FECHAR", false)
	leave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leave.pressed.connect(close_power_sheet)
	leave.hide()
	actions.add_child(leave)
	# Fourteen cards do not fit a phone screen, so the grid scrolls inside the panel.
	shop_scroll = ScrollContainer.new()
	shop_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shop_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shop_scroll.custom_minimum_size.y = 240
	list.add_child(shop_scroll)
	var grid = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	shop_scroll.add_child(grid)
	for index in range(shop_entries().size()):
		var card = Button.new()
		card.custom_minimum_size = Vector2(190, 200)
		card.focus_mode = Control.FOCUS_NONE
		card.add_theme_stylebox_override("hover", style(UiKit.CARD_HI, UiKit.PANEL_EDGE, 16))
		card.add_theme_stylebox_override("pressed", style(UiKit.CARD_HI, SUN, 16))
		grid.add_child(card)
		var face = Control.new()
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.draw.connect(func(): draw_power_tile(face, index))
		card.add_child(face)
		card.pressed.connect(func():
			preview_power(index)
			open_power_sheet())
		power_cards.append(card)
	powers_overlay.hide()

# --- the shop's show piece and lesson ------------------------------------------------------
const TUTORIAL_STEPS = ["CARREGA", "TOCA", "EFEITO"]
const STEP_TIME = [2.8, 2.0, 3.2]
var power_hero: Control
var power_hero_name: Label
var power_hero_stats: Label
var shop_scroll: ScrollContainer
var tutorial_step = 0
var step_clock = 0.0
var hero_clock = 0.0
var hero_spin = 0.0
var hero_spin_speed = 0.0
var hero_pop = 0.0
var hero_party = 0.0
var hero_dragging = false
var shop_owned_seen: Array = []

func animate_shop(dt: float) -> void:
	hero_clock += dt
	step_clock += dt
	if step_clock >= STEP_TIME[tutorial_step]:
		step_clock = 0.0
		tutorial_step = (tutorial_step + 1) % TUTORIAL_STEPS.size()
		demo_clock = 0.0
	if not hero_dragging:
		hero_spin += hero_spin_speed * dt
		hero_spin_speed *= exp(-2.4 * dt)
		if absf(hero_spin_speed) < 1.2:
			# Settles face up again, like a coin coming to rest.
			hero_spin = lerpf(hero_spin, roundf(hero_spin / TAU) * TAU, 1.0 - exp(-6.0 * dt))
	hero_pop = maxf(hero_pop - dt * 2.2, 0.0)
	hero_party = maxf(hero_party - dt * 0.8, 0.0)
	power_hero.queue_redraw()
	power_demo.queue_redraw()
	# The gold dots of what can be bought breathe.
	if Engine.get_process_frames() % 3 == 0:
		for card in power_cards:
			if card.visible:
				card.get_child(0).queue_redraw()

func hero_input(event: InputEvent) -> void:
	# Drag to spin the coin, tap to flip it.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			hero_dragging = true
			hero_spin_speed = 0.0
		else:
			hero_dragging = false
			if absf(hero_spin_speed) < 0.5:
				hero_spin_speed = 16.0
				hero_pop = 1.0
	elif event is InputEventMouseMotion and hero_dragging:
		hero_spin += event.relative.x * 0.03
		hero_spin_speed = event.relative.x * 1.6

func draw_power_hero() -> void:
	var c: Control = power_hero
	var entry: Dictionary = shop_entries()[shop_index]
	var id = String(entry.id)
	var color = Color(entry.color)
	var owned: bool = power_shop != null and power_shop.is_owned(id)
	var center = c.size * 0.5
	var r = minf(c.size.x, c.size.y) * 0.4
	var bob = sin(hero_clock * 2.2) * 4.0
	# A soft pool of the power's colour behind it, and its shadow on the floor.
	c.draw_circle(center, r * 1.18, Color(color, 0.12 + 0.06 * sin(hero_clock * 3.0)), true, -1, smooth)
	c.draw_set_transform(center + Vector2(0, r + 12), 0.0, Vector2(1.0, 0.22))
	c.draw_circle(Vector2.ZERO, r * (0.78 - bob * 0.01), Color(INK, 0.4), true, -1, smooth)
	c.draw_set_transform(Vector2.ZERO)
	if hero_party > 0:
		# Just bought: rays and flying bricks round the coin.
		for i in range(12):
			var angle = i * TAU / 12.0 + hero_clock * 0.8
			var reach = r * (1.1 + (1.0 - hero_party) * 0.7)
			var from = center + Vector2(cos(angle), sin(angle)) * r * 0.9
			c.draw_line(from, center + Vector2(cos(angle), sin(angle)) * reach, Color(UiKit.SUN, hero_party), 4.0, smooth)
		for i in range(8):
			var angle = i * TAU / 8.0 + 0.4
			var at = center + Vector2(cos(angle), sin(angle)) * r * (1.0 + (1.0 - hero_party) * 1.1)
			c.draw_rect(Rect2(at - Vector2(7, 4), Vector2(14, 8)), Color(color, hero_party), true)
	var scale_value = 1.0 + 0.16 * sin(hero_pop * PI)
	var flip = cos(hero_spin)
	c.draw_set_transform(center + Vector2(0, bob - 4), 0.0, Vector2(maxf(absf(flip), 0.04) * scale_value, scale_value))
	var art = power_texture(id)
	if flip >= 0 and art != null:
		c.draw_texture_rect(art, Rect2(-r, -r, r * 2, r * 2), false, Color(1, 1, 1, 1.0 if owned else 0.6))
	else:
		# The back of the coin: its colour and a brass ring.
		c.draw_circle(Vector2.ZERO, r * 0.9, color.darkened(0.15), true, -1, smooth)
		c.draw_arc(Vector2.ZERO, r * 0.78, 0, TAU, 48, Color(UiKit.SUN, 0.8), 4.0, smooth)
	c.draw_set_transform(Vector2.ZERO)
	if not owned:
		# A padlock on the corner until it is bought.
		var lock = center + Vector2(r * 0.72, r * 0.62)
		c.draw_circle(lock, 17, UiKit.PANEL, true, -1, smooth)
		c.draw_arc(lock + Vector2(0, -4), 6, PI, TAU, 12, INK, 3.0, smooth)
		c.draw_rect(Rect2(lock + Vector2(-8, -3), Vector2(16, 12)), INK, true)
	centered_on(c, "arrasta para rodar", Vector2(center.x, c.size.y - 4), 10, Color(MUTED, 0.7))

func shop_entries() -> Array:
	# Only what is actually for sale. The ultimates used to be listed here too, with a
	# "comes with the skin" label, and every visit ended in the same question: why can I
	# not buy these. They live in the skins panel, next to the skin that brings them.
	return Powers.CATALOG

func sync_powers(shop) -> void:
	power_shop = shop
	refresh_powers()
	refresh_news()

func preview_power(index: int) -> void:
	shop_index = clampi(index, 0, shop_entries().size() - 1)
	# Each power starts its lesson from the top, and the coin flips in.
	demo_clock = 0.0
	step_clock = 0.0
	tutorial_step = 0
	hero_spin_speed = 14.0
	hero_pop = 1.0
	refresh_powers()

func refresh_powers() -> void:
	if power_shop == null or powers_wallet == null:
		return
	var entry: Dictionary = shop_entries()[shop_index]
	var ultimate: bool = Powers.is_ultimate(String(entry.id))
	var owned: bool = ultimate or power_shop.is_owned(entry.id)
	powers_wallet.text = str(power_shop.bricks)
	power_hero_name.text = tr(String(entry.name))
	power_hero_stats.text = tr("%s  ·  CARGA %d TIJOLOS  ·  RECARGA %d s") % [tr(String(entry.kind)).to_upper(), entry.charge, entry.wait]
	powers_detail.text = tr(String(entry.about)).replace("**", "")
	# Bought just now: the coin celebrates.
	if owned and not shop_owned_seen.has(entry.id) and shop_owned_seen.size() > 0:
		hero_party = 1.0
		hero_pop = 1.0
		hero_spin_speed = 22.0
	shop_owned_seen = power_shop.owned.duplicate()
	power_buy.text = tr("VEM COM A SKIN") if ultimate else ("COMPRADO" if owned else tr("COMPRAR · %d TIJOLOS") % entry.price)
	power_buy.disabled = ultimate or owned or not power_shop.can_buy(entry.id)
	for slot in range(power_slot_buttons.size()):
		var button: Button = power_slot_buttons[slot]
		var here: bool = power_shop.kit[slot] == entry.id
		button.text = "EQUIPADO" if here else tr("SLOT %d") % (slot + 1)
		button.disabled = ultimate or here or not owned
	for index in range(power_cards.size()):
		var card: Button = power_cards[index]
		card.add_theme_stylebox_override("normal", style(UiKit.CARD_HI if index == shop_index else UiKit.CARD, SUN if index == shop_index else UiKit.CARD_EDGE, 16))
		card.get_child(0).queue_redraw()
	if power_backpack != null:
		power_backpack.queue_redraw()

func draw_power_card(canvas: Control, index: int) -> void:
	# A ceramic tile: brass medallion with the sigil, the name, a type pill and the state.
	var entry: Dictionary = shop_entries()[index]
	var color = Color(entry.color)
	var ultimate: bool = Powers.is_ultimate(String(entry.id))
	var owned: bool = ultimate or (power_shop != null and power_shop.is_owned(entry.id))
	var slot: int = power_shop.kit.find(entry.id) if power_shop != null else -1
	var medallion = Vector2(40, canvas.size.y * 0.5)
	var art = power_texture(String(entry.id))
	if art != null:
		# The Blender coin, a little bigger on the chosen card.
		var r = 32.0 if index == shop_index else 29.0
		canvas.draw_texture_rect(art, Rect2(medallion - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1, 1, 1, 1.0 if owned else 0.5))
	else:
		power_icon(String(entry.id), medallion, color if owned else Color(color, 0.42), canvas)
	var left = 76.0
	canvas.draw_string(font_bold, Vector2(left, medallion.y - 14), tr(String(entry.short)), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, WHITE if owned else Color(WHITE, 0.55))
	# Type pill in the family colour: coral attacks, jade defends.
	var attack: bool = entry.kind == "ataque"
	var pill_color = BRASS if ultimate else (CORAL if attack else CYAN)
	var pill_text = tr(String(entry.kind)).to_upper()
	var pill_width = font_bold.get_string_size(pill_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 14
	var pill = Rect2(Vector2(left, medallion.y + 1), Vector2(pill_width, 15))
	canvas.draw_style_box(style(Color(pill_color, 0.16), Color(pill_color, 0.5), 7), pill)
	canvas.draw_string(font_bold, pill.position + Vector2(7, 11), tr(pill_text), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, pill_color)
	charge_glyph(canvas, Vector2(left + pill_width + 12, medallion.y + 8), entry.charge, Color(BRASS, 0.95 if owned else 0.5))
	# Bottom line: where it sits in the kit, or what it costs.
	var status = tr("NO SLOT %d") % (slot + 1) if slot >= 0 else (tr("NA MOCHILA") if owned else tr("%d TIJOLOS") % entry.price)
	var status_color = SUN if slot >= 0 else (CYAN if owned else MUTED)
	if ultimate:
		status = tr("SLOT 3 · %s") % skin_with_ultimate(String(entry.id))
		status_color = BRASS
	canvas.draw_string(font_bold, Vector2(left, medallion.y + 32), tr(status), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, status_color)
	if slot >= 0:
		canvas.draw_line(Vector2(left, medallion.y + 37), Vector2(left + 54, medallion.y + 37), Color(SUN, 0.5), 1.2, smooth)

func skin_with_ultimate(id: String) -> String:
	for skin in Skins.CATALOG:
		if skin.ultimate == id:
			return String(skin.name)
	return "SKIN"

func charge_glyph(canvas: CanvasItem, at: Vector2, charge: int, color: Color) -> void:
	# A small brass bolt and the number of bricks it takes to charge.
	var bolt = PackedVector2Array([at + Vector2(2, -8), at + Vector2(-3, -1), at + Vector2(0.5, -1), at + Vector2(-2, 6), at + Vector2(3, -1), at + Vector2(-0.5, -1)])
	canvas.draw_colored_polygon(bolt, color)
	canvas.draw_string(font_bold, at + Vector2(7, 4), tr(str(charge)), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, color)

const DEMO_LOOP = 3.2

func demo_ball(c: CanvasItem, at: Vector2, color: Color, size: float = 5.0) -> void:
	c.draw_circle(at + Vector2(0, 2), size, Color(INK, 0.5), true, -1, smooth)
	c.draw_circle(at, size, color, true, -1, smooth)
	c.draw_circle(at, size * 0.45, Color(WHITE, 0.85), true, -1, smooth)

func demo_brick_at(area: Rect2, y: float, index: int) -> Vector2:
	# Where the nth brick of a demonstration row stands, so a drawn shot can aim at one.
	return Vector2(area.position.x + 28 + index * (area.size.x - 56) / 8.0, y)

func demo_bricks(c: CanvasItem, area: Rect2, team: Color, y: float, gone: Array = []) -> void:
	for i in range(9):
		if gone.has(i):
			continue
		var at = Vector2(area.position.x + 28 + i * (area.size.x - 56) / 8.0, y)
		c.draw_rect(Rect2(at - Vector2(13, 7), Vector2(26, 14)), team, true)
		c.draw_rect(Rect2(at - Vector2(13, 7), Vector2(26, 3)), Color(WHITE, 0.35), true)

func demo_pilot(c: CanvasItem, at: Vector2, team: Color, dazed: bool = false) -> void:
	c.draw_circle(at, 11, CERAMIC, true, -1, smooth)
	c.draw_rect(Rect2(at - Vector2(7, 2), Vector2(14, 5)), INK, true)
	c.draw_arc(at, 15, 0, TAU, 24, Color(team, 0.75), 2.0, smooth)
	if dazed:
		for i in range(3):
			var angle = demo_clock * 3.0 + i * TAU / 3.0
			var star = at + Vector2(cos(angle), sin(angle) * 0.4) * 19 - Vector2(0, 16)
			c.draw_line(star - Vector2(3, 0), star + Vector2(3, 0), SUN, 2.0, smooth)
			c.draw_line(star - Vector2(0, 3), star + Vector2(0, 3), SUN, 2.0, smooth)

func demo_brick_row(area: Rect2, index: int, top: bool) -> Vector2:
	var y = area.position.y + 50 if top else area.end.y - 56
	return Vector2(area.position.x + 28 + index * (area.size.x - 56) / 8.0, y)

func draw_power_demo() -> void:
	# The lesson, in three steps: bricks charge the key, a tap fires it, then what it does.
	var id = String(shop_entries()[shop_index].id)
	match tutorial_step:
		0:
			draw_lesson_charge(power_demo, id)
		1:
			draw_lesson_tap(power_demo, id)
		_:
			draw_demo(power_demo, id)
	draw_lesson_steps(power_demo, id)

func draw_lesson_steps(c: Control, id: String) -> void:
	var entry: Dictionary = Powers.entry(id)
	var color = Color(entry.color)
	var x = 14.0
	for step in range(TUTORIAL_STEPS.size()):
		var text = "%d  %s" % [step + 1, tr(TUTORIAL_STEPS[step])]
		var width = font_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 18
		var pill = Rect2(Vector2(x, 10), Vector2(width, 22))
		var on = step == tutorial_step
		c.draw_style_box(style(color if on else Color(UiKit.PANEL, 0.9), Color(color, 0.8) if on else UiKit.CARD_EDGE, 11), pill)
		if on:
			# The step's own clock runs along the bottom of its pill.
			var run = clampf(step_clock / STEP_TIME[step], 0, 1)
			c.draw_line(pill.position + Vector2(8, 19), pill.position + Vector2(8 + (width - 16) * run, 19), Color(INK, 0.45), 2.0, smooth)
		c.draw_string(font_bold, pill.position + Vector2(9, 15), tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, INK if on else MUTED)
		x += width + 6
	var captions = [tr("Parte %d tijolos do rival e o botão enche") % int(entry.charge), tr("Brilhou? Toca no botão!"), tr("%s em ação") % tr(String(entry.name))]
	c.draw_string(font_bold, Vector2(x + 8, 26), tr(captions[tutorial_step]), HORIZONTAL_ALIGNMENT_LEFT, c.size.x - x - 22, 12, WHITE)
	c.draw_string(font_bold, Vector2(c.size.x - 118, c.size.y - 10), tr("toca para avançar"), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(MUTED, 0.7))

func draw_lesson_key(c: Control, center: Vector2, r: float, id: String, fill: float, ready: bool, pressed: bool) -> void:
	# A power key as the match shows it: the ring fills with the charge, lit when ready.
	var color = Color(Powers.entry(id).color)
	var sink = 3.0 if pressed else 0.0
	if ready:
		c.draw_circle(center, r + 8 + sin(hero_clock * 8.0) * 3.0, Color(color, 0.28), true, -1, smooth)
	c.draw_circle(center + Vector2(0, 4), r, Color(UiKit.LIP, 0.75), true, -1, smooth)
	c.draw_circle(center + Vector2(0, sink), r, Color(UiKit.PANEL, 0.97), true, -1, smooth)
	c.draw_circle(center + Vector2(0, sink), r - 7, color if ready else color.lerp(UiKit.PANEL, 0.7), true, -1, smooth)
	if fill > 0 and not ready:
		c.draw_arc(center + Vector2(0, sink), r - 3, -PI * 0.5, -PI * 0.5 + TAU * clampf(fill, 0, 1), 48, color, 4.0, smooth)
	var art = power_texture(id)
	if art != null:
		var k = r * 0.62
		c.draw_texture_rect(art, Rect2(center + Vector2(0, sink) - Vector2(k, k), Vector2(k, k) * 2.0), false, Color.WHITE if ready else Color(0.6, 0.62, 0.7, 0.85))

func draw_lesson_charge(c: Control, id: String) -> void:
	var entry: Dictionary = Powers.entry(id)
	var color = Color(entry.color)
	var frame = Rect2(Vector2.ZERO, c.size)
	c.draw_style_box(style(Color(UiKit.FIELD, 0.96), UiKit.CARD_EDGE, 14), frame)
	var area = frame.grow(-12)
	var charge = int(entry.charge)
	var shots = mini(charge, 9)
	var u = clampf(step_clock / (STEP_TIME[0] * 0.85), 0, 1)
	var broken = int(u * shots)
	var order = [4, 3, 5, 2, 6, 1, 7, 0, 8]
	var enemy_y = area.position.y + 50
	var pilot = Vector2(area.get_center().x - 40, area.end.y - 16)
	demo_bricks(c, area, CORAL, enemy_y, order.slice(0, broken))
	demo_pilot(c, pilot, CYAN)
	if broken < shots:
		var target = demo_brick_at(area, enemy_y, order[broken])
		demo_ball(c, pilot.lerp(target, fmod(u * shots, 1.0)), Color(WHITE, 0.95), 5.0)
	var counted = charge if broken >= shots else int(round(float(broken) / shots * charge))
	var key = Vector2(area.end.x - 46, area.end.y - 42)
	draw_lesson_key(c, key, 32, id, float(counted) / charge, counted >= charge, false)
	centered_on(c, "PRONTO" if counted >= charge else "%d/%d" % [counted, charge], key + Vector2(0, 46), 12, SUN if counted >= charge else WHITE)

func draw_lesson_tap(c: Control, id: String) -> void:
	var frame = Rect2(Vector2.ZERO, c.size)
	c.draw_style_box(style(Color(UiKit.FIELD, 0.96), UiKit.CARD_EDGE, 14), frame)
	var t = clampf(step_clock / STEP_TIME[1], 0, 1)
	var key = c.size * Vector2(0.5, 0.56)
	var pressed = t > 0.42 and t < 0.6
	draw_lesson_key(c, key, 46, id, 1.0, true, pressed)
	if t > 0.42:
		var wave = clampf((t - 0.42) / 0.5, 0, 1)
		c.draw_arc(key, 50 + wave * 60, 0, TAU, 48, Color(Color(Powers.entry(id).color), 1.0 - wave), 4.0, smooth)
	# A finger comes in from the corner, taps, and leaves.
	var rest = key + Vector2(150, 90)
	var touch = key + Vector2(8, 12)
	var reach = smoothstep(0.0, 0.42, t) - smoothstep(0.62, 1.0, t)
	var tip = rest.lerp(touch, reach) + (Vector2(0, 3) if pressed else Vector2.ZERO)
	c.draw_line(tip + Vector2(6, 10), tip + Vector2(40, 64), Color(INK, 0.35), 26.0, smooth)
	c.draw_line(tip, tip + Vector2(34, 54), CERAMIC, 22.0, smooth)
	c.draw_circle(tip, 11, CERAMIC, true, -1, smooth)
	c.draw_circle(tip + Vector2(-1, -2), 5, Color(WHITE, 0.6), true, -1, smooth)

func draw_demo(panel: Control, id: String) -> void:
	# A little top-down rehearsal of a power, looping every few seconds.
	var entry: Dictionary = Powers.entry(id)
	var color = Color(entry.color) if not entry.is_empty() else Color(MUTED, 0.6)
	var frame = Rect2(Vector2.ZERO, panel.size)
	panel.draw_style_box(style(Color(UiKit.FIELD, 0.96), UiKit.CARD_EDGE, 14), frame)
	var area = frame.grow(-12)
	panel.draw_arc(area.get_center(), 26, 0, TAU, 40, Color(CERAMIC, 0.07), 1.2, smooth)
	var enemy_y = area.position.y + 50
	var mine_y = area.end.y - 56
	var my_pilot = Vector2(area.get_center().x, area.end.y - 16)
	var their_pilot = Vector2(area.get_center().x, area.position.y + 16)
	var u = fmod(demo_clock, DEMO_LOOP) / DEMO_LOOP
	var c: CanvasItem = panel
	if entry.is_empty():
		centered_on(c, "SEM ULTIMATE", area.get_center(), 13, Color(MUTED, 0.8))
		return
	var gone_enemy: Array = []
	var gone_mine: Array = []
	var dazed = false
	# Every demonstration is drawn back to front: bricks, then the action over them.
	match id:
		"blast":
			if u > 0.62:
				gone_enemy = [3, 4, 5]
			demo_bricks(c, area, CORAL, enemy_y, gone_enemy)
			demo_bricks(c, area, CYAN, mine_y)
			if u <= 0.6:
				demo_ball(c, my_pilot.lerp(demo_brick_row(area, 4, true), u / 0.6), color, 6.0)
			else:
				var blast = (u - 0.6) / 0.4
				c.draw_arc(demo_brick_row(area, 4, smooth), 10 + blast * 52, 0, TAU, 40, Color(color, 1.0 - blast), 3.0, true)
		"rapid":
			if u > 0.75:
				gone_enemy = [4]
			demo_bricks(c, area, CORAL, enemy_y, gone_enemy)
			demo_bricks(c, area, CYAN, mine_y)
			for round_index in range(10):
				var launched = u - round_index * 0.055
				if launched <= 0 or launched > 0.62:
					continue
				demo_ball(c, my_pilot.lerp(demo_brick_row(area, 4, true), launched / 0.62), color, 4.5)
		"air":
			demo_bricks(c, area, CORAL, enemy_y, [1, 4, 7] if u > 0.72 else [])
			demo_bricks(c, area, CYAN, mine_y)
			for pellet in range(5):
				var target = demo_brick_row(area, pellet * 2, true)
				demo_ball(c, my_pilot.lerp(target, minf(u / 0.7, 1.0)), color, 5.0)
		"ghost":
			demo_bricks(c, area, CORAL, enemy_y, [6] if u > 0.8 else [])
			demo_bricks(c, area, CYAN, mine_y)
			var pillar = Vector2(area.get_center().x + 26, area.get_center().y)
			c.draw_circle(pillar, 17, Color(CERAMIC, 0.5), true, -1, smooth)
			c.draw_arc(pillar, 17, 0, TAU, 28, Color(BRASS, 0.8), 1.6, smooth)
			demo_ball(c, my_pilot.lerp(demo_brick_row(area, 6, true), minf(u / 0.8, 1.0)), color, 5.5)
		"laser":
			var reach = minf(u / 0.25, 1.0)
			var beam_end = my_pilot.lerp(Vector2(demo_brick_row(area, 4, true).x, area.position.y + 6), reach)
			var bitten = int(clampf((u - 0.3) / 0.18, 0, 3))
			demo_bricks(c, area, CORAL, enemy_y, [4] if bitten >= 2 else [])
			demo_bricks(c, area, CYAN, mine_y)
			c.draw_line(my_pilot, beam_end, Color(color, 0.35), 12.0, smooth)
			c.draw_line(my_pilot, beam_end, color, 4.0, smooth)
			if u > 0.3:
				c.draw_circle(demo_brick_row(area, 4, smooth), 8 + sin(demo_clock * 22) * 3, Color(color, 0.5), true, -1, true)
		"rebuild":
			var back = int(clampf(u / 0.7 * 4, 0, 4))
			var missing = [1, 3, 5, 7].slice(back)
			demo_bricks(c, area, CORAL, enemy_y)
			demo_bricks(c, area, CYAN, mine_y, missing)
			for i in range(4):
				var slot = [1, 3, 5, 7][i]
				if i < back and u < 0.85:
					var age = clampf(u - i * 0.175, 0, 0.3) / 0.3
					c.draw_arc(demo_brick_row(area, slot, false), 8 + age * 16, 0, TAU, 28, Color(color, 1.0 - age), 2.4, smooth)
		"mirror":
			demo_bricks(c, area, CORAL, enemy_y, [2] if u > 0.9 else [])
			demo_bricks(c, area, CYAN, mine_y)
			# The cape over your own bricks, then the shot going home twice as fast.
			for i in range(9):
				var lid = demo_brick_row(area, i, false)
				c.draw_rect(Rect2(lid - Vector2(14, 12), Vector2(28, 4)), Color(color, 0.85), true)
				c.draw_rect(Rect2(lid - Vector2(14, 9), Vector2(28, 18)), Color(color, 0.16), true)
			var contact = demo_brick_row(area, 4, false) - Vector2(0, 12)
			if u <= 0.45:
				demo_ball(c, their_pilot.lerp(contact, u / 0.45), CORAL, 5.0)
			else:
				var back_home = minf((u - 0.45) / 0.4, 1.0)
				demo_ball(c, contact.lerp(demo_brick_row(area, 2, true), back_home), Color("d2ad73"), 6.0)
		"walls":
			demo_bricks(c, area, CORAL, enemy_y)
			demo_bricks(c, area, CYAN, mine_y)
			var rise = clampf(minf(u / 0.18, (1.0 - u) / 0.18), 0.0, 1.0)
			for slot in range(3):
				var base = Vector2(area.position.x + area.size.x * (0.22 + slot * 0.28), mine_y - 16)
				var height = 26.0 * rise
				c.draw_rect(Rect2(base - Vector2(46, height), Vector2(92, height)), CERAMIC, true)
				if height > 3:
					c.draw_rect(Rect2(base - Vector2(46, height), Vector2(92, 3)), color, true)
			# One shot rebounds off a slab, another threads the gap between two.
			var bounce_at = Vector2(area.position.x + area.size.x * 0.22, mine_y - 44)
			if u <= 0.5:
				demo_ball(c, their_pilot.lerp(bounce_at, u / 0.5), CORAL, 5.0)
			else:
				demo_ball(c, bounce_at.lerp(their_pilot + Vector2(40, 0), (u - 0.5) / 0.5), CORAL, 5.0)
			var gap = Vector2(area.position.x + area.size.x * 0.365, mine_y - 4)
			demo_ball(c, their_pilot.lerp(gap, minf(u / 0.8, 1.0)), Color(CORAL, 0.75), 4.5)
		"sun_ray", "sun_beam":
			var lit = int(clampf((u - 0.25) / 0.2, 0, 3))
			demo_bricks(c, area, CORAL, enemy_y, [3, 4, 5].slice(0, lit))
			demo_bricks(c, area, CYAN, mine_y)
			if u > 0.2:
				# A column so wide it covers four bricks, running past the top edge.
				var beam_x = demo_brick_row(area, 4, true).x
				var fade = clampf((1.0 - u) / 0.3, 0, 1)
				c.draw_rect(Rect2(Vector2(beam_x - 46, frame.position.y - 10), Vector2(92, my_pilot.y - frame.position.y + 10)), Color(color, 0.22 * fade), true)
				c.draw_rect(Rect2(Vector2(beam_x - 26, frame.position.y - 10), Vector2(52, my_pilot.y - frame.position.y + 10)), Color(color, 0.75 * fade), true)
		"meteors":
			var fallen = int(clampf(u / 0.75 * 4, 0, 4))
			demo_bricks(c, area, CORAL, enemy_y, [1, 3, 5, 7].slice(0, fallen))
			demo_bricks(c, area, CYAN, mine_y)
			for i in range(4):
				var land = demo_brick_row(area, [1, 3, 5, 7][i], true)
				var start = land - Vector2(26, 120)
				var travel = clampf((u - i * 0.16) / 0.3, 0, 1)
				if travel <= 0:
					continue
				var rock = Color("ffd76b") if i % 2 == 0 else color
				if travel < 1:
					demo_ball(c, start.lerp(land, travel), rock, 6.0)
					c.draw_line(start.lerp(land, maxf(travel - 0.18, 0)), start.lerp(land, travel), Color(rock, 0.45), 3.0, smooth)
				else:
					c.draw_arc(land, 6 + (u - i * 0.16 - 0.3) * 40, 0, TAU, 24, Color(rock, maxf(0.0, 1.0 - (u - i * 0.16 - 0.3) * 3)), 2.0, smooth)
		"thunder":
			var struck = int(clampf(u / 0.8 * 3, 0, 3))
			demo_bricks(c, area, CORAL, enemy_y, [2, 4, 6].slice(0, struck))
			demo_bricks(c, area, CYAN, mine_y)
			for i in range(3):
				var at = demo_brick_row(area, [2, 4, 6][i], true)
				var age = (u - i * 0.26) / 0.22
				if age < 0 or age > 1:
					continue
				var bolt = PackedVector2Array([Vector2(at.x, frame.position.y + 2), Vector2(at.x - 9, at.y - 34), Vector2(at.x + 6, at.y - 30), Vector2(at.x - 4, at.y)])
				c.draw_polyline(bolt, Color(color, 1.0 - age * 0.4), 3.0, smooth)
				c.draw_arc(at, 10 + age * 18, 0, TAU, 24, Color(color, 1.0 - age), 2.0, smooth)
		"bloom":
			demo_bricks(c, area, CORAL, enemy_y)
			demo_bricks(c, area, CYAN, mine_y)
			for i in range(9):
				var brick = demo_brick_row(area, i, false)
				var age = (u - i * 0.05) / 0.5
				if age < 0 or age > 1:
					continue
				# Grown bricks and a +2 floating away.
				c.draw_rect(Rect2(brick - Vector2(15, 8.5), Vector2(30, 17)), Color(color, 0.5 * (1.0 - age)), true)
				c.draw_arc(brick, 10 + age * 12, 0, TAU, 20, Color(color, 1.0 - age), 2.0, smooth)
				if i % 2 == 0:
					c.draw_string(font_bold, brick + Vector2(-8, -16 - age * 18), "+2", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(color, 1.0 - age))
		"singularity":
			demo_bricks(c, area, CORAL, enemy_y, [2, 3, 4, 5, 6] if u > 0.84 else [])
			demo_bricks(c, area, CYAN, mine_y)
			if u < 0.62:
				# Three waves sweep in from beyond the arena, each one collecting whatever
				# it washes over; the core swells as it eats.
				var draw_in = u / 0.62
				for wave in range(3):
					var span = 1.0 - fmod(draw_in * 3.0 - wave * 0.02, 1.0)
					if span < 0 or span > 1:
						continue
					c.draw_arc(my_pilot, 30 + span * 150.0, 0, TAU, 44, Color(color, 0.7 * (1.0 - span * 0.5)), 2.4, smooth)
				for i in range(5):
					var from = [Vector2(-52, -34), Vector2(40, -18), Vector2(-28, 22), Vector2(48, 28), Vector2(4, -44)][i]
					var caught = clampf((draw_in - i * 0.06) / 0.7, 0, 1)
					demo_ball(c, my_pilot + from * (1.0 - ease(caught, 2.4)), CORAL if i % 2 == 0 else CYAN, 5.0)
				c.draw_circle(my_pilot, 4.0 + draw_in * 6.0, Color(0.02, 0.03, 0.05, 1.0), true, -1, smooth)
				c.draw_arc(my_pilot, 4.5 + draw_in * 6.0, 0, TAU, 26, color, 2.0, smooth)
			else:
				# The release: a wide fan of turbocharged rounds across the whole arena.
				var out = (u - 0.62) / 0.38
				for i in range(13):
					var spread = lerpf(-1.35, 1.35, i / 12.0)
					var course = Vector2(sin(spread), -cos(spread))
					var flying = my_pilot + course * out * 108.0
					c.draw_line(flying - course * 18.0, flying, Color(color, 0.45), 2.4, smooth)
					demo_ball(c, flying, color, 5.5)
				c.draw_arc(my_pilot, out * 70.0, 0, TAU, 36, Color(color, 1.0 - out), 2.8, smooth)
		"sentries":
			var fallen: Array = []
			if u > 0.55:
				fallen = [3, 5]
			if u > 0.8:
				fallen = [2, 3, 5, 6]
			demo_bricks(c, area, CORAL, enemy_y, fallen)
			demo_bricks(c, area, CYAN, mine_y)
			# Two platforms in the middle of the ring, firing up the field.
			for side in [-1, 1]:
				var post = area.get_center() + Vector2(side * 46, 0)
				var arrival = clampf(u / 0.16, 0, 1)
				c.draw_circle(post, 11.0 * arrival, Color(color, 0.25), true, -1, smooth)
				c.draw_circle(post, 7.0 * arrival, color, true, -1, smooth)
				c.draw_circle(post, 3.0 * arrival, Color(INK, 0.8), true, -1, smooth)
				if arrival >= 1:
					# Five pips of health, and a round on its way to the wall.
					for pip in range(Rules.TURRET_LIVES):
						var lost = 1 if side < 0 and u > 0.7 else 0
						c.draw_circle(post + Vector2(-5 + pip * 6, 13), 2.0, Color(color, 0.35 if pip >= Rules.TURRET_LIVES - lost else 1.0), true, -1, smooth)
					var travel = fmod(u * 3.4 + (0.5 if side > 0 else 0.0), 1.0)
					var aim = demo_brick_row(area, 3 if side < 0 else 6, true)
					demo_ball(c, post.lerp(aim, travel), color, 4.5)
					c.draw_line(post, post.lerp(aim, 0.16), Color(color, 0.8), 3.0, smooth)
		"plunder":
			# The two walls trade places: each side slides across to the other.
			var slide = clampf((u - 0.15) / 0.55, 0, 1)
			var mine_at = lerpf(mine_y, enemy_y, slide)
			var theirs_at = lerpf(enemy_y, mine_y, slide)
			demo_bricks(c, area, CORAL, theirs_at, [1, 4, 7])
			demo_bricks(c, area, CYAN, mine_at)
			if slide > 0 and slide < 1:
				c.draw_line(Vector2(area.position.x, area.get_center().y), Vector2(area.end.x, area.get_center().y), Color(color, 0.8), 2.0, smooth)
		"weld":
			# Half the wall comes back up to full as the seam runs across it.
			demo_bricks(c, area, CORAL, enemy_y)
			demo_bricks(c, area, CYAN if u > 0.45 else Color(CYAN, 0.45), mine_y)
			if u > 0.2 and u < 0.75:
				var seam = lerpf(area.position.x + 10, area.end.x - 10, (u - 0.2) / 0.55)
				c.draw_line(Vector2(seam, mine_y - 12), Vector2(seam, mine_y + 12), Color(color, 0.9), 3.0, smooth)
			centered_on(c, "+1 EM CADA TIJOLO TOCADO", Vector2(area.get_center().x, mine_y + 34), 11, color)
		"thorns":
			demo_bricks(c, area, CORAL, enemy_y)
			demo_bricks(c, area, CYAN, mine_y, [4] if u > 0.55 else [])
			var spike_y = mine_y - 16
			for step in range(7):
				var root_x = lerpf(area.position.x + 24, area.end.x - 24, step / 6.0)
				c.draw_polyline(PackedVector2Array([Vector2(root_x - 4, spike_y + 8), Vector2(root_x, spike_y - 6), Vector2(root_x + 4, spike_y + 8)]), Color(color, 0.85), 2.0, smooth)
			if u > 0.55:
				c.draw_circle(their_pilot, 12, Color(color, 0.35), true, -1, smooth)
				centered_on(c, "-1", their_pilot + Vector2(0, -18), 14, color)
		"freeze":
			demo_bricks(c, area, CORAL, enemy_y)
			demo_bricks(c, area, CYAN, mine_y)
			if u > 0.25:
				c.draw_circle(their_pilot, 20, Color(color, 0.22), true, -1, smooth)
				for step in range(3):
					var arm = step * PI / 3.0 + u * 0.6
					var reach = Vector2(cos(arm), sin(arm)) * 15.0
					c.draw_line(their_pilot - reach, their_pilot + reach, Color(color, 0.8), 2.0, smooth)
				centered_on(c, "METADE DA VELOCIDADE · DOBRO DA PAUSA", Vector2(area.get_center().x, enemy_y - 26), 11, color)
		"magnet":
			demo_bricks(c, area, CORAL, enemy_y, [2] if u > 0.82 else [])
			demo_bricks(c, area, CYAN, mine_y)
			# A round that would have missed, bending onto the brick it passes.
			var bend = PackedVector2Array()
			for step in range(13):
				var t = minf(u * 1.25, 1.0) * step / 12.0
				var straight = my_pilot.lerp(Vector2(area.position.x + 34, enemy_y - 14), t)
				var onto = my_pilot.lerp(demo_brick_at(area, enemy_y, 2), t)
				bend.append(straight.lerp(onto, t * t))
			if bend.size() > 1:
				c.draw_polyline(bend, Color(color, 0.9), 2.6, smooth)
		"pierce":
			# One round, straight through three bricks in a line.
			var broken: Array = []
			for step in range(3):
				if u > 0.3 + step * 0.16:
					broken.append(3 + step)
			demo_bricks(c, area, CORAL, enemy_y, broken)
			demo_bricks(c, area, CYAN, mine_y)
			var tip = my_pilot.lerp(Vector2(area.get_center().x + 14, area.position.y + 8), minf(u * 1.4, 1.0))
			c.draw_line(my_pilot, tip, Color(color, 0.85), 2.8, smooth)
			c.draw_circle(tip, 4.0, color, true, -1, smooth)
		"stun":
			demo_bricks(c, area, CORAL, enemy_y)
			demo_bricks(c, area, CYAN, mine_y)
			dazed = u > 0.22
			if u <= 0.22:
				demo_ball(c, their_pilot.lerp(my_pilot, 0.35 + u), CORAL, 5.0)
				demo_ball(c, my_pilot.lerp(their_pilot, 0.2 + u * 1.4), CYAN, 5.0)
			var wave = clampf(u / 0.45, 0, 1)
			if u < 0.5:
				c.draw_arc(my_pilot, 8 + wave * 210, 0, TAU, 64, Color(color, 1.0 - wave), 3.4, smooth)
		"sniper":
			# A fast round straight into the rival pilot, who drops.
			demo_bricks(c, area, CORAL, enemy_y)
			demo_bricks(c, area, CYAN, mine_y)
			var hit = minf(u / 0.3, 1.0)
			c.draw_line(my_pilot, my_pilot.lerp(their_pilot, hit), Color(color, 0.5), 2.0, smooth)
			if u < 0.3:
				demo_ball(c, my_pilot.lerp(their_pilot, hit), color, 5.0)
			dazed = u > 0.3
			if dazed:
				centered_on(c, "-2 · NO CHÃO", their_pilot + Vector2(34, 0), 12, color)
		"cluster":
			var shell_at = my_pilot.lerp(demo_brick_row(area, 4, true), minf(u / 0.45, 1.0))
			demo_bricks(c, area, CORAL, enemy_y, [2, 3, 5, 6] if u > 0.7 else ([4] if u > 0.45 else []))
			demo_bricks(c, area, CYAN, mine_y)
			if u < 0.45:
				demo_ball(c, shell_at, color, 8.0)
			elif u < 0.75:
				for k in range(6):
					var d = Vector2(0, 1).rotated(lerpf(-1.3, 1.3, k / 5.0))
					demo_ball(c, shell_at + d * (u - 0.45) * 160.0 * Vector2(1.6, 0.4), color, 3.5)
		"drain":
			demo_bricks(c, area, CORAL, enemy_y)
			demo_bricks(c, area, CYAN, mine_y)
			c.draw_arc(their_pilot, 22, 0, TAU * clampf(1.0 - u, 0, 1), 32, Color(CORAL, 0.8), 3.0, smooth)
			for k in range(6):
				var t = fmod(u * 2.0 + k / 6.0, 1.0)
				c.draw_circle(their_pilot.lerp(my_pilot, t), 3.0, color, true, -1, smooth)
			centered_on(c, "ULTIMATE INTERROMPIDA", Vector2(area.get_center().x, area.get_center().y), 12, color)
		"ricochet":
			demo_bricks(c, area, CORAL, enemy_y, [8] if u > 0.85 else [])
			demo_bricks(c, area, CYAN, mine_y)
			var path = [my_pilot, Vector2(area.position.x + 14, area.get_center().y + 20), Vector2(area.end.x - 14, area.get_center().y - 10), demo_brick_at(area, enemy_y, 8)]
			var legs = u * 3.0
			var leg = mini(int(legs), 2)
			for k in range(leg + 1):
				var to = path[k + 1] if k < leg else path[k].lerp(path[k + 1], legs - leg)
				c.draw_line(path[k], to, Color(color, 0.8), 2.4, smooth)
		"emp":
			demo_bricks(c, area, CORAL, enemy_y)
			demo_bricks(c, area, CYAN, mine_y)
			if u < 0.4:
				c.draw_rect(Rect2(Vector2(area.position.x + 20, enemy_y + 12), Vector2(area.size.x - 40, 6)), Color(Rules.power_color("mirror"), 0.8), true)
			var pulse = clampf((u - 0.3) / 0.4, 0, 1)
			if u > 0.3 and u < 0.75:
				c.draw_arc(their_pilot, 10 + pulse * 120, 0, TAU, 48, Color(color, 1.0 - pulse), 3.0, smooth)
			if u > 0.45:
				centered_on(c, "ESPELHO DESLIGADO", Vector2(area.get_center().x, area.get_center().y), 12, color)
		"mortar":
			demo_bricks(c, area, CORAL, enemy_y, [4] if u > 0.75 else [])
			demo_bricks(c, area, CYAN, mine_y)
			c.draw_rect(Rect2(Vector2(area.position.x + 30, enemy_y + 14), Vector2(area.size.x - 60, 6)), Color(Rules.power_color("walls"), 0.8), true)
			var t = minf(u / 0.75, 1.0)
			var target = demo_brick_at(area, enemy_y, 4)
			var arc_at = my_pilot.lerp(target, t) + Vector2(0, -sin(t * PI) * 70.0)
			if u < 0.75:
				demo_ball(c, arc_at, color, 6.0)
			else:
				c.draw_arc(target, 10 + (u - 0.75) * 120, 0, TAU, 32, Color(color, 1.0 - (u - 0.75) * 4.0), 3.0, smooth)
		"dome":
			demo_bricks(c, area, CORAL, enemy_y)
			demo_bricks(c, area, CYAN, mine_y)
			c.draw_arc(Vector2(area.get_center().x, mine_y + 14), area.size.x * 0.46, PI, TAU, 48, Color(color, 0.9), 3.0, smooth)
			for k in range(4):
				var fall = fmod(u * 1.4 + k * 0.25, 1.0)
				var x = area.position.x + 40 + k * (area.size.x - 80) / 3.0
				var y = lerpf(area.position.y + 4, mine_y - 40, fall)
				c.draw_circle(Vector2(x, y), 5.0, Rules.power_color("meteors"), true, -1, smooth)
			centered_on(c, "ULTIMATES NÃO PASSAM", Vector2(area.get_center().x, mine_y - 54), 11, color)
		"slow":
			demo_bricks(c, area, CORAL, enemy_y)
			demo_bricks(c, area, CYAN, mine_y)
			var half_y = area.get_center().y
			c.draw_rect(Rect2(Vector2(area.position.x, half_y), Vector2(area.size.x, mine_y - half_y + 10)), Color(color, 0.14), true)
			var rival_ball = u * 2.0 if u < 0.5 else 1.0 + (u - 0.5) * 0.9
			demo_ball(c, their_pilot.lerp(demo_brick_row(area, 4, false), clampf(rival_ball / 1.45, 0, 1)), CORAL, 5.0)
		"sponge":
			demo_bricks(c, area, CORAL, enemy_y)
			demo_bricks(c, area, CYAN, mine_y)
			c.draw_rect(Rect2(Vector2(area.position.x + 20, mine_y - 10), Vector2(area.size.x - 40, 20)), Color(color, 0.22), true)
			for k in range(3):
				var t = fmod(u + k * 0.33, 1.0)
				if t < 0.8:
					demo_ball(c, their_pilot.lerp(demo_brick_row(area, 2 + k * 2, false), t / 0.8), CORAL, 4.5)
				else:
					centered_on(c, "+1", demo_brick_row(area, 2 + k * 2, false) + Vector2(0, -16), 12, color)
		"immune":
			demo_bricks(c, area, CORAL, enemy_y)
			demo_bricks(c, area, CYAN, mine_y)
			c.draw_arc(my_pilot, 20, 0, TAU, 32, Color(color, 0.9), 3.0, smooth)
			if u < 0.5:
				demo_ball(c, their_pilot.lerp(my_pilot, u * 2.0), Rules.power_color("freeze"), 6.0)
			else:
				centered_on(c, "IMUNE", my_pilot + Vector2(40, -6), 12, color)
		_:
			demo_bricks(c, area, CORAL, enemy_y)
			demo_bricks(c, area, CYAN, mine_y)
	demo_pilot(c, their_pilot, CORAL, dazed)
	demo_pilot(c, my_pilot, CYAN)
	c.draw_string(font_bold, Vector2(area.position.x + 4, area.end.y - 2), tr("DEMONSTRAÇÃO"), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(MUTED, 0.75))

func centered_on(c: CanvasItem, text: String, at: Vector2, font_size: int, color: Color) -> void:
	var width = font_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	c.draw_string(font_bold, at - Vector2(width * 0.5, -font_size * 0.35), tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func open_powers() -> void:
	reset_touch()
	# Always on top, also when it is opened from the story or a result screen.
	move_child(powers_overlay, -1)
	powers_overlay.show()
	UiMotion.enter(powers_panel)
	refresh_powers()
	powers_opened.emit()

func close_powers() -> void:
	close_power_sheet()
	powers_overlay.hide()

func open_power_sheet() -> void:
	reset_touch()
	power_sheet_shade.show()
	power_sheet.show()
	layout_power_sheet()
	var rest: float = power_sheet.position.y
	power_sheet.position.y = size.y
	var tween := power_sheet.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(power_sheet, "position:y", rest, 0.28)

func close_power_sheet() -> void:
	power_sheet.hide()
	power_sheet_shade.hide()

func layout_power_sheet() -> void:
	if power_sheet == null:
		return
	var width: float = minf(size.x - 24.0, 680.0)
	# What fits inside: the coin (200), the X (62), the gaps and the plate's margins.
	powers_detail.custom_minimum_size.x = maxf(width - 44.0 - 200.0 - 62.0 - 24.0, 160.0)
	power_demo.custom_minimum_size.x = width - 44.0
	power_sheet.size = Vector2(width, 0)
	power_sheet.size = power_sheet.get_combined_minimum_size().max(Vector2(width, 0))
	power_sheet.position = Vector2((size.x - width) * 0.5, size.y - safe_bottom - power_sheet.size.y - 12.0)

func set_power_filter(index: int) -> void:
	power_filter = index
	if index < power_tabs.size() and not power_tabs[index].button_pressed:
		power_tabs[index].button_pressed = true
	var entries: Array = shop_entries()
	for i in range(power_cards.size()):
		var kind := String(entries[i].kind)
		power_cards[i].visible = index == 0 or kind == POWER_KINDS[index] or (index == 2 and kind != "ataque")
	shop_scroll.scroll_vertical = 0
	UiMotion.cascade(power_cards.filter(func(c): return c.visible).slice(0, 9), 0.0)

## The backpack: the two slots side by side, each with its power's coin and name.
func draw_power_backpack() -> void:
	var c: Control = power_backpack
	if power_shop == null:
		return
	var gap := 10.0
	var w: float = (c.size.x - gap) * 0.5
	for slot in range(2):
		var r := Rect2(Vector2(slot * (w + gap), 0), Vector2(w, c.size.y))
		var id := String(power_shop.kit[slot]) if slot < power_shop.kit.size() else ""
		var entry: Dictionary = Powers.entry(id) if id != "" else {}
		var tone: Color = Color(entry.color) if not entry.is_empty() else MUTED
		UiKit.flat(UiKit.CARD, Color(tone, 0.8), 18).draw(c.get_canvas_item(), r)
		UiKit.glow(c, r.position + Vector2(r.size.y * 0.5, r.size.y * 0.5), r.size.y * 0.6, tone, 0.03)
		var art = power_texture(id) if id != "" else null
		if art != null:
			c.draw_texture_rect(art, Rect2(r.position + Vector2(10, 10), Vector2(r.size.y - 20, r.size.y - 20)), false)
		var left: float = r.position.x + r.size.y + 4.0
		c.draw_string(UiKit.strong_font(), Vector2(left, r.position.y + 32), tr("SLOT %d") % (slot + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, SUN)
		var name := tr(String(entry.get("short", entry.get("name", "VAZIO")))) if not entry.is_empty() else tr("Toca num poder")
		c.draw_string(UiKit.title_font(), Vector2(left, r.position.y + 62), name, HORIZONTAL_ALIGNMENT_LEFT, r.end.x - left - 8, 22, WHITE)

## A square tile of the shop: the power's coin big, its name, and the price or where it is.
func draw_power_tile(canvas: Control, index: int) -> void:
	var entry: Dictionary = shop_entries()[index]
	var color := Color(entry.color)
	var owned: bool = Powers.is_ultimate(String(entry.id)) or (power_shop != null and power_shop.is_owned(entry.id))
	var slot: int = power_shop.kit.find(entry.id) if power_shop != null else -1
	var s: Vector2 = canvas.size
	var face := Rect2(Vector2(3, 3), s - Vector2(6, 6))
	# The power's colour rising from the bottom of the card.
	var deep := Color(color, 0.0)
	var tint := Color(color, 0.32 if owned else 0.14)
	canvas.draw_polygon(PackedVector2Array([face.position, Vector2(face.end.x, face.position.y), face.end, Vector2(face.position.x, face.end.y)]), PackedColorArray([deep, deep, tint, tint]))
	if owned:
		UiKit.flat(Color.TRANSPARENT, Color(color, 0.8), 16).draw(canvas.get_canvas_item(), face)
	UiKit.glow(canvas, Vector2(s.x * 0.5, s.y * 0.38), s.x * 0.42, color, 0.03 if owned else 0.015)
	# The kind in the corner: coral attacks, cyan defends.
	var attack: bool = String(entry.kind) == "ataque"
	var kind := tr(String(entry.kind)).to_upper()
	var kw: float = font_bold.get_string_size(kind, HORIZONTAL_ALIGNMENT_LEFT, -1, 9).x + 12.0
	UiKit.flat(Color(CORAL if attack else CYAN, 0.85), Color.TRANSPARENT, 8).draw(canvas.get_canvas_item(), Rect2(Vector2(8, 8), Vector2(kw, 17)))
	canvas.draw_string(font_bold, Vector2(14, 21), kind, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, WHITE)
	# Can be bought right now: a gold dot that breathes.
	if not owned and power_shop != null and power_shop.can_buy(entry.id):
		var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 300.0)
		canvas.draw_circle(Vector2(s.x - 16, 16), 6.0 + pulse * 2.0, Color(SUN, 0.35))
		canvas.draw_circle(Vector2(s.x - 16, 16), 5.0, SUN)
	var art = power_texture(String(entry.id))
	var r: float = minf(s.x * 0.34, s.y * 0.27)
	var at := Vector2(s.x * 0.5, s.y * 0.38)
	if art != null:
		canvas.draw_texture_rect(art, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1, 1, 1, 1.0 if owned else 0.55))
	else:
		power_icon(String(entry.id), at, color if owned else Color(color, 0.45), canvas)
	var name := tr(String(entry.short))
	var size: int = fit_font_size(name, s.x - 16.0, 17, 11)
	var w: float = font_bold.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	canvas.draw_string(font_bold, Vector2((s.x - w) * 0.5, s.y * 0.74), name, HORIZONTAL_ALIGNMENT_LEFT, -1, size, WHITE if owned else Color(WHITE, 0.6))
	var status := tr("SLOT %d") % (slot + 1) if slot >= 0 else (tr("TEU") if owned else tr("%d TIJOLOS") % entry.price)
	var affordable: bool = power_shop != null and power_shop.can_buy(entry.id)
	var ink: Color = INK if slot >= 0 else (CYAN if owned else (UiKit.SUN_INK if affordable else MUTED))
	var pw: float = font_bold.get_string_size(status, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 20.0
	var pill := Rect2(Vector2((s.x - pw) * 0.5, s.y * 0.8), Vector2(pw, 22))
	UiKit.flat(SUN if slot >= 0 else Color(UiKit.FIELD, 0.9), Color.TRANSPARENT, 11).draw(canvas.get_canvas_item(), pill)
	canvas.draw_string(font_bold, pill.position + Vector2(10, 16), status, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, ink)

func build_levels_menu() -> void:
	# The arenas: a whole screen of its own (the 3D behind is switched off while it is open),
	# one wide card per level with a map of its arena, the challenge, the boss and where you
	# stand with it, in a list that scrolls under the thumb.
	levels_overlay = ColorRect.new()
	levels_overlay.color = Color(UiKit.NIGHT, 1.0)
	levels_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(levels_overlay)
	levels_panel = PanelContainer.new()
	sheet_backdrop(levels_overlay)
	sheet_style(levels_panel, SUN)
	levels_overlay.add_child(levels_panel)
	var list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	levels_panel.add_child(list)
	var header = HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	list.add_child(header)
	var back_key = make_back_button()
	back_key.pressed.connect(close_levels)
	header.add_child(back_key)
	var titles = VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(titles)
	titles.add_child(label("ARENAS", 38, WHITE, true))
	titles.add_child(label("Cada arena tem o seu desafio e o seu boss.", 15, MUTED))
	levels_progress = label("", 15, CYAN, true)
	levels_progress.size_flags_vertical = Control.SIZE_SHRINK_END
	header.add_child(levels_progress)
	levels_scroll = ScrollContainer.new()
	levels_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	levels_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_child(levels_scroll)
	levels_grid = GridContainer.new()
	levels_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	levels_grid.add_theme_constant_override("h_separation", 12)
	levels_grid.add_theme_constant_override("v_separation", 12)
	levels_scroll.add_child(levels_grid)
	for index in Campaign.menu_levels():
		var card = Button.new()
		card.focus_mode = Control.FOCUS_NONE
		card.clip_contents = true
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			card.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		levels_grid.add_child(card)
		var face = Control.new()
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.draw.connect(func(): draw_level_card(face, index))
		card.add_child(face)
		card.pressed.connect(func(): choose_level(index))
		level_cards.append(card)
		# Loaded with the menu: a picture loaded in the middle of a draw comes out blank.
		world_picture(ArenaTheme.id_for(Campaign.LEVELS[index].map))
	var leave = make_button("VOLTAR", false)
	leave.custom_minimum_size.y = 64
	list.add_child(leave)
	leave.pressed.connect(close_levels)
	levels_overlay.hide()

# The colour each arena is painted in on its card, by map id.
const ARENA_TINTS = {"treino": "5fcfb7", "farol": "4f8fe0", "mina": "b0784a", "laboratorio": "8f7ae8", "oficina": "e8a92e",
	"estufa": "5fbf6a", "recife": "ec8a72", "tempestade": "3fa8d8", "observatorio": "7a6fe0", "santuario": "8a4fc4", "coroa": "f0b429"}

func arena_tint(level: Dictionary) -> Color:
	var id = String(level.map.get("id", ""))
	if ARENA_TINTS.has(id):
		return Color(ARENA_TINTS[id])
	return Color.from_hsv(fposmod(float(hash(id) % 360) / 360.0, 1.0), 0.45, 0.85)

func draw_arena_map(canvas: Control, rect: Rect2, level: Dictionary, lit: bool) -> void:
	# A little plan of the arena, seen from above with your goal at the bottom: its outline,
	# the brick banks of both sides, the goals and the obstacles where the map puts them.
	var map: Dictionary = level.map
	var tint = arena_tint(level)
	if not lit:
		tint = tint.lerp(UiKit.EMPTY, 0.7)
	canvas.draw_style_box(style(tint.darkened(0.55), Color.TRANSPARENT, 14), rect)
	var field = rect.grow(-10)
	var outline = String(map.get("outline", "stadium"))
	var pts = PackedVector2Array()
	var c = field.get_center()
	var hw = field.size.x * 0.5
	var hh = field.size.y * 0.5
	var steps = 40
	for i in range(steps):
		var a = TAU * i / steps
		var d = Vector2(cos(a), sin(a))
		var q: Vector2
		match outline:
			"octagon":
				var k = 1.0 / maxf(maxf(absf(d.x), absf(d.y)), (absf(d.x) + absf(d.y)) / 1.35)
				q = d * k
			"colosseum":
				q = d
			"lens":
				q = Vector2(d.x * (0.65 + 0.35 * absf(d.y)), d.y)
			"gorge":
				q = Vector2(d.x * (1.0 - 0.3 * (1.0 - absf(d.y))), d.y)
			_:
				var k = 1.0 / maxf(absf(d.x), absf(d.y))
				q = d * lerpf(k, 1.0, 0.35)
		pts.append(c + Vector2(q.x * hw, q.y * hh))
	canvas.draw_colored_polygon(pts, tint.darkened(0.15))
	var rim = pts.duplicate()
	rim.append(pts[0])
	canvas.draw_polyline(rim, tint.lightened(0.35), 2.0, true)
	# Centre line and circle.
	canvas.draw_line(Vector2(field.position.x + 8, c.y), Vector2(field.end.x - 8, c.y), Color(1, 1, 1, 0.35), 1.5, true)
	canvas.draw_arc(c, hw * 0.28, 0, TAU, 24, Color(1, 1, 1, 0.35), 1.5, true)
	# Brick banks: yours at the bottom, the rival's at the top.
	for side in [1.0, -1.0]:
		var y = c.y + side * hh * 0.62
		var color = CYAN if side > 0 else CORAL
		for i in range(5):
			var x = c.x + (i - 2) * hw * 0.3
			canvas.draw_rect(Rect2(Vector2(x - hw * 0.12, y - 3), Vector2(hw * 0.24, 6)), color if lit else color.lerp(UiKit.EMPTY, 0.6))
		canvas.draw_rect(Rect2(Vector2(c.x - hw * 0.25, c.y + side * hh * 0.86 - 2), Vector2(hw * 0.5, 4)), UiKit.SUN)
	# Obstacles, placed from the map's own field coordinates.
	var sx = hw / Rules.HALF_WIDTH
	var sy = hh / Rules.HALF_LENGTH
	for obstacle in map.get("obstacles", []):
		var at: Vector2 = obstacle.get("center", Vector2.ZERO)
		var p = c + Vector2(at.x * sx, at.y * sy)
		var kind = String(obstacle.get("kind", "fixed"))
		if kind == "orbit":
			canvas.draw_arc(p, float(obstacle.get("travel", 1.0)) * sx, 0, TAU, 24, Color(1, 1, 1, 0.3), 1.2, true)
		elif kind == "slide":
			var travel = float(obstacle.get("travel", 1.0))
			var axis: Vector2 = obstacle.get("axis", Vector2.RIGHT)
			canvas.draw_line(p - axis * travel * sx, p + axis * travel * sx, Color(1, 1, 1, 0.3), 2.0, true)
		UiKit.disc(canvas, p, 3.5, Color("fff4d6"))

func fit_font_size(text: String, width: float, largest: int, smallest: int) -> int:
	var font_size = largest
	while font_size > smallest and font_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		font_size -= 1
	return font_size

var world_art: Dictionary = {}

## The high-resolution picture of a world (art/ui/cards/worlds, tools/render_world_cards.gd),
## loaded once; the old 256 px thumbnail if there is none.
func world_picture(world: String) -> Texture2D:
	if not world_art.has(world):
		var path := "res://art/ui/cards/worlds/%s.png" % world
		if not ResourceLoader.exists(path):
			path = ArenaTheme.WORLD_PICTURE % world
		world_art[world] = load(path) if ResourceLoader.exists(path) else null
	return world_art[world]

## An arena card: its world in high resolution, the level's number and name on a shade, the
## boss in a disc on the corner and where you stand (done, to play, locked).
func draw_level_card(canvas: Control, index: int) -> void:
	var level: Dictionary = Campaign.LEVELS[index]
	var open = campaign_state != null and campaign_state.is_unlocked(index)
	var done = campaign_state != null and campaign_state.is_completed(index)
	var beaten = skins_progress != null and skins_progress.is_unlocked(level.boss)
	var s: Vector2 = canvas.size
	var face := Rect2(Vector2.ZERO, s - Vector2(0, 6))
	var pressed: bool = (canvas.get_parent() as Button).button_pressed
	if pressed:
		face.position.y += 3
	UiKit.flat(UiKit.LIP, Color.TRANSPARENT, 18).draw(canvas.get_canvas_item(), Rect2(Vector2(0, 6), face.size))
	UiKit.flat(UiKit.CARD, Color.TRANSPARENT, 18).draw(canvas.get_canvas_item(), face)
	var tex: Texture2D = world_picture(ArenaTheme.id_for(level.map))
	var light: float = 1.0 if open else 0.35
	UiKit.cover_round(canvas, tex, Rect2(face.position, Vector2(face.size.x, face.size.y * 0.62)), 18.0, 0.5, Color(light, light, light))
	var shade_top: float = face.position.y + face.size.y * 0.42
	var clear := Color(UiKit.CARD, 0.0)
	canvas.draw_polygon(PackedVector2Array([Vector2(0, shade_top), Vector2(s.x, shade_top), Vector2(s.x, face.position.y + face.size.y * 0.63), Vector2(0, face.position.y + face.size.y * 0.63)]), PackedColorArray([clear, clear, UiKit.CARD, UiKit.CARD]))
	var tone: Color = SUN if done else (arena_tint(level) if open else MUTED)
	UiKit.flat(Color.TRANSPARENT, Color(tone, 0.85 if done else 0.45), 18).draw(canvas.get_canvas_item(), face)
	# The number on a pill at the top left.
	var number := tr("NÍVEL %02d") % (Campaign.menu_levels().find(index) + 1)
	var nw: float = font_bold.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 18.0
	UiKit.flat(Color(UiKit.NIGHT, 0.8), Color.TRANSPARENT, 11).draw(canvas.get_canvas_item(), Rect2(face.position + Vector2(10, 10), Vector2(nw, 22)))
	canvas.draw_string(font_bold, face.position + Vector2(19, 26), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, UiKit.SUN_INK if done else WHITE)
	# The boss in a disc that straddles the picture's edge.
	var boss_c := Vector2(s.x - 44, face.position.y + face.size.y * 0.62)
	UiKit.disc(canvas, boss_c, 34, UiKit.FIELD)
	var picture: Texture2D = robot_portrait(level.boss, false)
	if picture != null:
		var tint := Color.WHITE if beaten else Color(CORAL.darkened(0.55), 1.0)
		UiKit.disc_portrait(canvas, picture, boss_c, 34.0, Rect2(boss_c - Vector2(34, 42), Vector2(68, 68)), tint if open else Color(0.45, 0.47, 0.52))
	canvas.draw_arc(boss_c, 35.0, 0.0, TAU, 40, tone, 2.5, true)
	# The words under the picture.
	var x0 := 12.0
	var width: float = boss_c.x - 40.0 - x0
	var name := tr(String(level.name)).to_upper()
	canvas.draw_string(font_title, Vector2(x0, face.position.y + face.size.y * 0.62 + 30), name, HORIZONTAL_ALIGNMENT_LEFT, s.x - 24.0, fit_font_size(name, s.x - 24.0, 21, 13), WHITE if open else MUTED)
	canvas.draw_string(font_bold, Vector2(x0, face.position.y + face.size.y * 0.62 + 50), tr(String(level.tag)), HORIZONTAL_ALIGNMENT_LEFT, s.x - 24.0, 12, UiKit.GOLD if open else MUTED)
	var chip_text: String = tr("✓ CONCLUÍDA") if done else (tr("JOGAR  ▶") if open else tr("BLOQUEADA"))
	var chip_color: Color = SUN if done else (UiKit.MINT if open else UiKit.EMPTY)
	var chip_w: float = font_bold.get_string_size(chip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 22.0
	var chip := Rect2(Vector2(x0, face.end.y - 36), Vector2(chip_w, 26))
	UiKit.flat(chip_color, Color.TRANSPARENT, 13).draw(canvas.get_canvas_item(), chip)
	canvas.draw_string(font_bold, chip.position + Vector2(11, 18), chip_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, UiKit.INK if open or done else MUTED)
	if not open:
		var lc := Vector2(s.x * 0.5, face.position.y + face.size.y * 0.3)
		canvas.draw_circle(lc, 22, Color(UiKit.NIGHT, 0.85))
		canvas.draw_arc(lc + Vector2(0, -4), 7.0, PI, TAU, 16, MUTED, 3.0, true)
		UiKit.flat(MUTED, Color.TRANSPARENT, 3).draw(canvas.get_canvas_item(), Rect2(lc + Vector2(-10, -3), Vector2(20, 14)))

func choose_level(index: int) -> void:
	if campaign_state == null or not campaign_state.is_unlocked(index):
		return
	close_levels()
	level_selected.emit(index)

func sync_menu_level(index: int) -> void:
	menu_level = Campaign.menu_level(index)
	refresh_menu_level()

func refresh_menu_level() -> void:
	campaign_button.add_theme_font_size_override("font_size", 32)
	lobby.refresh()
	show_level_strip()
	queue_redraw()

func menu_overlay_open() -> bool:
	return map_overlay.visible or video_overlay.visible or skins_overlay.visible or pvp_overlay.visible or levels_overlay.visible or powers_overlay.visible or lobby.sheet.visible

func lobby_stage() -> Rect2:
	# Where the lobby shows your pilot: the band between the level's name and the dock on a
	# phone, the room right of the dock on a wide screen.
	if vertical:
		return Rect2(arena_rect.position.x, arena_rect.position.y, arena_rect.size.x, arena_rect.size.y - 84)
	var left = menu.get_rect().end.x + 20
	return Rect2(left, 70, size.x - left - 20, size.y - 190)

func swipe_area() -> Rect2:
	# Portrait: the stadium band above the menu. Landscape: everything right of the panel.
	if vertical:
		return arena_rect
	var left = menu.get_rect().end.x + 20
	return Rect2(left, 0, size.x - left, size.y)

func menu_swipe(event: InputEvent) -> void:
	if menu_overlay_open():
		swipe_start = Vector2.INF
		return
	# A finger or the mouse dragged across the stage turns the pilot as it goes.
	if swipe_start != Vector2.INF and (event is InputEventScreenDrag and event.index == 0 or event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION):
		showroom_spun.emit(event.relative.x * 0.012)
		return
	var pressed: bool
	var at: Vector2
	if event is InputEventScreenTouch and event.index == 0:
		pressed = event.pressed
		at = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.device != InputEvent.DEVICE_ID_EMULATION:
		# A real mouse drags the same way; touch already arrives as a screen touch.
		pressed = event.pressed
		at = event.position
	else:
		return
	if pressed:
		swipe_start = at if swipe_area().has_point(at) else Vector2.INF
	else:
		swipe_start = Vector2.INF

func draw_lobby_backdrop() -> void:
	# The training room's night round the stage: dark behind the profile at the top and behind
	# the dock and the shortcut keys at the bottom, so the plates sit on it instead of floating
	# over the arena. The pilot keeps the light in the middle.
	var night: Color = UiKit.NIGHT
	var clear := Color(night, 0.0)
	var top_h: float = safe_top + 210.0
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, top_h), Vector2(0, top_h)]),
		PackedColorArray([Color(night, 0.82), Color(night, 0.82), clear, clear]))
	var from_y: float = menu.position.y - (180.0 if vertical else 120.0)
	draw_polygon(PackedVector2Array([Vector2(0, from_y), Vector2(size.x, from_y), Vector2(size.x, size.y), Vector2(0, size.y)]),
		PackedColorArray([clear, clear, Color(night, 0.95), Color(night, 0.95)]))

func draw_menu_level() -> void:
	# The lobby's stage is your pilot; the words under it say who it is.
	var stage = lobby_stage()
	var pilot_skin: int = skins_progress.selected if skins_progress != null else 0
	var entry: Dictionary = Skins.CATALOG[clampi(pilot_skin, 0, Skins.CATALOG.size() - 1)]
	var x = stage.get_center().x
	centered(String(entry.name), Vector2(x, stage.end.y + 36), 44, WHITE, true, 10, Color(UiKit.NIGHT, 0.9))
	var tagline = tr(String(entry.get("weapon", ""))).to_upper()
	centered(tr("PILOTO EQUIPADO") + ("  ·  " + tagline if tagline != "" else ""), Vector2(x, stage.end.y + 62), 13, UiKit.SUN_INK, true, 5, Color(UiKit.NIGHT, 0.85))

func open_levels() -> void:
	reset_touch()
	levels_overlay.show()
	UiMotion.enter(levels_panel)
	UiMotion.cascade(level_cards, 0.08)
	for card in level_cards:
		card.get_child(0).queue_redraw()

func close_levels() -> void:
	levels_overlay.hide()

func sync_campaign(campaign) -> void:
	campaign_state = campaign
	var visible = Campaign.menu_levels()
	var total = visible.size()
	refresh_menu_level()
	levels_progress.text = tr("%d/%d CONCLUÍDOS") % [visible.filter(func(i): return i in campaign.completed).size(), total]
	for card in level_cards:
		card.get_child(0).queue_redraw()

# Options, sized for a thumb: three big tabs, every choice a row of large buttons instead
# of a drop-down, switches you can hit anywhere on their row and sliders with a fat knob.
var option_pages: Array = []
var option_tabs: Array = []
var option_chips: Array = []

func build_video_menu() -> void:
	video_button = make_button("OPÇÕES", false)
	add_child(video_button)
	video_button.pressed.connect(open_video)
	fps_label = label("", 12, CYAN, true)
	fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fps_label)
	video_overlay = ColorRect.new()
	video_overlay.color = Color(UiKit.NIGHT, 0.88)
	video_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(video_overlay)
	video_panel = PanelContainer.new()
	sheet_backdrop(video_overlay)
	sheet_style(video_panel, CYAN)
	video_overlay.add_child(video_panel)
	var option_stack = VBoxContainer.new()
	option_stack.add_theme_constant_override("separation", 14)
	video_panel.add_child(option_stack)
	var option_bar = HBoxContainer.new()
	option_bar.add_theme_constant_override("separation", 14)
	option_stack.add_child(option_bar)
	var option_back = make_back_button()
	option_back.pressed.connect(close_video)
	option_bar.add_child(option_back)
	var option_title_label = label("OPÇÕES", 38, WHITE, true)
	option_title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	option_bar.add_child(option_title_label)
	var tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	option_stack.add_child(tabs)
	option_tabs.clear()
	for index in range(3):
		var tab = Button.new()
		tab.text = ["CONTROLOS", "JOGO", "IMAGEM E SOM"][index]
		tab.toggle_mode = true
		tab.custom_minimum_size = Vector2(0, 64)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.add_theme_font_override("font", font_title)
		tab.add_theme_font_size_override("font_size", 18)
		tab.pressed.connect(func(): show_options_tab(index))
		tabs.add_child(tab)
		option_tabs.append(tab)
	options_scroll = ScrollContainer.new()
	options_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	options_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	option_stack.add_child(options_scroll)
	# A margin on the right keeps every control clear of the scroll bar.
	var clear = MarginContainer.new()
	clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear.add_theme_constant_override("margin_right", 14)
	options_scroll.add_child(clear)
	var pages = VBoxContainer.new()
	pages.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear.add_child(pages)
	option_pages.clear()
	option_chips.clear()
	for index in range(3):
		var page = VBoxContainer.new()
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", 18)
		pages.add_child(page)
		option_pages.append(page)
	# Each page in cards, one per subject, with its gold caption.
	var controls: VBoxContainer = option_section(option_pages[0], "DISPARO")
	var aim: VBoxContainer
	var game: VBoxContainer = option_section(option_pages[1], "IDIOMA E IA")
	var feel: VBoxContainer
	var help: VBoxContainer
	var privacy: VBoxContainer
	var image: VBoxContainer = option_section(option_pages[2], "BATERIA")
	var picture: VBoxContainer
	var sound: VBoxContainer
	# CONTROLOS: how you shoot, where the button sits, how fast you turn.
	fire_control_choice = video_option(controls, "Modo de disparo", ["Automático", "Botão", "No joystick"])
	fire_preview = Control.new()
	fire_preview.custom_minimum_size = Vector2(0, 190)
	fire_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fire_preview.draw.connect(draw_fire_preview)
	controls.add_child(fire_preview)
	fire_size_slider = volume_slider(controls, "Tamanho do botão (%)")
	fire_size_slider.min_value = 70
	fire_size_slider.max_value = 150
	fire_x_slider = volume_slider(controls, "Posição horizontal (%)")
	fire_y_slider = volume_slider(controls, "Posição vertical (%)")
	fire_control_choice.item_selected.connect(select_fire_mode)
	fire_size_slider.value_changed.connect(fire_slider_changed)
	fire_x_slider.value_changed.connect(fire_slider_changed)
	fire_y_slider.value_changed.connect(fire_slider_changed)
	aim = option_section(option_pages[0], "MIRA")
	sensitivity_choice = video_option(aim, "Sensibilidade", ["Muito lenta", "Lenta", "Normal", "Rápida", "Muito rápida"])
	sensitivity_choice.item_selected.connect(func(index): sensitivity_changed.emit(index))
	guide_choice = big_toggle(aim, "Guia de mira")
	guide_choice.toggled.connect(func(value): guide_changed.emit(value))
	automatic_choice = CheckButton.new()
	automatic_choice.hide()
	controls.add_child(automatic_choice)
	# JOGO: the language first, then the opponent and how hard the game hits back.
	language_choice = video_option(game, "Idioma", Localization.LANGUAGES.map(func(code): return Localization.NAMES[code]))
	language_choice.item_selected.connect(func(index): language_chosen.emit(Localization.LANGUAGES[index]))
	cup_difficulty = video_option(game, "Dificuldade da IA", ["Fácil", "Normal", "Difícil"])
	cup_difficulty.item_selected.connect(func(index): difficulty_changed.emit(index))
	feel = option_section(option_pages[1], "SENSAÇÃO")
	camera_choice = video_option(feel, "Tremor da câmara", ["Desligado", "Suave", "Completo"])
	effects_choice = video_option(feel, "Efeitos", ["Reduzidos", "Completos"])
	effects_choice.item_selected.connect(func(index): effects_changed.emit(index == 1))
	haptic_choice = big_toggle(feel, "Vibração")
	help = option_section(option_pages[1], "AJUDA")
	var tutorials = make_button("REVER TUTORIAIS", false)
	tutorials.custom_minimum_size.y = 64
	tutorials.add_theme_font_size_override("font_size", 18)
	tutorials.pressed.connect(func():
		close_video()
		tutorials_reset.emit())
	help.add_child(tutorials)
	var credits = make_button("CRÉDITOS E LICENÇAS", false)
	credits.custom_minimum_size.y = 64
	credits.add_theme_font_size_override("font_size", 18)
	credits.pressed.connect(open_credits)
	help.add_child(credits)
	# PRIVACIDADE: the same two choices as the first-launch screen, changeable any time.
	privacy = option_section(option_pages[1], "PRIVACIDADE")
	analytics_choice = big_toggle(privacy, "Estatísticas de jogo anónimas")
	errors_choice = big_toggle(privacy, "Relatórios de erros")
	analytics_choice.toggled.connect(func(_v): privacy_chosen.emit(analytics_choice.button_pressed, errors_choice.button_pressed, "options"))
	errors_choice.toggled.connect(func(_v): privacy_chosen.emit(analytics_choice.button_pressed, errors_choice.button_pressed, "options"))
	privacy_id_label = label("", 14, MUTED)
	privacy_id_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	privacy.add_child(privacy_id_label)
	if AnalyticsConfig.PRIVACY_URL != "":
		var policy = make_button("POLÍTICA DE PRIVACIDADE", false)
		policy.custom_minimum_size.y = 64
		policy.add_theme_font_size_override("font_size", 18)
		policy.pressed.connect(func(): OS.shell_open(AnalyticsConfig.PRIVACY_URL))
		privacy.add_child(policy)
	var camera_help = label("Câmara: arrasta no mapa para rodar e aproximar; a tua vista fica guardada. Toca duas vezes no mapa para voltar à vista normal.", 16, MUTED)
	camera_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_child(camera_help)
	if OS.has_feature("open_test") or OS.has_feature("editor"):
		# The LAB build carries the game-feel tuning panel.
		var tuning = make_button("AFINAR SENSAÇÃO (LAB)", false)
		tuning.custom_minimum_size.y = 64
		tuning.add_theme_font_size_override("font_size", 18)
		tuning.pressed.connect(func(): feel_tuning_requested.emit())
		help.add_child(tuning)
	# IMAGEM E SOM. The battery saver first: one switch that overrides the two below.
	battery_choice = big_toggle(image, "Poupança de bateria")
	battery_choice.toggled.connect(func(on): battery_saver_changed.emit(on))
	var saver_note = label("30 FPS e qualidade Leve: o telemóvel aquece menos e a bateria dura mais.", 15, MUTED)
	saver_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	image.add_child(saver_note)
	picture = option_section(option_pages[2], "IMAGEM")
	quality_choice = video_option(picture, "Qualidade", ["Leve", "Médio", "Alto"])
	fps_choice = video_option(picture, "Limite de FPS", ["30", "45", "60", "90"])
	sync_choice = big_toggle(picture, "VSync")
	shadow_choice = big_toggle(picture, "Sombras reais (mais pesado)")
	# Real shadows are gone from the game: the toggle stays built but hidden.
	shadow_choice.visible = false
	counter_choice = big_toggle(picture, "Mostrar FPS")
	# The comic look (ArtStyle "bd"), on trial: chosen as the world is built, so the game
	# starts again to apply it.
	comic_choice = big_toggle(picture, "Estilo BD (teste)")
	comic_choice.toggled.connect(func(on): comic_style_changed.emit(on))
	var comic_note = label("Traço de tinta e cor chapada, como numa banda desenhada. O jogo recomeça para aplicar.", 15, MUTED)
	comic_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	picture.add_child(comic_note)
	sound = option_section(option_pages[2], "SOM")
	sfx_slider = volume_slider(sound, "Efeitos sonoros")
	music_choice = big_toggle(sound, "Música")
	music_volume = volume_slider(sound, "Volume da música")
	video_note = label("", 15, MUTED)
	video_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	option_pages[2].add_child(video_note)
	camera_choice.item_selected.connect(func(_v): emit_feedback())
	haptic_choice.toggled.connect(func(_v): emit_feedback())
	automatic_choice.toggled.connect(func(_v): emit_feedback())
	sfx_slider.value_changed.connect(func(_v): emit_feedback())
	var done = make_button("FECHAR", true)
	option_stack.add_child(done)
	done.pressed.connect(close_video)
	quality_choice.item_selected.connect(func(_index): emit_video())
	fps_choice.item_selected.connect(func(_index): emit_video())
	sync_choice.toggled.connect(func(_value): emit_video())
	counter_choice.toggled.connect(func(_value): emit_video())
	shadow_choice.toggled.connect(func(_value): emit_video())
	music_choice.toggled.connect(func(_value): emit_audio())
	music_volume.value_changed.connect(func(_value): emit_audio())
	show_options_tab(0)
	video_overlay.hide()

func show_options_tab(index: int) -> void:
	for i in range(option_pages.size()):
		option_pages[i].visible = i == index
		option_tabs[i].set_pressed_no_signal(i == index)
		UiKit.paint_key(option_tabs[i], "toggle" if i == index else "secondary")
	if index < option_pages.size() and option_pages[index].is_inside_tree():
		UiMotion.cascade(option_pages[index].get_children(), 0.0, 0.05)
	if is_instance_valid(options_scroll):
		options_scroll.scroll_vertical = 0
	refresh_option_chips()

## A card of the options, one per subject: its gold caption, then the settings in it.
func option_section(page: VBoxContainer, title: String) -> VBoxContainer:
	var card = PanelContainer.new()
	var box: StyleBoxFlat = UiKit.flat(Color(UiKit.CARD, 0.7), UiKit.CARD_EDGE, 20).duplicate()
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 14
	box.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", box)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(card)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	card.add_child(column)
	column.add_child(label(title, 14, SUN, true))
	return column

func option_title(parent: VBoxContainer, title: String) -> HBoxContainer:
	var row = HBoxContainer.new()
	parent.add_child(row)
	var caption = label(title, 19, WHITE, true)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	return row

func video_option(parent: VBoxContainer, title: String, options: Array) -> OptionButton:
	# The OptionButton stays as the value the rest of the HUD reads and sets; what you touch
	# is a row of big buttons, one per choice.
	var block = VBoxContainer.new()
	block.add_theme_constant_override("separation", 8)
	parent.add_child(block)
	option_title(block, title)
	var option = OptionButton.new()
	for text in options:
		option.add_item(text)
	option.hide()
	block.add_child(option)
	var chips = HFlowContainer.new()
	chips.add_theme_constant_override("h_separation", 8)
	chips.add_theme_constant_override("v_separation", 8)
	block.add_child(chips)
	for index in range(options.size()):
		var chip = Button.new()
		chip.text = options[index]
		chip.custom_minimum_size = Vector2(maxf(96.0, 440.0 / minf(options.size(), 3.0) - 8.0), 62)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.add_theme_font_override("font", font_title)
		chip.add_theme_font_size_override("font_size", 18)
		chip.pressed.connect(func():
			if option.selected != index:
				option.select(index)
				option.item_selected.emit(index)
			refresh_option_chips())
		chips.add_child(chip)
	option_chips.append([option, chips])
	return option

func refresh_option_chips() -> void:
	for pair in option_chips:
		var option: OptionButton = pair[0]
		var chips: Node = pair[1]
		for index in range(chips.get_child_count()):
			var chip: Button = chips.get_child(index)
			UiKit.paint_key(chip, "primary" if index == option.selected else "secondary")
			chip.add_theme_font_size_override("font_size", 18)

func big_toggle(parent: VBoxContainer, title: String) -> CheckButton:
	# The whole row is the switch: 68 px tall, with a large on/off pill on the right.
	var toggle = CheckButton.new()
	toggle.text = title
	toggle.custom_minimum_size.y = 68
	toggle.add_theme_font_override("font", font_title)
	toggle.add_theme_font_size_override("font_size", 19)
	toggle.add_theme_color_override("font_color", WHITE)
	toggle.add_theme_color_override("font_pressed_color", WHITE)
	toggle.add_theme_color_override("font_hover_color", WHITE)
	toggle.add_theme_color_override("font_hover_pressed_color", WHITE)
	toggle.add_theme_icon_override("checked", switch_icon(true))
	toggle.add_theme_icon_override("unchecked", switch_icon(false))
	toggle.add_theme_icon_override("checked_disabled", switch_icon(true))
	toggle.add_theme_icon_override("unchecked_disabled", switch_icon(false))
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		var box: StyleBoxFlat = style(UiKit.FIELD, UiKit.CARD_EDGE, 16).duplicate()
		box.content_margin_left = 18
		box.content_margin_right = 14
		toggle.add_theme_stylebox_override(state, box)
	parent.add_child(toggle)
	return toggle

var switch_icons: Dictionary = {}

func switch_icon(on: bool) -> Texture2D:
	if switch_icons.has(on):
		return switch_icons[on]
	var w = 84
	var h = 44
	var image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	var track: Color = UiKit.MINT if on else UiKit.EMPTY
	var knob_x = w - h * 0.5 if on else h * 0.5
	for y in range(h):
		for x in range(w):
			var p = Vector2(x + 0.5, y + 0.5)
			var cx = clampf(p.x, h * 0.5, w - h * 0.5)
			var d = p.distance_to(Vector2(cx, h * 0.5))
			var color = Color(track, clampf(h * 0.5 - d, 0.0, 1.0))
			var k = p.distance_to(Vector2(knob_x, h * 0.5))
			var knob = clampf(h * 0.5 - 4.0 - k, 0.0, 1.0)
			color = color.blend(Color(Color.WHITE, knob))
			image.set_pixel(x, y, color)
	var texture = ImageTexture.create_from_image(image)
	switch_icons[on] = texture
	return texture

var grabber_icon: Texture2D

func volume_slider(parent: VBoxContainer, title: String) -> HSlider:
	var block = VBoxContainer.new()
	block.add_theme_constant_override("separation", 4)
	parent.add_child(block)
	var row = option_title(block, tr(title).replace(" (%)", ""))
	# The value, so a slider is never a guess.
	var readout = label("", 18, MUTED, true)
	readout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(readout)
	var slider = HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.custom_minimum_size = Vector2(0, 60)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for part in [["slider", UiKit.FIELD], ["grabber_area", SUN], ["grabber_area_highlight", SUN.lightened(0.1)]]:
		var bar = StyleBoxFlat.new()
		bar.bg_color = part[1]
		bar.set_corner_radius_all(8)
		bar.content_margin_top = 8
		bar.content_margin_bottom = 8
		slider.add_theme_stylebox_override(part[0], bar)
	if grabber_icon == null:
		var size_px = 44
		var image = Image.create(size_px, size_px, false, Image.FORMAT_RGBA8)
		for y in range(size_px):
			for x in range(size_px):
				var d = Vector2(x + 0.5, y + 0.5).distance_to(Vector2(size_px, size_px) * 0.5)
				var rim = Color(UiKit.SUN_LIP, clampf(size_px * 0.5 - d, 0.0, 1.0))
				image.set_pixel(x, y, rim.blend(Color(Color.WHITE, clampf(size_px * 0.5 - 4.0 - d, 0.0, 1.0))))
		grabber_icon = ImageTexture.create_from_image(image)
	for icon in ["grabber", "grabber_highlight", "grabber_disabled"]:
		slider.add_theme_icon_override(icon, grabber_icon)
	block.add_child(slider)
	slider.set_meta("readout", readout)
	slider.value_changed.connect(func(value: float): readout.text = "%d%%" % roundi(value))
	readout.text = "%d%%" % roundi(slider.value)
	return slider

func set_slider(slider: HSlider, value: float) -> void:
	# Settings arrive without a signal (so nothing is saved back); the readout follows anyway.
	slider.set_value_no_signal(value)
	var readout = slider.get_meta("readout", null)
	if readout != null:
		readout.text = "%d%%" % roundi(slider.value)

func fire_slider_changed(_value: float) -> void:
	emit_fire_layout()

func draw_fire_preview() -> void:
	var c = fire_preview
	var bounds = Rect2(Vector2.ZERO, c.size)
	c.draw_style_box(style(UiKit.FIELD, UiKit.CARD_EDGE, 14), bounds)
	c.draw_string(font_bold, Vector2(14, 23), tr("PRÉ-VISUALIZAÇÃO EM TEMPO REAL"), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, CYAN)
	var scale_value = minf(125.0 / size.x, 148.0 / size.y)
	var screen = Rect2(Vector2(20, 33), size * scale_value)
	c.draw_style_box(style(UiKit.CARD, UiKit.MUTED, 7), screen)
	var pitch = screen.grow(-8)
	pitch.size.y *= 0.68
	c.draw_style_box(style(UiKit.CARD_HI, UiKit.CARD_EDGE, 5), pitch)
	c.draw_line(Vector2(pitch.position.x, pitch.get_center().y), Vector2(pitch.end.x, pitch.get_center().y), UiKit.CARD_EDGE, 1)
	c.draw_circle(screen.position + move_home * scale_value, STICK_RADIUS * scale_value, Color(CYAN, 0.5))
	if not auto_fire and fire_control == 0:
		c.draw_circle(screen.position + fire_center * scale_value, 46 * fire_size * scale_value, CORAL)
	var center = Vector2(c.size.x * 0.68, 105)
	var radius = 46 * fire_size if not auto_fire and fire_control == 0 else 46.0
	c.draw_circle(center, radius, CYAN.darkened(0.65))
	c.draw_arc(center, radius, 0, TAU, 64, CYAN, 2, true)
	var text_value = tr("AUTO") if auto_fire else (tr("TIRO") if fire_control == 0 else tr("JOY + TIRO"))
	var text_width = font_bold.get_string_size(text_value, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	# Light text on the dark key (WHITE is the kit's ink colour on these light panels).
	c.draw_string(font_bold, center + Vector2(-text_width * 0.5, 5), tr(text_value), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("f4fbff"))
	var caption = tr("%d%% · tamanho do botão") % roundi(fire_size * 100) if not auto_fire and fire_control == 0 else (tr("Dispara sozinho") if auto_fire else tr("Mantém o dedo no joystick"))
	var caption_width = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	c.draw_string(font, Vector2(center.x - caption_width * 0.5, minf(center.y + radius + 22, c.size.y - 8)), tr(caption), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, MUTED)

func select_fire_mode(index: int) -> void:
	# One choice, so automatic fire cannot accidentally override joystick fire.
	automatic_choice.set_pressed_no_signal(index == 0)
	emit_feedback()
	fire_layout_changed.emit(maxi(0, index - 1), fire_size, fire_x, fire_y)

func emit_fire_layout() -> void:
	fire_layout_changed.emit(maxi(0, fire_control_choice.selected - 1), fire_size_slider.value / 100.0, fire_x_slider.value / 100.0, fire_y_slider.value / 100.0)

func emit_feedback() -> void:
	feedback_changed.emit(camera_choice.selected, haptic_choice.button_pressed, automatic_choice.button_pressed, sfx_slider.value / 100.0)

func sync_game(settings) -> void:
	camera_choice.select(settings.camera_feedback)
	effects_choice.select(1 if settings.effects_full else 0)
	haptic_choice.set_pressed_no_signal(settings.haptics)
	automatic_choice.set_pressed_no_signal(settings.auto_fire)
	set_slider(sfx_slider, settings.sfx_volume * 100.0)
	auto_fire = settings.auto_fire
	fire_control = settings.fire_control
	fire_size = settings.fire_size
	fire_x = settings.fire_x
	fire_y = settings.fire_y
	fire_control_choice.select(0 if auto_fire else fire_control + 1)
	if is_instance_valid(fire_preview): fire_preview.queue_redraw()
	set_slider(fire_size_slider, fire_size * 100.0)
	set_slider(fire_x_slider, fire_x * 100.0)
	set_slider(fire_y_slider, fire_y * 100.0)
	for slider in [fire_size_slider, fire_x_slider, fire_y_slider]:
		slider.editable = fire_control == 0 and not auto_fire
	reset_touch()
	layout()
	if is_instance_valid(cup_difficulty):
		cup_difficulty.selected = settings.difficulty
	for level in range(difficulty_buttons.size()):
		difficulty_buttons[level].set_pressed_no_signal(level == settings.difficulty)
	guide_choice.set_pressed_no_signal(settings.aim_guide)
	if is_instance_valid(sensitivity_choice):
		sensitivity_choice.select(settings.joystick_sensitivity)
	refresh_option_chips()

func sync_audio(settings) -> void:
	music_choice.set_pressed_no_signal(settings.enabled)
	set_slider(music_volume, roundi(settings.volume * 100))
	music_volume.editable = settings.enabled

func emit_audio() -> void:
	music_volume.editable = music_choice.button_pressed
	audio_changed.emit(music_choice.button_pressed, music_volume.value / 100.0)

func sync_video(settings) -> void:
	fps_choice.select([30, 45, 60, 90].find(settings.fps))
	quality_choice.select(settings.quality)
	sync_choice.set_pressed_no_signal(settings.vsync)
	counter_choice.set_pressed_no_signal(settings.show_fps)
	shadow_choice.set_pressed_no_signal(settings.shadows)
	battery_choice.set_pressed_no_signal(settings.battery_saver)
	comic_choice.set_pressed_no_signal(settings.comic)
	fps_label.visible = settings.show_fps
	video_note.text = "Se o jogo travar, escolhe Leve ou baixa o limite de FPS."
	refresh_option_chips()

func sync_privacy(analytics: bool, errors: bool, anonymous_id: String) -> void:
	if not is_instance_valid(analytics_choice):
		return
	analytics_choice.set_pressed_no_signal(analytics)
	errors_choice.set_pressed_no_signal(errors)
	# Shown so a player can ask for their data to be deleted (see the privacy policy).
	privacy_id_label.text = tr("O teu identificador anónimo: %s") % anonymous_id if anonymous_id != "" else ""
	if is_instance_valid(language_choice):
		language_choice.select(maxi(0, Localization.LANGUAGES.find(Localization.current())))
		refresh_option_chips()

func language_changed() -> void:
	# Labels and buttons follow the new language on their own; what is drawn by hand is
	# painted again.
	layout()
	queue_redraw()
	if is_instance_valid(lobby):
		lobby.queue_redraw()

func build_privacy_prompt() -> void:
	# First launch: one plain question, two equal answers. Nothing is counted until the
	# player answers yes; the game is the same either way.
	privacy_overlay = ColorRect.new()
	privacy_overlay.color = Color(UiKit.NIGHT, 0.96)
	privacy_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(privacy_overlay)
	privacy_panel = PanelContainer.new()
	sheet_backdrop(privacy_overlay)
	sheet_style(privacy_panel, CYAN)
	privacy_overlay.add_child(privacy_panel)
	var list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 14)
	privacy_panel.add_child(list)
	# A shield over the question: what is asked is about you, and it is yours to answer.
	var shield = Control.new()
	shield.custom_minimum_size = Vector2(0, 92)
	shield.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shield.draw.connect(func():
		var c := Vector2(shield.size.x * 0.5, 46.0)
		UiKit.glow(shield, c, 90.0, CYAN, 0.035)
		var outline := PackedVector2Array([c + Vector2(0, -38), c + Vector2(32, -26), c + Vector2(28, 10), c + Vector2(0, 38), c + Vector2(-28, 10), c + Vector2(-32, -26)])
		shield.draw_colored_polygon(outline, Color(UiKit.PANEL, 1.0))
		var rim := outline.duplicate()
		rim.append(outline[0])
		shield.draw_polyline(rim, CYAN, 4.0, true)
		shield.draw_polyline(PackedVector2Array([c + Vector2(-13, 0), c + Vector2(-3, 11), c + Vector2(15, -11)]), CYAN, 5.0, true))
	list.add_child(shield)
	var heading = label("ANTES DE JOGAR", 28, WHITE, true)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list.add_child(heading)
	var about = label("Podemos contar, de forma anónima, como o jogo é jogado (modos, progresso, desempenho do telemóvel)? Ajuda-nos a melhorar o Charge Arena. Não há contas nem publicidade, e o jogo é igual com ou sem isto.", 16, Color(WHITE, 0.9))
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.x = 400
	list.add_child(about)
	var errors_note = label("Os relatórios de erros técnicos estão ligados para podermos corrigir falhas. Podes mudar as duas coisas a qualquer momento em Opções › Jogo › Privacidade.", 14, MUTED)
	errors_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	errors_note.custom_minimum_size.x = 400
	list.add_child(errors_note)
	var yes = make_button("SIM, PODEM CONTAR", true)
	list.add_child(yes)
	yes.pressed.connect(func(): answer_privacy(true))
	# The refusal is as big and as easy as the yes.
	var no = make_button("NÃO, OBRIGADO", true)
	list.add_child(no)
	no.pressed.connect(func(): answer_privacy(false))
	if AnalyticsConfig.PRIVACY_URL != "":
		var policy = make_button("LER A POLÍTICA DE PRIVACIDADE", false)
		policy.custom_minimum_size.y = 52
		list.add_child(policy)
		policy.pressed.connect(func(): OS.shell_open(AnalyticsConfig.PRIVACY_URL))
	privacy_overlay.hide()

func show_privacy_prompt() -> void:
	reset_touch()
	move_child(privacy_overlay, -1)
	privacy_overlay.show()
	UiMotion.enter(privacy_panel)
	layout()

func privacy_prompt_open() -> bool:
	return is_instance_valid(privacy_overlay) and privacy_overlay.visible

func answer_privacy(analytics: bool) -> void:
	privacy_overlay.hide()
	privacy_chosen.emit(analytics, true, "first_launch")

func emit_video() -> void:
	video_changed.emit([30, 45, 60, 90][fps_choice.selected], quality_choice.selected, sync_choice.button_pressed, counter_choice.button_pressed, shadow_choice.button_pressed)

func open_video() -> void:
	reset_touch()
	show_options_tab(0)
	video_overlay.show()
	UiMotion.enter(video_panel)
	video_opened.emit()

func close_video() -> void:
	reset_touch()
	video_overlay.hide()

func layout() -> void:
	if not is_instance_valid(menu):
		return
	vertical = size.y > size.x
	var insets = safe_insets() if vertical else Vector2.ZERO
	safe_top = insets.x
	safe_bottom = insets.y
	if vertical:
		video_button.custom_minimum_size.y = 36
		video_button.add_theme_font_size_override("font_size", 13)
		video_button.position = Vector2(size.x - 198, safe_top + 8)
		video_button.size = Vector2(92, 36)
		back.custom_minimum_size.y = 36
		back.add_theme_font_size_override("font_size", 13)
		back.position = Vector2(size.x - 100, safe_top + 8)
		back.size = Vector2(92, 36)
	else:
		video_button.custom_minimum_size.y = 46
		video_button.add_theme_font_size_override("font_size", 17)
		video_button.position = Vector2(size.x - 242, 27 + safe_top)
		video_button.size = Vector2(100, 46)
		back.custom_minimum_size.y = 46
		back.add_theme_font_size_override("font_size", 17)
		back.position = Vector2(size.x - 130, 27 + safe_top)
		back.size = Vector2(100, 46)
	skins_body.vertical = size.y > size.x
	var skin_room = size.y - safe_top - safe_bottom - 48
	var skins_size = Vector2(minf(size.x - 48, 680 if skins_body.vertical else 1140), skin_room)
	# Reserve the real header, collection strip and action footer before sizing the model.
	# A fixed fraction of screen height pushed EQUIPAR/VOLTAR below the phone's edge.
	var column: VBoxContainer = skins_panel.get_child(0)
	var chrome = skins_panel.get_theme_stylebox("panel").get_minimum_size().y
	chrome += column.get_theme_constant("separation") * (column.get_child_count() - 1)
	for child in column.get_children():
		if child != skins_body:
			chrome += (child as Control).get_combined_minimum_size().y
	var body_room = maxf(180, skin_room - chrome)
	var zoom_row: Control = viewer_column.get_child(1)
	var zoom_room = zoom_row.get_combined_minimum_size().y + viewer_column.get_theme_constant("separation")
	if is_instance_valid(viewer_moves):
		zoom_room += viewer_moves.custom_minimum_size.y + viewer_column.get_theme_constant("separation")
	var detail_room = clampf(body_room * 0.20, 110, 160) if skins_body.vertical else 120.0
	if workshop_mode and skins_body.vertical:
		# The workshop needs room for its rows of paints and shots; the model gives some up.
		detail_room = clampf(body_room * 0.5, 240, 460)
	var model_room = body_room - zoom_room
	if skins_body.vertical:
		model_room -= detail_room + skins_body.get_theme_constant("separation")
	var model_width = 0.0 if skins_body.vertical else minf(560, (skins_size.x - 60) * 0.52)
	viewer.custom_minimum_size = Vector2(model_width, maxf(140, model_room))
	viewer_column.custom_minimum_size.x = model_width
	skins_scroll.custom_minimum_size.y = detail_room
	if is_instance_valid(workshop_scroll):
		workshop_scroll.custom_minimum_size.y = detail_room
	skins_panel.size = skins_size
	skins_panel.position = Vector2((size.x - skins_size.x)*0.5, safe_top + 24)
	layout_hangar_grid()
	layout_bosses()
	# Nearly the whole screen: the options are for thumbs, not for a small floating card.
	var options_width = minf(size.x - 28.0, 640.0)
	options_scroll.custom_minimum_size = Vector2(options_width - 48.0, maxf(260.0, size.y - safe_top - safe_bottom - 290.0))
	var panel_size = Vector2(options_width, video_panel.get_combined_minimum_size().y)
	video_panel.size = panel_size
	video_panel.position = Vector2((size.x - panel_size.x) * 0.5, maxf(safe_top + 12.0, (size.y - panel_size.y) * 0.5))
	if is_instance_valid(pause_panel):
		# Wide and low, where the thumb rests; the pause sign keeps the middle of the screen.
		var pause_width: float = minf(size.x - 32.0, 560.0)
		pause_panel.size = pause_panel.get_combined_minimum_size().max(Vector2(pause_width, 0))
		pause_panel.position = Vector2((size.x - pause_panel.size.x) * 0.5, maxf(size.y * 0.5, size.y - safe_bottom - pause_panel.size.y - 24.0))
	# No stick any more: the pilot walks to whatever you point at. Under the right hand
	# sit the two arrows that step from target to target; the power keys stay on the left.
	move_home = Vector2(size.x * (0.70 if vertical else 0.88), size.y - safe_bottom - (132 if vertical else 139))
	if not auto_fire and fire_control == 0:
		move_home.x = size.x * (0.68 if vertical else 0.72)
	var fire_margin = 46.0 * fire_size + 10.0
	fire_center = Vector2(lerpf(fire_margin, size.x - fire_margin, fire_x), lerpf(safe_top + 160 + fire_margin, size.y - safe_bottom - fire_margin, fire_y))
	move_center = move_home
	camera_home = Vector2(size.x - 18 - CAMERA_RADIUS, safe_top + 200)
	var menu_height = menu.get_combined_minimum_size().y
	# The arenas fill the screen: one column of wide cards on a phone, two on a wide screen.
	var levels_width = minf(size.x - 32, 1100)
	levels_grid.columns = 2 if levels_width < 900 else 4
	var card_w = floorf((levels_width - 44 - (levels_grid.columns - 1) * 12) / levels_grid.columns)
	for card in level_cards:
		card.custom_minimum_size = Vector2(card_w, floorf(card_w * 1.08))
	levels_panel.size = Vector2(levels_width, size.y - safe_top - safe_bottom - 32)
	levels_panel.position = Vector2((size.x - levels_width) * 0.5, safe_top + 16)
	pvp_panel.size = pvp_panel.get_combined_minimum_size().max(Vector2(minf(size.x - 28, 640), 0))
	pvp_panel.position = thumb_panel_position(pvp_panel.size)
	if is_instance_valid(privacy_panel):
		privacy_panel.size = privacy_panel.get_combined_minimum_size().max(Vector2(minf(size.x - 48, 520), 0))
		privacy_panel.position = ((size - privacy_panel.size) * 0.5).floor()
	var shop_grid: GridContainer = shop_scroll.get_child(0)
	# Three columns whenever the panel is wide enough: twenty-four powers in two left half
	# the window empty.
	shop_grid.columns = 3 if minf(size.x - 48, 640) >= 600 or not vertical else 2
	if is_instance_valid(power_actions):
		power_actions.columns = 2
	if shop_scroll != null:
		(shop_scroll.get_child(0) as GridContainer).columns = 3
	# Leave room for the header, the demonstration, the description and the buttons.
	shop_scroll.custom_minimum_size.y = 170
	var tile_w: float = floorf((minf(size.x - 48, 680) - 44 - 20) / 3.0)
	for card in power_cards:
		card.custom_minimum_size = Vector2(tile_w, floorf(tile_w * 1.12))
	layout_power_sheet()
	power_demo.custom_minimum_size.y = 178 if vertical else 196
	powers_panel.size = powers_panel.get_combined_minimum_size().max(Vector2(minf(size.x - 48, 640) if vertical else 0.0, 0))
	powers_panel.position = thumb_panel_position(powers_panel.size)
	if vertical:
		layout_vertical(menu_height)
	else:
		menu.size = Vector2(580, menu_height)
		menu.position = Vector2(124, maxf(76, size.y - menu.size.y - 40))
		fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		fps_label.size = Vector2.ZERO
		# In a match the stick and its caption own the bottom right corner, so the counter
		# takes the left one, which is where the arena name sits on the menu.
		fps_label.position = Vector2(size.x - 260, size.y - 53) if mode == "menu" else Vector2(34, size.y - 42)
		score_rect = Rect2(size.x * 0.5 - 152, 19, 304, 59)
		card_rects = [Rect2(38, 184, 200, 222), Rect2(size.x - 238, 184, 200, 222)]
		message_center = size * 0.5
		arena_rect = Rect2(Vector2.ZERO, size)
		touch_top = size.y * 0.42
	# Powers: a row between the thumb controls on a phone, where the band under the arena is
	# free; on a wide screen that band is the stadium itself, so they take the pocket under
	# your own card, clear of the arena on the right and of the movement stick below.
	# Laid out end to end from their own sizes, so the bigger ultimate key cannot land on
	# top of its neighbour or walk into the stick.
	var reach: float = (16.0 if vertical else card_rects[0].position.x + 8.0)
	var row_y: float = move_home.y if vertical else card_rects[0].end.y + 62
	for index in range(power_centers.size()):
		var button: float = power_button_radius(index)
		reach += button
		power_centers[index] = Vector2(reach, row_y)
		reach += button + 14.0
	place_result_buttons()
	if vertical:
		# On a phone the lists take the whole screen, like the hangar: the list grows into
		# the height and the buttons stay at the bottom, under the thumb.
		var full = Rect2(16, safe_top + 16, size.x - 32, size.y - safe_top - safe_bottom - 40)
		for sheet_panel in [powers_panel, video_panel]:
			sheet_panel.position = full.position
			sheet_panel.size = full.size
	if map_overlay != null:
		var bottom = size.y - safe_bottom
		var width = minf(size.x - 24, 700)
		map_panel.size = Vector2(width, 0)
		map_panel.size = map_panel.get_combined_minimum_size().max(Vector2(width, 0))
		map_panel.position = Vector2((size.x - width) * 0.5, bottom - map_panel.size.y - 16)
		map_title.position = Vector2(0, safe_top + 70)
		map_title.size = Vector2(size.x, 44)
	if lobby != null:
		lobby.arrange()
	queue_redraw()
	layout_changed.emit()

func layout_vertical(menu_height: float) -> void:
	var mid = size.x * 0.5
	var bottom = size.y - safe_bottom
	score_rect = Rect2(mid - 152, safe_top + 86, 304, 59)
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if mode == "menu" else HORIZONTAL_ALIGNMENT_LEFT
	fps_label.size = Vector2(240 if mode == "menu" else 128, 20)
	# The stick sits on the right of the band with its caption under it, so in a match the
	# counter takes the left corner instead of landing on top of them.
	fps_label.position = Vector2(mid - 120, bottom - 46) if mode == "menu" else Vector2(30, bottom - 26)
	menu.size = Vector2(minf(size.x - 32, 600), menu_height)
	# In the lobby the dock stands on the bar of shortcut keys; in a match it has the bottom.
	# A dock fica em baixo (a barra de atalhos saiu: o menu é JOGAR, HANGAR e OPÇÕES).
	var under = 30.0 if mode == "menu" else 44.0
	menu.position = Vector2((size.x - menu.size.x) * 0.5, maxf(safe_top + 150, bottom - menu.size.y - under))
	if mode == "menu":
		# Under the top bar the pilot has the whole width, down to its name over the dock.
		var top = safe_top + 100
		arena_rect = Rect2(10, top, size.x - 20, maxf(menu.position.y - 20 - top, 120))
	else:
		# Top match info band sits comfortably below the header buttons (bar_y = safe_top + 48)
		# Measured from the buttons themselves: their theme makes them taller than asked, and
		# a fixed offset let them sit over the rival's card.
		var bar_y = maxf(safe_top + 48.0, maxf(back.get_rect().end.y, video_button.get_rect().end.y) + 6.0)
		# Tall enough for a face you can actually see: the avatar is 40 across now.
		var card_h = 96.0
		var score_w = clampf(size.x * 0.25, 116.0, 150.0)
		score_rect = Rect2(mid - score_w * 0.5, bar_y, score_w, card_h)
		var card_w = maxf((size.x - score_w - 20.0) * 0.5, 110.0)
		var left_card = Rect2(8, bar_y, card_w, card_h)
		var right_card = Rect2(size.x - 8 - card_w, bar_y, card_w, card_h)
		card_rects = [left_card, right_card] if team == 0 else [right_card, left_card]
		var band_top = bar_y + card_h + 48.0
		# The stadium stops where the stick begins. Measured from the stick itself, because
		# a short screen pushes the two into each other and the field would cover the thumb.
		var band_bottom = move_home.y - STICK_RADIUS - 10.0
		arena_rect = Rect2(10, band_top, size.x - 20, maxf(band_bottom - band_top, 120))
		# In the gap under the cards, on the right: over the far stands, clear of the field.
		camera_home = Vector2(size.x - 16 - CAMERA_RADIUS, band_top - 6)
	message_center = arena_rect.get_center()
	touch_top = arena_rect.get_center().y
	if is_instance_valid(host_ai_button):
		host_ai_button.custom_minimum_size = Vector2(250, 52)
		host_ai_button.size = Vector2(250, 52)
		host_ai_button.position = message_center + Vector2(-125, 68)

func safe_insets() -> Vector2:
	# Camera cutouts on phones, converted to HUD units: x = top, y = bottom.
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var screen = DisplayServer.window_get_size()
	var safe = DisplayServer.get_display_safe_area()
	if screen.y <= 0 or safe.size.y <= 0:
		return Vector2.ZERO
	return Vector2(maxf(0, safe.position.y), maxf(0, screen.y - safe.end.y)) * (size.y / screen.y)

func thumb_panel_position(panel_size: Vector2) -> Vector2:
	# On a tall phone, panels with a list of choices hang from the bottom, near the thumb.
	var centered_position = (size - panel_size) * 0.5
	if size.y <= size.x:
		return centered_position
	return Vector2(centered_position.x, maxf(safe_top + 20, size.y - safe_bottom - panel_size.y - 40))

func place_result_buttons() -> void:
	# The end-of-match keys in a bar at the bottom, where the thumb is: wide, one above the
	# other in their order (next, replay, levels), over a shade so they read on the arena.
	var shown: Array = [next_button, replay, levels_button].filter(func(b): return b.visible)
	var width: float = minf(size.x - 48.0, 520.0)
	var tall := 72.0
	var gap := 12.0
	var top: float = size.y - safe_bottom - 28.0 - shown.size() * tall - maxf(shown.size() - 1, 0) * gap
	for i in range(shown.size()):
		var b: Button = shown[i]
		b.size = Vector2(width, tall)
		b.position = Vector2((size.x - width) * 0.5, top + i * (tall + gap))
	result_bar_top = top if not shown.is_empty() else -1.0
	queue_redraw()

var result_bar_top := -1.0

## The shade under the result keys, from clear to night.
func draw_result_shade() -> void:
	if result_bar_top < 0.0 or not (next_button.visible or replay.visible or levels_button.visible):
		return
	var from_y: float = result_bar_top - 140.0
	var night: Color = UiKit.NIGHT
	draw_polygon(PackedVector2Array([Vector2(0, from_y), Vector2(size.x, from_y), Vector2(size.x, result_bar_top), Vector2(0, result_bar_top)]),
		PackedColorArray([Color(night, 0.0), Color(night, 0.0), Color(night, 0.8), Color(night, 0.8)]))
	draw_rect(Rect2(0, result_bar_top, size.x, size.y - result_bar_top), Color(night, 0.88))

func show_menu(message: String = "") -> void:
	if platinum_pending:
		show_relics.call_deferred()
	show_pause(false)
	menu.show()
	lobby.show()
	back.hide()
	video_button.hide()
	video_overlay.hide()
	skins_overlay.hide()
	pvp_overlay.hide()
	map_overlay.hide()
	replay.hide()
	next_button.hide()
	levels_button.hide()
	host_ai_button.hide()
	mode = "menu"
	reset_touch()
	if message != "":
		menu_status.text = message
	layout()
	# The lobby comes in: the profile on top, the dock, then the shortcut keys.
	UiMotion.cascade([lobby.profile, menu, lobby.navbar if vertical else lobby.rail], 0.0, 0.06)

func show_game(new_mode: String, local_team: int) -> void:
	wall_health = [-1, -1]
	wall_display = [-1.0, -1.0]
	wall_trail = [-1.0, -1.0]
	wall_delta_time = [0.0, 0.0]
	show_pause(false)
	skins_overlay.hide()
	pvp_overlay.hide()
	levels_overlay.hide()
	map_overlay.hide()
	back.text = "PAUSA" if new_mode == "pve" else "MENU"
	mode = new_mode
	spectating = false
	team = local_team
	menu.hide()
	lobby.hide()
	if ranked_screen != null:
		ranked_screen.close(true)
	lobby.close_sheet()
	back.show()
	video_button.show()
	host_ai_button.visible = (new_mode == "host")
	reset_touch()
	layout()

func reset_touch() -> void:
	fire_id = -1
	fire_tap = false
	touches.clear()
	move_id = -1
	camera_id = -1
	camera_vector = Vector2.ZERO
	camera_touches.clear()
	camera_drag = Vector2.ZERO
	camera_zoom = 1.0
	move_vector = Vector2.ZERO
	move_center = move_home
	power_request = -1

func power_at(point: Vector2) -> int:
	for index in range(power_centers.size()):
		if point.distance_to(power_centers[index]) <= power_button_radius(index) + 8:
			return index
	return -1

func request_power(index: int) -> void:
	# Held until the next match tick reads it, so a tap is never lost between frames.
	if index < 0 or index >= power_centers.size():
		return
	power_request = index
	power_flash[index] = 0.22
	if power_shop != null and not power_shop.tutorial_done:
		power_shop.tutorial_done = true
		power_shop.save_preferences()
	ask_redraw()

func take_power() -> int:
	var index = power_request
	power_request = -1
	return index

func _input(event: InputEvent) -> void:
	# Always release the captured finger, including over an overlay or another touch zone.
	if event is InputEventScreenTouch and not event.pressed:
		if event.index == fire_id:
			fire_id = -1
		if event.index == move_id:
			move_id = -1
			move_vector = Vector2.ZERO
			move_center = move_home
			ask_redraw()
	if mode == "menu":
		menu_swipe(event)
		return
	if video_overlay.visible or pause_overlay.visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed and on_map(event.position) and power_at(event.position) < 0:
			if camera_touches.is_empty():
				camera_id = event.index
				camera_axis = ""
				camera_travel = Vector2.ZERO
				camera_press_ms = Time.get_ticks_msec()
				camera_press_at = event.position
			camera_touches[event.index] = event.position
			return
		if not event.pressed and camera_touches.has(event.index):
			camera_touches.erase(event.index)
			if event.index == camera_id:
				# Only two short, still taps in a row put the camera back; quick swipes one
				# after another are turns, not a double tap.
				var now = Time.get_ticks_msec()
				var tap = now - camera_press_ms < CAMERA_TAP_MS and event.position.distance_to(camera_press_at) < CAMERA_TAP_MOVE
				if tap:
					if now - camera_tap_ms < 360:
						camera_reset = true
						camera_tap_ms = -1000
					else:
						camera_tap_ms = now
				else:
					camera_tap_ms = -1000
				camera_id = -1 if camera_touches.is_empty() else int(camera_touches.keys()[0])
			return
		if spectating:
			return
		if event.pressed:
			if not auto_fire and fire_control == 0 and event.position.distance_to(fire_center) <= 49 * fire_size:
				fire_id = event.index
				fire_tap = true
				fire_age = 0.0
				queue_redraw()
				return
			# Power buttons sit between the thumb controls, so they are tested first.
			var slot = power_at(event.position)
			if slot >= 0:
				request_power(slot)
				return
			if event.position.y < touch_top:
				return
			# The pilot fires by itself, so any press down here takes hold of the stick,
			# wherever the thumb lands.
			if move_id < 0:
				move_id = event.index
				move_center = event.position
				if not auto_fire and fire_control == 1:
					fire_tap = true
					fire_age = 0.0
		else:
			if event.index == fire_id: fire_id = -1
			if event.index == move_id:
				move_id = -1
				move_vector = Vector2.ZERO
				move_center = move_home
	if event is InputEventScreenDrag and camera_touches.has(event.index):
		if camera_touches.size() >= 2:
			# Two fingers: the pinch zooms.
			var before = camera_span()
			camera_touches[event.index] = event.position
			var after = camera_span()
			if before > 1.0 and after > 1.0:
				camera_zoom *= after / before
		else:
			var step: Vector2 = event.position - camera_touches[event.index]
			camera_touches[event.index] = event.position
			camera_travel += step
			if camera_axis == "" and camera_travel.length() > CAMERA_AXIS_LOCK:
				camera_axis = "x" if absf(camera_travel.x) >= absf(camera_travel.y) else "y"
			if camera_axis == "x":
				camera_drag.x += step.x
			elif camera_axis == "y":
				camera_drag.y += step.y
		return
	if event is InputEventScreenDrag and event.index == move_id:
		move_vector = ((event.position - move_center) / 44).limit_length()
	ask_redraw()

func on_map(at: Vector2) -> bool:
	# The arena between the top cards and the thumb band: where the camera is steered.
	var top: float = score_rect.end.y
	for rect in card_rects:
		top = maxf(top, rect.end.y if vertical else 0.0)
	# In third person the look-round takes most of the screen: only the thumb band at the
	# bottom still moves the pilot.
	var bottom: float = touch_top
	if arena_view != null and is_instance_valid(arena_view) and arena_view.chase:
		bottom = maxf(touch_top, size.y * 0.7)
	return at.y > top + 6 and at.y < bottom

func camera_span() -> float:
	if camera_touches.size() < 2:
		return 0.0
	var points = camera_touches.values()
	return (points[0] as Vector2).distance_to(points[1])

func face(font_size: int, bold: bool) -> Font:
	return (font_title if font_size >= 17 else font_bold) if bold else font

# While the HUD paints itself, words, pictures and strokes wait in these queues and go down
# after the flat shapes, grouped by what they are drawn from. Shapes all come from the kit's
# atlas and text from three fonts, so a frame of the match HUD is a handful of batches
# instead of one draw call for every disc, bar and label.
var batching = false
var text_queue: Dictionary = {}
var late_queue: Array = []

func write(text: String, pos: Vector2, font_size: int, color: Color, bold: bool = false, outline: int = 0, outline_color: Color = INK) -> void:
	var f = face(font_size, bold)
	if batching:
		# Every font size is its own glyph atlas, so the words are grouped by face and size.
		var key = [f, font_size]
		if not text_queue.has(key):
			text_queue[key] = []
		text_queue[key].append([text, pos, font_size, color, outline, outline_color])
		return
	if outline > 0:
		draw_string_outline(f, pos, tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, outline, outline_color)
	draw_string(f, pos, tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func centered(text: String, pos: Vector2, font_size: int, color: Color, bold: bool = false, outline: int = 0, outline_color: Color = INK) -> void:
	var f = face(font_size, bold)
	var width = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	write(text, pos - Vector2(width * 0.5, 0), font_size, color, bold, outline, outline_color)

func later(step: Callable) -> void:
	# Pictures and strokes: after the shapes, before the words.
	if batching:
		late_queue.append(step)
	else:
		step.call()

func flush_batches() -> void:
	batching = false
	for step in late_queue:
		step.call()
	late_queue.clear()
	# Outlines first, all of them, so a neighbour's outline never cuts into a word.
	for key in text_queue:
		for item in text_queue[key]:
			if item[4] > 0:
				draw_string_outline(key[0], item[1], tr(item[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, item[2], item[4], item[5])
	for key in text_queue:
		for item in text_queue[key]:
			draw_string(key[0], item[1], tr(item[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, item[2], item[3])
	text_queue.clear()

func panel(rect: Rect2, color: Color = Color(UiKit.PANEL, 0.92), rim: Color = UiKit.PANEL_EDGE) -> void:
	UiKit.plate(self, rect, color, rim, 4.0)

func update_match(rules, status: String) -> void:
	# The HUD only reads display fields; no full network snapshot allocation per frame.
	match_data = {"players": rules.players, "bricks": rules.bricks, "scores": rules.scores, "phase": rules.phase, "timer": rules.timer, "clock": rules.match_clock, "winner": rules.winner, "powers": rules.powers, "loadouts": rules.loadouts, "brick_lives": rules.brick_lives}
	for t in range(2):
		var hp = rules.team_health(t)
		if rules.phase == "play" and wall_health[t] >= 0 and hp != wall_health[t]:
			var difference = hp - wall_health[t]
			wall_delta[t] = wall_delta[t] + difference if wall_delta_time[t] > 0.8 and signi(wall_delta[t]) == signi(difference) else difference
			wall_delta_time[t] = 1.35
		elif rules.phase == "countdown":
			wall_delta_time[t] = 0
		if wall_health[t] < 0 or rules.phase == "countdown":
			wall_display[t] = float(hp)
			wall_trail[t] = float(hp)
		wall_health[t] = hp
	network_status = status
	if is_instance_valid(host_ai_button):
		host_ai_button.visible = (mode == "host" and (network_status.begins_with("IP:") or network_status == "À espera do rival…")) or offer_ai
	# An online guest gets the buttons too: there is no host to restart the match.
	var finished = mode != "menu" and rules.phase == "finished" and (mode != "client" or online)
	var in_campaign = not level_info.is_empty()
	var marathon = level_info.get("marathon", false)
	replay.visible = finished and not (marathon and level_result == "won")
	replay.text = (tr("REPETIR NÍVEL") if level_result == "won" else tr("TENTAR DE NOVO")) if in_campaign else (tr("NOVA PARTIDA ONLINE") if online else tr("JOGAR NOVAMENTE"))
	if marathon:
		replay.text = "NOVA MARATONA"
	# In the story a lost match can still move on (HÉLIO's lesson): has_next says so.
	next_button.visible = finished and in_campaign and (level_result == "won" or level_info.get("story", false) or level_info.get("ranked", false)) and level_info.get("has_next", false)
	# Only one bright button at a time: replay steps back when a next level is offered.
	paint_button(replay, not next_button.visible)
	next_button.text = tr("PRÓXIMO RIVAL  →") if marathon else tr("PRÓXIMO NÍVEL  →")
	var ranked_match: bool = level_info.get("ranked", false)
	if ranked_match:
		next_button.text = tr("PRÓXIMA RANQUEADA  →")
		replay.visible = false
	levels_button.visible = finished and in_campaign and not marathon and not ranked_match
	# In the story the second button is the shop: lost to a boss, buy the powers to beat it.
	levels_button.text = tr("LOJA DE PODERES") if level_info.get("story", false) else tr("NÍVEIS")
	place_result_buttons()
	ask_redraw()

func pilot_hue(team: int, fallback: Color) -> Color:
	# The card shows the pilot in the colour it is actually flying in.
	return Color(String(team_hues[team])) if team < team_hues.size() and String(team_hues[team]) != "" else fallback

func portrait(center: Vector2, color: Color, stunned: bool, skin: int = 0, canvas: CanvasItem = null, tint: bool = false, zoom: float = 1.0) -> void:
	# `canvas` lets the skins panel draw the same avatar inside its own preview controls.
	# The robots are rendered from their real models by tools/render_portraits.gd; a boss not
	# yet beaten shows as a silhouette in its team colour.
	var c: CanvasItem = canvas if canvas != null else self
	# A locked hard skin stands in the dark like in the hangar view, only its neon alight.
	var dark: Texture2D = dark_portrait(skin) if tint else null
	UiKit.disc(c, center, 46 * zoom, Color(color, 0.1))
	UiKit.ring(c, center, 46 * zoom, Color(color, 0.45))
	var picture: Texture2D = dark if dark != null else robot_portrait(skin, stunned)
	if picture == null:
		return
	# A locked pilot's portrait is almost black: a shape to win, not a look to copy.
	var tone = Color(0.1, 0.1, 0.13, 1.0) if tint and dark == null else Color.WHITE
	var frame = Rect2(center - Vector2(52, 58) * zoom, Vector2(104, 104) * zoom)
	if c == self:
		later(func(): draw_texture_rect(picture, frame, false, tone))
	else:
		c.draw_texture_rect(picture, frame, false, tone)

var portrait_cache: Dictionary = {}

func dark_portrait(skin: int) -> Texture2D:
	# The silhouette with only the neon lit, rendered for every hard skin (render_portraits.gd).
	if skin < 0 or skin >= Robots.STATION_SKIN:
		return null
	var path = "res://art/robots/portraits/cast_%d_dark.png" % skin
	if not portrait_cache.has(path):
		portrait_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return portrait_cache[path]

func robot_portrait(skin: int, stunned: bool) -> Texture2D:
	var name = ("road_%d" % posmod(skin - Robots.STATION_SKIN, 10)) if skin >= Robots.STATION_SKIN else ("cast_%d" % clampi(skin, 0, Robots.cast().size() - 1))
	var path = "res://art/robots/portraits/%s%s.png" % [name, "_dizzy" if stunned else ""]
	if not portrait_cache.has(path):
		portrait_cache[path] = load(path) if ResourceLoader.exists(path) else null
	return portrait_cache[path]

func player_card(rect: Rect2, side: int, t: int) -> void:
	# Tall side cards in landscape; wide strips beside each goal in portrait. The rim and the
	# tab on top are in the team's colour, so which card is whose reads before any word.
	var color = CYAN if t == 0 else CORAL
	var at = rect.position
	panel(rect, Color(UiKit.PANEL, 0.93), Color(color, 0.55))
	var is_left = rect.get_center().x < size.x * 0.5
	UiKit.box(self, Rect2(at.x + (18.0 if is_left else rect.size.x - 58.0), at.y - 4, 40, 7), color, Color.TRANSPARENT, true)
	var role = "TU" if side == 0 else ("ADVERSÁRIO / IA" if mode == "pve" else "ADVERSÁRIO")
	if side == 1 and not level_info.is_empty():
		role = (tr("RIVAL %d") % level_info.number) if level_info.get("marathon", false) else (tr("BOSS · NÍVEL %d") % level_info.number)
	var pilot = "NOVA" if t == 0 else "EMBER"
	if side == 1 and not level_info.is_empty():
		pilot = level_info.boss_name
	var count = 0
	var health = 0
	var per_team: int = match_data.bricks.size() / 2
	for i in range(per_team):
		var data: Dictionary = match_data.bricks[t * per_team + i]
		if data.alive:
			count += 1
		health += data.hp
	var capacity = per_team * int(match_data.get("brick_lives", 3))
	var status = tr("BALIZA ABERTA") if count == 0 else tr("%d TIJOLOS · %d/%d") % [count, health, capacity]
	var status_color = UiKit.DANGER if count == 0 else MUTED
	var stunned: bool = match_data.players[t].stun > 0
	var tips = [["Move-te para apontar", WHITE, false], ["Dispara sozinho, sempre em frente" if auto_fire else ("Toca no joystick / Espaço / rato para disparar" if fire_control == 1 else "TIRO / Espaço / rato para disparar"), MUTED, false]]
	if side == 1:
		tips = [["BOOST: 2 NOS TIJOLOS", SUN, true], ["5 acertos · pausa 0,5 s", MUTED, false]]
	if vertical:
		var avatar_x = at.x + 46.0 if side == 0 else at.x + rect.size.x - 46.0
		var content_x = at.x + 92.0 if side == 0 else at.x + 12.0
		var avatar_center = Vector2(avatar_x, at.y + 45)
		# The pilot's face is what the eye goes to, so it gets the room.
		UiKit.disc(self, avatar_center, 40.0, Color(UiKit.FIELD, 0.9))
		portrait(avatar_center, pilot_hue(t, color), stunned, team_skins[t], null, team_tints[t], 0.88)
		var disp_name = pilot
		if disp_name.length() > 8 and rect.size.x < 190:
			disp_name = disp_name.substr(0, 7) + "."
		write(disp_name, Vector2(content_x, at.y + 28), 18, color, true)
		player_life_bar_compact(Vector2(content_x, at.y + 38), match_data.players[t].hp, color)
		# The wall count is what both pilots watch, so it never leaves the card. Whatever else
		# there is to say — a stun, the rival's charged powers — takes the line under it.
		write(status, Vector2(content_x, at.y + 64), 11, status_color, true)
		if stunned:
			write(tr("⚡ ATORDOADO %.1fs") % match_data.players[t].stun, Vector2(content_x, at.y + 84), 12, UiKit.SUN_INK, true)
		elif side == 1 and match_data.has("powers") and t < match_data.powers.size():
			power_pips(Vector2(content_x, at.y + 84), t)
	else:
		var center = at.x + 100
		write(role, at + Vector2(17, 26), 10, MUTED, true)
		UiKit.disc(self, Vector2(center, at.y + 85), 46.0, Color(UiKit.FIELD, 0.9))
		portrait(Vector2(center, at.y + 85), pilot_hue(t, color), stunned, team_skins[t], null, team_tints[t])
		centered(pilot, Vector2(center, at.y + 150), 24, color, true)
		player_life_bar(Vector2(center - 47, at.y + 160), match_data.players[t].hp, color)
		centered(status, Vector2(center, at.y + 212), 10, status_color, true)
		# Your own hints go under the power buttons, which hang below your card; the rival's
		# take the same band on the other side, where the buttons never reach.
		var tip_x = 49.0 if side == 0 else size.x - 221
		var tip_y = 556.0 if side == 0 else 437.0
		write(tips[0][0], Vector2(tip_x, tip_y), 13, tips[0][1], tips[0][2], 4)
		write(tips[1][0], Vector2(tip_x, tip_y + 24), 12, tips[1][1], tips[1][2], 4)
		if side == 1:
			power_pips(Vector2(tip_x, tip_y + 48), t)

	# A separate status band reaches from the outer card edge to its score digit.
	var digit_x = score_rect.get_center().x + (-22.0 if is_left else 22.0)
	var bar_left = rect.position.x if is_left else digit_x
	var bar_right = digit_x if is_left else rect.end.x
	var bar_y = rect.end.y + 10.0 if vertical else score_rect.end.y + 12.0
	wall_life_bar(Rect2(bar_left, bar_y, bar_right - bar_left, 24), t, health, capacity, color)

func wall_life_bar(rect: Rect2, t: int, hp: int, capacity: int, color: Color) -> void:
	var mirrored = rect.get_center().x > size.x * 0.5
	var total = float(maxi(capacity, 1))
	var ratio = clampf(maxf(0, wall_display[t]) / total, 0, 1)
	var trail = clampf(maxf(0, wall_trail[t]) / total, 0, 1)
	var healing = wall_delta[t] > 0 and wall_delta_time[t] > 0
	var pulse = clampf(wall_delta_time[t] / 1.35, 0, 1)
	var glow = Color("85ffb2") if healing else Color("ff7a86")
	if pulse > 0:
		UiKit.box(self, rect.grow(3), Color(glow, pulse * 0.16), Color(glow, pulse * 0.4), true)
	UiKit.box(self, rect.grow_side(SIDE_BOTTOM, 3), UiKit.LIP, Color.TRANSPARENT, true)
	UiKit.box(self, rect, UiKit.FIELD, Color(color, 0.6), true)
	var inner = rect.grow(-3)
	if trail > ratio:
		UiKit.box(self, Rect2(Vector2(inner.end.x - inner.size.x * trail if mirrored else inner.position.x, inner.position.y), Vector2(inner.size.x * trail, inner.size.y)), Color("ffb070"), Color.TRANSPARENT, true)
	if ratio > 0:
		var fill = UiKit.DANGER if hp < capacity * 0.25 else color
		if healing: fill = fill.lerp(Color("9effbd"), pulse * 0.6)
		var filled = Rect2(Vector2(inner.end.x - inner.size.x * ratio if mirrored else inner.position.x, inner.position.y), Vector2(inner.size.x * ratio, inner.size.y))
		UiKit.box(self, filled, fill, Color.TRANSPARENT, true)
		# A glossy strip along the top, the way the robots' plates catch the light.
		UiKit.box(self, Rect2(filled.position + Vector2(3, 2), Vector2(maxf(0, filled.size.x - 6), 4)), Color(WHITE, 0.35), Color.TRANSPARENT, true)
	if wall_display[t] > capacity:
		var bonus = inner.size.x * (wall_display[t] - capacity) / wall_display[t]
		UiKit.fill(self, Rect2(Vector2(inner.position.x if mirrored else inner.end.x - bonus, inner.position.y + 2), Vector2(bonus, inner.size.y - 4)), UiKit.GOLD)
	centered(tr("MURALHA  %d / %d") % [hp, capacity], Vector2(rect.get_center().x, rect.position.y + 17), 12, WHITE, true, 6, Color(UiKit.LIP, 0.9))
	if wall_delta_time[t] > 0:
		var amount = int(wall_delta[t])
		var lift = (1.35 - wall_delta_time[t]) * 5
		var tint = Color("a4ffc0") if amount > 0 else Color("ff8f9a")
		tint.a = minf(1, wall_delta_time[t] * 3)
		# Under the bar, at its outer end: above it the badge ran into the scoreboard.
		var badge = Rect2(rect.end.x - 55 if mirrored else rect.position.x, rect.end.y + 6 + lift, 55, 21)
		UiKit.box(self, badge, Color(UiKit.PANEL, tint.a * 0.95), Color(tint, tint.a * 0.6), true)
		centered(("+" if amount > 0 else "") + str(amount), Vector2(badge.get_center().x, badge.position.y + 16), 17, tint, true)

func player_life_bar_compact(at: Vector2, hp: int, color: Color) -> void:
	for i in range(5):
		UiKit.box(self, Rect2(at + Vector2(i * 15, 0), Vector2(12, 7)), color if i < hp else UiKit.EMPTY, Color.TRANSPARENT, true)

func power_pips(at: Vector2, t: int) -> void:
	# Which of the rival's powers are charged, in the same colours as your own buttons.
	if not match_data.has("powers") or t >= match_data.powers.size():
		return
	var state: Dictionary = match_data.powers[t]
	write("PODERES", at, 10, MUTED, true)
	for index in range(Rules.POWER_SLOTS):
		var id = match_loadout(t, index)
		var cost: int = int(Powers.entry(id).get("charge", 0))
		var ready: bool = cost > 0 and state.charge[index] >= cost
		UiKit.disc(self, at + Vector2(62 + index * 16, -4), 5, Rules.power_color(id) if ready else UiKit.EMPTY)

func player_life_bar(at: Vector2, hp: int, color: Color) -> void:
	# Five separate cells stay legible on small displays and make every hit clear.
	for i in range(5):
		UiKit.box(self, Rect2(at + Vector2(i * 20, 0), Vector2(16, 8)), color if i < hp else UiKit.EMPTY, Color.TRANSPARENT, true)

func _draw() -> void:
	if font == null:
		return
	batching = true
	draw_hud()
	flush_batches()
	if is_instance_valid(icon_layer):
		icon_layer.queue_redraw()

func draw_logo(at: Vector2, big: bool) -> void:
	# A bolt on a little screen, like the robots' faces.
	var r = 19.0 if big else 14.0
	UiKit.disc(self, at, r, Color(UiKit.PANEL, 0.9))
	UiKit.ring(self, at, r, Color(SUN, 0.8))
	var k = r / 14.0
	var bolt = PackedVector2Array([at + Vector2(4, -10) * k, at + Vector2(-5, 1) * k, at + Vector2(3, 1) * k, at + Vector2(-3, 10) * k])
	later(func(): draw_polyline(bolt, SUN, 2.4 * k, smooth))
	write("CHARGE ARENA", at + Vector2(r + 12, -1 if big else 0), 19 if big else 17, WHITE, true)
	write("CIRCUITO AURORA", at + Vector2(r + 13, 15 if big else 13), 9 if big else 8, MUTED, true)

func banner_accent() -> Color:
	# The colour of the moment: your team's for your goal, the rival's for theirs, the sun
	# for a win and red for a loss.
	var mine = CYAN if team == 0 else CORAL
	var theirs = CORAL if team == 0 else CYAN
	match match_data.phase:
		"goal":
			return mine if match_data.winner == team else theirs
		"finished":
			return SUN if match_data.winner == team and level_result != "lost" else UiKit.DANGER
	return SUN

func clock_text() -> String:
	var seconds: int = int(match_data.get("clock", 0.0))
	return "%02d:%02d" % [seconds / 60, seconds % 60]

func draw_hud() -> void:
	var top = Vector2(0, safe_top)
	var bottom = size.y - safe_bottom
	if mode != "menu":
		draw_logo(Vector2(28, 26) + top if vertical else Vector2(49, 47) + top, not vertical)
	if mode == "menu":
		if not map_overlay.visible:
			draw_lobby_backdrop()
		# Flavour for the menu alone. In a match that strip belongs to the stick's caption and
		# to the frame counter, and the three of them were landing on top of each other.
		if not vertical:
			write("ARENA 01   /   AURORA", Vector2(34, bottom - 24), 10, MUTED, true)
			write("ENCONTRA O TEU ÂNGULO", Vector2(size.x - 204, bottom - 24), 10, MUTED, true)
		# The pilot's name belongs to the lobby, not to the map tour behind the picker.
		if not map_overlay.visible:
			draw_menu_level()
		return
	if match_data.is_empty():
		return
	draw_result_shade()
	var s = score_rect.position
	panel(score_rect, Color(UiKit.PANEL, 0.94), Color(SUN, 0.5))
	var digits = str(match_data.scores[0]) + "  :  " + str(match_data.scores[1])
	if vertical:
		var round_text = tr("1º A %d GOLOS") % Rules.WIN_SCORE
		if not level_info.is_empty():
			round_text = (tr("RIVAL %d") % level_info.number) if level_info.get("marathon", false) else (tr("NÍVEL %d") % level_info.number)
		centered(round_text, Vector2(score_rect.get_center().x, s.y + 20), 10, UiKit.SUN_INK, true)
		centered(digits, Vector2(score_rect.get_center().x, s.y + 52), 32, WHITE, true)
		# The match clock, counting up while the ball is in play.
		centered(clock_text(), Vector2(score_rect.get_center().x, s.y + 73), 13, UiKit.SUN_INK, true)
	else:
		UiKit.disc(self, s + Vector2(23, 30), 5, CYAN)
		write("NOVA", s + Vector2(36, 35), 12, CYAN, true)
		centered(digits, Vector2(score_rect.get_center().x, s.y + 43), 34, WHITE, true)
		write("EMBER", s + Vector2(218, 35), 12, CORAL, true)
		UiKit.disc(self, s + Vector2(284, 30), 5, CORAL)
		var mode_at = Vector2(38, 142)
		var mode_name = "TREINO / PvE" if mode == "pve" else "DUELO / PvP"
		if not level_info.is_empty():
			mode_name = (tr("MARATONA · RIVAL %d") % level_info.number) if level_info.get("marathon", false) else (tr("CAMPANHA · NÍVEL %d") % level_info.number)
		write(mode_name, mode_at, 12, UiKit.SUN_INK, true, 4)
		write(tr("PRIMEIRO A %d GOLOS") % Rules.WIN_SCORE, mode_at + Vector2(0, 23), 10, MUTED, true, 4)
		centered(clock_text(), Vector2(score_rect.get_center().x, s.y + 15), 11, UiKit.SUN_INK, true)
	for side in range(2):
		player_card(card_rects[side], side, team if side == 0 else 1 - team)
	var p: Dictionary = match_data.players[team]
	if spectating:
		# Nobody's pilot to steer: a caption where the stick would be.
		centered("3 CONTRA 3  ·  A VER AS IA", Vector2(size.x * 0.5, size.y - safe_bottom - 30), 15, UiKit.SUN_INK, true, 5, Color(UiKit.NIGHT, 0.7))
		draw_moment()
		return
	if p.stun > 0:
		var banner = stun_banner_rect()
		panel(banner, Color(UiKit.PANEL, 0.95), Color(SUN, 0.7))
		centered(tr("PARALISADO   %.1f s") % p.stun, Vector2(banner.get_center().x, banner.get_center().y + 6), 17, UiKit.SUN_INK, true)
	draw_moment()
	var result_up: bool = result_bar_top >= 0.0 and (next_button.visible or replay.visible or levels_button.visible)
	if not result_up:
		draw_stick()
	if defense_notice_time > 0 and match_data.phase == "play":
		# A warning, not news: red plate, white capitals, and it sits over your own half.
		var notice_at = Vector2(arena_rect.get_center().x, arena_rect.position.y + 28) if vertical else Vector2(size.x * 0.5, 145)
		var plate = Rect2(notice_at - Vector2(184, 25), Vector2(368, 42))
		var fade = clampf(defense_notice_time * 3.0, 0.0, 1.0)
		UiKit.plate(self, plate, Color(UiKit.DANGER.darkened(0.15), 0.95 * fade), Color(WHITE, 0.35 * fade), 4.0)
		centered(defense_notice, notice_at + Vector2(0, 5), 17, Color(WHITE, fade), true)
	if not result_up:
		draw_powers()
	else:
		# The power sigils live on their own layer: without the keys they go too.
		icon_marks.clear()
		coach_at = Vector2(-1, -1)

func draw_moment() -> void:
	# The big words in the middle: the countdown, a goal, the end of the match.
	var message = ""
	var sub = ""
	var detail = ""
	if network_status != "":
		message = tr(network_status)
	elif match_data.phase == "countdown":
		message = str(maxi(1, ceili(match_data.timer)))
		sub = "AZUIS CONTRA VERMELHOS" if spectating else "PREPARA O TEU DISPARO"
		if not level_info.is_empty():
			sub = tr("NÍVEL %d · %s") % [level_info.number, level_info.name.to_upper()]
			detail = level_info.challenge
			if level_info.get("marathon", false):
				sub = tr("MARATONA · RIVAL %d") % level_info.number
				detail = tr("%s · recorde: %d vitórias") % [level_info.boss_name, int(level_info.get("record", 0))]
			elif level_info.get("ranked", false):
				sub = tr("RANQUEADA · %s") % String(level_info.get("rank_title", ""))
				detail = tr("%s · bot a %d%%") % [level_info.boss_name, int(level_info.get("bot", 0))]
	elif match_data.phase == "goal":
		message = "GOLO!" if match_data.winner == team else "GOLO DO RIVAL"
		sub = "NOVA RONDA A SEGUIR"
		if spectating:
			message = "GOLO DOS AZUIS!" if match_data.winner == 0 else "GOLO DOS VERMELHOS!"
	elif match_data.phase == "finished":
		message = "VITÓRIA!" if match_data.winner == team else "O RIVAL VENCEU"
		sub = tr("PRIMEIRO A %d GOLOS") % Rules.WIN_SCORE
		if spectating:
			message = "OS AZUIS VENCEM!" if match_data.winner == 0 else "OS VERMELHOS VENCEM!"
		if level_info.get("ranked", false) and level_result != "":
			# RANQUEADA: o escalão depois da partida e o que ela mudou (marcas, série, pontos).
			message = "VITÓRIA!" if level_result == "won" else "DERROTA"
			sub = String(level_info.get("rank_title", ""))
			detail = String(level_info.get("rank_event", ""))
		elif level_info.get("marathon", false) and level_result != "":
			# MARATONA: a win moves on to the next rival; the first defeat ends the run.
			var wins = int(level_info.get("wins", 0))
			if level_result == "won":
				sub = tr("RIVAL %d VENCIDO · SEGUE-SE OUTRO") % level_info.number
			else:
				message = tr("FIM DA MARATONA")
				sub = tr("%d VITÓRIAS SEGUIDAS") % wins
			detail = tr("NOVO RECORDE!") if level_info.get("new_record", false) else tr("Recorde: %d vitórias") % int(level_info.get("record", 0))
		elif level_result == "won":
			sub = tr("NÍVEL %d CONCLUÍDO") % level_info.number
			if not level_info.has_next:
				sub = "A TAÇA É TUA!" if level_info.get("story", false) else "CAMPANHA CONCLUÍDA!"
			elif level_opened:
				sub += tr(" · NÍVEL %d DESBLOQUEADO") % (level_info.number + 1)
			if level_skin != "":
				detail = tr("Skin %s desbloqueada na aba SKINS") % level_skin
		elif level_result == "lost":
			message = "O BOSS VENCEU"
			sub = "TENTA OUTRA VEZ"
			if level_info.get("story", false) and level_info.get("has_next", false):
				# HÉLIO wins his match, and the story moves on anyway.
				sub = "A HISTÓRIA CONTINUA"
			if level_skin != "":
				detail = tr("Skin %s desbloqueada na aba SKINS") % level_skin
	if message == "":
		return
	var c = message_center
	var accent = banner_accent()
	if network_status == "" and match_data.phase == "countdown":
		# The count sits in a big dial, with the level and its challenge on a plate under it.
		UiKit.disc(self, c + Vector2(0, 6), 62, Color(UiKit.LIP, 0.9))
		UiKit.disc(self, c, 62, Color(UiKit.PANEL, 0.95))
		UiKit.ring(self, c, 62, accent)
		UiKit.ring(self, c, 52, Color(accent, 0.3))
		centered(message, c + Vector2(0, 26), 76, WHITE, true, 8, UiKit.INK)
		var half = minf(size.x * 0.5 - 20, maxf(150.0, font_bold.get_string_size(detail if detail != "" else sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x * 0.5 + 24))
		var plate = Rect2(c.x - half, c.y + 80, half * 2, 58 if detail != "" else 40)
		panel(plate)
		centered(sub, Vector2(c.x, plate.position.y + 25), 12, accent, true)
		if detail != "":
			centered(detail, Vector2(c.x, plate.position.y + 45), 12, MUTED)
		return
	# A ribbon across the field: the word huge in the title face, outlined in ink so it
	# holds over the busiest arena, and a stripe of the moment's colour along the top.
	var width = minf(size.x - 32, maxf(360.0, font_title.get_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, -1, 52).x + 80))
	c.y -= 18
	var plate = Rect2(c.x - width * 0.5, c.y - 66, width, 132 if detail == "" else 150)
	UiKit.plate(self, plate, Color(UiKit.PANEL, 0.96), Color(accent, 0.8), 7.0)
	UiKit.box(self, Rect2(plate.position.x + 26, plate.position.y - 5, plate.size.x - 52, 10), accent, Color.TRANSPARENT, true)
	var big = 52 if message.length() < 12 else 34
	centered(message, Vector2(c.x, c.y + 10), big, WHITE, true, 10, UiKit.INK)
	centered(sub, Vector2(c.x, c.y + 42), 13, accent, true)
	if detail != "":
		centered(detail, Vector2(c.x, c.y + 64), 12, MUTED)

var ready_pulse = 0.0
var was_cooling = false

func fire_press(age: float) -> float:
	# 100% → 94% at once → 103% → 100%, all inside a sixth of a second.
	if age < 0.03:
		return 0.94
	if age < 0.09:
		return lerpf(0.94, 1.03, (age - 0.03) / 0.06)
	if age < 0.16:
		return lerpf(1.03, 1.0, (age - 0.09) / 0.07)
	return 1.0

func fire_cooldown() -> float:
	# 1 right after a shot, 0 when the gun can fire again.
	if match_data.is_empty() or team >= match_data.players.size():
		return 0.0
	var left: float = float(match_data.players[team].get("cooldown", 0.0))
	var cooling = clampf(left / Rules.FIRE_INTERVAL, 0.0, 1.0)
	if cooling <= 0.0 and was_cooling:
		ready_pulse = 1.0
	was_cooling = cooling > 0.0
	return cooling

func draw_stick() -> void:
	# The stick: grabbed anywhere in the band, it slides the pilot along its arc.
	var stick = move_center
	var held = move_id >= 0
	UiKit.disc(self, stick + Vector2(0, 5), STICK_RADIUS, Color(UiKit.LIP, 0.6))
	UiKit.disc(self, stick, STICK_RADIUS, Color(UiKit.PANEL, 0.9))
	UiKit.ring(self, stick, STICK_RADIUS, Color(UiKit.CARD_EDGE, 0.9))
	UiKit.ring(self, stick, STICK_RADIUS - 12, Color(CYAN, 0.12))
	for side in [-1, 1]:
		var tip = stick + Vector2(side * (STICK_RADIUS - 15), 0)
		var chevron = PackedVector2Array([tip - Vector2(side * 8, 9), tip, tip - Vector2(side * 8, -9)])
		later(func(): draw_polyline(chevron, Color(CYAN, 0.6), 3.0, smooth))
	var knob = stick + move_vector * 39
	UiKit.disc(self, knob + Vector2(0, 4), 27, Color(UiKit.LIP, 0.7))
	UiKit.disc(self, knob, 27, SUN if held else UiKit.CARD_HI)
	UiKit.ring(self, knob, 27, Color(WHITE, 0.35 if held else 0.18))
	UiKit.disc(self, knob + Vector2(-7, -8), 7, Color(WHITE, 0.3 if held else 0.1))
	centered(tr("MOVER, APONTAR E DISPARAR") if not auto_fire and fire_control == 1 else tr("MOVER E APONTAR"), stick + Vector2(0, 86), 10, CYAN, true, 4)
	centered(tr("DISPARO AUTOMÁTICO  ·  MIRA ASSISTIDA") if auto_fire else tr("MIRA ASSISTIDA"), stick + Vector2(0, 101), 9, Color(UiKit.SUN_INK, 0.85), true, 4)
	if not auto_fire and fire_control == 0:
		# TOUCH = SHOT: the key sinks the instant it fires, springs just past its size and
		# settles, while a ring counts the gun back to ready.
		var press = fire_press(fire_age)
		var r = 46 * fire_size * press
		var cooling = fire_cooldown()
		UiKit.disc(self, fire_center + Vector2(0, 5 * press), r, UiKit.SUN_LIP)
		UiKit.disc(self, fire_center, r, SUN.darkened(0.25 * cooling))
		UiKit.ring(self, fire_center, r, Color(WHITE, 0.4))
		if cooling > 0.0:
			var arc_at = fire_center
			var arc_r = r + 6
			var sweep = TAU * (1.0 - cooling)
			later(func(): draw_arc(arc_at, arc_r, -PI * 0.5, -PI * 0.5 + sweep, 40, Color(WHITE, 0.75), 4.0, smooth))
		elif ready_pulse > 0.0:
			UiKit.ring(self, fire_center, r + 6 + (1.0 - ready_pulse) * 10.0, Color(WHITE, ready_pulse * 0.7))
		centered("TIRO", fire_center + Vector2(0, 7), 20, INK, true)

func stun_banner_rect() -> Rect2:
	# Over the thumb band on a phone, under the score on a wide screen.
	var mid = size.x * 0.5
	if vertical:
		return Rect2(mid - 130, move_home.y - STICK_RADIUS - 52, 260, 36)
	return Rect2(mid - 130, size.y - 77, 260, 36)

func draw_powers() -> void:
	# Power colours identify the kit; gold marks readiness and the larger ultimate collar.
	# The sigils stay in their cached atlas above the plates and progress rings.
	icon_marks.clear()
	coach_at = Vector2(-1, -1)
	if not match_data.has("powers") or team >= match_data.powers.size():
		return
	var state: Dictionary = match_data.powers[team]
	for index in range(power_centers.size()):
		var center: Vector2 = power_centers[index]
		var span: float = power_button_radius(index)
		var id = match_loadout(team, index)
		var cost: int = int(Powers.entry(id).get("charge", 0))
		var charge: int = clampi(state.charge[index], 0, maxi(cost, 1))
		# Two things can hold a power back: the bricks that open it the first time, and the
		# clock that runs after every use. The clock takes the button once it is running.
		var cool: float = state.cool[index] if state.has("cool") else 0.0
		var wait: float = maxf(Powers.wait_of(id), 0.001)
		# Frost shuts the whole kit, so no button reads as ready while it holds.
		var frozen: float = state.freeze_time if state.has("freeze_time") else 0.0
		var ready: bool = cost > 0 and charge >= cost and cool <= 0 and frozen <= 0
		var color: Color = Rules.power_color(id)
		var running: bool = (Powers.base_id(id) == "rapid" and state.rapid_time > 0) or (Powers.base_id(id) == "laser" and state.laser_time > 0)
		var charging: bool = Powers.is_ultimate(id) and state.get("ultimate_windup", 0.0) > 0
		var ultimate: bool = index == Rules.POWER_SLOTS - 1
		var pressed: bool = power_flash[index] > 0
		var sink = 2.0 if pressed else 0.0
		if ready or pressed:
			UiKit.disc(self, center, span + 7, Color(SUN if ultimate else color, 0.18))
		UiKit.disc(self, center + Vector2(0, 5), span, Color(UiKit.LIP, 0.75))
		UiKit.disc(self, center + Vector2(0, sink), span, Color(UiKit.PANEL, 0.95))
		UiKit.ring(self, center + Vector2(0, sink), span, Color(color, 0.6) if cost > 0 else Color(UiKit.CARD_EDGE, 0.6))
		if ready or pressed:
			UiKit.ring(self, center + Vector2(0, sink), span + 3, Color(SUN, 0.95 if ultimate else 0.75))
		elif ultimate:
			UiKit.ring(self, center, span + 3, Color(BRASS, 0.35))
		# A darkened power face leaves the seconds readable throughout its cooldown.
		var face_color = color if pressed else (color.darkened(0.04) if ready else color.lerp(UiKit.PANEL, 0.72))
		if cool > 0 or frozen > 0:
			face_color = color.lerp(UiKit.FIELD, 0.84)
		elif charging:
			face_color = color.lerp(UiKit.PANEL, 0.35)
		if cost <= 0:
			face_color = UiKit.CARD
		UiKit.disc(self, center + Vector2(0, sink), span - 10, face_color)
		# The ring is whichever of the two is still counting: the bricks before the first
		# use, the clock after it.
		var filled: float = (1.0 - frozen / Rules.FREEZE_SECONDS) if frozen > 0 else ((1.0 - cool / wait) if cool > 0 else (float(charge) / maxi(cost, 1)))
		# A continuous recessed track separates progress from the decorative outer rim.
		UiKit.ring(self, center + Vector2(0, sink), span - 5, Color(UiKit.LIP, 0.82))
		if filled > 0 and cost > 0 and not ready:
			var arc_at = center + Vector2(0, sink)
			var arc_color = Color(color, 0.9)
			# Fills clockwise from the top, so a glance is enough to read the progress.
			later(func(): draw_arc(arc_at, span - 5, -PI * 0.5, -PI * 0.5 + TAU * clampf(filled, 0, 1), 48, arc_color, 5.0, smooth))
		if charging:
			# The gold sweep tightens toward release, distinct from the cooldown's colour.
			var wind = clampf(1.0 - state.ultimate_windup / Rules.ULTIMATE_WINDUP, 0.0, 1.0)
			var wind_radius = span + 6 - wind * 7
			UiKit.ring(self, center, wind_radius, Color(SUN, 0.28))
			later(func():
				draw_arc(center, wind_radius, -PI * 0.5, -PI * 0.5 + TAU * wind, 48, Color(SUN, 0.95), 3.5, smooth))
		elif ready:
			UiKit.ring(self, center + Vector2(0, sink), span - 5, Color(SUN, 0.82))
		if ultimate:
			# Three small metal inlays distinguish this slot even while it is uncharged.
			var inlay_color = Color(SUN, 0.95 if ready or charging else 0.45)
			later(func():
				for angle in [-0.20, 0.0, 0.20]:
					var direction = Vector2(sin(angle), -cos(angle))
					draw_line(center + direction * (span - 1), center + direction * (span - 6), inlay_color, 2.5, smooth))
		# Dark ink on bright colours, light ink on darker ones, without changing power hues.
		var face_ink = INK if (ready or pressed) and face_color.get_luminance() > 0.55 else WHITE
		icon_marks.append([Powers.base_id(id), center + Vector2(0, -span * 0.26 + sink), face_ink if ready or pressed or charging else Color(WHITE, 0.8), span / POWER_RADIUS])
		if ready and power_shop != null and not power_shop.tutorial_done:
			coach_at = center
		var caption = "PRONTO" if ready else "%d/%d" % [charge, cost]
		if cool > 0:
			# Counting down: whole seconds while there is time, tenths in the last one.
			caption = ("%.0f s" % ceilf(cool)) if cool >= 1.0 else ("%.1f s" % cool)
		if frozen > 0:
			caption = "GELADO"
		if cost <= 0:
			caption = "EM BREVE"
		elif charging:
			caption = "%.1f s" % state.ultimate_windup
		elif running:
			caption = "%.1f s" % (state.laser_time if id == "laser" else state.rapid_time)
		var zoom = span / POWER_RADIUS
		var timer: bool = cool > 0 or charging or running
		centered(caption, center + Vector2(0, span * 0.38 + sink), roundi((15 if timer else 12) * zoom), face_ink, true)
		# The name goes under the button, not inside it: the ring is forty pixels across, and
		# with the icon and the charge already in there the name was crossing the rim.
		centered(Rules.power_label(id), center + Vector2(0, span + 19), roundi(11 * zoom), Color(WHITE, 0.95 if ready or pressed else 0.6), true, 4, Color(UiKit.NIGHT, 0.8))
	if coach_at.x >= 0:
		draw_power_coach(coach_at)

func draw_power_coach(at: Vector2) -> void:
	# The mini tutorial of a pilot's first matches: the first time a power lights up, a bubble
	# over it says what to do, with an arrow bouncing at the key, until a power is used once.
	var bounce = absf(sin(Time.get_ticks_msec() * 0.006)) * 10.0
	var tip = at + Vector2(0, -POWER_RADIUS - 14 - bounce)
	var text = tr("PODER PRONTO! TOCA AQUI")
	var width = font_bold.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 32
	var box = Rect2(Vector2(clampf(tip.x - width * 0.5, 12, size.x - width - 12), tip.y - 64), Vector2(width, 42))
	draw_style_box(style(UiKit.SUN, Color(INK, 0.5), 14), box)
	draw_string(font_bold, box.position + Vector2(16, 28), tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-12, -22), tip + Vector2(12, -22)]), UiKit.SUN)
	draw_arc(at, POWER_RADIUS + 6 + bounce * 0.6, 0, TAU, 48, Color(UiKit.SUN, 0.9 - bounce * 0.05), 4.0, smooth)

# --- power icons, rendered in Blender (tools/blender/power_icons.py) -------------------------
# Every icon is a rubber coin with its object on it. They are packed once into one atlas so the
# keys stamp them in a single batch.
const POWER_ART = "res://art/ui/powers/%s.png"
# The pilots' plain ultimates borrow the icon of the power they are built on.
const ICON_OF = {"b_charge": "blast", "b_quick": "rapid", "b_fan": "air", "b_salvo": "volley", "b_hail": "meteors",
	"b_spark": "thunder", "b_patch": "weld", "b_bar": "walls", "b_push": "stun", "b_slow": "freeze", "b_forge": "surge",
	"b_aim": "magnet", "b_drill": "pierce"}
static var power_art: Dictionary = {}
const SIGIL_CELL = 88
var icon_sheet: SubViewport
var icon_layer: Control
var icon_cells: Dictionary = {}
var icon_marks: Array = []
# Where the tutorial bubble points this frame (x < 0: nowhere).
var coach_at := Vector2(-1, -1)

static func power_texture(id: String) -> Texture2D:
	var key = String(ICON_OF.get(id, id))
	if not power_art.has(key):
		var path = POWER_ART % key
		power_art[key] = load(path) if key != "" and ResourceLoader.exists(path) else null
	return power_art[key]

func build_icon_sheet() -> void:
	# The match keys keep the drawn sigils (the Blender coins are the shop's): painted once,
	# white, into an offscreen sheet, and stamped from it in one batch, tinted per key.
	var ids: Array = [""]
	for list in [Powers.CATALOG, Powers.ULTIMATES, Powers.BASIC_ULTIMATES]:
		for entry in list:
			if not ids.has(String(entry.id)):
				ids.append(String(entry.id))
	for index in range(ids.size()):
		icon_cells[ids[index]] = index
	icon_sheet = SubViewport.new()
	icon_sheet.transparent_bg = true
	icon_sheet.disable_3d = true
	icon_sheet.size = Vector2i(SIGIL_CELL * ids.size(), SIGIL_CELL)
	icon_sheet.render_target_update_mode = SubViewport.UPDATE_ONCE
	var painter = Control.new()
	painter.size = Vector2(icon_sheet.size)
	painter.draw.connect(func():
		for index in range(ids.size()):
			power_icon(ids[index], Vector2(index * SIGIL_CELL + SIGIL_CELL * 0.5, SIGIL_CELL * 0.5), Color.WHITE, painter, 2.0, Color(1, 1, 1, 0.62), true))
	icon_sheet.add_child(painter)
	add_child(icon_sheet)
	# The layer sits under every overlay, so the pause screen and the menus still cover it.
	icon_layer = Control.new()
	icon_layer.name = "PowerIcons"
	icon_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The sheet comes out of the viewport premultiplied: white strokes over clear black.
	var blend = CanvasItemMaterial.new()
	blend.blend_mode = CanvasItemMaterial.BLEND_MODE_PREMULT_ALPHA
	icon_layer.material = blend
	icon_layer.draw.connect(draw_icon_layer)
	add_child(icon_layer)
	move_child(icon_layer, 0)

func draw_icon_layer() -> void:
	if icon_sheet == null or mode == "menu":
		return
	var sheet = icon_sheet.get_texture()
	for mark in icon_marks:
		var cell: int = icon_cells.get(mark[0], 0)
		var tint: Color = mark[2]
		var half = SIGIL_CELL * 0.25 * mark[3]
		icon_layer.draw_texture_rect_region(sheet, Rect2(mark[1] - Vector2.ONE * half, Vector2.ONE * half * 2.0), Rect2(cell * SIGIL_CELL, 0, SIGIL_CELL, SIGIL_CELL), Color(tint.r * tint.a, tint.g * tint.a, tint.b * tint.a, tint.a))

func match_loadout(t: int, index: int) -> String:
	# The power on that button: empty while the skin ultimates are still to come.
	var kits: Array = match_data.get("loadouts", [])
	if t < kits.size() and index < kits[t].size():
		return String(kits[t][index])
	return ""

func power_icon(id: String, center: Vector2, color: Color, canvas: CanvasItem = null, scale_value: float = 1.0, accent: Color = Color(BRASS, 0.85), sigil: bool = false) -> void:
	# One sigil per power, all drawn at the same weight inside a 26 px circle. `scale_value`
	# blows the whole drawing up for the bigger keys without redrawing any of it.
	var c: CanvasItem = canvas if canvas != null else self
	var art = null if sigil else power_texture(id)
	if art != null:
		# The Blender coin; a power not yet owned shows faded.
		var r = 17.0 * scale_value
		c.draw_texture_rect(art, Rect2(center - Vector2(r, r), Vector2(r, r) * 2.0), false, Color(1, 1, 1, color.a))
		return
	if not is_equal_approx(scale_value, 1.0):
		c.draw_set_transform(center, 0.0, Vector2.ONE * scale_value)
		power_icon(id, Vector2.ZERO, color, c, 1.0, accent, sigil)
		c.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		return
	var brass = accent
	match id:
		"blast":
			# Blast: a charge core throwing off shards.
			for step in range(6):
				var angle = step * TAU / 6.0 + 0.26
				var direction = Vector2(cos(angle), sin(angle))
				c.draw_line(center + direction * 6.5, center + direction * 12.5, color, 2.0, smooth)
			c.draw_circle(center, 5.0, color, true, -1, smooth)
			c.draw_arc(center, 5.0, 0, TAU, 20, brass, 1.0, smooth)
		"rapid":
			# Machine gun: three rounds leaving a brass barrel.
			c.draw_line(center + Vector2(-13, 9), center + Vector2(-1, 9), brass, 3.0, smooth)
			for row in range(3):
				var y = center.y - 8.0 + row * 8.0
				c.draw_line(Vector2(center.x - 6, y), Vector2(center.x + 5, y), color, 2.0, smooth)
				c.draw_circle(Vector2(center.x + 9, y), 2.2, color, true, -1, smooth)
		"air":
			# Air burst: a fan of pellets out of one muzzle.
			var muzzle = center + Vector2(0, 11)
			c.draw_circle(muzzle, 2.6, brass, true, -1, smooth)
			for spread in [-0.62, -0.21, 0.21, 0.62]:
				var direction = Vector2(sin(spread), -cos(spread))
				c.draw_line(muzzle + direction * 4.0, muzzle + direction * 19.0, color, 2.0, smooth)
		"ghost":
			# Ghost rounds: a shot crossing a pillar it should have hit.
			c.draw_arc(center + Vector2(1, 0), 8.5, 0, TAU, 28, brass, 1.6, smooth)
			c.draw_line(center + Vector2(-13, 0), center + Vector2(9, 0), color, 2.0, smooth)
			c.draw_circle(center + Vector2(12, 0), 3.2, color, true, -1, smooth)
		"laser":
			# Laser: a lance with a widening muzzle.
			c.draw_line(center + Vector2(-12, 9), center + Vector2(11, -8), color, 3.0, smooth)
			c.draw_line(center + Vector2(-13, 11), center + Vector2(-8, 4), brass, 2.4, smooth)
			c.draw_line(center + Vector2(5, -12), center + Vector2(12, -5), Color(color, 0.65), 1.8, smooth)
		"rebuild":
			# Rebuild: a wall stacking itself back up, the top course still landing.
			for row in range(2):
				for column in range(3 - row):
					var at = center + Vector2((column - (2 - row) * 0.5) * 9.0 + 4.5, 9.0 - row * 8.0)
					c.draw_rect(Rect2(at - Vector2(3.8, 3.0), Vector2(7.6, 6.0)), color if row == 0 else Color(color, 0.8), true)
			c.draw_line(center + Vector2(-8, -8), center + Vector2(-1, -12), brass, 1.8, smooth)
			c.draw_line(center + Vector2(8, -8), center + Vector2(1, -12), brass, 1.8, smooth)
		"mirror":
			# Mirror cape: a shot bouncing off a curved shield.
			c.draw_arc(center + Vector2(5, 0), 11.0, PI * 0.58, PI * 1.42, 26, color, 2.4, smooth)
			c.draw_arc(center + Vector2(5, 0), 7.5, PI * 0.58, PI * 1.42, 20, Color(color, 0.4), 1.4, smooth)
			c.draw_line(center + Vector2(-13, -8), center + Vector2(-5, -1), brass, 2.0, smooth)
			c.draw_line(center + Vector2(-5, -1), center + Vector2(-13, 7), brass, 2.0, smooth)
		"walls":
			# Walls: four slabs rising out of the ground, with the gaps between them.
			c.draw_line(center + Vector2(-13, 10), center + Vector2(13, 10), brass, 1.6, smooth)
			for slot in range(4):
				var x = center.x - 10.5 + slot * 7.0
				c.draw_rect(Rect2(Vector2(x - 2.1, center.y - 9.0 + slot % 2 * 2.0), Vector2(4.2, 19.0 - slot % 2 * 2.0)), color, true)
			c.draw_line(center + Vector2(-8, -12), center + Vector2(-8, -16), Color(color, 0.6), 1.6, smooth)
			c.draw_line(center + Vector2(5, -12), center + Vector2(5, -16), Color(color, 0.6), 1.6, smooth)
		"stun":
			# Shock pulse: a ring sweeping outwards with stunned stars above it.
			c.draw_arc(center + Vector2(0, 3), 12.0, PI, TAU, 26, color, 2.2, smooth)
			c.draw_arc(center + Vector2(0, 3), 6.5, PI, TAU, 18, Color(color, 0.55), 1.6, smooth)
			c.draw_circle(center + Vector2(0, 3), 2.6, color, true, -1, smooth)
			for star in [Vector2(-9, -9), Vector2(0, -13), Vector2(9, -9)]:
				var at = center + star
				c.draw_line(at + Vector2(-3, 0), at + Vector2(3, 0), brass, 1.6, smooth)
				c.draw_line(at + Vector2(0, -3), at + Vector2(0, 3), brass, 1.6, smooth)
		"sun_ray", "sun_beam":
			# Sun ray: a broad column out of a sun.
			c.draw_circle(center + Vector2(0, 9), 5.0, color, true, -1, smooth)
			for spread in [-6.0, 0.0, 6.0]:
				c.draw_line(center + Vector2(spread * 0.7, 6), center + Vector2(spread, -13), color, 2.6, smooth)
			c.draw_arc(center + Vector2(0, 9), 9.0, PI, TAU, 18, brass, 1.6, smooth)
		"meteors":
			# Meteors: two rocks with trails.
			for rock in [[Vector2(-7, 2), 4.0], [Vector2(6, 7), 3.0]]:
				var at = center + rock[0]
				c.draw_circle(at, rock[1], color, true, -1, smooth)
				c.draw_line(at + Vector2(6, -11), at, Color(color, 0.5), 2.2, smooth)
			c.draw_line(center + Vector2(13, -13), center + Vector2(3, -3), brass, 2.0, smooth)
		"thunder":
			# Thunder: a bolt with a flash at its foot.
			c.draw_polyline(PackedVector2Array([center + Vector2(2, -13), center + Vector2(-6, 0), center + Vector2(1, 0), center + Vector2(-3, 13)]), color, 2.8, smooth)
			c.draw_arc(center + Vector2(-2, 12), 8.0, PI, TAU, 16, brass, 1.6, smooth)
		"bloom":
			# Bloom: a sprout over a brick, with the +2.
			c.draw_rect(Rect2(center + Vector2(-11, 3), Vector2(22, 9)), color, true)
			c.draw_line(center + Vector2(0, 3), center + Vector2(0, -6), color, 2.2, smooth)
			c.draw_circle(center + Vector2(-5, -8), 4.0, color, true, -1, smooth)
			c.draw_circle(center + Vector2(5, -10), 4.0, brass, true, -1, smooth)
		"singularity":
			# Singularity: a black core with a ring of debris and shots falling in.
			c.draw_arc(center, 12.0, 0, TAU, 28, Color(color, 0.85), 2.0, smooth)
			c.draw_circle(center, 5.6, Color(0.02, 0.03, 0.05, 1.0), true, -1, smooth)
			c.draw_arc(center, 5.6, 0, TAU, 20, brass, 1.6, smooth)
			for way in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				c.draw_line(center + way * 15.0, center + way * 9.0, Color(color, 0.9), 1.8, smooth)
		"sentries":
			# Sentries: two gun platforms side by side, firing upwards.
			for side in [-1, 1]:
				var post = center + Vector2(side * 8, 4)
				c.draw_circle(post, 5.0, color, true, -1, smooth)
				c.draw_circle(post, 2.0, brass, true, -1, smooth)
				c.draw_line(post + Vector2(0, -4), post + Vector2(0, -11), brass, 2.2, smooth)
			c.draw_line(center + Vector2(-13, 10), center + Vector2(13, 10), Color(color, 0.7), 2.0, smooth)
		"plunder":
			# Plunder: two stacks swapping places.
			c.draw_rect(Rect2(center + Vector2(-13, -12), Vector2(11, 7)), color, true)
			c.draw_rect(Rect2(center + Vector2(2, 5), Vector2(11, 7)), color, true)
			c.draw_polyline(PackedVector2Array([center + Vector2(-2, -6), center + Vector2(6, -6), center + Vector2(3, -9)]), brass, 2.0, smooth)
			c.draw_polyline(PackedVector2Array([center + Vector2(2, 2), center + Vector2(-6, 2), center + Vector2(-3, 5)]), brass, 2.0, smooth)
		"surge":
			# Overload: a core with three bars of charge climbing out of it.
			c.draw_circle(center, 4.6, color, true, -1, smooth)
			c.draw_arc(center, 4.6, 0, TAU, 20, brass, 1.0, smooth)
			for step in range(3):
				var height = 6.0 + step * 3.0
				var x = center.x - 9.0 + step * 9.0
				c.draw_line(Vector2(x, center.y + 11), Vector2(x, center.y + 11 - height), color, 2.4, smooth)
			c.draw_polyline(PackedVector2Array([center + Vector2(2, -13), center + Vector2(-4, -5), center + Vector2(2, -5), center + Vector2(-2, 3)]), brass, 1.8, smooth)
		"volley":
			# Volley: the fan of the Leque, drawn five deep.
			for step in range(5):
				var lane = lerpf(-0.62, 0.62, step / 4.0)
				var direction = Vector2(sin(lane), -cos(lane))
				c.draw_line(center + direction * 3.0, center + direction * 12.0, color, 2.0, smooth)
			c.draw_arc(center, 6.0, -PI * 0.5 - 0.8, -PI * 0.5 + 0.8, 16, brass, 1.4, smooth)
			c.draw_arc(center, 10.5, -PI * 0.5 - 0.7, -PI * 0.5 + 0.7, 16, Color(color, 0.7), 1.2, smooth)
			c.draw_circle(center + Vector2(0, 8), 3.0, brass, true, -1, smooth)
		"weld":
			# Weld: a brick with a seam of light running across the crack.
			c.draw_rect(Rect2(center + Vector2(-12, -7), Vector2(24, 14)), Color(color, 0.7), true)
			c.draw_rect(Rect2(center + Vector2(-12, -7), Vector2(24, 14)), brass, false, 1.2)
			c.draw_polyline(PackedVector2Array([center + Vector2(-2, -7), center + Vector2(2, 0), center + Vector2(-2, 7)]), brass, 2.4, smooth)
			for step in range(3):
				c.draw_circle(center + Vector2(-2 + step * 4, -11 - step * 2), 1.8, color, true, -1, smooth)
		"thorns":
			# Thorns: spikes standing up off a wall line.
			c.draw_line(center + Vector2(-13, 8), center + Vector2(13, 8), brass, 2.0, smooth)
			for step in range(4):
				var root_x = center.x - 10.5 + step * 7.0
				c.draw_polyline(PackedVector2Array([Vector2(root_x - 3, center.y + 8), Vector2(root_x, center.y - 9), Vector2(root_x + 3, center.y + 8)]), color, 2.0, smooth)
		"freeze":
			# Frost: a six-pointed crystal.
			for step in range(3):
				var arm = step * PI / 3.0
				var reach = Vector2(cos(arm), sin(arm)) * 12.0
				c.draw_line(center - reach, center + reach, color, 2.2, smooth)
				c.draw_line(center + reach * 0.62, center + reach * 0.62 + reach.rotated(2.2) * 0.3, color, 1.6, smooth)
				c.draw_line(center - reach * 0.62, center - reach * 0.62 - reach.rotated(2.2) * 0.3, color, 1.6, smooth)
			c.draw_circle(center, 3.0, brass, true, -1, smooth)
		"magnet":
			# Magnet: a horseshoe with its poles pointing up, and a round curving in.
			c.draw_arc(center + Vector2(0, 3), 9.0, PI, TAU, 22, color, 3.4, smooth)
			for side in [-1.0, 1.0]:
				c.draw_line(center + Vector2(side * 9, 3), center + Vector2(side * 9, 10), color, 3.4, smooth)
				c.draw_line(center + Vector2(side * 9, 8), center + Vector2(side * 9, 10), brass, 3.4, smooth)
			c.draw_arc(center + Vector2(0, -6), 7.0, PI * 1.15, PI * 1.85, 16, Color(color, 0.6), 1.6, smooth)
			c.draw_circle(center + Vector2(0, -12), 2.6, brass, true, -1, smooth)
		"pierce":
			# Piercing: a dart through two plates.
			for plate in [-4.0, 4.0]:
				c.draw_rect(Rect2(center + Vector2(plate - 1.5, -12), Vector2(3, 24)), Color(brass, 0.6), true)
			c.draw_line(center + Vector2(-13, 0), center + Vector2(11, 0), color, 3.0, smooth)
			c.draw_polyline(PackedVector2Array([center + Vector2(6, -5), center + Vector2(13, 0), center + Vector2(6, 5)]), color, 2.4, smooth)
		"plating":
			# Plating: a brick under a crystal shell, with the blow glancing off it.
			c.draw_rect(Rect2(center + Vector2(-10, 0), Vector2(20, 10)), Color(color, 0.7), true)
			c.draw_polyline(PackedVector2Array([center + Vector2(-12, 0), center + Vector2(-7, -9), center + Vector2(7, -9), center + Vector2(12, 0)]), color, 2.2, smooth)
			c.draw_line(center + Vector2(-12, 0), center + Vector2(12, 0), brass, 1.6, smooth)
			c.draw_polyline(PackedVector2Array([center + Vector2(9, -16), center + Vector2(4, -11), center + Vector2(11, -7)]), brass, 2.0, smooth)
		"sniper":
			# Marksman: cross-hairs on a long round.
			c.draw_arc(center, 10.0, 0, TAU, 28, color, 2.0, smooth)
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				c.draw_line(center + d * 6.0, center + d * 13.0, color, 2.0, smooth)
			c.draw_circle(center, 2.4, brass, true, -1, smooth)
		"cluster":
			# Cluster: a shell with its shards flying back.
			c.draw_circle(center + Vector2(3, 0), 5.5, color, true, -1, smooth)
			for k in range(5):
				var angle = PI * 0.7 + k * 0.3
				var d = Vector2(cos(angle), sin(angle))
				c.draw_circle(center + Vector2(3, 0) + d * 11.0, 1.8, brass, true, -1, smooth)
		"drain":
			# Drain: a stream pulled from one ring into another.
			c.draw_arc(center + Vector2(-8, 5), 4.5, 0, TAU, 16, Color(color, 0.6), 1.6, smooth)
			c.draw_circle(center + Vector2(8, -5), 5.0, color, true, -1, smooth)
			c.draw_polyline(PackedVector2Array([center + Vector2(-5, 2), center + Vector2(-1, -3), center + Vector2(2, 0), center + Vector2(5, -4)]), brass, 2.0, smooth)
		"ricochet":
			# Ricochet: a zig-zag path off three walls.
			c.draw_polyline(PackedVector2Array([center + Vector2(-12, 10), center + Vector2(-5, -9), center + Vector2(2, 9), center + Vector2(9, -9)]), color, 2.4, smooth)
			c.draw_circle(center + Vector2(11, -11), 2.8, brass, true, -1, smooth)
		"emp":
			# EMP: a bolt inside a broken ring.
			c.draw_arc(center, 11.0, 0.3, TAU - 0.3, 28, color, 2.0, smooth)
			c.draw_polyline(PackedVector2Array([center + Vector2(2, -9), center + Vector2(-4, 1), center + Vector2(2, 1), center + Vector2(-2, 9)]), brass, 2.4, smooth)
		"mortar":
			# Mortar: an arc over a wall onto its mark.
			c.draw_rect(Rect2(center + Vector2(-2, 2), Vector2(4, 9)), Color(brass, 0.7), true)
			var arc = PackedVector2Array()
			for k in range(9):
				var t = k / 8.0
				arc.append(center + Vector2(lerpf(-12, 12, t), 8.0 - 20.0 * t * (1.0 - t) * 2.0))
			c.draw_polyline(arc, color, 2.0, smooth)
			c.draw_circle(center + Vector2(12, 8), 2.8, color, true, -1, smooth)
		"dome":
			# Dome: a half shell over a row of bricks.
			c.draw_arc(center + Vector2(0, 6), 12.0, PI, TAU, 24, color, 2.4, smooth)
			c.draw_line(center + Vector2(-12, 6), center + Vector2(12, 6), brass, 2.0, smooth)
			for x in [-7.0, 0.0, 7.0]:
				c.draw_rect(Rect2(center + Vector2(x - 2.5, 1), Vector2(5, 4)), Color(color, 0.7), true)
		"slow":
			# Slow field: an hourglass.
			c.draw_polyline(PackedVector2Array([center + Vector2(-8, -11), center + Vector2(8, -11), center + Vector2(-8, 11), center + Vector2(8, 11), center + Vector2(-8, -11)]), color, 2.0, smooth)
			c.draw_circle(center + Vector2(0, 6), 2.6, brass, true, -1, smooth)
		"sponge":
			# Sponge: a block full of holes swallowing a round.
			c.draw_rect(Rect2(center + Vector2(-10, -7), Vector2(20, 14)), Color(color, 0.8), false, 2.0)
			for hole in [Vector2(-5, -2), Vector2(3, -3), Vector2(-1, 3), Vector2(6, 3)]:
				c.draw_circle(center + hole, 1.6, brass, true, -1, smooth)
		"immune":
			# Immunity: a shield with a cross.
			c.draw_polyline(PackedVector2Array([center + Vector2(-10, -10), center + Vector2(10, -10), center + Vector2(10, 1), center + Vector2(0, 12), center + Vector2(-10, 1), center + Vector2(-10, -10)]), color, 2.2, smooth)
			c.draw_line(center + Vector2(0, -5), center + Vector2(0, 5), brass, 2.4, smooth)
			c.draw_line(center + Vector2(-5, 0), center + Vector2(5, 0), brass, 2.4, smooth)
		_:
			# An empty slot: the skin ultimate, still to come.
			var star = PackedVector2Array()
			for step in range(9):
				var angle = -PI * 0.5 + step * TAU / 8.0
				star.append(center + Vector2(cos(angle), sin(angle)) * (11.0 if step % 2 == 0 else 4.5))
			c.draw_polyline(star, Color(color, 0.6), 1.6, smooth)


# --------------------------------------------------------------------------------------
# Modo história: os onze adversários do BIT em fila, cada um com a ultimate da sua skin. NORMAL ganha a skin do chefe,
# DIFÍCIL ganha a sua skin difícil. main.gd diz o estado de cada um (open_bosses).
var bosses_overlay: ColorRect
var bosses_panel: Control
var city_map: Control
var hub_bar: HBoxContainer
var hub_wallet: Control
var hub_side: VBoxContainer
var hub_views: HBoxContainer
var hub_view_keys: Array = []
var hub_arrows: Array = []
var hub_seasons: HBoxContainer
var bosses_tabs: Array = []
const RelicBook = preload("res://scripts/ui/relic_book.gd")
var platinum_pending := false

func show_relics(prizes: Array = []) -> void:
	var layer = CanvasLayer.new()
	layer.layer = 48 if prizes.is_empty() else 49
	add_child(layer)
	var book = RelicBook.new()
	layer.add_child(book)
	book.open(self, prizes, platinum_pending)
	platinum_pending = false

var story_lab := OS.has_feature("open_test") and OS.has_feature("story_lab")
var bosses_hard = false
var bosses_entries: Dictionary = {}
var bosses_note: Label

func build_bosses_menu() -> void:
	# O mapa de Voltara é a entrada do jogo: ocupa o ecrã todo e cada sítio tem o seu modo. Por
	# cima, só uma barra fina no topo (voltar, tijolos, loja, caderneta, capítulos) e a temporada.
	bosses_overlay = ColorRect.new()
	bosses_overlay.color = UiKit.NIGHT
	bosses_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bosses_overlay)
	bosses_panel = Control.new()
	bosses_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bosses_panel.mouse_filter = Control.MOUSE_FILTER_PASS
	bosses_overlay.add_child(bosses_panel)
	# Voltara em 3D (o 2D fica de reserva, se o 3D não puder abrir ou se da outra vez prendeu o
	# telemóvel). Carrega-se só aqui: nada do mapa mexe no arranque do jogo.
	var map_3d = null if map_flat else load("res://scripts/ui/voltara_3d.gd")
	city_map = (map_3d if map_3d != null and map_3d.wanted() else load("res://scripts/ui/voltara.gd")).new()
	city_map.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bosses_panel.add_child(city_map)
	# Em cima: voltar, o seletor MODOS | HISTÓRIA ao meio e os tijolos à direita.
	hub_bar = HBoxContainer.new()
	bosses_panel.add_child(hub_bar)
	var back_key = MapKey.make("round", "voltar")
	back_key.tooltip_text = "Voltar ao menu"
	back_key.pressed.connect(close_bosses)
	hub_bar.add_child(back_key)
	hub_views = segment_box(hub_bar, 52)
	hub_views.size_flags_horizontal = Control.SIZE_EXPAND | Control.SIZE_SHRINK_CENTER
	hub_view_keys.clear()
	for lens in ["modos", "historia"]:
		var key = MapKey.make("segment", lens, "MODOS" if lens == "modos" else "HISTÓRIA")
		key.custom_minimum_size = Vector2(138, 52)
		key.pressed.connect(set_hub_lens.bind(lens))
		hub_views.add_child(key)
		hub_view_keys.append(key)
	hub_wallet = Control.new()
	hub_wallet.custom_minimum_size = Vector2(112, 64)
	hub_wallet.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hub_wallet.draw.connect(draw_hub_wallet)
	hub_bar.add_child(hub_wallet)
	# À direita, por baixo dos tijolos: a loja, a caderneta e os capítulos, em ícones.
	hub_side = VBoxContainer.new()
	hub_side.add_theme_constant_override("separation", 4)
	bosses_panel.add_child(hub_side)
	var shop = MapKey.make("round", "loja", "LOJA")
	shop.pressed.connect(open_powers)
	hub_side.add_child(shop)
	var book = MapKey.make("round", "caderneta", "CADERNETA")
	book.pressed.connect(show_relics)
	hub_side.add_child(book)
	# Toda a história em conversas, sem combates (no LAB, por capítulos).
	var recap = MapKey.make("round", "capitulos", "CAPÍTULOS")
	if story_lab:
		recap.pressed.connect(city_map.list_chapters)
	else:
		recap.pressed.connect(func(): story_recap_requested.emit(bosses_hard))
	hub_side.add_child(recap)
	# As setas nas bordas: o sítio (ou a batalha) anterior e o seguinte.
	hub_arrows.clear()
	for dir in [-1, 1]:
		var arrow = MapKey.make("arrow", "esquerda" if dir < 0 else "direita")
		arrow.pressed.connect(func(): city_map.step_by(dir))
		bosses_panel.add_child(arrow)
		hub_arrows.append(arrow)
	for part in [hub_views] + hub_arrows:
		part.visible = city_map.has_method("set_lens")
	# A temporada: NORMAL é de dia, DIFÍCIL (a Temporada 2) é à noite.
	hub_seasons = segment_box(bosses_panel, 44)
	bosses_tabs.clear()
	for hard in [false, true]:
		var words: String = "DIFÍCIL" if hard else "NORMAL"
		if story_lab:
			words = tr("TEMPORADA %d") % (2 if hard else 1)
		var tab = MapKey.make("segment", "lua" if hard else "sol", words)
		tab.custom_minimum_size = Vector2(118, 44)
		tab.pressed.connect(func(): show_bosses_tab(hard))
		hub_seasons.add_child(tab)
		bosses_tabs.append(tab)
	bosses_note = label("", 15, WHITE, true)
	bosses_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bosses_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bosses_note.add_theme_color_override("font_outline_color", Color(UiKit.NIGHT, 0.85))
	bosses_note.add_theme_constant_override("outline_size", 6)
	bosses_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bosses_panel.add_child(bosses_note)
	bosses_overlay.hide()

## O que o mapa mostra: "modos" ou "historia". Fica guardado para a próxima vez.
const HUB_FILE := "user://voltara.cfg"
var hub_lens := "modos"
# Só no LAB: o cartão de uma batalha da História tem SALTAR BATALHA.
var story_can_skip := false

func set_hub_lens(lens: String) -> void:
	hub_lens = lens
	var file := ConfigFile.new()
	file.set_value("mapa", "vista", lens)
	file.save(HUB_FILE)
	show_hub_lens()

func show_hub_lens() -> void:
	for i in hub_view_keys.size():
		hub_view_keys[i].chosen = (i == 1) == (hub_lens == "historia")
	bosses_note.visible = hub_lens == "historia" or not city_map.has_method("set_lens")
	if city_map.has_method("set_lens"):
		city_map.set_lens(hub_lens)
	layout_bosses()

## Com uma lista aberta por cima do mapa, os ícones e as setas saem da frente.
func cover_hub(on: bool) -> void:
	if hub_side == null:
		return
	hub_side.visible = not on
	for arrow in hub_arrows:
		arrow.visible = not on and city_map.has_method("set_lens")

## Um seletor de duas opções numa só pílula de vidro.
func segment_box(parent: Control, height: float) -> HBoxContainer:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.custom_minimum_size.y = height
	row.draw.connect(func(): MapKey.pill(row, Rect2(Vector2.ZERO, row.size)))
	row.resized.connect(row.queue_redraw)
	parent.add_child(row)
	return row

func draw_hub_wallet() -> void:
	var c: Control = hub_wallet
	var area := Rect2(0, 8, c.size.x, 48)
	MapKey.pill(c, area)
	var bricks: int = int(power_shop.bricks) if power_shop != null else 0
	if lobby != null:
		lobby.brick_glyph(c, Vector2(26, 33), 1.05)
	c.draw_string(font_bold, Vector2(43, 39), str(bricks), HORIZONTAL_ALIGNMENT_LEFT, area.size.x - 52, 19, WHITE)

## Um sítio do mapa joga o seu modo. Fica guardado de onde se partiu: no fim da partida
## (e ao voltar do Castle Siege) o jogo regressa ao mapa, não ao menu.
func play_place(spot: Dictionary) -> void:
	var id := String(spot.get("modo", ""))
	var arg := String(spot.get("noite", spot.get("arg", ""))) if bosses_hard else String(spot.get("arg", ""))
	remember_world()
	match id:
		"castle_siege":
			preload("res://scripts/castle_siege/siege_controls.gd").save_option("map", arg)
			jump_to_scene("res://scenes/castle_siege/castle_siege.tscn")
		"quick":
			close_bosses()
			map_chosen.emit(arg)
		"ranked":
			close_bosses()
			open_ranked()
		"pvp":
			close_bosses()
			open_pvp()
		"marathon":
			close_bosses()
			marathon_requested.emit()

## Muda para o modo que é outra cena (o Castle Siege). Os testes guardam o
## caminho na meta "scene_jump" em vez de mudar de cena.
func jump_to_scene(path: String) -> void:
	if has_meta("scene_jump"):
		set_meta("scene_jump", path)
		return
	get_tree().change_scene_to_file(path)

## Guarda a câmara e a temporada do mapa para o regresso (main.gd volta a abri-lo).
func remember_world() -> void:
	var at := {"hard": bosses_hard, "lens": hub_lens}
	if city_map != null and "focus" in city_map:
		at.zoom = city_map.zoom
		at.focus = city_map.focus
	Engine.set_meta("voltara_volta", at)

## Nos telemóveis, as peças do mapa carregam numa thread, uma de cada vez, com um véu por cima
## (os testes pedem-no com a meta "voltara_guard").
const MAP_PIECES := ["mapa.glb", "mundo.glb", "instancias.glb", "nuvens.glb", "robos.glb"]
var map_flat := false
var map_loading := false

func map_needs_loading() -> bool:
	return bosses_overlay == null and MapGuard.active()

func load_map() -> void:
	map_loading = true
	map_flat = MapGuard.tripped()
	var veil := ColorRect.new()
	veil.color = UiKit.NIGHT
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(veil)
	var text = label("", 22, UiKit.SUN, true)
	text.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	veil.add_child(text)
	var held: Array = []
	if not map_flat:
		MapGuard.arm()
		for k in MAP_PIECES.size():
			text.text = "%s %d/%d" % [tr("A ABRIR O MAPA…"), k + 1, MAP_PIECES.size()]
			var path: String = "res://art/voltara/" + MAP_PIECES[k]
			if ResourceLoader.load_threaded_request(path) != OK:
				continue
			while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				await get_tree().process_frame
			held.append(ResourceLoader.load_threaded_get(path))
	text.text = tr("A ABRIR O MAPA…")
	await get_tree().process_frame
	await get_tree().process_frame
	build_bosses_menu()
	veil.queue_free()
	map_loading = false
	watch_map()

## O mapa já se desenhou umas quantas vezes: tira-se o sinal da rede de segurança. Quem abriu o
## 2D tenta outra vez o 3D quando reabrir o jogo.
func watch_map() -> void:
	for k in 20:
		await get_tree().process_frame
	MapGuard.clear()

func open_bosses(entries: Dictionary) -> void:
	# entries: {"normal": [...], "hard": [...]}, each {"name", "skin", "beaten", "open", "prize"}.
	if bosses_overlay == null:
		build_bosses_menu()
	reset_touch()
	bosses_entries = entries
	bosses_overlay.show()
	layout_bosses()
	# De volta de uma partida: a temporada e a câmara de onde se partiu.
	var back: Dictionary = Engine.get_meta("voltara_volta", {}) if Engine.has_meta("voltara_volta") else {}
	if Engine.has_meta("voltara_volta"):
		Engine.remove_meta("voltara_volta")
	if back.has("hard"):
		bosses_hard = bool(back.hard)
	show_bosses_tab(bosses_hard)
	if back.has("zoom") and "focus" in city_map:
		city_map.zoom = float(back.zoom)
		city_map.focus = back.focus
		city_map.sync()
	if back.has("lens"):
		hub_lens = String(back.lens)
	else:
		var file := ConfigFile.new()
		if file.load(HUB_FILE) == OK:
			hub_lens = String(file.get_value("mapa", "vista", "modos"))
	show_hub_lens()
	# De volta de uma batalha: a câmara segue a linha do tempo até à próxima e abre o cartão.
	if back.has("step") and city_map.has_method("arrive"):
		city_map.arrive(int(back.step), bool(back.get("retry", false)))
	if hub_wallet != null:
		hub_wallet.queue_redraw()

func close_bosses() -> void:
	if bosses_overlay != null:
		bosses_overlay.hide()

func show_bosses_tab(hard: bool) -> void:
	bosses_hard = hard
	for i in range(bosses_tabs.size()):
		bosses_tabs[i].chosen = (i == 1) == hard
	var list: Array = bosses_entries.get("hard" if hard else "normal", [])
	var official = list.filter(func(e): return not e.get("filler", false) and not e.get("city", false))
	var won = official.filter(func(e): return e.beaten).size()
	# Por cima do mapa, só a conta da História (o mapa é a entrada de todos os modos).
	bosses_note.text = tr("HISTÓRIA · %d/%d") % [won, official.size()]
	if hard and not bool(bosses_entries.get("hard_open", true)):
		bosses_note.text = tr("DIFÍCIL · BLOQUEADO · acaba primeiro a história no NORMAL")
	city_map.setup(self, list, hard)

func layout_bosses() -> void:
	if bosses_overlay == null or not bosses_overlay.visible:
		return
	# O mapa no ecrã todo; a barra e a temporada dentro da zona segura (o entalhe, a barra de
	# navegação do Android).
	hub_bar.position = Vector2(8, safe_top + 8)
	hub_bar.size = Vector2(size.x - 20, hub_bar.get_combined_minimum_size().y)
	# Ao meio, por baixo do seletor: a temporada e, na História, a conta dos passos.
	var under: float = hub_bar.position.y + hub_bar.size.y + 8.0
	hub_seasons.size = hub_seasons.get_combined_minimum_size()
	hub_seasons.position = Vector2((size.x - hub_seasons.size.x) * 0.5, under)
	bosses_note.position = Vector2(84, under + hub_seasons.size.y + 6.0)
	bosses_note.size = Vector2(size.x - 168, 0)
	hub_side.size = hub_side.get_combined_minimum_size()
	hub_side.position = Vector2(size.x - hub_side.size.x - 8, under)
	for i in hub_arrows.size():
		hub_arrows[i].size = hub_arrows[i].get_combined_minimum_size()
		hub_arrows[i].position = Vector2(4.0 if i == 0 else size.x - hub_arrows[i].size.x - 4.0, size.y * 0.54 - hub_arrows[i].size.y * 0.5)
	if "safe_top" in city_map:
		city_map.safe_top = under + hub_seasons.size.y + (30.0 if bosses_note.visible else 6.0)
		# As placas do mapa não passam por baixo dos ícones nem das setas.
		city_map.reserved.assign([Rect2(hub_side.position, hub_side.size)] + hub_arrows.map(func(a): return Rect2(a.position, a.size)))
		city_map.safe_bottom = safe_bottom
	city_map.sync()


# --------------------------------------------------------------------------------------
# Tutorials, written step by step: the lobby tour and the first quick match. Each runs
# once on a device (main.gd keeps the flags); SALTAR ends it; the Options can replay them.
var tutorial: Control
var tutorial_kind = ""

func prepare_tutorial() -> void:
	if is_instance_valid(tutorial):
		return
	var layer = CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	tutorial = preload("res://scripts/ui/tutorial_overlay.gd").new()
	layer.add_child(tutorial)
	tutorial.finished.connect(func(skipped): tutorial_finished.emit(tutorial_kind, skipped))

var story_talk: Control
var story_talk_done: Callable
# The robots' voices in the story follow the effects volume (main.gd keeps it in step).
var story_voice_db = 0.0

func play_story_talk(lines: Array, done: Callable = Callable()) -> void:
	# The conversation cards of the Modo história, over everything else on screen.
	if not is_instance_valid(story_talk):
		var layer = CanvasLayer.new()
		layer.layer = 45
		add_child(layer)
		story_talk = preload("res://scripts/story/story_talk.gd").new()
		layer.add_child(story_talk)
		story_talk.finished.connect(func(_skipped):
			var next = story_talk_done
			story_talk_done = Callable()
			if next.is_valid():
				next.call())
	story_talk.safe_top = safe_top
	story_talk.safe_bottom = safe_bottom
	story_talk.voice_db = story_voice_db
	story_talk_done = done
	reset_touch()
	story_talk.start(lines)

func story_talk_running() -> bool:
	return is_instance_valid(story_talk) and story_talk.visible

func tutorial_running() -> bool:
	return is_instance_valid(tutorial) and tutorial.visible

func control_rect(node) -> Callable:
	return func(): return node.get_global_rect() if is_instance_valid(node) and node.is_visible_in_tree() else Rect2()

func circle_rect(center_of: Callable, radius: float) -> Callable:
	return func():
		var c: Vector2 = center_of.call()
		return Rect2(c - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)

func start_tutorial(kind: String) -> void:
	prepare_tutorial()
	tutorial_kind = kind
	tutorial.safe_top = safe_top
	tutorial.safe_bottom = safe_bottom
	tutorial.start(lobby_steps() if kind == "lobby" else (shop_steps() if kind == "shop" else match_steps()))

func shop_steps() -> Array:
	# The PODERES shop, step by step: the wallet, the items and their price, what one does,
	# its demonstration, buying it and taking it into a match.
	var first_card = func(): return power_cards[0].get_global_rect() if not power_cards.is_empty() and power_cards[0].is_visible_in_tree() else Rect2()
	var slots = func():
		var box = Rect2()
		for b in power_slot_buttons:
			if b.is_visible_in_tree():
				box = b.get_global_rect() if not box.has_area() else box.merge(b.get_global_rect())
		return box
	return [
		{"title": "Loja de poderes", "text": "Aqui trocas os tijolos que partes nas partidas por habilidades novas. O teu saldo de tijolos está aqui em cima; juntas mais partindo muralhas em qualquer modo.", "target": control_rect(powers_wallet)},
		{"title": "Os itens", "text": "Cada cartão é uma habilidade: o nome, se é de ATAQUE ou DEFESA e, em baixo, quanto custa em tijolos (ou NA MOCHILA, se já a tens). Arrasta para ver todas e toca numa para a escolher.", "target": control_rect(shop_scroll)},
		{"title": "Um item", "text": "Este cartão, por exemplo: toca nele e a loja mostra-te tudo sobre essa habilidade.", "target": first_card},
		{"title": "O que faz", "text": "Aqui lês o que a habilidade faz. Por cima vês o tipo, a CARGA (quantos tijolos tens de partir na partida para a encher) e a RECARGA (quanto tempo espera até poder voltar a ser usada).", "target": control_rect(powers_detail)},
		{"title": "Vídeo demonstrativo", "text": "Este vídeo mostra a habilidade em ação, sempre em repetição, para veres o que faz antes de gastares os tijolos.", "target": control_rect(power_demo)},
		{"title": "Comprar", "text": "Gostaste? Carrega em COMPRAR · (preço) TIJOLOS. Se o botão estiver apagado é porque ainda não tens tijolos que cheguem; se disser COMPRADO, já é tua.", "target": control_rect(power_buy)},
		{"title": "Levar para o combate", "text": "Depois de comprada, põe-na no SLOT 1 ou no SLOT 2: são os dois botões de habilidade que levas para a partida. A ultimate (slot 3) vem com a skin que vestes.", "target": slots},
		{"title": "Tudo pronto!", "text": "Podes rever este tutorial em OPÇÕES › JOGO › REVER TUTORIAIS. Boas compras!", "target": null},
	]

func lobby_steps() -> Array:
	# A visita do menu inicial: JOGAR (o mapa de Voltara, onde cada sítio tem o seu modo),
	# HANGAR e OPÇÕES; os modos, a loja, a caderneta e a História estão no mapa.
	return [
		{"title": "Bem-vindo ao Charge Arena", "text": "Este é o teu piloto. Vamos ver, em poucos passos, onde fica cada coisa. Se já sabes, carrega em SALTAR."},
		{"title": "Jogar", "text": "JOGAR abre o mapa de Voltara. Cada sítio do mapa tem o seu modo: as arenas do Castle Siege levam-te ao Castle Siege, a Arena Aurora é o Jogo rápido, o Estádio é a Ranqueada e a Praça do Sol é o PvP. Toca num sítio e carrega em JOGAR.", "target": control_rect(campaign_button)},
		{"title": "Modo história", "text": "No mapa estão também os passos da HISTÓRIA: a aventura do BIT, sem dinheiro para a universidade, na TAÇA CHARGE ARENA contra 11 adversários, com conversas antes e depois de cada partida. NORMAL é de dia; DIFÍCIL, à noite.", "target": control_rect(campaign_button)},
		{"title": "Loja e caderneta", "text": "Por cima do mapa estão a LOJA de poderes (gastas os tijolos que partes nas partidas em habilidades novas), a CADERNETA e os CAPÍTULOS da história.", "target": control_rect(campaign_button)},
		{"title": "Hangar", "text": "No HANGAR vês todas as skins: as que já tens e as que ganhas ao vencer os chefes. As skins não se compram: ganham-se. Toca numa skin para a vestir.", "target": control_rect(hangar_key)},
		{"title": "Opções", "text": "Aqui ajustas os controlos, a dificuldade da IA, a imagem e o som. Em Opções › Jogo podes rever estes tutoriais quando quiseres.", "target": control_rect(options_key)},
	]

func fire_step() -> Dictionary:
	# How to shoot, in the mode the player has chosen (the joystick is the default).
	if auto_fire:
		return {"title": "Disparar", "text": "O disparo está em AUTOMÁTICO: o robô dispara sozinho para onde aponta. Os tiros fazem ricochete nas paredes: usa os ângulos para chegar aos tijolos escondidos.", "target": null}
	if fire_control == 0:
		return {"title": "Disparar", "text": "Cada toque em TIRO é um disparo. Os tiros fazem ricochete nas paredes: usa os ângulos para chegar aos tijolos escondidos.", "target": circle_rect(func(): return fire_center, 46.0 * fire_size + 10.0)}
	return {"title": "Disparar no joystick", "text": "O disparo é no próprio joystick: cada vez que pousas o dedo, o robô dispara um tiro; arrasta sem largar para mover e apontar. Para disparar outra vez, levanta o dedo e volta a tocar. Os tiros fazem ricochete nas paredes: usa os ângulos para chegar aos tijolos escondidos.", "target": circle_rect(func(): return move_home, STICK_RADIUS + 14.0)}

func match_steps() -> Array:
	var field = func(): return arena_rect if arena_rect.has_area() else Rect2()
	var powers_row = func():
		var r0 = power_button_radius(0) + 6.0
		var r1 = power_button_radius(1) + 6.0
		return Rect2(power_centers[0] - Vector2.ONE * r0, Vector2.ONE * r0 * 2.0).merge(Rect2(power_centers[1] - Vector2.ONE * r1, Vector2.ONE * r1 * 2.0))
	return [
		{"title": "O objetivo", "text": "Parte a muralha do adversário, lá em cima, e mete a bola na baliza dele. Defende a tua muralha, cá em baixo. Ganha quem marcar 2 golos.", "target": field},
		{"title": "Mover e apontar", "text": "Toca e arrasta no campo: o teu robô vira-se e aponta para onde tocas. As setas saltam de alvo em alvo.", "target": circle_rect(func(): return move_home, STICK_RADIUS + 14.0)},
		fire_step(),
		{"title": "Câmara", "text": "Arrasta um dedo no campo (fora do joystick) para mexer a câmara: para os lados roda à volta da arena e volta ao sítio quando largas; para cima aproxima e para baixo afasta. Com dois dedos também fazes zoom.", "target": field},
		{"title": "3.ª pessoa", "text": "Chegando ao zoom máximo, continua a arrastar para cima: a câmara passa para trás do teu robô, em 3.ª pessoa, a segui-lo e a olhar para onde apontas. Arrasta para os lados para olhar à volta; puxa para baixo para voltar à vista de cima. Dois toques rápidos no campo repõem a câmara padrão.", "target": field},
		{"title": "Mudar o disparo", "text": "Preferes outra maneira? No lobby, em OPÇÕES › CONTROLOS › Modo de disparo, escolhes: No joystick (o padrão), Botão (um botão TIRO à parte, com tamanho e posição à tua medida) ou Automático (o robô dispara sozinho).", "target": null},
		{"title": "Habilidades", "text": "Estes dois botões são as tuas habilidades. Enchem à medida que partes tijolos; quando brilharem, toca para as usar.", "target": powers_row},
		{"title": "Ultimate", "text": "O botão grande é a ultimate da tua skin: demora mais a encher e pode virar o jogo. O BIT não tem ultimate; ganha skins no Modo história.", "target": circle_rect(func(): return power_centers[2], power_button_radius(2) + 6.0)},
		{"title": "Placar e muralhas", "text": "Aqui vês o placar, o tempo de jogo e a vida de cada muralha.", "target": func(): return score_rect},
		{"title": "Loja de poderes", "text": "Cada tijolo que partes fica guardado. No lobby, em PODERES, trocas os tijolos por habilidades novas: são elas que fazem a diferença contra os chefes.", "target": null},
		{"title": "Tudo pronto!", "text": "Boa sorte. Toca em COMEÇAR e a partida arranca.", "target": null},
	]
