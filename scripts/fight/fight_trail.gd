extends MeshInstance3D
## O rasto de um golpe: uma fita de luz por onde passou o punho, o pé ou a lâmina, que se apaga da cauda para a cabeça.

const LIFE := 0.16
const CODE := "shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform float hot = 0.6;
void fragment() {
	float tail = UV.x;
	float edge = UV.y;
	float body = smoothstep(0.0, 0.50, edge) * (1.0 - smoothstep(0.72, 1.0, edge));
	float rim = smoothstep(0.61, 0.88, edge) * (1.0 - smoothstep(0.88, 1.0, edge));
	float fade = smoothstep(0.0, 0.94, tail) * smoothstep(0.9, 2.2, -VERTEX.z);
	ALBEDO = mix(tint.rgb, vec3(1.0), rim * hot * tail);
	ALPHA = (body * 0.24 + rim * 0.38) * fade * tint.a;
}"
static var _shader: Shader

var _dots: Array = []                  # [dentro, fora, idade]
var _mesh := ImmediateMesh.new()
var _new_tip := false
var width := 1.0

func _init(color := Color.WHITE) -> void:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = CODE
	var mat := ShaderMaterial.new()
	mat.shader = _shader
	mat.set_shader_parameter("tint", color)
	material_override = mat
	mesh = _mesh
	top_level = true
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-40, -4, -40), Vector3(80, 40, 80))

func paint(color: Color) -> void:
	(material_override as ShaderMaterial).set_shader_parameter("tint", color)

func clear() -> void:
	_dots.clear()
	_new_tip = false
	if _mesh.get_surface_count() > 0:
		_mesh.clear_surfaces()

func add(inner: Vector3, outer: Vector3) -> void:
	var axis := outer - inner
	if not axis.is_finite() or axis.length_squared() < 0.0001:
		clear()
		return
	if not _dots.is_empty():
		var last: Array = _dots.back()
		# Uma inversão dos bordos retorceria a fita; não ligar as duas poses.
		var travel := maxf(outer.distance_squared_to(last[1]), inner.distance_squared_to(last[0]))
		if last[2] > 0.075 or travel > 6.25 or axis.dot(last[1] - last[0]) <= 0.0:
			clear()
		elif travel < 0.0004:
			return
		elif _dots.size() > 1:
			var went: Vector3 = last[1] - _dots[-2][1]
			var next: Vector3 = outer - last[1]
			if went.normalized().dot(next.normalized()) < -0.5:
				# A mão voltou atrás. O gesto de regresso parte do mesmo ponto.
				_dots = [last]
	_dots.append([inner, outer, 0.0])
	_new_tip = true
	if _dots.size() > 40:
		_dots.pop_front()

func tick(dt: float) -> void:
	if _dots.is_empty():
		return
	for d in _dots:
		d[2] += dt
	# A ponta está na imagem de agora, a qualquer taxa de atualização.
	if _new_tip:
		_dots.back()[2] = 0.0
		_new_tip = false
	# Conserva um ponto transparente atrás da cauda, mesmo a 30 imagens/s.
	while _dots.size() > 1 and _dots[1][2] > LIFE:
		_dots.pop_front()
	if _dots.back()[2] > LIFE:
		_dots.clear()
	if _mesh.get_surface_count() > 0:
		_mesh.clear_surfaces()
	if _dots.size() < 2:
		return
	_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	# Entre cada dois sítios alisa-se a curva: os golpes são mais rápidos do que as imagens.
	var n := _dots.size()
	for k in n - 1:
		var a: Array = _dots[maxi(k - 1, 0)]
		var b: Array = _dots[k]
		var c: Array = _dots[k + 1]
		var d: Array = _dots[mini(k + 2, n - 1)]
		# Nos gestos lentos bastam os próprios pontos. Só os arcos rápidos precisam de subdivisão.
		var span := (b[1] as Vector3).distance_to(c[1])
		var parts := clampi(ceili(span * 6.0), 1, 4)
		_put(b[0], b[1], b[2])
		if parts == 1:
			continue
		# Ao travar, limita as tangentes para a curva não ultrapassar o punho.
		var before := (b[1] as Vector3) + (a[1] - b[1] as Vector3).limit_length(span * 1.5)
		var after := (c[1] as Vector3) + (d[1] - c[1] as Vector3).limit_length(span * 1.5)
		for s in range(1, parts):
			var x := float(s) / parts
			var tip := (b[1] as Vector3).cubic_interpolate(c[1], before, after, x)
			var across: Vector3 = (b[0] - b[1]).lerp(c[0] - c[1], x)
			_put(tip + across, tip, lerpf(b[2], c[2], x))
	var last: Array = _dots[n - 1]
	_put(last[0], last[1], last[2])
	_mesh.surface_end()

func _put(inner: Vector3, outer: Vector3, age: float) -> void:
	var fresh := clampf(1.0 - age / LIFE, 0.0, 1.0)
	_mesh.surface_set_uv(Vector2(fresh, 0.0))
	_mesh.surface_add_vertex(outer.lerp(inner, width * smoothstep(0.0, 0.80, fresh)))
	_mesh.surface_set_uv(Vector2(fresh, 1.0))
	_mesh.surface_add_vertex(outer)
