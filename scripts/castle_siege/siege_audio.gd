extends Node
## Sons do Castle Siege — os do próprio jogo: o tiro de cada robô, impactos e quebras de tijolo,
## o som de cada abilidade e de cada ultimate. Tocados de um pequeno grupo de leitores
## reutilizados: os do mundo com posição (soam de onde acontecem), os do jogador sem ela.

const CombatAudio = preload("res://scripts/audio/combat_audio.gd")
const SFX := "res://audio/sfx/premium/%s.wav"
const SIEGE_SFX := "res://audio/sfx/siege/%s.wav"
const WORLD_VOICES := 12
const NEAR_VOICES := 6

## Sem ecrã (os testes, um servidor) não há quem ouça: não toca, mas regista o que tocaria.
var enabled: bool = true
var played: Array = []            # os últimos sons pedidos (para os testes)
var _world: Array = []
var _near: Array = []
var _next_world := 0
var _next_near := 0
var _streams: Dictionary = {}
var _gap: Dictionary = {}

func _ready() -> void:
	enabled = DisplayServer.get_name() != "headless"
	var bus: StringName = CombatAudio.prepare_bus()
	for i in WORLD_VOICES:
		var p := AudioStreamPlayer3D.new()
		p.bus = bus
		p.unit_size = 12.0
		p.max_distance = 140.0
		add_child(p)
		_world.append(p)
	for i in NEAR_VOICES:
		var p := AudioStreamPlayer.new()
		p.bus = bus
		add_child(p)
		_near.append(p)

## Ao sair do modo, nada fica a tocar (o servidor de som larga os sons já).
func _exit_tree() -> void:
	for p in _world + _near:
		p.stop()
		p.stream = null

## Som do jogador (tiro, abilidade, interface): sem posição.
func play(sound: String, volume_db: float = 0.0, pitch: float = 1.0, min_gap: float = 0.0) -> void:
	var stream: AudioStream = _stream(sound, min_gap)
	if stream == null:
		return
	var p: AudioStreamPlayer = _near[_next_near]
	_next_near = (_next_near + 1) % _near.size()
	p.stream = stream
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()

## Som do mundo, de onde acontece.
func play_at(sound: String, at: Vector3, volume_db: float = 0.0, pitch: float = 1.0, min_gap: float = 0.0) -> void:
	var stream: AudioStream = _stream(sound, min_gap)
	if stream == null:
		return
	var p: AudioStreamPlayer3D = _world[_next_world]
	_next_world = (_next_world + 1) % _world.size()
	p.stream = stream
	p.global_position = at
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()

func _stream(sound: String, min_gap: float) -> AudioStream:
	played.append(sound)
	if played.size() > 64:
		played.pop_front()
	if not enabled:
		return null
	if min_gap > 0.0:
		var now: float = float(Time.get_ticks_msec()) * 0.001
		if float(_gap.get(sound, -1.0)) > now:
			return null
		_gap[sound] = now + min_gap
	if not _streams.has(sound):
		# Os do Castle Siege (tools/compose_siege_sfx.py) vivem à parte.
		var path: String = (SIEGE_SFX if sound.begins_with("cs_") else SFX) % sound
		_streams[sound] = load(path) if ResourceLoader.exists(path) else null
	return _streams[sound]
