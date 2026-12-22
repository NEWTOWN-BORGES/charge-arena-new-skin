"""ECLIPSE novo: o grande vilão, com o esqueleto construído pelas regras do BIT novo.

    python3 tools/blender/eclipse_novo.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

É o rival direto do HÉLIO, e o contrário dele em tudo: a mesma altura, mas negro, prata e violeta onde o outro é marfim,
ouro e azul. Foi ele que abriu a anomalia no mapa e que corrompeu os outros. Ninguém sabe o seu passado, e nunca sorri.

- traz a singularidade na mão esquerda, a pairar sobre a garra: é a anomalia em ponto pequeno;
- à volta dele nada pesa, como na cratera: as lâminas de obsidiana que faz de asas flutuam atrás dos ombros, sem nada
  que as segure, ao longo de um anel de luz;
- o elmo é uma máscara fechada, com uma fresta vermelha e uma grade de dentes; dois cornos curvam-se em lua à volta de
  um disco negro, o sol do HÉLIO apagado;
- no peito, o buraco de onde saiu a singularidade; por baixo das costelas não há barriga, só a espinha, com luz entre
  as vértebras;
- ao cinto, as três chaves dos cadeados do MAGNUS; na bacia, a chapa do número, raspada;
- as ancas são só dele: uma esfera negra a pairar dentro de uma lua de prata, sem lhe tocar.

A Espada do Eclipse sai do braço já em espiral. Cinco lascas de obsidiana andam agarradas ao antebraço sem o tocar. O punho
recolhe, a manga abre-se em duas luas, que fazem a guarda, e fica à vista a boca negra do pulso. As lascas põem-se a girar à
volta do braço, como uma turbina, e ela engole-as; e a lâmina sai de lá a enroscar-se, com a ponta primeiro, sempre pegada
ao braço: torcida pela singularidade, partida, com a luz violeta a passar nas fendas e a correr-lhe pelos dois gumes.

Coordenadas do Godot, como no kit: Y para cima, frente em -Z, direita do robô em +X.
"""
import math
import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import broto_novo as br  # noqa: E402
import batida_novo as bt  # noqa: E402  (a mão)
import robo_novo_cena as cena  # noqa: E402
from batida_novo import facing  # noqa: E402
from bigorna_novo import mtube  # noqa: E402
from bit_novo import S, T, hose, limb, mirror  # noqa: E402
from broto_novo import Body, ease, lerp, shell, skin, solid, stem  # noqa: E402
from faisca_novo import both, gem  # noqa: E402
from helio_novo import FLAT, ahead, ccw, ram, within  # noqa: E402
from helio_poente import broken_line, fissure  # noqa: E402
from magnus_novo import crescent, hoop, mirrored, slab  # noqa: E402
from mech_kit import at, frame, lathe, mring, sub  # noqa: E402

NAME = "ECLIPSE"
HEIGHT = 2.36
PALETTE = {
    "shell": "262331", "trim": "b4afc6", "dark": "0f0d14", "metal": "6f6985", "rubber": "08070b", "screen": "030205",
    "glow": "9a3dff", "team": "72ddc6", "hazard": "130f1c", "label": "17131f", "rust": "35184f",
    "eye": "ff2036",
}
FINISH = {"metal": (0.32, 0.90), "shell": (0.30, 0.45), "trim": (0.24, 0.92), "hazard": (0.10, 0.35), "label": (0.85, 0.0), "rust": (0.80, 0.0), "dark": (0.50, 0.15), "rubber": (0.80, 0.0)}

HIP = Vector((0.142, 1.140, 0.012))
KNEE = Vector((0.160, 0.645, -0.018))
ANKLE = Vector((0.178, 0.140, 0.040))
SHOULDER = Vector((0.392, 1.655, 0.030))
ELBOW = Vector((0.456, 1.300, 0.066))
WRIST = Vector((0.484, 0.950, -0.004))
HELD = Vector((0.436, 1.336, -0.282))                  # o pulso esquerdo (medido do lado direito): o antebraço em frente, com a palma para cima
TOE_OUT = 10.0


def finish(mats):
    """Nos renders: o violeta da anomalia."""
    bsdf = mats["glow"].node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.18, 0.02, 0.60, 1)
    bsdf.inputs["Emission Color"].default_value = (0.33, 0.035, 1.0, 1)
    bsdf.inputs["Emission Strength"].default_value = 1.7
    bsdf = mats["eye"].node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.35, 0.0, 0.004, 1)
    bsdf.inputs["Emission Color"].default_value = (1.0, 0.004, 0.014, 1)
    bsdf.inputs["Emission Strength"].default_value = 1.6


HAND = 1.24
ID = Matrix.Identity(4)
LEG = {"hip": HIP, "knee": KNEE, "ankle": ANKLE, "toe_out": TOE_OUT}
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


# ======================================================================================
# Peças de uso geral
# ======================================================================================
def plate(p, f, poly, high=0.0150, rim=0.0060, slope=0.0120, role="shell", edge="trim", crest=None, cuts=0):
    """Uma chapa talhada sobre a superfície f(x, y, altura): a face escura de arestas quebradas e, à volta, o fio de prata.
    Numa superfície muito curva, `cuts` diz em quantas facetas se talha ao largo."""
    poly = ccw(poly)
    if cuts:
        small = bn.inset(poly, slope)
        x0, x1 = min(q[0] for q in small), max(q[0] for q in small)
        y0, y1 = min(q[1] for q in small), max(q[1] for q in small)
        cut = within(small)
        spots = []
        for i in range(cuts + 1):                       # as alturas do contorno em cada corte, e o meio
            x = lerp(x0, x1, i / cuts)
            band = cut([(x - 1e-3, y0 - 1), (x + 1e-3, y0 - 1), (x + 1e-3, y1 + 1), (x - 1e-3, y1 + 1)])
            if len(band) > 2:
                lo, hi = min(q[1] for q in band), max(q[1] for q in band)
                spots += [(x, lo), (x, hi), (x, (lo + hi) / 2)]
        ring = [(lerp(a[0], b[0], k / 4), lerp(a[1], b[1], k / 4)) for a, b in zip(poly, poly[1:] + poly[:1]) for k in range(4)]
        wide = bn.inset(poly, -rim)
        big = [(lerp(a[0], b[0], k / 4), lerp(a[1], b[1], k / 4)) for a, b in zip(wide, wide[1:] + wide[:1]) for k in range(4)]
        if edge:
            gem(p, edge, ID, [f(x, y, h) for x, y in big for h in (-0.0060, high * 0.36)], 0.0)
        pts = [f(x, y, h) for x, y in ring for h in (-0.0040, high * 0.46)] + [f(x, y, high) for x, y in spots]
        if crest:
            pts.append(f(crest[0], crest[1], high + crest[2]))
        gem(p, role, ID, pts, 0.0)
        return
    if edge:
        gem(p, edge, ID, [f(x, y, -0.0060) for x, y in bn.inset(poly, -rim)] + [f(x, y, high * 0.42) for x, y in bn.inset(poly, -rim * 0.55)], 0.0)
    pts = [f(x, y, -0.0040) for x, y in poly] + [f(x, y, high * 0.46) for x, y in poly] + [f(x, y, high) for x, y in bn.inset(poly, slope)]
    if crest:
        pts.append(f(crest[0], crest[1], high + crest[2]))
    gem(p, role, ID, pts, 0.0)


def moon(p, role, m, r_, thick, c=0.42, k=0.80, turn=0.0, bevel=0.0024):
    """Uma lua em chapa (`m`: Z para fora)."""
    bn.prism(p, role, m @ Matrix.Rotation(math.radians(turn), 4, "Z"), crescent(r_, c, k), thick, bevel if bn.rk.DETAIL >= 1 else 0.0)


def splinter(p, m, length, width, thick, role="hazard", seed=0, edge=True, tail=0.0):
    """Uma lasca de obsidiana (`m`: Y ao comprido, Z para a face): torta, de arestas vivas, com o gume aceso.
    `tail`: quanto a raiz também acaba em bico."""
    dice = random.Random(seed)
    j = lambda a: 1 + dice.uniform(-a, a)
    half = [(-0.30 * j(0.3), 0.0), (-0.92 * j(0.10), 0.16 * j(0.3)), (-1.0 * j(0.06), 0.44 * j(0.2)), (-0.62 * j(0.15), 0.76 * j(0.06)), (0.16 * j(0.8), 1.0), (0.70 * j(0.14), 0.66 * j(0.10)), (0.94 * j(0.08), 0.36 * j(0.2)), (0.78 * j(0.12), 0.10 * j(0.4)), (0.26 * j(0.4), 0.0)]
    pts = [(x * width / 2, y * length) for x, y in half]
    ridge = [(0.10 * width * j(0.5), 0.12 * length, thick), (-0.06 * width * j(0.5), 0.50 * length, thick * 1.15), (0.05 * width, 0.80 * length, thick * 0.6)]
    if tail:
        pts.append((0.0, -tail * length))
    if edge:
        gem(p, "glow", m, [(x * 1.09, y * 1.018, z) for x, y in pts for z in (-0.0010, 0.0010)], 0.0)
    gem(p, role, m, [(x * 0.97, y * 0.992, z) for x, y in pts for z in (-0.0024, 0.0024)] + [(x, y, s * z) for x, y, z in ridge for s in (-1, 1)], 0.0)


def fang(p, role, a, d, length, r_, up=Y, flat=0.55):
    """Um espigão chato, de quatro faces."""
    m = frame(a, d, up)
    gem(p, role, m, [(-r_, 0, 0), (r_, 0, 0), (0, 0, -r_ * flat), (0, 0, r_ * flat), (0, length, 0), (-r_ * 0.8, length * 0.35, 0), (r_ * 0.8, length * 0.35, 0)], 0.0)


# ======================================================================================
# Tronco
# ======================================================================================
TRUNK = Body([
    (1.3600, 0, 0.012, 0.1240, 0.1040, 0.0980), (1.4300, 0, 0.000, 0.1880, 0.1400, 0.1240), (1.5300, 0, -0.012, 0.2640, 0.1740, 0.1480),
    (1.6200, 0, -0.010, 0.3060, 0.1800, 0.1580), (1.7000, 0, 0.004, 0.2960, 0.1520, 0.1560), (1.7560, 0, 0.018, 0.2280, 0.1120, 0.1320),
    (1.7960, 0, 0.024, 0.1420, 0.0780, 0.0960), (1.8100, 0, 0.026, 0.0940, 0.0540, 0.0700)], 2.5)
CORE = Vector((0.0, 1.6000))
CORE_R = 0.0720


def chest(x, y, lift=0.0):
    return ahead(TRUNK, x, y, lift)


def torso(p):
    solid(p, "dark", ID, TRUNK, lift=-0.0140, nu=44, nv=14)
    for s in (1, -1):
        turn = mirrored(s)
        w = lambda d, s=s: d if s > 0 else 180 - d
        plate(p, chest, [(s * x, y) for x, y in ((0.0440, 1.7460), (0.2140, 1.7400), (0.2960, 1.6700), (0.2820, 1.5860), (0.1800, 1.5140), (0.1060, 1.5160))], 0.0240, 0.0070, 0.0180, cuts=4)
        # As costelas: três de cada lado, a descer para o meio, com a luz por trás.
        for k in range(3):
            y0 = 1.4560 - 0.0440 * k
            up = lambda d, y0=y0: y0 + 0.0400 * ((w(d) + 84) / 80) ** 0.8 if w(d) > -84 else y0
            shell(p, "shell", ID, TRUNK, turn(-84, -2), (up, lambda d, up=up: up(d) + 0.0240 - 0.0060 * (w(d) + 84) / 80), 0.0100, 0.0160, 0.0040, 12, 2)
            hose(p, [TRUNK.point(w(d), up(w(d)) - 0.0008, 0.0085) for d in (-83, -64, -44, -24, -4)], 0.0030, "trim", 6)
            hose(p, [TRUNK.point(w(d), up(w(d)) + 0.0330, -0.0030) for d in (-80, -60, -40, -20)], 0.0052, "glow", 6)
        # As costas e os trapézios.
        plate(p, lambda x, y, h: TRUNK.point(90 - s * x * 200, y, h), [(0.0600, 1.7440), (0.2600, 1.7300), (0.3400, 1.6400), (0.2800, 1.4800), (0.1000, 1.4400)], 0.0190, 0.0060, 0.0160, cuts=4)
        plate(p, lambda x, y, h: TRUNK.point(w(-90 + x * 400), y, h), [(0.0400, 1.7620), (0.4000, 1.7560), (0.3600, 1.8020), (0.0600, 1.8060)], 0.0140, 0.0040, 0.0080)
        crack = [((s * 0.1180, 1.6260), (s * 0.2540, 1.6880)), ((s * 0.1160, 1.5720), (s * 0.2300, 1.5520)), ((s * 0.0880, 1.6760), (s * 0.1360, 1.7320))]
        dice = random.Random(4 + s)
        for a, b in crack:                              # as fendas da anomalia, a sair do buraco do peito
            fissure(p, chest, broken_line(a, b, dice, 0.0100, 6), 0.0042, 0.0008, 0.0250)
    core(p)


def core(p):
    """O buraco de onde saiu a singularidade: um aro de prata com oito dentes para dentro e o vazio lá ao fundo."""
    m = facing(TRUNK.point(-90, CORE.y, 0.0100), TRUNK.normal(-90, CORE.y))
    r_ = CORE_R
    lathe(p, "trim", m @ FLAT, [(r_ * 1.24, -0.0100), (r_ * 1.24, 0.0080), (r_ * 1.12, 0.0190), (r_ * 0.98, 0.0170), (r_ * 0.92, 0.0040), (r_ * 0.92, -0.0200)], 40)
    lathe(p, "rubber", m @ FLAT, [(r_ * 0.93, -0.0100), (r_ * 0.60, -0.0260), (0.0, -0.0300)], 36)
    mring(p, "glow", sub(m, 0, 0, 0.0040) @ FLAT, r_ * 0.90, 0.0050, 40, 8)
    mring(p, "glow", sub(m, 0, 0, 0.0060) @ Matrix.Rotation(math.radians(-28), 4, "Z") @ Matrix.Rotation(math.radians(64), 4, "X") @ FLAT, r_ * 0.52, 0.0036, 34, 8)
    bn.ball(p, "hazard", at(m, 0, 0, 0.0040), r_ * 0.36, 18)
    for k in range(8):
        a = math.tau * (k + 0.5) / 8
        d = Vector((math.cos(a), math.sin(a), 0))
        fang(p, "trim", at(m, *(d * r_ * 1.14 + Vector((0, 0, 0.0150)))), m.to_3x3() @ (-d + Vector((0, 0, 0.05))), r_ * (0.62 if k % 2 else 0.46), 0.0100, m.to_3x3() @ Z, 0.6)


def waist(p):
    """Por baixo das costelas não há barriga: só a espinha, com luz entre as vértebras, e dois cilindros."""
    for k in range(6):
        y, r_ = 1.2060 + 0.0310 * k, 0.0560 - 0.0030 * abs(k - 2.5)
        m = T(0, y, 0.0160)
        gem(p, "metal" if k % 2 else "shell", m, both([(r_, -0.0100, -0.0200), (r_, 0.0100, -0.0200), (r_ * 0.8, -0.0110, 0.0360), (r_ * 0.8, 0.0110, 0.0360), (0.0200, -0.0110, -0.0500), (0.0200, 0.0110, -0.0500), (0.0160, 0.0, 0.0560)]), 0.0024)
        fang(p, "trim", Vector((0, y, 0.0620)), Vector((0, -0.35, 1)), 0.0460, 0.0120)
        mtube(p, "glow", T(0, y + 0.0155, 0.0060), 0.0340, 0.0110, 22)
    for s in (-1, 1):
        ram(p, (s * 0.0900, 1.2000, 0.0100), (s * 0.1080, 1.3820, 0.0080), 0.0140, 0.45, "dark")


# ======================================================================================
# Costas: a gola, a capa e as lâminas que flutuam
# ======================================================================================
def back(p):
    for k in range(5):                                  # a espinha, em espigões
        y = 1.4400 + 0.0620 * k
        fang(p, "trim", Vector((0, y, TRUNK.point(90, y).z - 0.0040)), Vector((0, 0.55, 1)), 0.0820 + 0.0060 * k, 0.0170)
    m = facing((0, 1.6200, 0.1800), (0, 0, 1))
    mtube(p, "dark", m @ FLAT, 0.0660, 0.0400, 32, bevel=0.004)
    lathe(p, "trim", sub(m, 0, 0, 0.0180) @ FLAT, [(0.0700, -0.0060), (0.0700, 0.0060), (0.0600, 0.0100), (0.0540, 0.0020)], 36)
    moon(p, "glow", sub(m, 0, 0, 0.0230), 0.0440, 0.0060, turn=90)
    for s in (-1, 1):                                   # os respiradouros
        for k in range(3):
            q = Vector((s * (0.1180 + 0.0060 * k), 1.5000 + 0.0320 * k, 0.1540))
            slab(p, "glow", facing(q, (s * 0.35, 0, 1)) @ Matrix.Rotation(math.radians(s * 24), 4, "Z"), (0.0640, 0.0070, 0.0100), 0.0020)


def collar(p):
    """A gola: sete lâminas altas à volta da nuca."""
    ring = Body([(1.7600, 0, 0.012, 0.1500, 0.1160, 0.1240), (1.8200, 0, 0.004, 0.1260, 0.1000, 0.1080)], 2.4)
    hoop(p, "shell", ID, ring, 1.7640, 1.8060, 0.0040, 0.0180, 0.0040, 44)
    hoop(p, "trim", ID, ring, 1.8040, 1.8140, 0.0070, 0.0180, 0.0030, 44)
    for k in range(7):
        d = 6 + 28 * k
        q, n = ring.point(d, 1.7900, 0.0040), ring.normal(d, 1.7900)
        n = Vector((n.x, 0, n.z)).normalized()
        long = 0.1500 + 0.0900 * math.sin(math.radians(d)) ** 2
        m = frame(q, (n * 0.46 + Y).normalized(), n)
        wide = 0.0400
        gem(p, "trim", m, [(x * wide * 1.12, y * long * 1.02, z) for x, y in ((-0.8, 0.0), (0.8, 0.0), (1.0, 0.40), (0.0, 1.0), (-1.0, 0.40)) for z in (-0.0014, 0.0014)], 0.0)
        gem(p, "shell", m, [(x * wide, y * long, z) for x, y in ((-0.8, 0.0), (0.8, 0.0), (1.0, 0.40), (0.0, 0.97), (-1.0, 0.40)) for z in (-0.0030, 0.0030)] + [(0, 0.38 * long, 0.0100), (0, 0.38 * long, -0.0100)], 0.0)


def cape(p):
    """A capa: comprida, preta por fora e violeta por dentro, comida até às canelas."""
    top, tail = 1.7450, 0.2300
    torn = [(0.0, 0.10), (0.05, 0.00), (0.10, 0.16), (0.16, 0.06), (0.22, 0.30), (0.27, 0.12), (0.34, 0.02), (0.40, 0.18), (0.45, 0.08), (0.50, 0.22), (0.56, 0.05), (0.62, 0.14), (0.68, 0.00), (0.74, 0.24), (0.80, 0.09), (0.86, 0.19), (0.92, 0.03), (0.97, 0.12), (1.0, 0.08)]

    def rag(s):
        for (a, x), (b, y) in zip(torn, torn[1:]):
            if s <= b:
                return lerp(x, y, (s - a) / (b - a))
        return torn[-1][1]

    def cloth(s, t, lift):
        y = lerp(top, tail + 0.42 * rag(s) + 0.10 * abs(2 * s - 1), t)
        half = lerp(0.3000, 0.4700, t ** 0.8)
        u = 2 * s - 1
        fold = 0.0260 * math.sin(math.pi * 5.0 * s + 0.6) * (0.20 + 0.80 * t)
        z = 0.2060 - 0.0900 * u * u + 0.1500 * t ** 1.3 + fold
        return Vector((u * half, y - 0.0300 * u * u, z + lift))
    skin(p, "label", ID, lambda s, t: cloth(s, t, 0.0060), (0, 0, 1), 0.0040, 0.0006, 72, 14)
    skin(p, "rust", ID, lambda s, t: cloth(s, t, 0.0), (0, 0, -1), 0.0030, 0.0006, 72, 14)
    moon(p, "trim", facing(CREST - Vector((0, 0, 0.0140)), (0, 0.12, 1)), 0.0980, 0.0050)          # a lua, à frente do pano
    hem = [cloth(k / 90, 1.0, 0.0034) for k in range(91)]
    hose(p, hem, 0.0034, "glow", 5, 0.05)
    for s in (-1, 1):                                   # presa aos ombros por duas luas
        q = Vector((s * 0.2760, 1.7260, 0.1240))
        moon(p, "trim", facing(q + Vector((0, 0, 0.0200)), (s * 0.3, 0.2, 1)), 0.0420, 0.0160, turn=90)


CREST = Vector((0, 1.2610, 0.3040))                    # o meio da coroa que paira por cima da capa


def crest(p):
    """A coroa do eclipse bordado na capa: um aro de prata com doze raios, que paira à frente do pano. No jogo anda à roda."""
    m = facing(CREST, (0, 0.12, 1))
    lathe(p, "trim", m @ FLAT, [(0.1500, -0.0030), (0.1700, -0.0030), (0.1700, 0.0030), (0.1600, 0.0070), (0.1500, 0.0030), (0.1500, -0.0030)], 56)
    mring(p, "glow", m @ FLAT, 0.1370, 0.0056, 56, 8)
    for k in range(12):
        q, far, w = m @ Matrix.Rotation(math.tau * k / 12, 4, "Z"), 0.2500 if k % 3 == 0 else 0.2080, 0.0200
        gem(p, "trim", q, [(-w, 0.1730, 0), (w, 0.1730, 0), (0, 0.1780, 0.0060), (0, 0.1780, -0.0060), (0, far, 0)], 0.0)


# As lâminas: (graus a partir do cimo, distância ao meio, comprimento, largura, torção)
SHARDS = ((20, 0.3900, 0.4700, 0.1150, 4), (43, 0.4300, 0.5000, 0.1250, -6), (67, 0.4400, 0.4500, 0.1200, 8), (92, 0.4200, 0.3700, 0.1100, -5), (117, 0.3900, 0.2900, 0.0950, 10))
WHEEL = Vector((0.0, 1.7000, 0.3300))                   # o meio do anel de luz


def shard_frame(k, side):
    deg, far, _ln, _w, twist = SHARDS[k]
    a = math.radians(deg)
    d = Vector((side * math.sin(a), math.cos(a), 0.10)).normalized()
    return frame(WHEEL + Vector((side * math.sin(a), math.cos(a), 0)) * far + Vector((0, 0, 0.0200 * (k % 2))), d, (side * -0.25, 0, -1)) @ Matrix.Rotation(math.radians(side * twist), 4, "Y")


def floating(p, k, side):
    _deg, _far, ln, wide, _twist = SHARDS[k]
    splinter(p, shard_frame(k, side), ln, wide, 0.0230, seed=20 + k * 3 + (side > 0), tail=0.12)


def light_ring(p):
    """O anel de luz da anomalia, a passar pela raiz das lâminas: aberto, com três pedras presas nele. No jogo anda à roda."""
    m = facing(WHEEL, (0, 0, -1))
    r_ = 0.3700
    arc = [at(m, r_ * math.cos(math.radians(a)), r_ * math.sin(math.radians(a)), 0) for a in range(-38, 219, 8)]
    stem(p, "glow", arc, 0.0056, 0.0056, 7, 0.03)
    arc = [at(m, (r_ + 0.0260) * math.cos(math.radians(a)), (r_ + 0.0260) * math.sin(math.radians(a)), 0) for a in range(10, 171, 8)]
    stem(p, "trim", arc, 0.0040, 0.0040, 6, 0.03)
    dice = random.Random(8)
    for a, size in ((-38, 0.0300), (90, 0.0230), (219, 0.0340)):                      # as pedras: é por elas que se vê que anda à roda
        q = at(m, r_ * math.cos(math.radians(a)), r_ * math.sin(math.radians(a)), 0)
        gem(p, "shell", T(*q), [(dice.uniform(-1, 1) * size, dice.uniform(-1, 1) * size, dice.uniform(-0.6, 0.6) * size) for _ in range(9)], 0.0)


# ======================================================================================
# Pescoço e cabeça
# ======================================================================================
SKULL = Body([
    (1.8360, 0, -0.1180, 0.0240, 0.0560, 0.0440), (1.8620, 0, -0.1000, 0.0560, 0.0920, 0.0700), (1.9000, 0, -0.0820, 0.0840, 0.1140, 0.1000),
    (1.9500, 0, -0.0680, 0.1040, 0.1260, 0.1240), (2.0000, 0, -0.0600, 0.1140, 0.1300, 0.1360), (2.0600, 0, -0.0520, 0.1120, 0.1220, 0.1380),
    (2.1100, 0, -0.0440, 0.0940, 0.0980, 0.1180), (2.1420, 0, -0.0380, 0.0660, 0.0660, 0.0840), (2.1560, 0, -0.0360, 0.0340, 0.0320, 0.0420)], 2.3)
FACE_Y, FACE_W, FACE_H = 1.9860, 0.2000, 0.0900


def front(x, y, lift=0.0):
    return ahead(SKULL, x, y, lift)


def upper(x):
    """O limite de cima da fresta: carregado sobre o meio."""
    return 1.9760 + 0.0400 * abs(x) / (FACE_W / 2)


def lower(x):
    return 1.9480 + 0.0360 * (abs(x) / (FACE_W / 2)) ** 1.2


def neck(p):
    base, top = Vector((0, 1.7800, 0.0060)), Vector((0, 1.8820, -0.0480))
    d = top - base
    for k in range(6):
        mtube(p, "rubber" if k % 2 else "metal", frame(base.lerp(top, (k + 0.5) / 6), d), 0.0520 if k % 2 else 0.0620, d.length / 6 + 0.002, 22, bevel=0.004)
    for s in (-1, 1):
        ram(p, (s * 0.0820, 1.7760, -0.0240), (s * 0.0600, 1.8640, -0.0700), 0.0110, 0.45, "dark")


def visor(p, role="face"):
    """O ecrã: uma fresta em V, estreita."""
    nx, ny = bn._lod(28, 16), 3
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    grid = []
    for j in range(ny + 1):
        row = []
        for i in range(nx + 1):
            x = (i / nx - 0.5) * FACE_W * 0.995
            row.append(bm.verts.new(front(x, lerp(lower(x), upper(x), j / ny), 0.0030)))
        grid.append(row)
    for a, b in zip(grid, grid[1:]):
        for i in range(nx):
            f = bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
            for loop in f.loops:
                c = loop.vert.co
                loop[uv].uv = (0.5 - c.x / FACE_W, 0.5 + (c.y - FACE_Y) / FACE_H)
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    if bm.faces[nx // 2].normal.z > 0:
        bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


EYE = "eye"                                                     # nos renders, o vermelho dos olhos


def preview_face(p):
    """Só para os renders: duas lascas vermelhas, sem pálpebras (no jogo é o shader)."""
    for s in (-1, 1):
        def f(a, b, s=s):
            x = lerp(0.0150, 0.0840, a)
            lo, hi = lower(x) + 0.0060, upper(x) - 0.0050
            t = 0.5 + (b - 0.5) * (1 - 0.86 * a ** 1.6) * min(1.0, 0.25 + a * 6)
            return front(s * x, lerp(lo, hi, t), 0.0048)
        skin(p, EYE, ID, f, (0, 0, -1), 0.0030, 0.0004, 12, 2)


def head(p, face_role="face"):
    solid(p, "dark", ID, SKULL, lift=-0.0050, nu=40, nv=16)
    visor(p, face_role)
    if face_role == "face":
        preview_face(p)
    for s in (1, -1):
        f = lambda x, y, h, s=s: front(s * x, y, h)
        turn = mirrored(s)
        w = lambda d, s=s: d if s > 0 else 180 - d
        # O sobrolho: uma chapa pesada, carregada para o meio.
        gem(p, "trim", ID, [f(x, y, h) for x, y, h in ((0.0, 1.9700, 0.0060), (0.0, 1.9820, 0.0300), (0.0980, 2.0140, 0.0040), (0.1000, 2.0260, 0.0180), (0.1080, 2.0420, 0.0040), (0.0, 2.0100, 0.0160))], 0.0)
        gem(p, "shell", ID, [f(x, y, h) for x, y, h in ((0.0, 1.9860, 0.0060), (0.0, 1.9900, 0.0340), (0.1020, 2.0260, 0.0220), (0.1080, 2.0300, 0.0040), (0.1080, 2.0700, 0.0100), (0.0, 2.0700, 0.0180), (0.0, 2.0340, 0.0300))], 0.0)
        shell(p, "shell", ID, SKULL, turn(-88, 89.9), (lambda d: 2.0560 if w(d) < -4 else lerp(2.0560, 1.9400, min(1.0, (w(d) + 4) / 34)), 2.1530), 0.0080, 0.0160, 0.0040, 24, 7)
        # A máscara: duas faces de prata em bico, com a grade de dentes ao meio.
        plate(p, f, [(0.0420, 1.9480), (0.1080, 1.9840), (0.1060, 1.9180), (0.0600, 1.8560), (0.0340, 1.8620)], 0.0190, 0.0030, 0.0090, "shell", "trim", crest=(0.0640, 1.9240, 0.0090))
        for k in range(2):                              # as lâminas das faces, para trás
            a = SKULL.point(w(-20 + 6 * k), 1.9280 - 0.0360 * k, 0.0040)
            fang(p, "trim", a, Vector((s * 0.62, -0.10 - 0.18 * k, 1.0)), 0.1500 - 0.0300 * k, 0.0190, Vector((s, 0.3, 0)), 0.35)
    for k in range(5):                                  # os dentes: barras de prata sobre o lume violeta
        x = -0.0280 + 0.0140 * k
        a, b = front(x, 1.9440 + 0.10 * abs(x), 0.0120), front(x * 0.72, 1.8640 + 0.16 * abs(x), 0.0120)
        slab(p, "trim", frame(a.lerp(b, 0.5), b - a, (0, 0, -1)), (0.0060, (b - a).length, 0.0150), 0.0018)
    skin(p, "glow", ID, lambda s_, t: front(lerp(-0.0330, 0.0330, s_) * lerp(0.74, 1.0, t), lerp(1.8660, 1.9440, t), 0.0020), (0, 0, -1), 0.0030, 0.0006, 6, 3)
    fang(p, "trim", front(0, 1.8660, 0.0020), Vector((0, -0.86, -0.50)), 0.0640, 0.0170, (0, 0, -1), 0.8)        # o queixo
    gem(p, "trim", ID, [Vector(q) for q in ((0, 2.0200, -0.2100), (0.0130, 2.0300, -0.1900), (-0.0130, 2.0300, -0.1900), (0, 2.1240, -0.1720), (0.0130, 2.1300, -0.1400), (-0.0130, 2.1300, -0.1400), (0, 2.2060, -0.0600), (0.0100, 2.1500, -0.0100), (-0.0100, 2.1500, -0.0100), (0, 2.1700, 0.0700), (0, 2.1000, 0.0860))], 0.0)        # a crista
    horns(p)


MOON = Vector((0, 2.3100, -0.0200))                     # o meio dos cornos, onde paira o disco


def horns(p):
    """Os cornos: saem das têmporas, abrem-se e voltam a fechar-se, em lua, à volta do disco."""
    for s in (-1, 1):
        pts = [Vector((s * x, y, z)) for x, y, z in ((0.0880, 2.0620, -0.0500), (0.1540, 2.1140, -0.0480), (0.2060, 2.2060, -0.0400), (0.2100, 2.3140, -0.0280), (0.1640, 2.4120, -0.0140), (0.0960, 2.4740, 0.0020))]
        stem(p, "hazard", pts, 0.0320, 0.0020, 14, 0.02)
        for t, a, b in ((0.0, 0, 1), (0.55, 0, 1), (0.25, 1, 2)):
            q, d = pts[a].lerp(pts[b], t), pts[b] - pts[a]
            mring(p, "trim", frame(q, d), 0.0330 - 0.0040 * (a + t), 0.0056, 20, 6)
        inner = [q + (MOON - q).normalized() * (0.0290 - 0.0054 * i) for i, q in enumerate(pts[1:], 1)]
        stem(p, "glow", inner, 0.0040, 0.0010, 6, 0.02)


def black_moon(p):
    """O disco negro que paira entre os cornos: o sol do HÉLIO, apagado, com a coroa violeta."""
    m = facing(MOON, (0, 0.10, -1))
    prof = [(0.0, -0.0220), (0.0560, -0.0180), (0.0900, -0.0080), (0.0980, 0.0), (0.0900, 0.0080), (0.0560, 0.0180), (0.0, 0.0220)]
    lathe(p, "hazard", m @ FLAT, prof, 44)
    mring(p, "glow", m @ FLAT, 0.1030, 0.0072, 48, 8)
    mring(p, "trim", m @ FLAT, 0.1180, 0.0036, 48, 6)


# ======================================================================================
# Ancas (só dele): uma esfera negra a pairar dentro de uma lua de prata
# ======================================================================================
def pelvis(p):
    gem(p, "dark", ID, both([(0.0700, 1.1980, -0.0800), (0.0700, 1.1980, 0.0880), (0.0640, 1.1000, -0.0700), (0.0640, 1.1000, 0.0780), (0.0240, 1.0300, -0.0500), (0.0240, 1.0300, 0.0580)]), 0.0060)
    belt = Body([(1.1700, 0, 0.006, 0.1040, 0.1080, 0.1000), (1.2120, 0, 0.006, 0.1000, 0.1060, 0.0980)], 2.4)
    hoop(p, "shell", ID, belt, 1.1720, 1.2100, 0.0060, 0.0240, 0.0060, 40)
    hoop(p, "trim", ID, belt, 1.2060, 1.2140, 0.0090, 0.0200, 0.0024, 40)
    b = facing((0, 1.1900, -0.1160), (0, 0, -1))        # a fivela
    lathe(p, "trim", b @ FLAT, [(0.0380, -0.0060), (0.0380, 0.0060), (0.0320, 0.0110), (0.0260, 0.0040)], 32)
    lathe(p, "hazard", b @ FLAT, [(0.0270, 0.0040), (0.0160, 0.0100), (0.0, 0.0120)], 28)
    moon(p, "glow", sub(b, 0, 0, 0.0120), 0.0170, 0.0040, turn=60)
    # A guarda da frente, com a chapa do número raspada, e a de trás.
    f = lambda x, y, h: Vector((x, y, -0.1120 - h - 0.05 * (1.17 - y)))
    plate(p, f, [(-0.0440, 1.1600), (0.0440, 1.1600), (0.0400, 1.0600), (0.0, 0.9500), (-0.0400, 1.0600)], 0.0160, 0.0050, 0.0100)
    slab(p, "metal", facing(f(0, 1.1160, 0.0170), (0, 0.05, -1)), (0.0520, 0.0300, 0.0040), 0.0014)
    for k in range(5):                                  # riscada até não se ler
        q = facing(f(-0.0180 + 0.0090 * k, 1.1160 + 0.0020 * (-1) ** k, 0.0194), (0, 0.05, -1)) @ Matrix.Rotation(math.radians(52 + 9 * (-1) ** k), 4, "Z")
        slab(p, "dark", q, (0.0360, 0.0022, 0.0012), 0.0004)
    g = lambda x, y, h: Vector((x, y, 0.1000 + h))
    plate(p, g, [(-0.0500, 1.1600), (0.0500, 1.1600), (0.0440, 1.0600), (0.0, 0.9700), (-0.0440, 1.0600)], 0.0160, 0.0050, 0.0100)
    keys(p)
    for s in (-1, 1):
        socket(p, s)


def keys(p):
    """As chaves dos cadeados do MAGNUS: três, num aro de prata, com a lua no cabo."""
    c = Vector((-0.0860, 1.1500, -0.1120))
    mring(p, "trim", frame(c, (0.3, 0, -1)), 0.0260, 0.0034, 24, 6)
    for k in range(3):
        a = math.radians(-14 + 16 * k)
        d = Vector((math.sin(a) * 0.8, -1, -0.06 * k)).normalized()
        q = c + Vector((math.sin(a) * 0.0260, -0.0250, -0.0060 * k))
        m = frame(q, -d, (0, 0, -1))                    # Y para o cabo
        moon(p, "trim", sub(m, 0, -0.0200, 0), 0.0190, 0.0060, turn=90)
        slab(p, "trim", sub(m, 0, -0.0720, 0), (0.0080, 0.0700, 0.0060), 0.0016)
        for j in range(2):
            slab(p, "trim", sub(m, 0.0090, -0.0920 - 0.0130 * j + 0.004 * k, 0), (0.0140, 0.0070, 0.0050), 0.0010)


def socket(p, s):
    """A anca: a lua agarra o vazio; a esfera, e com ela a perna, paira lá dentro."""
    c = Vector((s * HIP.x, HIP.y, HIP.z))
    m = facing(c + Vector((s * 0.0460, 0, 0)), (s, 0.10, -0.30))
    moon(p, "trim", m, 0.1020, 0.0360, 0.46, 0.76, -90, 0.0060)          # aberta para baixo, por onde sai a perna
    moon(p, "shell", sub(m, 0, 0.0020, 0.0100), 0.0900, 0.0300, 0.44, 0.84, -90, 0.0040)
    mring(p, "glow", sub(m, 0, 0, -0.0040) @ FLAT, 0.0640, 0.0040, 36, 8)
    stem(p, "metal", [Vector((s * 0.0660, 1.1900, 0.0060)), Vector((s * 0.1220, 1.2060, 0.0040)), at(m, 0, 0.0820, -0.0100)], 0.0200, 0.0160, 12)


# ======================================================================================
# Ombros e braços
# ======================================================================================
PAULDRON = Body([
    (-0.0900, 0.0300, 0, 0.1240, 0.1400, 0.1400), (-0.0200, 0.0220, 0, 0.1420, 0.1580, 0.1580), (0.0500, 0.0080, 0, 0.1320, 0.1480, 0.1480),
    (0.0960, -0.0100, 0, 0.1020, 0.1140, 0.1140), (0.1200, -0.0240, 0, 0.0600, 0.0680, 0.0680), (0.1280, -0.0280, 0, 0.0280, 0.0320, 0.0320)], 2.2)


def shoulder(p, side):
    """A ombreira: três chapas em bico, que se encavalitam, e em cima três chifres em lua."""
    M = T(SHOULDER.x * side, SHOULDER.y, SHOULDER.z) @ (ID if side > 0 else S)
    solid(p, "dark", M, PAULDRON, -0.0700, 0.1240, lift=-0.0140, nu=32, nv=8)
    f = lambda x, y, h: M @ PAULDRON.point(x * 400, y, h)
    plate(p, f, [(-0.2300, 0.1100), (0.2300, 0.1100), (0.2500, 0.0100), (0.0, -0.0500), (-0.2500, 0.0100)], 0.0200, 0.0060, 0.0120, cuts=6)
    for d in (-1, 1):                                   # a frente e as costas da cúpula
        plate(p, f, [(d * 0.2560, 0.1080), (d * 0.4200, 0.1000), (d * 0.4200, -0.0200), (d * 0.2660, -0.0060)], 0.0160, 0.0050, 0.0100, cuts=3)
    for k, (y0, y1, wide) in enumerate(((-0.1500, -0.0560, 0.1900), (-0.2200, -0.1300, 0.1500))):
        lame = Body([(y0 - 0.03, 0.0420 + 0.014 * k, 0, 0.0960 - 0.018 * k, 0.1140 - 0.020 * k, 0.1140 - 0.020 * k), (y1 + 0.02, 0.0300 + 0.014 * k, 0, 0.1140 - 0.014 * k, 0.1320 - 0.016 * k, 0.1320 - 0.016 * k)], 2.2)
        g = lambda x, y, h, lame=lame: M @ lame.point(x * 400, y, h)
        plate(p, g, [(-wide, y1), (wide, y1), (wide * 0.94, lerp(y0, y1, 0.55)), (0.0, y0), (-wide * 0.94, lerp(y0, y1, 0.55))], 0.0150, 0.0050, 0.0090, cuts=5)
    for z, ln, out in ((-0.0820, 0.2000, 0.52), (0.0, 0.2700, 0.62), (0.0820, 0.2100, 0.52)):                 # os chifres
        a = Vector((0.0300, 0.1040 - 3.2 * z * z, z))
        pts = [a, a + Vector((ln * out * 0.52, ln * 0.40, z * 0.30)), a + Vector((ln * out * 0.62, ln * 0.78, z * 0.50)), a + Vector((ln * out * 0.34, ln * 1.08, z * 0.62))]
        stem(p, "hazard", [M @ q for q in pts], 0.0230, 0.0014, 10, 0.02)
        mring(p, "trim", M @ frame(pts[0].lerp(pts[1], 0.22), pts[1] - pts[0]), 0.0230, 0.0052, 18, 6)
    for a in (120, 132, 144):
        slab(p, "team", M @ facing(PAULDRON.point(a, 0.0300, 0.0150), PAULDRON.normal(a, 0.0300)), (0.0110, 0.0200, 0.0050), 0.0016)


UPPER = Body([(-0.3200, 0, 0, 0.0400, 0.0440, 0.0440), (-0.2300, 0, 0, 0.0520, 0.0560, 0.0560), (-0.0700, 0, 0, 0.0480, 0.0520, 0.0520)], 2.3)


def upper_arm(p, side):
    F = limb(SHOULDER, ELBOW, side)
    ln = (SHOULDER - ELBOW).length
    mtube(p, "dark", sub(F, 0, 0, 0, rot=(0, 0, 90)), 0.0580, 0.1500, 26, bevel=0.008)
    solid(p, "dark", F, UPPER, nu=24, nv=7)
    f = lambda x, y, h: F @ UPPER.point(-90 + x * 1000, y, h)
    plate(p, f, [(-0.0560, -0.1700), (0.0560, -0.1700), (0.0600, -0.2500), (0.0, -0.3100), (-0.0600, -0.2500)], 0.0160, 0.0050, 0.0080, crest=(0.0, -0.2300, 0.0070))
    f = lambda x, y, h: F @ UPPER.point(x * 1000, y, h)
    plate(p, f, [(-0.0480, -0.1700), (0.0520, -0.1700), (0.0560, -0.2600), (0.0, -0.2900), (-0.0520, -0.2600)], 0.0140, 0.0050, 0.0080)
    ram(p, at(F, 0, -0.0600, 0.0600), at(F, 0, -ln + 0.0320, 0.0520), 0.0140, 0.42, "dark")
    for w in (-0.0290, 0.0290):
        slab(p, "dark", sub(F, 0, -ln + 0.0040, w), (0.0380, 0.0720, 0.0160), 0.0060)


# ---- o antebraço ----
LN = (ELBOW - WRIST).length
FORE = Body([(-0.3500, 0, 0, 0.0620, 0.0660, 0.0660), (-0.2700, 0, 0, 0.0600, 0.0640, 0.0640), (-0.1500, 0, 0, 0.0560, 0.0600, 0.0600), (-0.0700, 0, 0, 0.0540, 0.0580, 0.0580), (-0.0300, 0, 0, 0.0460, 0.0500, 0.0500)], 2.2)
CUFF_V = -0.3300


def fore(side):
    """O referencial do antebraço: à direita pendurado; à esquerda em frente, com a palma para cima (w fica para baixo)."""
    if side > 0:
        return limb(ELBOW, WRIST, 1)
    y = (ELBOW - HELD).normalized()
    u = (X - y * y.x).normalized()
    m = Matrix((u, y, u.cross(y))).transposed().to_4x4()
    m.translation = ELBOW
    return S @ m


def block(p, F):
    """O antebraço: seco, com o espigão do cotovelo e as fendas acesas por baixo das chapas."""
    mtube(p, "dark", sub(F, rot=(0, 0, 90)), 0.0420, 0.1000, 24, bevel=0.006)
    for s in (-1, 1):
        mtube(p, "metal", sub(F, s * 0.0540, 0, 0, rot=(0, 0, 90)), 0.0330, 0.0120, 24, bevel=0.004)
        moon(p, "glow", F @ T(s * 0.0606, 0, 0) @ Matrix.Rotation(math.radians(90 * s), 4, "Y"), 0.0200, 0.0030, turn=90)
    R = F.to_3x3()
    fang(p, "trim", at(F, 0, 0.0060, 0.0400), R @ Vector((0, 0.80, 1)), 0.1700, 0.0230, R @ X, 0.7)
    solid(p, "dark", F, FORE, -0.3500, -0.0320, lift=-0.0060, nu=26, nv=7)
    for a in (-90, 0, 90, 180):
        f = lambda x, y, h, a=a: F @ FORE.point(a + x * 900, y, h)
        plate(p, f, [(-0.0340, -0.0600), (0.0340, -0.0600), (0.0420, -0.2000), (0.0380, -0.3060), (0.0, -0.3300), (-0.0380, -0.3060), (-0.0420, -0.2000)], 0.0130, 0.0040, 0.0080, crest=(0.0, -0.1500, 0.0070))
    for a in (-45, 45, 135, 225):
        hose(p, [F @ FORE.point(a, v, -0.0010) for v in (-0.0800, -0.1600, -0.2400, -0.3100)], 0.0050, "glow", 6)


def cuff(p, F, s):
    """Meia manga em lua (`s`: para que lado de w); na espada abre-se e faz a guarda."""
    m = F @ T(0, CUFF_V, 0) @ FLAT.inverted() @ Matrix.Rotation(math.radians(90 if s > 0 else -90), 4, "Z")
    out = [(math.cos(math.radians(a)) * 0.0900, math.sin(math.radians(a)) * 0.0900) for a in range(-84, 85, 12)]
    tip = [(0.0340, 0.1620), (0.0120, 0.0780)]
    inner = [(math.cos(math.radians(a)) * 0.0700, math.sin(math.radians(a)) * 0.0700) for a in range(78, -79, -12)]
    pts = out + tip + inner + [(x, -y) for x, y in reversed(tip)]
    bn.prism(p, "trim", m, pts, 0.0300, 0.0030 if bn.rk.DETAIL >= 1 else 0.0)


# As lascas da espada: em repouso, à volta do antebraço (ângulo, altura do meio); feita, em fila à frente do punho.
BLADES = ((-58, -0.2050), (62, -0.1900), (178, -0.2150), (-120, -0.1750), (120, -0.2300))
PARTS = ((0.1760, 0.2000), (0.1740, 0.1500), (0.1660, 0.1460), (0.1500, 0.1420), (0.1260, 0.2300))            # (largura, comprimento) da raiz para a ponta
FISSURE, SWORD_V = 0.0120, -0.3560                      # (a raiz está mesmo à boca do pulso)
ROOT = 0.40                                             # e é estreita, para caber lá dentro
OUTLINE = []
_v = SWORD_V
for _w, _l in PARTS:
    OUTLINE.append((_v, _w, _l))
    _v -= _l + FISSURE
TIP_V = _v + FISSURE


TWIST = math.radians(450)                               # quanto a lâmina se enrola por metro: a singularidade torceu-a em espiral

CORE_T = 0.0330                                         # e a grossura do meio, para não parecer uma fita quando se vê de lado


def loft(p, role, m, rings):
    """Uma peça feita de anéis de pontos, ligados uns aos outros e tapados nas pontas."""
    bm = bmesh.new()
    rows = [[bm.verts.new(q) for q in ring] for ring in rings]
    n = len(rows[0])
    for one, two in zip(rows, rows[1:]):
        for i in range(n):
            bm.faces.new((one[i], one[(i + 1) % n], two[(i + 1) % n], two[i]))
    bm.faces.new(rows[0][::-1])
    bm.faces.new(rows[-1])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, m)


def blade_piece(p, k):
    """Uma lasca da lâmina, no seu referencial: Y para a raiz da espada, X ao largo, Z para a face. Vem já torcida à volta
    do comprimento (a meio dela, sem torção: o resto está em `blade_done`), e cortada às esquinas."""
    dice = random.Random(60 + k)
    _v0, wide, ln = OUTLINE[k]
    nxt = OUTLINE[k + 1][1] if k + 1 < len(OUTLINE) else 0.0
    a, b = wide / 2, nxt / 2
    # As fendas são tortas, ora para um lado ora para o outro: cada lasca acaba em bico.
    j0, j1 = (-0.036 if k % 2 else 0.036) * (1 if k else 0.3), (-0.036 if k % 2 else 0.036) if nxt else 0.0
    barb = dice.uniform(1.06, 1.16)

    def ring(t, profile, grow=0.0):
        """O corte a `t` (0 = raiz, 1 = ponta): `profile(meia largura)` dá os pontos (x, z)."""
        w = lerp(a, b * barb, t) if nxt else a * (1 - 0.40 * t if t < 0.5 else 1.60 * (1 - t)) + 0.0016
        if k == 0:
            w *= lerp(ROOT, 1.0, ease(t, 0.0, 0.42))
        out = []
        for x, z in profile(w + grow):
            y = lerp(ln / 2 - j0 * x / a, -ln / 2 + j1 * x / max(b, 0.01), t)
            out.append(Matrix.Rotation(-TWIST * y, 3, "Y") @ Vector((x, y, z)))
        return out
    n = math.ceil(TWIST * ln / math.radians(10))        # um corte por cada 10 graus de torção; na raiz, que alarga, mais juntos
    steps = [(i / n) ** (1.0 if k else 1.35) for i in range(n + 1)]
    body = lambda w: [(-w, 0.0024), (-w * 0.36, CORE_T * min(1.0, w / 0.040)), (w * 0.36, CORE_T * min(1.0, w / 0.040)), (w, 0.0024), (w, -0.0024), (w * 0.36, -CORE_T * min(1.0, w / 0.040)), (-w * 0.36, -CORE_T * min(1.0, w / 0.040)), (-w, -0.0024)]
    fine = lambda w: [(-w, 0.0013), (w, 0.0013), (w, -0.0013), (-w, -0.0013)]
    line = lambda w: [(x, z * (CORE_T * min(1.0, w / 0.040) + 0.0020)) for x, z in ((-0.0046, 1), (0.0046, 1), (0.0046, -1), (-0.0046, -1))]
    loft(p, "hazard", MOVED[0], [ring(t, body) for t in steps])
    loft(p, "glow", MOVED[0], [ring(t, fine, 0.0042) for t in [-0.02] + steps + ([1.02] if nxt else [])])      # (os mesmos cortes, para a luz não furar as faces)
    loft(p, "trim", MOVED[0], [ring(lerp(0.06, 0.94, t), line) for t in steps])


MOVED = [ID]


def blade_rest(k):
    """A lasca `k` agarrada ao antebraço, no referencial dele."""
    a, v = BLADES[k]
    q, n = FORE.point(a, v, 0.0420), FORE.normal(a, v)
    return frame(q, Y, n) @ Matrix.Scale(0.62, 4)


def blade_done(k):
    """A lasca `k` no seu lugar na espada: a lâmina começa de pé, no plano v-w, e vai-se enrolando até à ponta."""
    v0, _w, ln = OUTLINE[k]
    return T(0, v0 - ln / 2, 0) @ Matrix.Rotation(math.radians(90) + TWIST * (SWORD_V - v0 + ln / 2), 4, "Y")


def forearm(model, side, sfx):
    F = fore(side)
    p = model.part("antebraco" + sfx, "antebraco" + sfx)
    block(p, F)
    if side < 0:
        for s in (-1, 1):
            cuff(p, F, s)


def sword(model, side, sfx):
    """As peças que se mexem no braço direito."""
    if side < 0:
        return
    F = fore(1)
    part = lambda name: model.part(name + sfx, "antebraco" + sfx)
    for s, name in ((1, "lua0"), (-1, "lua1")):
        cuff(part(name), F, s)
    for k in range(len(PARTS)):
        MOVED[0] = F @ blade_rest(k)
        blade_piece(part(f"lasca{k}"), k)
    MOVED[0] = ID
    p = part("feixe")                                   # o feixe que as prende umas às outras
    gem(p, "glow", F, [(u, v, w) for v, half in ((CUFF_V - 0.0200, 0.0090), (TIP_V + 0.2200, 0.0070), (TIP_V + 0.0800, 0.0030)) for u in (-0.0040, 0.0040) for w in (-half, half)], 0.0)
    p = part("no")                                      # o nó de onde sai
    bn.ball(p, "hazard", at(F, 0, CUFF_V - 0.0160, 0), 0.0340, 16)
    mring(p, "glow", F @ T(0, CUFF_V - 0.0160, 0), 0.0440, 0.0040, 28, 8)


# ---- as mãos ----
PRONATION = 34.0
CLAW = ((14, 44, 42), (10, 26), 0.0)                    # a garra aberta, a segurar o que não toca


def hand_frame(side, pronation=PRONATION):
    F = fore(side)
    return F @ T(0, -LN, 0) @ Matrix.Rotation(math.radians(pronation if side > 0 else -90.0), 4, "Y") @ Matrix.Scale(HAND, 4)


def hand_rest(side, pose="solta"):
    return bt.hand_shape(hand_frame(side), bt.POSES[pose] if side > 0 else CLAW)


def phalanx(p, m, length, width, height, last):
    """Uma falange de osso preto; a última é uma garra de prata."""
    mtube(p, "metal", sub(m, rot=(90, 0, 0)), height * 0.42, width * 1.02, 12)
    if last:
        gem(p, "trim", m, [(x * height * 0.40, y, z * width * 0.42) for x in (-1, 1) for z in (-1, 1) for y in (-0.0010, -length * 0.45)] + [(-height * 0.36, -length * 2.05, 0)], 0.0)
        return
    c = sub(m, 0, -length / 2, 0)
    slab(p, "dark", c, (height * 0.78, length * 0.94, width * 0.76), 0.0036)
    slab(p, "shell", sub(c, height * 0.34, 0, 0), (height * 0.50, length * 0.80, width * 0.86), 0.0034)


def hand(model, side, sfx, pose="solta"):
    """A mão: comprida, de dedos finos, com garras."""
    bone = "mao" + sfx
    rest = hand_rest(side, pose)
    H = rest["palma"]
    p = model.part("palma" + sfx, bone)
    mtube(p, "metal", sub(H, 0, 0.0100, 0), 0.0220, 0.0480, 20, bevel=0.003)
    for k in range(3):
        mtube(p, "rubber" if k % 2 else "dark", sub(H, 0, -0.0140 + 0.0100 * k, 0), 0.0300 - 0.0030 * (k % 2), 0.0104, 22, bevel=0.003)
    palm = sub(H, 0, -0.056, 0)
    slab(p, "dark", palm, (0.0320, 0.0760, 0.0820), 0.0110)
    gem(p, "shell", palm, [(0.0140, y, z) for y in (-0.0340, 0.0320) for z in (-0.0380, 0.0380)] + [(0.0260, y, z) for y in (-0.0260, 0.0200) for z in (-0.0260, 0.0260)], 0.0)
    moon(p, "glow", palm @ T(0.0264, -0.0020, 0) @ Matrix.Rotation(math.radians(90), 4, "Y"), 0.0150, 0.0024, turn=90)
    for i, lengths in enumerate(br.DIGITS):
        for k, length in enumerate(lengths):
            phalanx(model.part(f"dedo{i}{k}{sfx}", bone), rest[f"dedo{i}{k}"], length, 0.0176, 0.0180, k == 2)
    p = model.part("polegar0" + sfx, bone)
    slab(p, "dark", sub(rest["polegar0"], 0, -0.015, 0), (0.0190, 0.0360, 0.0210), 0.0060)
    for k, length in enumerate(br.THUMB):
        phalanx(model.part(f"polegar{k + 1}{sfx}", bone), rest[f"polegar{k + 1}"], length, 0.0190, 0.0186, k == 1)


# ---- a singularidade ----
def orb_at():
    """O meio da singularidade: a pairar por cima da palma."""
    H = hand_frame(-1)
    return at(H, -0.1160, -0.0760, 0.0)


def orb(p):
    """O vazio: uma esfera preta com o seu anel."""
    c = orb_at()
    bn.ball(p, "hazard", c, 0.0560, 24)
    mring(p, "glow", facing(c, (-0.30, 0.10, -0.95)) @ FLAT, 0.0580, 0.0060, 44, 8)
    mring(p, "glow", T(*c) @ Matrix.Rotation(math.radians(20), 4, "Z") @ Matrix.Rotation(math.radians(14), 4, "X"), 0.0760, 0.0068, 44, 8)


def orb_ring(p):
    """A anomalia em ponto pequeno, que lhe anda à roda: os anéis de luz e as pedras."""
    c = orb_at()
    dice = random.Random(3)
    for r_, tilt, turn, thin in ((0.1000, 22, 20, 0.0034), (0.1260, -16, -30, 0.0026)):
        mring(p, "glow", T(*c) @ Matrix.Rotation(math.radians(turn), 4, "Z") @ Matrix.Rotation(math.radians(tilt), 4, "X"), r_, thin, 44, 6)
    for k in range(6):
        a = math.tau * k / 6 + dice.uniform(-0.3, 0.3)
        r_ = dice.uniform(0.1040, 0.1400)
        q = c + Vector((math.cos(a) * r_, dice.uniform(-0.0260, 0.0300), math.sin(a) * r_))
        size = dice.uniform(0.0090, 0.0170)
        gem(p, "shell", T(*q), [(dice.uniform(-1, 1) * size, dice.uniform(0.2, 0.9) * size, dice.uniform(-1, 1) * size) for _ in range(6)] + [(0, -size * 1.7, 0), (size * 0.4, -size * 1.2, size * 0.2)], 0.0)


# Os instantes da transformação (0 = mão, 1 = espada).
FIST_AT, SWALLOW_AT, CUFF_AT = (0.0, 0.10), (0.08, 0.22), (0.14, 0.32)
SPIN_AT, TURNS = (0.05, 0.97), 2                        # as voltas que as lascas e a lâmina dão, sempre para o mesmo lado (voltas inteiras)
OUT_AT = (0.27, 0.95)                                   # a lâmina a sair do pulso
DIVE, SEED = 0.22, 0.0600                               # quanto antes disso cada lasca deixa o antebraço, e o tamanho com que chega à boca
SWALLOW = 0.1900
SHOW = {"feixe": 0.32, "no": 0.20}
HIDE = {"palma.R": 0.21, "dedo": 0.21, "polegar": 0.21}


def cuff_open(s, a):
    """A meia-lua a abrir para o seu lado: afasta-se e vira as pontas para a frente."""
    return T(0, -0.0240 * a, s * 0.0300 * a) @ T(0, CUFF_V, 0) @ Matrix.Rotation(math.radians(-s * 62 * a), 4, "X") @ T(0, -CUFF_V, 0)


def spin(t):
    """Quanto falta rodar à broca: as lascas e a lâmina andam à roda do eixo do braço, e param com a espada feita."""
    return -math.tau * TURNS * (1.0 - ease(t, *SPIN_AT))


def gone(t):
    """Quantos metros de lâmina já saíram do pulso: a ponta salta logo cá para fora, e o fim vem devagar."""
    a, b = OUT_AT
    return (SWORD_V - TIP_V) * ease(min(1.0, max(0.0, (t - a) / (b - a))) ** 0.8, 0.0, 1.0)


def when(length):
    """O instante em que já saíram `length` metros."""
    a, b = OUT_AT
    for _ in range(40):
        mid = (a + b) / 2
        a, b = (mid, b) if gone(mid) < length else (a, mid)
    return b


def born(k):
    """Quanta lâmina sai antes da lasca `k`: a ponta é a primeira."""
    v0, _w, ln = OUTLINE[k]
    return v0 - ln - TIP_V


def blade_out(k, t):
    """A lasca `k`, no referencial da broca, depois de começar a sair: cresce à boca do pulso, sempre pegada a ela, e segue
    com o resto da espada. (Todas já no seu ângulo da espiral.)"""
    ln = OUTLINE[k][2]
    ahead = gone(t) - born(k)
    size = min(1.0, max(SEED, ahead / ln))
    turn = blade_done(k)
    turn.translation = (0, SWORD_V - ahead + size * ln / 2, 0)
    return turn @ Matrix.Scale(size, 4)


def blade_path(k, t):
    """A lasca `k` no referencial da broca: à volta do antebraço; a escorregar por cima dele até à boca do pulso, a encolher; e
    a sair de lá na espada."""
    away = when(born(k))
    if t >= away:
        return blade_out(k, t)
    c = ease(t, away - DIVE, away)
    rest, end = blade_rest(k), blade_out(k, away)
    a0, a1 = (math.atan2(m.col[2][0], m.col[2][2]) for m in (rest, end))
    lag = math.degrees(a0 - a1) % 360.0                 # o que lhe falta para o seu ângulo: vai-o ganhando, sem nunca andar para trás
    lag = math.radians(lag - 360.0 if lag > 90.0 else lag)
    own = Matrix.Rotation(-a0, 4, "Y") @ rest
    place, still = own.translation, own.to_quaternion().slerp(Matrix.Identity(3).to_quaternion(), c)
    spot = (place.x * (1 - c), lerp(place.y, end.translation.y, c), place.z * (1 - c ** 7))
    lean = Matrix.Rotation(math.radians(30) * math.sin(math.pi * c), 4, "Z")   # inclina-se para onde vai
    return Matrix.Rotation(a1 + lag * (1 - c), 4, "Y") @ T(*spot) @ still.to_matrix().to_4x4() @ lean @ Matrix.Scale(lerp(rest.to_scale().x, SEED, c ** 1.2), 4)


def arm_motion(t, side=1, pose="solta", fire=0.0):
    """A transformação do braço direito: {peça: deslocação}, em coordenadas do corpo em repouso."""
    F = fore(1)
    Fi = F.inverted()
    out = {}
    for s, name in ((1, "lua0"), (-1, "lua1")):
        out[name] = F @ cuff_open(s, ease(t, *CUFF_AT, 0.06)) @ Fi
    out["broca"] = F @ Matrix.Rotation(spin(t), 4, "Y") @ Fi                   # (não é uma peça: é o eixo que leva as lascas à roda)
    for k in range(len(PARTS)):
        out[f"lasca{k}"] = F @ Matrix.Rotation(spin(t), 4, "Y") @ blade_path(k, t) @ blade_rest(k).inverted() @ Fi
    reach = CUFF_V - TIP_V - 0.0800                     # o feixe vai sempre um palmo atrás da ponta
    grow = max(0.02, 1.0 - (SWORD_V - TIP_V - gone(t)) / reach)
    out["feixe"] = F @ T(0, CUFF_V, 0) @ Matrix.Scale(grow, 4) @ T(0, -CUFF_V, 0) @ Fi
    out["no"] = F @ Fi
    fist = ease(t, *FIST_AT)
    H = F @ T(0, SWALLOW * ease(t, *SWALLOW_AT), 0) @ T(0, -LN, 0) @ Matrix.Rotation(math.radians(lerp(PRONATION, 0.0, fist)), 4, "Y") @ Matrix.Scale(HAND, 4)
    now, rest = bt.hand_shape(H, bt.mix_pose(pose, "punho", fist)), hand_rest(1)
    for name in rest:
        out[name] = now[name] @ rest[name].inverted()
    return out


# ======================================================================================
# Pernas
# ======================================================================================
THIGH = Body([(-0.4400, 0, 0, 0.0600, 0.0640, 0.0620), (-0.3400, 0, 0, 0.0740, 0.0820, 0.0780), (-0.2000, 0, 0, 0.0900, 0.0980, 0.0920), (-0.1000, 0, 0, 0.0820, 0.0900, 0.0860), (-0.0700, 0, 0, 0.0640, 0.0700, 0.0680)], 2.2)
SHIN = Body([(-0.4500, 0, 0.002, 0.0480, 0.0540, 0.0500), (-0.3400, 0, 0.004, 0.0600, 0.0680, 0.0700), (-0.2000, 0, 0.008, 0.0800, 0.0860, 0.0960), (-0.1100, 0, 0.006, 0.0780, 0.0840, 0.0920), (-0.0600, 0, 0, 0.0620, 0.0680, 0.0700)], 2.2)


def thigh(p, side):
    """A coxa: a esfera que paira na anca e, por baixo, duas chapas em bico."""
    F = limb(HIP, KNEE, side)
    ln = (HIP - KNEE).length
    bn.ball(p, "hazard", at(F, 0, 0, 0), 0.0520, 22)
    mring(p, "glow", F @ T(0, -0.0560, 0), 0.0440, 0.0050, 30, 8)
    lathe(p, "metal", F, [(0.0360, -0.0520), (0.0500, -0.0700), (0.0620, -0.0980)], 24, cap_bottom=True)
    solid(p, "dark", F, THIGH, lift=-0.0060, nu=28, nv=8)
    f = lambda x, y, h: F @ THIGH.point(-90 + x * 660, y, h)
    plate(p, f, [(-0.0980, -0.1000), (0.0980, -0.1000), (0.1040, -0.2400), (0.0620, -0.3700), (0.0, -0.4300), (-0.0620, -0.3700), (-0.1040, -0.2400)], 0.0180, 0.0060, 0.0140, crest=(0.0, -0.2200, 0.0090), cuts=4)
    f = lambda x, y, h: F @ THIGH.point(28 + x * 660, y, h)
    plate(p, f, [(-0.0640, -0.1100), (0.0640, -0.1100), (0.0660, -0.2800), (0.0, -0.3800), (-0.0660, -0.2800)], 0.0140, 0.0050, 0.0100)
    f = lambda x, y, h: F @ THIGH.point(152 + x * 660, y, h)
    plate(p, f, [(-0.0640, -0.1300), (0.0640, -0.1300), (0.0600, -0.2800), (0.0, -0.3600), (-0.0600, -0.2800)], 0.0140, 0.0050, 0.0100)
    ram(p, at(F, 0.0, -0.1200, 0.0920), at(F, 0, -ln + 0.0300, 0.0700), 0.0170, 0.42, "dark")
    # O fraldão, uma lâmina que cai do cinto e se mexe com a coxa.
    m = F @ facing((0.0060, 0.0340, -0.1080), (0.12, 0.14, -1))
    g = lambda x, y, h: at(m, x, y, h)
    plate(p, g, [(-0.0560, 0.0), (0.0560, 0.0), (0.0600, -0.0900), (0.0060, -0.2300), (-0.0600, -0.0900)], 0.0170, 0.0060, 0.0120, crest=(0.0, -0.0800, 0.0070))
    fissure(p, g, broken_line((0.0100, -0.0300), (-0.0040, -0.1760), random.Random(9 + side), 0.0120, 6), 0.0040, 0.0008, 0.0240)


def knee(p, F):
    """O joelho: um bico que sobe à frente e outro de lado."""
    R = F.to_3x3()
    mtube(p, "dark", sub(F, rot=(0, 0, 90)), 0.0500, 0.1200, 26, bevel=0.008)
    for s in (-1, 1):
        q = F @ facing((s * 0.0640, 0, 0), (s, 0, 0))
        mtube(p, "metal", q @ FLAT, 0.0400, 0.0140, 26, bevel=0.003)
        moon(p, "glow", sub(q, 0, 0, 0.0080), 0.0220, 0.0036, turn=90)
    gem(p, "trim", F, both([(0.0500, 0.0560, -0.0560), (0.0620, 0.0, -0.0400), (0.0460, -0.0700, -0.0560), (0.0, 0.1120, -0.0820), (0.0, -0.0960, -0.0760), (0.0320, 0.0, -0.0900)]), 0.0)
    gem(p, "shell", F, both([(0.0440, 0.0480, -0.0640), (0.0540, 0.0, -0.0520), (0.0400, -0.0600, -0.0640), (0.0, 0.0960, -0.0900), (0.0, -0.0800, -0.0860), (0.0, 0.0100, -0.1180), (0.0240, 0.0, -0.1000)]), 0.0)
    fang(p, "trim", at(F, 0, 0.0640, -0.0840), R @ Vector((0, 1, -0.42)), 0.0900, 0.0200, R @ Z, 0.6)


def shin(p, side):
    """A canela: uma greva em bico, com a aresta de prata e uma fenda acesa, e a espora atrás."""
    F = limb(KNEE, ANKLE, side)
    ln = (KNEE - ANKLE).length
    R = F.to_3x3()
    knee(p, F)
    solid(p, "dark", F, SHIN, lift=-0.0060, nu=28, nv=8)
    f = lambda x, y, h: F @ SHIN.point(-90 + x * 700, y, h)
    plate(p, f, [(-0.0880, -0.1060), (0.0880, -0.1060), (0.0980, -0.2000), (0.0800, -0.3400), (0.0, -0.4480), (-0.0800, -0.3400), (-0.0980, -0.2000)], 0.0190, 0.0060, 0.0140, crest=(0.0, -0.1900, 0.0120), cuts=4)
    fissure(p, f, broken_line((side * 0.0300, -0.1500), (side * 0.0100, -0.3700), random.Random(17 + side), 0.0140, 7), 0.0046, 0.0008, 0.0230)
    for s in (-1, 1):
        w = 20 if s > 0 else 160
        g = lambda x, y, h, w=w: F @ SHIN.point(w + x * 700, y, h)
        plate(p, g, [(-0.0600, -0.1160), (0.0560, -0.1160), (0.0560, -0.2400), (0.0, -0.3500), (-0.0560, -0.2400)], 0.0140, 0.0050, 0.0100)
        ram(p, at(F, s * 0.0260, -0.3000, 0.0640), at(F, s * 0.0320, -ln + 0.0120, 0.0560), 0.0120, 0.45, "dark")
    for k in range(2):                                  # as lâminas da barriga da perna
        fang(p, "trim", F @ SHIN.point(90, -0.1500 - 0.0900 * k, 0.0), R @ Vector((0, 0.75, 1)), 0.1250 - 0.0250 * k, 0.0200, R @ X, 0.5)


GROUND = -ANKLE.y
TOE_HINGE = (GROUND + 0.0340, -0.1080)


def foot_frame(side):
    return bn.foot_frame(side, LEG)


def foot(p, side):
    """O pé: um casco de placas, com a espora."""
    F = foot_frame(side)
    v, w = TOE_HINGE
    flat = Matrix.Rotation(math.radians(90), 4, "X")
    bn.prism(p, "rubber", F @ T(0, GROUND + 0.0110, 0) @ flat, [(-0.0420, 0.1000), (0.0420, 0.1000), (0.0600, 0.0560), (0.0660, w + 0.004), (-0.0660, w + 0.004), (-0.0600, 0.0560)], 0.0220, 0.0040)
    gem(p, "trim", F, both([(0.0430, GROUND + 0.0200, 0.1020), (0.0600, GROUND + 0.0200, 0.0560), (0.0640, GROUND + 0.0200, w + 0.005), (0.0400, GROUND + 0.0560, 0.0980), (0.0560, GROUND + 0.0500, w + 0.006)]), 0.0)
    gem(p, "shell", F, both([(0.0400, GROUND + 0.0300, 0.1000), (0.0580, GROUND + 0.0320, 0.0540), (0.0600, GROUND + 0.0320, w + 0.006), (0.0300, GROUND + 0.0980, 0.0820), (0.0420, GROUND + 0.1000, 0.0400), (0.0440, GROUND + 0.0640, w + 0.008), (0.0300, GROUND + 0.1220, -0.0120), (0.0, GROUND + 0.1320, -0.0200), (0.0, GROUND + 0.0820, w + 0.0080)]), 0.0)
    mtube(p, "dark", sub(F, rot=(0, 0, 90)), 0.0360, 0.1080, 24, bevel=0.006)
    for s in (-1, 1):
        mtube(p, "metal", sub(F, s * 0.0590, 0, 0, rot=(0, 0, 90)), 0.0290, 0.0130, 22, bevel=0.004)
        moon(p, "glow", F @ T(s * 0.0660, 0, 0) @ Matrix.Rotation(math.radians(90 * s), 4, "Y"), 0.0160, 0.0030, turn=90)
    R = F.to_3x3()
    fang(p, "trim", at(F, 0, GROUND + 0.0640, 0.0840), R @ Vector((0, 0.40, 1)), 0.0980, 0.0170, R @ X, 0.7)


def toe(p, side):
    """Três garras."""
    F = foot_frame(side)
    v, w = TOE_HINGE
    mtube(p, "metal", sub(F, 0, v, w, rot=(0, 0, 90)), 0.0110, 0.1260, 14)
    for u, ln, yaw in ((-0.0420, 0.1180, -0.16), (0.0, 0.1400, 0.0), (0.0420, 0.1180, 0.16)):
        a, h = 0.0200, w - 0.004
        gem(p, "shell", F, [(u + x * a, GROUND + y, h) for x, y in ((-1, 0.0140), (1, 0.0140), (0.7, 0.0560), (-0.7, 0.0560))] + [(u + yaw * 0.07 + x * a * 0.8, GROUND + y, h - ln * 0.55) for x, y in ((-1, 0.0120), (1, 0.0120), (0.5, 0.0420), (-0.5, 0.0420))], 0.0)
        gem(p, "trim", F, [(u + yaw * 0.065 + x * a * 0.84, GROUND + y, h - ln * 0.50) for x, y in ((-1, 0.0100), (1, 0.0100), (0.5, 0.0460), (-0.5, 0.0460))] + [(u + yaw * ln * 1.1, GROUND + 0.0040, h - ln * 1.12)], 0.0)


# ======================================================================================
# O modelo inteiro
# ======================================================================================
def build_body(model, face_role="face"):
    head(model.part("cabeca", "cabeca"), face_role)
    black_moon(model.part("disco", "cabeca"))
    neck(model.part("pescoco", "pescoco"))
    torso(model.part("peito", "peito"))
    back(model.part("costas", "peito"))
    collar(model.part("gola", "peito"))
    cape(model.part("capa", "peito"))
    crest(model.part("coroa", "peito"))
    light_ring(model.part("anel", "peito"))
    waist(model.part("cintura", "bacia"))
    pelvis(model.part("bacia", "bacia"))
    orb(model.part("vazio", "mao.L"))
    orb_ring(model.part("orbita", "mao.L"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        for k in range(len(SHARDS)):
            floating(model.part(f"asa{k}{sfx}", "peito"), k, side)
        shoulder(model.part("ombro" + sfx, "peito"), side)
        upper_arm(model.part("braco" + sfx, "braco" + sfx), side)
        forearm(model, side, sfx)
        sword(model, side, sfx)
        hand(model, side, sfx)
        thigh(model.part("coxa" + sfx, "coxa" + sfx), side)
        shin(model.part("canela" + sfx, "canela" + sfx), side)
        foot(model.part("pe" + sfx, "pe" + sfx), side)
        toe(model.part("dedos" + sfx, "dedos" + sfx), side)


def bones():
    out = [
        ("bacia", None, Vector((0, HIP.y, 0.010)), Vector((0, 1.340, 0.010))),
        ("peito", "bacia", Vector((0, 1.340, 0.010)), Vector((0, 1.760, 0.0))),
        ("pescoco", "peito", Vector((0, 1.770, 0.004)), Vector((0, 1.870, -0.040))),
        ("cabeca", "pescoco", Vector((0, 1.870, -0.040)), Vector((0, 2.140, -0.044))),
    ]
    for side, sfx in ((1, ".R"), (-1, ".L")):
        sh, el, wr = mirror(SHOULDER, side), mirror(ELBOW, side), mirror(WRIST if side > 0 else HELD, side)
        hp, kn, an = mirror(HIP, side), mirror(KNEE, side), mirror(ANKLE, side)
        fm = foot_frame(side)
        hinge = at(fm, 0, *TOE_HINGE)
        out += [("braco" + sfx, "peito", sh, el), ("antebraco" + sfx, "braco" + sfx, el, wr),
                ("mao" + sfx, "antebraco" + sfx, wr, wr + (wr - el).normalized() * 0.16),
                ("coxa" + sfx, "bacia", hp, kn), ("canela" + sfx, "coxa" + sfx, kn, an),
                ("pe" + sfx, "canela" + sfx, an, hinge), ("dedos" + sfx, "pe" + sfx, hinge, at(fm, 0, TOE_HINGE[0] - 0.01, -0.250))]
    return out


def acao(outdir, me=None):
    """Um render em guarda: a espada feita, em baixo, e a singularidade erguida na garra."""
    out = cena.folder(outdir)
    me = me or sys.modules[__name__]
    objs, arm, _mats = cena.scene(me)
    br.apply_motion(objs, arm_motion(1.0), ".R")
    cena.reveal(me, objs, 1.0)
    rots = {"peito": [((0, 1, 0), -8)], "cabeca": [((1, 0, 0), 9), ((0, 1, 0), 6)]}
    posed = bn.pose(arm, rots)
    aims = {}
    for sfx, ankle, yaw in ((".L", Vector((-0.250, 0.1400, 0.0900)), -0.36), (".R", Vector((0.250, 0.1400, -0.1300)), 0.24)):
        hip = bn.b2g(posed["coxa" + sfx].translation)
        joint = bn.two_bone(hip, ankle, (HIP - KNEE).length, (KNEE - ANKLE).length, Vector((yaw, 0, -1)))
        aims["coxa" + sfx], aims["canela" + sfx] = joint - hip, ankle - joint
        aims["pe" + sfx], aims["dedos" + sfx] = Vector((yaw, TOE_HINGE[0] / -TOE_HINGE[1], -1)), Vector((yaw, -0.076, -1))
    guard = {"braco.R": Vector((0.60, -0.80, 0.02)), "antebraco.R": Vector((0.30, -0.86, -0.42)), "roll": 74.0, "look": (0.06, 1.23, 0.0), "from": (-0.26, 0.03, -0.96), "dist": 9.2, "frame": (900, 1200), **getattr(me, "GUARD", {})}
    aims["braco.R"], aims["antebraco.R"] = guard["braco.R"], guard["antebraco.R"]
    aims["braco.L"], aims["antebraco.L"] = Vector((-0.46, -0.84, -0.28)), Vector((-0.22, 0.62, -0.75))
    bn.pose(arm, rots, aims, rolls={"antebraco.R": guard["roll"]})
    cam = br.stage(*guard["frame"])
    bn.aim(cam, guard["look"], guard["from"], dist=guard["dist"])
    bn.shot(out / "estudio-acao.png")


def key(x, *points):
    """O valor em `x` de uma linha de tempo [(instante, valor), ...], com arranque e chegada suaves; os valores podem ser
    números ou vetores."""
    if x <= points[0][0]:
        return points[0][1]
    for (t0, a), (t1, b) in zip(points, points[1:]):
        if x <= t1:
            k = ease(x, t0, t1) if t1 > t0 else 1.0
            return a.lerp(b, k) if isinstance(a, Vector) else lerp(a, b, k)
    return points[-1][1]


RISE, FORM, STRIKE, BACK, END = 0.5, 3.7, 4.55, 5.8, 7.0        # (s) começa a formar-se; feita; o golpe; volta a ser mão; fim
BLUR = 4                                                         # imagens por fotograma no golpe


def film_frame(objs, arm, cam, mats, s):
    """O filme da espada no instante `s`: de perto, a mão recolhe e as lascas voam uma a uma; a câmara afasta-se com a
    lâmina, ele deixa de olhar para ela e olha para nós; o golpe; e a mão volta."""
    t = max(0.0, min(1.0, (s - RISE) / (FORM - RISE))) if s < BACK else max(0.0, 1.0 - (s - BACK) / (END - 0.15 - BACK))
    br.apply_motion(objs, arm_motion(t), ".R")
    cena.reveal(sys.modules[__name__], objs, t)
    # O que flutua: as lâminas abrem-se com a espada, a singularidade anda à roda.
    call = key(s, (FORM - 0.7, 0.0), (FORM, 1.0), (BACK, 1.0), (END, 0.0))
    loop = math.tau * s / END
    for k, (deg, _far, _ln, _w, _twist) in enumerate(SHARDS):
        for side, sfx in ((1, ".R"), (-1, ".L")):
            a = math.radians(deg)
            far = 0.0100 * math.sin(2 * loop + 1.3 * k + side) + 0.0650 * call
            turn = math.radians(-side * (1.2 * math.sin(2 * loop + 0.9 * k) + 2.4 * (k - 1) * call))
            m = T(*WHEEL) @ Matrix.Rotation(turn, 4, "Z") @ T(side * math.sin(a) * far, math.cos(a) * far, 0) @ T(*(-WHEEL))
            br.apply_motion(objs, {f"asa{k}": m}, sfx)
    c = orb_at()
    alone = {"vazio": T(0, 0.0080 * math.sin(2 * loop), 0), "disco": T(0, 0.0060 * math.sin(2 * loop + 2.0), 0),
             "orbita": T(0, 0.0080 * math.sin(2 * loop), 0) @ T(*c) @ Matrix.Rotation(2 * loop, 4, (0.16, 1.0, 0.10)) @ T(*(-c))}
    C = br.rk.CONVERT
    for ob in objs:
        name = ob.name.split("__")[0]
        if name in alone:
            ob.matrix_basis = C @ alone[name] @ C.inverted()
    # O corpo: firme nos pés; a cabeça segue a espada e depois vira-se para nós.
    hit0, hit1, rest = STRIKE - 0.05, STRIKE + 0.24, STRIKE + 0.44
    twist = key(s, (FORM, -6.0), (hit0, -24.0), (hit1, 30.0), (rest, 30.0), (BACK, 4.0), (END, -6.0))
    drop = key(s, (hit0, 0.0), (hit1, 0.050), (BACK, 0.030), (END, 0.0))
    look = key(s, (0.0, 1.0), (FORM - 0.35, 1.0), (FORM + 0.15, 0.0), (BACK + 0.2, 0.0), (END, 1.0))
    rots = {"peito": [((1, 0, 0), 1.2 * math.sin(loop)), ((0, 1, 0), twist)], "cabeca": [((1, 0, 0), lerp(7, -7, look)), ((0, 1, 0), -0.7 * twist - 30.0 * look + 6.0 * (1 - look))]}
    off = Vector((0.0, -drop, 0.0))
    posed = bn.pose(arm, rots, offset=off)
    aims = {}
    for sfx, ankle, yaw in ((".L", Vector((-0.250, 0.1400, 0.0900)), -0.36), (".R", Vector((0.250, 0.1400, -0.1300)), 0.24)):
        hip = bn.b2g(posed["coxa" + sfx].translation)
        joint = bn.two_bone(hip, ankle, (HIP - KNEE).length, (KNEE - ANKLE).length, Vector((yaw, 0, -1)))
        aims["coxa" + sfx], aims["canela" + sfx] = joint - hip, ankle - joint
        aims["pe" + sfx], aims["dedos" + sfx] = Vector((yaw, TOE_HINGE[0] / -TOE_HINGE[1], -1)), Vector((yaw, -0.076, -1))
    # O braço: erguido enquanto a lâmina se forma, atrás do ombro para ganhar balanço, e o golpe até à guarda.
    up, cocked, across, low = (Vector(q).normalized() for q in ((0.66, -0.62, -0.42), (0.80, 0.10, -0.20), (0.18, -0.56, -0.80), (0.52, -0.84, -0.14)))
    aims["braco.R"] = key(s, (FORM, up), (hit0, cocked), (hit1, across), (rest, across), (BACK, low), (END, up))
    v_up, v_cocked, v_mid, v_across, v_low = (Vector(q).normalized() for q in ((0.24, 0.92, -0.30), (0.50, 0.84, 0.26), (0.34, 0.30, -0.90), (-0.70, -0.44, -0.56), (0.10, -0.62, -0.78)))
    swing = (hit0 + hit1) / 2                           # (a meio do golpe a lâmina passa depressa, sem parar)
    k = (s - hit0) / (hit1 - hit0)
    if 0.0 < k < 1.0:
        k = ease(k, 0.0, 1.0)
        aims["antebraco.R"] = (v_cocked * (1 - k) ** 2 + v_mid * 2.6 * k * (1 - k) + v_across * k ** 2).normalized()
    else:
        aims["antebraco.R"] = key(s, (FORM, v_up), (hit0, v_cocked), (swing, v_cocked)) if s < swing else key(s, (rest, v_across), (BACK, v_low), (END, v_up)).normalized()
    aims["braco.L"], aims["antebraco.L"] = Vector((-0.46, -0.84, -0.28)), Vector((-0.22, 0.62, -0.75))
    bn.pose(arm, rots, aims, off, rolls={"antebraco.R": key(s, (rest, 0.0), (BACK, 74.0), (END, 0.0))})
    # A câmara: começa no punho, sobe com a lâmina e afasta-se até caber tudo.
    near, blade, all_ = Vector((0.640, 1.640, -0.180)), Vector((0.600, 1.900, -0.200)), Vector((0.050, 1.390, 0.0))
    look_at = key(s, (RISE + 0.7, near), (FORM - 0.9, blade), (FORM + 0.2, all_), (BACK, all_), (END, near))
    dist = key(s, (RISE + 0.7, 3.3), (FORM - 0.9, 5.0), (FORM + 0.2, 8.9), (BACK, 8.9), (END, 3.3))
    around = math.radians(key(s, (RISE, -6.0), (FORM + 0.2, 12.0), (BACK, 12.0), (END, -6.0)) + 1.5 * math.sin(loop))
    bn.aim(cam, look_at, (-math.sin(around), 0.03, -math.cos(around)), dist=dist)
    flare = key(s, (FORM - 0.3, 1.0), (FORM, 2.2), (hit1, 2.2), (BACK, 1.0))
    mats["eye"].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 1.6 * flare


def espada(outdir, *args):
    """O filme da espada, em fotogramas: `espada <pasta> [de] [passo]` (para partir o trabalho por vários processos)."""
    out = cena.folder(outdir)
    objs, arm, mats = cena.scene(sys.modules[__name__])
    cam = br.stage(720, 960, 12)
    bpy.context.scene.render.use_persistent_data = True
    first, step = int(args[0]) if args else 0, int(args[1]) if len(args) > 1 else 1
    for n in range(first, round(END * 24), step):
        s = n / 24
        struck = STRIKE - 0.05 <= s <= STRIKE + 0.25
        for k in range(BLUR if struck else 1):
            path = out / (f"f{n:03d}_{k}.png" if struck else f"f{n:03d}.png")
            if not path.exists():
                film_frame(objs, arm, cam, mats, s + k / BLUR / 24 * 0.8)
                bn.shot(path)


COMMANDS = {"acao": acao, "espada": espada}
ARM_LOOK, ARM_FROM, ARM_FAR = 1.45, (0.92, 0.10, -0.38), 14.0           # o enquadramento de `braco`
ARM_PIECES = ("antebraco", "lua", "lasca", "feixe", "no", "palma", "dedo", "polegar")
CLOSE_UPS = (
    ("cara", (0.0, 2.060, -0.06), (-0.40, 0.06, -0.92), 3.00), ("frente", (0.0, 2.060, -0.06), (0.0, 0.0, -1.0), 3.00),
    ("peito", (0.0, 1.560, 0.0), (-0.24, 0.10, -0.96), 3.00), ("ancas", (0.0, 1.150, 0.0), (-0.52, 0.06, -0.84), 2.60), ("costas", (0.0, 1.500, 0.10), (0.36, 0.20, 0.90), 4.40),
    ("ombro", (-0.400, 1.680, 0.0), (-0.76, 0.22, -0.60), 2.60), ("garra", (-0.440, 1.360, -0.300), (-0.60, 0.34, -0.72), 2.20), ("maod", (0.470, 1.050, 0.0), (0.80, 0.10, -0.60), 3.00),
    ("perna", (-0.160, 0.480, 0.0), (-0.62, 0.10, -0.78), 3.80), ("pes", (0.0, 0.120, -0.06), (-0.40, 0.30, -0.86), 2.60),
)

if __name__ == "__main__":
    cena.run(sys.modules[__name__])
