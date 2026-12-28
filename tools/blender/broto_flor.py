"""BROTO EM FLOR: a transformação do BROTO na LUTA, sobre o corpo do BROTO novo (broto_novo.py).

    python3 tools/blender/broto_flor.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

Não é o corrompido (esse é o BROTO SELVAGEM): é ele próprio, na primavera. Tudo o que era verde e pequeno cresceu e floriu.
Rosa de cerejeira, marfim, verde-esmeralda e ouro.

- o rebento da cabeça é uma planta alta, com uma flor enorme aberta;
- o visor é o coração de outra flor: uma juba de pétalas a toda a volta da cara;
- do jarro, remendado a ouro, saem quatro flores maiores do que as mãos dele e folhas compridas como asas;
- ombreiras de campânula, saia de pétalas, punhos de pétalas e asas de folha nas botas;
- uma grinalda atravessa-lhe o peito, trepadeiras com flores sobem-lhe pelas pernas e das costas caem duas fitas com botões de luz.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import broto_novo as base  # noqa: E402
import corrupcao as cor  # noqa: E402
import robot_kit as kit  # noqa: E402
import robo_novo_cena as cena  # noqa: E402
from bit_novo import T, ball, dome, hose, limb  # noqa: E402,F401
from broto_novo import (ANKLE, CHEST, CLOSE_UPS, CUP, ELBOW, HC, HEAD, HIP, HR, KNEE, POT, POT_H, SHOULDER, WRIST, arm_motion, bones, leaf, lerp, on_face,  # noqa: E402,F401
                        petals, stem, visor_radius)
from mech_kit import at, frame, mring, sub  # noqa: E402,F401

NAME = "BROTO_EM_FLOR"
HEIGHT = 2.06
ARM_PIECES = ("antebraco", "casca_", "anel_", "petala", "rotor", "cano", "miolo", "funil", "palma", "dedo", "polegar")
PALETTE = {
    "shell": "f0709c", "trim": "fff0dd", "dark": "17402f", "metal": "f0b23c", "rubber": "0f2a20", "screen": "12040c",
    "glow": "ffdf6e", "team": "ffdf6e", "hazard": "a8e0d2", "label": "2f9e58", "rust": "c42a72",
}
FINISH = {"metal": (0.26, 0.95), "shell": (0.34, 0.0), "trim": (0.40, 0.0), "label": (0.42, 0.0), "hazard": (0.16, 0.0), "rust": (0.38, 0.0), "dark": (0.5, 0.0), "rubber": (0.8, 0.0)}
ID = Matrix.Identity(4)
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def finish(mats):
    cor.neon_look(mats, (1.0, 0.70, 0.16), 0.9)


# ======================================================================================
# As flores
# ======================================================================================
def petal(p, role, q, along, up, ln, w, curl=24.0, fold=0.20, thick=0.006, vein=None, veins=2, widest=0.60, tip=0.55):
    was = kit.DETAIL                        # as pequenas levam menos segmentos: são centenas
    kit.DETAIL = was * (1.0 if ln > 0.30 else 0.80 if ln > 0.15 else 0.55 if ln > 0.075 else 0.40)
    leaf(p, role, q, along, up, ln, w, curl, fold, thick, vein, veins, widest, tip)
    kit.DETAIL = was


def flower(p, q, d, size, layers, turn=0.0):
    """Uma flor aberta em `q`, virada para `d`. Cada camada: quantas, papel, comprimento, largura, abertura (0 fechada, 90 no plano),
    curva e a cor da nervura. Devolve o referencial (Y para fora)."""
    m = frame(q, d)
    r3 = m.to_3x3()
    for i, (count, role, ln, w, opening, curl, vein) in enumerate(layers):
        o = math.radians(opening)
        for k in range(count):
            a = math.tau * (k + 0.5 * (i % 2)) / count + turn
            out = Vector((math.cos(a), 0, math.sin(a)))
            petal(p, role, at(m, out.x * 0.10 * size, 0, out.z * 0.10 * size), r3 @ (Y * math.cos(o) + out * math.sin(o)), r3 @ (Y * math.sin(o) - out * math.cos(o)),
                  ln * size, w * size, curl, 0.22, max(0.0032, 0.030 * size), vein, 1)
    return m


def heart(p, m, size, dots=8, long=0.0):
    """O coração aceso, com os estames à volta."""
    dome(p, "glow", sub(m, 0, 0.02 * size, 0), 0.20 * size, 0.17 * size, 18)
    for k in range(dots):
        a = math.tau * k / dots + 0.3
        r_, h = (0.30 + 0.10 * long) * size, (0.24 + long) * size
        tip = at(m, r_ * math.cos(a), h, r_ * math.sin(a))
        stem(p, "metal", [at(m, 0.12 * size * math.cos(a), 0.04 * size, 0.12 * size * math.sin(a)), at(m, 0.8 * r_ * math.cos(a), 0.6 * h, 0.8 * r_ * math.sin(a)), tip], 0.016 * size, 0.010 * size, 5, 0.05)
        ball(p, "glow", tip, 0.036 * size, 8)


PEONY = ((8, "trim", 1.00, 0.72, 82, 26, "shell"), (7, "shell", 0.80, 0.60, 58, 6, None), (6, "rust", 0.56, 0.46, 34, -10, None))
CHERRY = ((5, "trim", 1.00, 0.92, 74, 16, "shell"), (5, "shell", 0.62, 0.52, 48, 0, None))
SUNNY = ((13, "metal", 1.00, 0.36, 84, 14, None), (13, "glow", 0.74, 0.28, 66, 6, None))
LILY = ((6, "shell", 1.05, 0.52, 58, 62, "trim"),)


def bloom(p, q, d, size, kind, turn=0.0):
    m = flower(p, q, d, size, kind, turn)
    if kind is SUNNY:
        dome(p, "rust", sub(m, 0, 0.02 * size, 0), 0.34 * size, 0.16 * size, 20)
        for k in range(9):
            a = math.tau * k / 9
            ball(p, "glow", at(m, 0.20 * size * math.cos(a), 0.150 * size, 0.20 * size * math.sin(a)), 0.034 * size, 8)
        ball(p, "glow", at(m, 0, 0.18 * size, 0), 0.046 * size, 8)
    else:
        heart(p, m, size, 6 if kind is LILY else 8, 0.42 if kind is LILY else 0.0)
    # O cálice, atrás.
    r3 = m.to_3x3()
    for k in range(5):
        a = math.tau * k / 5 + turn
        out = Vector((math.cos(a), 0, math.sin(a)))
        petal(p, "label", at(m, 0, -0.03 * size, 0), r3 @ (out * 0.96 - Y * 0.10), r3 @ (Y * 0.96 + out * 0.10), 0.52 * size, 0.24 * size, 18, 0.2, 0.004, None, 0, 0.45, 1.0)
    return m


def little(p, q, n, size, k=0):
    """As flores pequenas que vivem no corpo: rosa e marfim, uma sim, outra não."""
    a, b = (("trim", "rust"), ("shell", "trim"), ("trim", "shell"))[k % 3]
    m = flower(p, q + n * 0.002, n, size, ((5, a, 1.0, 0.94, 72, 14, None), (5, b, 0.56, 0.50, 50, 0, None)), 0.7 * k)
    dome(p, "glow", sub(m, 0, 0.02 * size, 0), 0.22 * size, 0.18 * size, 12)


def garland(p, surf, M, way, r0=0.0075, r1=0.0045, every=0.060, size=0.030, seed=0, reach=0.6, leaves=True):
    """Uma trepadeira colada ao corpo, com folhinhas e flores. `way`: (graus, altura), e os graus podem dar voltas."""
    pts, nor = [], []
    for (d0, y0), (d1, y1) in zip(way, way[1:]):
        n = max(2, round(abs(d1 - d0) / 22 + abs(y1 - y0) / 0.04))
        for k in range(n):
            got = surf.round(M, lerp(d0, d1, k / n), lerp(y0, y1, k / n), reach)
            if got:
                q = got[0] + got[1] * r0 * 0.6
                if not pts or 0.008 < (q - pts[-1]).length:
                    pts.append(q)
                    nor.append(got[1])
    if len(pts) < 4:
        return
    stem(p, "label", pts, r0, r1, 7, 0.02)
    run, k = every * 0.5, seed
    for i in range(1, len(pts)):
        run += (pts[i] - pts[i - 1]).length
        if run >= every:
            run = 0.0
            k += 1
            t = (pts[i] - pts[i - 1]).normalized()
            side = t.cross(nor[i]) * (1 if k % 2 else -1)
            if leaves:
                petal(p, "label", pts[i], side + nor[i] * 0.5 + t * 0.4, nor[i], size * 1.7, size * 0.95, 20, 0.2, 0.0034, "metal", 0, 0.45, 0.9)
            little(p, pts[i] + nor[i] * r0 * 0.6, nor[i], size * (1.0 if k % 2 else 0.8), k)


# ======================================================================================
# O jarro
# ======================================================================================
FLOWERS = (        # (o caule, até à flor; para onde olha; o tamanho; a espécie; o raio do caule)
    (((0.030, 0.890, 0.330), (0.190, 1.130, 0.450), (0.390, 1.440, 0.440), (0.500, 1.690, 0.300)), (0.36, 0.20, -1.0), 0.190, PEONY, 0.0200),
    (((-0.030, 0.890, 0.330), (-0.200, 1.110, 0.450), (-0.420, 1.390, 0.440), (-0.550, 1.610, 0.300)), (-0.40, 0.18, -1.0), 0.182, SUNNY, 0.0200),
    (((0.056, 0.890, 0.330), (0.290, 0.975, 0.420), (0.530, 1.060, 0.380), (0.690, 1.190, 0.260)), (0.62, 0.16, -1.0), 0.142, LILY, 0.0160),
    (((-0.056, 0.890, 0.330), (-0.300, 0.965, 0.420), (-0.540, 1.030, 0.380), (-0.700, 1.130, 0.260)), (-0.64, 0.14, -1.0), 0.146, CHERRY, 0.0160),
)
APART = False           # no jogo, as flores, as asas de folha e as fitas são peças que baloiçam


def big_flower(p, k):
    way, d, size, kind, r_ = FLOWERS[k]
    stem(p, "label", way, r_ * 1.2, r_ * 0.8, 10)
    a, b = Vector(way[1]), Vector(way[2])
    s = 1 if way[-1][0] > 0 else -1
    for t, along in ((0.35, (0.8 * s, 0.35, 0.5)), (0.95, (-0.5 * s, 0.6, 0.6))):
        petal(p, "label", a.lerp(b, t), along, (0, 1, 0.2), 0.150, 0.070, 44, 0.22, 0.005, "metal", 1, 0.45, 1.0)
    bloom(p, Vector(way[-1]), Vector(d), size, kind, 0.4 * k)


WINGS = (((0.050, 0.912, 0.320), (0.84, 0.86, 0.34), (-0.45, 0.45, -1.0), 0.760, 0.230, 42), ((0.056, 0.905, 0.345), (0.98, 0.30, 0.34), (-0.10, 0.9, -0.60), 0.640, 0.205, 46),
         ((0.030, 0.905, 0.375), (0.55, 0.62, 0.85), (0.0, 1.0, -0.10), 0.480, 0.170, 64))


def wing(p, side):
    """As folhas de um dos lados, compridas como asas."""
    for q, along, up, ln, w, curl in WINGS:
        a = Vector((along[0] * side, along[1], along[2])).normalized()
        start = Vector((q[0] * side, q[1], q[2]))
        stem(p, "label", [start, start + a * 0.03, start + a * 0.07], 0.0120, 0.0090, 8)
        leaf(p, "label", start + a * 0.03, a, (up[0] * side, up[1], up[2]), ln, w, curl, 0.22, 0.0075, vein="metal", veins=5, widest=0.42, sharp=0.95)


def ribbon(p, side):
    """A fita: uma trepadeira que cai das costas, com folhas e um botão de luz na ponta."""
    way = [Vector((side * x, y, z)) for x, y, z in ((0.070, 0.800, 0.386), (0.130, 0.700, 0.470), (0.170, 0.560, 0.460), (0.160, 0.420, 0.510), (0.200, 0.300, 0.540))]
    stem(p, "label", way, 0.0095, 0.0050, 8)
    for i in range(1, 5):
        t = (way[i] - way[i - 1]).normalized()
        out = Vector((side * (1 if i % 2 else -1), 0.1, 0.4))
        petal(p, "label" if i % 2 else "shell", way[i - 1].lerp(way[i], 0.6), out + t * 0.6, (0, 0.6, 1), 0.105, 0.046, 34, 0.2, 0.0045, "metal", 1, 0.45, 0.9)
    tip = way[-1]
    for k in range(5):
        a = math.tau * k / 5
        petal(p, "shell" if k % 2 else "rust", tip + Vector((0, 0.012, 0)), (0.55 * math.cos(a), -1, 0.55 * math.sin(a)), (-math.cos(a), -0.4, -math.sin(a)), 0.072, 0.044, -30, 0.2, 0.0045)
    ball(p, "glow", tip + Vector((0, -0.036, 0)), 0.0180, 12)


def pot(old):
    """O jarro de porcelana, remendado a ouro; das flores pequenas de antes nasceram estas."""
    def build(p, plant):
        tee = cor.Tee(p)

        class Nothing:
            def add(self, _role, bm, _m):
                bm.free()
        old(tee, Nothing())
        surf = cor.Surface(tee)
        M = T(*POT) @ Matrix.Rotation(math.radians(8), 4, "X")
        for k, way in enumerate((((60, 0.180), (74, 0.120), (58, 0.060), (72, 0.010)), ((120, 0.170), (104, 0.110), (122, 0.050)), ((160, 0.160), (148, 0.090), (166, 0.030)), ((20, 0.160), (34, 0.090), (18, 0.030)))):
            cor.crack(p, surf, M, list(way), 7 + k, 0.0050, 0.0022, reach=0.4, role="metal")
        for k in range(9):                              # as folhas que transbordam da boca do jarro
            a = math.tau * k / 9 + 0.2
            out = Vector((math.cos(a), 0, math.sin(a)))
            petal(plant, "label", at(M, 0.085 * out.x, POT_H - 0.012, 0.085 * out.z), out + Y * 0.9, Y - out * 0.7, 0.130, 0.062, 80, 0.2, 0.005, "metal", 1, 0.45, 1.0)
        if not APART:
            for k in range(len(FLOWERS)):
                big_flower(plant, k)
            for s in (1, -1):
                wing(plant, s)
                ribbon(plant, s)
    return build


# ======================================================================================
# A cabeça
# ======================================================================================
def ear(p, side):
    """A folha-orelha, crescida e com as nervuras de ouro, e uma flor no pino."""
    root = Vector((side * (HR + 0.034), HC.y + 0.040, HC.z + 0.006))
    along = Vector((side * 0.92, 0.30, 0.20)).normalized()
    ball(p, "metal", root - Vector((side * 0.004, 0, 0)), 0.0165, 14)
    stem(p, "label", [root, root + along * 0.020, root + along * 0.050], 0.0100, 0.0080, 10)
    leaf(p, "label", root + along * 0.026, along, (0.0, 0.10, -1.0), 0.390, 0.215, curl=26, fold=0.22, thick=0.0085, vein="metal", veins=5, widest=0.44, sharp=0.95)
    low = Vector((side * 0.90, -0.42, 0.24)).normalized()
    leaf(p, "shell", root + low * 0.012, low, (0.0, 0.10, -1.0), 0.210, 0.110, curl=24, fold=0.22, thick=0.0070, vein="trim", veins=3, widest=0.50, sharp=0.8)
    little(p, root + Vector((side * 0.016, 0.006, -0.012)), Vector((side * 0.8, 0.1, -0.6)).normalized(), 0.058, 0)


SPROUT = ((0.0, 1.470, -0.016), (-0.030, 1.545, -0.004), (0.022, 1.630, 0.010), (0.004, 1.715, -0.030))


def crown_plant(p):
    """A planta da cabeça: o rebento cresceu, com folhas largas e a maior flor de todas."""
    way = [Vector(q) for q in SPROUT]
    mring(p, "metal", T(0, 1.476, HC.z), 0.034, 0.0060, 22, 8)
    stem(p, "label", way, 0.0200, 0.0130, 12)
    for t, along, ln, w in ((0.9, (0.96, 0.42, -0.10), 0.215, 0.110), (1.1, (-0.96, 0.36, -0.06), 0.225, 0.112), (1.9, (0.60, 0.50, 0.66), 0.150, 0.076), (2.0, (-0.62, 0.52, 0.60), 0.140, 0.072)):
        i = int(t)
        leaf(p, "label", way[i].lerp(way[i + 1], t - i), along, (0, 1.0, -0.2), ln, w, curl=52, fold=0.24, thick=0.0060, vein="metal", veins=3, widest=0.44, sharp=0.95)
    bloom(p, way[-1], Vector((0.05, 0.62, -1.0)), 0.205, PEONY)


def mane(p):
    """A juba: a cara dele é o coração da flor."""
    c = Vector((0, HC.y, HC.z))
    for ring, (count, role, ln, w, out, lift, curl) in enumerate(((13, "trim", 0.150, 0.086, 0.30, 0.0060, 26), (13, "rust", 0.104, 0.062, 0.62, 0.0080, 34))):
        for k in range(count):
            deg = 360 * (k + 0.5 * (1 - ring)) / count + 90
            a = math.radians(deg)
            r_ = visor_radius(deg % 360) * 1.10
            q = on_face(r_ * math.cos(a), r_ * math.sin(a), lift)
            n = (q - c).normalized()
            flat = Vector((math.cos(a), math.sin(a), 0))
            flat = (flat - n * flat.dot(n)).normalized()
            petal(p, role, q, flat + n * out, n - flat * out, ln, w, curl, 0.16, 0.0055, "shell" if ring == 0 else None, 1)


def on_head(p, surf, *_a):
    m = T(0, 0, HC.z)
    for k in range(7):                                  # a coroa de flores, dos lados para trás
        deg = lerp(-18, 198, k / 6)
        got = surf.round(m, deg, 1.352 + 0.012 * (k % 2), 0.5)
        if got:
            little(p, got[0], got[1], 0.046 if k % 2 else 0.056, k)
            t = Vector((-math.sin(math.radians(deg)), 0.25, math.cos(math.radians(deg))))
            for s in (-1, 1):
                petal(p, "label", got[0] + got[1] * 0.002, t * s + got[1] * 0.35, got[1], 0.075, 0.034, 24, 0.2, 0.0038, None, 0, 0.45, 0.9)
    mane(p)
    if not APART:
        crown_plant(p)


# ======================================================================================
# O corpo
# ======================================================================================
def on_chest(p, surf, *_a):
    garland(p, surf, ID, [(-28, 0.930), (-62, 0.905), (-96, 0.856), (-128, 0.800), (-170, 0.760)], 0.0090, 0.0060, 0.066, 0.038, 1)
    garland(p, surf, ID, [(20, 0.750), (-40, 0.728), (-90, 0.722), (-150, 0.728), (-200, 0.748)], 0.0075, 0.0060, 0.085, 0.026, 5)


def on_cap(p, surf, m, side):
    """A ombreira: uma campânula de pétalas, com o coração aceso em cima."""
    top = m @ Vector((-0.006, 0.0600, 0))
    for ring, (count, role, ln, w, y, curl, vein) in enumerate(((7, "trim", 0.176, 0.104, 0.16, 62, "shell"), (6, "shell", 0.128, 0.082, 0.42, 58, None), (5, "rust", 0.080, 0.058, 0.80, 40, None))):
        for k in range(count):
            a = math.radians(lerp(-128, 128, (k + 0.5) / count))
            out = Vector((side * math.cos(a), 0, math.sin(a)))
            petal(p, role, top + out * 0.010 + Y * 0.004 * ring, out + Y * y, Y - out * y, ln, w, curl, 0.16, 0.0065 - 0.001 * ring, vein, 1)
    dome(p, "glow", frame(top + Y * 0.004, Y), 0.0240, 0.0200, 16)


def on_pelvis(p, *_a):
    """A saia de pétalas: comprida atrás e dos lados, curta à frente, para as pernas passarem."""
    for ring, (degs, role, ln, w, y, down, vein) in enumerate((((-6, 36, 90, 144, 186), "rust", 0.232, 0.150, 0.588, 0.92, None), ((14, 62, 118, 166), "trim", 0.206, 0.140, 0.606, 0.66, "shell"),
                                                              ((-90,), "trim", 0.140, 0.110, 0.606, 0.90, "shell"), ((-58, -122), "shell", 0.128, 0.092, 0.606, 0.74, None))):
        for deg in degs:
            a = math.radians(deg)
            out = Vector((math.cos(a), 0, math.sin(a)))
            petal(p, role, CUP.point(deg, y, 0.010), out * 0.80 - Y * down, out * down + Y * 0.80, ln, w, 26, -0.14, 0.0065, vein, 1)
    for k in range(9):                                  # o cinto de flores
        deg = 40 * k - 90 + (20 if k else 0)
        a = math.radians(deg)
        out = Vector((math.cos(a), 0.15, math.sin(a))).normalized()
        little(p, CUP.point(deg, 0.612, 0.012), out, 0.034 if k else 0.054, k)


def on_fore(p, surf, m, side):
    """O punho de pétalas, virado para o cotovelo, e uma flor por fora."""
    ln = (ELBOW - WRIST).length
    petals(p, "trim", sub(m, 0, -0.42 * ln, 0), 6, 0.046, 0.112, 0.078, 32, 0.18, 0.0055, 20)
    petals(p, "rust", sub(m, 0, -0.40 * ln, 0), 6, 0.044, 0.078, 0.056, 46, 0.18, 0.0050, 50)
    got = surf.round(m, 0, -0.62 * ln, 0.4)
    if got:
        little(p, got[0], got[1], 0.040, 2)


def on_upper(p, surf, m, side):
    garland(p, surf, m, [(-60, -0.040), (-200, -0.080), (-340, -0.130)], 0.0060, 0.0045, 0.070, 0.024, 2 + side, 0.4)


def on_thigh(p, surf, m, side):
    garland(p, surf, m, [(-70, -0.030), (-200, -0.075), (-330, -0.130)], 0.0070, 0.0050, 0.085, 0.030, 3 + side, 0.4)


def on_shin(p, surf, m, side):
    """A joelheira de flor e as asas de folha das botas."""
    got = surf.round(m, -90, -0.030, 0.4)
    if got:
        little(p, got[0] + got[1] * 0.004, (got[1] + Y * 0.25).normalized(), 0.062, 0)
    ln = (KNEE - ANKLE).length
    for k, (deg, y, size) in enumerate(((12, 0.86, 1.0), (44, 0.80, 0.86), (-24, 0.88, 0.62))):
        got = surf.round(m, deg, -y * ln, 0.4)
        if got:
            out = Vector((got[1].x, 0, got[1].z)).normalized()
            petal(p, "label" if k < 2 else "shell", got[0], out * 0.62 + Y * 0.86 + Z * 0.30, out * 0.86 - Y * 0.62, 0.190 * size, 0.078 * size, 24, 0.2, 0.0050, "metal", 2, 0.45, 0.9)


def on_foot(p, surf, side, *_a):
    got = surf.hit((side * 0.140, 0.30, -0.030), -Y, 0.4)
    if got:
        little(p, got[0], (got[1] + Vector((0, 0, -0.5))).normalized(), 0.040, 1)


def patch():
    return {
        "head": cor.grown(base.head, on_head, ("glow", "glass", "face", "screen")), "ear": ear, "pot": pot(base.pot), "chest": cor.grown(base.chest, on_chest), "shoulder": cor.cap(base, on_cap),
        "pelvis": cor.grown(base.pelvis, on_pelvis), "foot": cor.grown(base.foot, on_foot), "forearm": cor.fore(base, on_fore),
        "upper_arm": cor.limb(base, "upper_arm", "SHOULDER", "ELBOW", on_upper), "thigh": cor.limb(base, "thigh", "HIP", "KNEE", on_thigh), "shin": cor.limb(base, "shin", "KNEE", "ANKLE", on_shin),
    }


def dressed():
    return cor.dressed(base, patch())


def build_body(model, face_role="face"):
    with dressed():
        base.build_body(model)


if __name__ == "__main__":
    cena.run(sys.modules[__name__])
