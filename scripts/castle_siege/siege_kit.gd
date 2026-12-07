extends Node
## O que um robô leva para a partida: a moeda (tijolos da partida), as abilidades compradas e as
## duas equipadas, a ultimate do robô e a carga dela, os tempos de espera e os efeitos ligados
## (metralha, perfurante, sobrecarga…). Quem faz acontecer é o SiegeAbilities.

const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")
const SiegeArsenal = preload("res://scripts/castle_siege/siege_arsenal.gd")
const Config = preload("res://scripts/castle_siege/siege_config.gd")

signal coins_changed(coins: int, delta: int)
signal loadout_changed
signal used(slot: int, id: String)
signal killed
signal card_offered            # há três cartas de melhoria para escolher
signal gear_changed

var player
var effects
var coins: int = SiegePowers.START_COINS
var earned: int = 0
var levels: int = 0          # níveis de tijolo inimigo partidos nesta partida
var kills: int = 0
var owned: Array = SiegePowers.STARTER.duplicate()
var slots: Array = SiegePowers.STARTER.duplicate()
var ultimate: String = ""
var ult_charge: float = 0.0
var ult_wait: float = 0.0
var cooldown: Array = [0.0, 0.0]
var buffs: Dictionary = {}
var buff_total: Dictionary = {}   # quanto durava cada efeito ligado (para a barrinha)
# Na rede (siege_net.gd): no telemóvel do P2 a moeda, a carga e o que se tem vêm do anfitrião
# (`net_locked`); as abilidades, a ultimate e as compras do P2 vão pedir-se ao anfitrião (`net`).
var net_locked := false
var net = null
# O arsenal (siege_arsenal.gd): a arma na mão e as compradas, o equipamento e as suas cargas, e
# as cartas de melhoria (as escolhidas, as três à escolha e quantos degraus da barra já deram).
var weapon: String = "canhao"
var weapons: Array = ["canhao"]
var gear: String = "granada"
var gear_charges: int = 2
var gear_t: float = 0.0
var cards: Array = []
var card_offer: Array = []
var cards_on := true             # o MATA-MATA desliga as cartas de melhoria (por agora não fazem falta lá)
var card_steps: int = 0
var gear_effects                # o SiegeGear (atira granadas, põe minas e armadilhas)
var _pending_cards := 0
var _offer_guard := 0.0
var _rng := RandomNumberGenerator.new()

func setup(p_player, p_effects, skin: int) -> void:
	player = p_player
	effects = p_effects
	name = "Kit"
	ultimate = SiegePowers.ultimate_for_skin(skin)
	_rng.randomize()

func earn(amount: int) -> void:
	if amount <= 0 or net_locked:
		return
	coins += amount
	earned += amount
	coins_changed.emit(coins, amount)
	_check_cards()

## Partiu `count` níveis de tijolo inimigo: moeda (10 cada) e carga da ultimate (menos se foi
## a própria ultimate a partir). Devolve a moeda ganha.
func credit_levels(count: int, kind: String = "shot") -> int:
	if count <= 0 or net_locked:
		return 0
	levels += count
	var amount: int = roundi(count * SiegePowers.COINS_PER_LEVEL * coin_mult())
	earn(amount)
	if kind != "ultimate":
		charge_ultimate(count * SiegePowers.ULTIMATE_PER_LEVEL)
	return amount

## Destruiu um robô inimigo.
func credit_kill() -> void:
	if net_locked:
		return
	kills += 1
	killed.emit()
	earn(SiegePowers.COINS_PER_KILL)
	charge_ultimate(SiegePowers.ULTIMATE_PER_KILL)

func charge_ultimate(points: float) -> void:
	if ult_wait <= 0.0 and not net_locked:
		ult_charge = minf(ult_charge + points * ult_mult(), SiegePowers.ULTIMATE_FULL)

func ult_progress() -> float:
	return ult_charge / SiegePowers.ULTIMATE_FULL

func can_buy(id: String) -> bool:
	return not owned.has(id) and SiegePowers.ABILITIES.has(id) and bool(SiegePowers.ABILITIES[id].ready) and coins >= SiegePowers.price(id)

## Compra (se ainda não a tem) e põe no lugar `slot` (0 ou 1).
func buy(id: String, slot: int) -> bool:
	if not owned.has(id):
		if not can_buy(id):
			return false
		var cost: int = SiegePowers.price(id)
		coins -= cost
		owned.append(id)
		coins_changed.emit(coins, -cost)
		if net != null:
			net.ask_buy(id, slot)
			return equip(slot, id, false)
	return equip(slot, id)

## Põe uma abilidade comprada num lugar; se já estava no outro, trocam.
func equip(slot: int, id: String, tell: bool = true) -> bool:
	if slot < 0 or slot > 1 or not owned.has(id):
		return false
	if tell and net != null:
		net.ask_equip(slot, id)
	var other: int = 1 - slot
	if slots[slot] == id:
		return true
	if slots[other] == id:
		slots[other] = slots[slot]
		var c: float = cooldown[other]
		cooldown[other] = cooldown[slot]
		cooldown[slot] = c
	slots[slot] = id
	loadout_changed.emit()
	return true

func ready(slot: int) -> bool:
	return cooldown[slot] <= 0.0 and _can_act()

## Quanto falta para a abilidade do lugar `slot` estar pronta (1 = acabou de ser usada, 0 = pronta).
func cooldown_progress(slot: int) -> float:
	var total: float = SiegePowers.wait(String(slots[slot]))
	return clampf(float(cooldown[slot]) / maxf(total, 0.01), 0.0, 1.0)

func _can_act() -> bool:
	return player != null and bool(player.alive) and not player.assembling() and float(player.get("stunned")) <= 0.0

## Lança a abilidade do lugar `slot` no alvo `target` (vazio = para onde a mira aponta).
func use(slot: int, target: Dictionary = {}) -> bool:
	if slot < 0 or slot > 1 or not ready(slot):
		return false
	var id: String = slots[slot]
	if net != null:
		# P2: o anfitrião lança-a (e manda-a de volta para se ver); o alvo é o que se vê aqui.
		net.ask_cast(slot, target if not target.is_empty() else effects.aim_target(player, id))
		cooldown[slot] = SiegePowers.wait(id)
		used.emit(slot, id)
		return true
	if not effects.cast(player, id, target):
		return false
	cooldown[slot] = SiegePowers.wait(id)
	used.emit(slot, id)
	return true

func ult_ready() -> bool:
	return ult_charge >= SiegePowers.ULTIMATE_FULL and ult_wait <= 0.0 and _can_act()

## Lança a ultimate no alvo `target` (vazio = para onde a mira aponta): primeiro a preparação
## do jogo (2 s), depois sai.
func use_ultimate(target: Dictionary = {}) -> bool:
	if not ult_ready():
		return false
	if net != null:
		net.ask_ultimate(target if not target.is_empty() else effects.aim_target(player, ultimate))
		ult_charge = 0.0
		ult_wait = SiegePowers.ULTIMATE_WAIT
		used.emit(2, ultimate)
		return true
	if not effects.begin_ultimate(player, ultimate, target):
		return false
	ult_charge = 0.0
	ult_wait = SiegePowers.ULTIMATE_WAIT
	used.emit(2, ultimate)
	return true

func buff(id: String) -> float:
	return float(buffs.get(id, 0.0))

func set_buff(id: String, seconds: float) -> void:
	buffs[id] = maxf(buff(id), seconds)
	buff_total[id] = maxf(float(buffs[id]), 0.01)

func _process(dt: float) -> void:
	_offer_guard = maxf(_offer_guard - dt, 0.0)
	if player != null:
		for cast in player.intent.take_casts():
			if int(cast.slot) == 3:
				use_gear(cast.target)
			elif int(cast.slot) == 2:
				use_ultimate(cast.target)
			else:
				use(int(cast.slot), cast.target)
	if not net_locked and gear_charges < gear_max():
		gear_t -= dt
		if gear_t <= 0.0:
			gear_charges += 1
			gear_t = gear_recharge() if gear_charges < gear_max() else 0.0
			gear_changed.emit()
	for i in 2:
		cooldown[i] = maxf(cooldown[i] - dt, 0.0)
	if net_locked and net == null:
		return   # um robô de outro telemóvel: só o que chega da rede
	ult_wait = maxf(ult_wait - dt, 0.0)
	for id in buffs.keys():
		buffs[id] = float(buffs[id]) - dt
		if float(buffs[id]) <= 0.0:
			buffs.erase(id)
	if player != null and bool(player.alive):
		charge_ultimate(SiegePowers.ULTIMATE_PER_SECOND * dt)

## O kit para a rede (o anfitrião manda o do P2 umas vezes por segundo).
func net_state() -> Dictionary:
	return {"coins": coins, "earned": earned, "levels": levels, "kills": kills, "owned": owned,
		"slots": slots, "ult": ult_charge, "ult_wait": ult_wait, "cd": cooldown, "buffs": buffs,
		"buff_total": buff_total, "weapon": weapon, "weapons": weapons, "gear": gear,
		"gear_charges": gear_charges, "gear_t": gear_t, "cards": cards, "offer": card_offer,
		"card_steps": card_steps}

## O P2 recebe o seu kit do anfitrião (com os mesmos sinais que mexem no ecrã).
func net_apply(d: Dictionary) -> void:
	var before: int = coins
	coins = int(d.get("coins", coins))
	earned = int(d.get("earned", earned))
	levels = int(d.get("levels", levels))
	var new_kills: int = int(d.get("kills", kills))
	owned = Array(d.get("owned", owned)).duplicate()
	var new_slots: Array = Array(d.get("slots", slots)).duplicate()
	ult_charge = float(d.get("ult", ult_charge))
	ult_wait = float(d.get("ult_wait", ult_wait))
	var cd: Array = Array(d.get("cd", cooldown))
	for i in mini(cd.size(), 2):
		cooldown[i] = float(cd[i])
	buffs = Dictionary(d.get("buffs", buffs)).duplicate()
	buff_total = Dictionary(d.get("buff_total", buff_total)).duplicate()
	weapon = String(d.get("weapon", weapon))
	weapons = Array(d.get("weapons", weapons)).duplicate()
	var new_gear: String = String(d.get("gear", gear))
	var new_charges: int = int(d.get("gear_charges", gear_charges))
	var gear_moved: bool = new_gear != gear or new_charges != gear_charges
	gear = new_gear
	gear_charges = new_charges
	gear_t = float(d.get("gear_t", gear_t))
	cards = Array(d.get("cards", cards)).duplicate()
	card_steps = int(d.get("card_steps", card_steps))
	var offer: Array = Array(d.get("offer", card_offer)).duplicate()
	if _offer_guard <= 0.0 and offer != card_offer:
		card_offer = offer
		if not offer.is_empty():
			card_offered.emit()
	if gear_moved:
		gear_changed.emit()
	if new_slots != slots:
		slots = new_slots
		loadout_changed.emit()
	if coins != before:
		coins_changed.emit(coins, coins - before)
	while kills < new_kills:
		kills += 1
		killed.emit()

# ---------------------------------------------------------------- as cartas e o que fazem

func count(id: String) -> int:
	return cards.count(id)

func damage_mult() -> float:
	# (no MATA-MATA, o TITÃ DE SUCATA dá +30% de dano a quem o derrota)
	return (1.0 + 0.2 * count("dano")) * (1.3 if buff("titan") > 0.0 else 1.0)

func rate_mult() -> float:
	return 1.0 + 0.2 * count("cadencia")

func spread_mult() -> float:
	return pow(0.6, count("mira"))

func speed_mult() -> float:
	# (no MATA-MATA, o CHOQUE NO RIO deixa a metade da velocidade quem está na água)
	return (1.0 + 0.12 * count("veloz")) * (1.15 if buff("surge_team_speed") > 0.0 else 1.0) * (1.2 if buff("herald") > 0.0 else 1.0) * (0.5 if buff("choque") > 0.0 else 1.0)

func max_health() -> float:
	return Config.MAX_HEALTH + 30.0 * count("vida")

func respawn_time() -> float:
	return maxf(Config.RESPAWN_TIME - float(count("renascer")), 1.2)

func coin_mult() -> float:
	return 1.0 + 0.5 * count("ouro")

func ult_mult() -> float:
	return 1.0 + 0.4 * count("ultimate")

func armor_mult() -> float:
	# (no MATA-MATA, o DRAGÃO DE FERRO dá uma couraça a quem o derrota; a MARCA DO CAÇADOR faz levar
	# mais 30% e a PROVOCAÇÃO menos 40%)
	return pow(0.85, count("couraca")) * (0.75 if buff("dragon") > 0.0 else 1.0) * (1.3 if buff("marca") > 0.0 else 1.0) * (0.6 if buff("provocar") > 0.0 else 1.0)

func gear_max() -> int:
	return int(SiegeArsenal.gear(gear).get("charges", 2)) + count("granadeiro")

func gear_recharge() -> float:
	return float(SiegeArsenal.gear(gear).get("recharge", 15.0)) * pow(0.7, count("granadeiro"))

## Quanto falta para a próxima carta (0..1), pela moeda ganha nesta partida.
func card_progress() -> float:
	var steps: Array = SiegeArsenal.CARD_STEPS
	if card_steps >= steps.size():
		return 1.0
	var lo: int = 0 if card_steps == 0 else int(steps[card_steps - 1])
	var hi: int = int(steps[card_steps])
	return clampf(float(earned - lo) / float(maxi(hi - lo, 1)), 0.0, 1.0)

func _check_cards() -> void:
	if not cards_on:
		return
	var steps: Array = SiegeArsenal.CARD_STEPS
	while card_steps < steps.size() and earned >= int(steps[card_steps]):
		card_steps += 1
		_pending_cards += 1
	if card_offer.is_empty() and _pending_cards > 0:
		_pending_cards -= 1
		card_offer = SiegeArsenal.offer(cards, _rng)
		if not card_offer.is_empty():
			card_offered.emit()

## Escolhe uma das três cartas à escolha.
func pick_card(id: String) -> bool:
	if not card_offer.has(id):
		return false
	cards.append(id)
	card_offer = []
	if id == "granadeiro":
		gear_charges += 1
	if id == "vida" and player != null and bool(player.alive) and not net_locked:
		player.health = minf(float(player.health) + 30.0, max_health())
	loadout_changed.emit()
	if net != null:
		_offer_guard = 0.6
		net.ask_kit("card", id)
	else:
		_check_cards()
	return true

# ---------------------------------------------------------------- armas

## Compra a arma `id` (ou pega nela, se já é tua). Fica na mão até a trocares.
func buy_weapon(id: String) -> bool:
	if not SiegeArsenal.WEAPONS.has(id):
		return false
	if weapons.has(id):
		return equip_weapon(id)
	var cost: int = int(SiegeArsenal.weapon(id).price)
	if coins < cost:
		return false
	coins -= cost
	weapons.append(id)
	weapon = id
	coins_changed.emit(coins, -cost)
	loadout_changed.emit()
	if net != null:
		net.ask_kit("buy_weapon", id)
	return true

func equip_weapon(id: String) -> bool:
	if not weapons.has(id):
		return false
	weapon = id
	loadout_changed.emit()
	if net != null:
		net.ask_kit("weapon", id)
	return true

# ---------------------------------------------------------------- equipamento

## Troca de equipamento (com as cargas cheias) ou, no que já se tem, compra mais uma carga.
func buy_gear(id: String) -> bool:
	if not SiegeArsenal.GEAR.has(id):
		return false
	var d: Dictionary = SiegeArsenal.gear(id)
	if id == gear:
		if gear_charges >= gear_max():
			return false
		var refill: int = int(d.get("refill", 150))
		if coins < refill:
			return false
		coins -= refill
		gear_charges += 1
		coins_changed.emit(coins, -refill)
	else:
		var cost: int = int(d.get("price", 300))
		if coins < cost:
			return false
		coins -= cost
		coins_changed.emit(coins, -cost)
		gear = id
		gear_charges = gear_max()
		gear_t = 0.0
	gear_changed.emit()
	if net != null:
		net.ask_kit("gear", id)
	return true

func gear_ready() -> bool:
	return gear_charges > 0 and _can_act()

## Usa o equipamento (atira a granada, põe a mina ou a armadilha) no alvo `target` (vazio =
## para onde a mira aponta).
func use_gear(target: Dictionary = {}) -> bool:
	if not gear_ready() or gear_effects == null:
		return false
	if target.is_empty():
		target = gear_effects.aim(player, gear)
	if net != null:
		net.ask_gear(target)
	elif not gear_effects.throw(player, gear, target):
		return false
	gear_charges -= 1
	if gear_t <= 0.0:
		gear_t = gear_recharge()
	used.emit(3, gear)
	gear_changed.emit()
	return true
