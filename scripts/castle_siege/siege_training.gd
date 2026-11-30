extends RefCounted
## Mapa TREINO do Castle Siege (o APK de teste do BIT): um hangar pequeno e fechado para 1 contra
## 1, feito no Blender (tools/blender/siege_training.py → art/worlds/siege_treino.glb). Os dois
## castelos ficam nas pontas e o meio é a zona de treino: caixotes, pilares, muros baixos (para
## agachar), uma plataforma com rampas e alvos. Luzes no teto, som de hangar.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const SCENE := "res://art/worlds/siege_treino.glb"

const NAME := "TREINO"
const HALF := Vector2(44.0, 16.0)
const CASTLE_X := 31.0
const COURT := "cidade"
const COURT_TWIN := "cidade_negra"
const LANES_Z := [-9.0, 0.0, 9.0]
const NAV_Y := Vector2(-1.0, 6.0)
const AMBIENCE := "res://audio/sfx/siege/amb_espaco.wav"
## Luz de cima, quase a pique (o teto não faz sombra: é só para se ver).
const KEY := {"color": Color("fff0dc"), "energy": 1.05, "angle": Vector3(-72, -20, 0)}
const TWIN := {"name": "TREINO", "sub": "luzes de noite",
	"sky_top": Color("05060a"), "sky_horizon": Color("101320"), "ground_bottom": Color("05060a"),
	"fog": Color("101320"), "fog_density": 0.004, "key": Color("9fb4ff"), "key_energy": 0.5, "key_angle": Vector3(-70, 20, 0),
	"ambient": Color("44507a"), "ambient_energy": 0.8, "saturation": 1.05, "contrast": 1.05}

## Três caminhos: junto à parede de trás, pelo meio (à volta do muro) e pela plataforma.
static func routes() -> Array:
	return [
		[Vector3(-20, 0, -12), Vector3(-10, 0, -12), Vector3(0, 0, -12), Vector3(10, 0, -12), Vector3(20, 0, -12)],
		[Vector3(-20, 0, 0), Vector3(-8, 0, 3), Vector3(0, 0, 2), Vector3(8, 0, 3), Vector3(20, 0, 0)],
		[Vector3(-20, 0, 11), Vector3(-10, 0, 12), Vector3(0, 0, 12.5), Vector3(10, 0, 12), Vector3(20, 0, 11)],
	]

static func build(v) -> void:
	var scene: Node3D = (load(SCENE) as PackedScene).instantiate()
	scene.name = "Treino"
	v.world.add_child(scene)
	for body in scene.find_children("*", "StaticBody3D", true, false):
		body.collision_layer = 1 | 4
		body.collision_mask = 0
		body.set_meta("is_map", true)
	for mi in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		var n := String(m.name)
		if n.begins_with("teto") or n.begins_with("viga") or n.begins_with("luz") or n.begins_with("linha") or n.begins_with("grelha") or n.begins_with("aviso"):
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
