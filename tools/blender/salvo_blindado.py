"""SALVO BLINDADO novo: o SALVO corrompido, sobre o corpo do SALVO novo (salvo_novo.py).

    python3 tools/blender/salvo_blindado.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

O ECLIPSE apagou-lhe os companheiros da memória; sobrou uma máquina de guerra que só conhece alvos. Preto-azeitona e
vermelho de mira.

- quatro óculos de visão noturna em cima da fresta, todos acesos;
- blocos de blindagem reativa no tambor, nas coxas e nas canelas, e grades de ferro à volta das ombreiras;
- um casulo de mísseis em cada ombro, com dentes de tubarão pintados;
- lança-fumos, arame farpado e, na antena, a bandeira preta da caveira;
- na caldeira do peito arde uma caveira, e o chip está cravado no capacete.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import corrupcao as cor  # noqa: E402
import robo_novo_cena as cena  # noqa: E402
import salvo_novo as base  # noqa: E402
from batida_novo import facing  # noqa: E402
from bigorna_novo import mtube  # noqa: E402
from bit_novo import T, bolt, dome, mbox, rod  # noqa: E402
from broto_novo import lerp, skin, stem  # noqa: E402
from eclipse_novo import fang  # noqa: E402
from mech_kit import at, frame, mring, sub  # noqa: E402
from salvo_novo import (ANKLE, ARM_PIECES, C, CLOSE_UPS, COMMANDS, ELBOW, HELM, HIP, HZ, ID, KNEE, POD, POD_D, POD_H, POD_W, R0, SHOULDER, W, WRIST,  # noqa: E402,F401
                        arm_motion, away, bones, drum, front, limb, tag)

NAME = "SALVO_BLINDADO"
HEIGHT = base.HEIGHT + 0.06
PALETTE = {
    "shell": "24271f", "trim": "3c4035", "dark": "0c0d0b", "metal": "64655e", "rubber": "070706", "screen": "080302",
    "glow": "ff2a1a", "team": "ff2a1a", "hazard": "4a4c44", "label": "a39f8e", "rust": "3b2a22",
}
FINISH = {"metal": (0.34, 0.90), "shell": (0.52, 0.15), "trim": (0.50, 0.2), "rust": (0.6, 0.1), "hazard": (0.36, 0.8), "rubber": (0.85, 0.0), "label": (0.5, 0.1), "dark": (0.55, 0.1)}
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def finish(mats):
    cor.neon_look(mats, (1.0, 0.016, 0.004), 0.95)


# ======================================================================================
# Blindagem
# ======================================================================================
def brick(p, m, w=0.0620, h=0.0400, d=0.0240, hot=False):
    """Um bloco de blindagem reativa (`m`: Z para fora), com os dois parafusos e, se for dos quentes, a risca acesa."""
    mbox(p, "trim", sub(m, 0, 0, d * 0.5), (w, h, d), 0.0050, 2)
    mbox(p, "shell", sub(m, 0, 0, d + 0.0012), (w * 0.74, h * 0.62, 0.0050), 0.0020, 1)
    for s in (-1, 1):
        bolt(p, at(m, s * w * 0.42, h * 0.32, d), m.to_3x3() @ Z, 0.0042, washer=False)
    if hot:
        mbox(p, "glow", sub(m, 0, 0, d + 0.0040), (w * 0.52, 0.0060, 0.0030), 0.0010, 1)


def wall(p, surf, M, degs, ys, w, h, seed=0):
    """Blocos encostados à superfície de um membro."""
    for i, y in enumerate(ys):
        for j, deg in enumerate(degs):
            got = surf.round(M, deg, y)
            if got:
                q, n = got
                up = M.to_3x3() @ Y
                n = (n - up * n.dot(up)).normalized()
                brick(p, facing(q - n * 0.004, n, up), w, h, 0.0190, (i + 2 * j + seed) % 3 == 0)


def slats(p, corners, y0, y1, count, r_=0.0050):
    """Uma grade: barras de ferro à volta dos cantos (x, z), entre duas alturas."""
    pts = [Vector((x, 0, z)) for x, z in corners]
    for k in range(count):
        y = lerp(y0, y1, k / (count - 1))
        for a, b in zip(pts, pts[1:]):
            rod(p, "metal", a + Y * y, b + Y * y, r_ * (1.3 if k in (0, count - 1) else 1.0), 7)
    for q in pts:
        rod(p, "dark", q + Y * (y0 - 0.012), q + Y * (y1 + 0.012), r_ * 1.5, 8)


def barbed(p, pts, turns=0.012, step=0.030):
    """Arame farpado pelos pontos."""
    pts = [Vector(q) for q in pts]
    bn.hose(p, pts, 0.0030, "metal", 6)
    ext = [2 * pts[0] - pts[1]] + pts + [2 * pts[-1] - pts[-2]]
    path = [bn._catmull(ext[i], ext[i + 1], ext[i + 2], ext[i + 3], k / 10) for i in range(len(pts) - 1) for k in range(10)]
    gone, want, n = 0.0, step, 0
    for a, b in zip(path, path[1:]):
        gone += (b - a).length
        if gone >= want:
            want += step
            d = (b - a).normalized()
            u = d.cross(Y if abs(d.y) < 0.8 else X).normalized()
            for k in range(4):
                v = (Matrix.Rotation(math.radians(90 * k + 40 * n), 3, d) @ u) + d * (0.25 if k % 2 else -0.25)
                fang(p, "metal", b, v, 0.0170, 0.0022, d, 0.9)
            n += 1


# ======================================================================================
# A cabeça
# ======================================================================================
def goggles(p):
    """Quatro óculos de visão noturna, presos ao capacete por um braço."""
    root = HELM.point(-90, 1.5300, 0.0060)
    mbox(p, "dark", T(0, 1.5320, root.z - 0.0040), (0.0700, 0.0440, 0.0300), 0.006, 2)
    mbox(p, "metal", T(0, 1.5040, root.z - 0.0260), (0.0360, 0.0500, 0.0240), 0.005, 2)
    mbox(p, "dark", T(0, 1.4860, root.z - 0.0400), (0.1900, 0.0240, 0.0340), 0.007, 2)
    for k, (x, y, yaw, long) in enumerate(((-0.0800, 1.4860, -20, 0.066), (-0.0290, 1.4880, -4, 0.086), (0.0290, 1.4880, 4, 0.086), (0.0800, 1.4860, 20, 0.066))):
        d = Vector((math.sin(math.radians(yaw)), -0.04, -math.cos(math.radians(yaw)))).normalized()
        q = Vector((x, y, root.z - 0.0400))
        m = frame(q, d, (0, 1, 0))
        mtube(p, "dark", sub(m, 0, long * 0.42, 0), 0.0225, long, 26, bevel=0.003)
        mtube(p, "trim", sub(m, 0, long * 0.76, 0), 0.0265, 0.028, 28, bevel=0.004)
        mring(p, "metal", sub(m, 0, long * 0.94, 0), 0.0225, 0.0036, 28, 6)
        dome(p, "glow", sub(m, 0, long * 0.90, 0), 0.0200, 0.0090, 24)


def preview_face(p):
    for s in (-1, 1):
        cor.menace(p, front(s * 0.0560, 1.4170, 0.0020), (0, 0, -1), s, 0.0700, 0.0400, 20)
    cor.grin(p, front, (-0.0420, 0.0420, 6), 1.3570, 0.0130, 0.0024, r_=0.0014)


def on_head(p, surf, *_a):
    goggles(p)
    m = T(0, 0, HZ)
    cor.wound(p, surf, m, -146, 1.5180, 0.0340, 9, ((-40, 0.030), (-36, -0.040), (30, 0.046), (34, -0.030), (90, 0.010)))
    cor.crack(p, surf, m, [(-30, 1.5500), (-14, 1.5100), (-32, 1.4600)], 3, 0.0042)


# ======================================================================================
# O tambor, as costas e os ombros
# ======================================================================================
def on_torso(p, surf, *_a):
    for d in (-24, -46):
        for k, x in enumerate((-0.184, -0.118, 0.118, 0.184)):
            brick(p, tag(x, d, -0.002), 0.0600, 0.0480, 0.0230, (k + (d == -46)) % 2 == 0)
    for x in (-0.150, 0.150):
        for d in (47, 63):
            brick(p, tag(x + 0.034, d, -0.002), 0.0600, 0.0460, 0.0220, d == 63 and x < 0)
            brick(p, tag(x - 0.034, d, -0.002), 0.0600, 0.0460, 0.0220, d == 47 and x > 0)
    m = frame(drum(0, 26, 0.0220), away(26), base.upward(26))
    face = m @ Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    cor.skull(p, face, 0.0600, "rubber", "glow", 0.0040)
    for s in (-1, 1):                               # os lança-fumos, três de cada lado da torre
        for k in range(3):
            d = Vector((s * (0.46 + 0.20 * k), 0.86, -0.72 + 0.34 * k)).normalized()
            q = Vector((s * (0.150 + 0.012 * k), 1.3060, -0.124 + 0.046 * k))
            g = frame(q, d)
            mtube(p, "dark", sub(g, 0, 0.0240, 0), 0.0165, 0.060, 18, bevel=0.003)
            mring(p, "metal", sub(g, 0, 0.0530, 0), 0.0150, 0.0030, 18, 6)
            mtube(p, "glow", sub(g, 0, 0.0500, 0), 0.0110, 0.004, 14)
    cor.crack(p, surf, ID, [(-128, 1.2300), (-112, 1.1500), (-130, 1.0600), (-116, 0.9500)], 5, 0.0056)
    cor.crack(p, surf, ID, [(-52, 1.2200), (-66, 1.1000), (-50, 0.9700)], 6, 0.0050)


def back(old):
    """O equipamento das costas, mais a bandeira preta na antena, o arame e a grade."""
    def build(p):
        old(p)
        a = Vector((-0.098, 1.206, 0.270))
        top, low = a + Vector((-0.0110, 0.4060, 0.0900)), a + Vector((-0.0045, 0.2300, 0.0200))

        def flag(u, v):
            q = low.lerp(top, v)
            wave = 0.018 * math.sin(u * 7.0 + v * 1.6) * u
            tear = 0.10 * abs(((v * 3) % 1.0) - 0.5) if u > 0.96 else 0.0
            return q + Vector((-0.230 * u * (1 - tear), -0.020 * u, 0.045 * u + wave))
        skin(p, "dark", ID, flag, (0, 0, 1), 0.0040, 0.0008, 12, 8)
        c = flag(0.46, 0.5)
        n = (flag(0.56, 0.5) - flag(0.36, 0.5)).cross(top - low).normalized()
        for s in (-1, 1):
            nn = n * s
            cor.skull(p, facing(c + nn * 0.0040, nn), 0.1050, "glow", "rubber", 0.0026)
        ring = [Vector((0.006 + 0.176 * math.cos(math.tau * k / 14), 1.2620 + 0.030 * math.sin(math.tau * k / 14 * 2), 0.2900 + 0.070 * math.sin(math.tau * k / 14))) for k in range(15)]
        barbed(p, ring)
        for s in (-1, 1):                           # os escapes em brasa
            m = frame((s * 0.070, 0.958, 0.232), (0, -1, 0.62), (0, 0, 1))
            mring(p, "glow", sub(m, 0, 0.0640, 0), 0.0420, 0.0040, 26, 6)
            mtube(p, "glow", sub(m, 0, 0.0300, 0), 0.0290, 0.004, 22)
    return build


def jaws(p, m):
    """A boca de tubarão à volta das quatro bocas de um casulo, e o olho de lado."""
    w, h, z = POD_W - 0.018, POD_H - 0.010, -POD_D / 2 - 0.0100
    for row in (-1, 1):
        for k in range(7):
            x = lerp(-w / 2, w / 2, (k + 0.5) / 7)
            d = w / 15
            a, b, c = (x - d, row * h / 2), (x + d, row * h / 2), (x, row * (h / 2 - 0.0300))
            bn.prism(p, "glow", m @ T(0, 0, z), [a, b, c], 0.0050, 0.0)
    for s in (-1, 1):
        f = m @ facing((s * (POD_W / 2 + 0.0050), 0.030, -0.070), (s, 0, 0))
        side = 1 if (f.to_3x3() @ X).dot(m.to_3x3() @ Z) < 0 else -1          # para a frente do casulo
        bn.prism(p, "glow", f, [(side * x, y) for x, y in ((0.034, -0.010), (0.010, 0.014), (-0.030, 0.022), (-0.018, -0.006), (0.006, -0.016))], 0.0040, 0.0)


def on_cap(p, surf, m, side):
    s = side
    if side < 0:                                    # o casulo a mais, à esquerda
        q = Vector((-POD.x, POD.y + 0.030, POD.z))
        mtube(p, "dark", T(-0.392, 1.3080, 0.004), 0.0700, 0.040, 30, bevel=0.004)
        base.pod(p, T(*q), "66")
        base.missiles(p, T(*q))
        jaws(p, T(*q))
    # A grade à volta da ombreira.
    x0, x1, z0, z1 = 0.300, 0.548, -0.150, 0.150
    slats(p, [(s * x0, z0), (s * (x1 - 0.050), z0 - 0.010), (s * x1, z0 + 0.050), (s * x1, z1 - 0.050), (s * (x1 - 0.050), z1 + 0.010)], 1.0900, 1.2300, 5)
    for x, y, z in ((x1, 1.2300, 0.0), (x1, 1.1000, 0.0)):
        rod(p, "dark", Vector((s * (x - 0.004), y, z)), Vector((s * 0.440, 1.2300 if y > 1.2 else 1.1900, z)), 0.0060, 8)


def pods(old):
    def build(model):
        old(model)
        jaws(base.Through(model.part("casulo.R", "peito"), base.BODY), T(*POD))
    return build


def on_thigh(p, surf, m, side):
    ln = (HIP - KNEE).length
    wall(p, surf, m, (-120, -80, -40, 0, 40), (-0.42 * ln, -0.66 * ln), 0.0560, 0.0440, side)


def on_shin(p, surf, m, side):
    ln = (KNEE - ANKLE).length
    wall(p, surf, m, (-130, -90, -50), (-0.52 * ln,), 0.0560, 0.0500, side)


def on_fore(p, surf, m, side):
    if side < 0:
        ln = (ELBOW - WRIST).length
        ring = []
        for k in range(28):
            got = surf.round(m, k * 40.0, -lerp(0.34, 0.66, k / 27) * ln)
            if got:
                ring.append(got[0] + got[1] * 0.007)
        if len(ring) > 6:
            barbed(p, ring)


def patch():
    return {
        "head": cor.grown(base.head, on_head, ("glow", "glass", "face", "screen")), "preview_face": preview_face, "torso": cor.grown(base.torso, on_torso), "back": back(base.back),
        "shoulder": cor.cap(base, on_cap), "pods": pods(base.pods),
        **cor.scars(base, 81, {"thigh": {}, "shin": {}, "forearm": {"crack": [(-110, 0.16), (-70, 0.40), (-100, 0.62)]}}, 0.0042, {"thigh": on_thigh, "shin": on_shin, "forearm": on_fore}),
    }


def dressed():
    return cor.dressed(base, patch())


def build_body(model, face_role="face"):
    with dressed():
        base.build_body(model, face_role)


if __name__ == "__main__":
    cena.run(sys.modules[__name__])
