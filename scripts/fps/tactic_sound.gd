extends "res://scripts/fps/fps_sound.gd"
## O som do TÁTICO: o do duelo e, para as abilidades e as ultimates, os do jogo original (audio/sfx/premium).

const Rules = preload("res://scripts/fps/tactic_rules.gd")
const P := "res://audio/sfx/premium/"
const MORE := {
	"carrega": "charging", "solta": "unleash", "quebra": "beat_miss", "cartao": "ult_card", "visor": "ready", "cura": "ability_weld", "couraca": "ability_dome", "clarao": "ability_blast", "orbital": "void_wave",
	"contas": "power", "salva": "volley", "meteoros": "meteors", "meteoro": "meteor", "florescer": "bloom", "cristal": "plating", "vortice": "singularity", "vortice_fim": "void_burst", "sentinelas": "sentries", "sentinela": "sentry",
	"arma": "ability_blast", "trovoada": "thunder", "trovao": "stun", "sobrecarga": "surge", "saque": "plunder", "sol": "sun_ray", "sol_tique": "sun_tick", "bazuca": "b_forge", "laser_tique": "laser_tick", "radio": "bounce",
}

func _ready() -> void:
	super()
	for k in 10:
		var p := AudioStreamPlayer3D.new()
		p.bus = "Duelo"
		p.unit_size = 7.0
		p.max_distance = 90.0
		p.attenuation_filter_cutoff_hz = 7000.0
		add_child(p)
		_far.append(p)

func tape(what: String) -> AudioStream:
	var file := ""
	if MORE.has(what):
		file = MORE[what]
	elif not KIT.has(what):                  # "explosao" é o rebentamento do duelo, não a abilidade
		var e := Rules.extra(what)
		if not e.is_empty():
			file = "ability_" + String(e[1])
	if file == "":
		return super(what)
	if not _tapes.has(what):
		var path := P + file + ".wav"
		_tapes[what] = load(path) if ResourceLoader.exists(path) else null
	return _tapes[what]
