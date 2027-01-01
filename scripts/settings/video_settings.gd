extends RefCounted
## Local display preferences; never change the authoritative 60 Hz simulation.
const FPS_OPTIONS = [30, 45, 60, 90]
const S23_120_FPS = [30, 45, 60, 90, 120]
const ScreenRate = preload("res://scripts/settings/screen_rate.gd")
const QUALITY_NAMES = ["Leve", "Equilibrado", "Refinado"]
# Compatibility does not support screen-space FXAA. Use actual MSAA for silhouettes.
# 8x cost more than the whole rest of the frame on a phone screen (2340 x 1080) and dragged a
# Galaxy S23 from 90 to under 20 FPS in a busy match; 4x keeps the edges clean for far less.
const AA_LEVELS = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X]
const SCREEN_AA = [Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_DISABLED, Viewport.SCREEN_SPACE_AA_DISABLED]
const EFFECT_LIMITS = [20, 48, 96]
# The 3D always renders at full resolution. On Android the Compatibility renderer draws the
# root viewport straight to the screen, so a 3D scale below 1 did not upscale: the arena came
# out smaller, and shrank again every time the automatic adjustment stepped down mid-match.
const RENDER_SCALES = [1.0, 1.0, 1.0]
# Half-second windows of steady frames before stepping back up; doubled every time a step up
# had to be undone, so a phone that cannot hold it does not see-saw.
const RECOVER_WINDOWS = 12
const CONFIG_PATH = "user://video_settings.cfg"
const ArtStyle = preload("res://scripts/presentation/art_style.gd")
const PcLook = preload("res://scripts/presentation/pc_look.gd")
## A versão para PC (pc_look.gd): o limite de imagens chega onde chegam os ecrãs de computador; com o VSync ligado, 240 quer
## dizer «as que o ecrã mostrar».
const PC_FPS = [60, 120, 144, 240]

static var pretend_s23_120 := false

static func is_s23_120_build(features: Array = []) -> bool:
	if not features.is_empty():
		return features.has("s23") and features.has("s23_120")
	return pretend_s23_120 or (OS.has_feature("s23") and OS.has_feature("s23_120"))

static func fps_options() -> Array:
	if is_s23_120_build():
		return S23_120_FPS
	return PC_FPS if PcLook.build() else FPS_OPTIONS

## O que a versão para PC escolhe de início: tudo no máximo, em ecrã inteiro.
static func pc_profile() -> Dictionary:
	return {"fps": 60 if PcLook.steady() else 240, "quality": 2, "shadows": true}

## A versão feita para o Samsung Galaxy A15 (marca "a15" na exportação): um pouco mais potente que o
## Redmi 15C, por isso mais bonita e a 60 FPS (sem o perfil de telemóvel fraco, que o modelo "SM-A15…"
## e a GPU Mali-G57 lhe davam). `features` vazio: as marcas desta versão.
static func is_a15_build(features: Array = []) -> bool:
	return features.has("a15") if not features.is_empty() else (pretend_a15 or OS.has_feature("a15"))

## Os testes ligam-na para verem a versão do A15 num computador.
static var pretend_a15 := false

## O que a versão do A15 escolhe de início: 60 FPS, qualidade Equilibrado e sombras.
static func a15_profile() -> Dictionary:
	return {"fps": 60, "quality": 1, "shadows": true}

## A versão feita para o Samsung Galaxy S23 (marca "s23" na exportação): um telemóvel de topo, por
## isso a mais fiel aos renders do Blender (a qualidade máxima do computador, com o néon a brilhar e
## antialiasing 4x). O A15 fica no meio e o Redmi 15C no leve. `features` vazio: as marcas desta versão.
static func is_s23_build(features: Array = []) -> bool:
	return features.has("s23") if not features.is_empty() else OS.has_feature("s23")

## O S23 começa a 60 FPS ou a 120 na edição de alta frequência.
static func s23_profile() -> Dictionary:
	return {"fps": 120 if is_s23_120_build() else 60, "quality": 2, "shadows": true}

## Uma versão feita para um telemóvel mais potente (A15 ou S23): nunca é a de um telemóvel fraco.
static func is_strong_build(features: Array = []) -> bool:
	return is_a15_build(features) or is_s23_build(features)

## Se uma partida 3D (Castle Siege, MATA-MATA) corre como num telemóvel fraco: a GPU fraca ou um
## telemóvel barato contam, menos na versão do A15.
static func weak_match_device(a15: bool, gpu_weak: bool, budget: bool) -> bool:
	return (gpu_weak or budget) and not a15

static func is_budget_phone() -> bool:
	# A versão do A15 (marca "a15") não é a de um telemóvel barato, mesmo com "a15" no nome do modelo;
	# a do S23 também não.
	if is_strong_build():
		return false
	# A versão feita para o Redmi 15C (marca "redmi15c" na exportação) é sempre a de um telemóvel barato.
	if OS.has_feature("redmi15c"):
		return true
	if not OS.has_feature("mobile"):
		return false
	var model = OS.get_model_name().to_lower()
	if model.contains("redmi") or model.contains("2312") or model.contains("2409") or model.contains("2411") or model.contains("2501") or model.contains("g85") or model.contains("g81") or model.contains("g36") or model.contains("a15"):
		return true
	return low_end() or weak_gpu()

static func default_fps() -> int:
	if is_s23_120_build():
		return 120
	if PcLook.build():
		return int(pc_profile().fps)
	if not OS.has_feature("mobile") or is_strong_build():
		return 60
	if is_budget_phone():
		return budget_fps(DisplayServer.screen_get_refresh_rate())
	if low_end():
		return 30
	return 60

# A budget phone's frame rate follows its panel: 45 divides only a 90 Hz screen evenly (Galaxy
# A15); on a 60 or 120 Hz screen (Redmi 14C/15C) every 45 FPS frame lasts one refresh, then two,
# a steady judder. Those start at 60 instead, and Leve's adapt() falls back to 30: both even there.
static func budget_fps(refresh: float) -> int:
	return 45 if refresh >= 85.0 and refresh < 110.0 else 60

# The saved rate of a budget phone, moved once per step: the first step (budget_v1) put every
# one on 45; the second (budget_v2) moves the 45 of a 60/120 Hz panel to its even rate. Any
# other choice made in Options stays.
static func budget_migration(saved_fps: int, v1: int, v2: int, refresh: float) -> int:
	if v1 < 1 or (v2 < 1 and saved_fps == 45):
		return budget_fps(refresh)
	return saved_fps

# The lowest 3D resolution a phone gets during a match: never under ~480 lines of picture
# (a 720p screen like the Redmi 15C stops at 0.67), and never under 0.55 anywhere.
static func scale_floor(short_side: int) -> float:
	return maxf(0.55, 480.0 / float(maxi(short_side, 1)))

# The adaptation of a 3D match (Castle Siege, MATA-MATA) on a phone. `state` holds the 3D
# resolution ("scale"), the frame limit in use ("fps"), the steady seconds ("good"), the wait
# before stepping the frame rate up ("recover") and whether the last step up is on trial
# ("recovered"). Every measurement (`window` seconds of frames):
# - well under the limit: the resolution comes down first, to `floor_scale`; a phone that still
#   cannot keep up drops one step on the panel's ladder (60 -> 30) and gets the sharp picture back;
# - at the limit: after 6 steady seconds the resolution climbs back to `top_scale`; after
#   `recover` steady seconds the frame rate climbs one step towards the chosen one, and a step up
#   that did not hold doubles the next wait.
static func adapt_match(state: Dictionary, measured: float, chosen_fps: int, top_scale: float, floor_scale: float, refresh: float, window: float = 1.5) -> Dictionary:
	var s: Dictionary = state.duplicate()
	var limit: int = int(s.get("fps", chosen_fps))
	var scale: float = float(s.get("scale", top_scale))
	var good: float = float(s.get("good", 0.0))
	var recover: float = float(s.get("recover", RECOVER_WINDOWS * window))
	var recovered: bool = bool(s.get("recovered", false))
	if measured < float(limit) * 0.84:
		good = 0.0
		if recovered:
			recovered = false
			recover = minf(recover * 2.0, 180.0)
		if scale > floor_scale + 0.001:
			scale = maxf(scale - 0.1, floor_scale)
		else:
			var lower: int = limit
			for step in ladder(refresh):
				if int(step) < limit:
					lower = int(step)
					break
			if lower < limit:
				limit = lower
				scale = top_scale
	elif measured >= float(limit) * 0.95:
		good += window
		if good >= 6.0 and scale < top_scale - 0.001:
			scale = minf(scale + 0.05, top_scale)
			good = 0.0
		elif good >= recover and limit < chosen_fps:
			var steps: Array = ladder(refresh)
			steps.reverse()
			for step in steps:
				if int(step) > limit:
					limit = mini(chosen_fps, int(step))
					break
			good = 0.0
			recovered = true
	else:
		good = 0.0
	s["fps"] = limit
	s["scale"] = scale
	s["good"] = good
	s["recover"] = recover
	s["recovered"] = recovered
	return s

# An entry-level phone (like a Redmi 15C, Redmi A3, or under ~3.5 GB of memory) starts on Leve
# at a steady 45 FPS on 90 Hz displays, or 60 (falling back to 30) on 60/120 Hz displays.
var fps = default_fps()
# A phone starts on the performance profile; a PC has no reason to.
var quality = int(s23_profile().quality) if is_s23_build() else int(a15_profile().quality) if is_a15_build() else 0 if (low_end() or is_budget_phone()) else ((1 if OS.has_feature("mobile") else 2) if OS.has_feature("open_test") else (0 if OS.has_feature("mobile") else 2))
var vsync = true
var show_fps = false
# Real shadows from the sun (robots and the court furniture). They draw the lit scene again,
# so a phone starts without them and can switch them on in Options; a computer has them.
var shadows = is_strong_build() or PcLook.build()
# Whole screen or a window (the PC build).
var fullscreen = true
# Battery saver: 30 FPS and the light picture whatever was chosen above, which stays
# remembered for when it is switched off.
const SAVER_FPS = 30
var battery_saver = false
# The comic look on trial (ArtStyle "bd"): ink lines and flat paint.
var comic = false
# The marks of light the powers leave on the floor (waves, frost, seals, lightning).
var floor_marks = true
var runtime_scale = 1.0
var runtime_fps = 60
var smooth_hud = true
var low_windows = 0
var stable_windows = 0
var recover_after = RECOVER_WINDOWS
var recovered = false

# Phone GPUs that cannot fill a 1080p screen with the full surface treatment: a two-core
# Mali-G57 (Galaxy A15) and its kin, old Adrenos and PowerVR.
static func weak_gpu(adapter: String = "") -> bool:
	var name = adapter if adapter != "" else RenderingServer.get_video_adapter_name()
	var weak = RegEx.create_from_string("(?i)mali-(t|g3|g5|g52|g68|g71|g72)|adreno[^0-9]*([2-5][0-9][0-9]|6[0-1][0-9])|powervr|helio.g[3-8]")
	return weak.search(name) != null

static func low_end(arm64: bool = OS.has_feature("arm64"), memory: int = -1) -> bool:
	if not OS.has_feature("mobile") and memory < 0:
		return false
	if memory < 0:
		memory = int(OS.get_memory_info().get("physical", 0))
	return not arm64 or (memory > 0 and memory < 3500 * 1024 * 1024)

# The frame rates a panel shows evenly: 60 on a 90 Hz screen alternates one and two refreshes
# per frame, a steady judder, so a 90 Hz phone steps 90 -> 45 -> 30 instead.
static func ladder(refresh: float) -> Array:
	# O ecrã pode ainda indicar 60 Hz quando se regressa ao jogo.
	if is_s23_120_build():
		return [120, 60, 30]
	if refresh >= 85.0 and refresh < 110.0:
		return [90, 45, 30]
	return [90, 60, 30]

func load_preferences(path: String = CONFIG_PATH) -> void:
	var config = ConfigFile.new()
	if config.load(path) != OK:
		return
	var saved_quality = int(config.get_value("video", "quality", 0))
	# Existing Android installs used a much heavier profile. Migrate once so an
	# update cannot preserve the setting that caused stalls on entry-level phones.
	if OS.has_feature("mobile") and int(config.get_value("video", "performance_version", 0)) < 2:
		saved_quality = 0
	if OS.has_feature("open_test") and int(config.get_value("video", "presentation_version", 0)) < 3:
		saved_quality = 1 if OS.has_feature("mobile") else 2
	var saved_fps = int(config.get_value("video", "fps", 60))
	# An entry-level phone moves once to Leve at 30 FPS (it can still pick more in Options).
	if low_end() and int(config.get_value("video", "low_end_version", 0)) < 1:
		saved_quality = 0
		saved_fps = 30
	# Budget devices (e.g. Redmi 13C at 90 Hz, Redmi 14C/15C at 60/120 Hz) default to Leve, at the
	# frame rate their panel shows evenly (budget_fps).
	if is_budget_phone():
		if int(config.get_value("video", "budget_v1", 0)) < 1:
			saved_quality = 0
		saved_fps = budget_migration(saved_fps, int(config.get_value("video", "budget_v1", 0)), int(config.get_value("video", "budget_v2", 0)), DisplayServer.screen_get_refresh_rate())
	var saved_shadows: bool = bool(config.get_value("video", "shadows", false))
	# A versão do A15 passa uma vez ao seu perfil (60 FPS, Equilibrado, sombras); depois fica o que se
	# escolher nas Opções.
	if is_a15_build() and int(config.get_value("video", "a15_v1", 0)) < 1:
		var a15: Dictionary = a15_profile()
		saved_fps = int(a15.fps)
		saved_quality = int(a15.quality)
		saved_shadows = bool(a15.shadows)
	# A versão do S23 passa uma vez ao seu perfil (60 FPS, Bonito, sombras), como a do A15.
	if is_s23_build() and int(config.get_value("video", "s23_v1", 0)) < 1:
		var s23: Dictionary = s23_profile()
		saved_fps = int(s23.fps)
		saved_quality = int(s23.quality)
		saved_shadows = bool(s23.shadows)
	if is_s23_120_build() and int(config.get_value("video", "s23_120_v1", 0)) < 1:
		saved_fps = 120
	# Uma placa de portátil passa uma vez aos 60 certos (pc_look.gd, steady), com o degrau que ela mostrou aguentar da última vez.
	if PcLook.steady():
		if int(config.get_value("video", "pc60_v1", 0)) < 1:
			saved_fps = 60
			saved_quality = 2
			saved_shadows = true
		PcLook.rung = clampi(int(config.get_value("video", "pc_rung", PcLook.rung)), 0, PcLook.LADDER.size() - 1)
	fullscreen = bool(config.get_value("video", "fullscreen", true))
	configure(saved_fps, saved_quality, bool(config.get_value("video", "vsync", true)), bool(config.get_value("video", "show_fps", false)), int(saved_shadows))
	battery_saver = bool(config.get_value("video", "battery_saver", false))
	comic = bool(config.get_value("video", "comic", false))
	floor_marks = bool(config.get_value("video", "floor_marks", true))
	apply_look()

# Whether the comic look in use was put there by this option (and so is ours to take back).
static var _comic_applied := false

static func early_look(path: String = CONFIG_PATH) -> void:
	# Read before the world is built (main._ready): only the look, the rest loads later.
	var config = ConfigFile.new()
	if config.load(path) == OK and bool(config.get_value("video", "comic", false)):
		ArtStyle.current = "bd"
		_comic_applied = true

func apply_look() -> void:
	# The comic look replaces the shipped one; a look picked another way (the captures choose
	# their own) is left alone.
	if comic:
		ArtStyle.current = "bd"
		_comic_applied = true
	elif _comic_applied:
		ArtStyle.current = "melhorado"
		_comic_applied = false

static func antialiasing(profile: int, mobile: bool = OS.has_feature("mobile")) -> int:
	# All viewports share the same policy. A menu must not silently override the choice.
	# None on a phone: on Android, Godot 4.7.1 makes a new framebuffer on every frame for a multisampled view whose
	# environment corrects its colours or glows (all of ours but the map's), and never deletes it
	# (RenderSceneBuffersGLES3::_check_render_buffers). After some minutes the phone could make no more: whatever opened next
	# stayed blank (the map of Voltara, 0.13.0 on the S23) and the robots lost their light when the quality changed.
	return Viewport.MSAA_DISABLED if mobile else AA_LEVELS[clampi(profile, 0, AA_LEVELS.size() - 1)]

## The map's window has no colour correction and no glow, so it is multisampled safely on a phone too.
static func map_antialiasing() -> int:
	return Viewport.MSAA_2X if OS.has_feature("mobile") else Viewport.MSAA_4X

## The hangar's window, without multisampling, is drawn larger and brought down on a flagship: the same clean edges.
static func window_scale(root_scale: float, mobile: bool = OS.has_feature("mobile")) -> float:
	return 1.4 if mobile and is_s23_build() else root_scale

func configure(new_fps: int, new_quality: int, sync: bool, counter: bool, real_shadows: int = -1) -> void:
	if real_shadows >= 0:
		shadows = real_shadows == 1
	# Ignore rates unsupported by the current build.
	fps = new_fps if new_fps in fps_options() else 60
	quality = clampi(new_quality, 0, QUALITY_NAMES.size() - 1)
	vsync = sync
	show_fps = counter
	runtime_scale = RENDER_SCALES[quality]
	runtime_fps = fps
	low_windows = 0
	stable_windows = 0
	recover_after = RECOVER_WINDOWS
	recovered = false

func save_preferences(path: String = CONFIG_PATH) -> Error:
	var config = ConfigFile.new()
	config.load(path)
	config.set_value("video", "fps", fps)
	config.set_value("video", "quality", quality)
	config.set_value("video", "vsync", vsync)
	config.set_value("video", "show_fps", show_fps)
	config.set_value("video", "shadows", shadows)
	config.set_value("video", "battery_saver", battery_saver)
	config.set_value("video", "comic", comic)
	config.set_value("video", "floor_marks", floor_marks)
	if PcLook.build():
		config.set_value("video", "fullscreen", fullscreen)
		if PcLook.steady():
			config.set_value("video", "pc60_v1", 1)
			config.set_value("video", "pc_rung", PcLook.rung)
	config.set_value("video", "performance_version", 2)
	config.set_value("video", "presentation_version", 3)
	config.set_value("video", "low_end_version", 1)
	config.set_value("video", "budget_v1", 1)
	config.set_value("video", "budget_v2", 1)
	if is_a15_build():
		config.set_value("video", "a15_v1", 1)
	if is_s23_build():
		config.set_value("video", "s23_v1", 1)
	if is_s23_120_build():
		config.set_value("video", "s23_120_v1", 1)
	return config.save(path)

## O degrau em que a placa do computador ficou, para a próxima vez começar já nele.
static func keep_rung(path: String = CONFIG_PATH) -> void:
	var config = ConfigFile.new()
	config.load(path)
	config.set_value("video", "pc_rung", PcLook.rung)
	config.save(path)

## The size of the arena's window on the Galaxy A15 (palco.gd), kept from one day to the next: the first match after opening the
## game starts at the resolution the phone has already shown it can hold.
static func stage_zoom(fallback: float, path: String = CONFIG_PATH) -> float:
	var config = ConfigFile.new()
	return float(config.get_value("video", "a15_zoom", fallback)) if config.load(path) == OK else fallback

static func keep_stage_zoom(zoom: float, path: String = CONFIG_PATH) -> void:
	var config = ConfigFile.new()
	config.load(path)
	config.set_value("video", "a15_zoom", zoom)
	config.save(path)

# The frame limit and picture actually used: the battery saver overrides the choices.
func target_fps() -> int:
	return SAVER_FPS if battery_saver else fps

func effective_quality() -> int:
	return 0 if battery_saver else quality

func request_refresh() -> void:
	if is_s23_120_build():
		ScreenRate.ask(maxf(60.0, target_fps()))

## Ao sair do menu para uma cena independente o limite anterior pode ser só 10 ou 30 FPS.
static func enter_match(scene: Node) -> void:
	if not is_s23_120_build():
		return
	var settings = new()
	settings.load_preferences()
	Engine.max_fps = settings.target_fps()
	var rate = ScreenRate.new()
	rate.requested = maxf(60.0, Engine.max_fps)
	scene.add_child(rate)

func apply(viewport: Viewport, arena) -> void:
	var level = effective_quality()
	runtime_fps = target_fps()
	runtime_scale = RENDER_SCALES[level]
	Engine.max_fps = runtime_fps
	request_refresh()
	viewport.msaa_3d = antialiasing(level)
	viewport.screen_space_aa = SCREEN_AA[level]
	viewport.use_debanding = level > 0
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	viewport.scaling_3d_scale = runtime_scale
	PcLook.window(viewport)
	PcLook.sharpen(viewport, level)
	if PcLook.steady():
		PcLook.refit(level)
		# Num ecrã de 60 Hz é o VSync que marca o compasso: um limite por cima dele faz tropeçar.
		if vsync and DisplayServer.screen_get_refresh_rate() > 1.0 and DisplayServer.screen_get_refresh_rate() < runtime_fps + 8.0:
			Engine.max_fps = 0
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)
	arena.effect_limit = EFFECT_LIMITS[level]
	arena.ArenaFinish.lean = OS.has_feature("mobile") and weak_gpu()
	# The light profile drops per-primitive antialiasing in the HUD: on a mid-range phone
	# those 182 soft edges were more than half of the draw calls in a frame.
	smooth_hud = level > 0
	arena.trail_interval = [0.11, 0.06, 0.035][level]
	arena.set_quality(level)
	arena.set_floor_marks(floor_marks)
	arena.set_shadows(shadows and not battery_saver)

func step_up(current: int) -> int:
	# The next rate up the panel's own ladder, never above the chosen limit.
	var steps: Array = ladder(DisplayServer.screen_get_refresh_rate())
	steps.reverse()
	for step in steps:
		if step > current:
			return mini(fps, step)
	return fps

func adapt(viewport: Viewport, measured_fps: float, force_mobile: bool = false) -> bool:
	if PcLook.build() and not force_mobile:
		return PcLook.adapt(viewport, measured_fps, effective_quality())
	if (not OS.has_feature("mobile") and not force_mobile) or target_fps() < 60:
		return false
	var expected = float(runtime_fps)
	if measured_fps < expected * 0.84:
		low_windows += 1
		stable_windows = 0
	else:
		low_windows = 0
		stable_windows += 1
	# Three seconds of trouble, not one burst of a power, before anything is given away.
	var required_windows = 6 if quality > 0 else 3
	if low_windows < required_windows:
		# Keeping up again: restore frames without changing resolution or materials.
		# Without this a short heavy moment left the phone at 30 FPS for the rest of the
		# session.
		if stable_windows >= recover_after:
			stable_windows = 0
			recovered = true
			if runtime_fps < fps:
				runtime_fps = step_up(runtime_fps)
				Engine.max_fps = runtime_fps
				return true
		return false
	low_windows = 0
	if recovered:
		# The last step up did not hold: wait longer before the next one.
		recovered = false
		recover_after = mini(recover_after * 2, 120)
	# Equilibrado and Refinado preserve their exact visual profile and give up frames
	# instead. The 120 Hz variant can return from 60 to 120 after a stable window.
	if quality > 0:
		# Only the frame rate moves: nothing in the picture may change during a match (the
		# phone's renderer changed the light when the multisampling was dropped mid-game).
		var steps = ladder(DisplayServer.screen_get_refresh_rate())
		if runtime_fps > steps[1]:
			runtime_fps = steps[1]
		elif runtime_fps > 30 and (steps[1] < 60 or measured_fps < 60 * 0.6):
			# 30 only for a phone that cannot even reach the high forties: a busy moment that
			# dips to 50 should not cost the whole match half its frames.
			runtime_fps = 30
		else:
			return false
		Engine.max_fps = runtime_fps
		return true
	# Leve is the performance profile for weaker phones: a stable 45/30 FPS fallback.
	if is_s23_120_build() and runtime_fps > 60:
		runtime_fps = 60
	elif runtime_fps > 45:
		# 45 divides a 90 Hz display evenly. On a 60 Hz panel it causes uneven
		# pacing, so go straight to the stable 30 FPS fallback.
		var refresh_rate = DisplayServer.screen_get_refresh_rate()
		runtime_fps = 45 if refresh_rate >= 85.0 and refresh_rate < 110.0 else 30
	elif runtime_fps > 30:
		runtime_fps = 30
	else:
		return false
	Engine.max_fps = runtime_fps
	return true
