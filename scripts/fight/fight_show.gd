extends Node3D
## Os efeitos grandes da LUTA, estudados fotograma a fotograma nos vídeos de referência:
##  - os relâmpagos que nascem com metros de largura e num instante são um fio; as coroas deles e a corda de raios de uma corrida;
##  - as imagens de impacto: a arena desaparece uns fotogramas e ficam as silhuetas numa página de BD; e o vazio antes do golpe final;
##  - o crescente dos golpes pesados, com a cabeça a correr e a faixa escura por dentro; as quatro ondas em X com as rochas em brasa;
##  - o feixe de bandas duras com o aviso, a elipse e a fita à volta; a coluna de fogo; a imagem que se parte como vidro;
##  - o vórtice que é engolido braço a braço e rebenta com uma estrela preta.
## O impacto usa luz aditiva. Os grandes efeitos mantêm o contorno de banda desenhada. Uma malha por efeito.

const Steel = preload("res://scripts/fight/fight_steel.gd")
const SHADERS := {
	"impacto": preload("res://shaders/fight_impacto.gdshader"),
	"raio": preload("res://shaders/fight_raio.gdshader"), "lua": preload("res://shaders/fight_lua.gdshader"),
	"feixe": preload("res://shaders/fight_feixe.gdshader"), "coluna": preload("res://shaders/fight_coluna.gdshader"),
	"rochas": preload("res://shaders/fight_rochas.gdshader"), "estrela": preload("res://shaders/fight_estrela.gdshader"),
	"vortice": preload("res://shaders/fight_vortice.gdshader"),
}
const PAGE := preload("res://shaders/fight_pagina.gdshader")
const GLASS := preload("res://shaders/fight_vidro.gdshader")
const POOL := {"impacto": 5, "raio": 5, "lua": 8, "feixe": 3, "coluna": 2, "rochas": 2, "estrela": 5, "vortice": 2}
const STAGE := 1 << 18                 # a camada do que se vê nas imagens de impacto: os lutadores e estes efeitos
const EVERY := 0xFFFFF
const BOLTS := 14                      # raios por conjunto
const ROCKS := 60
const REST := 1.05                     # no mínimo isto entre duas sequências de imagens de impacto: nunca mais de um par de clarões por segundo
const INK := Color("150f22")
const PAPER := Color("fdf1d6")
const NIGHT := Color("0b0716")

static var _meshes := {}

var game
var _pool := {}                        # género -> [{node, mat, t, life, step, mm}]
var _next := {}
var _page: MeshInstance3D
var _page_mat: ShaderMaterial
var _pages: Array = []                 # as imagens que faltam: {t, fundo, risco, quantos, perto, corpos}
var _page_t := 0.0
var _page_on := false
var _page_rest := 0.0
var _page_new := false                 # abriu-se neste fotograma: vê-se sempre pelo menos um
var _spot := Vector3.ZERO              # para onde apontam os riscos
var _plated: Array = []                # quem está pintado de uma cor só
var _lens: SubViewport                 # a máquina que tira a fotografia para a imagem partida
var _lens_eye: Camera3D
var _glass: MeshInstance3D
var _glass_mat: ShaderMaterial
var _broke := ""                       # "", foto, partida, cai
var _broke_t := 0.0
var _cut: Array = []                   # [quem corta, quem fica na fotografia]
var _were: Array = []                  # as camadas de cada peça deles antes do corte: [peça, camadas]
var _warming := 0.0                    # quanto falta para acabar o aquecimento
var _dice := RandomNumberGenerator.new()

func _ready() -> void:
	name = "Espetaculo"
	_dice.randomize()
	for kind: String in POOL:
		_pool[kind] = []
		_next[kind] = 0
		var slots := 3 if kind == "impacto" and game.quality_level < 2 else int(POOL[kind])
		for k in slots:
			_pool[kind].append(_piece(kind))
	_page = MeshInstance3D.new()
	_page.name = "Pagina"
	_page.mesh = QuadMesh.new()
	_page_mat = ShaderMaterial.new()
	_page_mat.shader = PAGE
	_page.material_override = _page_mat
	_page.layers = STAGE
	_page.custom_aabb = AABB(Vector3(-500, -500, -500), Vector3(1000, 1000, 1000))
	_page.visible = false
	add_child(_page)

func _piece(kind: String) -> Dictionary:
	var mat := ShaderMaterial.new()
	mat.shader = SHADERS[kind]
	var node: GeometryInstance3D
	var mm: MultiMesh = null
	if kind in ["raio", "rochas"]:
		mm = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _mesh(kind)
		mm.instance_count = BOLTS if kind == "raio" else ROCKS
		node = MultiMeshInstance3D.new()
		node.multimesh = mm
	else:
		node = MeshInstance3D.new()
		node.mesh = _mesh("impacto_leve" if kind == "impacto" and game.quality_level < 2 else kind)
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-60, -60, -60), Vector3(120, 120, 120))
	node.layers = 1 if kind == "impacto" else 1 | STAGE
	if kind == "estrela":
		mat.render_priority = 6
	node.visible = false
	add_child(node)
	return {"node": node, "mat": mat, "mm": mm, "t": 0.0, "life": 0.0, "step": Callable(), "on": false, "turn": 0}

## Uma de cada, do tamanho de um grão, no primeiro fotograma: o telemóvel compila agora os sombreadores e não a meio de um golpe.
func warm() -> void:
	var tones := [Color.WHITE, Color("9df1ff"), Color("2bb4ff"), Color("4148ff")]
	var at := Vector3(0, 0.4, -1.0)
	contact(at, Vector3.FORWARD, Color.WHITE, 0.01, false)
	thunder([at], tones, 0.01, 0.05)
	moon(at, Vector3.RIGHT, Vector3.FORWARD, 0.01, tones, {"vida": 0.05})
	column(at, 0.01, 0.02, tones, 0.05)
	ray(at, at + Vector3(0.02, 0, 0), tones, 0.01, 0.05)
	rocks(at, [Vector3.FORWARD], 0.5, tones, {"vida": 0.05, "tamanho": 0.01})
	vortex(at, 0.01, tones, 0.05)
	star(at, 0.01, Color.WHITE, Color.WHITE, 0.05)
	_page_mat.set_shader_parameter("tamanho", 0.001)
	_page.visible = true
	ready_glass()
	_glass.mesh = QuadMesh.new()
	(_glass.mesh as QuadMesh).size = Vector2(0.002, 0.002)
	_glass.visible = true
	_warming = 0.12

func _cool() -> void:
	_warming = 0.0
	_page_mat.set_shader_parameter("tamanho", 1.0)
	_page.visible = _page_on
	if _broke == "":
		_mend()

func clear() -> void:
	_cool()
	for kind: String in _pool:
		for p in _pool[kind]:
			_stop(p)
	_pages.clear()
	_close_page()
	_page_rest = 0.0
	_mend()

func _stop(p: Dictionary) -> void:
	p.on = false
	p.node.visible = false
	p.step = Callable()

func _take(kind: String, life: float, step := Callable()) -> Dictionary:
	var p: Dictionary = _pool[kind][_next[kind]]
	_next[kind] = (int(_next[kind]) + 1) % _pool[kind].size()
	p.t = 0.0
	p.life = life
	p.step = step
	p.on = true
	p.turn += 1                          # de quem é agora: quem a usou antes já não lhe mexe
	p.node.visible = true
	p.mat.set_shader_parameter("idade", 0.0)
	p.mat.set_shader_parameter("vida", life)
	return p

static func _paint(p: Dictionary, names: Array, tones: Array) -> void:
	for k in names.size():
		p.mat.set_shader_parameter(names[k], tones[mini(k, tones.size() - 1)])

func tick(dt: float, real: float) -> void:
	# Com o mundo parado num golpe, os efeitos ainda andam, devagarinho.
	var step := maxf(dt, real * 0.30)
	for kind: String in _pool:
		for p in _pool[kind]:
			if not p.on:
				continue
			p.t += step
			if p.t >= p.life:
				_stop(p)
				continue
			p.mat.set_shader_parameter("idade", p.t)
			if p.step.is_valid():
				p.step.call(p, p.t / p.life, step)
	if _warming > 0.0:
		_warming -= real
		if _warming <= 0.0:
			_cool()
	_page_rest = maxf(_page_rest - real, 0.0)
	if _page_on and _page_new:
		_page_new = false                # abriu-se agora: ainda não se viu
	elif _page_on:
		_page_t -= real
		if _page_t < 0.008:              # falta menos de meio fotograma
			if _pages.is_empty():
				_close_page()
			else:
				_open_page(_pages.pop_front())
				_page_new = false
	if _broke != "":
		_breaking(real)

## Faíscas e reflexo partilham a batida. A lâmina já traz o seu próprio crescente.
func contact(at: Vector3, way: Vector3, tone: Color, size: float, blade: bool) -> void:
	var p := _take("impacto", 0.30 if size > 1.0 else 0.22)
	p.node.position = at
	var strength := clampf(size, 0.0, 1.6)
	var colour := tone.lerp(Color.WHITE, 0.12)
	p.mat.set_shader_parameter("tom", colour)
	p.mat.set_shader_parameter("tamanho", minf(size, 1.6) * (0.75 if blade else 1.0))
	p.mat.set_shader_parameter("energia", strength * (0.52 if blade else 0.96))
	p.mat.set_shader_parameter("rumo", way)
	p.mat.set_shader_parameter("fase", _dice.randf_range(-1.0, 1.0))
	p.mat.set_shader_parameter("chao", (1.0 - smoothstep(0.45, 2.8, at.y)) * minf(strength, 1.0))

# ---- as malhas

static func _mesh(kind: String) -> ArrayMesh:
	if _meshes.has(kind):
		return _meshes[kind]
	var b := {"v": PackedVector3Array(), "n": PackedVector3Array(), "uv": PackedVector2Array(), "uv2": PackedVector2Array(), "c": PackedColorArray(), "i": PackedInt32Array()}
	match kind:
		"impacto", "impacto_leve":
			_quad(b, Vector2.ZERO)
			for k in 2:
				_strip(b, 12 if kind == "impacto_leve" else 21, Vector2(k + 1, 0), false)
			for k in (5 if kind == "impacto_leve" else 10):
				_strip(b, 2, Vector2(3, k), false)
		"raio":
			_strip(b, 14, Vector2(0, 14), true)
			for k in 3:
				_strip(b, 5, Vector2(k + 1, 5), true)
			_band(b, 24, 1, Vector2(8, 0))
			for k in 9:
				_strip(b, 1, Vector2(9, k), false)
		"lua":
			_band(b, 48, 4, Vector2.ZERO)
		"feixe":
			_strip(b, 40, Vector2(0, 0), false)
			for k in 2:
				_strip(b, 56, Vector2(k + 1, 0), false)
			for k in 2:
				_strip(b, 30, Vector2(k + 3, 0), false)
			for k in 9:
				_strip(b, 3, Vector2(5, k), false)
			for k in 9:
				_strip(b, 1, Vector2(6, k), false)
		"coluna":
			_band(b, 28, 7, Vector2(0, 0))
			for k in 2:
				_band(b, 40, 1, Vector2(1, k))
			for k in 24:
				_quad(b, Vector2(2, k))
		"vortice":
			_band(b, 56, 5, Vector2.ZERO)
			for k in b.v.size():
				var uv: Vector2 = b.uv[k]
				b.v[k] = Vector3(cos(uv.x * TAU), 0, sin(uv.x * TAU)) * uv.y
		"rochas":
			_rock(b)
		"estrela":
			_quad(b, Vector2.ZERO)
			for k in 4:
				b.v[k] = Vector3(b.uv[k].x, b.uv[k].y, 0) * 0.5
				b.uv[k] = b.uv[k] * 0.5 + Vector2(0.5, 0.5)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = b.v
	data[Mesh.ARRAY_NORMAL] = b.n
	data[Mesh.ARRAY_TEX_UV] = b.uv
	data[Mesh.ARRAY_TEX_UV2] = b.uv2
	data[Mesh.ARRAY_COLOR] = b.c
	data[Mesh.ARRAY_INDEX] = b.i
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	_meshes[kind] = out
	return out

static func _dot(b: Dictionary, uv: Vector2, uv2: Vector2, at := Vector3.ZERO, normal := Vector3.UP, tint := Color.WHITE) -> void:
	b.v.append(at)
	b.n.append(normal)
	b.uv.append(uv)
	b.uv2.append(uv2)
	b.c.append(tint)

## Uma fita de `many` troços: UV.x = o nó (`nodes`) ou de 0 a 1; UV.y = de que lado (-1 ou 1).
static func _strip(b: Dictionary, many: int, tag: Vector2, nodes: bool) -> void:
	var from: int = b.v.size()
	for k in many + 1:
		for s in [-1.0, 1.0]:
			_dot(b, Vector2(k if nodes else float(k) / many, s), tag)
	for k in many:
		for q in [0, 1, 3, 0, 3, 2]:
			b.i.append(from + k * 2 + q)

## Uma grelha de `round_` por `rows`: UV de 0 a 1 nos dois sentidos.
static func _band(b: Dictionary, round_: int, rows: int, tag: Vector2) -> void:
	var from: int = b.v.size()
	for k in round_ + 1:
		for r in rows + 1:
			_dot(b, Vector2(float(k) / round_, float(r) / rows), tag)
	for k in round_:
		for r in rows:
			var a := from + k * (rows + 1) + r
			for q in [a, a + 1, a + rows + 2, a, a + rows + 2, a + rows + 1]:
				b.i.append(q)

static func _quad(b: Dictionary, tag: Vector2) -> void:
	var from: int = b.v.size()
	for c in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_dot(b, c, tag)
	for q in [0, 1, 2, 0, 2, 3]:
		b.i.append(from + q)

## Uma pedra angulosa de cinco lados, e a tira da linha em brasa que lhe passa ao pé (ao comprido do Z).
static func _rock(b: Dictionary) -> void:
	var dice := RandomNumberGenerator.new()
	dice.seed = 9
	var low := []
	var mid := []
	for k in 5:
		var a := TAU * (k + dice.randf_range(-0.2, 0.2)) / 5.0
		low.append(Vector3(cos(a), 0, sin(a)) * dice.randf_range(0.42, 0.56))
		mid.append(Vector3(cos(a + 0.25), 0, sin(a + 0.25)) * dice.randf_range(0.24, 0.40) + Vector3(0, dice.randf_range(0.45, 0.70), 0))
	var tip := Vector3(0.10, 1.08, -0.06)
	for k in 5:
		var j := (k + 1) % 5
		for tri in [[low[k], mid[k], low[j]], [low[j], mid[k], mid[j]], [mid[k], tip, mid[j]]]:
			var normal: Vector3 = (tri[2] - tri[0]).cross(tri[1] - tri[0]).normalized()
			if normal.dot((tri[0] + tri[1] + tri[2]) / 3.0 - Vector3(0, 0.45, 0)) < 0.0:
				normal = -normal
				tri = [tri[0], tri[2], tri[1]]
			for p: Vector3 in tri:
				b.i.append(b.v.size())
				_dot(b, Vector2(p.y, 0), Vector2.ZERO, p, normal)
	var from: int = b.v.size()
	for c in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		_dot(b, Vector2(0, 1), Vector2.ZERO, Vector3(c.x * 0.20, 0.035, c.y * 0.52))
	for q in [0, 1, 2, 0, 2, 3]:
		b.i.append(from + q)

# ---- 1. os relâmpagos

## Um relâmpago em cada sítio; `delays` diz quando cai cada um.
func thunder(spots: Array, tones: Array, wide := 1.4, life := 0.52, delays := []) -> void:
	var last := 0.0
	for d: float in delays:
		last = maxf(last, d)
	var p := _take("raio", life + last)
	_paint(p, ["miolo", "corpo", "fundo"], [tones[0], tones[2], (tones[3] as Color).darkened(0.62)])
	var many := mini(spots.size(), BOLTS)
	p.mm.visible_instance_count = many
	for k in many:
		var up := Vector3(_dice.randf_range(-1.7, 1.7), 10.5, _dice.randf_range(-1.7, 1.7))
		p.mm.set_instance_transform(k, Transform3D(Vector3(wide * _dice.randf_range(0.85, 1.15), 1.15, 1.0), up, Vector3.ZERO, spots[k]))
		p.mm.set_instance_custom_data(k, Color(_dice.randf(), delays[k] if k < delays.size() else 0.0, life, 0.0))
	for k in many:
		if k >= delays.size() or delays[k] <= 0.0:
			game.fx.glow(spots[k] + Vector3(0, 0.5, 0), tones[2], 2.0 * wide, 0.20, 1.3)

## Um só, com o chão a estalar.
func bolt(at: Vector3, tones: Array, wide := 1.4) -> void:
	thunder([at], tones, wide)
	game.look.mark(at, wide * 3.0, game.look.Light.Mark.WEB, tones[2], 0.6, -1.0, 10.0)
	game.fx.sparks(at + Vector3(0, 0.2, 0), tones[1], 12, 7.0, 0.08, 0.4, Vector3.UP, 75.0, -8.0)
	game.quake(at, 0.5)

## As coroas da tempestade: cai no centro, depois em roda, depois mais longe; cada coroa toda no mesmo instante.
func storm(center: Vector3, crowns: Array, tones: Array, wide := 1.5) -> void:
	thunder([center], tones, wide * 1.5, 0.62)
	var spots := []
	var delays := []
	for crown: Dictionary in crowns:
		for at: Vector3 in crown.sitios:
			spots.append(at)
			delays.append(crown.quando)
	thunder(spots, tones, wide, 0.50, delays)

## Uma corda de raios entrançados entre dois sítios.
func rope(a: Vector3, b: Vector3, tones: Array, wide := 0.55, life := 0.36, strands := 3) -> void:
	var p := _take("raio", life)
	_paint(p, ["miolo", "corpo", "fundo"], [tones[0], tones[2], (tones[3] as Color).darkened(0.62)])
	p.mm.visible_instance_count = strands
	for k in strands:
		var braid := Vector3(0.20 * wide / 0.55, maxf(a.distance_to(b) * 0.28, 0.6), TAU * k / strands)
		p.mm.set_instance_transform(k, Transform3D(Vector3(wide * (1.0 if k == 0 else 0.62), 0.42, 0.0), a - b, braid, b))
		p.mm.set_instance_custom_data(k, Color(_dice.randf(), 0.0, life * (1.0 - 0.12 * k), 0.0))

# ---- 2. as imagens de impacto e o vazio

## Mostra estas imagens, uma a seguir à outra; `at` é onde foi o golpe. Diz se as mostrou.
func pages(list: Array, at: Vector3, force := false) -> bool:
	if _broke != "" or (_page_rest > 0.0 and not force):
		return false
	_spot = at
	_pages = list.duplicate()
	_page_rest = REST
	_open_page(_pages.pop_front())
	return true

## O golpe que fecha uma ultimate ou uma ronda: uma pose única, sem piscar do branco ao preto.
func blow(att, vic, at: Vector3, tone: Color) -> bool:
	var deep := Color.from_hsv(tone.h, minf(tone.s + 0.2, 0.9), 0.42)
	var both := {att: [INK, tone.lightened(0.25)], vic: [deep, PAPER]}
	return pages([{"t": 0.09, "fundo": PAPER.darkened(0.20), "risco": INK, "quantos": 0.40, "perto": 0.25, "corpos": both}], at)

## O vazio antes do golpe: a arena e os efeitos somem-se e ficam os corpos no escuro, com a luz só de um lado.
func hole(seconds: float, att, vic) -> void:
	if _broke != "" or _page_rest > 0.0:
		return
	var rims := {}
	for f in [att, vic]:
		if f != null and is_instance_valid(f):
			rims[f] = [Color("050308"), Color.from_hsv(f.shot.h, f.shot.s * 0.8, 1.0)]
	# Não é preto: é a cor de quem bate, tão funda que os corpos se recortam nela.
	var hue: float = att.shot.h if att != null else 0.7
	var night := Color.from_hsv(0.955 if hue > 0.03 and hue < 0.20 else hue, 0.85, 0.27)      # o laranja e o amarelo, tão fundos, davam castanho
	_spot = vic.chest() if vic != null else Vector3.ZERO
	_pages.clear()
	_open_page({"t": seconds, "fundo": night, "risco": night.darkened(0.45), "quantos": 0.34, "perto": 0.42, "corpos": rims})
	game.eye.pop(4.5)

func _open_page(page: Dictionary) -> void:
	if _warming > 0.0:
		_cool()
	_page_on = true
	_page_new = true
	_page_t = float(page.t)
	var cam: Camera3D = game.camera
	var screen: Vector2 = get_viewport().get_visible_rect().size
	var focus := Vector2(0.5, 0.5)
	if not cam.is_position_behind(_spot):
		focus = (cam.unproject_position(_spot) / screen).clamp(Vector2(-0.2, -0.2), Vector2(1.2, 1.2))
	for name_: String in ["fundo", "risco", "quantos", "perto"]:
		_page_mat.set_shader_parameter(name_, page[name_])
	_page_mat.set_shader_parameter("foco", focus)
	_page_mat.set_shader_parameter("aspeto", screen.x / maxf(screen.y, 1.0))
	_page_mat.set_shader_parameter("semente", _dice.randf() * 50.0)
	_page.visible = true
	cam.cull_mask = STAGE
	_unplate()
	for f in page.get("corpos", {}):
		if f != null and is_instance_valid(f):
			f.plate(page.corpos[f][0], page.corpos[f][1], true)
			_plated.append(f)

func _unplate() -> void:
	for f in _plated:
		if is_instance_valid(f):
			f.plate(Color.BLACK, Color.WHITE, false)
	_plated.clear()

func _close_page() -> void:
	_page_on = false
	_page.visible = false
	_unplate()
	if game != null and game.camera != null and _broke != "partida":
		game.camera.cull_mask = EVERY

## Na pausa não fica uma imagem de impacto parada no ecrã.
func rest() -> void:
	_pages.clear()
	_close_page()

## Se a arena está escondida atrás de uma imagem de impacto.
func paged() -> bool:
	return _page_on

## O que faz parte das silhuetas: vê-se nas imagens de impacto.
static func stage(node: Node, on := true) -> void:
	for n in node.find_children("*", "VisualInstance3D", true, false):
		if on:
			(n as VisualInstance3D).layers |= STAGE
		else:
			(n as VisualInstance3D).layers &= ~STAGE

# ---- 3. o crescente dos golpes pesados

## Um arco à volta de `at`: a lâmina corre para `run`, com a frente em `ahead`.
func moon(at: Vector3, run: Vector3, ahead: Vector3, radius: float, tones: Array, opt := {}) -> Dictionary:
	var p := _take("lua", float(opt.get("vida", 0.30)), opt.get("passo", Callable()))
	var x := run.normalized() if run.length() > 0.05 else Vector3.RIGHT
	var z := ahead - x * ahead.dot(x)
	z = z.normalized() if z.length() > 0.05 else x.cross(Vector3.UP).normalized()
	var n := z.cross(x)
	# Nunca de perfil para quem vê: o plano do arco deita-se um bocado para a câmara.
	var seen: Vector3 = game.camera.global_position - at
	seen -= x * seen.dot(x)
	if seen.length() > 0.05:
		seen = seen.normalized() * (1.0 if n.dot(seen) >= 0.0 else -1.0)
		var open := absf(n.dot(seen))
		if open < 0.80:
			n = n.lerp(seen, 0.62 * (1.0 - open)).normalized()
			var flat := x.cross(n).normalized()
			z = flat if flat.dot(z) >= 0.0 else -flat
	p.node.global_transform = Transform3D(Basis(x * radius, n * radius, z * radius), at)
	p.mat.set_shader_parameter("abertura", float(opt.get("abertura", 4.4)))
	p.mat.set_shader_parameter("grosso", float(opt.get("grosso", 0.40)))
	p.mat.set_shader_parameter("onda", float(opt.get("onda", 0.0)))
	_paint(p, ["fora", "perto", "meio", "dentro"], [tones[0], tones[1], tones[2], (tones[3] as Color).darkened(0.66)])
	return p

## O arco de quem deu um golpe pesado de lâmina.
func arc(att, way: Vector3, much := 1.0) -> void:
	var run: Vector3 = att.edge_way()
	if run.length() < 0.1:
		run = way.cross(Vector3.UP) * (1.0 if _dice.randf() < 0.5 else -1.0) + Vector3(0, 0.25, 0)
	var tall := absf(run.normalized().y) > 0.72         # um golpe que levanta ou que desce: o arco fica de pé
	moon(att.chest() + way * (0.35 if tall else 0.20), run, way, (1.75 if tall else 1.95) * much, Steel.ramp(att.skin, att.shot),
		{"vida": 0.34 if tall else 0.30, "grosso": 0.34 if tall else 0.40, "abertura": 3.7 if tall else 4.5})

## O brilho na lâmina: uma estrela que se fecha num risco, o aviso de um golpe pesado.
func glint(at: Callable, tone: Color, size := 0.62, life := 0.15) -> void:
	star(at.call(), size, Color.WHITE, tone, life, func(p: Dictionary, k: float, _d: float) -> void:
		p.node.global_position = at.call()
		p.mat.set_shader_parameter("achata", pow(1.0 - k, 1.6))
		p.mat.set_shader_parameter("estica", 1.0 + 1.5 * k)
		p.mat.set_shader_parameter("tamanho", size * (1.0 - 0.25 * k)))

# ---- 7. as ondas em X e as rochas

## Quatro crescentes de pé que fogem em cruz, cada um com a sua fila de rochas em brasa atrás.
func waves(at: Vector3, yaw: float, tones: Array, reach := 4.8, size := 1.35) -> void:
	var ground := Vector3(at.x, 0.0, at.z)
	var ways := []
	for k in 4:
		var way := Vector3.FORWARD.rotated(Vector3.UP, yaw + PI * 0.25 + PI * 0.5 * k)
		ways.append(way)
		moon(ground + Vector3(0, size * 0.62, 0), Vector3.UP, way, size, tones, {"vida": 0.36, "abertura": 2.9, "grosso": 0.42, "onda": 1.0,
			"passo": func(p: Dictionary, k_: float, _d: float) -> void:
				p.node.position = ground + Vector3(0, size * 0.62, 0) + way * (reach * (1.0 - exp(-k_ * 0.36 / 0.040)) - size)})
	rocks(ground, ways, reach, tones)

## Filas de rochas que rompem o chão para fora de `at`.
func rocks(at: Vector3, ways: Array, reach: float, tones: Array, opt := {}) -> void:
	var life := float(opt.get("vida", 1.6))
	var p := _take("rochas", life + 0.2)
	p.mat.set_shader_parameter("vida", life)
	var deep: Color = tones[3]
	var skin: Array = opt.get("pedra", [deep.lerp(Color("b8a8a8"), 0.30).darkened(0.12), deep.darkened(0.48), deep.darkened(0.78)])
	_paint(p, ["luz", "corpo", "sombra", "brasa"], [skin[0], skin[1], skin[2], tones[2]])
	var big := float(opt.get("tamanho", 1.0))
	var each := mini(int(reach / 0.36), ROCKS / maxi(ways.size(), 1))
	var n := 0
	for way: Vector3 in ways:
		var side := way.cross(Vector3.UP)
		for k in each:
			var far := 0.55 + (reach - 0.55) * (k + 0.5) / each
			var bulge := sin(PI * clampf(far / reach * 0.86 + 0.12, 0.0, 1.0))
			var spot := at + way * far + side * _dice.randf_range(-0.20, 0.20) * big
			p.mm.set_instance_transform(n, Transform3D(Basis.looking_at(way, Vector3.UP), Vector3(spot.x, at.y, spot.z)))
			p.mm.set_instance_custom_data(n, Color(far / reach * float(opt.get("corre", 0.10)), _dice.randf(), big * lerpf(0.30, 0.78, bulge) * _dice.randf_range(0.75, 1.2), 0.0))
			n += 1
	p.mm.visible_instance_count = n

# ---- 4. o feixe

func ray(from: Vector3, to: Vector3, tones: Array, wide := 0.6, life := 0.8, burst := 1.0) -> Dictionary:
	var p := _take("feixe", life)
	aim(p, from, to)
	p.mat.set_shader_parameter("largura", wide)
	p.mat.set_shader_parameter("estouro", burst)
	var body: Color = tones[2]
	_paint(p, ["claro", "cor_a", "cor_b", "cor_c", "fundo"], [tones[0], tones[1], body, tones[3], (tones[3] as Color).darkened(0.62)])
	return p

## Acaba já, a afinar (se ainda for de quem o pediu).
func cut(p: Dictionary, turn: int) -> void:
	if p.on and p.turn == turn and p.life - p.t > 0.18:
		p.life = p.t + 0.18
		p.mat.set_shader_parameter("vida", p.life)

func aim(p: Dictionary, from: Vector3, to: Vector3) -> void:
	var way := to - from
	if way.length() < 0.05:
		return
	var side := way.cross(Vector3.UP if absf(way.normalized().y) < 0.9 else Vector3.RIGHT).normalized()
	p.node.global_transform = Transform3D(side, way, side.cross(way).normalized(), from)

## O aviso antes de um disparo enorme: cruz clara, cruz escura, um ponto, um disco preto, um disco creme e... nada.
func omen(at: Callable, tone: Color, size: float, seconds: float) -> void:
	star(at.call(), size, Color.WHITE, tone, seconds, func(p: Dictionary, k: float, _d: float) -> void:
		p.node.global_position = at.call()
		var m: ShaderMaterial = p.mat
		var dark := k >= 0.40 and k < 0.80
		m.set_shader_parameter("disco", 1.0 if k >= 0.60 else 0.0)
		m.set_shader_parameter("cor", Color("0a0618") if dark else (PAPER if k >= 0.80 else Color.WHITE))
		m.set_shader_parameter("borda", tone if k < 0.80 else PAPER)
		m.set_shader_parameter("gira", 0.9 * k)
		var grow := lerpf(0.35, 1.0, k / 0.40) if k < 0.40 else (1.0 if k < 0.52 else (0.08 if k < 0.60 else (lerpf(0.16, 0.34, (k - 0.60) / 0.20) if k < 0.80 else 0.36)))
		m.set_shader_parameter("tamanho", size * grow if k < 0.92 else 0.001))

# ---- 5. a coluna de fogo

func column(at: Vector3, radius: float, tall: float, tones: Array, life := 0.9) -> Dictionary:
	var p := _take("coluna", life)
	p.node.global_transform = Transform3D(Basis.IDENTITY, at)
	p.mat.set_shader_parameter("raio", radius)
	p.mat.set_shader_parameter("alto", tall)
	p.mat.set_shader_parameter("silhueta", 0.0)
	var hot: Color = tones[2]
	_paint(p, ["creme", "claro", "meio", "forte", "fio"], [(tones[0] as Color).lerp(tones[1], 0.18), tones[1], hot, hot.lerp(tones[3], 0.45).darkened(0.15), tones[3]])
	return p

# ---- a estrela

## Uma estrela de quatro pontas virada para a câmara, por cima de tudo. `step(peça, 0..1, dt)` mexe nela.
func star(at: Vector3, size: float, color: Color, rim: Color, life: float, step := Callable()) -> Dictionary:
	var p := _take("estrela", life, step)
	p.node.global_position = at
	for v: Array in [["cor", color], ["borda", rim], ["tamanho", size], ["achata", 1.0], ["estica", 1.0], ["gira", 0.0], ["disco", 0.0], ["rebordo", 0.12]]:
		p.mat.set_shader_parameter(v[0], v[1])
	if step.is_valid():
		step.call(p, 0.0, 0.0)
	return p

## A estrela preta de uma explosão que vem de dentro: abre-se inteira e fecha-se num risco.
func black_star(at: Vector3, size: float, tone: Color, life := 0.26) -> void:
	star(at, size, Color("07040e"), tone.lightened(0.55), life, func(p: Dictionary, k: float, _d: float) -> void:
		p.mat.set_shader_parameter("achata", pow(1.0 - k, 2.2))
		p.mat.set_shader_parameter("estica", 1.0 + 0.7 * k)
		p.mat.set_shader_parameter("rebordo", 0.16))

# ---- 8. o vórtice

func vortex(at: Vector3, radius: float, tones: Array, life := 1.35) -> void:
	var p := _take("vortice", life)
	p.node.global_transform = Transform3D(Basis.IDENTITY.scaled(Vector3(radius, 1.0, radius)), at + Vector3(0, 0.06, 0))
	_paint(p, ["claro", "corpo", "fundo"], [tones[0], tones[2], (tones[3] as Color).darkened(0.45)])

# ---- 6. a imagem partida

## Prepara a máquina e o vidro no princípio da cena, para não engasgar no corte.
func ready_glass() -> void:
	_warming = 0.0
	_mend()
	var screen := Vector2(get_viewport().size)
	_lens = SubViewport.new()
	_lens.size = Vector2i(screen * clampf(900.0 / maxf(screen.x, screen.y), 0.3, 0.75))
	_lens.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_lens.positional_shadow_atlas_size = 0
	_lens_eye = Camera3D.new()
	_lens.add_child(_lens_eye)
	add_child(_lens)
	_glass_mat = ShaderMaterial.new()
	_glass_mat.shader = GLASS
	_glass_mat.set_shader_parameter("foto", _lens.get_texture())
	_glass_mat.set_shader_parameter("aspeto", screen.x / maxf(screen.y, 1.0))
	_glass = MeshInstance3D.new()
	_glass.mesh = _shards(screen.x / maxf(screen.y, 1.0))
	_glass.material_override = _glass_mat
	_glass.layers = STAGE
	_glass.custom_aabb = AABB(Vector3(-500, -500, -500), Vector3(1000, 1000, 1000))
	_glass.visible = false
	add_child(_glass)

## O corte: três imagens de impacto e, por trás de quem cortou, o mundo todo rachado e parado.
func crack(att, vic, tone: Color) -> void:
	if _glass == null:
		return
	pages([{"t": 0.001, "fundo": PAPER, "risco": INK, "quantos": 0.40, "perto": 0.10, "corpos": {att: [INK, INK]}},
		{"t": 0.034, "fundo": PAPER, "risco": INK, "quantos": 0.55, "perto": 0.10, "corpos": {att: [INK, INK], vic: [INK, INK]}},
		{"t": 0.050, "fundo": NIGHT, "risco": tone, "quantos": 0.42, "perto": 0.14, "corpos": {att: [tone, Color.WHITE], vic: [NIGHT, tone]}},
		{"t": 0.034, "fundo": tone.lightened(0.55), "risco": NIGHT, "quantos": 0.50, "perto": 0.05, "corpos": {att: [INK, INK], vic: [INK, INK]}}], vic.chest(), true)
	_cut = [att, vic]
	_were = []
	for f in _cut:
		for n: VisualInstance3D in f.find_children("*", "VisualInstance3D", true, false):
			_were.append([n, n.layers])
	_broke = "foto"
	_broke_t = 0.0
	# A fotografia tira-se já, por trás da primeira imagem: sem quem cortou, e com o rival ainda nas cores dele.
	for n: VisualInstance3D in att.find_children("*", "VisualInstance3D", true, false):
		n.layers &= ~1
	var cam: Camera3D = game.camera
	_lens_eye.global_transform = cam.global_transform
	_lens_eye.fov = cam.fov
	_lens_eye.near = cam.near
	_lens_eye.far = cam.far
	_lens_eye.cull_mask = EVERY & ~STAGE
	_lens.render_target_update_mode = SubViewport.UPDATE_ONCE

func _breaking(real: float) -> void:
	_broke_t += real
	match _broke:
		"foto":
			if not _page_on:
				_broke = "partida"
				_broke_t = 0.0
				if is_instance_valid(_cut[1]):
					stage(_cut[1], false)
				_glass.visible = true
				game.camera.cull_mask = STAGE
		"partida":
			_glass_mat.set_shader_parameter("abre", 1.0 - pow(1.0 - minf(_broke_t / 0.07, 1.0), 3.0) + 0.05 * _broke_t)
			if _broke_t > 2.5:
				shatter()
		"cai":
			_glass_mat.set_shader_parameter("queda", _broke_t)
			if _broke_t > 0.75:
				_mend()

## Os pedaços caem, e por trás deles volta a haver mundo.
func shatter() -> void:
	if _broke != "partida":
		_mend()
		return
	_whole()
	_broke = "cai"
	_broke_t = 0.001
	_glass_mat.set_shader_parameter("queda", _broke_t)
	_glass.layers = 1 | STAGE

## Volta a pôr quem corta e quem leva nas camadas deles.
func _whole() -> void:
	for was: Array in _were:
		if is_instance_valid(was[0]):
			was[0].layers = was[1]
	_were = []
	_cut = []
	if game != null and game.camera != null:
		game.camera.cull_mask = EVERY

func _mend() -> void:
	if _broke != "":
		_whole()
	_broke = ""
	if _glass != null:
		_glass.queue_free()
		_glass = null
	if _lens != null:
		_lens.queue_free()
		_lens = null

## Um ecrã inteiro cortado por uma dúzia de linhas direitas.
func _shards(aspect: float) -> ArrayMesh:
	var far := 1.16                       # passa das bordas do ecrã: ao abrir, não se vê a moldura
	var pieces: Array = [PackedVector2Array([Vector2(-aspect, -1) * far, Vector2(aspect, -1) * far, Vector2(aspect, 1) * far, Vector2(-aspect, 1) * far])]
	for k in 11:
		var a := PI * (k + _dice.randf_range(-0.35, 0.35)) / 11.0 + 0.2
		var way := Vector2(cos(a), sin(a))
		var through := Vector2(_dice.randf_range(-0.75, 0.75) * aspect, _dice.randf_range(-0.7, 0.7)) * (0.35 if k % 3 == 0 else 1.0)
		var side := Vector2(-way.y, way.x)
		var cut: Array = []
		for poly: PackedVector2Array in pieces:
			for s in [1.0, -1.0]:
				var half := PackedVector2Array()
				for i in poly.size():
					var p := poly[i]
					var q := poly[(i + 1) % poly.size()]
					var dp: float = side.dot(p - through) * s
					var dq: float = side.dot(q - through) * s
					if dp >= 0.0:
						half.append(p)
					if (dp > 0.0 and dq < 0.0) or (dp < 0.0 and dq > 0.0):
						half.append(p.lerp(q, dp / (dp - dq)))
				if half.size() >= 3:
					cut.append(half)
		pieces = cut
	var v := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var tint := PackedColorArray()
	var index := PackedInt32Array()
	var wide := Vector2(aspect, 1.0)
	for poly: PackedVector2Array in pieces:
		var mid := Vector2.ZERO
		for p in poly:
			mid += p / poly.size()
		var luck := Color(_dice.randf(), _dice.randf(), _dice.randf(), 0.0)
		var from := v.size()
		for i in poly.size() + 1:
			var p: Vector2 = (mid if i == 0 else poly[i - 1]) / wide
			v.append(Vector3(p.x, p.y, 0))
			uv.append(Vector2(p.x * 0.5 + 0.5, 0.5 - p.y * 0.5))
			uv2.append(mid / wide)
			tint.append(Color(luck, 0.0 if i == 0 else 1.0))
		for i in poly.size():
			for q in [0, i + 1, (i + 1) % poly.size() + 1]:
				index.append(from + q)
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = v
	data[Mesh.ARRAY_TEX_UV] = uv
	data[Mesh.ARRAY_TEX_UV2] = uv2
	data[Mesh.ARRAY_COLOR] = tint
	data[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	return out
