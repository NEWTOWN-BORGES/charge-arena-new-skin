"""GANCHO NEGRO novo: o GANCHO corrompido, sobre o corpo do GANCHO novo (gancho_novo.py).

    python3 tools/blender/gancho_negro_novo.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

O ECLIPSE apagou-lhe o sonho de ser capitão; o que ficou foi um fantasma do fundo do mar, com um navio que não existe. É
o pirata amaldiçoado: preto, latão escurecido e verde-fantasma.

- o bicórnio rasgado com a caveira de néon, por cima do gorro;
- no ombro, o papagaio, agora só ossos e olhos acesos;
- das costas saem-lhe os tentáculos do Kraken, com as ventosas a brilhar, à volta do leme partido;
- a capa é a bandeira da caveira, e a lanterna tem lá dentro uma alma penada;
- correntes ao peito, e o chip do ECLIPSE cravado ao lado do olho.
"""
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import corrupcao as cor  # noqa: E402
import gancho_novo as base  # noqa: E402
import robo_novo_cena as cena  # noqa: E402
from batida_novo import facing  # noqa: E402
from bigorna_novo import mtube  # noqa: E402
from bit_novo import T, ball, hose, rod  # noqa: E402
from broto_novo import leaf, lerp, skin, stem  # noqa: E402
from eclipse_novo import fang  # noqa: E402
from faisca_novo import gem  # noqa: E402
from gancho_novo import (ANKLE, ARM_LOOK, ARM_PIECES, CLOSE_UPS, COAT, ELBOW, EYE, HEAD, HIP, HOOD, ID, KNEE, LOOK, SHOULDER, SHOW, TOP_Y, WHEEL, WRIST,  # noqa: E402,F401
                         YARD, arm_motion, bones, cape, coat_at, limb, open_deg)
from mech_kit import at, frame, lathe, mring, sub  # noqa: E402

NAME = "GANCHO_NEGRO"
HEIGHT = base.HEIGHT + 0.16
PALETTE = {
    "shell": "16171d", "trim": "26343a", "dark": "0b0c10", "metal": "7a6236", "rubber": "07080a", "screen": "020806",
    "glow": "1fffa8", "team": "1fffa8", "hazard": "3a4a48", "label": "9fb0a6", "rust": "2c2622",
}
FINISH = {"metal": (0.34, 0.95), "shell": (0.50, 0.05), "trim": (0.62, 0.0), "label": (0.60, 0.0), "rust": (0.55, 0.1), "dark": (0.5, 0.1), "hazard": (0.5, 0.3)}
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def finish(mats):
    cor.neon_look(mats, (0.0, 0.90, 0.20), 0.55)


# ======================================================================================
# O bicórnio (nas medidas do desenho da cabeça)
# ======================================================================================
CROWN = Vector((0, 1.6240, 0.0060))


def brim(deg, v, lift=0.0):
    """A aba: sai da copa em baixo; à frente e atrás levanta-se a prumo, e aos lados acaba em bico."""
    a = math.radians(deg)
    side = abs(math.cos(a)) ** 3.0
    back_ = max(0.0, math.sin(a))
    r_ = 0.1700 + v * (0.0300 + 0.1700 * side)
    y = 0.0040 + v * ((0.2000 - 0.0500 * back_) * (1 - side) ** 0.8 + 0.0300 * side) - 0.0260 * side * math.sin(math.pi * v)
    tear = 0.0
    for d, w, deep in ((-128, 5.0, 0.30), (52, 6.0, 0.36), (118, 7.0, 0.24)):
        tear = max(tear, deep * max(0.0, 1 - abs(deg - d) / w))
    v2 = 1 - tear * v
    q = Vector((math.cos(a) * r_ * v2 ** 0.25, y * v2, math.sin(a) * (r_ - 0.050 * v * (1 - side))))
    out = Vector((math.cos(a), 0.2, math.sin(a))).normalized()
    return CROWN + q + out * lift


def bicorne(p):
    lathe(p, "shell", T(*CROWN) @ Matrix.Diagonal((1.0, 1.0, 0.98, 1.0)), [(0.1740, -0.0140), (0.1720, 0.0200), (0.1600, 0.0780), (0.1300, 0.1200), (0.0760, 0.1420), (0.0, 0.1480)], 40)
    mring(p, "glow", T(CROWN.x, CROWN.y + 0.0040, CROWN.z), 0.1760, 0.0052, 48, 6)
    for a, b in ((-180.0, -90.0), (-90.0, 0.0), (0.0, 90.0), (90.0, 180.0)):
        skin(p, "shell", ID, lambda u, v, a=a, b=b: brim(lerp(a, b, u), v), CROWN, 0.0090, 0.0024, 18, 8)
    rim = [brim(d, 1.0, -0.003) for d in range(-180, 181, 6)]
    for k in range(0, 60, 15):
        hose(p, rim[k:k + 16], 0.0058, "metal", 8)
    # A caveira na aba da frente, com os ossos cruzados.
    q = brim(-90, 0.56)
    n = Vector((0, 0.16, -1)).normalized()
    m = facing(q + n * 0.0050, n)
    for s in (-1, 1):
        a, b = at(m, -s * 0.0640, -0.0440, 0.0030), at(m, s * 0.0640, 0.0220, 0.0030)
        rod(p, "glow", a, b, 0.0062, 8)
        for e, d in ((a, a - b), (b, b - a)):
            u = d.normalized().cross(n)
            for k in (-1, 1):
                ball(p, "glow", e + d.normalized() * 0.004 + u * k * 0.0070, 0.0086, 10)
    cor.skull(p, sub(m, 0, 0.0040, 0.0060), 0.1060, "glow", "rubber", 0.0040)
    # Duas penas de fantasma do lado esquerdo dele.
    root = brim(172, 0.36, 0.010)
    for k, (ln, up) in enumerate(((0.240, 0.90), (0.190, 0.52))):
        leaf(p, "glow" if k == 0 else "trim", root, Vector((-0.42, up, 0.52)), Vector((-0.6, 0.4, -0.5)), ln, 0.056 - 0.010 * k, curl=70, fold=0.18, thick=0.005, vein="dark" if k == 0 else "glow", veins=5)


def preview_eye(p):
    """O olho: um fio de pupila numa íris acesa, com a pálpebra zangada."""
    m = facing(EYE + LOOK * 0.0126, LOOK)
    pts = [(-0.046, 0.030), (0.046, 0.008), (0.040, -0.016), (0.022, -0.034), (0.0, -0.040), (-0.024, -0.034), (-0.042, -0.012)]
    bn.prism(p, "glow", m, [(x * 0.94, y * 0.94) for x, y in pts], 0.0018, 0.0)
    bn.prism(p, "screen", sub(m, 0, 0, 0.0014), [(0.0, 0.020), (0.0075, -0.006), (0.0, -0.034), (-0.0075, -0.006)], 0.0018, 0.0)


def on_head(p, surf, *_a):
    bicorne(p)
    m = T(0, 0, -0.010)
    cor.wound(p, surf, m, -146, 1.5300, 0.0330, 5, ((40, 0.040), (30, -0.060), (-40, 0.030), (-36, -0.050), (-80, 0.004)))
    cor.crack(p, surf, m, [(-30, 1.5700), (-14, 1.5200), (-34, 1.4700), (-16, 1.4300)], 15, 0.0046)


# ======================================================================================
# O papagaio de ossos
# ======================================================================================
def parrot(p):
    q = Vector((-0.3080, 1.1760, -0.0060))
    m = T(*q) @ Matrix.Rotation(math.radians(16), 4, "Y")
    spine_ = [at(m, *v) for v in ((0, 0.030, 0.034), (0, 0.075, 0.030), (0, 0.118, 0.010), (0, 0.150, -0.002))]
    stem(p, "label", spine_, 0.0062, 0.0056, 8)
    for k, (y, z, r_) in enumerate(((0.062, 0.010, 0.0260), (0.082, 0.004, 0.0310), (0.102, 0.000, 0.0280))):         # as costelas
        mring(p, "label", sub(m, 0, y, z, rot=(-24, 0, 0)), r_, 0.0040, 20, 5)
    ball(p, "glow", at(m, 0, 0.082, 0.002), 0.0150, 14)                                                                  # o coração
    skull_ = at(m, 0, 0.176, -0.014)
    ball(p, "label", skull_, 0.0310, 20)
    for s in (-1, 1):
        ball(p, "rubber", skull_ + m.to_3x3() @ Vector((s * 0.0220, 0.0040, -0.0120)), 0.0130, 12)
        ball(p, "glow", skull_ + m.to_3x3() @ Vector((s * 0.0290, 0.0040, -0.0160)), 0.0068, 10)
    beak = [skull_ + m.to_3x3() @ Vector(v) for v in ((0, 0.004, -0.022), (0, 0.004, -0.050), (0, -0.018, -0.066), (0, -0.040, -0.060))]
    stem(p, "metal", beak, 0.0170, 0.0020, 10)
    for k in range(4):                                                                                                    # a poupa
        d = m.to_3x3() @ Vector((0, 0.8, 0.30 + 0.26 * k))
        fang(p, "glow", skull_ + d.normalized() * 0.024, d, 0.050 - 0.006 * k, 0.0062, X, 0.6)
    for s in (-1, 1):                                                                                                     # as asas, meio abertas
        a, b, c = at(m, s * 0.026, 0.112, 0.010), at(m, s * 0.078, 0.128, 0.044), at(m, s * 0.092, 0.060, 0.070)
        rod(p, "label", a, b, 0.0046, 8)
        rod(p, "label", b, c, 0.0040, 8)
        for k in range(4):
            r0 = b.lerp(c, k / 3)
            d = m.to_3x3() @ Vector((s * (0.50 - 0.14 * k), -0.72, 0.46))
            fang(p, "label" if k % 2 else "glow", r0, d, 0.066 - 0.007 * k, 0.0060, m.to_3x3() @ X, 0.35)
        foot = at(m, s * 0.014, 0.030, 0.020)
        rod(p, "label", foot, at(m, s * 0.016, 0.002, 0.004), 0.0042, 8)
        for k in (-1, 0, 1):
            fang(p, "metal", at(m, s * 0.016, 0.004, 0.004), m.to_3x3() @ Vector((k * 0.5, -0.45, -1.0 if k == 0 else -0.8)), 0.030, 0.0042, Y, 0.8)
    for k in (-1, 0, 1):                                                                                                  # a cauda
        fang(p, "label" if k else "glow", at(m, 0, 0.034, 0.036), m.to_3x3() @ Vector((k * 0.22, -0.90, 0.56)), 0.110, 0.0070, X, 0.4)


# ======================================================================================
# Costas: a bandeira, o leme partido e os tentáculos
# ======================================================================================
KRAKEN = (       # (pontos do lado direito, raio, para onde olham as ventosas)
    (((0.070, 1.000, 0.250), (0.230, 1.060, 0.400), (0.420, 1.220, 0.420), (0.500, 1.440, 0.330), (0.430, 1.600, 0.230), (0.330, 1.590, 0.180), (0.330, 1.510, 0.170)), 0.0430, (-0.6, 0, -1)),
    (((0.090, 0.900, 0.250), (0.270, 0.840, 0.400), (0.470, 0.850, 0.400), (0.600, 0.960, 0.290), (0.620, 1.090, 0.170), (0.560, 1.130, 0.110), (0.510, 1.080, 0.110)), 0.0370, (-0.5, 0.6, -0.6)),
    (((0.080, 0.800, 0.240), (0.200, 0.640, 0.360), (0.360, 0.480, 0.380), (0.500, 0.380, 0.290), (0.560, 0.420, 0.190), (0.510, 0.480, 0.160)), 0.0320, (0, 1, -0.3)),
)


APART = False           # no jogo, cada tentáculo é uma peça que baloiça


def arm_of_kraken(p, k, s):
    way, r_, inner = KRAKEN[k]
    slip = 1.0 if s > 0 else (0.94, 1.05, 0.96)[k]
    pts = [Vector((s * x * slip, y * (1.0 if s > 0 else (0.985, 1.02, 0.98)[k]), z)) for x, y, z in way]
    cor.tentacle(p, pts, r_, 0.0050, "trim", (s * inner[0], inner[1], inner[2]), 0.044)


def kraken(p):
    if not APART:
        for s in (-1, 1):
            for k in range(len(KRAKEN)):
                arm_of_kraken(p, k, s)


def helm(old):
    """O leme parou: falta-lhe um bocado, e a madeira arde por dentro."""
    def build(p):
        old(p)
        m = frame(WHEEL, Z)
        mring(p, "glow", sub(m, 0, 0.0150, 0), 0.0960, 0.0036, 40, 6)
        for k in range(8):
            a = math.tau * (k + 0.5) / 8
            stem(p, "glow", [at(m, r_ * math.cos(a + w), 0.0090, r_ * math.sin(a + w)) for r_, w in ((0.036, 0.0), (0.060, 0.05), (0.078, -0.03), (0.100, 0.0))], 0.0026, 0.0022, 5)
    return build


def back(old):
    def build(p):
        old(cor.Dyed(p, trim="shell", shell="dark"))
        q = cape(0.0, 0.640, 0.0050)
        n = Vector((0, 0.10, 1)).normalized()
        cor.skull(p, facing(q + n * 0.010, n), 0.2300, "glow", "rubber", 0.0050)
        for k, (a, b) in enumerate(((-0.96, -0.66), (-0.58, -0.24), (-0.16, 0.20), (0.28, 0.60), (0.66, 0.96))):
            low = (0.90, 0.97, 0.92, 0.99, 0.87)[k]
            pts = [cape(lerp(a, b, j / 3), low - 0.05, 0.0) for j in range(4)]
            cor.rags(p, "shell", pts, (0, -1, 0.10), 0.02, 0.050, 0.100, 40 + k, 0.0050, "glow")
        kraken(p)
    return build


def lantern(old):
    """A chama verde, com uma carinha lá dentro."""
    def build(p, top):
        old(p, top)
        c = Vector((top.x, top.y - 0.1030, top.z))
        for d in (Z, -X):
            m = facing(c + d * 0.0276, d)
            for s in (-1, 1):
                ball(p, "rubber", at(m, s * 0.0090, 0.0060, 0), 0.0050, 8)
            bn.prism(p, "rubber", m, [(-0.006, -0.012), (0.006, -0.012), (0.004, -0.024), (-0.004, -0.024)], 0.0050, 0.0)
    return build


# ======================================================================================
# O peito e as marcas
# ======================================================================================
def on_torso(p, surf, *_a):
    chain_ = [coat_at(1, open_deg(1.1300) + 8, 1.1300, 0.0200), Vector((0.050, 1.0560, -0.2560)), Vector((-0.040, 0.9900, -0.2640)), Vector((-0.120, 0.9400, -0.2400)), coat_at(-1, open_deg(0.8900) + 14, 0.8900, 0.0220)]
    cor.chain(p, chain_, 0.0150, "metal", 4)
    low = [coat_at(1, open_deg(0.9600) + 10, 0.9600, 0.0200), Vector((0.070, 0.9000, -0.2560)), Vector((-0.040, 0.8800, -0.2620)), coat_at(-1, open_deg(0.9300) + 12, 0.9300, 0.0200)]
    cor.chain(p, low, 0.0130, "metal", 5)
    for deg, seed in ((-22, 3), (-158, 5)):
        f = (lambda d: d) if deg > -90 else (lambda d: -180 - d)
        cor.crack(p, surf, ID, [(f(-36), 1.1100), (f(-20), 1.0200), (f(-34), 0.9200), (f(-14), 0.8000), (f(-26), 0.7000)], seed, 0.0050)
    cor.crack(p, surf, ID, [(40, 1.1200), (56, 1.0000), (38, 0.8800), (52, 0.7400)], 8, 0.0046)


def on_cap(p, surf, m, side):
    cor.crystals(p, surf, m, ((10, 0.0800, 0.080), (-50, 0.0700, 0.060)) if side > 0 else (), 3, 1.0, "hazard")
    cor.crack(p, surf, m, [(-90, 0.060), (-50, 0.080), (-10, 0.060), (40, 0.080)], 24 + side, 0.0040)


def patch():
    return {
        "head": cor.grown(base.head, on_head, ("glow", "glass", "face", "screen")), "preview_eye": preview_eye, "back": back(base.back), "helm": helm(base.helm), "lantern": lantern(base.lantern),
        "torso": cor.grown(base.torso, on_torso), "shoulder": cor.cap(base, on_cap),
        **cor.scars(base, 61, {"thigh": {"crack": [(-110, 0.20), (-70, 0.44), (-100, 0.74)]}, "shin": {"crack": [(-60, 0.16), (-96, 0.40), (-70, 0.70)]},
                               "forearm": {"crack": [(-60, 0.20), (-20, 0.46), (-50, 0.76)]}}, 0.0042),
    }


def dressed():
    return cor.dressed(base, patch())


def build_body(model, face_role="face"):
    with dressed():
        base.build_body(model, face_role)
    parrot(model.part("papagaio", "peito"))


if __name__ == "__main__":
    cena.run(sys.modules[__name__])
