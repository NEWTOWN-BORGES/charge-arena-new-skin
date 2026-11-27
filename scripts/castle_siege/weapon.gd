extends RefCounted
## Estado da arma de um personagem: cadência, carregador e recarga.
## A simulação das balas vive no orquestrador (uma só malha de raycast, com pooling).

const Config = preload("res://scripts/castle_siege/siege_config.gd")

var ammo: int = Config.MAG_SIZE
var cooldown: float = 0.0
var reloading: bool = false
var reload_timer: float = 0.0

func update(dt: float) -> void:
	if cooldown > 0.0:
		cooldown -= dt
	if reloading:
		reload_timer -= dt
		if reload_timer <= 0.0:
			reloading = false
			ammo = Config.MAG_SIZE

func can_fire() -> bool:
	return cooldown <= 0.0 and not reloading and ammo > 0

## Marca um disparo (consome munição e arma a cadência). Começa a recarga se esvaziar.
func on_fire() -> void:
	ammo -= 1
	cooldown = Config.FIRE_INTERVAL
	if ammo <= 0:
		start_reload()

func start_reload() -> void:
	if reloading or ammo >= Config.MAG_SIZE:
		return
	reloading = true
	reload_timer = Config.RELOAD_TIME

func reset() -> void:
	ammo = Config.MAG_SIZE
	cooldown = 0.0
	reloading = false
	reload_timer = 0.0
