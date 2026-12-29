extends RefCounted
## O estalo da corrida: os robôs novos correm como um boneco animado, presos nas poses mais abertas da passada e a passar de
## uma para a outra num instante (robot_motion.gd). Nesse instante as pernas e os braços não se veem: ficam os arcos que
## varreram, rasgados e da cor deles (shaders/robot_smear.gdshader).
##
## Uma malha fixa por robô, com os quatro membros, que só se mostra durante o estalo: a cada imagem mudam as juntas de onde
## cada membro partiu e onde está, e o resto é conta do shader.

const SHADER := preload("res://shaders/robot_smear.gdshader")
const FIGHT := preload("res://shaders/fight_smear.gdshader")
const RINGS := 12             # ao longo do membro
const STEPS := 14             # ao longo do arco
const BANDS := [0.42, 0.64, 0.84, 1.0]      # as tiras viradas para fora do arco, para se ver também de frente
const LEAST := 0.45           # rad: abaixo disto o membro mal mexeu e não se desfaz

var mover                     # só durante follow() ou trail(): guardado, os dois segurar-se-iam um ao outro e nunca saíam da memória
var node: MeshInstance3D
var hidden := [false, false, false, false]
var tone := Color(0, 0, 0, 0)  # puxa as cores dos arcos para esta, tanto quanto o alfa dela

var _mat: ShaderMaterial
var _now := PackedVector3Array()
var _from := PackedVector3Array()
var _wide := [0.1, 0.1, 0.07, 0.07]
var _seed := 0.0

func _init() -> void:
	_now.resize(16)
	_from.resize(16)

## A cada imagem, depois da pose. `at`: há quanto do estalo se partiu (0 a 1; mais de 1 = já acabou e a cauda vem atrás);
## `fresh`: começou agora um passo; `much`: 0 = a andar, sem estalo, 1 = a correr.
func follow(p_mover, at: float, fresh: bool, much: float) -> void:
	mover = p_mover
	_follow(at, fresh, much)
	mover = null

func _follow(at: float, fresh: bool, much: float) -> void:
	if much < 0.05 or at > 1.25:
		_joints()
		_show(false)
		return
	if fresh:
		_from = _now.duplicate()
		_seed = randf()
	_joints()
	if node == null:
		_make()
	node.transform = mover.body.transform.affine_inverse()
	var tail: float = clampf((at - 0.42) / 0.80, 0.0, 1.0)
	var ink: float = much * smoothstep(0.02, 0.20, at)
	var state := PackedVector4Array()
	var any := false
	for k in 4:
		var a: Vector3 = (_from[k * 4 + 2] - _from[k * 4]).normalized()
		var b: Vector3 = (_now[k * 4 + 2] - _now[k * 4]).normalized()
		var swept: float = a.angle_to(b)
		var seen: float = ink * smoothstep(LEAST * 0.5, LEAST, swept) if tail < 1.0 else 0.0
		any = any or seen > 0.01
		state.append(Vector4(tail, seen, fposmod(_seed + k * 0.37, 1.0), float(_wide[k])))
		_hide(k, much > 0.5 and at > 0.20 and at < 0.80 and swept > LEAST)
	node.visible = any
	if any:
		_mat.set_shader_parameter("from_at", _from)
		_mat.set_shader_parameter("now_at", _now)
		_mat.set_shader_parameter("limb", state)

var _past: Array = []         # idade, juntas no espaço do pivô, posição do lutador

## Amostra a mesma fração da passada mesmo a taxas de imagem diferentes.
## Só parte do avanço do corpo entra na cauda, para o arco ficar junto do membro.
func _sample(age: float, pivot: Transform3D) -> PackedVector3Array:
	var i := _past.size() - 1
	while i > 0 and _past[i - 1][0] <= age:
		i -= 1
	var a: Array = _past[i]
	var b: Array = _past[maxi(0, i - 1)]
	var t := clampf((age - a[0]) / maxf(b[0] - a[0], 0.00001), 0.0, 1.0)
	var offset := (a[2] as Vector3).lerp(b[2], t) - pivot.origin
	offset = pivot.basis.inverse() * (offset * 0.24).limit_length(0.38)
	var pose := PackedVector3Array()
	pose.resize(16)
	for j in 16:
		pose[j] = (a[1][j] as Vector3).lerp(b[1][j], t) + offset
	return pose

## Em luta, o rasto usa a pose a meio do gesto para seguir o cotovelo ou o joelho
## mesmo quando o punho ou o pé inverte a direção. A armadura continua intacta.
func trail(p_mover, dt: float, window := 0.085, quiet := -1) -> void:
	if dt <= 0.0:
		return
	var pivot: Transform3D = p_mover.body.get_parent().global_transform
	if dt > window or (not _past.is_empty() and pivot.origin.distance_squared_to(_past.back()[2]) > 2.25):
		forget()
	mover = p_mover
	_joints()
	for p in _past:
		p[0] += dt
	_past.append([0.0, _now.duplicate(), pivot.origin])
	while _past.size() > 2 and (_past[1][0] >= window or _past.size() > 24):
		_past.pop_front()
	if _past.size() == 1:
		mover = null
		return
	var span_t := minf(_past.front()[0], window)
	_from = _sample(span_t, pivot)
	var mid := _sample(span_t * 0.5, pivot)
	var state := PackedVector4Array()
	var any := false
	for k in 4:
		var j := k * 4
		var span := maxf(_now[j].distance_to(_now[j + 1]) + _now[j + 1].distance_to(_now[j + 2]), 0.1)
		var swept := 0.0
		for i in range(j + 1, j + 4):
			var dist := _from[i].distance_to(mid[i]) + mid[i].distance_to(_now[i])
			swept = maxf(swept, dist / span)
		# O braço da lâmina já desenha o seu crescente.
		var seen := smoothstep(0.16, 0.81, swept) if k != quiet else 0.0
		any = any or seen > 0.02
		state.append(Vector4(0.0, seen, float(k) * 0.37, 0.0))
	if any:
		if node == null:
			_make(FIGHT)
		node.transform = mover.body.transform.affine_inverse()
		for k in 4:
			state[k].w = float(_wide[k])
		_mat.set_shader_parameter("from_at", _from)
		_mat.set_shader_parameter("mid_at", mid)
		_mat.set_shader_parameter("now_at", _now)
		_mat.set_shader_parameter("limb", state)
	if node != null:
		node.visible = any
	mover = null

func forget() -> void:
	_past.clear()
	if node != null:
		node.visible = false

func _show(on: bool) -> void:
	if node != null:
		node.visible = on
	for k in 4:
		_hide(k, false)

func _hide(k: int, on: bool) -> void:
	if hidden[k] == on:
		return
	hidden[k] = on
	for piece in _pieces(k):
		piece.visible = not on

## O que desaparece de cada membro: as pernas inteiras, da coxa aos dedos; os braços do ombro para baixo.
func _pieces(k: int) -> Array:
	match k:
		0, 1: return [mover._legs[k]]
		2: return [mover._upper[0]]
	return [mover._upper[1]] + ([mover._fore_r] if mover._fore_r != null else [])

## As juntas dos quatro membros, no espaço do robô (o de body.transform acabado de pôr).
func _joints() -> void:
	var body: Transform3D = mover.body.transform
	for i in 2:
		var leg: Transform3D = body * (mover._legs[i] as Node3D).transform
		var knee: Transform3D = leg * (mover._knees[i] as Node3D).transform
		var foot: Transform3D = knee * (mover._feet[i] as Node3D).transform
		_now[i * 4] = leg.origin
		_now[i * 4 + 1] = knee.origin
		_now[i * 4 + 2] = foot.origin
		_now[i * 4 + 3] = foot * ((mover._hinge[i] as Vector3) + Vector3(0, 0, -0.06 * mover._long))
	var arms: Transform3D = body * (mover._arms as Node3D).transform
	var hand: float = mover._hand_l.position.length()
	var upper: Transform3D = arms * (mover._upper[0] as Node3D).transform
	var fore: Transform3D = upper * (mover._fore_l as Node3D).transform
	_now[8] = upper.origin
	_now[9] = fore.origin
	_now[10] = fore * mover._hand_l.position
	_now[11] = fore * (mover._hand_l.position * 1.32)
	upper = arms * (mover._upper[1] as Node3D).transform
	_now[12] = upper.origin
	if mover._fore_r != null:
		var gun: Transform3D = arms * (mover._fore_r as Node3D).transform
		_now[13] = gun.origin
		_now[14] = gun * (mover._barrel * hand)
		_now[15] = gun * (mover._barrel * hand * 1.32)
	else:
		_now[13] = upper * (mover._elbow - (mover._upper[1] as Node3D).position)
		_now[14] = _now[13]
		_now[15] = _now[13]

# ---- a malha ----
func _make(shader: Shader = SHADER) -> void:
	var at := PackedVector3Array()
	var uv := PackedVector2Array()
	var who := PackedVector2Array()
	var tint := PackedColorArray()
	var index := PackedInt32Array()
	for k in 4:
		var coats: Array = _coats(k).map(func(c): return c.lerp(Color(tone, 1.0), tone.a))
		# Duas folhas, uma de cada lado do membro, e as tiras viradas para fora.
		for side in [-1.0, 1.0]:
			var base: int = at.size()
			for i in STEPS + 1:
				for j in RINGS + 1:
					var u: float = lerpf(0.10, 1.0, float(j) / RINGS)
					at.append(Vector3(side, u, float(i) / STEPS))
					uv.append(Vector2(float(i) / STEPS, u + 0.013 * side))
					who.append(Vector2(k, 0.0))
					tint.append(coats[mini(int(u * coats.size()), coats.size() - 1)])
			_grid(index, base, STEPS, RINGS)
		for b in BANDS.size():
			var from: int = at.size()
			for i in STEPS + 1:
				for j in 2:
					at.append(Vector3(j * 2.0 - 1.0, BANDS[b], float(i) / STEPS))
					uv.append(Vector2(float(i) / STEPS, 2.0 + b * 0.5 + j * 0.22))
					who.append(Vector2(k, 1.0))
					tint.append(coats[mini(int(float(BANDS[b]) * coats.size()), coats.size() - 1)])
			_grid(index, from, STEPS, 1)
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = who
	arrays[Mesh.ARRAY_COLOR] = tint
	arrays[Mesh.ARRAY_INDEX] = index
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_mat = ShaderMaterial.new()
	_mat.shader = shader
	node = MeshInstance3D.new()
	node.name = "Smear"
	node.mesh = mesh
	node.material_override = _mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var span: float = mover._tall * 1.3
	node.custom_aabb = AABB(Vector3(-span, -span * 0.3, -span), Vector3(span * 2.0, span * 1.8, span * 2.0))
	node.visible = false
	mover.body.add_child(node)

func _grid(index: PackedInt32Array, base: int, rows: int, columns: int) -> void:
	for i in rows:
		for j in columns:
			var a: int = base + i * (columns + 1) + j
			index.append_array([a, a + 1, a + columns + 1, a + 1, a + columns + 2, a + columns + 1])

## As cores de um membro, da anca à ponta, em oito alturas: em cada uma, a do material que lá tem mais malha
## ("coats", de Robots.merged), com vantagem para as claras: riscos pretos pareciam sujidade. E, já agora, a grossura dele.
func _coats(k: int) -> Array:
	var chain: Array = []
	if k < 2:
		chain = [mover._legs[k], mover._knees[k], mover._feet[k]]
	elif k == 2:
		chain = [mover._upper[0], mover._fore_l, mover._hand_l]
	else:
		chain = [mover._upper[1], mover._fore_r, mover._gun]
	var out: Array = []
	var wide := 0.0
	for step in 3:
		var skin: MeshInstance3D = chain[step].get_node_or_null("Robot_paint") if chain[step] != null else null
		var coats: Array = skin.mesh.get_meta("coats", []) if skin != null and skin.mesh != null else []
		if skin != null and skin.mesh != null:
			var box: Vector3 = skin.mesh.get_aabb().size
			wide = maxf(wide, minf(box.x, box.z) * 0.36)
		var bins: int = [3, 3, 2][step]
		var top := -INF
		var low := INF
		for c in coats:
			top = maxf(top, c[2])
			low = minf(low, c[1])
		for b in bins:
			var y: float = lerpf(top, low, (b + 0.5) / bins)
			var best := -1.0
			var tone: Color = out[-1] if not out.is_empty() else Color(0.75, 0.75, 0.75)
			for c in coats:
				var weight: float = float(c[0]) / maxf(c[2] - c[1], 0.02) * ((c[3] as Color).get_luminance() + 0.01) if y >= c[1] and y <= c[2] else 0.0
				if weight > best:
					best = weight
					tone = c[3]
			out.append(Color(tone.r, tone.g, tone.b))
	_wide[k] = maxf(wide, 0.03) * mover.body.scale.y
	return out
