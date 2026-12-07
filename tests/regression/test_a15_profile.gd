extends SceneTree
# A versão feita para o Samsung Galaxy A15 (marca "a15" na exportação), um pouco mais potente que o
# Redmi 15C:
# - não conta como telemóvel fraco, mesmo com "a15" no nome do modelo e a GPU Mali-G57: as partidas
#   3D ficam com sombras, texturas completas e os efeitos todos (weak_match_device);
# - começa a 60 FPS, na qualidade Equilibrado e com sombras (a15_profile);
# - usa a física do Jolt, como a do Redmi 15C; o jogo normal fica com a de sempre;
# - a do Redmi 15C e um telemóvel com GPU fraca continuam a ser fracos.
const Settings = preload("res://scripts/settings/video_settings.gd")
const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")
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
	check(Settings.is_a15_build(["mobile", "a15"]) and not Settings.is_a15_build(["mobile", "redmi15c"]), 'a marca "a15" identifica a versão do A15')
	var gpu_weak: bool = CastleSiege.is_weak_gpu("Mali-G57 MC2")
	check(gpu_weak and not Settings.weak_match_device(true, gpu_weak, true), "no A15 a partida não é a de um telemóvel fraco (mesmo com a Mali-G57)")
	check(Settings.weak_match_device(false, gpu_weak, false) and Settings.weak_match_device(false, false, true), "sem a marca, a GPU fraca ou um telemóvel barato continuam a ser fracos")
	var p: Dictionary = Settings.a15_profile()
	check(int(p.fps) == 60 and int(p.quality) == 1 and bool(p.shadows), "o A15 começa a 60 FPS, em Equilibrado e com sombras")
	check(String(ProjectSettings.get_setting("physics/3d/physics_engine.a15", "")) == "Jolt Physics" and String(ProjectSettings.get_setting("physics/3d/physics_engine", "DEFAULT")) != "Jolt Physics", "a versão do A15 usa a física do Jolt; o jogo normal fica com a de sempre")
	# Esta versão (os testes) não é a do A15: o perfil normal fica igual.
	check(not Settings.is_a15_build(), "sem a marca, nada muda")
	print("A15_PROFILE_RESULT failures=%d" % failures)
	quit(failures)
