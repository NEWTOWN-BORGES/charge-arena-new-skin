extends SceneTree
## The sound of the arenas: every one has its own files, they loop, the place follows the match and leaves with it, and
## the floor marks can be switched off without losing sight of where things land.
const Ambience = preload("res://scripts/audio/arena_ambience.gd")
const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
const Light = preload("res://scripts/presentation/light_shapes.gd")
var failures := 0

func check(ok: bool, text: String) -> void:
	if ok:
		print("PASS: ", text)
	else:
		failures += 1
		push_error("FAIL: " + text)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# The files.
	var lost: Array = []
	for world in ArenaTheme.WORLDS + [Ambience.ANOMALY]:
		var bed = load(Ambience.FILE % world)
		if not (bed is AudioStreamOggVorbis and absf(bed.get_length() - 24.0) < 0.05):
			lost.append(world)
		if world == Ambience.ANOMALY:
			continue
		for index in Ambience.SPOTS:
			var one = load(Ambience.FILE % ("%s_%d" % [world, index]))
			if not (one is AudioStreamOggVorbis and one.get_length() > 0.5 and one.get_length() < 8.0):
				lost.append("%s_%d" % [world, index])
	check(lost.is_empty() and ArenaTheme.WORLDS.size() == 12, "The twelve arenas have a bed of 24 s and three things to hear %s" % str(lost))

	# On its own.
	var place = Ambience.new()
	root.add_child(place)
	place._process(0.1)
	check(place.world == "" and not place.bed.playing, "Nothing is heard before a match")
	place.visit("mina")
	for step in 60: place._process(0.05)
	check(place.world == "mina" and place.bed.playing and place.bed.stream.loop and is_equal_approx(place.level, 1.0), "The mine is heard, for ever")
	# (On a phone the music comes out near -35 LUFS; the files are made at -24 LUFS at their loudest and -32 or less on average.)
	var usual: float = place.bed.volume_db
	check(usual < -18.0 and usual > -24.0, "As the game comes it is far under the music (%.1f dB)" % usual)
	check(not place.spot.playing and place.wait > 0.5, "and nothing calls out as soon as one arrives (%.1f s)" % place.wait)
	place.hushed = true
	for step in 30: place._process(0.05)
	check(place.bed.volume_db < usual - 8.0, "A breath of it in a pause (%.1f dB)" % place.bed.volume_db)
	place.hushed = false
	place.volume = 1.0
	for step in 30: place._process(0.05)
	check(place.bed.volume_db <= Ambience.TOP_DB + 0.1, "With its volume all the way up it still does not pass the music (%.1f dB)" % place.bed.volume_db)
	place.volume = 0.0
	for step in 30: place._process(0.05)
	check(place.bed.volume_db < -80.0, "With its volume at zero it is silent")
	place.volume = 0.6
	# Things heard now and then: never the same one twice running, from every side.
	var said: Array = []
	var sides: Array = []
	place.heard.connect(func(_where, index): said.append(index))
	for k in 24:
		place.speak()
		sides.append(signf(place.spot.position.x))
	var twice := false
	for k in range(1, said.size()):
		twice = twice or said[k] == said[k - 1]
	check(said.size() == 24 and not twice and sides.has(1.0) and sides.has(-1.0), "Three things in turn, from the left and from the right")
	check(place.wait >= Ambience.WAIT.x, "with a long while between them (%.0f s)" % place.wait)
	place.spot.stop()
	place.wait = 0.5
	place.hold(6.0)
	check(place.wait >= 6.0, "The place keeps quiet during an ultimate")
	# Another arena, corrupted: the first fades, the second comes in slower and with the anomaly.
	place.visit("observatorio", true)
	place._process(0.1)
	check(place.world == "mina", "The mine fades out first")
	for step in 60: place._process(0.05)
	check(place.world == "observatorio" and place.dark and place.bed.pitch_scale < 0.9 and place.anomaly.playing, "In season two the moon is slower and the anomaly hums")
	place.visit("mina")
	for step in 60: place._process(0.05)
	check(place.world == "mina" and not place.anomaly.playing, "and by day it does not")
	place.leave()
	for step in 40: place._process(0.05)
	check(place.world == "" and not place.bed.playing and place.bed.stream == null, "It leaves with the match")
	place.queue_free()
	await process_frame

	# In the game.
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	check(game.place.world == "", "The menu has only its music")
	game.start_pve()
	for i in 12: await process_frame
	check(game.place.world == ArenaTheme.id_for(game.arena.map), "A match sounds like its arena (%s)" % game.place.world)
	game.pause_pve()
	await process_frame
	check(game.place.hushed, "The pause holds it back")
	game.hud.open_video()
	await process_frame
	check(not game.place.hushed, "In the options it is as loud as it will be: its volume is chosen there")
	check(is_equal_approx(game.hud.place_slider.value, 60.0), "Its volume comes at 60%% (%d)" % int(game.hud.place_slider.value))
	game.hud.place_slider.value = 25
	await process_frame
	check(is_equal_approx(game.place.volume, 0.25) and is_equal_approx(game.game_settings.place_volume, 0.25) and not is_equal_approx(game.game_settings.sfx_volume, 0.25), "and it has a volume of its own")
	var kept = load("res://scripts/settings/game_settings.gd").new()
	kept.load_preferences()
	check(is_equal_approx(kept.place_volume, 0.25), "which is remembered")
	game.hud.place_slider.value = 60
	game.hud.close_video()
	game.resume_pve()
	# Out of the match there is only the music: on the map of Voltara too.
	game.return_to_menu()
	await game.open_bosses()
	for i in 90: await process_frame
	check(game.hud.bosses_overlay.visible and game.place.world == "" and [game.place.bed, game.place.anomaly, game.place.spot].all(func(p): return not p.playing), "The map of Voltara has only its music")
	game.hud.place_slider.value = 65
	check(game.place.spot.playing, "Choosing the volume there plays a bell at that volume")
	game.hud.place_slider.value = 60
	game.place.spot.stop()
	game.hud.close_bosses()
	game.start_pve()
	for i in 6: await process_frame

	# The option of the floor marks.
	var marks := func() -> int: return game.arena.effects.filter(func(e): return e.has("mark") and e.ttl > 0.0).size()
	var rings := func() -> int: return game.arena.effects.filter(func(e): return e.node is MeshInstance3D and Light.is_light(e.node.material_override) and not e.has("mark")).size()
	check(game.video.floor_marks and game.hud.marks_choice.button_pressed, "The floor marks come switched on")
	game.arena.floor_mark(Vector2.ZERO, 3.0, 0, Color.AQUA, 2.0)
	check(marks.call() == 1, "A power leaves its mark on the floor")
	game.hud.marks_choice.button_pressed = false
	check(not game.arena.floor_marks and marks.call() == 0, "Switched off, those on the floor go out at once")
	game.arena.floor_mark(Vector2.ZERO, 3.0, 0, Color.AQUA, 2.0)
	game.arena.scorch(Vector2.ZERO, 2.0, Color.ORANGE, 1.0)
	check(marks.call() == 0, "and no other is drawn")
	check(not game.arena.power_nodes[0].get_node("Windup/Ground").visible and not game.arena.power_nodes[1].get_node("Immune/Ground").visible, "nor the seals under the robots")
	check(game.arena.power_nodes[0].get_node("SlowField/Honey").visible, "The slowed half is still seen: it is the power itself")
	var before: int = rings.call()
	game.arena.landing(Vector2.ZERO, 3.0, Color.ORANGE, 0.5)
	check(rings.call() == before + 1, "Where something will land is still told, by a thin ring")
	var saved := ConfigFile.new()
	saved.load(game.video.CONFIG_PATH)
	check(not bool(saved.get_value("video", "floor_marks", true)), "The choice is remembered")
	# Another arena is built: the choice goes with it.
	var other: Dictionary = game.arena.map.duplicate()
	other["corrupted"] = "ff3fbf"
	game.use_map(other)
	check(not game.arena.floor_marks and not game.arena.power_nodes[0].get_node("Windup/Ground").visible, "and it holds in the next arena")
	game.hud.marks_choice.button_pressed = true
	check(game.arena.floor_marks and game.arena.power_nodes[0].get_node("Windup/Ground").visible, "Switched on, they are back")
	game.arena.far_lightning()
	check(not game.arena.effects.is_empty(), "The storm shows the bolt of the thunder one hears")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(game.video.CONFIG_PATH))
	game.queue_free()
	for i in 3: await process_frame
	print("AMBIENCE_RESULT failures=%d" % failures)
	quit(failures)
