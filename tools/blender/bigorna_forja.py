"""BIGORNA DE FORJA novo: o BIGORNA corrompido, sobre o corpo do BIGORNA novo (bigorna_novo.py).

    python3 tools/blender/bigorna_forja.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

O ECLIPSE apagou-lhe a memória e acendeu-lhe a fornalha: a máquina que carregava pesos passou a derreter tudo o que
apanha. Ferro negro e metal em fusão.

- o peito é a boca da fornalha, com dentes de ferro e o fogo lá dentro;
- às costas, duas caldeiras e três chaminés a deitar labaredas;
- os cornos de ferro forjado, em brasa na raiz;
- a lava corre-lhe pelas rachas do corpo todo e cresce em escória nos ombros;
- arrasta as correntes que partiu, e a bigorna ainda está ao rubro.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
from mathutils import Matrix, Vector  # noqa: E402

import bigorna_novo as base  # noqa: E402
import bit_novo as bn  # noqa: E402
import corrupcao as cor  # noqa: E402
import robo_novo_cena as cena  # noqa: E402
from bigorna_novo import (ANKLE, ARM_PIECES, CLOSE_UPS, COMMANDS, ELBOW, GLASS_Y, HIP, ID, KNEE, SHOULDER, TRUNK, WRIST, arm_motion, bones, chest, front,  # noqa: E402,F401
                          limb, mtube, nut)
from bit_novo import T, bolt, hose, mbox, rod  # noqa: E402
from broto_novo import lerp, oval, round_edge, stem  # noqa: E402
from eclipse_novo import fang  # noqa: E402
from faisca_novo import gem  # noqa: E402
from helio_poente import tongue  # noqa: E402
from mech_kit import at, frame, lathe, mring, sub  # noqa: E402

NAME = "BIGORNA_DE_FORJA"
HEIGHT = base.HEIGHT + 0.12
PALETTE = {
    "shell": "211e1e", "trim": "3b2d28", "dark": "0c0a0a", "metal": "5e5651", "rubber": "080706", "screen": "080301",
    "glow": "ff6410", "team": "ff6410", "hazard": "4a2c1a", "label": "a38c76", "rust": "4a2010",
}
FINISH = {"metal": (0.36, 0.92), "shell": (0.48, 0.55), "trim": (0.48, 0.65), "rubber": (0.8, 0.0), "rust": (0.55, 0.6), "dark": (0.6, 0.3), "hazard": (0.5, 0.5)}
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def finish(mats):
    cor.neon_look(mats, (1.0, 0.105, 0.0), 1.05, (0.40, 0.03, 0.0))


# ======================================================================================
# A boca da fornalha
# ======================================================================================
def core(p):
    f = lambda x, y, lift=0.0: chest(0.1240 * x, 1.262 + 0.118 * y, 0.0100 + lift)
    oval(p, "trim", ID, f, Vector((0, 1.26, 0)), round_edge(3.2), 0.030, 0.0080, 52, 5)
    oval(p, "glow", ID, lambda x, y: f(0.82 * x, 0.80 * y, 0.0030), Vector((0, 1.26, 0)), round_edge(3.2), 0.006, 0.0010, 44, 4)
    # As brasas ao fundo, e os dentes de ferro por cima.
    for k in range(9):
        a = math.tau * k / 9
        cor.crystal(p, f(0.44 * math.cos(a), -0.36 + 0.22 * math.sin(a), 0.0040), Vector((0.3 * math.cos(a), 0.4, -1)), 0.030, 0.0100, k * 0.4, "rubber")
    for row, xs in ((1, (-0.66, -0.40, -0.13, 0.13, 0.40, 0.66)), (-1, (-0.54, -0.27, 0.0, 0.27, 0.54))):
        for x in xs:
            y0 = row * (0.86 - 0.34 * abs(x) ** 2)
            a = f(x, y0, 0.0100)
            fang(p, "metal", a, Vector((0, -row, -0.10)), 0.104 - 0.030 * abs(x) + 0.010 * (row < 0), 0.0165, Z, 0.7)
    for k in range(12):
        a = math.tau * k / 12
        c, s = math.cos(a), math.sin(a)
        e = 2 / 3.2
        q = f(0.92 * math.copysign(abs(c) ** e, c), 0.92 * math.copysign(abs(s) ** e, s), 0.0010)
        bolt(p, q, (0, 0, -1), 0.0090)


def plate_scraped(old):
    """A matrícula, riscada."""
    def build(p):
        tee = cor.Tee(p)
        old(tee)
        cor.scratched(p, cor.Surface(tee), 0.0, 1.4330, 0.070, 3, "glow")
    return build


# ======================================================================================
# Costas: as caldeiras e as chaminés
# ======================================================================================
CHIMNEYS = ((-0.1900, 1.7900, 0.0360), (0.0, 1.9300, 0.0460), (0.1900, 1.7100, 0.0360))
APART = False           # no jogo, as labaredas andam à roda


def chimney(k):
    """O referencial de uma chaminé (Y para cima, da base), o comprimento e o raio."""
    x, top, r_ = CHIMNEYS[k]
    z = 0.262 if k != 1 else 0.236
    a, b = Vector((x * 0.80, 1.420, z)), Vector((x, top, z + 0.030))
    return frame(a, b - a), (b - a).length, r_


def flames(p, k):
    """As labaredas de uma chaminé."""
    m, ln, r_ = chimney(k)
    for j, (deg, h, w) in enumerate(((0, 0.190, 0.074), (62, 0.130, 0.060), (118, 0.150, 0.064))):
        q = sub(m, 0, ln - 0.030, 0) @ Matrix.Rotation(math.radians(deg), 4, "Y")
        tongue(p, q, w * r_ / 0.040, h * r_ / 0.040, 0.0080, "glow", False, 1 if j % 2 else -1)
        tongue(p, sub(q, 0, 0.010, 0), w * 0.5 * r_ / 0.040, h * 0.55 * r_ / 0.040, 0.0110, "label", False, -1 if j % 2 else 1)


def back(p):
    mbox(p, "trim", T(0, 1.292, 0.215), (0.360, 0.340, 0.056), 0.018, 3)
    for s in (-1, 1):
        c = T(s * 0.104, 1.260, 0.300)
        lathe(p, "shell", c, [(0.0, -0.186), (0.040, -0.182), (0.070, -0.164), (0.086, -0.130), (0.086, 0.130), (0.070, 0.160), (0.044, 0.176), (0.0, 0.180)], 34)
        for y in (-0.092, 0.0, 0.092):
            mtube(p, "metal", sub(c, 0, y, 0), 0.0894, 0.020, 34, bevel=0.003)
            for k in range(5):
                a = math.radians(30 + 30 * k)
                q = at(c, 0.0894 * math.cos(a), y, 0.0894 * math.sin(a))
                bolt(p, q, Vector((math.cos(a), 0, math.sin(a))), 0.0066, washer=False)
        for k in range(3):                              # as frestas por onde se vê o fogo
            a = math.radians(50 + 40 * k)
            m = frame(at(c, 0.0860 * math.cos(a), -0.046, 0.0860 * math.sin(a)), (0, 1, 0), (math.cos(a), 0, math.sin(a)))
            mbox(p, "glow", m, (0.0170, 0.052, 0.0060), 0.0050, 2)
            mbox(p, "glow", sub(m, 0, 0.092, 0), (0.0170, 0.052, 0.0060), 0.0050, 2)
    # A grelha de baixo, com a lava a pingar.
    m = T(0, 1.052, 0.280)
    mbox(p, "trim", m, (0.300, 0.090, 0.110), 0.020, 3)
    mbox(p, "glow", sub(m, 0, 0, 0.0530), (0.236, 0.050, 0.0060), 0.010, 2)
    for k in range(6):
        rod(p, "metal", at(m, -0.100 + 0.040 * k, -0.034, 0.0600), at(m, -0.100 + 0.040 * k, 0.034, 0.0600), 0.0080, 10)
    for x, ln in ((-0.086, 0.110), (-0.040, 0.060), (0.028, 0.150), (0.078, 0.080)):
        stem(p, "glow", [at(m, x, -0.030, 0.056), at(m, x + 0.004, -0.058, 0.062), at(m, x, -0.058 - ln * 0.6, 0.058), at(m, x, -0.058 - ln, 0.056)], 0.0086, 0.0046, 9)
        bn.ball(p, "glow", at(m, x, -0.060 - ln, 0.056), 0.0086, 12)
    # As chaminés.
    for k in range(len(CHIMNEYS)):
        m, ln, r_ = chimney(k)
        lathe(p, "shell", m, [(r_ * 1.24, 0.0), (r_ * 1.18, 0.040), (r_, 0.070), (r_ * 0.94, ln - 0.050), (r_ * 1.10, ln - 0.020), (r_ * 1.34, ln), (r_ * 1.18, ln + 0.004), (r_ * 0.86, ln - 0.030)], 28)
        for v in (0.30, 0.55, 0.78):
            mtube(p, "metal", sub(m, 0, ln * v, 0), r_ * 1.06, 0.018, 26, bevel=0.003)
        mring(p, "glow", sub(m, 0, ln - 0.004, 0), r_ * 1.10, 0.0060, 28, 7)
        mring(p, "glow", sub(m, 0, ln * 0.66, 0), r_ * 1.02, 0.0040, 28, 6)
        if not APART:
            flames(p, k)


# ======================================================================================
# A cabeça
# ======================================================================================
def horn(p, side):
    """Um corno de ferro forjado: aros martelados a afinar, em brasa na raiz e na ponta."""
    way = [Vector((side * x, y, z)) for x, y, z in ((0.132, 1.700, -0.060), (0.210, 1.716, -0.074), (0.276, 1.772, -0.104), (0.296, 1.860, -0.148), (0.268, 1.944, -0.190))]
    ext = [2 * way[0] - way[1]] + way + [2 * way[-1] - way[-2]]
    path = [bn._catmull(ext[i], ext[i + 1], ext[i + 2], ext[i + 3], k / 4) for i in range(len(way) - 1) for k in range(4)] + [way[-1]]
    n = len(path) - 1
    for k, (a, b) in enumerate(zip(path, path[1:])):
        t0, t1 = k / n, (k + 1) / n
        r0, r1 = 0.0440 * (1 - t0) ** 0.78 + 0.002, 0.0440 * (1 - t1) ** 0.78
        lathe(p, "glow" if k >= n - 2 else "trim" if k % 2 else "shell", frame(a, b - a), [(r0 * 1.05, -0.002), (r0 * 1.05, (b - a).length * 0.5), (max(r1, 0.0004), (b - a).length + 0.002)], 16, cap_bottom=True)
    for k in (0, 3, 6):
        mring(p, "glow", frame(path[k], path[k + 1] - path[k]), 0.0440 * (1 - k / n) ** 0.78 + 0.0030, 0.0036, 24, 6)


def preview_eyes(p):
    for s in (-1, 1):
        cor.menace(p, front(s * 0.0560, GLASS_Y + 0.0060, 0.0140), (0, 0, -1), s, 0.0780, 0.0440, 24)
    cor.grin(p, front, (-0.0480, 0.0480, 6), GLASS_Y - 0.0350, 0.0130, 0.0130, r_=0.0018)


def on_head(p, surf, *_a):
    for s in (-1, 1):
        horn(p, s)
    m = T(0, 0, -0.054)
    cor.wound(p, surf, m, -166, 1.6860, 0.0330, 9, ((44, 0.030), (30, -0.050), (-40, 0.020), (-46, -0.050), (10, 0.060)))
    cor.crack(p, surf, m, [(-150, 1.5880), (-120, 1.5700), (-96, 1.5820), (-66, 1.5680)], 3, 0.0050)


# ======================================================================================
# O corpo
# ======================================================================================
def on_torso(p, surf, *_a):
    for s, seed in ((1, 3), (-1, 13)):
        f = lambda d, s=s: -90 + s * d
        cor.crack(p, surf, ID, [(f(60), 1.4500), (f(48), 1.3800), (f(66), 1.3000), (f(46), 1.2200), (f(58), 1.1200), (f(40), 1.0300)], seed, 0.0080, 0.0020)
        cor.crack(p, surf, ID, [(f(66), 1.3000), (f(92), 1.3200), (f(120), 1.2700)], seed + 1, 0.0062)
        cor.crack(p, surf, ID, [(f(58), 1.1200), (f(84), 1.1400), (f(104), 1.0900)], seed + 2, 0.0058)
    # A corrente ao ombro, partida.
    q = [Vector(v) for v in ((0.230, 1.500, 0.060), (0.196, 1.490, -0.150), (0.060, 1.176, -0.292), (-0.110, 1.080, -0.270), (-0.230, 1.020, -0.160), (-0.262, 0.900, -0.120))]
    cor.chain(p, q, 0.0230, "metal", 4)


def on_cap(p, surf, m, side):
    cor.crystals(p, surf, m, ((-30, 0.0900, 0.130), (20, 0.1000, 0.170), (62, 0.0850, 0.110), (-70, 0.0600, 0.080)), 5 + side, 1.0, "trim")
    cor.crack(p, surf, m, [(-100, 0.040), (-50, 0.060), (0, 0.040), (50, 0.060)], 24 + side, 0.0066)


def on_fore(p, surf, m, side):
    """As argolas dos grilhões, com o resto da corrente."""
    ln = (ELBOW - WRIST).length
    c = at(m, 0, -0.70 * ln, 0)
    axis = m.to_3x3() @ Y
    if side < 0:
        mtube(p, "metal", frame(c, axis), 0.1000, 0.036, 34, bevel=0.005)
        mring(p, "glow", frame(c, axis), 0.1010, 0.0036, 34, 6)
        q = at(m, 0.1000, -0.70 * ln, 0.0)
        cor.chain(p, [q, q + Vector((side * 0.030, -0.050, 0.010)), q + Vector((side * 0.026, -0.130, 0.020)), q + Vector((side * 0.036, -0.210, 0.016))], 0.0190, "metal", 4)


def on_anvil(p, surf, *_a):
    """A bigorna ao rubro: a mesa acesa e a lava a escorrer."""
    H = base.hand_frame(-1)
    grip = at(H, -0.0290, -0.0970, 0)
    m = T(grip.x, 0, grip.z)
    y = grip.y
    for d, a, b in ((-90, 0.150, 0.240), (-60, 0.150, 0.220), (0, 0.160, 0.280), (30, 0.150, 0.230), (90, 0.150, 0.260), (180, 0.160, 0.240), (150, 0.150, 0.280), (-130, 0.150, 0.250)):
        cor.crack(p, surf, m, [(d, y - a), (d + 6, y - (a + b) / 2), (d, y - b)], 50 + d, 0.0070, 0.0030, 0.006, 0.02, reach=0.3)


def patch():
    molten = 0.0066
    return {
        "head": cor.grown(base.head, on_head, ("glow", "glass", "face", "screen")), "preview_eyes": preview_eyes, "core": core, "number_plate": plate_scraped(base.number_plate),
        "torso": cor.grown(base.torso, on_torso), "back": back, "shoulder": cor.cap(base, on_cap), "anvil": cor.grown(base.anvil, on_anvil),
        **cor.scars(base, 91, {"thigh": {"crack": [(-120, 0.18), (-80, 0.40), (-110, 0.70)], "crack2": [(-40, 0.24), (-10, 0.50), (-30, 0.76)]},
                               "shin": {"crack": [(-60, 0.20), (-100, 0.46), (-74, 0.74)]}, "forearm": {"crack": [(-120, 0.16), (-70, 0.36), (-104, 0.60)]}}, molten, {"forearm": on_fore}),
    }


def dressed():
    return cor.dressed(base, patch())


def build_body(model, face_role="face"):
    with dressed():
        base.build_body(model, face_role)


if __name__ == "__main__":
    cena.run(sys.modules[__name__])
