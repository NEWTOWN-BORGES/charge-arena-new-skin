extends Node3D
## Os objetos que os robôs usam na LUTA (art/fight/pecas.glb, feitos em tools/blender/luta_pecas.py): o barril, o arpéu, a âncora, a
## bigorna, os mísseis, a sucata, as luas, os meteoros, as kunais, o chão partido. Pintados e iluminados como os robôs.
## Aqui está também o que lhes acontece depois: voam, caem, ressaltam, rompem o chão e tornam a descer.

const Robots := preload("res://scripts/presentation/robots.gd")
const KIT := "res://art/fight/pecas.glb"
const ROLES := ["", "shell", "trim", "dark", "metal", "glow"]      # o papel de cada vértice (UV.x): 0 tem cor própria
# O que cada um dispara de longe (pela abilidade A do robô): [objeto, tamanho, voltas por segundo sobre si, a apontar para a frente?]
const SHOTS := {
	"explosao": ["celula", 0.62, 1.6, true], "morteiro": ["bala", 2.6, 3.0, true], "orbes": ["lua2", 0.62, 0.8, false], "abalo": ["peso", 0.95, 1.5, false],
	"broca": ["parafuso", 0.95, 4.0, true], "dreno": ["seringa", 1.05, 2.0, true], "arpeu": ["bola", 1.05, 1.2, false], "iman": ["sucata0", 0.42, 2.6, false],
}
const SCRAP := ["sucata0", "sucata1", "sucata2", "sucata3", "sucata4", "sucata5", "sucata6"]
const SCRAP_SIZE := [0.62, 0.50, 0.70, 0.66, 0.92, 0.72, 0.72]       # para ficarem todas do mesmo porte
# O que cada robô há de usar nos golpes: pinta-se durante a entrada, uma peça por imagem, para nada engasgar a meio de um combo.
const NEEDS := {0: ["celula"], 1: ["morteiro", "bala", "missil"], 2: ["lua0", "lua1", "lua2", "anel"], 4: ["peso", "bigorna"], 5: ["espinho0", "espinho1"], 7: ["kunai"], 6: ["chave", "broca", "porca", "parafuso"],
	8: ["pa", "seringa", "coracao"], 9: ["ancora", "arpeu", "barril", "bola"], 10: ["dardo", "sol"], 11: ["punho_d", "punho_e", "iman"]}
const LINKS := {"corda": [0.16, 1.7], "elo": [0.133, 1.15]}         # quanto mede cada volta e quanto cresce

static var _shapes := {}                       # nome -> malha
static var _dressed := {}                      # nome e cores -> malha

var game
var _bits: Array = []                          # os que andam soltos pelo ringue
var _plates := {}                              # lutador -> as placas da couraça
var _dice := RandomNumberGenerator.new()
var _soon: Array = []                          # [peça, cores] ainda por pintar

static func shape(what: String) -> ArrayMesh:
	if _shapes.is_empty():
		var kit: Node = (load(KIT) as PackedScene).instantiate()
		for node in kit.find_children("*", "MeshInstance3D", true, false):
			_shapes[String(node.name)] = (node as MeshInstance3D).mesh
		kit.free()
	return _shapes.get(what)

## O mesmo objeto com as cores de um robô (`paint`: o dicionário de Robots.colors), com as versões simples para longe.
static func dressed(what: String, paint: Dictionary) -> ArrayMesh:
	var key := what
	for k in range(1, ROLES.size()):
		key += Color(paint.get(ROLES[k], Color.WHITE)).to_html(false)
	if _dressed.has(key):
		return _dressed[key]
	var plain := shape(what)
	var arrays := plain.surface_get_arrays(0)
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var col: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var tones := [Color.WHITE]
	for k in range(1, ROLES.size()):
		tones.append(Color(paint.get(ROLES[k], Color.WHITE)).srgb_to_linear())
	var changed := false
	for k in col.size():
		var slot := int(uv[k].x + 0.5)
		if slot > 0:
			var c: Color = tones[slot]
			var shade := uv[k].y
			col[k] = Color(minf(c.r * shade, 1.0), minf(c.g * shade, 1.0), minf(c.b * shade, 1.0), col[k].a)
			changed = true
	if not changed:
		_dressed[key] = plain
		return plain
	arrays[Mesh.ARRAY_COLOR] = col
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], _far_copies(plain, col.size()))
	_dressed[key] = mesh
	return mesh

static func _far_copies(mesh: ArrayMesh, points: int) -> Dictionary:
	var out := {}
	for one in RenderingServer.mesh_get_surface(mesh.get_rid(), 0).get("lods", []):
		var raw: PackedByteArray = one.index_data
		var list := PackedInt32Array()
		if points <= 65535:
			list.resize(raw.size() / 2)
			for k in list.size():
				list[k] = raw.decode_u16(k * 2)
		else:
			list = raw.to_int32_array()
		out[float(one.edge_length)] = list
	return out

## As cores de quem usa o objeto.
static func paint_of(view, f) -> Dictionary:
	return Robots.colors(f.skin, view.tone_of(f.team))

static func make(view, what: String, paint := {}, wear := 0.25) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shape(what) if paint.is_empty() else dressed(what, paint)
	node.material_override = Robots.paint_material(view, wear)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

# ---- no ringue

func setup() -> void:
	_dice.randomize()
	shape("bala")
	# Os estilhaços que saltam deixam de ser cubos: lascas no navio, pedras no estádio.
	(game.fx.batches["debris"] as MultiMeshInstance3D).multimesh.mesh = _bare("pedaco1" if wood() else "pedaco0")

func expect(pilots: Array) -> void:
	_soon = []
	for f in pilots:
		for what in NEEDS.get(f.base, []):
			_soon.append([what, paint_of(game, f)])

func wood() -> bool:
	return game.place == "navio"

## Só a forma, sem tinta (a cor vem de quem a atira).
func _bare(what: String) -> ArrayMesh:
	var from := shape(what).surface_get_arrays(0)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_INDEX]:
		arrays[k] = from[k]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh

func clear() -> void:
	for b in _bits:
		if is_instance_valid(b.node):
			b.node.queue_free()
	_bits = []
	for f in _plates.keys():
		_unplate(f, false)

## Um objeto novo, com as cores de `f` (null: só as próprias dele), já no ringue.
func put(what: String, f = null, size := 1.0, paint := {}) -> MeshInstance3D:
	var node := make(game, what, paint if not paint.is_empty() else (paint_of(game, f) if f != null else {}))
	node.scale = Vector3.ONE * size
	add_child(node)
	return node

## Aponta o -Z para `way`, a rodar `roll` sobre si.
static func facing(way: Vector3, roll := 0.0, size := 1.0) -> Basis:
	var ahead := way.normalized() if way.length() > 0.001 else Vector3.FORWARD
	var base := Basis.looking_at(ahead, Vector3.UP if absf(ahead.y) < 0.96 else Vector3.RIGHT)
	return (base * Basis(Vector3.BACK, roll)).scaled(Vector3.ONE * size)

## Atira um objeto: cai com o peso dele, ressalta uma vez e fica até acabar o tempo.
func toss(node: Node3D, at: Vector3, vel: Vector3, seconds: float, spin := Vector3.ZERO, low := 0.10) -> void:
	node.position = at
	if spin == Vector3.ZERO:
		spin = Vector3(_dice.randf_range(-9, 9), _dice.randf_range(-6, 6), _dice.randf_range(-9, 9))
	_bits.append({"node": node, "vel": vel, "spin": spin, "left": seconds, "size": node.scale.x, "low": low, "kind": "solto"})

## Um objeto que faz `step(nó, 0..1, dt)` durante uns segundos e desaparece.
func run(node: Node3D, seconds: float, step: Callable) -> void:
	_bits.append({"node": node, "left": seconds, "life": seconds, "step": step, "kind": "passo"})
	step.call(node, 0.0, 0.0)

## O invólucro que a arma cospe para o lado.
func shell_out(at: Vector3, way: Vector3) -> void:
	var side := way.cross(Vector3.UP).normalized()
	toss(put("capsula", null, 1.5), at - way * 0.30 + Vector3(0, 0.05, 0), side * _dice.randf_range(1.8, 3.0) + Vector3(0, _dice.randf_range(2.0, 3.2), 0) - way * 0.6, 1.0, Vector3(14, 3, 9), 0.05)
	if _dice.randf() < 0.45:
		game.look.later(0.42, func() -> void: game.sound.at("capsula", at + side, 1.0, _dice.randf_range(0.9, 1.15)))

func scrap(k := -1, size := 1.0) -> MeshInstance3D:
	var i := k % SCRAP.size() if k >= 0 else _dice.randi() % SCRAP.size()
	return put(SCRAP[i], null, SCRAP_SIZE[i] * size)

# ---- o chão partido

## Um buraco: o soalho ou a pedra levantam-se de repente à volta de `at`, ficam um bocado e descem.
func crack(at: Vector3, radius: float, seconds := 2.4) -> void:
	at = Vector3(at.x, 0.0, at.z)
	if game.forms.sea(at):
		game.forms.act("racha", [at, radius])
		return
	if Vector2(at.x, at.z).length() + radius * 0.7 > game.map.radius:
		at = Vector3(at.x, 0, at.z).limit_length(maxf(game.map.radius - radius * 0.7, 0.0))
	game.sound.at("tabuas" if wood() else "pedras", at, clampf(radius * 0.55, 0.6, 1.1), clampf(1.5 / maxf(radius, 0.5), 0.75, 1.15))
	var node := put("racha_madeira" if wood() else "racha_pedra")
	var turn := 0.0 if wood() else _dice.randf() * TAU
	run(node, seconds, func(n: Node3D, k: float, _d: float) -> void:
		var t := k * seconds
		var open := 1.0 - pow(1.0 - minf(t / 0.09, 1.0), 3.0)
		var down := smoothstep(seconds - 0.7, seconds, t)
		n.transform = Transform3D(Basis(Vector3.UP, turn).scaled(Vector3(radius * lerpf(0.45, 1.0, open), radius * lerpf(0.2, 1.0 + 0.35 * exp(-t * 9.0), open), radius * lerpf(0.45, 1.0, open))), at + Vector3(0, -0.02 - 0.62 * radius * down, 0)))

## Uma cunha do chão a romper, inclinada para `way`.
func wedge(at: Vector3, way: Vector3, size: float, seconds := 1.0) -> void:
	if Vector2(at.x, at.z).length() > game.map.radius - 0.3:
		return
	if game.forms.sea(at):
		game.forms.act("racha", [Vector3(at.x, 0, at.z), size * 0.7])
		return
	game.sound.at("tabuas" if wood() else "pedras", at, 0.55, _dice.randf_range(1.0, 1.3))
	var node := put(("cunha_madeira%d" if wood() else "cunha_pedra%d") % (_dice.randi() % 2))
	var turn := facing(way, 0.0) * Basis(Vector3.UP, _dice.randf_range(-0.35, 0.35))
	run(node, seconds, func(n: Node3D, k: float, _d: float) -> void:
		var t := k * seconds
		var up := 1.0 - pow(1.0 - minf(t / 0.07, 1.0), 3.0)
		var down := smoothstep(seconds - 0.35, seconds, t)
		n.transform = Transform3D(turn.scaled(Vector3(size, size * (1.0 + 0.25 * exp(-t * 14.0)), size)), Vector3(at.x, lerpf(-1.0, 0.0, up) * size - 1.1 * size * down, at.z)))

# ---- cordas e correntes

## Uma corda ("corda") ou uma corrente ("elo") por estender: chamar stretch() a cada imagem.
func cord(kind: String, longest := 16.0) -> MultiMeshInstance3D:
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = shape(kind)
	many.instance_count = int(longest / (LINKS[kind][0] * LINKS[kind][1])) + 2
	many.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = Robots.paint_material(game, 0.25)
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3.ONE * -40.0, Vector3.ONE * 80.0)
	node.set_meta("kind", kind)
	add_child(node)
	return node

## Estende-a de `a` a `b`; `slack` é a folga (a barriga que faz) e `wave` quanto ondula.
func stretch(line: MultiMeshInstance3D, a: Vector3, b: Vector3, slack := 0.0, wave := 0.0, t := 0.0) -> void:
	var many := line.multimesh
	var kind: String = line.get_meta("kind")
	var size: float = LINKS[kind][1]
	var pitch: float = LINKS[kind][0] * size
	var far := a.distance_to(b)
	var count := clampi(int(ceil(far / pitch)), 1, many.instance_count)
	var way := (b - a) / maxf(far, 0.001)
	var side := way.cross(Vector3.UP).normalized() if absf(way.y) < 0.98 else Vector3.RIGHT
	var up := side.cross(way)
	var spot := func(x: float) -> Vector3:
		var free := sin(x * PI)
		return a.lerp(b, x) + Vector3(0, -slack * 4.0 * x * (1.0 - x), 0) + (side * sin(x * 13.0 - t * 34.0) + up * cos(x * 11.0 - t * 29.0)) * wave * free
	many.visible_instance_count = count
	var was: Vector3 = spot.call(0.0)
	for k in count:
		var next: Vector3 = spot.call(float(k + 1) / count)
		var step := next - was
		var base := facing(step, (PI * 0.5) * (k % 2) if kind == "elo" else 0.0)
		base = base.scaled_local(Vector3(size, size, step.length() / LINKS[kind][0]))
		many.set_instance_transform(k, Transform3D(base, (was + next) * 0.5))
		was = next

# ---- a couraça

## Seis placas a rodar à volta de `f` enquanto a armadura durar.
func plate(f) -> void:
	_unplate(f, false)
	var list := []
	for k in 6:
		list.append(put("placa", f, 0.01))
	_plates[f] = {"nodes": list, "t": 0.0, "hit": 0.0}
	for k in 3:                                     # encaixam duas a duas
		game.look.later(0.10 + 0.085 * k, func() -> void:
			if is_instance_valid(f) and _plates.has(f) and is_same(_plates[f].nodes, list):
				game.sound.at("poe_placa", f.chest(), 1.0, 0.92 + 0.09 * k))

func plate_hit(f) -> void:
	if _plates.has(f):
		_plates[f].hit = 1.0

func _unplate(f, falling := true) -> void:
	if not _plates.has(f):
		return
	# A aura vive nos efeitos, fora da árvore do robô. Ao trocar de líder
	# tem de sair com as placas para não ficar no sítio onde ele estava.
	if not falling and is_instance_valid(f):
		var key := "%d/couraca" % f.id
		var aura = game.look._auras.get(key)
		if is_instance_valid(aura):
			aura.queue_free()
		game.look._auras.erase(key)
	for node in _plates[f].nodes:
		if is_instance_valid(node):
			if falling:
				game.sound.at("placa", node.position, 0.6, _dice.randf_range(0.8, 1.0))
				var out: Vector3 = (node.position - f.chest()) * Vector3(1, 0, 1)
				toss(node, node.position, out.normalized() * 2.6 + Vector3(0, 2.2, 0), 1.1, Vector3.ZERO, 0.09)
			else:
				node.queue_free()
	_plates.erase(f)

func _tick_plates(dt: float) -> void:
	for f in _plates.keys():
		var p: Dictionary = _plates[f]
		if not is_instance_valid(f) or f.state == "fora" or f.broken:
			_unplate(f, false)
			continue
		if f.armor <= 0.0:
			_unplate(f)
			continue
		p.t += dt
		p.hit = maxf(p.hit - dt * 5.0, 0.0)
		var mid: Vector3 = f.chest() + Vector3(0, -0.10, 0)
		for k in 6:
			var node: MeshInstance3D = p.nodes[k]
			var born := clampf((p.t - 0.04 * k) / 0.16, 0.0, 1.0)
			var a: float = TAU * k / 6.0 + p.t * 1.3
			var out := Vector3(sin(a), 0, cos(a))
			var far: float = (1.02 + 0.55 * pow(1.0 - born, 2.0) - 0.14 * p.hit) * f.big
			node.visible = f.visible
			node.transform = Transform3D(facing(out).scaled(Vector3.ONE * maxf(born * (1.12 + 0.35 * sin(born * PI)), 0.01)), mid + out * far + Vector3(0, 0.30 * (1.0 if k % 2 == 0 else -1.0) + 0.04 * sin(p.t * 3.0 + k), 0))

# ---- o tempo

func tick(dt: float) -> void:
	if not _soon.is_empty():
		var next: Array = _soon.pop_front()
		dressed(next[0], next[1])
	for k in range(_bits.size() - 1, -1, -1):
		if k >= _bits.size():
			continue
		var b: Dictionary = _bits[k]
		b.left -= dt
		if not is_instance_valid(b.node):
			_bits.remove_at(k)
			continue
		if b.left <= 0.0:
			_bits.remove_at(k)
			b.node.queue_free()
			continue
		var node: Node3D = b.node
		if b.kind == "passo":
			(b.step as Callable).call(node, 1.0 - b.left / b.life, dt)
			continue
		b.vel += Vector3(0, -13.0 * dt, 0)
		node.position += b.vel * dt
		if node.position.y < b.low:
			node.position.y = b.low
			if b.vel.y < -1.2:
				b.vel = Vector3(b.vel.x * 0.55, -b.vel.y * 0.34, b.vel.z * 0.55)
				b.spin *= 0.6
			else:
				b.vel *= Vector3(0.86, 0.0, 0.86)
				b.spin *= 0.80
		var turn: Vector3 = b.spin * dt
		var base := node.basis.orthonormalized()
		if turn.length() > 0.0001:
			base = Basis(turn.normalized(), turn.length()) * base
		node.basis = base.scaled(Vector3.ONE * maxf(b.size * minf(b.left * 5.0, 1.0), 0.001))
	_tick_plates(dt)
