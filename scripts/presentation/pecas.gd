extends RefCounted
## As peças de um robô, uma por articulação, para o corpo se trocar ou se montar peça a peça: no hangar (metamorfose.gd) e, na LUTA, no
## clarão em que alguém desperta (fight_forms.gd). Cada uma encolhe e cresce em volta do seu meio, com uma luz por cima dela.

const GLARE := preload("res://shaders/metamorfose.gdshader")
const BORN := 0.34                     # segundos que uma peça nova leva a crescer
const GONE := 0.13                     # e a velha a encolher-se
const WARN := 0.14                     # antes de sair, acende-se

## De que parte do corpo é uma articulação: 0 pés, 1 canelas, 2 coxas, 3 bacia, 4 tronco, 5 ombros, 6 braços, 7 cabeça.
static func band(path: String) -> int:
	if path.contains("Toe") or path.contains("Ankle"):
		return 0
	if path.contains("Knee"):
		return 1
	if path.begins_with("Leg"):
		return 2
	if path.begins_with("Pelvis"):
		return 3
	if path.begins_with("Head"):
		return 7
	if path.begins_with("Pad"):
		return 5
	if path.begins_with("Arm") or path.begins_with("Gun"):
		return 5 if path.get_slice_count("/") == 2 and path.contains("Upper") else 6
	return 4

## As de um corpo (o nó "Body"): {sitio, pecas, faixa, adorno, quando, brilho, feito}. `order` são os começos dos nomes dos adereços, pela
## ordem em que nascem; as outras ficam com o adorno a -1.
static func of(body: Node3D, tone: Color, order := []) -> Array:
	var found := {}
	for node: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		if String(node.name).begins_with("Flash") or node.mesh == null:
			continue
		var path := String(body.get_path_to(node.get_parent()))
		if not found.has(path):
			var glow := ShaderMaterial.new()
			glow.shader = GLARE
			glow.set_shader_parameter("cor", Vector3(tone.r, tone.g, tone.b))
			found[path] = {"sitio": path, "pecas": [], "faixa": band(path), "adorno": -1, "quando": 0.0, "brilho": glow, "feito": false}
		found[path].pecas.append([node, node.transform, node.mesh.get_aabb().get_center(), node.layers])
	var list: Array = found.values()
	var extras := list.filter(func(g): return rank(g.sitio, order) < order.size())
	extras.sort_custom(func(a, b): return "%02d%s" % [rank(a.sitio, order), a.sitio] < "%02d%s" % [rank(b.sitio, order), b.sitio])
	for k in extras.size():
		extras[k].adorno = k
	return list

static func rank(path: String, order: Array) -> int:
	for k in order.size():
		if path.begins_with(order[k]):
			return k
	return order.size()

static func hide(g: Dictionary, yes: bool) -> void:
	for piece in g.pecas:
		if is_instance_valid(piece[0]):
			piece[0].layers = 0 if yes else piece[3]

static func size(g: Dictionary, much: float) -> void:
	for piece in g.pecas:
		if is_instance_valid(piece[0]):
			piece[0].transform = piece[1] * Transform3D(Basis.from_scale(Vector3.ONE * much), piece[2] * (1.0 - much))

static func shine(g: Dictionary, much: float) -> void:
	g.brilho.set_shader_parameter("forca", much)
	for piece in g.pecas:
		if is_instance_valid(piece[0]):
			piece[0].material_overlay = g.brilho if much > 0.01 else null

## Fica como o Blender a deixou.
static func rest(g: Dictionary) -> void:
	g.feito = true
	for piece in g.pecas:
		if is_instance_valid(piece[0]):
			piece[0].transform = piece[1]
			piece[0].layers = piece[3]
			piece[0].material_overlay = null

## Ainda por nascer.
static func seed(g: Dictionary) -> void:
	g.feito = false
	size(g, 0.02)
	hide(g, true)

## Uma que sai: acende-se, encolhe-se e desaparece.
static func leave(g: Dictionary, t: float) -> void:
	if g.feito or t < g.quando - WARN:
		return
	if t < g.quando:
		shine(g, 1.0 - (g.quando - t) / WARN)
		return
	var k: float = minf((t - float(g.quando)) / GONE, 1.0)
	size(g, lerpf(1.0, 0.05, k * k))
	if k >= 1.0:
		g.feito = true
		shine(g, 0.0)
		hide(g, true)

## Uma que entra: rebenta, passa um bocadinho do tamanho e assenta. Diz se foi agora mesmo que apareceu.
static func enter(g: Dictionary, t: float) -> bool:
	if g.feito or t < g.quando or g.pecas.is_empty() or not is_instance_valid(g.pecas[0][0]):
		return false
	var born: bool = g.pecas[0][0].layers == 0
	if born:
		hide(g, false)
	var k: float = (t - float(g.quando)) / BORN
	if k >= 1.7:
		rest(g)
		return born
	var u := minf(k, 1.0) - 1.0
	size(g, maxf(1.0 + 3.1 * u * u * u + 2.1 * u * u, 0.02))
	shine(g, clampf(1.7 - k, 0.0, 1.0) * 0.95)
	return born

## O meio de uma peça, no mundo.
static func spot(g: Dictionary) -> Vector3:
	return g.pecas[0][0].global_transform * g.pecas[0][2]
