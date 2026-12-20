extends SceneTree
## O estilo BD em teste (ArtStyle "bd"): a opção fica gravada nas preferências de imagem, escolhe
## o look ao arrancar e devolve o look normal ao desligar; no look BD os robôs usam a pintura
## de manga e levam o contorno de tinta (o casco), visível em qualquer qualidade; o mundo usa o
## chão escuro do look normal e a luz cozida em tons; nenhum outro look é mexido.
const ArtStyle = preload("res://scripts/presentation/art_style.gd")
const VideoSettings = preload("res://scripts/settings/video_settings.gd")
const Robots = preload("res://scripts/presentation/robots.gd")
const ComicLook = preload("res://scripts/presentation/comic_look.gd")
const INK = preload("res://shaders/comic_ink.gdshader")
const PATH = "user://test_comic_style.cfg"

var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error("FAIL: " + description)
	else:
		print("PASS: ", description)

func run() -> void:
	var shipped = ArtStyle.current
	check(shipped == "melhorado", "o look normal continua a ser o de sempre")
	var video = VideoSettings.new()
	check(not video.comic, "o estilo BD vem desligado")
	video.comic = true
	video.apply_look()
	check(ArtStyle.current == "bd", "ligar o estilo BD escolhe o look bd")
	check(video.save_preferences(PATH) == OK, "a opção grava-se")
	ArtStyle.current = "melhorado"
	var again = VideoSettings.new()
	again.load_preferences(PATH)
	check(again.comic and ArtStyle.current == "bd", "ao arrancar, a opção gravada volta e aplica o look bd")
	check(ArtStyle.paint_shader() == preload("res://shaders/robot_paint_bd.gdshader"), "os robôs usam a pintura de manga")
	check(ArtStyle.ink() and Robots.ink(), "os robôs levam o contorno de tinta")
	check(not ArtStyle.shadows(), "o estilo BD não liga sombras reais")
	var court = ArtStyle.world({"floor": Color.WHITE})
	check(court.floor == Color("182c48"), "o chão da arena é o escuro do look normal")
	check(ArtStyle.look().get("baked", {}).get("toon", 0.0) == 1.0, "a luz cozida do mundo vai em tons")
	# Everything in the game, not only the robots: a lit standard material goes to flat tones
	# and comes back as it was when the look is turned off; unlit ones are left alone.
	var lit = StandardMaterial3D.new()
	lit.roughness = 0.8
	var unlit = StandardMaterial3D.new()
	unlit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ComicLook._toon(lit)
	ComicLook._toon(unlit)
	check(lit.diffuse_mode == BaseMaterial3D.DIFFUSE_TOON and lit.specular_mode == BaseMaterial3D.SPECULAR_TOON, "os materiais dos mapas e adereços passam a tons")
	check(unlit.diffuse_mode == BaseMaterial3D.DIFFUSE_BURLEY and not unlit.has_meta(ComicLook.META), "os materiais sem luz (efeitos) ficam como estão")
	ComicLook.uninstall(self)
	check(lit.diffuse_mode == BaseMaterial3D.DIFFUSE_BURLEY and is_equal_approx(lit.roughness, 0.8) and not lit.has_meta(ComicLook.META), "desligar devolve os materiais como estavam")
	check(INK.get_shader_uniform_list().size() > 0, "o passe de tinta compila")
	again.comic = false
	again.apply_look()
	check(ArtStyle.current == "melhorado", "desligar devolve o look normal")
	check(not Robots.ink(), "sem estilo BD, os robôs não têm contorno")
	ArtStyle.current = "neon"
	again.apply_look()
	check(ArtStyle.current == "neon", "um look escolhido por outra via (as capturas) não é mexido")
	ArtStyle.current = shipped
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	print("RESULT: ", "OK" if failures == 0 else "FAIL (%d)" % failures)
	quit(1 if failures else 0)
