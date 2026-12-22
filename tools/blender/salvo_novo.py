"""SALVO novo: o sargento artilheiro, veterano da grande guerra, com o esqueleto construído pelas regras do BIT.

    python3 tools/blender/salvo_novo.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)
    python3 tools/blender/salvo_novo.py casulo <pasta> [t...]        # a ultimate: o casulo a desdobrar-se

É o SALVO de sempre: o peito é o tambor deitado, com os topos pretos e o aro cor de areia; a cabeça é a
caixa blindada; no ombro direito leva o casulo de quatro bocas; às costas o rádio com a antena, a pá e o
rolo; é verde-tropa, amolgado e remendado, com o «02». Baixo e largo (1,67 m), com a cabeça enterrada
entre os ombros e para a frente, de quem carregou munições a vida toda.

O que é novo: tem cara (a fresta de um tanque, com o altifalante por boca) e capacete com a rede; as
ancas são só dele, as rodas de raios de um canhão de campanha com o feixe de molas; anda de polainas e
botas com sapatas de lagarta, e a canela esquerda é um remendo de campanha.

A metralhadora: a mão fecha-se e dobra-se para baixo do antebraço, a porta da culatra abre, o cano
estica-se em três troços, as chapas dos lados abrem-se em escudo, como numa peça de campanha, e o
tambor das munições roda e tranca. A ultimate: um segundo casulo sobe das costas por calhas e deita-se
por cima do outro: oito mísseis.

Coordenadas do Godot, como no kit: Y para cima, frente em -Z, direita do robô em +X.
"""
import math
import sys
from contextlib import contextmanager
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import broto_novo as br  # noqa: E402
import robot_kit as rk  # noqa: E402
import robo_novo_cena as cena  # noqa: E402
from bigorna_novo import Through, mtube, ram  # noqa: E402
from bit_novo import S, T, ball, bolt, dome, hose, limb, mirror  # noqa: E402
from broto_novo import Body, band, ease, lerp, on_body, oval, ring_tube, round_edge, shell, skin, solid, stem  # noqa: E402
from mech_kit import at, frame, lathe, mbox, mring, plane, rod, serial, sub  # noqa: E402
from rosca_novo import pouch, spring  # noqa: E402

NAME = "SALVO"
HEIGHT = 1.78
PALETTE = {
    "shell": "76824a", "trim": "b3a878", "dark": "33382a", "metal": "8e8a78", "rubber": "1a1b14", "screen": "0a0d0a",
    "glow": "ffb35c", "team": "72ddc6", "hazard": "b98a42", "label": "e9e2cc", "rust": "7a4526",
}
FINISH = {"metal": (0.42, 0.85), "shell": (0.62, 0.0), "trim": (0.66, 0.0), "rust": (0.6, 0.0), "hazard": (0.32, 0.9), "rubber": (0.85, 0.0)}

HIP = Vector((0.150, 0.648, 0.012))
KNEE = Vector((0.168, 0.388, -0.020))
ANKLE = Vector((0.178, 0.132, 0.022))
TOE_OUT = 9.0
ID = Matrix.Identity(4)


def grown(centre, k):
    """Aumento de `k` vezes a partir de `centre`."""
    return T(*centre) @ Matrix.Scale(k, 4) @ T(*(-Vector(centre)))


# A corpulência: o tronco, a cabeça, os ombros e os casulos desenham-se à escala 1 e crescem a partir do
# fundo do tambor (BODY); a cintura e a bacia, a partir das ancas (BASE); os braços, no seu referencial.
BODY = grown((0, 0.866, 0), 1.12)
BASE = grown((0, HIP.y, HIP.z), 1.10)
JOINT = Vector((0.332, 1.118, 0.004))       # o ombro, à escala 1
SHOULDER = BODY @ JOINT
ELBOW = Vector((0.446, 0.902, 0.040))
WRIST = Vector((0.481, 0.633, -0.025))
UPPER, FORE = 1.14, 1.16                    # o braço de cima e o antebraço
HAND = 1.22 * FORE
THICK = Matrix.Diagonal((1.15, 1.0, 1.15, 1.0))       # as pernas, só em grossura
LEG = {"hip": HIP, "knee": KNEE, "ankle": ANKLE, "toe_out": TOE_OUT}


# ======================================================================================
# O tambor (o peito de sempre) e as ferramentas de veterano
# ======================================================================================
C, R0, W = Vector((0, 1.080, -0.012)), 0.212, 0.236
DENTS = ((-0.165, 4.0, 0.062, 0.017), (0.130, -34.0, 0.046, 0.011), (0.150, 132.0, 0.060, 0.013), (-0.02, 158.0, 0.05, 0.009))


def drum(x, deg, lift=0.0):
    """A chapa do tambor: `deg` 0 = frente, 90 = cimo, 180 = costas. As mossas já lá estão."""
    r = R0 + 0.009 * (1 - (x / W) ** 2) + lift
    for x0, d0, size, deep in DENTS:
        k = ((x - x0) ** 2 + (R0 * math.radians(deg - d0)) ** 2) / size ** 2
        if k < 1:
            r -= deep * (1 - k) ** 2
    a = math.radians(deg)
    return C + Vector((x, r * math.sin(a), -r * math.cos(a)))


def away(deg):
    a = math.radians(deg)
    return Vector((0, math.sin(a), -math.cos(a)))


def upward(deg):
    a = math.radians(deg)
    return Vector((0, math.cos(a), math.sin(a)))


def tag(x, deg, lift=0.0, turn=0.0):
    """Referencial pousado no tambor: X para a direita de quem olha, Y para cima, Z para fora."""
    return frame(drum(x, deg, lift), upward(deg), away(deg)) @ Matrix.Rotation(math.radians(turn), 4, "Z")


def panel(p, role, x0, x1, d0, d1, lift=0.0, thick=0.010, cut=0.0036, nu=7, nv=9):
    skin(p, role, ID, lambda s, t: drum(lerp(x0, x1, s), lerp(d0, d1, t), lift), C + Vector(((x0 + x1) / 2, 0, 0)), thick, cut, nu, nv)


def rivets(p, points, r=0.0056):
    for q, n in points:
        bolt(p, q, n, r, washer=False)


def patch(p, m, w, h, role="trim"):
    """Remendo soldado: a chapa, o cordão da solda e quatro rebites."""
    mbox(p, role, sub(m, 0, 0, 0.0015), (w, h, 0.0070), 0.0016, 1)
    n = m.to_3x3() @ Vector((0, 0, 1))
    if rk.DETAIL >= 1:
        for k in range(int(2 * (w + h) / 0.009)):
            d = k * 0.009
            u, v = (d - w / 2, h / 2) if d < w else (w / 2, h / 2 - d + w) if d < w + h else (w / 2 - d + w + h, -h / 2) if d < 2 * w + h else (-w / 2, d - 2 * w - h - h / 2)
            ball(p, "metal", at(m, u, v, 0.0020), 0.0036, 6)
    rivets(p, [(at(m, su * (w / 2 - 0.009), sv * (h / 2 - 0.009), 0.0050), n) for su in (-1, 1) for sv in (-1, 1)], 0.0052)


def rust(p, x, deg, length=0.055, width=0.0075):
    """Escorrido de ferrugem no tambor: larga em cima, a afinar para baixo."""
    span = math.degrees(length / R0)
    skin(p, "rust", ID, lambda s, t: drum(x + width * (s - 0.5) * (0.25 + 0.75 * t), deg - span * (1 - t), 0.0009), C + Vector((x, 0, 0)), 0.0016, 0.0002, 2, 4)


def leaf_spring(p, a, b, bow, leaves=4, width=0.036, thick=0.0068, sag=0.018):
    """Feixe de molas de lâminas de `a` a `b`, a fazer barriga para `bow`; as de baixo são mais curtas."""
    a, b, n = Vector(a), Vector(b), Vector(bow).normalized()
    axis, mid = (b - a).normalized(), (a + b) / 2
    for i in range(leaves):
        k = 1.0 - i * 0.2
        pa, pb = mid + (a - mid) * k, mid + (b - mid) * k
        pts = [pa.lerp(pb, j / 4) + n * (sag * math.sin(math.pi * j / 4) + i * thick * 1.06) for j in range(5)]
        for q0, q1 in zip(pts, pts[1:]):
            mbox(p, "metal" if i % 2 == 0 else "dark", frame((q0 + q1) / 2, q1 - q0, n), (width, (q1 - q0).length + 0.004, thick), 0.0015, 1)
        if i == 0:
            for end in (pa, pb):
                mtube(p, "metal", frame(end + n * thick * 0.5, n.cross(axis)), 0.0110, width + 0.008, 14)
    c = mid + n * (sag + leaves * thick * 0.5)
    for u in (-0.020, 0.020):
        mbox(p, "dark", frame(c + axis * u, axis, n), (width + 0.014, 0.0100, leaves * thick + 0.012), 0.002, 1)


def spoked(p, m, r, width=0.022, spokes=10):
    """Roda de canhão de campanha (`m`: Y para fora): o pneu maciço, o aro, os raios de madeira e o cubo."""
    mring(p, "rubber", m, r - 0.0095, 0.0125, 34, 8)
    lathe(p, "trim", m, [(r - 0.032, -width / 2), (r - 0.013, -width / 2), (r - 0.013, width / 2), (r - 0.032, width / 2), (r - 0.032, -width / 2)], 34)
    for k in range(spokes):
        a = math.tau * k / spokes
        d = Vector((math.cos(a), 0, math.sin(a)))
        rod(p, "rust", at(m, *(d * 0.020)), at(m, *(d * (r - 0.028))), 0.0066, 8)
    mtube(p, "metal", m, 0.0250, width + 0.014, 24, bevel=0.003)
    mtube(p, "dark", sub(m, 0, width / 2 + 0.010, 0), 0.0190, 0.010, 20, bevel=0.002)
    dome(p, "hazard", sub(m, 0, width / 2 + 0.014, 0), 0.0135, 0.011, 18)


def star(r, k=0.42, n=5):
    return [((r if i % 2 == 0 else r * k) * math.sin(math.pi * i / n), (r if i % 2 == 0 else r * k) * math.cos(math.pi * i / n)) for i in range(2 * n)]


def diamond(p, m, r, role="team"):
    """A marca da unidade: o losango aberto com o ponto no meio."""
    for a in range(4):
        q = m @ Matrix.Rotation(math.radians(90 * a), 4, "Z")
        mbox(p, role, sub(q, r * 0.31, r * 0.50, 0, rot=(0, 0, -32)) if a % 2 == 0 else sub(q, r * 0.50, r * 0.31, 0, rot=(0, 0, 32 - 90)), (r * 0.80, r * 0.17, 0.0030), 0.0006, 1)
    mbox(p, role, sub(m, 0, 0, 0, rot=(0, 0, 45)), (r * 0.22, r * 0.22, 0.0030), 0.0006, 1)


def shot(p, m, s=1.0):
    """Um cartucho da cinta (`m`: Y para a ponta): o latão, a ponta de aço e o elo."""
    lathe(p, "hazard", m, [(0.0078 * s, -0.026 * s), (0.0078 * s, 0.010 * s), (0.0052 * s, 0.018 * s)], 12, cap_bottom=True)
    lathe(p, "metal", m, [(0.0052 * s, 0.018 * s), (0.0046 * s, 0.026 * s), (0.0, 0.038 * s)], 12)


# ======================================================================================
# Ancas (só dele): as rodas do canhão e os feixes de molas
# ======================================================================================
def pelvis(p):
    mbox(p, "dark", T(0, 0.655, 0.010), (0.196, 0.110, 0.150), 0.026, 3)
    rod(p, "metal", (-0.236, HIP.y, HIP.z), (0.236, HIP.y, HIP.z), 0.0170, 20)
    # A chapa da frente, com a lanterna de guerra (pala em cima, fresta acesa), e o para-lamas de trás.
    front = lambda x, y: Vector((0.092 * x, 0.655 + 0.056 * y, -0.072 - 0.012 * (1 - x * x)))
    oval(p, "shell", ID, front, (0, 0, -1), round_edge(4.4), 0.014, 0.0045, 40, 5)
    m = frame((0, 0.656, -0.0855), (0, 0, -1), (0, 1, 0))
    mtube(p, "dark", m, 0.0340, 0.020, 28, bevel=0.003)
    mtube(p, "trim", sub(m, 0, 0.0080, 0), 0.0300, 0.016, 28, bevel=0.003)
    mtube(p, "dark", sub(m, 0, 0.0145, 0), 0.0245, 0.006, 26)
    mbox(p, "glow", T(0, 0.654, -0.1035), (0.036, 0.0085, 0.004), 0.0015, 1)
    skin(p, "trim", ID, lambda s, t: Vector((0.034 * math.sin(math.radians(lerp(-88, 88, s))), 0.656 + 0.034 * math.cos(math.radians(lerp(-88, 88, s))), -0.090 - 0.030 * t)),
         Vector((0, 0.650, -0.105)), 0.004, 0.0012, 10, 2)
    for x, y in ((-0.074, 0.694), (0.074, 0.694), (-0.074, 0.616), (0.074, 0.616)):
        bolt(p, front(x / 0.092, (y - 0.655) / 0.056), (0, 0, -1), 0.0068)
    back = lambda x, y: Vector((0.094 * x, 0.655 + 0.054 * y, 0.086 + 0.012 * (1 - x * x)))
    oval(p, "shell", ID, back, (0, 0, 1), round_edge(4.4), 0.014, 0.0045, 40, 5)
    # O cabo de reboque enrolado, com a presilha.
    for k in range(3):
        mring(p, "trim", frame((0, 0.652, 0.106 + 0.010 * (k % 2)), (0, 0, 1)), 0.0400 + 0.0075 * k, 0.0056, 26, 7)
    mbox(p, "rust", T(0, 0.704, 0.110), (0.016, 0.026, 0.026), 0.003, 1)
    for s in (-1, 1):
        # A roda por fora da coxa, o prato do eixo e o feixe de molas que segura a cintura.
        spoked(p, frame((s * 0.224, HIP.y, HIP.z), (s, 0, 0)), 0.0980)
        mtube(p, "dark", frame((s * 0.101, HIP.y, HIP.z), (1, 0, 0)), 0.0460, 0.016, 28, bevel=0.003)
        leaf_spring(p, (s * 0.198, 0.716, -0.096), (s * 0.198, 0.716, 0.120), (0, 1, 0), 4, 0.032, 0.0066, 0.026)
        for z in (-0.096, 0.120):
            rod(p, "dark", (s * 0.198, 0.716, z), (s * 0.110, 0.706, z * 0.72), 0.0085, 12)
        mbox(p, "dark", T(s * 0.150, 0.762, 0.012), (0.104, 0.024, 0.050), 0.006, 2)


def waist(p):
    """A cintura: o fole com a cinta de balas à volta, e os bolsos e o cantil no cinturão."""
    br.folded(p, "rubber", [Vector((0, 0.704, 0.012)), Vector((0, 0.790, 0.022)), Vector((0, 0.892, 0.006))], 0.0930, 0.0085, 6, 32)
    belt = Body([(0.716, 0, 0.012, 0.128, 0.112, 0.112), (0.748, 0, 0.014, 0.130, 0.114, 0.114)], 2.4)
    for a, b in ((-179.6, -0.4), (0.4, 179.6)):
        shell(p, "rust", ID, belt, (a, b), (0.717, 0.747), 0.0, 0.010, 0.0024, 26, 2)
    m = frame(belt.point(-90, 0.732, 0.0030), (0, 1, 0), (0, 0, -1))
    mbox(p, "hazard", m, (0.046, 0.036, 0.006), 0.003, 2)
    bn.prism(p, "dark", sub(m, 0, 0, 0.0036), star(0.0135), 0.0022, 0.0)
    for k in range(15):         # a cinta de balas
        d = -90 + (k - 7) * 14.6
        q = Vector((0.120 * math.cos(math.radians(d)), 0.806 + 0.010 * math.sin(k * 0.9), 0.020 + 0.114 * math.sin(math.radians(d))))
        n = Vector((math.cos(math.radians(d)), 0, math.sin(math.radians(d))))
        shot(p, frame(q, Vector((0.10 * math.sin(k * 1.7), 1, 0)), n), 1.16)
        mbox(p, "dark", frame(q - n * 0.0015 + Vector((0, -0.010, 0)), (0, 1, 0), n), (0.027, 0.012, 0.0150), 0.002, 1)
    for s in (-1, 1):
        d = -90 + s * 47
        q = belt.point(d, 0.744, 0.002)
        n = Vector((math.cos(math.radians(d)), 0, math.sin(math.radians(d))))
        pouch(p, frame(q, (0, 1, 0), n), 0.056, 0.060, 0.030)
    q = belt.point(142, 0.736, 0.004)
    n = Vector((math.cos(math.radians(142)), 0, math.sin(math.radians(142))))
    c = frame(q + n * 0.026 + Vector((0, -0.036, 0)), (0, 1, 0), n)
    lathe(p, "trim", c, [(0.0, -0.040), (0.024, -0.038), (0.034, -0.024), (0.036, 0.010), (0.026, 0.028), (0.0120, 0.034), (0.0120, 0.042)], 22)
    mtube(p, "dark", sub(c, 0, 0.0480, 0), 0.0140, 0.016, 18, bevel=0.002)
    mtube(p, "rust", sub(c, 0, -0.008, 0), 0.0370, 0.010, 22, bevel=0.002)


# ======================================================================================
# Tronco
# ======================================================================================
def torso(p):
    ax = frame(C, (1, 0, 0))
    mtube(p, "dark", ax, R0 - 0.022, 2 * W - 0.010, 46)
    columns = ((-0.230, -0.084), (-0.072, 0.072), (0.084, 0.230))
    for i, (x0, x1) in enumerate(columns):
        panel(p, "shell", x0, x1, 2, 66, 0.0, nu=9, nv=10)
        panel(p, "shell" if i != 1 else "trim", x0, x1, -62, -2, -0.0010, nu=8, nv=9)
        panel(p, "shell", x0, x1, 70, 118, 0.0, nu=4, nv=6)
        panel(p, "shell", x0, x1, 122, 240, 0.0, nu=7, nv=14)
        lines = [(x, d) for x in (x0 + 0.010, x1 - 0.010) for d in (8, 24, 40, 56, -10, -28, -46)]
        rivets(p, [(drum(x, d), away(d)) for x, d in lines])
    for x in (-0.078, 0.078):       # as cintas, com a fivela
        panel(p, "rust", x - 0.0085, x + 0.0085, -66, 116, 0.0036, 0.010, 0.0012, 2, 24)
        m = tag(x, 26, 0.0050)
        mbox(p, "metal", m, (0.027, 0.024, 0.005), 0.002, 1)
        mbox(p, "rust", sub(m, 0, 0, 0.0016), (0.015, 0.012, 0.005), 0.001, 1)
    # O óculo da caldeira, com oito parafusos.
    m = frame(drum(0, 26, 0.0010), away(26), upward(26))
    mtube(p, "trim", m, 0.0560, 0.018, 36, bevel=0.004)
    mtube(p, "dark", sub(m, 0, 0.0085, 0), 0.0370, 0.006, 32)
    mring(p, "metal", sub(m, 0, 0.0110, 0), 0.0370, 0.0040, 32, 8)
    dome(p, "glow", sub(m, 0, 0.0080, 0), 0.0300, 0.010, 26)
    for a in (-1, 1):
        mbox(p, "dark", sub(m, a * 0.0105, 0.0180, 0), (0.0045, 0.0060, 0.066), 0.001, 1)
    for k in range(8):
        a = math.radians(45 * k + 22.5)
        bolt(p, at(m, 0.0465 * math.cos(a), 0.0090, 0.0465 * math.sin(a)), away(26), 0.0052, washer=False)
    # O «02», o remendo, a ferrugem e os elos de lagarta de reserva.
    serial(p, plane(drum(0.158, 46, 0.0004), away(46), (-1, 0, 0)), "02", 0.040, "label", 0.0024)
    patch(p, tag(0.152, 16, 0.0, 9), 0.082, 0.052)
    patch(p, tag(-0.150, -30, 0.0, -7), 0.070, 0.046, "shell")
    for x, d in ((0.196, 40), (-0.104, 20), (0.040, 60), (-0.205, -8), (0.118, -12)):
        rust(p, x, d)
    medals(p)
    links(p)
    for s in (-1, 1):
        end = frame(C + Vector((s * W, 0, 0)), (s, 0, 0))
        mtube(p, "trim", end, R0 + 0.0130, 0.026, 48, bevel=0.005)
        mtube(p, "dark", sub(end, 0, 0.0120, 0), R0 - 0.0130, 0.010, 46)
        for k in range(10):
            a = math.radians(36 * k + 18)
            bolt(p, at(end, 0.166 * math.cos(a), 0.0170, 0.166 * math.sin(a)), (s, 0, 0), 0.0100)
        hub = frame((s * W, JOINT.y, JOINT.z), (s, 0, 0))
        mtube(p, "metal", sub(hub, 0, 0.0230, 0), 0.0860, 0.020, 34, bevel=0.004)
        mtube(p, "dark", sub(hub, 0, 0.0480, 0), 0.0660, 0.040, 32, bevel=0.005)
    # O anel da torre, onde a cabeça roda.
    ring = T(0, C.y + R0 + 0.0060, -0.036)
    mtube(p, "trim", ring, 0.1420, 0.030, 40, bevel=0.005)
    mtube(p, "dark", sub(ring, 0, 0.0160, 0), 0.1240, 0.016, 38)
    for k in range(12):
        a = math.radians(30 * k)
        bolt(p, at(ring, 0.1310 * math.cos(a), 0.0150, 0.1310 * math.sin(a)), (0, 1, 0), 0.0066, washer=False)


def medals(p):
    """As condecorações, no peito esquerdo: a barra das fitas e três medalhas de latão."""
    m = tag(-0.158, 47, 0.0016)
    mbox(p, "metal", m, (0.080, 0.030, 0.0050), 0.001, 1)
    for r, row in enumerate((("team", "label", "rust"), ("rust", "hazard", "team"))):
        for k, role in enumerate(row):
            mbox(p, role, sub(m, -0.0250 + 0.0250 * k, 0.0070 - 0.0140 * r, 0.0024), (0.0230, 0.0120, 0.0030), 0.0006, 1)
    for k, role in enumerate(("rust", "team", "label")):
        x, deg = -0.158 + 0.026 * (1 - k), 36
        q = tag(x, deg, 0.0040)
        mbox(p, role, sub(q, 0, 0.004, 0), (0.0150, 0.022, 0.0028), 0.0006, 1)
        c = sub(q, 0, -0.019, 0.0004)
        if k == 0:
            bn.prism(p, "hazard", c, star(0.0145), 0.0042, 0.0006)
        elif k == 1:
            mtube(p, "hazard", frame(at(c, 0, 0, 0), away(deg)), 0.0125, 0.0042, 20)
            mtube(p, "metal", frame(at(c, 0, 0, 0.0020), away(deg)), 0.0080, 0.0030, 16)
        else:
            for a in (45, -45):
                mbox(p, "hazard", sub(c, 0, 0, 0, rot=(0, 0, a)), (0.0290, 0.0078, 0.0042), 0.0010, 1)


def links(p):
    """Elos de lagarta de reserva aparafusados à barriga, como blindagem a mais."""
    for x in (-0.150, 0.0, 0.150):
        m = tag(x, -44, 0.0070)
        mbox(p, "dark", m, (0.134, 0.066, 0.022), 0.005, 1)
        mbox(p, "metal", sub(m, 0, 0, 0.0130), (0.126, 0.014, 0.010), 0.002, 1)
        for v in (-0.0350, 0.0350):
            rod(p, "metal", at(m, -0.072, v, 0.002), at(m, 0.072, v, 0.002), 0.0068, 10)
        for u in (-0.036, 0.036):
            mbox(p, "metal", sub(m, u, 0.018, 0.0130), (0.018, 0.016, 0.012), 0.003, 1)


def back(p):
    """As costas: o rádio de campanha com a antena de chicote, a pá, o bidão, o rolo e os dois escapes."""
    box = T(0.004, 1.098, 0.262)
    mbox(p, "dark", T(0.004, 1.090, 0.214), (0.330, 0.250, 0.040), 0.010, 2)
    mbox(p, "shell", box, (0.250, 0.226, 0.092), 0.014, 3)
    mbox(p, "trim", sub(box, 0, 0, 0.0440), (0.218, 0.194, 0.012), 0.006, 2)
    face = sub(box, 0, 0, 0.0505)
    dial = frame(at(face, -0.056, 0.044, 0), (0, 0, 1), (0, 1, 0))
    mtube(p, "dark", dial, 0.0360, 0.012, 30, bevel=0.002)
    dome(p, "glow", sub(dial, 0, 0.0050, 0), 0.0290, 0.005, 26)
    mbox(p, "dark", sub(face, -0.050, 0.050, 0.0120, rot=(0, 0, -38)), (0.0040, 0.030, 0.0020), 0.0004, 1)
    for k in range(3):
        kn = frame(at(face, 0.022 + 0.032 * k, 0.062, 0), (0, 0, 1), (0, 1, 0))
        mtube(p, "dark", kn, 0.0110, 0.016, 16, bevel=0.002)
        mbox(p, "glow" if k == 2 else "label", sub(face, 0.022 + 0.032 * k, 0.038, 0.0014), (0.010, 0.005, 0.003), 0.0008, 1)
    for k in range(5):
        mbox(p, "dark", sub(face, 0.054, 0.012 - 0.0125 * k, 0.0005), (0.090, 0.0052, 0.004), 0.001, 1)
    # O auscultador no gancho, com o fio enrolado.
    hs = at(face, -0.060, -0.046, 0.016)
    stem(p, "dark", [hs + Vector((-0.036, 0.014, 0)), hs + Vector((-0.020, 0.020, 0.010)), hs + Vector((0.020, 0.020, 0.010)), hs + Vector((0.036, 0.014, 0))], 0.0082, 0.0082, 12)
    for s in (-1, 1):
        mtube(p, "dark", frame(hs + Vector((s * 0.038, 0.004, -0.002)), (0, 0, 1)), 0.0150, 0.018, 18, bevel=0.003)
    spring(p, "rubber", frame(hs + Vector((0.058, -0.016, 0)), Vector((0.6, 1, 0))), 0.0085, 0.0028, 0.052, 7)
    # A antena, com a mola na base.
    a = Vector((-0.098, 1.206, 0.270))
    spring(p, "metal", T(*(a + Vector((0, 0.030, 0)))), 0.0110, 0.0034, 0.052, 5)
    mtube(p, "dark", T(*a), 0.0170, 0.016, 18, bevel=0.003)
    stem(p, "dark", [a, a + Vector((0, 0.15, 0.008)), a + Vector((-0.004, 0.31, 0.040)), a + Vector((-0.012, 0.42, 0.100))], 0.0052, 0.0028, 8)
    ball(p, "team", a + Vector((-0.012, 0.422, 0.102)), 0.0082, 12)
    # O rolo de campanha em cima.
    roll = frame((0.006, 1.262, 0.262), (1, 0, 0), (0, 1, 0))
    mtube(p, "trim", roll, 0.0490, 0.300, 28, bevel=0.010)
    for s in (-1, 1):
        for r in (0.0360, 0.0220):
            mring(p, "rust", sub(roll, 0, s * 0.1500, 0), r, 0.0028, 22, 5)
        mtube(p, "rust", sub(roll, 0, s * 0.0860, 0), 0.0515, 0.018, 28, bevel=0.002)
        mbox(p, "metal", T(0.006 + s * 0.0860, 1.262, 0.3140), (0.024, 0.020, 0.006), 0.002, 1)
    # A pá de campanha à esquerda (o cabo de madeira para cima) e o bidão à direita.
    q = Vector((-0.166, 0, 0.246))
    rod(p, "rust", q + Vector((0, 1.010, 0)), q + Vector((0, 1.330, 0)), 0.0105, 12)
    stem(p, "rust", [q + Vector((-0.028, 1.336, 0)), q + Vector((0, 1.332, 0)), q + Vector((0.028, 1.336, 0))], 0.0095, 0.0095, 10)
    blade = [(-0.044, 0.060), (0.044, 0.060), (0.046, -0.030), (0.026, -0.076), (0.0, -0.094), (-0.026, -0.076), (-0.046, -0.030)]
    bn.prism(p, "dark", T(q.x, 0.970, q.z + 0.004), blade, 0.0060, 0.0015)
    rod(p, "metal", q + Vector((0, 0.985, 0.008)), q + Vector((0, 1.060, 0.004)), 0.0135, 12)
    mbox(p, "rust", T(q.x, 1.190, q.z - 0.004), (0.036, 0.020, 0.034), 0.003, 1)
    can = T(0.172, 1.052, 0.252)
    mbox(p, "shell", can, (0.066, 0.142, 0.092), 0.012, 3)
    for s in (-1, 1):
        mbox(p, "trim", sub(can, 0.0340, 0, 0, rot=(45 * s, 0, 0)), (0.004, 0.096, 0.010), 0.001, 1)
    stem(p, "dark", [at(can, 0, 0.068, -0.028), at(can, 0, 0.090, -0.022), at(can, 0, 0.090, 0.020), at(can, 0, 0.068, 0.026)], 0.0058, 0.0058, 8)
    mtube(p, "metal", sub(can, 0, 0.0760, 0.036), 0.0100, 0.012, 14)
    # Os dois escapes, para baixo e para trás.
    for s in (-1, 1):
        m = frame((s * 0.070, 0.958, 0.232), (0, -1, 0.62), (0, 0, 1))
        lathe(p, "trim", m, [(0.026, -0.020), (0.030, 0.010), (0.044, 0.056), (0.050, 0.066), (0.044, 0.066), (0.028, 0.020), (0.0, 0.016)], 28)
        mtube(p, "dark", sub(m, 0, -0.016, 0), 0.0330, 0.018, 26, bevel=0.003)


# ======================================================================================
# Cabeça: a caixa blindada com a fresta, e o capacete
# ======================================================================================
HZ = -0.060
HEAD = Body([
    (1.322, 0, HZ, 0.112, 0.100, 0.092), (1.338, 0, HZ, 0.146, 0.130, 0.116), (1.382, 0, HZ, 0.166, 0.148, 0.134),
    (1.438, 0, HZ, 0.166, 0.148, 0.134), (1.478, 0, HZ, 0.150, 0.130, 0.120), (1.502, 0, HZ, 0.112, 0.096, 0.090)], 3.2)
HELM = Body([
    (1.4540, 0, HZ - 0.004, 0.187, 0.176, 0.158), (1.4620, 0, HZ - 0.004, 0.191, 0.182, 0.161), (1.4760, 0, HZ, 0.181, 0.165, 0.152),
    (1.5120, 0, HZ, 0.166, 0.148, 0.141), (1.5500, 0, HZ, 0.130, 0.114, 0.111), (1.5740, 0, HZ, 0.080, 0.068, 0.068), (1.5850, 0, HZ, 0.026, 0.022, 0.022)], 2.3)
SLIT = (0.1160, 1.3870, 1.4480)          # meia largura, em baixo, em cima
MOUTH = (0.0500, 1.3460, 1.3680)
FACE_W, FACE_Y0, FACE_Y1 = 0.2420, 1.3400, 1.4520
FACE_H, FACE_Y = FACE_Y1 - FACE_Y0, (FACE_Y0 + FACE_Y1) / 2


def front(x, y, lift=0.0):
    """A frente da caixa em (x, y)."""
    _cx, cz, a, bf, _bb = HEAD.row(y)
    return Vector((x, y, cz - bf * max(0.0, 1 - (abs(x) / a) ** HEAD.n) ** (1 / HEAD.n) - lift))


def slot(half, y0, y1, grow=0.0, n=5.0, count=44):
    """O contorno de uma abertura da cara, de cantos redondos."""
    c, h = (y0 + y1) / 2, (y1 - y0) / 2 + grow
    return [((half + grow) * x, c + h * y) for x, y in (round_edge(n)(k / count * math.tau) for k in range(count))]


def holed(p, role, surface, outer, holes, lift, thick):
    """Chapa sobre `surface(x, y, lift)` com o contorno `outer` e aberturas: a frente e as espessuras.
    Enche-se no plano, onde as aberturas são claras, e só depois se curva."""
    bm = bmesh.new()
    edges, loops, flat = [], [], {}
    for loop in [outer] + holes:
        top = [bm.verts.new((x, y, 0)) for x, y in loop]
        for v, q in zip(top, loop):
            flat[v] = q
        edges += [bm.edges.new((a, b)) for a, b in zip(top, top[1:] + top[:1])]
        loops.append((top, loop))
    bmesh.ops.triangle_fill(bm, use_beauty=True, use_dissolve=False, edges=edges, normal=(0, 0, 1))
    for top, loop in loops:
        low = [bm.verts.new(surface(x, y, lift - thick)) for x, y in loop]
        n = len(loop)
        for k in range(n):
            bm.faces.new((top[k], top[(k + 1) % n], low[(k + 1) % n], low[k]))
    for v, (x, y) in flat.items():
        v.co = surface(x, y, lift)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


def screens(p, role="face"):
    """O ecrã: a fresta (os olhos) e o altifalante (a boca), cada um com o seu pedaço da mesma cara."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    where = {}
    for half, y0, y1 in (SLIT, MOUTH):
        pts = slot(half, y0, y1, 0.0040)
        c = (y0 + y1) / 2
        rows = []
        for j in range(4):
            f = 1 - j / 4
            row = []
            for x, y in pts:
                q = (x * f, c + (y - c) * f)
                v = bm.verts.new(front(q[0], q[1], 0.0010))
                where[v] = q
                row.append(v)
            rows.append(row)
        mid = bm.verts.new(front(0, c, 0.0010))
        where[mid] = (0.0, c)
        n = len(pts)
        for a, b in zip(rows, rows[1:]):
            for k in range(n):
                bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
        for k in range(n):
            bm.faces.new((rows[-1][k], rows[-1][(k + 1) % n], mid))
    for f in bm.faces:
        for loop in f.loops:
            x, y = where[loop.vert]
            loop[uv].uv = (0.5 - x / FACE_W, (y - FACE_Y0) / FACE_H)
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    if bm.faces[0].normal.z > 0:
        bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


def preview_face(p):
    """Só para os renders: os olhos cansados e a boca direita (no jogo desenha-os o shader da cara)."""
    for s in (-1, 1):
        eye = [(-0.024, -0.016), (0.024, -0.016), (0.026, -0.004), (0.024, 0.006 - 0.005 * s), (-0.024, 0.006 + 0.005 * s), (-0.026, -0.004)]
        bn.prism(p, "glow", T(*front(s * 0.054, 1.4180, 0.0020)), eye, 0.0016, 0.0)
        rod(p, "glow", front(s * 0.054 - 0.018, 1.3960, 0.0022), front(s * 0.054 + 0.018, 1.3960, 0.0022), 0.0014, 6)
    rod(p, "glow", front(-0.026, 1.3565, 0.0022), front(0.026, 1.3565, 0.0022), 0.0024, 8)


def head(p, face_role="face"):
    solid(p, "dark", ID, HEAD, lift=-0.0040, nu=44, nv=12)
    for a, b in ((-28, 88), (92, 208)):
        shell(p, "shell", ID, HEAD, (a, b), (1.342, 1.452), 0.0030, 0.010, 0.0040, 16, 7)
    # A cara: a chapa cor de areia com a fresta e o altifalante abertos nela.
    outer = [(0.1420 * x, 1.3930 + 0.0660 * y) for x, y in (round_edge(6.0)(k / 60 * math.tau) for k in range(60))]
    holed(p, "trim", front, outer, [slot(*SLIT)[::-1], slot(*MOUTH)[::-1]], 0.0120, 0.0140)
    ring_tube(p, "dark", [front(x, y, 0.0115) for x, y in slot(*SLIT, 0.0030)], 0.0050, 8)
    ring_tube(p, "dark", [front(x, y, 0.0115) for x, y in slot(*MOUTH, 0.0022)], 0.0034, 8)
    if face_role == "face":
        preview_face(p)
    screens(p, face_role)
    for x in (-0.0300, -0.0100, 0.0100, 0.0300):
        rod(p, "metal", front(x, 1.3445, 0.0110), front(x, 1.3695, 0.0110), 0.0023, 6)
    for s in (-1, 1):       # a charneira da pala da fresta, os parafusos da cara e as tampas dos lados
        rod(p, "metal", front(s * 0.128, 1.4000, 0.0150), front(s * 0.128, 1.4400, 0.0150), 0.0068, 12)
        for x, y in ((0.126, 1.3760), (0.108, 1.3420), (0.072, 1.3575)):
            q = front(s * x, y, 0.0120)
            bolt(p, q, (front(s * x, y, 0.03) - q).normalized(), 0.0058)
        cap = frame((s * 0.1600, 1.4020, HZ + 0.012), (s, 0, 0))
        mtube(p, "dark", cap, 0.0640, 0.022, 36, bevel=0.004)
        lathe(p, "trim", sub(cap, 0, 0.0080, 0), [(0.0580, 0.0), (0.0570, 0.012), (0.0480, 0.022), (0.0260, 0.029), (0.0, 0.031)], 34, cap_bottom=True)
        for k in range(6):
            a = math.radians(60 * k)
            bolt(p, at(cap, 0.0500 * math.cos(a), 0.0270, 0.0500 * math.sin(a)), (s, 0, 0), 0.0048, washer=False)
    # A cicatriz soldada, na face esquerda.
    a, b = front(-0.134, 1.3840, 0.0126), front(-0.064, 1.3745, 0.0126)
    rod(p, "metal", a, b, 0.0026, 6)
    for k in range(6):
        c = a.lerp(b, (k + 0.5) / 6)
        rod(p, "metal", c + Vector((0.001, 0.0070, 0)), c - Vector((0.001, 0.0070, 0)), 0.0017, 6)
    helmet(p)


def helmet(p):
    """O capacete, com a cinta de lona, a rede, a marca da unidade, uma bala e a carta (ainda dá cartas)."""
    solid(p, "shell", ID, HELM, nu=48, nv=14)
    shell(p, "trim", ID, HELM, (-179.6, 179.6), (1.4800, 1.4960), 0.0030, 0.006, 0.0014, 44, 2)
    paths = 14
    for k in range(paths):
        for turn in (-54, 54):
            a = 360 * k / paths
            hose(p, [HELM.point(a + turn * t, lerp(1.4980, 1.5780, t), 0.0012) for t in (0, 0.25, 0.5, 0.75, 1.0)], 0.0017, "trim", 5, 0.05)
    n = HELM.normal(-90, 1.5120)
    q = HELM.point(-90, 1.5180, 0.0050)
    m = frame(q, Vector((0, 1, 0)) - n * n.y, n)
    mbox(p, "shell", sub(m, 0, 0, -0.0010), (0.062, 0.050, 0.0070), 0.003, 2)
    diamond(p, sub(m, 0, 0, 0.0036), 0.0200)
    # A carta e a bala presas na cinta.
    q, n = HELM.point(-52, 1.5020, 0.0060), HELM.normal(-52, 1.5020)
    c = frame(q, Vector((0, 1, 0)) - n * n.y, n) @ Matrix.Rotation(math.radians(-12), 4, "Z")
    mbox(p, "label", c, (0.034, 0.048, 0.0022), 0.0008, 1)
    bn.prism(p, "team", sub(c, 0, 0.002, 0.0013), [(0, 0.012), (0.008, 0), (0, -0.012), (-0.008, 0)], 0.0012, 0.0)
    q, n = HELM.point(-128, 1.4900, 0.0080), HELM.normal(-128, 1.4900)
    shot(p, frame(q, (0, 1, 0), n), 0.95)
    # O furo de um tiro antigo, com o amolgado à volta.
    q, n = HELM.point(-150, 1.5260, 0.0006), HELM.normal(-150, 1.5260)
    mring(p, "metal", frame(q, n), 0.0085, 0.0028, 14, 6)
    mtube(p, "rubber", frame(q, n), 0.0070, 0.0020, 12)
    # O francalete.
    for s in (-1, 1):
        pts = [Vector((s * 0.1665, 1.4560, HZ - 0.050)), Vector((s * 0.1640, 1.4000, HZ - 0.086)), Vector((s * 0.1360, 1.3420, HZ - 0.110)), Vector((s * 0.0900, 1.3200, HZ - 0.112))]
        band(p, "rust", pts, [Vector((s, 0, -0.4)), Vector((s, -0.1, -0.5)), Vector((s * 0.7, -0.6, -0.6)), Vector((s * 0.3, -1, -0.4))], 0.0150, 0.0045)


def neck(p):
    br.folded(p, "rubber", [Vector((0, 1.300, -0.036)), Vector((0, 1.322, -0.044)), Vector((0, 1.350, -0.052))], 0.0960, 0.0075, 4, 32)


# ======================================================================================
# Ombros e o casulo dos mísseis
# ======================================================================================
CAP = Body([
    (1.2020, 0.396, 0.004, 0.098, 0.116, 0.116), (1.2180, 0.396, 0.004, 0.105, 0.124, 0.124), (1.2560, 0.390, 0.004, 0.099, 0.116, 0.116),
    (1.2920, 0.376, 0.004, 0.076, 0.090, 0.090), (1.3130, 0.362, 0.004, 0.038, 0.046, 0.046)], 2.2)


def shoulder(p, side):
    """A ombreira em meia calote; a direita é cortada, para o casulo assentar em cima."""
    M = ID if side > 0 else S
    top = 1.2580 if side > 0 else 1.3130
    solid(p, "shell", M, CAP, 1.2050, top, 0.0, nu=36, nv=7)
    ring_tube(p, "trim", [M @ CAP.point(d, 1.2080, 0.0030) for d in range(0, 360, 9)], 0.0085, 8)
    for k in range(12):
        q, n = on_body(M, CAP, 30 * k + 15, 1.2300)
        bolt(p, q, n, 0.0058, washer=False)
    mbox(p, "dark", T(side * 0.300, 1.2060, 0.004), (0.090, 0.030, 0.090), 0.008, 2)
    if side < 0:
        ring_tube(p, "team", [M @ CAP.point(d, 1.2900, 0.0010) for d in range(0, 360, 12)], 0.0050, 7)
        q, n = on_body(M, CAP, -40, 1.2540)
        patch(p, frame(q, Vector((0, 1, 0)) - n * n.y, n) @ Matrix.Rotation(math.radians(8), 4, "Z"), 0.056, 0.038)
        return
    mtube(p, "dark", T(0.392, 1.2720, 0.004), 0.0700, 0.030, 32, bevel=0.004)
    mtube(p, "metal", T(0.392, 1.2920, 0.004), 0.0580, 0.014, 32, bevel=0.003)
    for k in range(8):
        a = math.radians(45 * k)
        bolt(p, Vector((0.392 + 0.0620 * math.cos(a), 1.2872, 0.004 + 0.0620 * math.sin(a))), (0, 1, 0), 0.0055, washer=False)
    # As calhas por onde o segundo casulo sobe das costas.
    for x in (POD.x - 0.066, POD.x + 0.066):
        rod(p, "dark", (x, 1.2320, REAR_Z - 0.0020), (x, 1.4760, REAR_Z - 0.0020), 0.0075, 10)
    mbox(p, "dark", T(POD.x - 0.050, 1.2360, 0.120), (0.150, 0.022, 0.028), 0.005, 2)


POD, POD_W, POD_H, POD_D = Vector((0.404, 1.396, -0.004)), 0.204, 0.160, 0.244
TUBES = [(u, v) for v in (-0.0370, 0.0370) for u in (-0.0480, 0.0480)]
REAR_Z = POD.z + POD_D / 2 + 0.006          # a face de trás do primeiro casulo
FLIP = Vector((POD.x, POD.y + POD_H / 2 + 0.004, REAR_Z))
RISE = POD_D
LIFT = Vector((0.392, 1.3000, 0.050))


def pod(p, m, number="02"):
    """Um casulo de quatro bocas (`m`: a frente em -Z)."""
    w, h, d = POD_W, POD_H, POD_D
    mbox(p, "shell", m, (w, h, d), 0.012, 2)
    mbox(p, "trim", sub(m, 0, 0, -d / 2 - 0.0020), (w - 0.012, h - 0.012, 0.012), 0.005, 1)
    for u, v in TUBES:
        f = m @ frame((u, v, -d / 2 - 0.0085), (0, 0, -1), (0, 1, 0))
        mring(p, "metal", f, 0.0330, 0.0052, 24, 7)
        mtube(p, "rubber", f, 0.0310, 0.0040, 22)
        b = m @ frame((u, v, d / 2 + 0.0010), (0, 0, 1), (0, 1, 0))
        mring(p, "dark", b, 0.0260, 0.0048, 20, 6)
    for s in (-1, 1):
        n = m.to_3x3() @ Vector((s, 0, 0))
        for z in (-0.096, 0.0, 0.096):
            mbox(p, "trim", sub(m, s * w / 2, 0, z), (0.0060, h - 0.004, 0.0120), 0.001, 1)
            for y in (-0.060, 0.060):
                bolt(p, at(m, s * (w / 2 + 0.0030), y, z), n, 0.0050, washer=False)
    mbox(p, "team", sub(m, w / 2, -0.040, 0.048), (0.0050, 0.030, 0.076), 0.001, 1)
    serial(p, plane(at(m, w / 2 + 0.0004, 0.024, -0.048), m.to_3x3() @ Vector((1, 0, 0)), m.to_3x3() @ Vector((0, 0, -1))), number, 0.036, "label", 0.0024)


def missiles(p, m):
    """As pontas dos quatro mísseis, recolhidas nas bocas."""
    for u, v in TUBES:
        f = m @ frame((u, v, -POD_D / 2 + 0.0300), (0, 0, -1), (0, 1, 0))
        mtube(p, "label", sub(f, 0, -0.046, 0), 0.0255, 0.070, 20)
        mtube(p, "team", sub(f, 0, -0.018, 0), 0.0262, 0.012, 20)
        lathe(p, "metal", sub(f, 0, -0.0120, 0), [(0.0258, 0.0), (0.0238, 0.018), (0.0165, 0.036), (0.0070, 0.047), (0.0, 0.050)], 20)


def rear_frame():
    """O segundo casulo em repouso: em pé atrás do primeiro, com as bocas para cima."""
    up = T(*FLIP) @ Matrix.Rotation(math.radians(90), 4, "X") @ T(0, POD_H / 2 + 0.002, -POD_D / 2)
    return T(0, -RISE, 0) @ up


def pod_motion(t):
    """A ultimate, de 0 (fechado) a 1: {peça: deslocação}. O segundo casulo sobe pelas calhas, deita-se
    por cima do primeiro, o conjunto inclina-se para o céu e as pontas dos mísseis avançam."""
    tilt = T(*LIFT) @ Matrix.Rotation(math.radians(13 * ease(t, 0.46, 0.86)), 4, "X") @ T(*-LIFT)
    foot_ = FLIP - Vector((0, RISE, 0))
    rear = tilt @ T(0, RISE * ease(t, 0.02, 0.32), 0) @ about(foot_, Matrix.Rotation(math.radians(-90 * ease(t, 0.32, 0.66)), 4, "X"))
    push = 0.074 * ease(t, 0.70, 0.94)
    R = rear_frame().to_3x3() @ Vector((0, 0, -1))
    out = {"casulo": tilt, "misseis": tilt @ T(0, 0, -push), "casulo2": rear, "misseis2": rear @ T(*(R * push))}
    return {name: BODY @ m @ BODY.inverted() for name, m in out.items()}


# ======================================================================================
# Braços
# ======================================================================================
def wheel_hub(p, F, r, width):
    """A junta dele: um cubo de roda de lagarta, com o aro de borracha e a coroa de parafusos."""
    ax = sub(F, 0, 0, 0, rot=(0, 0, 90))
    mtube(p, "dark", ax, r * 0.90, width, 30, bevel=0.004)
    R = F.to_3x3()
    for s in (-1, 1):
        f = frame(at(F, s * width / 2, 0, 0), R @ Vector((s, 0, 0)))
        mring(p, "rubber", sub(f, 0, -0.006, 0), r * 0.90, r * 0.17, 28, 7)
        lathe(p, "metal", f, [(r * 0.70, 0.0), (r * 0.62, 0.008), (r * 0.36, 0.013), (r * 0.30, 0.019), (0.0, 0.021)], 26, cap_bottom=True)
        for k in range(6):
            a = math.radians(60 * k)
            bolt(p, at(f, r * 0.50 * math.cos(a), 0.0095, r * 0.50 * math.sin(a)), R @ Vector((s, 0, 0)), 0.0052, washer=False)


def upper_arm(p, side):
    """O braço de cima: o osso de aço entre dois amortecedores, com a chapa amolgada por fora."""
    F = limb(SHOULDER, ELBOW, side) @ Matrix.Scale(UPPER, 4)
    ln = (SHOULDER - ELBOW).length / UPPER
    R = F.to_3x3()
    mtube(p, "dark", sub(F, 0, 0, 0, rot=(0, 0, 90)), 0.0580, 0.080, 32, bevel=0.006)
    mtube(p, "trim", sub(F, 0.0420, 0, 0, rot=(0, 0, 90)), 0.0480, 0.012, 30, bevel=0.004)
    mbox(p, "dark", sub(F, 0, -ln / 2 - 0.006, 0), (0.060, ln - 0.070, 0.062), 0.012, 3)
    for w in (-0.046, 0.046):
        ram(p, at(F, 0, -0.050, w), at(F, 0, -ln + 0.044, w), 0.0185, 0.44)
    plate = lambda s, t: Vector((0.0460 + 0.0120 * math.sin(math.pi * s) - (0.010 if abs(t - 0.4) < 0.2 and abs(s - 0.4) < 0.2 else 0.0), lerp(-ln + 0.062, -0.052, t), 0.052 * (2 * s - 1) * (0.86 + 0.14 * t)))
    skin(p, "shell", F, plate, (1, 0, 0), 0.0100, 0.0036, 6, 7)
    for s, t in ((0.12, 0.10), (0.88, 0.10), (0.12, 0.90), (0.88, 0.90)):
        bolt(p, (F @ Vector((*plate(s, t), 1))).to_3d(), R @ Vector((1, 0, 0)), 0.0062)
    if side < 0:       # as divisas de sargento
        for k in range(3):
            c = (F @ Vector((*plate(0.5, 0.74 - 0.17 * k), 1))).to_3d() + R @ Vector((0.0016, 0, 0))
            m = frame(c, R @ Vector((0, 1, 0)), R @ Vector((1, 0, 0)))
            for s in (-1, 1):
                mbox(p, "hazard", sub(m, s * 0.0150, 0.0, 0, rot=(0, 0, -26 * s)), (0.0340, 0.0085, 0.0040), 0.0008, 1)


def left_forearm(p, F):
    """O antebraço esquerdo é outro tambor, com os aros cor de areia, a cinta e o relógio de trincheira."""
    R = F.to_3x3()
    c = sub(F, 0, -0.122, 0)
    mtube(p, "dark", c, 0.0640, 0.160, 34)
    body = Body([(-0.196, 0, 0, 0.0680, 0.0680, 0.0680), (-0.122, 0, 0, 0.0740, 0.0740, 0.0740), (-0.048, 0, 0, 0.0680, 0.0680, 0.0680)], 2.0)
    for a, b in ((-178, -62), (-58, 58), (62, 178)):
        shell(p, "shell", F, body, (a, b), (-0.190, -0.054), 0.0, 0.008, 0.0032, 12, 7)
    for v in (-0.047, -0.198):
        mtube(p, "trim", sub(F, 0, v, 0), 0.0760, 0.018, 36, bevel=0.004)
    for k in range(8):
        q, n = on_body(F, body, 45 * k + 22, -0.072)
        bolt(p, q, n, 0.0052, washer=False)
    q, n = on_body(F, body, 8, -0.124, 0.001)
    patch(p, frame(q, R @ Vector((0, 1, 0)), n) @ Matrix.Rotation(math.radians(-10), 4, "Z"), 0.050, 0.040)
    mtube(p, "dark", sub(F, 0, -0.216, 0), 0.0480, 0.026, 28, bevel=0.004)
    # O relógio.
    mtube(p, "rust", sub(F, 0, -0.166, 0), 0.0760, 0.020, 36, bevel=0.002)
    q, n = on_body(F, body, -72, -0.166, 0.004)
    m = frame(q, n, R @ Vector((0, 1, 0)))
    mtube(p, "hazard", m, 0.0270, 0.014, 28, bevel=0.003)
    mtube(p, "label", sub(m, 0, 0.0072, 0), 0.0215, 0.0020, 26)
    for a, ll in ((30, 0.015), (-95, 0.011)):
        d = Vector((math.sin(math.radians(a)), 0, math.cos(math.radians(a))))
        rod(p, "dark", at(m, 0, 0.0090, 0), at(m, *(d * ll + Vector((0, 0.0090, 0)))), 0.0014, 6)


# ---- o antebraço direito: a metralhadora pesada ----
# No referencial do antebraço (u para fora, v para o cotovelo, w para trás; com a arma em frente, w fica
# para baixo). `arm_motion(t)` leva da mão (0) à metralhadora (1).
LN = (ELBOW - WRIST).length / FORE
PORT_V = -0.206
JACKET, TUBE, MUZZLE = 0.150, 0.136, 0.118
WRIST_HINGE = Vector((0.0, -LN + 0.012, 0.047))
FOLD, DOOR = -168.0, 118.0
SHIELD_V = -0.200
PLATES = {"escudo0": (1, 0.126), "escudo1": (-1, 0.090)}        # para que lado abre e o comprimento


def fore_frame(side):
    return limb(ELBOW, WRIST, side) @ Matrix.Scale(FORE, 4)


def forearm(model, side, sfx):
    F = fore_frame(side)
    R = F.to_3x3()
    p = model.part("antebraco" + sfx, "antebraco" + sfx)
    wheel_hub(p, F, 0.0560, 0.092)
    if side < 0:
        left_forearm(p, F)
        return
    # A caixa da culatra.
    mbox(p, "dark", sub(F, 0, -0.122, 0), (0.092, 0.160, 0.112), 0.014, 3)
    mbox(p, "shell", sub(F, 0, -0.120, -0.0520), (0.100, 0.140, 0.026), 0.009, 2)
    mbox(p, "shell", sub(F, 0, -0.112, 0.0520), (0.096, 0.118, 0.022), 0.008, 2)
    for w in (-0.0400, 0.0400):
        mbox(p, "trim", sub(F, 0, -0.054, w), (0.104, 0.018, 0.030), 0.004, 2)
    ring = sub(F, 0, PORT_V + 0.004, 0)
    mtube(p, "trim", ring, 0.0540, 0.026, 34, bevel=0.005)
    mtube(p, "rubber", sub(ring, 0, -0.0135, 0), 0.0400, 0.002, 30)
    for k in range(8):
        a = math.radians(45 * k + 22.5)
        bolt(p, at(ring, 0.0475 * math.cos(a), -0.0130, 0.0475 * math.sin(a)), R @ Vector((0, -1, 0)), 0.0048, washer=False)
    # O cilindro de recuo por baixo e a base do tambor das munições.
    for u in (-0.030, 0.030):
        ram(p, at(F, u, -0.066, 0.066), at(F, u, -0.196, 0.062), 0.0120, 0.34)
    mtube(p, "dark", frame(at(F, 0, -0.112, -0.0660), R @ Vector((0, 0, -1))), 0.0350, 0.010, 28)
    mbox(p, "dark", sub(F, 0.0500, -0.150, -0.030), (0.010, 0.070, 0.012), 0.002, 1)


def gun_parts(model, side, sfx):
    """As peças que se mexem: a porta da culatra, o cano em três troços, o escudo, o tambor das
    munições, a mira e a alavanca de armar."""
    if side < 0:
        return
    F = fore_frame(side)
    R = F.to_3x3()
    bone = "antebraco" + sfx
    p = model.part("porta" + sfx, bone)
    d = sub(F, 0, PORT_V - 0.0165, 0)
    mtube(p, "metal", d, 0.0430, 0.014, 32, bevel=0.003)
    for k in range(3):          # a rosca interrompida
        m = d @ Matrix.Rotation(math.radians(120 * k), 4, "Y")
        mbox(p, "dark", sub(m, 0.0400, 0.0060, 0), (0.014, 0.010, 0.032), 0.002, 1)
    mbox(p, "dark", sub(d, -0.0440, 0, 0), (0.022, 0.018, 0.030), 0.004, 2)
    rod(p, "metal", at(d, 0.004, -0.010, -0.014), at(d, 0.034, -0.012, -0.018), 0.0052, 10)
    p = model.part("camisa" + sfx, bone)
    j = sub(F, 0, PORT_V, 0)
    mtube(p, "dark", sub(j, 0, 0.084, 0), 0.0355, 0.160, 28, bevel=0.003)
    for row in range(4):
        for k in range(6):
            a = math.radians(60 * k + 30 * (row % 2))
            n = Vector((math.cos(a), 0, math.sin(a)))
            mtube(p, "rubber", frame(at(j, *(n * 0.0352 + Vector((0, 0.028 + 0.034 * row, 0)))), j.to_3x3() @ n), 0.0082, 0.0026, 12)
    mtube(p, "trim", sub(j, 0, 0.0100, 0), 0.0385, 0.014, 28, bevel=0.003)
    p = model.part("cano" + sfx, bone)
    mtube(p, "metal", sub(j, 0, 0.088, 0), 0.0215, 0.164, 22)
    mtube(p, "dark", sub(j, 0, 0.0120, 0), 0.0265, 0.018, 22, bevel=0.003)
    p = model.part("boca" + sfx, bone)
    mtube(p, "metal", sub(j, 0, 0.110, 0), 0.0155, 0.140, 18)
    b = sub(j, 0, 0.0400, 0)
    lathe(p, "dark", b, [(0.0, 0.034), (0.0205, 0.032), (0.0245, 0.020), (0.0245, -0.026), (0.0270, -0.032), (0.0270, -0.036), (0.0130, -0.036), (0.0110, -0.020), (0.0, -0.020)], 24)
    for s in (-1, 1):
        for v in (0.010, -0.010):
            mbox(p, "rubber", sub(b, s * 0.0226, v, 0), (0.0060, 0.0110, 0.0200), 0.001, 1)
    for name, (s, length) in PLATES.items():
        p = model.part(name + sfx, bone)
        x = s * 0.0520
        plate = lambda a, b, s=s, length=length, x=x: Vector((x + s * (0.0060 + 0.0040 * math.sin(math.pi * a)), SHIELD_V + 0.004 + (length - 0.004) * b, 0.0800 * (2 * a - 1) * (1 - 0.16 * b)))
        skin(p, "shell", F, plate, (s, 0, 0), 0.0080, 0.0030, 5, 5)
        for b0, b1 in ((0.0, 0.10), (0.90, 1.0)):
            skin(p, "trim", F, lambda a, b, b0=b0, b1=b1: plate(a, lerp(b0, b1, b)) + Vector((s * 0.0024, 0, 0)), (s, 0, 0), 0.0050, 0.0014, 5, 1)
        n = R @ Vector((s, 0, 0))
        for a, b in ((0.10, 0.22), (0.90, 0.22), (0.10, 0.80), (0.90, 0.80)):
            bolt(p, (F @ Vector((*plate(a, b), 1))).to_3d(), n, 0.0056, washer=False)
        if s > 0:
            c = (F @ Vector((*plate(0.5, 0.52), 1))).to_3d() + n * 0.0014
            diamond(p, frame(c, R @ Vector((0, 1, 0)), n), 0.0240)
        for w in (-0.050, 0.050):
            mtube(p, "metal", sub(F, x, SHIELD_V, w, rot=(90, 0, 0)), 0.0085, 0.030, 14)
    p = model.part("tambor" + sfx, bone)
    m = frame(at(F, 0, -0.112, -0.0720), R @ Vector((0, 0, -1)), R @ Vector((0, 1, 0)))
    mtube(p, "dark", sub(m, 0, 0.0090, 0), 0.0620, 0.018, 36, bevel=0.004)
    mtube(p, "shell", sub(m, 0, 0.0200, 0), 0.0590, 0.010, 36, bevel=0.004)
    for k in range(8):
        a = math.radians(45 * k)
        mbox(p, "trim", sub(m, 0.0400 * math.cos(a), 0.0255, 0.0400 * math.sin(a), rot=(0, -45 * k, 0)), (0.030, 0.0040, 0.0070), 0.001, 1)
    mtube(p, "hazard", sub(m, 0, 0.0270, 0), 0.0160, 0.008, 22, bevel=0.002)
    p = model.part("mira" + sfx, bone)
    q = Vector((0, -0.190, -0.0680))
    mbox(p, "dark", sub(F, q.x, q.y + 0.024, q.z - 0.0030), (0.036, 0.050, 0.0060), 0.002, 1)
    mring(p, "metal", frame(at(F, q.x, q.y + 0.034, q.z - 0.0070), R @ Vector((0, 0, -1))), 0.0110, 0.0026, 18, 6)
    p = model.part("alavanca" + sfx, bone)
    a = Vector((0.0540, -0.176, -0.030))
    rod(p, "metal", at(F, *a), at(F, a.x + 0.020, a.y, a.z), 0.0056, 10)
    ball(p, "dark", at(F, a.x + 0.024, a.y, a.z), 0.0095, 12)


# ---- a mão: luva de campanha com os nós blindados ----
POSES = dict(br.HAND)


def hand_frame(side, pronation=br.PRONATION):
    return limb(WRIST, WRIST - (ELBOW - WRIST), side) @ Matrix.Rotation(math.radians(pronation), 4, "Y") @ Matrix.Scale(HAND, 4)


def phalanx(p, m, length, width, height, last):
    mtube(p, "metal", sub(m, rot=(90, 0, 0)), height * 0.42, width * 1.06, 14)
    c = sub(m, 0, -length / 2, 0)
    mbox(p, "dark", c, (height, length * 0.95, width), 0.0052, 3)
    mbox(p, "trim" if last else "shell", sub(c, height * 0.36, 0.0004, 0), (height * 0.46, length * (0.70 if last else 0.76), width * 0.90), 0.0046, 2)


def hand(model, side, sfx, pose="solta"):
    bone = "mao" + sfx
    rest = br.hand_matrices(hand_frame(side), POSES[pose])
    H = rest["palma"]
    p = model.part("palma" + sfx, bone)
    mtube(p, "metal", sub(H, 0, 0.004, 0), 0.0230, 0.044, 22, bevel=0.003)
    mbox(p, "dark", sub(H, 0, 0.000, 0.030), (0.034, 0.030, 0.026), 0.005, 2)
    lathe(p, "rust", H, [(0.0290, -0.030), (0.0340, -0.018), (0.0390, 0.000), (0.0360, 0.002), (0.0280, -0.014)], 26)
    palm = sub(H, 0, -0.056, 0)
    mbox(p, "dark", palm, (0.040, 0.076, 0.090), 0.013, 3)
    back_ = sub(palm, 0.0170, 0.004, 0)
    mbox(p, "shell", back_, (0.0170, 0.056, 0.080), 0.0072, 3)
    R = back_.to_3x3() @ Vector((1, 0, 0))
    for w in (-0.030, 0.030):
        for v in (-0.018, 0.020):
            bolt(p, at(back_, 0.0080, v, w), R, 0.0046, washer=False)
    mbox(p, "trim", sub(palm, 0.0160, -0.0350, 0), (0.0230, 0.0160, 0.0880), 0.0055, 3)
    for i in range(4):
        ball(p, "metal", at(palm, 0.0270, -0.0350, -0.0318 + i * 0.0212), 0.0092, 10)
    for i, lengths in enumerate(br.DIGITS):
        for k, length in enumerate(lengths):
            phalanx(model.part(f"dedo{i}{k}{sfx}", bone), rest[f"dedo{i}{k}"], length, 0.0200, 0.0200, k == 2)
    p = model.part("polegar0" + sfx, bone)
    base = rest["polegar0"]
    mtube(p, "metal", sub(base, rot=(90, 0, 0)), 0.0140, 0.0230, 18, bevel=0.0015)
    mbox(p, "dark", sub(base, 0, -0.015, 0), (0.0205, 0.034, 0.0235), 0.007, 3)
    for k, length in enumerate(br.THUMB):
        phalanx(model.part(f"polegar{k + 1}{sfx}", bone), rest[f"polegar{k + 1}"], length, 0.0212, 0.0206, k == 1)


def about(q, turn):
    return T(*q) @ turn @ T(*-Vector(q))


def arm_motion(t, side=1, pose="solta", fire=0.0):
    """A transformação do braço direito: {peça: deslocação}, em coordenadas do corpo em repouso."""
    F = fore_frame(side)
    Fi = F.inverted()
    fist, fold = ease(t, 0.00, 0.12), ease(t, 0.13, 0.38)
    kick = 0.030 * fire
    jacket = -JACKET * ease(t, 0.42, 0.58)
    tube = jacket - TUBE * ease(t, 0.52, 0.68)
    out = {
        "porta": F @ about((-0.050, PORT_V - 0.0165, 0), Matrix.Rotation(math.radians(-DOOR * ease(t, 0.28, 0.44)), 4, "Z")) @ Fi,
        "camisa": F @ T(0, jacket, 0) @ Fi,
        "cano": F @ T(0, tube, 0) @ Fi,
        "boca": F @ T(0, -(JACKET + TUBE + MUZZLE) * ease(t, 0.44, 0.78) + kick, 0) @ Fi,
        "alavanca": F @ T(0, 0.052 * (ease(t, 0.84, 0.90) - ease(t, 0.90, 0.96)), 0) @ Fi,
        "mira": F @ about((0, -0.190, -0.0680), Matrix.Rotation(math.radians(88 * ease(t, 0.82, 0.94)), 4, "X")) @ Fi,
    }
    pan = frame((0, -0.112, -0.0720), (0, 0, -1), (0, 1, 0))
    up = 0.010 * (ease(t, 0.72, 0.77) - ease(t, 0.89, 0.94))
    out["tambor"] = F @ pan @ T(0, up, 0) @ Matrix.Rotation(math.radians(135 * ease(t, 0.77, 0.89)), 4, "Y") @ pan.inverted() @ Fi
    for i, (name, (s, _length)) in enumerate(PLATES.items()):
        a = 92 * ease(t, 0.56 + 0.05 * i, 0.80 + 0.05 * i)
        out[name] = F @ about((s * 0.0520, SHIELD_V, 0), Matrix.Rotation(math.radians(-s * a), 4, "Z")) @ Fi
    bend = about(WRIST_HINGE, Matrix.Rotation(math.radians(FOLD * fold), 4, "X"))
    H = F @ bend @ T(0, -LN, 0) @ Matrix.Rotation(math.radians(br.PRONATION * (1 - fist)), 4, "Y") @ Matrix.Scale(HAND / FORE, 4)
    now = br.hand_matrices(H, br.mix_pose(pose, "punho", fist))
    rest = br.hand_matrices(hand_frame(side), POSES["solta"])
    for name in rest:
        out[name] = now[name] @ rest[name].inverted()
    return out


# ======================================================================================
# Pernas: molas de lâminas, polainas e botas de lagarta
# ======================================================================================
THIGH = Body([
    (-0.222, 0, 0, 0.0560, 0.0580, 0.0580), (-0.196, 0, 0, 0.0680, 0.0700, 0.0700), (-0.130, 0, 0, 0.0760, 0.0800, 0.0800),
    (-0.074, 0, 0, 0.0720, 0.0760, 0.0760), (-0.050, 0, 0, 0.0600, 0.0640, 0.0640)], 2.7)
SHIN = Body([
    (-0.232, 0, 0, 0.0600, 0.0600, 0.0620), (-0.200, 0, 0, 0.0580, 0.0570, 0.0620), (-0.130, 0, 0, 0.0610, 0.0600, 0.0720),
    (-0.070, 0, 0, 0.0580, 0.0580, 0.0660), (-0.044, 0, 0, 0.0500, 0.0500, 0.0560)], 2.5)


def thigh(p, side):
    F = limb(HIP, KNEE, side) @ THICK
    ln = (HIP - KNEE).length
    R = F.to_3x3()
    mtube(p, "dark", sub(F @ THICK.inverted(), 0, 0, 0, rot=(0, 0, 90)), 0.0620, 0.090, 32, bevel=0.006)
    mbox(p, "dark", sub(F, 0, -ln / 2, 0), (0.066, ln - 0.050, 0.078), 0.014, 3)
    solid(p, "dark", F, THIGH, lift=-0.0100, nu=30, nv=8)
    for a, b in ((-170, -92), (-88, -14)):          # as duas chapas da frente
        shell(p, "shell", F, THIGH, (a, b), (-0.206, -0.056), 0.0, 0.010, 0.0038, 10, 7)
    for d in (-160, -104, -76, -24):
        for v in (-0.070, -0.192):
            q, n = on_body(F, THIGH, d, v)
            bolt(p, q, n, 0.0058, washer=False)
    shell(p, "trim", F, THIGH, (-8, 184), (-0.200, -0.060), 0.0, 0.009, 0.0034, 18, 5)
    # O feixe de molas, por fora.
    leaf_spring(p, at(F, 0.0700, -0.044, 0.004), at(F, 0.0640, -0.212, 0.004), R @ Vector((1, 0, 0)), 4, 0.036, 0.0066, 0.012)
    if side < 0:
        q, n = on_body(F, THIGH, -52, -0.128)
        patch(p, frame(q, R @ Vector((0, 1, 0)), n) @ Matrix.Rotation(math.radians(11), 4, "Z"), 0.046, 0.054)
    for x in (-0.0520, 0.0520):
        mbox(p, "dark", sub(F, x, -ln + 0.016, 0.002), (0.0150, 0.074, 0.062), 0.0060, 3)


def knee(p, F, side):
    """O joelho: o cubo de roda e a joelheira de lona com a correia."""
    wheel_hub(p, F @ THICK.inverted(), 0.0520, 0.100)
    cap = lambda x, y: Vector((0.0560 * math.sin(math.radians(74 * x)) / math.sin(math.radians(74)), 0.056 * y,
                               -0.030 - 0.044 * math.cos(math.radians(74 * x)) * (1 - 0.40 * abs(y) ** 2.4)))
    oval(p, "trim", F, cap, Vector((0, 0, 0)), round_edge(3.0), 0.014, 0.0050, 40, 6)
    m = frame((F @ Vector((*cap(0, 0), 1))).to_3d(), F.to_3x3() @ Vector((0, 1, 0)), F.to_3x3() @ Vector((0, 0, -1)))
    for a in (45, -45):
        mbox(p, "rust", sub(m, 0, 0, 0.0006, rot=(0, 0, a if side > 0 else a + 30)), (0.044, 0.0100, 0.0040), 0.0010, 1)
    ring_tube(p, "rust", [(F @ Vector((0.0600 * math.cos(math.radians(d)), 0.030, 0.0580 * math.sin(math.radians(d)), 1))).to_3d() for d in range(0, 360, 15)], 0.0056, 6)


def shin(p, side):
    """A canela: chapa e amortecedor de mola na direita; a esquerda é um remendo de campanha."""
    F = limb(KNEE, ANKLE, side) @ THICK
    ln = (KNEE - ANKLE).length
    R = F.to_3x3()
    knee(p, F, side)
    if side > 0:
        solid(p, "dark", F, SHIN, lift=-0.0100, nu=28, nv=8)
        shell(p, "shell", F, SHIN, (-168, -12), (-0.150, -0.048), 0.0, 0.010, 0.0040, 16, 6)
        for d in (-156, -90, -24):
            q, n = on_body(F, SHIN, d, -0.062)
            bolt(p, q, n, 0.0058, washer=False)
        ram(p, at(F, 0, -0.034, 0.072), at(F, 0, -0.176, 0.066), 0.0150, 0.40)
        spring(p, "metal", frame(at(F, 0, -0.104, 0.070), at(F, 0, -0.040, 0.072) - at(F, 0, -0.170, 0.066)), 0.0220, 0.0046, 0.096, 6)
    else:       # o tubo de aço cru, as abraçadeiras, a tala e a ligadura
        mtube(p, "metal", sub(F, 0, -0.116, 0), 0.0300, 0.180, 26)
        for v in (-0.058, -0.144):
            mtube(p, "dark", sub(F, 0, v, 0), 0.0380, 0.018, 26, bevel=0.003)
            bolt(p, at(F, 0, v, -0.0380), R @ Vector((0, 0, -1)), 0.0076)
        for u in (-0.036, 0.036):
            mbox(p, "rust", sub(F, u, -0.100, -0.006), (0.0110, 0.120, 0.030), 0.003, 1)
        for k in range(4):
            ring_tube(p, "trim", [(F @ Vector((0.0440 * math.cos(math.radians(d)), -0.078 - 0.0130 * k + 0.0100 * math.cos(math.radians(d + 40)), 0.0400 * math.sin(math.radians(d)), 1))).to_3d()
                                  for d in range(0, 360, 18)], 0.0080, 7)
        ram(p, at(F, 0, -0.034, 0.066), at(F, 0, -0.180, 0.058), 0.0170, 0.46)
    # A polaina de lona, com as correias e as fivelas por fora.
    for a, b in ((-178, -2), (2, 178)):
        shell(p, "trim", F, SHIN, (a, b), (-0.228, -0.154), 0.0040, 0.009, 0.0036, 18, 5)
    for v in (-0.168, -0.192, -0.216):
        ring_tube(p, "rust", [(F @ Vector((*(SHIN.point(d, v, 0.0062)), 1))).to_3d() for d in range(0, 360, 15)], 0.0042, 6)
        q, n = on_body(F, SHIN, -20, v, 0.0090)
        mbox(p, "metal", frame(q, R @ Vector((0, 1, 0)), n), (0.0140, 0.0130, 0.0040), 0.001, 1)
    mtube(p, "dark", sub(F, 0, -ln + 0.022, 0), 0.0360, 0.040, 26, bevel=0.003)


BOOT = tuple((w * 1.11, a * 1.32, h * 1.08) for w, a, h in br.BOOT)
G = -ANKLE.y
SOLE_V = G + 0.036
TOE_HINGE = (G + 0.044, -0.1120)
BOOT_NAMES = ("BOOT", "G", "SOLE_V", "TOE_HINGE")


@contextmanager
def boots():
    saved = {n: getattr(br, n) for n in BOOT_NAMES}
    for n in BOOT_NAMES:
        setattr(br, n, globals()[n])
    try:
        yield
    finally:
        for n, v in saved.items():
            setattr(br, n, v)


def pads(p, F, w0, w1, width=0.206):
    """As sapatas de lagarta por baixo da bota, entre `w0` e `w1`: a chapa, a garra e o pino."""
    n = max(1, int(round((w1 - w0) / 0.050)))
    step = (w1 - w0) / n
    for i in range(n):
        w = w0 + step * (i + 0.5)
        mbox(p, "dark", sub(F, 0, G + 0.0230, w), (width, 0.0240, step * 0.90), 0.005, 2)
        mbox(p, "metal", sub(F, 0, G + 0.0060, w), (width * 0.95, 0.0120, 0.0150), 0.002, 1)
        for s in (-1, 1):
            mbox(p, "metal", sub(F, s * (width / 2 - 0.008), G + 0.0330, w), (0.0140, 0.0160, step * 0.56), 0.003, 1)


def foot(p, side):
    with boots():
        F = bn.foot_frame(side, LEG)
        hv, hw = TOE_HINGE
        end = BOOT[-1][0]
        pads(p, F, hw + 0.004, end + 0.006)
        bn.hull(p, "dark", F, [br.boot(d, w, -0.010) for w in (hw + 0.012, -0.034, 0.0, 0.034, 0.070) for d in (2, 40, 90, 140, 178)])
        br.boot_part(p, "dark", F, hw + 0.003, -0.0280, 0.0, 0.012, 0.0040, nv=7)
        br.boot_part(p, "dark", F, 0.0240, end - 0.0002, 0.0, 0.012, 0.0040, nv=10)
        skin(p, "shell", F, lambda s, t: br.boot(lerp(4, 176, s), lerp(0.0500, end - 0.0010, t), 0.0035), Vector((0, SOLE_V, 0.07)), 0.010, 0.0035, 18, 6)
        for w in (hw + 0.018, hw + 0.042, hw + 0.066):       # os atacadores
            hose(p, [(F @ Vector((*br.boot(d, w, 0.0030), 1))).to_3d() for d in (58, 80, 100, 122)], 0.0042, "trim", 7)
        mbox(p, "dark", sub(F, 0, -0.018, 0), (0.088, 0.066, 0.046), 0.012, 3)
        wheel_hub(p, F, 0.0400, 0.116)


def toe(p, side):
    with boots():
        F = bn.foot_frame(side, LEG)
        hv, hw = TOE_HINGE
        tip = BOOT[0][0]
        pads(p, F, tip - 0.004, hw - 0.004)
        cap = lambda s, t: br.boot(lerp(1, 179, s), lerp(tip + 0.0002, -0.1690, t), 0.0040) - Vector((0, 0.007 * math.exp(-((s - 0.62) / 0.12) ** 2 - ((t - 0.55) / 0.2) ** 2), 0))
        skin(p, "metal", F, cap, Vector((0, SOLE_V, -0.190)), 0.012, 0.0040, 26, 9)
        rear = lambda s, t: br.boot(lerp(1, 179, s), lerp(-0.1675, hw - 0.0030, t))
        skin(p, "dark", F, rear, Vector((0, SOLE_V, -0.13)), 0.012, 0.0036, 22, 5)
        for d in (30, 90, 150):
            q = br.boot(d, -0.1770, 0.0040)
            bolt(p, (F @ Vector((*q, 1))).to_3d(), F.to_3x3() @ (br.boot(d, -0.1770, 0.015) - q).normalized(), 0.0062, washer=False)
        mtube(p, "metal", sub(F, 0, hv, hw, rot=(0, 0, 90)), 0.0085, 0.204, 14)


# ======================================================================================
# O modelo inteiro
# ======================================================================================
def pods(model):
    m = T(*POD)
    for name, build, at_, *more in (("casulo", pod, m), ("misseis", missiles, m), ("casulo2", pod, rear_frame(), "40"), ("misseis2", missiles, rear_frame())):
        build(Through(model.part(name + ".R", "peito"), BODY), at_, *more)


def build_body(model, face_role="face"):
    head(Through(model.part("cabeca", "cabeca"), BODY), face_role)
    neck(Through(model.part("pescoco", "pescoco"), BODY))
    torso(Through(model.part("peito", "peito"), BODY))
    back(Through(model.part("costas", "peito"), BODY))
    waist(Through(model.part("cintura", "bacia"), BASE))
    pelvis(Through(model.part("bacia", "bacia"), BASE))
    pods(model)
    for side, sfx in ((1, ".R"), (-1, ".L")):
        shoulder(Through(model.part("ombro" + sfx, "peito"), BODY), side)
        upper_arm(model.part("braco" + sfx, "braco" + sfx), side)
        forearm(model, side, sfx)
        gun_parts(model, side, sfx)
        hand(model, side, sfx)
        thigh(model.part("coxa" + sfx, "coxa" + sfx), side)
        shin(model.part("canela" + sfx, "canela" + sfx), side)
        foot(model.part("pe" + sfx, "pe" + sfx), side)
        toe(model.part("dedos" + sfx, "dedos" + sfx), side)


def bones():
    out = [
        ("bacia", None, Vector((0, 0.600, 0.010)), Vector((0, 0.730, 0.014))),
        ("peito", "bacia", Vector((0, 0.730, 0.014)), Vector((0, 1.340, -0.034))),
        ("pescoco", "peito", Vector((0, 1.340, -0.034)), Vector((0, 1.386, -0.050))),
        ("cabeca", "pescoco", Vector((0, 1.386, -0.050)), Vector((0, 1.670, -0.067))),
    ]
    for side, sfx in ((1, ".R"), (-1, ".L")):
        sh, el, wr = mirror(SHOULDER, side), mirror(ELBOW, side), mirror(WRIST, side)
        hp, kn, an = mirror(HIP, side), mirror(KNEE, side), mirror(ANKLE, side)
        fm = bn.foot_frame(side, LEG)
        hinge = at(fm, 0, *TOE_HINGE)
        out += [("braco" + sfx, "peito", sh, el), ("antebraco" + sfx, "braco" + sfx, el, wr),
                ("mao" + sfx, "antebraco" + sfx, wr, wr + (wr - el).normalized() * 0.16),
                ("coxa" + sfx, "bacia", hp, kn), ("canela" + sfx, "coxa" + sfx, kn, an),
                ("pe" + sfx, "canela" + sfx, an, hinge), ("dedos" + sfx, "pe" + sfx, hinge, at(fm, 0, G + 0.05, -0.215))]
    return out


def casulo(outdir, *times):
    """A ultimate vista de lado: o segundo casulo a subir das costas e a deitar-se por cima do ombro."""
    out = cena.folder(outdir)
    objs, _arm, _mats = cena.scene(sys.modules[__name__])
    cam = br.stage(520, 520, 50, floor=False)
    for t in [float(x) for x in times] or [0.0, 0.25, 0.45, 0.65, 1.0]:
        br.apply_motion(objs, pod_motion(t))
        bn.aim(cam, (0.22, 1.42, 0.04), (0.80, 0.22, -0.62), dist=3.8)
        bn.shot(out / f"casulo-{int(round(t * 100)):03d}.png")


ARM_PIECES = ("antebraco", "porta", "camisa", "cano", "boca", "escudo", "tambor", "mira", "alavanca", "palma", "dedo", "polegar")
CLOSE_UPS = (
    ("cara", (0.0, 1.500, -0.10), (-0.30, 0.06, -0.95), 2.10), ("peito", (0.0, 1.110, 0.0), (-0.42, 0.12, -0.90), 2.90),
    ("ancas", (0.0, 0.700, 0.0), (-0.62, 0.10, -0.78), 2.20), ("costas", (0.0, 1.120, 0.20), (0.50, 0.20, 0.85), 3.00),
    ("braco", (0.420, 0.850, 0.0), (0.70, 0.10, -0.70), 2.10), ("perna", (-0.165, 0.330, 0.0), (-0.72, 0.10, -0.70), 2.20),
)
COMMANDS = {"casulo": casulo}

if __name__ == "__main__":
    cena.run(sys.modules[__name__])
