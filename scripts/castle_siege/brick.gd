extends StaticBody3D
## Um tijolo destrutível individual do castelo. É o tijolo padrão do jogo (vermelho/azul),
## construído pela mesma função dos outros modos, com 3 vidas: encolhe a cada golpe e
## desaparece à terceira. A integridade do castelo resulta do estado real destes tijolos.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Robots = preload("res://scripts/presentation/robots.gd")

var team: int = 0
var lives: int = Config.BRICK_LIVES
var counts_for_win: bool = true

var _visual: Node3D

## view é o orquestrador (serve de contexto ao Robots.brick: materials, quality_level).
func setup(view: Node3D, p_team: int, color: Color, valid: bool = true) -> void:
	team = p_team
	lives = Config.BRICK_LIVES
	counts_for_win = valid
	set_meta("is_brick", true)
	set_meta("team", team)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Config.BRICK_SIZE
	col.shape = box
	add_child(col)

	# O tijolo padrão do jogo, na cor da equipa (skin -1 = tijolo de arena padrão).
	_visual = Node3D.new()
	add_child(_visual)
	Robots.brick(view, _visual, -1, color, false, "")
	# Ajusta o tijolo do jogo ao passo do castelo (tipo Lego), a ler individualmente.
	_visual.scale = Vector3.ONE * 1.02
	_visual.position.y = -Config.BRICK_SIZE.y * 0.5

## Tira uma vida. Devolve true se o tijolo foi destruído neste golpe.
func take_damage(amount: int = 1) -> bool:
	lives -= amount
	if lives <= 0:
		return true
	_shrink()
	return false

func _shrink() -> void:
	# Encolhe com as vidas que restam, como nos outros modos (3→1.0, 2→0.82, 1→0.64).
	if is_instance_valid(_visual):
		var f: float = clampf(float(lives) / float(Config.BRICK_LIVES), 0.0, 1.0)
		_visual.scale = Vector3.ONE * (1.35 * (0.52 + 0.48 * f))
