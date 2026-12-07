extends RefCounted
## Os recordes do MATA-MATA, guardados no telemóvel (user://brawl_records.cfg): mais abates numa
## partida, a melhor sequência, o melhor lugar, as partidas jogadas e as vitórias. No fim de cada
## partida (menos no MODO ESPECTADOR) junta-se o resultado e diz-se que recordes caíram.

const PATH := "user://brawl_records.cfg"
const SECTION := "recordes"

## Os recordes guardados (tudo a 0 na primeira vez; o melhor lugar 0 = ainda nenhum).
static func read(path: String = PATH) -> Dictionary:
	var out := {"best_kills": 0, "best_streak": 0, "best_place": 0, "matches": 0, "wins": 0}
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		for key in out:
			out[key] = int(cfg.get_value(SECTION, key, out[key]))
	return out

## Junta uma partida ({kills, streak, place}) aos recordes e grava. Devolve {records, beaten}: os
## recordes como ficaram e os que caíram ("best_kills", "best_streak", "best_place").
static func submit(result: Dictionary, path: String = PATH) -> Dictionary:
	var rec: Dictionary = read(path)
	var beaten: Array = []
	var kills: int = int(result.get("kills", 0))
	var streak: int = int(result.get("streak", 0))
	var place: int = int(result.get("place", 0))
	if kills > int(rec.best_kills):
		rec.best_kills = kills
		beaten.append("best_kills")
	if streak > int(rec.best_streak):
		rec.best_streak = streak
		beaten.append("best_streak")
	if place > 0 and (int(rec.best_place) == 0 or place < int(rec.best_place)):
		rec.best_place = place
		beaten.append("best_place")
	rec.matches = int(rec.matches) + 1
	if place == 1:
		rec.wins = int(rec.wins) + 1
	var cfg := ConfigFile.new()
	for key in rec:
		cfg.set_value(SECTION, key, int(rec[key]))
	cfg.save(path)
	return {"records": rec, "beaten": beaten}
