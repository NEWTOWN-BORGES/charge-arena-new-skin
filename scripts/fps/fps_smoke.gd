extends Node3D
## Uma nuvem de fumo: cresce, fica e desfaz-se. Tapa a vista a quem olha através dela, a ti e ao rival (fps_map.gd, fogged).

const Rules = preload("res://scripts/fps/fps_rules.gd")
const PcLook = preload("res://scripts/presentation/pc_look.gd")

var age := 0.0
var size := 0.0
var map
var puffs := 22
var _cloud: MultiMeshInstance3D
var _dice := RandomNumberGenerator.new()

func start(p_map, at: Vector3, rich: bool) -> void:
	map = p_map
	puffs = 34 if rich else 20
	map.smokes.append(self)
	global_position = at + Vector3(0, 0.9, 0)
	_dice.seed = 5
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	var card := QuadMesh.new()
	card.size = Vector2(2, 2)
	many.mesh = card
	many.instance_count = puffs
	many.custom_aabb = AABB(Vector3.ONE * -7.0, Vector3.ONE * 14.0)
	for k in puffs:
		# Em espiral por uma cúpula achatada: enche sem se notarem as folhas.
		var a := k * 2.39996
		var d := sqrt((k + 0.5) / puffs)
		var up := _dice.randf_range(-0.22, 0.62) * (1.0 - d * 0.45)
		var at_k := Vector3(cos(a) * d * 0.74, up, sin(a) * d * 0.74)
		many.set_instance_transform(k, Transform3D(Basis.from_scale(Vector3.ONE * _dice.randf_range(0.52, 0.78)), at_k))
		many.set_instance_custom_data(k, Color(_dice.randf(), _dice.randf_range(-1, 1), _dice.randf_range(0.0, 0.5), 0))
	_cloud = MultiMeshInstance3D.new()
	_cloud.multimesh = many
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/fps_fumo.gdshader")
	mat.set_shader_parameter("ruido", load("res://art/fps/ruido.png"))
	mat.set_shader_parameter("dentro", 1.0 if map.inside(global_position) else 0.0)
	_cloud.material_override = mat
	_cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_cloud)

func _process(dt: float) -> void:
	age += dt
	var grow := 1.0 - pow(1.0 - clampf(age / 1.5, 0.0, 1.0), 3.0)
	size = Rules.SMOKE_RADIUS * grow
	var fade := 1.0 - smoothstep(Rules.SMOKE_TIME - 2.6, Rules.SMOKE_TIME, age)
	_cloud.scale = Vector3(size, size * 0.72, size)
	_cloud.material_override.set_shader_parameter("quanto", fade)
	if fade < 0.45:
		size = 0.0
	if age >= Rules.SMOKE_TIME:
		map.smokes.erase(self)
		queue_free()

func _exit_tree() -> void:
	if map != null:
		map.smokes.erase(self)

func between(a: Vector3, b: Vector3) -> bool:
	if size < 1.0:
		return false
	var near := Geometry3D.get_closest_point_to_segment(global_position, a, b)
	var off := near - global_position
	off.y /= 0.75
	return off.length() < size * 0.72

## Quanto fumo tem um olho à volta (0..1): por dentro da nuvem não se vê quase nada.
func around(at: Vector3) -> float:
	var off := at - global_position
	off.y /= 0.75
	return clampf((size * 0.92 - off.length()) / 1.0, 0.0, 1.0)
