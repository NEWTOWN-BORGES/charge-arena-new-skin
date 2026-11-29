extends RefCounted
## Mapa CASTELO do Castle Siege, feito com o Castle Kit do Kenney (CC0): um vale medieval entre
## os dois castelos de tijolos, do tamanho da CIDADE (144 × 84 m) e cheio de esconderijos.
##
## Ao meio, um forte em ruínas (muralhas com brechas, torres nos cantos e uma torre de menagem
## ao centro) por onde passa o caminho do meio; em cima, uma floresta (árvores — dá para se meter
## na folhagem —, rochas e um canto de muralha caída); em baixo, um acampamento de cerco
## (trabuquete, catapultas, balista, aríete e torre de cerco, inteiros e desfeitos) a servir de
## cobertura. Tudo espelhado em X. As malhas juntam-se por textura e por zona; cada peça tem a
## sua caixa de colisão (as árvores só no tronco).

const NAME := "CASTELO"
const HALF := Vector2(72.0, 42.0)
const CASTLE_X := 60.0
const LANES_Z := [-26.0, 0.0, 26.0]
const KIT := "res://art/kenney/castle/%s.glb"
const C_FLOOR := Color("5f7a4a")
const C_EDGE := Color("4a5a3c")
const S := 3.0           # 1 unidade do kit = 3 m (muralha: 3 × 3 m, 3,9 m de alto)
# tipo → [modelo, escala, fração da largura que trava]
const KINDS := {
	"wall": ["wall", S, 1.0],
	"wall_half": ["wall-half", S, 1.0],
	"wall_corner": ["wall-corner", S, 1.0],
	"pillar": ["wall-pillar", S, 1.0],
	"tower": ["tower-square", S, 1.0],
	"tower_roof": ["tower-square-top-roof", S, 0.0],
	"keep_base": ["tower-hexagon-base", S, 1.0],
	"keep_mid": ["tower-hexagon-mid", S, 0.0],
	"keep_roof": ["tower-hexagon-roof", S, 0.0],
	"rocks": ["rocks-large", S, 0.8],
	"rocks_small": ["rocks-small", S, 0.8],
	"tree": ["tree-large", S, 0.25],
	"tree_small": ["tree-small", S, 0.3],
	"log": ["tree-log", S, 1.0],
	"trebuchet": ["siege-trebuchet", S, 0.7],
	"catapult": ["siege-catapult", S, 0.7],
	"catapult_broken": ["siege-catapult-demolished", S, 0.85],
	"ballista": ["siege-ballista", S, 0.7],
	"ram": ["siege-ram", S, 0.75],
	"siege_tower": ["siege-tower", S, 0.7],
	"siege_tower_broken": ["siege-tower-demolished", S, 0.75],
	"flag": ["flag-banner-long", S, 0.0],
}

## As três rotas dos bots, do lado azul para o vermelho (o vermelho usa-as espelhadas em X).
static func routes() -> Array:
	return [
		[Vector3(-46, 0, -14), Vector3(-36, 0, -26), Vector3(-18, 0, -26), Vector3(0, 0, -26), Vector3(18, 0, -26), Vector3(36, 0, -26), Vector3(46, 0, -14)],
		[Vector3(-46, 0, 0), Vector3(-22, 0, 0), Vector3(-12, 0, 0), Vector3(0, 0, 6), Vector3(12, 0, 0), Vector3(22, 0, 0), Vector3(46, 0, 0)],
		[Vector3(-46, 0, 14), Vector3(-36, 0, 26), Vector3(-18, 0, 26), Vector3(0, 0, 26), Vector3(18, 0, 26), Vector3(36, 0, 26), Vector3(46, 0, 14)],
	]

## v é o orquestrador (tbox, prop).
static func build(v) -> void:
	v.tbox(Vector3(0, -0.25, 0), Vector3(HALF.x * 2.0, 0.5, HALF.y * 2.0), C_FLOOR)
	var w: float = HALF.x * 2.0 + 2.0
	v.tbox(Vector3(0, 4.0, -HALF.y - 0.5), Vector3(w, 8.0, 1.0), C_EDGE)
	v.tbox(Vector3(0, 4.0, HALF.y + 0.5), Vector3(w, 8.0, 1.0), C_EDGE)
	v.tbox(Vector3(-HALF.x - 0.5, 4.0, 0), Vector3(1.0, 8.0, HALF.y * 2.0), C_EDGE)
	v.tbox(Vector3(HALF.x + 0.5, 4.0, 0), Vector3(1.0, 8.0, HALF.y * 2.0), C_EDGE)
	# O chão de relva do kit (só se vê), menos debaixo dos castelos.
	for ix in 24:
		for iz in 14:
			var x: float = -69.0 + ix * 6.0
			var z: float = -39.0 + iz * 6.0
			if absf(x) > 50.0 and absf(z) < 12.0:
				continue
			v.prop(KIT % "ground", Vector3(x, 0.03, z), 0.0, Vector3(6.0, 1.0, 6.0), 0.0)
	for item in _sides():
		_place(v, item, false)
		_place(v, item, true)
	for item in _fort():
		_place(v, item, false)

static func _place(v, item: Array, mirror: bool) -> void:
	var spec: Array = KINDS[item[0]]
	var x: float = float(item[1])
	var yaw: float = float(item[3])
	if mirror:
		x = -x
		yaw = -yaw
	var y: float = float(item[4]) if item.size() > 4 else 0.0
	v.prop(KIT % String(spec[0]), Vector3(x, y, float(item[2])), yaw, Vector3.ONE * float(spec[1]), float(spec[2]))

## O lado azul (o vermelho é o espelho): [tipo, x, z, rotação (graus), altura].
static func _sides() -> Array:
	return [
		# À porta do castelo: rochas e muros baixos para sair a coberto.
		["rocks", -47.0, -7.0, 0.0], ["rocks", -47.0, 7.0, 180.0],
		["wall_half", -44.0, -16.0, 0.0], ["wall_half", -44.0, 16.0, 0.0],
		["log", -40.0, 0.0, 0.0], ["flag", -52.5, -11.0, 90.0], ["flag", -52.5, 11.0, 90.0],
		# O caminho do meio até ao forte: muros caídos e rochas a meio.
		["wall_half", -34.0, -4.5, 0.0], ["rocks_small", -28.0, 3.5, 90.0],
		["wall_corner", -21.0, -5.0, 0.0], ["log", -21.0, 5.0, 90.0],
		# Floresta (cima): árvores grandes e pequenas, rochas e um canto de muralha caída.
		["tree", -44.0, -31.0, 0.0], ["tree", -38.0, -36.0, 40.0], ["tree", -31.0, -19.0, 10.0],
		["tree", -24.0, -34.0, 70.0], ["tree", -16.0, -19.0, 0.0], ["tree", -9.0, -35.0, 120.0],
		["tree_small", -40.0, -20.0, 0.0], ["tree_small", -27.0, -38.0, 30.0], ["tree_small", -13.0, -31.0, 0.0],
		["tree_small", -5.0, -20.0, 60.0], ["rocks", -33.0, -30.0, 30.0], ["rocks", -18.0, -29.5, 0.0],
		["rocks_small", -7.0, -28.5, 90.0], ["rocks_small", -46.0, -24.0, 0.0],
		["wall_corner", -28.0, -16.0, 0.0], ["wall", -25.0, -16.0, 0.0], ["wall_half", -28.0, -13.0, 90.0],
		# Acampamento de cerco (baixo): as máquinas servem de esconderijo grande.
		["trebuchet", -31.0, 34.0, 90.0], ["catapult", -18.0, 20.0, 90.0], ["ballista", -42.0, 21.0, 90.0],
		["ram", -9.0, 34.0, 0.0], ["siege_tower", -24.0, 37.5, 0.0], ["catapult_broken", -37.0, 31.0, 30.0],
		["siege_tower_broken", -6.0, 20.0, 90.0], ["log", -28.0, 21.5, 90.0], ["log", -14.0, 31.5, 0.0],
		["rocks_small", -46.0, 30.0, 0.0], ["flag", -35.0, 19.0, 0.0], ["flag", -12.0, 38.0, 0.0],
	]

## O forte em ruínas ao meio (não se espelha): 8 × 8 células de 3 m, com entradas largas a
## oeste e a leste (o caminho do meio), brechas a norte e a sul, torres nos cantos e a torre de
## menagem ao centro.
static func _fort() -> Array:
	var out: Array = []
	for k in 8:
		var a: float = -10.5 + 3.0 * k
		# Norte e sul: brechas (células em falta) para entrar pelos lados dos caminhos.
		if not (k == 3 or k == 4) and not (k == 0 or k == 7):
			out.append(["wall", a, -10.5, 0.0])
		if not (k == 2 or k == 5) and not (k == 0 or k == 7):
			out.append(["wall" if k != 1 and k != 6 else "wall_half", a, 10.5, 180.0])
		# Oeste e leste: as entradas largas do caminho do meio (z = ±1,5 em falta).
		if not (k == 3 or k == 4) and not (k == 0 or k == 7):
			out.append(["wall", -10.5, a, 90.0])
			out.append(["wall", 10.5, a, -90.0])
	for c in [Vector2(-10.5, -10.5), Vector2(10.5, -10.5), Vector2(-10.5, 10.5), Vector2(10.5, 10.5)]:
		out.append(["tower", c.x, c.y, 0.0])
		out.append(["tower_roof", c.x, c.y, 0.0, 3.93])
	out.append_array([
		["keep_base", 0.0, 0.0, 0.0], ["keep_mid", 0.0, 0.0, 0.0, 3.93], ["keep_roof", 0.0, 0.0, 0.0, 5.31],
		["rocks_small", -5.0, -5.5, 0.0], ["rocks_small", 5.0, 5.5, 180.0],
		["log", -5.5, 5.0, 90.0], ["log", 5.5, -5.0, 90.0],
		["flag", -10.5, -3.6, 90.0], ["flag", 10.5, 3.6, -90.0],
	])
	return out
