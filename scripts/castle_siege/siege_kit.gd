extends Node
## O que um robô leva para a partida: a moeda (tijolos da partida), as abilidades compradas e as
## duas equipadas, a ultimate do robô e a carga dela, os tempos de espera e os efeitos ligados
## (metralha, perfurante, sobrecarga…). Quem faz acontecer é o SiegeAbilities.

const SiegePowers = preload("res://scripts/castle_siege/siege_powers.gd")

signal coins_changed(coins: int, delta: int)
signal loadout_changed
signal used(slot: int, id: String)
signal killed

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

func setup(p_player, p_effects, skin: int) -> void:
	player = p_player
	effects = p_effects
	name = "Kit"
	ultimate = SiegePowers.ultimate_for_skin(skin)

func earn(amount: int) -> void:
	if amount <= 0 or net_locked:
		return
	coins += amount
	earned += amount
	coins_changed.emit(coins, amount)

## Partiu `count` níveis de tijolo inimigo: moeda (10 cada) e carga da ultimate (menos se foi
## a própria ultimate a partir). Devolve a moeda ganha.
func credit_levels(count: int, kind: String = "shot") -> int:
	if count <= 0 or net_locked:
		return 0
	levels += count
	var amount: int = count * SiegePowers.COINS_PER_LEVEL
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
		ult_charge = minf(ult_charge + points, SiegePowers.ULTIMATE_FULL)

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
	if player != null:
		for cast in player.intent.take_casts():
			if int(cast.slot) == 2:
				use_ultimate(cast.target)
			else:
				use(int(cast.slot), cast.target)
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
		"buff_total": buff_total}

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
	if new_slots != slots:
		slots = new_slots
		loadout_changed.emit()
	if coins != before:
		coins_changed.emit(coins, coins - before)
	while kills < new_kills:
		kills += 1
		killed.emit()
