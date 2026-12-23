extends Node
## The sound of the place (tools/compose_arena_sfx.py): every arena has a bed that never ends (water along the galleon, the
## clock of the workshop) and, now and then, something heard from somewhere round the court. Season two is the same place
## slower and darker, with the anomaly turning over in its sleep. It stays far under the music and has a volume of its own in
## the options; it is heard only in a match.
signal heard(place: String, index: int)

const ArenaTheme = preload("res://scripts/presentation/arena_theme.gd")
const FILE = "res://audio/arenas/%s.ogg"
const ANOMALY = "anomalia"
const SPOTS = 3
## Seconds between two things heard there, and until the first.
const WAIT := Vector2(13.0, 26.0)
const FIRST := Vector2(4.0, 8.0)
## With the volume all the way up the loudest thing here is as loud as the music, on a phone; as the game comes it is some
## 9 dB under it and the bed some 15. (They were made too loud once: levelled by their energy, they came out over the music.)
const TOP_DB = -11.0
## With the music off there is nothing to stay under.
const ALONE_DB = 3.0
const HUSHED_DB = -10.0
const DARK_PITCH = 0.84
const FADE_IN = 2.5
const FADE_OUT = 0.7
## How far round the court the things are heard from.
const AROUND = 17.0

var volume := 0.5
var alone := false
var hushed := false
## Where one is and whether it is corrupted; what is wanted takes over when the last one has faded out.
var world := ""
var dark := false
var level := 0.0
var wait := 0.0
var last_spot := -1
var shift_db := 0.0
var _wanted := ""
var _wanted_dark := false
var bed: AudioStreamPlayer
var anomaly: AudioStreamPlayer
var spot: AudioStreamPlayer3D
var spots: Array = []

func _ready() -> void:
	bed = AudioStreamPlayer.new()
	anomaly = AudioStreamPlayer.new()
	spot = AudioStreamPlayer3D.new()
	# Heard from a side, and as loud from any of them.
	spot.attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	spot.panning_strength = 1.4
	for player in [bed, anomaly, spot]:
		player.volume_db = -80.0
		add_child(player)

## The arena where the match is.
func visit(place: String, corrupted: bool = false) -> void:
	_wanted = place if ArenaTheme.WORLDS.has(place) else ""
	_wanted_dark = corrupted

func leave() -> void:
	_wanted = ""

## Something big is going on: the place keeps quiet for a while.
func hold(seconds: float) -> void:
	wait = maxf(wait, seconds)

func gain_db() -> float:
	return TOP_DB + linear_to_db(maxf(volume * volume, 0.0001))

func _process(dt: float) -> void:
	var here: bool = world != "" and world == _wanted and dark == _wanted_dark
	level = move_toward(level, 1.0 if here else 0.0, dt / (FADE_IN if here else FADE_OUT))
	if not here and level <= 0.0:
		if world == "" and _wanted == "":
			return
		settle(_wanted, _wanted_dark)
		return
	shift_db = move_toward(shift_db, (HUSHED_DB if hushed else 0.0) + (ALONE_DB if alone else 0.0), dt * 18.0)
	bed.volume_db = gain_db() + shift_db + linear_to_db(maxf(level, 0.0001))
	anomaly.volume_db = bed.volume_db - 2.0
	if hushed or not here:
		return
	wait -= dt
	if wait <= 0.0 and volume > 0.0 and not spot.playing:
		speak()

func speak() -> void:
	wait = randf_range(WAIT.x, WAIT.y)
	var index := randi() % SPOTS
	if index == last_spot:
		index = (index + 1) % SPOTS
	last_spot = index
	var turn := randf() * TAU
	spot.position = Vector3(cos(turn) * AROUND, 3.0, sin(turn) * AROUND)
	spot.stream = spots[index]
	spot.pitch_scale = randf_range(0.96, 1.05) * (DARK_PITCH if dark else 1.0)
	spot.volume_db = gain_db() + shift_db + randf_range(-4.0, 0.0)
	spot.play()
	heard.emit(world, index)

## Outside a match, one sound at the volume just chosen: a ship's bell.
func sample() -> void:
	if world != "" or spot.playing:
		return
	spot.position = Vector3(0, 3.0, -AROUND)
	spot.stream = load(FILE % "recife_1")
	spot.pitch_scale = 1.0
	spot.volume_db = gain_db() + (ALONE_DB if alone else 0.0)
	spot.play()

## Moves to another arena ("" for none): its files are read here, and only those.
func settle(place: String, corrupted: bool) -> void:
	hush()
	world = place
	dark = corrupted
	if world == "":
		return
	bed.stream = endless(world)
	bed.pitch_scale = DARK_PITCH if dark else 1.0
	bed.play(randf() * 12.0)
	if dark:
		anomaly.stream = endless(ANOMALY)
		anomaly.play()
	for index in SPOTS:
		spots.append(load(FILE % ("%s_%d" % [world, index])))
	wait = randf_range(FIRST.x, FIRST.y)

func endless(track: String) -> AudioStream:
	var stream: AudioStreamOggVorbis = load(FILE % track)
	stream.loop = true
	return stream

func hush() -> void:
	for player in [bed, anomaly, spot]:
		player.stop()
		player.stream = null
	spots.clear()
	level = 0.0

func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		hush()
		world = ""
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_RESUMED:
		for player in [bed, anomaly, spot]:
			player.stream_paused = what == NOTIFICATION_APPLICATION_PAUSED
