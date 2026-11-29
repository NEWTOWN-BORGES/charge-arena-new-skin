extends RefCounted
## Mapa ESPAÇO do Castle Siege: o gémeo da Estação Orbital do jogo — duas naves-mãe e, entre
## elas, um campo de asteroides —, feito no Blender em escala real (tools/blender/siege_space.py →
## art/worlds/siege_espaco.glb). Cada castelo assenta no convés da nave-mãe da sua equipa (torre
## de comando atrás, motores acesos na popa); da proa e dos flancos saem passadiços para os
## asteroides, cada um à sua altura: em cima o caminho alto até ao cume (a sonda de mineração),
## ao meio a rocha da proa e o núcleo com a fragata caída (sobe-se ao casco por rampas), em baixo
## o caminho fundo com destroços e uma nave pousada. Pontes de luz e passadiços com o chão de
## vidro (vê-se o vazio por baixo, como no chão da Estação Orbital);
## asteroides a flutuar entre os caminhos tapam a vista de longe. Como nas ILHAS, uma guarda
## invisível nas beiras não deixa cair (quem é empurrado cai e é destruído).
##
## Nos conveses e nos asteroides ficam peças da Estação Orbital (siege_space_props.gd:
## candeeiros, contentores, barris e a nave pousada); à volta, os radares nas torres de comando,
## os painéis solares presos às naves-mãe, naves a voar à volta do mapa, satélites a rodar,
## asteroides e, no céu violeta com estrelas, o planeta laranja com anel
## (shaders/siege_space_sky.gdshader).

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const SiegeTextures = preload("res://scripts/castle_siege/siege_textures.gd")
const ArenaSky = preload("res://scripts/presentation/arena_sky.gd")
const ArenaLife = preload("res://scripts/presentation/arena_life.gd")
const Props = preload("res://scripts/castle_siege/siege_space_props.gd")
const SiegeAir = preload("res://scripts/castle_siege/siege_air.gd")
const SCENE := "res://art/worlds/siege_espaco.glb"
const SKY_SHADER := "res://shaders/siege_space_sky.gdshader"
const SKY_NEBULA := "res://art/castle_siege/kenney/sky_space_nebula.jpg"
const ENGINE := "res://audio/sfx/kenney/engineCircular_000.ogg"

const NAME := "ESPAÇO"
const HALF := Vector2(88.0, 44.0)
const CASTLE_X := 62.0                 # o centro de cada castelo (no convés da nave-mãe)
## O chão da área dos castelos: o campo hexagonal de a Estação Orbital (sombria: o Eclipse Orbital).
const COURT := "orbita"
const COURT_TWIN := "eclipse_orbital"
const LANES_Z := [-30.0, 0.0, 28.0]    # os três caminhos (alto, meio, fundo)
const NAV_Y := Vector2(-5.0, 16.0)     # do asteroide mais fundo (-3 m) ao alto das torres, com folga
const SKY := true
const AMBIENCE := "res://audio/sfx/siege/amb_espaco.wav"
## O sol do espaço: branco, baixo e de lado (as sombras compridas mostram o relevo).
const KEY := {"color": Color("fff2e6"), "energy": 1.2, "angle": Vector3(-36, -128, 0)}
## O gémeo: o Eclipse Orbital do jogo (o planeta tapa o sol, tudo fica às escuras e rosa).
const TWIN := {"name": "ESPAÇO", "sub": "eclipse · meia-noite",
	"sky_top": Color("000000"), "sky_horizon": Color("12061e"), "ground_bottom": Color("3a0a3a"),
	"fog": Color("1a0b2e"), "fog_density": 0.006, "key": Color("ffd0a0"), "key_energy": 0.55, "key_angle": Vector3(-24, -40, 0),
	"ambient": Color("5a4a8a"), "ambient_energy": 0.8, "saturation": 1.1, "contrast": 1.08,
	"stars": 1.3, "nebula": Color("ff2a6a"), "planet_light": 0.25, "sun_amount": 0.0, "ring_color": Color("ff7aa8"),
	"sky_texture": "res://art/castle_siege/kenney/sky_space_dark.jpg", "panorama_bright": 1.3}

const WHITE := Color("f4f5fa")
const ORANGE := Color("ff8a3d")
const CYAN := Color("7fe6ff")
const CELLS := Color("3558e0")

## As três rotas dos bots, do lado azul para o vermelho (o vermelho usa-as espelhadas em X): o
## caminho alto (pelo cume), o do meio (por cima da fragata) e o fundo (ao lado da nave pousada).
static func routes() -> Array:
	return [
		[Vector3(-56, 0, -12), Vector3(-50, 2, -31), Vector3(-24, 3.5, -30), Vector3(0, 4.5, -30), Vector3(24, 3.5, -30), Vector3(50, 2, -31), Vector3(56, 0, -12)],
		[Vector3(-44, 0, 0), Vector3(-27, 1, 0), Vector3(-11, 0, 0), Vector3(0, 3.0, 0), Vector3(11, 0, 0), Vector3(27, 1, 0), Vector3(44, 0, 0)],
		[Vector3(-55, 0, 12), Vector3(-48, -1.5, 30), Vector3(-22, -3, 27), Vector3(0, -2, 27), Vector3(22, -3, 27), Vector3(48, -1.5, 30), Vector3(55, 0, 12)],
	]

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
		for flat in ["crater", "crater_rim", "glow", "beacon", "energy", "energy2", "window", "engine_blue", "engine_red",
				"deck", "deck2", "hazard", "grate", "grate2", "crystal", "crystal2", "scorch", "cushion"]:
			if String(m.name).ends_with("_" + flat):
				m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	SiegeTextures.dress(scene, bool(v.get("weak_device")))
	SiegeTextures.glass(scene, bool(v.get("weak_device")), "eclipse_orbital" if bool(v.get("twin")) else "orbita")
	_station(v)

## As peças da Estação Orbital do jogo, com as cores da arena original (arena_space.gd).
static func _station(v) -> void:
	var dark: Color = ArenaSky.GRAPHITE
	var steel: Color = ArenaSky.STEEL
	var shuttle := {"shell": WHITE, "trim": ORANGE, "dark": dark, "glow": CYAN}
	var paints := {
		"lamp": {"dark": dark, "metal": steel, "shell": WHITE, "glow": Color("e8fbff")},
		"barrels": {"shell": CYAN, "trim": ORANGE, "dark": dark, "metal": steel},
		"container": {"shell": ORANGE, "dark": dark, "hazard": ArenaSky.HAZARD},
		"shuttle": shuttle,
	}
	# Nos conveses e nos asteroides (já fora dos caminhos): tapam e travam.
	for e in Props.PROPS:
		var scale: float = float(e[5])
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(e[4]))).scaled(Vector3.ONE * scale), Vector3(e[1], float(e[2]) - 0.03, e[3]))
		var node: Node3D = ArenaSky.place(v, String(e[0]), xf, paints.get(String(e[6]), {}))
		_solid(v, node, xf, scale, 0.45 if String(e[0]) == "env_lamp" else 0.9)
	var drift := Drift.new()
	drift.name = "Deriva"
	v.add_child(drift)
	# Cada nave-mãe: o radar em cima da torre de comando e dois painéis solares presos por baixo
	# das baterias dos flancos.
	var wing := {"dark": dark, "label": CELLS, "metal": Color("cdd6e0")}
	var wings: Array = []
	for s in [1.0, -1.0]:
		var cx: float = -CASTLE_X * s
		var dish := ArenaSky.facing(Vector3(cx - s * 16.8, 9.9, 0.0), Vector3(s, 0, 0))
		dish.basis = dish.basis.scaled(Vector3.ONE * 1.7)
		ArenaSky.place(v, "env_radar", dish, {"dark": dark, "metal": steel, "shell": WHITE, "glow": CYAN, "hazard": ArenaSky.HAZARD})
		for sz in [-1.0, 1.0]:
			wings.append(ArenaSky.along(Vector3(cx - s * 8.0, -3.3, sz * 24.5), Vector3.FORWARD, 2.4))
	ArenaLife.scatter(v, "env_solar_wing", wings, wing)
	# Naves a voar à volta do mapa, alto (por cima das torres), e satélites a rodar devagar.
	var engine: AudioStream = SiegeAir.looped(ENGINE)
	for k in 3:
		var ship: Node3D = ArenaSky.place(v, "env_shuttle", Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 2.2), Vector3.ZERO), shuttle)
		# O motor da nave a passar (Sci-fi Sounds do Kenney, CC0): ouve-se de onde ela vai.
		var hum := AudioStreamPlayer3D.new()
		hum.stream = engine
		hum.volume_db = -6.0
		hum.unit_size = 8.0
		hum.max_distance = 70.0
		hum.autoplay = true
		ship.add_child(hum)
		drift.orbit(ship, Vector3(0, 18.0 + k * 5.0, 0), 60.0 + k * 16.0, (0.07 - k * 0.015) * (1.0 if k % 2 == 0 else -1.0), k * 2.1, 2.2)
	for spot in [Vector3(-30, -12, -48), Vector3(34, -10, 50), Vector3(-80, 8, 46), Vector3(78, 9, -48)]:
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
		var at := Vector3(rng.randf_range(-130.0, 130.0), rng.randf_range(-34.0, 16.0), rng.randf_range(-100.0, 100.0))
		if absf(at.x) < 104.0 and absf(at.z) < 52.0 and at.y > -20.0:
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

## O céu do espaço (estrelas, nebulosa, sol e o planeta com anel) e uma névoa violeta leve que
## esbate o que está longe (não se vê o adversário do outro lado do mapa).
static func environment(env: Environment, _sky: ProceduralSkyMaterial) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = load(SKY_SHADER)
	mat.set_shader_parameter("sun_dir", Basis.from_euler(KEY.angle * (PI / 180.0)).z)
	# O fundo: a nebulosa violeta do Kenney (Skyboxes Space, CC0), com menos estrelas por cima.
	mat.set_shader_parameter("panorama", load(SKY_NEBULA))
	mat.set_shader_parameter("panorama_amount", 1.0)
	mat.set_shader_parameter("panorama_bright", 1.05)
	mat.set_shader_parameter("nebula_amount", 0.0)
	mat.set_shader_parameter("stars", 0.55)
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

## O que flutua (roda devagar e sobe e desce um pouco) e o que voa às voltas (as naves).
class Drift extends Node:
	var items: Array = []
	var ships: Array = []
	var time := 0.0

	func add(n: Node3D, axis: Vector3, speed: float, bob: float) -> void:
		items.append([n, n.position, axis.normalized(), speed, bob, randf() * TAU])

	## Voa num círculo (centro, raio) a `speed` radianos por segundo, de frente para onde vai.
	func orbit(n: Node3D, center: Vector3, radius: float, speed: float, phase: float, scale: float) -> void:
		ships.append([n, center, radius, speed, phase, scale])
		_fly(ships[ships.size() - 1])

	func _fly(s: Array) -> void:
		var a: float = float(s[4]) + time * float(s[3])
		var at: Vector3 = s[1] + Vector3(cos(a), 0.12 * sin(a * 2.0), sin(a)) * float(s[2])
		var ahead := Vector3(-sin(a), 0, cos(a)) * signf(float(s[3]))
		(s[0] as Node3D).transform = Transform3D(ArenaSky.facing(Vector3.ZERO, ahead).basis.scaled(Vector3.ONE * float(s[5])), at)

	func _process(delta: float) -> void:
		time += delta
		for it in items:
			var n: Node3D = it[0]
			if not is_instance_valid(n):
				continue
			n.rotate(it[2], float(it[3]) * delta)
			n.position = it[1] + Vector3(0, sin(time * 0.5 + float(it[5])) * float(it[4]), 0)
		for s in ships:
			if is_instance_valid(s[0]):
				_fly(s)
