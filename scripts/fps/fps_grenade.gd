extends Node3D
## Uma granada no ar: bate, rola e, chegada a hora, rebenta ou larga o fumo. O arco que se vê ao segurar sai da mesma conta (path).

const Rules = preload("res://scripts/fps/fps_rules.gd")
const STEP := 1.0 / 60.0
const SIZE := 0.07

var duel
var by
var kind := "frag"
var speed := Vector3.ZERO
var age := 0.0
var _rest := false
var _spin := Vector3(7, 3, 5)

static func launch(p_duel, p_by, p_kind: String, at: Vector3, way: Vector3):
	var out = load("res://scripts/fps/fps_grenade.gd").new()
	out.duel = p_duel
	out.by = p_by
	out.kind = p_kind
	out.speed = way
	p_duel.add_child(out)
	out.global_position = at
	return out

func _ready() -> void:
	var body := MeshInstance3D.new()
	var shape: PrimitiveMesh = CapsuleMesh.new() if kind == "frag" else CylinderMesh.new()
	if shape is CapsuleMesh:
		shape.radius = SIZE
		shape.height = 0.19
	else:
		shape.top_radius = 0.055
		shape.bottom_radius = 0.055
		shape.height = 0.2
	shape.radial_segments = 12
	body.mesh = shape
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("46583c") if kind == "frag" else Color("c9d2d6")
	mat.metallic = 0.3
	mat.roughness = 0.5
	body.material_override = mat
	add_child(body)
	var band := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.052
	ring.outer_radius = 0.078
	ring.rings = 14
	ring.ring_segments = 6
	band.mesh = ring
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color("ff5a3c") if kind == "frag" else Color("6fe0ff")
	band.material_override = glow
	add_child(band)

## Um passo da granada: [sítio, velocidade, bateu com que força].
static func advance(map, at: Vector3, v: Vector3) -> Array:
	v.y -= 15.0 * STEP
	var to := at + v * STEP
	var hit: Dictionary = map.ray(at, to + v.normalized() * SIZE)
	if hit.is_empty():
		return [to, v, 0.0]
	var n: Vector3 = hit.normal
	var bump := -v.dot(n)
	var along := v - n * v.dot(n)
	return [hit.position + n * (SIZE + 0.005), along * (0.72 if n.y > 0.6 else 0.6) + n * bump * 0.34, bump]

## Por onde vai passar: os pontos do arco até ao segundo ressalto.
static func path(map, at: Vector3, v: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array([at])
	var bumps := 0
	for k in 110:
		var next := advance(map, at, v)
		at = next[0]
		v = next[1]
		if k % 3 == 2 or next[2] > 0.0:
			out.append(at)
		if next[2] > 0.0:
			bumps += 1
			if bumps >= 2:
				break
	return out

func _physics_process(dt: float) -> void:
	age += dt
	if not _rest:
		var next := advance(duel.map, global_position, speed)
		global_position = next[0]
		speed = next[1]
		if next[2] > 0.8:
			duel.sound.at("granada_bate", global_position, clampf(next[2] / 9.0, 0.25, 1.0))
		_rest = next[2] > 0.0 and speed.length() < 0.5
		rotation += _spin * dt * clampf(speed.length() / 8.0, 0.0, 1.4)
	if global_position.y < -6.0:
		queue_free()
	elif kind == "frag" and age >= Rules.FUSE:
		duel.explode(global_position, by)
		queue_free()
	elif kind == "smoke" and age >= Rules.SMOKE_AFTER and (_rest or age > 2.6):
		duel.pour_smoke(global_position)
		queue_free()
