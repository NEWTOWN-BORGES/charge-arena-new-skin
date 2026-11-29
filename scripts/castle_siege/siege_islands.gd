extends RefCounted
## Mapa ILHAS do Castle Siege: ilhas a flutuar no céu, feitas no Blender em escala real
## (tools/blender/siege_islands.py → art/worlds/siege_ilhas.glb), ao estilo do diorama do jogo.
## Os castelos assentam nas duas ilhas-base; ao meio fica a ilha central com a mesa alta; entre
## elas, três caminhos de pontes e rampas que sobem, descem, se separam e voltam a juntar — em
## cima (alto até ao poleiro, ou baixo pela ilha funda até ao centro), ao meio (pela ilha do meio
## e por cima da mesa) e em baixo (alto ou baixo) —, com pilares de rocha, ruínas, rochedos e
## árvores a tapar a vista de longe: os caminhos cruzam-se perto e as equipas encontram-se.
##
## Para ninguém cair, cada ilha tem um rebordo de pedra e, por dentro dele, uma guarda
## invisível (camada própria: trava os robôs e os bots, não trava os tiros); as pontes também
## têm a sua. Quem cair na mesma (atirado por uma explosão) é destruído e renasce na base.
##
## Eixos como no ARENA: X = comprimento (base azul em -X, vermelha em +X), Z = largura.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const SiegeTextures = preload("res://scripts/castle_siege/siege_textures.gd")
const SCENE := "res://art/worlds/siege_ilhas.glb"

const NAME := "ILHAS"
const HALF := Vector2(82.0, 40.0)
const CASTLE_X := 62.0                 # centro de cada castelo (nas ilhas-base)
## O chão da área dos castelos: o campo hexagonal de a Ilha Jardim (sombria: a Aurora Sombria).
const COURT := "jardim"
const COURT_TWIN := "aurora_sombria"
const LANES_Z := [-22.0, 0.0, 22.0]    # os três caminhos (cima, meio, baixo)
const NAV_Y := Vector2(-4.0, 16.0)     # do chão mais fundo (-2 m) ao topo do poleiro, com folga
const SKY := true                      # tem o seu céu (environment)
const AMBIENCE := "res://audio/sfx/siege/amb_ilhas.wav"
## O gémeo: as mesmas ilhas ao anoitecer (como a Aurora Sombria do jogo).
const TWIN := {"name": "ILHAS", "sub": "ao anoitecer",
	"sky_top": Color("2a1f5a"), "sky_horizon": Color("ff9a6a"), "ground_bottom": Color("4a3a7a"),
	"fog": Color("c88a8a"), "fog_density": 0.008, "key": Color("ffb08a"), "key_energy": 0.8, "key_angle": Vector3(-14, -60, 0),
	"ambient": Color("6a5a90"), "ambient_energy": 0.6, "saturation": 1.05, "contrast": 1.06}

## As três rotas dos bots, do lado azul para o vermelho (o vermelho usa-as espelhadas em X):
## cima (pelo poleiro), meio (por cima da mesa) e baixo (pela ilha do sul). Os desvios (as ilhas
## fundas) ficam por conta da malha de navegação, quando são mais curtos.
static func routes() -> Array:
	return [
		[Vector3(-39, 0, -22), Vector3(-19, 2.5, -29), Vector3(0, 4.5, -30), Vector3(19, 2.5, -29), Vector3(39, 0, -22)],
		[Vector3(-32, 1.5, 3.5), Vector3(-15, 0, 0), Vector3(0, 3.0, 0), Vector3(15, 0, 0), Vector3(32, 1.5, 3.5)],
		[Vector3(-39, 0, 22), Vector3(-19, 2.5, 29), Vector3(0, 0.5, 26), Vector3(19, 2.5, 29), Vector3(39, 0, 22)],
	]

## v é o orquestrador: as ilhas entram no mapa fixo (a colisão do mapa e a guarda das beiras).
static func build(v) -> void:
	var scene: Node3D = (load(SCENE) as PackedScene).instantiate()
	scene.name = "Ilhas"
	v.world.add_child(scene)
	for body in scene.find_children("*", "StaticBody3D", true, false):
		var guard: bool = String(body.name).begins_with("guarda")
		body.collision_layer = Config.GUARD_BIT if guard else (1 | 4)
		body.collision_mask = 0
		if not guard:
			body.set_meta("is_map", true)
		# As malhas de colisão travam dos dois lados: um robô encostado (ou empurrado) que fique
		# um bocadinho dentro da guarda não passa por ela.
		for cs in body.find_children("*", "CollisionShape3D", true, false):
			var shape := (cs as CollisionShape3D).shape as ConcavePolygonShape3D
			if shape != null:
				shape.backface_collision = true
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		# As nuvens (lá em baixo) e as tábuas não fazem sombra: menos trabalho para o telemóvel.
		if String(m.name).ends_with("cloud") or String(m.name).ends_with("path") or String(m.name).ends_with("trim"):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	SiegeTextures.dress(scene, bool(v.get("weak_device")))

## O céu das ilhas: o "chão" do céu também é céu (vê-se por baixo das ilhas) e uma névoa leve
## esbate o que está longe (não se vê o adversário do outro lado do mapa).
static func environment(env: Environment, sky: ProceduralSkyMaterial) -> void:
	sky.sky_top_color = Color("5b86d6")
	sky.sky_horizon_color = Color("c9d8f2")
	sky.ground_horizon_color = Color("c9d8f2")
	sky.ground_bottom_color = Color("8fb0e6")
	env.fog_enabled = true
	env.fog_light_color = Color("b9c9e6")
	env.fog_light_energy = 1.0
	env.fog_density = 0.006
	env.fog_sky_affect = 0.0
	env.fog_height = -12.0
	env.fog_height_density = 0.05
