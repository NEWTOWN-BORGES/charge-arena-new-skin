extends RefCounted
## O RANQUEADO: 1v1 no jogo original, com os escalões do Wild Rift adaptados ao Charge Arena. Por
## agora joga-se offline, contra bots (o online fica para depois); quanto mais alto o escalão, mais
## difícil o bot.
## - Ferro, Bronze, Prata, Ouro, Platina, Esmeralda e Diamante: quatro divisões (IV a I) e marcas por
##   divisão (2, 3, 3, 4, 4, 5 e 6). Uma vitória dá uma marca (duas a partir da terceira vitória
##   seguida); com as marcas cheias, a vitória seguinte sobe de divisão. Na divisão I, encher as
##   marcas abre a série de promoção (melhor de três) para o escalão seguinte.
## - Uma derrota tira uma marca; sem marcas, desce de divisão (ou de escalão, a não ser nos jogos
##   protegidos a seguir a uma subida).
## - Firmeza: cada vitória enche a barra; cheia, dá um escudo que guarda a próxima marca numa
##   derrota.
## - Mestre, Grão-Mestre, Desafiante e Soberano sobem por pontos de vitória.
const SecurityGuard = preload("res://systems/security/SecurityGuard.gd")

const TIERS = [
	{"id": "ferro", "name": "FERRO", "marks": 2, "color": "9aa0a8"},
	{"id": "bronze", "name": "BRONZE", "marks": 3, "color": "c98a4b"},
	{"id": "prata", "name": "PRATA", "marks": 3, "color": "d3dbe4"},
	{"id": "ouro", "name": "OURO", "marks": 4, "color": "f2c230"},
	{"id": "platina", "name": "PLATINA", "marks": 4, "color": "54d6c9"},
	{"id": "esmeralda", "name": "ESMERALDA", "marks": 5, "color": "2ee07a"},
	{"id": "diamante", "name": "DIAMANTE", "marks": 6, "color": "79b8ff"},
	{"id": "mestre", "name": "MESTRE", "points": 0, "color": "b77bff"},
	{"id": "grao_mestre", "name": "GRÃO-MESTRE", "points": 150, "color": "ff5a6a"},
	{"id": "desafiante", "name": "DESAFIANTE", "points": 400, "color": "ffd34d"},
	{"id": "soberano", "name": "SOBERANO", "points": 800, "color": "fff4d6"},
]
const ROMAN = ["", "I", "II", "III", "IV"]
const DIVISIONS = 4
const MASTER = 7                 # o primeiro escalão por pontos
const FORTITUDE_WIN = 25
const FORTITUDE_LOSS = 25
const FORTITUDE_MAX = 100
const STREAK_DOUBLE = 3          # a partir da terceira vitória seguida, cada vitória vale duas marcas
const SERIES_WINS = 2            # a série de promoção: melhor de três
const PROTECT_GAMES = 3          # jogos protegidos a seguir a subir de escalão
const POINTS_WIN = 20
const POINTS_LOSS = 15
# A posição mais alta que conta para a dificuldade (Soberano com 400 pontos acima da entrada).
const TOP_STEP = 34.0

var path := "user://ranked.cfg"
var tier := 0                    # 0 = Ferro
var division := DIVISIONS        # 4 = IV … 1 = I; 0 de Mestre para cima
var marks := 0
var points := 0                  # pontos de vitória, de Mestre para cima
var fortitude := 0
var shields := 0
var streak := 0
var series := {}                 # {"wins", "losses"} durante uma série de promoção
var protect := 0
var wins := 0
var losses := 0
var best := 0                    # o melhor escalão de sempre

func tier_info(index: int = -1) -> Dictionary:
	return TIERS[clampi(tier if index < 0 else index, 0, TIERS.size() - 1)]

func by_points() -> bool:
	return tier >= MASTER

func marks_needed() -> int:
	return int(tier_info().get("marks", 0))

## O nome do escalão com a divisão ("OURO II", "MESTRE · 120 PV").
func title() -> String:
	return title_of(snapshot())

## O título de uma posição guardada (o nome do escalão já traduzido): "OURO II" ou "MESTRE · 120 PV".
func title_of(snap: Dictionary) -> String:
	var at := clampi(int(snap.get("tier", 0)), 0, TIERS.size() - 1)
	var name := tr(String(TIERS[at].name))
	if at >= MASTER:
		return "%s · %d PV" % [name, int(snap.get("points", 0))]
	return "%s %s" % [name, ROMAN[clampi(int(snap.get("division", DIVISIONS)), 1, DIVISIONS)]]

## A posição numa escada única, de 0 (Ferro IV) para cima: quatro divisões por escalão e, de Mestre
## para cima, mais um degrau por cada 100 pontos.
func step() -> float:
	if by_points():
		return MASTER * DIVISIONS + points / 100.0
	return tier * DIVISIONS + (DIVISIONS - division)

func snapshot() -> Dictionary:
	return {"tier": tier, "division": division, "marks": marks, "points": points, "fortitude": fortitude,
		"shields": shields, "streak": streak, "series": series.duplicate(), "protect": protect}

## O resultado de uma partida. Devolve o que mudou, para o ecrã dos resultados o animar:
## {"event": …, "before": snapshot, "after": snapshot, "gain": marcas ou pontos}.
func record(won: bool) -> Dictionary:
	var before := snapshot()
	var event := ""
	var gain := 0
	if won:
		wins += 1
		streak += 1
	else:
		losses += 1
		streak = 0
	var was_protected := protect > 0
	protect = maxi(0, protect - 1)
	if by_points():
		gain = POINTS_WIN if won else -POINTS_LOSS
		if not won and points == 0 and tier == MASTER and not was_protected:
			# Mestre sem pontos que perde volta a Diamante I, quase na série.
			tier = MASTER - 1
			division = 1
			marks = marks_needed() - 1
			event = "demoted"
		else:
			points = maxi(0, points + gain)
			var reached := MASTER
			for i in range(MASTER, TIERS.size()):
				if points >= int(TIERS[i].points):
					reached = i
			event = "points" if reached == tier else ("promoted" if reached > tier else "demoted")
			tier = reached
	elif not series.is_empty():
		if won:
			series.wins = int(series.wins) + 1
			if int(series.wins) >= SERIES_WINS:
				_promote()
				event = "promoted"
			else:
				event = "series_win"
		else:
			series.losses = int(series.losses) + 1
			if int(series.losses) >= 3 - SERIES_WINS + 1:
				series = {}
				marks = marks_needed() - 1
				event = "series_lost"
			else:
				event = "series_loss"
	elif won:
		fortitude += FORTITUDE_WIN
		if fortitude >= FORTITUDE_MAX:
			fortitude = 0
			shields = 1
		gain = 2 if streak >= STREAK_DOUBLE else 1
		if marks >= marks_needed():
			division -= 1
			marks = 0
			event = "division_up"
		else:
			marks = mini(marks_needed(), marks + gain)
			if division == 1 and marks >= marks_needed():
				series = {"wins": 0, "losses": 0}
				event = "series_start"
			else:
				event = "mark2" if gain == 2 else "mark"
	else:
		fortitude = maxi(0, fortitude - FORTITUDE_LOSS)
		if shields > 0:
			shields = 0
			event = "shield"
		elif marks > 0:
			marks -= 1
			event = "mark_lost"
		elif division < DIVISIONS:
			division += 1
			marks = marks_needed() - 1
			event = "division_down"
		elif tier > 0 and not was_protected:
			tier -= 1
			division = 1
			marks = marks_needed() - 1
			event = "demoted"
		else:
			event = "protected" if tier > 0 else "floor"
	best = maxi(best, tier)
	return {"event": event, "before": before, "after": snapshot(), "gain": gain, "won": won}

func _promote() -> void:
	series = {}
	tier += 1
	marks = 0
	protect = PROTECT_GAMES
	if by_points():
		division = 0
		points = 0
	else:
		division = DIVISIONS

## A dificuldade do bot, de 0 (Ferro IV) a 1 (o topo do Soberano).
func difficulty() -> float:
	return clampf(step() / TOP_STEP, 0.0, 1.0)

## O ritmo do bot (rules.ai_profile): do Ferro, que dá tempo para apontar, ao Diamante I, que já
## dispara sem pausa e se esquiva, e daí ao Soberano, mais duro do que o nível DIFÍCIL.
static func ai_profile_for(d: float) -> Dictionary:
	var easy := {"fire_gap": 2.4, "move": 0.34, "power_gap": 9.5, "ultimate_wait": 42.0, "charge_tick": 2.4, "ultimate_gap": 45.0, "ultimate_rate": 1.0}
	var hard := {"fire_gap": 0.3, "move": 0.9, "power_gap": 1.5, "ultimate_wait": 6.0, "charge_tick": 0.8, "ultimate_gap": 14.0, "ultimate_rate": 2.0}
	var top := {"fire_gap": 0.0, "move": 1.0, "power_gap": 0.4, "ultimate_wait": 2.0, "charge_tick": 0.45, "ultimate_gap": 7.0, "ultimate_rate": 2.5}
	var split := DIVISIONS * (MASTER) / TOP_STEP          # Diamante I
	var out := {}
	for key in easy:
		if d <= split:
			out[key] = lerpf(float(easy[key]), float(hard[key]), d / split)
		else:
			out[key] = lerpf(float(hard[key]), float(top[key]), (d - split) / (1.0 - split))
	out["dodge"] = d >= 0.22
	out["boosts"] = d >= split
	return out

func ai_profile() -> Dictionary:
	return ai_profile_for(difficulty())

## O rival: ao acaso, nunca o teu robô; dos robôs de sempre no Ferro e no Bronze, cada vez mais das
## versões difíceis (12 a 23) a subir, só elas do Diamante para cima.
func rival(player_skin: int, rng: RandomNumberGenerator) -> int:
	var hard_chance := clampf((tier - 1) * 0.2, 0.0, 1.0)
	var pool: Array = range(12, 24) if rng.randf() < hard_chance else range(1, 12)
	pool.erase(player_skin)
	return int(pool[rng.randi() % pool.size()])

func load_progress() -> void:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return
	if config.has_section("_security") and not SecurityGuard.verify_config(config, "ranked"):
		return
	tier = clampi(int(config.get_value("ranked", "tier", 0)), 0, TIERS.size() - 1)
	division = clampi(int(config.get_value("ranked", "division", DIVISIONS)), 0, DIVISIONS)
	if not by_points() and division == 0:
		division = DIVISIONS
	marks = clampi(int(config.get_value("ranked", "marks", 0)), 0, 6)
	points = maxi(0, int(config.get_value("ranked", "points", 0)))
	fortitude = clampi(int(config.get_value("ranked", "fortitude", 0)), 0, FORTITUDE_MAX)
	shields = clampi(int(config.get_value("ranked", "shields", 0)), 0, 1)
	streak = maxi(0, int(config.get_value("ranked", "streak", 0)))
	series = config.get_value("ranked", "series", {})
	protect = clampi(int(config.get_value("ranked", "protect", 0)), 0, PROTECT_GAMES)
	wins = maxi(0, int(config.get_value("ranked", "wins", 0)))
	losses = maxi(0, int(config.get_value("ranked", "losses", 0)))
	best = clampi(maxi(tier, int(config.get_value("ranked", "best", 0))), 0, TIERS.size() - 1)

func save_progress() -> int:
	var config := ConfigFile.new()
	for key in ["tier", "division", "marks", "points", "fortitude", "shields", "streak", "series", "protect", "wins", "losses", "best"]:
		config.set_value("ranked", key, get(key))
	SecurityGuard.sign_config(config, "ranked")
	return config.save(path)
