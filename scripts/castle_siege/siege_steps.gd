extends Node
## Os passos dos robôs do Castle Siege, como nos shooters da Bungie: cada pé que assenta soa de
## onde está (ouvem-se os inimigos a chegar, de que lado e a que distância), mais alto a correr e
## baixinho agachado, e com o som do chão que se pisa — metal (as naves-mãe, o chão dos
## castelos), rocha (os asteroides, os blocos), relva (a floresta, as ilhas) ou areia (o fundo do
## mar). Os próprios passos ouvem-se mais baixo do que os dos outros.

var view
var _last: Dictionary = {}   # robô → quantos passos já deu

func setup(v) -> void:
	view = v

func _process(_dt: float) -> void:
	if view == null or view.audio == null:
		return
	for r in view.robots:
		if not is_instance_valid(r) or r.get("gait") == null:
			continue
		var n: int = int(r.gait.steps)
		var was: int = int(_last.get(r, n))
		_last[r] = n
		if n == was or not bool(r.alive) or not r.is_on_floor():
			continue
		var speed: float = Vector2(r.velocity.x, r.velocity.z).length()
		var db: float = lerpf(-20.0, -7.0, clampf(speed / 7.0, 0.0, 1.0))
		if bool(r.get("crouching")):
			db -= 7.0
		if bool(r.is_local):
			db -= 6.0
		# O mapa pode dizer o chão que tem (o FERRO-VELHO: brawl.step_surface); "river" é a água rasa
		# (a areia do fundo, mais grave e um pouco mais alta).
		var ground: String = view.step_surface(r.global_position) if view.has_method("step_surface") else surface(String(view.map_id), r.global_position, float(view.castle_x()))
		var pitch: float = randf_range(0.92, 1.08)
		if ground == "river":
			ground = "sand"
			pitch *= 0.78
			db += 2.0
		view.audio.play_step("cs_step_%s_%d" % [ground, n % 3], r.global_position, db, pitch)

## O chão debaixo de um ponto, em cada mapa.
static func surface(map_id: String, at: Vector3, castle_x: float) -> String:
	if absf(absf(at.x) - castle_x) < 11.5 and absf(at.z) < 11.5:
		return "metal"   # a área do castelo: o campo hexagonal
	match map_id:
		"espaco":
			return "metal" if absf(at.x) > 38.0 and absf(at.z) < 17.0 else "rock"
		"floresta", "ilhas":
			return "grass"
		"submarina":
			return "sand"
	return "rock"
