extends SceneTree
## Build small arena badges from the story backgrounds before importing the project.
func _initialize():
	var folder = "res://art/story/venues/"
	DirAccess.make_dir_recursive_absolute(folder)
	for season in ["arena_", "arena_s2_"]:
		for boss in range(1,12):
			var key = season + str(boss)
			var image = Image.load_from_file("res://art/story/scenes/" + key + ".png")
			var w = image.get_width()
			var h = int(w * 0.625)
			var icon = image.get_region(Rect2i(0, (image.get_height() - h) / 2, w, h))
			icon.resize(144, 90, Image.INTERPOLATE_LANCZOS)
			if icon.save_jpg(folder + key + ".jpg", 0.9) != OK:
				quit(1)
				return
	quit()
