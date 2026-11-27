extends RefCounted
## Constrói uma fortaleza de dois andares empilhando os tijolos reais do jogo.
## Rés-do-chão: muralha com portão à frente, corredor central, uma sala de cada lado e a
## ala de nascimento ao fundo. Uma escada de tijolos sobe até ao 2º andar, que tem a laje,
## a muralha à volta e uma varanda aberta sobre o portão. Cada tijolo é individual (3 vidas).

const Config = preload("res://scripts/castle_siege/siege_config.gd")
const Brick = preload("res://scripts/castle_siege/brick.gd")

static func build(view: Node3D, team: int, origin: Vector3, facing: float, color: Color) -> Array:
	var cells: Dictionary = {}
	var W: int = Config.FORT_W
	var D: int = Config.FORT_D
	var H: int = Config.FORT_H
	var T: int = Config.FORT_WALL_THICK
	var g0: int = Config.FORT_GROUND_TOP          # topo do rés-do-chão (2)
	var slab: int = g0 + 1                         # laje do 2º andar (3)
	var gate_lo: int = W / 2 - Config.FORT_GATE_WIDTH / 2
	var gate_hi: int = gate_lo + Config.FORT_GATE_WIDTH - 1
	var doorway: int = D / 2

	# 1. Muralha perimetral (T de espessura), todas as fiadas, com portão (rés-do-chão à
	#    frente) e varanda aberta (frente do 2º andar).
	for gy in range(H):
		for gx in range(W):
			for gz in range(D):
				if not (gx < T or gx >= W - T or gz < T or gz >= D - T):
					continue
				var is_gate: bool = gz < T and gx >= gate_lo and gx <= gate_hi and gy <= g0 - 1
				var is_balcony: bool = gz < T and gx >= T and gx < W - T and (gy == slab or gy == slab + 1)
				if not is_gate and not is_balcony:
					cells[Vector3i(gx, gy, gz)] = true

	# 2. Laje do 2º andar: chão interior onde se anda lá em cima (inclui a varanda à frente).
	for gx in range(T, W - T):
		for gz in range(T, D - T):
			cells[Vector3i(gx, slab, gz)] = true

	# 3. Divisórias do rés-do-chão: corredor ao centro, uma sala de cada lado (com porta)
	#    e a ala de nascimento aberta ao fundo.
	var left_wall: int = W / 2 - 2
	var right_wall: int = W / 2 + 1
	for gy in range(g0):
		for gz in range(T, D - T):
			if gz == doorway:
				continue
			cells[Vector3i(left_wall, gy, gz)] = true
			cells[Vector3i(right_wall, gy, gz)] = true

	# 4. Escada de tijolos: sobe junto à muralha direita, do fundo para a frente, até à laje.
	var stair_x: int = W - T - 1
	for i in range(slab + 1):
		var sgz: int = (D - T - 1) - i
		for yy in range(i + 1):
			cells[Vector3i(stair_x, yy, sgz)] = true

	# 5. Guarda da varanda: um parapeito baixo à frente do 2º andar, sobre o portão.
	for gx in range(T, W - T):
		cells[Vector3i(gx, slab + 1, T)] = true

	# Instanciar um tijolo real por célula.
	var bx: float = Config.BRICK_SIZE.x
	var by: float = Config.BRICK_SIZE.y
	var bz: float = Config.BRICK_SIZE.z
	var bricks: Array = []
	for cell in cells:
		var gx: int = cell.x
		var gy: int = cell.y
		var gz: int = cell.z
		var local := Vector3(
			(gx - (W - 1) * 0.5) * bx,
			(gy + 0.5) * by,
			facing * (((D - 1) * 0.5) - gz) * bz)
		var b: Brick = Brick.new()
		b.position = origin + local
		view.add_child(b)
		b.setup(view, team, color, true)
		bricks.append(b)
	return bricks
