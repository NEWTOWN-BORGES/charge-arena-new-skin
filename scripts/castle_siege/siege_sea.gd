extends RefCounted
## Mapa SUBMARINA do Castle Siege: o gémeo da Base Submarina do jogo, no fundo do mar, feito no
## Blender em escala real (tools/blender/siege_sea.py → art/worlds/siege_submarina.glb), mais
## compacto (2 contra 2: encontram-se mais). Cada castelo num convés amarelo; três trilhos de
## areia separados por paredões de recife com passagens — em cima um bosque de algas altas
## (escondem; o submarino paira por cima), ao meio areia aberta até às cúpulas do centro, em
## baixo um recife de corais com a âncora e a carga afundada. As peças são as da arena
## original (siege_sea_props.gd), e o fundo do mar mexe: algas a ondular, cardumes a nadar,
## bolhas a subir, raios de luz da superfície e neve marinha (siege_sea_life.gd).

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const SiegeTextures = preload("res://scripts/castle_siege/siege_textures.gd")
const ArenaSky = preload("res://scripts/presentation/arena_sky.gd")
const ArenaLife = preload("res://scripts/presentation/arena_life.gd")
const Props = preload("res://scripts/castle_siege/siege_sea_props.gd")
const SeaLife = preload("res://scripts/castle_siege/siege_sea_life.gd")
const SCENE := "res://art/worlds/siege_submarina.glb"

const NAME := "SUBMARINA"
const HALF := Vector2(64.0, 36.0)
const CASTLE_X := 48.0
## O chão da área dos castelos: o campo hexagonal de a Base Submarina (sombria: o Abismo Néon).
const COURT := "oceano"
const COURT_TWIN := "abismo_neon"
const LANES_Z := [-22.0, 0.0, 22.0]
const NAV_Y := Vector2(-3.0, 14.0)
const SKY := true
const AMBIENCE := "res://audio/sfx/siege/amb_submarina.wav"
## A luz que vem da superfície: de cima, fria.
const KEY := {"color": Color("d2f5ff"), "energy": 0.95, "angle": Vector3(-72, 25, 0)}
## A versão sombria (como o Abismo Néon do jogo): o fundo à meia-noite.
const TWIN := {"name": "SUBMARINA", "sub": "abismo · meia-noite",
	"sky_top": Color("030816"), "sky_horizon": Color("0a2a4a"), "ground_bottom": Color("02060e"),
	"fog": Color("0a2a4a"), "fog_density": 0.024, "key": Color("3ff0ff"), "key_energy": 0.45, "key_angle": Vector3(-70, 30, 0),
	"ambient": Color("2a4a80"), "ambient_energy": 0.9, "saturation": 1.15, "contrast": 1.08}
const SOLID_PROPS := ["env_habitat", "env_sonar", "env_pipes", "env_anchor", "prop_container", "prop_crates", "prop_barrels", "env_rock_0", "env_rock_1", "env_rock_2", "env_coral_tubes_0", "env_coral_tubes_1"]
const BATCHED := ["env_kelp_0", "env_kelp_1", "env_coral_tubes_0", "env_coral_tubes_1", "env_coral_fan_0", "env_coral_fan_1"]

static func routes() -> Array:
	return [
		[Vector3(-30, 0, -20), Vector3(-14, 0, -23), Vector3(0, 0, -22), Vector3(14, 0, -23), Vector3(30, 0, -20)],
		[Vector3(-36, 0, 0), Vector3(-18, 0, 2), Vector3(0, 0, 0), Vector3(18, 0, 2), Vector3(36, 0, 0)],
		[Vector3(-30, 0, 20), Vector3(-14, 0, 23), Vector3(0, 0, 22), Vector3(14, 0, 23), Vector3(30, 0, 20)],
	]

static func build(v) -> void:
	var scene: Node3D = (load(SCENE) as PackedScene).instantiate()
	scene.name = "Submarina"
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
		if String(m.name).ends_with("terreno"):
			var ground := StandardMaterial3D.new()
			ground.vertex_color_use_as_albedo = true
			ground.roughness = 0.95
			m.material_override = ground
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	SiegeTextures.dress(scene, bool(v.get("weak_device")))
	_base(v)

## As peças da Base Submarina do jogo, com as cores da arena original (arena_sea.gd).
static func _base(v) -> void:
	var WHITE := Color("f4f8fa")
	var YELLOW := Color("ffd23f")
	var dark: Color = ArenaSky.GRAPHITE
	var steel: Color = ArenaSky.STEEL
	var corals := [[Color("ff6f91"), Color("ffc2d1")], [Color("ff9f43"), Color("ffd9a6")], [Color("a56eff"), Color("dcc4ff")], [Color("ff5c7a"), Color("ffe08a")]]
	var kelp := [[Color("3fcf8e"), Color("2fae74"), Color("ffd23f")], [Color("62d65a"), Color("3fb34a"), Color("ff9f43")], [Color("2fc4a5"), Color("249f86"), Color("ff6f91")]]
	var schools := [[Color("ffd23f"), Color("2f7fd0"), Color("ff9f43")], [Color("ff7a5c"), Color("ffffff"), Color("ffd23f")], [Color("7fe6ff"), Color("2f5fd0"), Color("ffffff")], [Color("b48cff"), Color("ffd23f"), Color("ff6f91")]]
	var paints := {
		"bubbles": {"label": Color("e6fbff")},
		"submarine": {"shell": YELLOW, "trim": Color("ff9f43"), "glow": Color("bff6ff"), "metal": steel, "dark": dark},
		"habitat": {"shell": WHITE, "trim": Color("ffb03d"), "glow": Color("bff6ff"), "metal": steel, "dark": dark, "label": Color("2ea6c4")},
		"sonar": {"dark": dark, "metal": steel, "shell": WHITE, "glow": ArenaSky.LIGHT},
		"pipes": {"shell": WHITE, "trim": YELLOW, "dark": dark, "metal": steel, "hazard": ArenaSky.HAZARD},
		"anchor": {"dark": Color("5d6b78"), "metal": Color("8d99a6")},
		"container_yellow": {"shell": YELLOW, "dark": dark, "hazard": ArenaSky.HAZARD},
		"container_orange": {"shell": Color("ff8a3d"), "dark": dark, "hazard": ArenaSky.HAZARD},
		"crates": {"shell": YELLOW, "trim": Color("2fa6e0"), "dark": dark},
		"barrels": {"shell": Color("ff5c4d"), "trim": WHITE, "dark": dark, "metal": steel},
		"lamp": {"dark": dark, "metal": steel, "shell": WHITE, "glow": Color("dffcff")},
		"rock": {"shell": Color("5f7d99"), "trim": Color("a9c4d6")},
	}
	for k in 4:
		paints["coral_%d" % k] = {"shell": corals[k][0], "label": corals[k][1], "trim": corals[k][1]}
		paints["school_%d" % k] = {"shell": schools[k][0], "label": schools[k][1], "trim": schools[k][2], "dark": Color("1d2430")}
	for k in 3:
		paints["kelp_%d" % k] = {"shell": kelp[k][0], "trim": kelp[k][1], "label": kelp[k][2]}
	var life := SeaLife.new()
	life.name = "VidaSubmarina"
	v.add_child(life)
	life.setup(v)
	# Algas e corais em lote (MultiMesh por peça e cor); o resto um a um.
	var batches: Dictionary = {}
	for e in Props.PROPS:
		var key: String = e[0]
		var scale: float = float(e[5])
		var xf := Transform3D(Basis(Vector3.UP, deg_to_rad(float(e[4]))).scaled(Vector3.ONE * scale), Vector3(e[1], float(e[2]) - 0.08, e[3]))
		var paint: String = String(e[6])
		if key in BATCHED:
			var group: String = key + "|" + paint
			if not batches.has(group):
				batches[group] = []
			batches[group].append(xf)
			if key.begins_with("env_coral_tubes"):
				v.world.add_shape(v.world._box_shape(Vector3(0.8, 0.9, 0.8) * scale), Transform3D(Basis.IDENTITY, xf.origin + Vector3(0, 0.45 * scale, 0)))
			continue
		var node: Node3D = ArenaSky.place(v, key, xf, paints.get(paint, {}))
		if key.begins_with("env_school"):
			life.add_school(node)
		elif key.begins_with("env_bubbles"):
			life.add_bubbles(node)
		elif key == "env_submarine":
			life.add_bob(node)
		if key in SOLID_PROPS:
			var box := AABB()
			var first := true
			for mi in node.find_children("*", "MeshInstance3D", true, false):
				var m := mi as MeshInstance3D
				var b: AABB = (node.transform.affine_inverse() * m.global_transform) * m.mesh.get_aabb() if m.is_inside_tree() else m.mesh.get_aabb()
				box = b if first else box.merge(b)
				first = false
			if not first:
				v.world.add_shape(v.world._box_shape(box.size * scale * Vector3(0.9, 1.0, 0.9)), Transform3D(xf.basis.orthonormalized(), xf * box.get_center()))
	for group in batches:
		var parts: PackedStringArray = String(group).split("|")
		var holder: Node3D = ArenaLife.scatter(v, parts[0], batches[group], paints.get(parts[1], {}))
		if parts[0].begins_with("env_kelp"):
			life.sway(holder)

## A água: a luz da superfície em cima, névoa azul-esverdeada (não se vê ao longe).
static func environment(env: Environment, sky: ProceduralSkyMaterial) -> void:
	sky.sky_top_color = Color("0f5f8c")
	sky.sky_horizon_color = Color("1f8fb3")
	sky.ground_horizon_color = Color("1f8fb3")
	sky.ground_bottom_color = Color("0b3d5c")
	env.fog_enabled = true
	env.fog_light_color = Color("1b86b3")
	env.fog_light_energy = 1.0
	env.fog_density = 0.02
	env.fog_sky_affect = 0.6
	env.ambient_light_color = Color("7fd6e6")
	env.ambient_light_energy = 0.85
