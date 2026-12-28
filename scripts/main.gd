extends Node3D
const StoryScript = preload("res://scripts/story/story_script.gd")
const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
const Rules = preload("res://scripts/gameplay/arena_rules.gd")
const ArenaView = preload("res://scripts/presentation/arena_view.gd")
const Cenario = preload("res://scripts/presentation/cenario.gd")
const ComicLook = preload("res://scripts/presentation/comic_look.gd")
const HUD = preload("res://scripts/ui/game_hud.gd")
const MatchIntro = preload("res://scripts/ui/match_intro.gd")
const VideoSettings = preload("res://scripts/settings/video_settings.gd")
const PcLook = preload("res://scripts/presentation/pc_look.gd")
const Palco = preload("res://scripts/presentation/palco.gd")
const ScreenRate = preload("res://scripts/settings/screen_rate.gd")
const Music = preload("res://scripts/audio/music_player.gd")
const ArenaAmbience = preload("res://scripts/audio/arena_ambience.gd")
const Skins = preload("res://scripts/progression/skins.gd")
const PowerShop = preload("res://scripts/gameplay/powers.gd")
const GameSettings = preload("res://scripts/settings/game_settings.gd")
const Campaign = preload("res://scripts/progression/campaign.gd")
const GameFeel = preload("res://scripts/settings/game_feel.gd")
const Online = preload("res://scripts/network/online.gd")
const LanFinder = preload("res://scripts/network/lan_finder.gd")
const Marathon = preload("res://scripts/progression/marathon.gd")
const Ranked = preload("res://scripts/progression/ranked.gd")
const Cosmetics = preload("res://scripts/progression/cosmetics.gd")
const Analytics = preload("res://systems/analytics/AnalyticsManager.gd")
const Localization = preload("res://systems/localization/Localization.gd")
const EventSchema = preload("res://systems/analytics/EventSchema.gd")
var skin_music_return = ""
const PORT = Online.LAN_PORT
var rules = Rules.new()
var arena
## The arena's own 3D window, in the build for the Galaxy A15 only (palco.gd).
var palco: CanvasLayer = null
var hud
var mode = "menu"
var local_team = 0
var connected = false
var remote_id = 0
var remote_command = {"move": Vector2.ZERO, "fire": false}
# Powers arrive on their own reliable channel, so a tap is never lost in the input stream.
var remote_power = -1
# One shot per tap. Taps made while the gun reloads wait their turn and leave at the gun's
# own cadence, so ten quick taps are ten shots; holding the finger down does not keep
# firing. Per team: the host keeps the guest's taps the same way it keeps its own.
const FIRE_BUFFER_MS = 900
const MAX_QUEUED_SHOTS = 24
var queued_shots: Array = [0, 0]
var queued_until: Array = [0, 0]
var pending_clicks = 0
var pending_events: Array = []
const MAX_PENDING_EVENTS = 80
# How many pictures of the match a guest gets per second: from the phone next to it, and from the server.
const LAN_SNAPSHOTS = 30.0
const ONLINE_SNAPSHOTS = 20.0
var remote_power_until = 0
var remote_age = 0.0
var network_tick = 0.0
var connection_timer = 0.0
var network_status = ""
# Online PvP: "" (not online), "connecting", "waiting" (queue or room), "playing", or
# "ended" (the final whistle: the result stays on screen, the connection is gone).
var online_state = ""
# What was asked for: "" quick match, Online.NEW_ROOM, or a friend's room code.
var online_room = ""
var online_wait = 0.0
var marathon = Marathon.new()
# O RANQUEADO: o escalão (gravado), o gerador do rival e o rival já sorteado para o ecrã VS.
var ranked = Ranked.new()
var ranked_rng := RandomNumberGenerator.new()
var ranked_rival := -1
var marathon_current_player_skin: int = -1
var marathon_next_skin := -1            # o robô da próxima ronda, já sorteado para o ecrã VS
var cosmetics = Cosmetics.new()
var analytics
var pause_ai = false
var tones: Dictionary = {}
var audio: AudioStreamPlayer
var audio_voices: Array = []
var audio_cursor = 0
var sound_times: Dictionary = {}
var shot_variants = [0, 1]
var impact_variant = 0
var haptic_next_ms = 0
var haptic_strength = 0.0
var sustained_haptic = false
var sustained_next_ms = 0
var haptic_pulse_until = 0
var arena_duck_db = 0.0
# How the game feels: shared with the arena and edited by the LAB tuning panel.
var feel = GameFeel.new()
var release_focus = 0.0
var break_times = [-10.0, -10.0]
var last_phase = ""
var last_stuns: Array = [0.0, 0.0]
var packets_received = 0
var mouse_firing = false
var video = VideoSettings.new()
var music
# The sound of the arena itself: the sea, the rain, the forge.
var place: Node
var visual_packet_age = 0.0
var hud_timer = 0.0
var fps_timer = 0.0
var pve_paused = false
var training_arena := -1     # APK de treino: a sala do jogo original com este robô (-1 = não)
var training_rival := -1     # …e este robô no bot
var skins = Skins.new()
var power_shop = PowerShop.new()
# Bricks already paid into the shop wallet this match.
var credited_bricks = 0
# The angle the pilot is walking to, chosen by tapping the stadium or stepping with the
# arrows. INF means "stay where you are".
const MAGNET_ANGLE = 0.05
# The stick: anything under the dead zone is a resting thumb, and anything over it moves
# the pilot at once, never below STICK_FLOOR of its speed.
const POWER_HOLD_MS = 500
var held_power = -1
var held_power_until = 0
const STICK_DEADZONE = 0.08
const STICK_FLOOR = 0.34
var game_settings = GameSettings.new()
var campaign = Campaign.new()
# Campaign level being played, or -1 for quick play, PvP and the menu.
var level_index = -1
# Level shown in the menu carousel, and the delay before its arena is rebuilt.
var menu_level = 0
var menu_preview_timer = -1.0
var client_boosted_ids: Dictionary = {}
# Last seen position of each explosive round, to replay the blast the host resolved.
var client_blast_spots: Dictionary = {}

func configure_test_access(enabled: bool) -> void:
	# Access flags, not fake victories. Enabled only by the isolated LAB export.
	if not enabled:
		return
	skins.unlock_all = true
	skins.selected = 5
	power_shop.unlock_all = true
	power_shop.owned = PowerShop.all_ids()
	power_shop.bricks = PowerShop.TEST_WALLET
	campaign.unlock_all = true
	cosmetics.unlock_all = true

func _ready() -> void:
	PcLook.start(get_viewport())
	# The look is chosen before anything is built (the comic look on trial, from Options).
	VideoSettings.early_look()
	ComicLook.refresh(get_tree())
	if OS.has_feature("treino"):
		# O APK de treino abre no menu da sala de treino: o Castle Siege ou o jogo original, com o
		# teu robô e o do bot à escolha (BIT, GANCHO ou GANCHO NEGRO) e a ultimate sempre pronta.
		var choice: Array = await _choose_training()
		if String(choice[0]) == "siege":
			_open_training(int(choice[1]), int(choice[2]))
			return
		training_arena = int(choice[1])
		training_rival = int(choice[2])
	# Statistics and error reports, with the player's consent (nothing before it).
	analytics = Analytics.install(self)
	# The saved language, or the phone's on first launch (Portuguese in automated runs).
	Localization.apply_startup()
	if VideoSettings.is_a15_build():
		# The Galaxy A15: the arena in a window of its own, smaller than the screen (palco.gd).
		preload("res://scripts/presentation/arena_finish.gd").raw = true
		palco = Palco.new()
		palco.zoom = clampf(VideoSettings.stage_zoom(Palco.TOP), Palco.LOW, Palco.TOP)
		palco.kept = palco.zoom < Palco.TOP
		add_child(palco)
		ScreenRate.ask()
	arena = ArenaView.new()
	feel.load_values()
	arena.feel = feel
	seat_arena()
	# The home screen's own arena, built once and already in the chosen quality.
	video.load_preferences()
	if PcLook.build() and not video.fullscreen:
		PcLook.place_window(get_window(), false)
	campaign.load_preferences()
	menu_level = Campaign.menu_level(campaign.suggested_level())
	arena.quality_level = video.effective_quality()
	arena.build(Campaign.LEVELS[menu_level].map)
	var layer = CanvasLayer.new()
	add_child(layer)
	hud = HUD.new()
	layer.add_child(hud)
	hud.arena_aspect = arena.view_aspect()
	hud.layout_changed.connect(frame_arena)
	hud.showroom_spun.connect(func(amount): arena.turn_showroom(amount))
	get_window().size_changed.connect(fit_content_scale)
	fit_content_scale()
	hud.play_requested.connect(start_pve)
	hud.map_chosen.connect(play_quick)
	hud.host_requested.connect(host_game)
	hud.join_requested.connect(join_game)
	hud.lan_search.connect(look_for_matches)
	hud.pvp_ai_requested.connect(func(): with_intro(duel_intro, start_pvp_ai))
	hud.menu_requested.connect(request_menu)
	hud.resume_requested.connect(resume_pve)
	hud.quit_requested.connect(return_to_menu)
	hud.replay_requested.connect(replay)
	hud.privacy_chosen.connect(choose_privacy)
	hud.language_chosen.connect(choose_language)
	hud.video_opened.connect(sync_privacy)
	hud.fullscreen_changed.connect(func(on): set_fullscreen(on))
	hud.online_requested.connect(join_online)
	hud.video_changed.connect(change_video)
	hud.battery_saver_changed.connect(change_battery_saver)
	hud.comic_style_changed.connect(change_comic_style)
	hud.floor_marks_changed.connect(change_floor_marks)
	hud.video_opened.connect(func(): mouse_firing = false)
	hud.audio_changed.connect(change_audio)
	video.apply(get_viewport(), arena)
	hud.smooth = video.smooth_hud
	hud.queue_redraw()
	hud.sync_video(video)
	music = Music.new()
	add_child(music)
	music.load_preferences()
	hud.sync_audio(music)
	music.play("menu")
	place = ArenaAmbience.new()
	add_child(place)
	place.heard.connect(func(where: String, index: int):
		if where == "tempestade" and index == 0:
			arena.far_lightning())
	configure_test_access(OS.has_feature("open_test"))
	skins.load_preferences()
	cosmetics.load_preferences()
	power_shop.load_preferences()
	hud.sync_powers(power_shop)
	hud.power_bought.connect(buy_power)
	hud.power_equipped.connect(equip_power)
	hud.combo_tick.connect(func(): play_tone("beat"))
	hud.team_skins = arena.unit_skins
	hud.team_tints = arena.unit_tints
	hud.arena_view = arena
	hud.skin_selected.connect(select_skin)
	hud.skin_previewed.connect(preview_skin_music)
	hud.form_previewed.connect(func(key: String, path: String): hud.viewer_tape = music.play_form(key, path))
	hud.skin_preview_closed.connect(restore_skin_music)
	hud.sync_skins(skins)
	dress_pilots(0)
	game_settings.load_preferences()
	rules.ai_level = game_settings.difficulty
	arena.guide_enabled = game_settings.aim_guide
	arena.shake_scale = [0.0, 0.45, 1.0][game_settings.camera_feedback]
	feel.intensity = 1.0 if game_settings.effects_full else 0.6
	rules.assist_team = local_team if game_settings.aim_assist else -1
	hud.sync_game(game_settings)
	hud.difficulty_changed.connect(change_difficulty)
	hud.guide_changed.connect(change_guide)
	hud.sensitivity_changed.connect(change_sensitivity)
	hud.view_changed.connect(change_pc_view)
	hud.mouse_only_changed.connect(change_mouse_only)
	hud.feedback_changed.connect(change_feedback)
	hud.place_volume_changed.connect(change_place_volume)
	hud.effects_changed.connect(change_effects)
	hud.feel_tuning_requested.connect(open_feel_tuning)
	hud.fire_layout_changed.connect(change_fire_layout)
	hud.bosses_requested.connect(open_bosses)
	hud.tutorial_finished.connect(tutorial_done)
	hud.powers_opened.connect(maybe_shop_tutorial)
	hud.tutorials_reset.connect(func():
		game_settings.tutorial_lobby = false
		game_settings.tutorial_match = false
		game_settings.tutorial_shop = false
		save_game_settings()
		if mode == "menu":
			maybe_lobby_tutorial())
	hud.notice_shown.connect(func(_kind): play_tone("notify", 2.0))
	hud.story_boss_chosen.connect(start_story)
	hud.story_skip_chosen.connect(skip_story)
	hud.story_recap_requested.connect(func(hard): hud.play_story_talk(story_recap(hard)))
	hud.story_voice_db = linear_to_db(maxf(game_settings.sfx_volume, 0.0001))
	hud.story_haptics = game_settings.haptics
	sync_boss_skins()
	hud.sync_campaign(campaign)
	hud.level_selected.connect(func(index): with_intro(func(): return level_intro(index), func(): start_level(index)))
	marathon.load_record()
	hud.marathon_record = marathon.record
	ranked.load_progress()
	ranked_rng.randomize()
	hud.ranked = ranked
	hud.ranked_play_requested.connect(func(): with_intro(ranked_intro, start_ranked))
	hud.ranked_sound.connect(func(name: String):
		play_tone(String({"shatter": "blast", "assemble": "notify", "promoted": "goal", "demoted": "notify"}.get(name, "notify"))))
	hud.cosmetics_state = cosmetics
	hud.cosmetic_bought.connect(buy_cosmetic)
	hud.cosmetic_equipped.connect(equip_cosmetic)
	hud.marathon_requested.connect(func():
		marathon.start()
		with_intro(marathon_intro, begin_marathon_round))
	hud.next_level_requested.connect(func():
		if ranked_live():
			with_intro(ranked_intro, start_ranked)
		elif marathon_live():
			marathon.advance()
			with_intro(marathon_intro, begin_marathon_round)
		elif not story_run.is_empty():
			start_story(int(story_run.step) + 1, bool(story_run.hard))
		else:
			var next: int = Campaign.menu_level(level_index + 1)
			with_intro(func(): return level_intro(next), func(): start_level(next)))
	hud.home_requested.connect(func(): return_to_menu())
	hud.levels_requested.connect(func():
		if lan_duel():
			choose_again()
		elif not story_run.is_empty():
			hud.open_powers()
		else:
			show_levels())
	hud.menu_level_changed.connect(step_menu_level)
	menu_level = Campaign.menu_level(campaign.suggested_level())
	hud.sync_menu_level(menu_level)
	show_menu_preview()
	# First visit: a written tour of the lobby (not in automated runs without a screen).
	maybe_privacy_prompt()
	sync_privacy()
	get_tree().create_timer(1.2).timeout.connect(maybe_lobby_tutorial)
	hud.show_menu()
	get_window().focus_exited.connect(func(): hud.reset_touch(); mouse_firing = false)
	get_window().focus_exited.connect(pause_pve)
	get_window().focus_exited.connect(stop_haptics)
	multiplayer.peer_connected.connect(peer_connected)
	multiplayer.peer_disconnected.connect(peer_disconnected)
	multiplayer.connected_to_server.connect(joined_server)
	multiplayer.connection_failed.connect(func(): return_to_menu.call_deferred("Não foi possível ligar ao servidor online. Confirma a ligação à internet." if online_state != "" else "Não foi possível ligar. Confirma o IP e a rede."))
	multiplayer.server_disconnected.connect(func():
		if online_state == "ended":
			return
		return_to_menu.call_deferred("A ligação ao servidor online caiu." if online_state != "" else "O anfitrião saiu da partida."))
	build_audio()
	var scroll_gestures = preload("res://scripts/ui/ui_scroll.gd").new()
	scroll_gestures.name = "ScrollGestures"
	scroll_gestures.surface = func():
		# Topmost first: the shop can open over the story, both over the lobby. The
		# quick-play map strip was missing, so its list would not drag.
		for overlay in [hud.powers_overlay, hud.pause_overlay, hud.video_overlay, hud.bosses_overlay, hud.skins_overlay, hud.levels_overlay, hud.pvp_overlay]:
			if is_instance_valid(overlay) and overlay.visible: return overlay
		return hud.menu
	hud.add_child(scroll_gestures)
	arena.show()
	for arg in OS.get_cmdline_user_args():
		if arg == "--pve":
			start_pve()
		if arg == "--pvp-ai" or arg == "--colosseum":
			start_pvp_ai()
		if arg.begins_with("--capture="):
			capture_preview(arg.trim_prefix("--capture="))
	if training_arena >= 0:
		_start_training_arena.call_deferred()
	# De volta de outra cena: reabre o mapa de Voltara, onde se escolheu o modo.
	elif Engine.has_meta("voltara_volta"):
		open_bosses.call_deferred()

func use_loadouts(boss_kit: Array, boss_skin: int = 0, rival_ultimate: String = "") -> void:
	# Two bought powers plus the ultimate that comes with each pilot's skin. The local
	# pilot is not always team 0 — in PvP the guest plays team 1 — so the kits are placed
	# by side. Built the other way round, the guest walked in with the host's ultimate in
	# its keys and none of its own.
	var mine: Array = power_shop.loadout(String(Skins.CATALOG[worn_skin()].ultimate))
	# A station pilot has no skin to bring one, so its level names the ultimate instead.
	var theirs: Array = boss_kit + [rival_ultimate if rival_ultimate != "" else String(Skins.CATALOG[boss_skin].ultimate)]
	rules.loadouts = [mine, theirs] if local_team == 0 else [theirs, mine]
	credited_bricks = 0
	if PowerShop.START_WITH_ULTIMATE_FOR_TESTS:
		# Testing build: both sides walk in with the ultimate ready.
		charge_ultimates.call_deferred()

func charge_ultimates() -> void:
	for team in range(rules.powers.size()):
		var cost = rules.power_charge_cost(team, 2)
		if cost > 0:
			rules.powers[team].charge[2] = cost

## `boss`: who waits there (an arena's owner, in a quick match), with the kit he brings to the story and, by night, as season
## two left him; without one, the training BIT.
func start_pve(layout: Dictionary = {}, boss: int = -1, night: bool = false) -> void:
	close_menu_overlays()
	# Quick play opens on the tall arena, which fills a phone held upright instead of
	# sitting in a band across the middle of it. Campaign levels bring their own.
	if layout.is_empty():
		layout = Rules.tower_map()
	pve_paused = false
	close_network()
	mode = "pve"
	local_team = 0
	arena.set_view_team(local_team)
	network_status = ""
	leave_campaign(layout)
	var rival: int = story_rival(boss, night) if boss >= 0 else maxi(training_rival, 0)
	if boss >= 0:
		rules.ai_profile = quick_profile(boss)
		arena.angry = [false, night and boss != StoryScript.BIT]
	use_loadouts(Campaign.boss_kit(story_kit_level(boss)) if boss > StoryScript.BIT else ["blast", "rapid"], rival)
	rules.reset_match()
	dress_pilots(local_team)
	if boss >= 0:
		arena.set_skin(1, rival, false)
		hud.team_hues = arena.unit_hues
	# Compile what the match can draw during the countdown, not at its first shot.
	arena.warm_shaders.call_deferred()
	hud.show_game(mode, local_team)
	sync_assist()
	music.play_skin(skins.selected)
	# The first quick match on this device walks through the game, the match on hold.
	if not rules.squad and not game_settings.tutorial_match and level_index < 0 and tutorials_allowed():
		pve_paused = true
		hud.start_tutorial.call_deferred("match")

## JOGO RÁPIDO: with no arena named, one of the twelve drawn at random (Campaign.next_arena); with one, that one. `night`:
## season two's, dark and lit by its robot's neon. The rival is always the robot whose arena it is.
func play_quick(place: String, night: bool = false) -> void:
	var where: String = place if Campaign.ARENAS.has(place) else Campaign.next_arena()
	var boss: int = Campaign.owner_of(where)
	var neon: String = neon_at(boss) if night else ""
	with_intro(func(): return quick_intro(where, night), func():
		start_pve(Campaign.quick_map(where, neon), boss, night)
		quick_boss = boss
		quick_place = "" if where != place else place
		quick_night = night
		quick_live = true)

# The quick match being played: where it was asked for ("" = drawn), so another one is drawn again or stays there.
var quick_live := false
var quick_place := ""
var quick_night := false
var quick_boss := 0

## How strong an arena's owner is in a quick match: as in the story, shifted by the difficulty in the options.
func quick_profile(boss: int) -> Dictionary:
	return Campaign.ai_profile(story_ai_level(maxi(0, StoryScript.ORDER.find(boss))), game_settings.difficulty)

func start_pvp_ai() -> void:
	start_pve(Rules.pvp_map())

func start_squad(watch: bool = true) -> void:
	# 3 contra 3: the squad arena. It left the game (nothing in the menus opens it); the capture tools still
	# do. `watch`: the six robots play each other and the player
	# watches; otherwise the player is the blue leader, with two AI wingmen against three.
	start_pve(Rules.squad_map())
	hud.spectating = watch
	# Every new match the AI plays other robots: the eleven with an ultimate, shuffled, each
	# with its own ultimate and two abilities drawn at random.
	var cast: Array = range(1, 12)
	cast.shuffle()
	var draw = func(skin: int) -> Array:
		var pool: Array = SQUAD_ABILITIES.duplicate()
		pool.shuffle()
		return [pool[0], pool[1], String(Skins.CATALOG[skin].ultimate)]
	arena.set_skin(1, cast[0])
	rules.loadouts[1] = draw.call(cast[0])
	if watch:
		arena.set_skin(0, cast[1])
		rules.loadouts[0] = draw.call(cast[1])
		arena.guide_enabled = false
	var kits: Array = []
	for index in range(2, 6):
		arena.set_pilot_skin(index, cast[index])
		kits.append(draw.call(cast[index]))
		rules.players[index].kit = kits.back()
	rules.squad_kits = kits
	hud.team_skins = arena.unit_skins

# What the AI's robots may take into a 3 v 3 match besides their ultimate.
const SQUAD_ABILITIES = ["blast", "rapid", "air", "laser", "pierce", "sniper", "cluster", "ricochet", "mortar", "drain", "emp", "walls", "mirror", "weld", "freeze", "stun", "thorns", "dome", "drone", "immune", "magnet", "rebuild", "sponge", "ghost", "acid", "echo"]

func start_level(index: int) -> void:
	story_run = {}
	arena.angry = [false, false]
	close_menu_overlays()
	if not campaign.is_unlocked(index):
		return
	var level: Dictionary = Campaign.LEVELS[index]
	pve_paused = false
	close_network()
	mode = "pve"
	local_team = 0
	arena.set_view_team(local_team)
	network_status = ""
	level_index = index
	menu_level = Campaign.menu_level(index)
	hud.sync_menu_level(index)
	use_map(level.map)
	rules.ai_profile = Campaign.ai_profile(index, game_settings.difficulty)
	use_loadouts(Campaign.boss_kit(index), level.boss, Campaign.level_ultimate(index))
	rules.reset_match()
	dress_pilots(local_team)
	# The boss wears its own skin and its own bricks, in the colours they were drawn in. A
	# station pilot has none: it flies the standard hull in the rival's colour, which is how
	# you know at a glance that there is no skin to win here.
	arena.set_skin(1, level.boss, Campaign.is_minor(index), Campaign.level_hue(index))
	hud.team_hues = arena.unit_hues
	var rival_name: String = tr(String(level.name)).to_upper() if Campaign.is_minor(index) else String(Skins.CATALOG[level.boss].name)
	hud.level_info = {"number": Campaign.menu_levels().find(Campaign.menu_level(index)) + 1, "name": tr(String(level.name)), "challenge": tr(String(level.challenge)), "boss_name": rival_name, "has_next": index + 1 < Campaign.LEVELS.size()}
	hud.level_result = ""
	hud.level_skin = ""
	# Compile what the match can draw during the countdown, not at its first shot.
	arena.warm_shaders.call_deferred()
	hud.show_game(mode, local_team)
	sync_assist()
	# The theme follows whoever is on the other side, station pilot or boss, so ten matches
	# in a row do not share one tune. A station hull is numbered past the catalogue, so the
	# level names its theme instead - left to the hull number they all fell through to the
	# last track in the list, which is the final boss's.
	if Campaign.is_minor(index):
		music.play_bot(Campaign.level_music(index))
	else:
		music.play_skin(Campaign.level_music(index))

# --- MARATONA -------------------------------------------------------------------------

func marathon_live() -> bool:
	# The HUD's level card says which run is on screen; any other mode replaces it.
	return bool(hud.level_info.get("marathon", false))

func marathon_pick_player_skin() -> int:
	var pool: Array = []
	for i in range(Skins.CATALOG.size()):
		if skins.is_unlocked(i):
			pool.append(i)
	if pool.is_empty():
		return 0
	return int(pool[randi() % pool.size()])

func start_marathon() -> void:
	marathon.start()
	begin_marathon_round()

func begin_marathon_round() -> void:
	var boss: int = marathon.rival()
	var index: int = Marathon.level_of(boss)
	var level: Dictionary = Campaign.LEVELS[index]
	story_run = {}
	arena.angry = [false, false]
	close_menu_overlays()
	pve_paused = false
	close_network()
	mode = "pve"
	local_team = 0
	arena.set_view_team(local_team)
	network_status = ""
	level_index = -1
	use_map(level.map)
	rules.ai_profile = marathon.ai_profile(game_settings.difficulty)

	# 1. Player: sorteio aleatório de personagem desbloqueado (incluindo skins neon)
	marathon_current_player_skin = marathon_next_skin if marathon_next_skin >= 0 else marathon_pick_player_skin()
	marathon_next_skin = -1

	# 2. Player: sorteio aleatório de poderes (2 habilidades + ultimate)
	var player_kit: Array = marathon.kit()
	var player_ult: String = String(Skins.CATALOG[marathon_current_player_skin].ultimate)
	if player_ult == "":
		player_ult = marathon.random_ultimate()
	var player_loadout: Array = [player_kit[0], player_kit[1], player_ult]

	# 3. Adversário: sorteio aleatório de poderes (2 habilidades + ultimate)
	var rival_kit: Array = marathon.kit()
	var rival_ult: String = String(Skins.CATALOG[boss].ultimate)
	if rival_ult == "" or randf() < 0.4:
		rival_ult = marathon.random_ultimate()
	var rival_loadout: Array = [rival_kit[0], rival_kit[1], rival_ult]

	rules.loadouts = [player_loadout, rival_loadout] if local_team == 0 else [rival_loadout, player_loadout]
	credited_bricks = 0

	rules.reset_match()
	hud.level_info = {"number": marathon.round_number, "name": tr(String(level.name)), "challenge": "", "boss_name": String(Skins.CATALOG[boss].name),
		"has_next": true, "marathon": true, "record": marathon.record, "wins": marathon.wins}
	dress_pilots(local_team)
	arena.set_skin(1, boss, false)
	hud.team_hues = arena.unit_hues
	hud.level_result = ""
	hud.level_skin = ""
	hud.level_opened = false
	# A new round is always noticed as a new match, however quickly it follows the last.
	last_phase = ""
	arena.warm_shaders.call_deferred()
	hud.show_game(mode, local_team)
	sync_assist()
	music.play_skin(Skins.base_of(boss))

## RANQUEADA: 1v1 no jogo original contra um bot do teu escalão (mais difícil a cada divisão), com
## o teu robô e os teus poderes; o rival, a arena dele e os seus dois poderes saem ao acaso.
func ranked_live() -> bool:
	return bool(hud.level_info.get("ranked", false))

func ranked_intro() -> Dictionary:
	ranked_rival = ranked.rival(worn_skin(), ranked_rng)
	var level: Dictionary = Campaign.LEVELS[Marathon.level_of(ranked_rival)]
	return {"you": worn_skin(), "rival": ranked_rival, "world": ArenaTheme.id_for(level.map), "title": tr("RANQUEADA"), "line": ranked.title()}

func start_ranked() -> void:
	var boss: int = ranked_rival if ranked_rival >= 0 else ranked.rival(worn_skin(), ranked_rng)
	ranked_rival = -1
	var level: Dictionary = Campaign.LEVELS[Marathon.level_of(boss)]
	story_run = {}
	arena.angry = [false, false]
	close_menu_overlays()
	pve_paused = false
	close_network()
	mode = "pve"
	local_team = 0
	arena.set_view_team(local_team)
	network_status = ""
	level_index = -1
	use_map(level.map)
	rules.ai_profile = ranked.ai_profile()
	use_loadouts(marathon.kit(ranked_rng), boss)
	rules.reset_match()
	hud.level_info = {"number": ranked.wins + ranked.losses + 1, "name": tr(String(level.name)), "challenge": "",
		"boss_name": String(Skins.CATALOG[boss].name), "has_next": true, "ranked": true, "rank_title": ranked.title(),
		"bot": int(round(ranked.difficulty() * 100.0))}
	dress_pilots(local_team)
	arena.set_skin(1, boss, false)
	hud.team_hues = arena.unit_hues
	hud.level_result = ""
	hud.level_skin = ""
	hud.level_opened = false
	last_phase = ""
	arena.warm_shaders.call_deferred()
	hud.show_game(mode, local_team)
	sync_assist()
	music.play_skin(Skins.base_of(boss))

func finish_ranked() -> void:
	var won: bool = rules.winner == local_team
	var change: Dictionary = ranked.record(won)
	ranked.save_progress()
	hud.level_result = "won" if won else "lost"
	hud.level_info["rank_title"] = ranked.title()
	hud.level_info["rank_event"] = hud.rank_event_text(change)
	hud.show_rank_change(change)

func finish_marathon() -> void:
	var won = rules.winner == local_team
	var beaten = marathon.finish(won)
	hud.marathon_record = marathon.record
	hud.level_info["wins"] = marathon.wins
	hud.level_info["record"] = marathon.record
	hud.level_info["new_record"] = beaten
	hud.level_result = "won" if won else "lost"
	if not won:
		marathon_current_player_skin = -1
	# Fifteen in a row earns the gold paint.
	if marathon.wins >= 15 and cosmetics.award("ouro"):
		save_cosmetics()
		hud.announce_look(tr("Pintura Ouro"), "e6b53c")

func leave_campaign(layout: Dictionary = {}) -> void:
	story_run = {}
	quick_live = false
	arena.angry = [false, false]
	level_index = -1
	marathon_current_player_skin = -1
	rules.ai_profile = {}
	hud.level_info = {}
	hud.level_result = ""
	hud.level_skin = ""
	use_map(layout if not layout.is_empty() else Rules.default_map())

func step_menu_level(step: int) -> void:
	var visible = Campaign.menu_levels()
	var chosen: int = visible[clampi(visible.find(menu_level) + step, 0, visible.size() - 1)]
	if chosen == menu_level:
		return
	menu_level = chosen
	hud.sync_menu_level(menu_level)
	# The name updates at once; the arena follows once the thumb settles.
	menu_preview_timer = 0.18

func show_menu_preview() -> void:
	var level: Dictionary = Campaign.LEVELS[menu_level]
	use_map(level.map)
	dress_pilots(0)
	show_menu_boss()
	refresh_showroom()

func refresh_showroom() -> void:
	# The lobby's stage: your pilot on the pedestal, the chosen level's boss behind, in its
	# team colour alone until it has been beaten.
	var level: Dictionary = Campaign.LEVELS[menu_level]
	var boss: int = int(level.boss)
	var beaten: bool = boss < Skins.CATALOG.size() and skins.is_unlocked(boss)
	arena.show_showroom(skins.selected, boss, not beaten, cosmetics.palette_for(skins.selected))

func show_menu_boss() -> void:
	# The previewed rival is shown in its own colours, like it fights: a boss in its skin's
	# palette, a station pilot in the colour its level gives it.
	var boss: int = Campaign.LEVELS[menu_level].boss
	arena.set_skin(1, boss, Campaign.is_minor(menu_level), Campaign.level_hue(menu_level))
	hud.team_hues = arena.unit_hues

func sync_boss_skins() -> void:
	# Levels won before boss skins existed still award their skins.
	var changed = false
	for index in campaign.completed:
		# A station pilot has no skin to award: its hull is numbered past the catalogue.
		if Campaign.is_minor(index):
			continue
		changed = skins.defeat(Campaign.LEVELS[index].boss) or changed
	if changed:
		save_skins()
		hud.sync_skins(skins)

func use_map(layout: Dictionary) -> void:
	# Swap the rules layout and rebuild the stadium only when the map really changes: the same
	# arena in the light and corrupted are two, and so are two layouts played in one arena.
	if rules.map.get("id", "") != layout.get("id", "") or rules.map.get("bricks", "") != layout.get("bricks", ""):
		rules.set_map(layout)
	if ["id", "bricks", "corrupted"].all(func(key): return arena.map.get(key, "") == layout.get(key, "")):
		return
	var old = arena
	old.get_parent().remove_child(old)
	old.queue_free()
	arena = ArenaView.new()
	seat_arena()
	# The world is dressed for the chosen profile (richer on the nicer ones).
	arena.quality_level = video.effective_quality()
	arena.build(layout)
	# A new stadium starts on team 0's side. The PvP guest joins on the PvP map, which
	# rebuilds the stadium after its seat was turned round: without this the guest saw its
	# own pilot at the top of the screen.
	arena.set_view_team(local_team if mode == "client" else 0)
	video.apply(get_viewport(), arena)
	hud.smooth = video.smooth_hud
	hud.queue_redraw()
	arena.guide_enabled = game_settings.aim_guide
	arena.shake_scale = [0.0, 0.45, 1.0][game_settings.camera_feedback]
	hud.arena_view = arena
	hud.team_skins = arena.unit_skins
	hud.team_tints = arena.unit_tints
	hud.arena_aspect = arena.view_aspect()
	hud.layout()

# --------------------------------------------------------------------------------------
# Modo história: a história do BIT (StoryScript). Onze adversários por ordem, com conversas antes
# e depois de cada partida. Em NORMAL jogas com o BIT (e com o BIT DE ELITE na final) e vencer um
# chefe dá a sua skin; o HÉLIO ensina-te o RAIO DE ELITE ganhes ou percas. O DIFÍCIL abre depois
# do NORMAL: os chefes vestem as skins difíceis, e é essa que ganhas.
var story_run: Dictionary = {}

func story_bosses(hard: bool = false) -> Array:
	# NORMAL is the first Taça; DIFÍCIL is the second season, in its own order.
	return (StoryScript.ORDER_HARD if hard else StoryScript.ORDER).duplicate()

func campaign_level_of(boss: int) -> int:
	for i in range(Campaign.LEVELS.size()):
		if not Campaign.is_minor(i) and int(Campaign.LEVELS[i].boss) == boss:
			return i
	return Campaign.LEVELS.size() - 1

func story_level_of(boss: int, hard: bool = false) -> int:
	# Season two opens with MAGNUS loose in the city: the city arena.
	if hard and boss == StoryScript.MAGNUS:
		return campaign_level_of(StoryScript.ROSCA)
	# The arena: each boss plays at home. MAGNUS, ECLIPSE's henchman, guards the last Eclipse
	# outpost; his kit is still the champion's (see story_kit_level).
	return Campaign.home_of(boss)

# Two robots have no corrupted skin to take a neon from: MAGNUS's is the violet of his magnet; BIT's, the blue of his screen.
const OWN_NEON := {StoryScript.MAGNUS: "a76bff", StoryScript.BIT: "3f8cff"}

func neon_at(boss: int) -> String:
	return String(OWN_NEON[boss]) if OWN_NEON.has(boss) else Cenario.neon_of(Skins.hard_of_boss(boss))

func story_map(boss: int, hard: bool) -> Dictionary:
	# Season two plays each rival's own court, corrupted: in the dark and lit by its neon. MAGNUS is loose in the city, so
	# he fights on the roof of the tower, over its lights.
	var layout: Dictionary = Campaign.LEVELS[story_level_of(boss, hard)].map.duplicate(true)
	if hard and boss == StoryScript.MAGNUS:
		var roof: Dictionary = Campaign.LEVELS[campaign_level_of(StoryScript.FAISCA)].map
		layout.id = roof.id
		layout.outline = roof.outline
	if hard:
		layout["corrupted"] = neon_at(boss)
	return layout

func story_place(boss: int, hard: bool) -> String:
	if hard and boss == StoryScript.MAGNUS:
		return String(ArenaTheme.theme("cidade_negra").name)
	return story_arena_name(boss)

func story_kit_level(boss: int) -> int:
	return Campaign.LEVELS.size() - 1 if boss == StoryScript.MAGNUS else campaign_level_of(boss)

func story_ai_level(step: int) -> int:
	# The rivals grow stronger step by step: the pace of the campaign level of the same tier.
	for i in range(Campaign.LEVELS.size()):
		if not Campaign.is_minor(i) and int(Campaign.LEVELS[i].tier) == step:
			return i
	return Campaign.LEVELS.size() - 1

func story_pilot(boss: int, hard: bool) -> int:
	# The story is BIT's: he plays as BIT until HÉLIO teaches him the RAIO DE ELITE, and faces
	# ECLIPSE as BIT DE ELITE; in DIFÍCIL he is BIT DE ELITE throughout. The other skins are
	# for the other modes.
	return StoryScript.BIT_ELITE if hard or boss == StoryScript.FINAL else StoryScript.BIT

func worn_skin() -> int:
	if marathon_live() and marathon_current_player_skin >= 0:
		return marathon_current_player_skin
	return story_pilot(int(story_run.boss), bool(story_run.hard)) if not story_run.is_empty() else skins.selected

func story_prize(boss: int, hard: bool) -> int:
	return Skins.hard_of_boss(boss) if hard else boss

func story_rival(boss: int, hard: bool) -> int:
	# The skin the rival fights in: its prize, except season two's MAGNUS, who wrecks the city
	# in his usual skin; MAGNUS IMPERADOR, his true form, is the twist once BIT frees him.
	if hard and boss == StoryScript.MAGNUS:
		return boss
	return story_prize(boss, hard)

func story_key(boss: int, hard: bool) -> String:
	return ("h%d" if hard else "n%d") % boss

func story_beaten(boss: int, hard: bool) -> bool:
	return skins.story_won.has(story_key(boss, hard)) or skins.defeated.has(story_prize(boss, hard))

func story_passed(boss: int, hard: bool) -> bool:
	# HÉLIO's match moves the story on even when he wins it.
	return story_beaten(boss, hard) or (not hard and boss == StoryScript.TEACHER and skins.story_won.has("p%d" % boss))

func story_hard_open() -> bool:
	# DIFÍCIL only opens once the whole NORMAL story is done (the LAB build opens it to test).
	return skins.unlock_all or story_bosses().all(func(boss): return story_passed(boss, false))

func story_entries(hard: bool) -> Array:
	var order = story_bosses(hard)
	var list: Array = []
	var reachable = not hard or story_hard_open()
	for step in range(order.size()):
		var boss: int = order[step]
		var wear = story_prize(boss, hard) if story_beaten(boss, hard) else story_rival(boss, hard)
		list.append({"arena":story_place(boss, hard), "name": String(Skins.CATALOG[wear].name), "skin": wear, "beaten": story_beaten(boss, hard),
			"passed": story_passed(boss, hard),
			# The LAB build opens every fight, so any of them can be jumped to for testing.
			"open": reachable and (skins.unlock_all or step == 0 or story_passed(order[step - 1], hard) or story_passed(boss, hard))})
	if not hard:
		for e in side_episodes():
			var done = skins.story_won.has("f" + String(e.id))
			list.append({"filler":not e.has("rule"), "city":e.has("rule"), "name":e.title, "skin":e.members.back(), "beaten":done,
				"passed":done, "open":side_open(e), "band":e.band, "after":e.after})
	return list

func story_arena_name(boss: int) -> String:
	return String(Campaign.LEVELS[story_level_of(boss)].name)

func story_trained() -> bool:
	return skins.story_won.has("treino") or story_beaten(StoryScript.ORDER[0], false)

func story_recap(hard: bool = false) -> Array:
	# Every conversation of the story in order, without the matches: up to where the player
	# has got (the whole story in the LAB build, or once it is finished). DIFÍCIL tells
	# season two.
	if hard:
		return story_recap_hard()
	var lines: Array = StoryScript.INTRO.duplicate()
	if not (skins.unlock_all or story_trained()):
		lines.append([StoryScript.NARRADOR, "Continua no Modo história: o treino com a BATIDA é já a seguir."])
		return lines
	lines += StoryScript.TRAINING_LOST + StoryScript.TRAINING_AFTER + StoryScript.OPENING
	var order = story_bosses()
	for step in range(order.size()):
		var boss: int = order[step]
		var reached = skins.unlock_all or step == 0 or story_passed(order[step - 1], false)
		if not reached:
			break
		if step > 0:
			lines.append(StoryScript.round_card(step, boss, story_arena_name(boss)))
		lines += StoryScript.lines(boss, "before")
		if boss == StoryScript.TEACHER and (skins.unlock_all or story_passed(boss, false)):
			lines += StoryScript.lines(boss, "won" if story_beaten(boss, false) else "lost")
			lines += StoryScript.lines(boss, "teach")
		elif skins.unlock_all or story_beaten(boss, false):
			lines += StoryScript.lines(boss, "won")
		else:
			lines.append([StoryScript.NARRADOR, tr("Continua no Modo história: vence o %s para veres o resto.") % StoryScript.speaker_name(boss)])
			break
	return lines

func story_recap_hard() -> Array:
	# Season two, as it is told in DIFÍCIL: the city, then each corrupted friend in turn.
	if not story_hard_open():
		return [[StoryScript.NARRADOR, "A segunda temporada abre no DIFÍCIL depois de acabares a história no NORMAL."]]
	var lines: Array = []
	var order = story_bosses(true)
	for step in range(order.size()):
		var boss: int = order[step]
		var reached = skins.unlock_all or step == 0 or story_passed(order[step - 1], true)
		if not reached:
			break
		if step == 0:
			lines += StoryScript.S2_INTRO
		else:
			lines.append(StoryScript.round_card(step, boss, story_place(boss, true), "arena_s2_%d" % boss))
		lines += StoryScript.hard_lines(boss, "before")
		if skins.unlock_all or story_beaten(boss, true):
			lines += StoryScript.S2_AFTER_MAGNUS if boss == StoryScript.MAGNUS else StoryScript.hard_lines(boss, "won")
		else:
			lines.append([StoryScript.NARRADOR, tr("Continua no Modo história DIFÍCIL: vence o %s para veres o resto.") % StoryScript.speaker_name(boss)])
			break
	return lines

# The reader uses the existing recap so story outcomes match the regular game.
# Each map pin can own several chapters, e.g. the prologue and the first round.
func reading_chapters(hard: bool) -> Array:
	var chapters: Array = []
	var step = 0
	for line in story_recap(hard):
		if line[0] == StoryScript.SCENE:
			step = line[2].get("round_index", step)
			# A scripted title immediately after a round card supersedes it.
			if not chapters.is_empty() and chapters.back().lines.size() == 1:
				chapters.pop_back()
			chapters.append({"step": step, "lines": []})
		chapters.back().lines.append(line)
	return chapters

func open_bosses() -> void:
	if hud.map_loading:
		return
	if hud.map_needs_loading():
		await hud.load_map()
	hud.story_can_skip = skins.unlock_all
	var entries = {"normal": story_entries(false), "hard": story_entries(true), "hard_open": story_hard_open()}
	if hud.story_lab:
		entries.chapters = [reading_chapters(false), reading_chapters(true)]
		entries.episodes = side_episodes()
	hud.open_bosses(entries)

## The side episodes and the city's contracts: all of them are fought against fillers, so they are out while those are
## (Skins.in_game).
func side_episodes() -> Array:
	return (StoryScript.FILLERS + StoryScript.city_episodes()).filter(func(e): return e.members.all(func(i): return i < Skins.in_game))

func side_open(e: Dictionary) -> bool:
	if skins.unlock_all:
		return true
	if not story_passed(e.after, false):
		return false
	var previous := ""
	for item in side_episodes():
		if item.id == e.id:
			return previous.is_empty() or skins.story_won.has(previous)
		if item.band == e.band:
			previous = "f" + String(item.id)
	return false

func start_filler(step: int, talk: bool = true) -> void:
	var index = step - story_bosses().size()
	var episodes = side_episodes()
	if index < 0 or index >= episodes.size() or not side_open(episodes[index]):
		return
	var e: Dictionary = episodes[index]
	if not talk:
		begin_filler(step, e)
		return
	var lines = StoryScript.episode_lines(e, "intro")
	var vs = StoryScript.versus(StoryScript.BIT, e.members[0], -1, 0, tr(e.title), false, String(lines[0][2].bg))
	vs[2].round = tr("MISSÃO") if e.has("rule") else tr("FILLER")
	hud.play_story_talk(lines + [vs], begin_filler.bind(step, e))

func begin_filler(step: int, e: Dictionary) -> void:
	close_menu_overlays()
	pve_paused = false
	close_network()
	mode = "pve"
	local_team = 0
	arena.set_view_team(local_team)
	network_status = ""
	level_index = story_level_of(e.after, false)
	var layout = story_map(e.after, false)
	if e.band in ["eclipse", "salvo"]:
		layout.id = "story_ferro_velho_" + str(e.after)
		layout["world"] = "ferro_velho"
	use_map(layout)
	story_run = {"step":step, "boss":StoryScript.BIT, "hard":false, "episode":e, "relay":false}
	arena.angry = [false, false]
	rules.ai_profile = Campaign.ai_profile(level_index, 1)
	use_loadouts(Campaign.boss_kit(story_kit_level(e.after)), e.members[0])
	rules.reset_match()
	dress_pilots(0)
	if e.has("rule"):
		apply_mission(e)
	arena.set_skin(1, e.members[0], false)
	hud.team_hues = arena.unit_hues
	var names: Array = e.members.map(func(i): return Skins.CATALOG[i].name)
	hud.level_info = {"number":step + 1 - story_bosses().size(), "name":tr("FILLER") + " · " + tr(e.title),
		"challenge":tr("Vence para ganhar a skin %s.") % " + ".join(names),
		"boss_name":names[0], "has_next":false, "story":true}
	if e.has("rule"):
		hud.level_info.name = tr("MISSÃO") + " · " + e.title
		hud.level_info.challenge = e.objective
	hud.level_result = ""
	hud.level_skin = ""
	arena.warm_shaders.call_deferred()
	hud.show_game(mode, local_team)
	sync_assist()
	music.play_skin(Skins.base_of(e.members[0]))

func apply_mission(e: Dictionary) -> void:
	match int(e.rule):
		1, 4:
			var team = 1 if e.rule == 1 else 0
			var count: int = e.value
			for brick in rules.bricks:
				if brick.team == team and count > 0:
					if team == 1:
						brick.hp += 1
					else:
						brick.hp = 0
						brick.alive = false
					count -= 1
		3:
			rules.powers[1].charge[2] = e.value
		5:
			rules.loadouts[0] = ["", "", ""]
		6:
			rules.powers[1].mirror_time = float(e.value)

func step_filler() -> void:
	var e: Dictionary = story_run.episode
	if e.has("rule"):
		if rules.phase == "countdown" and story_run.get("round", 0) != rules.scores[0] + rules.scores[1]:
			story_run.round = rules.scores[0] + rules.scores[1]
			apply_mission(e)
		if e.rule == 0:
			hud.level_info.challenge = tr("Vence em %d s.") % maxi(0, ceili(e.value - rules.match_clock))
		if (e.rule == 0 and rules.match_clock > e.value) or (e.rule == 2 and rules.scores[1] > 0):
			rules.winner = 1
			rules.phase = "finished"
			rules.timer = 2.2
	if e.members.size() > 1 and not story_run.relay and rules.scores[0] == 1:
		story_run.relay = true
		var second: int = e.members[1]
		rules.loadouts[1][2] = Skins.CATALOG[second].ultimate
		arena.set_skin(1, second, false)
		hud.level_info.boss_name = Skins.CATALOG[second].name

func finish_filler() -> void:
	var e: Dictionary = story_run.episode
	var won: bool = rules.winner == local_team
	var unlocked: Array = award_episode(e) if won else []
	hud.level_skin = " + ".join(unlocked)
	hud.level_result = "won" if won else "lost"
	hud.level_opened = false
	var next = int(story_run.step) + 1 - story_bosses().size()
	var episodes = side_episodes()
	hud.level_info.has_next = won and next < episodes.size() and episodes[next].band == e.band
	var run = story_run
	var prizes = e.members.duplicate() if not unlocked.is_empty() else []
	get_tree().create_timer(1.6).timeout.connect(func():
		if mode == "pve" and is_same(story_run, run):
			hud.play_story_talk(StoryScript.episode_lines(e, "won" if won else "lost"), func():
				story_to_map(int(run.step), false, not won)
				if not prizes.is_empty():
					hud.show_relics.call_deferred(prizes)))

## Regista a vitória numa missão e devolve os robôs que se ganharam.
func award_episode(e: Dictionary) -> Array:
	var key = "f" + String(e.id)
	var unlocked: Array = []
	if not skins.story_won.has(key):
		skins.story_won.append(key)
	for skin in e.members:
		if skins.defeat(skin):
			unlocked.append(Skins.CATALOG[skin].name)
	save_skins()
	hud.sync_skins(skins)
	if not unlocked.is_empty():
		hud.announce_unlock(unlocked)
	return unlocked

func start_story(step: int, hard: bool, talk: bool = true) -> void:
	var order = story_bosses(hard)
	if not hard and step >= order.size():
		start_filler(step, talk)
		return
	if step < 0 or step >= order.size():
		return_to_menu()
		return
	if hard and not story_hard_open():
		return
	var boss: int = order[step]
	if not hard and step == 0 and not story_trained():
		# A new story: chapters 1 to 3 (the fine, the call, the way to training), then the
		# training match with BATIDA, which is the game's tutorial.
		hud.play_story_talk(StoryScript.INTRO + [StoryScript.versus(StoryScript.BIT, StoryScript.BATIDA, -1, 0, "Circuito Aurora", false, "treino")], begin_training)
		return
	if talk:
		# The fight card closes every talk; the match begins when the talk ends (or is skipped).
		var card = StoryScript.versus(story_pilot(boss, true), story_rival(boss, true), step, order.size(), story_place(boss, true), true, "arena_s2_%d" % boss) if hard \
			else StoryScript.versus(story_pilot(boss, false), boss, step, order.size(), story_arena_name(boss), false, "arena_%d" % boss)
		hud.play_story_talk(story_before(step, hard) + [card], func(): begin_story(step, hard))
		return
	begin_story(step, hard)

## A BD de antes da batalha: na Temporada 1, o cartão da ronda (ou a abertura da taça) e as falas
## do rival; na Temporada 2, a cidade atacada antes do MAGNUS e as falas de cada amigo corrompido.
func story_before(step: int, hard: bool) -> Array:
	var boss: int = story_bosses(hard)[step]
	var first: bool = step == 0 and not story_beaten(boss, hard)
	var lines: Array = []
	if hard:
		lines += StoryScript.S2_INTRO if first else [StoryScript.round_card(step, boss, story_place(boss, true), "arena_s2_%d" % boss)]
		return lines + StoryScript.hard_lines(boss, "before")
	lines += StoryScript.OPENING if first else [StoryScript.round_card(step, boss, story_arena_name(boss))]
	return lines + StoryScript.lines(boss, "before")

## A BD de depois da batalha: a luta e o que se segue (ou as falas da derrota).
func story_after(step: int, hard: bool, won: bool) -> Array:
	var boss: int = story_bosses(hard)[step]
	var card = StoryScript.round_card(step, boss, story_place(boss, true), "arena_s2_%d" % boss) if hard else StoryScript.round_card(step, boss, story_arena_name(boss))
	card[2]["quiet"] = true
	var lines: Array = [card]
	if hard:
		return lines + (StoryScript.S2_AFTER_MAGNUS if won and boss == StoryScript.MAGNUS else StoryScript.hard_lines(boss, "won" if won else "lost"))
	lines += StoryScript.lines(boss, "won" if won else "lost")
	if boss == StoryScript.TEACHER:
		lines += StoryScript.lines(boss, "teach")
	return lines

## Regista o resultado de uma batalha da História e devolve os robôs que se ganharam.
func story_award(boss: int, hard: bool, won: bool) -> Array:
	var unlocked: Array = []
	var prize = story_prize(boss, hard)
	if won:
		if not skins.story_won.has(story_key(boss, hard)):
			skins.story_won.append(story_key(boss, hard))
			save_skins()
		if skins.defeat(prize):
			unlocked.append(Skins.CATALOG[prize].name)
	if boss == StoryScript.TEACHER and not hard:
		# Win or lose, HÉLIO teaches BIT the RAIO DE ELITE: BIT DE ELITE is his from now on.
		if not skins.story_won.has("p%d" % boss):
			skins.story_won.append("p%d" % boss)
		if skins.defeat(StoryScript.BIT_ELITE):
			unlocked.append(Skins.CATALOG[StoryScript.BIT_ELITE].name)
		save_skins()
	if not unlocked.is_empty():
		save_skins()
		hud.sync_skins(skins)
		hud.announce_unlock(unlocked)
	return unlocked

## Depois da batalha: a BD e, no fim dela, de volta ao mapa, no passo seguinte da linha do tempo
## (ou no mesmo, para tentar outra vez).
func story_outro(lines: Array, step: int, hard: bool, moved: bool) -> void:
	var next: int = mini(step + int(moved), story_bosses(hard).size() - 1)
	if lines.size() > 1:
		hud.play_story_talk(lines, story_to_map.bind(next, hard, not moved))
	else:
		story_to_map(next, hard, not moved)

func story_to_map(step: int, hard: bool, retry: bool = false) -> void:
	var at: Dictionary = Engine.get_meta("voltara_volta", {})
	at.merge({"hard": hard, "lens": "historia", "step": step, "retry": retry}, true)
	Engine.set_meta("voltara_volta", at)
	if mode == "menu":
		open_bosses()
	else:
		return_to_menu()

## No LAB pode saltar-se a batalha: conta como vitória e a BD corre inteira (o antes, a luta e o
## depois).
func skip_story(step: int, hard: bool) -> void:
	if not skins.unlock_all:
		return
	var order = story_bosses(hard)
	if step >= order.size():
		var e: Dictionary = side_episodes()[step - order.size()]
		hud.play_story_talk(StoryScript.episode_lines(e, "intro") + StoryScript.episode_lines(e, "won"), func():
			award_episode(e)
			story_to_map(step, false))
		return
	var lines: Array = []
	if not hard and step == 0 and not story_trained():
		lines += StoryScript.INTRO + StoryScript.TRAINING_WON + StoryScript.TRAINING_AFTER
	lines += story_before(step, hard) + story_after(step, hard, true)
	hud.play_story_talk(lines, func():
		if not story_trained():
			skins.story_won.append("treino")
		story_award(order[step], hard, true)
		story_to_map(mini(step + 1, order.size() - 1), hard))

func begin_training() -> void:
	# Chapter 3: a friendly match with BATIDA at the training arena, the written tutorial
	# walking through it. She keeps her ultimate to herself and goes easy.
	var index = 0
	close_menu_overlays()
	pve_paused = false
	close_network()
	mode = "pve"
	local_team = 0
	arena.set_view_team(local_team)
	network_status = ""
	level_index = index
	use_map(Campaign.LEVELS[index].map)
	story_run = {"step": -1, "hard": false, "boss": StoryScript.BATIDA, "training": true}
	arena.angry = [false, false]
	rules.ai_profile = Campaign.ai_profile(0, 0)
	use_loadouts(Campaign.boss_kit(index), StoryScript.BATIDA)
	rules.loadouts[1 - local_team][2] = ""
	rules.reset_match()
	dress_pilots(local_team)
	arena.set_skin(1, StoryScript.BATIDA, false)
	hud.team_hues = arena.unit_hues
	hud.level_info = {"number": 0, "name": tr("TREINO · ") + String(Campaign.LEVELS[index].name),
		"challenge": "Treino com a BATIDA: aprende a jogar.", "boss_name": "BATIDA", "has_next": true, "story": true}
	hud.level_result = ""
	hud.level_skin = ""
	arena.warm_shaders.call_deferred()
	hud.show_game(mode, local_team)
	sync_assist()
	music.play_skin(StoryScript.BATIDA)
	# The written tutorial of a first match, over the paused court.
	pve_paused = true
	hud.start_tutorial.call_deferred("match")

func finish_training() -> void:
	var won = rules.winner == local_team
	if not skins.story_won.has("treino"):
		skins.story_won.append("treino")
		save_skins()
	hud.level_skin = ""
	hud.level_result = "won" if won else "lost"
	hud.level_opened = false
	hud.level_info["has_next"] = true
	# Treino feito: a BD do treino e de volta ao mapa, na primeira batalha da taça.
	var lines: Array = (StoryScript.TRAINING_WON if won else StoryScript.TRAINING_LOST) + StoryScript.TRAINING_AFTER
	get_tree().create_timer(1.6).timeout.connect(func():
		if mode == "pve" and bool(story_run.get("training", false)):
			hud.play_story_talk(lines, story_to_map.bind(0, false)))

func begin_story(step: int, hard: bool) -> void:
	var order = story_bosses(hard)
	var boss: int = order[step]
	var index = story_level_of(boss, hard)
	close_menu_overlays()
	pve_paused = false
	close_network()
	mode = "pve"
	local_team = 0
	arena.set_view_team(local_team)
	network_status = ""
	level_index = index
	use_map(story_map(boss, hard))
	story_run = {"step": step, "hard": hard, "boss": boss}
	# Season two's rivals are corrupted: they glare.
	arena.angry = [false, hard]
	rules.ai_profile = Campaign.ai_profile(story_ai_level(step), 2 if hard else 1)
	var wear = story_rival(boss, hard)
	# You bring the ultimate of the skin you wear (BIT has none; BIT DE ELITE brings the RAIO
	# DE ELITE); the boss brings the ultimate of the skin it wears.
	use_loadouts(Campaign.boss_kit(story_kit_level(boss)), wear)
	rules.reset_match()
	var teacher = boss == StoryScript.TEACHER and not hard
	if teacher:
		# The champion walks in with the sun already charged: this is the match he wins easily.
		charge_rival_ultimate.call_deferred()
	dress_pilots(local_team)
	# Season two: the corrupted friend fights in its hard skin, as it already is in the game.
	arena.set_skin(1, wear, false)
	hud.team_hues = arena.unit_hues
	hud.level_info = {"number": step + 1, "name": (tr("TEMPORADA 2 · ") if hard else "") + String(Campaign.LEVELS[index].name),
		"challenge": tr("O campeão chega com a COROA SOLAR carregada. Aguenta o sol!") if teacher else tr("Trava o MAGNUS antes que destrua a cidade!") if wear != story_prize(boss, hard) else tr("Vence para ganhar a skin %s.") % String(Skins.CATALOG[wear].name),
		"boss_name": String(Skins.CATALOG[wear].name), "has_next": step + 1 < order.size(), "story": true}
	hud.level_result = ""
	hud.level_skin = ""
	arena.warm_shaders.call_deferred()
	hud.show_game(mode, local_team)
	sync_assist()
	music.play_skin(boss)

func charge_rival_ultimate() -> void:
	var team = 1 - local_team
	var cost = rules.power_charge_cost(team, 2)
	if cost > 0:
		rules.powers[team].charge[2] = cost

func finish_story() -> void:
	if story_run.has("episode"):
		finish_filler()
		return
	if bool(story_run.get("training", false)):
		finish_training()
		return
	var won = rules.winner == local_team
	var boss: int = int(story_run.boss)
	var hard: bool = bool(story_run.hard)
	var step: int = int(story_run.step)
	var unlocked = story_award(boss, hard, won)
	hud.level_skin = unlocked[0] if not unlocked.is_empty() else ""
	hud.level_result = "won" if won else "lost"
	hud.level_opened = false
	# The next boss only opens once this one has fallen (HÉLIO: once his match is over).
	var moved: bool = won or (boss == StoryScript.TEACHER and not hard)
	hud.level_info["has_next"] = moved and step + 1 < story_bosses(hard).size()
	var lines = story_after(step, hard, won)
	# Let the last goal land before the conversation opens.
	var run = story_run
	get_tree().create_timer(1.6).timeout.connect(func():
		if mode == "pve" and is_same(story_run, run):
			story_outro(lines, step, hard, moved))

func finish_level() -> void:
	if not story_run.is_empty():
		finish_story()
		return
	var won = rules.winner == local_team
	var opened = false
	var boss: int = Campaign.LEVELS[level_index].boss
	hud.level_skin = ""
	if won:
		opened = campaign.complete(level_index)
		if campaign.save_preferences() != OK:
			push_warning("Could not save campaign progress to " + campaign.config_path)
		# Nothing to win from a station pilot but the way through.
		if not Campaign.is_minor(level_index) and skins.defeat(boss):
			save_skins()
			hud.sync_skins(skins)
			hud.level_skin = Skins.CATALOG[boss].name
			hud.announce_unlock([hud.level_skin])
		if not Campaign.is_minor(level_index):
			arena.set_skin(1, boss, false)
	hud.level_result = "won" if won else "lost"
	hud.level_opened = opened
	hud.sync_campaign(campaign)

func show_levels() -> void:
	return_to_menu()
	hud.open_levels()

func close_network() -> void:
	clear_shots()
	pending_events.clear()
	network_tick = 0.0
	remote_backgrounded = false
	remote_power_until = 0
	held_power = -1
	mouse_firing = false
	connected = false
	remote_id = 0
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	remote_command = {"move": Vector2.ZERO, "fire": false}
	remote_power = -1
	remote_age = 0
	packets_received = 0
	client_boosted_ids.clear()
	client_blast_spots.clear()
	online_state = ""
	online_wait = 0.0
	duel_mounting = false
	duel_open = false
	if lan != null:
		lan.stop()
	if is_instance_valid(hud):
		hud.online = false
		hud.offer_ai = false
		hud.duel_address = ""

func return_to_menu(message: String = "") -> void:
	hud.hide_ultimates()
	# Sair a meio de uma ranqueada conta como derrota, como no Wild Rift.
	if mode == "pve" and ranked_live() and rules.phase != "finished" and hud.level_result == "":
		ranked.record(false)
		ranked.save_progress()
		hud.level_info["ranked"] = false
	if hud.skins_overlay.visible:
		hud.close_skins()
	pve_paused = false
	close_network()
	chase_push = 1.0
	arena.set_chase(false)
	story_run = {}
	arena.angry = [false, false]
	mode = "menu"
	network_status = ""
	menu_preview_timer = -1.0
	leave_campaign(Campaign.LEVELS[menu_level].map)
	rules.reset_match()
	save_skins()
	save_powers()
	dress_pilots(0)
	show_menu_boss()
	refresh_showroom()
	hud.sync_skins(skins)
	hud.show_menu(message)
	music.play("menu")
	# Uma partida que partiu do mapa de Voltara volta ao mapa (a entrada do jogo).
	if Engine.has_meta("voltara_volta"):
		call_deferred("open_bosses")
	arena.show()

func request_menu() -> void:
	if mode == "pve":
		pause_pve()
	else:
		return_to_menu()

func pause_pve() -> void:
	stop_haptics()
	if mode != "pve" or not is_instance_valid(hud):
		return
	pve_paused = true
	rules.card_time = 0.0
	hud.hide_ultimates()
	mouse_firing = false
	clear_shots()
	hud.show_pause(true)

func resume_pve() -> void:
	if mode != "pve":
		return
	hud.show_pause(false)
	mouse_firing = false
	clear_shots()
	pve_paused = false
	arena.capture_motion(rules)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED:
		hud.MapGuard.clear()
		go_background(true)
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		if palco != null:
			get_tree().create_timer(0.6).timeout.connect(ScreenRate.ask)
		go_background(false)
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		save_skins()
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		# The VS screen lasts under two seconds: back waits for the match it announces.
		if match_intro != null:
			return
		# Back during a tutorial skips it, like its own SALTAR.
		if hud.tutorial_running():
			hud.tutorial.close(true)
			return
		# Back during a story conversation skips it too.
		if hud.story_talk_running():
			hud.story_talk.close(true)
			return
		# On the map, back goes one step too: what is open over it (the drawer, a list, a place's card), then the home.
		if hud.bosses_overlay.visible:
			hud.leave_map()
			return
		# In the hangar, back goes one step: the workshop, then the pilot's page, then the collection.
		if hud.skins_overlay.visible and hud.hangar_back():
			return
		request_menu()

## Who announces this match on the Wi-Fi, or looks for the others' (lan_finder.gd).
var lan: LanFinder
# A duel over Wi-Fi: the arena drawn for it, and whether both sides are still building it behind the VS card.
var duel_arena := ""
var duel_mounting := false
var duel_open := false                               # the host has already named the arena to the guest
var duel_ready := [false, false]                     # this phone, the other one
const WAITING_FOR_RIVAL = "À espera do rival…"
# The other phone never says it is ready (it is very slow, or its message was lost): the match starts anyway.
const DUEL_PATIENCE = 12.0
var duel_patience := 0.0

func lan_finder() -> LanFinder:
	if lan == null:
		lan = LanFinder.new()
		lan.name = "ProcuraWiFi"
		add_child(lan)
		lan.changed.connect(func(): hud.show_lan_matches(lan.matches))
	return lan

## The PvP page is open on its Wi-Fi card: keep a list of the matches on this network. Closed: stop asking.
func look_for_matches(on: bool) -> void:
	if on and mode == "menu":
		if not lan_finder().seeking:
			lan.seek(Online.PROTOCOL)
		hud.show_lan_matches(lan.matches)
	elif lan != null and lan.seeking:
		lan.stop()

## The arenas of a duel are the quick match's, the same for both sides; the old colosseum when it is asked for.
func duel_map(place: String) -> Dictionary:
	return Campaign.quick_map(place) if Campaign.ARENAS.has(place) else Rules.pvp_map()

func host_game(place: String = "") -> void:
	close_menu_overlays()
	close_network()
	mode = "host"
	local_team = 0
	arena.set_view_team(local_team)
	duel_arena = place if place != "" else Campaign.next_arena()
	leave_campaign(duel_map(duel_arena))
	use_loadouts(PowerShop.STARTER_KIT.duplicate())
	rules.reset_match()
	dress_pilots(local_team)
	# The port may still be held by a game that has just closed: the next ones do as well, the list says which.
	var port: int = PORT
	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_server(port, 1)
	while error != OK and port < PORT + 4:
		port += 1
		peer = ENetMultiplayerPeer.new()
		error = peer.create_server(port, 1)
	if error != OK:
		hud.show_menu("Não foi possível criar a sala. A porta pode estar ocupada.")
		return
	multiplayer.multiplayer_peer = peer
	network_status = WAITING_FOR_RIVAL
	hud.show_game(mode, local_team)
	music.play_skin(skins.selected)
	# From here on whoever looks for a match on this Wi-Fi sees this one; its address shows small, for typing it in.
	var home: PackedStringArray = LanFinder.home_addresses()
	hud.duel_address = home[0] if not home.is_empty() else ""
	lan_finder().announce({"port": port, "skin": skins.selected, "arena": duel_arena, "phone": OS.get_model_name(), "room": 1 if room_allowed() else 0}, Online.PROTOCOL)
	print("HOST_READY port=", port)

func join_game(address: String, port: int = PORT, place: String = "") -> void:
	close_menu_overlays()
	if address.is_empty():
		hud.show_menu("Escreve o IP do telemóvel ou PC que criou a partida.")
		return
	close_network()
	var peer = ENetMultiplayerPeer.new()
	var error = peer.create_client(address, port)
	if error != OK:
		hud.show_menu("Não foi possível iniciar a ligação a esse IP.")
		return
	multiplayer.multiplayer_peer = peer
	mode = "client"
	local_team = 1
	arena.set_view_team(local_team)
	connection_timer = 10.0
	network_status = "A ligar ao rival…"
	# From the list the arena is known already; typed in by its address, the host says which one it is.
	duel_arena = place
	leave_campaign(duel_map(duel_arena))
	use_loadouts(PowerShop.STARTER_KIT.duplicate())
	rules.reset_match()
	dress_pilots(local_team)
	hud.show_game(mode, local_team)
	music.play_skin(skins.selected)

func join_online(room: String = "") -> void:
	# Online PvP through the game's server: "" a quick match against anyone,
	# Online.NEW_ROOM a room for a friend, or the code of a friend's room.
	close_menu_overlays()
	var address: Dictionary = Online.server_address()
	if String(address.host) == "":
		hud.show_menu("O PvP online chega em breve.")
		return
	close_network()
	var peer = ENetMultiplayerPeer.new()
	if peer.create_client(String(address.host), int(address.port)) != OK:
		hud.show_menu("Não foi possível ligar ao servidor online.")
		return
	multiplayer.multiplayer_peer = peer
	mode = "client"
	online_state = "connecting"
	online_room = room
	online_wait = 0.0
	hud.online = true
	local_team = 0
	arena.set_view_team(local_team)
	connection_timer = 10.0
	network_status = "A ligar ao servidor online…"
	leave_campaign(Rules.pvp_map())
	use_loadouts(PowerShop.STARTER_KIT.duplicate())
	rules.reset_match()
	dress_pilots(local_team)
	hud.show_game(mode, local_team)
	music.play_skin(skins.selected)

func finish_online(reason: String) -> void:
	if online_state == "playing" and reason == "":
		# The final whistle: the result stays up with its buttons; the link is closed.
		close_network()
		online_state = "ended"
		hud.online = true
		network_status = ""
		return
	return_to_menu(reason if reason != "" else "O servidor online não aceitou a ligação.")

@rpc("any_peer", "call_remote", "reliable")
func online_hello(_protocol: int, _skin: int, _first: String, _second: String, _room: String) -> void:
	# Handled by the server (scripts/network/online_server.gd); declared here so that both
	# sides list the same remote calls.
	pass

@rpc("authority", "call_remote", "reliable")
func online_waiting(code: String) -> void:
	if mode != "client" or online_state != "waiting":
		return
	online_wait = 0.0
	network_status = (tr("SALA %s · dá este código ao teu amigo") % code) if code != "" else tr("À procura de rival…")

@rpc("authority", "call_remote", "reliable")
func online_matched(team: int) -> void:
	if mode != "client" or online_state != "waiting" or (team != 0 and team != 1):
		return
	online_state = "playing"
	hud.offer_ai = false
	local_team = team
	arena.set_view_team(local_team)
	use_loadouts(PowerShop.STARTER_KIT.duplicate())
	rules.reset_match()
	dress_pilots(local_team)
	hud.show_game(mode, local_team)
	connected = true
	network_status = ""
	print("ONLINE_MATCHED team=", team)

@rpc("authority", "call_remote", "reliable")
func online_closed(reason: String) -> void:
	if mode != "client" or online_state == "":
		return
	# Deferred: the connection is closed outside the call that brought the news.
	finish_online.call_deferred(reason)

func peer_connected(id: int) -> void:
	if mode == "host":
		remote_id = id
		connected = true
		network_status = ""
		# Two is all a duel takes: this match leaves the others' list.
		lan_finder().stop()
		# Nothing moves until both have said who they are and have the arena standing (open_duel).
		duel_mounting = true
		duel_open = false
		duel_ready = [false, false]
		duel_patience = DUEL_PATIENCE
		new_rival()
		if room_allowed():
			open_room()
		else:
			tell_who_i_am()
		print("HOST_PEER_CONNECTED ", id)

func joined_server() -> void:
	if mode == "client" and online_state == "connecting":
		# Online: say who we are and what we want; the server answers with a queue or a room.
		online_state = "waiting"
		online_wait = 0.0
		network_status = "À procura de rival…" if online_room == "" else "A abrir a sala…"
		online_hello.rpc_id(1, Online.PROTOCOL, skins.selected, String(power_shop.kit[0]), String(power_shop.kit[1]), online_room)
		return
	if mode == "client":
		connected = true
		network_status = ""
		new_rival()
		if room_allowed():
			# "I have the room": an older host does not hear it (it only listens to this after a match) and says who it is
			# at once; one of today answers by opening the room on both sides (hear_room).
			ask_rematch.rpc_id(1)
		else:
			tell_who_i_am()
		print("CLIENT_CONNECTED")

func peer_disconnected(_id: int) -> void:
	if online_state != "":
		# The server says how an online match ends (online_closed) or drops the link.
		return
	if mode == "host" or mode == "client":
		return_to_menu.call_deferred("O outro jogador desligou-se. Podes criar uma nova partida.")

func replay() -> void:
	if mode == "pve" and marathon_live():
		start_marathon()
		return
	if mode == "pve" and ranked_live():
		with_intro(ranked_intro, start_ranked)
		return
	if mode == "client" and online_state == "ended":
		# Another online match: a quick match queues again; a room game goes back to the
		# PvP menu, where a new room (and a new code) can be made.
		if online_room == "":
			join_online("")
		else:
			return_to_menu()
			hud.open_pvp()
		return
	if mode == "pve" and bool(story_run.get("training", false)):
		begin_training()
		return
	if mode == "pve" and not story_run.is_empty():
		# A rematch goes straight back in; the lines were said the first time.
		start_story(int(story_run.step), bool(story_run.hard), false)
		return
	if mode == "pve" and level_index >= 0:
		start_level(level_index)
		return
	if mode == "pve" and quick_live and quick_place == "":
		# The draw goes on: another match, another arena.
		play_quick("", quick_night)
		return
	if mode == "host" and connected:
		rematch()
		return
	if mode == "client" and online_state == "" and connected:
		ask_rematch.rpc_id(1)
		return
	if mode == "pve" or mode == "host":
		rules.reset_match()
		hud.reset_touch()
		mouse_firing = false

func _input(event: InputEvent) -> void:
	last_input_ms = Time.get_ticks_msec()
	last_touch_ms = last_input_ms
	# Release even if the pointer ends over a UI button.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		mouse_firing = false

## On a computer the pilot runs to where the mouse is; a movement key takes over, and the mouse takes it back when it moves.
var mouse_leads := false
var mouse_travel := 0.0
var mouse_at := Vector2.ZERO

func computer_input(event: InputEvent) -> bool:
	if not PcLook.build() or mode == "menu":
		return false
	if event is InputEventMouseMotion and on_pilot():
		# From behind the pilot the mouse turns the aim, as in any shooter: the pilot runs along its arc to where it points.
		# Up and down it tilts the view.
		if pointer_held():
			var move: Vector2 = event.screen_relative * game_settings.sensitivity_scale()
			if move.x != 0.0:
				mouse_leads = true
				mouse_goal += move.x * MOUSE_TURN * (-1.0 if arena.view_team == 1 else 1.0)
			if arena.chase_seat == arena.Seat.EYES:
				arena.eyes_tilt = clampf(arena.eyes_tilt + move.y * MOUSE_TILT, arena.EYES_TILT_RANGE.x, arena.EYES_TILT_RANGE.y)
			else:
				arena.chase_tilt = clampf(arena.chase_tilt - move.y * MOUSE_TILT * 0.6, arena.TILT_RANGE.x, arena.TILT_RANGE.y)
				game_settings.pc_tilt = arena.chase_tilt
	elif event is InputEventMouseMotion:
		mouse_at = event.position
		mouse_travel += event.relative.length()
		if mouse_travel > 14.0:
			mouse_leads = true
	elif event is InputEventMouseButton and event.pressed:
		mouse_at = event.position
		if game_settings.pc_mouse and MOUSE_POWERS.has(event.button_index):
			# The mouse alone: its other buttons are the powers. The wheel turns easily, so an ability only hears it when ready.
			var power: int = MOUSE_POWERS[event.button_index]
			if power == 2 or hud.power_ready(power):
				hud.request_power(power)
			return true
		if game_settings.pc_mouse and event.button_index == MOUSE_BUTTON_MIDDLE:
			if not pve_paused and not hud.menu_overlay_open():
				request_menu()
			return true
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP:
				hud.camera_zoom *= 1.07
				return true
			MOUSE_BUTTON_WHEEL_DOWN:
				hud.camera_zoom /= 1.07
				return true
			MOUSE_BUTTON_MIDDLE:
				hud.camera_reset = true
				return true
			MOUSE_BUTTON_LEFT when not on_pilot():
				var slot: int = hud.power_at(event.position)
				if slot >= 0:
					hud.request_power(slot)
					return true
	return false

## On a computer the camera sits on the pilot (arena_view.gd, sit): over its shoulder or behind its eyes. V changes the seat.
const PC_VIEWS := ["3.ª PESSOA", "1.ª PESSOA", "CAMPO TODO"]
const MOUSE_TURN := 0.0017
const MOUSE_TILT := 0.0014
# The mouse never gets more than this ahead of the pilot along the arc: it is a runner, not a turret.
const MOUSE_AHEAD := 0.42
var mouse_goal := 0.0

const MOUSE_POWERS := {MOUSE_BUTTON_WHEEL_UP: 0, MOUSE_BUTTON_WHEEL_DOWN: 1, MOUSE_BUTTON_RIGHT: 2}

func change_mouse_only(on: bool) -> void:
	game_settings.pc_mouse = on
	hud.mouse_only = on
	save_game_settings()

func on_pilot() -> bool:
	return arena.chase and arena.chase_seat != arena.Seat.BEHIND

func change_pc_view(kind: int) -> void:
	game_settings.pc_view = posmod(kind, PC_VIEWS.size())
	save_game_settings()
	if mode != "menu":
		frame_arena()
		hud.say_view(PC_VIEWS[game_settings.pc_view])

## Where the mouse has pointed, seen from where the pilot is: how hard it runs that way.
func goal_pull() -> float:
	var now: float = rules.players[local_team].angle
	mouse_goal = clampf(clampf(mouse_goal, now - MOUSE_AHEAD, now + MOUSE_AHEAD), -rules.track_limit, rules.track_limit)
	return clampf((mouse_goal - now) * 14.0, -1.0, 1.0)

## The mouse belongs to the match while there is one to play, and to the keys on the screen the rest of the time.
func wants_pointer() -> bool:
	return mode != "menu" and on_pilot() and not pve_paused and rules != null and rules.phase in ["countdown", "play", "goal"] \
		and not hud.keys_wanted() and get_window().has_focus()

func pointer_held() -> bool:
	return DisplayServer.get_name() == "headless" or Input.mouse_mode == Input.MOUSE_MODE_CAPTURED

func hold_pointer() -> void:
	if not PcLook.build():
		return
	arena.chase_lead = 0.0
	if on_pilot() and mouse_leads:
		arena.chase_lead = clampf(mouse_goal - rules.players[local_team].angle, -MOUSE_AHEAD, MOUSE_AHEAD)
	hud.aim_at(arena.sight(rules, local_team) if on_pilot() and mode != "menu" and rules.phase in ["countdown", "play"] and not hud.keys_wanted() else Vector2.INF)
	if DisplayServer.get_name() == "headless":
		return
	var wanted := Input.MOUSE_MODE_CAPTURED if wants_pointer() else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != wanted:
		Input.mouse_mode = wanted

## Which way, and how fast, the pilot has to run to stand under the mouse.
func mouse_pull() -> float:
	var camera: Camera3D = arena.camera
	var pilot: Node3D = arena.units[local_team]
	if not is_instance_valid(camera) or not is_instance_valid(pilot):
		return 0.0
	var away := 0.0
	if arena.sideways and not arena.chase:
		# The field lies along the screen: where the mouse touches the floor.
		var from: Vector3 = camera.project_ray_origin(mouse_at)
		var way: Vector3 = camera.project_ray_normal(mouse_at)
		away = from.x + way.x * (from.y - pilot.global_position.y) / maxf(-way.y, 0.05) - pilot.global_position.x
	else:
		var depth: float = -(camera.global_transform.affine_inverse() * pilot.global_position).z
		away = camera.project_position(mouse_at, depth).x - pilot.global_position.x
	return 0.0 if absf(away) < 0.06 else clampf(away * 1.9, -1.0, 1.0)

func _unhandled_input(event: InputEvent) -> void:
	if computer_input(event):
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		# Touch is emulated into mouse clicks so the menu buttons work on a phone.
		# The HUD already reads the real touches, so ignore the emulated copies.
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		mouse_firing = event.pressed and mode != "menu"
		if mouse_firing:
			pending_clicks += 1

func _unhandled_key_input(event: InputEvent) -> void:
	if PcLook.build() and event is InputEventKey and event.pressed and not event.echo and (event.keycode == KEY_F11 or (event.keycode == KEY_ENTER and event.alt_pressed)):
		set_fullscreen(not video.fullscreen)
		return
	if event.is_pressed() and event is InputEventKey and mode == "menu" and not hud.menu_overlay_open():
		if event.keycode == KEY_LEFT or event.keycode == KEY_RIGHT:
			step_menu_level(-1 if event.keycode == KEY_LEFT else 1)
			return
	if event.is_pressed() and not event.is_echo() and event is InputEventKey and mode != "menu":
		if event.keycode == KEY_SPACE:
			pending_clicks += 1
			return
		if PcLook.build() and event.keycode == KEY_V:
			change_pc_view(game_settings.pc_view + 1)
			return
		# On a PC the three powers are on the number keys; phones use the HUD buttons.
		var slot = [KEY_1, KEY_2, KEY_3].find(event.keycode)
		if slot < 0 and PcLook.build():
			slot = [KEY_Q, KEY_E, KEY_R].find(event.keycode)
		if slot < 0:
			slot = [KEY_KP_1, KEY_KP_2, KEY_KP_3].find(event.keycode)
		if slot >= 0:
			hud.request_power(slot)
			return
	if event.is_pressed() and event is InputEventKey and event.keycode == KEY_ESCAPE:
		if hud.video_overlay.visible:
			hud.close_video()
		elif hud.skins_overlay.visible:
			# A pilot's page goes back to the collection first.
			if not hud.hangar_back():
				hud.close_skins()
		elif hud.levels_overlay.visible:
			hud.close_levels()
		elif hud.powers_overlay.visible:
			hud.close_powers()
		elif hud.pvp_overlay.visible:
			hud.close_pvp()
		elif pve_paused:
			resume_pve()
		else:
			request_menu()

func dress_pilots(team: int) -> void:
	# The local pilot wears the chosen skin and its OFICINA looks; the rival stays default
	# until PvP shares theirs.
	arena.unit_paints[team] = cosmetics.palette_for(worn_skin())
	arena.unit_shots[team] = cosmetics.shot_color()
	arena.unit_bricks[team] = cosmetics.brick_part()
	arena.unit_paints[1 - team] = {}
	arena.unit_shots[1 - team] = ""
	arena.unit_bricks[1 - team] = ""
	arena.set_skin(team, worn_skin())
	arena.set_skin(1 - team, maxi(training_rival, 0))

func select_skin(index: int) -> void:
	if not skins.select(index):
		return
	save_skins()
	hud.sync_skins(skins)
	if mode == "menu":
		arena.set_skin(0, index)
		refresh_showroom()

func bank_bricks() -> void:
	# Bricks destroyed in any mode are the shop currency; they are banked as they fall.
	var earned: int = int(rules.powers[local_team].destroyed) - credited_bricks
	if earned <= 0:
		return
	credited_bricks += earned
	var could: Array = power_shop.affordable().map(func(e): return String(e.id))
	power_shop.add_bricks(earned)
	hud.sync_powers(power_shop)
	# A power the wallet has just reached gets a notice, once, pointing at the shop.
	for entry in power_shop.affordable():
		if not could.has(String(entry.id)):
			hud.announce_affordable(String(entry.id), tr(String(entry.name)), int(entry.price))

func buy_cosmetic(id: String) -> void:
	# OFICINA: paid from the same brick wallet as the powers.
	if not cosmetics.buy(id, power_shop):
		return
	save_powers()
	save_cosmetics()
	hud.sync_powers(power_shop)

func equip_cosmetic(kind: String, id: String, skin: int) -> void:
	var done = false
	if kind == "shot":
		done = cosmetics.equip_shot(id)
	elif kind == "brick":
		done = cosmetics.equip_brick(id)
	else:
		done = cosmetics.equip_paint(skin, id, Skins.CATALOG)
	if not done:
		return
	save_cosmetics()
	if mode == "menu":
		refresh_showroom()
		dress_pilots(0)

func save_cosmetics() -> void:
	if cosmetics.save_preferences() != OK:
		push_warning("Could not save the OFICINA looks to " + cosmetics.path)

func save_powers() -> void:
	if power_shop.save_preferences() != OK:
		push_warning("Could not save power progress to " + power_shop.config_path)

func buy_power(id: String) -> void:
	if not power_shop.buy(id):
		return
	hud.announce_power(id, PowerShop.CATALOG[PowerShop.index_of(id)].name)
	save_powers()
	hud.sync_powers(power_shop)

func equip_power(slot: int, id: String) -> void:
	if not power_shop.equip(slot, id):
		return
	save_powers()
	hud.sync_powers(power_shop)

func save_skins() -> void:
	if skins.platinum() and cosmetics.award("platina"):
		save_cosmetics()
		hud.platinum_pending = true
	if skins.save_preferences() != OK:
		push_warning("Could not save skin progress to " + skins.config_path)

@rpc("any_peer", "call_remote", "reliable")
func share_skin(skin: int) -> void:
	if mode != "host" and mode != "client":
		return
	if mode == "host" and multiplayer.get_remote_sender_id() != remote_id:
		return
	if skin < 0 or skin >= Skins.in_game:
		return
	arena.set_skin(1 - local_team, skin)
	rival_skin = skin
	# The rival's third key is the ultimate of the skin it just showed.
	var kit: Array = rules.loadouts[1 - local_team]
	rules.loadouts[1 - local_team] = [kit[0], kit[1], String(Skins.CATALOG[skin].ultimate)]

@rpc("any_peer", "call_remote", "reliable")
func share_kit(first: String, second: String) -> void:
	# The two bought powers the rival brought; the ultimate rides with the skin.
	if mode != "host" and mode != "client":
		return
	if mode == "host" and multiplayer.get_remote_sender_id() != remote_id:
		return
	if first == ROOM_WORD:
		if mode == "host" and second == "choose" and rules.phase == "finished":
			rematch(true)
		return
	var kit: Array = [first, second]
	for id in kit:
		if PowerShop.index_of(id) < 0:
			return
	rules.loadouts[1 - local_team] = kit + [rules.power_id(1 - local_team, 2)]
	rival_known = true
	pay_news()
	if mode == "client" and room_allowed() and not rival_has_room:
		# The host is an older version, with no room: it waits for nothing but this.
		tell_who_i_am()
		return
	if hud.in_room():
		meet()
		return
	if mode == "host" and duel_mounting and not duel_open:
		# The guest has said who it is (its robot came just before): the duel can be set up.
		open_duel()

# --- DUELO POR WI-FI ---------------------------------------------------------------------------
# The host names the arena, both phones build it behind the VS card, the guest says it is standing and only then the host
# starts the countdown: a slow phone does not walk into a match that began without it.

# --- A SALA DO DUELO (duel_room.gd) ----------------------------------------------------------------
# Between the link and the match: each one picks a robot, then two abilities, unseen by the other; then both are shown, and the
# host picks the arena. It speaks with the messages the duel already had, so a phone with an older version still gets in: that
# one says who it is on arriving and simply waits for the arena to be named.
var force_duel_room := false
## The other phone has the room too, and has said what it brings.
var rival_has_room := false
## The duels won since the two phones met: the host's and the guest's.
var duel_wins := [0, 0]
var duel_counted := false

func lan_duel() -> bool:
	return (mode == "host" or mode == "client") and online_state == "" and connected

## A duel is over: it counts, once.
func count_duel() -> void:
	if not lan_duel() or duel_counted or int(rules.winner) < 0:
		return
	duel_counted = true
	duel_wins[int(rules.winner)] += 1
	show_duel_score()

## Mine and the rival's, in the room and over the keys at the end of a match.
func show_duel_score() -> void:
	hud.duel_score = [duel_wins[local_team], duel_wins[1 - local_team]] if lan_duel() else []
	hud.can_choose_again = lan_duel() and rival_has_room
	hud.queue_redraw()
	if hud.in_room():
		hud.room().show_score(hud.duel_score)

func new_rival() -> void:
	duel_wins = [0, 0]
	duel_counted = false
	rival_has_room = false
	rival_known = false
	news_owed = false
	show_duel_score()
var rival_known := false
var rival_skin := 0

func room_allowed() -> bool:
	return force_duel_room or DisplayServer.get_name() != "headless"

func rival_id() -> int:
	return remote_id if mode == "host" else 1

func tell_who_i_am() -> void:
	share_skin.rpc_id(rival_id(), skins.selected)
	share_kit.rpc_id(rival_id(), String(power_shop.kit[0]), String(power_shop.kit[1]))

func open_room(first := "robo") -> void:
	var room = hud.room()
	if not room.ready_with.is_connected(chosen_in_room):
		room.ready_with.connect(chosen_in_room)
		room.place_shown.connect(func(place: String): tell_room({"step": "map", "place": place}))
		room.start_asked.connect(start_from_room)
		room.left.connect(func(): return_to_menu())
	clear_session_input()
	room.open(mode == "host", int(skins.selected), power_shop.kit, duel_arena if mode == "host" else "")
	show_duel_score()
	if first == "mapa":
		# A rematch: the same two, straight to the map.
		room.again({"skin": rival_skin, "kit": rules.loadouts[1 - local_team].slice(0, 2)})
	if mode == "host":
		tell_room({"step": "choose" if first == "robo" else "again", "place": room.place})

## What the host's room is doing, to the guest's (only to a phone that has one).
func tell_room(news: Dictionary) -> void:
	if mode == "host" and connected and rival_has_room:
		news["kind"] = "room"
		news["wins"] = duel_wins
		receive_events.rpc_id(remote_id, [news])

func hear_room(news: Dictionary) -> void:
	var said = news.get("wins")
	if typeof(said) == TYPE_ARRAY and said.size() == 2:
		duel_wins = [int(said[0]), int(said[1])]
		show_duel_score()
	match String(news.get("step", "")):
		"again":
			rival_has_room = true
			open_room("mapa")
			hud.room().show_place(String(news.get("place", "")))
		"choose":
			rival_has_room = true
			if not hud.in_room():
				rival_known = false
				open_room()
		"map":
			if hud.in_room():
				hud.room().show_place(String(news.get("place", "")))

func chosen_in_room(skin: int, kit: Array) -> void:
	select_skin(skin)
	power_shop.kit = kit.duplicate()
	save_powers()
	hud.sync_powers(power_shop)
	dress_pilots(local_team)
	if rival_known:
		# (dressing the pilots puts the rival back in its working clothes)
		arena.set_skin(1 - local_team, rival_skin)
	rules.loadouts[local_team] = power_shop.loadout(String(Skins.CATALOG[worn_skin()].ultimate))
	if mode == "host" and not rival_has_room and not rival_known:
		# Chosen before the guest's first word got here (a slow network): told at once, it would take this phone for one without
		# a room. It is told as soon as it speaks.
		news_owed = true
	else:
		tell_who_i_am()
	meet()

var news_owed := false

func pay_news() -> void:
	if news_owed:
		news_owed = false
		tell_who_i_am()

## Both have chosen: they are shown to each other.
func meet() -> void:
	if hud.in_room() and hud.room().sent and rival_known:
		hud.room().reveal({"skin": rival_skin, "kit": rules.loadouts[1 - local_team].slice(0, 2)})

## Back to the robots, asked at the end of a match. The guest says it with a kit that no phone has: an older host lets it pass.
const ROOM_WORD := "room"

func choose_again() -> void:
	if mode == "host":
		rematch(true)
	elif rival_has_room:
		share_kit.rpc_id(1, ROOM_WORD, "choose")

func start_from_room(place: String) -> void:
	if mode != "host" or not connected or duel_open:
		return
	duel_arena = place
	duel_patience = DUEL_PATIENCE
	open_duel()

func open_duel() -> void:
	duel_open = true
	mount_duel.rpc_id(remote_id, duel_arena)
	build_duel()

@rpc("authority", "call_remote", "reliable")
func mount_duel(place: String) -> void:
	if mode != "client" or online_state != "" or not connected:
		return
	duel_arena = place if Campaign.ARENAS.has(place) else ""
	build_duel()

func lan_intro() -> Dictionary:
	var place: String = duel_arena if Campaign.ARENAS.has(duel_arena) else ArenaTheme.id_for(Rules.pvp_map())
	return {"you": int(skins.selected), "rival": int(arena.unit_skins[1 - local_team]), "world": place, "title": tr("DUELO WI-FI"), "line": tr(arena_name(place))}

func build_duel() -> void:
	duel_mounting = true
	clear_session_input()
	with_intro(lan_intro, func():
		if hud.in_room():
			hud.room().close()
		# The other one may have left while the card was up.
		if not duel_mounting or not connected or (mode != "host" and mode != "client"):
			return
		var rival: int = arena.unit_skins[1 - local_team]
		var kits: Array = rules.loadouts.duplicate(true)
		use_map(duel_map(duel_arena))
		dress_pilots(local_team)
		arena.set_skin(1 - local_team, rival)
		rules.loadouts = kits
		rules.reset_match()
		credited_bricks = 0
		last_phase = ""
		if mode == "host":
			duel_stands(0)
		else:
			duel_mounting = false
			duel_standing.rpc_id(1))

@rpc("any_peer", "call_remote", "reliable")
func duel_standing() -> void:
	if mode == "host" and connected and duel_mounting and multiplayer.get_remote_sender_id() == remote_id:
		duel_stands(1)

func duel_stands(who: int) -> void:
	duel_ready[who] = true
	duel_patience = DUEL_PATIENCE
	if duel_ready[0] and duel_ready[1]:
		begin_duel()

func begin_duel() -> void:
	duel_mounting = false
	duel_open = false
	network_status = ""
	rules.reset_match()
	last_phase = ""
	clear_session_input()
	if PowerShop.START_WITH_ULTIMATE_FOR_TESTS:
		# The match restarts here, and that wipes the charge the testing build hands out: without this, PvP begins
		# with dead ultimate keys.
		charge_ultimates()

## Another duel: either side may ask for it once a match is over, with the same robots or back to choosing them.
func rematch(choose := false) -> void:
	if duel_mounting or not connected:
		return
	if Campaign.ARENAS.has(duel_arena):
		duel_arena = Campaign.next_arena()
	duel_mounting = true
	duel_open = false
	duel_ready = [false, false]
	duel_patience = DUEL_PATIENCE
	if room_allowed():
		# Back to the room: to its map, or to its robots (an older phone keeps the one it had).
		rival_known = not choose or not rival_has_room
		open_room("robo" if choose else "mapa")
		return
	open_duel()

@rpc("any_peer", "call_remote", "reliable")
func ask_rematch() -> void:
	if mode != "host" or not connected or multiplayer.get_remote_sender_id() != remote_id:
		return
	if duel_mounting:
		# Just arrived: it is saying that it has the room.
		if hud.in_room() and not rival_has_room and not rival_known:
			rival_has_room = true
			tell_room({"step": "choose"})
			tell_room({"step": "map", "place": hud.room().place})
			pay_news()
	elif rules.phase == "finished":
		rematch()

func fit_content_scale() -> void:
	# Keep 720 HUD units on the short side, whichever way the screen is held.
	var window = get_window()
	window.content_scale_size = Vector2i(720, 1280) if window.size.y > window.size.x else Vector2i(1280, 720)
	if palco != null:
		palco.fit()

## The arena in its place in the tree: straight on the screen or, on the Galaxy A15, in its own window.
func seat_arena() -> void:
	(self if palco == null else palco.window).add_child(arena)
	if palco != null:
		palco.fresh()

func frame_arena() -> void:
	arena.unsteer()
	if hud.mode == "menu":
		arena.frame_lobby(hud.lobby_stage(), hud.size)
	elif hud.vertical:
		arena.frame_rect(hud.arena_rect, hud.size, hud.mode == "menu")
	elif hud.desk():
		arena.frame_desk(hud.arena_rect, hud.size)
	else:
		arena.frame_landscape(-4.5 if hud.mode == "menu" else 0.0)
	arena.match_seat = hud.mode != "menu"
	arena.remember_seat()
	arena.steer_view(game_settings.view_yaw, game_settings.view_zoom)
	if PcLook.build():
		PcLook.reticle(arena.match_seat)
		arena.chase_tilt = clampf(game_settings.pc_tilt, arena.TILT_RANGE.x, arena.TILT_RANGE.y) if game_settings.pc_tilt > 0.0 else arena.TILT
		arena.chase_reach = clampf(game_settings.pc_reach, 0.6, 1.8)
		arena.sit([arena.Seat.SHOULDER, arena.Seat.EYES, arena.Seat.BEHIND][game_settings.pc_view] if arena.match_seat and hud.desk() else arena.Seat.BEHIND)
	elif game_settings.view_chase and arena.match_seat and not arena.chase:
		arena.set_chase(true)

# How far the player keeps pulling in past the closest zoom before the camera drops behind
# the pilot (third person), and how far it has to be pushed back out to leave it.
const CHASE_PAST = 1.35
const CHASE_LEAVE = 0.72
var chase_push = 1.0

func steer_camera(dt: float) -> void:
	# Steered on the map itself: a finger dragged sideways turns round the arena, up pulls
	# in, down pulls back; two fingers pinch. Pulling in past the closest zoom puts the
	# camera behind the pilot, following it and looking where it aims; pulling back out
	# leaves. The turn and zoom are kept for the next match; a double tap puts them back.
	if mode == "menu":
		return
	if on_pilot():
		# The wheel brings the camera nearer or takes it further; the middle button puts it back.
		arena.chase_reach = 1.0 if hud.camera_reset else clampf(arena.chase_reach / hud.camera_zoom, 0.6, 1.8)
		if hud.camera_reset:
			arena.chase_tilt = arena.TILT
		game_settings.pc_tilt = arena.chase_tilt
		game_settings.pc_reach = arena.chase_reach
		hud.camera_reset = false
		hud.camera_zoom = 1.0
		hud.camera_drag = Vector2.ZERO
		return
	if hud.camera_reset:
		hud.camera_reset = false
		game_settings.view_yaw = 0.0
		game_settings.view_zoom = 1.0
		game_settings.view_chase = false
		leave_chase()
		arena.steer_view(0.0, 1.0)
		save_game_settings()
		return
	var drag: Vector2 = hud.camera_drag
	var pinch: float = hud.camera_zoom
	hud.camera_drag = Vector2.ZERO
	hud.camera_zoom = 1.0
	arena.chase_held = not hud.camera_touches.is_empty()
	# The turn is a look, not a setting: let go and the view swings back to its seat
	# (the zoom stays where it was left).
	if not arena.chase and hud.camera_touches.is_empty() and game_settings.view_yaw != 0.0:
		game_settings.view_yaw = lerpf(game_settings.view_yaw, 0.0, 1.0 - exp(-dt * 5.0))
		if absf(game_settings.view_yaw) < 0.002:
			game_settings.view_yaw = 0.0
		arena.steer_view(game_settings.view_yaw, game_settings.view_zoom)
	if drag == Vector2.ZERO and is_equal_approx(pinch, 1.0):
		# Saved once the finger lifts: saving syncs the HUD, which drops every touch, and a
		# held look (or stick) would snap back as if let go.
		if hud.camera_moved and hud.camera_touches.is_empty():
			hud.camera_moved = false
			save_game_settings()
		return
	hud.camera_moved = true
	var step: float = exp(-drag.y * 0.006) * pinch
	if arena.chase:
		# Sideways looks round the pilot (it swings back when the finger lifts); only a
		# mostly vertical pull back, or a pinch, leaves third person.
		arena.chase_look = clampf(arena.chase_look - drag.x * 0.006, -arena.CHASE_LOOK_MAX, arena.CHASE_LOOK_MAX)
		if is_zero_approx(drag.y) and is_equal_approx(pinch, 1.0):
			return
		chase_push = chase_push * step if step < 1.0 else 1.0
		if chase_push < CHASE_LEAVE:
			game_settings.view_zoom = arena.VIEW_ZOOM_MAX * 0.9
			leave_chase()
		return
	game_settings.view_yaw = clampf(game_settings.view_yaw - drag.x * 0.005, -arena.VIEW_YAW_MAX, arena.VIEW_YAW_MAX)
	var wanted: float = game_settings.view_zoom * step
	if wanted > arena.VIEW_ZOOM_MAX and game_settings.view_zoom >= arena.VIEW_ZOOM_MAX - 0.001:
		chase_push *= step
		if chase_push > CHASE_PAST:
			chase_push = 1.0
			game_settings.view_chase = true
			arena.set_chase(true)
	else:
		chase_push = 1.0
	game_settings.view_zoom = clampf(wanted, arena.VIEW_ZOOM_MIN, arena.VIEW_ZOOM_MAX)
	arena.steer_view(game_settings.view_yaw, game_settings.view_zoom)

func leave_chase() -> void:
	chase_push = 1.0
	game_settings.view_chase = false
	if arena.chase:
		arena.set_chase(false)
		frame_arena()

func change_difficulty(level: int) -> void:
	game_settings.configure(level, game_settings.aim_guide)
	rules.ai_level = game_settings.difficulty
	if level_index >= 0 and story_run.is_empty():
		rules.ai_profile = Campaign.ai_profile(level_index, game_settings.difficulty)
	elif quick_live:
		rules.ai_profile = quick_profile(quick_boss)
	save_game_settings()

func sync_assist() -> void:
	# PvE and PvP alike: only the pilot on this device gets the magnetism.
	rules.assist_team = local_team if (game_settings.aim_assist and mode != "menu") else -1

func change_guide(on: bool) -> void:
	game_settings.configure(game_settings.difficulty, on)
	arena.guide_enabled = on
	save_game_settings()

func change_fire_layout(control: int, radius_scale: float, x: float, y: float) -> void:
	game_settings.fire_control = clampi(control, 0, 1)
	game_settings.fire_size = clampf(radius_scale, 0.7, 1.5)
	game_settings.fire_x = clampf(x, 0.0, 1.0)
	game_settings.fire_y = clampf(y, 0.0, 1.0)
	save_game_settings()

func change_feedback(camera: int, haptics: bool, automatic: bool, volume: float) -> void:
	game_settings.camera_feedback = camera
	game_settings.haptics = haptics
	if not haptics: stop_haptics()
	game_settings.auto_fire = automatic
	game_settings.sfx_volume = volume
	hud.story_voice_db = linear_to_db(maxf(volume, 0.0001))
	hud.story_haptics = haptics
	arena.shake_scale = [0.0, 0.45, 1.0][camera]
	if camera == 0: arena.shakes.clear()
	mouse_firing = false
	clear_shots()
	save_game_settings()

## The music and the arena have just been stopped (each player does it as it leaves): the sound's own thread gets the moment it
## needs to let go of them, or the engine closes with their files still open.
func _exit_tree() -> void:
	OS.delay_msec(45)

func change_place_volume(volume: float) -> void:
	game_settings.place_volume = volume
	place.volume = volume
	place.alone = not music.enabled or music.volume < 0.05
	place.sample()
	save_game_settings()

func change_effects(full: bool) -> void:
	game_settings.effects_full = full
	feel.intensity = 1.0 if full else 0.6
	save_game_settings()

var feel_panel

func open_feel_tuning() -> void:
	if not is_instance_valid(feel_panel):
		feel_panel = preload("res://scripts/ui/feel_panel.gd").new()
		hud.add_child(feel_panel)
	feel_panel.open(feel)

func haptic(milliseconds: int, strength: float) -> void:
	if not game_settings.haptics or mode == "menu" or not OS.has_feature("android"):
		return
	var now = Time.get_ticks_msec()
	if now < haptic_next_ms and strength <= haptic_strength: return
	haptic_next_ms = now + maxi(110, milliseconds + 55)
	haptic_strength = strength
	haptic_pulse_until = now + milliseconds
	sustained_next_ms = haptic_pulse_until + 15
	Input.vibrate_handheld(milliseconds, strength)

func stop_haptics() -> void:
	if OS.has_feature("android"): Input.vibrate_handheld(0)
	sustained_haptic = false
	sustained_next_ms = 0
	haptic_pulse_until = 0
	haptic_next_ms = 0

static func sustained_haptic_profile(state: Dictionary) -> Vector3:
	# x = pulse duration, y = refresh interval in ms, z = amplitude.
	# Beam pulses overlap for a continuous feel; other powers keep a distinct rhythm.
	if state.laser_time > 0.0: return Vector3(130, 95, 0.20)
	if state.ultimate_time > 0.0:
		match String(state.ultimate_id):
			"sun_ray": return Vector3(150, 105, 0.32)
			"sun_beam": return Vector3(120, 105, 0.24)
			"singularity": return Vector3(65, 170, 0.25)
	if state.rapid_time > 0.0: return Vector3(12, 115, 0.17)
	if state.surge_time > 0.0: return Vector3(20, 190, 0.20)
	return Vector3.ZERO

func update_sustained_haptics() -> void:
	if not OS.has_feature("android"): return
	if not game_settings.haptics or mode == "menu" or pve_paused or hud.video_overlay.visible or not get_window().has_focus():
		if sustained_haptic or haptic_pulse_until > 0: stop_haptics()
		return
	var now = Time.get_ticks_msec()
	var profile = sustained_haptic_profile(rules.powers[local_team]) if rules.phase == "play" else Vector3.ZERO
	if profile == Vector3.ZERO:
		if sustained_haptic:
			# Do not cancel a stronger goal/impact pulse that replaced the beam.
			if now >= haptic_pulse_until: Input.vibrate_handheld(0)
			sustained_haptic = false
		return
	if now < sustained_next_ms or now < haptic_pulse_until: return
	Input.vibrate_handheld(int(profile.x), profile.z)
	sustained_haptic = true
	sustained_next_ms = now + int(profile.y)

func update_feedback_mix(dt: float) -> void:
	release_focus = maxf(0.0, release_focus - dt)
	var focus = release_focus > 0.0
	for state in rules.powers:
		if state.ultimate_windup > 0.0 and state.ultimate_windup < 0.18: focus = true
	arena_duck_db = move_toward(arena_duck_db, feel.get_value("ultimate_duck_db") if focus else 0.0, dt * (70.0 if focus else 24.0))
	var volume = linear_to_db(maxf(game_settings.sfx_volume, 0.0001))
	for voice in audio_voices:
		if voice.playing:
			voice.volume_db = float(voice.get_meta("mix_gain", -18.0)) + volume + (arena_duck_db if voice.get_meta("secondary", false) else 0.0)

## The sound of the arena: there while the match is, a breath of it in a pause (in the options, as it is: that is where its
## volume is chosen).
func follow_place() -> void:
	if mode == "menu" or not is_instance_valid(arena) or rules.players.size() < 2:
		place.leave()
		return
	place.visit(ArenaTheme.id_for(arena.map), arena.map.has("corrupted"))
	place.volume = game_settings.place_volume
	place.alone = not music.enabled or music.volume < 0.05
	place.hushed = (pve_paused and not hud.video_overlay.visible) or network_status != ""

func change_sensitivity(level: int) -> void:
	game_settings.configure(game_settings.difficulty, game_settings.aim_guide, level)
	save_game_settings()

func save_game_settings() -> void:
	if game_settings.save_preferences() != OK:
		hud.video_note.text = "Aplicado nesta sessão. Não foi possível guardar as opções."
	hud.sync_game(game_settings)

func change_audio(on: bool, volume: float) -> void:
	music.configure(on, volume)
	var error = music.save_preferences()
	hud.sync_audio(music)
	if error != OK:
		hud.video_note.text = "Aplicado nesta sessão. Não foi possível guardar as opções."

func change_comic_style(on: bool) -> void:
	if video.comic == on:
		return
	video.comic = on
	video.apply_look()
	video.save_preferences()
	if not on:
		ComicLook.uninstall(get_tree())
	# Materials, ink hulls and the grade are all chosen as the world is built: start again.
	get_tree().reload_current_scene()

func change_floor_marks(on: bool) -> void:
	video.floor_marks = on
	change_video(video.fps, video.quality, video.vsync, video.show_fps, video.shadows)

func change_battery_saver(on: bool) -> void:
	video.battery_saver = on
	change_video(video.fps, video.quality, video.vsync, video.show_fps, video.shadows)

## The PC build: the whole screen or a window (Options, F11 or Alt+Enter).
func set_fullscreen(on: bool) -> void:
	video.fullscreen = on
	video.save_preferences()
	PcLook.place_window(get_window(), on)
	hud.sync_video(video)

func change_video(fps: int, quality: int, sync: bool, counter: bool, shadows: bool = false) -> void:
	video.configure(fps, quality, sync, counter, 1 if shadows else 0)
	video.apply(get_viewport(), arena)
	hud.smooth = video.smooth_hud
	hud.queue_redraw()
	var error = video.save_preferences()
	hud.sync_video(video)
	if error != OK:
		hud.video_note.text = "Aplicado nesta sessão. Não foi possível guardar as opções."

func play_events() -> void:
	# Sound and spectacle for whatever just happened. The host runs this off its own
	# simulation; the client runs it off the events the host ships with each snapshot,
	# which is the only way it sees a power go off at all.
	for event in rules.events:
		ArenaView.CombatFinish.event(arena, event, rules)
		if event.kind == "shot":
			# weapon_fired: the one moment every layer answers at once — sound, recoil,
			# muzzle, camera, button and (when the player pulls the trigger themselves) a
			# micro pulse under the thumb. Auto-fire gets no buzz: it would never stop.
			var team = int(event.team)
			# Which robot fired: a leader (its team) or, on the 3 v 3 arena, a wingman. There
			# the player only watches, so no shot is theirs.
			var pilot = int(event.get("pilot", team))
			var mine = team == local_team and pilot == local_team and not hud.spectating
			arena.shot_feedback(team, mine, pilot)
			if int(event.get("power", 0)) == 4:
				arena.sniper_fire(pilot)
			if mine:
				hud.fire_age = 0.0
				if not game_settings.auto_fire:
					haptic(int(feel.get_value("haptic_fire_ms")), feel.get_value("haptic_fire_strength"))
			var skin = int(arena.unit_skins[team])
			# Intermediate opponents share the Aurora base, never a missing sample.
			if skin >= Skins.CATALOG.size(): skin = 0
			skin = Skins.base_of(skin)
			var variant = int(shot_variants[team]) % 3
			shot_variants[team] += 1
			play_tone("shot_%d_%d" % [skin, variant], (0.0 if mine else (-9.0 if rules.squad else (0.0 if team == local_team else -5.0))), true)
		elif event.kind == "boost":
			play_tone("boost")
			arena.boost_hit(event.p)
		elif event.kind in ["bounce", "spent"]:
			# A ricochet tells the trajectory; it never competes with a break.
			arena.impact_feedback(event)
			play_tone("metal" if event.get("surface", "") == "obstacle" else "ricochet", -1.5, true)
			if int(event.get("power", 0)) == 6:
				arena.ricochet_spark(event.p, event.get("heading", Vector2.UP))
		elif event.kind == "player_hit":
			arena.impact_feedback(event)
			play_tone("shield")
		elif event.kind == "power":
			# Both sides are announced: a power launched at you should never be silent.
			arena.power_flash(event.p, String(event.get("id", "")), ArenaView.CombatFinish.event_pilot(arena, event, rules))
			var ability_cue = "ability_" + String(event.get("id", ""))
			play_tone(ability_cue if tones.has(ability_cue) else "power")
			arena.shake_level(GameFeel.Level.POWER)
			if int(event.team) == local_team: haptic(int(feel.get_value("haptic_power_ms")), feel.get_value("haptic_power_strength"))
		elif event.kind == "laser":
			arena.laser_beam(event.p, event.heading, event.team, bool(event.get("drone", false)))
			play_tone("laser_tick", -2.0)
		elif event.kind == "rebuild":
			var back: Array = event.bricks.map(func(i): return rules.bricks[i].p)
			arena.rebuild_flash(back)
			for spot in back:
				arena.gain_mark(spot, int(event.get("gain", 0)), Rules.power_color("rebuild"))
		elif event.kind == "mirror":
			arena.impact_feedback(event)
			play_tone("shield")
		elif event.kind == "shock":
			arena.shock_pulse(event.p)
		elif event.kind == "ultimate_charge":
			# Two seconds of rising charge, heard by both sides. First comes the card of whoever calls it, and the charge
			# is heard when the match picks up again.
			var own_blow: bool = int(event.team) == local_team
			var caller: int = ArenaView.CombatFinish.event_pilot(arena, event, rules)
			if event.get("echo", false) or not hud.announce_ultimate(int(arena.unit_skins[caller]) if caller < arena.unit_skins.size() else -1, String(event.get("id", "")), int(event.team)):
				play_tone("charging")
			else:
				play_tone("ult_card", 0.0 if own_blow else -2.0)
				arena.schedule(Rules.CARD_HOLD, func(): play_tone("charging"))
				if own_blow:
					haptic(34, 0.5)
		elif event.kind == "ultimate":
			# The arena steps back for a beat so the ultimate's own sound comes through.
			release_focus = feel.get_value("ultimate_duck_seconds")
			arena.shake_level(GameFeel.Level.ULTIMATE)
			arena.ultimate_accent(event.p, String(event.get("id", "")), ArenaView.CombatFinish.event_pilot(arena, event, rules))
			if String(event.get("id", "")) == "plunder":
				# The GANCHO's anchor goes out on its chain to hook the far wall.
				arena.plunder_anchor(rules, int(event.team), ArenaView.CombatFinish.event_pilot(arena, event, rules))
			elif String(event.get("id", "")) == "meteors":
				arena.open_sky(int(event.team), ArenaView.CombatFinish.event_pilot(arena, event, rules))
			if int(event.team) == local_team:
				haptic(48 if String(event.get("id", "")) in ["meteors", "sun_ray", "sun_beam", "singularity"] else 30, 0.55)
			# A hard-mode skin's ultimate sounds deeper and heavier than its boss's.
			var hard_skin = Skins.CATALOG[clampi(int(arena.unit_skins[int(event.team)]), 0, Skins.CATALOG.size() - 1)].has("hard_of") if int(arena.unit_skins[int(event.team)]) < Skins.CATALOG.size() else false
			var pitch = 0.8 if hard_skin else 1.0
			play_tone("unleash", 0.0, false, pitch)
			place.hold(6.0)
			if tones.has(String(event.get("id", ""))):
				play_tone(String(event.id), 1.5 if hard_skin else 0.0, false, pitch)
		elif event.kind == "sun_ray":
			# The beam is drawn from the gun; this is the discharge around it.
			arena.sun_ray(event.p, event.heading, event.width)
			play_tone("sun_tick")
		elif event.kind == "meteor":
			arena.meteor_fall(event.p, event.radius, randf() < 0.5)
			if int(event.team) == local_team: haptic(28, 0.38)
			# Fourteen rocks in a second would be a wall of noise: every other one sounds.
			if randf() < 0.5:
				play_tone("meteor")
		elif event.kind == "thunder":
			arena.thunder_bolt(event.p, event.radius)
			arena.beat_drum(rules, int(event.team))
			if int(event.team) == local_team: haptic(35, 0.55)
			play_tone("thunder")
		elif event.kind == "singularity":
			arena.singularity_open(event.p)
		elif event.kind == "singularity_wave":
			arena.singularity_wave(event.p, int(event.index), float(event.seconds))
			if int(event.team) == local_team: haptic(45, 0.50)
			play_tone("void_wave")
		elif event.kind == "swallow":
			arena.singularity_swallow(event.p)
		elif event.kind == "turret_shot":
			# Lighter than the pilot's gun, so a wall of sentry fire stays readable.
			play_tone("sentry")
		elif event.kind == "turret_hit":
			play_tone("power")
		elif event.kind == "turret_down":
			arena.sentry_down(event.p, int(event.team))
			play_tone("blast")
		elif event.kind == "bloom":
			arena.bloom_flash(event.bricks.map(func(i): return rules.bricks[i].p), event.heal)
		elif event.kind == "plunder":
			arena.plunder_flash(event.team)
		elif event.kind == "surge":
			arena.surge_flash(event.p)
			arena.gain_mark(event.p, int(event.get("gain", 0)), Rules.power_color("surge"))
			play_tone("boost")
		elif event.kind == "missile_launch":
			arena.missile_launch(int(event.team), event.at, float(event.seconds))
			if int(event.team) == local_team: haptic(18, 0.3)
			play_tone("volley")
		elif event.kind == "missile":
			arena.rocket_impact(event.p, float(event.radius), false)
			play_tone("blast")
		elif event.kind == "bazooka_fire":
			arena.bazooka_fire(int(event.team), event.at, float(event.seconds), float(event.windup))
			if int(event.team) == local_team: haptic(40, 0.6)
		elif event.kind == "bazooka":
			arena.rocket_impact(event.p, float(event.radius), true)
			if int(event.team) == local_team: haptic(45, 0.6)
			play_tone("void_burst")
		elif event.kind == "volley":
			arena.volley_flash(event.p, event.heading)
			if int(event.team) == local_team: haptic(18, 0.30)
			play_tone("power")
		elif event.kind == "weld":
			var mended: Array = event.bricks.map(func(i): return rules.bricks[i].p)
			arena.weld_flash(mended)
			for spot in mended:
				arena.gain_mark(spot, int(event.get("heal", 0)), Rules.power_color("weld"))
			play_tone("ability_weld")
		elif event.kind == "freeze":
			arena.frost_flash(event.p)
			play_tone("ability_freeze")
		elif event.kind == "magnet":
			arena.magnet_flash(event.p)
			play_tone("ability_magnet")
		elif event.kind == "thorns":
			arena.thorns_flash(int(event.team))
			play_tone("ability_thorns")
		elif event.kind == "thorns_bite":
			arena.burst(event.p, Rules.power_color("thorns"), false)
		elif event.kind == "plating":
			arena.plating_flash(event.team)
			arena.gain_mark(event.p, int(event.get("gain", 0)), Rules.power_color("plating"))
			play_tone("power")
		elif event.kind == "shock_wave":
			arena.shock_wave(event.p, event.get("marks", []), 1 - int(event.team))
			play_tone("void_burst")
		elif event.kind == "plunder_land":
			arena.plunder_land(event.team)
			play_tone("power")
		elif event.kind == "drain":
			arena.drain_beam(event.get("from", event.p), event.p, bool(event.get("interrupted", false)))
			if event.get("interrupted", false):
				play_tone("void_burst")
		elif event.kind == "emp":
			arena.emp_flash(event.get("target", event.p))
		elif event.kind == "mortar_launch":
			arena.mortar_shell(event.p, event.target, float(event.get("flight", 0.9)))
		elif event.kind == "mortar":
			arena.mortar_impact(event.p, float(event.get("radius", 1.0)))
			arena.shake_level(GameFeel.Level.POWER)
			play_tone("blast")
		elif event.kind == "cluster":
			arena.cluster_flash(event.p)
			play_tone("blast", -4.0)
		elif event.kind == "absorb":
			arena.absorb_flash(event.p, int(event.team))
			play_tone("shield", -3.0, true)
		elif event.kind == "immune":
			arena.immune_flash(event.p, true)
		elif event.kind == "drone":
			arena.looks.drone_arrives(event.p, int(event.team))
		elif event.kind == "drone_shot":
			arena.looks.drone_shot(int(event.team), event.heading)
			play_tone("sentry", -6.0, true)
		elif event.kind == "acid":
			arena.looks.acid_flash(event.p, ArenaView.CombatFinish.event_pilot(arena, event, rules))
		elif event.kind == "corrode":
			arena.looks.corrode(event)
			play_tone("corrode", -4.0, true)
		elif event.kind == "echo":
			arena.looks.echo_flash(event.p, String(event.get("id", "")), ArenaView.CombatFinish.event_pilot(arena, event, rules))
		elif event.kind == "combo":
			# Two powers that were made for each other: the arena stops for a blink and the name of it fills the screen.
			arena.looks.combo_burst(event)
			arena.shake_level(GameFeel.Level.ULTIMATE)
			var grade: int = int(event.get("grade", 1))
			hud.announce_combo(String(event.id), int(event.team), grade, int(event.team) == local_team and not hud.spectating and power_shop.learn_combo(String(event.id), grade))
			play_tone("combo_perfect" if grade >= 2 else "combo", 0.0 if int(event.team) == local_team else -4.0)
			if int(event.team) == local_team: haptic(70 if grade >= 2 else 45, 0.95 if grade >= 2 else 0.7)
		elif event.kind == "chain":
			# The third link, on a beat of its own: the biggest thing two thumbs can do.
			arena.looks.chain_burst(event)
			arena.shake_level(GameFeel.Level.DECISIVE)
			hud.announce_chain(event.get("ids", []), int(event.team), int(event.get("grade", 1)))
			play_tone("combo_perfect", 1.5 if int(event.team) == local_team else -4.0, false, 1.12)
			if int(event.team) == local_team: haptic(110, 1.0)
		elif event.kind == "combo_hit" and int(event.team) == local_team:
			# From the second in a row, how many: each one closes faster than the last.
			var run: int = int(event.get("run", 1))
			hud.show_timing(int(event.get("power", 0)), tr("PERFEITO" if int(event.get("grade", 1)) >= 2 else "BOM") + ("  ×%d" % run if run > 1 else ""), true)
		elif event.kind == "combo_miss" and int(event.team) == local_team:
			hud.show_timing(int(event.get("power", 0)), "TARDE" if event.get("late", false) else "CEDO", false)
			play_tone("beat_miss", -2.0)
		elif event.kind == "immune_block":
			arena.immune_block(int(event.team), event.p)
			play_tone("shield")
		elif event.kind == "sniper_hit":
			arena.sniper_hit(event.p, event.get("heading", Vector2.UP))
		elif event.kind == "power_ready" and event.team == local_team:
			play_tone("ready")
		elif event.kind in ["brick", "brick_hit"]:
			if event.get("soaked", false) and rules.powers[int(event.team)].dome_time > 0:
				arena.dome_ripple(int(event.team), event.p)
			arena.impact_feedback(event)
			impact_variant = (impact_variant + 1) % 3
			if event.get("soaked", false):
				play_tone("shield", 0.0, true)
			else:
				# THOCK on every hit; when the brick gives, the CRACK lands a beat after it.
				play_tone("hit_" + str(impact_variant), 0.0, true)
				if event.kind == "brick":
					var crack = "break_" + str(impact_variant)
					arena.schedule(0.028, func(): play_tone(crack, 0.0, true))
			if event.kind == "brick":
				var team = int(event.team)
				break_times[team] = rules.elapsed
				# The player feels the bricks they break, not their own wall crumbling.
				if team != local_team: haptic(int(feel.get_value("haptic_destroy_ms")), feel.get_value("haptic_destroy_strength"))
			if event.get("defense_open", false):
				arena.schedule(feel.get_value("hitstop_last_brick"), func(): play_tone("defense"))
				haptic(int(feel.get_value("haptic_destroy_ms")) + 14, minf(1.0, feel.get_value("haptic_destroy_strength") + 0.15))
				hud.defense_notice = "DEFESA ABERTA — ATACA A BALIZA!" if int(event.team) != local_team else "A TUA BALIZA ESTÁ DESPROTEGIDA!"
				hud.defense_notice_time = 1.25
			if int(event.get("bite", 0)) > 0:
				arena.damage_mark(int(event.team), event.p, int(event.bite))
		elif event.kind == "explosion":
			arena.explosion(event.p, event.radius)
			play_tone("blast")

func local_command() -> Dictionary:
	if backgrounded or remote_backgrounded or hud.video_overlay.visible or pve_paused:
		# Drop anything tapped while the match was on hold.
		hud.take_power()
		hud.fire_tap = false
		hud.fire_id = -1
		return {"move": Vector2.ZERO, "fire": false, "power": -1}
	# Past a small dead zone the pilot leaves at once: the first sliver of the push is
	# already worth a third of the speed, so nudging the stick never feels like nothing
	# happened. From there it climbs almost straight to a full run.
	var stick: float = hud.move_vector.x
	var response = 0.0
	if absf(stick) > STICK_DEADZONE:
		var push = (absf(stick) - STICK_DEADZONE) / (1.0 - STICK_DEADZONE)
		response = signf(stick) * lerpf(STICK_FLOOR, 1.0, pow(push, 1.2)) * game_settings.sensitivity_scale()
	else:
		# Thumb still: let the magnetism settle the pilot on the target it is beside.
		response = magnet_pull()
	# The second PvP pilot looks at the arena from the other end, so right on their screen
	# is left in the world. The magnet already speaks world directions and is left alone.
	var screen_side = -1.0 if arena.view_team == 1 else 1.0
	if absf(stick) > STICK_DEADZONE:
		response *= screen_side
	var move = Vector2(response, 0)
	if DisplayServer.get_name() != "headless":
		var keys = Vector2(float(Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)), float(Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP)))
		if PcLook.build():
			if arena.sideways and not arena.chase:
				# The field lies along the screen: the pilot runs up and down it.
				keys.x = clampf(keys.x + keys.y, -1.0, 1.0)
			if keys.x != 0.0:
				mouse_leads = false
				mouse_travel = 0.0
				mouse_goal = rules.players[local_team].angle
			elif mouse_leads and is_zero_approx(stick):
				move = Vector2(goal_pull() if on_pilot() else mouse_pull(), 0)
		move += keys * screen_side
	# Manual fire: every tap is one shot, from the button, the joystick, the mouse or the
	# space bar.
	pending_clicks += hud.fire_taps
	hud.fire_taps = 0
	var clicks: int = 0 if game_settings.auto_fire else mini(pending_clicks, MAX_QUEUED_SHOTS)
	pending_clicks = 0
	var fire: bool = game_settings.auto_fire
	if mode != "client":
		for click in range(clicks):
			queue_shot(local_team)
		fire = fire or take_queued_shot(local_team)
	return {"move": Vector2(clampf(move.x, -1, 1), 0), "fire": fire, "tap": clicks > 0, "clicks": clicks, "manual": not game_settings.auto_fire, "power": read_power()}

func queue_shot(team: int) -> void:
	queued_shots[team] = mini(int(queued_shots[team]) + 1, MAX_QUEUED_SHOTS)
	queued_until[team] = Time.get_ticks_msec() + FIRE_BUFFER_MS

func take_queued_shot(team: int) -> bool:
	if int(queued_shots[team]) <= 0:
		return false
	if Time.get_ticks_msec() > int(queued_until[team]):
		# Taps from long ago are not fired late: that would feel like the gun going off by itself.
		queued_shots[team] = 0
		return false
	if not rules.can_fire(team, 1.0 / Engine.physics_ticks_per_second):
		return false
	queued_shots[team] = int(queued_shots[team]) - 1
	# The next tap in the queue gets its own window from here.
	queued_until[team] = Time.get_ticks_msec() + FIRE_BUFFER_MS
	return true

func clear_shots() -> void:
	queued_shots = [0, 0]
	queued_until = [0, 0]
	pending_clicks = 0

func read_power() -> int:
	# A key pressed a moment too early — during the countdown, or while another power is
	# still running — used to be swallowed without a word. It is now held for half a
	# second and tried again, which is the difference between a power that feels broken
	# and one that simply waited its turn.
	var asked: int = hud.take_power()
	if asked >= 0:
		held_power = asked
		held_power_until = Time.get_ticks_msec() + POWER_HOLD_MS
	if held_power < 0:
		return -1
	if Time.get_ticks_msec() > held_power_until:
		held_power = -1
		return -1
	if not rules.can_activate_power(local_team, held_power):
		return -1
	var ready = held_power
	held_power = -1
	return ready

# The arc's stops at this arena's accelerators: [[map, team], [angle...]].
var boost_stops: Array = []

func magnet_pull() -> float:
	# With the thumb nearly still, the pilot eases onto the nearest place that points at a
	# brick or at an accelerator, instead of hovering a hair beside it. It never fights a
	# real push of the stick.
	if not game_settings.aim_assist or rules.players.size() <= local_team:
		return 0.0
	var player: Dictionary = rules.players[local_team]
	var best = INF
	var best_gap = MAGNET_ANGLE
	if boost_stops.is_empty() or boost_stops[0] != [rules.map.get("id", ""), local_team]:
		boost_stops = [[rules.map.get("id", ""), local_team], rules.boost_angles(local_team)]
	for angle in rules.firing_angles(local_team).map(func(option): return option.angle) + boost_stops[1]:
		var gap: float = absf(angle - player.angle)
		if gap < best_gap:
			best_gap = gap
			best = angle
	if best == INF:
		return 0.0
	return clampf((best - player.angle) * 5.0, -0.35, 0.35)

func _physics_process(dt: float) -> void:
	if backgrounded or remote_backgrounded or mode == "menu":
		return
	if mode == "pve" and (hud.video_overlay.visible or pve_paused):
		return
	if mode == "client" and not connected and online_state in ["waiting", "ended"]:
		online_wait += dt
		# Nobody in the queue for a while: the AI is offered, always named as the AI.
		hud.offer_ai = online_state == "waiting" and online_room == "" and online_wait >= Online.OFFER_AI_AFTER
		return
	if mode == "client" and not connected:
		connection_timer -= dt
		if connection_timer <= 0:
			return_to_menu("A ligação demorou demasiado. Vê se os dois telemóveis estão no mesmo Wi-Fi.")
		return
	if mode == "host" and not connected:
		return
	if mode == "host" and duel_mounting and not duel_open and hud.in_room() and (rival_has_room or rival_known):
		return      # they are choosing, for as long as they like
	if mode == "host" and duel_mounting:
		duel_patience -= dt
		if duel_ready[0] and duel_patience < DUEL_PATIENCE - 0.8:
			network_status = "O outro telemóvel está a preparar a arena…"
		if duel_patience <= 0.0:
			if duel_open:
				begin_duel()
			else:
				# It came in and never said who it is: a game of another version, which cannot follow this one.
				return_to_menu("O outro telemóvel tem outra versão do jogo.")
		return
	var command = local_command()
	if mode == "client":
		for click in range(int(command.get("clicks", 0))):
			submit_fire_tap.rpc_id(1)
		if command.power >= 0:
			submit_power.rpc_id(1, command.power)
		network_tick += dt
		if network_tick >= 1.0 / 30:
			network_tick = 0
			submit_input.rpc_id(1, command.move, command.fire)
		return
	rules.cinematic = true
	if mode == "pve" and rules.squad:
		# 3 contra 3: every pilot is the AI's, the player's seat included - they watch.
		var squad_commands: Array = []
		for index in range(rules.players.size()):
			if index == local_team and not hud.spectating:
				squad_commands.append(command)
			else:
				squad_commands.append(rules.squad_command(index) if not pause_ai else {"move": Vector2.ZERO, "fire": false})
		arena.capture_motion(rules)
		rules.step(dt, squad_commands)
		play_events()
		return
	var other: Dictionary
	if mode == "pve":
		other = rules.ai_command() if not pause_ai else {"move": Vector2.ZERO, "fire": false}
	else:
		remote_age += dt
		var stale = remote_age >= 0.35
		# The rival's key gets the same half second of patience the local one does: pressed
		# during the countdown, or while another power is running, it used to vanish on the
		# host without the guest ever knowing why.
		var remote_slot = -1
		if remote_power >= 0:
			if Time.get_ticks_msec() > remote_power_until:
				remote_power = -1
			elif rules.can_activate_power(1 - local_team, remote_power):
				remote_slot = remote_power
				remote_power = -1
		# The guest's taps are manual shots like the host's own: without the flag the host fired
		# them at the slower automatic cadence, so only the host had the quick tap fire.
		var remote_tap = false if (not stale and remote_command.fire) else take_queued_shot(1 - local_team)
		other = {"move": Vector2.ZERO if stale else remote_command.move, "fire": (false if stale else remote_command.fire) or remote_tap, "manual": remote_tap, "power": remote_slot}
	arena.capture_motion(rules)
	# A guest's finger reaches the host a moment late: the beat of a combo is that much wider for it.
	rules.timing_slack = [0.0, 0.0]
	if mode == "host":
		rules.timing_slack[1 - local_team] = 0.05
	rules.step(dt, [command, other])
	if story_run.has("episode"):
		step_filler()
	bank_bricks()
	play_events()
	if mode == "host":
		# Events happen every tick but packets leave at 20 Hz, so they are kept until the
		# next one goes out. Capped, because a meteor shower must not inflate a packet.
		queue_network_events(rules.events)
		network_tick += dt
		if network_tick >= 1.0 / LAN_SNAPSHOTS:
			network_tick = 0
			# Already-packed numeric arrays avoid a synchronous DEFLATE spike at every one.
			receive_state.rpc_id(remote_id, rules.network_snapshot())
			if not pending_events.is_empty():
				# A lost picture of the match is made good by the next one; a shot, a break or an ultimate is said once, so it
				# goes by the way where nothing is lost. (Together they were also too big for one Wi-Fi packet.)
				receive_events.rpc_id(remote_id, pending_events)
				pending_events = []

func queue_network_events(events: Array) -> void:
	# A single large ultimate can exceed the budget before the next packet is sent.
	var remaining = MAX_PENDING_EVENTS - pending_events.size()
	if remaining > 0:
		pending_events.append_array(events.slice(0, remaining))

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func submit_input(move: Vector2, firing: bool) -> void:
	if backgrounded or remote_backgrounded or mode != "host" or multiplayer.get_remote_sender_id() != remote_id:
		return
	if not move.is_finite():
		return
	remote_command = {"move": Vector2(clampf(move.x, -1, 1), 0), "fire": firing}
	remote_age = 0
	packets_received += 1

@rpc("any_peer", "call_remote", "reliable")
func submit_fire_tap() -> void:
	if not backgrounded and not remote_backgrounded and mode == "host" and multiplayer.get_remote_sender_id() == remote_id:
		queue_shot(1 - local_team)

@rpc("any_peer", "call_remote", "reliable")
func submit_power(power: int) -> void:
	# Reliable and separate: a dropped movement packet must not swallow a power.
	if backgrounded or remote_backgrounded or mode != "host" or multiplayer.get_remote_sender_id() != remote_id:
		return
	if power < 0 or power >= Rules.POWER_SLOTS:
		return
	remote_power = power
	remote_power_until = Time.get_ticks_msec() + POWER_HOLD_MS

@rpc("authority", "call_remote", "unreliable_ordered", 2)
func receive_state(data: Dictionary) -> void:
	if mode != "client" or backgrounded or remote_backgrounded:
		return
	arena.capture_motion(rules)
	if not rules.apply_network_snapshot(data):
		return
	# Online they come with the snapshot; over Wi-Fi on their own (receive_events).
	var carried = data.get("e")
	if typeof(carried) == TYPE_ARRAY:
		hear_events(carried)
	# The guest's broken bricks are worth as much as the host's.
	bank_bricks()
	visual_packet_age = 0.0
	packets_received += 1

@rpc("authority", "call_remote", "reliable", 3)
func receive_events(happened: Array) -> void:
	if mode == "client" and online_state == "" and not backgrounded and not remote_backgrounded:
		hear_events(happened)

func hear_events(happened: Array) -> void:
	# The client does not simulate, so without these it never sees a shot, a power or an
	# ultimate happen: no flash, no sound, nothing.
	for event in happened:
		if typeof(event) == TYPE_DICTIONARY and event.get("kind", "") == "room":
			hear_room(event)
	rules.events = happened.filter(func(event): return typeof(event) == TYPE_DICTIONARY and event.has("kind") and event.kind != "room")
	rules.catch_up(rules.events)
	play_events()

const IDLE_FPS = 30
# Nobody has touched the screen for this long on a resting screen: paint it at a crawl.
const DOZE_SECONDS = 25.0
const DOZE_FPS = 10
# While a finger is on a resting screen, and until what it threw comes to rest, that screen moves as smoothly as a match:
# the map of Voltara, the hangar's robot and the lists were being dragged at 30.
const TOUCH_SECONDS = 2.5
var last_touch_ms = -100000
# In the background: one frame a second, just enough to hear the system bring it back.
const BACKGROUND_FPS = 1
var last_input_ms = 0
var backgrounded = false
var remote_backgrounded = false
var foreground_process_mode = Node.PROCESS_MODE_INHERIT
var foreground_bus_muted = false
var screen_kept_on = true

func idle_frame_rate() -> void:
	# Outside a live match — menu, shop, skins, pause, a finished round — the screen is
	# nearly still, and there is no reason to paint it 120 times a second. Left alone it
	# dozes at 10, and it lets the phone switch the screen off like any other app; only a
	# live match keeps the screen awake.
	if backgrounded:
		if Engine.max_fps != BACKGROUND_FPS:
			Engine.max_fps = BACKGROUND_FPS
		return
	var resting: bool = mode == "menu" or pve_paused or remote_backgrounded or hud.video_overlay.visible or network_status != "" \
		or (rules != null and rules.phase == "finished")
	var dozing: bool = resting and Time.get_ticks_msec() - last_input_ms > DOZE_SECONDS * 1000.0
	var wanted: int = (DOZE_FPS if dozing else IDLE_FPS) if resting else video.runtime_fps
	if resting and not remote_backgrounded and Time.get_ticks_msec() - last_touch_ms < TOUCH_SECONDS * 1000.0:
		wanted = maxi(mini(video.target_fps(), 60), IDLE_FPS)
	# A rank emblem turning into the next is the one quick thing on a resting screen: it moves as smoothly as a match.
	elif resting and (hud.emblem_turning() or (hud.in_room() and hud.room().lively())):
		wanted = maxi(mini(video.target_fps(), 60), IDLE_FPS)
	if palco != null:
		wanted = ScreenRate.limit(wanted)
	if PcLook.build():
		# A computer has no battery to spare: the menus move as smoothly as a match.
		wanted = video.runtime_fps
	if Engine.max_fps != wanted:
		Engine.max_fps = wanted
	# A match open on the Wi-Fi keeps the screen on too: asleep, the phone would drop out of the other one's list.
	var awake: bool = not resting or (mode == "host" and not connected)
	if screen_kept_on != awake:
		screen_kept_on = awake
		DisplayServer.screen_set_keep_on(awake)

# Automated runs without a screen (the tests) never see a tutorial; a test can force it.
var force_tutorials = false

# --- ECRÃ VS (match_intro.gd) ------------------------------------------------------------------
# Antes das partidas que se escolhem no menu (níveis, jogo rápido, coliseu, maratona): o ecrã VS
# mostra-se logo, a partida monta-se por baixo dele com a função de início de sempre (síncrona) e
# ele abre-se ao meio para a contagem. Sem ecrã (sem janela, nos testes, e no APK de treino), a partida
# começa no mesmo instante, como sempre.
var force_match_intro := false
var match_intro: CanvasLayer = null

func match_intro_allowed() -> bool:
	if OS.has_feature("treino"):
		return false
	return force_match_intro or DisplayServer.get_name() != "headless"

func with_intro(info_fn: Callable, start: Callable) -> void:
	if not match_intro_allowed() or match_intro != null:
		start.call()
		return
	var info: Dictionary = info_fn.call()
	if info.is_empty():
		start.call()
		return
	match_intro = MatchIntro.new()
	match_intro.setup(info, hud)
	add_child(match_intro)
	await get_tree().create_timer(MatchIntro.HOLD).timeout
	if not is_instance_valid(match_intro):
		match_intro = null
		return
	start.call()
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(match_intro):
		match_intro.close()
	match_intro = null

func level_intro(index: int) -> Dictionary:
	if not campaign.is_unlocked(index):
		return {}
	var level: Dictionary = Campaign.LEVELS[index]
	var number: int = Campaign.menu_levels().find(Campaign.menu_level(index)) + 1
	var info := {"you": int(skins.selected), "rival": int(level.boss), "world": ArenaTheme.id_for(level.map),
		"title": tr("NÍVEL %d") % number, "line": tr(String(level.name)), "tip": String(level.challenge)}
	if Campaign.is_minor(index):
		info["rival_name"] = tr(String(level.name)).to_upper()
	return info

func quick_intro(place: String, night: bool = false) -> Dictionary:
	return {"you": int(skins.selected), "rival": story_rival(Campaign.owner_of(place), night), "world": place, "night": night, "title": tr("JOGO RÁPIDO"), "line": tr(arena_name(place))}

func duel_intro() -> Dictionary:
	var place: String = ArenaTheme.id_for(Rules.pvp_map())
	return {"you": int(skins.selected), "rival": 0, "world": place, "title": tr("COLISEU · 1 CONTRA 1"), "line": tr(arena_name(place))}

func arena_name(place: String) -> String:
	return String(ArenaTheme.theme(place).get("name", ""))

## A maratona sorteia já o teu robô da ronda (begin_marathon_round usa-o), para o VS o mostrar.
func marathon_intro() -> Dictionary:
	marathon_next_skin = marathon_pick_player_skin()
	var boss: int = marathon.rival()
	var level: Dictionary = Campaign.LEVELS[Marathon.level_of(boss)]
	return {"you": marathon_next_skin, "rival": boss, "world": ArenaTheme.id_for(level.map), "title": tr("MARATONA"), "line": tr(arena_name(ArenaTheme.id_for(level.map)))}

func tutorials_allowed() -> bool:
	if OS.has_feature("treino"):
		return false
	return force_tutorials or DisplayServer.get_name() != "headless"

func maybe_privacy_prompt() -> void:
	# First launch (or a changed policy): the privacy question comes before any tour.
	if analytics.needs_prompt() and tutorials_allowed() and not hud.privacy_prompt_open():
		hud.show_privacy_prompt()

func choose_privacy(allow_analytics: bool, allow_errors: bool, source: String) -> void:
	analytics.set_consent(allow_analytics, allow_errors, source)
	sync_privacy()
	if source == "first_launch":
		maybe_lobby_tutorial()

func choose_language(code: String) -> void:
	var before = Localization.choose(code)
	if before != code:
		Analytics.track(EventSchema.LANGUAGE_CHANGED, {"from": before, "to": code, "source": "options"})
	sync_privacy()
	hud.language_changed()

func sync_privacy() -> void:
	hud.sync_privacy(analytics.privacy.analytics_allowed(), analytics.privacy.errors_allowed() or not analytics.privacy.decided, analytics.anonymous_id)

func maybe_lobby_tutorial() -> void:
	# The lobby tour, once per device, when the lobby is really on screen.
	if game_settings.tutorial_lobby or mode != "menu" or hud.tutorial_running() or hud.privacy_prompt_open() or not tutorials_allowed():
		return
	hud.start_tutorial("lobby")

func maybe_shop_tutorial() -> void:
	# The shop tour, once per device, the first time the PODERES shop opens (after it is laid out).
	if game_settings.tutorial_shop or hud.tutorial_running() or not tutorials_allowed():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if hud.powers_overlay.visible and not hud.tutorial_running():
		hud.start_tutorial("shop")

func tutorial_done(kind: String, _skipped: bool) -> void:
	if kind == "lobby":
		game_settings.tutorial_lobby = true
	elif kind == "shop":
		game_settings.tutorial_shop = true
	else:
		game_settings.tutorial_match = true
		if mode == "pve":
			# Also clears a pause menu raised while the tutorial was up (the app went to the
			# background and came back).
			resume_pve()
	save_game_settings()

func go_background(away: bool) -> void:
	if backgrounded == away:
		return
	backgrounded = away
	# ENet's transport remains responsible for disconnects/timeouts. Both compatible peers
	# pause the match, instead of the visible player continuing against an absent opponent.
	if connected and mode in ["host", "client"]:
		var other_id = remote_id if mode == "host" else 1
		if other_id > 0 and multiplayer.multiplayer_peer is ENetMultiplayerPeer:
			receive_peer_suspension.rpc_id(other_id, away)
	if away:
		foreground_bus_muted = AudioServer.is_bus_mute(0)
		AudioServer.set_bus_mute(0, true)
		foreground_process_mode = process_mode
		pause_pve()
		clear_session_input()
		save_skins()
		save_powers()
		DisplayServer.screen_set_keep_on(false)
		screen_kept_on = false
		Engine.max_fps = BACKGROUND_FPS
		# FPS alone does not suspend physics or descendant UI/particle updates.
		process_mode = Node.PROCESS_MODE_DISABLED
	else:
		process_mode = foreground_process_mode
		AudioServer.set_bus_mute(0, foreground_bus_muted)
		clear_session_input()
		last_input_ms = Time.get_ticks_msec()
		fps_timer = 0.0
		idle_frame_rate()

func clear_session_input() -> void:
	stop_haptics()
	clear_shots()
	mouse_firing = false
	held_power = -1
	remote_power = -1
	remote_command = {"move": Vector2.ZERO, "fire": false}
	remote_age = 1.0
	if is_instance_valid(hud):
		hud.reset_touch()

@rpc("any_peer", "call_remote", "reliable")
func receive_peer_suspension(away: bool) -> void:
	var expected = remote_id if mode == "host" else 1
	if not connected or mode not in ["host", "client"] or multiplayer.get_remote_sender_id() != expected:
		return
	remote_backgrounded = away
	clear_session_input()
	network_status = "Rival em pausa — à espera do regresso…" if away else ""
	hud.update_match(rules, network_status)
	idle_frame_rate()

func _process(dt: float) -> void:
	# (Before anything that can stop here: a paused match, or the tutorial, still shows its arena.)
	if palco != null and is_instance_valid(arena) and palco.sheet.visible != arena.visible:
		palco.show_arena(arena.visible)
	if backgrounded:
		return
	idle_frame_rate()
	if remote_backgrounded:
		return
	update_sustained_haptics()
	update_feedback_mix(dt)
	follow_place()
	hud.fps_label.visible = video.show_fps and mode != "menu"
	if mode == "menu" and menu_preview_timer >= 0:
		menu_preview_timer -= dt
		if menu_preview_timer < 0:
			show_menu_preview()
	# Two pilots, or six on the 3 v 3 arena; none before the first match is set up.
	if not is_instance_valid(arena) or rules.players.size() < 2:
		return
	hold_pointer()
	if mode == "pve" and (pve_paused or hud.video_overlay.visible):
		return
	visual_packet_age += dt
	var alpha = clampf(visual_packet_age * (LAN_SNAPSHOTS if online_state == "" else ONLINE_SNAPSHOTS), 0, 1) if mode == "client" else Engine.get_physics_interpolation_fraction()
	if mode == "menu" or (mode == "pve" and hud.video_overlay.visible):
		alpha = 1.0
	steer_camera(dt)
	arena.update_state(rules, local_team, dt, alpha)
	music.follow_phase("" if mode == "menu" or network_status != "" else rules.phase)
	hud_timer += dt
	if hud_timer >= 1.0 / 30.0:
		hud_timer = 0
		hud.update_match(rules, network_status)
	fps_timer += dt
	VideoSettings.PcLook.sample()
	if fps_timer >= 0.5:
		fps_timer = 0
		var measured = Engine.get_frames_per_second()
		if palco != null:
			# The Galaxy A15 keeps its 60 and gives up pixels instead.
			if mode != "menu" and not duel_mounting and not video.battery_saver and palco.adapt(measured):
				VideoSettings.keep_stage_zoom(palco.zoom)
			ScreenRate.over = ScreenRate.over or (measured > 66.0 and Engine.max_fps == 0)
			hud.fps_label.text = "%d FPS · %d Hz · %d%%" % [measured, roundi(ScreenRate.screen_hz()), roundi(palco.zoom * 100.0)]
		else:
			var was_lean: bool = PcLook.lean
			var steady: bool = PcLook.steady()
			if (mode != "menu" or steady) and video.adapt(get_viewport(), measured):
				if steady:
					VideoSettings.keep_rung()
				if PcLook.lean != was_lean:
					arena.ArenaFinish.environment(arena.presentation_environment, video.effective_quality())
				hud.video_note.text = tr("Ajuste automático ativo: limite %d FPS.") % video.runtime_fps
			hud.fps_label.text = PcLook.report(measured, video.effective_quality()) if steady else tr("%d FPS  /  alvo %d") % [measured, video.runtime_fps]
	if rules.phase != last_phase:
		if rules.phase == "finished":
			count_duel()
		elif rules.phase == "countdown" or rules.phase == "play":
			duel_counted = false
		if rules.phase == "countdown" and mode != "menu":
			hud.prepare_ultimates(arena.unit_skins)
		if rules.phase == "finished" and mode == "pve" and level_index >= 0:
			finish_level()
		elif rules.phase == "finished" and mode == "pve" and marathon_live():
			finish_marathon()
		elif rules.phase == "finished" and mode == "pve" and ranked_live():
			finish_ranked()
		if rules.phase == "goal" or rules.phase == "finished":
			# The goal: a hit of the blast under the chime, and the strongest pulse of the match.
			play_tone("blast", -3.0)
			play_tone("goal")
			haptic(int(feel.get_value("haptic_goal_ms")), feel.get_value("haptic_goal_strength"))
			save_skins()
		last_phase = rules.phase
	for i in range(2):
		if rules.players[i].stun > 0 and last_stuns[i] <= 0:
			play_tone("stun")
		last_stuns[i] = rules.players[i].stun
	if mode == "client":
		var present: Dictionary = {}
		for ball in rules.balls:
			present[ball.id] = true
			if ball.get("boosted", false) and not client_boosted_ids.has(ball.id):
				play_tone("boost")
				client_boosted_ids[ball.id] = true
			if int(ball.get("power", 0)) == 1:
				client_blast_spots[ball.id] = ball.p
		for id in client_boosted_ids.keys():
			if not present.has(id):
				client_boosted_ids.erase(id)
		for id in client_blast_spots.keys():
			if present.has(id):
				continue
			# The host already resolved this blast; replay it where the round was last seen.
			if rules.phase == "play":
				arena.explosion(client_blast_spots[id], Rules.EXPLOSION_RADIUS)
				play_tone("blast")
			client_blast_spots.erase(id)

func build_audio() -> void:
	# A pool lets weapon tails, ricochets and impacts overlap instead of every
	# new effect cutting the sound already playing.
	var combat_bus = preload("res://scripts/audio/combat_audio.gd").prepare_bus()
	for i in range(28):
		var voice = AudioStreamPlayer.new()
		voice.bus = combat_bus
		voice.set_meta("weapon_voice", i < 12)
		voice.volume_db = -16
		add_child(voice)
		audio_voices.append(voice)
	audio = audio_voices[0]
	tones = preload("res://scripts/audio/combat_audio.gd").TRACKS.duplicate()
	tones["notify"] = notify_wave()
	for skin in range(Skins.CATALOG.size()):
		if tones.has("shot_%d_0" % skin):
			tones["shot_%d" % skin] = tones["shot_%d_0" % skin]

func notify_wave() -> AudioStreamWAV:
	# The notification: two bright, soft bell notes rising a fourth, like a phone's.
	var wave = AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = 22050
	var count = int(22050 * 0.62)
	var bytes = PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var t = float(i) / 22050.0
		var sample = 0.0
		for note in [[0.0, 1318.5], [0.14, 1760.0]]:
			var local = t - note[0]
			if local < 0.0:
				continue
			var envelope = minf(local / 0.006, 1.0) * exp(-local * 7.5)
			sample += (sin(TAU * note[1] * local) + 0.3 * sin(TAU * note[1] * 2.0 * local)) * envelope * 0.32
		bytes.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 32000.0))
	wave.data = bytes
	return wave

func play_tone(sound: String, gain_db: float = 0.0, vary: bool = false, pitch: float = 1.0) -> void:
	# `vary`: a touch of pitch and level variation, so the same shot heard a thousand times
	# stays the same weapon without sounding pasted.
	if audio_voices.is_empty() or not tones.has(sound):
		return
	var now = Time.get_ticks_msec()
	var weapon = sound.begins_with("shot_")
	var priority = 0 if weapon or sound in ["bounce", "ricochet", "metal"] else (3 if sound in ["charging", "unleash", "goal"] else 2)
	# Dense combat should not turn one event into a stack of identical loud transients.
	if not weapon and priority < 3 and now - int(sound_times.get(sound, -1000)) < 28 and audio_voices.any(func(v): return v.playing and v.stream == tones[sound]):
		return
	sound_times[sound] = now
	var voice: AudioStreamPlayer = null
	for candidate in audio_voices:
		if bool(candidate.get_meta("weapon_voice", false)) == weapon and not candidate.playing:
			voice = candidate
			break
	if voice == null and not weapon:
		for candidate in audio_voices:
			if not candidate.get_meta("weapon_voice", false) and int(candidate.get_meta("priority", 0)) < priority and (voice == null or int(candidate.get_meta("started", 0)) < int(voice.get_meta("started", 0))):
				voice = candidate
	if voice == null:
		return
	voice.set_meta("priority", priority)
	voice.set_meta("started", now)
	voice.volume_db = (-17.5 if weapon else (-14.0 if priority == 3 else (-23.0 if priority == 0 else -18.0))) + gain_db
	voice.set_meta("mix_gain", voice.volume_db)
	voice.set_meta("secondary", weapon or sound in ["bounce", "metal", "ricochet", "sentry", "hit_0", "hit_1", "hit_2", "break_0", "break_1", "break_2"])
	voice.volume_db += linear_to_db(maxf(game_settings.sfx_volume, 0.0001)) + (arena_duck_db if voice.get_meta("secondary") else 0.0)
	voice.pitch_scale = 1.0
	if vary:
		var spread = feel.get_value("audio_pitch_variation")
		voice.pitch_scale = 1.0 + randf_range(-spread, spread)
		voice.volume_db += randf_range(-1.0, 1.0) * feel.get_value("audio_volume_variation")
	voice.pitch_scale *= pitch
	voice.stream = tones[sound]
	voice.play()

func capture_preview(path: String) -> void:
	await get_tree().create_timer(4.2).timeout
	await RenderingServer.frame_post_draw
	var img = get_viewport().get_texture().get_image()
	var error = img.save_png(path)
	print("CAPTURE_RESULT ", error, " ", path)
	get_tree().quit(error)

func close_menu_overlays() -> void:
	if hud.skins_overlay.visible:
		hud.close_skins()
	arena.show()

func preview_skin_music(index: int) -> void:
	if skin_music_return.is_empty():
		skin_music_return = music.track
	music.play_skin(index)
	if not music.enabled:
		hud.skin_music_note.text = "MÚSICA DESLIGADA · ativa-a nas Opções"

func restore_skin_music() -> void:
	if not skin_music_return.is_empty():
		music.play(skin_music_return)
		skin_music_return = ""

## O menu do APK de treino (scripts/ui/training_menu.gd): a sala (o Castle Siege ou o jogo
## original) e os dois robôs, o teu e o do bot (BIT, GANCHO ou GANCHO NEGRO). Devolve
## [sala, a tua skin, a skin do bot].
func _choose_training() -> Array:
	var menu = load("res://scripts/ui/training_menu.gd").new()          # só vai no APK de treino (export_apk.sh)
	add_child(menu)
	var choice: Array = await menu.chosen
	menu.queue_free()
	return choice

## A sala do jogo original do APK de treino: uma partida rápida com o robô escolhido, com a
## ultimate sempre pronta.
func _start_training_arena() -> void:
	skins.unlock_all = true
	skins.selected = training_arena
	start_pve()
	var refill := Timer.new()
	refill.wait_time = 0.5
	refill.autostart = true
	add_child(refill)
	refill.timeout.connect(func() -> void:
		if mode != "pve" or rules == null or rules.powers.size() <= local_team:
			return
		var cost = rules.power_charge_cost(local_team, 2)
		if cost > 0 and float(rules.powers[local_team].plunder_time) <= 0.0:
			rules.powers[local_team].charge[2] = maxf(float(rules.powers[local_team].charge[2]), float(cost)))

func _open_training(skin: int = 0, bot_skin: int = -1) -> void:
	var cs = load("res://scenes/castle_siege/castle_siege.tscn").instantiate()
	cs.intro = false
	cs.training = true
	cs.training_skin = skin
	cs.training_bot_skin = bot_skin
	get_tree().root.add_child(cs)
	get_tree().current_scene = cs
	queue_free()
