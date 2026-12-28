"""REI DOS MARES: a transformação do GANCHO na LUTA, sobre o corpo do GANCHO novo (gancho_novo.py).

    python3 tools/blender/gancho_mares.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

Não é o GANCHO NEGRO (esse é o corrompido). O GANCHO tinha tudo para ser capitão, só lhe faltava o barco: aqui o mar dá-lho,
e o barco é ele. Azul do mar alto, pérola, ouro e coral. Pirata dos pés à cabeça, mais alto (as pernas e o tronco crescem) e de ar sério.

- na cabeça, o lenço de coral e o chapéu de capitão, com a caveira e os tridentes, três plumas e, a sair-lhe do alto, a coroa de rei;
- a sobrancelha carregada, o bigode em onda, a barba em tranças de corda e um cachimbo que deita bolhas;
- o braço esquerdo acaba num gancho de ouro e a perna esquerda é de pau, torneada, com ponteira de ouro;
- no ombro, o papagaio, vivo e às cores; na aba do chapéu, um caranguejo que veio também;
- nas costas abrem-se-lhe duas velas em leque, com varas de ouro, e atrás da cabeça roda o leme, agora grande;
- a barriga deixou de ser um barril: é um aquário, e os peixes dão a volta por baixo da casaca;
- nos ombros, duas vieiras com a sua pérola e as franjas de ouro das dragonas;
- as abas da casaca acabam em onda, com a espuma; e a coroa da âncora é um tridente.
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
from bigorna_novo import Through, mtube  # noqa: E402
from bit_novo import S, T, ball, dome, hose, mirror, rod  # noqa: E402
from broto_novo import lerp, on_body, ring_tube, shell, skin, solid, stem  # noqa: E402
from faisca_novo import gem  # noqa: E402
from gancho_novo import ARM_PIECES, CLOSE_UPS, COAT, EYE, HOOD, ID, KEG, LOOK, SHOW, arm_motion, limb, open_deg  # noqa: E402,F401
from mech_kit import at, frame, lathe, mring, sub  # noqa: E402

NAME = "REI_DOS_MARES"
HEIGHT = 2.02
PALETTE = {
    "shell": "1c5fdc", "trim": "f4f8ff", "dark": "0d2350", "metal": "ffcb52", "rubber": "0a1836", "screen": "03101f",
    "glow": "8df3ff", "team": "12c2cc", "hazard": "ff6e5e", "label": "9feaf0", "rust": "a4602c",
}
FINISH = {"metal": (0.22, 0.95), "shell": (0.36, 0.05), "trim": (0.30, 0.0), "label": (0.40, 0.0), "rust": (0.45, 0.0), "dark": (0.5, 0.1), "hazard": (0.42, 0.0), "team": (0.25, 0.1)}
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))
Dyed = cor.Dyed


def finish(mats):
    """Nos renders: luz de água-marinha."""
    bsdf = mats["glow"].node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.20, 0.90, 1.0, 1)
    bsdf.inputs["Emission Color"].default_value = (0.22, 0.88, 1.0, 1)
    bsdf.inputs["Emission Strength"].default_value = 1.4


# ======================================================================================
# Mais alto: o mesmo corpo, com as pernas e o tronco mais compridos
# ======================================================================================
OLD = {n: getattr(base, n) for n in ("HIP", "KNEE", "ANKLE", "SHOULDER", "ELBOW", "WRIST", "LEG", "TOP_Y", "BASE", "G", "SOLE_V", "TOE_HINGE")}
HIP0, TOP0, TOP1 = OLD["HIP"].y, OLD["TOP_Y"], 1.3850
TALL, WIDE, FOOT = 1.145, 1.05, 1.08                    # quanto o tronco cresce em altura e em largura, e o pé
WAIST = 0.7150
RISE = lambda v: Vector((v[0] * WIDE, WAIST + (v[1] - HIP0) * TALL, v[2] * WIDE))       # para onde vai um ponto do tronco
REACH = 1.20                                            # o braço de cima, que tem de acompanhar
_sh = RISE(OLD["SHOULDER"]) + Vector((0.0040, 0, 0))
_el = _sh + (OLD["ELBOW"] - OLD["SHOULDER"]) * REACH
BONES = {"HIP": Vector((0.1323, WAIST, 0.008)), "KNEE": Vector((0.1340, 0.4120, -0.016)), "ANKLE": Vector((0.1360, 0.1210, 0.022)),
         "SHOULDER": _sh, "ELBOW": _el, "WRIST": _el + OLD["WRIST"] - OLD["ELBOW"], "TOP_Y": TOP1, "BASE": T(0, WAIST - 0.7720, 0),
         "HEAD": T(0, TOP1, -0.006) @ Matrix.Scale(1.06, 4) @ T(0, -1.3960, 0.006), "TOE_HINGE": tuple(v * FOOT for v in OLD["TOE_HINGE"]),
         "STRAIGHT": (0.3020, 0.2920), "ELBOW_AT": tuple(_el + Vector((0, 0.002, -0.002))), "WAIST_AT": tuple(RISE((0, 0.770, 0.004)))}
BONES["LEG"] = {"hip": BONES["HIP"], "knee": BONES["KNEE"], "ankle": BONES["ANKLE"], "toe_out": base.TOE_OUT}


HIP, KNEE, ANKLE, SHOULDER, ELBOW, WRIST, HEAD, TOP_Y = (BONES[n] for n in ("HIP", "KNEE", "ANKLE", "SHOULDER", "ELBOW", "WRIST", "HEAD", "TOP_Y"))


class Grow:
    """Uma peça que cresce ao longo de Y, do referencial `a` para o `b`: o que é comprido estica (`k`), o que é pequeno (rodas, fivelas,
    botões) só muda de sítio, para ficar redondo. `w` é o tamanho de tudo."""

    def __init__(self, p, a, b, k, w=1.0, small=0.070):
        self.p, self.a, self.b, self.k, self.w, self.small = p, a.inverted(), b, k, w, small

    def add(self, role, bm, matrix):
        m = self.a @ matrix
        ys = [(m @ v.co).y for v in bm.verts]
        lo, hi = min(ys), max(ys)
        if hi - lo < self.small:
            how = T(0, (lo + hi) / 2 * (self.k - self.w), 0) @ Matrix.Scale(self.w, 4)
        else:
            how = Matrix.Diagonal((self.w, self.k, self.w, 1.0))
        self.p.add(role, bm, self.b @ how @ m)


def as_was(fn, frames):
    """`fn` desenha com as medidas de sempre; `frames(*argumentos)` diz o referencial de antes, o de agora, quanto estica e quanto engorda."""
    def build(p, *args, **kw):
        a, b, k, w = frames(*args)
        with cor.dressed(base, OLD):
            fn(Grow(p, a, b, k, w), *args, **kw)
    return build


def limb_frames(a, b, w):
    def frames(side):
        A, B = getattr(base, a), getattr(base, b)
        return limb(OLD[a], OLD[b], side), limb(A, B, side), (A - B).length / (OLD[a] - OLD[b]).length, w
    return frames


TRUNK = lambda *_a: (T(0, HIP0, 0), T(0, WAIST, 0), TALL, WIDE)
LOW = lambda *_a: (T(0, 0.7720, 0), T(0, 0.7720, 0), TALL, WIDE)
FEET = lambda side: (bn.foot_frame(side, OLD["LEG"]), bn.foot_frame(side, base.LEG), FOOT, FOOT)
CAPS = lambda side: (T(*mirror(OLD["SHOULDER"], side)), T(*mirror(base.SHOULDER, side)), WIDE, WIDE)


def noise(*seed):
    """Um acaso que é sempre o mesmo, de 0 a 1."""
    a = 0.0
    for k, s in enumerate(seed):
        a += (s + 1.7) * (12.9898 + 65.233 * k)
    return math.sin(a) * 43758.5453 % 1.0


def turned(v, deg, axis):
    return Matrix.Rotation(math.radians(deg), 3, axis) @ v


# ======================================================================================
# Os motivos: o coral, a pérola, a vieira e a espuma
# ======================================================================================
def coral(p, root, way, size, seed, depth=2, r_=0.105, out=Z):
    """Um ramo de coral: troncos que se partem em dois ou três, cada vez mais finos, de pontas claras."""
    d, pts = Vector(way).normalized(), [Vector(root)]
    for k in range(3):
        d = turned(d, 16.0 * (noise(seed, k) - 0.5), out)
        pts.append(pts[-1] + d * (size / 3))
    r0 = size * r_
    if depth == 0:
        stem(p, "hazard", pts, r0, r0 * 0.80, 7)
        ball(p, "trim", pts[-1], r0 * 1.02, 8)
        return
    stem(p, "hazard", pts, r0, r0 * 0.74, 9)
    ball(p, "hazard", pts[-1], r0 * 0.78, 8)
    for k in range(3):
        turn = (-40.0, 34.0, -4.0)[k] + 18.0 * (noise(seed, k, 5) - 0.5)
        coral(p, pts[(2, 3, 3)[k]], turned(turned(d, turn, out), 26.0 * (noise(seed, k, 9) - 0.5), d.cross(out)), size * (0.52, 0.56, 0.60)[k], seed * 3 + k + 1, depth - 1, r_ * 1.04, out)


def pearl(p, c, r_, cup="metal"):
    ball(p, "trim", c, r_, 14)
    if cup:
        mring(p, cup, frame(c, Y), r_ * 0.98, r_ * 0.20, 18, 6)


def scallop(p, m, r_, role="trim", edge="hazard", ribs=9, spread=78.0):
    """Uma vieira: o leque canelado (`m`: Y para onde abre, Z para fora), com a beira de coral e as duas orelhas na charneira."""
    def f(u, v, lift=0.0):
        a = math.radians(spread * (2 * u - 1))
        rib = math.cos(math.tau * ribs * (u - 0.5))
        t = lerp(0.06, 1.0 + 0.035 * rib, v)
        high = 0.34 * math.sin(math.pi * min(1.0, 0.10 + 0.80 * v)) + 0.030 * rib * v
        return Vector((r_ * t * math.sin(a), r_ * t * math.cos(a), r_ * high + lift))
    skin(p, role, m, f, (0, 0, -1.0), r_ * 0.050, r_ * 0.016, ribs * 6, 9)
    hose(p, [(m @ Vector((*f(k / (ribs * 6), 1.0), 1))).to_3d() for k in range(ribs * 6 + 1)], r_ * 0.036, edge, 7)
    for k in range(1, ribs):
        u = (k + 0.0) / ribs + 0.5 / ribs - 0.5 / ribs
        hose(p, [(m @ Vector((*f(u, v, 0.0), 1))).to_3d() for v in (0.16, 0.40, 0.66, 0.92)], r_ * 0.014, edge, 5)
    for s in (-1, 1):
        gem(p, role, m, [(0, r_ * 0.12, 0), (0, -r_ * 0.10, 0), (s * r_ * 0.34, -r_ * 0.02, 0), (s * r_ * 0.30, r_ * 0.16, r_ * 0.05), (0, 0, r_ * 0.12)], 0.0)


def foam(p, pts, r0, r1, seed):
    """A espuma: bolas de vários tamanhos ao longo de uma linha."""
    for k, q in enumerate(pts):
        r_ = lerp(r0, r1, noise(seed, k))
        ball(p, "trim", Vector(q) + Vector((noise(seed, k, 1) - 0.5, noise(seed, k, 2) - 0.5, noise(seed, k, 3) - 0.5)) * r_ * 0.9, r_, 9)


# ======================================================================================
# Cabeça (nas medidas do desenho dela): o chapéu de capitão, a coroa, as plumas, o bigode, a barba e o cachimbo
# ======================================================================================
BRIM = 1.5960                       # onde assenta o chapéu, à frente
CROWN = Vector((0, 1.7560, 0.0060))


def prong(p, m, long, r_):
    """Um dente do tridente: haste de ouro e ponta com barbela (`m`: Y para a ponta)."""
    stem(p, "metal", [at(m, 0, long * k / 3, 0) for k in range(4)], r_, r_ * 0.72, 9)
    gem(p, "metal", m, [(0, long * 1.42, 0), (r_ * 2.3, long * 0.96, 0), (-r_ * 2.3, long * 0.96, 0), (0, long * 1.02, r_ * 1.0), (0, long * 1.02, -r_ * 1.0), (0, long * 0.88, 0)], 0.0)


def trident(p, m, size, shaft=0.0):
    """Um tridente pequeno: os dois braços em U e o dente do meio (`m`: Y para cima, Z para fora)."""
    for s in (-1, 1):
        stem(p, "metal", [at(m, 0, 0, 0), at(m, s * size * 0.24, size * 0.03, 0), at(m, s * size * 0.38, size * 0.18, 0), at(m, s * size * 0.39, size * 0.36, 0)], size * 0.050, size * 0.044, 9)
        prong(p, sub(m, s * size * 0.39, size * 0.34, 0), size * 0.22, size * 0.040)
    prong(p, m, size * 0.62, size * 0.046)
    if shaft:
        rod(p, "metal", at(m, 0, 0, 0), at(m, 0, -shaft, 0), size * 0.046, 9)
    ball(p, "glow", at(m, 0, 0, size * 0.05), size * 0.075, 12)


def flap(front, q, v):
    """Uma aba do chapéu: `q` de ponta a ponta (-1 a 1), `v` da base (0) à beira (1). A da frente é a alta; as pontas sobem de lado."""
    a = q * math.pi / 2
    way = -1.0 if front else 1.0
    out = 0.2280 + 0.0750 * abs(q) ** 5 + 0.0260 * v * (1 - q * q)
    deep = (0.2300 if front else 0.2120) + (0.0260 if front else 0.0400) * v * (1 - q * q)
    high = ((0.2200 if front else 0.1700) * (1 - abs(q) ** 2.3) + 0.0340) * v
    low = BRIM - 0.0160 * (1 - math.cos(a)) if front else BRIM - 0.0160 - 0.0140 * math.cos(a)
    return Vector((out * math.sin(a), low + high + 0.0560 * abs(q) ** 4, way * deep * math.cos(a)))


def hat(p):
    """O chapéu: a copa, a aba da frente (alta, com a caveira) e a de trás, debruadas a pérola e ouro."""
    lathe(p, "shell", frame(Vector((0, 1.5700, 0.0040)), Y), [(0.1600, 0.0), (0.1640, 0.0500), (0.1560, 0.1200), (0.1360, 0.1740), (0.0900, 0.2060), (0.0, 0.2140)], 44)
    middle = Vector((0, 1.66, 0))
    for front in (True, False):
        for a, b, role in ((0.0, 0.84, "shell"), (0.84, 1.0, "dark")):
            skin(p, role, ID, lambda u, v, a=a, b=b: flap(front, 2 * u - 1, lerp(a, b, v)), middle, 0.0090, 0.0020, 44, 7 if a == 0 else 2)
        edge = [flap(front, -1 + 2 * k / 44, 1.0) for k in range(45)]
        hose(p, edge, 0.0125, "trim", 9)
        hose(p, [flap(front, -0.97 + 1.94 * k / 40, 0.84) for k in range(41)], 0.0056, "metal", 7)
        # Por baixo: da copa à base da aba.
        skin(p, "dark", ID, lambda u, v: (lambda e: Vector((lerp(0.150 * math.sin((2 * u - 1) * math.pi / 2), e.x, v), lerp(1.5900, e.y, v), lerp((-0.150 if front else 0.150) * math.cos((2 * u - 1) * math.pi / 2), e.z, v))))(flap(front, 2 * u - 1, 0.0)),
             Vector((0, 1.80, 0)), 0.0060, 0.0010, 40, 3)
    for s in (-1, 1):
        ball(p, "metal", flap(True, s, 0.6), 0.0230, 14)
        stem(p, "hazard", [flap(True, s, 0.3) + Vector((s * 0.004, -0.0200 - 0.0200 * k, 0)) for k in range(3)], 0.0100, 0.0150, 9)
    # A caveira com os dois tridentes cruzados por trás.
    q = flap(True, 0.0, 0.56)
    n = Vector((0, 0.10, -1)).normalized()
    m = facing(q + n * 0.0100, n)
    for s in (-1, 1):
        trident(p, m @ Matrix.Rotation(math.radians(s * 52), 4, "Z") @ T(0, 0.0780, 0.0010), 0.0900, 0.1800)
    cor.skull(p, sub(m, 0, 0.0040, 0.0120), 0.1420, "trim", "dark", 0.0100)
    # A coroa de rei, a sair do alto.
    c = frame(CROWN, Y)
    lathe(p, "metal", c, [(0.1240, -0.0200), (0.1400, -0.0220), (0.1450, -0.0120), (0.1430, 0.0080), (0.1340, 0.0120), (0.1240, 0.0080)], 48)
    mring(p, "team", sub(c, 0, -0.0060, 0), 0.1445, 0.0040, 48, 6)
    for k in range(8):
        a = math.tau * k / 8
        d = Vector((math.sin(a), 0, -math.cos(a)))
        q = CROWN + d * 0.1360 + Y * 0.0060
        if k == 0:
            trident(p, facing(q, Vector((0, 0.04, -1))), 0.1500)
            continue
        big = k % 2 == 0
        m = frame(q, Vector((d.x * 0.16, 1.0, d.z * 0.16)), d)
        gem(p, "metal", m, [(-0.0260, 0, 0), (0.0260, 0, 0), (0.0100, 0.0420, 0), (-0.0100, 0.0420, 0), (0, 0.0900 if big else 0.0560, 0), (0, 0.0200, 0.0080), (0, 0.0200, -0.0080)], 0.0)
        ball(p, "trim" if big else "hazard", at(m, 0, 0.0980 if big else 0.0620, 0), 0.0150 if big else 0.0110, 12)


def face_hair(p):
    """A sobrancelha carregada, o bigode em onda e a barba em tranças de corda, com anéis de ouro."""
    stem(p, "trim", [Vector(v) for v in ((-0.0980, 1.5900, -0.2140), (-0.0560, 1.5830, -0.2440), (0.0, 1.5620, -0.2560), (0.0560, 1.5830, -0.2440), (0.0980, 1.5900, -0.2140))], 0.0150, 0.0150, 11)
    for s in (-1, 1):
        ball(p, "trim", Vector((s * 0.0980, 1.5900, -0.2140)), 0.0150, 10)
        for lift, r_ in ((0.0, 0.0210), (-0.0170, 0.0150)):
            stem(p, "trim", [Vector((s * x, y + lift, z)) for x, y, z in ((0.0, 1.4080, -0.2280), (0.0440, 1.3990, -0.2360), (0.0920, 1.4040, -0.2260), (0.1340, 1.4320, -0.2020), (0.1480, 1.4660, -0.1880), (0.1340, 1.4840, -0.1900), (0.1220, 1.4720, -0.1950))[:7 if lift == 0 else 4]],
                 r_, 0.0050, 11)
    ball(p, "trim", Vector((0, 1.4080, -0.2300)), 0.0220, 12)
    for k, (x, long) in enumerate(((-0.0720, 0.0760), (-0.0370, 0.1080), (0.0, 0.1380), (0.0370, 0.1080), (0.0720, 0.0760))):
        root = Vector((x, 1.3960, -0.2180 + 0.9 * x * x * 6))
        way = lambda t: root + Vector((x * 0.10 * t, -long * t, -0.0340 * math.sin(math.pi * 0.5 * t)))
        for w in range(2):
            hose(p, [way(j / 16) + Vector((math.cos(math.pi * (j * 0.42 + w)), 0, math.sin(math.pi * (j * 0.42 + w)))) * 0.0072 * (1 - 0.35 * j / 16) for j in range(17)], 0.0098, "trim", 7)
        mring(p, "metal", frame(way(1.0), Y), 0.0110, 0.0056, 16, 7)
        ball(p, "team" if k % 2 else "hazard", way(1.0) - Y * 0.0130, 0.0100, 10)


def pipe(p):
    """O cachimbo: em vez de fumo, bolhas."""
    q = [Vector(v) for v in ((-0.0340, 1.3930, -0.2420), (-0.0620, 1.3800, -0.2860), (-0.0820, 1.3640, -0.3240), (-0.0900, 1.3560, -0.3460))]
    stem(p, "dark", q, 0.0066, 0.0100, 9)
    lathe(p, "rust", frame(q[-1] - Y * 0.0120, Y), [(0.0, -0.0040), (0.0160, 0.0), (0.0230, 0.0160), (0.0220, 0.0460), (0.0160, 0.0480), (0.0150, 0.0240), (0.0, 0.0220)], 18)
    mring(p, "metal", frame(q[-1] + Y * 0.0330, Y), 0.0205, 0.0042, 18, 7)
    mring(p, "metal", frame(q[1], q[2] - q[0]), 0.0084, 0.0034, 12, 6)
    for x, y, z, r_ in ((0.0, 0.0580, 0.0, 0.0120), (0.0100, 0.0840, 0.0060, 0.0086), (-0.0060, 0.1080, 0.0020, 0.0110), (0.0080, 0.1360, 0.0080, 0.0064)):
        ball(p, "glow", q[-1] + Vector((x, y, z)), r_, 10)


def scarf(p):
    """As pontas do lenço, atadas atrás."""
    knot = HOOD.point(90, 1.4700, 0.0100)
    ball(p, "hazard", knot, 0.0260, 14)
    for s, long in ((-1, 0.1500), (1, 0.1150)):
        f = lambda u, v: knot + Vector((s * (0.0140 + 0.0700 * v) + (2 * u - 1) * (0.0140 + 0.0200 * v), -long * v, 0.0100 + 0.0460 * v + 0.0100 * math.sin(6 * v)))
        skin(p, "hazard", ID, f, (0, 0, 1), 0.0060, 0.0014, 4, 9)


def on_head(p):
    hat(p)
    face_hair(p)
    pipe(p)
    scarf(p)
    crab(p, flap(True, -0.62, 1.0) + Vector((0, 0.0200, 0.0040)))


def head(old):
    def build(p, face_role="face"):
        old(Dyed(p, trim="hazard", hazard="metal"), face_role)              # o gorro é agora um lenço de coral
        on_head(p)
    return build


PLUMES = (((0.1180, 1.7300, 0.0700), (0.2020, 1.8700, 0.1100), (0.2500, 1.9900, 0.2200), (0.2180, 2.0100, 0.3500), "trim", 0.0600),
          ((0.1280, 1.7200, 0.0860), (0.2420, 1.8000, 0.1440), (0.3240, 1.8800, 0.2600), (0.3240, 1.8500, 0.3900), "hazard", 0.0560),
          ((0.1160, 1.7100, 0.1020), (0.2160, 1.7300, 0.2100), (0.2860, 1.7500, 0.3300), (0.2860, 1.6900, 0.4360), "team", 0.0520))


def plume(p):
    """As três plumas do chapéu, viradas para trás, com a haste de ouro."""
    for a, b, c, d, role, wide in PLUMES:
        pts = [Vector(q) for q in (a, b, c, d)]
        ext = [2 * pts[0] - pts[1]] + pts + [2 * pts[-1] - pts[-2]]

        def path(t):
            k = min(int(t * 3), 2)
            return bn._catmull(ext[k], ext[k + 1], ext[k + 2], ext[k + 3], t * 3 - k)
        up = Vector((0.75, 0.66, 0.0)).normalized()

        def vane(u, v):
            q = path(0.10 + 0.90 * v)
            way = (path(min(0.12 + 0.90 * v, 1.0)) - path(0.06 + 0.90 * v)).normalized()
            across = way.cross(up).normalized()
            x = 2 * u - 1
            w = wide * math.sin(math.pi * min(1.0, 0.10 + 0.88 * v)) ** 0.62 * (1 - 0.13 * abs(math.sin(v * 26.0)))
            return q + across * (x * w) - up * (0.42 * w * x * x) - way * (0.45 * w * abs(x))
        skin(p, role, ID, vane, tuple(up), 0.0040, 0.0010, 8, 26)
        hose(p, [path(k / 12) + up * 0.0030 for k in range(13)], 0.0050, "metal", 6)


# ======================================================================================
# A barriga: o aquário
# ======================================================================================
def belly(p):
    """A água, com a areia, o coral pequeno e as bolhas, entre os arcos de ouro; em cima, a camisola de marinheiro."""
    solid(p, "dark", ID, KEG, lift=-0.0040, nu=44, nv=14)
    for y0, y1, role in ((0.7860, 0.8420, "shell"), (0.8440, 0.9260, "team"), (0.9280, 1.0060, "shell")):      # as três águas
        wave = lambda d, y=y1: y + 0.0060 * math.sin(math.radians(d * 7.0 + y * 900.0))
        low = lambda d, y=y0: y + (0.0060 * math.sin(math.radians(d * 7.0 + (y - 0.002) * 900.0)) if y > 0.80 else 0.0)
        shell(p, role, ID, KEG, (-164, -16), (low, wave), 0.0, 0.0070, 0.0010, 44, 4)
    for y, h in ((0.7920, 0.020), (1.0120, 0.017)):
        shell(p, "metal", ID, KEG, (-168, -12), (y - h / 2, y + h / 2), 0.0110, 0.0100, 0.0030, 34, 1)
    for d in (-148, -32):
        q, n = on_body(ID, KEG, d, 0.9020, 0.0100)
        stem(p, "metal", [KEG.point(d, y, 0.0110) for y in (0.8000, 0.8500, 0.9020, 0.9560, 1.0080)], 0.0085, 0.0085, 8)
    foam(p, [KEG.point(d, 0.8080 + 0.004 * math.sin(d), 0.0060) for d in range(-142, -37, 9)], 0.0080, 0.0130, 3)
    for k, (d, y, r_) in enumerate(((-118, 0.8500, 0.0080), (-114, 0.8800, 0.0060), (-119, 0.9080, 0.0092), (-113, 0.9420, 0.0068), (-117, 0.9720, 0.0052), (-62, 0.8700, 0.0070), (-66, 0.9000, 0.0050), (-61, 0.9340, 0.0084), (-65, 0.9680, 0.0058))):
        ball(p, "glow", KEG.point(d, y, 0.0090), r_, 9)
    for s, d in ((1, -48), (-1, -132)):
        q, n = on_body(ID, KEG, d, 0.8160, 0.0060)
        coral(p, q, (n * 0.35 + Y).normalized(), 0.0560, 31 + s, 1, 0.090, n)
    hem = lambda d: 1.0360 + 0.0060 * math.sin(math.radians(d * 5.0))
    shell(p, "trim", ID, KEG, (-158, -22), (hem, 1.1620), 0.0080, 0.0080, 0.0030, 34, 7)
    for y in (1.0640, 1.1000, 1.1360):
        shell(p, "shell", ID, KEG, (-158, -22), (lambda d, y=y: y - 0.0070, lambda d, y=y: y + 0.0070), 0.0096, 0.0030, 0.0008, 34, 1)


TANK = RISE((0, 0.9000, -0.0480))                   # o eixo à volta do qual nadam
SHOAL = ((0.8640, 0.2080, 0.0340, -1, 0.4), (0.9080, 0.2050, 0.0270, 1, 2.7), (0.9620, 0.1980, 0.0230, -1, 4.4))        # altura, raio, tamanho, sentido, onde começa


def fish(p, k):
    """Um peixe a meio da sua volta."""
    y, far, size, way, start = SHOAL[k]
    a = start
    c = TANK + Vector((far * WIDE * math.sin(a), (y - 0.9000) * TALL, -far * WIDE * math.cos(a)))
    size = size * 1.10
    out = Vector((math.sin(a), 0, -math.cos(a)))
    ahead = Vector((math.cos(a), 0, math.sin(a))) * way
    m = Matrix((ahead, Y, ahead.cross(Y))).transposed().to_4x4()
    m.translation = c
    role = ("hazard", "metal", "trim")[k]
    s = 1.0 if out.dot(ahead.cross(Y)) > 0 else -1.0
    gem(p, role, m, [(size, 0, 0), (size * 0.40, size * 0.52, 0), (-size * 0.50, size * 0.30, 0), (-size * 0.92, 0, 0), (-size * 0.50, -size * 0.30, 0), (size * 0.40, -size * 0.50, 0),
                     (size * 0.20, 0, size * 0.30), (size * 0.20, 0, -size * 0.30)], 0.0)
    gem(p, "trim" if k == 0 else role, m, [(-size * 0.80, 0, 0), (-size * 1.62, size * 0.56, 0), (-size * 1.34, 0, 0), (-size * 1.62, -size * 0.56, 0), (-size * 1.2, 0, size * 0.09), (-size * 1.2, 0, -size * 0.09)], 0.0)
    gem(p, "trim" if k == 0 else "hazard", m, [(size * 0.42, size * 0.44, 0), (-size * 0.06, size * 0.92, 0), (-size * 0.44, size * 0.28, 0), (0, size * 0.42, size * 0.07), (0, size * 0.42, -size * 0.07)], 0.0)
    ball(p, "rubber", at(m, size * 0.52, size * 0.10, s * size * 0.20), size * 0.12, 8)


# ======================================================================================
# Costas: o mastro, a roda do leme e as velas
# ======================================================================================
WHEEL = Vector((0, 1.5000, 0.3250))
WHEEL_R = 0.2900


def helm(p):
    """A roda do leme de ouro: dois aros, oito raios de coral e uma pérola em cada punho."""
    m = frame(WHEEL, Z)
    around = lambda r_, h, n: [at(m, r_ * math.cos(a), h, r_ * math.sin(a)) for a in (math.tau * k / n for k in range(n))]
    ring_tube(p, "metal", around(WHEEL_R, 0.0, 60), 0.0190, 10)
    ring_tube(p, "team", around(WHEEL_R, -0.0120, 60), 0.0100, 7)
    ring_tube(p, "metal", around(WHEEL_R * 0.60, 0.0, 44), 0.0100, 8)
    ring_tube(p, "glow", around(WHEEL_R * 0.80, 0.0, 52), 0.0046, 6)
    for k in range(8):
        a = math.tau * (k + 0.5) / 8
        d = m.to_3x3() @ Vector((math.cos(a), 0, math.sin(a)))
        rod(p, "rust", WHEEL + d * 0.040, WHEEL + d * WHEEL_R, 0.0125, 10)
        stem(p, "rust", [WHEEL + d * (WHEEL_R + r_) for r_ in (0.012, 0.036, 0.066, 0.094)], 0.0120, 0.0165, 10)
        for r_ in (0.030, 0.082):
            mring(p, "metal", frame(WHEEL + d * (WHEEL_R + r_), d), 0.0150, 0.0040, 16, 6)
        ball(p, "trim", WHEEL + d * (WHEEL_R + 0.112), 0.0240, 14)
    for s in (-1, 1):
        dome(p, "metal", frame(WHEEL + Z * (s * 0.012), Z * s), 0.0560, 0.0340, 26)
        ball(p, "glow", WHEEL + Z * (s * 0.046), 0.0180, 14)


def back(p):
    """O mastro que segura as velas e a roda, com a verga de ouro e a lanterna."""
    foot_, top = RISE((0, 0.7900, 0.1960)), RISE((0, 1.0900, 0.2500))
    stem(p, "rust", [foot_, foot_.lerp(top, 0.5) + Z * 0.012, top, WHEEL - Z * 0.0300], 0.0280, 0.0210, 14)
    for t in (0.18, 0.62):
        mring(p, "metal", frame(foot_.lerp(top, t) + Z * 0.008, top - foot_), 0.0270, 0.0056, 22, 7)
    for s in (-1, 1):
        q, n = on_body(ID, COAT, 90 - s * 34, 1.0600, 0.0040)
        q = RISE(q)
        rod(p, "metal", q - n * 0.010, ROOT(s) - Z * 0.010, 0.0120, 14)
        scallop(p, frame(ROOT(s) + Z * 0.0260, Vector((s * 0.9, 0.55, 0)), Z), 0.0800, "trim", "metal", 7, 84.0)
    base.lantern(p, ROOT(-1) + Vector((-0.0500, -0.0500, 0.0100)))


def ROOT(s):
    """Onde se junta o leque de uma vela."""
    return RISE((s * 0.1290, 1.0560, 0.2440))


RIBS = ((82.0, 0.680), (60.0, 0.810), (37.0, 0.820), (14.0, 0.690), (-10.0, 0.510), (-32.0, 0.340))       # grau (0 = para fora, 90 = para cima) e comprimento
BACK = 24.0                                                 # graus a que a vela foge para trás


def rib(k, t, s):
    """O ponto `t` (0 a 1) da vara `k`: verga um pouco, como se o vento a puxasse."""
    i = min(int(k), len(RIBS) - 2)
    f = k - i
    deg, long = lerp(RIBS[i][0], RIBS[i + 1][0], f), lerp(RIBS[i][1], RIBS[i + 1][1], f)
    a = math.radians(deg - 9.0 * t * t)
    x, y = math.cos(a) * long * t, math.sin(a) * long * t
    b = math.radians(BACK)
    belly_ = 0.085 * math.sin(math.pi * f) * math.sin(math.pi * min(1.0, t * 0.92)) ** 0.8               # o pano enche entre as varas
    z = x * math.sin(b) + 0.120 * t * t - belly_
    return ROOT(s) + Vector((s * x * math.cos(b), y, z))


def sail(p, s):
    """Uma vela em leque: varas de ouro, pano às faixas (azul, pérola, água) e a beira recortada."""
    n = len(RIBS)
    for k in range(n - 1):
        def cloth(u, v, k=k, a=0.0, b=1.0):
            edge = 1.0 - 0.115 * math.sin(math.pi * u)
            return rib(k + u, lerp(a, b, v) * edge, s)
        for a, b, role in ((0.10, 0.34, "shell"), (0.34, 0.44, "metal"), (0.44, 0.80, "trim"), (0.80, 0.90, "shell"), (0.90, 1.0, "label")):
            skin(p, role, ID, lambda u, v, a=a, b=b, k=k: cloth(u, v, k, a, b), (0, 0, -1), 0.0050, 0.0006, 9, 2 if b - a < 0.2 else 4)
        hose(p, [cloth(j / 9, 1.0, k) for j in range(10)], 0.0060, "glow", 6)
    for k in range(n):
        pts = [rib(k, t, s) + Z * 0.0020 for t in (0.04, 0.28, 0.52, 0.76, 1.0)]
        stem(p, "metal", pts, 0.0130, 0.0066, 9)
        d = (pts[-1] - pts[-2]).normalized()
        gem(p, "metal", frame(pts[-1], d), [(0, 0.0560, 0), (0.0130, 0.0060, 0), (-0.0130, 0.0060, 0), (0, 0.0060, 0.0130), (0, 0.0060, -0.0130), (0, -0.0120, 0)], 0.0)


# ---- as abas em onda ----
TAIL = ((0.0880, 0.7000, 0.1900, 0.0760), (0.1080, 0.5600, 0.2320, 0.0900), (0.1360, 0.4200, 0.3000, 0.1060), (0.1640, 0.3180, 0.4040, 0.1180), (0.1840, 0.2900, 0.5160, 0.1120), (0.1920, 0.3480, 0.5960, 0.0920),
        (0.1880, 0.4240, 0.5820, 0.0660), (0.1820, 0.4420, 0.5260, 0.0400))


def TAIL_AT(s):
    """Onde a aba se prende à casaca."""
    return RISE((s * 0.0880, 0.7000, 0.1900))


def tail(p, s):
    """Uma aba da casaca: desce, abre e enrola-se na ponta como uma onda, com a espuma na crista."""
    xs = [k / (len(TAIL) - 1) for k in range(len(TAIL))]
    row = lambda t: tuple(base.br._hermite(xs, [r_[k] for r_ in TAIL], t) for k in range(4))

    def f(u, v, a=0.0, b=1.0, lift=0.0):
        x, y, z, w = row(lerp(a, b, v))
        q = 2 * u - 1
        return TAIL_AT(s) + (Vector((s * (x + q * w), y + 0.0100 * math.sin(q * 5.0 + 9.0 * v), z - 0.030 * q * q + lift)) - Vector((s * 0.0880, 0.7000, 0.1900))) * 1.18
    inside = Vector((0, 0.85, 0.54))
    for a, b, role in ((0.0, 0.40, "shell"), (0.40, 0.62, "team"), (0.62, 0.80, "label"), (0.80, 1.0, "trim")):
        skin(p, role, ID, lambda u, v, a=a, b=b: f(u, v, a, b), inside, 0.0080, 0.0016, 10, 8)
    for u in (0.0, 1.0):
        hose(p, [f(u, k / 14) for k in range(12)], 0.0060, "metal", 7)
    foam(p, [f(k / 12, 0.99 - 0.02 * (k % 2)) for k in range(13)], 0.0130, 0.0230, 40 + s)
    foam(p, [f(k / 8, 0.86) for k in range(1, 8)], 0.0080, 0.0140, 50 + s)


# ======================================================================================
# Ombros, punhos, âncora e botas
# ======================================================================================
def cap_frame(side):
    """A vieira do ombro: abre para fora e para cima."""
    c = OLD["SHOULDER"]
    return frame(Vector((side * (c.x - 0.0300), c.y + 0.0300, c.z)), Vector((side * 0.80, 0.72, 0.0)), Vector((side * 0.62, 0.70, -0.10)))


def shoulder(old):
    def build(p, side):
        old(Dyed(p if side > 0 else Through(p, S), team="glow"), 1)              # as duas dragonas direitas: já não é um aprendiz
        m = cap_frame(side)
        n = m.to_3x3() @ Z
        n = n if n.y > 0 else -n
        y = m.to_3x3() @ Y
        q = Matrix((y.cross(n), y, n)).transposed().to_4x4()
        q.translation = m.translation + n * 0.0100
        scallop(p, q, 0.1950, "trim", "hazard", 9, 80.0)
        pearl(p, at(q, 0, 0.0180, 0.0420), 0.0250)
        coral(p, at(q, 0.060 * side, 0.0500, 0.0500), (n * 0.8 + Vector((0, 0.5, 0.6))).normalized(), 0.0900, 60 + side, 1, 0.095, Vector((side * 1.0, 0, 0.2)).normalized())
    return build


def crab(p, q):
    """O caranguejo da aba do chapéu, de tenazes no ar."""
    m = T(*q) @ Matrix.Rotation(math.radians(24), 4, "Y") @ Matrix.Rotation(math.radians(-14), 4, "Z") @ Matrix.Scale(0.82, 4)
    lathe(p, "hazard", m @ Matrix.Diagonal((1.25, 1.0, 0.92, 1.0)), [(0.0, -0.0180), (0.0300, -0.0160), (0.0440, -0.0040), (0.0420, 0.0080), (0.0260, 0.0200), (0.0, 0.0250)], 24)
    for s in (-1, 1):
        stem(p, "trim", [at(m, s * 0.0160, 0.0140, -0.0280), at(m, s * 0.0180, 0.0330, -0.0330)], 0.0036, 0.0030, 7)
        ball(p, "trim", at(m, s * 0.0180, 0.0380, -0.0340), 0.0090, 10)
        ball(p, "rubber", at(m, s * 0.0180, 0.0380, -0.0415), 0.0042, 8)
        stem(p, "hazard", [at(m, s * 0.0440, 0.0040, -0.0180), at(m, s * 0.0720, 0.0120, -0.0260), at(m, s * 0.0780, 0.0420, -0.0280)], 0.0080, 0.0070, 8)
        c = sub(m, s * 0.0780, 0.0560, -0.0280)
        gem(p, "hazard", c, [(-0.0140, -0.0140, 0), (0.0140, -0.0140, 0), (0.0200, 0.0120, 0), (0.0120, 0.0420, 0), (0.0030, 0.0160, 0), (0, 0, 0.0110), (0, 0, -0.0110)], 0.0)
        gem(p, "trim", c, [(-0.0140, -0.0120, 0), (-0.0200, 0.0100, 0), (-0.0110, 0.0340, 0), (-0.0040, 0.0080, 0), (-0.0100, 0.0040, 0.0070), (-0.0100, 0.0040, -0.0070)], 0.0)
        for k in range(3):
            z = -0.0060 + 0.0160 * k
            stem(p, "hazard", [at(m, s * 0.0460, -0.0040, z), at(m, s * 0.0720, 0.0040, z + 0.006), at(m, s * 0.0860, -0.0260, z + 0.010)], 0.0050, 0.0026, 6)


PARROT = Vector((-0.3250, 1.3760, -0.0100))


def feather(p, role, m, root, way, long, wide, up):
    """Uma pena: uma lâmina comprida de ponta redonda, um pouco arqueada."""
    way, up = Vector(way).normalized(), Vector(up).normalized()
    side = way.cross(up).normalized()

    def f(u, v):
        x = 2 * u - 1
        w = wide * (0.45 + 0.55 * math.sin(math.pi * min(1.0, 0.15 + 0.80 * v))) * math.sqrt(max(0.0, 1 - max(0.0, (v - 0.72) / 0.29) ** 2))
        return Vector(root) + way * (long * v) + side * (w * x) + up * (0.10 * long * math.sin(math.pi * v) - 0.5 * w * x * x)
    skin(p, role, m, f, tuple(up), 0.0040, 0.0010, 4, 7)


def parrot(p):
    """O papagaio do ombro esquerdo, vivo e às cores: olha para onde olha o capitão."""
    m = T(*PARROT) @ Matrix.Rotation(math.radians(14), 4, "Y")
    body = [at(m, *v) for v in ((0, 0.0300, 0.0360), (0, 0.0700, 0.0240), (0, 0.1080, 0.0060), (0, 0.1380, -0.0060))]
    stem(p, "hazard", body, 0.0300, 0.0360, 18, 0.008)
    ball(p, "hazard", body[0], 0.0310, 16)
    ball(p, "hazard", at(m, 0, 0.1660, -0.0140), 0.0400, 22)
    solidly = [at(m, 0, y, z) for y, z in ((0.0600, -0.0060), (0.0900, -0.0220), (0.1160, -0.0280))]
    stem(p, "metal", solidly, 0.0180, 0.0200, 12)                                  # o papo amarelo
    for s in (-1, 1):
        ball(p, "trim", at(m, s * 0.0230, 0.1700, -0.0300), 0.0190, 14)
        ball(p, "rubber", at(m, s * 0.0330, 0.1730, -0.0410), 0.0086, 10)
        rod(p, "dark", at(m, s * 0.0130, 0.1920, -0.0450), at(m, s * 0.0400, 0.1880, -0.0330), 0.0040, 6)          # também de cara séria
    beak = [at(m, *v) for v in ((0, 0.1680, -0.0440), (0, 0.1660, -0.0680), (0, 0.1480, -0.0820), (0, 0.1300, -0.0760))]
    stem(p, "metal", beak, 0.0190, 0.0030, 12)
    stem(p, "dark", [at(m, 0, 0.1500, -0.0480), at(m, 0, 0.1410, -0.0600)], 0.0110, 0.0050, 9)
    for k in range(4):
        feather(p, ("metal", "team", "shell", "hazard")[k], m, (0, 0.1960 - 0.006 * k, -0.0060 + 0.012 * k), (0, 1.0, 0.55 + 0.34 * k), 0.0640 - 0.006 * k, 0.0120, (0, 0.5, -1.0))
    for s in (-1, 1):
        for k, (role, long) in enumerate((("shell", 0.1300), ("team", 0.1080), ("metal", 0.0820))):
            feather(p, role, m, (s * (0.0320 + 0.004 * k), 0.1220 - 0.014 * k, 0.0120), (s * 0.12, -0.80, 0.58 - 0.10 * k), long, 0.0210, (s * 1.0, 0.10, 0.10))
        q = at(m, s * 0.0170, 0.0060, 0.0100)
        rod(p, "metal", at(m, s * 0.0150, 0.0300, 0.0200), q, 0.0058, 8)
        for k in (-1, 0, 1):
            stem(p, "metal", [q, at(m, s * 0.0170 + k * 0.0140, 0.0020, -0.0100), at(m, s * 0.0170 + k * 0.0200, -0.0060, -0.0220)], 0.0044, 0.0022, 6)
    for k, (role, x, long) in enumerate((("hazard", 0.0, 0.2000), ("shell", -0.22, 0.1700), ("shell", 0.22, 0.1700), ("team", -0.42, 0.1300), ("team", 0.42, 0.1300))):
        feather(p, role, m, (x * 0.030, 0.0360, 0.0480), (x, -0.90, 0.52), long, 0.0150, (0, 0.5, 1.0))


def hand(old):
    """A mão esquerda é um gancho de ouro, com o copo e as pérolas; a direita fica como era."""
    def build(model, side, sfx, pose="solta"):
        if side > 0:
            return old(model, side, sfx, pose)
        p = model.part("palma" + sfx, "mao" + sfx)
        H = base.hand_frame(side)
        lathe(p, "dark", H, [(0.0, 0.0300), (0.0260, 0.0300), (0.0300, 0.0040), (0.0, 0.0040)], 24)
        lathe(p, "metal", H, [(0.0300, 0.0140), (0.0480, 0.0100), (0.0520, -0.0060), (0.0480, -0.0260), (0.0330, -0.0480), (0.0180, -0.0580), (0.0, -0.0600)], 32)
        mring(p, "hazard", sub(H, 0, -0.0060, 0), 0.0520, 0.0046, 32, 7)
        for k in range(8):
            a = math.tau * k / 8
            ball(p, "trim", at(H, 0.0480 * math.cos(a), -0.0240, 0.0480 * math.sin(a)), 0.0070, 9)
        # O gancho: desce, dá a volta para o lado da palma e sobe em ponta.
        c, r_ = (-0.0540, -0.1500), 0.0580
        pts = [at(H, 0, y, 0) for y in (-0.0500, -0.0850, -0.1180)]
        pts += [at(H, c[0] + r_ * math.cos(math.radians(d)), c[1] + r_ * math.sin(math.radians(d)), 0) for d in range(0, -216, -24)]
        stem(p, "metal", pts, 0.0165, 0.0030, 14, 0.010)
        mring(p, "metal", sub(H, 0, -0.0640, 0), 0.0190, 0.0060, 20, 7)
        return None
    return build


def peg(p, side):
    """A perna de pau: da rótula para baixo, o copo azul debruado a ouro, a correia, e o toco torneado com a ponteira de ouro."""
    F = limb(base.KNEE, base.ANKLE, side)
    R = F.to_3x3()
    low = -(base.KNEE - base.ANKLE).length - BONES["ANKLE"].y                    # o chão
    mtube(p, "dark", sub(F, 0, 0, 0, rot=(0, 0, 90)), 0.0410, 0.094, 28, bevel=0.005)
    for s in (-1, 1):
        f = frame(at(F, s * 0.0490, 0, 0), R @ (X * s))
        mtube(p, "metal", f, 0.0320, 0.0090, 26, bevel=0.002)
        ball(p, "trim", at(f, 0, 0.0050, 0), 0.0130, 12)
    scallop(p, F @ facing(Vector((0, -0.0150, -0.0480)), Vector((0, 0.12, -1))), 0.0720, "trim", "metal", 7, 76.0)
    lathe(p, "dark", F, [(0.0, -0.0280), (0.0560, -0.0320), (0.0560, -0.0500)], 30)
    lathe(p, "shell", F, [(0.0580, -0.0300), (0.0760, -0.0440), (0.0800, -0.0760), (0.0700, -0.1120), (0.0520, -0.1360), (0.0380, -0.1420), (0.0, -0.1420)], 34)
    for y, r_ in ((-0.0420, 0.0755), (-0.1340, 0.0530)):
        mring(p, "metal", sub(F, 0, y, 0), r_, 0.0072, 34, 8)
    mring(p, "dark", sub(F, 0, -0.0860, 0), 0.0790, 0.0090, 34, 6)
    q = at(F, 0, -0.0860, -0.0850)
    m = facing(q, R @ Vector((0, 0, -1)))
    for s in (-1, 1):
        for dx, dy, w, h in ((s * 0.0140, 0, 0.0060, 0.0340), (0, s * 0.0150, 0.0340, 0.0060)):
            gem(p, "metal", m, [(dx + a * w / 2, dy + b * h / 2, c) for a in (-1, 1) for b in (-1, 1) for c in (-0.004, 0.005)], 0.0012)
    # O toco: torneado como o pé de uma mesa, com anéis de ouro, corda e lapas.
    end = low + 0.0360
    lathe(p, "rust", F, [(0.0, -0.1300), (0.0400, -0.1360), (0.0440, -0.1560), (0.0360, -0.1720), (0.0320, -0.1800), (0.0400, -0.1960), (0.0390, -0.2120), (0.0310, -0.2260), (0.0290, -0.2600), (0.0270, end), (0.0, end)], 24)
    for y, r_ in ((-0.1760, 0.0335), (-0.2300, 0.0315)):
        mring(p, "metal", sub(F, 0, y, 0), r_, 0.0056, 24, 7)
    for k in range(5):
        mring(p, "label", sub(F, 0, -0.2480 - 0.0092 * k, 0), 0.0300, 0.0054, 20, 6)
    lathe(p, "metal", F, [(0.0, end + 0.0200), (0.0310, end + 0.0180), (0.0330, end + 0.0040), (0.0270, low + 0.0140), (0.0300, low + 0.0060), (0.0240, low), (0.0, low)], 24)
    for k, (d, y) in enumerate(((-60, -0.3060), (30, -0.3180), (150, -0.3000))):
        a = math.radians(d)
        ball(p, "trim", at(F, 0.0280 * math.cos(a), y, 0.0280 * math.sin(a)), 0.0074 + 0.0020 * (k % 2), 9)


def shin(old):
    whole = as_was(old, limb_frames("KNEE", "ANKLE", 1.07))
    return lambda p, side: whole(p, side) if side > 0 else peg(p, side)


def toe(old):
    """À perna de pau não faltam dedos: há só um grão, escondido no toco."""
    whole = as_was(old, FEET)
    return lambda p, side: whole(p, side) if side > 0 else ball(p, "rust", at(bn.foot_frame(side, base.LEG), 0, 0, 0), 0.0010, 4)


def cuff_plate(old):
    def build(p, F, a, *more, **kw):
        old(p, F, a, *more, **kw)
        c = math.radians(a)
        q = at(F, (base.COLLAR_R + 0.0160) * math.cos(c), base.COLLAR_V + 0.0080, (base.COLLAR_R + 0.0160) * math.sin(c))
        ball(p, "trim", q, 0.0110, 10)
    return build


def anchor_nose(old):
    """A coroa da âncora é um tridente: cabe na manga, e é por ela que ele espeta."""
    def build(p, F):
        old(p, F)
        m = F @ T(0, base.CROWN_V - 0.0200, 0) @ Matrix.Rotation(math.pi, 4, "X")
        for s in (-1, 1):
            stem(p, "metal", [at(m, s * 0.0160, 0.0, 0), at(m, s * 0.0400, 0.0160, 0), at(m, s * 0.0470, 0.0460, 0)], 0.0090, 0.0076, 9)
            prong(p, sub(m, s * 0.0470, 0.0440, 0), 0.0420, 0.0074)
        prong(p, sub(m, 0, 0.0300, 0), 0.0800, 0.0090)
        ball(p, "glow", at(m, 0, 0.0220, 0), 0.0190, 14)
    return build


def foot(old):
    def build(p, side):
        if side < 0:
            ball(p, "metal", at(bn.foot_frame(side, base.LEG), 0, 0, 0), 0.0345, 18)          # o nó do toco, no sítio do tornozelo
            return
        booted(p, side)

    def boot(p, side):
        old(p, side)
        F = bn.foot_frame(side, base.LEG)
        foam(p, [at(F, 0.0900 * math.cos(a), -0.0440 + 0.010 * math.sin(3 * a), 0.0060 + 0.0980 * math.sin(a)) for a in (math.tau * k / 11 for k in range(11))], 0.0140, 0.0240, 70 + side)
        scallop(p, F @ facing(Vector((0.0500, 0.0060, 0.0120)), Vector((1, 0.1, 0.1))) @ T(0, 0, 0.004), 0.0760, "trim", "metal", 7, 76.0)
    booted = as_was(boot, FEET)
    return build


# ======================================================================================
# O modelo inteiro
# ======================================================================================
def sash(old):
    return lambda p: old(Dyed(p, rust="metal", shell="hazard", trim="metal"))


def patch():
    return {
        **BONES, "head": head(base.head), "voicepipe": lambda p: None, "belly": belly, "back": back, "helm": helm, "WHEEL": WHEEL, "sash": sash(base.sash),
        "torso": as_was(base.torso, TRUNK), "waist": as_was(base.waist, LOW), "pelvis": as_was(base.pelvis, LOW), "shoulder": as_was(shoulder(base.shoulder), CAPS),
        "upper_arm": as_was(base.upper_arm, limb_frames("SHOULDER", "ELBOW", WIDE)), "hand": hand(base.hand), "cuff_plate": cuff_plate(base.cuff_plate),
        "anchor_nose": anchor_nose(base.anchor_nose), "thigh": as_was(base.thigh, limb_frames("HIP", "KNEE", 1.08)), "shin": shin(base.shin), "foot": foot(base.foot),
        "toe": toe(base.toe),
    }


def dressed():
    return cor.dressed(base, patch())


def bones():
    with dressed():
        return base.bones()


def build_body(model, face_role="face"):
    with dressed():
        base.build_body(model, face_role)
    for k in range(len(SHOAL)):
        fish(model.part(f"peixe{k}", "peito"), k)
    parrot(model.part("papagaio", "peito"))
    plume(Through(model.part("plumas", "cabeca"), BONES["HEAD"]))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        sail(model.part("vela" + sfx, "peito"), side)
        tail(model.part("aba" + sfx, "peito"), side)


ARM_LOOK = base.ARM_LOOK
GUARD = {"look": (0.0, 1.02, 0.0), "dist": 7.2, "frame": (1200, 1080)}

if __name__ == "__main__":
    cena.run(sys.modules[__name__])
