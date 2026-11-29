extends StaticBody3D
## O coração do castelo: um cristal na cor da equipa a flutuar no rés-do-chão da torre de
## menagem, com a porta selada a tijolos. Só pode ser atingido quando o castelo já não tiver
## tijolos de pé (partem-se todos primeiro); aí leva dano como um robô — tiros, explosões,
## raios, chuvas, sentinelas — do que o consegue ver. Um feixe de luz sobe da torre de menagem
## para se saber sempre onde está. Quando a vida acaba, rebenta, e a equipa que o partiu ganha.

const Config = preload("res://scripts/castle_siege/siege_config.gd")

signal damaged(amount: float, from: Vector3)
signal destroyed(by)

const MAX_HEALTH := 600.0
const RADIUS := 0.62               # a esfera de colisão do cristal
const HEIGHT := 1.25               # o meio do cristal acima do chão
const BEAM_HEIGHT := 15.0
const BEAM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.0, 0.8, 1.0, 1.0);
uniform float strength = 1.0;
uniform float height = 15.0;
varying float h;
void vertex() {
	h = VERTEX.y / height + 0.5;
}
void fragment() {
	float rim = pow(1.0 - abs(dot(NORMAL, VIEW)), 1.4);
	float bands = 0.75 + 0.25 * sin(h * 46.0 - TIME * 5.0);
	float fade = smoothstep(0.0, 0.12, h) * pow(1.0 - h, 1.6);
	ALBEDO = tint.rgb * (0.25 + rim * 0.9) * bands * fade * strength;
}
"""
const HALO_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.0, 0.8, 1.0, 1.0);
uniform float strength = 1.0;
void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}
void fragment() {
	float d = length(UV * 2.0 - 1.0);
	float glow = pow(clamp(1.0 - d, 0.0, 1.0), 2.2);
	ALBEDO = tint.rgb * glow * 1.4 * strength;
}
"""

var team: int = Config.TEAM_BLUE
var skin: int = -1
var alive: bool = true
var health: float = MAX_HEALTH
var is_local: bool = false
var last_hit: float = 99.0         # há quanto tempo levou o último golpe (s)
var last_attacker                  # quem lhe deu o último golpe
var ignore: Array = []             # o que não tapa a vista do coração (os robôs em jogo)
var field                          # o castelo que o guarda: enquanto tiver tijolos, nada lhe chega

var _color := Color.WHITE
var _gem: MeshInstance3D
var _gem_mat: StandardMaterial3D
var _halo: MeshInstance3D
var _rings: Array = []
var _beam: MeshInstance3D
var _light: OmniLight3D
var _pivot: Node3D
var _flash: float = 0.0
var _time: float = 0.0
var _gone: float = 0.0             # depois de rebentar: o feixe apaga-se

func setup(p_team: int, color: Color) -> void:
	team = p_team
	_color = color
	name = "CoracaoAzul" if team == Config.TEAM_BLUE else "CoracaoVermelho"
	set_meta("team", team)
	set_meta("is_heart", true)
	collision_layer = 1
	collision_mask = 0
	var shape := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = RADIUS
	shape.shape = sphere
	shape.position.y = HEIGHT
	add_child(shape)
	_build()

## Ainda há tijolos do castelo de pé? (então o coração não pode ser atingido)
func guarded_by_bricks() -> bool:
	return field != null and int(field.alive_count) > 0

func center() -> Vector3:
	return global_position + Vector3(0, HEIGHT, 0)

func fraction() -> float:
	return clampf(health / MAX_HEALTH, 0.0, 1.0)

## Vê-se de `from`? (só o que vê o coração lhe faz dano: os tijolos, o mapa e as muralhas tapam)
func exposed_to(from: Vector3) -> bool:
	if guarded_by_bricks():
		return false
	if from == Vector3.INF or not is_inside_tree():
		return true
	var c: Vector3 = center()
	var to: Vector3 = c + (from - c).normalized() * (RADIUS * 0.85)
	if from.distance_to(to) < 0.05:
		return true
	var query := PhysicsRayQueryParameters3D.create(from, to)
	var skip: Array[RID] = [get_rid()]
	for r in ignore:
		if is_instance_valid(r) and r is CollisionObject3D:
			skip.append((r as CollisionObject3D).get_rid())
	query.exclude = skip
	return get_world_3d().direct_space_state.intersect_ray(query).is_empty()

## Leva dano de `attacker` (vindo de `from`). A zero, rebenta.
func take_damage(amount: float, from: Vector3 = Vector3.INF, attacker = null) -> void:
	if not alive or amount <= 0.0:
		return
	health = maxf(health - amount, 0.0)
	last_hit = 0.0
	last_attacker = attacker
	_flash = 1.0
	damaged.emit(amount, from)
	if health <= 0.0:
		alive = false
		collision_layer = 0
		_gone = 0.0
		destroyed.emit(attacker)

# ---------------------------------------------------------------- o desenho

func _process(dt: float) -> void:
	_time += dt
	last_hit += dt
	_flash = move_toward(_flash, 0.0, dt * 4.0)
	if not alive:
		_gone += dt
		var k: float = clampf(1.0 - _gone / 1.4, 0.0, 1.0)
		_pivot.visible = false
		(_beam.material_override as ShaderMaterial).set_shader_parameter("strength", k * 2.0)
		_beam.scale = Vector3(1.0 + (1.0 - k) * 2.5, 1.0, 1.0 + (1.0 - k) * 2.5)
		_light.light_energy = 6.0 * k * k
		_beam.visible = k > 0.0
		_light.visible = k > 0.0
		return
	var hurt: float = 1.0 - fraction()
	# Quanto mais ferido, mais depressa gira e mais o feixe treme.
	_pivot.position.y = HEIGHT + sin(_time * 1.6) * 0.08
	_gem.rotation.y += dt * (0.9 + hurt * 2.4)
	_gem.scale = Vector3.ONE * (1.0 + _flash * 0.12)
	for i in _rings.size():
		var ring: Node3D = _rings[i]
		ring.rotation.y += dt * (1.3 + i * 0.7) * (1.0 + hurt)
	var hot: Color = _color.lerp(Color.WHITE, _flash * 0.75)
	_gem_mat.emission = hot
	_gem_mat.emission_energy_multiplier = 1.7 + _flash * 3.0 + 0.4 * sin(_time * (3.0 + hurt * 9.0))
	var flicker: float = 1.0 if hurt < 0.65 else (0.75 + 0.25 * sin(_time * 31.0))
	(_beam.material_override as ShaderMaterial).set_shader_parameter("strength", (0.9 + _flash * 1.5) * flicker)
	(_halo.material_override as ShaderMaterial).set_shader_parameter("strength", 0.8 + _flash * 1.6)
	_light.light_energy = 1.8 + _flash * 4.0

func _build() -> void:
	# O pedestal, com um aro aceso na cor da equipa.
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color("2b3040")
	stone.metallic = 0.4
	stone.roughness = 0.45
	var base := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.46
	cyl.bottom_radius = 0.6
	cyl.height = 0.32
	cyl.radial_segments = 16
	base.mesh = cyl
	base.material_override = stone
	base.position.y = 0.16
	add_child(base)
	var rim := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.44
	torus.outer_radius = 0.5
	torus.rings = 24
	torus.ring_segments = 6
	rim.mesh = torus
	rim.material_override = _glow_material(_color)
	rim.position.y = 0.33
	add_child(rim)
	# O cristal (a flutuar e a girar), com dois anéis à volta e um halo de luz.
	_pivot = Node3D.new()
	_pivot.name = "Cristal"
	_pivot.position.y = HEIGHT
	add_child(_pivot)
	_gem = MeshInstance3D.new()
	_gem.mesh = _gem_mesh()
	_gem_mat = StandardMaterial3D.new()
	_gem_mat.albedo_color = _color.darkened(0.25)
	_gem_mat.metallic = 0.25
	_gem_mat.roughness = 0.12
	_gem_mat.emission_enabled = true
	_gem_mat.emission = _color
	_gem_mat.emission_energy_multiplier = 1.7
	_gem_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_gem.material_override = _gem_mat
	_pivot.add_child(_gem)
	for i in 2:
		var ring := MeshInstance3D.new()
		var t := TorusMesh.new()
		t.inner_radius = 0.7
		t.outer_radius = 0.76
		t.rings = 32
		t.ring_segments = 6
		ring.mesh = t
		ring.material_override = _glow_material(_color.lightened(0.25))
		ring.rotation = Vector3(deg_to_rad(28.0 if i == 0 else -24.0), 0.0, deg_to_rad(12.0 if i == 0 else -16.0))
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var holder := Node3D.new()
		holder.add_child(ring)
		_pivot.add_child(holder)
		_rings.append(holder)
	_halo = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(2.6, 2.6)
	_halo.mesh = quad
	var halo_mat := ShaderMaterial.new()
	var halo_shader := Shader.new()
	halo_shader.code = HALO_SHADER
	halo_mat.shader = halo_shader
	halo_mat.set_shader_parameter("tint", _color)
	_halo.material_override = halo_mat
	_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pivot.add_child(_halo)
	# O feixe de luz que sobe da torre de menagem (vê-se de longe por cima das muralhas).
	_beam = MeshInstance3D.new()
	var beam := CylinderMesh.new()
	beam.top_radius = 0.3
	beam.bottom_radius = 0.42
	beam.height = BEAM_HEIGHT
	beam.radial_segments = 14
	beam.rings = 1
	beam.cap_top = false
	beam.cap_bottom = false
	_beam.mesh = beam
	var beam_mat := ShaderMaterial.new()
	var beam_shader := Shader.new()
	beam_shader.code = BEAM_SHADER
	beam_mat.shader = beam_shader
	beam_mat.set_shader_parameter("tint", _color)
	beam_mat.set_shader_parameter("height", BEAM_HEIGHT)
	_beam.material_override = beam_mat
	_beam.position.y = HEIGHT + BEAM_HEIGHT * 0.5
	_beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_beam)
	_light = OmniLight3D.new()
	_light.light_color = _color
	_light.light_energy = 1.8
	_light.omni_range = 6.0
	_light.position.y = HEIGHT
	_light.shadow_enabled = false
	add_child(_light)

func _glow_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	return mat

## Um cristal de seis faces (bipirâmide), mais comprido para cima.
static func _gem_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := Vector3(0, 0.72, 0)
	var bottom := Vector3(0, -0.56, 0)
	var ring: Array = []
	for k in 6:
		var a: float = TAU * float(k) / 6.0
		ring.append(Vector3(cos(a) * 0.44, 0.06, sin(a) * 0.44))
	for k in 6:
		var a: Vector3 = ring[k]
		var b: Vector3 = ring[(k + 1) % 6]
		for tri in [[top, a, b], [bottom, b, a]]:
			var p0: Vector3 = tri[0]
			var p1: Vector3 = tri[1]
			var p2: Vector3 = tri[2]
			var n: Vector3 = (p1 - p0).cross(p2 - p0).normalized()
			if n.dot((p0 + p1 + p2) / 3.0) < 0.0:
				n = -n
			for p in [p0, p1, p2]:
				st.set_normal(n)
				st.add_vertex(p)
	return st.commit()
