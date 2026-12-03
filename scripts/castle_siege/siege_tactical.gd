extends RefCounted
## Blockout simétrico para testar as três rotas antes da arte definitiva.
## As posições são em metros; as muralhas cinzentas são estrutura permanente.

const NAME := "POSTO TÁTICO"
const HALF := Vector2(100.0, 70.0)
const CASTLE_X := 87.0
const COURT := "cidade"
const COURT_TWIN := "cidade_negra"
const LANES_Z := [-46.0, 0.0, 46.0]
const CHARGE_STATIONS := [Vector3(0, 0, -46), Vector3(0, 0, 0), Vector3(0, 0, 46)]
const TARGET_LANES := [-32.0, 0.0, 32.0]
const TARGET_X := 72.0
const NAV_CELL := 0.25
const TWIN := {"name": "POSTO TÁTICO", "sub": "blockout",
	"sky_top": Color("303943"), "sky_horizon": Color("73818b"), "ground_bottom": Color("333a42"),
	"fog": Color("67727a"), "fog_density": 0.002, "key": Color("e1e6e9"), "key_energy": 0.8,
	"key_angle": Vector3(-62, 30, 0), "ambient": Color("86939b"), "ambient_energy": 0.8,
	"saturation": 0.75, "contrast": 1.05}

# Coberturas reservadas para o sistema de demolição. Nunca selam a única saída.
const COVER_POSITIONS := [
	Vector3(-36, 1.5, -14), Vector3(36, 1.5, -14),
	Vector3(-36, 1.5, 14), Vector3(36, 1.5, 14)
]
const COVER_SIZE := Vector3(1.0, 3.0, 5.0)

static func routes() -> Array:
	return [
		[Vector3(-75, 0, 0), Vector3(-62, 0, -30), Vector3(-48, 0, -46), Vector3(-6, 0, -46), Vector3(6, 0, -46), Vector3(48, 0, -46), Vector3(62, 0, -30), Vector3(75, 0, 0)],
		[Vector3(-75, 0, 0), Vector3(-48, 0, 0), Vector3(-6, 0, 0), Vector3(6, 0, 0), Vector3(48, 0, 0), Vector3(75, 0, 0)],
		[Vector3(-75, 0, 0), Vector3(-62, 0, 30), Vector3(-48, 0, 46), Vector3(-6, 0, 46), Vector3(6, 0, 46), Vector3(48, 0, 46), Vector3(62, 0, 30), Vector3(75, 0, 0)],
	]

static func build(v) -> void:
	var floor_color := Color("555b61")
	var wall_color := Color("858b90")
	var cover_color := Color("60676c")
	v.tbox(Vector3(0, -0.25, 0), Vector3(200, 0.5, 140), floor_color)
	for z in [-70.5, 70.5]:
		v.tbox(Vector3(0, 5, z), Vector3(202, 10, 1), wall_color)
	for x in [-100.5, 100.5]:
		v.tbox(Vector3(x, 5, 0), Vector3(1, 10, 142), wall_color)

	# Três portas no separador central. Anteparas em frente de cada porta
	# interrompem as linhas de tiro de um extremo ao outro.
	for interval in [[-70.0, -49.0], [-43.0, -3.0], [3.0, 43.0], [49.0, 70.0]]:
		var a: float = interval[0]
		var b: float = interval[1]
		v.tbox(Vector3(0, 5, (a + b) * 0.5), Vector3(2, 10, b - a), wall_color)
	for x in [-12.0, 12.0]:
		for z in LANES_Z:
			v.tbox(Vector3(x, 4.5, z), Vector3(2, 9, 13), cover_color)

	# Quatro atravessamentos por separador permitem a mudança de corredor.
	for z in [-22.0, 22.0]:
		for segment in [[-70.0, -55.0], [-45.0, -25.0], [-15.0, 15.0], [25.0, 45.0], [55.0, 70.0]]:
			var a: float = segment[0]
			var b: float = segment[1]
			v.tbox(Vector3((a + b) * 0.5, 4, z), Vector3(b - a, 8, 2), wall_color)

	# Cobertura lateral e acessos junto de cada fortaleza.
	for side in [-1.0, 1.0]:
		v.tbox(Vector3(side * 69, 4, 0), Vector3(2, 8, 12), wall_color)
		for z in [-35.0, 35.0]:
			v.tbox(Vector3(side * 48, 2, z), Vector3(8, 4, 2), cover_color)
		# Plataforma baixa e uma rampa, com espaços livres de ambos os lados.
		var x: float = side * 32.0
		v.tbox(Vector3(x, 0.8, 34), Vector3(8, 1.6, 6), cover_color)
		v.wedge(Vector3(x - side * 9.0, 0, 34), Vector3(x - side * 4.0, 1.6, 34), 4.0, Vector3(0, 0, 1))
