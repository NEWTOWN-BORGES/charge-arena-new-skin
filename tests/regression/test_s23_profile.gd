extends SceneTree
# Os três níveis de telemóvel: o Redmi 15C no leve, o A15 no meio e o Samsung Galaxy S23 (marca
# "s23" na exportação) no mais fiel aos renders do Blender:
# - o S23 começa a 60 FPS, na qualidade Bonito (a máxima, a do computador) e com sombras;
# - não conta como telemóvel fraco nem barato (efeitos todos nas partidas 3D);
# - usa a física do Jolt, como o A15 e o 15C;
# - o A15 continua no Equilibrado e o 15C no Leve.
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
	check(Settings.is_s23_build(["mobile", "s23"]) and not Settings.is_s23_build(["mobile", "a15"]), 'a marca "s23" identifica a versão do S23')
	check(Settings.is_strong_build(["mobile", "s23"]) and Settings.is_strong_build(["mobile", "a15"]) and not Settings.is_strong_build(["mobile", "redmi15c"]), "o S23 e o A15 são versões de telemóvel potente; o 15C não")
	var s23: Dictionary = Settings.s23_profile()
	var a15: Dictionary = Settings.a15_profile()
	check(int(s23.fps) == 60 and int(s23.quality) == 2 and bool(s23.shadows), "o S23 começa a 60 FPS, na qualidade máxima e com sombras")
	check(int(a15.quality) == 1 and int(s23.quality) > int(a15.quality), "o A15 fica no meio, abaixo do S23")
	check(not Settings.weak_match_device(true, true, true), "numa versão potente a partida não é a de um telemóvel fraco")
	check(String(ProjectSettings.get_setting("physics/3d/physics_engine.s23", "")) == "Jolt Physics", "a versão do S23 usa a física do Jolt")
	# Esta versão (os testes) não é a do S23: nada muda.
	check(not Settings.is_s23_build(), "sem a marca, nada muda")
	print("S23_PROFILE_RESULT failures=%d" % failures)
	quit(failures)
