"""GANCHO novo no jogo: as peças do kit (prefixo ganchon_) feitas com a geometria do modelo do Blender
(tools/blender/gancho_novo.py), pela receita dos robôs novos (robo_novo_jogo.py).

    python3 tools/blender/gancho_novo_jogo.py

Escreve art/robots/ganchonovo.glb e atualiza a cabeça no roster, as juntas das pernas e o rig "ganchon".
O roster usa estas peças na entrada "alt"."gancho_novo", que só se veste com a marca "gancho_novo".

Além do braço que se faz bacamarte (pista "deploy"), o rig tem a âncora da ultimate (pista "anchor",
anchor_shot.gd): sai pela boca do cano, cresce, abre os braços e é ela, e não o cano, que voa ("flyer").
A roda do leme, às costas, dá uma volta enquanto a âncora se forma.
"""
import math

import robo_novo_jogo as jogo
import robot_kit as kit
import bit_novo_jogo as bj
import gancho_novo as gn
from mathutils import Matrix, Vector

PREFIX = "ganchon_"
FINE, FINE_HEAD = 0.50, 0.56
HIP = Vector(gn.HIP)
THIGH, SHIN = 0.2415, 0.2265          # as pernas direitas: a anca fica à mesma altura do chão

ARM = jogo.Arm(PREFIX, gn, (gn.forearm, gn.gun_parts, gn.hand), (0.330, 0.874, 0.028))
REST_HAND = gn.hand_rest(1)
# O eixo do punho, no sítio da mão antes de rodar.
WRIST = ARM.spot(v=-gn.LN)

ARM.moving += [
    ("RTube", "RForearm", ["tubo"], "tubo", ARM.spot(v=gn.PORT_V), (0.24, 0.50)),
    ("RCock", "RForearm", ["cao"], "cao", ARM.spot(0, -0.0820, -0.0800), (0.86, 0.96)),
    ("RPalm", "RForearm", ["palma"], "palma", WRIST, (0.0, 0.13, 0.30)),
    ("RThumb", "RPalm", ["polegar0", "polegar1", "polegar2"], "polegar0", REST_HAND["polegar0"].translation, (0.0, 0.13)),
]
for k in range(3):
    ARM.moving.append((f"RFingers{k}", f"RFingers{k - 1}" if k else "RPalm", [f"dedo{i}{k}" for i in range(4)], f"dedo1{k}",
                       REST_HAND[f"dedo1{k}"].translation, (0.0, 0.13)))
ARM.gun = ("Gun", "RForearm", ["cano"], "cano", ARM.spot(v=gn.COLLAR_V), (0.24, 0.62))
for k, a in enumerate(gn.CUFF):
    c = math.radians(a)
    ARM.on_gun.append((f"RCuff{k}", "Gun", [f"punho{k}"], f"punho{k}",
                       ARM.spot(gn.COLLAR_R * math.cos(c), gn.COLLAR_V, gn.COLLAR_R * math.sin(c)), gn.cuff_times(k)))
CUFFS = [f"punho{k}" for k in range(len(gn.CUFF))]

# A âncora: (nó, pai, peça, charneira, instantes, a partir de quando se vê).
F = gn.limb(gn.ELBOW, gn.WRIST, 1)
READY = F @ gn.T(0, -gn.GUN_OUT, 0) @ F.inverted()          # o que está no cano, com o bacamarte pronto
ANCHOR = [
    ("RCrown", "RAnchor", "coroa", (0, gn.CROWN_V, 0), (0.0,), 0.14),
    ("RShank", "RAnchor", "haste", (0, gn.CROWN_V, 0), gn.SHANK_AT, 0.30),
    ("RStock", "RShank", "cepo", (0, gn.STOCK_V, 0), gn.STOCK_AT, 0.40),
]
for letter, s in (("A", 1), ("B", -1)):
    ANCHOR += [
        (f"RArm{letter}", "RAnchor", f"banda{letter}", (s * gn.ARM_HINGE, gn.COLLAR_V, 0), gn.ARMS_AT, None),
        (f"RFluke{letter}", f"RArm{letter}", f"pata{letter}", tuple(gn.side_u(gn.ARM_B, s)), gn.FLUKE_AT, None),
    ]


def ready(q):
    """Um ponto do antebraço (u, v, w) de uma peça do cano, na pose do jogo com o bacamarte pronto."""
    return ARM.a @ READY @ F @ Vector(q)


def anchor_nodes():
    base = ARM.a @ READY @ F
    away = lambda t: base @ gn.T(0, -gn.ANCHOR_OUT * gn.ease(t, *gn.RUN_AT), 0) @ base.inverted()
    pivot = ready((0, gn.CROWN_V, 0))
    out = [{"name": "RAnchor", "part": "", "parent": "Gun", "pivot": bj.vec(pivot), "track": "anchor",
            "keys": [[t, bj.vec(away(t) @ pivot - pivot), bj.IDENT] for t in gn.RUN_AT], "grow": [*gn.GROW_AT, gn.ANCHOR_GROW]}]
    piece = {name: ref for name, _p, ref, *_ in ANCHOR}
    for name, parent, ref, hinge, times, shown in ANCHOR:
        pivot, keys = ready(hinge), []
        for t in times:
            now = gn.anchor_parts(t)
            local = (now[piece[parent]].inverted() if parent in piece else Matrix.Identity(4)) @ now[ref]
            local = base @ local @ base.inverted()
            keys.append([t, bj.vec(local @ pivot - pivot), bj.quat(local.to_3x3())])
        entry = {"name": name, "part": PREFIX + name.lower(), "parent": parent, "pivot": bj.vec(pivot), "keys": keys, "track": "anchor"}
        if shown is not None:
            entry["show"] = [shown, 2.0]
        out.append(entry)
    turn = lambda k: bj.quat(Matrix.Rotation(math.radians(-90.0 * k), 3, "Z"))
    out.append({"name": "RHelm", "part": PREFIX + "rhelm", "parent": "Body", "pivot": bj.vec(gn.WHEEL), "track": "anchor",
                "keys": [[k / 4, bj.ZERO, turn(k)] for k in range(5)]})
    return out


def rig():
    tip = 0.1000 * gn.ANCHOR_GROW
    entry, muzzle = ARM.rig(gn.COLLAR_V - gn.GUN_OUT - 0.0900, 3.4, 1.0, viewmodel=[0.62, -0.10],
                            hawse=bj.vec(ready((0, gn.COLLAR_V, 0))), hawse_node="Gun",
                            ring=bj.vec(ready((0, gn.CROWN_V + 0.2600, 0))), ring_node="RShank", crown=round(tip, 4), flyer="Gun/RAnchor")
    gun = next(k for k, node in enumerate(entry["nodes"]) if node["name"] == "Gun")
    pivot = entry["nodes"][gun]["pivot"]
    bell = {"name": "RBell", "part": PREFIX + "rbell", "parent": "Gun", "pivot": pivot, "keys": [[0.0, bj.ZERO, bj.IDENT]], "show": [jogo.STILL[1], 1.01]}
    entry["nodes"] += [bell] + anchor_nodes()
    return entry, muzzle


def head_part(p):
    gn.head(gn.Through(jogo.Placed(p), gn.HEAD), "visor")
    at = lambda y: round((gn.HEAD @ Vector((0, y, 0))).y, 3)
    kit.HEADS[PREFIX + "head"] = {"top": at(1.654), "center": at(gn.EYE.y), "aspect": 1.0}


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
             "rbell": lambda p: ARM.place(p, CUFFS, ARM.posed(1.0))}
    parts.update(ARM.parts(["tubo", "cao"], ["cao"] + CUFFS + list(REST_HAND)))
    for name, _parent, ref, *_ in ANCHOR:
        if ref in gn.ANCHOR_PARTS:
            parts[name.lower()] = lambda p, ref=ref: gn.ANCHOR_PARTS[ref](jogo.Placed(p, ARM.a @ READY), F)
        else:
            parts[name.lower()] = lambda p, ref=ref: ARM.place(p, [ref], ARM.posed(1.0))
    for side, sfx in ((-1, "l"), (1, "r")):
        parts["leg_" + sfx] = jogo.leg_part(gn, side, THIGH, SHIN, gn.TOE_HINGE)
    jogo.export("ganchonovo.glb", PREFIX, "ganchon", HIP, parts, rig, lambda name: FINE_HEAD if name == "head" else FINE)
