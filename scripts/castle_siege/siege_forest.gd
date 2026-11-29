extends RefCounted
## Mapa FLORESTA do Castle Siege: uma mata em chão firme, feita no Blender em escala real
## (tools/blender/siege_forest.py → art/worlds/siege_floresta.glb), com as árvores, arbustos,
## pedregulhos e troncos do jogo. Cada castelo numa clareira; três trilhos de terra até ao rio
## do meio — o de cima sobe uma colina, o do meio vai direito, o de baixo desce a um vale —, com
## atalhos entre eles; o rio é raso (passa-se a vau) e tem uma ponte em cada trilho. Entre os
## trilhos a mata é cerrada: não se vê ao longe, as equipas encontram-se nos trilhos e no rio.
## As bordas sobem em encosta e têm uma guarda invisível (trava robôs, não tiros).

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const SiegeTextures = preload("res://scripts/castle_siege/siege_textures.gd")
const SCENE := "res://art/worlds/siege_floresta.glb"

const NAME := "FLORESTA"
const HALF := Vector2(80.0, 42.0)
const CASTLE_X := 62.0
const LANES_Z := [-22.0, 0.0, 25.0]
const NAV_Y := Vector2(-3.0, 16.0)
const SKY := true
## O gémeo: a mesma mata ao fim do dia, sombria (como o Vale Corrompido do jogo).
const TWIN := {"name": "FLORESTA SOMBRIA", "sub": "fim do dia",
	"sky_top": Color("2a0f2e"), "sky_horizon": Color("ff7a3a"), "ground_bottom": Color("2a1a22"),
	"fog": Color("6a3a4a"), "fog_density": 0.011, "key": Color("ff9a5a"), "key_energy": 0.85, "key_angle": Vector3(-18, 40, 0),
	"ambient": Color("7a4a5a"), "ambient_energy": 0.85, "saturation": 0.95, "contrast": 1.06}

## As três rotas dos bots, do lado azul para o vermelho (o vermelho usa-as espelhadas em X).
static func routes() -> Array:
	return [
		[Vector3(-41, 0.6, -18), Vector3(-27, 3.4, -27), Vector3(-13, 0.0, -25), Vector3(0, -1.3, -22), Vector3(13, 0.0, -25), Vector3(27, 3.4, -27), Vector3(41, 0.6, -18)],
		[Vector3(-34, 0.0, 2), Vector3(-21, 0.0, -2), Vector3(-8, 0.3, 0), Vector3(8, 0.3, 0), Vector3(21, 0.0, -2), Vector3(34, 0.0, 2)],
		[Vector3(-41, 0.6, 19), Vector3(-28, -1.6, 29), Vector3(-13, 0.0, 27), Vector3(0, -1.3, 25), Vector3(13, 0.0, 27), Vector3(28, -1.6, 29), Vector3(41, 0.6, 19)],
	]

static func build(v) -> void:
	var scene: Node3D = (load(SCENE) as PackedScene).instantiate()
	scene.name = "Floresta"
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
		var role: String = String(m.name).get_slice("_", 1)
		if role in ["water", "path", "sand", "turf", "moss", "terreno"]:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF   # o chão não faz sombra
		if role == "terreno":
			# O chão leva a cor nos vértices (relva, terra dos trilhos, areia, rocha, musgo).
			var ground := StandardMaterial3D.new()
			ground.vertex_color_use_as_albedo = true
			ground.roughness = 0.95
			m.material_override = ground
		if role == "water":
			var mat := StandardMaterial3D.new()
			mat.albedo_color = Color(0.25, 0.56, 0.82, 0.72)
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.roughness = 0.08
			mat.metallic_specular = 0.9
			m.material_override = mat
	SiegeTextures.dress(scene, bool(v.get("weak_device")))

## A luz da mata: céu limpo por cima, névoa verde-acinzentada entre as árvores.
static func environment(env: Environment, sky: ProceduralSkyMaterial) -> void:
	sky.sky_top_color = Color("5f8fd6")
	sky.sky_horizon_color = Color("cfdcc8")
	sky.ground_horizon_color = Color("cfdcc8")
	sky.ground_bottom_color = Color("7d9a6e")
	env.fog_enabled = true
	env.fog_light_color = Color("9fb39a")
	env.fog_light_energy = 1.0
	env.fog_density = 0.005
	env.fog_sky_affect = 0.0
