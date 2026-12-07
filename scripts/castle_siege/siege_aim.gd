extends Node3D
## A mira das abilidades e das ultimates, como no League of Legends: Wild Rift. Enquanto se
## segura o botão, aparece no chão onde vai cair — um círculo nas que caem numa zona (meteoros,
## mísseis, trovoada, morteiro, fragmentação), uma linha azul ténue nos raios e tiros (raio de
## sol, laser, certeiro, explosão, bazuca, tiro gigante), um leque no LEQUE e o contorno da
## muralha na MURALHA. Arrastar o dedo mexe a mira; largar o botão lança; levar o dedo até
## CANCELAR desiste (a mira fica vermelha).

const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")

const BLUE := Color(0.3, 0.72, 1.0, 1.0)
const RED := Color(1.0, 0.32, 0.3, 1.0)
const LIFT := 0.05
const SHADER := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec4 tint : source_color = vec4(0.35, 0.78, 1.0, 1.0);
uniform int kind = 0;        // 0 círculo, 1 faixa, 2 leque
uniform float fill = 0.22;
uniform float edge = 1.0;
uniform float dim = 1.0;     // a passagem por trás das paredes é mais ténue
uniform float length_m = 10.0;
void fragment() {
	float a = 0.0;
	if (kind == 0) {
		vec2 p = UV * 2.0 - 1.0;
		float d = length(p);
		if (d > 1.0) { discard; }
		float rim = smoothstep(0.88, 0.95, d);
		float pulse = 1.0 - smoothstep(0.0, 0.05, abs(d - fract(TIME * 0.7)));
		a = fill + rim * edge + pulse * 0.22;
	} else if (kind == 1) {
		float side = abs(UV.x * 2.0 - 1.0);
		float rim = smoothstep(0.78, 0.94, side);
		float along = UV.y * length_m;
		float chevron = step(0.55, fract(along * 0.5 - side * 0.35 - TIME * 1.6)) * 0.12;
		float tip = smoothstep(0.96, 1.0, UV.y);
		a = fill + rim * edge * 0.75 + chevron + tip * edge;
	} else {
		float outer = smoothstep(0.93, 0.99, UV.y);
		float side = smoothstep(0.9, 1.0, abs(UV.x * 2.0 - 1.0));
		a = fill + (outer + side) * edge * 0.7;
	}
	ALBEDO = tint.rgb;
	ALPHA = clamp(a, 0.0, 1.0) * tint.a * dim;
}
"""

var player
var abilities
var id: String = ""               # o que está a ser apontado ("" = nada)
var target: Dictionary = {}       # o alvo que a mira mostra agora
var cancelling: bool = false      # o dedo está em CANCELAR
var reach_k: float = -1.0         # (MATA-MATA) arrastar um poder: o círculo cai a esta fração do alcance (-1: onde a mira bate)
var reach_max: float = -1.0       # (MATA-MATA) o alcance dos círculos não passa disto (o que se vê de cima; -1: sem limite)

var _circle: MeshInstance3D
var _line: MeshInstance3D
var _cone: MeshInstance3D
var _wall: MeshInstance3D
var _end: MeshInstance3D
var _materials: Array = []
var _shader: Shader
var _xray: Shader
var _cone_angle := -1.0

func setup(p_player, p_abilities) -> void:
	player = p_player
	abilities = p_abilities
	name = "Mira"

func _ready() -> void:
	_shader = Shader.new()
	_shader.code = SHADER
	# Por trás das paredes a mira continua a ver-se, mais ténue (sabe-se sempre onde vai cair).
	_xray = Shader.new()
	_xray.code = SHADER.replace("render_mode unshaded,", "render_mode unshaded, depth_test_disabled,")
	_circle = _piece(_plane(), 0)
	_end = _piece(_plane(), 0)
	_line = _piece(_plane(), 1)
	_wall = _piece(_plane(), 1)
	_cone = _piece(null, 2)
	_hide_all()

## Começa a apontar `power_id` (mostra a mira no chão).
func show_for(power_id: String) -> void:
	id = power_id
	cancelling = false
	_update()

## Acaba de apontar (lançou-se ou desistiu-se).
func hide_aim() -> void:
	id = ""
	cancelling = false
	target = {}
	_hide_all()

## O alvo que a mira mostra neste momento (ou o de agora, se não estiver a apontar).
func current_target() -> Dictionary:
	if id != "":
		_update()
	return target

func _process(_dt: float) -> void:
	if id == "":
		return
	if player == null or not bool(player.alive):
		hide_aim()
		return
	_update()

func _update() -> void:
	target = abilities.aim_target(player, id)
	if reach_k >= 0.0 and String(target.shape) == "circle":
		target = at_reach(target, reach_k)
	var color: Color = RED if cancelling else BLUE
	for mat in _materials:
		(mat as ShaderMaterial).set_shader_parameter("tint", color)
	_hide_all()
	var feet: Vector3 = target.origin
	match String(target.shape):
		"circle":
			var r: float = float(target.radius)
			var p: Vector3 = target.point
			_circle.visible = true
			_circle.transform = Transform3D(Basis.from_scale(Vector3(r * 2.0, 1.0, r * 2.0)), p + Vector3(0, LIFT, 0))
		"line":
			var dir: Vector3 = target.dir
			var reach: float = float(target.range)
			if not (String(target.id) in ["sun_ray", "sun_beam"]):
				var hit: Vector3 = target.point
				reach = clampf(Vector2(hit.x - feet.x, hit.z - feet.z).length(), 1.0, float(target.range))
				_end.visible = true
				_end.transform = Transform3D(Basis.from_scale(Vector3(1.2, 1.0, 1.2)), Vector3(hit.x, feet.y + LIFT + 0.01, hit.z))
			_strip(_line, feet + dir * 0.5, dir, reach - 0.5, maxf(float(target.width), 0.35))
		"cone":
			_fan(feet, target.dir, float(target.range), float(target.angle))
		"wall":
			var axis: Vector3 = target.dir
			var across := Vector3(-axis.z, 0, axis.x)
			var p: Vector3 = target.point
			_strip(_wall, p - across * float(target.width) * 0.5, across, float(target.width), 0.6)

## O círculo a `k` do alcance, para onde o robô está virado (no chão): no MATA-MATA, o comprimento
## do arrasto escolhe a distância.
func at_reach(t: Dictionary, k: float) -> Dictionary:
	var dir: Vector3 = t.dir
	dir.y = 0.0
	if dir.length() < 0.01:
		return t
	var feet: Vector3 = t.origin
	var full: float = float(t.range) if reach_max <= 0.0 else minf(float(t.range), reach_max)
	var spot: Vector3 = feet + dir.normalized() * full * clampf(k, 0.0, 1.0)
	var g: float = abilities.combat.ground(Vector3(spot.x, 30.0, spot.z), 60.0)
	spot.y = g if g > -999.0 else feet.y
	t.point = spot
	return t

## Uma faixa no chão de `from`, na direção `dir`, com `length` de comprido e `width` de largo.
func _strip(mi: MeshInstance3D, from: Vector3, dir: Vector3, length: float, width: float) -> void:
	var d := Vector3(dir.x, 0, dir.z).normalized()
	var side := Vector3(-d.z, 0, d.x)
	mi.visible = true
	mi.transform = Transform3D(Basis(side * width, Vector3.UP, d * length), from + d * length * 0.5 + Vector3(0, LIFT, 0))
	(mi.material_override as ShaderMaterial).set_shader_parameter("length_m", length)
	((mi.material_override as ShaderMaterial).next_pass as ShaderMaterial).set_shader_parameter("length_m", length)

## O leque do LEQUE: um setor no chão à frente.
func _fan(feet: Vector3, dir: Vector3, length: float, angle: float) -> void:
	if not is_equal_approx(angle, _cone_angle):
		_cone_angle = angle
		_cone.mesh = _sector(deg_to_rad(angle))
	var d := Vector3(dir.x, 0, dir.z).normalized()
	_cone.visible = true
	_cone.transform = Transform3D(Basis(Vector3(-d.z, 0, d.x), Vector3.UP, d).scaled(Vector3(length, 1.0, length)), feet + Vector3(0, LIFT, 0))

func _hide_all() -> void:
	for mi in [_circle, _line, _cone, _wall, _end]:
		if mi != null:
			mi.visible = false

func _piece(mesh: Mesh, kind: int) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("kind", kind)
	mat.render_priority = 2
	var behind := ShaderMaterial.new()
	behind.shader = _xray
	behind.set_shader_parameter("kind", kind)
	behind.set_shader_parameter("dim", 0.38)
	behind.render_priority = 1
	mat.next_pass = behind
	_materials.append(behind)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	_materials.append(mat)
	return mi

## Um quadrado de 1×1 deitado no chão (X de lado, Z para a frente), com o UV.y ao comprido.
static func _plane() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var corners := [Vector3(-0.5, 0, -0.5), Vector3(0.5, 0, -0.5), Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5)]
	var uvs := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_uv(uvs[k])
		st.set_normal(Vector3.UP)
		st.add_vertex(corners[k])
	return st.commit()

## Um setor (leque) de raio 1 e abertura `angle`, a abrir para +Z, com o UV.y do centro à borda.
static func _sector(angle: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 24
	for k in n:
		var a0: float = -angle * 0.5 + angle * float(k) / n
		var a1: float = -angle * 0.5 + angle * float(k + 1) / n
		st.set_uv(Vector2(0.5, 0.0))
		st.set_normal(Vector3.UP)
		st.add_vertex(Vector3.ZERO)
		st.set_uv(Vector2(float(k) / n, 1.0))
		st.add_vertex(Vector3(sin(a0), 0, cos(a0)))
		st.set_uv(Vector2(float(k + 1) / n, 1.0))
		st.add_vertex(Vector3(sin(a1), 0, cos(a1)))
	return st.commit()
