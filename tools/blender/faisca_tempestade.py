"""FAÍSCA TEMPESTADE novo: o FAÍSCA corrompido, sobre o corpo do FAÍSCA novo (faisca_novo.py).

    python3 tools/blender/faisca_tempestade.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

O ECLIPSE apagou-lhe a memória e a tempestade ficou à solta: já não há caçador, só há o demónio do trovão. Aço preto e
relâmpagos roxos.

- os chifres e a máscara de oni, com quatro presas, sobre o ecrã;
- os seis tambores do trovão ganharam espigões e um aro de raios inteiro à volta das costas;
- dois sabres cruzados, com a lâmina partida a brilhar;
- das ombreiras e dos antebraços saem cristais da singularidade;
- o chip está cravado no capuz, e os raios descem dele pelo corpo todo.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import corrupcao as cor  # noqa: E402
import faisca_novo as base  # noqa: E402
import robo_novo_cena as cena  # noqa: E402
from batida_novo import facing  # noqa: E402
from bit_novo import S, T  # noqa: E402
from broto_novo import lerp, stem  # noqa: E402
from eclipse_novo import fang  # noqa: E402
from faisca_novo import (ANKLE, ARM_LOOK, ARM_PIECES, CLOSE_UPS, DRUMS, ELBOW, FACE_Y, HIP, ID, KNEE, SHOULDER, SHOW, STORM, STORM_R, WRIST, X, Y, Z,  # noqa: E402,F401
                         Flat, Through, arm_motion, bones, box, drum_frame, front, gem, hexa, leap, limb, zigzag)
from mech_kit import at, frame, mring, sub  # noqa: E402

NAME = "FAISCA_TEMPESTADE"
HEIGHT = base.HEIGHT + 0.06
PALETTE = {
    "shell": "1a1a28", "trim": "4c4a66", "dark": "0b0a12", "metal": "6d6a82", "rubber": "06050a", "screen": "05020a",
    "glow": "a23dff", "team": "a23dff", "hazard": "3a2168", "rust": "2a2340", "spark": "c07bff",
}
FINISH = {"metal": (0.26, 0.94), "shell": (0.34, 0.25), "trim": (0.30, 0.75), "hazard": (0.34, 0.5), "rust": (0.40, 0.3), "dark": (0.5, 0.1)}


def finish(mats):
    cor.neon_look(mats, (0.27, 0.0, 1.0), 0.85, extra=(("spark", (0.30, 0.0, 1.0), 1.0),))


# ======================================================================================
# A cabeça de oni
# ======================================================================================
def horn(p, side, points, r_):
    """Um chifre: quatro faces, a torcer-se para cima, com um fio de néon na aresta e anéis na raiz."""
    pts = [Vector((side * q[0], q[1], q[2])) for q in points]
    n = len(pts) - 1
    for k, (a, b) in enumerate(zip(pts, pts[1:])):
        r0, r1 = r_ * (1 - k / n) ** 0.8, r_ * (1 - (k + 1) / n) ** 0.8
        d = (b - a).normalized()
        u = d.cross(Z).normalized()
        w = d.cross(u)
        ring = lambda q, r: [q + u * r, q + w * r * 1.25, q - u * r, q - w * r * 1.25]
        gem(p, "dark" if k else "rust", ID, ring(a - d * 0.004, r0) + (ring(b, r1) if r1 > 0.001 else [b]), 0.0)
        if k < n - 1:
            mring(p, "glow", frame(a.lerp(b, 0.12), d), r0 * 1.10, 0.0026, 12, 5)
    stem(p, "glow", [q + Vector((side * r_ * 0.5 * (1 - k / n), 0, -r_ * 1.02 * (1 - k / n) ** 0.8)) for k, q in enumerate(pts)], 0.0034, 0.0014, 5)


def oni(p):
    """A queixada de aço com as presas de luz."""
    M0 = base.HEAD
    q = Flat(Through(p, M0))
    for M in (ID, S):
        base.plate(q, "rust", M, [(0, 1.5350, -0.1640), (0.0700, 1.5400, -0.1480), (0.0500, 1.4740, -0.1280), (0, 1.4640, -0.1500)], base.MID, 0.0120, 0.0030, 0.0, 0.0)
        base.plate(q, "rust", M, [(0.0700, 1.5400, -0.1480), (0.1220, 1.5560, -0.0860), (0.0980, 1.4900, -0.0600), (0.0500, 1.4740, -0.1280)], base.MID, 0.0110, 0.0026, 0.0010, 0.0)
        for k, (x, y, z, ln, up) in enumerate(((0.0560, 1.5160, -0.1560, 0.0560, 1), (0.0240, 1.5260, -0.1660, 0.0300, 1), (0.0840, 1.5200, -0.1320, 0.0340, 1))):
            fang(q, "trim" if k == 0 else "glow", M @ Vector((x, y - 0.012, z)), M.to_3x3() @ Vector((0.10, up, -0.16)), ln, 0.0100 if k == 0 else 0.0070, Z, 0.8)
        pts = [M @ Vector(v) for v in ((0.0040, 1.5000, -0.1690), (0.0240, 1.5080, -0.1660), (0.0400, 1.4960, -0.1560), (0.0600, 1.5080, -0.1500), (0.0840, 1.5060, -0.1240))]
        zigzag(q, "glow", pts, 0.0032, 0.0022)


def preview_face(p):
    for s in (-1, 1):
        cor.menace(p, front(s * 0.0560, FACE_Y + 0.0040, 0.0016), (s * 0.35, 0, -1), s, 0.0680, 0.0400, 22, thick=0.0024)


def on_head(p, surf, *_a):
    oni(p)
    for s in (-1, 1):
        horn(p, s, ((0.0680, 1.7300, -0.1300), (0.1050, 1.8000, -0.1760), (0.1560, 1.8700, -0.1820), (0.1900, 1.9500, -0.1420), (0.1880, 2.0500, -0.1000)), 0.0340)
        horn(p, s, ((0.1330, 1.6900, -0.0400), (0.1900, 1.7200, -0.0600), (0.2280, 1.7700, -0.0580), (0.2400, 1.8300, -0.0400)), 0.0210)
    c = Vector((0, 0, 0.0))
    cor.wound(p, surf, T(*c), -160, 1.7000, 0.0320, 7, ((40, 0.030), (26, -0.060), (-40, 0.020), (-34, -0.080), (-90, 0.010)))


# ======================================================================================
# Costas: os tambores com espigões, o aro de raios e os sabres cruzados
# ======================================================================================
def drum(old):
    def build(p, m):
        old(cor.Dyed(p, shell="glow", hazard="hazard"), m)
        for k in range(6):
            a = math.radians(60 * k + 30)
            d = m.to_3x3() @ Vector((math.cos(a), 0, math.sin(a)))
            fang(p, "metal", at(m, 0.0680 * math.cos(a), 0, 0.0680 * math.sin(a)), d, 0.0420, 0.0120, m.to_3x3() @ Y, 0.8)
    return build


def thunder(old):
    """O aro de raios fecha-se por cima e por baixo, e mais dois saltam para os lados."""
    def build(p):
        old(p)
        q = Flat(p)
        top = [drum_frame(0, s).translation for s in (1, -1)]
        low = [drum_frame(len(DRUMS) - 1, s).translation for s in (1, -1)]
        crown = STORM + Vector((0, STORM_R * 1.12, 0.0100))
        for s, a in zip((1, -1), top):
            zigzag(q, "spark", leap(a + (crown - a).normalized() * 0.066, crown, 0.0240, 6, 71 + s), 0.0050, 0.0030)
        foot = STORM + Vector((0, -STORM_R * 0.94, 0.0100))
        for s, a in zip((1, -1), low):
            zigzag(q, "spark", leap(a + (foot - a).normalized() * 0.066, foot, 0.0260, 7, 81 + s), 0.0050, 0.0028)
            out = Vector((s * 0.92, -0.38, 0)).normalized()
            zigzag(q, "spark", leap(a + out * 0.070, a + out * 0.2200, 0.0200, 5, 91 + s), 0.0040, 0.0006)
        for s, a in zip((1, -1), top):
            out = Vector((s * 0.62, 0.78, 0)).normalized()
            zigzag(q, "spark", leap(a + out * 0.070, a + out * 0.2100, 0.0200, 5, 95 + s), 0.0040, 0.0006)
        cor.crystal(p, crown + Vector((0, -0.028, 0)), (0, 1, 0), 0.110, 0.0230, 0.2)
        cor.crystal(p, crown + Vector((0, 0.010, 0)), (0, -1, 0), 0.090, 0.0200, 0.5)
    return build


def back(old):
    """Dois sabres em cruz; o da esquerda está partido, com a lâmina à mostra."""
    def build(p):
        old(p)
        q = Flat(p)
        a, b = Vector((0.1700, 1.0100, 0.2340)), Vector((-0.1200, 1.4900, 0.2220))
        d = (b - a).normalized()
        m = frame(a, d, (0, 0, 1))
        ln = (b - a).length
        pts = [(-0.018, 0.10), (0.018, 0.13), (0.018, ln - 0.02), (-0.018, ln - 0.02)]
        bn.prism(q, "metal", m, pts, 0.0110, 0.0030)
        bn.prism(q, "glow", m, [(0.014, 0.135), (0.026, 0.150), (0.026, ln - 0.02), (0.014, ln - 0.02)], 0.0060, 0.0)
        for k, (u, v, w) in enumerate(((-0.006, 0.060, 0.010), (0.010, 0.020, -0.006))):         # os bocados da lâmina
            gem(q, "metal", sub(m, u, v, w, rot=(0, 0, 14 - 40 * k)), [(-0.014, -0.022, -0.004), (0.012, -0.014, -0.004), (0.016, 0.020, -0.004), (-0.010, 0.016, -0.004), (0.0, 0.0, 0.005)], 0.0)
        g = sub(m, 0, ln, 0)
        bn.prism(q, "hazard", g @ Matrix.Rotation(math.radians(90), 4, "X"), [(-0.036, -0.022), (0.036, -0.022), (0.044, 0.0), (0.036, 0.022), (-0.036, 0.022), (-0.044, 0.0)], 0.0100, 0.0020)
        h = sub(m, 0, ln + 0.090, 0)
        box(q, "dark", h, (0.0270, 0.1700, 0.0220), 0.0060)
        for k in range(5):
            for s in (-1, 1):
                bn.prism(q, "glow", sub(h, 0, -0.064 + 0.032 * k, s * 0.0110), [(0, -0.0110), (0.0090, 0), (0, 0.0110), (-0.0090, 0)], 0.0026, 0.0)
        box(q, "metal", sub(m, 0, ln * 0.52, -0.030), (0.0520, 0.0240, 0.0560), 0.0050)
    return build


# ======================================================================================
# As rachas e os cristais
# ======================================================================================
def on_torso(p, surf, *_a):
    M = base.TRUNK
    cor.crack(p, surf, M, [(-140, 1.3600), (-122, 1.2800), (-138, 1.2000), (-112, 1.1200), (-126, 1.0700)], 5, 0.0064)
    cor.crack(p, surf, M, [(-122, 1.2800), (-92, 1.2600), (-74, 1.3100)], 8, 0.0050)
    cor.crack(p, surf, M, [(-112, 1.1200), (-80, 1.1000), (-58, 1.1500)], 9, 0.0050)
    cor.crack(p, surf, M, [(-20, 1.3300), (-40, 1.2300), (-24, 1.1300)], 10, 0.0050)


def on_cap(p, surf, m, side):
    cor.crystals(p, surf, m, ((-40, 0.0600, 0.110), (10, 0.0700, 0.150), (50, 0.0500, 0.090)), 5 + side)
    cor.crack(p, surf, m, [(-80, 0.010), (-30, -0.010), (20, 0.0), (60, -0.030)], 30 + side, 0.0046)


def on_fore(p, surf, m, side):
    cor.crystals(p, surf, m, ((20, -0.0800, 0.080), (-10, -0.1500, 0.060)) if side < 0 else ((20, -0.0700, 0.060),), 15 + side)


def patch():
    return {
        "head": cor.grown(base.head, on_head, ("glow", "glass", "face", "screen", "spark")), "preview_face": preview_face, "drum": drum(base.drum), "thunder": thunder(base.thunder),
        "back": back(base.back), "torso": cor.grown(base.torso, on_torso), "shoulder": cor.cap(base, on_cap),
        **cor.scars(base, 41, {"upper_arm": {"crack": [(-70, 0.22), (-24, 0.46), (-58, 0.80)]}, "forearm": {"crack": [(-110, 0.18), (-64, 0.42), (-104, 0.70)]},
                               "thigh": {"crack": [(-120, 0.18), (-70, 0.38), (-106, 0.60), (-80, 0.80)], "crack2": [(-30, 0.30), (4, 0.52), (-16, 0.74)]},
                               "shin": {"crack": [(-70, 0.18), (-104, 0.42), (-76, 0.72)]}}, 0.0048, {"forearm": on_fore}),
    }


def dressed():
    return cor.dressed(base, patch())


def build_body(model, face_role="face"):
    with dressed():
        base.build_body(model, face_role)


if __name__ == "__main__":
    cena.run(sys.modules[__name__])
