extends RefCounted
## O movimento da interface, o mesmo do menu da sala de treino: cada ecrã e cada painel entra a
## acender e a crescer um nada (0,3 s, a abrandar no fim), os cartões chegam uns a seguir aos
## outros, e um painel sai a apagar-se. Funciona em qualquer Control, também dentro de
## contentores (mexe na transparência e na escala, não na posição que o contentor lhe dá).

const ENTER_TIME := 0.3
const LEAVE_TIME := 0.14
const FROM_SCALE := 0.965
const STEP := 0.035                 # entre cartões, numa cascata

## `node` entra: de transparente e um pouco mais pequeno até ao normal, depois de `delay` s.
static func enter(node: Control, delay: float = 0.0) -> void:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree():
		return
	_stop(node)
	# The starting pose at once, pivot in the middle: shrunk from its corner, a panel's far
	# edge would move in by the whole shrink.
	_pose(node, 0.0)
	var tween: Tween = node.create_tween()
	node.set_meta("ui_motion", tween)
	if delay > 0.0:
		tween.tween_interval(delay)
	tween.tween_method(func(k: float) -> void:
		if is_instance_valid(node):
			_pose(node, k), 0.0, 1.0, ENTER_TIME)

## Vários a entrar, uns a seguir aos outros (os cartões de uma lista).
static func cascade(nodes: Array, delay: float = 0.0, step: float = STEP) -> void:
	for i in nodes.size():
		enter(nodes[i], delay + float(i) * step)

## `node` sai a apagar-se; no fim chama `done` (por exemplo, esconder o painel).
static func leave(node: Control, done: Callable = Callable()) -> void:
	if node == null or not is_instance_valid(node) or not node.is_inside_tree() or not node.visible:
		if done.is_valid():
			done.call()
		return
	_stop(node)
	var tween: Tween = node.create_tween()
	node.set_meta("ui_motion", tween)
	tween.tween_method(func(k: float) -> void:
		if is_instance_valid(node):
			_pose(node, k), 1.0, 0.0, LEAVE_TIME)
	tween.tween_callback(func() -> void:
		if is_instance_valid(node):
			_pose(node, 1.0)
		if done.is_valid():
			done.call())

## Volta já ao normal (sem animação): para quem precisa do painel inteiro agora.
static func settle(node: Control) -> void:
	if node == null or not is_instance_valid(node):
		return
	_stop(node)
	_pose(node, 1.0)

## A entrada a meio caminho: `k` de 0 (fora) a 1 (no sítio), a abrandar no fim.
static func _pose(node: Control, k: float) -> void:
	var e: float = 1.0 - pow(1.0 - clampf(k, 0.0, 1.0), 3.0)
	node.pivot_offset = node.size * 0.5
	node.scale = Vector2.ONE * lerpf(FROM_SCALE, 1.0, e)
	node.modulate.a = e

static func _stop(node: Control) -> void:
	# (get_meta com um valor por omissão nulo queixa-se quando não há nada guardado.)
	if not node.has_meta("ui_motion"):
		return
	var old = node.get_meta("ui_motion")
	if old is Tween and (old as Tween).is_valid():
		(old as Tween).kill()
	node.remove_meta("ui_motion")
