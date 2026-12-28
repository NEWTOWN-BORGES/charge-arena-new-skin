"""Os objetos que os robôs usam na LUTA, com o acabamento dos modelos deles: o barril, o arpéu e a âncora do GANCHO, a bigorna do
BIGORNA, os mísseis do SALVO, a sucata do MAGNUS, as luas e os meteoros da ÓRBITA, as kunais do FAÍSCA, o chão partido ...

    python3 tools/blender/luta_pecas.py                  (--sem-luz salta a sombra cozida)
    python3 tools/blender/luta_pecas.py barril missil    (só esses, para ver)

Escreve art/fight/pecas.glb: uma malha por objeto, para o sombreador dos robôs (shaders/robot_paint.gdshader):
    COLOR      a tinta (linear) e o acabamento em A
    TEXCOORD_0 (papel da cor do robô, quanto escurece): 0 = cor própria; 1 casca, 2 friso, 3 chassis, 4 metal, 5 luz (fight_props.gd)
    TEXCOORD_1 (sombra de contacto, 1)
"""
import math
import sys
import time

import numpy as np

from luta_kit import (I, NOSE, TAU, Matrix, Path, Piece, Vector, at, ball_mesh, bake, blob, bn, cells, circle, crag, curve, drag, frame, lathe, loft, mbox, mring, mtube,
                      noise, nut, outwards, prism, quads, rect, ring_of, rivet, rope, split, sub, unit, write)
import mech_kit as mk

OUT = Path(__file__).resolve().parents[2] / "art" / "fight" / "pecas.glb"


def T(x, y, z):
    return Matrix.Translation((x, y, z))


# ======================================================================================
# GANCHO
# ======================================================================================
def caveira(p, m, r):
    """Caveira e tíbias em relevo num medalhão (Y local a sair da face, Z local para cima)."""
    lathe(p, "iron", m, [(r * 1.02, -0.02 * r), (r * 1.02, 0.10 * r), (r * 0.94, 0.16 * r), (0.0, 0.17 * r)], 30)
    mring(p, "brass", sub(m, 0, 0.13 * r, 0), r * 0.98, r * 0.075, 34, 6)
    for k in range(8):
        a = k / 8 * TAU + 0.39
        rivet(p, "brass", at(m, math.cos(a) * r * 0.84, 0.15 * r, math.sin(a) * r * 0.84), at(m, 0, 1, 0) - at(m), r * 0.05, 6)
    for s in (-1, 1):       # as tíbias cruzadas
        b = sub(m, 0, 0.22 * r, -0.16 * r, rot=(0, 32 * s, 0))
        mk.capsule(p, "bone", sub(b, 0, 0, 0, rot=(0, 0, 90)), r * 0.062, r * 1.34, 8)
        for e in (-1, 1):
            for q in (-1, 1):
                blob(p, "bone", at(b, e * r * 0.66, 0, q * r * 0.06), (r * 0.075,) * 3, detail=8)
    dome = [(math.cos(a) * r * 0.40, math.sin(a) * r * 0.40) for a in np.linspace(0, TAU, 19)[:-1]]
    rings = [[at(m, u * k, 0.20 * r + h * r, v * k * 0.94 + 0.12 * r) for u, v in dome] for k, h in ((1.0, 0.0), (0.98, 0.14), (0.82, 0.27), (0.50, 0.35), (0.12, 0.38))]
    loft(p, "bone", [[tuple(q) for q in g] for g in rings])
    mbox(p, "bone", sub(m, 0, 0.29 * r, -0.30 * r), (r * 0.46, r * 0.24, r * 0.24), r * 0.05, 2)
    for s in (-1, 1):
        mtube(p, "black", sub(m, s * 0.165 * r, 0.52 * r, 0.10 * r, rot=(-6, 0, -9 * s)), r * 0.118, r * 0.10, 12)
        rivet(p, "ember", at(m, s * 0.165 * r, 0.565 * r, 0.10 * r), at(m, 0, 1, 0) - at(m), r * 0.045, 8)
    prism(p, "black", sub(m, 0, 0.555 * r, -0.10 * r, rot=(-90, 0, 0)), [(-0.05 * r, -0.05 * r), (0.05 * r, -0.05 * r), (0, 0.06 * r)], r * 0.05)
    for k in range(4):
        mbox(p, "black", sub(m, (k - 1.5) * 0.105 * r, 0.40 * r, -0.33 * r), (r * 0.018, r * 0.04, r * 0.15), 0.0, 1)


def barril():
    """O barril de pólvora: aduelas de carvalho, arcos rebitados, corda, caveira de latão e o rastilho aceso."""
    p = Piece("barril", 5, 0.70, metal="iron2", dark="iron")
    H, R0, R1, many = 0.37, 0.235, 0.300, 16
    rad = lambda y: R0 + (R1 - R0) * (1 - (y / H) ** 2)
    prof = [(-H * 0.84, -0.034), (-H, -0.031), (-H, -0.006)] + [(y, 0.0) for y in np.linspace(-H + 0.007, H - 0.007, 11)] + [(H, -0.006), (H, -0.031), (H * 0.84, -0.034)]
    lap, drop = np.array([0, 0.05, 0.30, 0.70, 0.95, 1.0]), np.array([0.010, 0.0012, -0.001, -0.001, 0.0012, 0.010])
    for k in range(many):
        a = k / many * TAU + (TAU / many) * (0.008 + 0.984 * lap)
        G = np.array([[(math.cos(b) * (rad(y) + off - d), y, math.sin(b) * (rad(y) + off - d)) for b, d in zip(a, drop)] for y, off in prof])
        F = quads(len(prof), 6)
        V = G.reshape(-1, 3)
        fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        if (fn * V[F].mean(1) * [1, 0, 1]).sum() < 0:
            F = F[:, ::-1]
        ends = (np.tile(np.arange(len(prof) - 1).repeat(5), 2) % (len(prof) - 2) < 2).astype(int)
        p.tone = p.dice.uniform(0.88, 1.14)
        p.solid(["oak%d" % p.dice.integers(1, 5), "grain"], V, F, pick=ends)
    for s in (-1, 1):       # os tampos, de cinco tábuas
        r = rad(H * 0.88) - 0.030
        xs = np.linspace(-r, r, 6)
        for a, b in zip(xs, xs[1:]):
            q = np.linspace(a + 0.002, b - 0.002, 6)
            h = np.sqrt(np.maximum(r * r - q * q, 1e-6))
            p.tone = p.dice.uniform(0.86, 1.12)
            prism(p, "oak%d" % p.dice.integers(1, 5), sub(I, 0, s * H * 0.86, 0, rot=(90, 0, 0)), list(zip(q, h)) + list(zip(q[::-1], -h[::-1])), 0.030, 0.003)
    p.tone = 1.0
    for a, b, role in ((-0.335, -0.272, "brass"), (-0.172, -0.118, "iron2"), (0.118, 0.172, "iron2"), (0.272, 0.335, "brass")):
        lathe(p, role, I, [(rad(a) - 0.002, a), (rad(a) + 0.012, a + 0.004), (rad((a + b) / 2) + 0.0135, (a + b) / 2), (rad(b) + 0.012, b - 0.004), (rad(b) - 0.002, b)], 44)
        y = (a + b) / 2
        for w in (0.55, 0.66, 0.55 + math.pi, 0.66 + math.pi) if role == "brass" else np.arange(10) / 10 * TAU + 0.2:
            n = Vector((math.cos(w), 0, math.sin(w)))
            rivet(p, "bright" if role == "brass" else "brass", n * (rad(y) + 0.012) + Vector((0, y, 0)), n, 0.0085, 7)
    w = np.linspace(0, 2 * TAU, 90)
    rope(p, np.stack([np.cos(w) * (rad(0.215) + 0.013), 0.205 + 0.026 * w / TAU, np.sin(w) * (rad(0.215) + 0.013)], 1), 0.0135, sides=5)
    knot = Vector((rad(0.21) + 0.022, 0.218, 0.0))
    blob(p, "rope1", knot, (0.022, 0.026, 0.028), detail=10)
    for s in (-1, 1):
        rope(p, curve([knot, knot + Vector((0.016, -0.03, 0.03 * s)), knot + Vector((0.002, -0.09, 0.045 * s)), knot + Vector((-0.004, -0.135, 0.040 * s))], 12), 0.010, sides=4)
    for s in (-1, 1):
        caveira(p, frame((0, 0, s * (R1 - 0.012)), (0, 0, s), front=(0, 1, 0)), 0.098)
    lathe(p, "brass", T(0, H * 0.88, 0), [(0.050, 0.0), (0.050, 0.020), (0.044, 0.028), (0.026, 0.030), (0.024, 0.046), (0.0, 0.047)], 20)
    rope(p, curve([(0, 0.36, 0), (0.004, 0.42, 0.004), (0.035, 0.475, 0.016), (0.030, 0.53, 0.040)], 16), 0.0115, ("rope2", "leather", "rope2"), 4)
    blob(p, "white_hot", (0.030, 0.535, 0.041), (0.017, 0.021, 0.017), detail=10)
    blob(p, "ember", (0.031, 0.520, 0.037), (0.021, 0.016, 0.021), detail=10)
    return p


def corda():
    """Um palmo de corda, para repetir ao longo do cabo do arpéu (0,16 m, sem emenda à vista)."""
    p = Piece("corda", 6, 0.16)
    rope(p, np.stack([np.zeros(9), np.zeros(9), np.linspace(-0.081, 0.081, 9)], 1), 0.026, sides=6, pitch=0.162 / 0.026)
    return p


def elo():
    """Um elo de amarra, com a travessa (0,133 m de elo a elo)."""
    p = Piece("elo", 7, 0.16)
    a = np.linspace(0, TAU, 27)[:-1]
    c, s = np.cos(a), np.sin(a)
    drag(p, "iron2", np.stack([0.046 * s, np.zeros(26), 0.036 * np.sign(c) * np.minimum(np.abs(c) * 6, 1) + 0.046 * c], 1), circle(8, 0.0165), closed=True)
    mtube(p, "iron", sub(I, 0, 0, 0, rot=(0, 0, 90)), 0.0105, 0.078, 8, bevel=0.0)
    blob(p, "iron2", (0, 0, 0), (0.017, 0.014, 0.017), detail=8)
    return p


def arpeu():
    """O arpéu de abordagem: haste de aço com corda enrolada, quatro garras farpadas, ponta e olhal."""
    p = Piece("arpeu", 8, 0.75, metal="steel", dark="iron")
    m = NOSE
    lathe(p, "steel", m, [(0.0, -0.315), (0.016, -0.310), (0.021, -0.285), (0.021, -0.02), (0.030, 0.05), (0.034, 0.10)], 16)
    for y, r, h in ((-0.268, 0.033, 0.030), (-0.055, 0.036, 0.034), (0.030, 0.043, 0.040)):
        lathe(p, "brass", m, [(r * 0.7, y - h / 2), (r, y - h * 0.36), (r, y + h * 0.36), (r * 0.7, y + h / 2)], 18)
        mring(p, "brass", sub(m, 0, y, 0), r * 1.02, r * 0.14, 18, 5)
    w = np.linspace(0, 9 * TAU, 150)
    path = np.stack([np.cos(w) * 0.029, -0.246 + 0.166 * w / w[-1], np.sin(w) * 0.029], 1)
    drag(p, "rope1", [tuple(at(m, *q)) for q in path], circle(5, 0.0098), sharp=80)
    mring(p, "steel", sub(m, 0, -0.350, 0, rot=(90, 0, 0)), 0.040, 0.0115, 22, 8)
    lathe(p, "iron2", m, [(0.030, 0.075), (0.060, 0.090), (0.068, 0.125), (0.060, 0.165), (0.036, 0.182)], 20)
    lathe(p, "bright", sub(m, 0, 0, 0, rot=(0, 45, 0)), [(0.030, 0.178), (0.040, 0.205), (0.0, 0.385)], 4)
    lathe(p, "brass", m, [(0.036, 0.168), (0.044, 0.176), (0.044, 0.192), (0.034, 0.198)], 18)
    for k in range(4):
        q = sub(m, 0, 0, 0, rot=(0, 90 * k, 0))
        mbox(p, "iron", sub(q, 0.062, 0.128, 0), (0.044, 0.058, 0.050), 0.008, 2)
        for s in (-1, 1):
            nut(p, "brass", at(q, 0.066, 0.128, s * 0.025), at(q, 0, 0, s) - at(q), 0.013)
        way = curve([(0.060, 0.128, 0), (0.135, 0.158, 0), (0.212, 0.118, 0), (0.256, 0.028, 0), (0.268, -0.062, 0)], 18)
        size = np.interp(np.linspace(0, 1, 18), [0, 0.5, 0.85, 1], [1.0, 0.92, 0.72, 0.30])
        drag(p, "steel", [tuple(at(q, *v)) for v in way], rect(0.036, 0.030, 0.009), size, front=tuple(at(q, 1, 0, 0)))
        lathe(p, "brass", frame(at(q, *way[8]), at(q, *way[9]) - at(q, *way[8])), [(0.017, -0.012), (0.0235, -0.009), (0.0235, 0.009), (0.017, 0.012)], 12)
        tip = frame(at(q, 0.262, -0.010, 0), at(q, 0.008, -0.10, 0) - at(q), front=at(q, 1, 0, 0))
        prism(p, "bright", tip, [(0, 0.115), (0.044, 0.022), (0.020, -0.034), (-0.020, -0.034), (-0.044, 0.022)], 0.013, 0.004)
    return p


def ancora():
    """A âncora do SAQUE: haste forjada, braços com unhas de pá, cepo de carvalho com cintas e o arganéu."""
    p = Piece("ancora", 9, 1.6, metal="iron2", dark="iron")
    m = NOSE
    ys = np.linspace(-0.66, 0.60, 14)
    drag(p, "iron2", [tuple(at(m, 0, y, 0)) for y in ys], rect(0.13, 0.105, 0.026), np.interp(ys, [-0.66, 0.60], [0.86, 1.32]))
    for y, k in ((-0.30, 1.0), (0.05, 1.12), (0.36, 1.24)):
        drag(p, "brass", [tuple(at(m, 0, y + d, 0)) for d in (-0.036, -0.030, 0.030, 0.036)], rect(0.150, 0.125, 0.03), np.array([0.92, 1, 1, 0.92]) * k)
        for s in (-1, 1):
            for w in (-1, 1):
                rivet(p, "bright", at(m, s * 0.076 * k * 0.98, y, w * 0.026), at(m, s, 0, 0) - at(m), 0.012, 7)
    way = np.array([(0.0, 0.665), (0.17, 0.640), (0.335, 0.525), (0.445, 0.345), (0.492, 0.145)])
    full = np.r_[way[::-1] * [-1, 1], way[1:]]
    line = curve([(x, y, 0) for x, y in full], 41)
    size = np.interp(np.abs(np.linspace(-1, 1, 41)), [0, 0.6, 1], [1.30, 0.94, 0.52])
    drag(p, "iron2", [tuple(at(m, *v)) for v in line], rect(0.135, 0.105, 0.028), size, front=(0, 0, -1.0))
    bn.hull(p, "iron2", m, [(-0.13, 0.60, -0.055), (0.13, 0.60, -0.055), (-0.13, 0.60, 0.055), (0.13, 0.60, 0.055), (0, 0.835, 0), (-0.08, 0.735, -0.05), (0.08, 0.735, -0.05), (-0.08, 0.735, 0.05), (0.08, 0.735, 0.05)])
    for w in (-1, 1):       # o medalhão da coroa
        f = frame(at(m, 0, 0.60, w * 0.066), at(m, 0, 0, w) - at(m), front=(0, 1, 0))
        lathe(p, "brass", f, [(0.088, -0.02), (0.088, 0.012), (0.078, 0.020), (0.060, 0.020), (0.056, 0.013), (0.0, 0.013)], 26)
        prism(p, "brass", sub(f, 0, 0.018, 0, rot=(-90, 0, 0)), [(math.cos(a) * r, math.sin(a) * r) for a, r in ((k / 10 * TAU + math.pi / 2, 0.050 if k % 2 == 0 else 0.022) for k in range(10))], 0.014, 0.003)
    for s in (-1, 1):       # as unhas: a pá, a nervura e os rebites
        base, tip = at(m, s * 0.492, 0.225, 0), at(m, s * 0.505, 0.040, 0)
        f = frame(base, tip - base, front=at(m, -s, 0, 0))
        prism(p, "iron2", sub(f, 0, 0, 0.040), [(0, 0.250), (0.075, 0.170), (0.135, 0.030), (0.120, -0.100), (0.055, -0.150), (-0.055, -0.150), (-0.120, -0.100), (-0.135, 0.030), (-0.075, 0.170)], 0.034, 0.010)
        prism(p, "steel", sub(f, 0, 0.010, 0.062), [(0, 0.170), (0.045, 0.110), (0.082, 0.015), (0.070, -0.080), (-0.070, -0.080), (-0.082, 0.015), (-0.045, 0.110)], 0.014, 0.005)
        for u, v in ((0.095, 0.035), (-0.095, 0.035), (0.085, -0.075), (-0.085, -0.075), (0, 0.200)):
            rivet(p, "brass", at(f, u, v, 0.057), at(f, 0, 0, 1) - at(f), 0.0135, 7)
    for w in (-1, 1):       # o cepo, de carvalho, atravessado aos braços
        zs = np.array([0.02, 0.05, 0.30, 0.46, 0.50, 0.52]) * w
        p.tone = 1.0 + 0.08 * w
        drag(p, "oak2", [tuple(at(m, 0, -0.50, z)) for z in zs], rect(0.150, 0.150, 0.030), np.array([1.0, 1.0, 0.84, 0.70, 0.66, 0.58]), front=(1, 0, 0))
        p.tone = 1.0
        for z, k in ((0.115, 0.98), (0.265, 0.88), (0.420, 0.75)):
            drag(p, "iron2", [tuple(at(m, 0, -0.50, w * (z + d))) for d in (-0.026, -0.020, 0.020, 0.026)], rect(0.170, 0.170, 0.036), np.array([0.92, 1, 1, 0.92]) * k, front=(1, 0, 0))
        blob(p, "brass", at(m, 0, -0.50, w * 0.545), (0.050, 0.050, 0.050), detail=16)
        mring(p, "brass", frame(at(m, 0, -0.50, w * 0.512), at(m, 0, 0, w) - at(m)), 0.046, 0.012, 18, 6)
    mring(p, "steel", sub(m, 0, -0.765, 0, rot=(90, 0, 0)), 0.100, 0.022, 30, 9)
    mtube(p, "bright", sub(m, 0, -0.655, 0, rot=(0, 0, 90)), 0.022, 0.21, 12, bevel=0.004)
    for s in (-1, 1):
        nut(p, "brass", at(m, s * 0.072, -0.655, 0), at(m, s, 0, 0) - at(m), 0.032)
    w = np.linspace(0, 5 * TAU, 80)
    rope(p, [tuple(at(m, math.cos(a) * 0.082, -0.435 + 0.085 * a / w[-1], math.sin(a) * 0.070)) for a in w], 0.0125, sides=4)
    return p


# ======================================================================================
# BIGORNA
# ======================================================================================
def bigorna():
    """A bigorna gigante: corpo forjado, mesa de aço polido, corno, espiga, cintas amarelas, dez toneladas e as correntes partidas."""
    p = Piece("bigorna", 11, 4.4, metal="steel", dark="iron")
    p.fine = 0.07
    prof = [(0.00, 1.62, 1.06, 7), (0.05, 1.70, 1.14, 7), (0.36, 1.70, 1.14, 7), (0.43, 1.62, 1.07, 7), (0.47, 1.52, 0.99, 6), (0.62, 1.22, 0.84, 4.6), (0.85, 0.99, 0.70, 3.8), (1.15, 0.88, 0.62, 3.4),
            (1.45, 0.93, 0.64, 3.6), (1.70, 1.14, 0.73, 4.4), (1.92, 1.52, 0.84, 5.5), (2.08, 1.92, 0.92, 7), (2.16, 2.02, 0.95, 9)]
    q = np.array(prof)
    ys = np.concatenate([[0.0, 0.05, 0.36, 0.43, 0.47], np.linspace(0.52, 2.08, 24), [2.16]])
    rings = []
    for y in ys:
        a, b, n = (np.interp(y, q[:, 0], q[:, k]) for k in (1, 2, 3))
        g = ring_of(a, b, n, 72)
        if y < 0.5:         # os quatro pés: os lados metidos para dentro a meio
            g[:, 1] *= 1 - 0.15 * np.clip(1 - np.abs(g[:, 0]) / (a * 0.62), 0, 1) ** 0.7
            g[:, 0] *= 1 - 0.07 * np.clip(1 - np.abs(g[:, 1]) / (b * 0.55), 0, 1) ** 0.7
        rings.append(np.c_[g[:, 0], np.full(72, y), g[:, 1]])
    loft(p, "iron2", rings, sharp=28)
    body = lambda y: tuple(np.interp(y, q[:, 0], q[:, k]) for k in (1, 2, 3))
    # A cabeça: a mesa, o degrau, a espiga adelgaçada por baixo.
    side = lambda x, lo, hi, w, c: [(x, lo + c, -w), (x, lo, -w + c), (x, lo, w - c), (x, lo + c, w), (x, hi - c, w), (x, hi, w - c), (x, hi, -w + c), (x, hi - c, -w)]
    loft(p, "iron2", [side(x, lo, 3.02, w, 0.07) for x, lo, w in ((-2.05, 2.18, 0.86), (-2.00, 2.13, 0.92), (1.10, 2.13, 0.94), (1.70, 2.26, 0.94), (2.40, 2.56, 0.92), (2.47, 2.62, 0.87))], sharp=30)
    mbox(p, "steel", T(0.44, 3.10, 0), (4.08, 0.20, 1.94), 0.055, 3)
    mbox(p, "bright", T(0.44, 3.205, 0), (3.90, 0.030, 1.76), 0.012, 1)
    mbox(p, "steel", T(-1.86, 3.045, 0), (0.46, 0.12, 1.78), 0.035, 2)
    # O corno, a subir para a ponta.
    ts = np.linspace(0, 1, 26)
    horn = []
    for t in ts:
        r = max((1 - t ** 1.9) ** 0.72, 0.035)
        cy, hy, hz = 2.60 + 0.30 * t ** 1.4, 0.445 * r, 0.84 * r
        g = ring_of(hz, hy, 2.0 + 3.0 * (1 - t) ** 4, 36)
        horn.append(np.c_[np.full(36, -2.02 - 2.42 * t), cy + g[:, 1], g[:, 0]])
    loft(p, "steel", horn)
    for t in (0.05, 0.34):  # duas cintas no corno
        r = (1 - t ** 1.9) ** 0.72
        g = ring_of(0.84 * r + 0.035, 0.445 * r + 0.035, 2.0 + 3.0 * (1 - t) ** 4, 36)
        loft(p, "gold", [np.c_[np.full(36, -2.02 - 2.42 * t + d), 2.60 + 0.30 * t ** 1.4 + g[:, 1] * k, g[:, 0] * k] for d, k in ((-0.09, 0.90), (-0.075, 1.0), (0.075, 1.0), (0.09, 0.93))])
    # Os buracos da mesa.
    mbox(p, "black", T(2.02, 3.223, 0.0), (0.34, 0.016, 0.34), 0.0, 1)
    for a, b, c, d in ((2.02, 0.20, 0.44, 0.06), (2.02, -0.20, 0.44, 0.06), (2.22, 0.0, 0.06, 0.46), (1.82, 0.0, 0.06, 0.46)):
        mbox(p, "steel", T(a, 3.225, b), (c, 0.030, d), 0.008, 1)
    mtube(p, "black", T(1.42, 3.222, 0.48), 0.105, 0.016, 20)
    mring(p, "steel", T(1.42, 3.226, 0.48), 0.120, 0.022, 24, 6)
    # A cinta da cintura, com porcas.
    band = []
    for y, off in ((0.86, 0.01), (0.88, 0.07), (1.32, 0.07), (1.34, 0.01)):
        a, b, n = body(y)
        g = ring_of(a + off, b + off, n, 56)
        band.append(np.c_[g[:, 0], np.full(56, y), g[:, 1]])
    loft(p, "gold", band, caps=False)
    a, b, n = body(1.10)
    for k in range(14):
        w = k / 14 * TAU + 0.224
        g = ring_of(a + 0.07, b + 0.07, n, 1, w)[0]
        e = ring_of(a + 0.07, b + 0.07, n, 1, w + 0.02)[0] - g
        nut(p, "steel", (g[0], 1.10, g[1]), (e[1], 0, -e[0]) if e[1] * g[0] - e[0] * g[1] > 0 else (-e[1], 0, e[0]), 0.062)
    for s in (-1, 1):
        # A chapa do peso e as riscas de aviso no pé.
        f = frame((0.0, 1.66, s * 0.70), (0, -0.34, s), front=(0, 1, 0))
        mbox(p, "gold", sub(f, 0, 0.055, 0.02), (1.28, 0.09, 0.50), 0.030, 2)
        mbox(p, "iron", sub(f, 0, 0.098, 0.02), (1.14, 0.016, 0.36), 0.006, 1)
        for u in (-0.585, 0.585):
            for v in (-0.17, 0.21):
                nut(p, "bright", at(f, u, 0.100, v), at(f, 0, 1, 0) - at(f), 0.030)
        letra(p, "gold", at(f, 0, 0.104, 0.02), at(f, 0, 1, 0) - at(f), (0, 1, 0), "10T", 0.25, 0.022)
        for k in range(9):
            x = -1.30 + k * 0.29
            z = 1.146 * (1 - 0.15 * max(0, 1 - abs(x + 0.14) / 1.05) ** 0.7)
            prism(p, "gold" if k % 2 == 0 else "black", frame((x + 0.14, 0.205, s * (z - 0.012)), (0, 1, 0), front=(0, 0, s)), [(-0.155 * s, -0.115), (0.075 * s, -0.115), (0.155 * s, 0.115), (-0.075 * s, 0.115)], 0.050, 0.006)
        # As fendas da fornalha: ainda vem quente.
        for x in (-0.34, 0.0, 0.34):
            mbox(p, "iron", T(x, 0.675, s * 0.795), (0.15, 0.20, 0.16), 0.025, 2)
            mbox(p, "ember", T(x, 0.675, s * 0.868), (0.085, 0.135, 0.022), 0.01, 1)
    for x in (-1.42, 1.42):
        for z in (-0.90, 0.90):
            nut(p, "steel", (x, 0.43, z), (0, 1, 0), 0.105)
    for x in (-1.20, 1.10):  # os olhais e as correntes de grua, partidas
        mbox(p, "gold", T(x, 3.245, 0), (0.46, 0.05, 0.40), 0.016, 2)
        for u in (-0.17, 0.17):
            nut(p, "steel", (x + u, 3.27, 0.13), (0, 1, 0), 0.040)
            nut(p, "steel", (x + u, 3.27, -0.13), (0, 1, 0), 0.040)
        a = np.linspace(0, math.pi, 15)
        drag(p, "steel", np.stack([x + 0.15 * np.cos(a), 3.26 + 0.24 * np.sin(a), 0 * a], 1), circle(9, 0.045))
        for k in range(5 if x < 0 else 4):
            t = np.linspace(0, TAU, 21)[:-1]
            c, s = np.cos(t), np.sin(t)
            link = np.stack([0.095 * s, 0.075 * np.sign(c) * np.minimum(np.abs(c) * 6, 1) + 0.095 * c, 0 * t], 1)
            where = T(x + 0.10 * math.sin(k * 0.8 + x), 3.56 + k * 0.245, 0.09 * math.sin(k * 0.6)) @ Matrix.Rotation(math.radians(90 * (k % 2) + 90), 4, "Y") @ Matrix.Rotation(0.16 * math.sin(k * 1.9), 4, "Z")
            drag(p, "iron2", link, circle(7, 0.036), closed=True, m=where)
    return p


LETRAS = {"0": [[(0, 0), (4, 0), (4, 6), (0, 6), (0, 0)]], "1": [[(1, 4.6), (2.4, 6), (2.4, 0)]], "T": [[(0, 6), (4, 6)], [(2, 6), (2, 0)]], "V": [[(0, 6), (2, 0), (4, 6)]], "7": [[(0, 6), (4, 6), (1.6, 0)]]}


def letra(p, role, where, n, up, text, high, depth):
    """Letras grossas em relevo: em `where`, na face de normal `n`, com o alto para `up`."""
    n, up = Vector(n).normalized(), Vector(up)
    up = (up - n * up.dot(n)).normalized()
    m = Matrix((up.cross(n), n, up)).transposed().to_4x4()
    m.translation = Vector(where)
    k = high / 6
    x = -(len(text) * 5.6 - 1.6) * k / 2
    for ch in text:
        for path in LETRAS[ch]:
            for (a, b), (c, d) in zip(path, path[1:]):
                long_ = math.hypot(c - a, d - b) * k
                mid = sub(m, x + (a + c) / 2 * k, depth / 2, ((b + d) / 2 - 3) * k, rot=(0, -math.degrees(math.atan2(d - b, c - a)), 0))
                mbox(p, role, mid, (long_ + 1.1 * k, depth, 1.1 * k), 0.004, 1)
        x += 5.6 * k


def placa():
    """Uma placa da couraça do BIGORNA: aço de dois andares, hexagonal, com porcas e riscas."""
    p = Piece("placa", 12, 0.6, metal="steel", dark="iron")
    hexa = lambda r: [(math.cos(k / 6 * TAU + math.pi / 6) * r, math.sin(k / 6 * TAU + math.pi / 6) * r) for k in range(6)]
    prism(p, "gold", I, hexa(0.300), 0.052, 0.012)
    prism(p, "iron2", T(0, 0, -0.030), hexa(0.232), 0.030, 0.008)
    prism(p, "gold", T(0, 0, -0.044), hexa(0.150), 0.026, 0.007)
    prism(p, "iron", T(0, 0, 0.034), hexa(0.250), 0.024, 0.006)
    for k in range(6):
        a = k / 6 * TAU + math.pi / 6
        nut(p, "steel", (math.cos(a) * 0.257, math.sin(a) * 0.257, -0.026), (0, 0, -1), 0.019)
        b = a + math.pi / 6
        mbox(p, "ember", T(math.cos(b) * 0.192, math.sin(b) * 0.192, -0.046) @ Matrix.Rotation(b, 4, "Z"), (0.012, 0.105, 0.010), 0.002, 1)
    prism(p, "black", T(0, 0, -0.0585), [(-0.050, -0.030), (0.050, -0.030), (0.034, 0.004), (0.016, 0.004), (0.016, 0.044), (0.060, 0.060), (0.060, 0.078), (-0.064, 0.078), (-0.080, 0.062), (-0.016, 0.046), (-0.016, 0.004), (-0.034, 0.004)], 0.006)
    return p


# ======================================================================================
# SALVO
# ======================================================================================
def riscas(p, m, r, y0, y1, many=8):
    """Uma cinta de aviso, às riscas amarelas e pretas."""
    for k in range(many * 2):
        a = k / many * 180
        lathe(p, "hazard" if k % 2 == 0 else "black", m, [(r - 0.004, y0), (r, y0 + 0.001), (r, y1 - 0.001), (r - 0.004, y1)], 40, arc=(a, a + 180 / many))


def missil():
    """O míssil do SALVO: ogiva com buscador, cintas, conduta, aletas de charneira e bocal."""
    p = Piece("missil", 21, 0.9)
    m = NOSE
    lathe(p, "dark", m, [(0.0, -0.405), (0.030, -0.408), (0.040, -0.440), (0.054, -0.470), (0.060, -0.468), (0.050, -0.425), (0.050, -0.395), (0.069, -0.340)], 22)
    mtube(p, "glow", sub(m, 0, -0.420, 0), 0.032, 0.012, 16)
    for k in range(8):
        a = k / 8 * TAU
        mbox(p, "metal", sub(m, math.cos(a) * 0.053, -0.418, math.sin(a) * 0.053, rot=(0, -math.degrees(a), 0)), (0.008, 0.040, 0.012), 0.002, 1)
    lathe(p, "shell", m, [(0.066, -0.342), (0.070, -0.336), (0.070, -0.206), (0.0675, -0.203), (0.0675, -0.197), (0.070, -0.194), (0.070, 0.002), (0.0675, 0.005)], 26)
    for y in (-0.300, -0.070):
        lathe(p, "metal", m, [(0.068, y - 0.012), (0.0745, y - 0.010), (0.0745, y + 0.010), (0.068, y + 0.012)], 26)
        for s in (-1, 1):
            mbox(p, "dark", sub(m, 0.030 * s, y, -0.072), (0.018, 0.026, 0.012), 0.003, 1)
    riscas(p, m, 0.0712, 0.008, 0.046)
    lathe(p, "trim", m, [(0.0675, 0.048), (0.070, 0.051), (0.070, 0.150), (0.0685, 0.200), (0.0635, 0.255), (0.0560, 0.305), (0.0485, 0.340), (0.0465, 0.343)], 26)
    lathe(p, "dark", m, [(0.0705, 0.118), (0.0712, 0.120), (0.0712, 0.125), (0.0705, 0.127)], 26)
    lathe(p, "glow", m, [(0.0455, 0.343), (0.0450, 0.345), (0.0405, 0.361), (0.0395, 0.362)], 26)
    lathe(p, "metal", m, [(0.0405, 0.361), (0.0395, 0.366), (0.030, 0.402), (0.018, 0.434), (0.0075, 0.452), (0.0065, 0.485), (0.0, 0.490)], 22)
    for k in range(3):
        a = k / 3 * TAU + 0.5
        rivet(p, "dark", at(m, math.cos(a) * 0.036, 0.382, math.sin(a) * 0.036), at(m, math.cos(a), 0.45, math.sin(a)) - at(m), 0.0065, 8)
    for s in (-1, 1):       # as condutas ao comprido, com braçadeiras
        a = math.radians(90 + 45 * s)
        x, z = math.cos(a) * 0.075, math.sin(a) * 0.075
        mk.capsule(p, "dark", sub(m, x, -0.110, z), 0.0095, 0.330, 8)
        for y in (-0.230, -0.120, 0.020):
            mbox(p, "metal", sub(m, x, y, z, rot=(0, -math.degrees(a), 0)), (0.026, 0.012, 0.030), 0.003, 1)
    for k in range(4):
        q = sub(m, 0, 0, 0, rot=(0, 45 + 90 * k, 0))
        prism(p, "trim", q, [(0.060, -0.395), (0.128, -0.425), (0.160, -0.418), (0.160, -0.338), (0.066, -0.205)], 0.0105, 0.0030)
        prism(p, "metal", q, [(0.157, -0.422), (0.168, -0.416), (0.168, -0.330), (0.157, -0.336)], 0.0150, 0.0030)
        mbox(p, "dark", sub(q, 0.073, -0.300, 0), (0.016, 0.140, 0.026), 0.004, 2)
        for y in (-0.345, -0.255):
            nut(p, "metal", at(q, 0.074, y, 0.013), at(q, 0, 0, 1) - at(q), 0.0075)
        w = sub(m, 0, 0, 0, rot=(0, 90 * k, 0))
        prism(p, "shell", w, [(0.062, -0.180), (0.093, -0.172), (0.093, -0.110), (0.062, 0.000)], 0.0085, 0.0025)
        prism(p, "dark", w, [(0.056, 0.195), (0.112, 0.188), (0.112, 0.208), (0.054, 0.275)], 0.0080, 0.0025)
    for s in (-1, 1):
        letra(p, "dark", (s * 0.0695, 0, 0.138), (s, 0, 0), (0, 1, 0), "07", 0.036, 0.0022)
    return p


def morteiro():
    """A granada do morteiro: gota de aço com anéis, espoleta de latão e a cauda furada, de oito aletas."""
    p = Piece("morteiro", 22, 0.7)
    m = NOSE @ T(0, -0.02, 0)
    body = [(0.045, 0.250), (0.070, 0.220), (0.100, 0.165), (0.120, 0.100), (0.1275, 0.030), (0.122, -0.045), (0.104, -0.120), (0.078, -0.180), (0.052, -0.222), (0.036, -0.240)]
    ys = np.linspace(-0.240, 0.250, 24)
    q = np.array(body)[::-1]
    fine = curve(np.c_[q, np.zeros(len(q))], 26)[:, :2]
    lathe(p, "shell", m, [tuple(v) for v in fine], 34)
    del ys
    r = lambda y: float(np.interp(y, q[:, 1], q[:, 0]))
    riscas(p, m, r(0.085) + 0.0040, 0.070, 0.112, 9)
    for y in (0.040, 0.022, 0.004):
        mring(p, "metal", sub(m, 0, y, 0), r(y) + 0.001, 0.0052, 36, 6)
    lathe(p, "trim", m, [(r(-0.030) - 0.002, -0.030), (r(-0.034) + 0.004, -0.034), (r(-0.075) + 0.004, -0.075), (r(-0.079) - 0.002, -0.079)], 34)
    lathe(p, "metal", m, [(0.050, 0.240), (0.050, 0.256), (0.043, 0.262), (0.043, 0.282), (0.034, 0.290), (0.030, 0.318), (0.018, 0.338), (0.0, 0.342)], 22)
    mring(p, "glow", sub(m, 0, 0.272, 0), 0.0435, 0.0055, 24, 6)
    for k in range(6):
        a = k / 6 * TAU
        mbox(p, "dark", sub(m, math.cos(a) * 0.050, 0.248, math.sin(a) * 0.050, rot=(0, -math.degrees(a), 0)), (0.006, 0.012, 0.014), 0.0015, 1)
    lathe(p, "metal", m, [(0.040, -0.236), (0.030, -0.246), (0.030, -0.360), (0.024, -0.366), (0.0, -0.364)], 18)
    for k in range(4):
        for y in (-0.262, -0.284):
            a = k / 4 * TAU + (0.39 if y < -0.27 else 0)
            mtube(p, "black", sub(m, math.cos(a) * 0.0285, y, math.sin(a) * 0.0285, rot=(0, -math.degrees(a), 90)), 0.0065, 0.005, 9)
    for k in range(8):
        w = sub(m, 0, 0, 0, rot=(0, 45 * k, 0))
        prism(p, "dark", w, [(0.026, -0.366), (0.098, -0.374), (0.098, -0.322), (0.026, -0.290)], 0.0070, 0.0020)
    lathe(p, "trim", m, [(0.0965, -0.372), (0.1010, -0.374), (0.1010, -0.326), (0.0965, -0.324), (0.0965, -0.372)], 36)
    return p


def bala():
    """A bala da metralhadora: ponta de cobre e o culote em brasa."""
    p = Piece("bala", 23, 0.22)
    lathe(p, "copper", NOSE, [(0.020, -0.060), (0.0235, -0.055), (0.0235, 0.010), (0.021, 0.045), (0.014, 0.082), (0.005, 0.105), (0.0, 0.108)], 14)
    lathe(p, "bright", NOSE, [(0.0235, -0.030), (0.0245, -0.028), (0.0245, -0.018), (0.0235, -0.016)], 14)
    lathe(p, "white_hot", NOSE, [(0.0, -0.085), (0.013, -0.078), (0.020, -0.062), (0.021, -0.058)], 12)
    return p


def capsula():
    """O invólucro que a arma cospe."""
    p = Piece("capsula", 24, 0.16)
    lathe(p, "brass", NOSE, [(0.0, -0.066), (0.016, -0.066), (0.0265, -0.064), (0.0265, -0.056), (0.0215, -0.053), (0.0215, -0.047), (0.0250, -0.043), (0.0250, 0.048), (0.0195, 0.062), (0.0195, 0.080), (0.0155, 0.080), (0.0155, 0.040)], 16)
    mtube(p, "copper", sub(NOSE, 0, -0.0665, 0), 0.0075, 0.003, 10)
    mtube(p, "black", sub(NOSE, 0, 0.050, 0), 0.0155, 0.01, 12)
    return p


# ======================================================================================
# MAGNUS
# ======================================================================================
def ferrugem(p, role, V, F, m=None, share=0.42, freq=4.2, cut=2, sharp=None):
    """Uma peça pintada há muito, comida pela ferrugem às manchas."""
    V, F = split(np.asarray(V, float), np.asarray(F, int), cut)
    mid = V[F].mean(1)
    n = noise(mid / p.size * freq + p.dice.random(3) * 7, 1.0, 3)
    lo, hi = np.quantile(n, [1 - share, 1 - share * 0.45])
    p.solid([role, "rust2", "rust1"], V, F, m, (n > lo).astype(int) + (n > hi), sharp)


class Velho:
    """Apanha as peças feitas com as funções do costume e junta-as já enferrujadas."""

    def __init__(self, p, share=0.42, freq=4.2, cut=2):
        self.p, self.share, self.freq, self.cut = p, share, freq, cut

    def __getattr__(self, name):
        return getattr(self.p, name)

    def add(self, role, bm, matrix):
        import bmesh
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        bm.verts.index_update()
        V, F = np.array([v.co[:] for v in bm.verts], float), np.array([[v.index for v in f.verts] for f in bm.faces], int)
        bm.free()
        ferrugem(self.p, role, V, F, matrix, self.share, self.freq, self.cut)


def roda(p, role, m, r_in, r_root, r_tip, teeth, h, cut, gone=(), **more):
    """Coroa dentada, com dentes chanfrados (e alguns partidos)."""
    a, r = [], []
    for k in range(teeth):
        low = r_root + (0.12 * (r_tip - r_root) if k in gone else 0)
        for d, q in ((0.04, r_root), (0.20, r_root), (0.32, r_tip if k not in gone else low), (0.50, (r_tip + 0.004) if k not in gone else low * 1.01), (0.68, r_tip if k not in gone else low), (0.82, r_root)):
            a.append((k + d) / teeth * TAU)
            r.append(q)
    a, r = np.array(a), np.array(r)
    c, s = np.cos(a), np.sin(a)
    rows = [np.c_[c * q, np.full(len(a), y), s * q] for q, y in ((r_in, -h / 2 + cut), (r_in, h / 2 - cut), (r_in + cut, h / 2), (r - cut, h / 2), (r, h / 2 - cut), (r, -h / 2 + cut), (r - cut, -h / 2), (r_in + cut, -h / 2))]
    V, F = np.array(rows).reshape(-1, 3), quads(8, len(a), True, True)
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    if (fn * V[F].mean(1)).sum() < 0:
        F = F[:, ::-1]
    ferrugem(p, role, V, F, m, cut=0, sharp=30, **more)


def sucata0():
    """Roda dentada com raios e dois dentes a menos."""
    p = Piece("sucata0", 31, 0.9, metal="steel", dark="iron")
    q = Velho(p, 0.45, 5, 1)
    m = sub(I, 0, 0, 0, rot=(90, 0, 0))
    roda(p, "steel", m, 0.300, 0.370, 0.445, 16, 0.120, 0.014, (5, 11), share=0.40, freq=6)
    for k in range(5):
        a = k / 5 * 360 + 8
        mbox(q, "steel", sub(m, math.cos(math.radians(a)) * 0.205, 0, -math.sin(math.radians(a)) * 0.205, rot=(0, a, 0)), (0.210, 0.062, 0.062), 0.012, 1)
    lathe(q, "iron2", m, [(0.050, -0.075), (0.104, -0.075), (0.115, -0.064), (0.115, 0.064), (0.104, 0.075), (0.050, 0.075), (0.050, -0.075)], 26)
    mtube(p, "black", m, 0.050, 0.100, 16)
    for k in range(5):
        a = k / 5 * TAU + 0.76
        for s in (-1, 1):
            nut(p, "bright", at(m, math.cos(a) * 0.083, s * 0.075, math.sin(a) * 0.083), at(m, 0, s, 0) - at(m), 0.015)
    return p


def sucata1():
    """Viga em I, vergada e rasgada, com a chapa de ligação ainda agarrada."""
    p = Piece("sucata1", 32, 1.0, metal="steel", dark="iron")
    a, b, w, f = 0.110, 0.140, 0.020, 0.026
    shape = np.array([(-a, -b), (a, -b), (a, -b + f), (w, -b + f + 0.012), (w, b - f - 0.012), (a, b - f), (a, b), (-a, b), (-a, b - f), (-w, b - f - 0.012), (-w, -b + f + 0.012), (-a, -b + f)])
    z = np.linspace(-0.52, 0.52, 22)
    P = np.stack([0.16 * z ** 2 * 1.3, 0.10 * np.sin(z * 2.2), z], 1)
    t = unit(np.gradient(P, axis=0))
    side = np.array([1.0, 0, 0])
    rings = []
    for k in range(22):
        s = unit(side - t[k] * side.dot(t[k]))
        u = np.cross(t[k], s)
        w_ = 0.55 * max(z[k] - 0.1, 0)
        c, d = math.cos(w_), math.sin(w_)
        g = shape @ np.array([[c, d], [-d, c]])
        rings.append(P[k] + s * g[:, :1] + u * g[:, 1:])
    rings = np.array(rings)
    rings[0] += t[0] * p.dice.uniform(-0.10, 0.02, (12, 1))
    rings[-1] += t[-1] * p.dice.uniform(-0.02, 0.12, (12, 1))
    V = rings.reshape(-1, 3)
    F = quads(22, 12, True)
    V = np.r_[V, [rings[0].mean(0), rings[-1].mean(0)]]
    k = np.arange(12)
    F = np.r_[F, np.stack([np.roll(k, -1), k, np.full(12, 264)], 1), np.stack([k + 252, np.roll(k, -1) + 252, np.full(12, 265)], 1)]
    x, y, zz = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    if (x * np.cross(y, zz)).sum() < 0:
        F = F[:, ::-1]
    ferrugem(p, "old_red", V, F, None, 0.55, 5, 2, 30)
    q = Velho(p, 0.35, 5, 2)
    mbox(q, "iron2", T(0.022, 0.0, -0.22) @ Matrix.Rotation(-0.1, 4, "Y"), (0.022, 0.190, 0.26), 0.006, 1)
    for u in (-0.055, 0.055):
        for v in (-0.30, -0.22, -0.14):
            nut(p, "steel", (0.040 - v * 0.03, u, v), (1, 0, 0), 0.018)
    for v in (0.10, 0.22, 0.34):
        for s in (-1, 1):
            rivet(p, "rust3", (s * 0.065 + 0.21 * v * v, 0.153 + 0.10 * math.sin(v * 2.2), v), (0, 1, 0), 0.016, 7)
    return p


def sucata2():
    """Chapa ondulada, rasgada a um canto, com riscas de aviso e rebites."""
    p = Piece("sucata2", 33, 0.8)
    nu, nv = 40, 16
    u, v = np.meshgrid(np.linspace(-0.40, 0.40, nu), np.linspace(-0.28, 0.28, nv))
    wave = 0.022 * np.sin(u / 0.80 * TAU * 6)
    bend = 0.34 * np.maximum(u - 0.02, 0) ** 1.7 + 0.12 * np.maximum(-v - 0.05, 0)
    tear = 0.05 * np.sin(v * 41) * (np.abs(u - 0.40) < 1e-6) + 0.035 * np.sin(u * 47 + 1) * (np.abs(v + 0.28) < 1e-6)
    G = lambda d: np.stack([u + tear, wave + bend + d, v + tear * 0.6], -1)
    up, low = G(0.007), G(-0.007)
    V = np.r_[up.reshape(-1, 3), low.reshape(-1, 3)]
    F = quads(nv, nu)
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    if fn[:, 1].sum() < 0:
        F = F[:, ::-1]
    n = nu * nv
    i = np.arange(n).reshape(nv, nu)
    rim = np.r_[i[0, :-1], i[:-1, -1], i[-1, :0:-1], i[:0:-1, 0]]
    nxt = np.roll(rim, -1)
    side = np.r_[np.stack([rim, nxt, nxt + n], 1), np.stack([rim, nxt + n, rim + n], 1)]
    fn = np.cross(V[side[:, 1]] - V[side[:, 0]], V[side[:, 2]] - V[side[:, 0]])
    if (fn * (V[side].mean(1) - V.mean(0)) * [1, 0, 1]).sum() < 0:
        side = side[:, ::-1]
    F = np.r_[F, F[:, ::-1] + n, side]
    mid = V[F].mean(1)
    stripe = np.floor((mid[:, 0] * 0.9 + mid[:, 2]) / 0.085).astype(int) % 2
    band = (mid[:, 2] > 0.09) & (mid[:, 2] < 0.22)
    rust = noise(mid * 7 + 3, 1.0, 3)
    pick = np.where(band, 1 + stripe, 0)
    pick = np.where(rust > np.quantile(rust, 0.62), 3, pick)
    pick = np.where(rust > np.quantile(rust, 0.84), 4, pick)
    p.solid(["old_blue", "hazard", "black", "rust2", "rust1"], V, F, None, pick, 50)
    for x in np.linspace(-0.36, 0.20, 5):
        for z in (-0.20, 0.0, 0.25):
            y = 0.022 * math.sin(x / 0.80 * TAU * 6) + 0.34 * max(x - 0.02, 0) ** 1.7 + 0.12 * max(-z - 0.05, 0)
            rivet(p, "steel", (x, y + 0.006, z), (0, 1, 0), 0.013, 7)
    return p


def sucata3():
    """Amortecedor com a mola: haste cromada, corpo enferrujado e os dois olhais."""
    p = Piece("sucata3", 34, 0.9, metal="steel", dark="iron")
    q = Velho(p, 0.45, 5, 1)
    turns = 7
    w = np.linspace(0, turns * TAU, 150)
    y = np.interp(w / TAU, [0, 0.9, turns - 0.9, turns], [-0.250, -0.215, 0.215, 0.250])
    drag(p, "old_yellow", np.stack([np.cos(w) * 0.115, y, np.sin(w) * 0.115], 1), circle(7, 0.021), sharp=80)
    mtube(q, "iron2", T(0, -0.13, 0), 0.055, 0.30, 16, bevel=0.006)
    mtube(p, "bright", T(0, 0.12, 0), 0.028, 0.34, 14, bevel=0.004)
    for s in (-1, 1):
        lathe(q, "iron2", T(0, s * 0.285, 0), [(0.0, -0.014), (0.148, -0.014), (0.156, -0.006), (0.156, 0.006), (0.148, 0.014), (0.0, 0.014)], 26)
        for k in range(4):
            nut(p, "bright", (math.cos(k * TAU / 4 + 0.6) * 0.105, s * 0.299, math.sin(k * TAU / 4 + 0.6) * 0.105), (0, s, 0), 0.014)
        mbox(q, "iron2", T(0, s * 0.325, 0), (0.060, 0.070, 0.085), 0.010, 1)
        lathe(q, "steel", frame((0, s * 0.385, 0), (0, 0, 1)), [(0.030, -0.048), (0.060, -0.048), (0.066, -0.040), (0.066, 0.040), (0.060, 0.048), (0.030, 0.048), (0.030, -0.048)], 20)
        mtube(p, "black", frame((0, s * 0.385, 0), (0, 0, 1)), 0.030, 0.070, 12)
    return p


def sucata4():
    """Cotovelo de tubo com flanges aparafusadas e a torneira ainda no sítio."""
    p = Piece("sucata4", 35, 0.9, metal="steel", dark="iron")
    q = Velho(p, 0.5, 5, 1)
    a = np.linspace(0, math.pi / 2, 12)
    path = np.r_[[(-0.30, -0.20, 0)], np.stack([-0.20 + 0.20 * np.sin(a), 0.0 - 0.20 * np.cos(a), 0 * a], 1), [(0.0, 0.18, 0)]]
    n = len(path)
    k = 20
    t = unit(np.gradient(path, axis=0))
    R = []
    for i in range(n):
        s = np.array([0, 0, 1.0])
        u = np.cross(t[i], s)
        c = circle(k, 0.090)
        R.append(path[i] + s * c[:, :1] + u * c[:, 1:])
    V = np.array(R).reshape(-1, 3)
    F = quads(n, k, True)
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    if (fn * (V[F].mean(1) - np.repeat(path[:-1], k, 0)[np.r_[np.arange(len(F) // 2), np.arange(len(F) // 2)]])).sum() < 0:
        F = F[:, ::-1]
    ferrugem(p, "old_blue", V, F, None, 0.5, 5, 1)
    for centre, axis in (((-0.315, -0.20, 0), (-1, 0, 0)), ((0, 0.195, 0), (0, 1, 0))):
        f = frame(centre, axis)
        lathe(q, "iron2", f, [(0.066, -0.026), (0.152, -0.026), (0.160, -0.018), (0.160, 0.018), (0.152, 0.026), (0.066, 0.026), (0.066, -0.026)], 26)
        mtube(p, "black", f, 0.066, 0.046, 16)
        for j in range(8):
            b = j / 8 * TAU + 0.39
            nut(p, "steel", at(f, math.cos(b) * 0.126, 0.026, math.sin(b) * 0.126), at(f, 0, 1, 0) - at(f), 0.0165)
            nut(p, "steel", at(f, math.cos(b) * 0.126, -0.026, math.sin(b) * 0.126), at(f, 0, -1, 0) - at(f), 0.0165)
    f = frame((-0.055, -0.055, 0), (0.707, -0.707, 0))
    mtube(q, "iron2", sub(f, 0, 0.100, 0), 0.040, 0.10, 14, bevel=0.006)
    mtube(p, "bright", sub(f, 0, 0.185, 0), 0.014, 0.10, 10)
    mring(q, "old_red", sub(f, 0, 0.225, 0), 0.115, 0.0155, 30, 7)
    for j in range(4):
        mbox(q, "old_red", sub(f, 0, 0.225, 0, rot=(0, 45 * j, 0)), (0.220, 0.016, 0.022), 0.004, 1)
    mtube(p, "steel", sub(f, 0, 0.232, 0), 0.024, 0.030, 6, bevel=0.003)
    return p


def sucata5():
    """Bocado de motor: bloco com alhetas, dois cilindros, tampa e um tubo arrancado."""
    p = Piece("sucata5", 36, 0.9, metal="steel", dark="iron")
    q = Velho(p, 0.45, 5, 2)
    mbox(q, "iron2", T(0, -0.10, 0), (0.44, 0.28, 0.32), 0.026, 2)
    mbox(q, "old_cream", T(0, -0.255, 0), (0.38, 0.07, 0.27), 0.020, 1)
    q1 = Velho(p, 0.35, 5, 0)
    for x in (-0.105, 0.105):
        f = T(x, 0.04, 0) @ Matrix.Rotation(-0.30 * np.sign(x), 4, "Z")
        for k in range(6):
            lathe(q1, "steel", sub(f, 0, 0.030 + 0.034 * k, 0), [(0.066, -0.0065), (0.100, -0.0065), (0.103, 0.0), (0.100, 0.0065), (0.066, 0.0065)], 22)
        mtube(q1, "iron2", sub(f, 0, 0.110, 0), 0.070, 0.24, 18)
        lathe(q, "old_red", sub(f, 0, 0.232, 0), [(0.0, 0.052), (0.060, 0.052), (0.088, 0.040), (0.096, 0.016), (0.096, 0.0), (0.0, 0.0)], 22)
        for k in range(4):
            a = k * TAU / 4 + 0.78
            nut(p, "bright", at(f, math.cos(a) * 0.076, 0.268, math.sin(a) * 0.076), at(f, 0, 1, 0) - at(f), 0.013)
        mbox(p, "label", sub(f, 0, 0.300, 0), (0.020, 0.034, 0.020), 0.004, 1)
    lathe(q, "iron2", frame((0, -0.10, -0.165), (0, 0, -1)), [(0.0, 0.040), (0.050, 0.040), (0.056, 0.034), (0.112, 0.030), (0.122, 0.020), (0.122, 0.0), (0.0, 0.0)], 26)
    for k in range(6):
        a = k * TAU / 6
        nut(p, "bright", (math.cos(a) * 0.088, -0.10 + math.sin(a) * 0.088, -0.197), (0, 0, -1), 0.013)
    for x in (-0.17, 0.17):
        for y in (-0.19, 0.0):
            nut(p, "steel", (x, y, -0.161), (0, 0, -1), 0.018)
    pipe = curve([(0.22, -0.06, 0.06), (0.30, -0.05, 0.07), (0.34, 0.03, 0.05), (0.33, 0.13, 0.02)], 14)
    drag(p, "copper", pipe, circle(10, 0.030), np.r_[np.ones(13), 1.12])
    bn.hose(p, [(-0.22, -0.02, 0.10), (-0.31, 0.02, 0.12), (-0.34, -0.10, 0.10), (-0.40, -0.16, 0.02)], 0.020, "rubber", 8, 0.03)
    return p


def sucata6():
    """O braço de um robô antigo: a mão aberta, o antebraço e os cabos arrancados."""
    p = Piece("sucata6", 37, 0.8, shell="old_cream", trim="old_red", metal="steel", dark="iron")
    q = Velho(p, 0.40, 5, 1)
    m = T(0, 0.02, 0)
    mk.hand(p, sub(m, 0, -0.10, 0), 3, 1.9, 0.7)
    mtube(p, "metal", sub(m, 0, 0.000, 0), 0.052, 0.06, 14, bevel=0.006)
    lathe(q, "old_cream", m, [(0.060, 0.030), (0.088, 0.040), (0.100, 0.075), (0.100, 0.215), (0.090, 0.250), (0.070, 0.258)], 20)
    lathe(p, "old_red", m, [(0.099, 0.112), (0.1035, 0.115), (0.1035, 0.150), (0.099, 0.153)], 20)
    for k in range(3):
        a = k * TAU / 3
        mk.piston(p, at(m, math.cos(a) * 0.066, 0.245, math.sin(a) * 0.066), at(m, math.cos(a) * 0.072, 0.365 + 0.03 * k, math.sin(a) * 0.072), 0.018)
    for k in range(4):
        a = k * TAU / 4 + 0.5
        end = (math.cos(a) * 0.09, 0.40 + 0.05 * math.sin(k * 2.1), math.sin(a) * 0.09)
        bn.hose(p, [at(m, math.cos(a) * 0.03, 0.25, math.sin(a) * 0.03), at(m, math.cos(a) * 0.02, 0.33, math.sin(a) * 0.02), at(m, *end)], 0.010, ("rubber", "old_red", "old_blue", "old_yellow")[k], 6, 0.03)
        blob(p, "copper", at(m, *end), (0.010, 0.014, 0.010), detail=6)
    return p


# ---- os pedaços de quem troca de lugar (com as cores do robô)

def peca0():
    """Painel da carcaça, com a nervura por dentro e um parafuso solto."""
    p = Piece("peca0", 41, 0.4)
    poly = [(-0.17, -0.11), (0.12, -0.13), (0.18, -0.03), (0.13, 0.13), (-0.10, 0.14), (-0.19, 0.03)]
    prism(p, "shell", I, poly, 0.036, 0.010)
    prism(p, "trim", T(0.05, 0.02, -0.020), [(-0.09, -0.02), (0.08, -0.03), (0.09, 0.03), (-0.08, 0.04)], 0.012, 0.004)
    prism(p, "dark", T(0, 0, 0.024), [(x * 0.82, y * 0.82) for x, y in poly], 0.022, 0.006)
    for x, y in ((-0.13, -0.075), (0.115, -0.085), (0.10, 0.095), (-0.09, 0.10)):
        nut(p, "metal", (x, y, -0.018), (0, 0, -1), 0.0135)
    for x in (-0.06, 0.0, 0.06):
        mbox(p, "metal", T(x, 0, 0.040), (0.016, 0.18, 0.020), 0.004, 1)
    return p


def peca1():
    """Um troço de membro: o tubo, a junta e o pistão."""
    p = Piece("peca1", 42, 0.4)
    lathe(p, "shell", I, [(0.040, -0.12), (0.062, -0.115), (0.074, -0.08), (0.074, 0.03), (0.062, 0.065), (0.040, 0.07)], 18)
    lathe(p, "trim", I, [(0.0735, -0.045), (0.078, -0.042), (0.078, -0.014), (0.0735, -0.011)], 18)
    mtube(p, "metal", T(0, 0.095, 0), 0.034, 0.09, 14, bevel=0.004)
    mtube(p, "dark", sub(I, 0, 0.150, 0, rot=(0, 0, 90)), 0.056, 0.110, 18, bevel=0.008)
    for s in (-1, 1):
        nut(p, "metal", (s * 0.055, 0.150, 0), (s, 0, 0), 0.026)
    mk.piston(p, (0.0, -0.09, -0.078), (0.0, 0.110, -0.070), 0.016)
    bn.hose(p, [(0.04, -0.12, 0.03), (0.06, -0.18, 0.05), (0.03, -0.22, 0.09)], 0.011, "rubber", 6, 0.03)
    return p


def peca2():
    """Bloco do peito, com as grelhas e a luz a apagar-se."""
    p = Piece("peca2", 43, 0.4)
    bn.chbox(p, "shell", I, (0.26, 0.18, 0.15), 0.022, (0.86, 0.9))
    mbox(p, "dark", T(-0.045, 0.0, -0.076), (0.12, 0.11, 0.016), 0.006, 1)
    for k in range(4):
        mbox(p, "metal", T(-0.045, -0.036 + 0.024 * k, -0.084), (0.105, 0.010, 0.012), 0.003, 1)
    mtube(p, "metal", sub(I, 0.070, 0.005, -0.074, rot=(90, 0, 0)), 0.036, 0.022, 18, bevel=0.004)
    mtube(p, "glow", sub(I, 0.070, 0.005, -0.086, rot=(90, 0, 0)), 0.025, 0.008, 16)
    mbox(p, "trim", T(0, 0.098, 0), (0.17, 0.018, 0.09), 0.006, 1)
    for x in (-0.09, 0.09):
        nut(p, "metal", (x, 0.090, 0.045), (0, 1, 0), 0.014)
    mbox(p, "dark", T(0, -0.02, 0.080), (0.17, 0.09, 0.030), 0.010, 1)
    for x in (-0.05, 0.0, 0.05):
        bn.hose(p, [(x, -0.02, 0.09), (x * 1.3, -0.06, 0.14), (x * 1.8, -0.13, 0.15 + abs(x))], 0.009, "rubber", 6, 0.03)
    return p


def peca3():
    """A mão, separada do braço."""
    p = Piece("peca3", 44, 0.4)
    mk.hand(p, T(0, 0.03, 0), 3, 1.5, 0.8)
    mtube(p, "metal", T(0, 0.105, 0), 0.040, 0.05, 14, bevel=0.005)
    mring(p, "trim", T(0, 0.120, 0), 0.042, 0.009, 18, 6)
    return p


# ======================================================================================
# ÓRBITA
# ======================================================================================
def meteoro(seed):
    """Um meteoro: placas de rocha escura à volta de um miolo em fusão, com cristais violeta."""
    p = Piece("meteoro%d" % seed, 51 + seed, 1.1, sharp=26)
    R = 0.46
    seeds = unit(p.dice.normal(size=(300, 3)))
    chosen = [seeds[0]]
    for s in seeds[1:]:     # sementes afastadas umas das outras, para os gomos saírem parecidos
        if min(np.linalg.norm(s - c) for c in chosen) > 0.62 + 0.10 * p.dice.random():
            chosen.append(s)
    V, F = ball_mesh(4)
    heat = noise(V * 3.1 + seed * 5, 1.0, 2)
    p.solid(["hot", "ember", "white_hot"], V * (R * 0.80), F, None, np.where(heat[F].mean(1) > 0.60, 2, np.where(heat[F].mean(1) < 0.45, 1, 0)), 80)
    for i, (z, q) in enumerate(cells(chosen)):
        high = R * p.dice.uniform(0.94, 1.16)
        tilt = unit(z + p.dice.normal(size=3) * 0.16)
        n = len(q)
        c = unit(q.mean(0))
        fine = []           # os lados do gomo, partidos ao meio e tremidos
        for a, b in zip(q, np.roll(q, -1, 0)):
            fine += [a, unit((a + b) / 2 + p.dice.normal(size=3) * 0.018)]
        q = np.array(fine)
        n = len(q)
        top = lambda k, lift: np.array([unit(c + (d - c) * k) for d in q]) * lift
        rough = p.dice.uniform(-0.028, 0.028, n)[:, None]
        lean = lambda P: P * (1 + 0.55 * ((P / np.linalg.norm(P, axis=1, keepdims=True)) @ tilt - c @ tilt))[:, None]
        rings = [top(0.88, R * 0.66), top(0.90, R * 0.90), lean(top(0.86, high * 0.985)) * (1 + rough * 0.5), lean(top(0.74, high * 1.03)) * (1 + rough), lean(top(0.42, high * 1.055)) * (1 - rough * 0.8)]
        P = np.r_[np.concatenate(rings), [c * high * (1.05 + p.dice.uniform(-0.02, 0.03))]]
        G = quads(5, n, True)
        k = np.arange(n)
        G = np.r_[G, np.stack([k + 4 * n, np.roll(k, -1) + 4 * n, np.full(n, 5 * n)], 1)]
        a, b, d = P[G[:, 0]], P[G[:, 1]], P[G[:, 2]]
        if (np.cross(b - a, d - a) * ((a + b + d) / 3 - c * R * 0.8)).sum() < 0:
            G = G[:, ::-1]
        p.tone = p.dice.uniform(0.80, 1.22)
        low = (np.arange(len(G)) % n + 0 * G[:, 0]) * 0
        mid = np.linalg.norm(P[G].mean(1), axis=1)
        p.solid(["rock%d" % p.dice.integers(1, 4), "rock3"], P, G, None, (mid < R * 0.88).astype(int) + low)
    p.tone = 1.0
    for k in range(5):      # os cristais
        d = unit(p.dice.normal(size=3))
        for j in range(3):
            e = unit(d + p.dice.normal(size=3) * 0.20)
            long_ = p.dice.uniform(0.10, 0.20) * (1.0 if j == 0 else 0.65)
            f = frame(tuple((d + e * 0.05 * j) * R * 0.98), tuple(e))
            r = long_ * 0.24
            lathe(p, "violet" if j != 1 else "rock2", f, [(r * 0.8, -0.05), (r, long_ * 0.55), (0.0, long_)], 6)
    for k in range(16):
        d = unit(p.dice.normal(size=3))
        crag(p, "rock%d" % p.dice.integers(1, 4), tuple(d * R * 1.05), p.dice.uniform(0.030, 0.062), cuts=8, level=2)
    return p


def lua(kind):
    """Uma lua com crateras; e, como num planetário de latão, o aro com as marcas e os pinos."""
    p = Piece("lua%d" % kind, 61 + kind, 0.62)
    R = 0.215
    V, F = ball_mesh(5)
    r = np.full(len(V), 1.0)
    light = 0.72 + 0.56 * noise(V * 2.0 + kind * 3.7, 1.0, 3)
    for k in range(34):
        c = unit(p.dice.normal(size=3))
        w = p.dice.uniform(0.07, 0.17) if k > 6 else p.dice.uniform(0.24, 0.42)
        d = np.linalg.norm(V - c, axis=1) / w
        deep = w * 0.30
        bowl = np.where(d < 1, (d ** 2.4 - 1) * deep, 0) + np.exp(-((d - 1.04) / 0.16) ** 2) * deep * 0.52
        r += bowl
        light *= np.where(d < 0.86, 0.84, 1.0) * (1 + 0.28 * np.exp(-((d - 1.04) / 0.14) ** 2))
    r += 0.012 * (noise(V * 7, 1.0, 2) - 0.5)
    tone = np.clip(light, 0.45, 1.45)
    key = (tone[F].mean(1) * 9).astype(int)
    for level in np.unique(key):
        here = key == level
        p.solid("moon%d" % (1 + kind), V * r[:, None] * R, F[here], tone=(level + 0.5) / 9, sharp=70)
    m = sub(I, 0, 0, 0, rot=(18 + 9 * kind, 0, 24 - 20 * kind))
    lathe(p, "brass", m, [(0.268, -0.010), (0.268, 0.010), (0.274, 0.014), (0.300, 0.014), (0.306, 0.010), (0.306, -0.010), (0.300, -0.014), (0.274, -0.014), (0.268, -0.010)], 60)
    for k in range(24):
        a = k / 24 * TAU
        long_ = 0.022 if k % 6 == 0 else 0.011
        for s in (-1, 1):
            mbox(p, "black", sub(m, math.cos(a) * (0.296 - long_ / 2), s * 0.0145, math.sin(a) * (0.296 - long_ / 2), rot=(0, -math.degrees(a), 0)), (long_, 0.0014, 0.0032), 0.0, 1)
    for s in (-1, 1):
        mtube(p, "brass", sub(m, 0, 0, s * 0.245, rot=(90, 0, 0)), 0.0095, 0.066, 10)
        blob(p, "goldm", at(m, 0, 0, s * 0.316), (0.020, 0.020, 0.020), detail=12)
        blob(p, "violet", at(m, s * 0.287, 0.018, 0), (0.0125, 0.0085, 0.0125), detail=10)
    return p


# ======================================================================================
# FAÍSCA
# ======================================================================================
def kunai():
    """A kunai do FAÍSCA: folha de quatro faces com o sulco aceso, gume polido, punho de fita cruzada, argola e a tira de pano."""
    p = Piece("kunai", 71, 0.45, sharp=24)
    st = [(-0.302, 0.0, 0.0), (-0.285, 0.0075, 0.0042), (-0.215, 0.0285, 0.0110), (-0.130, 0.0480, 0.0165), (-0.072, 0.0625, 0.0195), (-0.060, 0.0630, 0.0195), (-0.046, 0.0520, 0.0185), (-0.022, 0.0230, 0.0160), (0.0, 0.0135, 0.0125)]
    rings = []
    for z, w, h in st:
        half = [(w, 0.0), (w * 0.74, h * 0.38), (w * 0.17, h), (w * 0.09, h * 0.78)]
        g = half + [(-u, v) for u, v in half[::-1]]
        g += [(-u, -v) for u, v in half[1:]] + [(u, -v) for u, v in half[:0:-1]]
        rings.append([(u, v, z) for u, v in g])
    R = np.array(rings)
    k = R.shape[1]
    V, F = R.reshape(-1, 3), quads(len(st), k, True)
    a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    if (a * np.cross(b, c)).sum() < 0:
        F = F[:, ::-1]
    col = np.tile(np.tile(np.arange(k), len(st) - 1), 2)
    row = np.tile(np.repeat(np.arange(len(st) - 1), k), 2)
    edge = np.isin(col, [0, 6, 7, 13])
    groove = np.isin(col, [3, 10]) & (row > 1) & (row < 5)
    p.solid(["steel", "bright", "volt"], V, F, None, np.where(groove, 2, np.where(edge, 1, 0)))
    lathe(p, "brass", frame((0, 0, 0), (0, 0, 1)), [(0.012, -0.007), (0.0195, -0.005), (0.0195, 0.005), (0.012, 0.007)], 14)
    mtube(p, "cloth", frame((0, 0, 0.056), (0, 0, 1)), 0.0118, 0.108, 12)
    for s in (-1, 1):       # a fita, cruzada
        w = np.linspace(0, 3.5 * TAU, 58)
        drag(p, "tape" if s > 0 else "cloth", np.stack([np.cos(w * s) * 0.0132, np.sin(w * s) * 0.0132, 0.008 + 0.096 * w / w[-1]], 1), rect(0.0034, 0.0115, 0.0012), sharp=60)
    lathe(p, "brass", frame((0, 0, 0.108), (0, 0, 1)), [(0.011, -0.006), (0.0175, -0.004), (0.0175, 0.004), (0.011, 0.006)], 14)
    mring(p, "steel", T(0, 0, 0.142), 0.0275, 0.0078, 24, 8)
    for s, bend in ((-1, 0.05), (1, 0.09)):      # as pontas do pano, a voar para trás
        z = np.linspace(0.166, 0.30, 9)
        path = np.stack([s * 0.010 + s * bend * (z - 0.166) * 1.6, 0.016 * np.sin((z - 0.166) * 46 + s), z], 1)
        drag(p, "trim", path, rect(0.0032, 0.022, 0.001), np.stack([np.ones(9), np.interp(z, [0.166, 0.28, 0.30], [0.7, 1.15, 0.5])], 1), front=(0, 1, 0))
    return p


# ======================================================================================
# BIT, HÉLIO, BATIDA, ROSCA
# ======================================================================================
def celula():
    """A carga do canhão do BIT: miolo de plasma preso por quatro garras, com dois aros de suspensão cardã."""
    p = Piece("celula", 81, 0.6)
    V, F = ball_mesh(4)
    p.solid(["glow", "white_hot"], V * 0.118, F, None, (noise(V * 4, 1.0, 2)[F].mean(1) > 0.58).astype(int), 80)
    for r, turn, role in ((0.235, (90, 0, 0), "shell"), (0.190, (20, 0, 62), "metal")):
        m = sub(I, 0, 0, 0, rot=turn)
        lathe(p, role, m, [(r - 0.017, -0.019), (r - 0.010, -0.024), (r + 0.006, -0.024), (r + 0.014, -0.016), (r + 0.014, 0.016), (r + 0.006, 0.024), (r - 0.010, 0.024), (r - 0.017, 0.019), (r - 0.017, -0.019)], 48)
        for k in range(12):
            a = k / 12 * TAU
            if role == "shell":
                mbox(p, "trim" if k % 3 == 0 else "dark", sub(m, math.cos(a) * (r + 0.013), 0, math.sin(a) * (r + 0.013), rot=(0, -math.degrees(a), 0)), (0.012, 0.024, 0.060 if k % 3 == 0 else 0.022), 0.003, 1)
            else:
                rivet(p, "dark", at(m, math.cos(a) * r, 0.0235, math.sin(a) * r), at(m, 0, 1, 0) - at(m), 0.008, 7)
        for s in (-1, 1):
            mtube(p, "metal", sub(m, s * (r - 0.022), 0, 0, rot=(0, 0, 90)), 0.013, 0.062, 12, bevel=0.002)
    for k in range(4):      # as garras
        q = sub(NOSE, 0, 0, 0, rot=(0, 45 + 90 * k, 0))
        way = curve([(0.020, -0.150, 0), (0.085, -0.140, 0), (0.132, -0.080, 0), (0.146, 0.0, 0), (0.128, 0.076, 0)], 14)
        drag(p, "trim", [tuple(at(q, *v)) for v in way], rect(0.024, 0.030, 0.006), np.interp(np.linspace(0, 1, 14), [0, 0.7, 1], [1, 0.9, 0.35]), front=tuple(at(q, 1, 0, 0)))
        nut(p, "metal", at(q, 0.090, -0.148, 0), at(q, 0.5, -0.8, 0) - at(q), 0.012)
    lathe(p, "dark", NOSE, [(0.0, -0.182), (0.040, -0.182), (0.050, -0.172), (0.050, -0.140), (0.030, -0.126), (0.0, -0.124)], 20)
    mring(p, "glow", sub(NOSE, 0, -0.158, 0), 0.0505, 0.0055, 22, 6)
    return p


def sol():
    """O sol do HÉLIO: aro de ouro com vinte e quatro raios, marcas gravadas e a coroa de dentro."""
    p = Piece("sol", 82, 2.2)
    m = sub(I, 0, 0, 0, rot=(90, 0, 0))
    lathe(p, "goldm", m, [(0.62, -0.050), (0.66, -0.070), (0.74, -0.070), (0.79, -0.045), (0.79, 0.045), (0.74, 0.070), (0.66, 0.070), (0.62, 0.050), (0.62, -0.050)], 84)
    for k in range(24):
        a = k / 24 * TAU
        big = k % 2 == 0
        w, tip = (0.105, 1.22 if k % 4 == 0 else 1.10) if big else (0.062, 0.97)
        q = sub(m, 0, 0, 0, rot=(0, -math.degrees(a), 0))
        for s in (-1, 1):
            root = [at(q, 0.775, 0, -w), at(q, 0.775, 0, w), at(q, 0.79, s * 0.052, 0)]
            if big:         # raio direito, de duas águas
                end = at(q, tip, 0, 0)
                tris = [(0, 2, 3), (2, 1, 3)]
                pts = [tuple(v) for v in root + [end]]
            else:           # raio ondulado
                pts, tris = [], []
                rows = 9
                for j in range(rows):
                    t = j / (rows - 1)
                    x, z, h = 0.775 + (tip - 0.775) * t, 0.030 * math.sin(t * 5.2), w * (1 - t) ** 0.8
                    pts += [tuple(at(q, x, 0, z - h)), tuple(at(q, x, s * 0.036 * (1 - t), z)), tuple(at(q, x, 0, z + h))]
                for j in range(rows - 1):
                    for u in (0, 1):
                        i = j * 3 + u
                        tris += [(i, i + 1, i + 4), (i, i + 4, i + 3)]
            V, F = np.array(pts), np.array(tris)
            fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
            up = np.array(at(m, 0, s, 0))
            if (fn @ up).sum() < 0:
                F = F[:, ::-1]
            p.solid("goldm" if big else "ember", V, F, sharp=20)
        for s in (-1, 1):
            if big:
                rivet(p, "bright", at(q, 0.700, s * 0.069, 0), at(m, 0, s, 0) - at(m), 0.022, 10)
            else:
                mbox(p, "iron", sub(q, 0.700, s * 0.0705, 0), (0.074, 0.006, 0.013), 0.0, 1)
    lathe(p, "sun", m, [(0.600, -0.020), (0.612, -0.030), (0.622, -0.020), (0.622, 0.020), (0.612, 0.030), (0.600, 0.020), (0.600, -0.020)], 84)
    for k in range(12):     # a coroa de dentro, triângulos de luz
        a = (k + 0.5) / 12 * TAU
        q = sub(m, 0, 0, 0, rot=(0, -math.degrees(a), 0))
        prism(p, "sun", sub(q, 0.50, 0, 0, rot=(90, 0, 0)), [(0.085, -0.052), (0.085, 0.052), (-0.080, 0.0)], 0.030, 0.008)
    return p


def coracao():
    """O coração mecânico da BATIDA: duas conchas em coração, aro de aço aparafusado, o traçado aceso e as artérias."""
    p = Piece("coracao", 83, 1.0)
    t = np.linspace(0, TAU, 73)[:-1]
    out = np.stack([16 * np.sin(t) ** 3, 13 * np.cos(t) - 5 * np.cos(2 * t) - 2 * np.cos(3 * t) - np.cos(4 * t)], 1) / 17 * 0.40
    out[:, 1] += 0.055
    core = np.array([0.0, 0.03])
    levels = np.array([1.0, 0.985, 0.94, 0.86, 0.74, 0.58, 0.38, 0.16, 0.02])
    for s in (-1, 1):
        rows = [np.c_[core + (out - core) * k, np.full(len(out), s * (0.020 + 0.150 * math.sqrt(max(1 - k ** 2.4, 0))))] for k in levels]
        V, F = np.array(rows).reshape(-1, 3), quads(len(levels), len(out), True)
        fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
        if fn[:, 2].sum() * s < 0:
            F = F[:, ::-1]
        mid = V[F].mean(1)
        p.solid(["shell", "trim"], V, F, None, (np.abs(mid[:, 1] - 0.03) > 0.30).astype(int) * 0 + (mid[:, 1] < -0.16).astype(int), 34)
        # O traçado, em relevo, por cima da concha.
        beat = [(-0.31, 0.03), (-0.17, 0.03), (-0.13, 0.085), (-0.085, -0.075), (-0.02, 0.215), (0.045, -0.145), (0.09, 0.075), (0.13, 0.03), (0.31, 0.03)]
        high = lambda x, y: s * (0.020 + 0.150 * math.sqrt(max(1 - min(_level(out, core, (x, y)), 1) ** 2.4, 0)) + 0.012)
        path = []
        for (a, b), (c, d) in zip(beat, beat[1:]):
            many = max(2, int(math.hypot(c - a, d - b) / 0.025))
            path += [(a + (c - a) * i / many, b + (d - b) * i / many) for i in range(many)]
        path.append(beat[-1])
        drag(p, "glow", [(x, y, high(x, y)) for x, y in path], rect(0.016, 0.022, 0.004), front=(0, 0, 1))
        drag(p, "dark", [(x, y, high(x, y) - 0.010 * s) for x, y in path], rect(0.014, 0.046, 0.004), front=(0, 0, 1))
    rim = np.c_[core + (out - core) * 1.035, np.zeros(len(out))]
    drag(p, "metal", rim, rect(0.040, 0.082, 0.010), closed=True, front=(0, 0, 1.0))
    for k in range(3, 72, 6):
        n = unit(rim[k] - [0, 0.03, 0])
        nut(p, "dark", tuple(rim[k] + n * 0.018), tuple(n), 0.017)
    for (x, z, r, tall, lean, role) in ((-0.075, 0.0, 0.060, 0.20, -0.16, "trim"), (0.075, 0.02, 0.050, 0.17, 0.20, "shell"), (0.0, -0.06, 0.040, 0.24, 0.02, "metal")):
        way = curve([(x * 0.7, 0.24, z), (x, 0.36, z), (x + lean * 0.4, 0.36 + tall * 0.6, z), (x + lean, 0.36 + tall, z * 1.6)], 14)
        drag(p, role, way, circle(14, r), np.interp(np.linspace(0, 1, 14), [0, 0.3, 1], [1.12, 1.0, 0.92]))
        for j in (5, 12):
            f = frame(tuple(way[j]), tuple(way[min(j + 1, 13)] - way[j - 1]))
            lathe(p, "metal", f, [(r * 0.8, -0.016), (r * 1.18, -0.012), (r * 1.18, 0.012), (r * 0.8, 0.016)], 18)
            mbox(p, "dark", sub(f, r * 1.22, 0, 0), (0.024, 0.026, 0.032), 0.004, 1)
        f = frame(tuple(way[-1]), tuple(way[-1] - way[-2]))
        mtube(p, "glow", sub(f, 0, 0.004, 0), r * 0.70, 0.010, 14)
    for s in (-1, 1):
        bn.hose(p, [(s * 0.30, 0.20, 0.03), (s * 0.42, 0.20, 0.06), (s * 0.44, 0.02, 0.06), (s * 0.24, -0.14, 0.05)], 0.019, "rubber", 9, 0.03)
        for q in ((s * 0.30, 0.20, 0.03), (s * 0.25, -0.13, 0.05)):
            blob(p, "metal", q, (0.030, 0.030, 0.030), detail=12)
    return p


def _level(out, core, at_):
    """Em que nível do coração fica um ponto: 0 no miolo, 1 na borda."""
    d = np.asarray(at_) - core
    if np.hypot(*d) < 1e-6:
        return 0.0
    a = np.arctan2(*(out - core).T[::-1])
    k = np.argmin(np.abs(np.angle(np.exp(1j * (a - math.atan2(d[1], d[0]))))))
    return float(np.hypot(*d) / np.hypot(*(out[k] - core)))


def broca():
    """A broca do ROSCA: três navalhas em hélice, dentes de carboneto, a ponta em brasa e a rosca de aperto."""
    p = Piece("broca", 84, 1.1)
    m = NOSE
    many, k = 58, 42
    ys = np.linspace(-0.22, 0.56, many)
    t = np.arange(k) / k * TAU
    R = np.interp(ys, [-0.22, -0.16, 0.10, 0.44, 0.545, 0.56], [0.190, 0.205, 0.170, 0.080, 0.012, 0.002])
    rows, prof = [], []
    for y, r in zip(ys, R):
        w = (t * 3 + y * 17.0) % TAU / TAU
        cut = np.where(w < 0.42, 1.0, np.where(w < 0.50, 1 - (w - 0.42) / 0.08 * 0.42, 0.58 + 0.42 * (np.maximum(w - 0.50, 0) / 0.50) ** 2.2))
        prof.append(cut)
        rows.append(np.stack([np.cos(t) * r * cut, np.full(k, y), np.sin(t) * r * cut], 1))
    V, F = np.array(rows).reshape(-1, 3), quads(many, k, True)
    V = np.r_[V, [[0, -0.22, 0], [0, 0.565, 0]]]
    i = np.arange(k)
    F = np.r_[F, np.stack([i, np.roll(i, -1), np.full(k, many * k)], 1), np.stack([np.roll(i, -1), i, np.full(k, many * k + 1)], 1) + [(many - 1) * k, (many - 1) * k, 0]]
    a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    if (a * np.cross(b, c)).sum() < 0:
        F = F[:, ::-1]
    cut = np.r_[np.array(prof).ravel(), 0.5, 1.0][F].mean(1)
    y = V[F].mean(1)[:, 1]
    p.solid(["steel", "bright", "ember", "white_hot"], V, F, m, np.where(y > 0.50, 3, np.where(y > 0.42, 2, np.where(cut > 0.985, 1, 0))), 34)
    for j in range(3):      # os dentes de carboneto no gume de cada navalha
        for y in np.linspace(-0.12, 0.40, 9):
            a = ((0.42 * TAU - y * 17.0) / 3 + j * TAU / 3)
            r = float(np.interp(y, ys, R))
            q = sub(m, math.cos(a) * r * 0.985, y, math.sin(a) * r * 0.985, rot=(0, -math.degrees(a), 0))
            mbox(p, "goldm", q, (0.034 * (0.5 + r * 3), 0.040, 0.024), 0.004, 1)
    lathe(p, "dark", m, [(0.0, -0.330), (0.120, -0.330), (0.135, -0.318), (0.135, -0.262), (0.215, -0.252), (0.225, -0.240), (0.225, -0.212), (0.200, -0.200), (0.0, -0.200)], 36)
    mring(p, "glow", sub(m, 0, -0.226, 0), 0.226, 0.0075, 40, 6)
    for j in range(8):
        a = j / 8 * TAU
        nut(p, "metal", at(m, math.cos(a) * 0.178, -0.254, math.sin(a) * 0.178), at(m, 0, -1, 0) - at(m), 0.0195)
    w = np.linspace(0, 6 * TAU, 150)
    mtube(p, "metal", sub(m, 0, -0.400, 0), 0.070, 0.150, 20, bevel=0.008)
    drag(p, "metal", [tuple(at(m, math.cos(a) * 0.072, -0.465 + 0.125 * a / w[-1], math.sin(a) * 0.072)) for a in w], rect(0.018, 0.012, 0.003), sharp=50)
    return p


def iman():
    """O eletroíman do MAGNUS: ferradura de aço vermelho com as sapatas polidas, as bobinas de cobre e os terminais."""
    p = Piece("iman", 85, 0.9, metal="steel", dark="iron")
    m = NOSE
    a = np.linspace(0, math.pi, 25)
    path = np.r_[[(0.200, 0.300, 0)], [(0.200, 0.200, 0)], np.stack([0.200 * np.cos(a), -0.200 * np.sin(a) + 0.02, 0 * a], 1), [(-0.200, 0.200, 0)], [(-0.200, 0.300, 0)]]
    drag(p, "old_red", [tuple(at(m, *v)) for v in path], rect(0.125, 0.110, 0.020), front=(0, 1, 0))
    for s in (-1, 1):
        mbox(p, "bright", sub(m, s * 0.200, 0.335, 0), (0.126, 0.085, 0.142), 0.012, 2)
        mbox(p, "iron", sub(m, s * 0.200, 0.283, 0), (0.130, 0.022, 0.146), 0.005, 1)
        for k in range(9):  # a bobina
            f = sub(m, s * 0.200, 0.055 + 0.0225 * k, 0)
            drag(p, "copper", [tuple(at(f, *q)) for q in np.c_[ring_of(0.082, 0.090, 5, 22), np.zeros(22)][:, [0, 2, 1]]], circle(6, 0.0118), closed=True, front=(0, 0, -1))
        for y in (0.030, 0.262):
            mbox(p, "iron2", sub(m, s * 0.200, y, 0), (0.196, 0.018, 0.212), 0.005, 1)
        for w in (-1, 1):
            nut(p, "bright", at(m, s * 0.200, 0.335, w * 0.071), at(m, 0, 0, w) - at(m), 0.020)
        nut(p, "steel", at(m, s * 0.105, -0.185, -0.056), at(m, 0, 0, -1) - at(m), 0.022)
        bn.hose(p, [at(m, s * 0.200, 0.040, -0.098), at(m, s * 0.230, -0.060, -0.120), at(m, s * 0.140, -0.200, -0.120), at(m, s * 0.050, -0.285, -0.050)], 0.0125, "rubber", 8, 0.03)
    mbox(p, "iron2", sub(m, 0, -0.225, 0), (0.200, 0.120, 0.150), 0.016, 2)
    mbox(p, "old_yellow", sub(m, 0, -0.225, -0.078), (0.110, 0.070, 0.014), 0.006, 1)
    prism(p, "black", sub(m, 0, -0.225, -0.087), [(-0.006, 0.030), (0.016, 0.030), (0.004, 0.006), (0.018, 0.006), (-0.012, -0.030), (-0.003, -0.004), (-0.018, -0.004)], 0.006)
    mring(p, "steel", sub(m, 0, -0.320, 0, rot=(90, 0, 0)), 0.045, 0.0125, 22, 8)
    return p


# ======================================================================================
# O chão que se parte: pedra no estádio, tábuas no navio
# ======================================================================================
def _laje(p, poly, thick, m, role="stone1", under="stone3"):
    """Uma laje: tampo claro com chanfro, lados toscos."""
    q = np.asarray(poly, float)
    if (q[:, 0] * np.roll(q[:, 1], -1) - q[:, 1] * np.roll(q[:, 0], -1)).sum() < 0:
        q = q[::-1]
    n = len(q)
    c = q.mean(0)
    e = thick * 0.16
    d = np.linalg.norm(q - c, axis=1, keepdims=True)
    inner = c + (q - c) * np.maximum(1 - e / d, 0.5)
    rough = c + (q - c) * (1 + p.dice.uniform(-0.10, 0.02, (n, 1)))
    low = c + (q - c) * p.dice.uniform(0.62, 0.92, (n, 1))
    rows = [np.c_[inner[:, 0], np.full(n, thick / 2), inner[:, 1]], np.c_[q[:, 0], np.full(n, thick / 2 - e), q[:, 1]],
            np.c_[rough[:, 0], np.full(n, -thick * 0.12), rough[:, 1]], np.c_[low[:, 0], -thick / 2 - p.dice.uniform(0, thick * 0.35, n), low[:, 1]]]
    V = np.r_[np.concatenate(rows), [[c[0], thick / 2, c[1]], [c[0], -thick * 0.62, c[1]]]]
    k = np.arange(n)
    j = np.roll(k, -1)
    F = np.r_[quads(4, n, True), np.stack([k, j, np.full(n, 4 * n)], 1), np.stack([j + 3 * n, k + 3 * n, np.full(n, 4 * n + 1)], 1)]
    pick = np.r_[np.tile(np.r_[np.zeros(n), np.ones(2 * n)], 2), np.zeros(n), np.ones(n)].astype(int)
    a, b, d_ = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    fn = np.cross(b - a, d_ - a)
    if (fn * ((a + b + d_) / 3 - V.mean(0))).sum() < 0:
        F = F[:, ::-1]
    p.solid([role, under], V, F, m, pick, 26)


def racha_pedra():
    """O buraco no chão do estádio: as lajes levantadas à roda e o entulho no meio."""
    p = Piece("racha_pedra", 91, 2.0)
    p.fine = 0.03
    many = 11
    cutx = np.sort(p.dice.uniform(-0.12, 0.12, many) + np.arange(many)) / many * TAU
    for k in range(many):
        a, b = cutx[k] + 0.025, (cutx[(k + 1) % many] + (TAU if k == many - 1 else 0)) - 0.025
        r0, r1 = p.dice.uniform(0.40, 0.52), p.dice.uniform(0.86, 1.06)
        mid = (a + b) / 2
        poly = [(math.cos(w) * r, math.sin(w) * r) for w, r in ((a, r0 * p.dice.uniform(0.9, 1.15)), (mid, r0 * p.dice.uniform(0.80, 1.0)), (b, r0 * p.dice.uniform(0.9, 1.15)), (b, r1 * p.dice.uniform(0.92, 1.0)), ((mid + b) / 2, r1 * 1.03), (a, r1 * p.dice.uniform(0.90, 1.0)))]
        out = Vector((math.cos(mid), 0, math.sin(mid)))
        far = out * (r1 * 0.96)
        tilt = p.dice.uniform(0.30, 0.62)
        axis = out.cross(Vector((0, 1, 0)))
        M = Matrix.Translation(far + Vector((0, 0.030, 0))) @ Matrix.Rotation(-tilt, 4, axis) @ Matrix.Translation(-far)
        M = M if (M @ Vector((out * r0))).y > 0.05 else Matrix.Translation(far + Vector((0, 0.030, 0))) @ Matrix.Rotation(tilt, 4, axis) @ Matrix.Translation(-far)
        p.tone = p.dice.uniform(0.90, 1.08)
        _laje(p, poly, 0.13, M, "mosaic2" if k == 3 else ("mosaic1" if k == 7 else "stone1"))
    p.tone = 1.0
    g = circle(26, 1.0)
    rough = p.dice.uniform(-0.03, 0.05, (4, 26))
    rows = [np.c_[g[:, 0] * r, h + rough[i], g[:, 1] * r] for i, (r, h) in enumerate(((0.96, 0.0), (0.66, 0.060), (0.38, 0.075), (0.14, 0.055)))]
    V = np.r_[np.concatenate(rows), [[0, 0.06, 0]]]
    k = np.arange(26)
    F = np.r_[quads(4, 26, True), np.stack([k + 78, np.roll(k, -1) + 78, np.full(26, 104)], 1)]
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    p.solid("stone3", V, F if fn[:, 1].sum() > 0 else F[:, ::-1], sharp=20)
    for k in range(30):
        a, r = p.dice.uniform(0, TAU), p.dice.uniform(0.05, 1.12) ** 0.8
        size = p.dice.uniform(0.035, 0.105) * (1.15 - 0.5 * r)
        crag(p, "stone%d" % p.dice.integers(1, 4), (math.cos(a) * r, 0.04 + size * 0.5 + 0.05 * (1 - r), math.sin(a) * r), size, cuts=9, level=2)
    return p


def cunha_pedra(seed):
    """Um maciço de lajes que irrompe do chão, inclinado para a frente (-Z)."""
    p = Piece("cunha_pedra%d" % seed, 95 + seed, 1.3)
    p.fine = 0.022
    for k in range(3 + seed % 2):
        high = p.dice.uniform(0.78, 1.18) * (1.0 if k == 0 else 0.72)
        wide = p.dice.uniform(0.30, 0.42)
        poly = [(-wide * 0.5, -0.35), (wide * 0.5, -0.35), (wide * p.dice.uniform(0.42, 0.56), high * 0.55), (wide * p.dice.uniform(0.10, 0.34), high), (-wide * p.dice.uniform(0.12, 0.30), high * p.dice.uniform(0.78, 0.94)), (-wide * 0.52, high * 0.40)]
        M = T((k - 1.0) * 0.27 + p.dice.uniform(-0.05, 0.05), 0, p.dice.uniform(-0.10, 0.12)) @ Matrix.Rotation(-p.dice.uniform(0.30, 0.55), 4, "X") @ Matrix.Rotation((k - 1) * -0.24 + p.dice.uniform(-0.1, 0.1), 4, "Z") @ Matrix.Rotation(p.dice.uniform(-0.4, 0.4), 4, "Y") @ Matrix.Rotation(-math.pi / 2, 4, "X")
        p.tone = p.dice.uniform(0.92, 1.08)
        _laje(p, poly, 0.17, M, "stone1", "stone2")
    p.tone = 1.0
    for k in range(13):
        a = p.dice.uniform(0, TAU)
        r = p.dice.uniform(0.28, 0.62)
        size = p.dice.uniform(0.045, 0.115)
        crag(p, "stone%d" % p.dice.integers(1, 4), (math.cos(a) * r, size * 0.45, math.sin(a) * r * 0.75), size, cuts=9, level=2)
    return p


def _tabua(p, long_, wide, thick, m, teeth=5, both=False):
    """Uma tábua do convés partida: inteira a -Z, com a ponta rachada a +Z."""
    x = np.linspace(-wide / 2, wide / 2, teeth * 2 + 1)
    z = long_ + np.where(np.arange(len(x)) % 2 == 1, p.dice.uniform(0.02, 0.16, len(x)), p.dice.uniform(-0.12, 0.0, len(x)))
    end = np.zeros(len(x)) if not both else -np.where(np.arange(len(x)) % 2 == 1, p.dice.uniform(0.0, 0.12, len(x)), p.dice.uniform(-0.10, 0.0, len(x)))
    n = len(x)
    rows = 7
    V, F, pick = [], [], []
    e = 0.010
    for h, sgn in ((thick / 2, 1), (-thick / 2, -1)):
        base = len(V)
        for j in range(rows):
            t = j / (rows - 1)
            for i in range(n):
                edge = 1 if i in (0, n - 1) else 0
                V.append((x[i], h - sgn * e * edge - sgn * 0.35 * thick * max(t - 0.86, 0) / 0.14 * (0.3 + 0.7 * (i % 2)), end[i] + (z[i] - end[i]) * t))
        G = quads(rows, n) + base
        F.append(G)
        pick += [0 if q < (rows - 2) * (n - 1) else 1 for q in range((rows - 1) * (n - 1))] * 2
    V = np.array(V)
    k = rows * n
    i = np.arange(k).reshape(rows, n)
    rim = np.r_[i[0, :-1], i[:-1, -1], i[-1, :0:-1], i[:0:-1, 0]]
    nxt = np.roll(rim, -1)
    F.append(np.r_[np.stack([rim, nxt, nxt + k], 1), np.stack([rim, nxt + k, rim + k], 1)])
    tip = np.r_[np.zeros(n - 1), np.zeros(rows - 1), np.ones(n - 1), np.zeros(rows - 1)]
    pick = np.r_[pick, tip, tip].astype(int)
    F = np.concatenate(F)
    out = []
    mid = V.mean(0)
    a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    fn = np.cross(b - a, c - a)
    half = (rows - 1) * (n - 1) * 2
    F = F.copy()
    F[:half][fn[:half, 1] < 0] = F[:half][fn[:half, 1] < 0][:, ::-1]
    F[half:2 * half][fn[half:2 * half, 1] > 0] = F[half:2 * half][fn[half:2 * half, 1] > 0][:, ::-1]
    side = np.arange(2 * half, len(F))
    bad = side[(fn[side] * ((a + b + c)[side] / 3 - mid) * [1, 0, 1]).sum(1) < 0]
    F[bad] = F[bad][:, ::-1]
    del out
    p.tone = p.dice.uniform(0.86, 1.12)
    p.solid(["deck%d" % p.dice.integers(1, 4), "split"], V, F, m, pick, 32)
    p.tone = 1.0
    if not both:
        for s in (-1, 1):
            q = m @ T(s * wide * 0.28, thick / 2, 0.055)
            rivet(p, "iron", at(q), at(q, 0, 1, 0) - at(q), 0.013, 7)


def lasca(p, where, long_, wide, m=None):
    """Uma lasca de madeira."""
    a = p.dice.uniform(0, TAU, 3)
    M = Matrix.Translation(where) @ Matrix.Rotation(a[0], 4, "Y") @ Matrix.Rotation(p.dice.uniform(-0.5, 0.5), 4, "X")
    bn.hull(p, "split" if p.dice.random() < 0.6 else "deck%d" % p.dice.integers(1, 4), M, [(-wide, 0, 0), (wide, 0.4 * wide, 0), (0, wide, 0.02), (wide * 0.4, 0, long_), (-wide * 0.7, 0.3 * wide, -long_ * 0.7), (0, -wide * 0.4, 0.1 * long_)])


def racha_madeira():
    """O buraco no convés: as tábuas partidas ao meio, levantadas dos dois lados, e as lascas."""
    p = Piece("racha_madeira", 101, 2.0)
    p.fine = 0.02
    for k in range(9):
        x = (k - 4) * 0.205
        reach = math.sqrt(max(1.02 - (x / 1.02) ** 2, 0.06))
        for s in (-1, 1):
            r1 = reach * p.dice.uniform(0.92, 1.06)
            long_ = r1 - p.dice.uniform(0.08, 0.32) * reach
            tilt = p.dice.uniform(0.28, 0.80) * (0.55 + 0.45 * reach)
            M = T(x, 0.020, s * r1) @ Matrix.Rotation(0 if s < 0 else math.pi, 4, "Y") @ Matrix.Rotation(-tilt, 4, "X") @ Matrix.Rotation(p.dice.uniform(-0.10, 0.10), 4, "Z")
            _tabua(p, long_, 0.192, 0.052, M)
    g = circle(26, 1.0)
    rough = p.dice.uniform(-0.02, 0.04, (3, 26))
    rows = [np.c_[g[:, 0] * r, h + rough[i], g[:, 1] * r] for i, (r, h) in enumerate(((0.92, 0.0), (0.55, 0.045), (0.20, 0.050)))]
    V = np.r_[np.concatenate(rows), [[0, 0.05, 0]]]
    k = np.arange(26)
    F = np.r_[quads(3, 26, True), np.stack([k + 52, np.roll(k, -1) + 52, np.full(26, 78)], 1)]
    fn = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    p.solid("under", V, F if fn[:, 1].sum() > 0 else F[:, ::-1], sharp=20)
    for k in range(34):
        a, r = p.dice.uniform(0, TAU), p.dice.uniform(0.05, 1.10) ** 0.8
        lasca(p, (math.cos(a) * r, 0.07 + 0.05 * (1 - r), math.sin(a) * r), p.dice.uniform(0.06, 0.17), p.dice.uniform(0.010, 0.024))
    return p


def cunha_madeira(seed):
    """As tábuas do convés a rebentar para cima, inclinadas para a frente (-Z)."""
    p = Piece("cunha_madeira%d" % seed, 105 + seed, 1.3)
    p.fine = 0.016
    for k in range(5 + seed % 2):
        high = p.dice.uniform(0.62, 1.16)
        M = T((k - 2.2) * 0.175 + p.dice.uniform(-0.03, 0.03), -0.12, p.dice.uniform(-0.14, 0.14)) @ Matrix.Rotation(-p.dice.uniform(0.22, 0.62), 4, "X") @ Matrix.Rotation((k - 2.2) * -0.13 + p.dice.uniform(-0.12, 0.12), 4, "Z") @ Matrix.Rotation(-math.pi / 2, 4, "X")
        _tabua(p, high, 0.182, 0.050, M, both=k % 3 == 2)
    for k in range(16):
        a, r = p.dice.uniform(0, TAU), p.dice.uniform(0.15, 0.62)
        lasca(p, (math.cos(a) * r, 0.05 + 0.20 * p.dice.random(), math.sin(a) * r * 0.7), p.dice.uniform(0.07, 0.19), p.dice.uniform(0.010, 0.022))
    return p


def pedaco(kind):
    """Os estilhaços que saltam: pedra, lasca e sucata miúda (de lado um)."""
    p = Piece("pedaco%d" % kind, 110 + kind, 1.0, sharp=24)
    white = "label"
    if kind == 0:
        crag(p, white, (0, 0, 0), 0.62, (1, 0.8, 0.9), 10, 2)
    elif kind == 1:
        bn.hull(p, white, I, [(-0.16, 0, -0.1), (0.18, 0.06, -0.2), (0.02, 0.20, 0.0), (0.05, -0.06, 0.95), (-0.10, 0.02, -0.85), (0.0, -0.12, 0.1), (0.14, 0.05, 0.4)])
    else:
        prism(p, white, I, [(-0.5, -0.32), (0.2, -0.45), (0.52, 0.05), (0.1, 0.46), (-0.38, 0.30)], 0.20, 0.06)
    return p


# ======================================================================================
# o disparo de cada um
# ======================================================================================
def parafuso():
    """O disparo do ROSCA: um parafuso grosso, de cabeça sextavada, com a rosca inteira."""
    p = Piece("parafuso", 121, 0.5)
    lathe(p, "metal", NOSE, [(0.0, -0.13), (0.034, -0.13), (0.034, 0.120), (0.028, 0.136), (0.010, 0.190), (0.0, 0.196)], 18)
    mtube(p, "trim", sub(NOSE, 0, -0.158, 0), 0.070, 0.056, 6, bevel=0.009)
    lathe(p, "metal", NOSE, [(0.030, -0.132), (0.080, -0.132), (0.082, -0.124), (0.036, -0.116)], 24)
    mtube(p, "dark", sub(NOSE, 0, -0.187, 0), 0.036, 0.006, 6)
    w = np.linspace(0, 11.5 * TAU, 11 * 14 + 8)
    y = -0.100 + 0.250 * w / w[-1]
    r = np.interp(y, [-0.10, -0.085, 0.118, 0.150], [0.030, 0.036, 0.036, 0.020])
    drag(p, "metal", [tuple(at(NOSE, math.cos(a) * q, h, math.sin(a) * q)) for a, q, h in zip(w, r, y)], np.array([(-0.006, -0.0075), (0.0125, 0.0), (-0.006, 0.0075)]), front=tuple(at(NOSE, 1, 0, 0)), sharp=30)
    mring(p, "hot", sub(NOSE, 0, -0.112, 0), 0.0375, 0.0055, 22, 6)
    return p


def chave():
    """A chave do ROSCA, do tamanho de um braço: o cabo em viga com fitas da cor dele, a boca aberta à frente e o anel atrás."""
    p = Piece("chave", 131, 1.0, sharp=36)
    m = NOSE
    ys = np.linspace(-0.40, 0.33, 12)
    drag(p, "steel", [tuple(at(m, 0, y, 0)) for y in ys], rect(0.112, 0.054, 0.016), np.interp(ys, [-0.40, 0.33], [0.90, 1.22]))
    for s in (-1, 1):
        drag(p, "trim", [tuple(at(m, 0, y, s * 0.0265)) for y in (-0.300, -0.285, 0.205, 0.220)], rect(0.054, 0.014, 0.005), np.array([0.6, 1, 1, 0.6]))
        for y in (-0.255, 0.175):
            rivet(p, "bright", at(m, 0, y, s * 0.0335), at(m, 0, 0, s) - at(m), 0.013, 8)
    for y, k in ((-0.345, 0.93), (0.275, 1.18)):        # as cintas gastas
        drag(p, "hazard", [tuple(at(m, 0, y + d, 0)) for d in (-0.026, -0.020, 0.020, 0.026)], rect(0.124, 0.066, 0.02), np.array([0.9, 1, 1, 0.9]) * k)
    turn, R, w = math.radians(16), 0.185, 0.082        # a boca, virada de lado como nas chaves a sério
    a = np.linspace(math.asin(w / R), TAU - math.asin(w / R), 30)
    poly = [(math.sin(q) * R, math.cos(q) * R * 1.02) for q in a] + [(-w, 0.02), (-w * 0.55, -0.058), (w * 0.55, -0.058), (w, 0.02)]
    c, z = math.cos(turn), math.sin(turn)
    head = [(x * c + y * z, 0.455 - x * z + y * c) for x, y in poly]
    prism(p, "steel", m, head[::-1], 0.092, 0.012)
    for s in (-1, 1):
        lathe(p, "dark", frame(at(m, 0, 0.300, s * 0.046), at(m, 0, 0, s) - at(m)), [(0.040, -0.01), (0.040, 0.004), (0.034, 0.008), (0.0, 0.008)], 20)
    n = 48                                               # o anel de doze cantos
    t = np.arange(n) / n * TAU
    deep = 0.070 + 0.010 * (np.abs(((t / TAU * 12) % 1) - 0.5) * 2)
    rows = [np.c_[np.cos(t) * r, np.full(n, y), np.sin(t) * r] for r, y in ((deep, -0.030), (deep, 0.030), (deep + 0.010, 0.040), (np.full(n, 0.128), 0.040), (np.full(n, 0.138), 0.030), (np.full(n, 0.138), -0.030), (np.full(n, 0.128), -0.040), (deep + 0.010, -0.040))]
    V, F = np.array(rows).reshape(-1, 3), quads(8, n, True, True)
    if (np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]) * V[F].mean(1)).sum() < 0:
        F = F[:, ::-1]
    p.solid("steel", V, F, T(*at(m, 0, -0.500, 0)), sharp=34)
    return p


def porca():
    """A porca gigante: sextavada, com a rosca por dentro, ferrugem nos cantos e uma risca da cor dele."""
    p = Piece("porca", 132, 1.2, sharp=34)
    n, R, r_in, h, c = 72, 0.56, 0.300, 0.46, 0.045
    t = np.arange(n) / n * TAU
    hexa = R * math.cos(math.pi / 6) / np.cos((t % (TAU / 6)) - math.pi / 6)
    soft = np.minimum(hexa, R * 0.945)
    rows = [np.c_[np.cos(t) * r, np.full(n, y), np.sin(t) * r] for r, y in ((np.full(n, r_in), -h / 2 + c), (np.full(n, r_in), h / 2 - c), (np.full(n, r_in + c), h / 2), (soft - 0.030, h / 2), (hexa, h / 2 - 0.060), (hexa, -h / 2 + 0.060), (soft - 0.030, -h / 2), (np.full(n, r_in + c), -h / 2))]
    V, F = np.array(rows).reshape(-1, 3), quads(8, n, True, True)
    if (np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]) * (V[F].mean(1) * [1, 0.4, 1])).sum() < 0:
        F = F[:, ::-1]
    ferrugem(p, "steel", V, F, None, cut=0, sharp=30, share=0.30, freq=3.2)
    w = np.linspace(0, 6.0 * TAU, 6 * 36)                # a rosca
    drag(p, "dark", np.stack([np.cos(w) * r_in, -h / 2 + 0.05 + (h - 0.10) * w / w[-1], np.sin(w) * r_in], 1), np.array([(-0.014, -0.020), (0.020, 0.0), (-0.014, 0.020)]), front=(-1, 0, 0), sharp=30)
    for s in (-1, 1):
        mring(p, "trim", T(0, s * (h / 2 + 0.001), 0), 0.415, 0.012, 54, 6)
    for k in range(6):
        a = (k + 0.5) / 6 * TAU
        letra(p, "label", (math.cos(a) * R * 0.868, 0, math.sin(a) * R * 0.868), (math.cos(a), 0, math.sin(a)), (0, 1, 0), "10", 0.17, 0.010)
    return p


def punho(name="punho_d", side=1, seed=141):
    """O punho do MAGNUS, feito do que ele apanhou no chão: vigas, um tubo, uma mola e um parafuso por dedos, uma roda dentada nas costas e o íman no meio.
    Aponta para -Z; o da esquerda é o mesmo visto ao espelho."""
    p = Piece(name, seed, 1.0, sharp=38, metal="steel", dark="iron")
    p.put = Matrix.Diagonal((side, 1, 1, 1))
    q = Velho(p, 0.46, 5.0, 0)
    # A mão: três chapas grossas mal encaixadas umas nas outras, com os parafusos à vista.
    mbox(q, "iron2", sub(I, 0.0, 0.055, 0.02, rot=(4, 0, 0)), (0.62, 0.22, 0.52), 0.03, 1)
    mbox(q, "steel", sub(I, -0.05, -0.085, 0.08, rot=(-5, 5, 2)), (0.52, 0.18, 0.40), 0.03, 1)
    mbox(q, "hazard", sub(I, 0.14, 0.165, 0.05, rot=(6, -9, -4)), (0.30, 0.06, 0.36), 0.015, 1)
    mbox(q, "iron2", sub(I, -0.20, 0.155, 0.11, rot=(3, 12, 5)), (0.24, 0.07, 0.30), 0.015, 1)
    for u, w in ((0.05, -0.08), (0.24, -0.06), (0.05, 0.18), (0.23, 0.20), (-0.27, 0.02), (-0.13, 0.21)):
        rivet(p, "bright", (u, 0.190, w), (0, 1, 0), 0.026, 6)
    # As costas: a roda dentada e o íman aceso.
    roda(p, "steel", sub(I, -0.02, 0.215, 0.06, rot=(6, 8, 0)), 0.120, 0.170, 0.212, 13, 0.070, 0.010, (4,), share=0.35, freq=6)
    mring(p, "hot", sub(I, -0.02, 0.245, 0.06, rot=(6, 8, 0)), 0.098, 0.020, 26, 6)
    lathe(p, "dark", sub(I, -0.02, 0.215, 0.06, rot=(6, 8, 0)), [(0.0, 0.052), (0.045, 0.050), (0.062, 0.036), (0.066, -0.02)], 22)
    # Os nós: um veio comprido com quatro rolamentos.
    xs = (-0.235, -0.080, 0.078, 0.232)
    mtube(p, "bright", sub(I, 0, 0.065, -0.285, rot=(0, 0, 90)), 0.034, 0.70, 8)
    for x, r in zip(xs, (0.088, 0.100, 0.098, 0.084)):
        mtube(q, "steel", sub(I, x, 0.065, -0.285, rot=(0, 0, 90)), r, 0.128, 14, bevel=0.014)
        mring(p, "dark", sub(I, x, 0.065, -0.285, rot=(0, 0, 90)), r + 0.002, 0.012, 16, 4)
    for s in (-1, 1):
        nut(p, "bright", (s * 0.345, 0.065, -0.285), (s, 0, 0), 0.050)
    # Os dedos, cada um da sua coisa: viga em I, tubo com flange, amortecedor de mola, parafuso.
    x = xs[0]
    for w in (-0.052, 0.052):
        mbox(q, "iron2", sub(I, x, -0.105, -0.390 + w, rot=(3, 0, 0)), (0.130, 0.270, 0.026), 0.006, 1)
    mbox(q, "iron2", sub(I, x, -0.105, -0.390, rot=(3, 0, 0)), (0.030, 0.270, 0.100), 0.004, 1)
    x = xs[1]
    lathe(q, "steel", sub(I, x, -0.105, -0.400, rot=(4, 0, 0)), [(0.0, -0.150), (0.062, -0.150), (0.062, -0.118), (0.052, -0.110), (0.052, 0.085), (0.074, 0.092), (0.074, 0.120), (0.052, 0.126), (0.050, 0.150)], 12)
    x = xs[2]
    mtube(p, "bright", sub(I, x, -0.105, -0.400, rot=(4, 0, 0)), 0.030, 0.30, 8)
    w = np.linspace(0, 5.5 * TAU, 5 * 11)
    drag(p, "hazard", [tuple(at(sub(I, x, -0.105, -0.400, rot=(4, 0, 0)), math.cos(a) * 0.054, -0.130 + 0.250 * a / w[-1], math.sin(a) * 0.054)) for a in w], circle(5, 0.0145))
    x = xs[3]
    mtube(q, "steel", sub(I, x, -0.080, -0.385, rot=(3, 0, 0)), 0.046, 0.260, 12)
    for k in range(6):
        mring(p, "steel", sub(I, x, -0.178 + 0.033 * k, -0.388, rot=(3, 0, 0)), 0.047, 0.010, 12, 4)
    # As falanges dobradas para dentro e as rótulas da frente.
    for x, r in zip(xs, (0.068, 0.076, 0.074, 0.064)):
        mtube(q, "iron2", sub(I, x, -0.250, -0.385, rot=(0, 0, 90)), r, 0.120, 12, bevel=0.012)
        rivet(p, "bright", (x, -0.250, -0.385 - r * 0.98), (0, -0.15, -1), 0.022, 6)
        mbox(q, "steel", sub(I, x, -0.262, -0.230, rot=(-6, 0, 0)), (0.110, 0.100, 0.260), 0.018, 1)
        mbox(p, "dark", sub(I, x, -0.205, -0.115, rot=(-6, 0, 0)), (0.090, 0.060, 0.070), 0.012, 1)
    # O polegar, atravessado à frente: um cotovelo de tubo e um dente de escavadora.
    drag(p, "rust1", curve([(0.300, -0.060, 0.120), (0.430, -0.090, -0.020), (0.445, -0.150, -0.250), (0.330, -0.170, -0.470)], 9), circle(9, 0.066), np.linspace(1.10, 0.88, 9))
    for x, y, z, d in ((0.435, -0.112, -0.120, (0.02, -0.2, -1)), (0.330, -0.170, -0.470, (-0.8, -0.1, -0.6))):
        mring(p, "steel", frame((x, y, z), d), 0.070, 0.016, 14, 5)
    mbox(q, "iron2", sub(I, 0.180, -0.180, -0.505, rot=(0, 14, 0)), (0.300, 0.112, 0.090), 0.022, 1, (0.86, 0.80))
    # O pulso: um cano rasgado com os cabos a sair.
    lathe(q, "iron2", frame((0, -0.02, 0.24), (0, 0, 1)), [(0.205, 0.0), (0.215, 0.030), (0.215, 0.075), (0.190, 0.090), (0.190, 0.210), (0.214, 0.222), (0.214, 0.262), (0.176, 0.268), (0.168, 0.110)], 20)
    lathe(p, "black", frame((0, -0.02, 0.30), (0, 0, 1)), [(0.170, 0.0), (0.0, 0.0)], 16)
    for k in range(8):
        a = k / 8 * TAU + 0.2
        rivet(p, "bright", (math.cos(a) * 0.200, -0.02 + math.sin(a) * 0.200, 0.504), (0, 0, 1), 0.016, 5)
    for k, (role, r) in enumerate((("trim", 0.026), ("dark", 0.030), ("hot", 0.016), ("dark", 0.022))):
        a = k * 1.7 + 0.5
        c, z = math.cos(a) * 0.10, math.sin(a) * 0.10
        drag(p, role, curve([(c, -0.02 + z, 0.36), (c * 1.1, -0.02 + z * 1.1, 0.56), (c * 1.7, -0.07 + z * 1.3, 0.66), (c * 2.4 + 0.02, -0.20 + z, 0.74 - 0.03 * k)], 7), circle(6, r))
    return p


def seringa():
    """O disparo da BATIDA: a ampola com o líquido aceso, a agulha e as aletas."""
    p = Piece("seringa", 122, 0.45)
    lathe(p, "bright", NOSE, [(0.0055, 0.088), (0.0055, 0.176), (0.0, 0.200)], 8)
    lathe(p, "metal", NOSE, [(0.030, 0.056), (0.033, 0.060), (0.033, 0.072), (0.020, 0.080), (0.011, 0.100), (0.0, 0.101)], 18)
    lathe(p, "glow", NOSE, [(0.0, -0.058), (0.0275, -0.058), (0.0275, 0.060), (0.0, 0.060)], 18)
    for y in (-0.030, -0.008, 0.014, 0.036):
        lathe(p, "label", NOSE, [(0.0278, y - 0.0016), (0.0296, y - 0.0012), (0.0296, y + 0.0012), (0.0278, y + 0.0016)], 18)
    for k in range(3):
        a = k / 3 * TAU + 0.5
        mbox(p, "shell", sub(NOSE, math.cos(a) * 0.031, 0.0, math.sin(a) * 0.031, rot=(0, -math.degrees(a), 0)), (0.008, 0.124, 0.014), 0.002, 1)
        b = a + TAU / 6
        fin = sub(NOSE, 0, 0, 0, rot=(0, -math.degrees(b), 0))
        prism(p, "trim", fin, [(0.026, -0.056), (0.062, -0.104), (0.062, -0.140), (0.016, -0.106)], 0.006, 0.0015)
    lathe(p, "shell", NOSE, [(0.0, -0.110), (0.018, -0.110), (0.034, -0.076), (0.034, -0.058), (0.030, -0.055), (0.0, -0.055)], 18)
    mtube(p, "metal", sub(NOSE, 0, -0.124, 0), 0.008, 0.034, 10)
    mtube(p, "trim", sub(NOSE, 0, -0.144, 0), 0.024, 0.010, 16, bevel=0.003)
    return p


def anel():
    """O anel da ÓRBITA, como o de Saturno: quatro faixas de gelo e pó, e as pedras que andam nelas."""
    p = Piece("anel", 151, 2.0, sharp=30)
    for r0, r1, h, role in ((0.600, 0.668, 0.016, "moon3"), (0.684, 0.800, 0.026, "moon1"), (0.812, 0.838, 0.020, "volt"), (0.852, 0.944, 0.022, "moon2"), (0.958, 1.000, 0.012, "trim")):
        lathe(p, role, I, [(r0, -h / 2), (r1, -h / 2), (r1, h / 2), (r0, h / 2), (r0, -h / 2)], 72)
    for k in range(34):
        a, r = k * 2.39996, float(p.dice.uniform(0.63, 0.97))
        crag(p, "moon%d" % p.dice.integers(1, 4), (math.cos(a) * r, float(p.dice.uniform(-0.03, 0.03)), math.sin(a) * r), float(p.dice.uniform(0.018, 0.058)), cuts=8, level=1)
    return p


def pa():
    """Uma pá do desfibrilhador da BATIDA: a chapa que dá o choque, o corpo com a pega, o botão aceso e o fio enrolado. A chapa olha para -Z."""
    p = Piece("pa", 152, 0.6)
    lathe(p, "metal", NOSE, [(0.0, 0.112), (0.150, 0.112), (0.162, 0.100), (0.162, 0.078), (0.0, 0.078)], 34)
    for r in (0.052, 0.098, 0.140):
        mring(p, "glow", sub(NOSE, 0, 0.114, 0), r, 0.0055, 34, 6)
    lathe(p, "shell", NOSE, [(0.0, 0.080), (0.178, 0.080), (0.186, 0.066), (0.180, 0.020), (0.128, -0.022), (0.066, -0.034), (0.0, -0.034)], 34)
    mring(p, "trim", sub(NOSE, 0, 0.056, 0), 0.185, 0.010, 38, 6)
    for s in (-1, 1):
        drag(p, "dark", curve([(s * 0.100, 0.0, 0.000), (s * 0.108, 0.0, 0.080), (s * 0.090, 0.0, 0.145), (0.0, 0.0, 0.152)], 9), circle(10, 0.024))
    mtube(p, "rubber", sub(I, 0, 0, 0.152, rot=(0, 0, 90)), 0.031, 0.150, 14, bevel=0.006)
    for k in range(5):
        mring(p, "dark", sub(I, -0.050 + 0.025 * k, 0, 0.152, rot=(0, 0, 90)), 0.031, 0.004, 14, 5)
    mtube(p, "glow", sub(I, 0.092, 0.018, 0.150), 0.014, 0.024, 12, bevel=0.003)
    for d, w in (((0, 1), 0.10), ((0, -1), 0.10)):          # a cruz, dos dois lados do corpo
        mbox(p, "trim", sub(I, 0, d[1] * 0.146, -0.010, rot=(-d[1] * 38, 0, 0)), (0.070, 0.014, 0.022), 0.003, 1)
        mbox(p, "trim", sub(I, 0, d[1] * 0.146, -0.010, rot=(-d[1] * 38, 0, 0)), (0.022, 0.014, 0.070), 0.003, 1)
    w = np.linspace(0, 6 * TAU, 6 * 10)
    drag(p, "dark", [(math.cos(a) * 0.026 - 0.112, math.sin(a) * 0.026 - 0.02, 0.10 + 0.21 * a / w[-1]) for a in w], circle(5, 0.0085))
    return p


def _cristal(p, m, long_, r, sides=6):
    """Um cristal de obsidiana: as facetas desiguais, a ponta fora do meio e um veio aceso ao longo de duas arestas."""
    a = np.arange(sides) * TAU / sides + p.dice.uniform(-0.20, 0.20, sides)
    wide = r * p.dice.uniform(0.80, 1.20, sides)
    lean = p.dice.uniform(-0.05, 0.05, 2) * long_
    step = [(-0.30, 0.90), (0.0, 1.0), (long_ * 0.34, 0.94), (long_ * 0.66, 0.70), (long_ * 0.86, 0.36), (long_, 0.02)]
    rings = []
    for k, (y, s) in enumerate(step):
        up = np.full(sides, y) + (p.dice.uniform(-0.045, 0.045, sides) * long_ if 1 < k < 5 else 0)
        t = max(y, 0.0) / long_
        rings.append(np.stack([np.cos(a) * wide * s + lean[0] * t * t, up, np.sin(a) * wide * s + lean[1] * t * t], 1))
    p.tone = p.dice.uniform(0.80, 1.30)
    loft(p, "obs%d" % p.dice.integers(1, 3), rings, m, sharp=9)
    p.tone = 1.0
    for k in (0, sides // 2):
        path = [tuple(ring[k] * (1.0, 1.0, 1.0)) for ring in rings[1:]]
        drag(p, "glow", path, circle(5, r * 0.075), scale=np.linspace(1.0, 0.35, len(path)), m=m)


def espinho(seed):
    """Os espinhos do ECLIPSE: obsidiana que rompe o chão, com veios da cor dele e a pedra levantada à volta (+Y para cima)."""
    p = Piece("espinho%d" % seed, 155 + seed, 1.8, sharp=14)
    _cristal(p, sub(I, 0, 0, 0, rot=(p.dice.uniform(-7, 7), 0, p.dice.uniform(-7, 7))), 2.05, 0.185, 7)
    turn = p.dice.uniform(0, TAU)
    for k in range(7):
        a = turn + k / 7 * TAU + p.dice.uniform(-0.25, 0.25)
        far, tilt = p.dice.uniform(0.17, 0.33), p.dice.uniform(16, 44)
        size = p.dice.uniform(0.62, 1.32) * (1.0 - 0.006 * tilt)
        M = T(math.cos(a) * far, 0, math.sin(a) * far) @ Matrix.Rotation(-a, 4, "Y") @ Matrix.Rotation(-math.radians(tilt), 4, "Z")
        _cristal(p, M, size, 0.075 + 0.045 * size, 6)
    for k in range(15):
        a, r = p.dice.uniform(0, TAU), p.dice.uniform(0.30, 0.62)
        size = p.dice.uniform(0.045, 0.125)
        crag(p, "rock%d" % p.dice.integers(1, 4), (math.cos(a) * r, size * 0.40, math.sin(a) * r), size, cuts=9, level=2)
    return p


def dardo():
    """A lança de luz do POENTE: a haste com um fio de fogo enrolado, a folha comprida e as duas asas de chama. A ponta olha para -Z."""
    p = Piece("dardo", 157, 1.6, sharp=24)
    lathe(p, "hot", NOSE, [(0.0, -1.25), (0.012, -1.20), (0.026, -0.92), (0.032, -0.10), (0.034, 0.40), (0.0, 0.46)], 14)
    w = np.linspace(0, 6 * TAU, 6 * 12)
    drag(p, "white_hot", [(math.cos(a) * 0.043, math.sin(a) * 0.043, 1.02 - 1.36 * a / w[-1]) for a in w], circle(5, 0.0095))
    flat = sub(I, 0, 0, 0, rot=(-90, 0, 0))              # o desenho da folha: x para o lado, y para a ponta
    for role, k, thick in (("ember", 1.0, 0.020), ("hot", 0.76, 0.036), ("white_hot", 0.46, 0.052)):
        mid = 0.86
        leaf = [(0.0, 1.36), (0.058, 1.12), (0.104, 0.86), (0.086, 0.62), (0.034, 0.42)]
        poly = [(x * k, mid + (y - mid) * (0.55 + 0.45 * k)) for x, y in leaf]
        prism(p, role, flat, poly + [(-x, y) for x, y in poly[:0:-1]], thick, thick * 0.35)
    for s in (-1, 1):
        for reach, high, role in ((0.36, 0.98, "ember"), (0.25, 0.80, "hot")):
            path = curve([(s * 0.030, 0, -0.34), (s * reach * 0.9, 0, -0.30), (s * reach * 1.15, 0, -0.62), (s * reach * 0.72, 0, -high)], 14)
            drag(p, role, path, circle(8, 1.0), scale=np.stack([np.interp(np.linspace(0, 1, 14), [0, 0.45, 1], [0.026, 0.040, 0.003]), np.interp(np.linspace(0, 1, 14), [0, 0.45, 1], [0.016, 0.018, 0.003])], 1))
    mring(p, "white_hot", sub(NOSE, 0, 0.42, 0), 0.052, 0.012, 20, 7)
    mring(p, "ember", sub(NOSE, 0, -0.96, 0), 0.042, 0.010, 18, 6)
    return p


def bola():
    """O disparo do GANCHO: a bala de canhão em brasa, com a costura da fundição."""
    p = Piece("bola", 123, 0.4, sharp=60)
    V, F = ball_mesh(4)
    n = noise(V * 2.1 + 5.0, 1.0, 3)
    p.solid(["iron", "iron2", "ember", "white_hot"], V * (0.128 - 0.006 * (n[:, None] > 0.56)), F, None, np.digitize(n[F].mean(1), [0.44, 0.585, 0.66]))
    mring(p, "iron2", sub(I, 0, 0, 0, rot=(90, 0, 0)), 0.1275, 0.0045, 40, 6)
    for s in (-1, 1):
        rivet(p, "iron2", (0, s * 0.127, 0), (0, s, 0), 0.017, 10)
    return p


def peso():
    """O disparo do BIGORNA: um peso de ferro de dez toneladas, com a argola."""
    p = Piece("peso", 124, 0.6)
    st = [(0.0, 0.92), (0.014, 1.0), (0.040, 1.0), (0.052, 0.93), (0.205, 0.70), (0.222, 0.66), (0.230, 0.56)]
    loft(p, "dark", [[(x * k, y - 0.13, z * k) for x, z in rect(0.330, 0.270, 0.045)] for y, k in st], sharp=30)
    loft(p, "hazard", [[(x * k, y - 0.13, z * k) for x, z in rect(0.338, 0.278, 0.046)] for y, k in ((0.012, 0.99), (0.016, 1.0), (0.036, 1.0), (0.040, 0.99))], sharp=30)
    for s in (-1, 1):
        n = (0, 0.20, s * 0.98)
        letra(p, "label", (0, 0.002, s * 0.1125), n, (0, 1, -s * 0.2), "10T", 0.078, 0.007)
        for x in (-1, 1):
            rivet(p, "metal", (x * 0.122, -0.052, s * 0.112), n, 0.012, 8)
    lathe(p, "metal", T(0, 0.102, 0), [(0.0, -0.010), (0.046, -0.010), (0.046, 0.004), (0.030, 0.020), (0.0, 0.022)], 16)
    mring(p, "metal", sub(I, 0, 0.158, 0, rot=(90, 0, 0)), 0.050, 0.0135, 26, 9)
    return p


# ======================================================================================
# FAÍSCA: o boneco de treino
# ======================================================================================
def _topo(p, y, r, s):
    """A madeira cortada: clara, com os anéis e uma racha."""
    lathe(p, "split", sub(I, 0, y, 0, rot=(0 if s > 0 else 180, 0, 0)), [(r, -0.004), (r * 0.985, 0.0), (0.0, 0.001)], 20)
    for k, q in enumerate((0.86, 0.68, 0.50, 0.33, 0.17)):
        mring(p, "oak%d" % (1 + k % 2), T((k % 3 - 1) * 0.003, y, (k % 2) * 0.003), r * q, 0.0022, 22, 4)
    mbox(p, "under", sub(I, r * 0.42, y, 0.01, rot=(0, 24, 0)), (r * 0.9, 0.003, 0.006), 0.0, 1)


def boneco0():
    """Meio poste: a casca, a corda à volta e o corte limpo em cima e em baixo."""
    p = Piece("boneco0", 125, 0.7, sharp=34)
    a = np.linspace(0, TAU, 25)[:-1]
    rings = []
    for y in np.linspace(-0.23, 0.23, 9):
        q = np.stack([np.cos(a) * 3, np.full(24, y * 2.0), np.sin(a) * 3], 1)
        r = 0.158 + 0.018 * noise(q, 1.0, 2) + 0.004 * (np.arange(24) % 2)
        rings.append(np.stack([np.cos(a) * r, np.full(24, y), np.sin(a) * r], 1))
    R = np.array(rings)
    kind = np.tile((noise(np.stack([np.cos(a) * 4, np.zeros(24), np.sin(a) * 4], 1) + 3, 1.0, 1) * 4).astype(int) % 4, 8)
    p.solid(["oak1", "oak2", "oak3", "oak4"], R.reshape(-1, 3), outwards(R.reshape(-1, 3), quads(9, 24, True)), None, np.tile(kind, 2))
    for s in (-1, 1):
        _topo(p, s * 0.23, 0.166, s)
    w = np.linspace(0, 3 * TAU, 66)
    rope(p, np.stack([np.cos(w) * 0.184, -0.055 + 0.105 * w / w[-1], np.sin(w) * 0.184], 1), 0.0185, sides=5)
    rope(p, curve([(0.182, -0.055, 0.02), (0.215, -0.09, 0.03), (0.205, -0.15, 0.05), (0.215, -0.20, 0.03)], 12), 0.014, sides=4)
    for k in range(3):       # as marcas dos golpes
        t = 0.7 + k * 0.5
        mbox(p, "split", sub(I, math.cos(t) * 0.168, 0.135 - 0.03 * k, math.sin(t) * 0.168, rot=(0, -math.degrees(t), 28 - 20 * k)), (0.010, 0.012, 0.115), 0.003, 1)
    return p


def boneco1():
    """A cabeça: um tronco redondo com a cara pintada e o lenço de ninja (a cor do lenço é o papel 2)."""
    p = Piece("boneco1", 126, 0.6, sharp=36)
    lathe(p, "oak3", I, [(0.0, -0.200), (0.075, -0.200), (0.128, -0.178), (0.168, -0.110), (0.180, -0.020), (0.176, 0.070), (0.150, 0.146), (0.098, 0.190), (0.040, 0.203), (0.0, 0.204)], 26)
    for y, r in ((-0.125, 0.1625), (0.128, 0.160)):
        mring(p, "oak2", T(0, y, 0), r, 0.0045, 30, 5)
    lathe(p, "trim", I, [(0.176, 0.018), (0.187, 0.022), (0.188, 0.094), (0.176, 0.100)], 30)
    prism(p, "steel", sub(I, 0, 0.058, -0.188), [(-0.072, -0.027), (0.072, -0.027), (0.072, 0.027), (-0.072, 0.027)], 0.012, 0.004)
    for x in (-0.056, 0.056):
        rivet(p, "bright", (x, 0.058, -0.193), (0, 0, -1), 0.007, 8)
    for s in (-1, 1):        # dois olhos em cruz e o risco da boca
        for t in (-42, 42):
            mbox(p, "black", sub(I, s * 0.062, -0.045, -0.168, rot=(-8, -s * 20, t)), (0.056, 0.012, 0.020), 0.002, 1)
        z = np.linspace(0, 1, 9)
        drag(p, "trim", np.stack([s * (0.020 + 0.075 * z), 0.050 - 0.150 * z + 0.02 * np.sin(z * 7), 0.186 + 0.075 * z], 1), rect(0.005, 0.040, 0.0015), np.stack([np.ones(9), np.interp(z, [0, 0.9, 1], [0.8, 1.1, 0.4])], 1), front=(0, 0, 1))
    mbox(p, "black", sub(I, 0, -0.112, -0.160, rot=(-22, 0, 0)), (0.075, 0.010, 0.016), 0.002, 1)
    blob(p, "trim", (0, 0.055, 0.192), (0.028, 0.030, 0.016), detail=10)
    return p


def boneco2():
    """Os braços: um pau atravessado, com corda nas pontas."""
    p = Piece("boneco2", 127, 0.6, sharp=34)
    lathe(p, "oak1", I, [(0.0, -0.40), (0.045, -0.40), (0.052, -0.392), (0.055, -0.10), (0.058, 0.0), (0.055, 0.10), (0.052, 0.392), (0.045, 0.40), (0.0, 0.40)], 14)
    for s in (-1, 1):
        _topo(p, s * 0.401, 0.044, s)
        w = np.linspace(0, 4 * TAU, 60)
        rope(p, np.stack([np.cos(w) * 0.062, s * 0.31 + s * 0.052 * w / w[-1], np.sin(w) * 0.062], 1), 0.0125, sides=4)
    return p


TODAS = {"barril": barril, "corda": corda, "elo": elo, "arpeu": arpeu, "ancora": ancora, "bigorna": bigorna, "placa": placa, "missil": missil, "morteiro": morteiro, "bala": bala, "capsula": capsula,
         "sucata0": sucata0, "sucata1": sucata1, "sucata2": sucata2, "sucata3": sucata3, "sucata4": sucata4, "sucata5": sucata5, "sucata6": sucata6, "peca0": peca0, "peca1": peca1, "peca2": peca2, "peca3": peca3,
         "meteoro0": lambda: meteoro(0), "meteoro1": lambda: meteoro(1), "lua0": lambda: lua(0), "lua1": lambda: lua(1), "lua2": lambda: lua(2), "kunai": kunai, "celula": celula, "sol": sol, "coracao": coracao,
         "broca": broca, "iman": iman, "racha_pedra": racha_pedra, "racha_madeira": racha_madeira, "cunha_pedra0": lambda: cunha_pedra(0), "cunha_pedra1": lambda: cunha_pedra(1),
         "cunha_madeira0": lambda: cunha_madeira(0), "cunha_madeira1": lambda: cunha_madeira(1), "pedaco0": lambda: pedaco(0), "pedaco1": lambda: pedaco(1), "pedaco2": lambda: pedaco(2),
         "parafuso": parafuso, "chave": chave, "porca": porca, "anel": anel, "pa": pa, "espinho0": lambda: espinho(0), "espinho1": lambda: espinho(1), "dardo": dardo, "punho_d": punho, "punho_e": lambda: punho("punho_e", -1, 142), "seringa": seringa, "bola": bola, "peso": peso, "boneco0": boneco0, "boneco1": boneco1, "boneco2": boneco2}


def main():
    names = [a for a in sys.argv[1:] if not a.startswith("--")]
    began = time.time()
    pieces = []
    for name in names or TODAS:
        t = time.time()
        pieces.append(TODAS[name]())
        if time.time() - t > 1.5:
            print(name, round(time.time() - t, 1), "s")
    print("modeladas em", round(time.time() - began, 1), "s")
    if "--sem-luz" not in sys.argv:
        bake(pieces)
        print("luz cozida em", round(time.time() - began, 1), "s")
    write(pieces, OUT, "luta_pecas.py")


if __name__ == "__main__":
    main()
