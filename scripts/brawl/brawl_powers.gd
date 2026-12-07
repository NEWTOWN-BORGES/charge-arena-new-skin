extends Node3D
## As 15 abilidades do MATA-MATA (SiegePowers.BRAWL), feitas para este modo: todos contra todos, vista
## de cima, arbustos que escondem, o rio, os bichos dos covis e os barões.
##
##   BUMERANGUE  uma serra vai e volta (acerta à ida e à volta)
##   RADAR       mostra os inimigos até 20 m, mesmo nos arbustos
##   ARBUSTO     um arbusto à tua volta (esconde como os do mapa)
##   ISCO        uma cópia holográfica tua que corre e atrai os tiros (bots e mira automática)
##   MARCA       o marcado não se esconde e leva +30%; destruído marcado dá +80 moedas
##   TROCA       trocas de lugar com o primeiro inimigo na linha
##   DRONE       voa até ao inimigo mais perto e rebenta
##   BARRIL      um barril que rebenta quando alguém lhe acerta (o abate é de quem o rebentou)
##   SURPRESA    uma caixa de vida falsa que rebenta no primeiro inimigo que lhe toca
##   ECO         3 s depois voltas ao sítio onde estavas e recuperas 40% do dano levado
##   PORTAL      dois portais ligados durante 8 s
##   ISCA        os bichos perto da isca atacam o robô mais perto dela
##   CHOQUE      eletrifica a água: dano e lentidão a quem está no rio e nos lagos
##   DOMADOR     o bicho pequeno mais perto passa a ser teu (os abates dele são teus)
##   PROVOCAÇÃO  bots e bichos perto só te atacam a ti, e levas menos dano
##
## Tudo é feito de peças simples (esferas, cilindros, anéis), leves para o Redmi 15C; os efeitos e os
## sons são os do jogo (SiegeFx, SiegeAudio). O brawl.gd lê `in_bush`, `is_revealed`, `credit`,
## `mark_bonus` e `decoys`; os bots (brawl_bot) leem `decoys`, `enemies_in_water`, `tameable` e
## `monsters_near`; os bichos (brawl_monster) leem `damage_mult`.

const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")

const WATER_Y := -0.22             # abaixo disto, os pés estão na água (o fundo do rio e dos lagos)
const BUSH_RADIUS := 2.5
const BUSH_TIME := 6.0
const DECOY_RUN := 10.0
const DECOY_SPEED := 7.0
const DECOY_TIME := 5.0
const DECOY_HP := 60.0
const TAME_REACH := 9.0
const TAME_TIME := 15.0
const SHOCK_TIME := 3.0
const SHOCK_DPS := 12.0
const RADAR_REACH := 20.0
const RADAR_TIME := 5.0
const MARK_RANGE := 22.0
const MARK_TIME := 6.0
const MARK_BONUS := 80
const SWAP_RANGE := 16.0
const SAW_RANGE := 13.0
const SAW_SPEED := 17.0
const SAW_DAMAGE := 22.0
const BAIT_REACH := 12.0
const BAIT_TIME := 6.0
const TRAP_TIME := 30.0
const TRAP_DAMAGE := 40.0
const BARREL_RADIUS := 3.5
const BARREL_DAMAGE := 45.0
const BARREL_TIME := 25.0
const PORTAL_TIME := 8.0
const PORTAL_REACH := 14.0
const ECHO_TIME := 3.0
const ECHO_HEAL := 0.4
const DRONE_REACH := 20.0
const DRONE_SPEED := 10.0
const DRONE_DAMAGE := 35.0
const TAUNT_TIME := 3.0
const TAUNT_REACH := 10.0

var game
var bushes: Array = []            # {pos, until, node, age}
var decoys: Array = []            # os iscos (contam como robôs para a mira e para os bots)
var revealed: Dictionary = {}     # alvo -> até quando se vê (RADAR, MARCA)
var marks: Dictionary = {}        # alvo -> {by, until}
var taunts: Dictionary = {}       # quem provoca -> até quando
var _saws: Array = []
var _drones: Array = []
var _barrels: Array = []
var _portals: Array = []
var _echoes: Array = []
var _shocks: Array = []
var _baits: Array = []
var _pulses: Array = []           # anéis que crescem (RADAR, PROVOCAÇÃO, CHOQUE)
var _clock := 0.0

func setup(p_game) -> void:
	game = p_game
	name = "PoderesMataMata"

# ---------------------------------------------------------------- lançar

## Lança `id` de `c` no alvo `t` (o da mira). false: não fez nada (e não gasta a espera).
func cast(c, id: String, t: Dictionary) -> bool:
	if c == null or not is_instance_valid(c) or not bool(c.alive):
		return false
	match id:
		"bumerangue":
			return _saw(c, t)
		"radar":
			return _radar(c)
		"arbusto":
			return _bush(c)
		"isco":
			return _decoy(c, t)
		"marca":
			return _mark(c, t)
		"troca":
			return _swap(c, t)
		"drone":
			return _drone(c)
		"barril":
			return _barrel(c, t)
		"surpresa":
			return _trap(c, t)
		"eco":
			return _echo(c)
		"portal":
			return _portal(c, t)
		"isca":
			return _bait(c, t)
		"choque_rio":
			return _shock(c)
		"domador":
			return _tame(c)
		"provocar":
			return _taunt(c)
	return false

# ---------------------------------------------------------------- o que os outros perguntam

## Um ponto dentro de um arbusto de bolso?
func in_bush(pos: Vector3) -> bool:
	for b in bushes:
		if Vector2(pos.x - b.pos.x, pos.z - b.pos.z).length() <= BUSH_RADIUS:
			return true
	return false

## Este alvo está à vista de todos (RADAR, MARCA)?
func is_revealed(r) -> bool:
	return float(revealed.get(r, -1.0)) > _clock

## Os alvos revelados agora (para as marcas na beira do ecrã).
func revealed_targets() -> Array:
	var out: Array = []
	for r in revealed:
		if is_instance_valid(r) and bool(r.alive) and float(revealed[r]) > _clock:
			out.append(r)
	return out

## O dano que um bicho marcado leva a mais.
func damage_mult(target) -> float:
	return 1.3 if marks.has(target) and float(marks[target].until) > _clock else 1.0

## Quem fica com o abate: um bicho domado dá-o ao dono.
func credit(killer):
	if killer != null and is_instance_valid(killer) and killer.get("tamer") != null and is_instance_valid(killer.tamer):
		return killer.tamer
	return killer

## Destruído marcado: +MARK_BONUS moedas para quem marcou (devolve quem marcou, ou nada).
func mark_bonus(victim):
	if not marks.has(victim):
		return null
	var m: Dictionary = marks[victim]
	marks.erase(victim)
	var by = m.by
	if float(m.until) < _clock or by == null or not is_instance_valid(by) or by.get("kit") == null:
		return null
	by.kit.earn(MARK_BONUS)
	if game.combat != null:
		game.combat.show_coins(by, victim.global_position + Vector3(0, 2.0, 0), MARK_BONUS)
	if by == game.player and game.pad != null and not bool(game.get("spectator")):
		game.pad.toast("MARCA CUMPRIDA · +%d" % MARK_BONUS)
	return by

## Os inimigos de `c` na água a menos de `reach` m (para os bots usarem o CHOQUE).
func enemies_in_water(c, reach: float) -> int:
	var n := 0
	for r in _enemies(c):
		if r.global_position.y < WATER_Y and r.global_position.distance_to(c.global_position) <= reach:
			n += 1
	return n

## O bicho pequeno que `c` pode domar (o mais perto, até TAME_REACH), ou nada.
func tameable(c):
	var best = null
	var best_d := TAME_REACH
	for m in game.monsters:
		if not is_instance_valid(m) or not bool(m.alive) or m.boss or m.get("tamer") != null:
			continue
		var d: float = m.global_position.distance_to(c.global_position)
		if d < best_d:
			best_d = d
			best = m
	return best

## Quantos bichos vivos (não domados) a menos de `reach` m de `at`.
func monsters_near(at: Vector3, reach: float) -> int:
	var n := 0
	for m in game.monsters:
		if is_instance_valid(m) and bool(m.alive) and m.get("tamer") == null and m.global_position.distance_to(at) <= reach:
			n += 1
	return n

# ---------------------------------------------------------------- as abilidades

## BUMERANGUE: a serra vai SAW_RANGE m (ou até à parede) e volta a quem a lançou.
func _saw(c, t: Dictionary) -> bool:
	var dir := _flat_dir(t, c)
	var from: Vector3 = c.global_position + Vector3(0, 1.0, 0) + dir * 0.8
	var reach: float = SAW_RANGE
	if game.combat != null:
		reach = clampf(game.combat.map_distance(from, dir, SAW_RANGE) - 0.4, 2.0, SAW_RANGE)
	var node := MeshInstance3D.new()
	var disc := CylinderMesh.new()
	disc.top_radius = 0.5
	disc.bottom_radius = 0.5
	disc.height = 0.08
	disc.radial_segments = 10
	node.mesh = disc
	node.material_override = _mat(SiegePowers.color("bumerangue"), 1.0)
	for k in 4:
		var tooth := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3(0.22, 0.1, 0.22)
		tooth.mesh = b
		tooth.material_override = _mat(Color("dfe4ea"), 1.0)
		tooth.position = Vector3(cos(k * PI * 0.5), 0, sin(k * PI * 0.5)) * 0.52
		tooth.rotation.y = k * PI * 0.5 + PI * 0.25
		node.add_child(tooth)
	add_child(node)
	node.global_position = from
	_saws.append({"c": c, "node": node, "pos": from, "dir": dir, "reach": reach, "went": 0.0, "out": true,
		"hit_out": {}, "hit_back": {}, "life": 3.0})
	_sound("ability_ricochet", from, -2.0, 0.9)
	return true

## RADAR: uma onda revela os inimigos até RADAR_REACH m durante RADAR_TIME s.
func _radar(c) -> bool:
	var at: Vector3 = c.global_position
	for r in _enemies(c):
		if r.global_position.distance_to(at) <= RADAR_REACH:
			revealed[r] = maxf(float(revealed.get(r, 0.0)), _clock + RADAR_TIME)
	_pulse(at, RADAR_REACH, SiegePowers.color("radar"), 0.7)
	_sound("k:forceField_001", at, -2.0, 1.45)
	_sound("cs_tick", at, -6.0, 0.8)
	return true

## ARBUSTO DE BOLSO: um arbusto nasce à tua volta e esconde quem lá está.
func _bush(c) -> bool:
	var at: Vector3 = c.global_position
	var root := Node3D.new()
	add_child(root)
	root.global_position = at
	var mat := _mat(Color("2f7a3e"), 0.82, false)
	for i in 8:
		var leaf := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.75 if i < 7 else 0.95
		sp.height = sp.radius * 1.5
		sp.radial_segments = 8
		sp.rings = 4
		leaf.mesh = sp
		leaf.material_override = mat
		leaf.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a: float = i * TAU / 7.0
		leaf.position = (Vector3(cos(a), 0, sin(a)) * BUSH_RADIUS * 0.62 if i < 7 else Vector3.ZERO) + Vector3(0, 0.55, 0)
		root.add_child(leaf)
	root.scale = Vector3.ONE * 0.05
	bushes.append({"pos": at, "until": _clock + BUSH_TIME, "node": root, "age": 0.0})
	_sound("k:forceField_000", at, -3.0, 0.7)
	if game.fx != null:
		game.fx.step_dust(at, 1.0)
	return true

## ISCO: uma cópia holográfica corre DECOY_RUN m e fica DECOY_TIME s; quem lhe acerta rebenta-a.
func _decoy(c, t: Dictionary) -> bool:
	var d := Decoy.new()
	d.powers = self
	d.owner_robot = c
	d.team = int(c.team)
	d.display_name = game.pad._name_of(c) if game.pad != null else "ISCO"
	d.dir = _flat_dir(t, c)
	d.life = DECOY_TIME
	var reach: float = DECOY_RUN
	if game.combat != null:
		reach = clampf(game.combat.map_distance(c.eye(), d.dir, DECOY_RUN) - 0.6, 0.0, DECOY_RUN)
	d.run_left = reach
	d.build(Color("4fc3ff") if c == game.player and not bool(game.get("spectator")) else Color("ff4d5e"))
	add_child(d)
	d.global_position = c.global_position + d.dir * 0.6
	decoys.append(d)
	_sound("ability_mirror", c.global_position, -3.0, 1.1)
	return true

## Um isco rebentado (ou acabado).
func _pop_decoy(d) -> void:
	if not is_instance_valid(d) or not d.alive:
		return
	d.alive = false
	decoys.erase(d)
	if game.fx != null:
		game.fx.hit_sparks(d.global_position + Vector3(0, 1.0, 0), Color("8fe9ff"))
	_sound("k:forceField_000", d.global_position, -6.0, 1.6)
	d.queue_free()

## MARCA DO CAÇADOR: o primeiro inimigo na linha fica marcado (não se esconde, leva +30%).
func _mark(c, t: Dictionary) -> bool:
	var dir := _flat_dir(t, c)
	var r = _first_on_line(c, dir, MARK_RANGE, 0.9)
	if r == null:
		_notice(c, "SEM ALVO NA LINHA")
		return false
	marks[r] = {"by": c, "until": _clock + MARK_TIME}
	revealed[r] = maxf(float(revealed.get(r, 0.0)), _clock + MARK_TIME)
	if r.get("kit") != null:
		r.kit.set_buff("marca", MARK_TIME)
	if game.combat != null:
		game.combat.tracer(c.muzzle_position(), r.global_position + Vector3(0, 1.1, 0), SiegePowers.color("marca"), 0.06, 0.25)
	if game.fx != null:
		game.fx.hit_sparks(r.global_position + Vector3(0, 1.2, 0), SiegePowers.color("marca"))
	_sound("ability_sniper", c.global_position, -2.0, 1.2)
	return true

## TROCA: trocas de lugar com o primeiro inimigo na linha (os barões não se mexem).
func _swap(c, t: Dictionary) -> bool:
	var dir := _flat_dir(t, c)
	var r = _first_on_line(c, dir, SWAP_RANGE, 1.0, true)
	if r == null:
		_notice(c, "NINGUÉM NA LINHA")
		return false
	var a: Vector3 = c.global_position
	var b: Vector3 = r.global_position
	_swap_steps(c, r, a, b)
	var color: Color = SiegePowers.color("troca")
	if game.fx != null:
		game.fx.respawn_beam(a, color)
		game.fx.respawn_beam(b, color)
	_sound("ability_ghost", a, -1.0, 1.0)
	_sound("void_burst", b, -4.0, 1.2)
	return true

## A troca em três passos, uma imagem da física entre cada um: quem chega ao sítio de onde o outro
## acabou de sair, na mesma imagem, ainda bate nele (ficava-lhe em cima e era levado com ele).
func _swap_steps(c, r, a: Vector3, b: Vector3) -> void:
	_teleport(r, a + Vector3(0, 60.0, 0), false)
	await get_tree().physics_frame
	if is_instance_valid(c) and bool(c.alive):
		_teleport(c, b)
	await get_tree().physics_frame
	if is_instance_valid(r) and bool(r.alive):
		_teleport(r, a)

## DRONE CAÇADOR: voa até ao inimigo mais perto (robôs primeiro; mesmo escondido) e rebenta.
func _drone(c) -> bool:
	var tgt = _nearest_enemy(c, DRONE_REACH)
	if tgt == null:
		_notice(c, "SEM INIMIGOS PERTO")
		return false
	var node := Node3D.new()
	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.5, 0.18, 0.5)
	body.mesh = bm
	body.material_override = _mat(SiegePowers.color("drone"), 1.0)
	node.add_child(body)
	for k in 4:
		var rotor := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.18
		cm.bottom_radius = 0.18
		cm.height = 0.03
		cm.radial_segments = 8
		rotor.mesh = cm
		rotor.material_override = _mat(Color(1, 1, 1, 0.6), 0.6)
		rotor.position = Vector3(0.3 if k % 2 == 0 else -0.3, 0.12, 0.3 if k < 2 else -0.3)
		node.add_child(rotor)
	add_child(node)
	var from: Vector3 = c.global_position + Vector3(0, 2.2, 0)
	node.global_position = from
	_drones.append({"c": c, "t": tgt, "node": node, "pos": from, "life": 6.0})
	_sound("sentry", from, -3.0, 1.3)
	return true

## BARRIL EXPLOSIVO: pousado no círculo; rebenta quando alguém lhe acerta.
func _barrel(c, t: Dictionary) -> bool:
	var at: Vector3 = t.get("point", c.global_position)
	# Não nasce em cima de ninguém (ficava preso dentro dele): recua para quem o pousa.
	for r in game.robots:
		if is_instance_valid(r) and Vector2(r.global_position.x - at.x, r.global_position.z - at.z).length() < 1.0:
			var back: Vector3 = c.global_position - at
			back.y = 0.0
			at += back.normalized() * 1.3 if back.length() > 0.1 else Vector3(1.3, 0, 0)
			break
	var b := Barrel.new()
	b.powers = self
	b.owner_robot = c
	b.build(SiegePowers.color("barril"))
	add_child(b)
	b.global_position = at
	b.until = _clock + BARREL_TIME
	_barrels.append(b)
	_sound("k:click_002", at, -4.0, 0.7)
	if game.fx != null:
		game.fx.land(at, 0.4)
	return true

## Um barril que rebenta: o dano e o abate são de quem lhe acertou (ou do dono, se ninguém).
func _boom_barrel(b, attacker) -> void:
	if not is_instance_valid(b) or not b.alive:
		return
	b.alive = false
	_barrels.erase(b)
	var by = attacker if attacker != null and is_instance_valid(attacker) and attacker.get("kit") != null else b.owner_robot
	var at: Vector3 = b.global_position + Vector3(0, 0.6, 0)
	if by != null and is_instance_valid(by) and game.combat != null:
		game.combat.explode(by, at, BARREL_RADIUS, 0, "power", BARREL_DAMAGE, SiegePowers.color("barril"), "blast")
	if game.fx != null:
		game.fx.explosion(at)
	if game.gfx != null:
		game.gfx.shake_event(0.35, 0.3, 18.0)
	b.queue_free()

## CAIXA-SURPRESA: uma caixa de vida falsa (igual às verdes) que rebenta no primeiro inimigo.
func _trap(c, t: Dictionary) -> bool:
	if game.get("heal_spots") == null:
		return false
	var at: Vector3 = t.get("point", c.global_position)
	game.heal_spots.add_trap(Vector3(at.x, at.y, at.z), c, TRAP_TIME, TRAP_DAMAGE)
	_sound("k:toggle_001", at, -5.0, 0.8)
	return true

## ECO: daqui a ECHO_TIME s voltas a este sítio e recuperas ECHO_HEAL do dano levado nesse tempo.
func _echo(c) -> bool:
	var at: Vector3 = c.global_position
	var node := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.7
	torus.outer_radius = 0.9
	torus.rings = 20
	torus.ring_segments = 4
	node.mesh = torus
	node.material_override = _mat(SiegePowers.color("eco"), 0.8)
	node.scale = Vector3(1, 0.3, 1)
	add_child(node)
	node.global_position = at + Vector3(0, 0.08, 0)
	_echoes.append({"c": c, "pos": at, "hp": float(c.health), "at": _clock + ECHO_TIME, "node": node})
	_sound("void_burst", at, -3.0, 1.3)
	return true

## PORTAL: um aos teus pés e outro até PORTAL_REACH m à frente (ou antes da parede), PORTAL_TIME s.
func _portal(c, t: Dictionary) -> bool:
	var dir := _flat_dir(t, c)
	var a: Vector3 = c.global_position
	var reach: float = PORTAL_REACH
	if game.combat != null:
		reach = minf(PORTAL_REACH, game.combat.map_distance(c.eye(), dir, PORTAL_REACH) - 1.0)
	if reach < 4.0:
		_notice(c, "SEM ESPAÇO PARA O PORTAL")
		return false
	var b: Vector3 = a + dir * reach
	if game.combat != null:
		var g: float = game.combat.ground(Vector3(b.x, 30.0, b.z), 60.0)
		b.y = g if g > -999.0 else a.y
	var color: Color = SiegePowers.color("portal")
	# (quem o abre não salta logo: tem um instante para sair de cima do seu portal)
	_portals.append({"a": a, "b": b, "dir": dir, "until": _clock + PORTAL_TIME, "nodes": [_portal_ring(a, color), _portal_ring(b, color)], "cool": {c: _clock + 1.0}})
	_sound("void_wave", a, -2.0, 1.1)
	return true

func _portal_ring(at: Vector3, color: Color) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	root.global_position = at + Vector3(0, 0.06, 0)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.1
	torus.rings = 24
	torus.ring_segments = 4
	ring.mesh = torus
	ring.material_override = _mat(color, 0.95)
	ring.scale = Vector3(1, 0.3, 1)
	root.add_child(ring)
	var disc := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.85
	cm.bottom_radius = 0.85
	cm.height = 0.02
	cm.radial_segments = 20
	disc.mesh = cm
	disc.material_override = _mat(Color(color, 0.4), 0.4)
	root.add_child(disc)
	return root

## ISCA DE BICHOS: os bichos até BAIT_REACH m da isca atacam o robô mais perto dela (nunca quem a
## atirou) durante BAIT_TIME s.
func _bait(c, t: Dictionary) -> bool:
	var at: Vector3 = t.get("point", c.global_position)
	var victim = null
	var best_d := 14.0
	for r in _enemies(c, false):
		var d: float = r.global_position.distance_to(at)
		if d < best_d:
			best_d = d
			victim = r
	if victim == null:
		_notice(c, "NINGUÉM PERTO DA ISCA")
		return false
	var lured := 0
	for m in game.monsters:
		if not is_instance_valid(m) or not bool(m.alive) or m.get("tamer") != null:
			continue
		if m.global_position.distance_to(at) <= BAIT_REACH:
			m.lure(victim, BAIT_TIME)
			lured += 1
	var node := Node3D.new()
	add_child(node)
	node.global_position = at
	for k in 4:
		var scrap := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.35, 0.2, 0.25)
		scrap.mesh = bm
		scrap.material_override = _mat(SiegePowers.color("isca"), 1.0)
		scrap.position = Vector3(randf_range(-0.4, 0.4), 0.12 + k * 0.08, randf_range(-0.4, 0.4))
		scrap.rotation.y = randf() * TAU
		node.add_child(scrap)
	_baits.append({"node": node, "until": _clock + BAIT_TIME})
	_pulse(at, BAIT_REACH, SiegePowers.color("isca"), 0.6)
	_sound("ability_magnet", at, -2.0, 0.8)
	return lured >= 0

## CHOQUE NO RIO: a água fica eletrificada SHOCK_TIME s (dano e lentidão a quem lá está).
func _shock(c) -> bool:
	_shocks.append({"c": c, "until": _clock + SHOCK_TIME, "tick": 0.0})
	_pulse(c.global_position, 12.0, SiegePowers.color("choque_rio"), 0.5)
	_sound("thunder", c.global_position, -3.0, 1.35)
	if game.gfx != null and c == game.player:
		game.gfx.shake_event(0.2, 0.25, 22.0)
	return true

## DOMADOR: o bicho pequeno mais perto passa a ser teu TAME_TIME s.
func _tame(c) -> bool:
	var m = tameable(c)
	if m == null:
		_notice(c, "SEM BICHOS PERTO")
		return false
	m.tame(c, TAME_TIME)
	if game.fx != null:
		game.fx.respawn_beam(m.global_position, SiegePowers.color("domador"))
	_sound("ability_magnet", m.global_position, -2.0, 1.2)
	_sound("k:select_001", m.global_position, -4.0, 0.9)
	return true

## PROVOCAÇÃO: os bots e os bichos até TAUNT_REACH m só te atacam a ti; levas menos 40% (no kit).
func _taunt(c) -> bool:
	var at: Vector3 = c.global_position
	taunts[c] = _clock + TAUNT_TIME
	if c.get("kit") != null:
		c.kit.set_buff("provocar", TAUNT_TIME)
	for b in game.bots:
		if is_instance_valid(b) and b.player != c and is_instance_valid(b.player) and bool(b.player.alive) and b.player.global_position.distance_to(at) <= TAUNT_REACH:
			b.taunt(c, TAUNT_TIME)
	for m in game.monsters:
		if is_instance_valid(m) and bool(m.alive) and m.get("tamer") != c and m.global_position.distance_to(at) <= TAUNT_REACH:
			m.lure(c, TAUNT_TIME)
	_pulse(at, TAUNT_REACH, SiegePowers.color("provocar"), 0.5)
	_sound("ability_thorns", at, -1.0, 0.85)
	return true

# ---------------------------------------------------------------- todos os passos

func _physics_process(dt: float) -> void:
	_clock += dt
	if game == null:
		return
	_step_bushes(dt)
	_step_decoys(dt)
	_step_saws(dt)
	_step_drones(dt)
	_step_barrels()
	_step_portals()
	_step_echoes()
	_step_shocks(dt)
	_step_pulses(dt)
	for b in _baits.duplicate():
		if _clock > float(b.until):
			(b.node as Node3D).queue_free()
			_baits.erase(b)
	for r in revealed.keys():
		if float(revealed[r]) < _clock or not is_instance_valid(r):
			revealed.erase(r)
	for r in taunts.keys():
		if float(taunts[r]) < _clock or not is_instance_valid(r):
			taunts.erase(r)
	for r in marks.keys():
		if not is_instance_valid(r) or float(marks[r].until) < _clock:
			marks.erase(r)

func _step_bushes(dt: float) -> void:
	for b in bushes.duplicate():
		b.age = float(b.age) + dt
		var left: float = float(b.until) - _clock
		var node: Node3D = b.node
		var k: float = minf(float(b.age) / 0.25, 1.0) * clampf(left / 0.4, 0.0, 1.0)
		node.scale = Vector3.ONE * maxf(k, 0.05)
		if left <= 0.0:
			node.queue_free()
			bushes.erase(b)

func _step_decoys(dt: float) -> void:
	for d in decoys.duplicate():
		if not is_instance_valid(d):
			decoys.erase(d)
			continue
		d.life -= dt
		if d.run_left > 0.0:
			var step: float = minf(DECOY_SPEED * dt, d.run_left)
			d.global_position += d.dir * step
			d.run_left -= step
		d.bob(_clock)
		if d.life <= 0.0:
			_pop_decoy(d)

func _step_saws(dt: float) -> void:
	for s in _saws.duplicate():
		var c = s.c
		var node: MeshInstance3D = s.node
		s.life = float(s.life) - dt
		if not is_instance_valid(c) or not bool(c.alive) or float(s.life) <= 0.0:
			node.queue_free()
			_saws.erase(s)
			continue
		var pos: Vector3 = s.pos
		if bool(s.out):
			var step: float = SAW_SPEED * dt
			pos += (s.dir as Vector3) * step
			s.went = float(s.went) + step
			if float(s.went) >= float(s.reach):
				s.out = false
		else:
			var home: Vector3 = c.global_position + Vector3(0, 1.0, 0)
			var to: Vector3 = home - pos
			if to.length() < 0.9:
				node.queue_free()
				_saws.erase(s)
				continue
			pos += to.normalized() * minf(SAW_SPEED * 1.15 * dt, to.length())
		s.pos = pos
		node.global_position = pos
		node.rotation.y += dt * 24.0
		var hits: Dictionary = s.hit_out if bool(s.out) else s.hit_back
		for r in _enemies(c):
			if hits.has(r):
				continue
			if Vector2(r.global_position.x - pos.x, r.global_position.z - pos.z).length() <= 1.2:
				hits[r] = true
				_hit(c, r, SAW_DAMAGE, pos, SiegePowers.color("bumerangue"))
				_sound("cs_metal_%d" % randi_range(0, 2), pos, -4.0, 1.3)

func _step_drones(dt: float) -> void:
	for d in _drones.duplicate():
		var c = d.c
		var node: Node3D = d.node
		d.life = float(d.life) - dt
		if not is_instance_valid(c):
			node.queue_free()
			_drones.erase(d)
			continue
		var tgt = d.t
		if tgt == null or not is_instance_valid(tgt) or not bool(tgt.alive):
			tgt = _nearest_enemy(c, DRONE_REACH, d.pos)
			d.t = tgt
		var pos: Vector3 = d.pos
		if tgt != null:
			var aim: Vector3 = tgt.global_position + Vector3(0, 1.1, 0)
			var to: Vector3 = aim - pos
			if to.length() <= 1.0:
				_drone_boom(d, pos)
				continue
			pos += to.normalized() * minf(DRONE_SPEED * dt, to.length())
			node.rotation.y = atan2(-to.x, -to.z)
		d.pos = pos
		node.global_position = pos
		for child in node.get_children():
			if child is MeshInstance3D and (child as MeshInstance3D).mesh is CylinderMesh:
				(child as Node3D).rotation.y += dt * 40.0
		if float(d.life) <= 0.0:
			_drone_boom(d, pos)

func _drone_boom(d: Dictionary, at: Vector3) -> void:
	var c = d.c
	if is_instance_valid(c) and game.combat != null:
		game.combat.explode(c, at, 2.5, 0, "power", DRONE_DAMAGE, SiegePowers.color("drone"), "blast")
	if game.fx != null:
		game.fx.explosion(at)
	(d.node as Node3D).queue_free()
	_drones.erase(d)

func _step_barrels() -> void:
	for b in _barrels.duplicate():
		if not is_instance_valid(b):
			_barrels.erase(b)
			continue
		if _clock > float(b.until):
			b.alive = false
			_barrels.erase(b)
			if game.fx != null:
				game.fx.step_dust(b.global_position, 0.8)
			b.queue_free()

func _step_portals() -> void:
	for p in _portals.duplicate():
		var nodes: Array = p.nodes
		for n in nodes:
			(n as Node3D).rotation.y += 0.05
		if _clock > float(p.until):
			for n in nodes:
				(n as Node3D).queue_free()
			_portals.erase(p)
			continue
		var cool: Dictionary = p.cool
		for r in game.robots:
			if not is_instance_valid(r) or not bool(r.alive) or float(cool.get(r, -1.0)) > _clock:
				continue
			var at: Vector3 = r.global_position
			var dir: Vector3 = p.dir
			var exit := Vector3.INF
			if Vector2(at.x - p.a.x, at.z - p.a.z).length() <= 1.0:
				exit = (p.b as Vector3) + dir * 1.5
			elif Vector2(at.x - p.b.x, at.z - p.b.z).length() <= 1.0:
				exit = (p.a as Vector3) - dir * 1.5
			if exit.is_finite():
				cool[r] = _clock + 1.2
				_teleport(r, exit)
				if game.fx != null:
					game.fx.respawn_beam(exit, SiegePowers.color("portal"))
				_sound("void_burst", exit, -4.0, 1.4)

func _step_echoes() -> void:
	for e in _echoes.duplicate():
		var c = e.c
		var node: Node3D = e.node
		node.rotation.y += 0.08
		if not is_instance_valid(c) or not bool(c.alive):
			node.queue_free()
			_echoes.erase(e)
			continue
		if _clock < float(e.at):
			continue
		var lost: float = maxf(float(e.hp) - float(c.health), 0.0)
		_teleport(c, e.pos)
		if lost > 0.0:
			c.heal(lost * ECHO_HEAL)
		if game.fx != null:
			game.fx.respawn_beam(e.pos, SiegePowers.color("eco"))
		_sound("void_wave", e.pos, -3.0, 1.3)
		node.queue_free()
		_echoes.erase(e)

func _step_shocks(dt: float) -> void:
	for s in _shocks.duplicate():
		var c = s.c
		if _clock > float(s.until) or not is_instance_valid(c):
			_shocks.erase(s)
			continue
		s.tick = float(s.tick) - dt
		if float(s.tick) > 0.0:
			continue
		s.tick = 0.25
		var sparks := 0
		for r in _enemies(c):
			if r.global_position.y >= WATER_Y:
				continue
			_hit(c, r, SHOCK_DPS * 0.25, r.global_position + Vector3(0, 0.5, 0), Color("8fd3ff"))
			if r.get("kit") != null:
				r.kit.set_buff("choque", 0.6)
			sparks += 1
		if sparks > 0:
			_sound("laser_tick", c.global_position, -8.0, 1.5)

func _step_pulses(dt: float) -> void:
	for p in _pulses.duplicate():
		p.age = float(p.age) + dt
		var k: float = float(p.age) / float(p.life)
		var node: MeshInstance3D = p.node
		if k >= 1.0:
			node.queue_free()
			_pulses.erase(p)
			continue
		var r: float = maxf(float(p.reach) * k, 0.1)
		node.scale = Vector3(r, 1.0, r)
		(node.material_override as StandardMaterial3D).albedo_color = Color(p.color, 0.6 * (1.0 - k))

# ---------------------------------------------------------------- ajudas

## Os inimigos de `c`: os robôs (e os iscos) de outras equipas e, com `monsters`, os bichos.
func _enemies(c, monsters: bool = true) -> Array:
	var out: Array = []
	var team: int = int(c.team)
	for r in game.robots:
		if is_instance_valid(r) and r != c and bool(r.alive) and int(r.team) != team:
			out.append(r)
	for d in decoys:
		if is_instance_valid(d) and d.alive and int(d.team) != team:
			out.append(d)
	if monsters:
		for m in game.monsters:
			if is_instance_valid(m) and bool(m.alive) and int(m.team) != team:
				out.append(m)
	return out

## O inimigo mais perto de `from` (por omissão, de `c`) até `reach` m: robôs (e iscos) primeiro.
func _nearest_enemy(c, reach: float, from: Vector3 = Vector3.INF):
	var at: Vector3 = from if from.is_finite() else c.global_position
	for pass_monsters in [false, true]:
		var best = null
		var best_d := reach
		for r in _enemies(c, pass_monsters):
			if not pass_monsters or r.get("kit") == null:
				var d: float = r.global_position.distance_to(at)
				if d < best_d:
					best_d = d
					best = r
		if best != null:
			return best
	return null

## O primeiro inimigo na linha (na horizontal): a menos de `width` m dela e até `length` m.
func _first_on_line(c, dir: Vector3, length: float, width: float, no_boss: bool = false):
	var from: Vector3 = c.global_position
	var best = null
	var best_d := length
	for r in _enemies(c):
		if no_boss and r.get("boss") == true:
			continue
		var rel: Vector3 = r.global_position - from
		rel.y = 0.0
		var along: float = rel.dot(dir)
		if along < 0.3 or along > best_d:
			continue
		var side: float = (rel - dir * along).length()
		if side <= width + 0.4:
			best_d = along
			best = r
	return best

## Dano de `c` a `r` (robô, isco ou bicho) com faíscas.
func _hit(c, r, amount: float, at: Vector3, color: Color) -> void:
	if game.combat != null:
		game.combat.strike_robot(c, r, amount, at)
	elif r.has_method("take_damage"):
		r.take_damage(amount, at, c)
	if game.fx != null:
		game.fx.hit_sparks(r.global_position + Vector3(0, 1.0, 0), color)

## Põe um robô ou um bicho num sítio (no chão; `grounded` falso: exatamente em `at`).
func _teleport(r, at: Vector3, grounded: bool = true) -> void:
	var to := at
	if grounded and game.combat != null:
		var g: float = game.combat.ground(Vector3(at.x, at.y + 3.0, at.z), 8.0)
		if g > -999.0:
			to.y = g
	# Os robôs pelo teleport deles (limpa o subir às bordas, a queda e os saltos: pôr só a posição
	# deixava-os a meio de uma subida e voavam); os bichos e o resto, direto.
	if r.has_method("teleport"):
		r.teleport(to + Vector3(0, 0.15, 0), float(r.yaw))
		return
	r.global_position = to + Vector3(0, 0.15, 0)
	if r is CharacterBody3D:
		(r as CharacterBody3D).velocity = Vector3.ZERO

## A direção (na horizontal) para onde a abilidade vai: a do alvo da mira ou a da frente de `c`.
func _flat_dir(t: Dictionary, c) -> Vector3:
	var dir: Vector3 = t.get("dir", Vector3.ZERO)
	dir.y = 0.0
	if dir.length() < 0.05:
		dir = c.forward()
		dir.y = 0.0
	return dir.normalized() if dir.length() > 0.05 else Vector3.FORWARD

## Um anel no chão que cresce até `reach` m e desaparece (a onda do RADAR, da PROVOCAÇÃO…).
func _pulse(at: Vector3, reach: float, color: Color, life: float) -> void:
	var node := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.94
	torus.outer_radius = 1.0
	torus.rings = 40
	torus.ring_segments = 3
	node.mesh = torus
	var mat := _mat(color, 0.6)
	mat.no_depth_test = true
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	node.global_position = at + Vector3(0, 0.1, 0)
	node.scale = Vector3(0.1, 1.0, 0.1)
	_pulses.append({"node": node, "age": 0.0, "life": life, "reach": reach, "color": color})

func _mat(color: Color, alpha: float, unshaded: bool = true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	else:
		m.roughness = 0.9
	m.albedo_color = Color(color, alpha)
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m

func _sound(sound: String, at: Vector3, db: float, pitch: float) -> void:
	if game.audio != null:
		game.audio.play_at(sound, at, db, pitch * randf_range(0.95, 1.05), 0.04)

func _notice(c, text: String) -> void:
	if game.abilities != null:
		game.abilities.notice.emit(c, text)

# ---------------------------------------------------------------- o isco e o barril

## O ISCO: um corpo holográfico (cápsula e cabeça) que se pode acertar (60 de vida).
class Decoy extends StaticBody3D:
	var decoy := true
	var alive := true
	var team := 0
	var owner_robot = null
	var health := 60.0              # (DECOY_HP)
	var hp_max := 60.0
	var display_name := "ISCO"
	var skin := 0
	var dir := Vector3.FORWARD
	var run_left := 0.0
	var life := 5.0                 # (DECOY_TIME)
	var powers
	var _body: Node3D

	func build(color: Color) -> void:
		name = "Isco"
		collision_layer = 1
		collision_mask = 0
		var shape := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = 0.4
		cap.height = 1.7
		shape.shape = cap
		shape.position = Vector3(0, 0.85, 0)
		add_child(shape)
		_body = Node3D.new()
		add_child(_body)
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_color = Color(color.lightened(0.25), 0.55)
		var torso := MeshInstance3D.new()
		var cm := CapsuleMesh.new()
		cm.radius = 0.36
		cm.height = 1.3
		cm.radial_segments = 10
		cm.rings = 3
		torso.mesh = cm
		torso.material_override = mat
		torso.position = Vector3(0, 0.75, 0)
		_body.add_child(torso)
		var head := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.28
		sm.height = 0.5
		sm.radial_segments = 10
		sm.rings = 5
		head.mesh = sm
		head.material_override = mat
		head.position = Vector3(0, 1.62, 0)
		_body.add_child(head)

	func bob(t: float) -> void:
		if _body != null:
			_body.position.y = sin(t * 9.0) * 0.05
			_body.rotation.y = atan2(-dir.x, -dir.z)

	func max_health() -> float:
		return hp_max

	func eye() -> Vector3:
		return global_position + Vector3(0, 1.5, 0)

	func forward() -> Vector3:
		return dir

	func heal(_amount: float) -> void:
		pass

	func take_damage(amount: float, _from: Vector3 = Vector3.INF, _attacker = null) -> void:
		if not alive or amount <= 0.0:
			return
		health -= amount
		if health <= 0.0 and powers != null:
			powers._pop_decoy(self)

## O BARRIL: rebenta com o primeiro dano (de quem for).
class Barrel extends StaticBody3D:
	var alive := true
	var team := 99
	var health := 1.0
	var owner_robot = null
	var powers
	var until := 0.0

	func build(color: Color) -> void:
		name = "Barril"
		collision_layer = 1
		collision_mask = 0
		var shape := CollisionShape3D.new()
		var cyl := CylinderShape3D.new()
		cyl.radius = 0.42
		cyl.height = 1.0
		shape.shape = cyl
		shape.position = Vector3(0, 0.5, 0)
		add_child(shape)
		var body := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.4
		cm.bottom_radius = 0.4
		cm.height = 1.0
		cm.radial_segments = 12
		body.mesh = cm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color
		mat.emission_enabled = true
		mat.emission = color.darkened(0.3)
		body.material_override = mat
		body.position = Vector3(0, 0.5, 0)
		add_child(body)
		for y in [0.22, 0.78]:
			var band := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.43
			bm.bottom_radius = 0.43
			bm.height = 0.07
			bm.radial_segments = 12
			band.mesh = bm
			var dark := StandardMaterial3D.new()
			dark.albedo_color = Color("2b2b2b")
			band.material_override = dark
			band.position = Vector3(0, y, 0)
			add_child(band)

	func max_health() -> float:
		return 1.0

	func take_damage(amount: float, _from: Vector3 = Vector3.INF, attacker = null) -> void:
		if alive and amount > 0.0 and powers != null:
			powers._boom_barrel(self, attacker)
