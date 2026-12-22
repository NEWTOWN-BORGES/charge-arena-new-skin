"""HÉLIO POENTE novo: o HÉLIO corrompido, o vilão da história difícil, sobre o corpo do HÉLIO novo (helio_novo.py).

    python3 tools/blender/helio_poente.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

Para salvar o estádio, o HÉLIO engoliu a singularidade do ECLIPSE; ela ficou-lhe no peito e foi-o comendo por dentro. É
um anjo caído: o mesmo cavaleiro, em vermelho de poente, ouro queimado e obsidiana.

- às costas, enorme, o sol negro: um disco de obsidiana com a borda a arder, o horizonte aceso na metade de baixo e
  dezasseis labaredas de ouro que andam à roda dele;
- no peito, o sol da equipa é agora um buraco negro, e a luz sai pelas rachas da armadura toda;
- a auréola partiu-se: um aro torto por cima da cabeça, com um bocado caído;
- a coroa de louros ardeu e ficou em labaredas; o penacho é de fogo e as penas do elmo são chifres;
- as penas das asas estão queimadas, pretas, com a nervura em brasa;
- do ombro esquerdo crescem-lhe cristais da singularidade;
- o escudo é a rodela do poente, com meio sol a afundar-se; e a espada fez-se em chama, a Lança do Poente.
"""
import math
import random
import sys
from contextlib import contextmanager
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import helio_novo as hn  # noqa: E402
import robo_novo_cena as cena  # noqa: E402
from batida_novo import facing  # noqa: E402
from bigorna_novo import mtube  # noqa: E402
from bit_novo import T, dome, hose  # noqa: E402
from broto_novo import lerp, stem  # noqa: E402
from faisca_novo import both, gem  # noqa: E402
from helio_novo import (ANKLE, ARM_FAR, ARM_FROM, ARM_LOOK, ARM_PIECES, CLOSE_UPS, ELBOW, HEIGHT, HIDE, HIP, ID, KNEE, PAULDRON, SHOULDER, SHOW, SKULL,  # noqa: E402,F401
                        TRUNK, WRIST, X, Y, Z, arm_motion, bones, border, ccw, chest, enamel, front, inlay, rise, side_x)
from magnus_novo import slab  # noqa: E402
from magnus_solar import FLAT  # noqa: E402
from mech_kit import at, frame, lathe, mring, sub  # noqa: E402

NAME = "HELIO_POENTE"
PALETTE = {
    "shell": "701a12", "trim": "b57022", "dark": "1a1013", "metal": "85736b", "rubber": "0d090a", "screen": "070304",
    "glow": "ff5a14", "team": "72ddc6", "hazard": "120b10", "label": "d9a05a", "rust": "6a3516",
}
FINISH = {"metal": (0.34, 0.90), "shell": (0.34, 0.20), "trim": (0.32, 0.92), "hazard": (0.14, 0.30), "label": (0.45, 0.0), "rust": (0.42, 0.85), "dark": (0.50, 0.15), "rubber": (0.80, 0.0)}


def finish(mats):
    """Nos renders: brasa."""
    bsdf = mats["glow"].node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.50, 0.03, 0.0, 1)
    bsdf.inputs["Emission Color"].default_value = (1.0, 0.060, 0.002, 1)
    bsdf.inputs["Emission Strength"].default_value = 1.0


# Uma labareda: a gota torta, com a ponta para o lado (largura e altura até 1).
TONGUE = ((-0.42, 0.0), (0.42, 0.0), (0.50, 0.14), (0.44, 0.32), (0.26, 0.50), (0.20, 0.66), (0.30, 0.82), (0.52, 1.0), (0.06, 0.88), (-0.14, 0.70), (-0.26, 0.52), (-0.46, 0.32), (-0.52, 0.14))


def tongue(p, m, width, height, thick=0.012, role="trim", core=True, side=1):
    """Uma labareda chata (`m`: Y para a ponta, Z para a face), com a brasa por dentro."""
    outline = lambda k, y0: [(side * x * width * k, y0 + y * height * k) for x, y in TONGUE]
    bn.prism(p, role, m, outline(1.0, 0.0), thick, min(0.0016, thick * 0.2) if bn.rk.DETAIL >= 1 else 0.0)
    if core:
        bn.prism(p, "glow", m, outline(0.52, height * 0.08), thick * 1.35, 0.0)


# ---- as rachas: onde havia raios de ouro, a luz sai pelo esmalte partido ----
def fissure(p, f, pts, w0, w1, lift, role="glow"):
    for k, (a, b) in enumerate(zip(pts, pts[1:])):
        n = len(pts) - 1
        inlay(p, f, a, b, lerp(w0, w1, k / n), lerp(w0, w1, (k + 1) / n), lift, 0.0016, role)


def broken_line(a, b, dice, bend, n):
    """De `a` a `b` aos ziguezagues."""
    d = (b[0] - a[0], b[1] - a[1])
    ln = math.hypot(*d) or 1.0
    out = [a]
    for k in range(1, n):
        t, j = (k + dice.uniform(-0.25, 0.25)) / n, (1 if k % 2 else -1) * bend * dice.uniform(0.4, 1.0)
        out.append((a[0] + d[0] * t - d[1] / ln * j, a[1] + d[1] * t + d[0] / ln * j))
    return out + [b]


def beams(p, f, poly, centre, degs, near, w0, lift, w1=0.0006, high=0.0028, far=9.0):
    poly = ccw(poly)
    inside = hn.within(poly)
    cuts = [((a[1] - b[1], b[0] - a[0]), (a[1] - b[1]) * a[0] + (b[0] - a[0]) * a[1]) for a, b in zip(poly, poly[1:] + poly[:1])]
    dice = random.Random(int(abs(sum(degs)) * 7 + near * 1e4))
    del inside
    for k, deg in enumerate(degs):
        deg += dice.uniform(-5, 5)
        c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
        hit = [d for d in (near * 0.92 + 0.003 * i for i in range(260)) if d <= far and all(n[0] * (centre[0] + d * c) + n[1] * (centre[1] + d * s) >= g for n, g in cuts)]
        if len(hit) < 6 or k % 3 == 2:
            continue
        a, b = hit[0], lerp(hit[0], hit[-1], dice.uniform(0.62, 1.0))
        pts = broken_line((centre[0] + a * c, centre[1] + a * s), (centre[0] + b * c, centre[1] + b * s), dice, 0.0050 + 0.03 * (b - a), 5)
        fissure(p, f, pts, w0 * 0.72, w1, lift)


def sun(p, m, r_, count=12, long=0.62, short=0.34, role="trim", depth=None, lens=True):
    """Onde havia um sol, um eclipse: o disco negro, a borda em brasa e os raios de ouro queimado."""
    d = depth or r_ * 0.24
    hn.rays(p, role, m, r_ * 0.96, r_ * (1 + long), r_ * (1 + short), count, 360 / count * 0.36, d * 1.2)
    segs = 34 if r_ > 0.040 else 22
    lathe(p, role, m @ FLAT, [(r_ * 1.01, 0.0), (r_ * 1.01, d * 0.8), (r_ * 0.90, d * 1.3), (r_ * 0.78, d * 1.2), (r_ * 0.74, d * 0.6)], segs)
    if lens:
        mring(p, "glow", sub(m, 0, 0, d * 1.05) @ FLAT, r_ * 0.70, r_ * 0.085, segs - 4, 7)
    lathe(p, "hazard", sub(m, 0, 0, d * 0.4) @ FLAT, [(r_ * 0.68, 0.0), (r_ * 0.52, d * 0.6), (0.0, d * 1.0)], segs - 4)


def emblem(p):
    """O sol da equipa engolido pela singularidade: um buraco negro, com o anel em brasa inclinado."""
    m = facing(TRUNK.point(-90, hn.SUN_Y, 0.0160), TRUNK.normal(-90, hn.SUN_Y))
    r_ = hn.SUN_R
    mtube(p, "rust", sub(m, 0, 0, -0.0060) @ FLAT, r_ * 1.16, 0.0240, 40, bevel=0.003)
    for k in range(16):                                 # os raios do sol, torcidos e partidos
        if k in (3, 4, 9, 14):
            continue
        q = sub(m, 0, 0, 0.0100) @ Matrix.Rotation(math.radians(22.5 * k), 4, "Z")
        tongue(p, q @ T(0, r_ * 0.96, 0), 0.0190, r_ * (0.66 if k % 2 else 0.46), 0.0110, core=False)
    lathe(p, "trim", sub(m, 0, 0, 0.0050) @ FLAT, [(r_, 0.0), (r_ * 1.02, 0.0100), (r_ * 0.92, 0.0160), (r_ * 0.80, 0.0150), (r_ * 0.76, 0.0050)], 40)
    dome(p, "hazard", sub(m, 0, 0, 0.0080) @ FLAT, r_ * 0.74, 0.0240, 32)
    mring(p, "glow", sub(m, 0, 0, 0.0150) @ FLAT, r_ * 0.72, 0.0050, 40, 8)
    mring(p, "glow", sub(m, 0, 0, 0.0330) @ Matrix.Rotation(math.radians(24), 4, "Z") @ Matrix.Rotation(math.radians(68), 4, "X") @ FLAT, r_ * 0.62, 0.0034, 40, 8)


# ---- o elmo do anjo caído ----
def halo(p):
    """A auréola partida: um aro torto por cima da cabeça, com um bocado caído."""
    c, r_ = Vector((0, 2.3150, -0.0300)), 0.1550
    ring = T(*c) @ Matrix.Rotation(math.radians(-13), 4, "X") @ Matrix.Rotation(math.radians(8), 4, "Z")
    for m, a0, a1 in ((ring, -46, 196), (ring @ T(-0.0300, -0.0560, 0.0160) @ Matrix.Rotation(math.radians(20), 4, "Z") @ Matrix.Rotation(math.radians(-16), 4, "X"), 214, 262)):
        n = max(4, int((a1 - a0) / 9))
        pts = [at(m, r_ * math.cos(math.radians(lerp(a0, a1, k / n))), 0, r_ * math.sin(math.radians(lerp(a0, a1, k / n)))) for k in range(n + 1)]
        stem(p, "trim", pts, 0.0130, 0.0130, 10, 0.02)
        inner = [q.lerp(at(m, 0, 0, 0), 0.055) for q in pts]
        stem(p, "glow", inner, 0.0085, 0.0085, 8, 0.02)
        for q, d in ((pts[0], pts[0] - pts[1]), (pts[-1], pts[-1] - pts[-2])):           # as pontas partidas
            gem(p, "trim", frame(q, d), [(x * 0.0130, 0, z * 0.0130) for x, z in ((1, 0), (0, 1), (-1, 0), (0, -1))] + [(0.0060, 0.0260, 0.0040), (-0.0070, 0.0140, -0.0040)], 0.0)


def plume(p):
    """O penacho em fogo: labaredas de ouro queimado e brasa, deitadas para trás, da testa à nuca."""
    c, ry, rz = Vector((0, 2.0300, -0.0560)), 0.1300, 0.1420
    on = lambda a: Vector((0, c.y + ry * math.sin(math.radians(a)), c.z - rz * math.cos(math.radians(a))))
    hose(p, [on(a) for a in range(34, 206, 14)], 0.0165, "trim", 10)
    for k in range(9):
        t = k / 8
        a = lerp(50, 192, t)
        n = Vector((0, math.sin(math.radians(a)) / ry, -math.cos(math.radians(a)) / rz)).normalized()
        back_ = Vector((0, n.z, -n.y))
        back_ = back_ if a > 90 or back_.z > 0 else -back_
        lean = math.radians(lerp(20, 52, t))
        ln = 0.0900 + 0.0900 * math.sin(math.pi * min(1.0, 0.18 + 0.66 * t)) ** 0.9
        m = frame(on(a), n * math.cos(lean) + back_ * math.sin(lean), X)
        side = 1 if (m.to_3x3() @ X).dot(back_) > 0 else -1
        tongue(p, m, 0.0640, ln, 0.0130 + 0.0030 * (k % 2), side=side)


def laurels(p, s):
    """Dos louros ficou uma coroa de labaredas, a mais alta sobre a gema."""
    spots = ((-88.5, 0.1050), (-66, 0.0860), (-44, 0.0700), (-22, 0.0560)) if s > 0 else ((-66, 0.0860), (-44, 0.0700), (-22, 0.0560))
    for d, ln in spots:
        d = d if s > 0 else 180 - d
        q, n = SKULL.point(d, rise(d) - 0.0060, 0.0150), SKULL.normal(d, 2.03)
        n = Vector((n.x, 0, n.z)).normalized()
        tongue(p, facing(q, n + Y * -0.10), 0.0400, ln, 0.0130, side=s)


def fins(p, s, ear):
    """Em vez das penas, dois chifres para trás e para cima."""
    for lean, ln, r_ in ((30, 0.2300, 0.0190), (76, 0.1500, 0.0150)):
        a, b = math.radians(lean), math.radians(lean - 34)
        d0, d1 = Vector((-s * math.sin(a), math.cos(a), 0.10)), Vector((-s * math.sin(b), math.cos(b), 0.20))
        pts = [Vector((0, 0, 0.0100)), Vector((0, 0, 0.0100)) + d0 * ln * 0.45, Vector((0, 0, 0.0100)) + d0 * ln * 0.45 + d1 * ln * 0.55]
        stem(p, "hazard", [at(ear, *q) for q in pts], r_, 0.0015, 10)
        mring(p, "glow", ear @ frame(pts[0] + d0 * ln * 0.10, d0), r_ * 0.96, 0.0032, 18, 6)
        mring(p, "trim", ear @ frame(pts[0] + d0 * ln * 0.19, d0), r_ * 0.94, 0.0040, 18, 6)


def preview_face(p):
    """Só para os renders: os olhos do sol poente, cortados a direito pelo sobrolho, com a pupila em fenda."""
    from broto_novo import oval
    for side in (-1, 1):
        cap = lambda a, k: min(math.sin(a), 0.10 + 0.62 * math.cos(a) * k)
        oval(p, "glow", ID, lambda x, y, side=side: front(side * (0.0520 + 0.0290 * x), 1.9720 + 0.0230 * y, 0.0046), (0, 0, -1), lambda a: (math.cos(a), max(-0.86, cap(a, 1.0))), 0.0030, 0.0003, 44, 3)
        oval(p, "screen", ID, lambda x, y, side=side: front(side * (0.0500 + 0.0048 * x), 1.9670 + 0.0170 * y, 0.0054), (0, 0, -1), None, 0.0030, 0.0003, 24, 2)


# ---- as asas queimadas ----
BURNT = ((-0.34, 0.0), (-0.80, 0.20), (-0.96, 0.46), (-0.80, 0.70), (-0.42, 0.90), (0.34, 1.0), (0.50, 0.78), (0.72, 0.50), (0.74, 0.22), (0.34, 0.0))


# ---- o escudo e a lança ----
def shield(p, F):
    """A rodela do poente: meio sol a afundar-se no horizonte de brasa, com a borda em labaredas."""
    m = F @ T(0.1080, -0.1500, -0.0100) @ Matrix.Rotation(math.radians(24), 4, "Y")
    R, hole = 0.2050, 0.0260
    bulge = lambda x, y: hole * math.sqrt(max(0.0, 1 - (x * x + y * y) / (R * R * 1.10)))
    f = lambda x, y, h: at(m, bulge(x, y) + h, y, x)
    ring = [(R * math.cos(math.tau * k / 40), R * math.sin(math.tau * k / 40)) for k in range(40)]
    enamel(p, f, ring, 0.0, 0.034)
    face = m @ Matrix.Rotation(math.radians(90), 4, "Y")                # Z para fora
    lathe(p, "trim", m @ Matrix.Rotation(math.radians(-90), 4, "Z"), [(R - 0.0060, 0.0060), (R + 0.0060, 0.0160), (R + 0.0200, 0.0080), (R + 0.0200, -0.0100), (R - 0.0040, -0.0120)], 48)
    lathe(p, "dark", m @ Matrix.Rotation(math.radians(-90), 4, "Z"), [(R - 0.0040, -0.0110), (0.0, -0.0080)], 40)
    for k in range(14):
        q = face @ Matrix.Rotation(math.tau * k / 14, 4, "Z")
        tongue(p, q @ T(0, R + 0.0120, 0), 0.0420, 0.0660 if k % 2 else 0.0480, 0.0120, core=False)
    # O sol, metade acima do horizonte, e os seus raios.
    flat = lambda x, y, h: f(x, y, h)
    horizon = -0.0100
    dawn = [(0.0920 * math.cos(math.pi * k / 18), horizon + 0.0920 * math.sin(math.pi * k / 18)) for k in range(19)]
    enamel(p, flat, dawn, 0.0040, 0.030, "glow")
    border(p, "trim", flat, dawn, 0.0070, 0.0080, 0.0070, 0.030)
    for k in range(7):
        a = math.pi * (k + 0.5) / 7
        inlay(p, flat, (0.1080 * math.cos(a), horizon + 0.1080 * math.sin(a)), (0.1660 * math.cos(a), horizon + 0.1660 * math.sin(a)), 0.0100, 0.0008, 0.0010, 0.0050)
    for k, (y, w) in enumerate(((-0.0420, 0.0044), (-0.0740, 0.0062), (-0.1080, 0.0080), (-0.1440, 0.0098))):
        half = math.sqrt(R * R - y * y) - 0.0160
        inlay(p, flat, (-half, y), (half, y), w, w, 0.0010, 0.0030, "glow")
    for v in (-0.0700, 0.0700):
        slab(p, "metal", sub(F, 0.0800, -0.1500 + v, 0), (0.0600, 0.0260, 0.0400), 0.0060)


def half_blade(p, F, s):
    """Metade da lâmina em chama: aço escuro, o gume às ondas e a brasa por dentro."""
    m = F @ T(*hn.PIVOT)
    L = hn.BLADE
    waves = [(0.0260, 0.0330), (0.0700, 0.0520), (0.1500, 0.0340), (0.1900, 0.0520), (0.2650, 0.0300), (0.3000, 0.0450), (0.3700, 0.0240), (0.4000, 0.0350), (0.4650, 0.0140), (L, 0.0040)]
    for (v0, w0), (v1, w1) in zip(waves, waves[1:]):
        gem(p, "metal", m, [(u, v, s * 0.0030) for v in (v0, v1) for u in (-0.0080, 0.0080)] + [(u, v, s * min(w, 0.0160)) for v, w in ((v0, w0), (v1, w1)) for u in (-0.0068, 0.0068)] + [(0, v0, s * w0), (0, v1, s * w1)], 0.0)
    gem(p, "trim", m, [(u, v, s * w) for u in (-0.0105, 0.0105) for v, w0, w1 in ((0.0200, 0.0030, 0.0170), (0.3600, 0.0030, 0.0110), (L * 0.86, 0.0030, 0.0050)) for w in (w0, w1)], 0.0012)
    slab(p, "glow", sub(m, 0, (0.0300 + L * 0.90) / 2, s * 0.0016), (0.0170, L * 0.90 - 0.0300, 0.0034), 0.0004)
    dome_ = [(math.cos(math.pi * k / 10) * 0.0290, s * math.sin(math.pi * k / 10) * 0.0290) for k in range(11)]
    bn.prism(p, "trim", m @ Matrix.Rotation(math.radians(90), 4, "Y") @ Matrix.Rotation(math.radians(90), 4, "Z"), [(a, -b) for a, b in dome_], 0.0200, 0.0020)


def light_tip(p, m):
    """A ponta da lança: uma chama em brasa."""
    q = m @ Matrix.Rotation(math.radians(90), 4, "Y") @ Matrix.Rotation(math.pi, 4, "X")
    gem(p, "glow", m, [(u, -v, w) for v in (0.1600, 0.4700) for u in (-0.0050, 0.0050) for w in (-0.0150, 0.0150)], 0.0006)
    for side in (-1, 1):
        tongue(p, q @ T(0, 0.4300, 0), 0.0440, 0.1900, 0.0090, "glow", False, side)


# ---- o que cresceu nele ----
def shard(p, base, d, ln, r_, turn=0.0):
    """Um cristal da singularidade: obsidiana, com a brasa na raiz."""
    m = frame(base, d) @ Matrix.Rotation(turn, 4, "Y")
    ring = [(math.cos(math.tau * k / 5) * r_, math.sin(math.tau * k / 5) * r_) for k in range(5)]
    gem(p, "hazard", m, [(x * 0.72, -0.02, z * 0.72) for x, z in ring] + [(x, ln * 0.42, z) for x, z in ring] + [(x * 0.16, ln, z * 0.10) for x, z in ring[:2]], 0.0)
    gem(p, "glow", m, [(x * 1.06, 0.004, z * 1.06) for x, z in ring] + [(x * 0.82, 0.018, z * 0.82) for x, z in ring] + [(x * 0.7, -0.010, z * 0.7) for x, z in ring], 0.0)


def growths(p, where):
    if where == "peito":
        crack = lambda x, y, h: chest(x, y, h)
        for pts in (((0.0100, 1.4960), (0.0260, 1.4600), (0.0120, 1.4300), (0.0320, 1.3940), (0.0220, 1.3640)), ((-0.0200, 1.5020), (-0.0460, 1.4760), (-0.0400, 1.4460), (-0.0720, 1.4240)),
                    ((0.0260, 1.4600), (0.0540, 1.4440), (0.0620, 1.4160))):
            fissure(p, crack, list(pts), 0.0042, 0.0010, 0.0176)
        for pts in (((-0.0300, 1.6640), (-0.0420, 1.6900), (-0.0300, 1.7120), (-0.0460, 1.7340)), ((0.0340, 1.6600), (0.0500, 1.6880), (0.0420, 1.7160), (0.0640, 1.7360))):
            fissure(p, crack, list(pts), 0.0040, 0.0010, 0.0086)
        for base, d, ln, r_ in (((-0.2050, 1.7200, -0.0560), (-0.30, 1, -0.35), 0.1250, 0.0190), ((-0.1700, 1.7500, -0.0100), (-0.10, 1, 0.05), 0.0900, 0.0150), ((-0.2440, 1.6900, -0.0760), (-0.55, 0.7, -0.75), 0.0820, 0.0140)):
            shard(p, Vector(base), Vector(d), ln, r_)
    elif where.startswith("ombro"):
        side = 1 if where.endswith("R") else -1
        M = T(SHOULDER.x * side, SHOULDER.y, SHOULDER.z)
        if side > 0:                                    # à direita, três espigões de ouro
            for x, z, ln in ((0.0500, -0.0760, 0.1000), (0.0880, 0.0020, 0.1350), (0.0560, 0.0820, 0.1000)):
                q = Vector((x, 0.0900, z))
                m = frame(at(M, *q), Vector((x * 5.0, 1.0, z * 3.2 + 0.25)))
                lathe(p, "trim", m, [(0.0240, -0.0100), (0.0220, 0.0160), (0.0120, ln * 0.55), (0.0, ln)], 12)
                mring(p, "glow", sub(m, 0, 0.0180, 0), 0.0220, 0.0040, 16, 6)
        else:                                           # à esquerda, os cristais
            for x, y, z, d, ln, r_, turn in ((-0.0400, 0.1000, 0.0100, (-0.45, 1, 0.12), 0.2300, 0.0300, 0.2), (-0.0980, 0.0600, -0.0300, (-1, 0.75, -0.22), 0.1700, 0.0240, 0.9), (0.0120, 0.1080, 0.0560, (0.02, 1, 0.45), 0.1550, 0.0220, 0.5),
                                              (-0.0560, 0.0880, -0.0820, (-0.40, 0.8, -0.80), 0.1400, 0.0200, 1.4), (-0.0900, 0.0600, 0.0800, (-0.80, 0.8, 0.70), 0.1350, 0.0200, 0.1), (-0.0060, 0.1100, -0.0460, (0.10, 1, -0.30), 0.1050, 0.0160, 0.7)):
                shard(p, at(M, x, y, z), Vector(d), ln, r_, turn)
    elif where == "cabeca":
        for s in (-1, 1):                               # a fornalha por trás das faces
            for k in range(3):
                a, b = front(s * 0.0300, 1.9160 - 0.0150 * k, 0.0126), front(s * (0.0660 - 0.0080 * k), 1.9260 - 0.0150 * k, 0.0126)
                slab(p, "glow", frame(a.lerp(b, 0.5), b - a, front(s * 0.0480, 1.9200, 0.02) - front(s * 0.0480, 1.9200)), (0.0050, (b - a).length, 0.0040), 0.0012)
        fissure(p, lambda x, y, h: front(x, y, h), [(-0.0300, 2.0980), (-0.0460, 2.0840), (-0.0400, 2.0700), (-0.0600, 2.0560)], 0.0034, 0.0010, 0.0090)
        for base, d, ln, r_ in (((-0.0860, 2.0900, 0.0100), (-0.60, 1, 0.45), 0.0900, 0.0140), ((-0.1060, 2.0500, 0.0360), (-1, 0.5, 0.60), 0.0700, 0.0120)):
            shard(p, Vector(base), Vector(d), ln, r_)


# ======================================================================================
# O sol negro, às costas
# ======================================================================================
SUNSET = Vector((0, 1.8300, 0.5800))
DISC = 0.4100


def black_sun(p):
    """O disco: obsidiana abaulada dos dois lados, a borda a arder, o aro de ouro e o horizonte aceso na metade de baixo."""
    m = facing(SUNSET, (0, 0, -1))
    curve = lambda x, y: 0.0560 * math.sqrt(max(0.0, 1 - (x * x + y * y) / (DISC * DISC)))
    prof = [(0.0, -0.0560)] + [(DISC * math.sin(math.radians(a)), -0.0560 * math.cos(math.radians(a))) for a in range(15, 180, 15 if bn.rk.DETAIL >= 1 else 33)] + [(0.0, 0.0560)]
    lathe(p, "hazard", m @ FLAT, prof, 56)
    mring(p, "glow", m @ FLAT, DISC + 0.0100, 0.0170, 64, 10)
    lathe(p, "trim", m @ FLAT, [(DISC + 0.0260, -0.0170), (DISC + 0.0680, -0.0130), (DISC + 0.0760, 0.0), (DISC + 0.0680, 0.0130), (DISC + 0.0260, 0.0170), (DISC + 0.0180, 0.0), (DISC + 0.0260, -0.0170)], 64)
    mring(p, "glow", m @ FLAT, DISC + 0.0980, 0.0062, 64, 8)
    for z in (-1, 1):
        f = lambda x, y, h, z=z: at(m, x, y, z * (curve(x, y) + h))
        for y, w in ((-0.0520, 0.0044), (-0.1080, 0.0076), (-0.1700, 0.0112), (-0.2360, 0.0154), (-0.3050, 0.0196)):
            half = math.sqrt((DISC * 0.94) ** 2 - y * y)
            inlay(p, f, (-half, y), (half, y), w, w, 0.0006, 0.0024, "glow", 0.05)
        dice = random.Random(11 + z)
        for deg in (38, 74, 112, 148):                  # as fendas por onde a luz ainda foge
            c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
            fissure(p, f, broken_line((0.3800 * c, 0.3800 * s), (0.1700 * c, 0.1700 * s), dice, 0.0180, 6), 0.0056, 0.0008, 0.0006)
    # O mastro: dois braços de aço que o seguram à roda das costas.
    for s in (-1, 1):
        a, b = Vector((s * 0.0560, 1.6000, 0.2100)), Vector((s * 0.1100, 1.7000, 0.5300))
        stem(p, "metal", [a, a.lerp(b, 0.5) + Vector((0, -0.0260, 0)), b], 0.0170, 0.0130, 12)
        for t in (0.30, 0.62):
            q = a.lerp(b, t) + Vector((0, -0.0260 * math.sin(math.pi * t), 0))
            mring(p, "trim", frame(q, b - a), 0.0190, 0.0060, 18, 6)


def black_rays(p):
    """As dezasseis labaredas de ouro, todas viradas para o mesmo lado: no jogo andam à roda."""
    m = facing(SUNSET, (0, 0, -1))
    for k in range(16):
        q = m @ Matrix.Rotation(math.tau * k / 16, 4, "Z")
        tongue(p, q @ T(0, DISC + 0.0820, 0), 0.1060 if k % 2 == 0 else 0.0800, 0.2700 if k % 2 == 0 else 0.1700, 0.0170)


CHANGED = ("SPINE", "VANE", "beams", "sun", "emblem", "halo", "plume", "laurels", "fins", "preview_face", "shield", "half_blade", "light_tip", "growths")
SPINE, VANE = "glow", BURNT


@contextmanager
def dressed():
    """O HÉLIO com as peças desta versão no lugar das de antes."""
    saved = {name: getattr(hn, name) for name in CHANGED}
    for name in CHANGED:
        setattr(hn, name, globals()[name])
    try:
        yield hn
    finally:
        for name, value in saved.items():
            setattr(hn, name, value)


def build_body(model, face_role="face"):
    with dressed():
        hn.build_body(model, face_role)
    black_sun(model.part("sol", "peito"))
    black_rays(model.part("labaredas", "peito"))


COMMANDS = {"acao": lambda out: hn.acao(out, sys.modules[__name__])}

if __name__ == "__main__":
    cena.run(sys.modules[__name__])
