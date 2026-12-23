extends Node3D
## GPU particle batches for the arena: glows, sparks, stars, floor rings, smoke and debris.
## A particle is written into a ring buffer once when it is born; its shader animates it
## from the launch packed into the instance (see shaders/fx_particle.gdshader). Every kind is
## one MultiMesh, one draw, however many particles are alive.
const ShotForms = preload("res://scripts/presentation/shot_forms.gd")
const PARTICLE = preload("res://shaders/fx_particle.gdshader")
const SMOKE = preload("res://shaders/fx_smoke.gdshader")
const DEBRIS = preload("res://shaders/fx_debris.gdshader")
const KINDS = {"glow": 0, "spark": 1, "star": 2, "ring": 3, "fire": 4}
const CAPACITY = {"glow": 384, "spark": 420, "star": 64, "ring": 48, "fire": 96, "smoke": 160, "debris": 128}

var now = 0.0
var quality = 2
var batches = {}
var heads = {}
var rng = RandomNumberGenerator.new()

## Castle Siege: sobe as partículas de um efeito desenhado "no chão" para o chão onde ele
## acontece (uma ilha alta, um patamar). No jogo fica a 0.
var lift: float = 0.0

func _ready() -> void:
	rng.seed = 7
	for name in CAPACITY:
		var batch = MultiMeshInstance3D.new()
		batch.name = "Fx_" + name
		var multi = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_colors = true
		multi.use_custom_data = true
		if name == "debris":
			var cube = BoxMesh.new()
			cube.size = Vector3.ONE
			multi.mesh = cube
		else:
			var card = QuadMesh.new()
			card.size = Vector2.ONE
			multi.mesh = card
		multi.instance_count = CAPACITY[name]
		# Instances move far from their launch point: never let the batch be culled.
		multi.custom_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 60, 120))
		for i in range(multi.instance_count):
			multi.set_instance_custom_data(i, Color(-100.0, 1.0, 0.0, 0.0))
		batch.multimesh = multi
		var mat = ShaderMaterial.new()
		mat.shader = SMOKE if name == "smoke" else (DEBRIS if name == "debris" else PARTICLE)
		if KINDS.has(name):
			mat.set_shader_parameter("kind", KINDS[name])
		batch.material_override = mat
		batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(batch)
		batches[name] = batch
		heads[name] = 0

func tick(time: float) -> void:
	now = time
	for batch in batches.values():
		batch.material_override.set_shader_parameter("now", now)

func scale_count(count: int) -> int:
	return maxi(1, int(round(count * [0.45, 0.75, 1.0][clampi(quality, 0, 2)])))

func emit(kind: String, at: Vector3, velocity: Vector3, color: Color, size_from: float, size_to: float, life: float, gravity: float = 0.0, drag: float = 0.0, stretch: float = 0.0, rise: float = 0.0, spin: float = 0.0) -> void:
	at.y += lift
	var multi: MultiMesh = batches[kind].multimesh
	var slot: int = heads[kind]
	heads[kind] = (slot + 1) % multi.instance_count
	multi.set_instance_transform(slot, Transform3D(Basis(velocity, Vector3(size_from, size_to, gravity), Vector3(drag, stretch, rise)), at))
	multi.set_instance_color(slot, color)
	multi.set_instance_custom_data(slot, Color(now, life, rng.randf(), spin))

# --- building blocks ---------------------------------------------------------------------
func glow(at: Vector3, color: Color, size: float, life: float, grow: float = 1.6) -> void:
	emit("glow", at, Vector3.ZERO, color, size * 0.5, size * grow, life)

func star(at: Vector3, color: Color, size: float, life: float) -> void:
	emit("star", at, Vector3.ZERO, color, size * 0.4, size, life, 0.0, 0.0, 0.0, 0.0, rng.randf_range(-2.0, 2.0))

func ring(at: Vector3, color: Color, radius: float, life: float) -> void:
	emit("ring", Vector3(at.x, maxf(at.y, 0.03), at.z), Vector3.ZERO, color, radius * 0.35, radius * 2.0, life)

func sparks(at: Vector3, color: Color, count: int, speed: float, size: float, life: float, direction: Vector3 = Vector3.UP, cone: float = 180.0, gravity: float = -6.0) -> void:
	for i in range(scale_count(count)):
		var dir = cone_direction(direction, cone)
		emit("spark", at, dir * speed * rng.randf_range(0.4, 1.0), color, size, size * 0.2, life * rng.randf_range(0.65, 1.2), gravity, 2.5, 0.09)

func embers(at: Vector3, color: Color, count: int, speed: float, size: float, life: float, direction: Vector3 = Vector3.UP, cone: float = 180.0, gravity: float = -3.0) -> void:
	for i in range(scale_count(count)):
		var dir = cone_direction(direction, cone)
		emit("glow", at + dir * size * 0.5, dir * speed * rng.randf_range(0.3, 1.0), color, size * rng.randf_range(0.6, 1.2), size * 0.1, life * rng.randf_range(0.6, 1.25), gravity, 3.0)

func smoke(at: Vector3, color: Color, count: int, size: float, life: float, spread: float = 0.4, rise: float = 0.45) -> void:
	for i in range(scale_count(count)):
		var dir = cone_direction(Vector3.UP, 80.0)
		emit("smoke", at + Vector3(rng.randf_range(-spread, spread), 0.0, rng.randf_range(-spread, spread)), dir * rng.randf_range(0.4, 1.2), Color(color, 0.55), size * 0.5, size * rng.randf_range(1.4, 2.2), life * rng.randf_range(0.7, 1.2), 0.0, 2.2, 0.0, rise, rng.randf_range(-0.6, 0.6))

func debris(at: Vector3, colors: Array, count: int, speed: float, size: float, life: float, push: Vector3 = Vector3.ZERO) -> void:
	# `push` tips the spray the way the blow was going, so a break shows where it came from.
	var axis = (Vector3.UP + push).normalized()
	for i in range(scale_count(count)):
		var dir = cone_direction(axis, 70.0 if push == Vector3.ZERO else 50.0)
		var tone: Color = colors[i % colors.size()]
		emit("debris", at, dir * speed * rng.randf_range(0.5, 1.0), tone, size * rng.randf_range(0.7, 1.3), 0.0, life * rng.randf_range(0.8, 1.2), -9.0, 0.0, 0.0, 0.0, rng.randf_range(6.0, 14.0))

func cone_direction(direction: Vector3, cone: float) -> Vector3:
	# A random direction within `cone` degrees of `direction`.
	var axis = direction.normalized()
	var spread = deg_to_rad(cone) * sqrt(rng.randf())
	var around = rng.randf() * TAU
	var side = axis.cross(Vector3.RIGHT if absf(axis.y) > 0.9 else Vector3.UP).normalized()
	var up = axis.cross(side)
	return (axis * cos(spread) + (side * cos(around) + up * sin(around)) * sin(spread)).normalized()

func fire(at: Vector3, color: Color, count: int, size: float, life: float, spread: float = 0.3, speed: float = 1.2) -> void:
	# Balls of flame (or plasma, in any other colour) that swell, tear and burn out.
	for i in range(scale_count(count)):
		var way = Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0.1, 1.0), rng.randf_range(-1.0, 1.0))
		emit("fire", at + Vector3(way.x, way.y * 0.4, way.z) * spread, way * speed, color, size * rng.randf_range(0.45, 0.65), size * rng.randf_range(0.9, 1.25), life * rng.randf_range(0.7, 1.15), 0.0, 2.0, 0.0, 0.5, rng.randf_range(-1.2, 1.2))

# --- composed moments ----------------------------------------------------------------------
func muzzle(at: Vector3, direction: Vector3, color: Color, duration: float, spark_count: int, size: float = 0.85) -> void:
	# A blaster going off: a white flare with its rays, a tongue of plasma pushed out of the
	# barrel, one long sliver of light down the line of fire and a few sparks in a narrow cone.
	var forward = direction.normalized()
	star(at + forward * 0.05, color.lightened(0.55), size * 1.9, duration * 1.3)
	glow(at + forward * 0.15, color, size * 1.9, duration * 2.2, 1.3)
	emit("fire", at + forward * 0.12, forward * 2.6, color, size * 0.42, size * 0.75, duration * 2.6, 0.0, 6.0)
	emit("spark", at, forward * 15.0, color.lightened(0.3), size * 0.34, size * 0.08, duration * 2.6, 0.0, 5.0, 0.2)
	for i in range(scale_count(spark_count)):
		var dir = cone_direction(forward, 26.0)
		emit("spark", at, dir * rng.randf_range(5.0, 10.0), color.lightened(0.2), 0.085, 0.02, rng.randf_range(0.09, 0.18), -2.0, 5.0, 0.1)

## O que salta do braço de quem não traz arma de fogo (shot_forms.gd): nada de clarões de cano.
func release(form: int, at: Vector3, direction: Vector3, color: Color, spark_count: int) -> void:
	var forward = direction.normalized()
	match form:
		ShotForms.DRILL:      # limalha e pó da rocha
			glow(at + forward * 0.1, color, 0.75, 0.10, 1.3)
			for i in range(scale_count(spark_count + 3)):
				emit("spark", at, cone_direction((forward + Vector3.UP * 0.3).normalized(), 75.0) * rng.randf_range(3.0, 8.0), Color("ffdca0"), 0.09, 0.02, rng.randf_range(0.10, 0.24), -9.0, 3.0, 0.10)
			smoke(at, Color("b8b0a4"), 2, 0.30, 0.34, 0.18, 0.3)
		ShotForms.NEEDLE:      # um sopro e umas gotas da dose
			glow(at + forward * 0.1, Color(1.0, 0.97, 0.97), 0.55, 0.09, 1.7)
			for i in range(scale_count(spark_count + 1)):
				emit("glow", at, cone_direction(forward, 30.0) * rng.randf_range(2.5, 6.0), color, 0.11, 0.04, rng.randf_range(0.14, 0.26), -6.0, 2.0)
		ShotForms.HOOK:        # fumo do lançador e a corrente a correr
			smoke(at + forward * 0.1, Color("d9d3c8"), 3, 0.30, 0.36, 0.14, 0.35)
			for i in range(scale_count(spark_count)):
				emit("spark", at, cone_direction(forward, 40.0) * rng.randf_range(3.0, 7.0), Color("ffe2b0"), 0.08, 0.02, rng.randf_range(0.10, 0.20), -6.0, 3.0, 0.10)
		ShotForms.LEAF:        # pólen e pétalas
			for i in range(scale_count(spark_count + 2)):
				emit("glow", at, cone_direction((forward + Vector3.UP * 0.5).normalized(), 65.0) * rng.randf_range(1.2, 3.4), color.lerp(Color("fff7c0"), rng.randf()), 0.13, 0.05, rng.randf_range(0.22, 0.42), -2.0, 3.0)
		_:                     # a corda da besta
			star(at, color.lightened(0.4), 0.70, 0.10)
			glow(at, color, 0.75, 0.12, 1.4)

func impact(at: Vector3, heading: Vector3, color: Color, material: String, amount: int, size: float = 0.7) -> void:
	# Where a bolt lands, in the language of what it hit. `heading` is the shot's direction
	# at the moment of contact; sparks leave against it (back towards the shooter) or along
	# it after a bounce, never in a plain round puff.
	var back = (-heading).normalized() if heading != Vector3.ZERO else Vector3.UP
	match material:
		"brick":
			# The bolt bursts on the face of the brick: a flare, a splash of plasma and sparks thrown back.
			star(at, color.lightened(0.35), size * 1.7, 0.13)
			emit("fire", at, back * 0.8 + Vector3(0, 0.6, 0), color, size * 0.40, size * 0.85, 0.24, 0.0, 3.0)
			for i in range(scale_count(4)):
				emit("spark", at, cone_direction((back + Vector3.UP * 0.5).normalized(), 55.0) * rng.randf_range(3.5, 7.5), color.lightened(0.25), 0.09, 0.02, rng.randf_range(0.14, 0.28), -8.0, 3.0, 0.1)
		"metal":
			# TANG: bright sparks raking off in the direction the shot bounced away.
			star(at, Color(1.0, 0.95, 0.8), size * 1.7, 0.13)
			glow(at, Color("ffb347"), size * 1.3, 0.16)
			var along = heading.normalized() if heading != Vector3.ZERO else Vector3.UP
			for i in range(scale_count(amount + 6)):
				var dir = cone_direction((along + Vector3.UP * 0.35).normalized(), 34.0)
				emit("spark", at, dir * rng.randf_range(6.0, 12.0), Color(1.0, 0.76, 0.34), 0.10, 0.02, rng.randf_range(0.16, 0.34), -10.0, 3.0, 0.14)
		"shield":
			# BWOM: a ripple standing up off the surface and a soft glow, no chips.
			ring(Vector3(at.x, maxf(at.y - 0.4, 0.04), at.z), color, 0.75, 0.34)
			glow(at, color, 1.2, 0.24, 1.8)
			star(at, color.lightened(0.3), size * 1.5, 0.16)
		"wall":
			# The bolt folds on the wall: a flare and a rake of sparks along its new line.
			var along = heading.normalized() if heading != Vector3.ZERO else Vector3.UP
			star(at, color.lightened(0.35), size * 1.5, 0.12)
			glow(at, color, size * 1.2, 0.16)
			for i in range(scale_count(maxi(4, amount))):
				var dir = cone_direction((along + Vector3.UP * 0.2).normalized(), 34.0)
				emit("spark", at, dir * rng.randf_range(4.0, 9.0), color.lightened(0.25), 0.085, 0.02, rng.randf_range(0.10, 0.22), -5.0, 3.5, 0.12)
		_:
			hit(at, color, 0.8)

func break_apart(at: Vector3, heading: Vector3, colors: Array, amount: int) -> void:
	# CRACK: a white flare, a burst of the wall's own light, a ring on the floor and, on the
	# phones that can, a handful of pieces thrown the way the bolt was going.
	var tint: Color = colors[1] if colors.size() > 1 else Color.WHITE
	star(at, Color(1.0, 0.96, 0.88), 1.7, 0.16)
	emit("fire", at, Vector3(0, 1.2, 0), tint, 0.5, 1.15, 0.34, 0.0, 2.0)
	ring(Vector3(at.x, 0.05, at.z), tint.lightened(0.1), 0.62, 0.34)
	if quality > 1:
		sparks(at, tint.lightened(0.2), 6, 6.0, 0.09, 0.32, Vector3.UP, 85.0, -9.0)
		debris(at, colors, 4, 4.6, 0.12, 0.7, heading.normalized() * 0.6 if heading != Vector3.ZERO else Vector3.ZERO)

func pulse(at: Vector3, color: Color, radius: float, life: float) -> void:
	# A wave of energy on the floor, for the defence falling and the goal.
	ring(Vector3(at.x, 0.06, at.z), color, radius, life)
	glow(Vector3(at.x, 0.5, at.z), color, radius * 1.1, life * 0.6, 1.8)

func hit(at: Vector3, color: Color, strength: float = 1.0) -> void:
	# A shot landing: a hot star, a flash and a spray of sparks.
	star(at, color.lightened(0.3), 1.1 * strength, 0.18)
	glow(at, color, 1.1 * strength, 0.22)
	sparks(at, color.lightened(0.2), int(8 * strength), 6.0 * strength, 0.11, 0.3)

func blast(at: Vector3, color: Color, radius: float) -> void:
	# An explosion: a white flare for an instant, a fireball that tears and burns out in soot,
	# a hard shock ring along the floor, sparks and embers, and smoke once the fire is gone.
	star(at, color.lightened(0.5), radius * 2.6, 0.24)
	glow(at, color, radius * 2.8, 0.40, 1.2)
	fire(at, color, 9, radius * 1.05, 0.62, radius * 0.42, radius * 1.5)
	fire(at + Vector3(0, 0.2, 0), color.lightened(0.15), 4, radius * 0.8, 0.40, radius * 0.18, radius * 0.6)
	ring(Vector3(at.x, 0.05, at.z), color, radius * 1.25, 0.5)
	sparks(at, color.lightened(0.25), 26, 11.0, 0.13, 0.55, Vector3.UP, 95.0)
	embers(at, color, 12, 4.5, 0.16, 0.8, Vector3.UP, 90.0, -3.0)
	smoke(Vector3(at.x, 0.5, at.z), Color("3a3440").lerp(color, 0.15), 4, radius * 0.6, 1.2, radius * 0.4, 0.8)
