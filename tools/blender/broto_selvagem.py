"""BROTO SELVAGEM novo: o BROTO corrompido, sobre o corpo do BROTO novo (broto_novo.py).

    python3 tools/blender/broto_selvagem.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

O ECLIPSE apagou-lhe a memória, e a planta que ele regava passou a mandar nele. O jardineiro é agora o vaso. Verde-negro,
roxo e lima tóxica.

- do jarro partido saem três plantas carnívoras, uma delas maior do que a cabeça dele;
- trepadeiras com espinhos enrolam-se-lhe pelo tronco, pelos braços e pelas pernas;
- as folhas-orelha rasgaram-se, com as nervuras acesas;
- o visor ganhou dentes a toda a volta;
- nos ombros crescem cogumelos que brilham, e o chip está cravado ao alto da cabeça.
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
import robo_novo_cena as cena  # noqa: E402
from bit_novo import T, ball, dome, hose, limb  # noqa: E402
from broto_novo import (ANKLE, CHEST, CLOSE_UPS, ELBOW, HC, HEAD, HIP, HR, KNEE, POT, POT_H, SHOULDER, WRIST, arm_motion, bones, leaf, lerp, on_face, skin,  # noqa: E402,F401
                        stem, visor_radius)
from eclipse_novo import fang  # noqa: E402
from mech_kit import at, frame, lathe, mring, sub  # noqa: E402

NAME = "BROTO_SELVAGEM"
HEIGHT = 1.86
ARM_PIECES = ("antebraco", "casca_", "anel_", "petala", "rotor", "cano", "miolo", "funil", "palma", "dedo", "polegar")
PALETTE = {
    "shell": "1c3020", "trim": "3d2050", "dark": "0c120c", "metal": "5b4a5e", "rubber": "070a07", "screen": "040802",
    "glow": "a2ff14", "team": "a2ff14", "hazard": "2b1f2c", "label": "2e4a22", "rust": "52266b",
}
FINISH = {"metal": (0.32, 0.9), "shell": (0.40, 0.05), "trim": (0.42, 0.05), "label": (0.45, 0.0), "hazard": (0.6, 0.0), "rust": (0.38, 0.0), "dark": (0.55, 0.0), "rubber": (0.8, 0.0)}
ID = Matrix.Identity(4)
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def finish(mats):
    cor.neon_look(mats, (0.30, 1.0, 0.0), 0.60)


# ======================================================================================
# As plantas carnívoras
# ======================================================================================
def lobe(p, m, size, flip):
    """Uma das metades da boca (`m`: Y para a frente, Z para fora dela): a casca, o forro com pintas de luz e os dentes."""
    def cup(u, v, lift=0.0):
        a = math.radians(lerp(-112, 112, u))
        r_ = v * (0.92 + 0.10 * math.cos(a))
        return Vector((r_ * math.sin(a) * 0.86, r_ * math.cos(a) + 0.26, 0.46 * (1 - v ** 2.2) + lift)) * size
    inside = Vector((0, 0.4, -1)) * size
    skin(p, "shell", m, lambda u, v: cup(u, lerp(0.02, 1.0, v)), inside, 0.050 * size, 0.012 * size, 26, 10)
    skin(p, "rust", m, lambda u, v: cup(u, lerp(0.02, 0.97, v), -0.055), inside, 0.030 * size, 0.004 * size, 22, 8)
    hose(p, [m @ cup(k / 24, 1.0) for k in range(25)], 0.030 * size, "trim", 7)
    for k in range(5):
        u = lerp(0.16, 0.84, k / 4)
        hose(p, [m @ cup(lerp(0.5, u, t), lerp(0.20, 0.90, t), 0.004) for t in (0, 0.33, 0.66, 1)], 0.011 * size, "glow", 5)
    for k, (u, v, r_) in enumerate(((0.34, 0.52, 0.066), (0.62, 0.44, 0.080), (0.50, 0.74, 0.060), (0.24, 0.80, 0.044), (0.76, 0.76, 0.050))):
        ball(p, "glow", m @ cup(u, v, -0.090), r_ * size, 10)
    for k in range(11):
        u = lerp(0.04, 0.96, k / 10)
        a = math.radians(lerp(-112, 112, u))
        d = Vector((math.sin(a) * 0.62, math.cos(a) * 0.62, -1.0))
        fang(p, "metal" if k % 2 else "glow", m @ cup(u, 1.0), m.to_3x3() @ d, (0.40 if k % 2 == 0 else 0.28) * size, 0.045 * size, m.to_3x3() @ Z, 0.8)
    del flip


def trap(p, q, d, up, size, wide=74.0):
    """Uma planta de boca aberta: em `q`, a olhar para `d`."""
    m = frame(q, d, up)
    for s in (1, -1):
        h = m @ Matrix.Rotation(math.radians(s * wide / 2), 4, "X")
        lobe(p, h if s > 0 else h @ Matrix.Rotation(math.pi, 4, "Y"), size, s)
    ball(p, "trim", q, 0.26 * size, 18)
    tongue = [at(m, 0, y * size, z * size) for y, z in ((0.10, 0.0), (0.50, 0.02), (0.90, -0.08), (1.22, -0.28), (1.30, -0.46))]
    stem(p, "glow", tongue, 0.100 * size, 0.030 * size, 10)


def thorns(p, pts, r_, count, ln, seed=0, role="metal"):
    """Espinhos ao longo de um caule."""
    pts = [Vector(q) for q in pts]
    ext = [2 * pts[0] - pts[1]] + pts + [2 * pts[-1] - pts[-2]]
    for k in range(count):
        t = (k + 0.5) / count * (len(pts) - 1)
        i = min(len(pts) - 2, int(t))
        a, b = bn._catmull(ext[i], ext[i + 1], ext[i + 2], ext[i + 3], t - i), bn._catmull(ext[i], ext[i + 1], ext[i + 2], ext[i + 3], min(1.0, t - i + 0.05))
        d = (b - a).normalized()
        u = d.cross(Y if abs(d.y) < 0.8 else X).normalized()
        v = Matrix.Rotation(math.radians(137 * k + seed), 3, d) @ u
        fang(p, role if k % 3 else "glow", a + v * r_ * 0.8, v + d * 0.35, ln, r_ * 0.34 + 0.002, d, 0.8)


TRAPS = (        # (o caule, até à boca; para onde olha; o tamanho; o raio do caule)
    (((0.0, 0.890, 0.330), (0.030, 1.080, 0.440), (0.050, 1.330, 0.480), (0.030, 1.560, 0.380), (0.010, 1.650, 0.220)), (0.02, -0.30, -1.0), 0.168, 0.0300),
    (((-0.050, 0.890, 0.320), (-0.200, 1.020, 0.400), (-0.350, 1.190, 0.360), (-0.400, 1.330, 0.240)), (-0.42, 0.10, -1.0), 0.110, 0.0200),
    (((0.056, 0.890, 0.330), (0.220, 0.960, 0.420), (0.380, 1.060, 0.370), (0.440, 1.150, 0.260)), (0.50, 0.16, -1.0), 0.092, 0.0180),
)


APART = False           # no jogo, cada planta é uma peça que baloiça


def flytrap(p, k):
    way, d, size, r_ = TRAPS[k]
    stem(p, "label", way, r_ * 1.25, r_, 14)
    thorns(p, way, r_, 9, 0.030 + r_ * 0.6)
    trap(p, Vector(way[-1]), Vector(d), Y, size)


def pot(old):
    """O jarro, rachado, com as raízes de fora; em vez das flores, as três bocas."""
    def build(p, plant):
        tee = cor.Tee(p)

        class Nothing:
            def add(self, _role, bm, _m):
                bm.free()
        old(tee, Nothing())
        surf = cor.Surface(tee)
        M = T(*POT) @ Matrix.Rotation(math.radians(8), 4, "X")
        for k, way in enumerate((((60, 0.180), (74, 0.120), (58, 0.060), (72, 0.010)), ((120, 0.170), (104, 0.110), (122, 0.050)), ((160, 0.160), (148, 0.090), (166, 0.030)), ((20, 0.160), (34, 0.090), (18, 0.030)))):
            cor.crack(p, surf, M, list(way), 7 + k, 0.0058, 0.0020, reach=0.4)
        for k, (deg, low) in enumerate(((84, -0.150), (48, -0.100), (128, -0.120), (170, -0.090), (10, -0.110))):       # as raízes
            a = math.radians(deg)
            c, s = math.cos(a), math.sin(a)
            pts = [M @ Vector((c * r_, y, s * r_)) for r_, y in ((0.112, POT_H - 0.004), (0.142, POT_H - 0.030), (0.126, 0.090), (0.108, 0.020), (0.092, low * 0.5), (0.100, low))]
            stem(p, "label", pts, 0.0120, 0.0030, 8)
        if not APART:
            for k in range(len(TRAPS)):
                flytrap(plant, k)
        for (x, z), along, up, ln, w, curl in (((0.040, 0.0), (0.98, 0.30, 0.30), (0, 1.0, 0.1), 0.300, 0.130, 70), ((-0.040, 0.0), (-0.98, 0.26, 0.34), (0, 1.0, 0.1), 0.280, 0.126, 74),
                                               ((0.0, 0.050), (0.14, 0.60, 0.80), (0, 0.8, 1.0), 0.260, 0.120, 60)):
            root = (M @ Vector((x, POT_H - 0.014, z, 1))).to_3d()
            a = Vector(along).normalized()
            leaf(plant, "trim", root + a * 0.02, a, up, ln, w, curl, 0.24, 0.0068, vein="glow", veins=5, widest=0.45)
    return build


# ======================================================================================
# A cabeça
# ======================================================================================
def ear(p, side):
    """A folha-orelha: escura, comida dos bichos, com as nervuras acesas."""
    root = Vector((side * (HR + 0.034), HC.y + 0.040, HC.z + 0.006))
    along = Vector((side * 0.90, 0.42 if side > 0 else 0.10, 0.10)).normalized()
    ball(p, "metal", root - Vector((side * 0.004, 0, 0)), 0.0165, 16)
    stem(p, "trim", [root, root + along * 0.020, root + along * 0.045], 0.0085, 0.0062, 10)
    leaf(p, "shell", root + along * 0.022, along, (0.0, 0.10, -1.0), 0.300, 0.150, curl=34, fold=0.26, thick=0.0085, vein="glow", veins=5, widest=0.40, sharp=1.25)
    for k in range(4):                                  # os bicos da borda
        a = root + along * (0.10 + 0.050 * k)
        down = Vector((side * 0.30, -1.0, -0.15)).normalized()
        fang(p, "shell", a + down * (0.052 - 0.006 * k), down + along * 0.4, 0.046, 0.0150, Z, 0.35)


def preview_eyes(p):
    for s in (-1, 1):
        q = on_face(s * 0.0600, 0.0120, 0.0140)
        cor.menace(p, q, q - Vector((0, HC.y, HC.z)), s, 0.0760, 0.0560, 24)
    f = lambda x, y, lift: on_face(x, y, 0.0140 + lift)
    cor.grin(p, f, (-0.0600, 0.0600, 7), -0.0360, 0.0200, 0.0, droop=0.0160, r_=0.0024)


def on_head(p, surf, *_a):
    m = T(0, 0, HC.z)
    # Os dentes à volta do visor.
    for k in range(22):
        deg = 360 * (k + 0.5) / 22
        if 62 < deg < 118 and k % 2:
            continue
        a = math.radians(deg)
        r_ = visor_radius(deg) * 1.10
        q = on_face(r_ * math.cos(a), r_ * math.sin(a), 0.0060)
        d = Vector((-math.cos(a), -math.sin(a), -0.55))
        fang(p, "glow" if k % 2 else "metal", q, d, 0.036 if k % 2 == 0 else 0.026, 0.0080, Z, 0.8)
    cor.wound(p, surf, m, -128, 1.4000, 0.0350, 5, ((-50, 0.020), (-40, -0.070), (40, 0.030), (54, -0.030), (110, 0.010)), reach=0.5)
    cor.crack(p, surf, m, [(-20, 1.3700), (0, 1.3100), (-16, 1.2300), (4, 1.1500)], 15, 0.0050, reach=0.5)


# ======================================================================================
# As trepadeiras e os cogumelos
# ======================================================================================
def vine(p, surf, M, way, r0=0.0100, r1=0.0050, count=9, seed=0, reach=0.6):
    """Uma trepadeira com espinhos, enrolada à superfície: `way` são (graus, altura), e os graus podem dar voltas."""
    pts = []
    for (d0, y0), (d1, y1) in zip(way, way[1:]):
        n = max(2, round(abs(d1 - d0) / 24))
        for k in range(n):
            got = surf.round(M, lerp(d0, d1, k / n), lerp(y0, y1, k / n), reach)
            if got:
                q = got[0] + got[1] * r0 * 0.6
                if not pts or (q - pts[-1]).length > 0.008:
                    pts.append(q)
    if len(pts) > 3:
        stem(p, "label", pts, r0, r1, 8, 0.02)
        thorns(p, pts, r0 * 0.9, count, 0.0230, seed)


def mushroom(p, q, d, size):
    m = frame(q, d)
    lathe(p, "metal", m, [(0.0100 * size, -0.004), (0.0080 * size, 0.018 * size), (0.0070 * size, 0.034 * size)], 12)
    lathe(p, "glow", sub(m, 0, 0.030 * size, 0), [(0.0040 * size, 0.002 * size), (0.0260 * size, -0.004 * size), (0.0290 * size, 0.004 * size), (0.0240 * size, 0.016 * size), (0.0120 * size, 0.024 * size), (0.0, 0.026 * size)], 20)
    for k in range(4):
        a = math.tau * k / 4 + 0.6
        ball(p, "rust", at(m, 0.0180 * size * math.cos(a), 0.0470 * size, 0.0180 * size * math.sin(a)), 0.0046 * size, 8)


def on_chest(p, surf, *_a):
    vine(p, surf, ID, [(-20, 0.720), (-110, 0.770), (-200, 0.800), (-300, 0.840), (-390, 0.880), (-470, 0.930)], 0.0120, 0.0060, 16, 3)
    cor.crack(p, surf, ID, [(-136, 0.930), (-124, 0.880), (-140, 0.830)], 4, 0.0046, reach=0.6)
    cor.crack(p, surf, ID, [(-60, 0.750), (-76, 0.800), (-58, 0.850)], 6, 0.0046, reach=0.6)


def on_cap(p, surf, m, side):
    spots = ((-60, 0.050, 1.0), (-10, 0.055, 1.35), (30, 0.050, 0.85)) if side < 0 else ((-40, 0.055, 1.1), (20, 0.050, 0.8))
    for deg, y, size in spots:
        got = surf.round(m, deg, y, 0.4)
        if got:
            mushroom(p, got[0] - got[1] * 0.002, got[1] + Vector((0, 0.9, 0)), size)


def on_thigh(p, surf, m, side):
    vine(p, surf, m, [(-60, -0.020), (-200, -0.070), (-330, -0.130)], 0.0080, 0.0050, 7, 11 + side, 0.4)


def on_shin(p, surf, m, side):
    vine(p, surf, m, [(20, -0.030), (-120, -0.070), (-260, -0.120)], 0.0070, 0.0040, 6, 21 + side, 0.4)


def on_upper(p, surf, m, side):
    vine(p, surf, m, [(-60, -0.050), (-220, -0.090), (-380, -0.140)], 0.0070, 0.0050, 6, 31 + side, 0.4)


def patch():
    return {
        "head": cor.grown(base.head, on_head, ("glow", "glass", "face", "screen")), "ear": ear, "pot": pot(base.pot), "chest": cor.grown(base.chest, on_chest), "shoulder": cor.cap(base, on_cap),
        **cor.scars(base, 31, {"upper_arm": {}, "forearm": {"crack": [(-110, 0.16), (-70, 0.36), (-100, 0.60)]}, "thigh": {"crack": [(-120, 0.10), (-80, 0.36), (-112, 0.62)], "crack2": [(-30, 0.16), (0, 0.44), (-20, 0.70)]},
                               "shin": {"crack": [(-60, 0.10), (-100, 0.34), (-74, 0.60)]}}, 0.0040,
                    {"thigh": on_thigh, "shin": on_shin, "upper_arm": on_upper}),
    }


def dressed():
    return cor.dressed(base, patch())


def build_body(model, face_role="face"):
    with dressed():
        base.build_body(model)
    if face_role == "face":
        preview_eyes(model.part("cabeca", "cabeca"))


if __name__ == "__main__":
    cena.run(sys.modules[__name__])
