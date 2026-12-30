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
	if desk():
		# Nobody has to hit them with a thumb: small, out of the way of the field.
		return 41.0 if index == Rules.POWER_SLOTS - 1 else 33.0
	return ULTIMATE_RADIUS if index == Rules.POWER_SLOTS - 1 else POWER_RADIUS
const POWER_GAP = 100.0
const POWER_RISE = 176.0
const Powers = preload("res://scripts/gameplay/powers.gd")
signal powers_opened
signal pvp_ai_requested
# Online PvP: "" quick match, Online.NEW_ROOM a room for a friend, or a room code.
signal online_requested(room: String)
signal play_requested
signal host_requested
signal join_requested(address: String, port: int, place: String)
signal lan_search(on: bool)                          # the list of matches on the Wi-Fi is on screen, or left it
signal menu_requested
signal resume_requested
signal quit_requested
signal replay_requested
signal video_changed(fps: int, quality: int, sync: bool, counter: bool, shadows: bool)
signal battery_saver_changed(on: bool)
signal comic_style_changed(on: bool)
signal floor_marks_changed(on: bool)
signal video_opened
signal audio_changed(enabled: bool, volume: float)
signal layout_changed
signal skin_selected(index: int)
# OFICINA: buy a look with bricks, or wear one ("paint" for the previewed skin, "shot").
signal cosmetic_bought(id: String)
signal cosmetic_equipped(kind: String, id: String, skin: int)
signal skin_previewed(index: int)
signal form_previewed(key: String, path: String)
signal skin_preview_closed
var skin_strip: ScrollContainer
var skin_music_note: Label
signal difficulty_changed(level: int)
signal guide_changed(on: bool)
signal sensitivity_changed(level: int)
signal view_changed(seat: int)
signal mouse_only_changed(on: bool)       # o jogo todo só com o rato (só no PC)
signal feedback_changed(camera: int, haptics: bool, automatic: bool, volume: float)
signal place_volume_changed(volume: float)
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
var place_slider: HSlider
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
# JOGO RÁPIDO: an arena by name, or "" for one drawn at random; at night when the map is in season two.
signal map_chosen(arena: String, night: bool)
const Wings = preload("res://scripts/presentation/wings.gd")
const Shards = preload("res://scripts/presentation/shards.gd")
const MapGuard = preload("res://scripts/ui/map_guard.gd")
const MapKey = preload("res://scripts/ui/map_key.gd")
const ArenaFinish = preload("res://scripts/presentation/arena_finish.gd")
const UiKit = preload("res://scripts/ui/ui_kit.gd")
const VideoSettings = preload("res://scripts/settings/video_settings.gd")
# Every menu comes in like the training room's: rising out of the dark (scripts/ui/ui_motion.gd).
const UiMotion = preload("res://scripts/ui/ui_motion.gd")
const Online = preload("res://scripts/network/online.gd")
const LanFinder = preload("res://scripts/network/lan_finder.gd")
const LanList = preload("res://scripts/ui/lan_list.gd")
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
# The colour of the action (the player's, see UiKit.PALETTES): the main key, chosen options and the good news.
var SUN: Color:
	get: return UiKit.SUN
const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
var menu: PanelContainer
var menu_status: Label
var lobby_name: Label
var lobby_weapon: Label
var lobby_coins: Label
var lobby
var level_strip: HBoxContainer
var level_label: Control
# Every full-screen menu is a page (make_page): its frame, and the bar of keys at the bottom.
var pages: Array = []
var ip: LineEdit
var lan_list: LanList                 # the matches on this Wi-Fi, in the PvP page
var pvp_page := 0                     # which of its three cards is open
var duel_address := ""                # this phone's address, while its match waits for a rival
var room_code: LineEdit
var privacy_overlay: ColorRect
var privacy_panel: PanelContainer
var analytics_choice: CheckButton
var errors_choice: CheckButton
var privacy_id_label: Label
var language_choice: OptionButton
var battery_choice: CheckButton
var comic_choice: CheckButton
var marks_choice: CheckButton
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
var view_choice: OptionButton              # onde fica a câmara numa partida (só no PC)
var mouse_choice: OptionButton             # rato e teclado, ou só rato (só no PC)
var mouse_only := false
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
var screen_choice: CheckButton
signal fullscreen_changed(on: bool)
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
var shop_key: Button
var next_button: Button
var levels_button: Button
var home_button: Button
## Um duelo por Wi-Fi: as vitórias (as minhas, as do rival) e se o rival também pode voltar a escolher.
var duel_score: Array = []
var can_choose_again := false
signal home_requested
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
var skins_panel: Control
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
var power_actions: HBoxContainer
# The shop is a page of cards: the kinds and the grid, and in the bar the two powers you take into a match. A card opens
# the power's sheet from the bottom: the coin, the lesson and, in its own bar, COMPRAR or SLOT 1 and SLOT 2.
var power_sheet: PanelContainer
var power_sheet_shade: ColorRect
var power_backpack: Button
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
var skin_name: Label
var skin_weapon: Label
var skin_bricks: Label
var skin_about: Label
var skin_state: Label
var skin_progress: ProgressBar
var skin_swatches: Control
var skin_thumbs: Array = []
var hangar_name: Label             # o nome de quem está no palco, pequeno, no topo
# O hangar é o robô no mundo dele, em ecrã inteiro, e o mínimo por cima: as setas para o seguinte e, em baixo, voltar, EQUIPAR
# e o menu, que guarda a coleção, os movimentos, a oficina e a ficha (é lá que está o nome). A coleção (hangar_grid) mostra
# todos em cartões, com o robô inteiro em alta resolução (art/ui/cards/robots, tools/render_robot_cards.gd); um cartão
# abre esse piloto.
var hangar_keys: Dictionary = {}
var hangar_dock: HBoxContainer
var hangar_drawer: VBoxContainer
var hangar_foot: VBoxContainer       # o que se abre por cima da barra: os movimentos, a ficha ou a oficina
var hangar_card: PanelContainer
var hangar_sheet := ""               # o que está aberto: "", "menu", "movimentos" ou "info" (a oficina é workshop_mode)
var hangar_grid: Control
var hangar_column: PanelContainer
var hangar_scroll: ScrollContainer
var hangar_box: GridContainer
var hangar_cards: Array = []
var hangar_tabs: Array = []
var hangar_count: Label
var hangar_empty: Label
var hangar_filter := 0
var robot_art: Dictionary = {}
var robot_dark_art: Dictionary = {}   # the locked twins: the silhouette with its neon lit
var skin_action: Button
var skins_progress = null
var preview_index = 0
# 3D turntable: its own world, built with the arena's pilot factory.
var arena_view: Node3D:
	set(value):
		arena_view = value
		# The studio's light baked again after a change of quality: the hangar's window takes it too.
		if value != null and value.has_signal("sky_renewed") and not value.sky_renewed.is_connected(renew_viewer_sky):
			value.sky_renewed.connect(renew_viewer_sky)
var viewer: Control
var viewer_frame: SubViewportContainer
var viewer_stage: Node3D
const Cenario = preload("res://scripts/presentation/cenario.gd")
var viewer_set: Node3D               # o mundo do robô (cenario.gd) ou, sem ele, o palco do lobby (arena_view.lobby_set)
var viewer_set_of := ""
var viewer_near: Dictionary = {}     # os cenários dos pilotos do lado: {caminho: recurso, ou null enquanto vem do disco}
var viewer_scene_t := 0.0            # há quanto tempo a cena corre: de vez em quando pára e o braço mostra o mecanismo
var viewer_can_move := false
var viewer_tall := 1.7               # a altura e a meia largura do robô que lá está
var viewer_wide := 0.6
var viewer_room := Rect2()           # onde o robô cabe; desliza para viewer_goal() quando algo abre
var viewer_turntable: Node3D
var viewer_pilot: Node3D
## A transformação que se vê no prato (metamorfose.gd), ou null. Vem do disco, com as suas peças, enquanto se olha para o robô.
const FORM_SCENE := "res://scripts/presentation/metamorfose.gd"
const FORM_FILES := [FORM_SCENE, "res://art/fight/flora.glb", "res://art/fight/jardim.glb", "res://art/fight/mundo_ceu.glb"]
var viewer_form: Node3D
var viewer_tape: AudioStreamPlayer      # por onde toca a música da forma (quem a põe a tocar é o main.gd)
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
var workshop_tabs: Array = []
var workshop_button: Button
var viewer_paint: Dictionary = {}
var viewer_camera: Camera3D
var viewer_viewport: SubViewport
var viewer_shadow: MeshInstance3D
# The pilot faces the camera (it looks down -Z, the camera sits on +Z), turned a little so
# its shape reads; a drag turns it, and it comes back to face you when let go.
const VIEWER_FRONT = PI - 0.45
const VIEWER_SETTLE = 2.0
const VIEWER_TILT = 0.26             # de que altura se vê (rad), como no lobby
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

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = UiKit.theme()
	build_icon_layer()
	font = UiKit.body_font()
	font_bold = UiKit.strong_font()
	font_title = UiKit.title_font()
	build_menu()
	back = make_button("MENU", false)
	back.tooltip_text = "Menu"
	MapKey.icon_filter(back)
	back.draw.connect(func():
		if back.text == "":
			MapKey.draw_glyph(back, back.size * 0.5, "pausa", WHITE, 0.9))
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
	home_button = make_button("INÍCIO", false)
	add_child(home_button)
	home_button.pressed.connect(func(): home_requested.emit())
	home_button.hide()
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
	build_privacy_prompt()
	resized.connect(layout)
	layout()

func style(color: Color, border: Color = Color.TRANSPARENT, radius: int = 16) -> StyleBoxFlat:
	return UiKit.flat(color, border, radius)

# --- the frame every menu shares ------------------------------------------------------------
# A menu is always the same page: a small title at the top, what it is about in the middle and the bar of keys at the bottom,
# opened by "voltar": the same key, in the same corner (bottom left, under the thumb), whatever the screen.

## The page of a menu, inside `overlay`: {"panel", "head" (the title's row), "body", "dock"}. layout() keeps it in place.
func make_page(overlay: Control, title: String, line: String, close: Callable) -> Dictionary:
	var panel = PanelContainer.new()
	panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	overlay.add_child(panel)
	pages.append(panel)
	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)
	var head = HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	column.add_child(head)
	var titles = VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", -6)
	head.add_child(titles)
	titles.add_child(label(title, 34, WHITE, true))
	if line != "":
		titles.add_child(caption(line))
	var body = VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	column.add_child(body)
	var dock = make_dock(close)
	column.add_child(dock)
	return {"panel": panel, "head": head, "body": body, "dock": dock}

## On a wide screen (the build for computers) a page stands in two columns: what is being looked at on the left, the choosing on
## the right. On a phone both are the page itself.
func halves(body: Control, ratio: float) -> Array:
	if not desk():
		return [body, body]
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 18)
	body.add_child(row)
	var out: Array = []
	for k in 2:
		var side := VBoxContainer.new()
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.size_flags_vertical = Control.SIZE_EXPAND_FILL
		side.size_flags_stretch_ratio = ratio if k == 0 else 1.0
		side.add_theme_constant_override("separation", 10)
		row.add_child(side)
		out.append(side)
	return out

## The bar of keys at the bottom of a screen, with "voltar" in it. The screen's own keys go after it.
func make_dock(close: Callable) -> HBoxContainer:
	var dock = HBoxContainer.new()
	dock.name = "Dock"
	dock.custom_minimum_size.y = UiKit.DOCK
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock.add_theme_constant_override("separation", 0)
	var key = make_back_button()
	key.pressed.connect(close)
	dock.add_child(key)
	return dock

## A sheet that rises over a screen: one plain face.
func sheet_style(panel: PanelContainer) -> void:
	panel.add_theme_stylebox_override("panel", UiKit.panel_style(UiKit.PANEL, Color.TRANSPARENT, 26))

func build_pause_menu() -> void:
	pause_overlay = ColorRect.new()
	pause_overlay.color = Color(UiKit.NIGHT, 0.78)
	pause_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(pause_overlay)
	var page := make_page(pause_overlay, "PAUSA", "", func(): resume_requested.emit())
	pause_panel = page.panel
	# The field stays in sight behind; everything there is to do waits at the bottom.
	var column: VBoxContainer = page.body
	column.alignment = BoxContainer.ALIGNMENT_END
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	column.add_child(row)
	var settings = make_button("OPÇÕES", false)
	settings.pressed.connect(open_video)
	var leave = make_button("SAIR", false)
	leave.pressed.connect(func(): quit_requested.emit())
	for key in [settings, leave]:
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key.custom_minimum_size.y = 76
		row.add_child(key)
	var resume = dock_key(page.dock, "CONTINUAR")
	resume.pressed.connect(func(): resume_requested.emit())
	pause_overlay.hide()

func build_skins_menu() -> void:
	skins_overlay = ColorRect.new()
	# Opaque: while the hangar is open the arena behind it is not drawn at all (see _process).
	skins_overlay.color = UiKit.NIGHT
	skins_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(skins_overlay)
	skins_panel = Control.new()
	skins_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	skins_overlay.add_child(skins_panel)
	build_skin_viewer()
	skins_panel.add_child(viewer)
	# Uma sombra leve no pé do ecrã, só para as teclas assentarem.
	var shade = Control.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.draw.connect(func(): draw_foot_shade(shade, hangar_dock.position.y - (hangar_foot.size.y if hangar_card.visible else 0.0)))
	skins_panel.add_child(shade)
	for step in [-1, 1]:
		var arrow = MapKey.make("chevron", "esquerda" if step < 0 else "direita")
		arrow.tooltip_text = "Piloto anterior" if step < 0 else "Piloto seguinte"
		arrow.pressed.connect(func(): step_pilot(step))
		skins_panel.add_child(arrow)
		hangar_keys["antes" if step < 0 else "depois"] = arrow
	hangar_name = label("", 34, Color.WHITE, true)
	hangar_name.name = "NomeDoPiloto"
	hangar_name.add_theme_constant_override("outline_size", 10)
	hangar_name.add_theme_color_override("font_outline_color", Color(UiKit.NIGHT, 0.85))
	hangar_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hangar_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skins_panel.add_child(hangar_name)
	# A barra de baixo: voltar, EQUIPAR e o menu.
	hangar_dock = make_dock(func():
		# O que estiver aberto fecha-se primeiro; depois, o hangar.
		if not hangar_back():
			close_skins())
	hangar_keys.voltar = hangar_dock.get_child(0)
	skins_panel.add_child(hangar_dock)
	skin_action = dock_key(hangar_dock, "")
	skin_action.pressed.connect(func(): skin_selected.emit(preview_index))
	# In the workshop the big button buys or wears the look being shown instead.
	workshop_action = dock_key(hangar_dock, "")
	workshop_action.pressed.connect(workshop_act)
	workshop_action.hide()
	# A transformação do robô, para quem já a tem (Robots.AWAKE): toca-se e ele muda, peça a peça; outra vez e volta atrás.
	hangar_keys.forma = MapKey.make("key")
	hangar_keys.forma.tooltip_text = "Transformar"
	hangar_keys.forma.pressed.connect(toggle_form)
	hangar_dock.add_child(hangar_keys.forma)
	hangar_keys.menu = MapKey.make("key", "menu")
	hangar_keys.menu.tooltip_text = "Menu"
	hangar_keys.menu.pressed.connect(func(): open_hangar_sheet("menu"))
	hangar_dock.add_child(hangar_keys.menu)
	# O menu: uma linha para cada coisa, a subir da sua tecla.
	hangar_drawer = VBoxContainer.new()
	hangar_drawer.add_theme_constant_override("separation", 8)
	hangar_drawer.hide()
	skins_panel.add_child(hangar_drawer)
	for item in [["grelha", "COLEÇÃO"], ["movimentos", "MOVIMENTOS"], ["oficina", "OFICINA"], ["info", "FICHA"]]:
		var key = MapKey.make("row", item[0], item[1])
		hangar_drawer.add_child(key)
		hangar_keys[item[0]] = key
	hangar_keys.grelha.pressed.connect(show_hangar_grid)
	hangar_keys.movimentos.pressed.connect(func(): open_hangar_sheet("movimentos"))
	hangar_keys.info.pressed.connect(func(): open_hangar_sheet("info"))
	# OFICINA: paints for this pilot and the colour of every shot, bought with bricks.
	workshop_button = hangar_keys.oficina
	workshop_button.pressed.connect(func(): set_workshop(not workshop_mode))
	# O que se abre por cima da barra.
	hangar_foot = VBoxContainer.new()
	hangar_foot.add_theme_constant_override("separation", 10)
	hangar_foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skins_panel.add_child(hangar_foot)
	viewer_column = hangar_foot
	build_moves()
	hangar_card = PanelContainer.new()
	hangar_card.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	hangar_card.hide()
	hangar_foot.add_child(hangar_card)
	skins_scroll = ScrollContainer.new()
	skins_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hangar_card.add_child(skins_scroll)
	var details = VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 8)
	skins_scroll.add_child(details)
	build_workshop()
	skin_name = label("", 32, WHITE, true)
	details.add_child(skin_name)
	skin_weapon = caption("", 19, UiKit.SUN_INK)
	details.add_child(skin_weapon)
	build_skin_strip(details)
	skin_about = label("", 18, WHITE)
	skin_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skin_about.custom_minimum_size.x = 320
	details.add_child(skin_about)
	skin_bricks = caption("", 18)
	details.add_child(skin_bricks)
	skin_swatches = Control.new()
	skin_swatches.custom_minimum_size = Vector2(320, 54)
	skin_swatches.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skin_swatches.draw.connect(draw_swatches)
	details.add_child(skin_swatches)
	skins_total = caption("", 18)
	details.add_child(skins_total)
	skin_progress = ProgressBar.new()
	skin_progress.show_percentage = false
	skin_progress.custom_minimum_size.y = 6
	for part in [["background", UiKit.EMPTY], ["fill", SUN]]:
		var bar = StyleBoxFlat.new()
		bar.bg_color = part[1]
		skin_progress.add_theme_stylebox_override(part[0], bar)
	details.add_child(skin_progress)
	skin_state = caption("", 17)
	details.add_child(skin_state)
	skin_ultimate_name = label("", 21, WHITE, true)
	details.add_child(skin_ultimate_name)
	skin_ultimate_about = label("", 17, MUTED)
	skin_ultimate_about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(skin_ultimate_about)
	skin_ultimate_demo = Control.new()
	skin_ultimate_demo.clip_contents = true
	skin_ultimate_demo.custom_minimum_size = Vector2(320, 160)
	skin_ultimate_demo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skin_ultimate_demo.draw.connect(func(): draw_demo(skin_ultimate_demo, Powers.base_id(String(Skins.CATALOG[preview_index].ultimate))))
	details.add_child(skin_ultimate_demo)
	skin_music_note = caption("PRÉ-ESCUTA · tema próprio do piloto", 17)
	details.add_child(skin_music_note)
	for action in [skin_action, workshop_action]:
		action.add_theme_color_override("font_disabled_color", Color(WHITE, 0.6))
	build_hangar_grid()
	skins_overlay.hide()

## A sombra do pé de um ecrã: do nada, um pouco acima de `from`, ao carvão no fundo.
func draw_foot_shade(on: Control, from: float) -> void:
	var clear := Color(UiKit.NIGHT, 0.0)
	var dark := Color(UiKit.NIGHT, 0.9)
	var w: float = on.size.x
	on.draw_polygon(PackedVector2Array([Vector2(0, from - 110.0), Vector2(w, from - 110.0), Vector2(w, from + 24.0), Vector2(0, from + 24.0)]), PackedColorArray([clear, clear, dark, dark]))
	on.draw_rect(Rect2(0, from + 24.0, w, maxf(on.size.y - from - 24.0, 0.0)), dark)

## A fila de todos os pilotos, em miniatura, que se arrasta para o lado (na ficha).
func build_skin_strip(column: Container) -> void:
	var thumbs = HBoxContainer.new()
	thumbs.add_theme_constant_override("separation", 0)
	skin_strip = ScrollContainer.new()
	skin_strip.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	skin_strip.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	skin_strip.custom_minimum_size.y = 112
	column.add_child(skin_strip)
	skin_strip.add_child(thumbs)
	for index in range(Skins.in_game):
		var thumb = Button.new()
		thumb.custom_minimum_size = Vector2(104, 110)
		thumb.focus_mode = Control.FOCUS_NONE
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			thumb.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		thumbs.add_child(thumb)
		var face = Control.new()
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		face.draw.connect(func(): draw_thumb(face, index))
		thumb.add_child(face)
		thumb.pressed.connect(func(): preview_skin(index))
		skin_thumbs.append(thumb)

func build_skin_viewer() -> void:
	viewer = Control.new()
	viewer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewer.mouse_filter = Control.MOUSE_FILTER_STOP
	viewer.gui_input.connect(viewer_input)
	viewer_frame = SubViewportContainer.new()
	viewer_frame.stretch = true
	viewer_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewer.add_child(viewer_frame)
	viewer.resized.connect(fit_viewer)
	var viewport = SubViewport.new()
	viewport.own_world_3d = true
	viewport.use_debanding = true
	# O mesmo antisserrilhado do lobby.
	viewport.msaa_3d = VideoSettings.antialiasing(2)
	viewer_viewport = viewport
	VideoSettings.PcLook.window(viewport)
	if ArenaFinish.raw:
		# The Galaxy A15: as in the arena's window (palco.gd), the colour comes with the picture and the edges are multisampled.
		viewer_frame.material = preload("res://scripts/presentation/palco.gd").look()
		viewport.msaa_3d = Viewport.MSAA_4X
		viewport.use_debanding = false
		viewport.mesh_lod_threshold = 1.5
	viewer_frame.add_child(viewport)
	viewer_stage = Node3D.new()
	viewport.add_child(viewer_stage)
	viewer_camera = Camera3D.new()
	viewer_camera.fov = 30
	viewer_camera.current = true
	viewer_stage.add_child(viewer_camera)
	viewer_turntable = Node3D.new()
	viewer_stage.add_child(viewer_turntable)
	viewer_audio = AudioStreamPlayer.new()
	viewer_audio.bus = preload("res://scripts/audio/combat_audio.gd").prepare_bus()
	viewer_audio.volume_db = -18
	add_child(viewer_audio)

## O hangar desenha-se nos píxeis do ecrã, como o lobby, e com a mesma escala do 3D.
func fit_viewer() -> void:
	if not is_instance_valid(viewer_frame):
		return
	UiKit.sharpen(viewer_frame, viewer.size, 1.28 if ArenaFinish.raw else 2.0)
	if VideoSettings.PcLook.steady():
		VideoSettings.PcLook.sharpen(viewer_viewport, 2)
	elif is_inside_tree():
		var scale_3d: float = preload("res://scripts/settings/video_settings.gd").window_scale(get_viewport().scaling_3d_scale)
		if not is_equal_approx(viewer_viewport.scaling_3d_scale, scale_3d):
			viewer_viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			viewer_viewport.scaling_3d_scale = scale_3d
	frame_viewer()

## O sítio onde o robô está: o mundo dele (cenario.gd), que é o que vai com ele para o lobby. Quem ainda não tem o seu, os
## que falta vencer e a montra dos tijolos ficam no palco azul do lobby (arena_view.lobby_set).
func dress_viewer() -> void:
	var plain: bool = viewer_brick_mode or (skins_progress != null and not skins_progress.is_unlocked(preview_index))
	var place: String = "" if plain else Cenario.of(preview_index)
	var key: String = "%s|%d" % [place, preview_index] if place != "" else "arena|%d" % arena_view.get_instance_id()
	if is_instance_valid(viewer_set) and viewer_set_of == key:
		return
	if is_instance_valid(viewer_set):
		viewer_set.free()
	viewer_set_of = key
	viewer_scene_t = 0.0
	if place == "":
		viewer_set = arena_view.lobby_set()
		viewer_stage.add_child(viewer_set)
		return
	viewer_set = Cenario.make(place)
	viewer_stage.add_child(viewer_set)
	viewer_set.setup(place, preview_index, arena_view.presentation_environment)
	viewer_set.own_window()
	fetch_neighbours()

func renew_viewer_sky() -> void:
	if not is_instance_valid(viewer_set) or not is_instance_valid(arena_view):
		return
	var air: Environment = viewer_set.env if viewer_set is Cenario else viewer_set.get_node("Air").environment
	if air != null:
		air.sky = arena_view.presentation_environment.sky

## Os cenários dos pilotos do lado vêm do disco noutra linha, enquanto se olha para este: passar ao seguinte não engasga.
func fetch_neighbours() -> void:
	if DisplayServer.get_name() == "headless":       # (sem ecrã, o desenhador a fingir não aguenta duas linhas ao mesmo tempo)
		return
	var wanted: Dictionary = {}
	for dir in [1, -1]:
		for path in Cenario.files(Cenario.of(wrapi(preview_index + dir, 0, Skins.in_game))):
			wanted[path] = true
	if Robots.form_of(preview_index) >= 0:           # e o que a transformação dele pede
		for path in FORM_FILES + ["res://art/robots/%s.glb" % Robots.AWAKE[preview_index][1]]:
			wanted[path] = true
	for path in viewer_near.keys():
		if not wanted.has(path) and viewer_near[path] != null:
			viewer_near.erase(path)
	for path in wanted:
		if not viewer_near.has(path):
			viewer_near[path] = null
			ResourceLoader.load_threaded_request(path)

func collect_neighbours(wait: bool = false) -> void:
	for path in viewer_near:
		if viewer_near[path] == null and (wait or ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS):
			viewer_near[path] = ResourceLoader.load_threaded_get(path)

func _exit_tree() -> void:
	collect_neighbours(true)          # nenhum fica a meio
	viewer_near.clear()

## Para onde o robô fica virado quando ninguém lhe mexe.
func viewer_front() -> float:
	return PI + float(viewer_set.spec.yaw) if viewer_set is Cenario else VIEWER_FRONT

## O robô está a viver a cena dele: ninguém lhe mexe nem lhe pediu um movimento. De vez em quando (6 s em cada 36) pára e
## o braço mostra como se transforma.
func viewer_acting() -> bool:
	return viewer_set is Cenario and viewer_move == "" and not viewer_brick_mode and viewer_idle > VIEWER_SETTLE and fmod(viewer_scene_t, 36.0) < 29.0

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
	viewer_moves.custom_minimum_size.y = 64
	viewer_moves.hide()
	viewer_column.add_child(viewer_moves)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	viewer_moves.add_child(row)
	for item in MOVES:
		var key = make_button(item[1], false)
		key.custom_minimum_size.y = 62
		key.add_theme_font_size_override("font_size", 19)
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
		UiKit.paint_key(viewer_move_keys[key], "toggle" if key == move else "secondary")
	show_viewer_bricks()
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

## Onde o robô cabe: do topo do ecrã à barra de baixo (ou ao que estiver aberto por cima dela).
func viewer_goal() -> Rect2:
	if not is_instance_valid(hangar_foot) or not is_instance_valid(hangar_dock):
		return Rect2(Vector2.ZERO, viewer.size)
	var top: float = safe_top + 26.0
	var open: bool = hangar_card.visible or viewer_moves.visible
	if vertical:
		return Rect2(0, top, viewer.size.x, maxf((hangar_foot.position.y if open else hangar_dock.position.y) - top - 8.0, 120.0))
	return Rect2(80, top, maxf((hangar_foot.position.x if open else viewer.size.x) - 160.0, 200.0), hangar_dock.position.y - top - 8.0)

func frame_viewer() -> void:
	# Pull the camera back until the whole pilot fits its room, however tall or wide this one is.
	if not is_instance_valid(viewer_camera) or viewer.size.x < 1.0 or viewer.size.y < 1.0:
		return
	var room: Rect2 = viewer_room if viewer_room.size.y > 1.0 else viewer_goal()
	var middle: float = viewer_tall * 0.5
	# What half an image has to cover, plus a little air, converted into a distance.
	var half_tan: float = tan(deg_to_rad(viewer_camera.fov) * 0.5)
	var back: float = maxf(middle + 0.06, 0.85) * viewer.size.y / (half_tan * room.size.y)
	back = maxf(back, viewer_wide * viewer.size.y / (half_tan * room.size.x))
	var distance: float = (back + 0.15) * viewer_zoom
	# Seen from as high as in the lobby, and swaying as slowly as there.
	var tilt: float = VIEWER_TILT + viewer_pitch
	if viewer_form != null:
		distance *= viewer_form.push
	if viewer_set is Cenario:
		tilt = maxf(float(viewer_set.spec.tilt) + viewer_pitch, 0.02)      # nunca por baixo do chão dele
		distance *= float(viewer_set.spec.back)
	if viewer_form != null:
		tilt = maxf(tilt + viewer_form.tilt, 0.02)
	var yaw: float = sin(viewer_clock * 0.2) * 0.10
	var focus := Vector3(0, middle, 0)
	viewer_camera.transform = Transform3D(Basis(), focus + Vector3(sin(yaw) * cos(tilt), sin(tilt), cos(yaw) * cos(tilt)) * distance).looking_at(focus, Vector3.UP)
	# Slide the picture so the pilot stands in the middle of its room.
	var per_pixel: float = 2.0 * distance * half_tan / viewer.size.y
	viewer_camera.h_offset = -(room.get_center().x - viewer.size.x * 0.5) * per_pixel
	# (A wide one does not fill the height: it stands low, near its name, with the light above.)
	var spare: float = maxf(room.size.y - viewer_tall / per_pixel, 0.0) * 0.28 if viewer_zoom >= 0.95 else 0.0
	viewer_camera.v_offset = (room.get_center().y + spare - viewer.size.y * 0.5) * per_pixel
	if viewer_form != null:
		viewer_camera.h_offset += viewer_form.jolt.x * distance * 0.25
		viewer_camera.v_offset += viewer_form.jolt.y * distance * 0.25
	VideoSettings.PcLook.lens(viewer_camera, distance)

## How tall and how wide what stands on the turntable is, in world units.
func measure_viewer_pilot() -> void:
	if viewer_brick_mode and is_instance_valid(viewer_showcase):
		viewer_tall = 0.82 * SHOWCASE_SCALE
		viewer_wide = 1.0
		return
	if not is_instance_valid(viewer_pilot):
		return
	var tall := 0.0
	var wide := 0.0
	for node in viewer_pilot.find_children("*", "MeshInstance3D", true, false):
		var box: AABB = node.transform * node.get_aabb()
		var walk: Node3D = node.get_parent()
		while walk != null and walk != viewer_pilot:
			box = walk.transform * box
			walk = walk.get_parent()
		tall = maxf(tall, box.end.y)
		if box.end.y > 0.3:      # (o anel e a sombra dos pés não contam)
			wide = maxf(wide, maxf(absf(box.position.x), absf(box.end.x)))
	viewer_tall = clampf(tall, 1.2, 4.0)
	viewer_wide = clampf(wide, 0.45, 0.70)
	# The new HÉLIO is as wide as his wings, the new ECLIPSE as the blades around him.
	var span: float = Wings.SPAN if not Wings.of(viewer_pilot).is_empty() else Shards.SPAN if Shards.of(viewer_pilot) != null else 0.0
	viewer_wide = maxf(viewer_wide, minf(span, 0.82))

func build_viewer_pilot() -> void:
	if not is_instance_valid(arena_view):
		return
	var locked = skins_progress != null and not skins_progress.is_unlocked(preview_index)
	var paint: Dictionary = {} if locked else workshop_preview_paint()
	var brick_style: String = "" if locked else workshop_preview_brick()
	var showcase = workshop_mode and workshop_pick.kind == "brick" and not locked
	if viewer_skin == preview_index and viewer_locked == locked and viewer_paint == paint and viewer_brick_style == brick_style and viewer_brick_mode == showcase and is_instance_valid(viewer_pilot):
		return
	drop_form()
	viewer_paint = paint
	viewer_brick_style = brick_style
	viewer_brick_mode = showcase
	dress_viewer()
	clear_viewer_shots()
	if is_instance_valid(viewer_pilot):
		viewer_pilot.queue_free()
	# A locked pilot is a dark silhouette: only a hard skin's neon glows faintly through.
	Robots.shadow_build = locked
	viewer_pilot = arena_view.build_player(CYAN, 0, preview_index, viewer_turntable, false, paint)
	Robots.shadow_build = false
	viewer_pilot.position = Vector3.ZERO
	viewer_pilot.visible = not showcase
	viewer_pilot.get_node("TeamRing").visible = not viewer_set is Cenario
	if is_instance_valid(viewer_showcase):
		viewer_showcase.queue_free()
	if showcase:
		# One big brick in the middle of the pedestal, standing on it.
		viewer_showcase = arena_view.make_brick(viewer_turntable, {"team": 0, "p": Vector2.ZERO, "rotation": 0.0}, preview_index, false, brick_style)
		viewer_showcase.scale = Vector3.ONE * SHOWCASE_SCALE
	if not is_instance_valid(viewer_shadow):
		# A soft contact shadow, so the pilot stands on the plate instead of floating over it.
		viewer_shadow = MeshInstance3D.new()
		var plane = PlaneMesh.new()
		plane.size = Vector2(1.5, 1.5)
		viewer_shadow.mesh = plane
		viewer_shadow.material_override = arena_view.soft_disc_material(Color(0.02, 0.03, 0.06, 0.45))
		viewer_shadow.position = Vector3(0, 0.004, 0)
		viewer_turntable.add_child(viewer_shadow)
	measure_viewer_pilot()
	frame_viewer()
	for brick in viewer_bricks:
		brick.queue_free()
	viewer_bricks.clear()
	# Two exhibition bricks of the skin's theme; the second shows a lost life.
	for side in ([] if showcase else [-1, 1]):
		# Beside the pilot and a step behind, so they never stand in front of it, and all of
		# it on the pedestal.
		var data = {"team": 1 if locked else 0, "p": Vector2(side * 0.6, -0.36), "rotation": side * 0.6}
		# Its own themed brick; locked, a dark shape like the pilot (a hard skin keeps its neon).
		Robots.shadow_build = locked
		viewer_bricks.append(arena_view.make_brick(viewer_turntable, data, preview_index, false, brick_style))
		Robots.shadow_build = false
		viewer_bricks[-1].position.y = 0.0
	if viewer_bricks.size() > 1:
		viewer_bricks[1].scale = Vector3.ONE * arena_view.Rules.brick_scale(2)
		viewer_bricks[1].get_node("HP2").hide()
		if viewer_bricks[1].has_node("HP2b"):
			viewer_bricks[1].get_node("HP2b").hide()
	viewer_skin = preview_index
	viewer_locked = locked
	if is_instance_valid(viewer_moves):      # só os robôs em juntas têm movimentos para mostrar
		viewer_can_move = not locked and not showcase and Motion.can(viewer_pilot.get_node("Body"))
		show_move("")
	refresh_hangar_keys()
	viewer_fire_timer = 0.35
	viewer_rig_t = 0.6
	viewer_rig_k = 0.0

func zoom_viewer(amount: float) -> void:
	if is_zero_approx(amount):
		viewer_zoom = 1.0
		viewer_pitch = 0.0
	else:
		viewer_zoom = clampf(viewer_zoom + amount, 0.35, 1.6)
	frame_viewer()

func viewer_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP: zoom_viewer(-0.1)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN: zoom_viewer(0.1)
		elif event.double_click: zoom_viewer(0.0)      # dois toques: volta a enquadrar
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
				frame_viewer()
			viewer_pinch = span
			viewer_idle = 0.0
		return
	if event is InputEventMagnifyGesture:
		viewer_zoom = clampf(viewer_zoom / event.factor, 0.35, 1.6)
		frame_viewer()
		return
	# Touch also arrives as emulated mouse motion, so one path serves phones and PC.
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and viewer_touches.size() < 2:
		viewer_yaw += event.relative.x * 0.012
		viewer_pitch = clampf(viewer_pitch + event.relative.y * 0.006, -0.35, 1.1)
		viewer_idle = 0.0
		frame_viewer()

func pinch_span() -> float:
	if viewer_touches.size() < 2:
		return 0.0
	var points = viewer_touches.values()
	return (points[0] as Vector2).distance_to(points[1])

## Transforma o robô que está no prato, salta para o fim da cena se ela vai a meio, ou volta atrás se já acabou.
func toggle_form() -> void:
	if viewer_form != null:
		viewer_form.tap()
	elif Robots.form_of(preview_index) >= 0 and not viewer_locked and not viewer_brick_mode and is_instance_valid(viewer_pilot):
		if hangar_sheet != "":
			open_hangar_sheet(hangar_sheet)          # o que estiver aberto fecha-se: a cena quer o ecrã
		show_move("")
		viewer_idle = 9.0                            # vira-se para nós
		viewer_form = load(FORM_SCENE).new()
		viewer_stage.add_child(viewer_form)
		viewer_form.setup(self, preview_index)
		viewer_form.begin()
	refresh_hangar_keys()

## O corpo da forma, no mesmo sítio do prato.
func build_form(form: int) -> Node3D:
	var pilot: Node3D = arena_view.build_player(CYAN, 0, form, viewer_turntable, false, {})
	pilot.position = Vector3.ZERO
	pilot.get_node("TeamRing").visible = not viewer_set is Cenario
	return pilot

func size_of(pilot: Node3D) -> Vector2:
	var was := [viewer_pilot, viewer_tall, viewer_wide]
	viewer_pilot = pilot
	measure_viewer_pilot()
	var found := Vector2(viewer_tall, viewer_wide)
	viewer_pilot = was[0]
	viewer_tall = was[1]
	viewer_wide = was[2]
	return found

## O nome do robô, ou o da forma dele, na cor dela.
func form_named(yes: bool) -> void:
	var form: int = Robots.form_of(preview_index)
	hangar_name.text = tr(String(viewer_form.Rules.FORMS[form].nome)) if yes else skin_name.text
	hangar_name.add_theme_color_override("font_color", viewer_form.tone.lerp(Color.WHITE, 0.25) if yes else Color.WHITE)
	if not yes and skins_overlay.visible:
		skin_previewed.emit(preview_index)
	refresh_hangar_keys()

## No auge da transformação entra a música dela.
func form_sung() -> void:
	UiMotion.enter(hangar_name)
	var song: String = String(viewer_form.Forms.PLACES.get(preview_index, {}).get("musica", ""))
	if song != "" and skins_overlay.visible:
		form_previewed.emit("form_%d" % preview_index, "res://audio/sfx/fight/%s.ogg" % song)

## Larga a transformação já, sem cena: o robô de sempre volta ao prato.
func drop_form() -> void:
	if viewer_form == null:
		return
	var gone: Node3D = viewer_form
	var sang: bool = gone.on()
	gone.drop()
	viewer_form = null
	gone.queue_free()
	hangar_name.text = skin_name.text
	hangar_name.add_theme_color_override("font_color", Color.WHITE)
	if sang and skins_overlay.visible:
		skin_previewed.emit(preview_index)
	refresh_hangar_keys()

func animate_viewer(dt: float) -> void:
	viewer_clock += dt
	viewer_idle += dt
	collect_neighbours()
	if viewer_form != null:
		viewer_form.tick(dt)          # (a voltar atrás, acaba aqui: drop_form)
	# Transformado, ou a caminho disso: quem lhe dá a pose é a transformação (menos a meio de um movimento escolhido).
	var formed: bool = viewer_form != null and (viewer_form.busy() or viewer_move == "")
	# O robô desliza para o espaço que lhe fica quando a ficha ou a oficina abrem.
	var goal := viewer_goal()
	var ease_: float = 1.0 - exp(-dt * 9.0)
	viewer_room = goal if viewer_room.size.y < 1.0 else Rect2(viewer_room.position.lerp(goal.position, ease_), viewer_room.size.lerp(goal.size, ease_))
	frame_viewer()
	if viewer_brick_mode:
		# The brick turns on its own, like a showroom piece, until a finger turns it.
		if viewer_idle > VIEWER_SETTLE:
			viewer_yaw += dt * 0.6
		viewer_fire_timer = 1.0
	elif viewer_idle > VIEWER_SETTLE:
		viewer_yaw = lerp_angle(viewer_yaw, viewer_front() + viewer_rig_turn * smoothstep(0.0, 0.35, viewer_rig_k), minf(dt * 2.5, 1.0))
	viewer_turntable.rotation.y = viewer_yaw + (viewer_form.spin if viewer_form != null else 0.0)
	var body: Node3D = viewer_pilot.get_node("Body")
	var mover = Motion.of(body)
	var acting: bool = mover != null and viewer_form == null and viewer_acting()
	if viewer_set is Cenario and viewer_set.visible:
		viewer_scene_t += dt
		viewer_set.animate(dt, viewer_camera, mover, acting)
	if formed:
		viewer_form.pose(dt)
		viewer_rig_k = 1.0
		viewer_rig_turn = 0.0
		viewer_rig_t = 2.4 + VIEWER_RIG_SPAN
	elif acting:
		body.set_meta("deploy", move_toward(float(body.get_meta("deploy", 1.0)), 0.0, dt * 1.6))
		viewer_rig_k = 1.0
		viewer_rig_turn = 0.0
		viewer_rig_t = 2.4 + VIEWER_RIG_SPAN      # a seguir, o mecanismo começa pela mão
	elif mover == null or (viewer_move == "" and not mover.wants_hand()):
		viewer_rig_k = animate_viewer_rig(body, dt)
	else:
		viewer_rig_k = 1.0 - clampf(float(body.get_meta("deploy", 1.0)) * 1.02, 0.0, 1.0)
		viewer_rig_turn = 0.0
	arena_view.spin_parts(body, viewer_clock)
	if formed:
		pass
	elif mover != null:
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
	# One short line over JOGAR holds all of it: each half says the least it can.
	if not fresh_skins.is_empty():
		lines.append(tr("Skin nova: %s") % String(Skins.CATALOG[fresh_skins[0]].name) if fresh_skins.size() == 1 else tr("%d skins novas") % fresh_skins.size())
	if not buyable.is_empty():
		lines.append(tr("%s ao teu alcance") % tr(String(cheapest.name)) + (tr(" (e mais %d)") % (buyable.size() - 1) if buyable.size() > 1 else ""))
	news_text = "  ·  ".join(lines)
	refresh_home()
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

func viewer_palette() -> Dictionary:
	return Skins.colors(viewer_skin, CORAL, true) if viewer_locked else Skins.colors(viewer_skin, CYAN)

func build_workshop() -> void:
	workshop_scroll = ScrollContainer.new()
	workshop_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	workshop_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	workshop_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	hangar_card.add_child(workshop_scroll)
	var column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	workshop_scroll.add_child(column)
	var head = HBoxContainer.new()
	column.add_child(head)
	workshop_title = label("OFICINA", 28, WHITE, true)
	workshop_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(workshop_title)
	workshop_wallet = caption("", 21, WHITE)
	workshop_wallet.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	workshop_wallet.size_flags_vertical = Control.SIZE_FILL
	workshop_wallet.draw.connect(func(): brick_mark(workshop_wallet, Vector2(-18, workshop_wallet.size.y * 0.5)))
	head.add_child(workshop_wallet)
	# Jumps to each section; TIJOLOS turns the pedestal into the brick showcase.
	workshop_tabs = make_tabs(column, ["PINTURA", "DISPAROS", "TIJOLOS"], func(i): jump_workshop(["paint", "shot", "brick"][i]))
	column.add_child(caption("PINTURA"))
	workshop_paints = HFlowContainer.new()
	column.add_child(workshop_paints)
	column.add_child(caption("COR DOS DISPAROS"))
	workshop_shots = HFlowContainer.new()
	column.add_child(workshop_shots)
	column.add_child(caption("TIJOLOS DA MURALHA"))
	workshop_bricks = HFlowContainer.new()
	column.add_child(workshop_bricks)
	for flow in [workshop_paints, workshop_shots, workshop_bricks]:
		flow.add_theme_constant_override("h_separation", 0)
		flow.add_theme_constant_override("v_separation", 8)
	workshop_note = label("", 17, MUTED)
	workshop_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	workshop_note.custom_minimum_size.x = 300
	column.add_child(workshop_note)
	workshop_scroll.hide()

func set_workshop(on: bool) -> void:
	# The workshop opens over the foot of the screen; the pilot stays on its pedestal above.
	workshop_mode = on and skins_progress != null and skins_progress.is_unlocked(preview_index)
	hangar_sheet = ""
	arrange_hangar()
	if workshop_mode:
		var current = cosmetics_state.paint_of(preview_index) if cosmetics_state != null else ""
		workshop_pick = {"kind": "paint", "id": current}
	refresh_workshop()
	build_viewer_pilot()
	show_viewer_bricks()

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
	chip.custom_minimum_size = Vector2(164, 92)
	chip.focus_mode = Control.FOCUS_NONE
	chip.tooltip_text = text.replace("\n", " · ")
	UiKit.paint_key(chip, "toggle" if chosen else "secondary")
	var words: PackedStringArray = text.split("\n")
	# The colours themselves as small plates along the top, then the name and what it costs.
	chip.draw.connect(func():
		for i in range(colors.size()):
			var at = Vector2(chip.size.x * 0.5 + (i - (colors.size() - 1) * 0.5) * 27.0, 24)
			UiKit.slab(chip, Rect2(at - Vector2(15, 8), Vector2(30, 16)), colors[i], 5.0)
		chip.draw_string(UiKit.label_font(), Vector2(12, 58), words[0], HORIZONTAL_ALIGNMENT_CENTER, chip.size.x - 24.0, 19, WHITE)
		if words.size() > 1:
			chip.draw_string(UiKit.label_font(), Vector2(12, 78), words[1], HORIZONTAL_ALIGNMENT_CENTER, chip.size.x - 24.0, 15, MUTED))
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
	workshop_wallet.text = str(int(power_shop.bricks) if power_shop != null else 0)
	if not workshop_tabs.is_empty():
		choose_tab(workshop_tabs, maxi(["paint", "shot", "brick"].find(String(workshop_pick.kind)), 0))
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
		workshop_note.text = tr("PLATINA · Vence todos os robôs.") if id == "platina" else tr("Ganha-se com 15 vitórias seguidas na MARATONA.")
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
	preview_index = clampi(index, 0, Skins.in_game - 1)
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
	var bosses = Skins.in_game - 1
	skins_total.text = tr("COLEÇÃO: %d / %d") % [skins_progress.unlocked_count(), Skins.in_game]
	var secret: bool = not open and entry.has("secret")      # o MAGNUS IMPERADOR, até a história o mostrar
	skin_name.text = "???" if secret else String(entry.name)
	if viewer_form == null or not viewer_form.on():
		hangar_name.text = skin_name.text
	skin_weapon.text = tr(String(entry.weapon))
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
	for thumb in skin_thumbs:
		thumb.get_child(0).queue_redraw()
	skin_swatches.queue_redraw()
	refresh_hangar_grid()
	if skins_overlay.visible:
		# A boss beaten while the panel is open swaps to its true colours.
		build_viewer_pilot()

func draw_swatches() -> void:
	var entry: Dictionary = Skins.CATALOG[preview_index]
	var locked = skins_progress != null and not skins_progress.is_unlocked(preview_index)
	var colors = Skins.colors(preview_index, CYAN)
	if locked:
		colors = Skins.colors(preview_index, CORAL, true)
	var items = [["CASACO", colors.body], ["LUZ", colors.light], ["DISPARO", colors.shot]]
	var font_small := UiKit.label_font()
	for i in range(3):
		var at = Vector2(i * 124.0, 4.0)
		UiKit.slab(skin_swatches, Rect2(at, Vector2(30, 17)), items[i][1], 5.0)
		skin_swatches.draw_string(font_small, at + Vector2(38, 14), tr(items[i][0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, WHITE)
	var note = "Paleta própria · ombros na cor da equipa"
	if locked:
		note = "Roda o piloto para veres todos os detalhes"
	elif entry.body == "" and entry.shot == "":
		note = "Cores da equipa: jade ou coral"
	elif entry.body == "":
		note = "Casaco da equipa · luz e disparo próprios"
	skin_swatches.draw_string(font, Vector2(0, 46), tr(note), HORIZONTAL_ALIGNMENT_LEFT, -1, 15, MUTED)

func draw_thumb(canvas: Control, index: int) -> void:
	var locked = skins_progress != null and not skins_progress.is_unlocked(index)
	var chosen: bool = index == preview_index
	var face := Rect2(Vector2(2, 0), Vector2(canvas.size.x - 4.0, 92.0))
	UiKit.slab(canvas, face, UiKit.CARD_HI if chosen else UiKit.CARD, 12.0)
	var dark: Texture2D = dark_portrait(index) if locked else null
	var picture: Texture2D = dark if dark != null else robot_portrait(index, false)
	UiKit.cover_slab(canvas, picture, face, 12.0, 0.42, Color.WHITE if dark != null or not locked else Color(0.12, 0.12, 0.15))
	if chosen:
		UiKit.fill(canvas, Rect2(face.position.x, face.end.y + 7.0, face.size.x - 12.0, 5.0), SUN)
	elif skins_progress != null and skins_progress.selected == index:
		UiKit.fill(canvas, Rect2(face.position.x, face.end.y + 7.0, face.size.x - 12.0, 5.0), Color(WHITE, 0.4))

func open_skins() -> void:
	reset_touch()
	if skins_progress != null:
		# Opening the panel is what marks them as seen; the dot goes out.
		skins_progress.mark_seen()
		skins_progress.save_preferences()
		refresh_news()
	if is_instance_valid(viewer_camera):
		viewer_camera.current = true
	if not (is_finite(viewer_zoom) and is_finite(viewer_pitch) and is_finite(viewer_yaw)):
		viewer_zoom = 1.0
		viewer_pitch = 0.0
	# Built afresh every time the hangar opens, whatever the last visit left on the turntable.
	viewer_skin = -1
	skins_overlay.show()
	hangar_sheet = ""
	open_skin_detail(skins_progress.selected if skins_progress != null else 0)

## O piloto seguinte ou o anterior, a rodar para dentro do palco.
func step_pilot(dir: int) -> void:
	preview_skin(wrapi(preview_index + dir, 0, Skins.in_game))
	viewer_yaw = viewer_front() - dir * 1.1
	viewer_idle = 9.0

## Abre ou fecha o menu, os movimentos ou a ficha.
func open_hangar_sheet(id: String) -> void:
	var wanted := "" if hangar_sheet == id else id
	if workshop_mode:
		set_workshop(false)
	if hangar_sheet == "movimentos" and wanted != "movimentos":
		show_move("")
	hangar_sheet = wanted
	arrange_hangar()
	show_viewer_bricks()

## O que se vê, conforme o que está aberto.
func arrange_hangar() -> void:
	skins_scroll.visible = hangar_sheet == "info" and not workshop_mode
	workshop_scroll.visible = workshop_mode
	hangar_card.visible = workshop_mode or hangar_sheet == "info"
	viewer_moves.visible = hangar_sheet == "movimentos" and not workshop_mode
	hangar_drawer.visible = hangar_sheet == "menu" and not workshop_mode
	skin_action.visible = not workshop_mode
	workshop_action.visible = workshop_mode
	refresh_hangar_keys()
	layout_hangar()
	if hangar_drawer.visible:
		UiMotion.cascade(hangar_drawer.get_children().filter(func(k): return k.visible))
	elif hangar_card.visible:
		UiMotion.enter(hangar_card)
	elif viewer_moves.visible:
		UiMotion.enter(viewer_moves)

func refresh_hangar_keys() -> void:
	if hangar_keys.is_empty():
		return
	if hangar_sheet == "movimentos" and not viewer_can_move:
		hangar_sheet = ""
		viewer_moves.hide()
	var open: bool = skins_progress != null and skins_progress.is_unlocked(preview_index)
	hangar_keys.movimentos.visible = viewer_can_move or workshop_mode
	hangar_keys.oficina.visible = open
	hangar_keys.menu.chosen = hangar_drawer.visible
	hangar_keys.forma.visible = open and not workshop_mode and Robots.form_of(preview_index) >= 0
	if hangar_keys.forma.visible:
		hangar_keys.forma.icon_id = Powers.base_id(String(Skins.CATALOG[preview_index].ultimate))
		hangar_keys.forma.tone = Robots.AWAKE[preview_index][0]
	hangar_keys.forma.chosen = viewer_form != null and viewer_form.on()
	layout_hangar()

## Os tijolos do piloto vão para o pedestal com a ficha aberta, que é onde se fala deles.
func show_viewer_bricks() -> void:
	for brick in viewer_bricks:
		brick.visible = hangar_sheet == "info" and viewer_move == ""

## A barra, o menu e o que estiver aberto no sítio, em qualquer ecrã.
func layout_hangar() -> void:
	if not is_instance_valid(hangar_foot) or hangar_keys.is_empty():
		return
	var dock := dock_rect()
	hangar_dock.position = dock.position
	hangar_dock.size = dock.size
	hangar_drawer.reset_size()
	hangar_drawer.position = Vector2(dock.end.x - hangar_drawer.size.x, dock.position.y - hangar_drawer.size.y - 10.0)
	# A ficha e a oficina abrem por cima da barra, sobre a mesma sombra; os movimentos são uma fila só.
	var width: float = dock.size.x if vertical else minf(520.0, size.x * 0.44)
	hangar_card.custom_minimum_size.y = clampf(size.y * (0.42 if vertical else 0.60), 150.0, 680.0) if hangar_card.visible else 0.0
	hangar_foot.custom_minimum_size.x = width
	var need: Vector2 = Vector2(width, hangar_foot.get_combined_minimum_size().y)
	hangar_foot.size = need
	hangar_foot.position = Vector2(dock.position.x if vertical else size.x - UiKit.SIDE - width, dock.position.y - need.y - 14.0)
	# A ficha e a oficina já dizem o nome por baixo ou tapam o topo.
	hangar_name.visible = not hangar_card.visible or workshop_mode
	hangar_name.position = Vector2(0, safe_top + 18.0)
	hangar_name.size = Vector2(size.x, 46)
	var middle: float = viewer_goal().get_center().y - 60.0
	hangar_keys.antes.position = Vector2(0, middle)
	hangar_keys.depois.position = Vector2((hangar_foot.position.x if hangar_card.visible and not vertical else size.x) - 60.0, middle)
	for child in skins_panel.get_children():
		if child is Control and child.mouse_filter == Control.MOUSE_FILTER_IGNORE:
			child.queue_redraw()

func close_skins() -> void:
	if workshop_mode:
		set_workshop(false)
	drop_form()
	hangar_sheet = ""
	skins_overlay.hide()
	skin_preview_closed.emit()
	clear_viewer_shots()

func make_back_button() -> Button:
	var key = MapKey.make("key", "voltar")
	key.name = "Voltar"
	key.tooltip_text = "Voltar"
	return key

## The big key of a bar, taking the room the others leave.
func dock_key(dock: HBoxContainer, text: String, primary: bool = true) -> Button:
	var key = make_button(text, primary)
	key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	key.custom_minimum_size.y = UiKit.DOCK
	key.clip_text = true
	key.add_theme_font_size_override("font_size", 27)
	dock.add_child(key)
	return key

## The page being opened goes on top of whatever it was opened from (the options from the pause, the credits from the
## options, the shop from the map): the pages are drawn in the order they were built, which is not that one.
func raise_page(overlay: Control) -> void:
	if overlay.get_parent() == self:
		move_child(overlay, -1)

## Where a page goes: the whole screen inside the margins and the phone's safe area.
func page_rect() -> Rect2:
	var top: float = safe_top + 22.0
	return Rect2(UiKit.SIDE, top, size.x - UiKit.SIDE * 2.0, size.y - safe_bottom - UiKit.UNDER - top)

func dock_rect() -> Rect2:
	var page := page_rect()
	return Rect2(page.position.x, page.end.y - UiKit.DOCK, page.size.x, UiKit.DOCK)

## A quiet line under a title or over a group, in the condensed face.
func caption(text: String, font_size: int = 18, color: Color = MUTED) -> Label:
	var l = Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_font_override("font", UiKit.label_font())
	l.add_theme_color_override("font_color", color)
	return l

## A row of options side by side, one of them chosen: words alone, the chosen one on a plate with the line under it.
func make_tabs(parent: Control, names: Array, on_pick: Callable) -> Array:
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	parent.add_child(row)
	var keys: Array = []
	for i in range(names.size()):
		var tab = make_button(names[i], false)
		tab.focus_mode = Control.FOCUS_NONE
		tab.custom_minimum_size.y = 58
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.clip_text = true
		tab.add_theme_font_size_override("font_size", 18)
		tab.pressed.connect(func(): on_pick.call(i))
		row.add_child(tab)
		keys.append(tab)
	choose_tab(keys, 0)
	return keys

func choose_tab(keys: Array, index: int) -> void:
	for i in range(keys.size()):
		UiKit.paint_key(keys[i], "toggle" if i == index else "tab")

func build_hangar_grid() -> void:
	hangar_grid = Control.new()
	hangar_grid.name = "HangarGrid"
	hangar_grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hangar_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skins_overlay.add_child(hangar_grid)
	var page := make_page(hangar_grid, "COLEÇÃO", "", func(): hangar_back())
	hangar_column = page.panel
	# How much of the collection is yours, beside the title.
	hangar_count = caption("", 22)
	hangar_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hangar_count.size_flags_vertical = Control.SIZE_FILL
	page.head.add_child(hangar_count)
	# The filter: everyone, yours, still to beat.
	hangar_tabs = make_tabs(page.body, ["TODOS", "TEUS", "POR VENCER"], set_hangar_filter)
	hangar_scroll = ScrollContainer.new()
	hangar_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hangar_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.body.add_child(hangar_scroll)
	hangar_box = GridContainer.new()
	hangar_box.columns = 3
	hangar_box.add_theme_constant_override("h_separation", 0)
	hangar_box.add_theme_constant_override("v_separation", 10)
	hangar_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hangar_scroll.add_child(hangar_box)
	# A filter with nothing in it says so instead of leaving the page blank.
	hangar_empty = label("", 18, MUTED)
	hangar_empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hangar_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hangar_empty.custom_minimum_size.y = 120
	page.body.add_child(hangar_empty)
	page.body.move_child(hangar_empty, hangar_scroll.get_index())
	var empty := StyleBoxEmpty.new()
	for index in range(Skins.in_game):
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
	if hangar_sheet == "movimentos":
		show_move("")
	drop_form()
	hangar_sheet = ""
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
	viewer_zoom = 1.0
	viewer_pitch = 0.0
	viewer_room = Rect2()
	preview_skin(index)
	viewer_yaw = viewer_front()
	arrange_hangar()
	UiMotion.enter(skins_panel)

## Back inside the hangar: from the collection, the workshop, the moves or the sheet to the pilot
## alone. False when only the pilot is showing (back then closes the hangar).
func hangar_back() -> bool:
	if not skins_overlay.visible:
		return false
	if workshop_mode:
		set_workshop(false)
		return true
	if hangar_grid.visible:
		open_skin_detail(preview_index)
		return true
	if hangar_sheet != "":
		open_hangar_sheet(hangar_sheet)
		return true
	return false

func set_hangar_filter(index: int) -> void:
	hangar_filter = index
	choose_tab(hangar_tabs, index)
	refresh_hangar_grid()
	hangar_scroll.scroll_vertical = 0
	UiMotion.cascade(hangar_cards.filter(func(c): return c.visible).slice(0, 9), 0.0)

func refresh_hangar_grid() -> void:
	if hangar_grid == null or skins_progress == null:
		return
	hangar_count.text = "%d/%d" % [skins_progress.unlocked_count(), Skins.in_game]
	for index in range(hangar_cards.size()):
		var open: bool = skins_progress.is_unlocked(index)
		var card: Button = hangar_cards[index]
		card.visible = hangar_filter == 0 or (hangar_filter == 1 and open) or (hangar_filter == 2 and not open)
		card.queue_redraw()
	var none: bool = hangar_cards.all(func(c): return not c.visible)
	hangar_empty.visible = none
	hangar_empty.text = tr("Já venceste todos os pilotos: a coleção está completa!") if hangar_filter == 2 else tr("Ainda não tens pilotos desta lista.")

## Sizes the cards to the screen: three to a row on a phone, six on a wide screen.
func layout_hangar_grid() -> void:
	if hangar_grid == null:
		return
	var width: float = page_rect().size.x
	hangar_box.columns = 3 if width < 900.0 else 6
	var card_w: float = floorf(width / float(hangar_box.columns))
	for card in hangar_cards:
		card.custom_minimum_size = Vector2(card_w, floorf(card_w * 1.36))

## Um cartão da coleção: o robô a encher a placa e o nome, pequeno. Mais nada, a não ser o que muda: o traço no equipado
## e a sombra nos que faltam vencer.
func draw_robot_card(card: Button, index: int) -> void:
	var locked: bool = skins_progress != null and not skins_progress.is_unlocked(index)
	var worn: bool = skins_progress != null and skins_progress.selected == index
	var entry: Dictionary = Skins.CATALOG[index]
	var face := Rect2(Vector2(3, 0), card.size - Vector2(6, 0)).grow(-2.0 if card.button_pressed else 0.0)
	UiKit.slab(card, face, UiKit.CARD_HI if worn or card.is_hovered() else UiKit.CARD, 18.0, SUN if worn else Color.TRANSPARENT, 5)
	# A pilot still to beat stands in the dark with its neon lit (its own dark render); without
	# one, its picture dimmed.
	var dark: Texture2D = robot_dark_art.get(index) if locked else null
	var tex: Texture2D = dark if dark != null else robot_art.get(index)
	if tex != null:
		var room := Rect2(face.position + Vector2(8.0, 10.0), Vector2(face.size.x - 16.0, face.size.y - 54.0))
		var scale: float = minf(room.size.x / tex.get_width(), room.size.y / tex.get_height())
		var shown: Vector2 = tex.get_size() * scale
		var tint := Color.WHITE if (dark != null or not locked) else Color(0.13, 0.14, 0.17)
		card.draw_texture_rect(tex, Rect2(Vector2(room.get_center().x - shown.x * 0.5, room.end.y - shown.y), shown), false, tint)
	var name := "???" if locked and entry.has("secret") else tr(String(entry.name))
	var font := UiKit.label_font()
	var big := 19
	while big > 13 and font.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > face.size.x - 34.0:
		big -= 1
	card.draw_string(font, Vector2(face.position.x, face.end.y - 18.0), name, HORIZONTAL_ALIGNMENT_CENTER, face.size.x - 8.0, big, MUTED if locked else WHITE)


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
		for index in range(Skins.in_game):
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
	var hide_world = skins_overlay.visible or levels_overlay.visible or (bosses_overlay != null and bosses_overlay.visible) or in_room()
	if arena_view != null and is_instance_valid(arena_view) and arena_view.visible == hide_world:
		# The stadium is hidden, not the whole 3D of the window: switching the window's 3D
		# off could take the hangar's own viewer with it on a phone.
		arena_view.visible = not hide_world
		# On a computer the screen's own 3D pass (its shadows, corners and reflections) stops with it: only the window on show pays.
		if VideoSettings.PcLook.on():
			get_viewport().disable_3d = hide_world
	for mark in timing_marks:
		if not mark.is_empty():
			mark[2] += dt
			if mark[2] >= TIMING_SHOWN:
				mark.clear()
			queue_redraw()
	if coach_at.x >= 0 or (mode != "menu" and combo_waiting()):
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
- Anton - Copyright 2020 The Anton Project Authors
- Barlow e Barlow Condensed - Copyright 2017 The Barlow Project Authors

Ícones: Phosphor Icons, licença MIT - Copyright (c) 2023 Phosphor Icons

Símbolos dos poderes: game-icons.net, de Lorc, Delapouite e outros autores, licença CC BY 3.0 (creativecommons.org/licenses/by/3.0), pintados de branco

Componentes de terceiros incluídos no Godot Engine:
%s"""

func open_credits() -> void:
	# The licences the engine and the fonts ask to be shown to players.
	if credits_overlay == null:
		credits_overlay = ColorRect.new()
		credits_overlay.color = UiKit.NIGHT
		credits_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(credits_overlay)
		var page := make_page(credits_overlay, "CRÉDITOS E LICENÇAS", "", func(): credits_overlay.hide())
		var scroll = ScrollContainer.new()
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		page.body.add_child(scroll)
		var parts: Array = []
		for info in Engine.get_copyright_info():
			parts.append("- " + String(info.get("name", "")))
		var body = label(CREDITS_TEXT % [Engine.get_license_text(), "\n".join(parts)], 16, Color(WHITE, 0.85))
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		scroll.add_child(body)
		layout_pages()
	move_child(credits_overlay, -1)
	raise_page(credits_overlay)
	credits_overlay.show()
	UiMotion.enter(credits_overlay.get_child(0))

func make_button(text: String, primary: bool) -> Button:
	# 72 px: a big, easy thumb target on a phone, and it still reads well on a monitor.
	var b = Button.new()
	b.text = text
	b.custom_minimum_size.y = 72
	b.add_theme_font_override("font", UiKit.key_font())
	b.add_theme_font_size_override("font_size", 22)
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
	# The home screen: the pilot in its own world fills it, and low down, where the thumb rests, there is who it is, what is
	# in the wallet and the keys: JOGAR (the map of Voltara, where every place has its mode), HANGAR, LOJA and OPÇÕES.
	menu = PanelContainer.new()
	menu.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	menu.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(menu)
	var list = VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu.add_child(list)
	lobby = preload("res://scripts/ui/lobby.gd").new()
	lobby.hud = self
	var who = HBoxContainer.new()
	who.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list.add_child(who)
	var names = VBoxContainer.new()
	names.add_theme_constant_override("separation", -8)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	who.add_child(names)
	lobby_name = label("", 36, WHITE, true)
	names.add_child(lobby_name)
	lobby_weapon = caption("", 19, Color(WHITE, 0.78))
	names.add_child(lobby_weapon)
	lobby_coins = caption("", 22, WHITE)
	lobby_coins.size_flags_vertical = Control.SIZE_SHRINK_END
	lobby_coins.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	lobby_coins.draw.connect(func(): brick_mark(lobby_coins, Vector2(-20, lobby_coins.size.y * 0.52)))
	who.add_child(lobby_coins)
	# A line of news, only when there is some (a skin just won, a power within reach).
	menu_status = caption(MENU_HINT, 17)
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
	var levels = ButtonGroup.new()
	for level in range(GameSettings.DIFFICULTIES.size()):
		var pick = make_button(GameSettings.DIFFICULTIES[level], false)
		pick.custom_minimum_size.y = 56
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick.toggle_mode = true
		pick.button_group = levels
		pick.focus_mode = Control.FOCUS_NONE
		pick.pressed.connect(func(): difficulty_changed.emit(level))
		level_row.add_child(pick)
		difficulty_buttons.append(pick)
	var play_row = HBoxContainer.new()
	play_row.add_theme_constant_override("separation", 0)
	list.add_child(play_row)
	# O cartão do modo fica escondido (os modos estão no mapa).
	play_row.add_child(lobby.build_mode_card())
	lobby.mode_card.visible = false
	campaign_button = make_button("JOGAR", true)
	campaign_button.custom_minimum_size = Vector2(220, 100)
	campaign_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	campaign_button.add_theme_font_size_override("font_size", 38)
	play_row.add_child(campaign_button)
	campaign_button.pressed.connect(open_world)
	var side_row = HBoxContainer.new()
	side_row.add_theme_constant_override("separation", 0)
	list.add_child(side_row)
	hangar_key = make_button("HANGAR", false)
	# The shop: buy powers with the bricks and choose the two for the match, before going in. (The skins' shop will live here too.)
	shop_key = make_button("LOJA", false)
	options_key = make_button("OPÇÕES", false)
	for key in [hangar_key, shop_key, options_key]:
		key.custom_minimum_size = Vector2(0, UiKit.DOCK)
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key.add_theme_font_size_override("font_size", 25)
		side_row.add_child(key)
	if VideoSettings.PcLook.build():
		# Over the whole screen there is no window to close.
		var out := make_button("SAIR", false)
		out.custom_minimum_size = Vector2(0, UiKit.DOCK)
		out.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		out.add_theme_font_size_override("font_size", 25)
		out.pressed.connect(func(): get_tree().quit())
		side_row.add_child(out)
	hangar_key.pressed.connect(open_skins)
	shop_key.pressed.connect(open_powers)
	options_key.pressed.connect(open_video)
	add_child(lobby)
	skins_button = lobby.rail_keys.hangar
	powers_button = lobby.rail_keys.powers
	quick_button = lobby.sheet_cards.quick

## Who stands in the home screen, what it fights with and the bricks in the wallet.
func refresh_home() -> void:
	if not is_instance_valid(lobby_name):
		return
	var skin: int = clampi(skins_progress.selected if skins_progress != null else 0, 0, Skins.in_game - 1)
	lobby_name.text = String(Skins.CATALOG[skin].name)
	lobby_weapon.text = String(Skins.CATALOG[skin].weapon)
	if UiKit.robot != skin:
		# The menus follow the robot, unless a colour of its own was picked in the Options.
		UiKit.robot = skin
		if UiKit.palette == UiKit.ROBOT and is_node_ready():
			repaint_game(UiKit.ROBOT)
		elif UiKit.palette == UiKit.ROBOT:
			UiKit.mix(UiKit.ROBOT)
	lobby_coins.text = str(int(power_shop.bricks) if power_shop != null else 0)

## The brick that stands for the money: a small plate of the action's colour, leaning like the keys.
func brick_mark(on: CanvasItem, at: Vector2, k: float = 1.0) -> void:
	UiKit.slab(on, Rect2(at - Vector2(13, 7) * k, Vector2(26, 14) * k), SUN, 4.0 * k)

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
		"quick":
			map_chosen.emit("", false)
		"bosses":
			bosses_requested.emit()
		"marathon":
			marathon_requested.emit()
		"ranked":
			open_ranked()
		"pvp":
			open_pvp()
		"tatico":
			open_tactic()
		"luta":
			open_fight()
		_:
			open_world()

func build_pvp_menu() -> void:
	# Three cards, one question each: play a friend on the same Wi-Fi, play the AI, or play online. Under them only what that
	# choice needs, and in the bar the key that starts it.
	pvp_overlay = ColorRect.new()
	pvp_overlay.color = UiKit.NIGHT
	pvp_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(pvp_overlay)
	var frame := make_page(pvp_overlay, "PvP", "Joga contra outra pessoa ou contra a IA.", close_pvp)
	pvp_panel = frame.panel
	var tabs = HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 0)
	frame.body.add_child(tabs)
	var choices: Array = []
	var tab_buttons: Array = []
	var starters: Array = []
	var show_page = func(index: int):
		for k in range(choices.size()):
			choices[k].visible = k == index
			starters[k].visible = k == index
			tab_buttons[k].set_meta("on", k == index)
			tab_buttons[k].queue_redraw()
		pvp_page = index
		if pvp_overlay.visible:
			lan_search.emit(index == 0)
		UiMotion.enter(choices[index])
	var cards := [["wifi", "AMIGO · WI-FI", "Na mesma rede"], ["ai", "CONTRA A IA", "Um duelo, já"], ["online", "ONLINE", "Pelo servidor"]]
	for info in cards:
		var tab = Button.new()
		tab.focus_mode = Control.FOCUS_NONE
		tab.custom_minimum_size = Vector2(0, 168)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			tab.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		MapKey.icon_filter(tab)
		tab.draw.connect(func(): draw_pvp_card(tab, String(info[0]), String(info[1]), String(info[2])))
		tabs.add_child(tab)
		tab_buttons.append(tab)
		var page = VBoxContainer.new()
		page.add_theme_constant_override("separation", 12)
		frame.body.add_child(page)
		choices.append(page)
	for k in range(tab_buttons.size()):
		var index = k
		tab_buttons[k].pressed.connect(func(): show_page.call(index))
	# 1. A friend on the same Wi-Fi: one creates the match, the other sees it here and taps it.
	var wifi: VBoxContainer = choices[0]
	wifi.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wifi.add_child(pvp_note("Os dois no mesmo Wi-Fi: um cria a partida, o outro toca nela aqui."))
	lan_list = LanList.new()
	lan_list.setup(self)
	lan_list.chosen.connect(func(found: Dictionary):
		close_pvp()
		join_requested.emit(String(found.ip), int(found.port), String(found.arena)))
	wifi.add_child(lan_list)
	var host = dock_key(frame.dock, "CRIAR PARTIDA")
	host.pressed.connect(func(): close_pvp(); host_requested.emit())
	starters.append(host)
	# A network that hides its phones from one another: the address, typed by hand, waits behind this key.
	var by_hand = make_button("ENTRAR COM IP", false)
	wifi.add_child(by_hand)
	var row = HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	row.hide()
	wifi.add_child(row)
	by_hand.pressed.connect(func(): by_hand.hide(); row.show(); ip.grab_focus())
	ip = pvp_field(row, "IP (ex.: 192.168.1.20)")
	var join = make_button("ENTRAR", false)
	join.custom_minimum_size = Vector2(160, 66)
	row.add_child(join)
	join.pressed.connect(func(): close_pvp(); join_requested.emit(ip.text.strip_edges(), Online.LAN_PORT, ""))
	# 2. Against the AI: the colosseum duel.
	var ai: VBoxContainer = choices[1]
	ai.add_child(pvp_note("Um duelo contra a IA na arena do PvP."))
	var duel = dock_key(frame.dock, "COLISEU · 1 CONTRA 1")
	duel.pressed.connect(func(): close_pvp(); pvp_ai_requested.emit())
	starters.append(duel)
	# 3. Online, through the game's server.
	var online: VBoxContainer = choices[2]
	var online_ready = Online.available()
	var server_addr = Online.server_address()
	var server_status_text = ("Ligado a: %s:%d" % [server_addr.host, server_addr.port]) if online_ready else "Servidor online ainda não configurado."
	var online_status_label = pvp_note(server_status_text if online_ready else "Joga online: insere o IP do servidor ou usa 127.0.0.1 para testar localmente.")
	online.add_child(online_status_label)
	var srv_row = HBoxContainer.new()
	srv_row.add_theme_constant_override("separation", 6)
	online.add_child(srv_row)
	var srv_input = pvp_field(srv_row, "IP do servidor (ex.: 127.0.0.1)")
	srv_input.text = String(server_addr.host) if String(server_addr.host) != "" else ""
	var srv_btn = make_button("LIGAR IP", false)
	srv_btn.custom_minimum_size = Vector2(160, 66)
	srv_row.add_child(srv_btn)
	var quick = dock_key(frame.dock, "PARTIDA RÁPIDA")
	quick.disabled = not online_ready
	quick.pressed.connect(func(): close_pvp(); online_requested.emit(""))
	starters.append(quick)
	var room_row = HBoxContainer.new()
	room_row.add_theme_constant_override("separation", 6)
	online.add_child(room_row)
	room_code = pvp_field(room_row, "Código da sala")
	room_code.max_length = Online.CODE_LENGTH
	room_code.editable = online_ready
	var enter_room = make_button("ENTRAR", false)
	enter_room.custom_minimum_size = Vector2(160, 66)
	enter_room.disabled = not online_ready
	room_row.add_child(enter_room)
	enter_room.pressed.connect(func():
		var code = Online.clean_code(room_code.text)
		if code.length() == Online.CODE_LENGTH:
			close_pvp()
			online_requested.emit(code))
	var make_room = make_button("CRIAR SALA PARA UM AMIGO", false)
	make_room.disabled = not online_ready
	online.add_child(make_room)
	make_room.pressed.connect(func(): close_pvp(); online_requested.emit(Online.NEW_ROOM))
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
	pvp_overlay.hide()
	show_page.call(0)

func pvp_field(row: Control, hint: String) -> LineEdit:
	var field = LineEdit.new()
	field.placeholder_text = hint
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.custom_minimum_size = Vector2(200, 66)
	field.add_theme_font_size_override("font_size", 19)
	row.add_child(field)
	return field

## A way to play PvP as a card: its picture, the name and a line; the chosen one lighter, with the line under it.
func draw_pvp_card(card: Button, kind: String, title: String, line: String) -> void:
	var on: bool = card.get_meta("on", false)
	var face := Rect2(Vector2(3, 0), card.size - Vector2(6, 0)).grow(-2.0 if card.button_pressed else 0.0)
	UiKit.slab(card, face, UiKit.CARD_HI if on else UiKit.CARD, 16.0, SUN if on else Color.TRANSPARENT, 5)
	var c := Vector2(face.get_center().x, face.position.y + face.size.y * 0.33)
	var ink: Color = WHITE if on else MUTED
	MapKey.draw_glyph(card, c, kind, ink, 1.75)
	var name := tr(title)
	var big := 20
	while big > 13 and UiKit.key_font().get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > face.size.x - 30.0:
		big -= 1
	card.draw_string(UiKit.key_font(), Vector2(face.position.x, face.position.y + face.size.y * 0.70), name, HORIZONTAL_ALIGNMENT_CENTER, face.size.x - 6.0, big, ink)
	card.draw_string(UiKit.label_font(), Vector2(face.position.x, face.position.y + face.size.y * 0.85), tr(line), HORIZONTAL_ALIGNMENT_CENTER, face.size.x - 8.0, 16, MUTED)

func pvp_note(text: String) -> Label:
	var note = label(text, 18, MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 300
	return note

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
		raise_page(ranked_screen)
		ranked_screen.open()

## Se há um emblema a transformar-se noutro no ecrã: no cartão do Estádio, no mapa, ou no ecrã RANQUEADA.
func emblem_turning() -> bool:
	if ranked_screen != null and ranked_screen.visible and ranked_screen.emblem.busy():
		return true
	var stage = city_map.get("rank_stage") if city_map != null else null
	return stage != null and stage.is_visible_in_tree() and stage.emblem.busy()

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

## The room of a Wi-Fi duel (duel_room.gd), built the first time it is needed.
var duel_room: ColorRect = null

func room() -> ColorRect:
	if duel_room == null:
		duel_room = preload("res://scripts/ui/duel_room.gd").new()
		add_child(duel_room)
		duel_room.setup(self)
	return duel_room

func in_room() -> bool:
	return duel_room != null and duel_room.visible

func open_pvp() -> void:
	reset_touch()
	raise_page(pvp_overlay)
	pvp_overlay.show()
	UiMotion.enter(pvp_panel)
	lan_search.emit(pvp_page == 0)

func close_pvp() -> void:
	pvp_overlay.hide()
	lan_search.emit(false)

func show_lan_matches(matches: Array) -> void:
	lan_list.show_matches(matches, not LanFinder.home_addresses().is_empty())

func arena_title(place: String) -> String:
	return String(ArenaTheme.theme(place).get("name", "")) if place != "" else ""

func build_powers_menu() -> void:
	# The shop: every power in a grid, and in the bar the two you take into a match. A card opens its power's sheet: the coin
	# (spin it with a finger, tap it to flip it), a three-step lesson (charge, tap, effect) and the keys to buy it or carry it.
	powers_overlay = ColorRect.new()
	powers_overlay.color = UiKit.NIGHT
	powers_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(powers_overlay)
	var page := make_page(powers_overlay, "LOJA", "Escolhe dois para a partida", close_powers)
	powers_panel = page.panel
	powers_wallet = caption("", 24, WHITE)
	powers_wallet.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	powers_wallet.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	powers_wallet.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	powers_wallet.custom_minimum_size.y = 46
	powers_wallet.draw.connect(func(): brick_mark(powers_wallet, Vector2(-20, powers_wallet.size.y * 0.5 + 1.0)))
	page.head.add_child(powers_wallet)
	power_tabs = make_tabs(page.body, ["TODOS", "ATAQUE", "DEFESA", "COMBOS"], set_power_filter)
	# So many cards do not fit a phone screen: the grid scrolls.
	shop_scroll = ScrollContainer.new()
	shop_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shop_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shop_scroll.custom_minimum_size.y = 170
	page.body.add_child(shop_scroll)
	var grid = GridContainer.new()
	grid.columns = 3
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 8)
	shop_scroll.add_child(grid)
	for index in range(shop_entries().size()):
		var card = Button.new()
		card.focus_mode = Control.FOCUS_NONE
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			card.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		grid.add_child(card)
		var face = Control.new()
		face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		MapKey.icon_filter(face)
		face.draw.connect(func(): draw_power_tile(face, index))
		card.add_child(face)
		card.pressed.connect(func():
			preview_power(index)
			open_power_sheet())
		power_cards.append(card)
	# The last tab: the book of combos.
	combo_book = ComboBook.new(self)
	combo_book.hide()
	page.body.add_child(combo_book)
	combo_book.carry.connect(carry_combo)
	combo_book.wanted.connect(func(id: String):
		preview_power(Powers.index_of(id))
		open_power_sheet())
	# What the three things you take into a match do together, right over the key that shows them.
	kit_links = Control.new()
	kit_links.custom_minimum_size.y = 34
	kit_links.mouse_filter = Control.MOUSE_FILTER_IGNORE
	MapKey.icon_filter(kit_links)
	kit_links.draw.connect(draw_kit_links)
	page.body.add_child(kit_links)
	# The pair you carry: the key that ends the visit.
	power_backpack = dock_key(page.dock, "")
	power_backpack.pressed.connect(close_powers)
	build_power_sheet()
	powers_overlay.hide()

## The sheet of one power, over a shade, rising from the bottom; its bar sits right over the page's.
func build_power_sheet() -> void:
	power_sheet_shade = ColorRect.new()
	power_sheet_shade.color = Color(UiKit.NIGHT, 0.72)
	power_sheet_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	power_sheet_shade.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed:
			close_power_sheet())
	power_sheet_shade.hide()
	powers_overlay.add_child(power_sheet_shade)
	power_sheet = PanelContainer.new()
	power_sheet.hide()
	powers_overlay.add_child(power_sheet)
	var sheet_list = VBoxContainer.new()
	sheet_list.add_theme_constant_override("separation", 14)
	power_sheet.add_child(sheet_list)
	var hero_row = HBoxContainer.new()
	hero_row.add_theme_constant_override("separation", 16)
	sheet_list.add_child(hero_row)
	power_hero = Control.new()
	power_hero.custom_minimum_size = Vector2(178, 190)
	power_hero.mouse_filter = Control.MOUSE_FILTER_STOP
	MapKey.icon_filter(power_hero)
	power_hero.draw.connect(draw_power_hero)
	power_hero.gui_input.connect(hero_input)
	hero_row.add_child(power_hero)
	var info = VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	hero_row.add_child(info)
	power_hero_name = label("", 28, WHITE, true)
	info.add_child(power_hero_name)
	power_hero_stats = caption("", 16)
	power_hero_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(power_hero_stats)
	powers_detail = label("", 17, Color(WHITE, 0.88))
	powers_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	powers_detail.custom_minimum_size = Vector2(300, 40)
	info.add_child(powers_detail)
	# How it works: a tap on the panel moves on to the next step.
	power_demo = Control.new()
	power_demo.clip_contents = true
	power_demo.custom_minimum_size = Vector2(300, 196)
	power_demo.mouse_filter = Control.MOUSE_FILTER_STOP
	MapKey.icon_filter(power_demo)
	power_demo.draw.connect(draw_power_demo)
	power_demo.gui_input.connect(func(event):
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			tutorial_step = (tutorial_step + 1) % TUTORIAL_STEPS.size()
			step_clock = 0.0
			demo_clock = 0.0)
	sheet_list.add_child(power_demo)
	# Its other halves: a card for each combo it makes; a tap goes to the partner.
	sheet_list.add_child(caption("COMBINA COM", 18))
	partner_scroll = ScrollContainer.new()
	partner_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	partner_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	partner_scroll.custom_minimum_size.y = ComboBook.CHIP.y
	sheet_list.add_child(partner_scroll)
	partner_row = HBoxContainer.new()
	partner_row.add_theme_constant_override("separation", 4)
	partner_scroll.add_child(partner_row)
	# The bar: COMPRAR until it is yours; then the two slots.
	power_actions = make_dock(close_power_sheet)
	sheet_list.add_child(power_actions)
	power_buy = dock_key(power_actions, "COMPRAR")
	power_buy.pressed.connect(func(): power_bought.emit(String(shop_entries()[shop_index].id)))
	for slot in range(Powers.KIT_SIZE):
		var equip = dock_key(power_actions, tr("SLOT %d") % (slot + 1))
		equip.pressed.connect(func():
			power_equipped.emit(slot, String(shop_entries()[shop_index].id))
			hero_pop = 1.0)
		power_slot_buttons.append(equip)

# --- the shop's combos ----------------------------------------------------------------------
const ComboBook = preload("res://scripts/ui/combo_book.gd")
var combo_book: ComboBook
var kit_links: Control
var partner_scroll: ScrollContainer
var partner_row: HBoxContainer
var partners_of := ""

func own_ultimate() -> String:
	# The ultimate of the robot you are playing with: the third thing in the kit.
	if skins_progress == null:
		return ""
	return String(Skins.CATALOG[clampi(int(skins_progress.selected), 0, Skins.CATALOG.size() - 1)].get("ultimate", ""))

func refresh_partners() -> void:
	# The cards of COMBINA COM on the sheet of the power being looked at.
	if partner_row == null:
		return
	var id := String(shop_entries()[shop_index].id)
	if partners_of != id:
		partners_of = id
		for old in partner_row.get_children():
			old.queue_free()
		partner_scroll.scroll_horizontal = 0
		for found in Combos.with(id):
			var chip := ComboBook.bare_button()
			chip.custom_minimum_size = ComboBook.CHIP
			var face: Control = chip.get_child(0)
			face.draw.connect(func(): combo_book.draw_chip(face, found, id))
			chip.pressed.connect(func():
				var other := Combos.partner(found, id)
				if not Powers.is_ultimate(other):
					preview_power(Powers.index_of(other)))
			partner_row.add_child(chip)
		if partner_row.get_child_count() == 0 or Combos.with(id).is_empty():
			# ECO has no pair of its own: it goes with whatever came before it.
			var free := label("Com tudo: repete o que usaste por último, e o combo conta outra vez.", 17, Color(WHITE, 0.85))
			free.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			free.custom_minimum_size = Vector2(minf(size.x - UiKit.SIDE * 2.0, 640.0), ComboBook.CHIP.y)
			partner_row.add_child(free)
	for chip in partner_row.get_children():
		if chip is Button:
			chip.get_child(0).queue_redraw()

func carry_combo(ids: Array) -> void:
	# LEVAR: both halves into the two slots, or the only one that is bought into the first slot that is not part of it.
	if ids.size() == 2:
		if power_shop.kit[0] == ids[1] or power_shop.kit[1] == ids[0]:
			ids = [ids[1], ids[0]]
		power_equipped.emit(0, ids[0])
		power_equipped.emit(1, ids[1])
	elif ids.size() == 1 and not power_shop.kit.has(ids[0]):
		power_equipped.emit(0 if Combos.in_kit([power_shop.kit[1], own_ultimate()]).size() > 0 else 1, ids[0])

func draw_kit_links() -> void:
	var c := kit_links
	var found: Array = Combos.in_kit(ComboBook.carried(power_shop, own_ultimate()))
	var font := UiKit.label_font()
	var words := "  ·  ".join(found.map(func(entry): return tr(String(entry.name)))) if not found.is_empty() else tr("Estas duas não fazem combo. Procura as argolas.")
	var letters := 19
	while letters > 12 and font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x > c.size.x - 52.0:
		letters -= 1
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters).x + 38.0
	var from := (c.size.x - wide) * 0.5
	var ink := UiKit.SUN_INK if not found.is_empty() else MUTED
	MapKey.draw_power(c, Vector2(from + 13.0, c.size.y * 0.5), "combo", ink, 26.0)
	c.draw_string(font, Vector2(from + 36.0, c.size.y * 0.5 + letters * 0.36), words, HORIZONTAL_ALIGNMENT_LEFT, -1, letters, ink)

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
	var r = minf(c.size.x, c.size.y) * 0.44
	var bob = sin(hero_clock * 2.2) * 4.0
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
	# The plate with its symbol; its back, while it turns, is the colour of the action.
	UiKit.slab(c, Rect2(-r, -r, r * 2, r * 2), UiKit.CARD if flip >= 0 else SUN, r * 2.0 * UiKit.KEY_SKEW)
	if flip >= 0:
		MapKey.draw_power(c, Vector2.ZERO, id, SUN if owned else Color(WHITE, 0.5), r * 1.3)
	c.draw_set_transform(Vector2.ZERO)
	if not owned:
		# A padlock on the corner until it is bought.
		var lock = center + Vector2(r * 0.72, r * 0.62)
		UiKit.slab(c, Rect2(lock - Vector2(20, 18), Vector2(40, 36)), UiKit.CARD_HI, 6.0)
		MapKey.draw_glyph(c, lock, "cadeado", WHITE, 0.72)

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
	power_buy.visible = not owned
	for slot in range(power_slot_buttons.size()):
		var button: Button = power_slot_buttons[slot]
		var here: bool = power_shop.kit[slot] == entry.id
		button.text = "EQUIPADO" if here else tr("SLOT %d") % (slot + 1)
		button.disabled = ultimate or here or not owned
		button.visible = owned
	for card in power_cards:
		card.get_child(0).queue_redraw()
	refresh_partners()
	if combo_book != null:
		combo_book.refresh()
		kit_links.queue_redraw()
		# How many of them you have already pulled off.
		power_tabs[POWER_KINDS.size()].text = "%s %d/%d" % [tr("COMBOS"), power_shop.combos_done.size(), Combos.LIST.size()]
	if power_backpack != null:
		var pair: Array = []
		for id in power_shop.kit.slice(0, Powers.KIT_SIZE):
			var held: Dictionary = Powers.entry(String(id))
			pair.append(tr(String(held.short)).to_upper() if not held.is_empty() else "—")
		power_backpack.text = " + ".join(pair)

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
	# The three steps as marks along the top, the one on screen lit and filling; what is going on, in a line below.
	var entry: Dictionary = Powers.entry(id)
	var w: float = (c.size.x - 28.0) / TUTORIAL_STEPS.size()
	for step in range(TUTORIAL_STEPS.size()):
		var bar := Rect2(14.0 + step * w, 14.0, w - 8.0, 4.0)
		UiKit.fill(c, bar, Color(WHITE, 0.16 if step != tutorial_step else 0.3))
		if step <= tutorial_step:
			var run := clampf(step_clock / STEP_TIME[step], 0, 1) if step == tutorial_step else 1.0
			UiKit.fill(c, Rect2(bar.position, Vector2(bar.size.x * run, bar.size.y)), SUN if step == tutorial_step else Color(WHITE, 0.45))
	var captions = [tr("Parte %d tijolos do rival e o botão enche") % int(entry.charge), tr("Brilhou? Toca no botão!"), tr("%s em ação") % tr(String(entry.name))]
	var at := Vector2(14, c.size.y - 14.0)
	c.draw_rect(Rect2(0, c.size.y - 38.0, c.size.x, 38.0), Color(UiKit.FIELD, 0.8))
	c.draw_string(UiKit.label_font(), at, captions[tutorial_step], HORIZONTAL_ALIGNMENT_LEFT, c.size.x - 28.0, 18, WHITE)

func draw_lesson_key(c: Control, center: Vector2, r: float, id: String, fill: float, ready: bool, pressed: bool) -> void:
	# A power key as the match shows it: it fills with the charge, and is lit when ready.
	var at := center + Vector2(0, 3.0 if pressed else 0.0)
	if ready:
		var glow: float = r + 5.0 + sin(hero_clock * 8.0) * 3.0
		UiKit.slab(c, Rect2(center - Vector2(glow, glow * 0.94), Vector2(glow * 2.0, glow * 1.88)), Color(SUN, 0.28), glow * 1.88 * UiKit.KEY_SKEW)
	MapKey.draw_power(c, at, id, draw_power_key(c, at, r, fill, ready, pressed), r * 1.2)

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
		"echo":
			# The same burst twice: the second one paler, out of the rings of the first.
			demo_bricks(c, area, CORAL, enemy_y, [3, 5] if u > 0.86 else ([5] if u > 0.42 else []))
			demo_bricks(c, area, CYAN, mine_y)
			for turn in range(2):
				var since: float = u - turn * 0.44
				if since <= 0.0 or since > 0.44:
					continue
				var fly: float = minf(since / 0.40, 1.0)
				for k in range(3):
					demo_ball(c, my_pilot.lerp(demo_brick_row(area, (5 if turn == 0 else 3) + k - 1, true), maxf(0.0, fly - k * 0.06)), Color(color, 1.0 - turn * 0.35), 5.0 - turn)
				if turn == 1:
					for k in range(3):
						c.draw_arc(my_pilot, 12.0 + k * 11.0 + since * 46.0, 0, TAU, 32, Color(color, maxf(0.0, 0.8 - since * 1.8 - k * 0.15)), 2.4, smooth)
		"drone":
			demo_bricks(c, area, CORAL, enemy_y, [1, 7] if u > 0.8 else [])
			demo_bricks(c, area, CYAN, mine_y)
			var shooter: Vector2 = my_pilot - Vector2(56, 0)
			var flier: Vector2 = my_pilot + Vector2(56, -8.0 + sin(demo_clock * 5.0) * 2.0 - 60.0 * (1.0 - clampf(u / 0.16, 0.0, 1.0)))
			for arm in [Vector2(-9, -7), Vector2(9, -7), Vector2(-9, 7), Vector2(9, 7)]:
				c.draw_line(flier, flier + arm, CERAMIC, 2.0, smooth)
				c.draw_arc(flier + arm, 5.5, 0, TAU, 18, color, 2.0, smooth)
			c.draw_circle(flier, 4.5, CERAMIC, true, -1, smooth)
			for k in range(3):
				var fly: float = fmod(u * 1.7 + k / 3.0, 1.0)
				if u > 0.2:
					demo_ball(c, shooter.lerp(demo_brick_row(area, 1, true), fly), CYAN, 4.5)
					demo_ball(c, flier.lerp(demo_brick_row(area, 7, true), fly), color, 4.5)
			demo_pilot(c, shooter, CYAN)
			demo_pilot(c, their_pilot, CORAL)
			return
		"acid":
			# The first round eats the brick; the next one takes twice as much from it.
			demo_bricks(c, area, CORAL, enemy_y, [4] if u > 0.78 else [])
			demo_bricks(c, area, CYAN, mine_y)
			var eaten := demo_brick_row(area, 4, true)
			if u > 0.34 and u <= 0.78:
				c.draw_rect(Rect2(eaten - Vector2(14, 8), Vector2(28, 13)), Color(color, 0.9), true)
				for k in range(3):
					c.draw_line(eaten + Vector2(-8 + k * 8, 4), eaten + Vector2(-8 + k * 8, 9.0 + 4.0 * sin(demo_clock * 4.0 + k)), color, 4.0, smooth)
			demo_ball(c, my_pilot.lerp(eaten, u / 0.34 if u < 0.34 else clampf((u - 0.44) / 0.34, 0.0, 1.0)), color, 5.5)
			if u > 0.78:
				centered_on(c, "×2", eaten + Vector2(0, 22), 16, color)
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
			# Up and down the arc at a run, firing twice as fast, with the heart going.
			var runner: Vector2 = my_pilot + Vector2(sin(demo_clock * 4.2) * 92.0, 0)
			for k in range(6):
				var fly: float = fmod(u * 2.4 + k / 6.0, 1.0)
				demo_ball(c, Vector2(my_pilot.x + sin((demo_clock - fly * 0.55) * 4.2) * 92.0, lerpf(my_pilot.y, enemy_y, fly)), color, 4.5)
			for k in range(3):
				c.draw_line(runner - Vector2(cos(demo_clock * 4.2) * (22.0 + k * 9.0), -4.0 + k * 4.0), runner - Vector2(cos(demo_clock * 4.2) * (12.0 + k * 6.0), -4.0 + k * 4.0), Color(color, 0.7 - k * 0.2), 2.4, smooth)
			c.draw_arc(runner, 16.0 + fmod(demo_clock * 2.3, 1.0) * 16.0, 0, TAU, 32, Color(color, 1.0 - fmod(demo_clock * 2.3, 1.0)), 3.0, smooth)
			demo_pilot(c, runner, CYAN)
			demo_pilot(c, their_pilot, CORAL)
			return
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
	raise_page(powers_overlay)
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
	var tween := power_sheet.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_method(func(down: float):
		power_sheet.offset_bottom = down
		power_sheet.offset_top = down, power_sheet.size.y, 0.0, 0.28)

func close_power_sheet() -> void:
	power_sheet.hide()
	power_sheet_shade.hide()

func layout_power_sheet() -> void:
	if power_sheet == null:
		return
	# The full width of the screen, down to its edge: the bar inside it lands exactly on the page's.
	var face: StyleBoxFlat = UiKit.panel_style(UiKit.PANEL, Color.TRANSPARENT, 30).duplicate()
	face.corner_radius_bottom_right = 0
	face.content_margin_left = UiKit.SIDE
	face.content_margin_right = UiKit.SIDE
	face.content_margin_top = 26
	face.content_margin_bottom = UiKit.UNDER + safe_bottom
	power_sheet.add_theme_stylebox_override("panel", face)
	var inner: float = size.x - UiKit.SIDE * 2.0
	powers_detail.custom_minimum_size.x = maxf(inner - 178.0 - 16.0, 160.0)
	power_demo.custom_minimum_size.x = inner
	# Held to the bottom and growing upwards, so its height follows the words inside.
	power_sheet.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	power_sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	power_sheet.offset_left = 0.0
	power_sheet.offset_right = 0.0
	power_sheet.offset_top = 0.0
	power_sheet.offset_bottom = 0.0

func set_power_filter(index: int) -> void:
	power_filter = index
	choose_tab(power_tabs, index)
	var book: bool = index == POWER_KINDS.size()
	combo_book.visible = book
	shop_scroll.visible = not book
	if book:
		combo_book.scroll_vertical = 0
		combo_book.refresh()
		UiMotion.cascade(combo_book.rows.slice(0, 9), 0.0)
		return
	var entries: Array = shop_entries()
	for i in range(power_cards.size()):
		var kind := String(entries[i].kind)
		power_cards[i].visible = index == 0 or kind == POWER_KINDS[index] or (index == 2 and kind != "ataque")
	shop_scroll.scroll_vertical = 0
	UiMotion.cascade(power_cards.filter(func(c): return c.visible).slice(0, 9), 0.0)

## A tile of the shop: the power's symbol, its name and, until it is yours, the price. The two you carry are lit, with the
## line under them.
func draw_power_tile(canvas: Control, index: int) -> void:
	var entry: Dictionary = shop_entries()[index]
	var color := Color(entry.color)
	var owned: bool = Powers.is_ultimate(String(entry.id)) or (power_shop != null and power_shop.is_owned(entry.id))
	var slot: int = power_shop.kit.find(entry.id) if power_shop != null else -1
	var down: bool = (canvas.get_parent() as Button).button_pressed
	var face := Rect2(Vector2(3, 0), canvas.size - Vector2(6, 0)).grow(-2.0 if down else 0.0)
	UiKit.slab(canvas, face, UiKit.CARD_HI if slot >= 0 else UiKit.CARD, 16.0, SUN if slot >= 0 else Color.TRANSPARENT, 5)
	var s: Vector2 = canvas.size
	MapKey.draw_power(canvas, Vector2(s.x * 0.5, s.y * 0.38), String(entry.id), SUN if slot >= 0 else (WHITE if owned else Color(WHITE, 0.34)), minf(s.x, s.y) * 0.46)
	if slot < 0 and not Combos.in_kit([entry.id, power_shop.kit[0] if power_shop != null else "", power_shop.kit[1] if power_shop != null else "", own_ultimate()]).filter(func(found): return found.of.has(entry.id)).is_empty():
		# It makes a combo with something you carry.
		MapKey.draw_power(canvas, Vector2(s.x - 26.0, 22.0), "combo", SUN, 25.0)
	var name := tr(String(entry.short))
	var font_small := UiKit.label_font()
	var big := 20
	while big > 13 and font_small.get_string_size(name, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > s.x - 40.0:
		big -= 1
	canvas.draw_string(font_small, Vector2(0, s.y * (0.86 if owned else 0.80)), name, HORIZONTAL_ALIGNMENT_CENTER, s.x - 8.0, big, WHITE if owned else Color(WHITE, 0.7))
	if not owned:
		# Por comprar: o preço, em tijolos, aceso quando já chegam.
		var affordable: bool = power_shop != null and power_shop.can_buy(entry.id)
		var price := str(int(entry.price))
		var pw: float = font_small.get_string_size(price, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		var from := (s.x - 8.0 - pw - 26.0) * 0.5
		UiKit.slab(canvas, Rect2(Vector2(from, s.y * 0.925 - 10.0), Vector2(19, 10)), SUN if affordable else Color(MUTED, 0.6), 3.0)
		canvas.draw_string(font_small, Vector2(from + 26.0, s.y * 0.925), price, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, WHITE if affordable else MUTED)

func build_levels_menu() -> void:
	# The arenas: a whole screen of its own (the 3D behind is switched off while it is open),
	# one card per level with its arena, the challenge, the boss and where you stand with it.
	levels_overlay = ColorRect.new()
	levels_overlay.color = UiKit.NIGHT
	levels_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(levels_overlay)
	var page := make_page(levels_overlay, "ARENAS", "Cada arena tem o seu desafio e o seu boss.", close_levels)
	levels_panel = page.panel
	levels_progress = caption("", 18)
	levels_progress.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	page.head.add_child(levels_progress)
	levels_scroll = ScrollContainer.new()
	levels_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	levels_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.body.add_child(levels_scroll)
	levels_grid = GridContainer.new()
	levels_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	levels_grid.add_theme_constant_override("h_separation", 0)
	levels_grid.add_theme_constant_override("v_separation", 10)
	levels_scroll.add_child(levels_grid)
	for index in Campaign.menu_levels():
		var card = Button.new()
		card.focus_mode = Control.FOCUS_NONE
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

## The small picture of an arena, seen from the match camera (art/ui/maps), for the cards of the ARENAS page.
func world_picture(world: String) -> Texture2D:
	if not world_art.has(world):
		var path := ArenaTheme.WORLD_PICTURE % world
		world_art[world] = load(path) if ResourceLoader.exists(path) else null
	return world_art[world]

## The big picture of an arena, 1080x1920: its landmark over the empty court, by day or in season two's dark
## (tools/render_story_arenas.gd and render_dark_worlds.gd).
func arena_scene(arena: String, night: bool = false) -> String:
	var boss: int = Campaign.owner_of(arena)
	var name := "arena_%s%d" % ["s2_" if night else "", boss]
	if boss == 0:
		name = "treino_s2" if night else "treino"
	elif night and boss == Campaign.MAGNUS:
		name = arena + "_s2"          # (in the story of season two MAGNUS fights on another's roof)
	return "res://art/story/scenes/%s.png" % name

## An arena card: its world in high resolution, the boss standing over it, the level's name and where you stand (done, to
## play, locked).
func draw_level_card(canvas: Control, index: int) -> void:
	var level: Dictionary = Campaign.LEVELS[index]
	var open = campaign_state != null and campaign_state.is_unlocked(index)
	var done = campaign_state != null and campaign_state.is_completed(index)
	var beaten = skins_progress != null and skins_progress.is_unlocked(level.boss)
	var down: bool = (canvas.get_parent() as Button).button_pressed
	var face := Rect2(Vector2(3, 0), canvas.size - Vector2(6, 0)).grow(-2.0 if down else 0.0)
	var cut := 18.0
	UiKit.slab(canvas, face, UiKit.CARD, cut, SUN if done else Color.TRANSPARENT, 5)
	var light: float = 1.0 if open else 0.4
	var shown := face.grow_individual(0, 0, 0, -5.0 if done else 0.0)
	UiKit.cover_slab(canvas, world_picture(ArenaTheme.id_for(level.map)), shown, cut, 0.5, Color(light, light, light))
	UiKit.shade_slab(canvas, shown, Color(UiKit.NIGHT, 0.95), cut, 0.35)
	var picture: Texture2D = robot_portrait(level.boss, false)
	if picture != null:
		var side: float = face.size.y * 0.62
		canvas.draw_texture_rect(picture, Rect2(Vector2(face.end.x - side - 8.0, face.position.y + 6.0), Vector2(side, side)), false, Color.WHITE if beaten else Color(0.1, 0.1, 0.13))
	var left: float = face.position.x + 18.0
	var width: float = face.size.x - 40.0
	var number := "%02d" % (Campaign.menu_levels().find(index) + 1)
	canvas.draw_string(font_title, face.position + Vector2(30, 40), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, WHITE if open else MUTED)
	var name := tr(String(level.name)).to_upper()
	canvas.draw_string(font_title, Vector2(left + 5.0, face.end.y - 44.0), name, HORIZONTAL_ALIGNMENT_LEFT, width, fit_font_size(name, width, 23, 14), WHITE if open else MUTED)
	var state: String = tr("✓ CONCLUÍDA") if done else (tr(String(level.tag)) if open else tr("BLOQUEADA"))
	canvas.draw_string(UiKit.label_font(), Vector2(left, face.end.y - 20.0), state, HORIZONTAL_ALIGNMENT_LEFT, width, 17, SUN if done else MUTED)

func choose_level(index: int) -> void:
	if campaign_state == null or not campaign_state.is_unlocked(index):
		return
	close_levels()
	level_selected.emit(index)

func sync_menu_level(index: int) -> void:
	menu_level = Campaign.menu_level(index)
	refresh_menu_level()

func refresh_menu_level() -> void:
	lobby.refresh()
	refresh_home()
	show_level_strip()
	queue_redraw()

## As páginas mudam de ordem quando se abrem. O botão Voltar e os gestos
## de deslocação têm de atingir a mesma página, mesmo sobre o mapa ou a pausa.
func front_page() -> Control:
	var front: Control = null
	for page in [powers_overlay, pause_overlay, video_overlay, bosses_overlay, skins_overlay,
			levels_overlay, pvp_overlay, credits_overlay, ranked_screen, privacy_overlay, duel_room]:
		if is_instance_valid(page) and page.visible and (front == null or page.get_index() > front.get_index()):
			front = page
	return front if front != null else menu

func close_front_page() -> bool:
	var page := front_page()
	if page == credits_overlay:
		credits_overlay.hide()
	elif page == video_overlay:
		close_video()
	elif page == powers_overlay:
		if power_sheet.visible:
			close_power_sheet()
		else:
			close_powers()
	elif page == ranked_screen:
		ranked_screen.close()
	elif page == skins_overlay:
		if not hangar_back():
			close_skins()
	elif page == levels_overlay:
		close_levels()
	elif page == pvp_overlay:
		close_pvp()
	elif page == bosses_overlay:
		leave_map()
	elif page == menu and lobby.sheet.visible:
		lobby.close_sheet()
	else:
		return false
	return true

func menu_overlay_open() -> bool:
	return front_page() != menu or lobby.sheet.visible

func lobby_stage() -> Rect2:
	# Where the lobby shows your pilot: the whole band over the keys on a phone, the room right of them on a wide screen.
	if vertical:
		return arena_rect
	var left = menu.get_rect().end.x + 20
	return Rect2(left, 70, size.x - left - 20, size.y - 150)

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
	# Only the foot of the screen darkens, for the name and the keys: the rest is the pilot's world.
	draw_foot_shade(self, menu.position.y + 40.0)

func open_levels() -> void:
	reset_touch()
	raise_page(levels_overlay)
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
var option_toggles: Array = []
var palette_row: HBoxContainer

func build_video_menu() -> void:
	video_button = make_button("OPÇÕES", false)
	add_child(video_button)
	video_button.pressed.connect(open_video)
	fps_label = caption("", 15)
	fps_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	fps_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fps_label)
	video_overlay = ColorRect.new()
	video_overlay.color = UiKit.NIGHT
	video_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(video_overlay)
	var frame := make_page(video_overlay, "OPÇÕES", "", close_video)
	video_panel = frame.panel
	option_tabs = make_tabs(frame.body, ["CONTROLOS", "JOGO", "IMAGEM E SOM"], show_options_tab)
	options_scroll = ScrollContainer.new()
	options_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	options_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	options_scroll.custom_minimum_size.y = 200
	frame.body.add_child(options_scroll)
	# A margin on the right keeps every control clear of the scroll bar.
	var clear = MarginContainer.new()
	clear.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear.add_theme_constant_override("margin_right", 14)
	clear.add_theme_constant_override("margin_bottom", 24)
	options_scroll.add_child(clear)
	var pages_box = VBoxContainer.new()
	pages_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clear.add_child(pages_box)
	option_pages.clear()
	option_chips.clear()
	for index in range(3):
		var page = VBoxContainer.new()
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", 30)
		pages_box.add_child(page)
		option_pages.append(page)
	# Each page in groups, one per subject, under a quiet caption.
	if VideoSettings.PcLook.build() and OS.has_feature("open_test"):
		# A demonstração do duelo em 1.ª e 3.ª pessoa (scripts/fps), enquanto não tem lugar no mapa.
		var trial: VBoxContainer = option_section(option_pages[0], "NOVO MODO · DEMO")
		var go := make_button("DUELO EM 1.ª PESSOA", true)
		go.pressed.connect(func(): get_tree().change_scene_to_file("res://scenes/fps_duel.tscn"))
		trial.add_child(go)
	var controls: VBoxContainer = option_section(option_pages[0], "DISPARO")
	var aim: VBoxContainer
	build_palette_row(option_section(option_pages[1], "COR DO JOGO"))
	var game: VBoxContainer = option_section(option_pages[1], "IDIOMA E IA")
	var feel: VBoxContainer
	var help: VBoxContainer
	var privacy: VBoxContainer
	var image: VBoxContainer = option_section(option_pages[2], "BATERIA")
	var picture: VBoxContainer
	var sound: VBoxContainer
	# CONTROLOS: how you shoot, where the button sits, how fast you turn.
	fire_control_choice = video_option(controls, "Modo de disparo", ["Automático", "Botão", "No joystick"] if not VideoSettings.PcLook.build() else ["Automático", "Clique"])
	fire_preview = Control.new()
	fire_preview.custom_minimum_size = Vector2(0, 190)
	fire_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fire_preview.draw.connect(draw_fire_preview)
	controls.add_child(fire_preview)
	fire_size_slider = volume_slider(controls, "Tamanho do botão")
	fire_size_slider.min_value = 70
	fire_size_slider.max_value = 150
	fire_x_slider = volume_slider(controls, "Posição horizontal")
	fire_y_slider = volume_slider(controls, "Posição vertical")
	if VideoSettings.PcLook.build():
		# No thumbs here: the button's size and place go, and the keys are told.
		fire_preview.hide()
		for slider in [fire_size_slider, fire_x_slider, fire_y_slider]:
			(slider.get_parent() as Control).hide()
		var keys = label("Mover: rato, A e D ou setas. Disparar: clique ou espaço. Abilidades: 1, 2, 3 ou Q, E, R. Câmara: V muda a vista; a roda do rato aproxima. Pausa: Esc. Ecrã inteiro: F11.", 20, WHITE)
		keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		controls.add_child(keys)
		view_choice = video_option(controls, "Câmara", ["3.ª pessoa", "1.ª pessoa", "Campo todo"])
		view_choice.item_selected.connect(func(index): view_changed.emit(index))
		mouse_choice = video_option(controls, "Jogar com", ["Rato e teclado", "Só rato"])
		mouse_choice.item_selected.connect(func(index): mouse_only_changed.emit(index == 1))
		var alone = label("Só rato: mexe para correr e apontar. Botão esquerdo dispara, o direito é a ultimate, a roda para cima a abilidade 1, para baixo a 2, e o clique na roda a pausa.", 20, WHITE)
		alone.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		controls.add_child(alone)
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
	tutorials.pressed.connect(func():
		close_video()
		tutorials_reset.emit())
	help.add_child(tutorials)
	var credits = make_button("CRÉDITOS E LICENÇAS", false)
	credits.pressed.connect(open_credits)
	help.add_child(credits)
	# PRIVACIDADE: the same two choices as the first-launch screen, changeable any time.
	privacy = option_section(option_pages[1], "PRIVACIDADE")
	analytics_choice = big_toggle(privacy, "Estatísticas de jogo anónimas")
	errors_choice = big_toggle(privacy, "Relatórios de erros")
	analytics_choice.toggled.connect(func(_v): privacy_chosen.emit(analytics_choice.button_pressed, errors_choice.button_pressed, "options"))
	errors_choice.toggled.connect(func(_v): privacy_chosen.emit(analytics_choice.button_pressed, errors_choice.button_pressed, "options"))
	privacy_id_label = label("", 17, MUTED)
	privacy_id_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	privacy.add_child(privacy_id_label)
	if AnalyticsConfig.PRIVACY_URL != "":
		var policy = make_button("POLÍTICA DE PRIVACIDADE", false)
		policy.pressed.connect(func(): OS.shell_open(AnalyticsConfig.PRIVACY_URL))
		privacy.add_child(policy)
	var camera_help = label("Câmara: arrasta no mapa para rodar e aproximar; a tua vista fica guardada. Toca duas vezes no mapa para voltar à vista normal.", 17, MUTED)
	camera_help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	help.add_child(camera_help)
	if OS.has_feature("open_test") or OS.has_feature("editor"):
		# The LAB build carries the game-feel tuning panel.
		var tuning = make_button("AFINAR SENSAÇÃO (LAB)", false)
		tuning.pressed.connect(func(): feel_tuning_requested.emit())
		help.add_child(tuning)
	# IMAGEM E SOM. The battery saver first: one switch that overrides the two below.
	battery_choice = big_toggle(image, "Poupança de bateria")
	battery_choice.toggled.connect(func(on): battery_saver_changed.emit(on))
	var saver_note = label("30 FPS e qualidade Leve: o telemóvel aquece menos e a bateria dura mais.", 17, MUTED)
	saver_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	image.add_child(saver_note)
	picture = option_section(option_pages[2], "IMAGEM")
	quality_choice = video_option(picture, "Qualidade", ["Leve", "Médio", "Máximo" if VideoSettings.PcLook.build() else "Alto"])
	fps_choice = video_option(picture, "Limite de FPS", VideoSettings.fps_options().map(func(n): return str(n)))
	marks_choice = big_toggle(picture, "Marcas no chão")
	marks_choice.toggled.connect(func(on): floor_marks_changed.emit(on))
	var marks_note = label("As ondas, o gelo e os raios de luz que os poderes deixam no chão. Sem elas, o jogo fica mais leve.", 17, MUTED)
	marks_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	picture.add_child(marks_note)
	sync_choice = big_toggle(picture, "VSync")
	shadow_choice = big_toggle(picture, "Sombras reais (mais pesado)")
	# Real shadows are gone from the phones: there the toggle stays built but hidden.
	shadow_choice.visible = VideoSettings.PcLook.build()
	screen_choice = big_toggle(picture, "Ecrã inteiro")
	screen_choice.visible = VideoSettings.PcLook.build()
	screen_choice.toggled.connect(func(on): fullscreen_changed.emit(on))
	counter_choice = big_toggle(picture, "Mostrar FPS")
	# The comic look (ArtStyle "bd"), on trial: chosen as the world is built, so the game
	# starts again to apply it.
	comic_choice = big_toggle(picture, "Estilo BD (teste)")
	comic_choice.toggled.connect(func(on): comic_style_changed.emit(on))
	var comic_note = label("Traço de tinta e cor chapada, como numa banda desenhada. O jogo recomeça para aplicar.", 17, MUTED)
	comic_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	picture.add_child(comic_note)
	sound = option_section(option_pages[2], "SOM")
	sfx_slider = volume_slider(sound, "Efeitos sonoros")
	place_slider = volume_slider(sound, "Som das arenas")
	place_slider.value_changed.connect(func(value): place_volume_changed.emit(value / 100.0))
	music_choice = big_toggle(sound, "Música")
	music_volume = volume_slider(sound, "Volume da música")
	video_note = label("", 17, MUTED)
	video_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	option_pages[2].add_child(video_note)
	camera_choice.item_selected.connect(func(_v): emit_feedback())
	haptic_choice.toggled.connect(func(_v): emit_feedback())
	automatic_choice.toggled.connect(func(_v): emit_feedback())
	sfx_slider.value_changed.connect(func(_v): emit_feedback())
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
	choose_tab(option_tabs, index)
	for i in range(option_pages.size()):
		option_pages[i].visible = i == index
	if index < option_pages.size() and option_pages[index].is_inside_tree():
		UiMotion.cascade(option_pages[index].get_children(), 0.0, 0.05)
	if is_instance_valid(options_scroll):
		options_scroll.scroll_vertical = 0
	refresh_option_chips()

## The colour of the game: one plate for each palette (UiKit.PALETTES). Picking one repaints everything at once.
func build_palette_row(parent: VBoxContainer) -> void:
	palette_row = HBoxContainer.new()
	palette_row.add_theme_constant_override("separation", 0)
	parent.add_child(palette_row)
	for one in [UiKit.robot_entry()] + UiKit.PALETTES:
		var entry: Dictionary = one
		var key = Button.new()
		key.name = "Cor_" + String(entry.id)
		key.focus_mode = Control.FOCUS_NONE
		key.custom_minimum_size = Vector2(60, 104)
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key.tooltip_text = String(entry.name)
		for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
			key.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		key.draw.connect(func():
			var on: bool = UiKit.palette == String(entry.id)
			var tone: Dictionary = UiKit.robot_entry() if entry.id == UiKit.ROBOT else entry
			var face := Rect2(Vector2(3, 0), Vector2(key.size.x - 6.0, 62.0)).grow(-2.0 if key.button_pressed else 0.0)
			UiKit.slab(key, face, Color(String(tone.sun)), 10.0)
			UiKit.slab(key, Rect2(face.position + Vector2(8.0, face.size.y * 0.62), Vector2(face.size.x - 13.0, face.size.y * 0.38 - 5.0)), Color(String(tone.card)), 3.0)
			if on:
				UiKit.fill(key, Rect2(face.position.x, face.end.y + 6.0, face.size.x - 10.0, 5.0), WHITE)
			key.draw_string(UiKit.label_font(), Vector2(0, 94), tr(String(entry.name)), HORIZONTAL_ALIGNMENT_CENTER, key.size.x - 6.0, 17, WHITE if on else MUTED))
		key.pressed.connect(func(): choose_palette(String(entry.id)))
		palette_row.add_child(key)

func choose_palette(id: String) -> void:
	if UiKit.palette != id:
		repaint_game(id)

func repaint_game(id: String) -> void:
	UiKit.use_palette(id, get_tree().root if is_inside_tree() else self)
	# What is made of pixels, and not of boxes, is made again.
	switch_icons.clear()
	for toggle in option_toggles:
		dress_toggle(toggle)
	layout()
	queue_redraw()

## A group of the options, one per subject: a quiet caption, then the settings in it.
func option_section(page: VBoxContainer, title: String) -> VBoxContainer:
	var column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	page.add_child(column)
	column.add_child(caption(title, 17))
	return column

func option_title(parent: VBoxContainer, title: String) -> HBoxContainer:
	var row = HBoxContainer.new()
	parent.add_child(row)
	var words = caption(title, 22, WHITE)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	return row

func video_option(parent: VBoxContainer, title: String, options: Array) -> OptionButton:
	# The OptionButton stays as the value the rest of the HUD reads and sets; what you touch
	# is a row of big buttons, one per choice.
	var block = VBoxContainer.new()
	block.add_theme_constant_override("separation", 6)
	parent.add_child(block)
	option_title(block, title)
	var option = OptionButton.new()
	for text in options:
		option.add_item(text)
	option.hide()
	block.add_child(option)
	var chips = HBoxContainer.new()
	chips.add_theme_constant_override("separation", 0)
	block.add_child(chips)
	for index in range(options.size()):
		var chip = make_button(options[index], false)
		chip.custom_minimum_size = Vector2(60, 60)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.clip_text = true
		chip.add_theme_font_size_override("font_size", 18 if options.size() < 5 else 16)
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
			UiKit.paint_key(chips.get_child(index), "toggle" if index == option.selected else "secondary")

func big_toggle(parent: VBoxContainer, title: String) -> CheckButton:
	# The whole row is the switch: a thumb tall, with the switch itself on the right.
	var toggle = CheckButton.new()
	toggle.text = title
	toggle.custom_minimum_size.y = 62
	toggle.add_theme_font_override("font", UiKit.label_font())
	toggle.add_theme_font_size_override("font_size", 22)
	for state in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color"]:
		toggle.add_theme_color_override(state, WHITE)
	for state in ["normal", "hover", "pressed", "hover_pressed", "focus"]:
		toggle.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	dress_toggle(toggle)
	option_toggles.append(toggle)
	parent.add_child(toggle)
	return toggle

func dress_toggle(toggle: CheckButton) -> void:
	for state in ["checked", "checked_disabled"]:
		toggle.add_theme_icon_override(state, switch_icon(true))
	for state in ["unchecked", "unchecked_disabled"]:
		toggle.add_theme_icon_override(state, switch_icon(false))

var switch_icons: Dictionary = {}

func switch_icon(on: bool) -> Texture2D:
	# A leaning track with a leaning knob: the action's colour and the knob on the right when it is on.
	if switch_icons.has(on):
		return switch_icons[on]
	var image := UiKit.slab_image(Vector2i(84, 40), 10.0, SUN if on else UiKit.CARD_HI)
	var knob := UiKit.slab_image(Vector2i(42, 28), 7.0, UiKit.ON_SUN if on else MUTED)
	image.blend_rect(knob, Rect2i(0, 0, 42, 28), Vector2i(35 if on else 7, 6))
	switch_icons[on] = ImageTexture.create_from_image(image)
	return switch_icons[on]

var grabber_icon: Texture2D

func volume_slider(parent: VBoxContainer, title: String) -> HSlider:
	var block = VBoxContainer.new()
	block.add_theme_constant_override("separation", 0)
	parent.add_child(block)
	var row = option_title(block, title)
	# The value, so a slider is never a guess.
	var readout = caption("", 20)
	readout.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	row.add_child(readout)
	var slider = HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 5
	slider.custom_minimum_size = Vector2(0, 56)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for part in [["slider", UiKit.CARD_HI], ["grabber_area", SUN], ["grabber_area_highlight", SUN]]:
		var bar = StyleBoxFlat.new()
		bar.bg_color = part[1]
		bar.content_margin_top = 3
		bar.content_margin_bottom = 3
		slider.add_theme_stylebox_override(part[0], bar)
	if grabber_icon == null:
		grabber_icon = ImageTexture.create_from_image(UiKit.slab_image(Vector2i(30, 40), 7.0, WHITE))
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
	# The phone in small, with the stick and the key where they will be, and the key at its real size beside it.
	var c = fire_preview
	c.draw_style_box(style(UiKit.PANEL, Color.TRANSPARENT, 24), Rect2(Vector2.ZERO, c.size))
	var scale_value = minf(125.0 / size.x, 164.0 / size.y)
	var screen = Rect2(Vector2(24, (c.size.y - size.y * scale_value) * 0.5), size * scale_value)
	c.draw_rect(screen, UiKit.CARD_HI)
	var pitch = screen.grow(-7)
	pitch.size.y *= 0.68
	c.draw_rect(pitch, UiKit.FIELD)
	c.draw_line(Vector2(pitch.position.x, pitch.get_center().y), Vector2(pitch.end.x, pitch.get_center().y), Color(WHITE, 0.2), 1)
	c.draw_circle(screen.position + move_home * scale_value, STICK_RADIUS * scale_value, Color(WHITE, 0.4))
	if not auto_fire and fire_control == 0:
		c.draw_circle(screen.position + fire_center * scale_value, 46 * fire_size * scale_value, SUN)
	var center = Vector2(c.size.x * 0.62, c.size.y * 0.44)
	var button: bool = not auto_fire and fire_control == 0
	var radius = 46 * fire_size if button else 46.0
	c.draw_circle(center, radius, SUN if button else UiKit.CARD_HI, true, -1.0, true)
	var words = tr("AUTO") if auto_fire else (tr("TIRO") if button else tr("JOY + TIRO"))
	c.draw_string(UiKit.key_font(), center + Vector2(-90, 7), words, HORIZONTAL_ALIGNMENT_CENTER, 180, 18, UiKit.ON_SUN if button else WHITE)
	var note = tr("%d%% · tamanho do botão") % roundi(fire_size * 100) if button else (tr("Dispara sozinho") if auto_fire else tr("Mantém o dedo no joystick"))
	c.draw_string(UiKit.label_font(), Vector2(center.x - 170, minf(center.y + radius + 28, c.size.y - 10)), note, HORIZONTAL_ALIGNMENT_CENTER, 340, 17, MUTED)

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
	set_slider(place_slider, settings.place_volume * 100.0)
	auto_fire = settings.auto_fire
	fire_control = settings.fire_control
	fire_size = settings.fire_size
	fire_x = settings.fire_x
	fire_y = settings.fire_y
	fire_control_choice.select(0 if auto_fire else (1 if VideoSettings.PcLook.build() else fire_control + 1))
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
	if is_instance_valid(view_choice):
		view_choice.select(settings.pc_view)
		mouse_choice.select(1 if settings.pc_mouse else 0)
		mouse_only = settings.pc_mouse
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
	fps_choice.select(VideoSettings.fps_options().find(settings.fps))
	screen_choice.set_pressed_no_signal(settings.fullscreen)
	quality_choice.select(settings.quality)
	sync_choice.set_pressed_no_signal(settings.vsync)
	counter_choice.set_pressed_no_signal(settings.show_fps)
	shadow_choice.set_pressed_no_signal(settings.shadows)
	battery_choice.set_pressed_no_signal(settings.battery_saver)
	comic_choice.set_pressed_no_signal(settings.comic)
	marks_choice.set_pressed_no_signal(settings.floor_marks)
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
	privacy_overlay.color = UiKit.NIGHT
	privacy_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(privacy_overlay)
	privacy_panel = PanelContainer.new()
	privacy_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	privacy_overlay.add_child(privacy_panel)
	pages.append(privacy_panel)
	var list = VBoxContainer.new()
	list.alignment = BoxContainer.ALIGNMENT_END
	list.add_theme_constant_override("separation", 18)
	privacy_panel.add_child(list)
	list.add_child(label("ANTES DE JOGAR", 34, WHITE, true))
	var about = label("Podemos contar, de forma anónima, como o jogo é jogado (modos, progresso, desempenho do telemóvel)? Ajuda-nos a melhorar o Charge Arena. Não há contas nem publicidade, e o jogo é igual com ou sem isto.", 20, WHITE)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.x = 300
	list.add_child(about)
	var errors_note = label("Os relatórios de erros técnicos estão ligados para podermos corrigir falhas. Podes mudar as duas coisas a qualquer momento em Opções › Jogo › Privacidade.", 17, MUTED)
	errors_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	errors_note.custom_minimum_size.x = 300
	list.add_child(errors_note)
	if AnalyticsConfig.PRIVACY_URL != "":
		var policy = make_button("LER A POLÍTICA DE PRIVACIDADE", false)
		list.add_child(policy)
		policy.pressed.connect(func(): OS.shell_open(AnalyticsConfig.PRIVACY_URL))
	# The refusal is as big and as easy as the yes.
	var answers = HBoxContainer.new()
	answers.add_theme_constant_override("separation", 0)
	list.add_child(answers)
	var no = dock_key(answers, "NÃO, OBRIGADO")
	no.pressed.connect(func(): answer_privacy(false))
	var yes = dock_key(answers, "SIM, PODEM CONTAR")
	yes.pressed.connect(func(): answer_privacy(true))
	for key in [no, yes]:
		key.add_theme_font_size_override("font_size", 22)
	privacy_overlay.hide()

func layout_pages() -> void:
	var rect := page_rect()
	for panel in pages:
		if is_instance_valid(panel):
			panel.position = rect.position
			panel.size = rect.size

func show_privacy_prompt() -> void:
	reset_touch()
	move_child(privacy_overlay, -1)
	raise_page(privacy_overlay)
	privacy_overlay.show()
	UiMotion.enter(privacy_panel)
	layout()

func privacy_prompt_open() -> bool:
	return is_instance_valid(privacy_overlay) and privacy_overlay.visible

func answer_privacy(analytics: bool) -> void:
	privacy_overlay.hide()
	privacy_chosen.emit(analytics, true, "first_launch")

func emit_video() -> void:
	video_changed.emit(VideoSettings.fps_options()[fps_choice.selected], quality_choice.selected, sync_choice.button_pressed, counter_choice.button_pressed, shadow_choice.button_pressed)

func open_video() -> void:
	reset_touch()
	show_options_tab(0)
	raise_page(video_overlay)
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
	layout_pages()
	layout_hangar()
	layout_hangar_grid()
	layout_bosses()
	layout_power_sheet()
	layout_corner()
	# No stick any more: the pilot walks to whatever you point at. Under the right hand
	# sit the two arrows that step from target to target; the power keys stay on the left.
	move_home = Vector2(size.x * (0.70 if vertical else 0.88), size.y - safe_bottom - (118 if vertical else 139))
	if not auto_fire and fire_control == 0:
		move_home.x = size.x * (0.68 if vertical else 0.72)
	var fire_margin = 46.0 * fire_size + 10.0
	fire_center = Vector2(lerpf(fire_margin, size.x - fire_margin, fire_x), lerpf(safe_top + 160 + fire_margin, size.y - safe_bottom - fire_margin, fire_y))
	move_center = move_home
	camera_home = Vector2(size.x - 18 - CAMERA_RADIUS, safe_top + 200)
	var menu_height = menu.get_combined_minimum_size().y
	# The grids: two arenas and three powers to a row on a phone, four and six on a wide screen.
	var inner: float = page_rect().size.x
	levels_grid.columns = 2 if inner < 900 else 4
	var card_w = floorf(inner / levels_grid.columns)
	for card in level_cards:
		card.custom_minimum_size = Vector2(card_w, floorf(card_w * 0.92))
	var shop_grid: GridContainer = shop_scroll.get_child(0)
	shop_grid.columns = 3 if inner < 900 else 6
	var tile_w: float = floorf(inner / shop_grid.columns)
	for card in power_cards:
		card.custom_minimum_size = Vector2(tile_w, floorf(tile_w * 0.98))
	if vertical:
		layout_vertical(menu_height)
	else:
		menu.size = Vector2(520, menu_height)
		menu.position = Vector2(UiKit.SIDE + 16.0, size.y - menu.size.y - 28.0)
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
		if desk():
			layout_desk()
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
	if desk():
		# In the right corner, from the edge inwards, each with the number of its key.
		var from: float = size.x - 26.0
		for index in range(power_centers.size() - 1, -1, -1):
			var button: float = power_button_radius(index)
			power_centers[index] = Vector2(from - button, size.y - 32.0 - power_button_radius(power_centers.size() - 1))
			from -= button * 2.0 + 20.0
	place_result_buttons()
	if lobby != null:
		lobby.arrange()
	queue_redraw()
	layout_changed.emit()

## The PC build on its wide screen: no thumbs to make room for.
func desk() -> bool:
	return not vertical and VideoSettings.PcLook.build()

## What there is to know sits in one band along the top, you on the left and the rival on the right, each with its wall under the
## name; the arena has all the rest.
func layout_desk() -> void:
	var tall := 74.0
	score_rect = Rect2(size.x * 0.5 - 92.0, 14.0, 184.0, tall)
	var wide := minf(size.x * 0.5 - 100.0 - 106.0, 640.0)
	card_rects = [Rect2(score_rect.position.x - 8.0 - wide, 14.0, wide, tall), Rect2(score_rect.end.x + 8.0, 14.0, wide, tall)]
	arena_rect = Rect2(24.0, 100.0, size.x - 48.0, size.y - 112.0)

## One pilot's half of the band.
func player_card_desk(rect: Rect2, t: int, pilot: String, color: Color, stunned: bool, health: int, capacity: int, open_goal: bool) -> void:
	var is_left: bool = rect.get_center().x < size.x * 0.5
	panel(rect, UiKit.GLASS)
	UiKit.fill(self, Rect2(rect.position.x if is_left else rect.end.x - 5.0, rect.position.y + (12.0 if is_left else 0.0), 5.0, rect.size.y - 12.0), color)
	portrait(Vector2(rect.position.x + 50.0 if is_left else rect.end.x - 50.0, rect.position.y + 39.0), pilot_hue(t, color), stunned, team_skins[t], null, team_tints[t], 0.74)
	var from: float = rect.position.x + (98.0 if is_left else 14.0)
	var to: float = rect.end.x - (14.0 if is_left else 98.0)
	var words: String = tr("⚡ ATORDOADO %.1fs") % match_data.players[t].stun if stunned else tr(pilot)
	var wide: float = UiKit.label_font().get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	small_words(words, Vector2(from if is_left else to - wide, rect.position.y + 29.0), 21, UiKit.SUN_INK if stunned else WHITE)
	player_life_bar_compact(Vector2(to - 107.0 if is_left else from, rect.position.y + 16.0), match_data.players[t].hp, color)
	if t != team and match_data.has("powers") and t < match_data.powers.size():
		power_pips(Vector2(from + 122.0, rect.position.y + 27.0), t)
	wall_life_bar(Rect2(from, rect.position.y + 40.0, to - from, 24.0), t, health, capacity, color, open_goal)

## The match's own key, up in the corner: the pause (which has the options in it) against the AI; MENU and OPÇÕES in a
## match with another person, that no one can stop.
func layout_corner() -> void:
	var alone: bool = mode == "pve"
	var tall := 50.0
	back.text = "" if alone else "MENU"
	for key in [back, video_button]:
		key.custom_minimum_size.y = tall
		key.add_theme_font_size_override("font_size", 17)
	var y: float = safe_top + (152.0 if vertical else 24.0)
	var w: float = 84.0 if alone else 104.0
	back.size = Vector2(w, tall)
	back.position = Vector2(size.x - w - 10.0, y)
	video_button.size = Vector2(112, tall)
	video_button.position = Vector2(back.position.x - 112.0, y)
	video_button.visible = mode != "menu" and not alone

func layout_vertical(menu_height: float) -> void:
	var mid = size.x * 0.5
	var bottom = size.y - safe_bottom
	var page := page_rect()
	fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	fps_label.size = Vector2(128, 20)
	# The counter takes the left corner: the top one on the menu, the bottom one in a match.
	fps_label.position = Vector2(UiKit.SIDE + 4.0, safe_top + 14.0) if mode == "menu" else Vector2(26, bottom - 24)
	# The home's keys stand on the same line as the bar of every other screen.
	menu.size = Vector2(page.size.x, menu_height)
	menu.position = Vector2(page.position.x, maxf(safe_top + 150, page.end.y - menu.size.y))
	if mode == "menu":
		# The pilot has the whole width, down to its name over the keys.
		var top = safe_top + 44
		arena_rect = Rect2(10, top, size.x - 20, maxf(menu.position.y + 6 - top, 120))
	else:
		# One band along the top: your card, the score, the rival's; the walls run under them.
		var bar_y = safe_top + 12.0
		var card_h = 92.0
		var score_w = clampf(size.x * 0.22, 124.0, 156.0)
		score_rect = Rect2(mid - score_w * 0.5, bar_y, score_w, card_h)
		var card_w = maxf((size.x - score_w - 28.0) * 0.5, 110.0)
		var left_card = Rect2(10, bar_y, card_w, card_h)
		var right_card = Rect2(size.x - 10 - card_w, bar_y, card_w, card_h)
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
		host_ai_button.custom_minimum_size = Vector2(320, 72)
		host_ai_button.size = Vector2(320, 72)
		host_ai_button.position = message_center + Vector2(-160, 74)

func safe_insets() -> Vector2:
	# Camera cutouts on phones, converted to HUD units: x = top, y = bottom.
	if not OS.has_feature("mobile"):
		return Vector2.ZERO
	var screen = DisplayServer.window_get_size()
	var safe = DisplayServer.get_display_safe_area()
	if screen.y <= 0 or safe.size.y <= 0:
		return Vector2.ZERO
	return Vector2(maxf(0, safe.position.y), maxf(0, screen.y - safe.end.y)) * (size.y / screen.y)

func place_result_buttons() -> void:
	# The end-of-match keys at the bottom, where the thumb is: the full width of the bar, one above the
	# other in their order (next, replay, levels), over a shade so they read on the arena.
	var shown: Array = [next_button, replay, levels_button, home_button].filter(func(b): return b.visible)
	var dock := dock_rect()
	var width: float = dock.size.x if vertical else minf(dock.size.x, 560.0)
	var gap := 10.0
	var top: float = dock.end.y - shown.size() * UiKit.DOCK - maxf(shown.size() - 1, 0) * gap
	for i in range(shown.size()):
		var b: Button = shown[i]
		b.size = Vector2(width, UiKit.DOCK)
		b.position = Vector2((size.x - width) * 0.5, top + i * (UiKit.DOCK + gap))
	result_bar_top = top if not shown.is_empty() else -1.0
	queue_redraw()

var result_bar_top := -1.0

## The shade under the result keys, from clear to night.
func draw_result_shade() -> void:
	if result_bar_top < 0.0 or not (next_button.visible or replay.visible or levels_button.visible):
		return
	var counted: bool = home_button.visible and duel_score.size() == 2
	draw_foot_shade(self, result_bar_top - (190.0 if counted else 20.0))
	if counted:
		# Quantos duelos ganhou cada um, desde que se encontraram.
		var y: float = result_bar_top - 34.0
		for side in 2:
			var ink: Color = [Color("22c8ff"), Color("ff5a6c")][side]
			var x: float = size.x * 0.5 + (-1.0 if side == 0 else 1.0) * 118.0
			var number := str(int(duel_score[side]))
			var wide: float = UiKit.title_font().get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 96).x
			draw_string_outline(UiKit.title_font(), Vector2(x - wide * 0.5, y), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 96, 10, Color(UiKit.NIGHT, 0.8))
			draw_string(UiKit.title_font(), Vector2(x - wide * 0.5, y), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 96, ink)
			var who := tr("TU") if side == 0 else tr("RIVAL")
			var span: float = UiKit.label_font().get_string_size(who, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			draw_string(UiKit.label_font(), Vector2(x - span * 0.5, y - 92.0), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(UiKit.WHITE, 0.85))
		var line: String = tr("VITÓRIAS")
		var room: float = UiKit.label_font().get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x
		draw_string(UiKit.label_font(), Vector2(size.x * 0.5 - room * 0.5, y - 30.0), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(UiKit.WHITE, 0.7))

func show_menu(message: String = "") -> void:
	if platinum_pending:
		show_relics.call_deferred()
	show_pause(false)
	menu.show()
	lobby.show()
	back.hide()
	video_overlay.hide()
	skins_overlay.hide()
	pvp_overlay.hide()
	if in_room():
		duel_room.close()
	replay.hide()
	next_button.hide()
	levels_button.hide()
	home_button.hide()
	host_ai_button.hide()
	mode = "menu"
	reset_touch()
	if message != "":
		menu_status.text = message
		menu_status.show()
	refresh_home()
	layout()
	UiMotion.enter(menu)

func show_game(new_mode: String, local_team: int) -> void:
	wall_health = [-1, -1]
	wall_display = [-1.0, -1.0]
	wall_trail = [-1.0, -1.0]
	wall_delta_time = [0.0, 0.0]
	show_pause(false)
	skins_overlay.hide()
	pvp_overlay.hide()
	levels_overlay.hide()
	mode = new_mode
	spectating = false
	team = local_team
	menu.hide()
	lobby.hide()
	if ranked_screen != null:
		ranked_screen.close(true)
	lobby.close_sheet()
	back.show()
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

## Charged, and neither cooling nor frozen.
func power_ready(index: int) -> bool:
	if not match_data.has("powers") or team >= match_data.powers.size():
		return false
	var state: Dictionary = match_data.powers[team]
	var cost: int = int(Powers.entry(match_loadout(team, index)).get("charge", 0))
	return cost > 0 and int(state.charge[index]) >= cost and (not state.has("cool") or float(state.cool[index]) <= 0.0) and float(state.get("freeze_time", 0.0)) <= 0.0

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
	for index in range(combo_keys.size()):
		var before: Dictionary = combo_keys[index]
		var frame: Dictionary = rules.combo_beat(team, index) if not spectating and rules.can_activate_power(team, index) else {}
		combo_keys[index] = frame
		# A soft tick as the frame touches the key: the beat can be heard as well as seen.
		if not frame.is_empty() and not before.is_empty() and floorf(frame.since / frame.beat) > floorf(before.since / before.beat) and frame.since >= before.since:
			combo_tick.emit()
	network_status = status
	if is_instance_valid(host_ai_button):
		host_ai_button.visible = (mode == "host" and network_status == "À espera do rival…") or offer_ai
	# Both sides of a duel get the buttons: either may ask for another (and online there is no host to restart it).
	var finished = mode != "menu" and rules.phase == "finished"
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
	home_button.visible = finished and not duel_score.is_empty()
	if home_button.visible:
		replay.text = tr("DESFORRA")
		levels_button.visible = can_choose_again
		levels_button.text = tr("ESCOLHER ROBÔS")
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
	# Tall side cards in landscape; wide strips beside the score in portrait: the pilot's face, the name and the five lives.
	# The edge is in the team's colour, so which card is whose reads before any word.
	var color = CYAN if t == 0 else CORAL
	var at = rect.position
	var is_left = rect.get_center().x < size.x * 0.5
	if not desk():
		panel(rect, UiKit.GLASS)
		UiKit.fill(self, Rect2(at.x if is_left else rect.end.x - 5.0, at.y + (12.0 if is_left else 0.0), 5.0, rect.size.y - 12.0), color)
	var pilot = "NOVA" if t == 0 else "EMBER"
	if side == 1 and not level_info.is_empty():
		pilot = level_info.boss_name
	elif int(team_skins[t]) < Skins.CATALOG.size():
		pilot = String(Skins.CATALOG[int(team_skins[t])].name)
	var count = 0
	var health = 0
	var per_team: int = match_data.bricks.size() / 2
	for i in range(per_team):
		var data: Dictionary = match_data.bricks[t * per_team + i]
		if data.alive:
			count += 1
		health += data.hp
	var capacity = per_team * int(match_data.get("brick_lives", 3))
	var stunned: bool = match_data.players[t].stun > 0
	if desk():
		player_card_desk(rect, t, pilot, color, stunned, health, capacity, count == 0)
		return
	if vertical:
		# (The rival's card is yours seen in a mirror.)
		var avatar := Vector2(at.x + 54.0 if is_left else rect.end.x - 54.0, at.y + 50.0)
		portrait(avatar, pilot_hue(t, color), stunned, team_skins[t], null, team_tints[t], 0.84)
		var words: String = tr(pilot)
		var room: float = rect.size.x - 116.0
		var big := 18
		var small := UiKit.label_font()
		while big > 12 and small.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > room:
			big -= 1
		var x: float = at.x + 104.0
		if not is_left:
			x = at.x + 14.0
		small_words(words, Vector2(x, at.y + 30), big, WHITE)
		player_life_bar_compact(Vector2(x, at.y + 40), match_data.players[t].hp, color)
		# A stun, or which of the rival's powers are charged, takes the line under the lives.
		if stunned:
			small_words(tr("⚡ ATORDOADO %.1fs") % match_data.players[t].stun, Vector2(x, at.y + 74), 15, UiKit.SUN_INK)
		elif side == 1 and match_data.has("powers") and t < match_data.powers.size():
			power_pips(Vector2(x, at.y + 74), t)
	else:
		var center = at.x + 100
		portrait(Vector2(center, at.y + 80), pilot_hue(t, color), stunned, team_skins[t], null, team_tints[t])
		centered(pilot, Vector2(center, at.y + 156), 22, WHITE, true)
		player_life_bar(Vector2(center - 47, at.y + 172), match_data.players[t].hp, color)
		if side == 1:
			power_pips(Vector2(size.x - 221, 437), t)
	# The wall runs under the card, from its outer edge to the score.
	var gap := 10.0
	var bar_left = rect.position.x if is_left else (rect.position.x if vertical else score_rect.get_center().x + 22.0)
	var bar_right = (rect.end.x if vertical else score_rect.get_center().x - 22.0) if is_left else rect.end.x
	var bar_y = rect.end.y + gap if vertical else score_rect.end.y + 12.0
	wall_life_bar(Rect2(bar_left, bar_y, bar_right - bar_left, 24), t, health, capacity, color, count == 0)

## Words of the match in the condensed face, queued with the rest.
func small_words(text: String, pos: Vector2, font_size: int, color: Color, outline: int = 0) -> void:
	var f := UiKit.label_font()
	if batching:
		var key = [f, font_size]
		if not text_queue.has(key):
			text_queue[key] = []
		text_queue[key].append([text, pos, font_size, color, outline, UiKit.NIGHT])
		return
	draw_string(f, pos, tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, color)

func small_centered(text: String, pos: Vector2, font_size: int, color: Color, outline: int = 0) -> void:
	var width: float = UiKit.label_font().get_string_size(tr(text), HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	small_words(text, pos - Vector2(width * 0.5, 0), font_size, color, outline)

func wall_life_bar(rect: Rect2, t: int, hp: int, capacity: int, color: Color, open_goal: bool = false) -> void:
	var mirrored = rect.get_center().x > size.x * 0.5
	var total = float(maxi(capacity, 1))
	var ratio = clampf(maxf(0, wall_display[t]) / total, 0, 1)
	var trail = clampf(maxf(0, wall_trail[t]) / total, 0, 1)
	var healing = wall_delta[t] > 0 and wall_delta_time[t] > 0
	var pulse = clampf(wall_delta_time[t] / 1.35, 0, 1)
	UiKit.box(self, rect, UiKit.GLASS, Color.TRANSPARENT, true)
	var inner = rect.grow(-3)
	if trail > ratio:
		UiKit.box(self, Rect2(Vector2(inner.end.x - inner.size.x * trail if mirrored else inner.position.x, inner.position.y), Vector2(inner.size.x * trail, inner.size.y)), Color(WHITE, 0.55), Color.TRANSPARENT, true)
	if ratio > 0:
		var fill = UiKit.DANGER if hp < capacity * 0.25 else color
		if healing: fill = fill.lerp(Color.WHITE, pulse * 0.6)
		var filled = Rect2(Vector2(inner.end.x - inner.size.x * ratio if mirrored else inner.position.x, inner.position.y), Vector2(inner.size.x * ratio, inner.size.y))
		UiKit.box(self, filled, fill, Color.TRANSPARENT, true)
	if wall_display[t] > capacity:
		var bonus = inner.size.x * (wall_display[t] - capacity) / wall_display[t]
		UiKit.fill(self, Rect2(Vector2(inner.position.x if mirrored else inner.end.x - bonus, inner.position.y + 2), Vector2(bonus, inner.size.y - 4)), UiKit.GOLD)
	small_centered(tr("BALIZA ABERTA") if open_goal else "%d/%d" % [hp, capacity], Vector2(rect.get_center().x, rect.position.y + 18), 16, WHITE, 5)
	if wall_delta_time[t] > 0:
		var amount = int(wall_delta[t])
		var lift = (1.35 - wall_delta_time[t]) * 5
		var tint = UiKit.MINT if amount > 0 else UiKit.DANGER
		tint.a = minf(1, wall_delta_time[t] * 3)
		# Under the bar, at its outer end: above it the badge ran into the scoreboard.
		small_centered(("+" if amount > 0 else "") + str(amount), Vector2(rect.end.x - 24 if mirrored else rect.position.x + 24, rect.end.y + 24 + lift), 24, tint, 6)

func player_life_bar_compact(at: Vector2, hp: int, color: Color) -> void:
	for i in range(5):
		UiKit.box(self, Rect2(at + Vector2(i * 22, 0), Vector2(19, 12)), color if i < hp else Color(WHITE, 0.14), Color.TRANSPARENT, true)

func power_pips(at: Vector2, t: int) -> void:
	# Which of the rival's powers are charged, in the same colours as your own buttons.
	if not match_data.has("powers") or t >= match_data.powers.size():
		return
	var state: Dictionary = match_data.powers[t]
	for index in range(Rules.POWER_SLOTS):
		var id = match_loadout(t, index)
		var cost: int = int(Powers.entry(id).get("charge", 0))
		var ready: bool = cost > 0 and state.charge[index] >= cost
		UiKit.disc(self, at + Vector2(8 + index * 22, -5), 7, Rules.power_color(id) if ready else Color(WHITE, 0.14))

func player_life_bar(at: Vector2, hp: int, color: Color) -> void:
	# Five separate cells stay legible on small displays and make every hit clear.
	for i in range(5):
		UiKit.box(self, Rect2(at + Vector2(i * 20, 0), Vector2(16, 10)), color if i < hp else Color(WHITE, 0.14), Color.TRANSPARENT, true)

func _draw() -> void:
	if font == null:
		return
	batching = true
	draw_hud()
	flush_batches()
	if is_instance_valid(icon_layer):
		icon_layer.queue_redraw()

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
	if mode == "menu":
		draw_lobby_backdrop()
		return
	if match_data.is_empty():
		return
	draw_result_shade()
	var s = score_rect.position
	var mid: float = score_rect.get_center().x
	panel(score_rect, UiKit.GLASS)
	if vertical:
		centered(str(match_data.scores[0]) + "  :  " + str(match_data.scores[1]), Vector2(mid, s.y + 50), 38, WHITE, true)
		# The match clock, counting up while the ball is in play.
		small_centered(clock_text(), Vector2(mid, s.y + 78), 18, MUTED)
	elif desk():
		centered(str(match_data.scores[0 if team == 0 else 1]) + "  :  " + str(match_data.scores[1 if team == 0 else 0]), Vector2(mid, s.y + 42), 38, WHITE, true)
		small_centered(clock_text(), Vector2(mid, s.y + 65), 17, MUTED)
	else:
		centered(str(match_data.scores[0]) + "  :  " + str(match_data.scores[1]), Vector2(mid, s.y + 45), 34, WHITE, true)
		small_words(clock_text(), s + Vector2(24, 37), 18, MUTED)
		var mode_name = "TREINO / PvE" if mode == "pve" else "DUELO / PvP"
		if not level_info.is_empty():
			mode_name = (tr("MARATONA · RIVAL %d") % level_info.number) if level_info.get("marathon", false) else (tr("CAMPANHA · NÍVEL %d") % level_info.number)
		small_words(mode_name, Vector2(38, 142), 18, WHITE, 4)
		small_words(tr("PRIMEIRO A %d GOLOS") % Rules.WIN_SCORE, Vector2(38, 165), 15, MUTED, 4)
	for side in range(2):
		player_card(card_rects[side], side, team if side == 0 else 1 - team)
	var p: Dictionary = match_data.players[team]
	if spectating:
		# Nobody's pilot to steer: a caption where the stick would be.
		small_centered("3 CONTRA 3  ·  A VER AS IA", Vector2(size.x * 0.5, size.y - safe_bottom - 30), 18, WHITE, 5)
		draw_moment()
		return
	if p.stun > 0:
		var banner = stun_banner_rect()
		panel(banner, UiKit.GLASS)
		small_centered(tr("PARALISADO   %.1f s") % p.stun, Vector2(banner.get_center().x, banner.get_center().y + 7), 20, UiKit.SUN_INK)
	draw_moment()
	var result_up: bool = result_bar_top >= 0.0 and (next_button.visible or replay.visible or levels_button.visible)
	if desk():
		if not result_up and power_shop != null and not power_shop.tutorial_done:
			draw_desk_keys()
	elif not result_up:
		draw_stick()
	if defense_notice_time > 0 and match_data.phase == "play":
		# A warning, not news: red plate, white capitals, and it sits over your own half.
		var notice_at = Vector2(arena_rect.get_center().x, arena_rect.position.y + 28) if vertical else Vector2(size.x * 0.5, 145)
		var plate = Rect2(notice_at - Vector2(184, 25), Vector2(368, 44))
		var fade = clampf(defense_notice_time * 3.0, 0.0, 1.0)
		UiKit.box(self, plate, Color(UiKit.DANGER, 0.92 * fade))
		small_centered(defense_notice, notice_at + Vector2(0, 5), 20, Color(WHITE, fade))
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
		if mode == "host" and network_status == "À espera do rival…":
			sub = "No outro telemóvel: PvP · AMIGO · WI-FI"
			detail = duel_address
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
	var small := UiKit.label_font()
	if network_status == "" and match_data.phase == "countdown":
		# The number alone, huge; under it the level and its challenge on a plate.
		centered(message, c + Vector2(0, 40), 150, WHITE, true, 14, Color(UiKit.NIGHT, 0.55))
		var half = minf(size.x * 0.5 - 20, maxf(150.0, small.get_string_size(tr(detail) if detail != "" else tr(sub), HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x * 0.5 + 30))
		var plate = Rect2(c.x - half, c.y + 84, half * 2, 70 if detail != "" else 46)
		UiKit.box(self, plate, UiKit.GLASS)
		small_centered(sub, Vector2(c.x, plate.position.y + 30), 20, WHITE)
		if detail != "":
			small_centered(detail, Vector2(c.x, plate.position.y + 55), 17, MUTED)
		return
	# A band across the whole field, the word huge in it and a line of the moment's colour along its foot.
	c.y -= 18
	var band = Rect2(0, c.y - 74, size.x, 148 if detail == "" else 172)
	UiKit.fill(self, band, Color(UiKit.NIGHT, 0.86))
	UiKit.fill(self, Rect2(0, band.end.y, size.x, 6), accent)
	var big := 76
	while big > 26 and font_title.get_string_size(tr(message), HORIZONTAL_ALIGNMENT_LEFT, -1, big).x > size.x - 70.0:
		big -= 2
	centered(tr(message), Vector2(c.x, c.y + big * 0.34), big, WHITE, true)
	small_centered(sub, Vector2(c.x, c.y + 54), 20, Color(WHITE, 0.85))
	if detail != "":
		small_centered(detail, Vector2(c.x, c.y + 80), 17, MUTED)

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
	UiKit.disc(self, stick, STICK_RADIUS, UiKit.GLASS)
	UiKit.ring(self, stick, STICK_RADIUS, Color(WHITE, 0.22))
	for side in [-1, 1]:
		var tip = stick + Vector2(side * (STICK_RADIUS - 14), 0)
		var chevron = PackedVector2Array([tip - Vector2(side * 7, 8), tip, tip - Vector2(side * 7, -8)])
		later(func(): draw_polyline(chevron, Color(WHITE, 0.5), 3.0, smooth))
	var knob = stick + move_vector * 39
	UiKit.disc(self, knob, 27, SUN if held else WHITE)
	if power_shop != null and not power_shop.tutorial_done:
		# Said until the first power is used; from there on the stick speaks for itself.
		small_centered(tr("MOVER, APONTAR E DISPARAR") if not auto_fire and fire_control == 1 else tr("MOVER E APONTAR"), stick + Vector2(0, 88), 15, WHITE, 4)
	if not auto_fire and fire_control == 0:
		# TOUCH = SHOT: the key sinks the instant it fires, springs just past its size and
		# settles, while a ring counts the gun back to ready.
		var press = fire_press(fire_age)
		var r = 46 * fire_size * press
		var cooling = fire_cooldown()
		UiKit.disc(self, fire_center, r, SUN.darkened(0.25 * cooling))
		if cooling > 0.0:
			var arc_at = fire_center
			var arc_r = r + 6
			var sweep = TAU * (1.0 - cooling)
			later(func(): draw_arc(arc_at, arc_r, -PI * 0.5, -PI * 0.5 + sweep, 40, Color(WHITE, 0.75), 4.0, smooth))
		elif ready_pulse > 0.0:
			UiKit.ring(self, fire_center, r + 6 + (1.0 - ready_pulse) * 10.0, Color(WHITE, ready_pulse * 0.7))
		small_centered("TIRO", fire_center + Vector2(0, 8), 23, UiKit.ON_SUN)

## The keys, said until the first power is used.
## A computer's match has nothing to click on while it is played (main.gd keeps the mouse for the aim): these are the moments it has.
func keys_wanted() -> bool:
	return network_status != "" or tutorial_running() or in_room() or pause_overlay.visible or menu_overlay_open() or privacy_prompt_open() \
		or next_button.visible or replay.visible or levels_button.visible

## The sight, where the pilot's fire goes; Vector2.INF puts it away.
var sight: TextureRect

func aim_at(at: Vector2) -> void:
	if sight == null:
		if at == Vector2.INF:
			return
		sight = TextureRect.new()
		sight.texture = VideoSettings.PcLook.sight_art()
		sight.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(sight)
		move_child(sight, 0)
	sight.visible = at != Vector2.INF
	if sight.visible:
		sight.position = (at - Vector2(24, 24)).round()

## The name of the view that has just been chosen, for a moment.
var view_note: Label

func say_view(text: String) -> void:
	if view_note == null:
		view_note = label("", 26, WHITE, true)
		view_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		view_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		view_note.add_theme_constant_override("outline_size", 8)
		view_note.add_theme_color_override("font_outline_color", Color(UiKit.NIGHT, 0.85))
		add_child(view_note)
	view_note.text = text
	view_note.size.x = size.x
	view_note.position = Vector2(0, size.y - 120.0)
	view_note.modulate.a = 1.0
	view_note.show()
	var fade := view_note.create_tween()
	fade.tween_interval(0.9)
	fade.tween_property(view_note, "modulate:a", 0.0, 0.35)

## Which button of the mouse each power is on, when it is played with nothing else.
const MOUSE_CAPS := ["RODA ↑", "RODA ↓", "DIREITO"]

func draw_desk_keys() -> void:
	var y: float = size.y - 26.0
	var x := 28.0
	var on_pilot: bool = arena_view != null and is_instance_valid(arena_view) and arena_view.chase
	var keys := [["RATO", "MIRAR"] if on_pilot else ["W  S", "MOVER"], ["CLIQUE", "DISPARAR"], ["1  2  3", "ABILIDADES"], ["V", "CÂMARA"]]
	if mouse_only:
		keys = [["RATO", "MIRAR"], ["CLIQUE", "DISPARAR"], ["RODA ↑", "ABILIDADE 1"], ["RODA ↓", "ABILIDADE 2"], ["DIREITO", "ULTIMATE"], ["RODA", "PAUSA"]]
	for item in keys:
		if item[1] == "DISPARAR" and auto_fire:
			continue
		var cap: String = tr(item[0])
		var wide: float = UiKit.key_font().get_string_size(cap, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 26.0
		UiKit.slab(self, Rect2(x, y - 21.0, wide, 30.0), Color(UiKit.WHITE, 0.92), 6.0)
		draw_string(UiKit.key_font(), Vector2(x, y), cap, HORIZONTAL_ALIGNMENT_CENTER, wide, 16, UiKit.NIGHT)
		x += wide + 10.0
		small_words(tr(item[1]), Vector2(x, y), 17, WHITE, 5)
		x += UiKit.label_font().get_string_size(tr(item[1]), HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x + 26.0

func stun_banner_rect() -> Rect2:
	# Over the thumb band on a phone, under the score on a wide screen.
	var mid = size.x * 0.5
	if vertical:
		return Rect2(mid - 130, move_home.y - STICK_RADIUS - 52, 260, 36)
	return Rect2(mid - 130, size.y - 77, 260, 36)

func draw_powers() -> void:
	# Each key is a dark leaning plate with its power's symbol: it fills from the bottom as it charges (or cools down), and
	# ready it is all of the colour of the action (draw_power_key). The symbols go on a layer of their own, in one batch.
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
		var base: String = Powers.base_id(id)
		# ECO has nothing to give before the first power of the match.
		var repeated: String = String(state.get("last", "")) if base == "echo" else ""
		if base == "echo" and repeated == "":
			ready = false
		# How long what it does goes on: the other half of a combo has to come in before that. (Frozen is what the rival does.)
		var lasting: float = float(state.get(base + "_time", 0.0)) if base != "freeze" else 0.0
		var running: bool = lasting > 0
		var linked: bool = not combo_keys[index].is_empty() if index < combo_keys.size() else false
		var charging: bool = Powers.is_ultimate(id) and state.get("ultimate_windup", 0.0) > 0
		var pressed: bool = power_flash[index] > 0
		var at: Vector2 = center + Vector2(0, 2.0 if pressed else 0.0)
		# The plate fills with whichever of the two is still counting (the bricks before the first use, the clock after it),
		# and with the wind-up of an ultimate on its way.
		var filled: float = (1.0 - frozen / Rules.FREEZE_SECONDS) if frozen > 0 else ((1.0 - cool / wait) if cool > 0 else (float(charge) / maxi(cost, 1)))
		if charging:
			filled = clampf(1.0 - state.ultimate_windup / Rules.ULTIMATE_WINDUP, 0.0, 1.0)
		var now: bool = false
		if linked:
			now = draw_beat(at, span, combo_keys[index])
		var face_ink: Color = draw_power_key(self, at, span, filled if cost > 0 else 0.0, ready, pressed)
		var mark_ink: Color = face_ink if ready or pressed or charging else Color(WHITE, 0.85)
		if repeated != "":
			# ECO shows what it would repeat, with its own waves small in the corner.
			icon_marks.append([Powers.base_id(repeated), at + Vector2(0, -span * 0.24), mark_ink, span * 0.96])
			icon_marks.append(["echo", at + Vector2(span * 0.64, -span * 0.62), mark_ink, span * 0.50])
		else:
			icon_marks.append([base, at + Vector2(0, -span * 0.24), mark_ink, span * 1.04])
		if ready and power_shop != null and not power_shop.tutorial_done:
			coach_at = center
			coach_words = "PODER PRONTO! TOCA AQUI" if not desk() else (tr("PODER PRONTO! TECLA %d") % (index + 1) if not mouse_only else tr("PODER PRONTO!") + " " + tr(MOUSE_CAPS[index]))
		elif linked and power_shop != null and power_shop.combos_done.is_empty() and coach_at.x < 0:
			# Nobody is born knowing: until the first combo, the bubble says when.
			coach_at = center
			coach_words = "CARREGA QUANDO O ARO TOCAR!"
		var words = (("JÁ!" if now else ("X3" if combo_keys[index].chain else "COMBO")) if linked else "PRONTO") if ready else ("%d/%d" % [charge, cost] if base != "echo" or charge < cost else "USA OUTRA")
		if cool > 0:
			# Counting down: whole seconds while there is time, tenths in the last one.
			words = ("%.0f s" % ceilf(cool)) if cool >= 1.0 else ("%.1f s" % cool)
		if frozen > 0:
			words = "GELADO"
		if cost <= 0:
			words = "EM BREVE"
		elif charging:
			words = "%.1f s" % state.ultimate_windup
		elif running:
			words = "%.1f s" % lasting
		var zoom = span / POWER_RADIUS
		var timer: bool = cool > 0 or charging or running
		small_centered(words, at + Vector2(0, span * 0.62), maxi(roundi((20 if timer else 16) * zoom), 13), face_ink)
		# The name goes under the button, not inside it.
		small_centered(Rules.power_label(id), center + Vector2(0, span + 20), 15, Color(WHITE, 0.95 if ready or pressed else 0.65), 4)
		draw_timing(index, center, span)
		if desk():
			var number: String = tr(MOUSE_CAPS[index]) if mouse_only else str(index + 1)
			var wide: float = maxf(23.0, UiKit.key_font().get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 14.0)
			var cap := Rect2(center + Vector2(-span - 7.0, -span - 7.0), Vector2(wide, 21.0))
			UiKit.slab(self, cap, Color(UiKit.WHITE, 0.95 if ready else 0.6), 4.0)
			later(func(): draw_string(UiKit.key_font(), cap.position + Vector2(0, 16), number, HORIZONTAL_ALIGNMENT_CENTER, wide, 14, UiKit.NIGHT))
	if coach_at.x >= 0:
		draw_power_coach(coach_at)

func draw_power_coach(at: Vector2) -> void:
	# The mini tutorial of a pilot's first matches: the first time a power lights up, a bubble
	# over it says what to do, with an arrow bouncing at the key, until a power is used once.
	var bounce = absf(sin(Time.get_ticks_msec() * 0.006)) * 10.0
	var tip = at + Vector2(0, -POWER_RADIUS - 14 - bounce)
	var text = tr(coach_words)
	var f := UiKit.key_font()
	var width = f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x + 48
	var box = Rect2(Vector2(clampf(tip.x - width * 0.5, 12, size.x - width - 12), tip.y - 66), Vector2(width, 46))
	UiKit.slab(self, box, SUN, 8.0)
	draw_string(f, box.position + Vector2(0, 31), text, HORIZONTAL_ALIGNMENT_CENTER, width, 18, UiKit.ON_SUN)
	draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-12, -22), tip + Vector2(12, -22)]), SUN)
	if coach_words.begins_with("PODER"):
		# (A combo's key has its own frame closing on it.)
		draw_arc(at, POWER_RADIUS + 6 + bounce * 0.6, 0, TAU, 48, Color(SUN, 0.9 - bounce * 0.05), 4.0, smooth)

# --- the powers' symbols (MapKey.draw_power) ---------------------------------------------------
var icon_layer: Control
var icon_marks: Array = []
# Where the tutorial bubble points this frame (x < 0: nowhere).
var coach_at := Vector2(-1, -1)
var coach_words := "PODER PRONTO! TOCA AQUI"

func build_icon_layer() -> void:
	# The symbols of the match keys, above their plates and under every overlay (the pause screen and the menus cover it).
	icon_layer = Control.new()
	icon_layer.name = "PowerIcons"
	icon_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	MapKey.icon_filter(icon_layer)
	icon_layer.draw.connect(func():
		if mode != "menu":
			for mark in icon_marks:
				MapKey.draw_power(icon_layer, mark[1], mark[0], mark[2], mark[3]))
	add_child(icon_layer)
	move_child(icon_layer, 0)
	combo_splash = ComboSplash.new()
	add_child(combo_splash)
	move_child(combo_splash, 1)
	for whose in 2:
		var card := UltimateCard.new()
		ultimate_cards.append(card)
		add_child(card)
		move_child(card, 2 + whose)

# --- combos (gameplay/combos.gd) ---------------------------------------------------------------
const Combos = preload("res://scripts/gameplay/combos.gd")
const ComboSplash = preload("res://scripts/ui/combo_splash.gd")
var combo_splash: ComboSplash
# The frame closing on each key: which combo it would make and how far it has got (empty: none). See arena_rules.gd, combo_beat.
var combo_keys: Array = [{}, {}, {}]
signal combo_tick
# What the last press on each key was worth (CEDO, TARDE, BOM, PERFEITO): [words, good or not, age].
var timing_marks: Array = [[], [], []]
const TIMING_SHOWN := 0.75

# --- the card of an ultimate (ui/ultimate_card.gd): the rival's and yours ------------------------
const UltimateCard = preload("res://scripts/ui/ultimate_card.gd")
var ultimate_cards: Array = []

func prepare_ultimates(skins: Array) -> void:
	for card in ultimate_cards:
		card.prepare(skins.slice(0, 2))

func announce_ultimate(skin: int, id: String, by: int) -> bool:
	if mode == "menu" or skin < 0 or ultimate_cards.is_empty():
		return false
	var own: bool = by == team and not spectating
	var card: UltimateCard = ultimate_cards[1 if own else 0]
	card.cast(skin, id, own, Vector2(size.x * 0.5, arena_rect.position.y + arena_rect.size.y * (0.58 if own else 0.30)))
	return card.busy()

func hide_ultimates() -> void:
	for card in ultimate_cards:
		card.quiet()

func splash_spot(own: bool) -> Vector2:
	return Vector2(size.x * 0.5, arena_rect.position.y + arena_rect.size.y * (0.60 if own else 0.34))

func announce_combo(id: String, by: int, grade: int = 1, first: bool = false) -> void:
	# The name of a combo, on the half of whoever made it.
	if mode == "menu" or not is_instance_valid(combo_splash):
		return
	var own: bool = by == team and not spectating
	combo_splash.announce(id, own, splash_spot(own), grade, first)

func announce_chain(ids: Array, by: int, grade: int = 1) -> void:
	if mode == "menu" or not is_instance_valid(combo_splash):
		return
	var own: bool = by == team and not spectating
	combo_splash.announce_chain(ids, own, splash_spot(own), grade)

func show_timing(index: int, words: String, good: bool) -> void:
	if index >= 0 and index < timing_marks.size():
		timing_marks[index] = [words, good, 0.0]
		queue_redraw()

func draw_beat(at: Vector2, span: float, frame: Dictionary) -> bool:
	# The frame of a combo: it opens wide round the key, closes on it once a beat, and the press counts as it touches. True
	# while pressing would make it.
	var turn: float = frame.beat
	var off: float = frame.since - maxf(roundf(frame.since / turn), 1.0) * turn
	var hit: bool = absf(off) <= float(frame.good)
	var closing: float = 1.0 if off >= 0.0 and hit else fposmod(frame.since, turn) / turn
	var box := Rect2(at - Vector2(span, span * 0.94), Vector2(span * 2.0, span * 1.88))
	# The faster it gets, the redder it comes, until it cannot get any faster.
	var hot: float = (1.0 - Combos.haste(int(frame.run))) / (1.0 - Combos.FASTEST)
	var hue: Color = (UiKit.GOLD if frame.chain else WHITE).lerp(UiKit.CORAL, hot * 0.85)
	if hit:
		var glow := box.grow(9.0 - absf(off) * 24.0)
		UiKit.slab(self, glow, SUN if not frame.chain else UiKit.GOLD, glow.size.y * UiKit.KEY_SKEW)
	# Where it has to touch, and the frame on its way.
	for ring in [[4.0, Color(hue, 0.55), 2.5], [4.0 + span * 1.15 * (1.0 - closing), Color(SUN if hit else hue, 0.45 + 0.55 * closing), 6.5 if hit else 5.0]]:
		var edge: Rect2 = box.grow(ring[0])
		var points := UiKit.slab_points(edge, edge.size.y * UiKit.KEY_SKEW)
		points.append(points[0])
		var tint: Color = ring[1]
		var thick: float = ring[2]
		later(func():
			draw_polyline(points, Color(UiKit.NIGHT, tint.a * 0.45), thick + 4.0, smooth)
			draw_polyline(points, tint, thick, smooth))
	return hit

func draw_timing(index: int, at: Vector2, span: float) -> void:
	var mark: Array = timing_marks[index]
	if mark.is_empty():
		return
	var t: float = float(mark[2]) / TIMING_SHOWN
	var lift: float = 14.0 + 26.0 * (1.0 - pow(1.0 - t, 3.0))
	small_centered(mark[0], at + Vector2(0, -span * 0.94 - lift), 24 if mark[1] else 20, Color(SUN if mark[1] else MUTED, 1.0 - t * t), 6)

func combo_waiting() -> bool:
	return combo_keys.any(func(found): return not found.is_empty())

## The key of a power: a leaning plate that fills from the bottom with the colour of the action while it charges or cools
## down, and is all of that colour when it is ready. Returns the ink that reads on it.
func draw_power_key(c: CanvasItem, at: Vector2, span: float, filled: float, ready: bool, pressed: bool) -> Color:
	var box := Rect2(at - Vector2(span, span * 0.94), Vector2(span * 2.0, span * 1.88)).grow(-2.0 if pressed else 0.0)
	var lean: float = box.size.y * UiKit.KEY_SKEW
	if ready or pressed:
		UiKit.slab(c, box, UiKit.SUN_LIP if pressed else SUN, lean)
		return UiKit.ON_SUN
	UiKit.slab(c, box, UiKit.GLASS, lean)
	var up: float = snappedf(clampf(filled, 0.0, 1.0), 0.02)
	if up > 0.0:
		var part := Rect2(box.position.x, box.end.y - box.size.y * up, box.size.x - lean * (1.0 - up), box.size.y * up)
		UiKit.slab(c, part, Color(SUN, 0.34), lean * up)
		UiKit.slab(c, Rect2(part.position + Vector2(lean * up - lean * 3.0 / box.size.y, 0.0), Vector2(box.size.x - lean + lean * 3.0 / box.size.y, 3.0)), SUN, lean * 3.0 / box.size.y)
	return WHITE

func match_loadout(t: int, index: int) -> String:
	# The power on that button: empty while the skin ultimates are still to come.
	var kits: Array = match_data.get("loadouts", [])
	if t < kits.size() and index < kits[t].size():
		return String(kits[t][index])
	return ""

func power_icon(id: String, center: Vector2, color: Color, canvas: CanvasItem = null, scale_value: float = 1.0) -> void:
	# The power's symbol, 34 px wide times `scale_value`.
	MapKey.draw_power(canvas if canvas != null else self, center, Powers.base_id(id) if MapKey.power_cell(id) < 0 else id, color, 34.0 * scale_value)

# --------------------------------------------------------------------------------------
# Modo história: os onze adversários do BIT em fila, cada um com a ultimate da sua skin. NORMAL ganha a skin do chefe,
# DIFÍCIL ganha a sua skin difícil. main.gd diz o estado de cada um (open_bosses).
var bosses_overlay: ColorRect
var bosses_panel: Control
var city_map: Control
var hub_bar: HBoxContainer
var hub_shop: Button
var hub_view_keys: Array = []
var hub_arrows: Array = []
var hub_more: Button
var hub_season: Button
var hub_drawer: VBoxContainer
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
	# O mapa de Voltara é a entrada do jogo: ocupa o ecrã todo e cada sítio tem o seu modo. Por cima só há as setas das
	# bordas e, em baixo, a barra: voltar, MODOS e HISTÓRIA, e o menu, que guarda os tijolos, a temporada, a loja e os
	# capítulos.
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
	var shade = Control.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.draw.connect(func(): draw_foot_shade(shade, dock_rect().position.y + 104.0))
	bosses_panel.add_child(shade)
	bosses_panel.move_child(shade, 0)
	bosses_panel.move_child(city_map, 0)
	# As setas nas bordas: o sítio (ou a batalha) anterior e o seguinte.
	hub_arrows.clear()
	for dir in [-1, 1]:
		var arrow = MapKey.make("edge", "esquerda" if dir < 0 else "direita")
		arrow.tooltip_text = "Sítio anterior" if dir < 0 else "Sítio seguinte"
		arrow.pressed.connect(func(): city_map.step_by(dir))
		bosses_panel.add_child(arrow)
		hub_arrows.append(arrow)
	hub_bar = make_dock(leave_map)
	bosses_panel.add_child(hub_bar)
	hub_view_keys.clear()
	for lens in ["modos", "historia"]:
		var key = MapKey.make("segment", lens, "MODOS" if lens == "modos" else "HISTÓRIA")
		key.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		key.pressed.connect(set_hub_lens.bind(lens))
		hub_bar.add_child(key)
		hub_view_keys.append(key)
	hub_more = MapKey.make("key", "menu")
	hub_more.tooltip_text = "Loja e capítulos"
	hub_more.pressed.connect(func(): open_hub_drawer(not hub_drawer.visible))
	hub_bar.add_child(hub_more)
	# A gaveta do menu, a subir da sua tecla: os tijolos, a temporada (NORMAL é de dia; DIFÍCIL, a Temporada 2, é à noite),
	# a loja e os capítulos.
	hub_drawer = VBoxContainer.new()
	hub_drawer.add_theme_constant_override("separation", 8)
	hub_drawer.hide()
	bosses_panel.add_child(hub_drawer)
	hub_season = MapKey.make("row", "sol", "NORMAL")
	hub_season.pressed.connect(func(): show_bosses_tab(not bosses_hard))
	hub_drawer.add_child(hub_season)
	var shop = MapKey.make("row", "loja", "LOJA")
	shop.draw.connect(func():
		var money := str(int(power_shop.bricks) if power_shop != null else 0)
		var wide: float = UiKit.label_font().get_string_size(money, HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
		shop.draw_string(UiKit.label_font(), Vector2(shop.size.x - wide - 24.0, shop.size.y * 0.5 + 7.0), money, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, WHITE)
		brick_mark(shop, Vector2(shop.size.x - wide - 44.0, shop.size.y * 0.5 + 1.0), 0.8))
	shop.pressed.connect(open_powers)
	hub_drawer.add_child(shop)
	hub_shop = shop
	if Skins.in_game > 24:
		# A caderneta é dos fillers: sem eles no jogo, não há cromos.
		var book = MapKey.make("row", "caderneta", "CADERNETA")
		book.pressed.connect(show_relics)
		hub_drawer.add_child(book)
	# Toda a história em conversas, sem combates (no LAB, por capítulos).
	var recap = MapKey.make("row", "capitulos", "CAPÍTULOS")
	recap.pressed.connect(func(): open_hub_drawer(false))
	if story_lab:
		recap.pressed.connect(city_map.list_chapters)
	else:
		recap.pressed.connect(func(): story_recap_requested.emit(bosses_hard))
	hub_drawer.add_child(recap)
	for part in hub_view_keys + hub_arrows:
		part.visible = city_map.has_method("set_lens")
	bosses_note = caption("", 20, WHITE)
	bosses_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bosses_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bosses_note.add_theme_color_override("font_outline_color", Color(UiKit.NIGHT, 0.85))
	bosses_note.add_theme_constant_override("outline_size", 6)
	bosses_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bosses_panel.add_child(bosses_note)
	bosses_overlay.hide()

## Voltar, no mapa: fecha primeiro o que estiver aberto por cima dele (a gaveta, a lista, o cartão de um sítio).
func leave_map() -> void:
	if hub_drawer.visible:
		open_hub_drawer(false)
	elif is_instance_valid(city_map.menu):
		city_map.close_list()
	elif "spot_open" in city_map and not city_map.spot_open.is_empty():
		city_map.close_spot()
	else:
		close_bosses()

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

## Abre ou fecha a gaveta do menu do mapa.
func open_hub_drawer(on: bool) -> void:
	hub_drawer.visible = on
	hub_more.chosen = on
	layout_bosses()
	if on:
		UiMotion.cascade(hub_drawer.get_children())

func show_hub_lens() -> void:
	for i in hub_view_keys.size():
		hub_view_keys[i].chosen = (i == 1) == (hub_lens == "historia")
	bosses_note.visible = hub_lens == "historia" or not city_map.has_method("set_lens")
	if city_map.has_method("set_lens"):
		city_map.set_lens(hub_lens)
	layout_bosses()

## Com uma lista aberta por cima do mapa, as setas saem da frente.
func cover_hub(on: bool) -> void:
	if hub_bar == null:
		return
	for arrow in hub_arrows:
		arrow.visible = not on and city_map.has_method("set_lens")

## Um sítio do mapa joga o seu modo. Fica guardado de onde se partiu: no fim da partida
## o jogo regressa ao mapa, não ao menu.
func play_place(spot: Dictionary) -> void:
	var id := String(spot.get("modo", ""))
	remember_world()
	match id:
		"quick", "arena":
			close_bosses()
			map_chosen.emit(String(spot.get("arg", "")), bosses_hard)
		"ranked":
			close_bosses()
			open_ranked()
		"pvp":
			close_bosses()
			open_pvp()
		"marathon":
			close_bosses()
			marathon_requested.emit()
		"tatico":
			open_tactic()
		"luta":
			open_fight()

## O TÁTICO 5v5 (scripts/fps): outra cena; ao sair volta ao mapa (meta "voltara_volta").
func open_tactic() -> void:
	get_tree().change_scene_to_file.call_deferred("res://scenes/fps_tactic.tscn")

## A LUTA 1 contra 1 (scripts/fight), no ringue do estádio: também é outra cena e também volta ao mapa.
func open_fight() -> void:
	get_tree().change_scene_to_file.call_deferred("res://scenes/fight.tscn")

## Guarda a câmara e a temporada do mapa para o regresso (main.gd volta a abri-lo).
func remember_world() -> void:
	var at := {"hard": bosses_hard, "lens": hub_lens}
	if city_map != null and "focus" in city_map:
		at.zoom = city_map.zoom
		at.focus = city_map.focus
	Engine.set_meta("voltara_volta", at)

## Nos telemóveis, as peças do mapa carregam numa thread, uma de cada vez, com um véu por cima
## (os testes pedem-no com a meta "voltara_guard").
const MAP_PIECES := ["mapa.glb", "mundo.glb", "instancias.glb", "nuvens.glb", "robos.glb", "robos_novos.glb"]
var map_flat := false
var map_loading := false

func map_needs_loading() -> bool:
	return bosses_overlay == null and MapGuard.active()

func load_map() -> void:
	map_loading = true
	map_flat = MapGuard.tripped()
	var veil = preload("res://scripts/ui/loading_veil.gd").new("A ABRIR O MAPA…")
	add_child(veil)
	var held: Array = []
	if not map_flat:
		MapGuard.arm()
		# (Os APKs só com os robôs novos não levam as miniaturas antigas.)
		var pieces := MAP_PIECES.map(func(p): return "res://art/voltara/" + p).filter(func(p): return ResourceLoader.exists(p))
		for k in pieces.size():
			veil.part = float(k) / pieces.size()
			var path: String = pieces[k]
			if ResourceLoader.load_threaded_request(path) != OK:
				continue
			while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				await get_tree().process_frame
			held.append(ResourceLoader.load_threaded_get(path))
	veil.part = 1.0
	veil.shown = maxf(veil.shown, 0.9)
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
	# Um mapa vazio nunca fica à vista: se o telemóvel não conseguiu desenhar o 3D, abre-se o 2D.
	if bosses_overlay != null and bosses_overlay.visible and city_map.has_method("blank") and city_map.blank():
		map_flat = true
		bosses_overlay.queue_free()
		bosses_overlay = null
		build_bosses_menu()
		open_bosses(bosses_entries)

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
	if hub_lens == "modos" and not back.has("zoom") and city_map.has_method("overview"):
		city_map.overview()
	# De volta de uma batalha: a câmara segue a linha do tempo até à próxima e abre o cartão.
	if back.has("step") and city_map.has_method("arrive"):
		city_map.arrive(int(back.step), bool(back.get("retry", false)))
	if hub_shop != null:
		hub_shop.queue_redraw()
	for arrow in hub_arrows:
		arrow.tug(2)

func close_bosses() -> void:
	if bosses_overlay != null:
		if hub_drawer.visible:
			open_hub_drawer(false)
		bosses_overlay.hide()

func show_bosses_tab(hard: bool) -> void:
	bosses_hard = hard
	hub_season.icon_id = "lua" if hard else "sol"
	hub_season.caption = (tr("TEMPORADA %d") % (2 if hard else 1)) if story_lab else ("DIFÍCIL" if hard else "NORMAL")
	hub_season.queue_redraw()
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
	# O mapa no ecrã todo; a barra no mesmo sítio que nos outros ecrãs.
	var dock := dock_rect()
	hub_bar.position = dock.position
	hub_bar.size = dock.size
	hub_drawer.reset_size()
	hub_drawer.position = Vector2(dock.end.x - hub_drawer.size.x, dock.position.y - hub_drawer.size.y - 10.0)
	# Em cima, ao meio: na História, a conta dos passos.
	bosses_note.position = Vector2(60, safe_top + 16.0)
	bosses_note.size = Vector2(size.x - 120, 0)
	for i in hub_arrows.size():
		hub_arrows[i].size = hub_arrows[i].get_combined_minimum_size()
		hub_arrows[i].position = Vector2(0.0 if i == 0 else size.x - hub_arrows[i].size.x, size.y * 0.455 - hub_arrows[i].size.y * 0.5)
	if "safe_top" in city_map:
		city_map.safe_top = safe_top + (52.0 if bosses_note.visible else 12.0)
		# As placas do mapa não passam por baixo da barra nem das setas; o cartão de um sítio assenta nela.
		city_map.reserved.assign([Rect2(0, dock.position.y - 6.0, size.x, size.y)] + hub_arrows.map(func(a): return Rect2(a.position, a.size)))
		city_map.safe_bottom = size.y - dock.position.y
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
# The robots' voices in the story and the VS card follow the effects volume, and its blow the vibration (main.gd keeps them in step).
var story_voice_db = 0.0
var story_haptics = false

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
	story_talk.haptics = story_haptics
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
		{"title": "Combos", "text": "Algumas habilidades fazem COMBO: usa a primeira e carrega na segunda quando o aro se fechar no botão dela. As argolas marcam as que combinam com o que levas; no separador COMBOS estão todos.", "target": control_rect(power_tabs[POWER_KINDS.size()])},
		{"title": "Tudo pronto!", "text": "Podes rever este tutorial em OPÇÕES › JOGO › REVER TUTORIAIS. Boas compras!", "target": null},
	]

func lobby_steps() -> Array:
	# A visita do menu inicial: JOGAR (o mapa de Voltara, onde cada sítio tem o seu modo),
	# HANGAR, LOJA e OPÇÕES; os modos e a História estão no mapa.
	return [
		{"title": "Bem-vindo ao Charge Arena", "text": "Este é o teu piloto. Vamos ver, em poucos passos, onde fica cada coisa. Se já sabes, carrega em SALTAR."},
		{"title": "Jogar", "text": "JOGAR abre o mapa de Voltara. O Jogo rápido sorteia uma arena; para jogares numa em especial, vai ao sítio dela no mapa. O Estádio é a Ranqueada e a Praça do Sol é o PvP. Toca num sítio e carrega em JOGAR.", "target": control_rect(campaign_button)},
		{"title": "Modo história", "text": "No mapa estão também os passos da HISTÓRIA: a aventura do BIT, sem dinheiro para a universidade, na TAÇA CHARGE ARENA contra 11 adversários, com conversas antes e depois de cada partida. NORMAL é de dia; DIFÍCIL, à noite.", "target": control_rect(campaign_button)},
		{"title": "Hangar", "text": "No HANGAR vês todas as skins: as que já tens e as que ganhas ao vencer os chefes. As skins não se compram: ganham-se. Toca numa skin para a vestir.", "target": control_rect(hangar_key)},
		{"title": "Loja de poderes", "text": "Na LOJA trocas os tijolos que partes nas partidas por poderes novos e escolhes os dois que levas para a partida.", "target": control_rect(shop_key)},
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
