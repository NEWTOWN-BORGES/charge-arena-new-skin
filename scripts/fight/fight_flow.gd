extends RefCounted
## O movimento dos robôs da LUTA. Não inventa poses: pega nas que já há (fight_clips.gd, fight_moves.gd) e liga-as como uma dança.
##
## 1. Uma pose não acaba para começar a outra: a curva atravessa-as, acelera até ao instante em que bate, e só aí trava.
## 2. O corpo não mexe todo ao mesmo tempo: a bacia puxa o tronco, o tronco puxa o ombro; a cabeça e a outra mão vêm atrás.
## 3. De um golpe para o seguinte cada junta leva a velocidade que trazia: não se recomeça do zero.
## 4. O peso: inclina-se para onde arranca, trava para trás, deita-se nas curvas, e uma pancada faz o corpo todo abanar.
## 5. A corrida e os passos curtos de quem tem o rival à frente, cada escola com os seus.

const Motion = preload("res://scripts/presentation/robot_motion.gd")
const Fight = preload("res://scripts/fight/fight_clips.gd")
const Moves = preload("res://scripts/fight/fight_moves.gd")
const Gestures = preload("res://scripts/presentation/robot_clips.gd")

const CALM := ["livre", "guarda", "ataque", "disparo", "abilidade", "apoio", "energia", "ult", "atingido", "quebrada", "perdido", "solta"]
# Quanto cada parte do corpo se adianta (ou atrasa) em relação ao golpe, em segundos.
const LEAD := {"at": 0.020, "hips": 0.024, "foot_l": 0.015, "foot_r": 0.015, "sole_l": 0.010, "sole_r": 0.010, "chest": 0.011, "head": -0.016}
const LATE := {"arm": -0.020, "bend": -0.030}          # o braço que não bate
const LIMB := {"r": ["arm_r", "bend_r"], "l": ["arm_l", "bend_l"], "both": ["arm_r", "bend_r", "arm_l", "bend_l"], "leg_r": ["foot_r", "sole_r"], "leg_l": ["foot_l", "sole_l"]}

# Como corre cada escola. lean: quanto o tronco se deita; low: quanto a bacia desce; reach: o tamanho do passo; tuck: quanto o calcanhar
# sobe atrás; twist: quanto os ombros rodam contra a bacia; bounce: o salto de cada passo; wide: os pés afastados; beat: a cadência;
# pump: quanto os braços bombeiam (0 = ficam na pose de ar, br, al, bl); glide: não corre, desliza no ar.
const RUNS := {
	"boxe": {"lean": 0.50, "low": 0.10, "reach": 1.12, "tuck": 1.15, "twist": 1.0, "bounce": 1.0, "pump": 1.0},
	"trincheira": {"lean": 0.52, "low": 0.17, "reach": 0.98, "tuck": 0.8, "twist": 0.45, "bounce": 0.7, "wide": 0.05, "pump": 0.10, "ar": [.86, .50, .16], "br": 1.55, "al": [1.12, .72, .06], "bl": 1.25},
	"astros": {"glide": 1.0, "lean": 0.62, "low": -0.10, "ar": [1.75, .05, .30], "br": .35, "al": [-.75, 0, .55], "bl": .30},
	"florido": {"lean": 0.26, "low": 0.0, "reach": 1.0, "tuck": 1.25, "twist": 0.9, "bounce": 2.0, "beat": 1.08, "pump": 0.12, "ar": [-.70, 0, 1.15], "br": .30, "al": [-.70, 0, 1.15], "bl": .30},
	"jardim": {"lean": 0.30, "low": 0.03, "reach": 0.92, "tuck": 1.2, "twist": 0.9, "bounce": 1.7, "beat": 1.12, "pump": 0.16, "ar": [-.55, 0, .95], "br": .45, "al": [-.55, 0, .95], "bl": .45},
	"luta": {"lean": 0.62, "low": 0.20, "reach": 0.92, "tuck": 0.65, "twist": 1.25, "bounce": 0.9, "wide": 0.09, "beat": 0.86, "pump": 0.55, "ar": [.40, .05, .72], "br": 1.05, "al": [.40, .05, .72], "bl": 1.05},
	"vazio": {"glide": 1.0, "lean": 0.40, "low": -0.04, "ar": [-.62, .10, .46], "br": .12, "al": [.42, .10, .50], "bl": .55},
	"oficina": {"lean": 0.48, "low": 0.13, "reach": 0.86, "tuck": 0.9, "twist": 0.8, "bounce": 1.1, "wide": 0.06, "beat": 1.16, "pump": 0.75, "ar": [1.10, .10, .42], "br": 2.25, "keep_r": 1.0},
	"ninja": {"lean": 0.86, "low": 0.17, "reach": 1.28, "tuck": 1.1, "twist": 0.35, "bounce": 0.45, "beat": 1.10, "pump": 0.05, "ar": [-1.18, 0, .30], "br": .08, "al": [-1.22, 0, .26], "bl": .08},
	"mare": {"lean": 0.34, "low": 0.05, "reach": 1.12, "tuck": 1.0, "twist": 0.7, "bounce": 1.0, "beat": 0.90, "pump": 0.7, "ar": [.05, .05, .55], "br": 1.35, "keep_r": 1.0},
	"trovao": {"glide": 1.0, "lean": 0.96, "low": -0.02, "ar": [-1.25, 0, .32], "br": .10, "al": [1.70, .10, .05], "bl": .10},
	"ritmo": {"lean": 0.36, "low": 0.08, "reach": 1.10, "tuck": 1.2, "twist": 1.5, "bounce": 1.35, "pump": 0.85, "loose": 1.0},
	"corrente": {"lean": 0.42, "low": 0.11, "reach": 1.04, "tuck": 0.95, "twist": 0.9, "bounce": 1.0, "pump": 0.8, "ar": [-.72, 0, .62], "br": .30, "keep_r": 1.0},
	"cavaleiro": {"lean": 0.42, "low": 0.09, "reach": 1.16, "tuck": 1.0, "twist": 0.55, "bounce": 0.8, "beat": 0.94, "pump": 0.85, "ar": [-.52, .05, .52], "br": .28, "keep_r": 1.0},
	"iman": {"glide": 1.0, "lean": 0.24, "low": -0.09, "ar": [.35, -.05, .78], "br": .50, "al": [.35, -.05, .78], "bl": .50},
	"lanceiro": {"lean": 0.50, "low": 0.13, "reach": 1.20, "tuck": 1.05, "twist": 0.45, "bounce": 0.7, "pump": 0.8, "ar": [.30, .05, .42], "br": .95, "keep_r": 1.0},
	"foice": {"lean": 0.56, "low": 0.13, "reach": 1.14, "tuck": 0.9, "twist": 0.4, "bounce": 0.6, "beat": 0.92, "pump": 0.55, "ar": [-.66, .35, .66], "br": .22, "keep_r": 1.0},
	"boneco": {"lean": 0.20, "low": 0.04, "reach": 0.9, "tuck": 0.8, "twist": 0.8, "bounce": 1.0, "pump": 0.9},
}

# A guarda nunca está quieta. hz: o ritmo; hop: aos saltinhos; side: o peso de um pé para o outro; roll: os ombros; twist: roda; arms: as mãos.
const GROOVES := {
	"boxe": {"hz": 2.1, "hop": .050, "side": .022, "roll": .03, "twist": .07, "arms": .08},
	"trincheira": {"hz": 0.85, "hop": .010, "side": .018, "roll": .025, "twist": .05, "arms": .03, "scan": .28},
	"astros": {"hz": 0.42, "float": .055, "side": .030, "roll": .05, "twist": .08, "arms": .13},
	"florido": {"hz": 0.52, "float": .022, "side": .03, "roll": .05, "twist": .08, "arms": .17},
	"jardim": {"hz": 0.60, "float": .012, "side": .025, "roll": .04, "twist": .05, "arms": .13},
	"luta": {"hz": 0.95, "hop": .012, "side": .060, "roll": .08, "twist": .06, "arms": .11},
	"vazio": {"hz": 0.33, "float": .022, "side": .012, "roll": .02, "twist": .04, "arms": .07},
	"oficina": {"hz": 1.25, "hop": .016, "side": .028, "roll": .04, "twist": .04, "arms": .05, "scan": .16},
	"ninja": {"hz": 1.45, "hop": .010, "side": .026, "roll": .02, "twist": .05, "arms": .05},
	"mare": {"hz": 0.50, "hop": .004, "side": .050, "roll": .050, "twist": .05, "arms": .06},
	"trovao": {"hz": 0.70, "float": .035, "side": .020, "roll": .03, "twist": .05, "arms": .08},
	"ritmo": {"hz": 1.05, "hop": .030, "side": .125, "roll": .12, "twist": .22, "arms": .26, "ginga": .30},
	"corrente": {"hz": 0.80, "hop": .012, "side": .050, "roll": .08, "twist": .07, "arms": .12, "scan": .12},
	"cavaleiro": {"hz": 0.55, "hop": .006, "side": .020, "roll": .015, "twist": .04, "arms": .055},
	"iman": {"hz": 0.46, "float": .040, "side": .015, "roll": .02, "twist": .04, "arms": .10},
	"lanceiro": {"hz": 1.15, "hop": .022, "side": .020, "roll": .02, "twist": .06, "arms": .05},
	"foice": {"hz": 0.40, "hop": .008, "side": .030, "roll": .05, "twist": .07, "arms": .08},
	"boneco": {"hz": 0.35, "hop": 0.0, "side": .012, "roll": .012, "twist": .0, "arms": .02},
}

# A investida de cada um, com os nomes curtos de fight_moves.gd. O BROTO surfa e o FAÍSCA corre em sombra: esses têm a sua.
const DASHES := {
	"boxe": {"c": [-.78, -.45, 0], "h": [-.30, -.30, 0], "k": [.48, .35, 0], "at": [0, -.10, 0], "ar": [-.95, .10, .32], "br": .95, "al": [1.38, .20, .04], "bl": .85, "fl": [-.02, .24, -.44], "fr": [.02, .36, .76], "sr": [-1.15, 0, 0], "sl": [-.15, 0, 0]},
	"trincheira": {"c": [-.62, -.92, 0], "h": [-.20, -.40, 0], "k": [.34, .78, 0], "at": [0, -.20, 0], "al": [1.02, .92, .08], "bl": 2.10, "ar": [.30, .10, .34], "br": 1.40, "fl": [-.04, .16, -.46], "fr": [.04, .30, .62], "sr": [-1.0, 0, 0], "sl": [-.10, 0, 0]},
	"astros": {"c": [-1.00, .20, .05], "h": [-.70, .10, 0], "k": [.75, -.10, 0], "at": [0, .16, 0], "ar": [2.55, .10, .14], "br": .12, "al": [-.75, 0, .48], "bl": .28, "fr": [.04, .38, .72], "fl": [-.05, .28, .84], "sr": [-1.35, 0, 0], "sl": [-1.35, 0, 0]},
	"luta": {"c": [-1.00, 0, 0], "h": [-.35, 0, 0], "k": [.40, 0, 0], "at": [0, -.22, 0], "ar": [.72, -.10, 1.05], "br": .90, "al": [.72, -.10, 1.05], "bl": .90, "fl": [-.10, .14, -.42], "fr": [.10, .28, .60], "sr": [-1.0, 0, 0], "sl": [-.05, 0, 0]},
	"vazio": {"c": [-.52, .36, 0], "h": [-.32, .20, 0], "k": [.18, -.22, 0], "at": [0, .10, 0], "ar": [-.80, .10, .48], "br": .08, "al": [1.36, .10, .16], "bl": .22, "fr": [.04, .24, .52], "fl": [-.05, .16, .68], "sr": [-1.15, 0, 0], "sl": [-1.15, 0, 0]},
	"oficina": {"c": [-.58, .20, 0], "h": [-.20, .10, 0], "k": [.28, 0, 0], "at": [0, -.12, 0], "ar": [2.72, .10, .24], "br": .85, "al": [.92, .30, .30], "bl": 1.50, "fl": [-.05, .18, -.46], "fr": [.05, .32, .60], "sr": [-1.0, 0, 0], "sl": [-.05, 0, 0]},
	"ritmo": {"c": [-.44, .50, .14], "h": [-.20, .30, .10], "k": [.20, -.30, 0], "at": [0, .02, 0], "ar": [-.42, 0, 1.25], "br": .35, "al": [1.55, .10, .50], "bl": .45, "fl": [-.02, .34, -.74], "fr": [.02, .38, .78], "sr": [-1.2, 0, 0], "sl": [-.45, 0, 0]},
	# Em cima da onda: de lado, joelhos dobrados, o tridente apontado.
	"mare": {"c": [-.30, .92, .10], "h": [-.05, .85, 0], "k": [.10, -.90, 0], "at": [0, .34, 0], "ar": [1.42, 0, .12], "br": .15, "al": [.30, 0, 1.40], "bl": .45, "fr": [.02, .42, -.40], "fl": [-.02, .42, .40], "sr": [.10, .9, 0], "sl": [-.10, .9, 0]},
	"corrente": {"c": [-.56, .62, 0], "h": [-.20, .30, 0], "k": [.22, -.52, 0], "at": [0, -.08, 0], "ar": [-.85, 0, .82], "br": .18, "al": [1.55, .20, .08], "bl": .40, "fl": [-.03, .22, -.52], "fr": [.03, .32, .66], "sr": [-1.05, 0, 0], "sl": [-.10, 0, 0]},
	"cavaleiro": {"c": [-.58, .58, 0], "h": [-.22, .35, 0], "k": [.28, -.48, 0], "at": [0, -.14, 0], "ar": [1.52, 0, -.02], "br": .30, "al": [-.75, 0, .40], "bl": .45, "fr": [.03, .20, -.56], "fl": [-.03, .34, .72], "sl": [-1.1, 0, 0], "sr": [-.10, 0, 0]},
	"iman": {"c": [-.48, 0, 0], "h": [-.38, 0, 0], "k": [.18, 0, 0], "at": [0, .12, 0], "ar": [1.55, -.05, .22], "br": .15, "al": [-.55, 0, .60], "bl": .35, "fr": [.05, .16, .46], "fl": [-.06, .11, .58], "sr": [-1.0, 0, 0], "sl": [-1.0, 0, 0]},
	"lanceiro": {"c": [-.62, .42, 0], "h": [-.24, .28, 0], "k": [.32, -.32, 0], "at": [0, -.18, 0], "ar": [.92, .10, .08], "br": .62, "al": [1.36, .62, 0], "bl": .45, "fr": [.03, .22, -.52], "fl": [-.03, .34, .74], "sl": [-1.1, 0, 0], "sr": [-.10, 0, 0]},
	"foice": {"c": [-.62, -.52, 0], "h": [-.24, -.28, 0], "k": [.32, .42, 0], "at": [0, -.10, 0], "ar": [-.72, .50, .92], "br": .22, "al": [.92, .52, .18], "bl": .85, "fr": [.04, .32, .66], "fl": [-.04, .22, -.50], "sr": [-1.05, 0, 0], "sl": [-.10, 0, 0]},
	"boneco": {"c": [-.50, 0, 0], "ar": [.6, 0, .5], "br": .8, "al": [.6, 0, .5], "bl": .8, "fl": [-.03, .16, -.40], "fr": [.03, .26, .55], "sr": [-1.0, 0, 0]},
}

static var _curves := {}               # nome -> as pistas prontas a usar
static var _poses := {}                # as poses curtas já traduzidas

var f                                  # de quem é
var lean := Vector2.ZERO               # o corpo inteiro, à volta dos pés: x = para a frente, y = para a direita (rad)
var skid := 0.0                        # 0 a 1: a travar da corrida
var rush := 0.0                        # 0 a 1: lançado a fundo
var _shown := Motion.Pose.new()        # a pose que se viu na última imagem
var _speed := Motion.Pose.new()        # e a velocidade de cada junta
var _off := Motion.Pose.new()          # o que falta entre a pose velha e a nova
var _roll := Motion.Pose.new()         # e o embalo com que se vinha
var _q := Motion.Pose.new()
var _since := 9.0
var _stiff := 30.0
var _cut := false
var _was := Vector3.ZERO
var _pull := Vector3.ZERO
var _sway := Vector3.ZERO              # o tronco a abanar: x = para trás, y = torcido, z = para o lado
var _sway_v := Vector3.ZERO
var _dip := 0.0                        # os joelhos a dobrar
var _dip_v := 0.0
var _feet := 0.0                       # o compasso dos passos curtos
var _slip := Vector3.ZERO              # quanto o corpo andou desde que bateu: os pés ficam onde estavam
var _slip_t := 9.0
var _near := 0.0                       # 0 a 1: com o rival à frente, de guarda feita
var _hasty := 0.0                      # 0 a 1: a correr
var _ph := 0.0                         # a passada da corrida
var _eyes := 0.0                       # para que lado olha: quem corre não perde o rival de vista
var _round := 0.0                      # quanto o corpo já ia à roda sobre si, e a que velocidade
var _round_v := 0.0
var _rest := 0.0                       # o que falta dessa volta
var _burst := 0.0

func _init(p_fighter) -> void:
	f = p_fighter

## O robô mudou de sítio, de corpo ou de ronda: nada do que vinha de trás conta.
func reset() -> void:
	lean = Vector2.ZERO
	skid = 0.0
	rush = 0.0
	_speed.clear()
	_speed.bend_l = 0.0
	_speed.bend_r = 0.0
	_since = 9.0
	_cut = false
	_was = Vector3.ZERO
	_pull = Vector3.ZERO
	_sway = Vector3.ZERO
	_sway_v = Vector3.ZERO
	_dip = 0.0
	_dip_v = 0.0
	_slip_t = 9.0
	_round = 0.0
	_round_v = 0.0
	_rest = 0.0
	_eyes = 0.0
	_hasty = 0.0

# ---- 1. as curvas

## As pistas de um gesto com a velocidade em cada instante já calculada: faz-se uma vez.
static func curves(name: String, data: Dictionary) -> Dictionary:
	if not _curves.has(name):
		var out := {}
		for field in data.tracks:
			out[field] = _curve(data.tracks[field], float(data.get("hit", -1.0)), bool(data.get("loop", false)))
		_curves[name] = out
	return _curves[name]

static func _curve(keys: Array, hit: float, loop: bool) -> Array:
	var at := PackedFloat32Array()
	var value := []
	for key in keys:
		at.append(float(key[0]))
		value.append(key[1] if key[1] is Vector3 else float(key[1]))
	var many := keys.size()
	var slope := []
	for k in many - 1:
		slope.append((value[k + 1] - value[k]) / maxf(at[k + 1] - at[k], 0.001))
	var enter := []
	var leave := []
	for k in many:
		var before = slope[k - 1] if k > 0 else (slope[-1] if loop and many > 1 else null)
		var after = slope[k] if k < many - 1 else (slope[0] if loop and many > 1 else null)
		var pass_by = value[k] * 0.0
		if before != null and after != null:
			pass_by = _between(before, after)
		elif after != null:
			pass_by = after * 0.35
		enter.append(pass_by)
		leave.append(pass_by)
		if before != null and k > 0 and absf(at[k] - hit) < 0.006:
			# Mesmo a 30 fps, deixa ver a extensão do braço antes do contacto.
			enter[k] = before * 1.20
			leave[k] = before * 0.12
	return [at, value, enter, leave]

## A velocidade com que se atravessa uma pose sem passar do ponto: nenhuma, se é ali que se volta para trás.
static func _between(a, b) -> Variant:
	if a is Vector3:
		return Vector3(_mean(a.x, b.x), _mean(a.y, b.y), _mean(a.z, b.z))
	return _mean(a, b)

static func _mean(a: float, b: float) -> float:
	return 0.0 if a * b <= 0.0 else 2.0 * a * b / (a + b)

static func sample(c: Array, t: float) -> Variant:
	var at: PackedFloat32Array = c[0]
	var last := at.size() - 1
	if t <= at[0] or last == 0:
		return c[1][0]
	if t >= at[last]:
		return c[1][last]
	var k := 0
	while t >= at[k + 1]:
		k += 1
	var long := at[k + 1] - at[k]
	var x := (t - at[k]) / long
	var x2 := x * x
	var x3 := x2 * x
	return c[1][k] * (2.0 * x3 - 3.0 * x2 + 1.0) + c[3][k] * ((x3 - 2.0 * x2 + x) * long) + c[1][k + 1] * (3.0 * x2 - 2.0 * x3) + c[2][k + 1] * ((x3 - x2) * long)

## Uma pose escrita com os nomes curtos, pronta a usar.
static func _pose(kind: String, school: String, table: Dictionary) -> Dictionary:
	var key := kind + school
	if not _poses.has(key):
		var out := {}
		for short in table[school]:
			if Moves.SHORT.has(short):
				out[Moves.SHORT[short]] = Moves._full(table[school][short])
		_poses[key] = out
	return _poses[key]

## A curva da junta já acelera no fim. Um balanço leve mantém a preparação visível
## e chega ao contacto no instante do dano, mesmo nos golpes curtos de um combo.
static func ramp(t: float, hit: float, single: bool) -> float:
	if hit <= 0.0:
		return t
	if t < hit:
		var phase := maxf(t, 0.0) / hit
		return hit * phase * lerpf(0.90, 1.0, phase)
	if not single:
		return t
	var x := t - hit
	return hit + x * x / (x + 0.040)

## O avanço de um golpe, em partes da velocidade que bastava para lá chegar: começa parado e acaba lançado. `x`: 0 a 1 até bater.
static func lunge(x: float) -> float:
	var c := clampf(x, 0.02, 0.98)
	return 1.6 * pow(c, 0.6) * (1.0 - c) / (1.0 - pow(c, 1.6))

# ---- 2. o corpo em cadeia

func _lay(p, name: String, data: Dictionary, t: float) -> void:
	var list := curves(name, data)
	var hit := float(data.get("hit", -1.0))
	var loop := bool(data.get("loop", false))
	var long := float(data.len)
	var limb: Array = LIMB.get(String(data.get("arm", "")), [])
	var hurry := clampf(hit / 0.12, 0.35, 1.0) if hit > 0.0 else 0.6
	for field: String in list:
		var early := 0.0
		if field not in limb:
			early = float(LEAD.get(field, LATE.get(field.get_slice("_", 0), 0.0)))
		var when := t + early * hurry
		p.set(field, sample(list[field], fposmod(when, long) if loop else clampf(when, 0.0, long)))

# ---- 3. o embalo

## Vai mudar de gesto: o que se vê agora passa ao seguinte sem perder a velocidade. `fade`: quanto demora. `hit_in`: daqui a quanto
## bate, se for um golpe: nessa altura já tem de estar na pose dele.
func cut(fade: float, hit_in := 0.0) -> void:
	_cut = true
	_stiff = 13.0 + 1.10 / (fade + 0.004)
	if hit_in > 0.0:
		_stiff = clampf(4.4 / hit_in, 22.0, 90.0)

static func _less(o, a, b) -> void:
	o.at = a.at - b.at
	o.hips = a.hips - b.hips
	o.chest = a.chest - b.chest
	o.head = a.head - b.head
	o.arm_l = a.arm_l - b.arm_l
	o.arm_r = a.arm_r - b.arm_r
	o.hand_l = a.hand_l - b.hand_l
	o.foot_l = a.foot_l - b.foot_l
	o.foot_r = a.foot_r - b.foot_r
	o.sole_l = a.sole_l - b.sole_l
	o.sole_r = a.sole_r - b.sole_r
	o.bend_l = a.bend_l - b.bend_l
	o.bend_r = a.bend_r - b.bend_r
	o.toe_l = a.toe_l - b.toe_l
	o.toe_r = a.toe_r - b.toe_r

static func _more(p, a, x: float, b, y: float) -> void:
	p.at += a.at * x + b.at * y
	p.hips += a.hips * x + b.hips * y
	p.chest += a.chest * x + b.chest * y
	p.head += a.head * x + b.head * y
	p.arm_l += a.arm_l * x + b.arm_l * y
	p.arm_r += a.arm_r * x + b.arm_r * y
	p.hand_l += a.hand_l * x + b.hand_l * y
	p.foot_l += a.foot_l * x + b.foot_l * y
	p.foot_r += a.foot_r * x + b.foot_r * y
	p.sole_l += a.sole_l * x + b.sole_l * y
	p.sole_r += a.sole_r * x + b.sole_r * y
	p.bend_l += a.bend_l * x + b.bend_l * y
	p.bend_r += a.bend_r * x + b.bend_r * y
	p.toe_l += a.toe_l * x + b.toe_l * y
	p.toe_r += a.toe_r * x + b.toe_r * y

static func _slow(v: Vector3, most: float) -> Vector3:
	return v.limit_length(most)

func _carry_on(p, dt: float) -> void:
	if _cut:
		_cut = false
		_since = 0.0
		_less(_off, _shown, p)
		# O embalo, sem exageros: um braço a sair de um murro não dá a volta ao corpo.
		for field: String in ["arm_l", "arm_r", "chest", "hips", "head", "hand_l", "sole_l", "sole_r"]:
			_roll.set(field, _slow(_speed.get(field), 15.0))
		for field: String in ["at", "foot_l", "foot_r"]:
			_roll.set(field, _slow(_speed.get(field), 5.0))
		_roll.bend_l = clampf(_speed.bend_l, -14.0, 14.0)
		_roll.bend_r = clampf(_speed.bend_r, -14.0, 14.0)
		_roll.toe_l = 0.0
		_roll.toe_r = 0.0
		# A meio de uma volta sobre si: acaba-a para o mesmo lado, em vez de saltar para a frente.
		_rest = wrapf(_round - p.whirl, -PI, PI)
		if absf(_round_v) > 5.0 and _rest * _round_v > 0.0 and absf(_rest) > 0.5:
			_rest -= TAU * signf(_round_v)
	_since += dt
	if _since < 0.6:
		var fall := exp(-_stiff * _since)
		_more(p, _off, (1.0 + _stiff * _since) * fall, _roll, _since * fall * 0.75)
		if _rest != 0.0:
			var slow := exp(-minf(_stiff, 26.0) * _since)
			p.whirl += _rest * (1.0 + minf(_stiff, 26.0) * _since) * slow
	if dt > 0.004:
		_round_v = clampf(wrapf(p.whirl - _round, -PI, PI) / dt, -40.0, 40.0)
	_round = p.whirl

# ---- 4. o peso

## Uma pancada: `push` no mundo, `much` = quanto pesa, `high` = 1 na cabeça, 0 no meio, -1 nas pernas.
func knock(push: Vector3, much: float, high: float) -> void:
	var to := Basis(Vector3.UP, f.yaw).inverse() * push
	var back := clampf(to.z, -1.0, 1.0)
	_sway_v += Vector3(back * (7.5 + 3.0 * high), to.x * 6.0 + randf_range(-4.5, 4.5), -to.x * 5.0 + randf_range(-2.5, 2.5)) * much
	_dip_v += (1.4 - 0.9 * high) * much

## Quem bate também sente: o tronco trava contra o golpe.
func thud(much: float) -> void:
	_sway_v += Vector3(1.6, randf_range(-1.0, 1.0), 0) * much
	_slip = Vector3.ZERO
	_slip_t = 0.0

func _weigh(dt: float, p) -> void:
	var here: Vector3 = f.vel
	var rate := (here - _was).limit_length(9.0) / maxf(dt, 0.008)
	_was = here
	_pull = _pull.lerp(rate.limit_length(70.0), 1.0 - exp(-dt * 13.0))
	var home := Basis(Vector3.UP, f.yaw).inverse()
	var a := home * _pull
	var v := home * here
	var want := Vector2.ZERO
	var state: String = f.state
	if f.grounded() and state in ["livre", "ataque", "guarda", "atingido", "disparo", "perdido", "abilidade"]:
		var share := 1.0 if state == "livre" else 0.42
		want.x = clampf(-a.z * 0.0062, -0.24, 0.24) * share + clampf(-v.z * 0.010, -0.05, 0.12) * (1.0 if state == "livre" else 0.0)
		want.y = clampf(a.x * 0.0058, -0.24, 0.24) * share
	elif state == "salto":
		want.x = clampf(-v.z * 0.014, -0.12, 0.18)
		want.y = clampf(v.x * 0.012, -0.14, 0.14)
	elif state == "investida":
		want.x = 0.10
		want.y = clampf(a.x * 0.004, -0.2, 0.2)
	lean = lean.lerp(want, 1.0 - exp(-dt * 12.0))
	var left := minf(dt, 0.05)
	while left > 0.0:
		var h := minf(left, 0.010)
		left -= h
		_sway_v += (-_sway * 230.0 - _sway_v * 12.5) * h
		_sway += _sway_v * h
		_dip_v += (-_dip * 210.0 - _dip_v * 17.0) * h
		_dip += _dip_v * h
	_sway = _sway.limit_length(0.62)
	var much := 0.45 if state in ["voa", "chao", "preso"] else 1.0
	p.chest += _sway * much
	p.hips += _sway * 0.34 * much
	p.head += (_sway * 0.55 - _sway_v * 0.016) * much
	p.arm_l += Vector3(-_sway.x * 0.7, _sway.y * 0.3, absf(_sway.x) * 0.45 + absf(_sway.z) * 0.3) * much
	p.arm_r += Vector3(-_sway.x * 0.7, -_sway.y * 0.3, absf(_sway.x) * 0.45 + absf(_sway.z) * 0.3) * much
	var drop := maxf(_dip + maxf(float(f.motion._drop), 0.0) * (1.0 if state in ["livre", "guarda", "ataque"] else 0.0), 0.0)
	if drop > 0.002 and state not in ["voa", "chao", "preso"]:
		p.at.y -= 0.30 * drop
		p.chest.x -= 0.34 * drop
		p.head.x += 0.16 * drop
		p.arm_l.z += 0.36 * drop
		p.arm_r.z += 0.36 * drop

# ---- 5. a guarda viva, os passos curtos e a corrida

func _stance(p, much: float) -> void:
	var stance: Dictionary = Fight.STANCES[f.kit.escola]
	for field in stance:
		p.set(field, lerp(p.get(field), stance[field], much))

## Na guarda não se está quieto: cada escola tem o seu balanço.
func _groove(p, much: float) -> void:
	if much < 0.01:
		return
	var g: Dictionary = GROOVES.get(f.kit.escola, GROOVES.boneco)
	var w: float = f.game.time * TAU * float(g.hz) + f.id * 1.7
	var side := sin(w)
	var up := absf(cos(w))
	p.at.x += float(g.side) * side * much
	p.at.y += (float(g.get("hop", 0.0)) * (up - 1.0) + float(g.get("float", 0.0)) * sin(w * 0.9)) * much
	p.hips.z += float(g.roll) * 0.6 * side * much
	p.chest.z -= float(g.roll) * side * much
	p.chest.y += float(g.twist) * sin(w + 0.6) * much
	p.hips.y += float(g.twist) * 0.4 * sin(w + 0.2) * much
	p.head.y -= float(g.twist) * 0.5 * sin(w + 0.6) * much
	p.head.y += float(g.get("scan", 0.0)) * sin(w * 0.31) * much
	var reach := float(g.arms) * much
	p.arm_l += Vector3(sin(w - 0.7), 0, 0.6 * cos(w - 0.7)) * reach
	p.arm_r += Vector3(sin(w + 2.4), 0, 0.6 * cos(w + 2.4)) * reach
	p.bend_l += 0.5 * reach * cos(w - 1.0)
	p.bend_r += 0.5 * reach * cos(w + 2.1)
	if g.has("ginga"):
		# A ginga: um pé vai atrás, o outro fica, e trocam; a mão do lado que fica protege a cara.
		var back := float(g.ginga) * much
		p.foot_r += Vector3(0.10 * maxf(side, 0.0), 0.10 * maxf(cos(w), 0.0) * maxf(-side, 0.0), 0.8 * maxf(side, 0.0)) * back
		p.foot_l += Vector3(-0.10 * maxf(-side, 0.0), 0.10 * maxf(-cos(w), 0.0) * maxf(side, 0.0), 0.8 * maxf(-side, 0.0)) * back
	elif float(g.get("hop", 0.0)) > 0.018:
		p.foot_l.y += 0.035 * maxf(side, 0.0) * up * much
		p.foot_r.y += 0.035 * maxf(-side, 0.0) * up * much
		p.sole_l.x -= 0.22 * maxf(side, 0.0) * much
		p.sole_r.x -= 0.22 * maxf(-side, 0.0) * much

## Com o rival à frente anda-se de guarda feita, a passos curtos: um pé empurra, o outro abre, e nunca se cruzam.
func _footwork(p, dt: float, speed: float, much: float) -> void:
	var beat := lerpf(1.9, 3.4, clampf(speed / 5.0, 0.0, 1.0))
	var old := int(floor(_feet / PI))
	_feet = fposmod(_feet + TAU * beat * dt, TAU)
	if much < 0.01:
		return
	if f.state == "livre" and int(floor(_feet / PI)) != old and speed > 1.6 and much > 0.5:
		f.game.stepped(f)
	var home := Basis(Vector3.UP, f.yaw).inverse() * (f.vel as Vector3)
	var way := Vector3(home.x, 0, home.z) / maxf(speed, 0.2)
	var unit: float = float(f.motion._long) * maxf(f.robot.scale.y, 0.1)
	var step := clampf(speed * 0.40 / beat / unit, 0.0, 0.62) * smoothstep(0.2, 1.4, speed) * much
	for i in 2:
		var q := fposmod(_feet / TAU + 0.5 * i, 1.0)
		var along := 0.5 - q / 0.40 if q < 0.40 else -0.5 + smoothstep(0.0, 1.0, (q - 0.40) / 0.60)
		var high := 0.0 if q < 0.40 else sin(PI * (q - 0.40) / 0.60) * 0.115 * step / 0.52
		var off := way * along * step + Vector3(0, high, 0)
		if i == 0:
			p.foot_l += off
			p.sole_l.x -= 0.5 * high / 0.115 * smoothstep(0.8, 0.4, q)
		else:
			p.foot_r += off
			p.sole_r.x -= 0.5 * high / 0.115 * smoothstep(0.8, 0.4, q)
	var bob := cos(_feet * 2.0) * step
	p.at.y -= 0.05 * step + 0.045 * bob
	p.chest.x += way.z * 0.16 * step / 0.52
	p.chest.z -= way.x * 0.15 * step / 0.52
	p.hips.y -= way.x * 0.30 * step / 0.52
	p.arm_l.x += 0.10 * bob
	p.arm_r.x -= 0.10 * bob

## A corrida: passadas compridas, o corpo lançado para a frente e os braços à maneira de cada um. Com o rival perto, as pernas correm
## para onde vai mas o tronco fica de guarda feita, virado para ele.
func _sprint(p, dt: float, much: float) -> void:
	if much < 0.005:
		return
	var m = f.motion
	var school: String = f.kit.escola if RUNS.has(f.kit.escola) else "boneco"
	var st: Dictionary = RUNS[school]
	var hands := _pose("run", school, RUNS)
	var ph: float = _ph
	var forth: float = -m._dir.z
	var side: float = m._dir.x
	var q: Motion.Pose = _q
	q.clear()
	var deep := float(st.lean) * (1.0 + 0.22 * rush)
	var turned: float = m._turned
	var ar: Vector3 = hands.get("arm_r", Vector3.ZERO)
	var al: Vector3 = hands.get("arm_l", Vector3.ZERO)
	if st.has("glide"):
		# Não corre: vai no ar, com as pernas para trás a ondular.
		var w: float = f.game.time * 5.0 + f.id
		q.at = Vector3(0.02 * sin(w * 0.5), -float(st.low) + 0.025 * sin(w * 0.7), 0)
		q.hips = Vector3(-deep * 0.72 * forth, turned, -side * 0.16)
		q.chest = Vector3(-deep * forth, turned * 0.3 + 0.05 * sin(w * 0.5), -side * 0.22)
		q.head = Vector3(0.10, 0, 0)
		q.foot_r = Vector3(0.03, 0.10 + 0.03 * sin(w), 0.24 + 0.22 * deep) + Vector3(-side, 0, 0) * 0.15
		q.foot_l = Vector3(-0.04, 0.17 + 0.03 * sin(w + 1.6), 0.34 + 0.34 * deep) + Vector3(-side, 0, 0) * 0.15
		q.sole_r = Vector3(-0.85, 0.05, 0)
		q.sole_l = Vector3(-1.10, 0.05, 0)
		q.arm_r = ar + Vector3(0.08 * sin(w * 0.8), 0, 0.06 * cos(w * 0.8))
		q.arm_l = al + Vector3(0.08 * sin(w * 0.8 + 1.4), 0, 0.06 * cos(w * 0.8 + 1.4))
		q.bend_r = float(st.br)
		q.bend_l = float(st.bl)
		_guard_up(p, q)
		p.mix(q, much)
		return
	var long: float = m._long
	var metres: float = maxf(m._speed, 0.05)
	var pace := metres / sqrt(9.8 * long)
	var reach := float(st.reach) * (1.0 + 0.10 * rush) * (1.0 - 0.18 * _near)
	var beat := minf(metres / maxf(long * (0.95 + 1.35 * pace), 0.1), 2.7 * float(m.style.get("cadence", 1.0))) * float(st.get("beat", 1.0)) * (1.0 + 0.12 * _near)
	var duty := clampf(reach * long * beat / metres, 0.20, 0.46)
	var old := int(floor(_ph / PI))
	_ph = fposmod(_ph + TAU * beat * dt, TAU)
	if int(floor(_ph / PI)) != old and much > 0.5:
		f.game.stepped(f)
	var mid := PI * duty
	var over := cos(ph - mid)                       # +1: o peso no pé direito
	var lift := cos(2.0 * ph - 2.0 * mid)           # +1: a meio do apoio; -1: no ar
	var c := cos(ph)
	var bounce := float(st.bounce)
	var twist := float(st.twist)
	var back: bool = m._back
	var facing := cos(atan2(m._dir.x, -m._dir.z) + turned)
	q.at = Vector3(over * 0.012, -float(st.low) - 0.052 * lift * bounce + 0.045 * bounce, 0)
	q.hips = Vector3(-(0.16 + 0.16 * deep) * facing, turned + c * 0.24 * signf(facing), over * 0.055)
	q.chest = Vector3(-deep * forth - 0.035 * lift * bounce, turned * 0.16 - c * 0.30 * twist, -side * 0.16 + over * 0.030 * twist)
	q.head = Vector3(0.08 + 0.05 * lift, c * 0.05, 0)
	for i in 2:
		var at := fposmod(ph / TAU + (0.5 if i == 0 else 0.0), 1.0)
		var foot: Array = m._footfall(at, duty, reach, 1.0, 1.0, facing)
		var spot: Vector3 = m._dir * float(foot[0]) + Vector3((float(st.get("wide", 0.0)) + 0.012) * (-1.0 if i == 0 else 1.0), float(foot[1]) * float(st.tuck) * (1.0 + 0.12 * rush), 0)
		spot.y += 0.050 * bounce * maxf(-lift, 0.0)
		if i == 0:
			q.foot_l = spot
			q.sole_l = Vector3(float(foot[2]), 0.05, 0)
			q.toe_l = float(foot[3])
		else:
			q.foot_r = spot
			q.sole_r = Vector3(float(foot[2]), 0.05, 0)
			q.toe_r = float(foot[3])
	# Os braços: a bombear contra as pernas, ou na pose da escola só a acompanhar o passo.
	var pump := float(st.pump)
	var s := c * (1.0 if not back else -0.6)
	var soft := 0.55 if st.has("loose") else 1.0
	var run_l := Vector3(0.12 + s * 1.02, 0.18 + 0.34 * maxf(s, 0.0), 0.12)
	var run_r := Vector3(0.12 - s * 1.02, 0.18 + 0.34 * maxf(-s, 0.0), 0.12)
	var fold_l := 1.50 * soft + s * 0.38
	var fold_r := 1.50 * soft - s * 0.38
	if st.has("al"):
		run_l = al + Vector3(s * 1.0, 0, 0.05 * lift) * pump
		fold_l = float(st.bl) + s * 0.22 * pump
	if st.has("ar"):
		var keep := 0.10 if st.has("keep_r") else pump
		run_r = ar + Vector3(-s * 1.0, 0, 0.05 * lift) * keep
		fold_r = float(st.br) - s * 0.22 * keep
	q.arm_l = run_l
	q.arm_r = run_r
	q.bend_l = fold_l
	q.bend_r = fold_r
	_guard_up(p, q)
	p.mix(q, much)

## Com o rival perto: o tronco e os braços da corrida `q` dão lugar aos da guarda, que `p` traz.
func _guard_up(p, q) -> void:
	if _near < 0.01:
		return
	q.arm_l = q.arm_l.lerp(p.arm_l, _near)
	q.arm_r = q.arm_r.lerp(p.arm_r, _near)
	q.bend_l = lerpf(q.bend_l, p.bend_l, _near)
	q.bend_r = lerpf(q.bend_r, p.bend_r, _near)
	q.chest = q.chest.lerp(p.chest + Vector3(q.chest.x * 0.45, 0, q.chest.z), _near)

## A travar: os pés à frente, o corpo atrás, de lado, a deixar um risco no chão.
func _brake(p, much: float) -> void:
	if much < 0.01:
		return
	var q: Motion.Pose = _q
	q.clear()
	q.at = Vector3(0, -0.24, 0.16)
	q.hips = Vector3(0.10, -0.42, 0)
	q.chest = Vector3(0.10, -0.30, 0.05)
	q.head = Vector3(-0.04, 0.0, 0)
	q.foot_l = Vector3(-0.06, 0.0, -0.52)
	q.sole_l = Vector3(0.26, 0.10, 0)
	q.foot_r = Vector3(0.12, 0.0, 0.10)
	q.sole_r = Vector3(-0.10, 0.75, 0)
	q.arm_l = Vector3(0.95, 0.05, 0.50)
	q.bend_l = 0.75
	q.arm_r = Vector3(-0.55, 0.0, 0.70)
	q.bend_r = 0.45
	if f.blade():
		q.arm_r = Vector3(-0.35, 0.0, 0.75)
		q.bend_r = 0.25
	p.mix(q, much)

# ---- tudo junto, a cada imagem

## `p` traz a passada do robot_motion.gd; sai daqui com a pose da luta.
func stage(p, dt: float) -> void:
	var state: String = f.state
	var speed := Vector2(f.vel.x, f.vel.z).length()
	var ground: bool = f.grounded()
	var free: bool = state == "livre"
	var foe = _rival()
	var gap: float = f.far() if foe != null else 99.0
	# Ao pé do rival anda-se de guarda feita; ao longe corre-se.
	_near = lerpf(_near, 1.0 - smoothstep(3.4, 4.6, gap), minf(dt * 8.0, 1.0))
	_hasty = lerpf(_hasty, smoothstep(2.4, 5.2, speed) if free else 0.0, minf(dt * 14.0, 1.0))
	var against: bool = f.go.length() < 0.15 or (f.vel as Vector3).dot(f.go) < -0.3 * speed * f.go.length()
	var stopping: bool = free and ground and against and speed > 2.2 and (skid > 0.0 or _hasty > 0.62 and _near < 0.8)
	if stopping and skid == 0.0:
		f.game.braked(f)
	skid = move_toward(skid, 1.0 if stopping else 0.0, dt * (13.0 if stopping else 6.0))
	rush = move_toward(rush, 1.0 if free and speed > float(f.kit.vel) * 0.92 and _near < 0.4 else 0.0, dt * (1.5 if free else 5.0))
	# O arranque: o pó fica onde ele estava.
	_burst = maxf(_burst - dt, 0.0)
	if free and ground and _burst <= 0.0 and _hasty < 0.35 and speed > 2.6 and _near < 0.6 and f.go.length() > 0.6:
		_burst = 0.6
		f.game.started(f)
	if state in CALM:
		_stance(p, 1.0)
		p.toe_l = 0.0
		p.toe_r = 0.0
		if free or state == "guarda":
			_groove(p, (1.0 - smoothstep(0.6, 3.2, speed)) * (1.0 if free else 0.35))
		if free and ground:
			_footwork(p, dt, speed, 1.0 - _hasty)
	if free:
		_sprint(p, dt, _hasty)
		_brake(p, skid * smoothstep(0.3, 2.6, speed))
	elif state == "salto" and f.clip == "":
		_aloft(p)
	if state == "investida" and DASHES.has(f.kit.escola):
		var pose := _pose("dash", f.kit.escola, DASHES)
		for field: String in pose:
			p.set(field, pose[field])
		# O corpo vai lançado, mas vivo: treme com a velocidade.
		var w: float = f.game.time * 23.0 + f.id
		p.chest.z += 0.035 * sin(w)
		p.arm_r.x += 0.05 * sin(w * 1.3)
		p.at.y += 0.012 * sin(w * 0.8)
	elif Fight.CLIPS.has(f.clip):
		var data: Dictionary = Fight.CLIPS[f.clip]
		var long := float(data.len)
		var t: float = f.clip_t
		var single: bool = state != "ataque" or not f.hit.has("vezes")
		t = ramp(t, float(data.get("hit", -1.0)), single)
		_lay(p, f.clip, data, fmod(t, long) if data.get("loop", false) else minf(t, long))
	elif Gestures.CLIPS.has(f.clip):
		var data: Dictionary = Gestures.CLIPS[f.clip]
		_lay(p, "gesto " + f.clip, data, minf(f.clip_t, float(data.len) * 0.98))
	if state == "voa":
		# Os braços e as pernas ficam para trás e batem ao vento.
		var w: float = f.game.time * 15.0 + f.id * 2.0
		var loose := clampf(f.vel.length() / 14.0, 0.15, 1.0) * 0.30
		p.arm_l += Vector3(sin(w), 0, 0.6 * cos(w * 0.9)) * loose
		p.arm_r += Vector3(sin(w + 2.1), 0, 0.6 * cos(w * 0.9 + 2.1)) * loose
		p.foot_l += Vector3(0, 0.10 * sin(w * 0.8), 0.25 * sin(w * 0.7 + 1.0)) * loose
		p.foot_r += Vector3(0, 0.10 * sin(w * 0.8 + 2.4), 0.25 * sin(w * 0.7 + 3.4)) * loose
	_gaze(p, dt)
	_carry_on(p, dt)
	_weigh(dt, p)
	_plant(p, dt)
	if dt > 0.004:
		_less(_speed, p, _shown)
		_scale(_speed, 1.0 / dt)
	_shown.mix(p, 1.0)

## Quem está à frente dele; no menu não há ninguém.
func _rival():
	var sides: Array = f.game.sides
	return f.foe() if sides.size() > 1 and not sides[1 - f.team].crew.is_empty() else null

## Quem corre para outro lado vai a olhar para o rival por cima do ombro.
func _gaze(p, dt: float) -> void:
	var want := 0.0
	var foe = _rival()
	if foe != null and f.state in ["livre", "salto"] and f.clip == "":
		var to: Vector3 = foe.position - f.position
		if Vector2(to.x, to.z).length() > 0.6:
			var turn := angle_difference(f.yaw, atan2(-to.x, -to.z))
			want = clampf(turn, -1.10, 1.10) * (1.0 - smoothstep(2.3, 2.9, absf(turn)))
	_eyes = lerpf(_eyes, want, 1.0 - exp(-dt * 9.0))
	p.head.y += _eyes * 0.85
	p.chest.y += _eyes * 0.22

static func _scale(p, k: float) -> void:
	for field: String in ["at", "hips", "chest", "head", "arm_l", "arm_r", "hand_l", "foot_l", "foot_r", "sole_l", "sole_r", "bend_l", "bend_r"]:
		p.set(field, p.get(field) * k)

## No ar: a subir encolhe-se, a cair abre os braços; quem corre com as mãos ocupadas leva a arma para trás.
func _aloft(p) -> void:
	var st: Dictionary = RUNS.get(f.kit.escola, RUNS.boneco)
	var hands := _pose("run", f.kit.escola if RUNS.has(f.kit.escola) else "boneco", RUNS)
	var up := clampf(f.vel.y / 9.0, -1.0, 1.0)
	p.chest.x -= 0.16 * maxf(up, 0.0)
	p.arm_l.z += 0.30 * maxf(-up, 0.0)
	p.arm_r.z += 0.30 * maxf(-up, 0.0)
	if st.has("ar"):
		p.arm_r = p.arm_r.lerp(hands.arm_r + Vector3(0, 0, 0.25 * maxf(-up, 0.0)), 0.75)
		p.bend_r = lerpf(p.bend_r, float(st.br), 0.75)
	if st.has("al") and not st.has("keep_r"):
		p.arm_l = p.arm_l.lerp(hands.arm_l + Vector3(0, 0, 0.25 * maxf(-up, 0.0)), 0.6)
		p.bend_l = lerpf(p.bend_l, float(st.bl), 0.6)
	if st.has("lean") and float(st.lean) > 0.7:
		p.chest.x = lerpf(p.chest.x, -0.55, 0.5)

## Depois de bater, os pés não patinam: ficam onde assentaram enquanto o corpo ainda anda.
func _plant(p, dt: float) -> void:
	_slip_t += dt
	if _slip_t > 0.30 or f.state != "ataque" or not f.grounded():
		return
	_slip += (f.vel as Vector3) * dt
	var unit: float = float(f.motion._long) * maxf(f.robot.scale.y, 0.1)
	var off := (Basis(Vector3.UP, f.yaw).inverse() * _slip) / unit * (1.0 - smoothstep(0.12, 0.30, _slip_t))
	off = Vector3(off.x, 0, off.z).limit_length(0.42)
	p.foot_l -= off
	p.foot_r -= off
