extends RefCounted
## O que o jogador quer fazer agora, venha do teclado e rato ou do ecrã tátil.
## Os controlos escrevem aqui; o jogador lê (os toques e cliques ficam em fila até serem lidos).

var move := Vector2.ZERO        # x = direita, y = frente (-1..1)
var sprint := false             # a correr
var jump_held := false          # salto carregado (largar cedo = salto mais baixo)
var crouch_held := false        # agachado enquanto se carrega (teclado)
var crouch_toggle := false      # agachado até voltar a tocar (ecrã tátil)
var fire_held := false          # gatilho carregado: dispara a eito
var _look := Vector2.ZERO       # rotação pendente (rad): x = virar à direita, y = olhar para baixo
var _jumps := 0
var _crouches := 0
var _cameras := 0
var _casts: Array = []          # [{slot (0, 1 ou 2 = ultimate), target}]

func add_look(delta: Vector2) -> void:
	_look += delta

func take_look() -> Vector2:
	var out := _look
	_look = Vector2.ZERO
	return out

func press_jump() -> void:
	_jumps += 1

func press_crouch() -> void:
	_crouches += 1

func press_camera() -> void:
	_cameras += 1

## Lançar a abilidade do lugar `slot` (2 = a ultimate) no alvo `target` (vazio = para onde a
## mira aponta quando sair).
func cast(slot: int, target: Dictionary = {}) -> void:
	_casts.append({"slot": slot, "target": target})

func press_ability(slot: int) -> void:
	cast(slot)

func press_ultimate() -> void:
	cast(2)

func take_casts() -> Array:
	var out: Array = _casts
	_casts = []
	return out

## Larga tudo o que estava carregado (ao abrir a loja, por exemplo).
func release_all() -> void:
	move = Vector2.ZERO
	sprint = false
	jump_held = false
	crouch_held = false
	fire_held = false
	_jumps = 0
	_crouches = 0
	_casts = []

func take_jump() -> bool:
	return _take("_jumps")

func take_crouch() -> bool:
	return _take("_crouches")

func take_camera() -> bool:
	return _take("_cameras")

func wants_crouch() -> bool:
	return crouch_held or crouch_toggle

func _take(counter: String) -> bool:
	var n: int = get(counter)
	if n <= 0:
		return false
	set(counter, n - 1)
	return true
