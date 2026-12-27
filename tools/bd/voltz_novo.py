"""O VOLTZ, a voz da Taça: cabeça oval com a parabólica em cima, um altifalante no peito e o laço de apresentador.

Só para a BD. O corpo vem do AGENTE (agente_novo.py); a cabeça, o tronco e a bacia são dele. Ficha: docs/bd/fichas/elenco/04-voltz.webp.
"""
import math

import agente_novo as ag
from agente_novo import (ANKLE, ELBOW, HIP, ID, KNEE, SHOULDER, WRIST, T, Body, Matrix, Vector, bn, bones, both, chest, facing, frame,  # noqa: F401
                         gem, hand, hand_frame, hand_rest, hoop, hose, lathe, mirror, mring, mtube, shell, slab, solid, sub)

NAME, HEIGHT = "VOLTZ", 2.10
PALETTE = {
    "shell": "e9e3d5", "trim": "a45cff", "dark": "2a2f3a", "metal": "9aa7b5", "rubber": "171a20", "screen": "05070a",
    "glow": "d9b3ff", "hazard": "c99bff", "label": "5a2fa6", "rust": "efe6ff", "azul": "b67cff", "siren": "ff5ad1",
}
SKULL = Body([(1.6050, 0, 0.0, 0.0700, 0.0700, 0.0700), (1.6300, 0, 0.0, 0.1420, 0.1200, 0.1200), (1.6900, 0, 0.0, 0.2080, 0.1620, 0.1580),
              (1.7600, 0, 0.0, 0.2280, 0.1760, 0.1700), (1.8300, 0, 0.0, 0.2080, 0.1620, 0.1580), (1.8900, 0, 0.0, 0.1420, 0.1200, 0.1200), (1.9150, 0, 0.0, 0.0700, 0.0700, 0.0700)], 2.3)


def head(p, face_role):
    guarda = ag.SKULL, ag.FACE_W, ag.FACE_H, ag.FACE_Y
    ag.SKULL, ag.FACE_W, ag.FACE_H, ag.FACE_Y = SKULL, 0.3300, 0.1900, 1.7580
    try:
        solid(p, "shell", ID, SKULL, lift=0.0, nu=56, nv=22)
        ag.visor(p, face_role)
        ag.bezel(p, "dark", [(0.0160, -0.0060), (0.0170, 0.0100), (0.0110, 0.0170), (0.0020, 0.0140), (-0.0010, 0.0030), (-0.0010, -0.0060)])
    finally:
        ag.SKULL, ag.FACE_W, ag.FACE_H, ag.FACE_Y = guarda
    for d in (52, 90, 128):                                 # as costuras de trás
        hose(p, [SKULL.point(d, 1.6350 + 0.0270 * k, 0.0010) for k in range(10)], 0.0030, "dark", 6)
    for s in (1, -1):                                       # os auscultadores
        q = frame(Vector((s * 0.2200, 1.7600, 0.0)), (s, 0, 0), (0, 0, -1))
        mtube(p, "dark", q, 0.0720, 0.0300, 36, bevel=0.006)
        lathe(p, "trim", q, [(0.0660, 0.0120), (0.0660, 0.0320), (0.0520, 0.0420), (0.0, 0.0440)], 36)
        mring(p, "glow", sub(q, 0, 0.0400, 0), 0.0360, 0.0050, 30, 8)
    # A parabólica, inclinada, com a bola rosa na ponta da haste.
    lathe(p, "metal", T(0, 1.9100, 0.0), [(0.0420, 0.0), (0.0420, 0.0140), (0.0240, 0.0240), (0.0200, 0.0560), (0.0, 0.0580)], 26)
    m = T(0.0, 1.9700, 0.0) @ Matrix.Rotation(math.radians(-34), 4, "Z") @ Matrix.Rotation(math.radians(-22), 4, "X")
    lathe(p, "trim", m, [(0.0, 0.0), (0.0500, 0.0060), (0.1000, 0.0300), (0.1340, 0.0660), (0.1400, 0.0720)], 44)
    lathe(p, "metal", m, [(0.1400, 0.0720), (0.1300, 0.0700), (0.0960, 0.0360), (0.0480, 0.0130), (0.0, 0.0080)], 44)
    mtube(p, "dark", sub(m, 0, 0.0560, 0), 0.0070, 0.1000, 12)
    bn.ball(p, "siren", tuple(m @ Vector((0, 0.1160, 0))), 0.0240, 18)


def torso(p):
    solid(p, "dark", ID, ag.TRUNK, lift=-0.0080, nu=44, nv=16)
    for a, b in ((-162, -96), (-84, -18)):                  # a casaca, com as bandas roxas
        shell(p, "shell", ID, ag.TRUNK, (a, b), (1.0900, 1.5150), 0.0060, 0.0170, 0.0060, 16, 14)
    shell(p, "shell", ID, ag.TRUNK, (22, 158), (1.0900, 1.5150), 0.0060, 0.0170, 0.0060, 28, 14)
    for a, b in ((-16, 20), (160, 196)):
        shell(p, "trim", ID, ag.TRUNK, (a, b), (1.1300, 1.3600), 0.0, 0.0140, 0.0050, 8, 8)
    for s in (1, -1):
        gem(p, "label", ID, [chest(s * x, y, h) for x, y, h in ((0.0140, 1.2400, 0.0120), (0.0500, 1.5000, 0.0120), (0.1300, 1.4900, 0.0120), (0.1200, 1.4100, 0.0220), (0.0140, 1.2300, 0.0220), (0.1300, 1.4700, 0.0040))], 0.0020)
        gem(p, "trim", facing(chest(0, 1.5000, 0.0260), (0, 0.10, -1)), [(s * 0.0100, 0.0100, 0.0), (s * 0.0100, -0.0100, 0.0), (s * 0.0700, 0.0320, 0.0), (s * 0.0700, -0.0320, 0.0), (s * 0.0100, 0.0, 0.0120), (s * 0.0700, 0.0, 0.0220), (s * 0.0660, 0.0, -0.0120)], 0.0020)     # o laço
    slab(p, "glow", facing(chest(0, 1.5000, 0.0360), (0, 0.10, -1)), (0.0240, 0.0260, 0.0180), 0.0060)
    # O altifalante do peito.
    m = facing(chest(0, 1.3300, 0.0100), (0, 0.06, -1)) @ Matrix.Rotation(math.radians(90), 4, "X")
    lathe(p, "metal", m, [(0.0980, -0.0100), (0.0980, 0.0160), (0.0860, 0.0200), (0.0820, 0.0080)], 44)
    lathe(p, "rubber", m, [(0.0820, 0.0080), (0.0600, -0.0040), (0.0300, -0.0100), (0.0, -0.0100)], 44)
    for r in (0.0740, 0.0560):
        mring(p, "trim", sub(m, 0, 0.0040, 0), r, 0.0040, 40, 6)
    lathe(p, "glow", m, [(0.0300, -0.0060), (0.0260, 0.0060), (0.0, 0.0120)], 28)
    ring = Body([(1.5220, 0, 0.0060, 0.1240, 0.1040, 0.1080), (1.5760, 0, 0.0080, 0.1080, 0.0960, 0.1060)], 2.4)
    shell(p, "trim", ID, ring, (-60, 240), (1.5200, 1.5740), 0.0, 0.0140, 0.0050, 40, 4)
    gem(p, "dark", ID, both([(0.1200, 1.4700, 0.1500), (0.1300, 1.2300, 0.1300), (0.1100, 1.2200, 0.2300), (0.1000, 1.4600, 0.2250)]), 0.0120)
    slab(p, "trim", T(0, 1.3900, 0.2280), (0.1300, 0.0360, 0.0120), 0.0040)


def pelvis(p):
    solid(p, "dark", ID, ag.PELV, lift=-0.0040, nu=40, nv=10)
    for a, b in ((-140, -40), (40, 140)):
        shell(p, "shell", ID, ag.PELV, (a, b), (0.8600, 0.9760), 0.0060, 0.0160, 0.0050, 18, 8)
    hoop(p, "trim", ID, ag.PELV, 0.9760, 1.0220, 0.0120, 0.0240, 0.0050, 56)
    slab(p, "metal", facing((0, 0.9990, -0.1290), (0, 0, -1)), (0.0700, 0.0520, 0.0140), 0.0060)
    slab(p, "glow", facing((0, 0.9990, -0.1360), (0, 0, -1)), (0.0400, 0.0260, 0.0140), 0.0050)
    for s in (1, -1):
        q = frame(mirror(HIP, s) + Vector((s * 0.0100, 0, 0)), (s, 0, 0), (0, 0, -1))
        mtube(p, "metal", q, 0.0540, 0.0700, 30, bevel=0.006)
        mring(p, "trim", sub(q, 0, 0.0300, 0), 0.0520, 0.0070, 30, 8)


def build_body(model, face_role="face"):
    guarda = ag.head, ag.torso, ag.pelvis
    ag.head, ag.torso, ag.pelvis = head, torso, pelvis
    try:
        ag.build_body(model, face_role)
    finally:
        ag.head, ag.torso, ag.pelvis = guarda


def microfone(p):
    """O microfone, com a cabeça para -Z."""
    m = Matrix.Rotation(math.radians(-90), 4, "X")
    lathe(p, "rubber", m, [(0.0, -0.0900), (0.0170, -0.0880), (0.0220, 0.0600), (0.0, 0.0620)], 20)
    lathe(p, "trim", m, [(0.0240, 0.0520), (0.0260, 0.0600), (0.0240, 0.0720), (0.0, 0.0740)], 20)
    bn.ball(p, "metal", (0, 0, -0.1000), 0.0380, 18)
