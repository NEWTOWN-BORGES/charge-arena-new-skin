extends RefCounted
## O duelo em 1.ª pessoa (scripts/fps): todos os números num só sítio. Metros, segundos e radianos.

# Andar
const WALK := 4.5
const RUN := 7.2
const CROUCH := 2.5
const AIM_PACE := 0.6               # a apontar, que parte do passo sobra
const ACCEL := 52.0
const BRAKE := 42.0
const AIR := 12.0
const GRAVITY := 22.0
const FALL := 1.3                   # cai mais depressa do que sobe
const JUMP := 1.12
const COYOTE := 0.11
const BUFFER := 0.13
const SLIDE_FROM := 5.8
const SLIDE_TIME := 0.8
const SLIDE_PUSH := 2.4
const SLIDE_DRAG := 6.5
const CLIMB_MIN := 0.42             # subir a uma borda: de tanto…
const CLIMB_MAX := 1.62             # …a tanto acima dos pés
const CLIMB_TIME := 0.44
const HEAVY := 10.5                 # cair a mais do que isto trava um instante
const STAND := 1.8
const LOW := 1.12
const EYE := 1.6
const EYE_LOW := 1.0
const EYE_SLIDE := 0.76
const RADIUS := 0.36
const LEAN := 0.44                  # espreitar: quanto os olhos saem para o lado
const LEAN_TILT := 0.21
const FOV := 60.0                   # na vertical
const FOV_RUN := 65.0
const FOV_AIM := 38.0

# Vida: não há remédios. Quem se esconde uns segundos recompõe-se.
const HEALTH := 100.0
const HEAL_AFTER := 5.0
const HEAL_RATE := 24.0

# A arma
const MAG := 30
const GAP := 0.105                  # entre tiros
const RELOAD := 1.75
const DAMAGE := 17.0
const HEAD := 1.8
const LEGS := 0.8
const NEAR := 16.0                  # daqui para lá perde força…
const FAR := 42.0                   # …até aqui
const FAR_SHARE := 0.66
const REACH := 120.0
const SPREAD := 0.013
const SPREAD_MOVE := 0.024
const SPREAD_AIR := 0.05
const SPREAD_AIM := 0.0011
const BLOOM := 0.0030
const BLOOM_MAX := 0.022
const KICK := Vector2(0.0046, 0.0105)     # para o lado, para cima
const RAISE := 0.17                 # de correr a poder disparar

# As granadas
const FRAGS := 2
const SMOKES := 2
const FUSE := 2.3
const THROW := 14.5
const LOB := 0.24                   # quanto sobe em relação à mira
const BLAST := 6.4
const BLAST_DAMAGE := 125.0
const SMOKE_AFTER := 1.2
const SMOKE_TIME := 14.0
const SMOKE_RADIUS := 4.1

# O duelo
const TO_WIN := 5
const ROUND_TIME := 100.0
const COUNTDOWN := 3.0
const AFTER := 3.2                  # entre rondas

# O que trava o quê
const WORLD := 1
const RAIL := 2

## Quem joga: teclado e rato, dedos ou o bot escrevem aqui; o piloto lê.
class Wish:
	extends RefCounted
	var move := Vector2.ZERO         # x = direita, y = frente
	var run := false
	var low := false                 # agachado enquanto for verdade
	var fire := false
	var aim := false
	var lean := 0.0                  # -1 esquerda, 1 direita
	var jump_held := false
	var throwing := ""               # "frag" ou "smoke" enquanto se segura; ao largar, sai
	var _look := Vector2.ZERO
	var _jump := false
	var _duck := false
	var _reload := false

	func look(by: Vector2) -> void:
		_look += by

	func take_look() -> Vector2:
		var out := _look
		_look = Vector2.ZERO
		return out

	func jump() -> void:
		_jump = true

	func duck() -> void:
		_duck = true

	func reload() -> void:
		_reload = true

	func take(what: String) -> bool:
		var out: bool = get("_" + what)
		set("_" + what, false)
		return out

	func clear() -> void:
		move = Vector2.ZERO
		run = false
		fire = false
		aim = false
		lean = 0.0
		jump_held = false
		throwing = ""
		_jump = false
		_duck = false
		_reload = false

static func damage_at(far: float, part: String) -> float:
	var hit := DAMAGE * lerpf(1.0, FAR_SHARE, clampf((far - NEAR) / (FAR - NEAR), 0.0, 1.0))
	return hit * (HEAD if part == "head" else (LEGS if part == "legs" else 1.0))
