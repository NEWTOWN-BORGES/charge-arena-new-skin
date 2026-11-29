extends Node3D
## Efeitos especiais do Castle Siege. Os emissores são criados uma vez e reutilizados (nada
## nasce a meio do jogo): pó dos passos a correr, nuvem e onda ao aterrar, sopro do salto,
## rasto do deslizar, faíscas a cada golpe num tijolo e estilhaços com as cores da equipa
## quando ele se parte, faíscas e fumo quando um robô leva dano, a explosão em peças quando
## é destruído e o feixe de luz quando renasce na base.
##
## Com as partículas do Kenney (CC0, art/castle_siege/kenney): o fumo e as ondas, o clarão de
## cada tiro no cano, o sopro de pó e a marca queimada onde o tiro bate no mapa (vai-se
## apagando) e, quando um robô é destruído, a explosão (a sequência do Kenney) e uma coluna de
## fumo negro a subir. Nos telemóveis fracos, menos marcas e menos fumo.

const POOL := 6
const KENNEY := "res://art/castle_siege/kenney/"
const SCORCH_LIFE := 7.0      # quanto dura uma marca queimada (apaga-se nos últimos 3 s)
const BOOM_FRAME := 0.065     # cada imagem da explosão

var weak := false
var _muzzles: Array = []      # [quadrado, vida]
var _scorches: Array = []     # [quadrado, idade]
var _booms: Array = []        # [quadrado, idade]
var _plumes: Array = []
var _impact_puffs: Array = []
var _muzzle_tex: Array = []
var _scorch_tex: Array = []
var _boom_tex: Array = []

var _dust: Array = []
var _puffs: Array = []
var _sparks: Array = []
var _debris: Array = []
var _rings: Array = []
var _next: Dictionary = {}
var _trail: CPUParticles3D
var _trail_target: Node3D
var _soft_tex: Texture2D
var _ring_tex: Texture2D
var _beam: MeshInstance3D

func _ready() -> void:
	# O fumo e as ondas do Kenney (ou, sem eles, texturas feitas aqui).
	_soft_tex = _kenney("smoke_04.png") if _kenney("smoke_04.png") != null else _radial(64, false)
	_ring_tex = _kenney("circle_03.png") if _kenney("circle_03.png") != null else _radial(128, true)
	for k in range(1, 6):
		_add_tex(_muzzle_tex, "muzzle_%02d.png" % k)
	for k in range(1, 4):
		_add_tex(_scorch_tex, "scorch_%02d.png" % k)
	for k in 9:
		_add_tex(_boom_tex, "explosion_%02d.png" % k)
	if not _muzzle_tex.is_empty():
		for i in 4:
			_muzzles.append([_make_sprite(true, true), 0.0])
	if not _scorch_tex.is_empty():
		for i in (10 if weak else 22):
			_scorches.append([_make_sprite(false, false), SCORCH_LIFE])
	if _boom_tex.size() == 9:
		for i in 3:
			_booms.append([_make_sprite(true, false), 99.0])
	var black: Texture2D = _kenney("black_smoke_00.png")
	var white: Texture2D = _kenney("white_puff_00.png")
	for i in 3:
		if black != null:
			_plumes.append(_make_plume(_kenney("black_smoke_%02d.png" % [0, 6, 12][i])))
	for i in 4:
		if white != null:
			_impact_puffs.append(_make_impact_puff(_kenney("white_puff_%02d.png" % [0, 6, 12, 18][i])))
	for i in POOL:
		_dust.append(_make_dust(5, 0.45))
		_puffs.append(_make_dust(16, 0.8))
		_sparks.append(_make_sparks())
		_debris.append(_make_debris())
	for i in 3:
		_rings.append(_make_ring())
	_trail = _make_dust(24, 0.5)
	_trail.one_shot = false
	_trail.explosiveness = 0.0
	_trail.emitting = false

## Pó de um passo a correr.
func step_dust(pos: Vector3, strength: float) -> void:
	if strength < 0.55:
		return
	var p: CPUParticles3D = _take(_dust, "dust")
	p.scale_amount_min = 0.5 * strength
	p.scale_amount_max = 0.9 * strength
	_fire(p, pos + Vector3(0, 0.05, 0))

## Aterrar: nuvem de pó e, numa queda forte, uma onda no chão.
func land(pos: Vector3, impact: float) -> void:
	if impact <= 0.05:
		return
	var p: CPUParticles3D = _take(_puffs, "puff")
	p.initial_velocity_min = 1.2 + 2.0 * impact
	p.initial_velocity_max = 2.0 + 3.5 * impact
	p.scale_amount_min = 0.6 + 0.4 * impact
	p.scale_amount_max = 1.0 + 0.8 * impact
	_fire(p, pos + Vector3(0, 0.08, 0))
	if impact > 0.45:
		_ring(pos, 1.2 + 2.2 * impact)

## Sopro de pó ao saltar.
func jump_puff(pos: Vector3) -> void:
	var p: CPUParticles3D = _take(_dust, "dust")
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	_fire(p, pos + Vector3(0, 0.05, 0))

## Arranque do deslizar: pó e, enquanto dura, um rasto atrás dos pés.
func slide_burst(pos: Vector3, follow: Node3D = null) -> void:
	land(pos, 0.35)
	_trail_target = follow

## Golpe num tijolo: faíscas.
func brick_hit(pos: Vector3, color: Color) -> void:
	var p: CPUParticles3D = _take(_sparks, "spark")
	p.color = color.lerp(Color("fff3c4"), 0.6)
	_fire(p, pos)

## Tijolo partido: estilhaços na cor da equipa e da almofada, e uma nuvem de pó.
func brick_break(pos: Vector3, color: Color) -> void:
	var p: CPUParticles3D = _take(_debris, "debris")
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color("fff4e2"))
	p.color_initial_ramp = ramp
	_fire(p, pos)
	var puff: CPUParticles3D = _take(_puffs, "puff")
	puff.initial_velocity_min = 1.0
	puff.initial_velocity_max = 2.6
	puff.scale_amount_min = 0.7
	puff.scale_amount_max = 1.3
	_fire(puff, pos)

## Golpe num robô: faíscas e um sopro de fumo escuro.
func hit_sparks(pos: Vector3, color: Color) -> void:
	var p: CPUParticles3D = _take(_sparks, "spark")
	p.color = color.lerp(Color("ffb347"), 0.7)
	_fire(p, pos)
	var puff: CPUParticles3D = _take(_dust, "dust")
	puff.scale_amount_min = 0.4
	puff.scale_amount_max = 0.7
	_fire(puff, pos)

## Robô destruído: chuva de faíscas, estilhaços nas cores da equipa, fumo e uma onda no chão.
func robot_burst(pos: Vector3, color: Color) -> void:
	for k in 2:
		var s: CPUParticles3D = _take(_sparks, "spark")
		s.color = Color("fff1c7") if k == 0 else color.lerp(Color.WHITE, 0.4)
		_fire(s, pos + Vector3(0, 0.9 + 0.3 * k, 0))
	brick_break(pos + Vector3(0, 0.8, 0), color)
	var smoke: CPUParticles3D = _take(_puffs, "puff")
	smoke.initial_velocity_min = 1.5
	smoke.initial_velocity_max = 3.5
	smoke.scale_amount_min = 1.0
	smoke.scale_amount_max = 1.8
	_fire(smoke, pos + Vector3(0, 0.6, 0))
	_ring(pos, 4.0)

## Renascer: um feixe de luz na cor da equipa desce sobre o ponto de nascimento, com uma onda.
func respawn_beam(pos: Vector3, color: Color) -> void:
	if _beam == null:
		_beam = _make_beam()
	var mat: ShaderMaterial = _beam.material_override
	mat.set_shader_parameter("tint", color.lerp(Color.WHITE, 0.25))
	_beam.global_position = pos + Vector3(0, 3.5, 0)
	_beam.scale = Vector3(0.05, 1.0, 0.05)
	_beam.visible = true
	mat.set_shader_parameter("strength", 1.4)
	var tw := create_tween()
	tw.tween_property(_beam, "scale", Vector3(1.0, 1.0, 1.0), 0.18).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.45)
	tw.tween_property(_beam, "scale", Vector3(0.02, 1.0, 0.02), 0.45).set_ease(Tween.EASE_IN)
	tw.parallel().tween_method(func(v: float) -> void: mat.set_shader_parameter("strength", v), 1.4, 0.0, 0.45)
	tw.tween_callback(_beam.hide)
	_ring(pos, 2.6)
	var sparkle: CPUParticles3D = _take(_sparks, "spark")
	sparkle.color = color.lerp(Color.WHITE, 0.5)
	_fire(sparkle, pos + Vector3(0, 0.3, 0))

const BEAM_SHADER := """
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;
uniform vec4 tint : source_color = vec4(0.0, 0.8, 1.0, 1.0);
uniform float strength = 1.0;
varying float height;
void vertex() { height = VERTEX.y; }
void fragment() {
	float fade = clamp(1.0 - (height + 3.5) / 7.0, 0.0, 1.0);
	float stripes = 0.6 + 0.4 * sin(height * 7.0 - TIME * 14.0);
	ALBEDO = tint.rgb * fade * fade * stripes * strength;
}
"""

func _make_beam() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = "Feixe"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.55
	cyl.bottom_radius = 0.75
	cyl.height = 7.0
	cyl.radial_segments = 20
	cyl.cap_top = false
	cyl.cap_bottom = false
	mi.mesh = cyl
	var shader := Shader.new()
	shader.code = BEAM_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi

## O clarão do tiro no cano: uma das estrelas de fogo do Kenney, da cor do tiro, a rodar.
func muzzle(at: Vector3, color: Color) -> void:
	if _muzzles.is_empty():
		return
	var e: Array = _muzzles[int(_next.get("muzzle", 0))]
	_next["muzzle"] = (int(_next.get("muzzle", 0)) + 1) % _muzzles.size()
	var mi: MeshInstance3D = e[0]
	var mat: StandardMaterial3D = mi.material_override
	mat.albedo_texture = _muzzle_tex[randi() % _muzzle_tex.size()]
	mat.albedo_color = color.lerp(Color(1.0, 0.95, 0.8), 0.55)
	mi.global_position = at
	mi.scale = Vector3.ONE * randf_range(0.42, 0.6)
	mi.visible = true
	e[1] = 0.055

## Um tiro que bate no mapa: um sopro de pó para fora e a marca queimada (apaga-se aos poucos).
func impact(at: Vector3, normal: Vector3) -> void:
	var n: Vector3 = normal.normalized() if normal.length() > 0.1 else Vector3.UP
	if not _impact_puffs.is_empty():
		var puff: CPUParticles3D = _take(_impact_puffs, "impact_puff")
		puff.direction = n
		_fire(puff, at + n * 0.06)
	if _scorches.is_empty():
		return
	var e: Array = _scorches[int(_next.get("scorch", 0))]
	_next["scorch"] = (int(_next.get("scorch", 0)) + 1) % _scorches.size()
	var mi: MeshInstance3D = e[0]
	var mat: StandardMaterial3D = mi.material_override
	mat.albedo_texture = _scorch_tex[randi() % _scorch_tex.size()]
	mi.global_position = at + n * 0.02
	mi.look_at(at - n, Vector3.FORWARD if absf(n.y) > 0.98 else Vector3.UP)
	mi.rotate_object_local(Vector3(0, 0, 1), randf() * TAU)
	mi.scale = Vector3.ONE * randf_range(0.42, 0.62)
	mi.visible = true
	e[1] = 0.0

## Um robô destruído: a explosão do Kenney (imagem a imagem) e uma coluna de fumo negro a subir.
func explosion(at: Vector3) -> void:
	if not _booms.is_empty():
		var e: Array = _booms[int(_next.get("boom", 0))]
		_next["boom"] = (int(_next.get("boom", 0)) + 1) % _booms.size()
		var mi: MeshInstance3D = e[0]
		mi.global_position = at
		mi.scale = Vector3.ONE * 2.4
		mi.visible = true
		(mi.material_override as StandardMaterial3D).albedo_texture = _boom_tex[0]
		e[1] = 0.0
	if not _plumes.is_empty():
		_fire(_take(_plumes, "plume"), at + Vector3(0, 0.3, 0))

func _process(dt: float) -> void:
	for e in _muzzles:
		if e[0].visible:
			# No máximo 0,03 s por imagem: mesmo num telemóvel lento o clarão chega a ver-se.
			e[1] = float(e[1]) - minf(dt, 0.03)
			if float(e[1]) <= 0.0:
				e[0].visible = false
	for e in _scorches:
		if e[0].visible:
			e[1] = float(e[1]) + dt
			var a: float = 0.82 * clampf((SCORCH_LIFE - float(e[1])) / 3.0, 0.0, 1.0)
			(e[0].material_override as StandardMaterial3D).albedo_color = Color(0.05, 0.04, 0.04, a)
			if float(e[1]) >= SCORCH_LIFE:
				e[0].visible = false
	for e in _booms:
		if e[0].visible:
			e[1] = float(e[1]) + dt
			var frame: int = int(float(e[1]) / BOOM_FRAME)
			if frame >= _boom_tex.size():
				e[0].visible = false
			else:
				(e[0].material_override as StandardMaterial3D).albedo_texture = _boom_tex[frame]
				e[0].scale = Vector3.ONE * lerpf(2.4, 3.4, float(frame) / _boom_tex.size())
	var on: bool = _trail_target != null and is_instance_valid(_trail_target) and bool(_trail_target.get("sliding"))
	if on:
		_trail.global_position = _trail_target.global_position + Vector3(0, 0.08, 0)
	if _trail.emitting != on:
		_trail.emitting = on

# ---------------------------------------------------------------- emissores

func _take(pool: Array, key: String) -> CPUParticles3D:
	var i: int = int(_next.get(key, 0))
	_next[key] = (i + 1) % pool.size()
	return pool[i]

func _fire(p: CPUParticles3D, pos: Vector3) -> void:
	p.global_position = pos
	p.restart()

func _make_dust(amount: int, life: float) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = amount
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.92
	p.emitting = false
	p.local_coords = false
	var quad := QuadMesh.new()
	quad.size = Vector2(0.5, 0.5)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.billboard_keep_scale = true
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _soft_tex
	mat.disable_receive_shadows = true
	quad.material = mat
	p.mesh = quad
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.25
	p.direction = Vector3(0, 1, 0)
	p.spread = 80.0
	p.flatness = 0.6
	p.gravity = Vector3(0, 0.6, 0)
	p.initial_velocity_min = 0.6
	p.initial_velocity_max = 1.6
	p.damping_min = 2.0
	p.damping_max = 3.5
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.45))
	grow.add_point(Vector2(1.0, 1.0))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.86, 0.86, 0.9, 0.55))
	fade.set_color(1, Color(0.86, 0.86, 0.9, 0.0))
	p.color_ramp = fade
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p

func _make_sparks() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 12
	p.lifetime = 0.35
	p.one_shot = true
	p.explosiveness = 1.0
	p.emitting = false
	p.local_coords = false
	var streak := BoxMesh.new()
	streak.size = Vector3(0.025, 0.22, 0.025)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	streak.material = mat
	p.mesh = streak
	p.particle_flag_align_y = true
	p.direction = Vector3(0, 1, 0)
	p.spread = 180.0
	p.gravity = Vector3(0, -9.0, 0)
	p.initial_velocity_min = 5.0
	p.initial_velocity_max = 10.0
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = shrink
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(p)
	return p

func _make_debris() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 16
	p.lifetime = 1.3
	p.one_shot = true
	p.explosiveness = 0.95
	p.emitting = false
	p.local_coords = false
	var chunk := BoxMesh.new()
	chunk.size = Vector3(0.2, 0.16, 0.18)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 0.6
	chunk.material = mat
	p.mesh = chunk
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(0.3, 0.3, 0.3)
	p.direction = Vector3(0, 1, 0)
	p.spread = 75.0
	p.gravity = Vector3(0, -16.0, 0)
	p.initial_velocity_min = 3.0
	p.initial_velocity_max = 7.0
	p.angular_velocity_min = -540.0
	p.angular_velocity_max = 540.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.25
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(0.75, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	p.scale_amount_curve = shrink
	add_child(p)
	return p

func _make_ring() -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.orientation = PlaneMesh.FACE_Y
	mi.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_texture = _ring_tex
	mat.albedo_color = Color(1, 1, 1, 0)
	mat.disable_receive_shadows = true
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi

## Onda de choque no chão, a crescer e a desvanecer.
func _ring(pos: Vector3, size: float) -> void:
	var mi: MeshInstance3D = _rings[int(_next.get("ring", 0))]
	_next["ring"] = (int(_next.get("ring", 0)) + 1) % _rings.size()
	var mat: StandardMaterial3D = mi.material_override
	mi.global_position = pos + Vector3(0, 0.04, 0)
	mi.scale = Vector3.ONE * 0.4
	mi.visible = true
	mat.albedo_color = Color(1, 1, 1, 0.7)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(mi, "scale", Vector3.ONE * size, 0.35).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mat, "albedo_color:a", 0.0, 0.35)
	tw.chain().tween_callback(mi.hide)

static func _kenney(name: String) -> Texture2D:
	return load(KENNEY + name) as Texture2D if ResourceLoader.exists(KENNEY + name) else null

func _add_tex(list: Array, name: String) -> void:
	var t: Texture2D = _kenney(name)
	if t != null:
		list.append(t)

## Um quadrado com uma imagem: virado para a câmara (billboard) e a somar luz (add), ou deitado
## numa superfície (as marcas queimadas).
func _make_sprite(billboard: bool, additive: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	mi.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if additive:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	if billboard:
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.disable_receive_shadows = true
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi

## A coluna de fumo negro de um robô destruído (sobe devagar e cresce).
func _make_plume(tex: Texture2D) -> CPUParticles3D:
	var p := _make_dust(6 if weak else 10, 2.6)
	p.explosiveness = 0.55
	(p.mesh as QuadMesh).size = Vector2(1.3, 1.3)
	((p.mesh as QuadMesh).material as StandardMaterial3D).albedo_texture = tex
	p.gravity = Vector3(0, 1.1, 0)
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.4
	p.spread = 25.0
	var grow := Curve.new()
	grow.add_point(Vector2(0.0, 0.5))
	grow.add_point(Vector2(1.0, 2.2))
	p.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.16, 0.15, 0.17, 0.75))
	fade.set_color(1, Color(0.3, 0.29, 0.32, 0.0))
	p.color_ramp = fade
	return p

## O sopro de pó de um tiro no mapa (sai na direção da superfície).
func _make_impact_puff(tex: Texture2D) -> CPUParticles3D:
	var p := _make_dust(5, 0.6)
	(p.mesh as QuadMesh).size = Vector2(0.38, 0.38)
	((p.mesh as QuadMesh).material as StandardMaterial3D).albedo_texture = tex
	p.gravity = Vector3(0, -0.6, 0)
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 2.0
	p.spread = 35.0
	p.emission_sphere_radius = 0.05
	return p

## Textura suave gerada (sem ficheiros): disco esbatido, ou anel.
static func _radial(size: int, ring: bool) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c: float = (size - 1) * 0.5
	for x in size:
		for y in size:
			var d: float = Vector2(x - c, y - c).length() / c
			var a: float = 0.0
			if ring:
				a = clampf(1.0 - absf(d - 0.78) / 0.14, 0.0, 1.0)
			else:
				a = clampf(1.0 - d, 0.0, 1.0)
				a = a * a
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)
