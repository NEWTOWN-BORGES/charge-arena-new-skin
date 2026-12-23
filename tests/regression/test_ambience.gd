extends SceneTree
## The sound of the arenas: every one has its own files, they loop, the place follows the match and leaves with it, and
## the floor marks can be switched off without losing sight of where things land.
const Ambience = preload("res://scripts/audio/arena_ambience.gd")
const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
const CombatAudio = preload("res://scripts/audio/combat_audio.gd")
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

func echo_on() -> bool:
	return AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index(CombatAudio.BUS), 0)

func run() -> void:
	# The files.
	var lost: Array = []
	for world in ArenaTheme.WORLDS + [Ambience.ANOMALY]:
		var bed = load(Ambience.FILE % world)
		if not (bed is AudioStreamOggVorbis and absf(bed.get_length() - 24.0) < 0.05):
			lost.append(world)
		if world == Ambience.ANOMALY:
			continue
		if not Ambience.PLACES.has(world):
			lost.append(world + " has no place")
		for index in Ambience.SPOTS:
			var one = load(Ambience.FILE % ("%s_%d" % [world, index]))
			if not (one is AudioStreamOggVorbis and one.get_length() > 0.5 and one.get_length() < 8.0):
				lost.append("%s_%d" % [world, index])
	check(lost.is_empty() and Ambience.PLACES.size() == ArenaTheme.WORLDS.size(), "The twelve arenas have a bed of 24 s and three things to hear %s" % str(lost))

	# On its own.
	var place = Ambience.new()
	root.add_child(place)
	place._process(0.1)
	check(place.world == "" and not place.bed.playing, "Nothing is heard before a match")
	place.visit("mina")
	for step in 40: place._process(0.05)
	check(place.world == "mina" and place.bed.playing and place.bed.stream.loop, "The mine is heard, for ever")
	check(is_equal_approx(place.level, 1.0) and echo_on(), "and the shots echo in it")
	place.phase = "countdown"
	for step in 20: place._process(0.05)
	var early: float = place.bed.volume_db
	place.phase = "play"
	for step in 20: place._process(0.05)
	var usual: float = place.bed.volume_db
	place.hushed = true
	for step in 30: place._process(0.05)
	check(early > usual + 2.0 and place.bed.volume_db < usual - 8.0, "Louder before the first shot, a breath in a pause (%.1f, %.1f, %.1f dB)" % [early, usual, place.bed.volume_db])
	place.hushed = false
	place.volume = 0.0
	for step in 30: place._process(0.05)
	check(place.bed.volume_db < -80.0, "With the effects at zero it is silent")
	place.volume = 0.85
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
	place.spot.stop()
	place.wait = 9.0
	place.stir()
	check(place.wait < 1.0, "The place answers an ultimate")
	# Another arena, corrupted: the first fades, the second comes in slower and with the anomaly.
	place.visit("observatorio", true)
	place._process(0.1)
	check(place.world == "mina", "The mine fades out first")
	for step in 60: place._process(0.05)
	check(place.world == "observatorio" and place.dark and place.bed.pitch_scale < 0.9 and place.anomaly.playing, "In season two the moon is slower and the anomaly hums")
	check(not echo_on(), "There is no echo on the moon")
	place.visit("mina", false, false)
	for step in 60: place._process(0.05)
	check(place.world == "mina" and not place.anomaly.playing and not echo_on(), "On the light profile there is no echo to work out")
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
	game.resume_pve()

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
