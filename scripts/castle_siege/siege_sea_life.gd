extends Node3D
## O fundo do mar a mexer (mapa SUBMARINA): as algas ondulam (no próprio desenho, sem custo
## de CPU), os cardumes nadam à volta, as bolhas sobem, o submarino balança, raios de luz da
## superfície e neve marinha à volta de quem joga. Nos telemóveis fracos, menos neve.

const SWAY_SHADER := """
shader_type spatial;
render_mode cull_disabled;
uniform vec4 albedo : source_color = vec4(0.3, 0.8, 0.5, 1.0);
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = max(VERTEX.y, 0.0);
	float k = h * h * 0.07;
	VERTEX.x += sin(TIME * 1.25 + wp.x * 0.35 + wp.z * 0.21) * k;
	VERTEX.z += cos(TIME * 1.05 + wp.z * 0.31 + wp.x * 0.17) * k * 0.8;
}
void fragment() {
	ALBEDO = albedo.rgb;
	ROUGHNESS = 0.65;
}
"""
const RAY_COUNT := 9

var view
var _schools: Array = []    # [pivot, velocidade]
var _bubbles: Array = []    # [nó, y de base, fase]
var _bobs: Array = []       # [nó, y de base]
var _rays: Array = []
var _snow: CPUParticles3D
var _time := 0.0

func setup(p_view) -> void:
	view = p_view
	_make_rays()
	_make_snow(bool(view.get("weak_device")))

## Um cardume a nadar à volta de um ponto (raio e velocidade ao acaso).
func add_school(node: Node3D) -> void:
	var pivot := Node3D.new()
	pivot.name = "Cardume"
	add_child(pivot)
	var centre: Vector3 = node.global_position if node.is_inside_tree() else node.position
	pivot.position = centre + Vector3(randf_range(-3, 3), 0, randf_range(-3, 3))
	node.reparent(pivot)
	node.position = Vector3(randf_range(4.0, 7.0), 0, 0)
	node.rotation = Vector3(0, PI * 0.5, 0)
	_schools.append([pivot, randf_range(0.18, 0.32) * (1.0 if randf() < 0.5 else -1.0)])

func add_bubbles(node: Node3D) -> void:
	_bubbles.append([node, node.position.y, randf() * 4.0])

func add_bob(node: Node3D) -> void:
	_bobs.append([node, node.position.y])

## As algas de um lote passam a ondular no desenho (a cor é a da peça).
func sway(holder: Node3D) -> void:
	var shader := Shader.new()
	shader.code = SWAY_SHADER
	for batch in holder.get_children():
		if batch is MultiMeshInstance3D:
			var mat := ShaderMaterial.new()
			mat.shader = shader
			var base = (batch as MultiMeshInstance3D).material_override
			var colour := Color(0.3, 0.8, 0.5)
			if base is StandardMaterial3D:
				colour = (base as StandardMaterial3D).albedo_color
			elif base is ShaderMaterial and (base as ShaderMaterial).get_shader_parameter("albedo") != null:
				colour = (base as ShaderMaterial).get_shader_parameter("albedo")
			mat.set_shader_parameter("albedo", colour)
			(batch as MultiMeshInstance3D).material_override = mat

func _make_rays() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.0))
	grad.set_color(1, Color(0.85, 0.97, 1.0, 0.16))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0.5, 1.0)
	tex.fill_to = Vector2(0.5, 0.0)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.no_depth_test = false
	mat.disable_fog = true
	mat.albedo_texture = tex
	var quad := QuadMesh.new()
	quad.size = Vector2(4.0, 34.0)
	for k in RAY_COUNT:
		var ray := MeshInstance3D.new()
		ray.mesh = quad
		ray.material_override = mat
		ray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ray.position = Vector3(randf_range(-40, 40), 14.0, randf_range(-26, 26))
		ray.rotation = Vector3(deg_to_rad(randf_range(-14, -8)), randf_range(0, TAU), 0)
		add_child(ray)
		_rays.append([ray, ray.rotation.x, randf() * TAU])

func _make_snow(weak: bool) -> void:
	_snow = CPUParticles3D.new()
	_snow.name = "NeveMarinha"
	_snow.amount = 70 if weak else 160
	_snow.lifetime = 7.0
	_snow.preprocess = 7.0
	_snow.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_snow.emission_box_extents = Vector3(14, 6, 14)
	_snow.direction = Vector3(0.2, -1, 0.1)
	_snow.spread = 25.0
	_snow.gravity = Vector3(0, -0.12, 0)
	_snow.initial_velocity_min = 0.05
	_snow.initial_velocity_max = 0.25
	_snow.local_coords = false
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.06, 0.06)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.9, 0.98, 1.0, 0.55)
	mesh.material = mat
	_snow.mesh = mesh
	add_child(_snow)

func _process(dt: float) -> void:
	_time += dt
	for s in _schools:
		(s[0] as Node3D).rotation.y += float(s[1]) * dt
	for b in _bubbles:
		var n := b[0] as Node3D
		if is_instance_valid(n):
			n.position.y = float(b[1]) + fmod(_time * 0.9 + float(b[2]), 4.0)
	for b in _bobs:
		var n := b[0] as Node3D
		if is_instance_valid(n):
			n.position.y = float(b[1]) + sin(_time * 0.5) * 0.6
			n.rotation.z = sin(_time * 0.35) * 0.04
	for r in _rays:
		(r[0] as Node3D).rotation.x = float(r[1]) + sin(_time * 0.3 + float(r[2])) * 0.03
	if view != null and view.player != null and is_instance_valid(view.player):
		_snow.global_position = view.player.camera.global_position
