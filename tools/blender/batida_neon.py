"""BATIDA NEON nova: a BATIDA corrompida, sobre o corpo da BATIDA nova (batida_novo.py).

    python3 tools/blender/batida_neon.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

O ECLIPSE apagou-lhe a memória e com ela a ternura: já não cura, faz experiências. É a médica louca, de bata preta e néon
cor-de-rosa.

- a máscara de cirurgia preta, com um sorriso cosido em luz, e por cima os olhos zangados;
- às costas, em leque, cinco seringas enormes de soro tóxico, à volta de um depósito com a caveira;
- a bata está rasgada, com a bainha a pingar néon; a cruz do peito foi riscada;
- o espelho da testa é uma mira acesa, e o chip está cravado ao lado dele;
- na prancheta já só há uma caveira e a linha do coração parada.
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
from mathutils import Matrix, Vector  # noqa: E402

import batida_novo as base  # noqa: E402
import bit_novo as bn  # noqa: E402
import corrupcao as cor  # noqa: E402
import robo_novo_cena as cena  # noqa: E402
from batida_novo import (ANKLE, ARM_PIECES, CLOSE_UPS, COAT, ELBOW, FACE_Y, HEIGHT as TALL, HIP, HOLD, ID, KNEE, SHOULDER, SKULL, TAILS, WRIST,  # noqa: E402,F401
                         arm_motion, bones, cross, facing, front, hand_frame, limb)
from bigorna_novo import mtube  # noqa: E402
from bit_novo import T, ball, hose, mbox, rod  # noqa: E402
from broto_novo import lerp, skin, stem  # noqa: E402
from corrupcao import Dyed  # noqa: E402
from mech_kit import at, frame, lathe, mring, sub  # noqa: E402

NAME = "BATIDA_NEON"
HEIGHT = TALL + 0.04
PALETTE = {
    "shell": "1e1929", "trim": "4a1a4c", "dark": "0c0910", "metal": "6f6b80", "rubber": "07050a", "screen": "08030a",
    "glow": "ff2fa0", "team": "ff2fa0", "hazard": "3a2a55", "label": "9c8ab6", "rust": "6e1158",
}
FINISH = {"metal": (0.24, 0.95), "shell": (0.44, 0.1), "trim": (0.36, 0.2), "label": (0.5, 0.0), "hazard": (0.30, 0.6), "rust": (0.38, 0.1), "dark": (0.5, 0.1)}


def finish(mats):
    cor.neon_look(mats, (1.0, 0.018, 0.28), 0.95)


# ======================================================================================
# A cara: a máscara e os olhos
# ======================================================================================
def mask(p):
    y0, y1 = FACE_Y - 0.0800, FACE_Y - 0.0140

    def f(u, v):
        x = (u - 0.5) * 2 * lerp(0.0600, 0.0900, min(1.0, v * 1.4))
        y = lerp(y0, y1 - 0.010 * (2 * u - 1) ** 2, v)
        return front(x, y, 0.0150 + 0.0110 * math.sin(math.pi * v) * (1 - (2 * u - 1) ** 2))
    skin(p, "dark", ID, f, (0, 0, -1), 0.0050, 0.0016, 22, 10)
    for v in (0.02, 0.98):
        hose(p, [f(u / 12, v) + Vector((0, 0, -0.0010)) for u in range(13)], 0.0024, "hazard", 6)
    for v in (0.30, 0.70):                                       # as pregas
        hose(p, [f(u / 12, v) + Vector((0, 0, -0.0004)) for u in range(1, 12)], 0.0011, "hazard", 5)
    smile = [f(u, 0.50 + 0.26 * (2 * u - 1) ** 2) + Vector((0, 0, -0.0022)) for u in (k / 16 for k in range(1, 16))]
    stem(p, "glow", smile, 0.0020, 0.0020, 6)
    for k, q in enumerate(smile):                                # os pontos cosidos
        if k % 2 == 1:
            h = 0.0095 if k % 4 == 1 else 0.0070
            rod(p, "glow", q + Vector((0, h, 0)), q + Vector((0, -h, 0)), 0.0015, 6)
    for s in (-1, 1):                                            # os elásticos
        for v, y in ((0.94, 1.5520), (0.10, 1.5180)):
            hose(p, [f(0.5 + s * 0.49, v), SKULL.point(-90 + s * 78, lerp(f(0.5 + s * 0.49, v).y, y, 0.6), 0.0060), Vector((s * 0.1080, y, 0.0100))], 0.0018, "hazard", 6)


def preview_face(p):
    for s in (-1, 1):
        cor.menace(p, front(s * 0.0400, FACE_Y + 0.0250, 0.0074), (0, 0, -1), s, 0.0500, 0.0380, 26)


def on_head(p, surf, *_a):
    mask(p)
    m = T(0, 0, base.HZ)
    cor.wound(p, surf, m, -146, 1.6120, 0.0300, 7, ((-38, 0.030), (-44, -0.040), (30, 0.046), (12, -0.060), (-80, -0.010)))
    cor.crack(p, surf, m, [(-152, 1.5820), (-138, 1.5400), (-148, 1.4900)], 17, 0.0036, 0.0010, 0.006, 0.014)


def headband(old):
    """A bandelete preta debruada a néon, e o espelho feito mira."""
    def build(p):
        old(Dyed(p, shell="dark", trim="glow"))
        c, d = base.band_arc(54, 0.0250)
        n = Vector((0.30, 0.34, -0.89)).normalized()
        q = facing(c + d * 0.0100 + Vector((0.0080, 0.0200, -0.0140)), n) @ Matrix.Rotation(math.radians(90), 4, "X")
        bn.dome(p, "glow", sub(q, 0, -0.0010, 0), 0.0170, 0.0070, 24)
        mring(p, "dark", sub(q, 0, 0.0030, 0), 0.0190, 0.0030, 28, 6)
        for k in range(4):
            a = math.tau * k / 4 + 0.4
            rod(p, "dark", at(q, 0.0100 * math.cos(a), 0.0064, 0.0100 * math.sin(a)), at(q, 0.0320 * math.cos(a), 0.0060, 0.0320 * math.sin(a)), 0.0014, 6)
    return build


# ======================================================================================
# Costas: o leque de seringas
# ======================================================================================
TANK = Vector((0, 1.1900, 0.2000))
FAN = ((-62.0, 0.88), (-31.0, 0.97), (0.0, 1.06), (31.0, 0.97), (62.0, 0.88))


def big_syringe(p, m, k):
    """Uma seringa gigante (`m`: Y para a ponta): o êmbolo em baixo, o soro aceso, os aros e a agulha."""
    r_ = 0.0290
    rod(p, "metal", at(m, 0, -0.060, 0), at(m, 0, 0.060, 0), 0.0080, 10)
    mtube(p, "metal", sub(m, 0, -0.062, 0), 0.0220, 0.008, 22, bevel=0.002)
    mtube(p, "dark", sub(m, 0, 0.0200, 0), 0.0420, 0.010, 24, bevel=0.003)
    mtube(p, "glow", sub(m, 0, 0.1180, 0), r_ * 0.86, 0.150, 26, bevel=0.002)
    for v in (0.0340, 0.0820, 0.1300, 0.1900):
        mring(p, "metal", sub(m, 0, v, 0), r_, 0.0036, 28, 6)
    for a in (40, 160, 280):
        a = math.radians(a)
        rod(p, "metal", at(m, r_ * math.cos(a), 0.030, r_ * math.sin(a)), at(m, r_ * math.cos(a), 0.196, r_ * math.sin(a)), 0.0026, 6)
    lathe(p, "metal", m, [(r_, 0.1940), (r_ * 0.94, 0.2060), (0.0130, 0.2260), (0.0110, 0.2440), (0.0064, 0.2460)], 26)
    lathe(p, "label", m, [(0.0056, 0.2440), (0.0044, 0.3600 + 0.02 * k), (0.0004, 0.3840 + 0.02 * k)], 10)
    ball(p, "glow", at(m, 0.0010, 0.3880 + 0.02 * k, 0), 0.0050, 10)


def back(p):
    box = T(*TANK)
    for s in (-1, 1):
        hose(p, [Vector((s * 0.070, 1.270, 0.150)), COAT.point(90 - s * 52, 1.3400, 0.0060), COAT.point(-90 + s * 74, 1.3180, 0.0080), COAT.point(-90 + s * 78, 1.2200, 0.0060),
                 COAT.point(-90 + s * 96, 1.1200, 0.0060), Vector((s * 0.076, 1.100, 0.146))], 0.0070, "hazard", 8)
    # O depósito: a coluna de vidro acesa entre duas tampas, com as barras e a caveira.
    mtube(p, "dark", box, 0.0720, 0.200, 34, bevel=0.010)
    mtube(p, "glow", box, 0.0755, 0.110, 34)
    for y in (-0.086, 0.086):
        mtube(p, "hazard", sub(box, 0, y, 0), 0.0830, 0.036, 34, bevel=0.007)
        mring(p, "glow", sub(box, 0, y, 0), 0.0836, 0.0026, 34, 6)
    for k in range(7):
        a = math.tau * k / 7 + 0.45
        rod(p, "metal", at(box, 0.0790 * math.cos(a), -0.080, 0.0790 * math.sin(a)), at(box, 0.0790 * math.cos(a), 0.080, 0.0790 * math.sin(a)), 0.0042, 8)
    mbox(p, "dark", T(0, 1.1900, 0.2790), (0.090, 0.092, 0.014), 0.008, 2)
    cor.skull(p, facing((0, 1.1880, 0.2870), (0, 0, 1)), 0.0660, "glow", "rubber")
    # O leque.
    for k, (deg, y) in enumerate(FAN):
        a = math.radians(deg)
        d = Vector((math.sin(a), math.cos(a), 0.20)).normalized()
        q = Vector((0, 1.2700, 0.2060)) + Vector((math.sin(a) * 0.062, math.cos(a) * 0.042, 0.010 - abs(deg) * 0.0004))
        m = frame(q, d, (0, 0, 1)) @ T(0, 0.070, 0)
        big_syringe(p, m, 2 - abs(k - 2))
        mtube(p, "dark", frame(q, d), 0.0200, 0.040, 18, bevel=0.004)
    # Os tubos que lhe metem o soro no pescoço e nos ombros.
    for s in (-1, 1):
        hose(p, [Vector((s * 0.050, 1.2900, 0.215)), Vector((s * 0.086, 1.3800, 0.170)), Vector((s * 0.060, 1.4200, 0.080)), Vector((s * 0.030, 1.4180, 0.020))], 0.0068, "glow", 8)
        hose(p, [Vector((s * 0.070, 1.2300, 0.225)), Vector((s * 0.150, 1.2600, 0.190)), Vector((s * 0.185, 1.3200, 0.080))], 0.0060, "glow", 8)


# ======================================================================================
# A bata, o peito e as marcas
# ======================================================================================
def on_torso(p, surf, *_a):
    cor.scratched(p, surf, 0.0, 1.2220, 0.052, 3, "glow")
    cor.crack(p, surf, ID, [(-134, 1.3300), (-150, 1.2500), (-132, 1.1700), (-148, 1.0500)], 5, 0.0048)
    cor.crack(p, surf, ID, [(-40, 1.0100), (-26, 1.1000), (-44, 1.1800)], 6, 0.0042)
    cor.crack(p, surf, ID, [(70, 1.3300), (54, 1.2300), (76, 1.1200), (60, 0.9900)], 7, 0.0046)


def torn(old):
    """As abas da bata rasgadas, a pingar."""
    def build(p):
        old(p)
        dice = random.Random(4)
        for s in (-1, 1):
            for a0, a1, low, n in ((50, 79, 0.806, 5), (108, 176, 0.694, 10)):
                pts = [TAILS.point(-90 + s * lerp(a0, a1, k / n), low, 0.0) for k in range(n + 1)]
                cor.rags(p, "shell", pts, (0, -1, 0), 0.02, 0.040, 0.100, 11 + s + n, 0.0050, "glow")
                del dice
                dice = random.Random(9)
    return build


def clipboard(p, side=-1):
    H = hand_frame(side, HOLD)
    n = (H.to_3x3() @ Vector((0, 0, -1))).normalized()
    m = facing(at(H, -0.0190, -0.1080, -0.0452), n) @ T(0, -0.0830, 0)
    mbox(p, "dark", m, (0.140, 0.198, 0.0080), 0.0040, 2)
    mbox(p, "hazard", sub(m, 0, 0, 0.0030), (0.130, 0.188, 0.0040), 0.0030, 2)
    mbox(p, "rubber", sub(m, 0, -0.0060, 0.0050), (0.118, 0.168, 0.0030), 0.0010, 1)
    mbox(p, "metal", sub(m, 0, 0.0860, 0.0070), (0.054, 0.020, 0.0080), 0.002, 1)
    cor.skull(p, sub(m, 0, 0.0220, 0.0070), 0.0720, "glow", "rubber", 0.0016)
    beat = [(-0.052, 0.0), (-0.030, 0.0), (-0.024, 0.016), (-0.016, -0.014), (-0.010, 0.0), (0.052, 0.0)]
    stem(p, "glow", [at(m, x, -0.0600 + y, 0.0072) for x, y in beat], 0.0016, 0.0016, 5, 0.004)


def on_cap(p, surf, m, side):
    cor.ringed(p, surf, m, -0.020, -160, 40, 0.0032)


def patch():
    return {
        "head": cor.grown(base.head, on_head, ("glow", "glass", "face", "screen")), "preview_face": preview_face, "hair": lambda p, old=base.hair: old(Dyed(p, trim="rust", shell="hazard")),
        "headband": headband(base.headband), "torso": cor.grown(base.torso, on_torso), "coat": lambda p, old=base.coat: old(Dyed(p, trim="glow")),
        "stethoscope": lambda p, old=base.stethoscope: old(Dyed(p, trim="glow", label="glow")), "skirt": torn(lambda p, old=base.skirt: old(Dyed(p, rust="hazard"))),
        "back": back, "clipboard": clipboard, "shoulder": cor.cap(base, on_cap), **cor.scars(base, 21, r_=0.0036),
    }


def dressed():
    return cor.dressed(base, patch())


def build_body(model, face_role="face"):
    with dressed():
        base.build_body(model, face_role)


if __name__ == "__main__":
    cena.run(sys.modules[__name__])
