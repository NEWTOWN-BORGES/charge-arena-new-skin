extends RefCounted
## Castelo do Castle Siege, empilhado com os tijolos reais do jogo (individuais, 3 vidas,
## desenhados e colididos em lote pelo BrickField).
## Muralha de 2 tijolos de espessura com ameias, quatro torres de canto, portão entre duas
## torres salientes, torre de menagem ao fundo (com 2º andar), corredor central até ao portão,
## duas salas de cada lado e duas escadas de tijolos que sobem à varanda do 2º andar da torre
## de menagem (ala de nascimento: a equipa nasce lá dentro, no rés-do-chão).
##
## Grelha local: u = profundidade (0 = fundo, 19 = frente das torres do portão),
## v = largura (0..19), y = fiada. A frente aponta para o campo.

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const BrickField = preload("res://scripts/castle_siege/brick_field.gd")

const W := 20           # largura (v)
const D := 20           # profundidade (u)
const WALL_TOP := 3     # última fiada da muralha (4 fiadas, ~3,6 m)
# A porta da torre de menagem (rés-do-chão).
const DOOR_U := 6
const DOOR_V0 := 9
const DOOR_V1 := 10
const DOOR_TOP := 2

## view é o orquestrador (contexto do Robots.brick e dono do ramp()).
static func build(view, team: int, center: Vector3, facing: float, color: Color) -> BrickField:
	var c: Dictionary = {}
	# 1. Muralha: anel de 2 tijolos de espessura.
	_ring(c, 0, 17, 0, W - 1, 0, WALL_TOP, 2)
	# 2. Portão na muralha da frente.
	_carve(c, 16, 17, 8, 11, 0, 2)
	# 3. Torres de canto (4x4), mais altas que a muralha, com ameias.
	for t in [Vector2i(0, 0), Vector2i(0, W - 4), Vector2i(14, 0), Vector2i(14, W - 4)]:
		_ring(c, t.x, t.x + 3, t.y, t.y + 3, 0, 6, 1)
		_battlements(c, t.x, t.x + 3, t.y, t.y + 3, 7)
	# 4. Ameias da muralha: tijolos alternados na borda exterior, fora das torres.
	for u in range(18):
		for v in range(W):
			var outer: bool = u == 0 or u == 17 or v == 0 or v == W - 1
			if outer and (u + v) % 2 == 0 and not _in_tower(u, v):
				c[Vector3i(u, WALL_TOP + 1, v)] = true
	# 5. Torres do portão, salientes da muralha.
	for v0 in [5, 12]:
		_ring(c, 16, 19, v0, v0 + 2, 0, 5, 1)
		_battlements(c, 16, 19, v0, v0 + 2, 6)
	# 6. Torre de menagem (ala de nascimento), com 2º andar.
	_ring(c, 2, 6, 6, 13, 0, 6, 1)
	_fill(c, 3, 5, 7, 12, 3, 3)          # laje do 2º andar
	_carve(c, DOOR_U, DOOR_U, DOOR_V0, DOOR_V1, 0, DOOR_TOP)   # porta do rés-do-chão
	_carve(c, 6, 6, 8, 11, 4, 5)         # abertura para a varanda
	_battlements(c, 2, 6, 6, 13, 7)
	# 7. Varanda à frente da torre, no 2º andar, com parapeito ao centro.
	_fill(c, 7, 8, 8, 11, 3, 3)
	_fill(c, 8, 8, 9, 10, 4, 4)
	# 8. Duas escadas de tijolos que sobem até à varanda.
	for k in range(4):
		_fill(c, 7, 8, 4 + k, 4 + k, 0, k)
		_fill(c, 7, 8, 15 - k, 15 - k, 0, k)
	# 9. Duas salas de cada lado do corredor, cada uma com porta para o corredor.
	for side in [[3, 7, 7], [12, 16, 12]]:
		var v0: int = side[0]
		var v1: int = side[1]
		var door_v: int = side[2]
		_ring(c, 9, 12, v0, v1, 0, 2, 1)
		_ring(c, 12, 15, v0, v1, 0, 2, 1)
		_carve(c, 10, 11, door_v, door_v, 0, 2)
		_carve(c, 13, 14, door_v, door_v, 0, 2)

	if view.get("map_id") == "nexus":
		# Três saídas deslocadas: quem olha pela porta exterior vê uma antepara.
		# A wider muster room leaves space for three robots to pass each other.
		_carve(c, 2, 15, 2, 17, 0, 2)
		for edge in [0, 18]:
			_carve(c, 3, 8, edge, edge + 1, 0, 2)
		_carve(c, 16, 19, 7, 12, 0, 2)
		_fill(c, 10, 10, 8, 11, 0, 2)
		for pillar in [5, 14]:
			_fill(c, 2, 2, pillar, pillar, 0, 2)

	# Um tijolo real por célula, agrupados em blocos de 4×4 colunas para o desenho em lote.
	var by: float = Config.BRICK_SIZE.y
	var field: BrickField = BrickField.new()
	field.name = "CasteloAzul" if team == Config.TEAM_BLUE else "CasteloVermelho"
	view.add_child(field)
	for cell in c:
		var group := Vector2i(cell.x / Config.BRICK_CHUNK, cell.z / Config.BRICK_CHUNK)
		var i := field.add_brick(_pos(center, facing, float(cell.x), (float(cell.y) + 0.5) * by, float(cell.z)), group)
		# Fusíveis por ordem: portão, alas dianteiras e andar superior da torre de menagem.
		if cell.x >= 16 and cell.z >= 5 and cell.z <= 14:
			field.sections[0].append(i)
		elif cell.x >= 14 and (cell.z < 5 or cell.z > 14):
			field.sections[1].append(i)
		elif cell.x >= 2 and cell.x <= 8 and cell.z >= 6 and cell.z <= 13 and cell.y >= 3:
			field.sections[2].append(i)
	field.center = center
	field.front = Vector3(facing, 0, 0)
	field.gate = gate_point(center, facing)
	field.door_point = door_point(center, facing)
	field.build(view, team, color)

	# Rampas de colisão pelos bicos dos degraus: as escadas sobem-se a andar.
	if view.get("map_id") == "nexus":
		return field
	var top: float = 4.0 * by
	var width: float = 2.0 * Config.BRICK_SIZE.x
	view.ramp(_pos(center, facing, 7.5, 0.0, 2.5), _pos(center, facing, 7.5, top, 6.5), width)
	view.ramp(_pos(center, facing, 7.5, 0.0, 16.5), _pos(center, facing, 7.5, top, 12.5), width)
	return field

## O portão (à frente, ao meio): as reconstruções começam por aqui.
static func gate_point(center: Vector3, facing: float) -> Vector3:
	return _pos(center, facing, 17.0, 0.0, 9.5)

## Onde a equipa nasce: no meio da torre de menagem, no rés-do-chão. Cada robô da equipa tem o
## seu lugar (slot 0 ao meio, 1 e 2 dos lados; no 5 contra 5, 3 e 4 um passo atrás).
const SPAWN_SPOTS := [Vector2(4.0, 0.0), Vector2(4.0, -1.3), Vector2(4.0, 1.3), Vector2(2.6, -0.65), Vector2(2.6, 0.65)]
static func spawn_point(center: Vector3, facing: float, slot: int = 0) -> Vector3:
	var spot: Vector2 = SPAWN_SPOTS[clampi(slot, 0, SPAWN_SPOTS.size() - 1)]
	return _pos(center, facing, spot.x, 0.05, 9.5 + spot.y)

## O chão do castelo (com as torres do portão), de -1 m a 30 m de altura: onde fica a barreira
## que a equipa contrária não atravessa e onde a própria equipa não leva dano.
static func footprint(center: Vector3, facing: float) -> AABB:
	var a: Vector3 = _pos(center, facing, -0.5, 0.0, -0.5)
	var b: Vector3 = _pos(center, facing, float(D) - 0.5, 0.0, float(W) - 0.5)
	var lo := Vector3(minf(a.x, b.x), -1.0, minf(a.z, b.z))
	var hi := Vector3(maxf(a.x, b.x), 30.0, maxf(a.z, b.z))
	return AABB(lo, hi - lo)

## A porta da torre de menagem (o meio dela, à altura do peito).
static func door_point(center: Vector3, facing: float) -> Vector3:
	return _pos(center, facing, float(DOOR_U), 1.3, (DOOR_V0 + DOOR_V1) * 0.5)

## Posição no mundo de um ponto da grelha (u, v em células; y em metros).
static func _pos(center: Vector3, facing: float, u: float, y: float, v: float) -> Vector3:
	var bx: float = Config.BRICK_SIZE.x
	var bz: float = Config.BRICK_SIZE.z
	return center + Vector3((u - (D - 1) * 0.5) * bx * facing, y, (v - (W - 1) * 0.5) * bz)

static func _fill(c: Dictionary, u0: int, u1: int, v0: int, v1: int, y0: int, y1: int) -> void:
	for u in range(u0, u1 + 1):
		for v in range(v0, v1 + 1):
			for y in range(y0, y1 + 1):
				c[Vector3i(u, y, v)] = true

static func _carve(c: Dictionary, u0: int, u1: int, v0: int, v1: int, y0: int, y1: int) -> void:
	for u in range(u0, u1 + 1):
		for v in range(v0, v1 + 1):
			for y in range(y0, y1 + 1):
				c.erase(Vector3i(u, y, v))

## Paredes de espessura t à volta do retângulo u0..u1 × v0..v1.
static func _ring(c: Dictionary, u0: int, u1: int, v0: int, v1: int, y0: int, y1: int, t: int) -> void:
	for u in range(u0, u1 + 1):
		for v in range(v0, v1 + 1):
			if u < u0 + t or u > u1 - t or v < v0 + t or v > v1 - t:
				for y in range(y0, y1 + 1):
					c[Vector3i(u, y, v)] = true

## Ameias: tijolos alternados no perímetro, na fiada y.
static func _battlements(c: Dictionary, u0: int, u1: int, v0: int, v1: int, y: int) -> void:
	for u in range(u0, u1 + 1):
		for v in range(v0, v1 + 1):
			if (u == u0 or u == u1 or v == v0 or v == v1) and (u + v) % 2 == 0:
				c[Vector3i(u, y, v)] = true

static func _in_tower(u: int, v: int) -> bool:
	var corner_u: bool = u <= 3 or (u >= 14 and u <= 17)
	var corner_v: bool = v <= 3 or v >= W - 4
	var gate_u: bool = u >= 16
	var gate_v: bool = (v >= 5 and v <= 7) or (v >= 12 and v <= 14)
	return (corner_u and corner_v) or (gate_u and gate_v)
