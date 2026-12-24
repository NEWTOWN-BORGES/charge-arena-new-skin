extends MultiMeshInstance3D
## As rajadas de laser dos disparos, todas num só desenho (shaders/laser.gdshader). Cada uma é uma cauda de luz que segue o caminho
## da bola: sai da boca da arma a crescer, dobra-se no sítio onde fez ricochete e, quando acerta, escorre para dentro do impacto.
## O corpo leva a cor do robô; o clarão que deixa no chão, a da equipa, que diz de quem ela é.
## arena_view.gd chama fly() por cada bola em jogo, em cada fotograma, e no fim settle().
## Quem não traz arma de fogo atira outra coisa (shot_forms.gd): cortes em C, brocas, seringas, arpéus, virotes, folhas. São cartas
## do mesmo desenho: uma para a coisa, outra (ou mais, se fez ricochete) para o rasto; o golpe à volta de quem corta é sweep().

const Forms = preload("res://scripts/presentation/shot_forms.gd")
const SHADER = preload("res://shaders/laser.gdshader")
const CAPACITY := 640
const FLOOR_Y := 0.045
const MAX_BENDS := 8
const TURN := 0.9995                       # o co-seno a partir do qual a bola virou sem bater em nada (o íman puxa-a)
# Por cada tipo de disparo (o `power` da bola): [comprimento, raio do corpo].
const LOOKS := [[2.30, 0.118], [1.70, 0.205], [1.70, 0.080], [0.40, 0.105], [5.20, 0.098], [1.30, 0.215], [2.60, 0.112], [1.05, 0.080]]
const CHARGED := Vector2(1.25, 1.40)       # uma rajada carregada é mais comprida e mais grossa

class Bolt:
	var path := PackedVector3Array()          # da cabeça para a cauda; o último ponto é de onde ela saiu
	var way := Vector3.FORWARD
	var speed := 15.5
	var bounces := 0
	var style := 0
	var color := Color.WHITE
	var team := Color.WHITE
	var charged := false
	var ghost := false
	var length := 1.6
	var radius := 0.09
	var age := 0.0
	var seed_ := 0.0
	var spent := 0.0                          # depois de acertar: quanto da rajada já entrou no impacto
	var form := 0                             # o que é (shot_forms.gd); 0 = uma rajada
	var side := 1.0                           # de que lado partiu o golpe: 1 = da direita
	var gone := 0.0                           # quanto já andou (m): um corte sai grande e vai apertando

# Um traço de luz que fica no ar por uns instantes: um raio (com `jag`, muda de caminho a cada batida), um fio, um rasto.
class Stroke:
	var ends := PackedVector3Array()
	var path := PackedVector3Array()
	var radius := 0.05
	var color := Color.WHITE
	var life := 0.3
	var ttl := 0.3
	var jag := 0.0
	var beat := 0.0
	var seen := 1.0
	var seed_ := 0.0

# O golpe de quem traz uma lâmina: o arco que ela deixa no ar, agarrado a quem o deu.
class Sweep:
	var who: Node3D
	var height := 0.9
	var reach := 1.4
	var way := Vector3.FORWARD
	var side := 1.0
	var form := 1
	var color := Color.WHITE
	var age := 0.0
	var seed_ := 0.0

const SWEEP_LIFE := 0.21
const DEATH := 0.85                        # o que ainda anda (m), a desaparecer, a coisa que acertou
const MAX_STROKES := 40
const BEAT := 0.045
var strokes: Array[Stroke] = []
## Seen from behind the pilot (the build for computers) the bolts are bigger: they fly away from the camera.
var bulk := 1.0
## How high the floor under them is (0 in the arenas; the castle siege has terraces).
var lift := 0.0
var bolts: Dictionary = {}                 # id da bola -> Bolt
var dying: Array[Bolt] = []
var sweeps: Array[Sweep] = []
var _seen: Dictionary = {}

func _init() -> void:
	name = "Lasers"
	var card := QuadMesh.new()
	card.size = Vector2.ONE
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = card
	multimesh.instance_count = CAPACITY
	multimesh.visible_instance_count = 0
	# Os troços andam pela arena toda: o conjunto nunca se corta.
	multimesh.custom_aabb = AABB(Vector3(-60, -20, -60), Vector3(120, 60, 120))
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Uma cor de robô (muitas são claras) na versão de luz: carregada e no brilho máximo.
static func vivid(color: Color) -> Color:
	if color.s < 0.10:
		return Color(color, 1.0)
	return Color.from_hsv(color.h, lerpf(color.s, 1.0, 0.58), 1.0)

func fly(id: int, head: Vector3, velocity: Vector3, bounces: int, style: int, color: Color, team: Color, charged: bool, ghost: bool, dt: float, form: int = 0, side: float = 1.0) -> void:
	var bolt: Bolt = bolts.get(id)
	var way := velocity.normalized()
	if bolt == null:
		bolt = Bolt.new()
		bolt.path = PackedVector3Array([head, head])
		bolt.way = way
		bolt.bounces = bounces
		bolt.seed_ = randf()
		bolts[id] = bolt
	else:
		if bounces != bolt.bounces:
			_bend(bolt, corner(bolt.path[0], bolt.way, head, way, velocity.length() * dt))
		elif way.dot(bolt.way) < TURN:
			_bend(bolt, bolt.path[0])
		bolt.path[0] = head
	bolt.way = way
	bolt.speed = velocity.length()
	bolt.bounces = bounces
	bolt.style = clampi(style, 0, LOOKS.size() - 1)
	bolt.color = color
	bolt.team = team
	bolt.charged = charged
	bolt.ghost = ghost
	bolt.length = LOOKS[bolt.style][0] * (CHARGED.x if charged else 1.0) * lerpf(1.0, bulk, 0.5)
	bolt.radius = LOOKS[bolt.style][1] * (CHARGED.y if charged else 1.0) * bulk
	bolt.form = form
	if form > 0:
		bolt.side = side
		bolt.gone += bolt.speed * dt
		bolt.radius = Forms.SIZE[form][0] * Forms.KIND[bolt.style] * (1.22 if charged else 1.0) * lerpf(1.0, bulk, 0.4) * tightened(bolt)
		# O caminho que se guarda chega para a coisa e, atrás dela, para o rasto.
		bolt.length = _card(bolt) * 0.85 + Forms.SIZE[form][2] * Forms.KIND[bolt.style]
	bolt.age += dt
	_seen[id] = true

func _bend(bolt: Bolt, at: Vector3) -> void:
	bolt.path.insert(1, at)
	if bolt.path.size() > MAX_BENDS + 2:
		bolt.path.resize(MAX_BENDS + 2)

## Onde a bola bateu: o cruzamento do caminho por onde vinha com aquele por onde vai (ou, se voltou para trás pelo mesmo caminho,
## o ponto a meio do que andou desde o último fotograma).
static func corner(from: Vector3, before: Vector3, to: Vector3, after: Vector3, walked: float) -> Vector3:
	var d := to - from
	var cross := before.x * after.z - before.z * after.x
	if absf(cross) > 0.05:
		var ahead := (d.x * after.z - d.z * after.x) / cross
		return from + before * clampf(ahead, 0.0, maxf(walked, d.length()) + 0.4)
	return from + before * maxf(0.0, (d.dot(before) + walked) * 0.5)

## Um traço de luz pelos pontos dados. Com `jag` é um relâmpago: parte-se em bocados que saltam para os lados até essa distância.
func stroke(points: Array, radius: float, color: Color, life: float, jag: float = 0.0) -> void:
	if strokes.size() >= MAX_STROKES:
		strokes.remove_at(0)
	var line := Stroke.new()
	line.ends = PackedVector3Array(points)
	if lift != 0.0:
		for i in line.ends.size():
			line.ends[i].y += lift
	line.path = line.ends
	line.radius = radius
	line.color = color
	line.life = life
	line.ttl = life
	line.jag = jag
	line.seed_ = randf()
	strokes.append(line)

## O golpe de uma lâmina: varre de um lado (`side`, 1 = da direita) ao outro, à frente de `who`, e fica um instante no ar.
func sweep(who: Node3D, height: float, way: Vector3, side: float, form: int, color: Color, size: float = 1.0) -> void:
	var one := Sweep.new()
	one.who = who
	one.height = height
	one.way = Vector3(way.x, 0, way.z).normalized()
	one.side = side
	one.form = form
	one.reach = Forms.REACH.get(form, 1.4) * size
	one.color = color
	one.seed_ = randf()
	sweeps.append(one)
	if sweeps.size() > 12:
		sweeps.remove_at(0)

func _strike(line: Stroke) -> void:
	line.path = PackedVector3Array([line.ends[0]])
	for k in line.ends.size() - 1:
		var a := line.ends[k]
		var b := line.ends[k + 1]
		var side := (b - a).cross(Vector3.UP).normalized()
		if side.length() < 0.1:
			side = Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
		var other := (b - a).cross(side).normalized()
		var steps := clampi(int(a.distance_to(b) / 0.42), 4, 11)
		for i in range(1, steps):
			var t := i / float(steps)
			line.path.append(a.lerp(b, t) + (side * randf_range(-1.0, 1.0) + other * randf_range(-0.6, 0.6)) * line.jag)
		line.path.append(b)
	line.seen = randf_range(0.65, 1.0)

## Fecha o fotograma: as bolas que já não existem passam a morrer no impacto, e desenha tudo.
func settle(dt: float) -> void:
	for id in bolts.keys():
		if not _seen.has(id):
			var bolt: Bolt = bolts[id]
			bolts.erase(id)
			bolt.path[0] += bolt.way * bolt.speed * minf(dt, 0.02)
			dying.append(bolt)
	_seen.clear()
	for k in range(dying.size() - 1, -1, -1):
		var bolt: Bolt = dying[k]
		bolt.spent += bolt.speed * dt
		if bolt.spent >= (bolt.length if bolt.form == 0 else maxf(bolt.length, DEATH)):
			dying.remove_at(k)
	for k in range(strokes.size() - 1, -1, -1):
		var line := strokes[k]
		line.ttl -= dt
		if line.ttl <= 0.0:
			strokes.remove_at(k)
			continue
		if line.jag > 0.0:
			line.beat -= dt
			if line.beat <= 0.0:
				line.beat = BEAT
				_strike(line)
	var n := 0
	for bolt in bolts.values():
		n = _write(bolt, n) if bolt.form == 0 else _write_thing(bolt, n)
	for bolt in dying:
		n = _write(bolt, n) if bolt.form == 0 else _write_thing(bolt, n)
	for k in range(sweeps.size() - 1, -1, -1):
		var one := sweeps[k]
		one.age += dt
		if one.age > SWEEP_LIFE or not is_instance_valid(one.who):
			sweeps.remove_at(k)
		elif n < CAPACITY:
			var middle: Vector3 = one.who.position + Vector3.UP * one.height
			n = _piece(n, middle, middle + one.way * one.reach, Vector3(0.1, one.form * 8, one.seed_ * 0.99 + (2.0 if one.side < 0.0 else 0.0)), Vector3(0, 1, 3), Color(vivid(one.color), one.color.a), Color(0, one.age, one.reach, 0))
	for line in strokes:
		var left := line.ttl / line.life
		var paint := Color(vivid(line.color), minf(left * 1.8, 1.0) * line.seen)
		var shape := Vector3(line.radius * (0.45 + 0.55 * left), 0.0, line.seed_)
		for k in line.path.size() - 1:
			if n >= CAPACITY:
				break
			n = _piece(n, line.path[k], line.path[k + 1], shape, Vector3(1.0, 1.0, 0.0), paint, Color(0, 0, 1, 0))
	multimesh.visible_instance_count = n

## Desenha uma rajada minúscula por uns instantes, para a placa gráfica preparar o shader antes do primeiro disparo.
func warm(at: Vector3) -> void:
	var bolt := Bolt.new()
	bolt.path = PackedVector3Array([at, at + Vector3(0.004, 0, 0)])
	bolt.length = 0.02
	bolt.radius = 0.001
	bolt.speed = 0.15
	dying.append(bolt)

func clear() -> void:
	strokes.clear()
	bolts.clear()
	dying.clear()
	sweeps.clear()
	_seen.clear()
	multimesh.visible_instance_count = 0

func _write(bolt: Bolt, n: int) -> int:
	var paint := vivid(bolt.color)
	var floor_paint := Color(bolt.team, 0.42 * (0.5 if bolt.ghost else 1.0))
	var custom := Color(1.0 if bolt.charged else 0.0, bolt.age, bolt.length, 1.0 if bolt.ghost else 0.0)
	var done := 0.0                           # do que já se desenhou, a contar da cabeça
	var left := bolt.length - bolt.spent       # (o que já entrou no impacto falta à cauda)
	var k := 0
	while k + 1 < bolt.path.size() and left > 0.001:
		var a := bolt.path[k]
		var b := bolt.path[k + 1]
		var size := a.distance_to(b)
		if size > left:
			b = a.lerp(b, left / size)
			size = left
		if size > 0.004 or k == 0:
			if n + 2 > CAPACITY:
				return n
			var u_head := 1.0 - (done + bolt.spent) / bolt.length
			var u_tail := 1.0 - (done + bolt.spent + size) / bolt.length
			n = _piece(n, b, a, Vector3(bolt.radius, bolt.style, bolt.seed_), Vector3(u_tail, u_head, 0.0), paint, custom)
			n = _piece(n, Vector3(b.x, FLOOR_Y, b.z), Vector3(a.x, FLOOR_Y, a.z), Vector3(bolt.radius, bolt.style, bolt.seed_), Vector3(u_tail, u_head, 1.0), floor_paint, custom)
		done += size
		left -= size
		k += 1
	# O que ficou para trás da cauda já não faz falta.
	if left <= 0.001 and bolt.path.size() > k + 1:
		bolt.path.resize(k + 1)
	return n

## Um corte sai da lâmina grande e grosso, e perde corpo à medida que se afasta dela: cada vez mais estreito (aqui) e mais fino
## (shaders/laser.gdshader, `frail`). Fica sempre com que se veja.
static func tightened(bolt: Bolt) -> float:
	return lerpf(Forms.FIRST, Forms.LAST, worn(bolt)) if Forms.blade(bolt.form) else 1.0

## Quanto já gastou: 0 ao sair, 1 quando chega ao outro lado do campo.
static func worn(bolt: Bolt) -> float:
	return pow(clampf((bolt.gone - 0.9) / Forms.REACHED, 0.0, 1.0), 0.80) if Forms.blade(bolt.form) else 0.0

## O comprimento da carta de uma coisa inteira (o C, visto por trás, é mais fundo).
func _card(bolt: Bolt) -> float:
	if Forms.blade(bolt.form):
		return Forms.SIZE[bolt.form][1] * bolt.radius / Forms.SIZE[bolt.form][0] * (1.42 if bulk > 1.0 else 1.0)
	return Forms.SIZE[bolt.form][1] * bolt.radius

## Uma coisa inteira (shot_forms.gd): a carta dela, na cabeça do caminho e virada para onde vai, o clarão no chão e o rasto, que se
## dobra onde ela fez ricochete. Quando acerta, continua um nada, a desaparecer.
func _write_thing(bolt: Bolt, n: int) -> int:
	if n + 2 > CAPACITY:
		return n
	var paint := vivid(bolt.color)
	paint.a = clampf(1.0 - bolt.spent / DEATH, 0.0, 1.0) ** 1.4
	var code := float(bolt.form * 8 + bolt.style)
	var shape := Vector3(bolt.radius, code, bolt.seed_ * 0.99 + (2.0 if bolt.side < 0.0 else 0.0))
	var custom := Color(1.0 if bolt.charged else 0.0, bolt.age, worn(bolt) if Forms.blade(bolt.form) else bolt.length, 1.0 if bolt.ghost else 0.0)
	var card := _card(bolt)
	var head: Vector3 = bolt.path[0] + bolt.way * (minf(bolt.spent, 0.5) * 0.45)
	n = _piece(n, head - bolt.way * card, head, shape, Vector3(0, 1, 0), paint, custom)
	var glow := Vector3(head.x, FLOOR_Y, head.z)
	n = _piece(n, glow - bolt.way * 0.45, glow, Vector3(0.095 * (bolt.radius / Forms.SIZE[bolt.form][0]), 0, bolt.seed_), Vector3(0.6, 1, 1), Color(bolt.team, 0.26 * paint.a * (0.5 if bolt.ghost else 1.0)), custom)
	var done := bolt.spent
	var skip := card * 0.85                    # onde ela acaba e começa o rasto
	var trail := maxf(bolt.length - skip, 0.01)
	var left := bolt.length - bolt.spent
	custom.b = trail
	var k := 0
	while k + 1 < bolt.path.size() and left > 0.001:
		var a := bolt.path[k]
		var b := bolt.path[k + 1]
		var size := a.distance_to(b)
		if size > left:
			b = a.lerp(b, left / size)
			size = left
		if done + size > skip + 0.004 and not Forms.blade(bolt.form):
			if n >= CAPACITY:
				return n
			var from := maxf(skip - done, 0.0)
			n = _piece(n, b, a.lerp(b, from / size), shape, Vector3(1.0 - (done + size - skip) / trail, 1.0 - (done + from - skip) / trail, 2.0), paint, custom)
		done += size
		left -= size
		k += 1
	if left <= 0.001 and bolt.path.size() > k + 1:
		bolt.path.resize(k + 1)
	return n

func _piece(n: int, tail: Vector3, head: Vector3, shape: Vector3, ends: Vector3, paint: Color, custom: Color) -> int:
	multimesh.set_instance_transform(n, Transform3D(Basis(head - tail, shape, ends), tail))
	multimesh.set_instance_color(n, paint)
	multimesh.set_instance_custom_data(n, custom)
	return n + 1

## Como está a ser desenhada a bola `id` (para os testes): cor, equipa, estilo, comprimento, raio e se está carregada.
func look_of(id: int) -> Dictionary:
	var bolt: Bolt = bolts.get(id)
	return {} if bolt == null else {"color": bolt.color, "team": bolt.team, "style": bolt.style, "length": bolt.length, "radius": bolt.radius, "charged": bolt.charged, "ghost": bolt.ghost, "path": bolt.path, "form": bolt.form, "side": bolt.side, "gone": bolt.gone, "worn": worn(bolt)}
