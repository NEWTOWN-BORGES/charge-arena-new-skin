extends SceneTree
## Guarda a altura do terreno de Voltara (.qa/fundo.f16, de tools/voltara_fundo.py) como textura do jogo:
##   godot --headless --path . -s tools/voltara_fundo.gd

func _initialize() -> void:
	var bytes := FileAccess.get_file_as_bytes("res://.qa/fundo.f16")
	var side := int(sqrt(bytes.size() / 2.0))
	var image := Image.create_from_data(side, side, false, Image.FORMAT_RH, bytes)
	var texture := ImageTexture.create_from_image(image)
	print("FUNDO ", side, " ", ResourceSaver.save(texture, "res://art/voltara/fundo.res", ResourceSaver.FLAG_COMPRESS))
	quit()
