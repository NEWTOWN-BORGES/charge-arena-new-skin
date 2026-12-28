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
	float body = smoothstep(0.0, 0.35, edge) * tail;
	float rim = smoothstep(0.80, 1.0, edge) * tail * tail;
	ALBEDO = mix(tint.rgb, vec3(1.0), clamp(rim * hot + body * body * 0.25, 0.0, 1.0));
	ALPHA = (body * 0.33 + rim * 0.52) * COLOR.a;
}"
static var _shader: Shader

var _dots: Array = []                  # [dentro, fora, idade]
var _mesh := ImmediateMesh.new()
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

func add(inner: Vector3, outer: Vector3) -> void:
	if not _dots.is_empty():
		var last: Array = _dots.back()
		# Não ligar dois golpes distintos nem riscar a arena durante um teletransporte.
		if last[2] > 0.09 or outer.distance_squared_to(last[1]) > 6.25:
			_dots.clear()
		elif outer.distance_squared_to(last[1]) < 0.0004 and inner.distance_squared_to(last[0]) < 0.0004:
			return
	_dots.append([inner, outer, 0.0])
	if _dots.size() > 40:
		_dots.pop_front()

func tick(dt: float) -> void:
	if _dots.is_empty():
		return
	for d in _dots:
		d[2] += dt
	while not _dots.is_empty() and _dots[0][2] > LIFE:
		_dots.pop_front()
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
		var parts := clampi(ceili((b[1] as Vector3).distance_to(c[1]) * 6.0), 1, 4)
		_put(b[0], b[1], b[2])
		for s in range(1, parts):
			var x := float(s) / parts
			_put((b[0] as Vector3).cubic_interpolate(c[0], a[0], d[0], x), (b[1] as Vector3).cubic_interpolate(c[1], a[1], d[1], x), lerpf(b[2], c[2], x))
	var last: Array = _dots[n - 1]
	_put(last[0], last[1], last[2])
	_mesh.surface_end()

func _put(inner: Vector3, outer: Vector3, age: float) -> void:
	var fresh := clampf(1.0 - age / LIFE, 0.0, 1.0)
	_mesh.surface_set_color(Color(1, 1, 1, minf(fresh * 1.6, 1.0)))
	_mesh.surface_set_uv(Vector2(fresh, 0.0))
	_mesh.surface_add_vertex(outer.lerp(inner, width))
	_mesh.surface_set_color(Color(1, 1, 1, minf(fresh * 1.6, 1.0)))
	_mesh.surface_set_uv(Vector2(fresh, 1.0))
	_mesh.surface_add_vertex(outer)
