extends RefCounted
## Mapa CIDADE do Castle Siege, feito com o City Kit e o FPS Kit do Kenney (CC0, dos
## repositórios oficiais do Kenney): maior do que a ARENA (144 × 84 m) e cheio de sítios para
## se esconder, como nos mapas do Valorant — prédios com becos entre eles, uma praça com a fonte
## ao meio, um parque com árvores (dá para se meter na folhagem) e plataformas, muros altos e
## baixos para cobertura, e telhados de garagens a que se sobe (por um muro baixo ao lado).
##
## Três caminhos entre as bases: o de cima pelo parque (rua a z = -27), o do meio pela avenida e
## pela praça, e o de baixo pela rua dos prédios (z = +27); ruas transversais em x = ±21 e ±45
## ligam-nos. Tudo espelhado em X (as duas equipas têm o mesmo mapa).
##
## Desempenho: as malhas dos modelos juntam-se por textura e por zona (StaticWorld.add_mesh) e
## cada peça tem uma caixa de colisão simples.

const NAME := "CIDADE"
const HALF := Vector2(72.0, 42.0)
const CASTLE_X := 60.0
const LANES_Z := [-27.0, 0.0, 27.0]
const TILE := 6.0
const CITY := "res://art/kenney/city/%s.glb"
const FPS := "res://art/kenney/fps/%s.glb"
const C_FLOOR := Color("5d6670")
const C_EDGE := Color("3f4752")
const B := 6.0           # prédios, árvores, fonte e chão: 1 unidade do kit = 6 m
const W := 1.7           # muros do FPS Kit
const P := 1.6           # plataformas do FPS Kit
# tipo → [modelo, escala, fração da largura que trava]
const KINDS := {
	"garage": ["city", "building-garage", B, 1.0],
	"house_a": ["city", "building-small-a", B, 1.0],
	"house_b": ["city", "building-small-b", B, 1.0],
	"tall": ["city", "building-small-c", B, 1.0],
	"house_d": ["city", "building-small-d", B, 1.0],
	"trees": ["city", "grass-trees-tall", B, 0.42],
	"trees_low": ["city", "grass-trees", B, 0.42],
	"fountain": ["city", "pavement-fountain", B, 0.65],
	"wall_high": ["fps", "wall-high", W, 1.0],
	"wall_low": ["fps", "wall-low", W, 1.0],
	"platform": ["fps", "platform", P, 1.0],
	"platform_big": ["fps", "platform-large-grass", P, 1.0],
}

## As três rotas dos bots, do lado azul para o vermelho (o vermelho usa-as espelhadas em X).
static func routes() -> Array:
	return [
		[Vector3(-46, 0, -14), Vector3(-36, 0, -27), Vector3(-18, 0, -27), Vector3(0, 0, -27), Vector3(18, 0, -27), Vector3(36, 0, -27), Vector3(46, 0, -14)],
		[Vector3(-46, 0, 0), Vector3(-24, 0, 0), Vector3(0, 0, 6.5), Vector3(24, 0, 0), Vector3(46, 0, 0)],
		[Vector3(-46, 0, 14), Vector3(-36, 0, 27), Vector3(-18, 0, 27), Vector3(0, 0, 27), Vector3(18, 0, 27), Vector3(36, 0, 27), Vector3(46, 0, 14)],
	]

## v é o orquestrador (tbox, prop).
static func build(v) -> void:
	v.tbox(Vector3(0, -0.25, 0), Vector3(HALF.x * 2.0, 0.5, HALF.y * 2.0), C_FLOOR)
	_edges(v)
	_ground(v)
	for item in _sides():
		_place(v, item, false)
		_place(v, item, true)
	for item in _middle():
		_place(v, item, false)

static func _edges(v) -> void:
	var w: float = HALF.x * 2.0 + 2.0
	v.tbox(Vector3(0, 4.0, -HALF.y - 0.5), Vector3(w, 8.0, 1.0), C_EDGE)
	v.tbox(Vector3(0, 4.0, HALF.y + 0.5), Vector3(w, 8.0, 1.0), C_EDGE)
	v.tbox(Vector3(-HALF.x - 0.5, 4.0, 0), Vector3(1.0, 8.0, HALF.y * 2.0), C_EDGE)
	v.tbox(Vector3(HALF.x + 0.5, 4.0, 0), Vector3(1.0, 8.0, HALF.y * 2.0), C_EDGE)

## O chão: a avenida e as ruas de estrada, a praça e o lado dos prédios de passeio, o parque de
## relva (só se vê: o chão de colisão é o bloco de baixo).
static func _ground(v) -> void:
	for ix in 24:
		for iz in 14:
			var x: float = -69.0 + ix * TILE
			var z: float = -39.0 + iz * TILE
			var ax: float = absf(x)
			var az: float = absf(z)
			if ax > 50.0 and az < 12.0:
				continue   # debaixo dos castelos
			var kind := "pavement"
			var yaw := 0.0
			var cross: bool = absf(ax - 21.0) < 1.0 or absf(ax - 45.0) < 1.0
			var street: bool = (az < 6.0 and ax > 12.0 and ax < 48.0) or (absf(az - 27.0) < 1.0 and ax < 48.0)
			if cross and street:
				kind = "road-intersection"
			elif cross and az < 34.0:
				kind = "road-straight"
			elif street:
				kind = "road-straight"
				yaw = 90.0
			elif z < -8.0 and ax < 48.0:
				kind = "grass"
			v.prop(CITY % kind, Vector3(x, 0.03, z), yaw, Vector3(B, 1.0, B), 0.0)   # um pouco acima do chão (sem cintilar)

static func _place(v, item: Array, mirror: bool) -> void:
	var spec: Array = KINDS[item[0]]
	var x: float = float(item[1])
	var yaw: float = float(item[3])
	if mirror:
		x = -x
		yaw = -yaw
	var y: float = float(item[4]) if item.size() > 4 else 0.0
	var path: String = (CITY if spec[0] == "city" else FPS) % String(spec[1])
	v.prop(path, Vector3(x, y, float(item[2])), yaw, Vector3.ONE * float(spec[2]), float(spec[3]))

## O lado azul (o vermelho é o espelho): [tipo, x, z, rotação (graus), altura].
static func _sides() -> Array:
	return [
		# À porta do castelo: muros para se proteger ao sair e ao chegar.
		["wall_low", -47.0, -6.0, 90.0], ["wall_low", -47.0, 6.0, 90.0],
		["wall_high", -50.0, -14.0, 0.0], ["wall_high", -50.0, 14.0, 0.0],
		["platform", -40.0, -14.5, 0.0], ["platform", -40.0, 14.5, 0.0],
		# Avenida: prédios dos dois lados (o estrangulamento) e muros a meio do caminho.
		["tall", -39.0, -9.0, 0.0], ["tall", -39.0, 9.0, 180.0],
		["house_b", -27.0, -9.0, 0.0], ["house_a", -27.0, 9.0, 180.0],
		["wall_high", -42.0, -2.0, 90.0], ["wall_low", -33.0, 3.0, 90.0],
		["wall_low", -24.0, -3.0, 90.0], ["wall_high", -16.0, 3.5, 90.0],
		# Parque (cima): árvores (dá para se esconder na folhagem), plataformas e muros baixos.
		["trees", -39.0, -15.0, 0.0], ["trees", -15.0, -15.0, 90.0], ["trees_low", -27.0, -15.0, 0.0],
		["trees", -33.0, -39.0, 0.0], ["trees", -9.0, -33.0, 180.0], ["trees_low", -21.0, -39.0, 90.0],
		["platform_big", -9.0, -20.0, 0.0], ["trees_low", -9.0, -20.0, 0.0, 0.8],
		["platform_big", -36.0, -35.0, 0.0],
		["wall_low", -33.0, -23.5, 0.0], ["wall_low", -12.0, -30.5, 90.0], ["wall_high", -27.0, -31.0, 0.0],
		["tall", -57.0, -39.0, 0.0], ["house_b", -45.0, -39.0, 0.0],
		# Bairro (baixo): prédios com becos, uma garagem a que se sobe (pelo muro baixo) e um pátio.
		["house_a", -39.0, 15.0, 180.0], ["house_d", -39.0, 21.0, 90.0], ["garage", -33.0, 21.0, 180.0],
		["wall_low", -33.0, 16.5, 0.0], ["house_b", -27.0, 15.0, 180.0], ["house_a", -27.0, 21.0, 270.0],
		["garage", -15.0, 15.0, 90.0], ["wall_low", -19.5, 15.0, 90.0], ["tall", -9.0, 21.0, 180.0],
		["wall_low", -30.0, 30.5, 0.0], ["wall_high", -18.0, 23.8, 0.0], ["wall_low", -6.0, 30.5, 0.0],
		["house_b", -57.0, 33.0, 180.0], ["tall", -51.0, 39.0, 180.0], ["house_d", -39.0, 33.0, 180.0],
		["house_a", -33.0, 39.0, 180.0], ["garage", -27.0, 33.0, 180.0], ["wall_low", -27.0, 28.6, 0.0],
		["house_b", -15.0, 33.0, 180.0], ["tall", -9.0, 39.0, 180.0],
	]

## O que fica ao meio (não se espelha): a praça com a fonte, plataformas e muros à volta.
static func _middle() -> Array:
	return [
		["fountain", 0.0, 0.0, 0.0],
		["platform", 0.0, -10.0, 0.0], ["platform", 0.0, 10.0, 0.0],
		["wall_low", -9.0, 0.0, 90.0], ["wall_low", 9.0, 0.0, 90.0],
		["house_d", 0.0, 33.0, 180.0], ["trees", 0.0, -39.0, 0.0],
	]
