"""ECLIPSE novo no jogo: as peças do kit feitas com a geometria do modelo do Blender (eclipse_novo.py), pela receita dos
robôs novos (robo_novo_jogo.py).

    python3 tools/blender/eclipse_novo_jogo.py

Escreve art/robots/eclipsenovo.glb e atualiza a cabeça no roster, as juntas das pernas e o rig "eclipsen". O roster usa
estas peças na entrada "alt"."eclipse_novo".

O que nele não pesa são nós à parte, que scripts/presentation/shards.gd e floater.gd mexem:
- o meio das costas ("shards" no rig: o eixo e quanto se atrasa), com o anel de luz, que anda sempre à roda ("spin"), e as
  dez lâminas ("shard": o ângulo dela no
  anel em repouso e o ângulo na coroa que fazem quando ele chama a singularidade, em radianos, e a distância da raiz ao
  meio), todas com o pivô no meio do anel;
- a coroa do eclipse que paira por cima da capa, também sempre à roda;
- o disco negro entre os cornos, preso à cabeça;
- a singularidade por cima da garra esquerda, presa ao braço, com os anéis e as pedras a andar à roda dela ("spin").

As cinco lascas da espada crescem enquanto voam do antebraço para o sítio delas: as chaves levam o tamanho, e "flow" diz
que passam pelo meio do caminho sem parar.
"""
import math

import robo_novo_jogo as jogo
import robot_kit as kit
import bit_novo_jogo as bj
import eclipse_novo as ec
from mathutils import Vector

PREFIX = "eclipsen_"
FINE, FINE_HEAD, FINE_LOOSE = 0.70, 0.85, 0.60      # (as peças que só se veem a mexer levam menos)
HIP = Vector(ec.HIP)
THIGH, SHIN = 0.4950, 0.5050          # as pernas direitas: a anca fica à mesma altura do chão
CROWN = 36.0                          # graus entre as lâminas na coroa

REST_HAND = ec.hand_rest(1)
HAND = list(REST_HAND)
CUFFS = ["lua0", "lua1"]
SPLINTERS = [f"lasca{k}" for k in range(len(ec.PARTS))]
SWORD = SPLINTERS + ["feixe", "no"]

ARM = jogo.Arm(PREFIX, ec, (ec.forearm, ec.sword, ec.hand), (0.420, 1.320, 0.044))
ARM.moving += [(f"RMoon{i}", "RForearm", [name], name, ARM.spot(v=ec.CUFF_V), ec.CUFF_AT) for i, name in enumerate(CUFFS)]
ARM.moving += [
    ("RKnot", "RForearm", ["no"], "no", ARM.spot(v=ec.CUFF_V), (0.0,), {"show": [jogo.at_t(ec.SHOW["no"]), jogo.STILL[1]]}),
    ("RBeam", "RForearm", ["feixe"], "feixe", ARM.spot(v=ec.CUFF_V), ec.BEAM_AT, {"show": [jogo.at_t(ec.SHOW["feixe"]), jogo.STILL[1]]}),
    ("RPalm", "RForearm", ["palma"], "palma", ARM.spot(v=-ec.LN), (*ec.FIST_AT, ec.SWALLOW_AT[1]), {"show": [jogo.STILL[0], jogo.at_t(ec.HIDE["dedo"])]}),
    ("RThumb", "RPalm", ["polegar0", "polegar1", "polegar2"], "polegar0", REST_HAND["polegar0"].translation, ec.FIST_AT),
]
for k in range(3):
    ARM.moving.append((f"RFingers{k}", f"RFingers{k - 1}" if k else "RPalm", [f"dedo{i}{k}" for i in range(4)], f"dedo1{k}",
                       REST_HAND[f"dedo1{k}"].translation, ec.FIST_AT))
for k, name in enumerate(SPLINTERS):
    a, b = ec.FLY_AT[k]
    ARM.moving.append((f"RSplinter{k}", "RForearm", [name], name, (ARM.rest @ ec.blade_rest(k)).translation, (a, (a + b) / 2, b), {"flow": True}))
# A espada pronta recua a cada tiro; a meio veem-se as lascas soltas.
ARM.gun = ("Gun", "RForearm", SWORD, "no", ARM.spot(v=ec.CUFF_V), (1.0,), {"show": [jogo.STILL[1], 1.01]})
LOOSE = [entry[0].lower() for entry in ARM.moving]


def rig():
    entry, muzzle = ARM.rig(ec.TIP_V, 3.8, 0.5, viewmodel=[0.72, -0.04])
    still = [[0.0, bj.ZERO, bj.IDENT]]
    add = lambda name, part, parent, pivot, **more: entry["nodes"].append({"name": name, "part": PREFIX + part if part else "", "parent": parent, "pivot": bj.vec(pivot), "keys": still, **more})
    add("RWheel", "", "Body", ec.WHEEL, shards=[0.0, 0.0, 1.0, 0.07])
    add("RRing", "ring", "RWheel", ec.WHEEL, spin=[0.0, 0.0, 1.0, 0.50])
    for i, side in enumerate((1, -1)):
        for k, shard in enumerate(ec.SHARDS):
            rest, crown = (math.radians(90 - side * deg) for deg in (shard[0], CROWN * (k + 0.5)))
            add(f"RShard{i}{k}", f"shard{i}{k}", "RWheel", ec.WHEEL, shard=[round(rest, 5), round(crown, 5), shard[1]])
    add("RCrest", "crest", "Body", ec.CREST, spin=[*bj.vec(Vector((0, 0.12, 1)).normalized()), -0.45])
    add("RDisc", "disc", "Head", ec.MOON, float=[0.0070, 0.8, 0.0, 0.02])
    add("ROrb", "orb", "Arm", ec.orb_at(), float=[0.0090, 1.3, 1.0, 0.05])
    tilt = (Vector((0.16, 1.0, 0.10))).normalized()
    add("ROrbit", "orbit", "ROrb", ec.orb_at(), spin=[*bj.vec(tilt), 1.1])
    return entry, muzzle


def head_part(p):
    ec.head(jogo.Placed(p), "visor")
    kit.HEADS[PREFIX + "head"] = {"top": 2.156, "center": round(ec.FACE_Y, 3), "aspect": round(ec.FACE_W / ec.FACE_H, 3), "pivot": [0.0, 1.870, -0.040]}


def torso_part(p):
    q = jogo.Placed(p)
    for build in (ec.torso, ec.back, ec.collar, ec.cape, ec.neck, ec.waist, ec.pelvis):
        build(q)


def shoulders_part(p):
    for side in (-1, 1):
        ec.shoulder(jogo.Placed(p), side)


def arm_part(p):
    """A junta Arm: os dois braços de cima, o antebraço esquerdo erguido e a garra aberta."""
    ec.upper_arm(jogo.Placed(p), -1)
    ec.upper_arm(jogo.Placed(p, ARM.upper), 1)
    whole = jogo.Everything(p)
    ec.forearm(whole, -1, "")
    ec.hand(whole, -1, "")


if __name__ == "__main__":
    loose = lambda fn: lambda p: fn(jogo.Placed(p))
    parts = {"head": head_part, "torso": torso_part, "shoulders": shoulders_part, "arm": arm_part,
             "ring": loose(ec.light_ring), "crest": loose(ec.crest), "disc": loose(ec.black_moon), "orb": loose(ec.orb), "orbit": loose(ec.orb_ring)}
    for i, side in enumerate((1, -1)):
        for k in range(len(ec.SHARDS)):
            parts[f"shard{i}{k}"] = lambda p, k=k, side=side: ec.floating(jogo.Placed(p), k, side)
    parts.update(ARM.parts(CUFFS, CUFFS + SPLINTERS + HAND))
    parts["gun"] = lambda p: ARM.place(p, SWORD, ARM.posed(1.0))
    for side, sfx in ((-1, "l"), (1, "r")):
        parts["leg_" + sfx] = jogo.leg_part(ec, side, THIGH, SHIN, ec.TOE_HINGE)
    jogo.export("eclipsenovo.glb", PREFIX, "eclipsen", HIP, parts, rig, lambda name: FINE_HEAD if name == "head" else FINE_LOOSE if name in LOOSE else FINE)
