extends "res://tests/regression/test_fight.gd"
## Mede a sequência normal no relógio real, incluindo as pausas de impacto.
## Uma rajada é um ataque. A barreira da arena não conta para o dano do lutador.

const FAISCA := 7
const MAGNUS := 11
const FAST := [FAISCA, 10, 5, 0, 8, 3]
const HEAVY := [1, 4, MAGNUS] # Salvo, Bigorna e Magnus

func measure(skin: int, fps: int) -> Dictionary:
	# Muito perto, o Broto usa a defesa em vez da sequência de chicotes.
	fresh([skin, (skin + 1) % 12, (skin + 2) % 12], [(skin + 3) % 12, (skin + 4) % 12, (skin + 5) % 12], 4.6 if skin == 3 else 1.65)
	var f = g.leader(0)
	var side: Dictionary = g.sides[0]
	var count: int = f.kit.base.size()
	var initial: int = f.blows
	var times: Array[float] = []
	var damage := 0.0
	var peak := 0.0
	for i in 5 * fps:
		if f.blows - initial < count:
			f.press("ataque")
		g.step(1.0 / fps)
		if side.combo_hurt > damage:
			if f.route == "base" and f.idx == times.size():
				times.append(float(i + 1) / fps)
			peak = maxf(peak, side.combo_hurt - damage)
			damage = side.combo_hurt
		if f.blows - initial == count and f.state != "ataque":
			break
	var tag := "%s %d FPS" % [g.called(skin), fps]
	check(times.size() == count and times[0] >= Rules.OPENING / Rules.FIGHT_SPEED,
		"%s gives time to react and connects the full sequence %s" % [tag, times])
	var third := times[2] if times.size() >= 3 else INF
	check(third <= 1.20 + 2.0 / fps, "%s third move %.3fs, %.1f damage in %d moves" % [tag, third, damage, count])
	f.loose()
	check(is_equal_approx(f.pace(), f.kit.ritmo), "%s keeps its non-combo pace" % tag)
	return {"third": third, "mean": damage / count, "peak": peak, "total": damage}

func compare_roster(fps: int) -> void:
	var results := []
	var slowest_fast := 0.0
	var strongest_fast := 0.0
	var fastest_heavy := INF
	var lightest_heavy := INF
	for skin in Rules.KITS.size():
		var result := measure(skin, fps)
		results.append(result)
		if skin in FAST:
			slowest_fast = maxf(slowest_fast, result.third)
			strongest_fast = maxf(strongest_fast, result.mean)
		if skin in HEAVY:
			fastest_heavy = minf(fastest_heavy, result.third)
			lightest_heavy = minf(lightest_heavy, result.mean)
		await process_frame
	for skin in results.size():
		var r: Dictionary = results[skin]
		var tag := "%s %d FPS" % [g.called(skin), fps]
		if skin != FAISCA:
			check(results[FAISCA].third < r.third and results[FAISCA].mean < r.mean, "Faísca is faster and lighter than " + tag)
		if skin not in FAST:
			check(slowest_fast < r.third and strongest_fast < r.mean, "Fast group strikes sooner and lighter than " + tag)
		if skin not in HEAVY:
			check(fastest_heavy > r.third and lightest_heavy > r.mean, "Salvo, Bigorna and Magnus strike later and harder than " + tag)
		if skin != MAGNUS:
			var heavy: Dictionary = results[MAGNUS]
			check(heavy.third > r.third and heavy.mean > r.mean and heavy.peak > r.peak and heavy.total > r.total,
				"Magnus is slower and hits harder than " + tag)

func run() -> void:
	await process_frame
	g = load("res://scenes/fight.tscn").instantiate()
	root.add_child(g)
	await process_frame
	g.set_process(false)
	g.hud.set_process(false)
	for fps in [30, 60, 120]:
		await compare_roster(fps)
	for skin in Rules.OWN:
		var kit := Rules.kit_of(skin)
		var f = g.leader(0)
		f.dress(skin)
		f.state = "ataque"
		f.route = "base"
		check(is_equal_approx(f.pace(), kit.ritmo), "Alternate kit %d keeps its own timing" % skin)
	g.queue_free()
	await process_frame
	quit(1 if failures > 0 else 0)
