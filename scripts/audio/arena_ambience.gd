extends Node
## The sound of the place (tools/compose_arena_sfx.py): every arena has a bed that never ends (the sea along the galleon,
## the rain on the tower, the clock of the workshop) and things heard now and then from somewhere round the court, and the
## shots echo there as they would. Season two is the same place slower and darker, with the anomaly humming over it.
## It follows the volume of the effects, and it is heard only in a match.
signal heard(place: String, index: int)

const CombatAudio = preload("res://scripts/audio/combat_audio.gd")
const FILE = "res://audio/arenas/%s.ogg"
const ANOMALY = "anomalia"
const SPOTS = 3
## Seconds between two things heard there (from, to), and the room the shots are fired in: its size, how much its walls
## swallow and how much of it is heard. On the moon there is no air to carry an echo.
const PLACES = {
	"treino": [5.0, 11.0, 0.30, 0.85, 0.05],
	"oficina": [6.0, 13.0, 0.45, 0.55, 0.11],
	"farol": [7.0, 15.0, 0.35, 0.90, 0.05],
	"mina": [4.5, 10.0, 0.85, 0.40, 0.18],
	"laboratorio": [5.0, 11.0, 0.40, 0.20, 0.11],
	"estufa": [5.0, 12.0, 0.45, 0.50, 0.08],
	"recife": [5.0, 12.0, 0.30, 0.90, 0.04],
	"observatorio": [6.0, 14.0, 0.0, 1.0, 0.0],
	"tempestade": [6.0, 13.0, 0.60, 0.80, 0.08],
	"posto_05": [4.5, 11.0, 0.55, 0.45, 0.12],
	"coroa": [7.0, 15.0, 0.70, 0.50, 0.11],
	"santuario": [6.0, 13.0, 0.80, 0.55, 0.15],
}
const BED_DB = -12.0
const SPOT_DB = -13.0
## With the music off the place has the ear to itself.
const ALONE_DB = 4.0
## Before the first shot the place is heard first; in a pause it is only a breath.
const COUNTDOWN_DB = 3.0
const HUSHED_DB = -10.0
const DARK_PITCH = 0.84
const FADE_IN = 1.4
const FADE_OUT = 0.7
## How far round the court the things are heard from.
const AROUND = 17.0

var volume := 0.85
var alone := false
var hushed := false
var phase := ""
## Where one is and whether it is corrupted; what is wanted takes over when the last one has faded out.
var world := ""
var dark := false
var level := 0.0
var wait := 0.0
var last_spot := -1
var shift_db := 0.0
var _wanted := ""
var _wanted_dark := false
var _echoes := true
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
	spot.panning_strength = 1.7
	for player in [bed, anomaly, spot]:
		player.volume_db = -80.0
		add_child(player)

## The arena where the match is. `echoes`: whether the phone can spare the work of the room.
func visit(place: String, corrupted: bool = false, echoes: bool = true) -> void:
	_wanted = place if PLACES.has(place) else ""
	_wanted_dark = corrupted
	if echoes != _echoes:
		_echoes = echoes
		room()

func leave() -> void:
	_wanted = ""

## Something big happened: the place answers a moment later.
func stir() -> void:
	if world != "" and not spot.playing:
		wait = minf(wait, randf_range(0.5, 0.9))

func _process(dt: float) -> void:
	var here: bool = world != "" and world == _wanted and dark == _wanted_dark
	level = move_toward(level, 1.0 if here else 0.0, dt / (FADE_IN if here else FADE_OUT))
	if not here and level <= 0.0:
		if world == "" and _wanted == "":
			return
		settle(_wanted, _wanted_dark)
		return
	var aim: float = HUSHED_DB if hushed else COUNTDOWN_DB if phase == "countdown" else 0.0
	shift_db = move_toward(shift_db, aim + (ALONE_DB if alone else 0.0), dt * 18.0)
	var gain := linear_to_db(maxf(level * volume, 0.0001)) + shift_db
	bed.volume_db = BED_DB + gain
	anomaly.volume_db = BED_DB - 2.0 + gain
	if hushed or not here:
		return
	wait -= dt
	if wait <= 0.0 and not spot.playing:
		speak()

func speak() -> void:
	var place: Array = PLACES[world]
	wait = randf_range(place[0], place[1])
	var index := randi() % SPOTS
	if index == last_spot:
		index = (index + 1) % SPOTS
	last_spot = index
	var turn := randf() * TAU
	spot.position = Vector3(cos(turn) * AROUND, 3.0, sin(turn) * AROUND)
	spot.stream = spots[index]
	spot.pitch_scale = randf_range(0.95, 1.06) * (DARK_PITCH if dark else 1.0)
	spot.volume_db = SPOT_DB + linear_to_db(maxf(volume, 0.0001)) + shift_db + randf_range(-3.0, 1.0)
	spot.play()
	heard.emit(world, index)

## Moves to another arena ("" for none): its files are read here, and only those.
func settle(place: String, corrupted: bool) -> void:
	hush()
	world = place
	dark = corrupted
	room()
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
	# The first one comes soon: it says where one is.
	wait = randf_range(1.2, 2.6)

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

## The echo of the shots, in front of the limiter of their bus. Where there is none it does no work at all.
func room() -> void:
	var bus := AudioServer.get_bus_index(CombatAudio.prepare_bus())
	var echo := AudioServer.get_bus_effect(bus, 0) as AudioEffectReverb
	if echo == null:
		echo = AudioEffectReverb.new()
		echo.dry = 1.0
		echo.hipass = 0.25
		echo.predelay_msec = 55.0
		echo.predelay_feedback = 0.2
		AudioServer.add_bus_effect(bus, echo, 0)
	var wet: float = float(PLACES[world][4]) if world != "" and _echoes else 0.0
	if wet > 0.0:
		echo.room_size = PLACES[world][2]
		echo.damping = PLACES[world][3]
		echo.wet = wet
	AudioServer.set_bus_effect_enabled(bus, 0, wet > 0.0)

func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		hush()
		world = ""
		room()
	elif what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_RESUMED:
		for player in [bed, anomaly, spot]:
			player.stream_paused = what == NOTIFICATION_APPLICATION_PAUSED
