extends SceneTree

const Settings = preload("res://scripts/settings/video_settings.gd")
var failures := 0

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + message)
	else:
		print("PASS: ", message)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	check(Settings.is_s23_120_build(["mobile", "s23", "s23_120"]), "o S23 a 120 requer as duas marcas")
	for features in [["mobile", "s23"], ["mobile", "s23_120"], ["mobile", "a15"], ["pc_ultra"]]:
		check(not Settings.is_s23_120_build(features), "perfil separado de " + str(features))
	check(Settings.s23_profile().fps == 60 and Settings.a15_profile().fps == 60, "o S23 normal e o A15 continuam nos 60")
	var path := "user://test-s23-120-%d.cfg" % OS.get_process_id()
	var normal = Settings.new()
	normal.configure(60, 2, true, false, 1)
	check(normal.save_preferences(path) == OK, "guarda as preferências anteriores")
	var old := ConfigFile.new()
	old.load(path)
	old.set_value("video", "s23_v1", 1)
	check(old.save(path) == OK, "simula um S23 já configurado na versão anterior")

	Settings.pretend_s23_120 = true
	check(Settings.default_fps() == 120 and Settings.s23_profile().fps == 120, "o perfil de 120 começa a 120 numa instalação nova")
	check(Settings.fps_options().has(120), "as opções incluem 120 FPS")
	var video = Settings.new()
	check(video.fps == 120, "primeiro arranque sem preferências")
	video.load_preferences(path)
	check(video.fps == 120, "o S23 que já tinha o perfil de 60 passa uma vez para 120")
	video.configure(60, 2, true, false, 1)
	check(video.save_preferences(path) == OK, "guarda uma escolha manual de 60")
	var restored = Settings.new()
	restored.load_preferences(path)
	check(restored.fps == 60, "a migração não anula a escolha manual no arranque seguinte")
	restored.configure(120, 2, true, true, 1)
	restored.battery_saver = true
	check(restored.save_preferences(path) == OK, "guarda a escolha de 120 e a poupança de bateria")
	video.load_preferences(path)
	check(video.fps == 120 and video.target_fps() == 30, "a poupança limita temporariamente a 30")
	video.battery_saver = false
	check(video.target_fps() == 120, "ao desligar a poupança regressa aos 120")
	for hz in [60.0, 120.0]:
		check(Settings.ladder(hz) == [120, 60, 30], "degraus de 120, 60 e 30 mesmo quando o ecrã comunica %d Hz" % hz)
		var slow := Settings.adapt_match({"fps": 120, "scale": 1.0}, 55.0, 120, 1.0, 1.0, hz)
		check(slow.fps == 60, "reduz para 60 sob carga")
		slow.recover = 1.5
		var fast := Settings.adapt_match(slow, 60.0, 120, 1.0, 1.0, hz)
		check(fast.fps == 120, "volta a 120 após recuperar")
	check(Engine.physics_ticks_per_second == 60, "a física continua a 60 Hz")

	Settings.pretend_s23_120 = false
	normal.load_preferences(path)
	check(normal.fps == 60 and not Settings.fps_options().has(120), "o perfil normal rejeita os 120 guardados pela variante")
	check(Settings.ladder(120.0) == [90, 60, 30], "a variante não altera os degraus normais")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	print("S23_120_RESULT failures=", failures)
	quit(failures)
