extends SceneTree
## A tabela de cor da versão do A15 (art/color/a15_cor.png): o que o motor faz a cada cor no fim da imagem (exposição, AgX,
## contraste e saturação de ArenaFinish.environment), medido no próprio motor. 33 fatias de 33 x 33: vermelho para a direita,
## verde para baixo, azul de fatia em fatia. Precisa de desenhar (xvfb-run no computador):
##   xvfb-run -a godot --rendering-driver opengl3 --path . -s tools/a15/cozer_cor.gd
const N := 33
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var Finish = load("res://scripts/presentation/arena_finish.gd")
	var strip := Image.create_empty(N * N, N, false, Image.FORMAT_RGBAF)
	for b in N:
		for g in N:
			for r in N:
				strip.set_pixel(b * N + r, g, Color(r / float(N - 1), g / float(N - 1), b / float(N - 1)))
	var view := SubViewport.new()
	view.size = Vector2i(N * N, N)
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var air := WorldEnvironment.new()
	air.environment = Environment.new()
	Finish.raw = false
	Finish.environment(air.environment, 1)
	air.environment.background_mode = Environment.BG_CANVAS
	air.environment.background_canvas_max_layer = 0
	view.add_child(air)
	var camera := Camera3D.new()
	view.add_child(camera)
	camera.current = true
	var picture := TextureRect.new()
	picture.texture = ImageTexture.create_from_image(strip)
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.add_child(picture)
	for k in 6: await process_frame
	await RenderingServer.frame_post_draw
	var out: Image = view.get_texture().get_image()
	out.convert(Image.FORMAT_RGB8)
	out.save_png("res://art/color/a15_cor.png")
	print("COR ", out.get_size(), " cinzento médio ", out.get_pixel(16 * N + 16, 16), " branco ", out.get_pixel(N * N - 1, N - 1))
	quit()
