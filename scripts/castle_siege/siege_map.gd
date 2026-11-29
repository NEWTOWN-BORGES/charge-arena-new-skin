extends RefCounted
## Mapa do Castle Siege em blockout FPS (estilo Kenney Prototype): arena grande e simétrica
## com 3 rotas entre as bases — cima, centro e baixo. Vários níveis ligados por escadas,
## plataformas, torres de blocos empilhados, portas e cobertura variada.
##
## Eixos: X = comprimento (base azul em -X, vermelha em +X), Z = largura. Tudo é
## espelhado em X. Como se vê na vista geral (azul à esquerda, vermelho à direita):
## rota de cima = socalcos (-Z), rota do centro = hub (Z=0), rota de baixo = planalto (+Z).

const NAME := "ARENA"
const HALF := Vector2(60.0, 34.0)
const CASTLE_X := 47.0                 # centro de cada castelo: azul em -X, vermelho em +X
## O chão da área dos castelos: o campo hexagonal de a Cidade Alta (sombria: a Cidade Negra).
const COURT := "cidade"
const COURT_TWIN := "cidade_negra"
const LANES_Z := [-23.5, 0.0, 18.5]    # os três caminhos (cima, centro, baixo)
## O gémeo: o mesmo mapa à meia-noite (como a Cidade Negra do jogo).
const TWIN := {"name": "ARENA NEGRA", "sub": "meia-noite",
	"sky_top": Color("0b1026"), "sky_horizon": Color("2a2f5a"), "ground_bottom": Color("0a0c18"),
	"fog": Color("1a2046"), "fog_density": 0.006, "key": Color("a8b8ff"), "key_energy": 0.55, "key_angle": Vector3(-62, 30, 0),
	"ambient": Color("4a5590"), "ambient_energy": 0.75, "saturation": 1.1, "contrast": 1.08}

## As três rotas dos bots, do lado azul para o vermelho (o vermelho usa-as espelhadas em X):
## cima (socalcos, -Z), centro (hub) e baixo (planalto, +Z).
static func routes() -> Array:
	return [
		[Vector3(-34, 0, -12), Vector3(-27, 0, -23.5), Vector3(-14, 1.2, -23.5), Vector3(0, 2.4, -23.5), Vector3(14, 1.2, -23.5), Vector3(27, 0, -23.5), Vector3(34, 0, -12)],
		[Vector3(-31, 0, 0), Vector3(-12, 0, 1.5), Vector3(12, 0, 1.5), Vector3(31, 0, 0)],
		[Vector3(-34, 0, 12), Vector3(-27, 0, 18), Vector3(-13, 0, 16.6), Vector3(0, 0, 18), Vector3(13, 0, 16.6), Vector3(27, 0, 18), Vector3(34, 0, 12)],
	]

const C_FLOOR := Color("3a3f4a")
const C_PATH := Color("50576a")
const C_PURPLE := Color("8e44c8")
const C_MAGENTA := Color("e0435f")
const C_DARK := Color("454b57")
const C_AMBER := Color("f2a623")
const C_GREEN := Color("49c25a")

## v é o orquestrador (tem tbox, tmesh e wedge).
static func build(v) -> void:
	_floor(v)
	_perimeter(v)
	_paths(v)
	_center_hub(v)
	_mid_lane(v)
	_plateau_lane(v)
	_terraces_lane(v)
	_separators(v)
	_base_courtyards(v)
	_props(v)

# ---------------------------------------------------------------- base

static func _floor(v) -> void:
	v.tbox(Vector3(0, -0.25, 0), Vector3(HALF.x * 2.0, 0.5, HALF.y * 2.0), C_FLOOR)

static func _perimeter(v) -> void:
	var w: float = HALF.x * 2.0 + 2.0
	v.tbox(Vector3(0, 3.0, -HALF.y - 0.5), Vector3(w, 6.0, 1.0), C_PURPLE)
	v.tbox(Vector3(0, 3.0, HALF.y + 0.5), Vector3(w, 6.0, 1.0), C_PURPLE)
	v.tbox(Vector3(-HALF.x - 0.5, 3.0, 0), Vector3(1.0, 6.0, HALF.y * 2.0), C_PURPLE)
	v.tbox(Vector3(HALF.x + 0.5, 3.0, 0), Vector3(1.0, 6.0, HALF.y * 2.0), C_PURPLE)

## Caminhos claros no chão das rotas (só visuais), como os caminhos do Clash Royale.
static func _paths(v) -> void:
	v.tmesh(Vector3(0, 0.01, 0), Vector3(76.0, 0.02, 7.0), C_PATH)
	v.tmesh(Vector3(0, 0.01, 18.5), Vector3(64.0, 0.02, 5.0), C_PATH)
	v.tmesh(Vector3(0, 0.01, -23.5), Vector3(76.0, 0.02, 6.0), C_PATH)

# ---------------------------------------------------------------- rota do centro

## Hub central: plataforma com escadas dos dois lados e um 2º nível no topo.
static func _center_hub(v) -> void:
	blk(v, 0, 0, 12, 12, 0, 1.8, C_MAGENTA, false, false)
	stairs_x(v, 6.0, 0.0, 5.0, 0.0, 1.8, -1.0, C_PURPLE, 4, 0.9, true)
	blk(v, 0, 0, 5, 5, 1.8, 3.6, C_PURPLE, false, false)
	stairs_z(v, 2.5, 0.0, 2.6, 1.8, 1.8, -1.0, C_DARK, 3, 0.9, false)
	stairs_z(v, -2.5, 0.0, 2.6, 1.8, 1.8, 1.0, C_DARK, 3, 0.9, false)
	blk(v, 4.6, 4.6, 1.4, 1.4, 1.8, 3.0, C_AMBER, true)
	blk(v, 4.6, -4.6, 1.4, 1.4, 1.8, 3.0, C_AMBER, true)

static func _mid_lane(v) -> void:
	# Muretes alternados e caixotes: cobertura para avançar aos saltos.
	blk(v, 14.0, -3.0, 1.0, 5.0, 0, 1.3, C_DARK)
	blk(v, 20.0, 3.0, 1.0, 5.0, 0, 1.3, C_DARK)
	blk(v, 25.0, -2.5, 1.0, 4.0, 0, 1.3, C_DARK)
	blk(v, 17.0, 5.0, 1.2, 1.2, 0, 1.2, C_AMBER, true)
	blk(v, 17.3, 5.0, 1.2, 1.2, 1.2, 2.4, C_AMBER, true)
	blk(v, 22.5, -5.2, 1.2, 1.2, 0, 1.2, C_AMBER, true)
	# Muro com porta antes da base: o ponto de estrangulamento da rota do centro.
	blk(v, 28.0, -5.0, 1.2, 4.0, 0, 3.2, C_PURPLE)
	blk(v, 28.0, 5.0, 1.2, 4.0, 0, 3.2, C_PURPLE)
	blk(v, 28.0, 0.0, 1.2, 6.0, 2.4, 3.2, C_PURPLE)

# ---------------------------------------------------------------- rota de baixo (+Z)

## Planalto elevado (flanco alto) com torres de vigia, escadas nas pontas e para o
## caminho ao lado, e uma porta a meio desse caminho.
static func _plateau_lane(v) -> void:
	blk(v, 0, 26.5, 52, 9, 0, 2.4, C_PURPLE, false, false)
	stairs_x(v, 26.0, 26.5, 6.0, 0.0, 2.4, -1.0, C_MAGENTA, 5, 0.9, true)
	stairs_z(v, 22.0, 11.0, 4.0, 0.0, 2.4, 1.0, C_MAGENTA, 5, 0.9, true)
	blk(v, 18.0, 28.0, 2.6, 2.6, 2.4, 5.4, C_DARK)
	blk(v, 18.0, 28.0, 2.6, 2.6, 5.4, 5.8, C_AMBER, true)
	blk(v, 6.0, 24.0, 1.4, 1.4, 2.4, 3.6, C_AMBER, true)
	blk(v, 0, 28.5, 4.0, 1.0, 2.4, 3.6, C_DARK, false, false)
	blk(v, 4.5, 22.4, 5.0, 0.5, 2.4, 3.3, C_DARK)
	blk(v, 20.5, 22.4, 5.0, 0.5, 2.4, 3.3, C_DARK)
	blk(v, 18.0, 17.0, 1.4, 1.4, 0, 3.0, C_DARK)
	blk(v, 4.0, 19.5, 1.2, 1.2, 0, 1.2, C_AMBER, true)
	blk(v, 0, 15.75, 1.0, 1.5, 0, 3.0, C_MAGENTA, false, false)
	blk(v, 0, 20.75, 1.0, 2.5, 0, 3.0, C_MAGENTA, false, false)
	blk(v, 0, 18.0, 1.0, 3.0, 2.4, 3.0, C_MAGENTA, false, false)

# ---------------------------------------------------------------- rota de cima (-Z)

## Socalcos: dois níveis com escadas, um "monte" no meio da rota.
static func _terraces_lane(v) -> void:
	blk(v, 0, -23.5, 44, 12, 0, 1.2, C_MAGENTA, false, false)
	blk(v, 0, -23.5, 20, 7, 1.2, 2.4, C_PURPLE, false, false)
	stairs_x(v, 22.0, -23.5, 8.0, 0.0, 1.2, -1.0, C_PURPLE, 3, 0.9, true)
	stairs_x(v, 10.0, -23.5, 5.0, 1.2, 1.2, -1.0, C_DARK, 3, 0.9, true)
	blk(v, 16.0, -20.0, 3.0, 0.8, 1.2, 2.3, C_DARK)
	blk(v, 16.0, -27.0, 3.0, 0.8, 1.2, 2.3, C_DARK)
	blk(v, 5.0, -25.5, 1.2, 1.2, 2.4, 3.6, C_AMBER, true)
	blk(v, 0, -21.5, 3.0, 0.8, 2.4, 3.5, C_DARK, false, false)
	blk(v, 30.0, -24.0, 1.4, 1.4, 0, 3.0, C_DARK)
	blk(v, 33.0, -19.0, 1.2, 1.2, 0, 1.2, C_AMBER, true)

# ---------------------------------------------------------------- separadores

## Blocos empilhados entre as rotas, com uma passagem aberta ao centro e outra com porta.
static func _separators(v) -> void:
	for zc in [11.0, -11.0]:
		var s: float = signf(zc)
		blk(v, 7.5, zc, 7.0, 8.0, 0, 4.0, C_DARK)
		blk(v, 6.0, zc, 3.0, 4.0, 4.0, 5.5, C_AMBER, true)
		blk(v, 15.0, zc, 8.0, 8.0, 0, 5.0, C_PURPLE)
		blk(v, 16.5, zc + 1.5 * s, 3.0, 3.0, 5.0, 6.5, C_DARK)
		blk(v, 21.0, zc, 4.0, 8.0, 3.0, 4.2, C_MAGENTA)
		blk(v, 27.5, zc, 9.0, 8.0, 0, 3.5, C_MAGENTA)
		blk(v, 29.0, zc, 4.0, 5.0, 3.5, 5.0, C_DARK)

static func _base_courtyards(v) -> void:
	blk(v, 40.0, 16.0, 4.0, 1.0, 0, 1.3, C_DARK)
	blk(v, 40.0, -16.0, 4.0, 1.0, 0, 1.3, C_DARK)
	blk(v, 34.5, 10.5, 1.2, 1.2, 0, 1.2, C_AMBER, true)
	blk(v, 34.5, -10.5, 1.2, 1.2, 0, 1.2, C_AMBER, true)

## Cubos verdes (como os do Kenney) espalhados pelas plataformas.
static func _props(v) -> void:
	blk(v, 10.0, 25.0, 0.6, 0.6, 2.4, 3.0, C_GREEN)
	blk(v, 7.0, -26.0, 0.6, 0.6, 1.2, 1.8, C_GREEN)
	blk(v, 1.2, -1.3, 0.6, 0.6, 3.6, 4.2, C_GREEN, false, false)
	blk(v, 15.5, 0.0, 0.6, 0.6, 0, 0.6, C_GREEN)

# ---------------------------------------------------------------- peças

## Bloco sólido de y0 a y1, espelhado em X (salvo se estiver no eixo ou mirror=false).
static func blk(v, x: float, z: float, sx: float, sz: float, y0: float, y1: float, c: Color, lit: bool = false, mirror: bool = true) -> void:
	var pos := Vector3(x, (y0 + y1) * 0.5, z)
	var size := Vector3(sx, y1 - y0, sz)
	v.tbox(pos, size, c, lit)
	if mirror and absf(x) > 0.01:
		v.tbox(Vector3(-x, pos.y, z), size, c, lit)

## Escada ao longo de X: chega à borda x_edge e os degraus afastam-se no sentido -toward.
## Degraus maciços + cunha de colisão pelos bicos dos degraus (sobe-se a andar).
static func stairs_x(v, x_edge: float, z: float, width: float, y_base: float, rise: float, toward: float, c: Color, steps: int, run: float, mirror: bool) -> void:
	var step_h: float = rise / steps
	for i in range(steps):
		var top: float = y_base + rise - step_h * i
		var cx: float = x_edge - toward * run * (i + 0.5)
		blk(v, cx, z, run, width, 0.0, top, c, false, mirror)
	var a := Vector3(x_edge - toward * run * (steps + 1), y_base, z)
	var b := Vector3(x_edge - toward * run, y_base + rise, z)
	v.wedge(a, b, width, Vector3(0, 0, 1))
	if mirror and absf(x_edge) > 0.01:
		v.wedge(Vector3(-a.x, a.y, a.z), Vector3(-b.x, b.y, b.z), width, Vector3(0, 0, 1))

## Escada ao longo de Z (mesma ideia, espelhada em X se mirror).
static func stairs_z(v, z_edge: float, x: float, width: float, y_base: float, rise: float, toward: float, c: Color, steps: int, run: float, mirror: bool) -> void:
	var step_h: float = rise / steps
	for i in range(steps):
		var top: float = y_base + rise - step_h * i
		var cz: float = z_edge - toward * run * (i + 0.5)
		blk(v, x, cz, width, run, 0.0, top, c, false, mirror)
	var a := Vector3(x, y_base, z_edge - toward * run * (steps + 1))
	var b := Vector3(x, y_base + rise, z_edge - toward * run)
	v.wedge(a, b, width, Vector3(1, 0, 0))
	if mirror and absf(x) > 0.01:
		v.wedge(Vector3(-a.x, a.y, a.z), Vector3(-b.x, b.y, b.z), width, Vector3(1, 0, 0))
