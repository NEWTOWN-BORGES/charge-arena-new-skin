extends RefCounted
## Estado das habilidades de um personagem: carga da ultimate e recarga da reparação.
## Arquitetura extensível — cada personagem recebe um "kind" de ultimate e, opcionalmente,
## a reparação. Os efeitos reais (mísseis, repor tijolos) são executados pelo orquestrador.

const Config = preload("res://scripts/castle_siege/siege_config.gd")

var ult_kind: String = "missile_rain"   # ultimate atribuída ao personagem
var ult_progress: int = 0               # tijolos inimigos destruídos pela equipa
var can_repair: bool = false            # só os personagens de suporte (BROTO) reparam
var repair_cd: float = 0.0

func update(dt: float) -> void:
	if repair_cd > 0.0:
		repair_cd -= dt

func add_ult_progress(n: int = 1) -> void:
	ult_progress += n

func ult_ready() -> bool:
	return ult_progress >= Config.ULT_CHARGE_BRICKS

func ult_fraction() -> float:
	return clampf(float(ult_progress) / float(Config.ULT_CHARGE_BRICKS), 0.0, 1.0)

func consume_ult() -> void:
	ult_progress = 0

func repair_ready() -> bool:
	return can_repair and repair_cd <= 0.0

func use_repair() -> void:
	repair_cd = Config.REPAIR_COOLDOWN
