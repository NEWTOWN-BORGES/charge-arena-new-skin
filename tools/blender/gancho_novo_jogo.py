"""GANCHO novo no jogo: as peças do kit (prefixo ganchon_) feitas com a geometria do modelo do Blender
(tools/blender/gancho_novo.py), pela receita dos robôs novos (robo_novo_jogo.py).

    python3 tools/blender/gancho_novo_jogo.py

Escreve art/robots/ganchonovo.glb e atualiza a cabeça no roster, as juntas das pernas e o rig "ganchon".
O roster usa estas peças na entrada "alt"."gancho_novo", que só se veste com a marca "gancho_novo".

A mão transforma-se na âncora (pista "deploy") e é ela a arma: dispara pela ponta da coroa e, na ultimate, voa
inteira (anchor_shot.gd). Antes de a lançar (pista "anchor"), o molinete e a roda do leme rodam a dar folga.
"""
import math

import robo_novo_jogo as jogo
import robot_kit as kit
import bit_novo_jogo as bj
import gancho_novo as gn
from mathutils import Matrix, Vector

PREFIX = "ganchon_"
FINE, FINE_HEAD = 0.50, 0.56
FINE_LOOSE = 0.40                     # as peças da âncora que só se veem a mexer
HIP = Vector(gn.HIP)
THIGH, SHIN = 0.2415, 0.2265          # as pernas direitas: a anca fica à mesma altura do chão

ARM = jogo.Arm(PREFIX, gn, (gn.forearm, gn.gun_parts, gn.hand), (0.330, 0.874, 0.028))
REST_HAND = gn.hand_rest(1)
# O eixo do punho, no sítio da mão antes de rodar.
WRIST = ARM.spot(v=-gn.LN)

ARM.moving += [
    ("RPalm", "RForearm", ["palma"], "palma", WRIST, (0.0, 0.10, 0.12, 0.28)),
    ("RThumb", "RPalm", ["polegar0", "polegar1", "polegar2"], "polegar0", REST_HAND["polegar0"].translation, gn.FIST_AT),
]
for k in range(3):
    ARM.moving.append((f"RFingers{k}", f"RFingers{k - 1}" if k else "RPalm", [f"dedo{i}{k}" for i in range(4)], f"dedo1{k}",
                       REST_HAND[f"dedo1{k}"].translation, gn.FIST_AT))
for k, a in enumerate(gn.CUFF):
    c = math.radians(a)
    ARM.moving.append((f"RCuff{k}", "RForearm", [f"punho{k}"], f"punho{k}",
                       ARM.spot(gn.COLLAR_R * math.cos(c), gn.COLLAR_V, gn.COLLAR_R * math.sin(c)), gn.cuff_times(k)))
CUFFS = [f"punho{k}" for k in range(len(gn.CUFF))]

# A âncora: o cano ("Gun", que cabe na manga) leva tudo o resto; parada, desenha-se com uma malha só (RWhole).
AT = lambda keys: tuple(t for t, _values in keys)
since = lambda name: {"show": [round(jogo.at_t(gn.SHOW[name]), 4), jogo.STILL[1]]}
CROWN, BREECH = ARM.spot(v=gn.CROWN_V), ARM.spot(*(gn.FROM_OLD @ Vector((0, gn.old.S_BREECH, 0))))
ARM.gun = ("Gun", "RForearm", ["cano"], "cano", CROWN, (*gn.RUN_AT, gn.TURN_AT[1]))
ARM.on_gun += [("RCrown", "Gun", ["coroa"], "coroa", CROWN, (1.0,), since("coroa")), ("RShank", "Gun", ["haste"], "haste", CROWN, gn.SHANK_AT, since("haste"))]
for letter, s in (("A", 1), ("B", -1)):
    ARM.on_gun += [
        (f"RStock{letter}", "Gun", [f"cepo{letter}"], f"cepo{letter}", BREECH, AT(gn.STOCK_KEYS), since("cepo")),
        (f"RArm{letter}", "Gun", [f"banda{letter}"], f"banda{letter}", ARM.spot(s * gn.ARM_HINGE, gn.COLLAR_V), AT(gn.ARM_KEYS)),
        (f"RFluke{letter}", f"RArm{letter}", [f"pata{letter}"], f"pata{letter}", ARM.spot(*gn.side_u(gn.ARM_B, s)), AT(gn.FLUKE_KEYS)),
    ]
SLEEVE = ["bandaA", "bandaB", "pataA", "pataB"]          # os braços da âncora, ao longo da manga
ANCHOR = ["coroa", "haste", "cepoA", "cepoB"] + SLEEVE


LOOSE = [entry[0].lower() for entry in ARM.on_gun]


def turning(axis, turns, steps):
    return [[k / steps, bj.ZERO, bj.quat(Matrix.Rotation(turns * math.tau * k / steps, 3, axis))] for k in range(steps + 1)]


def rig():
    crown, still = gn.CROWN_V - gn.OUT, [jogo.STILL[1], 1.01]
    ring = gn.FROM_OLD @ Vector((0, gn.old.S_TOP - 0.055 - gn.SHANK_LONG, 0))
    spot = lambda v: bj.vec(ARM.fore @ Vector((0, v, 0)))
    entry, muzzle = ARM.rig(crown - gn.TIP, 3.4, 1.0, viewmodel=[0.62, -0.10], hawse=spot(gn.PORT_V), hawse_node="RForearm",
                            ring=spot(ring.y - gn.OUT), ring_node="Gun", crown=gn.TIP)
    pivot = next(node["pivot"] for node in entry["nodes"] if node["name"] == "Gun")
    winch = bj.vec(ARM.fore @ Vector((0, -0.0620, 0.0820)))
    entry["nodes"] += [
        {"name": "RWhole", "part": PREFIX + "rwhole", "parent": "Gun", "pivot": pivot, "keys": [[0.0, bj.ZERO, bj.IDENT]], "show": still},
        {"name": "RWinch", "part": PREFIX + "rwinch", "parent": "RForearm", "pivot": winch, "keys": turning("X", -2, 16), "track": "anchor"},
        {"name": "RHelm", "part": PREFIX + "rhelm", "parent": "Body", "pivot": bj.vec(gn.WHEEL), "keys": turning("Z", -1, 8), "track": "anchor"},
    ]
    return entry, muzzle


def head_part(p):
    gn.head(gn.Through(jogo.Placed(p), gn.HEAD), "visor")
    at = lambda y: round((gn.HEAD @ Vector((0, y, 0))).y, 3)
    kit.HEADS[PREFIX + "head"] = {"top": at(1.684), "center": at(gn.EYE.y), "aspect": 1.0}


def torso_part(p):
    q = jogo.Placed(p)
    for build in (gn.torso, gn.back):
        build(q)
    for build in (gn.waist, gn.pelvis):
        build(gn.Through(q, gn.BASE))


def shoulders_part(p):
    for side in (-1, 1):
        gn.shoulder(jogo.Placed(p), side)


def arm_part(p):
    """A junta Arm: os dois braços de cima, o antebraço esquerdo e a mão."""
    gn.upper_arm(jogo.Placed(p), -1)
    gn.upper_arm(jogo.Placed(p, ARM.upper), 1)
    whole = jogo.Everything(p)
    gn.forearm(whole, -1, "")
    gn.hand(whole, -1, "")


if __name__ == "__main__":
    parts = {"head": head_part, "torso": torso_part, "shoulders": shoulders_part, "arm": arm_part,
             "rhelm": lambda p: gn.helm(jogo.Placed(p)),
             "rwinch": lambda p: ARM.place(p, ["molinete"], lambda n: ARM.a),
             "rwhole": lambda p: ARM.place(p, ANCHOR, ARM.posed(1.0))}
    parts.update(ARM.parts(CUFFS, CUFFS + SLEEVE + list(REST_HAND)))
    for side, sfx in ((-1, "l"), (1, "r")):
        parts["leg_" + sfx] = jogo.leg_part(gn, side, THIGH, SHIN, gn.TOE_HINGE)
    jogo.export("ganchonovo.glb", PREFIX, "ganchon", HIP, parts, rig, lambda name: FINE_HEAD if name == "head" else FINE_LOOSE if name in LOOSE else FINE)
