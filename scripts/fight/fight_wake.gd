extends MeshInstance3D
## Uma fita para cada pé, punho e ombro. A malha é fixa e partilhada.
## As seis trajetórias guardam posições no mundo, mesmo quando o corpo roda.
const SHADER := preload("res://shaders/fight_wake.gdshader")
const TRACKS := 6
const LIMBS := ["leg_l", "leg_r", "l", "r"]
const POINTS := 7
const LIFE := 0.125
static var _mesh: ArrayMesh
var _mat := ShaderMaterial.new()
var _path := PackedVector4Array()
var _past: Array = []               # [idade, seis pontos com a intensidade em w]
var _last := Vector3.ZERO
var _silent := 0.0

func _init() -> void:
	name = "Passada"
	if _mesh == null:
		var positions := PackedVector3Array()
		var uv := PackedVector2Array()
		var indices := PackedInt32Array()
		for k in TRACKS:
			for j in POINTS:
				var a := positions.size()
				for side in [-1, 1]:
					positions.append(Vector3(k, j, side))
					uv.append(Vector2(j / float(POINTS - 1), side))
				if j + 1 < POINTS:
					indices.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = positions
		arrays[Mesh.ARRAY_TEX_UV] = uv
		arrays[Mesh.ARRAY_INDEX] = indices
		_mesh = ArrayMesh.new()
		_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh = _mesh
	_mat.shader = SHADER
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-7, -5, -7), Vector3(14, 12, 14))
	_path.resize(POINTS * TRACKS)
	visible = false

func paint(tone: Color) -> void:
	_mat.set_shader_parameter("tinta", tone.lerp(Color.WHITE, 0.12))

func clear() -> void:
	_past.clear()
	_silent = 0.0
	visible = false

## Os pontos estão nas juntas reais, depois da pose e do apoio da segunda mão.
func _points(f) -> PackedVector3Array:
	var m = f.motion
	var wrist: Vector3 = m.palm()
	var hand: Vector3 = m._upper[1].global_position
	if m._fore_r != null:
		hand = m._fore_r.global_transform * (m._barrel * (m._hand_l.position.length() + m._tall * 0.045))
	return PackedVector3Array([
		m._feet[0].global_transform * Vector3(0, 0, 0.07), m._feet[1].global_transform * Vector3(0, 0, 0.07),
		wrist, hand,
		m._upper[0].global_position - f.ahead() * 0.13,
		m._upper[1].global_position - f.ahead() * 0.13])

func trace(f, dt: float, arm: String, cutting: bool) -> void:
	if dt <= 0.0:
		return
	var root: Vector3 = f.global_position
	if dt > LIFE or root.distance_squared_to(_last) > 2.25:
		clear()
	_last = root
	var pace := Vector2(f.vel.x, f.vel.z).length()
	var step := smoothstep(1.7, 7.0, pace) if f.state in ["livre", "salto", "esquiva"] else 0.0
	var rush := smoothstep(0.06, 0.55, f._drag.length())
	if step == 0.0 and rush == 0.0 and arm.is_empty() and _past.is_empty():
		return
	var points := _points(f)
	var now := PackedVector4Array()
	var moving := false
	for k in TRACKS:
		var p := points[k]
		var strength := 0.0
		if not _past.is_empty():
			var prev: Vector4 = _past.back()[1][k]
			var distance := p.distance_to(Vector3(prev.x, prev.y, prev.z))
			var speed := distance / dt
			if k < 4:
				var strike: bool = arm == LIMBS[k] or (arm == "both" and k >= 2)
				strength = (0.59 if k < 2 else 0.36) * step * smoothstep(2.2, 8.0, speed)
				if strike:
					strength = maxf(strength, smoothstep(1.6, 6.4, speed))
				if cutting and k == 3:
					strength = 0.0
			else:
				strength = minf(1.0, 0.46 * step + 0.76 * rush + (0.58 if arm == "body" else 0.0)) * smoothstep(2.5, 7.5, speed)
			# Uma troca de pose não deve desenhar uma linha até ao outro lado do corpo.
			if distance > maxf(0.90, 43.0 * dt):
				for sample in _past:
					sample[1][k] = Vector4(p.x, p.y, p.z, 0.0)
				strength = 0.0
		now.append(Vector4(p.x, p.y, p.z, strength))
		moving = moving or strength > 0.015
	_silent = 0.0 if moving else _silent + dt
	for sample in _past:
		sample[0] += dt
	_past.append([0.0, now])
	while _past.size() > 2 and (_past[1][0] >= LIFE or _past.size() > 32):
		_past.pop_front()
	if _silent >= LIFE:
		visible = false
		_past = [_past.back()] if step > 0.0 or rush > 0.0 or not arm.is_empty() else []
		return
	if not moving and not visible:
		return
	# Repõe os sete instantes à mesma distância no tempo a 30, 60 ou 120 FPS.
	var i := _past.size() - 1
	for j in POINTS:
		var age := LIFE * j / (POINTS - 1)
		while i > 0 and _past[i - 1][0] <= age:
			i -= 1
		var b: Array = _past[i]
		var a: Array = _past[maxi(0, i - 1)]
		var t := clampf((age - b[0]) / maxf(a[0] - b[0], 0.00001), 0.0, 1.0)
		for k in TRACKS:
			_path[k * POINTS + j] = (b[1][k] as Vector4).lerp(a[1][k], t)
	_mat.set_shader_parameter("pontos", _path)
	visible = true
