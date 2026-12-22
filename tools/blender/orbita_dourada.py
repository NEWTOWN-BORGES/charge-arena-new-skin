"""ÓRBITA DOURADA nova: a ÓRBITA corrompida, sobre o corpo da ÓRBITA nova (orbita_novo.py).

    python3 tools/blender/orbita_dourada.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

Olhou de mais para a anomalia, e o ECLIPSE olhou de volta. Já não faz contas às estrelas: engole-as. O fato ficou preto
e as rachas encheram-se de ouro.

- por trás da cabeça, um buraco negro com o disco de ouro a girar, como uma auréola;
- a bolha do capacete está rachada, com o chip do ECLIPSE cravado no vidro, e o robozinho lá dentro está possuído;
- o anel da cintura partiu-se em bocados que continuam a dar voltas;
- o fato tem veios de ouro onde estalou, e pedaços de lua a flutuar.
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import corrupcao as cor  # noqa: E402
import orbita_novo as base  # noqa: E402
import robo_novo_cena as cena  # noqa: E402
from bit_novo import T, ball, rod  # noqa: E402
from broto_novo import lerp, stem  # noqa: E402
from faisca_novo import gem  # noqa: E402
from mech_kit import at, frame, mring, sub  # noqa: E402
from orbita_novo import (ANKLE, ARM_LOOK, ARM_PIECES, BUBBLE, BUBBLE_R, CLOSE_UPS, ELBOW, FACE_Y, HC, HIP, ID, KNEE, RING_AT, RING_R0, RING_R1, RING_TILT,  # noqa: E402,F401
                         SHOULDER, WRIST, arm_motion, bones, disc, facing, front, limb, moon)

NAME = "ORBITA_DOURADA"
HEIGHT = base.HEIGHT + 0.16
PALETTE = {
    "shell": "151126", "trim": "1d192e", "dark": "0c0a14", "metal": "6c6678", "rubber": "060409", "screen": "080501",
    "glow": "ffb20a", "team": "ffb20a", "hazard": "b8862a", "label": "2b2640", "rust": "120f1e", "glass": "5a4320",
}
FINISH = {"metal": (0.26, 0.95), "shell": (0.40, 0.1), "trim": (0.44, 0.05), "label": (0.5, 0.05), "hazard": (0.20, 1.0), "rust": (0.42, 0.1), "dark": (0.5, 0.1)}
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def finish(mats):
    base.finish(mats)
    cor.neon_look(mats, (1.0, 0.47, 0.0), 1.0, (0.32, 0.15, 0.0))
    for node in mats["glass"].node_tree.nodes:                          # o vidro dourado
        if node.type == "BSDF_TRANSPARENT":
            node.inputs["Color"].default_value = (0.90, 0.66, 0.30, 1)
        elif node.type == "BSDF_GLOSSY":
            node.inputs["Color"].default_value = (1.0, 0.72, 0.26, 1)


# ======================================================================================
# O buraco negro
# ======================================================================================
HOLE = Vector((0, 1.5600, 0.3300))
HOLE_M = frame(HOLE, (0.10, 0.16, 1))                       # Y ao longo do eixo do disco, para trás


def hole(p):
    """O disco (no jogo anda à roda): voltas de ouro que se vão apagando, com os rasgões da matéria a cair."""
    m = HOLE_M
    for r0, r1, y, role in ((0.2060, 0.2180, 0.0, "glow"), (0.2260, 0.2560, 0.0, "hazard"), (0.2620, 0.2700, 0.002, "glow"), (0.2780, 0.3160, 0.0, "hazard"),
                            (0.3220, 0.3270, 0.0, "glow"), (0.3360, 0.3560, 0.0, "hazard")):
        disc(p, role, sub(m, 0, y, 0), r0, r1, 0.0060 if role == "glow" else 0.0044, 72)
    dice = random.Random(8)
    for k in range(9):                                          # os braços da espiral, por fora
        a0 = math.tau * k / 9 + dice.uniform(-0.1, 0.1)
        r0, r1 = dice.uniform(0.350, 0.372), dice.uniform(0.410, 0.470)
        pts = [at(m, lerp(r0, r1, t) * math.cos(a0 + 0.55 * t), 0.004 * math.sin(6 * t), lerp(r0, r1, t) * math.sin(a0 + 0.55 * t)) for t in (0, 0.25, 0.5, 0.75, 1)]
        stem(p, "glow" if k % 2 == 0 else "hazard", pts, 0.0074, 0.0012, 7)
        if k % 3 == 0:
            q = at(m, (r1 + 0.016) * math.cos(a0 + 0.62), 0, (r1 + 0.016) * math.sin(a0 + 0.62))
            rock(p, q, 0.0190 + 0.006 * (k % 2), k)


def horizon(p):
    """O horizonte: a bola que não deixa sair a luz, com o anel à volta."""
    ball(p, "rubber", HOLE + Vector((0.006, 0.010, 0.060)), 0.1500, 40)
    m = HOLE_M
    mring(p, "glow", sub(m, 0, 0.0300, 0), 0.1640, 0.0056, 60, 8)
    mring(p, "hazard", sub(m, 0, 0.0220, 0), 0.1780, 0.0060, 60, 8)
    for s in (-1, 1):                                           # os braços que o prendem à mochila
        a, b = Vector((s * 0.0900, 1.2900, 0.2200)), at(m, s * 0.1240, 0.0100, 0.1280)
        rod(p, "metal", a, b, 0.0100, 12)
        rod(p, "hazard", a, a.lerp(b, 0.34), 0.0160, 14)


def rock(p, c, r_, seed):
    """Um calhau, com uma face partida acesa."""
    dice = random.Random(seed)
    pts = []
    for k in range(11):
        a, e = math.tau * k / 11 * 2.6, math.asin(max(-1, min(1, 1 - 2 * (k + 0.5) / 11)))
        r = r_ * dice.uniform(0.72, 1.12)
        pts.append((r * math.cos(a) * math.cos(e), r * math.sin(e), r * math.sin(a) * math.cos(e)))
    gem(p, "trim", T(*c), pts, 0.0)
    d = Vector((dice.uniform(-1, 1), dice.uniform(-1, 1), dice.uniform(-1, 1))).normalized()
    ball(p, "glow", Vector(c) + d * r_ * 0.42, r_ * 0.62, 10)


# ======================================================================================
# O capacete e o robozinho
# ======================================================================================
def on_bubble(deg, el, lift=0.0010):
    a, e = math.radians(deg), math.radians(el)
    return BUBBLE + Vector((math.cos(a) * math.cos(e), math.sin(e), math.sin(a) * math.cos(e))) * (BUBBLE_R + lift)


def cracked(p):
    """As rachas do vidro, a sair do chip, e o buraco com os bocados."""
    d0, e0 = -140.0, 40.0
    dice = random.Random(5)
    for k in range(9):
        a = math.tau * k / 9 + dice.uniform(-0.12, 0.12)
        long = dice.uniform(26, 62)
        way = []
        for j in range(8):
            t = lerp(0.10, 1.0, j / 7)
            side = (1 if j % 2 else -1) * 3.2 * t * dice.uniform(0.4, 1.0)
            dd, ee = long * t * math.cos(a) - side * math.sin(a), long * t * math.sin(a) * 0.72 + side * math.cos(a)
            way.append(on_bubble(d0 + dd / max(0.35, math.cos(math.radians(e0 + ee))), min(86, max(-36, e0 + ee))))
        stem(p, "glow", way, 0.0034, 0.0008, 5, 0.012)
        if k % 2 == 0:
            j = 4
            tip = way[j] + (way[j] - way[j - 1]).cross((way[j] - BUBBLE)).normalized() * dice.uniform(0.026, 0.048)
            tip = BUBBLE + (tip - BUBBLE).normalized() * (BUBBLE_R + 0.001)
            stem(p, "glow", [way[j], way[j].lerp(tip, 0.5) + Vector((0, 0.002, 0)), tip], 0.0022, 0.0006, 5)
    q = on_bubble(d0, e0, 0.0040)
    cor.chip(p, q, q - BUBBLE, 0.0330)


def preview_face(p):
    for s in (-1, 1):
        cor.menace(p, front(s * 0.0360, FACE_Y + 0.0060, 0.0084), front(s * 0.0360, FACE_Y + 0.0060) - HC, s, 0.0540, 0.0420, 26)
    cor.grin(p, front, (-0.0400, 0.0400, 6), FACE_Y - 0.0440, 0.0150, 0.0082, droop=0.0120, r_=0.0016)


def head(old):
    def build(p, face_role="face"):
        old(p, face_role)
        cracked(p)
    return build


# ======================================================================================
# O anel partido
# ======================================================================================
def ring(p):
    m = T(*RING_AT) @ RING_TILT
    parts = ((8, 62), (74, 104), (120, 176), (190, 214), (232, 300), (314, 342))
    for k, (a, b) in enumerate(parts):
        slip = Vector((0, (0.006, -0.012, 0.004, 0.018, -0.006, 0.010)[k], 0))
        out = (1.0, 1.06, 0.99, 1.10, 1.02, 1.07)[k]
        n = max(3, round((b - a) / 7))
        for r0, r1, h, role in ((RING_R0 + 0.0120, RING_R1, 0.0100, "trim"), (RING_R1, RING_R1 + 0.0060, 0.0130, "hazard"), (RING_R0 + 0.0040, RING_R0 + 0.0100, 0.0080, "glow")):
            for j in range(n):
                a0, a1 = math.radians(lerp(a, b, j / n)), math.radians(lerp(a, b, (j + 1) / n))
                pts = []
                for w in (a0, a1):
                    for r_ in (r0 * out, r1 * out):
                        jag = 1.0 + (0.03 if (j in (0, n - 1) and r_ > r0 * out) else 0.0)
                        pts += [tuple(Vector((r_ * jag * math.cos(w), s * h / 2, r_ * jag * math.sin(w))) + slip) for s in (-1, 1)]
                gem(p, role, m, pts, 0.0)
        for w in (a, b):                                        # a ponta partida, em brasa
            w = math.radians(w)
            stem(p, "glow", [at(m, *(Vector((r_ * out * math.cos(w), 0, r_ * out * math.sin(w))) + slip)) for r_ in (RING_R0 + 0.012, (RING_R0 + RING_R1) / 2, RING_R1)], 0.0050, 0.0038, 6)
    for k, (deg, r_, size) in enumerate(((68, 0.226, 0.0150), (112, 0.214, 0.0200), (183, 0.236, 0.0130), (222, 0.216, 0.0220), (307, 0.228, 0.0160), (352, 0.220, 0.0240))):
        w = math.radians(deg)
        rock(p, at(m, r_ * math.cos(w), 0.010 * math.sin(k * 2.0), r_ * math.sin(w)), size, 20 + k)
    for k in range(3):
        a = math.radians(120 * k + 40)
        d = Vector((math.cos(a), 0, math.sin(a)))
        stem(p, "glow", [at(m, *(d * r_ + Vector((0, 0.006 * math.sin(9 * r_ * 10), 0)))) for r_ in (0.120, 0.140, 0.160, 0.182)], 0.0040, 0.0020, 6)


# ======================================================================================
# Os veios de ouro
# ======================================================================================
def on_torso(p, surf, *_a):
    cor.crack(p, surf, ID, [(-146, 1.2900), (-130, 1.2100), (-150, 1.1300), (-128, 1.0400), (-142, 0.9600)], 5, 0.0060)
    cor.crack(p, surf, ID, [(-130, 1.2100), (-112, 1.2300), (-104, 1.2900)], 6, 0.0046)
    cor.crack(p, surf, ID, [(-34, 1.2700), (-50, 1.1800), (-34, 1.0900), (-52, 0.9900)], 7, 0.0056)
    cor.crack(p, surf, ID, [(-34, 1.0900), (-8, 1.0700), (20, 1.1100)], 8, 0.0044)


def on_cap(p, surf, m, side):
    cor.crack(p, surf, m, [(-110, 0.030), (-60, 0.050), (-20, 0.020), (30, 0.050)], 24 + side, 0.0048)


def patch():
    return {
        "head": head(base.head), "preview_face": preview_face, "ring": ring, "torso": cor.grown(base.torso, on_torso), "shoulder": cor.cap(base, on_cap),
        **cor.scars(base, 71, {"upper_arm": {"crack": [(-90, 0.24), (-40, 0.46), (-80, 0.80)]}, "forearm": {"crack": [(-110, 0.18), (-60, 0.42), (-100, 0.72)]},
                               "thigh": {"crack": [(-130, 0.20), (-80, 0.42), (-116, 0.66), (-84, 0.84)], "crack2": [(-30, 0.30), (4, 0.52), (-14, 0.76)]},
                               "shin": {"crack": [(-70, 0.20), (-108, 0.44), (-76, 0.72)]}}, 0.0048),
    }


def dressed():
    return cor.dressed(base, patch())


def build_body(model, face_role="face"):
    with dressed():
        base.build_body(model, face_role)
    horizon(model.part("horizonte", "peito"))
    hole(model.part("disco", "peito"))


if __name__ == "__main__":
    cena.run(sys.modules[__name__])
