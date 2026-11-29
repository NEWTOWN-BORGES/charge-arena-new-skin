extends RefCounted
## Mapa ESPAÇO do Castle Siege: o gémeo da Estação Orbital do jogo, em órbita, feito no Blender
## em escala real (tools/blender/siege_space.py → art/worlds/siege_espaco.glb) sobre o traçado
## das ILHAS (as mesmas plataformas, pontes, rampas e guardas: ninguém cai sem ser empurrado).
## Cada plataforma é um convés de estação assente num asteroide; as pontes são passadiços com o
## corrimão ciano; os mastros têm painéis solares e farol; bocados da blindagem do ringue servem
## de cobertura. Nas plataformas ficam peças da Estação Orbital (siege_space_props.gd:
## candeeiros, contentores, barris) e, à volta, o resto da estação: as duas espinhas de treliça
## com os painéis solares e os módulos, a nave no cais atrás da base azul, o radar grande atrás da
## vermelha e outro ao pé do poleiro, satélites a rodar devagar, asteroides e, no céu violeta com
## estrelas, o planeta laranja com anel (shaders/siege_space_sky.gdshader).

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const SiegeTextures = preload("res://scripts/castle_siege/siege_textures.gd")
const SiegeIslands = preload("res://scripts/castle_siege/siege_islands.gd")
const ArenaSky = preload("res://scripts/presentation/arena_sky.gd")
const ArenaLife = preload("res://scripts/presentation/arena_life.gd")
const Props = preload("res://scripts/castle_siege/siege_space_props.gd")
const SCENE := "res://art/worlds/siege_espaco.glb"
const SKY_SHADER := "res://shaders/siege_space_sky.gdshader"

const NAME := "ESPAÇO"
const HALF := Vector2(82.0, 40.0)
const CASTLE_X := 62.0
const LANES_Z := [-22.0, 0.0, 22.0]
const NAV_Y := Vector2(-4.0, 16.0)
const SKY := true
const AMBIENCE := "res://audio/sfx/siege/amb_espaco.wav"
## O sol do espaço: branco, baixo e de lado (as sombras compridas mostram o relevo).
const KEY := {"color": Color("fff2e6"), "energy": 1.2, "angle": Vector3(-36, -128, 0)}
## O gémeo: o Eclipse Orbital do jogo (o planeta tapa o sol, a estação fica às escuras e rosa).
const TWIN := {"name": "ESPAÇO", "sub": "eclipse · meia-noite",
	"sky_top": Color("000000"), "sky_horizon": Color("12061e"), "ground_bottom": Color("3a0a3a"),
	"fog": Color("1a0b2e"), "fog_density": 0.006, "key": Color("ffd0a0"), "key_energy": 0.55, "key_angle": Vector3(-24, -40, 0),
	"ambient": Color("5a4a8a"), "ambient_energy": 0.8, "saturation": 1.1, "contrast": 1.08,
	"stars": 1.3, "nebula": Color("ff2a6a"), "planet_light": 0.25, "sun_amount": 0.0, "ring_color": Color("ff7aa8")}

const WHITE := Color("f4f5fa")
const ORANGE := Color("ff8a3d")
const CYAN := Color("7fe6ff")
const CELLS := Color("3558e0")
const HULL := Color("3a3f72")

## As rotas são as das ILHAS (o traçado é o mesmo).
static func routes() -> Array:
	return SiegeIslands.routes()

static func build(v) -> void:
	var scene: Node3D = (load(SCENE) as PackedScene).instantiate()
	scene.name = "Espaco"
	v.world.add_child(scene)
	for body in scene.find_children("*", "StaticBody3D", true, false):
		var guard: bool = String(body.name).begins_with("guarda")
		body.collision_layer = Config.GUARD_BIT if guard else (1 | 4)
		body.collision_mask = 0
		if not guard:
			body.set_meta("is_map", true)
		for cs in body.find_children("*", "CollisionShape3D", true, false):
			var shape := (cs as CollisionShape3D).shape as ConcavePolygonShape3D
			if shape != null:
				shape.backface_collision = true
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		# O que é raso ou só brilha não faz sombra (menos trabalho para o telemóvel).
		for flat in ["stripe", "deck", "deck2", "glow", "beacon", "grate", "grate2", "cells", "cushion"]:
			if String(m.name).ends_with("_" + flat):
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	SiegeTextures.dress(scene, bool(v.get("weak_device")))
	_station(v)

## As peças da Estação Orbital do jogo, com as cores da arena original (arena_space.gd).
static func _station(v) -> void:
	var dark: Color = ArenaSky.GRAPHITE
	var steel: Color = ArenaSky.STEEL
	var paints := {
		"lamp": {"dark": dark, "metal": steel, "shell": WHITE, "glow": Color("e8fbff")},
		"radar": {"dark": dark, "metal": steel, "shell": WHITE, "glow": CYAN, "hazard": ArenaSky.HAZARD},
		"crates": {"shell": ORANGE, "trim": WHITE, "dark": dark},
		"barrels": {"shell": CYAN, "trim": ORANGE, "dark": dark, "metal": steel},
		"container": {"shell": ORANGE, "dark": dark, "hazard": ArenaSky.HAZARD},
	}
	# Nas plataformas (já fora dos caminhos): tapam e travam.
	for e in Props.PROPS:
		var scale: float = float(e[5])
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(e[4]))).scaled(Vector3.ONE * scale), Vector3(e[1], float(e[2]) - 0.03, e[3]))
		var node: Node3D = ArenaSky.place(v, String(e[0]), xf, paints.get(String(e[6]), {}))
		_solid(v, node, xf, scale, 0.45 if String(e[0]) == "env_lamp" else 0.9)
	var drift := Drift.new()
	drift.name = "Deriva"
	v.add_child(drift)
	var truss := {"dark": dark, "metal": steel}
	var wing := {"dark": dark, "label": CELLS, "metal": Color("cdd6e0")}
	var module := {"shell": WHITE, "trim": ORANGE, "glow": CYAN, "metal": steel, "dark": dark}
	# As duas espinhas da estação ao longo do mapa, por fora dos caminhos de cima e de baixo e
	# um pouco abaixo dos conveses: treliças (em lote), painéis solares e um módulo em cada ponta.
	var k_spine := 2.6
	var trusses: Array = []
	var wings: Array = []
	var half := 72.0
	var pieces := int(ceil(half * 2.0 / (4.05 * k_spine)))
	for side in [-1.0, 1.0]:
		var z: float = side * 50.0
		for k in pieces:
			trusses.append(ArenaSky.along(Vector3(-half + (k + 0.5) * half * 2.0 / pieces, -5.0, z), Vector3.RIGHT, k_spine))
		for x in [-58.0, -34.0, -11.0, 11.0, 34.0, 58.0]:
			wings.append(ArenaSky.along(Vector3(x, -5.0, z + side * 1.0), Vector3.FORWARD, k_spine))
		for end in [-1.0, 1.0]:
			ArenaSky.place(v, "env_module", ArenaSky.along(Vector3(end * (half + 4.6), -5.8, z), Vector3.RIGHT, k_spine), module)
	ArenaLife.scatter(v, "env_truss", trusses, truss)
	ArenaLife.scatter(v, "env_solar_wing", wings, wing)
	# O cais atrás da base azul (a nave pousada) e o radar grande atrás da vermelha, cada um na
	# sua plataforma redonda presa por treliças; um radar mais pequeno flutua ao pé do poleiro.
	for side in [-1.0, 1.0]:
		var at := Vector3(side * 94.0, -1.6, 0.0)
		_disc(v, at, 6.5, 0.7, HULL)
		_disc(v, at + Vector3(0, 0.36, 0), 6.0, 0.06, Color("d2d2da"))
		for k in 2:
			ArenaSky.place(v, "env_truss", ArenaSky.along(Vector3(side * (81.5 + k * 4.2 * 1.6), -2.2, 0.0), Vector3.RIGHT, 1.6), truss)
		if side < 0.0:
			ArenaSky.place(v, "prop_pad", Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 2.6), at + Vector3(0, 0.4, 0)), {"dark": dark, "hazard": ArenaSky.HAZARD, "glow": CYAN})
			var parked := ArenaSky.facing(at + Vector3(0, 0.42, 0), Vector3(0.4, 0, 1))
			parked.basis = parked.basis.scaled(Vector3.ONE * 2.4)
			ArenaSky.place(v, "env_shuttle", parked, {"shell": WHITE, "trim": ORANGE, "dark": dark, "glow": CYAN})
		else:
			var dish := ArenaSky.facing(at + Vector3(0, 0.4, 0), Vector3(-1, 0, -0.6))
			dish.basis = dish.basis.scaled(Vector3.ONE * 3.6)
			ArenaSky.place(v, "env_radar", dish, {"dark": dark, "metal": steel, "shell": WHITE, "glow": CYAN, "hazard": ArenaSky.HAZARD})
	var perch := Vector3(0.0, 1.2, -44.0)
	_disc(v, perch, 3.2, 0.5, HULL)
	var small := ArenaSky.facing(perch + Vector3(0, 0.25, 0), Vector3(0.3, 0, 1))
	small.basis = small.basis.scaled(Vector3.ONE * 2.2)
	ArenaSky.place(v, "env_radar", small, {"dark": dark, "metal": steel, "shell": WHITE, "glow": CYAN, "hazard": ArenaSky.HAZARD})
	# Satélites a rodar devagar, à volta e por baixo.
	for spot in [Vector3(-30, -12, -42), Vector3(34, -10, 44), Vector3(-76, 7, 40), Vector3(74, 9, -42)]:
		var sat := ArenaSky.facing(spot, Vector3(spot.z, 0, -spot.x))
		sat.basis = sat.basis.scaled(Vector3.ONE * 2.4)
		drift.add(ArenaSky.place(v, "env_satellite", sat, {"trim": WHITE, "label": CELLS, "shell": Color("e6e9f2"), "metal": steel, "dark": dark}), Vector3(0.2, 1, 0.1), 0.12, 0.6)
	# Asteroides longe e lá em baixo (em lote, um por peça), nunca no caminho da vista ao campo.
	var rng := RandomNumberGenerator.new()
	rng.seed = 4021
	var rocks: Array = [[], [], []]
	var count: int = ArenaSky.rich(v, 26)
	var tries := 0
	var placed: Array = []
	while placed.size() < count and tries < 3000:
		tries += 1
		var at := Vector3(rng.randf_range(-125.0, 125.0), rng.randf_range(-34.0, 14.0), rng.randf_range(-95.0, 95.0))
		if absf(at.x) < 98.0 and absf(at.z) < 47.0 and at.y > -20.0:
			continue
		if absf(absf(at.z) - 50.0) < 9.0 and absf(at.x) < 85.0 and at.y > -14.0:
			continue
		if placed.any(func(o): return o.distance_to(at) < 12.0):
			continue
		placed.append(at)
		var turn := Basis.from_euler(Vector3(rng.randf_range(0, TAU), rng.randf_range(0, TAU), rng.randf_range(0, TAU))).scaled(Vector3.ONE * rng.randf_range(2.5, 7.5))
		rocks[rng.randi() % 3].append(Transform3D(turn, at))
	for k in 3:
		if not rocks[k].is_empty():
			ArenaLife.scatter(v, "env_rock_%d" % k, rocks[k], {"shell": Color("a9a3c2"), "trim": Color("d6d1ea")})

## A caixa de colisão de uma peça (a medida das malhas dela, um pouco mais estreita).
static func _solid(v, node: Node3D, xf: Transform3D, scale: float, narrow: float) -> void:
	var box := AABB()
	var first := true
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var b: AABB = (node.transform.affine_inverse() * m.global_transform) * m.mesh.get_aabb() if m.is_inside_tree() else m.mesh.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if not first:
		v.world.add_shape(v.world._box_shape(box.size * scale * Vector3(narrow, 1.0, narrow)), Transform3D(xf.basis.orthonormalized(), xf * box.get_center()))

## Uma plataforma redonda da estação (só se vê).
static func _disc(v, at: Vector3, radius: float, height: float, color: Color) -> void:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius * 0.92
	mesh.height = height
	mesh.radial_segments = 24
	mesh.rings = 1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.6
	mat.metallic = 0.2
	mesh.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = at
	v.add_child(mi)

## O céu do espaço (estrelas, nebulosa, sol e o planeta com anel) e uma névoa violeta leve que
## esbate o que está longe (não se vê o adversário do outro lado do mapa).
static func environment(env: Environment, _sky: ProceduralSkyMaterial) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load(SKY_SHADER)
	mat.set_shader_parameter("sun_dir", Basis.from_euler(KEY.angle * (PI / 180.0)).z)
	env.sky.sky_material = mat
	env.fog_enabled = true
	env.fog_light_color = Color("4a3a92")
	env.fog_light_energy = 1.0
	env.fog_density = 0.0045
	env.fog_sky_affect = 0.0
	env.fog_height = -10.0
	env.fog_height_density = 0.04
	env.ambient_light_color = Color("a7a2dc")
	env.ambient_light_energy = 0.8

## O que flutua: roda devagar e sobe e desce um pouco.
class Drift extends Node:
	var items: Array = []
	var time := 0.0

	func add(n: Node3D, axis: Vector3, speed: float, bob: float) -> void:
		items.append([n, n.position, axis.normalized(), speed, bob, randf() * TAU])

	func _process(delta: float) -> void:
		time += delta
		for it in items:
			var n: Node3D = it[0]
			if not is_instance_valid(n):
				continue
			n.rotate(it[2], float(it[3]) * delta)
			n.position = it[1] + Vector3(0, sin(time * 0.5 + float(it[5])) * float(it[4]), 0)
