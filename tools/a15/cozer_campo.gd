extends SceneTree
## O campo de cada arena, de dia e corrompida, numa textura, para a versão do A15 (shaders/court_leve.gdshader). Precisa de
## desenhar, e de um projeto com a marca a15 (override.cfg):
##   xvfb-run -a godot --rendering-driver opengl3 --path <projeto> -s tools/a15/cozer_campo.gd -- pintar <pasta> [parte/partes]
##   … -- medir <pasta> [parte/partes]      o campo leve e o iluminado, lado a lado (tools/a15/acertar_campo.py acha a luz)
const SIZE := Vector2i(1024, 1536)
var game
func _initialize() -> void: call_deferred("run")

func variants() -> Array:
	var all: Array = []
	var Theme = load("res://scripts/presentation/arena_theme.gd")
	for id in game.Campaign.ARENAS:
		all.append([id, "", game.Campaign.quick_map(id)])
	for boss in 12:
		var map: Dictionary = game.story_map(boss, true)
		all.append([Theme.id_for(map), String(map.corrupted), map])
	return all

func run() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(540, 1170)
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	for k in 3: await process_frame
	if game.hud.privacy_prompt_open(): game.hud.answer_privacy(false)
	game.game_settings.tutorial_lobby = true; game.game_settings.tutorial_match = true
	if game.hud.tutorial_running(): game.hud.tutorial.close(true)
	var share: PackedStringArray = (a[2] if a.size() > 2 else "0/1").split("/")
	var all: Array = variants()
	for i in all.size():
		if i % int(share[1]) != int(share[0]):
			continue
		var name: String = all[i][0] + ("_" + all[i][1] if all[i][1] != "" else "")
		if a[0] == "pintar":
			await paint(all[i][2], a[1] + "/" + name)
		else:
			await measure(all[i][2], a[1] + "/" + name)
		print("CAMPO ", name)
	quit()

func paint(map: Dictionary, path: String) -> void:
	var view = load("res://scripts/presentation/arena_view.gd").new()
	view.map = map
	view.theme = load("res://scripts/presentation/arena_theme.gd").for_map(map)
	var mat: ShaderMaterial = view.court_paint("cozida")
	mat.set_shader_parameter("finish_quality", 1.0)
	var flat := Shader.new()
	var code: String = mat.shader.code.replace("render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;", "render_mode unshaded, cull_disabled;\nuniform bool juntas = false;")
	code = code.replace("vec3 light = texture(shade", "vec3 light = vec3(1.0); vec3 unused = texture(shade").replace("base *= mix(vec3(1.0), light, 0.75);", "")
	code = code.replace("ALBEDO = base;", "ALBEDO = juntas ? vec3(seam * reach) : base;").replace("EMISSION = team", "vec3 unlit = team")
	flat.code = code
	mat.shader = flat
	var window := SubViewport.new()
	window.size = SIZE * 2
	window.own_world_3d = true
	window.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(window)
	var plane := MeshInstance3D.new()
	plane.mesh = PlaneMesh.new()
	plane.mesh.size = Vector2(16, 24)
	plane.material_override = mat
	window.add_child(plane)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 24.0
	camera.position.y = 10.0
	camera.rotation_degrees.x = -90
	window.add_child(camera)
	var pictures: Array = []
	for seams in [false, true]:
		mat.set_shader_parameter("juntas", seams)
		for k in 3: await process_frame
		await RenderingServer.frame_post_draw
		var picture: Image = window.get_texture().get_image()
		picture.convert(Image.FORMAT_RGB8)
		picture.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
		pictures.append(picture)
	pictures[0].save_png(path + "_cor.png")
	pictures[1].save_png(path + "_juntas.png")
	window.free()
	view.free()

func measure(map: Dictionary, path: String) -> void:
	game.start_pve(map, 6)
	game.palco.zoom = 1.0
	game.palco.fit()
	await create_timer(1.6).timeout      # (o céu que o chão reflete coze-se mais uma vez passado um instante: arena_view.renew_sky)
	game.set_physics_process(false)
	game.set_process(false)
	var arena = game.arena
	arena.presentation_environment.background_mode = Environment.BG_COLOR
	arena.presentation_environment.background_color = Color(1, 0, 1)
	arena.backdrop_rect.hide()      # (fora do fundo, a tela do céu passava para a frente)
	var court: MeshInstance3D
	for node in arena.find_children("*", "GeometryInstance3D", true, false):
		if node.material_override == arena.court_material: court = node
		else: node.layers = 0
	assert(arena.court_painted)
	# A pintura em cru: o acerto que já lá estivesse não entra na conta do novo.
	arena.court_material.set_shader_parameter("ganho", Vector3.ONE)
	for level in ["brilho", "brilho_1", "brilho_2"]:
		arena.court_material.set_shader_parameter(level, Vector3.ZERO)
	arena.court_material.set_shader_parameter("luz", Vector3.ONE)
	for which in ["leve", "certo"]:
		if which == "certo":
			var real: ShaderMaterial = arena.court_paint("cozida")
			real.set_shader_parameter("finish_quality", 0.0)
			court.material_override = real
		for k in 3: await process_frame
		await RenderingServer.frame_post_draw
		game.palco.window.get_texture().get_image().save_png("%s_%s.png" % [path, which])
	game.set_physics_process(true)
	game.set_process(true)
