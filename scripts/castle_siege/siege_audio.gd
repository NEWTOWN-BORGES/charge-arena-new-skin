extends Node
## Sons do Castle Siege — os do próprio jogo: o tiro de cada robô, impactos e quebras de tijolo,
## o som de cada abilidade e de cada ultimate. Tocados de um pequeno grupo de leitores
## reutilizados: os do mundo com posição (soam de onde acontecem), os do jogador sem ela.

const CombatAudio = preload("res://scripts/audio/combat_audio.gd")
const SFX := "res://audio/sfx/premium/%s.wav"
const SIEGE_SFX := "res://audio/sfx/siege/%s.wav"
const KENNEY_SFX := "res://audio/sfx/kenney/%s.ogg"   # os do Kenney (CC0): "k:<nome>"
const WORLD_VOICES := 12
const NEAR_VOICES := 6
const STEP_VOICES := 6
## O som do sítio: todos os sons do jogo passam por um bus com o eco de cada mapa (mais seco ao
## ar livre, metálico na estação, abafado debaixo de água) e um filtro que abafa tudo com pouca
## vida e ao ser destruído (siege_feel.gd).
const WORLD_BUS := &"SiegeMundo"
const SPACES := {
	"arena": {"room": 0.45, "damp": 0.5, "wet": 0.16, "cut": 20000.0},
	"ilhas": {"room": 0.25, "damp": 0.6, "wet": 0.07, "cut": 20000.0},
	"floresta": {"room": 0.35, "damp": 0.7, "wet": 0.1, "cut": 20000.0},
	"submarina": {"room": 0.7, "damp": 0.85, "wet": 0.24, "cut": 2600.0},
	"espaco": {"room": 0.55, "damp": 0.4, "wet": 0.15, "cut": 20000.0},
}
const MUFFLED_CUT := 900.0

## Sem ecrã (os testes, um servidor) não há quem ouça: não toca, mas regista o que tocaria.
var enabled: bool = true
var played: Array = []            # os últimos sons pedidos (para os testes)
var _world: Array = []
var _near: Array = []
var _next_world := 0
var _next_near := 0
var _streams: Dictionary = {}
var _gap: Dictionary = {}
var _steps: Array = []
var _next_step := 0
var muffle := 0.0                 # 0 = limpo; 1 = tudo abafado (pouca vida, destruído)
var _base_cut := 20000.0
var _cut := 20000.0

func _ready() -> void:
	enabled = DisplayServer.get_name() != "headless"
	var bus: StringName = _world_bus(CombatAudio.prepare_bus())
	for i in STEP_VOICES:
		var p := AudioStreamPlayer3D.new()
		p.bus = bus
		p.unit_size = 6.0
		p.max_distance = 42.0
		add_child(p)
		_steps.append(p)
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

## O bus do mundo (o eco e o filtro), a mandar para o do combate.
func _world_bus(send: StringName) -> StringName:
	var index := AudioServer.get_bus_index(WORLD_BUS)
	if index < 0:
		AudioServer.add_bus()
		index = AudioServer.bus_count - 1
		AudioServer.set_bus_name(index, WORLD_BUS)
		AudioServer.add_bus_effect(index, AudioEffectReverb.new())
		AudioServer.add_bus_effect(index, AudioEffectLowPassFilter.new())
	AudioServer.set_bus_send(index, send)
	return WORLD_BUS

## O eco do mapa (SPACES); na SUBMARINA, tudo um pouco abafado (debaixo de água).
func set_space(map_id: String) -> void:
	var space: Dictionary = SPACES.get(map_id, SPACES.arena)
	var index := AudioServer.get_bus_index(WORLD_BUS)
	if index < 0:
		return
	var reverb := AudioServer.get_bus_effect(index, 0) as AudioEffectReverb
	reverb.room_size = float(space.room)
	reverb.damping = float(space.damp)
	reverb.wet = float(space.wet)
	reverb.dry = 1.0
	reverb.predelay_msec = 30.0
	_base_cut = float(space.cut)
	_cut = _base_cut
	(AudioServer.get_bus_effect(index, 1) as AudioEffectLowPassFilter).cutoff_hz = _cut

func _process(dt: float) -> void:
	var want: float = lerpf(_base_cut, minf(_base_cut, MUFFLED_CUT), clampf(muffle, 0.0, 1.0))
	if absf(want - _cut) > 1.0:
		_cut = lerpf(_cut, want, minf(dt * 5.0, 1.0))
		var index := AudioServer.get_bus_index(WORLD_BUS)
		if index >= 0:
			(AudioServer.get_bus_effect(index, 1) as AudioEffectLowPassFilter).cutoff_hz = _cut

## Ao sair do modo, nada fica a tocar (o servidor de som larga os sons já) e o bus do mundo sai.
func _exit_tree() -> void:
	for p in _world + _near + _steps:
		p.stop()
		p.stream = null
	var index := AudioServer.get_bus_index(WORLD_BUS)
	if index >= 0:
		AudioServer.remove_bus(index)

## Um passo, de onde o robô pisa (vozes à parte: os passos não calam os tiros).
func play_step(sound: String, at: Vector3, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var stream: AudioStream = _stream(sound, 0.0)
	if stream == null:
		return
	var p: AudioStreamPlayer3D = _steps[_next_step]
	_next_step = (_next_step + 1) % _steps.size()
	p.stream = stream
	p.global_position = at
	p.volume_db = volume_db
	p.pitch_scale = pitch
	p.play()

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
		var path: String = KENNEY_SFX % sound.substr(2) if sound.begins_with("k:") else (SIEGE_SFX if sound.begins_with("cs_") else SFX) % sound
		_streams[sound] = load(path) if ResourceLoader.exists(path) else null
	return _streams[sound]
