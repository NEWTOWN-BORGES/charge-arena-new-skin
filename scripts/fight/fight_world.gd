extends Node3D
## O mundo que cada forma traz (chamado por fight_forms.gd): as coisas que nascem à volta do campo quando a onda lhes toca, que batem com
## a música e com os golpes, e que se recolhem quando a forma acaba. Cada mundo é uma lista (WORLDS): que malhas, quantas, onde e de que
## tamanho; as malhas vêm de tools/blender/luta_mundos.py. O BROTO tem o seu jardim à parte (fight_garden.gd).

const SKIN := preload("res://shaders/fight_mundo.gdshader")
const KIT := "res://art/fight/mundo_%s.glb"
const NOISE := preload("res://art/fps/ruido.png")

## `fora` são metros para lá da barreira, `alto` a altura a que ficam e `grande` o tamanho (a que se junta o tamanho do campo). `poucas` é
## quantas ficam nos telemóveis mais fracos. `chao`: espalhadas pelo campo todo. `olha`: viradas para o meio. `bate`: batem com a música e
## com os golpes. `acende`: de vez em quando relampejam por dentro. `roda`: andam às voltas ao campo, com o nariz para onde vão (voltas por
## segundo). `gira`, `boia`, `foge` e `nada` (1 um peixe, -1 uma baleia) são do sombreador.
const WORLDS := {
	7: {"kit": "ceu", "luz": "ffe08a", "trovoada": true, "compasso": 0.41379, "coisas": [
		{"malhas": ["nuvem0", "nuvem1", "nuvem2"], "quantas": 26, "poucas": 15, "fora": [0.7, 2.3], "alto": [-0.55, -0.15], "grande": [1.7, 2.7], "acende": true, "boia": 0.05},
		{"malhas": ["nuvem1", "nuvem2"], "quantas": 16, "poucas": 7, "fora": [10.0, 22.0], "alto": [-1.0, 8.0], "grande": [2.6, 4.4], "acende": true, "boia": 0.22},
		{"malhas": ["taiko0"], "quantas": 6, "poucas": 3, "fora": [1.5, 1.7], "alto": [0.10, 0.10], "grande": [1.50, 1.60], "olha": true, "bate": true, "meio": true},
		{"malhas": ["portal0"], "quantas": 2, "poucas": 2, "fora": [2.6, 2.6], "alto": [0.0, 0.0], "grande": [1.70, 1.70], "olha": true},
		{"malhas": ["lanterna0"], "quantas": 14, "poucas": 7, "fora": [0.6, 3.2], "alto": [2.3, 5.0], "grande": [0.75, 1.10], "boia": 0.16},
		{"malhas": ["pagode0"], "quantas": 3, "poucas": 2, "fora": [8.0, 12.0], "alto": [2.6, 6.2], "grande": [2.6, 3.4], "olha": true, "boia": 0.18},
		{"malhas": ["tufo0"], "quantas": 70, "poucas": 28, "chao": true, "alto": [-0.05, 0.0], "grande": [0.55, 1.15], "foge": true},
	]},
	# O mar abriu-se à volta do campo: as ondas de pé, os peixes e a baleia a nadar no ar, os navios às voltas.
	9: {"kit": "mar", "luz": "ffe6a8", "corada": "bff2ff", "compasso": 0.66667, "coisas": [
		{"malhas": ["onda0", "onda1", "onda2"], "quantas": 22, "poucas": 13, "fora": [0.9, 2.2], "alto": [-0.30, -0.08], "grande": [1.20, 1.85], "olha": true},
		{"malhas": ["onda2", "onda0"], "quantas": 10, "poucas": 6, "fora": [9.0, 16.0], "alto": [-1.3, -0.4], "grande": [3.4, 5.2], "olha": true, "boia": 0.25},
		{"malhas": ["ostra0"], "quantas": 6, "poucas": 3, "fora": [1.2, 1.4], "alto": [0.05, 0.05], "grande": [1.15, 1.30], "olha": true, "bate": true, "meio": true},
		{"malhas": ["arco0"], "quantas": 2, "poucas": 2, "fora": [2.7, 2.7], "alto": [0.0, 0.0], "grande": [1.30, 1.30], "olha": true},
		{"malhas": ["medusa0"], "quantas": 14, "poucas": 7, "fora": [0.6, 3.6], "alto": [2.3, 5.2], "grande": [0.9, 1.6], "boia": 0.24},
		{"malhas": ["peixe0", "peixe1"], "quantas": 40, "poucas": 16, "fora": [0.8, 4.0], "alto": [1.4, 4.6], "grande": [0.55, 1.0], "roda": 0.020, "nada": 1.0, "boia": 0.12},
		{"malhas": ["baleia0"], "quantas": 2, "poucas": 1, "fora": [8.0, 11.0], "alto": [5.2, 7.5], "grande": [6.5, 8.5], "roda": -0.0065, "nada": -1.0, "boia": 0.40},
		{"malhas": ["navio0"], "quantas": 3, "poucas": 2, "fora": [6.5, 9.0], "alto": [-0.25, -0.10], "grande": [1.45, 1.90], "roda": 0.0038, "boia": 0.12},
		{"malhas": ["tromba0"], "quantas": 3, "poucas": 2, "fora": [15.0, 21.0], "alto": [-1.0, -0.6], "grande": [8.0, 12.0], "gira": 0.30},
		{"malhas": ["concha0", "estrela0", "coral0"], "quantas": 60, "poucas": 24, "chao": true, "alto": [-0.02, 0.0], "grande": [0.55, 1.05], "foge": true},
	]},
}

var game
var _dice := RandomNumberGenerator.new()
var _made := {}                         # robô base -> {node, of, mats, things, bolt...}
var _peek := 0.0                        # segundos em que as coisas aparecem encolhidas, só para o telemóvel compilar os sombreadores
var _hits: Array = []                   # os golpes que fazem bater os tambores: {t, at, much}
static var _kits := {}

func _init(p_game) -> void:
	game = p_game
	name = "Mundos"
	_dice.seed = 41

static func shapes(kit: String) -> Dictionary:
	if not _kits.has(kit):
		var out := {}
		var scene: Node = load(KIT % kit).instantiate()
		for node in scene.find_children("*", "MeshInstance3D", true, false):
			out[String(node.name)] = (node as MeshInstance3D).mesh
		scene.free()
		_kits[kit] = out
	return _kits[kit]

## Uma peça solta do mundo (os tambores da defesa, o do golpe…) com o mesmo acabamento.
func piece(base: int, what: String) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = shapes(WORLDS[base].kit)[what]
	var mat := ShaderMaterial.new()
	mat.shader = SKIN
	_tint(mat, WORLDS[base])
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

## O que todas as peças de um mundo têm em comum.
static func _tint(mat: ShaderMaterial, what: Dictionary) -> void:
	mat.set_shader_parameter("luzes", _rgb(Color(what.luz)))
	mat.set_shader_parameter("ruido", NOISE)
	if what.has("corada"):
		mat.set_shader_parameter("corada", _rgb(Color(what.corada)))

static func _rgb(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

func warm(base: int) -> void:
	if not WORLDS.has(base):
		return
	var w := _build(base)
	# A malha é reutilizada na desforra. A placa gráfica ainda pode ter os tamanhos da ronda anterior.
	for g in w.things:
		g.k = 0.0
		g.was = 0.0
		g.beat = 0.0
		(g.mm as MultiMesh).set_instance_custom_data(int(g.n), Color(1.3, g.tone.x, g.tone.y, 0.0))
	w.node.visible = true
	_peek = 0.4

func _build(base: int) -> Dictionary:
	if _made.has(base) and _made[base].of == game.map:
		return _made[base]
	if _made.has(base):
		_made[base].node.queue_free()
	var what: Dictionary = WORLDS[base]
	var rich: bool = game.quality_level > 1
	var wide: float = game.map.wall
	var large := clampf(wide / 11.0, 0.85, 1.55)
	var root := Node3D.new()
	root.name = "Mundo%d" % base
	root.visible = false
	add_child(root)
	var dice := RandomNumberGenerator.new()
	dice.seed = 900 + base
	var things: Array = []
	var mats: Array = []
	var wheels: Array = []                  # as que andam às voltas: [material, voltas por segundo]
	for one in what.coisas:
		var many: int = one.quantas if rich else one.poucas
		var by_shape := {}
		var turn := dice.randf() * TAU
		for k in many:
			var kind: String = one.malhas[k % (one.malhas as Array).size()]
			var at: Vector3
			var out: Vector3
			if one.get("chao", false):
				var a := dice.randf() * TAU
				out = Vector3(cos(a), 0, sin(a))
				at = out * sqrt(dice.randf_range(0.02, 1.0)) * (wide - 0.4)
			else:
				# À roda, por igual, com um pequeno desvio; as que ficam ao meio do intervalo não têm desvio nenhum.
				var a: float = turn + TAU * (k + (0.0 if one.get("meio", false) or many < 3 else dice.randf_range(-0.30, 0.30))) / many
				out = Vector3(cos(a), 0, sin(a))
				at = out * (wide + dice.randf_range(one.fora[0], one.fora[1]) * large)
			at.y = dice.randf_range(one.alto[0], one.alto[1]) * large
			var size: float = dice.randf_range(one.grande[0], one.grande[1]) * (1.0 if one.get("chao", false) else large)
			var yaw: float = atan2(-out.x, -out.z) if one.get("olha", false) else dice.randf() * TAU
			if one.has("roda"):
				yaw = atan2(out.z, -out.x) + (PI if one.roda < 0.0 else 0.0)
			if not by_shape.has(kind):
				by_shape[kind] = []
			by_shape[kind].append({"at": at, "size": size, "k": 0.0, "was": -1.0, "beat": 0.0, "far": at.length(), "tone": Vector2(dice.randf(), dice.randf()),
				"form": Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at), "bate": one.get("bate", false), "acende": one.get("acende", false), "chao": one.get("chao", false), "next": dice.randf_range(0.5, 5.0), "roda": one.get("roda", 0.0)})
		var mat := ShaderMaterial.new()
		mat.shader = SKIN
		mat.set_shader_parameter("enxame", 1.0)
		mat.set_shader_parameter("boia", one.get("boia", 0.0))
		mat.set_shader_parameter("gira", one.get("gira", 0.0))
		mat.set_shader_parameter("foge", 1.0 if one.get("foge", false) else 0.0)
		mat.set_shader_parameter("nada", one.get("nada", 0.0))
		_tint(mat, what)
		mats.append(mat)
		if one.has("roda"):
			wheels.append([mat, one.roda])
		for kind in by_shape:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_colors = true                      # sem isto o telemóvel lê a cor das malhas a preto
			mm.use_custom_data = true
			mm.mesh = shapes(what.kit)[kind]
			var list: Array = by_shape[kind]
			mm.instance_count = list.size()
			for n in list.size():
				mm.set_instance_transform(n, list[n].form)
				mm.set_instance_color(n, Color.WHITE)
				mm.set_instance_custom_data(n, Color(1.3, list[n].tone.x, list[n].tone.y, 0.0))
				list[n].mm = mm
				list[n].n = n
				things.append(list[n])
			var node := MultiMeshInstance3D.new()
			node.multimesh = mm
			node.material_override = mat
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.custom_aabb = AABB(Vector3(-40, -6, -40), Vector3(80, 32, 80))
			root.add_child(node)
	_made[base] = {"node": root, "of": game.map, "mats": mats, "things": things, "what": what, "bolt": 1.5, "open": false, "rest": 0.0, "wheels": wheels, "clock": 1.0}
	return _made[base]

func open(base: int) -> void:
	if not WORLDS.has(base):
		return
	var w := _build(base)
	w.open = true
	w.node.visible = true
	for g in w.things:
		g.k = 0.0

## Fecha o de `base` (-1: todos).
func shut(base := -1) -> void:
	for b in _made:
		if _made[b].open and base in [b, -1]:
			_made[b].open = false
			_made[b].rest = 1.0                    # o tempo de as coisas se encolherem

func on(base: int) -> bool:
	return _made.has(base) and _made[base].open

## Um golpe forte: a onda passa pelos tambores à volta do campo e eles respondem, uns a seguir aos outros.
func pulse(at: Vector3, much := 1.0) -> void:
	if _hits.size() < 6 and _made.values().any(func(w): return w.open):
		_hits.append({"t": 0.0, "at": at * Vector3(1, 0, 1), "much": much})

## Chamado por fight_forms.gd em cada imagem: as camadas que se veem, por robô base (de onde veio a onda de cada uma, até onde chegou e
## por onde passa a fronteira), e quão escura está a cena.
func bloom(lays: Dictionary, night: float, dt: float) -> void:
	_peek -= dt
	for h in _hits:
		h.t += dt
	while not _hits.is_empty() and float(_hits[0].t) > 1.4:
		_hits.pop_front()
	for base in _made:
		var w: Dictionary = _made[base]
		if w.of != game.map:
			w.node.visible = false
			continue
		if not w.node.visible:
			continue
		w.rest = maxf(float(w.rest) - dt, 0.0)
		if not w.open and float(w.rest) <= 0.0:
			w.node.visible = _peek > 0.0
			continue
		_grow(w, lays.get(base, {}), night, dt)

func _grow(w: Dictionary, lay: Dictionary, night: float, dt: float) -> void:
	var _open: bool = w.open
	var feet: Array = game.forms.fighters()
	for mat in w.mats:
		mat.set_shader_parameter("noite", night)
		mat.set_shader_parameter("pe_a", feet[0] if feet.size() > 0 else Vector3.ONE * 99.0)
		mat.set_shader_parameter("pe_b", feet[1] if feet.size() > 1 else Vector3.ONE * 99.0)
	# A música marca o compasso; as pancadas fortes correm o anel.
	var beat := 0.0
	if _open:
		var tape: AudioStreamPlayer = game.sound._tunes[game.sound._tune]
		var there: float = tape.get_playback_position() if tape.playing else Time.get_ticks_msec() * 0.001
		beat = pow(1.0 - fposmod(there / float(w.what.compasso), 1.0), 5.0) * 0.55
	var eye: Vector3 = game.camera.global_position * Vector3(1, 0, 1)
	var look: Vector3 = (feet[0] if feet.size() > 0 else Vector3.ZERO) * Vector3(1, 0, 1)
	var line := look - eye
	var far := maxf(line.length(), 0.01)
	w.clock += dt
	for one in w.wheels:
		one[0].set_shader_parameter("volta", float(w.clock) * float(one[1]))
	for g in w.things:
		var here: Vector3 = g.at * Vector3(1, 0, 1)
		if g.roda != 0.0:
			here = here.rotated(Vector3.UP, float(w.clock) * float(g.roda) * (0.7 + 0.6 * float(g.tone.x)) * TAU)
		var free := true
		if not g.chao:
			# As que ficarem entre a câmara e a luta encolhem-se.
			free = game.forms.unobstructed(eye, here, feet, 1.15 * float(g.size) + 0.4, 1.9 * float(g.size))
		var want: float = 1.0 if _open and free and game.forms.holds(lay, here) else 0.0
		g.k = move_toward(float(g.k), want, dt * (1.6 if want > 0.5 else (3.4 if free else 12.0)))
		var lit := 0.0
		if g.bate:
			lit = beat
			for h in _hits:
				var late: float = float(h.t) - (h.at as Vector3).distance_to(here) / 34.0
				if late > 0.0:
					lit = maxf(lit, float(h.much) * exp(-late * 6.0))
		elif g.acende and _open:
			g.next -= dt
			if g.next <= 0.0:
				g.next = _dice.randf_range(2.5, 9.0)
				g.beat = 1.0
			g.beat = maxf(float(g.beat) - dt * 3.4, 0.0)
			lit = float(g.beat) * (0.55 + 0.45 * sin(float(g.beat) * 26.0))
			for h in _hits:
				if float(h.much) > 0.8:
					lit = maxf(lit, 0.5 * exp(-float(h.t) * 7.0))
		g.beat_now = lit
		if absf(float(g.k) + lit * 3.0 - float(g.was)) > 0.004:
			g.was = float(g.k) + lit * 3.0
			(g.mm as MultiMesh).set_instance_custom_data(int(g.n), Color(1.3 * (1.0 - float(g.k)), g.tone.x, g.tone.y, lit))
	if _open and w.what.get("trovoada", false) and game.forms.much > 0.8:
		w.bolt -= dt
		if w.bolt <= 0.0:
			w.bolt = _dice.randf_range(2.2, 5.5)
			_far_bolt(line / far, Color(w.what.luz))

## Um raio a sério, lá ao fundo, do lado para onde a câmara olha.
func _far_bolt(ahead: Vector3, tone: Color) -> void:
	var a := atan2(ahead.x, ahead.z) + _dice.randf_range(-0.85, 0.85)
	var spot := Vector3(sin(a), 0, cos(a)) * (float(game.map.wall) + _dice.randf_range(9.0, 20.0))
	var list: Array = []
	var x := 0.0
	for k in 8:
		x += _dice.randf_range(-1.1, 1.1)
		list.append(spot + Vector3(cos(a), 0, -sin(a)) * x + Vector3(0, 17.0 - 17.5 * k / 7.0, 0))
	game.look.bolts.stroke(list, 0.10, tone.lerp(Color.WHITE, 0.45), 0.30, 0.55)
	game.sound.at("trovao", spot, 0.22, _dice.randf_range(0.62, 0.85))

func clear() -> void:
	_hits.clear()
	_peek = 0.0
	for base in _made:
		_made[base].open = false
		_made[base].rest = 0.0
		_made[base].node.visible = false
