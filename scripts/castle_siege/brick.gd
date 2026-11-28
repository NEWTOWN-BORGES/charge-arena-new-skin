extends StaticBody3D
## Um tijolo destrutível individual do castelo. É o tijolo padrão do jogo (vermelho/azul),
## construído pela mesma função dos outros modos, com 3 vidas: encolhe a cada golpe e
## desaparece à terceira. A integridade do castelo resulta do estado real destes tijolos.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Robots = preload("res://scripts/presentation/robots.gd")

## O tijolo do jogo enche a célula toda, deixando só uma junta fina (como a argamassa
## de uma parede a sério): 0.97 = 3% de junta.
const VISUAL_FILL := 0.97

# Uma só forma de colisão para todos os tijolos (são todos do mesmo tamanho).
static var _shape: BoxShape3D
# Tamanho real da malha do tijolo do jogo, medido uma vez.
static var _mesh_size := Vector3.ZERO

var team: int = 0
var lives: int = Config.BRICK_LIVES
var counts_for_win: bool = true

var _visual: Node3D
var _base_scale := Vector3.ONE

## view é o orquestrador (serve de contexto ao Robots.brick: materials, quality_level).
func setup(view: Node3D, p_team: int, color: Color, valid: bool = true) -> void:
	team = p_team
	lives = Config.BRICK_LIVES
	counts_for_win = valid
	set_meta("is_brick", true)
	set_meta("team", team)

	if _shape == null:
		_shape = BoxShape3D.new()
		_shape.size = Config.BRICK_SIZE
	var col := CollisionShape3D.new()
	col.shape = _shape
	add_child(col)

	# O tijolo padrão do jogo, na cor da equipa (skin -1 = tijolo de arena padrão),
	# esticado para encher a célula: os tijolos ficam encostados, parede sólida.
	_visual = Node3D.new()
	add_child(_visual)
	Robots.brick(view, _visual, -1, color, false, "")
	if _mesh_size == Vector3.ZERO:
		_mesh_size = _measure(_visual)
	var fill: Vector3 = Config.BRICK_SIZE * VISUAL_FILL
	_base_scale = Vector3(fill.x / _mesh_size.x, fill.y / _mesh_size.y, fill.z / _mesh_size.z)
	_visual.scale = _base_scale
	_visual.position.y = -fill.y * 0.5

## Caixa envolvente das peças visíveis do tijolo (no espaço do próprio tijolo).
static func _measure(node: Node3D) -> Vector3:
	var box := AABB()
	var first := true
	for ch in node.get_children():
		if ch is MeshInstance3D and ch.mesh != null:
			var a: AABB = ch.transform * ch.mesh.get_aabb()
			box = a if first else box.merge(a)
			first = false
	return box.size if not first else Vector3.ONE

## Tira uma vida. Devolve true se o tijolo foi destruído neste golpe.
func take_damage(amount: int = 1) -> bool:
	lives -= amount
	if lives <= 0:
		return true
	_shrink()
	return false

func _shrink() -> void:
	# Encolhe com as vidas que restam, como nos outros modos (3→1.0, 2→0.84, 1→0.68).
	if is_instance_valid(_visual):
		var f: float = clampf(float(lives) / float(Config.BRICK_LIVES), 0.0, 1.0)
		_visual.scale = _base_scale * (0.52 + 0.48 * f)
