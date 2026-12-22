extends RefCounted
## O mapa do MATA-MATA (tools/blender/brawl_scrapyard.py), todo em natureza com as peças do Nature
## Kit da Kenney (CC0):
## - a relva com trilhas, o rio raso e os lagos, com nenúfares, juncos e pedras;
## - paredes feitas de montes de pedras de vários tamanhos, com musgo, arbustos e erva;
## - os covis dos bichos em tocas de rocha escura (picos e musgo pendurado), com fogueira e cogumelos;
## - os arbustos (escondem um robô) e a mata à volta;
## - os três fossos dos objetivos em anéis de pedras, com menires e a cor de cada barão.
## São 120×120 m (60×60 ladrilhos de 2 m): anda-se até encontrar o inimigo.
##
## A arte e a colisão vêm do GLB (as peças da Kenney trazem a cor nos vértices: "kenney" e as
## miudezas "kdeco", sem sombra). brawl_props.gd fica para peças do kit do jogo (hoje nenhuma). O
## resto (os dez nascimentos, as trilhas, os covis, os fossos e os arbustos) vem do JSON.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const SiegeTextures = preload("res://scripts/castle_siege/siege_textures.gd")
const ArenaSky = preload("res://scripts/presentation/arena_sky.gd")
const Props = preload("res://scripts/brawl/brawl_props.gd")
const SCENE := "res://art/worlds/brawl_scrapyard.glb"
const LAYOUT := "res://art/worlds/brawl_scrapyard.json"

const NAME := "FERRO-VELHO"
const HALF := Vector2(60.0, 60.0)      # a navmesh (até à vedação)
const TILE := 2.0
const CASTLE_X := 40.0                 # (o SiegeSteps pede-o; não há castelos)
const NAV_Y := Vector2(-2.0, 6.0)
const NAV_CELL := 0.25
const LANES_Z := [-30.0, 0.0, 30.0]
const KEY := {"color": Color("fff3e0"), "energy": 1.15, "angle": Vector3(-60, -30, 0)}
const SKY := true
const AMBIENCE := "res://audio/sfx/siege/amb_floresta.wav"

static var _layout: Dictionary = {}

static func layout() -> Dictionary:
	if _layout.is_empty():
		var json := load(LAYOUT) as JSON
		_layout = json.data if json != null else {}
	return _layout

## Os nascimentos (no chão, x/z).
static func spawns() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for p in layout().get("spawns", []):
		out.append(Vector3(float(p[0]), 0.2, float(p[1])))
	return out

## Os pontos das trilhas (para os bots vaguearem).
static func trail_points() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for path in layout().get("trails", []):
		for p in path:
			out.append(Vector3(float(p[0]), 0.0, float(p[1])))
	return out

## As rotas pedidas pelo siege_bot (as três primeiras trilhas, em 3D).
static func routes() -> Array:
	var out: Array = []
	for path in (layout().get("trails", []) as Array).slice(0, 3):
		var pts: Array = []
		for p in path:
			pts.append(Vector3(float(p[0]), 0.0, float(p[1])))
		out.append(pts)
	return out

## Se o ponto (x/z) está num arbusto (os arbustos escondem quem lá está).
static func in_bush(pos: Vector3) -> bool:
	var rows: Array = layout().get("bushes", [])
	var i := int(floor((pos.x + HALF.x) / TILE))
	var j := int(floor((pos.z + HALF.y) / TILE))
	if j < 0 or j >= rows.size():
		return false
	var row: String = rows[j]
	return i >= 0 and i < row.length() and row[i] == "B"

## v é a partida: o mapa entra no mundo fixo (a colisão do mapa e a guarda dos lagos e da
## vedação) e as peças do kit vão para a partida.
static func build(v) -> void:
	build_scene(v)
	_kit(v)

## Só o GLB (a arte, a colisão e a guarda) dentro de `v.world`.
static func build_scene(v) -> Node3D:
	var scene: Node3D = (load(SCENE) as PackedScene).instantiate()
	scene.name = "MapaMataMata"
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
	var ground := StandardMaterial3D.new()
	ground.vertex_color_use_as_albedo = true
	ground.roughness = 0.95
	var river := StandardMaterial3D.new()
	river.albedo_color = Color(0.3, 0.62, 0.84, 0.62)
	river.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	river.roughness = 0.08
	river.metallic_specular = 0.9
	var lake := river.duplicate() as StandardMaterial3D
	lake.albedo_color = Color(0.2, 0.47, 0.78, 0.82)
	var painted := StandardMaterial3D.new()
	painted.vertex_color_use_as_albedo = true
	painted.roughness = 0.9
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var role: String = String(m.name).get_slice("_", 1)
		if role in ["terreno", "water", "lake", "grass", "kdeco", "pitfloor"] or role.begins_with("hex") or role.begins_with("core"):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # o chão não faz sombra
		match role:
			"terreno":
				m.material_override = ground
			"water":
				m.material_override = river
			"lake":
				m.material_override = lake
			"kenney", "kdeco":
				m.material_override = painted
	SiegeTextures.dress(scene, v.get("weak_device") == true)
	return scene

## As peças do kit do jogo (com as cores do jogo); as que tapam ganham uma caixa de colisão.
static func _kit(v) -> void:
	var WHITE := Color("f4f6f8")
	var ORANGE := Color("ff7a3c")
	var TEAL := Color("2fc4a5")
	var dark: Color = ArenaSky.GRAPHITE
	var steel: Color = ArenaSky.STEEL
	var paints := {
		"crates": {"shell": Color("ffae3d"), "trim": Color("2fa6e0"), "dark": dark},
		"barrels": {"shell": Color("ff5c4d"), "trim": TEAL, "dark": dark, "metal": steel},
		"scrap": {"shell": Color("8f969e"), "trim": ORANGE, "dark": dark, "metal": steel, "rubber": ArenaSky.RUBBER,
			"label": Color("c8463c"), "glow": Color("9dff5a"), "team": TEAL, "hazard": ArenaSky.HAZARD},
		"lamp": {"dark": dark, "metal": steel, "shell": WHITE, "glow": Color("fff4d6")},
		"pylon_tita": {"dark": dark, "metal": steel, "shell": WHITE, "trim": Color("ff4d6d"), "team": Color("ff4d6d"),
			"glow": Color("ffd0d8"), "hazard": ArenaSky.HAZARD, "label": Color("ff4d6d")},
		"pylon_arauto": {"dark": dark, "metal": steel, "shell": WHITE, "trim": Color("ffb020"), "team": Color("ffb020"),
			"glow": Color("fff0c0"), "hazard": ArenaSky.HAZARD, "label": Color("ffb020")},
		"pylon_dragao": {"dark": dark, "metal": steel, "shell": WHITE, "trim": Color("4fe3ff"), "team": Color("4fe3ff"),
			"glow": Color("d0f8ff"), "hazard": ArenaSky.HAZARD, "label": Color("4fe3ff")},
	}
	for e in Props.PROPS:
		var key: String = e[0]
		var scale: float = float(e[5])
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(e[4]))).scaled(Vector3.ONE * scale), Vector3(e[1], float(e[2]), e[3]))
		var node: Node3D = ArenaSky.place(v, key, xf, (paints.get(String(e[6]), {}) as Dictionary).duplicate())
		if not bool(e[7]):
			continue
		# A caixa da peça (no espaço dela), à escala e rodada com ela.
		var box := AABB()
		var first := true
		for mi in node.find_children("*", "MeshInstance3D", true, false):
			var m := mi as MeshInstance3D
			var b: AABB = m.mesh.get_aabb()
			box = b if first else box.merge(b)
			first = false
		if not first:
			var size: Vector3 = box.size * scale * Vector3(0.9, 1.0, 0.9)
			v.world.add_shape(v.world._box_shape(size), Transform3D(xf.basis.orthonormalized(), xf * box.get_center()))

## A luz do ferro-velho na mata: céu limpo, um pouco de névoa ao longe.
static func environment(env: Environment, sky: ProceduralSkyMaterial) -> void:
	sky.sky_top_color = Color("5f8fd0")
	sky.sky_horizon_color = Color("cfe0ee")
	sky.ground_horizon_color = Color("cfe0ee")
	sky.ground_bottom_color = Color("3a4a32")
	env.ambient_light_color = Color("b4c4c8")
	env.ambient_light_energy = 0.8
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.08
