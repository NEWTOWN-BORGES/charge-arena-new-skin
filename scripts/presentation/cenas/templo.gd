extends "res://scripts/presentation/cenario.gd"
## HÉLIO (e os outros da equipa Raio Solar) no templo: ergue a mão, o disco do sol acende-se e roda; depois faz a jura.

var flames: Array = []
var halo: ShaderMaterial
var lamp: OmniLight3D
var sun := 0.0
var turn := 0.0

func build() -> void:
	for s in [-1.0, 1.0]:
		flames.append(flame(Vector3(0.70 * s, 1.00, -0.80), Vector2(0.38, 0.62), "ff7a1e", "ffe28a", 3.0 + 2.0 * s))
	grains(Vector3(0, 1.0, -0.2), 30, 6.0, Vector3(1.0, 0.9, 1.0), Color(fx_color("ffd98a"), 0.75), 0.013, Vector3(0, 1, 0), 0.12, 0.0, true, 30.0)
	# O clarão à volta do disco: uma mancha de luz que cresce quando ele o chama.
	var quad := QuadMesh.new()
	quad.size = Vector2(3.6, 3.6)
	var m := glow(Color(fx_color("ffcf6a"), 0.0))
	m.albedo_texture = soft_dot()
	var node := thing(quad, m, Vector3(0, 2.34, -4.95))
	node.name = "Halo"
	lamp = spark_light(Vector3(0, 2.5, -1.0), fx_color("ffd27a"), 5.0)

func live(dt: float) -> void:
	if weight <= 0.001:
		sun = move_toward(sun, 0.0, dt * 0.8)
	turn += dt * (0.10 + 0.85 * sun)
	parts.sol_raios.rotation.z = turn
	parts.sol_anel.rotation.z = -turn * 0.6
	((get_node("Halo") as MeshInstance3D).material_override as StandardMaterial3D).albedo_color.a = 0.05 + 0.24 * sun + 0.015 * sin(clock * 2.3)
	mat.set_shader_parameter("pulso", 0.92 + 0.60 * sun + 0.05 * sin(clock * 6.0))
	lamp.light_energy = 2.4 * sun
	for node in flames:
		(node.material_override as ShaderMaterial).set_shader_parameter("forca", 1.0 + 0.7 * sun)

func act(p, dt: float, mover, w: float) -> void:
	var t: float = fmod(act_t, 14.0)
	var call: float = span(t, 1.4, 7.4, 1.0) * w
	sun = move_toward(sun, call, dt * 0.9)
	if call > 0.0:
		# Primeiro abre a mão à frente, depois leva-a ao alto.
		var rise: float = smoothstep(1.8, 3.4, t) * (1.0 - smoothstep(6.6, 7.4, t))
		mover.grab_l = mover.arm_point(0, global_basis * Vector3(0.45, 0.05, 0.9).lerp(Vector3(0.22, 1.0, 0.16), rise), 0.92)
		mover.grab_l_w = call
		p.head = p.head.lerp(Vector3(0.26 * rise, 0.24 * rise, 0.0), call)
		p.chest = p.chest.lerp(Vector3(0.10, 0.12, 0.04), call)
		p.at.y += 0.015 * rise * call
	# A jura: o punho direito ao peito e uma vénia curta.
	var oath: float = span(t, 8.4, 12.6, 0.7) * w
	if oath > 0.0:
		mover.grab_r = mover.arm_point(1, global_basis * Vector3(0.62, -0.48, 0.85), 0.70)
		mover.grab_r_w = oath
		var bow: float = span(t, 9.8, 12.0, 0.7) * w
		p.chest = p.chest.lerp(Vector3(0.05 - 0.26 * bow, 0.05, 0.0), oath)
		p.head = p.head.lerp(Vector3(-0.22 * bow, 0.0, 0.0), oath)
