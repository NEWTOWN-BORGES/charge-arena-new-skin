"""BIT novo no jogo: as peças do kit (prefixo bitn_) feitas com a geometria do modelo do Blender (bit_estudante.py), pela
receita dos robôs novos (robo_novo_jogo.py).

    python3 tools/blender/bit_estudante_jogo.py

Escreve art/robots/bitnovo.glb e atualiza a cabeça no roster, as juntas das pernas e o rig "bitn". O roster usa estas peças
na entrada "alt"."bit_novo", que só se veste com a marca "bit_novo". (bit_novo_jogo.py é o do primeiro BIT novo, de cabeça
grande: ficou com as convenções do jogo e a escrita dos ficheiros, que todos usam.)

A arma: as quatro chapas do antebraço abrem-se pela charneira, o cano sai em dois andares, as bobinas saltam para o seu
lugar a rodar e a crescer, a boca enrosca-se e a mira levanta-se. Pronta, o cano com tudo o que leva é uma peça só (o Gun),
que recua a cada tiro. As três hélices da mochila andam sempre à roda ("spin").
"""
import robo_novo_jogo as jogo
import robot_kit as kit
import bit_novo_jogo as bj
import bit_estudante as be
from mathutils import Vector

PREFIX = jogo.prefix("bitn_")
FINE, FINE_HEAD, FINE_LOOSE = 0.50, 0.62, 0.40
HIP = Vector(be.HIP)
THIGH, SHIN = 0.4490, 0.4830          # as pernas direitas: a anca fica à mesma altura do chão

REST_HAND = be.hand_rest(1)
HAND = list(REST_HAND)
LEAVES = [f"chapa{k}" for k in range(len(be.LEAVES))]
COILS = [f"bobina{k}" for k in range(len(be.COILS))]
BARREL = ["cano0", "cano1", "boca"] + COILS


def steps(a, b, n):
    return tuple(round(a + (b - a) * k / n, 4) for k in range(n + 1))


ARM = jogo.Arm(PREFIX, be, (be.forearm, be.cannon, be.hand), (0.346, 1.252, 0.038))
for k, c in enumerate(be.LEAVES):
    ARM.moving.append((f"RLeaf{k}", "RForearm", [f"chapa{k}"], f"chapa{k}", ARM.rest @ be.FORE.point(c, -0.0640), (*be.LEAF_AT, *be.SETTLE_AT)))
AXIS = ARM.spot(v=-0.2850)
OUT = tuple(sorted({*steps(be.STAGE_AT[0][0], be.STAGE_AT[1][1], 8), *be.STAGE_AT[0], *be.STAGE_AT[1]}))
since = lambda name: {"flow": True, "show": [jogo.at_t(be.SHOW[name]), jogo.STILL[1]]}
ARM.moving += [
    ("RStage0", "RForearm", ["cano0"], "cano0", AXIS, be.STAGE_AT[0], since("cano0")),
    ("RStage1", "RForearm", ["cano1"], "cano1", AXIS, OUT, since("cano1")),
    ("RMouth", "RForearm", ["boca"], "boca", AXIS, tuple(sorted({*OUT, *steps(*be.MOUTH_AT, 4)})), since("boca")),
    ("RSight", "RForearm", ["mira"], "mira", ARM.spot(0, be.SIGHT[0], be.SIGHT[1] - 0.0120), be.SIGHT_AT),
    ("RPalm", "RForearm", ["palma"], "palma", ARM.spot(v=-be.LN), (*be.FIST_AT, be.SWALLOW_AT[1]), {"show": [jogo.STILL[0], jogo.at_t(be.HIDE["dedo"])]}),
    ("RThumb", "RPalm", ["polegar0", "polegar1", "polegar2"], "polegar0", REST_HAND["polegar0"].translation, be.FIST_AT),
]
for k in range(len(COILS)):
    a, b = be.COIL_AT[len(COILS) - 1 - k]
    ARM.moving.append((f"RCoil{k}", "RForearm", [f"bobina{k}"], f"bobina{k}", ARM.spot(v=be.NEST[k]), steps(a, b, 6), since("bobina")))
for k in range(3):
    ARM.moving.append((f"RFingers{k}", f"RFingers{k - 1}" if k else "RPalm", [f"dedo{i}{k}" for i in range(4)], f"dedo1{k}",
                       REST_HAND[f"dedo1{k}"].translation, be.FIST_AT))
ARM.gun = ("Gun", "RForearm", BARREL, "cano1", AXIS, (1.0,), {"show": [jogo.STILL[1], 1.01]})
LOOSE = [entry[0].lower() for entry in ARM.moving]

LIMBS, JOINTS = jogo.limbs(ARM, (0, 1.160, 0.010), (be.waist, be.pelvis), lambda p: be.forearm(jogo.Everything(p), -1, ""), lambda p: be.hand(jogo.Everything(p), -1, ""))


def fans():
    """As hélices: {nome do nó: (peça, a função, o meio, o eixo, a velocidade)}."""
    out = {"RFan": ("fan", be.fan_mid, be.FAN, Vector((0, 0.06, 1)), 9.0)}
    for i, side in enumerate((1, -1)):
        m = be.jet_frame(side)
        out[f"RJet{i}"] = (f"jet{i}", lambda p, side=side: be.fan_jet(p, side), m.translation, m.to_3x3() @ Vector((0, 1, 0)), 14.0 * side)
    return out


def rig():
    entry, muzzle = ARM.rig(be.TIP_V - 0.0200, 3.4, 0.7, viewmodel=[0.78, -0.02], limbs=JOINTS)
    for name, (part, _build, centre, axis, speed) in fans().items():
        entry["nodes"].append({"name": name, "part": PREFIX + part, "parent": "Body", "pivot": bj.vec(centre), "keys": [[0.0, bj.ZERO, bj.IDENT]],
                               "spin": [*bj.vec(axis.normalized()), speed]})
    return entry, muzzle


def head_part(p):
    be.head(jogo.Placed(p), "visor")
    kit.HEADS[PREFIX + "head"] = {"top": 2.03, "center": round(be.FACE_Y, 3), "aspect": round(be.FACE_W / be.FACE_H, 3), "pivot": [0.0, 1.740, -0.004]}


def torso_part(p):
    q = jogo.Placed(p)
    for build in (be.torso, be.hood, be.straps, be.backpack, be.neck):
        build(q)


if __name__ == "__main__":
    parts = {"head": head_part, "torso": torso_part, **LIMBS}
    still = LEAVES + ["calha", "mira"]
    parts.update(ARM.parts(still, still + HAND))
    parts["gun"] = lambda p: ARM.place(p, BARREL, ARM.posed(1.0))
    for name, (part, build, *_more) in fans().items():
        parts[part] = lambda p, build=build: build(jogo.Placed(p))
    for side, sfx in ((-1, "l"), (1, "r")):
        parts["leg_" + sfx] = jogo.leg_part(be, side, THIGH, SHIN, be.TOE_HINGE)
    jogo.export("bitnovo.glb", PREFIX, "bitn", HIP, parts, rig, lambda name: FINE_HEAD if name == "head" else FINE_LOOSE if name in LOOSE else FINE)
