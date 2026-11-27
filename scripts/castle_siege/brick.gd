extends StaticBody3D
## Um tijolo destrutível individual do castelo. A integridade do castelo resulta do
## estado real destes tijolos — não de uma barra de vida.

const Config = preload("res://scripts/castle_siege/siege_config.gd")

var team: int = 0
var material_kind: String = "normal"
var max_hp: float = 25.0
var hp: float = 25.0
var counts_for_win: bool = true   # só os tijolos "válidos" contam para a vitória

var _mesh: MeshInstance3D
var _mat: StandardMaterial3D

func setup(p_team: int, p_material: String, color: Color, valid: bool = true) -> void:
	team = p_team
	material_kind = p_material
	max_hp = Config.brick_hp(p_material)
	hp = max_hp
	counts_for_win = valid

	var size: Vector3 = Config.BRICK_SIZE * 0.95
	set_meta("is_brick", true)
	set_meta("team", team)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	add_child(col)

	_mesh = MeshInstance3D.new()
	var box_m := BoxMesh.new()
	box_m.size = size
	_mat = StandardMaterial3D.new()
	_mat.albedo_color = _base_color(color)
	_mat.metallic = 0.2
	_mat.roughness = 0.45
	_mat.emission_enabled = true
	_mat.emission = color.darkened(0.55)
	_mat.emission_energy_multiplier = 0.35
	_mesh.mesh = box_m
	_mesh.material_override = _mat
	add_child(_mesh)

	# Pino tipo Lego no topo, só para o material blindado ficar com leitura diferente.
	if material_kind != "normal":
		var stud := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.15
		sm.bottom_radius = 0.15
		sm.height = 0.08
		stud.mesh = sm
		stud.material_override = _mat
		stud.position.y = size.y * 0.5 + 0.04
		add_child(stud)

func _base_color(team_color: Color) -> Color:
	match material_kind:
		"reforcado":
			return team_color.lerp(Color("c9d4e0"), 0.35)
		"blindado":
			return team_color.lerp(Color("8a94a6"), 0.55)
		_:
			return team_color.darkened(0.15)

## Aplica dano. Devolve true se o tijolo foi destruído neste golpe.
func take_damage(amount: float) -> bool:
	hp -= amount
	if hp <= 0.0:
		return true
	_update_damage_visual()
	return false

func _update_damage_visual() -> void:
	# Fissuras progressivas: escurece e encolhe ligeiramente à medida que parte.
	var frac: float = clampf(hp / max_hp, 0.0, 1.0)
	if is_instance_valid(_mesh):
		_mesh.scale = Vector3.ONE * (0.82 + 0.18 * frac)
	if _mat != null:
		_mat.emission_energy_multiplier = 0.35 + (1.0 - frac) * 0.9
