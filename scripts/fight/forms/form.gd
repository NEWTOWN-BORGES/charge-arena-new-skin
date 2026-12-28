extends Node3D
## O que uma forma tem de só seu: as artes dos golpes (as funções _nome, chamadas pelo `arte` e pelo `prepara` de fight_moves.gd), a
## defesa, a mecânica e a cena em que desperta. Há uma por robô (form_7.gd…); quem as guarda e chama é fight_forms.gd.
## O que mexe na luta (vida, energia, golpes) só se decide por game.arts.later e pelo tick, para os dois telemóveis fazerem o mesmo.

var game

func _init(p_game) -> void:
	game = p_game

func warm() -> void:
	pass

func clear() -> void:
	pass

func tick(_dt: float) -> void:
	pass

## Depois de os corpos estarem desenhados: o que ele leva na mão.
func carry(_dt: float) -> void:
	pass

## A ultimate só dele, na mesma forma das cenas (fight_cinema.gd); vazia, fica a do robô de sempre.
func ultimate(_cinema) -> Array:
	return []

func begin(_f) -> void:
	pass

func finish(_f) -> void:
	pass

## Um golpe de `att` entrou.
func landed(_att, _vic, _h: Dictionary, _at: Vector3, _way: Vector3, _big: bool) -> void:
	pass

## A defesa dele: abre-se e fecha-se, apara um golpe, e rebenta quando se farta ou quando a defesa é perfeita.
func shield(_f, _on: bool) -> void:
	pass

func shield_hit(_f, _at: Vector3, _way: Vector3) -> void:
	pass

func shield_burst(_f, _att) -> void:
	pass

func jumped(_f) -> void:
	pass

## A cena em que desperta: [[[segundo, o que acontece], ...], quando acaba]. Vazia: a cena de sempre.
func scene(_cinema) -> Array:
	return []

## A cena (a ultimate ou o despertar) acabou.
func hush() -> void:
	pass

## Faz a arte `what`; diz se a conhece.
func act(what: String, args: Array) -> bool:
	if not has_method("_" + what):
		return false
	callv("_" + what, args)
	return true
