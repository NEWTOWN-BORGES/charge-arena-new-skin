extends SceneTree
## Castle Siege: o mapa e os dois castelos montam-se, os castelos são iguais (jogo justo)
## e cada tijolo tem 3 vidas.
const Config = preload("res://scripts/castle_siege/siege_config.gd")
const CastleSiege = preload("res://scripts/castle_siege/castle_siege.gd")

func _initialize() -> void: call_deferred("run")

func run() -> void:
	var cs = CastleSiege.new()
	root.add_child(cs)   # _ready monta o mapa e os castelos
	var blue: int = cs.team_bricks[Config.TEAM_BLUE].size()
	var red: int = cs.team_bricks[Config.TEAM_RED].size()
	assert(blue > 500, "o castelo azul tem tijolos")
	assert(blue == red, "os dois castelos têm o mesmo número de tijolos")
	var b = cs.team_bricks[Config.TEAM_RED][0]
	assert(b.lives == Config.BRICK_LIVES, "cada tijolo nasce com 3 vidas")
	assert(not b.take_damage(1), "1.º tiro não parte")
	assert(not b.take_damage(1), "2.º tiro não parte")
	assert(b.take_damage(1), "3.º tiro parte o tijolo")
	print("CASTLE SIEGE MAPA OK: ", blue, " + ", red, " tijolos")
	cs.free()
	quit()
