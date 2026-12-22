extends RefCounted
## Uma imagem tirada de um ecrã transparente vem com a cor já multiplicada pela transparência; num PNG a cor é a
## verdadeira. Sem isto, o vidro (o capacete da ÓRBITA nova) e as bordas saíam escurecidos.

static func fix(image: Image) -> Image:
	image.convert(Image.FORMAT_RGBA8)
	var data := image.get_data()
	for i in range(0, data.size(), 4):
		var a := data[i + 3]
		if a > 0 and a < 255:
			for k in 3:
				data[i + k] = mini(255, data[i + k] * 255 / a)
	return Image.create_from_data(image.get_width(), image.get_height(), false, Image.FORMAT_RGBA8, data)
