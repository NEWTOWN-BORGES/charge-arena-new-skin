extends Node
## O som do duelo: no sítio de onde vem, com eco dentro do armazém e abafado quando levas uma explosão em cima.

const FPS := "res://audio/sfx/fps/"
const KIT := {
	"tiro": [FPS + "tiro_%d.wav", 3], "tiro_longe": [FPS + "tiro_longe.wav", 1], "explosao": [FPS + "explosao.wav", 1], "explosao_longe": [FPS + "explosao_longe.wav", 1],
	"fumo": [FPS + "fumo.wav", 1], "recarrega_a": [FPS + "recarrega_a.wav", 1], "recarrega_b": [FPS + "recarrega_b.wav", 1], "vazio": [FPS + "vazio.wav", 1],
	"pino": [FPS + "pino.wav", 1], "granada_bate": [FPS + "granada_bate_%d.wav", 2], "atira": [FPS + "atira.wav", 1], "desliza": [FPS + "desliza.wav", 1], "trepa": [FPS + "trepa.wav", 1],
	"passo_w": [FPS + "passo_madeira_%d.wav", 3], "passo_b": [FPS + "passo_betao_%d.wav", 3], "passo_m": [FPS + "passo_metal_%d.wav", 3],
	"bate_w": [FPS + "bate_madeira_%d.wav", 3], "bate_b": [FPS + "bate_betao_%d.wav", 3], "bate_m": [FPS + "bate_metal_%d.wav", 3],
	"passa": [FPS + "passa_%d.wav", 3], "acerta": [FPS + "acerta.wav", 1], "cabeca": [FPS + "cabeca.wav", 1], "abate": [FPS + "abate.wav", 1],
	"levas": [FPS + "levas_%d.wav", 3], "coracao": [FPS + "coracao.wav", 1], "zumbido": [FPS + "zumbido.wav", 1], "cai": [FPS + "cai.wav", 1],
}
const AIR := FPS + "doca.wav"

var volume := 1.0
var muffled := 0.0                  # depois de uma explosão perto: segundos
var indoors := 0.0
var _far: Array = []
var _near: Array = []
var _tapes := {}
var _next := 0
var _next_near := 0
var _air: AudioStreamPlayer
var _bus := -1
var _low: AudioEffectLowPassFilter
var _echo: AudioEffectReverb

func _ready() -> void:
	name = "Som"
	_bus = AudioServer.get_bus_index("Duelo")
	if _bus < 0:
		AudioServer.add_bus()
		_bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_bus, "Duelo")
	while AudioServer.get_bus_effect_count(_bus) > 0:
		AudioServer.remove_bus_effect(_bus, 0)
	_echo = AudioEffectReverb.new()
	_echo.room_size = 0.62
	_echo.damping = 0.45
	_echo.wet = 0.0
	_echo.dry = 1.0
	_echo.hipass = 0.15
	AudioServer.add_bus_effect(_bus, _echo)
	_low = AudioEffectLowPassFilter.new()
	_low.cutoff_hz = 20000.0
	AudioServer.add_bus_effect(_bus, _low)
	for k in 22:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Duelo"
		p.unit_size = 7.0
		p.max_distance = 90.0
		p.attenuation_filter_cutoff_hz = 7000.0
		p.max_polyphony = 1
		add_child(p)
		_far.append(p)
	for k in 8:
		var p := AudioStreamPlayer.new()
		p.bus = "Duelo"
		add_child(p)
		_near.append(p)
	_air = AudioStreamPlayer.new()
	_air.bus = "Duelo"
	var sea: AudioStream = load(AIR) if ResourceLoader.exists(AIR) else null
	if sea is AudioStreamWAV:
		sea = sea.duplicate()
		sea.loop_mode = AudioStreamWAV.LOOP_FORWARD
		sea.loop_end = int(sea.get_length() * sea.mix_rate)
	_air.stream = sea
	_air.volume_db = -17.0
	add_child(_air)
	if sea != null:
		_air.play()

func _exit_tree() -> void:
	for p in _far + _near + [_air]:
		p.stop()
		p.stream = null
	_tapes.clear()
	if _bus > 0 and _bus < AudioServer.bus_count and AudioServer.get_bus_name(_bus) == "Duelo":
		AudioServer.remove_bus(_bus)

func tape(what: String) -> AudioStream:
	var entry: Array = KIT[what]
	var path: String = String(entry[0]) % (randi() % int(entry[1])) if int(entry[1]) > 1 else String(entry[0])
	if not _tapes.has(path):
		_tapes[path] = load(path) if ResourceLoader.exists(path) else null
	return _tapes[path]

## Num sítio do mapa. `loud`: 1 = normal; `reach`: até onde se ouve bem, em metros.
func at(what: String, where: Vector3, loud := 1.0, reach := 7.0, pitch := 1.0) -> void:
	var stream := tape(what)
	if stream == null or loud <= 0.01:
		return
	var p: AudioStreamPlayer3D = _far[_next]
	_next = (_next + 1) % _far.size()
	p.stream = stream
	p.global_position = where
	p.unit_size = reach
	p.volume_db = linear_to_db(loud * volume)
	p.pitch_scale = pitch * randf_range(0.95, 1.05)
	p.play()

## Nas tuas mãos ou nos teus ouvidos.
func here(what: String, loud := 1.0, pitch := 1.0) -> void:
	var stream := tape(what)
	if stream == null:
		return
	var p: AudioStreamPlayer = _near[_next_near]
	_next_near = (_next_near + 1) % _near.size()
	p.stream = stream
	p.volume_db = linear_to_db(maxf(loud * volume, 0.001))
	p.pitch_scale = pitch * randf_range(0.97, 1.03)
	p.play()

func listen(inside: bool, dt: float) -> void:
	indoors = move_toward(indoors, 1.0 if inside else 0.0, dt * 2.5)
	muffled = maxf(muffled - dt, 0.0)
	_echo.wet = 0.02 + 0.17 * indoors
	var shut := clampf(muffled / 1.6, 0.0, 1.0)
	_low.cutoff_hz = lerpf(20000.0, 900.0, shut)
	_air.volume_db = lerpf(-17.0, -26.0, indoors) - 10.0 * shut
