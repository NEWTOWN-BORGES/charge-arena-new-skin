"""MEGABIT: a transformação do BIT na LUTA, sobre o corpo do BIT novo (bit_estudante.py).

    python3 tools/blender/bit_mega.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

Não é o BIT DE ELITE (esse é o da equipa Raio Solar): é o estudante feito estrela de luz. Branco-pérola, ultravioleta e menta.

- atrás da cabeça roda-lhe uma auréola de doze cubos, do maior ao mais pequeno: a roda de quem está a carregar, agora cheia;
- na testa, uma estrela; a antena cresceu e acaba noutra; dos auscultadores saem as barras do sinal, todas acesas;
- das costas, dois propulsores quadrados deitam píxeis que se juntam em asas, quatro penas de cubos de cada lado;
- o núcleo do peito é uma estrela de cinco pontas, com os circuitos a correr pelo blusão, que ficou da cor da noite;
- as ombreiras são cubos mágicos abertos, com a luz por dentro; os dois braços são canhão, de boca em estrela;
- as abas do blusão desfazem-se em píxeis; e à volta dos tornozelos andam cubos, que é onde ele se apoia quando paira.
"""
import math
import sys
from contextlib import contextmanager
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import bit_estudante as be  # noqa: E402
import robo_novo_cena as cena  # noqa: E402
from batida_novo import facing  # noqa: E402
from bigorna_novo import mtube  # noqa: E402
from bit_elite import Dyed, nothing, plain  # noqa: E402
from bit_estudante import (ANKLE, ARM_FROM, ARM_PIECES, CORE, ELBOW, FACE_H, FACE_W, FACE_Y, FORE, HAND, HIDE, HIP, ID, KNEE, LN,  # noqa: E402,F401
                           SHOULDER, SHOW, SLEEVE, TRUNK, WRIST, X, Y, Z, chest, loft)
from bit_novo import S, T, hose, limb  # noqa: E402
from broto_novo import lerp, stem  # noqa: E402
from faisca_novo import gem  # noqa: E402
from helio_novo import FLAT  # noqa: E402
from magnus_novo import hoop, slab  # noqa: E402
from mech_kit import at, frame, lathe, mring, sub  # noqa: E402

NAME = "MEGABIT"
HEIGHT = 2.24
PALETTE = {
    "shell": "f7f8ff", "trim": "17d9b8", "dark": "191538", "metal": "dfe6f4", "rubber": "120f2b", "screen": "060418",
    "glow": "b4fff0", "team": "72ffe0", "hazard": "ffe14a", "label": "2b1f74", "rust": "6440f2",
}
FINISH = {"metal": (0.20, 0.95), "shell": (0.24, 0.0), "trim": (0.28, 0.20), "hazard": (0.26, 0.15), "label": (0.46, 0.05), "rust": (0.32, 0.12), "dark": (0.46, 0.20), "rubber": (0.80, 0.0)}


def finish(mats):
    """Nos renders: luz menta, quase branca."""
    bsdf = mats["glow"].node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.30, 1.0, 0.86, 1)
    bsdf.inputs["Emission Color"].default_value = (0.32, 1.0, 0.84, 1)
    bsdf.inputs["Emission Strength"].default_value = 1.7


OLD = {name: getattr(be, name) for name in ("goggles", "ear", "torso", "core", "hood", "straps", "backpack", "shoulder", "upper_arm", "forearm", "leaf", "cannon", "pelvis", "socket", "thigh", "knee",
                                            "foot", "toe", "arm_motion", "build_body")}


class Repainted:
    """Um modelo cujas peças saem todas com os papéis de cor trocados."""

    def __init__(self, model, **swap):
        self.model, self.swap = model, swap

    def part(self, *args):
        return Dyed(self.model.part(*args), **self.swap)

    def __getattr__(self, name):
        return getattr(self.model, name)


# ======================================================================================
# Os motivos: a estrela, o cubo e o píxel
# ======================================================================================
def spin(deg, axis="Z"):
    return Matrix.Rotation(math.radians(deg), 4, axis)


def star(p, role, m, r_, high=None, rim=None, inner=0.50, turn=0.0):
    """Uma estrela de cinco pontas, facetada (`m`: Z para fora, Y para cima)."""
    high = r_ * 0.30 if high is None else high
    if rim:
        star(p, rim, sub(m, 0, 0, -high * 0.45), r_ * 1.26, high * 0.62, None, inner + 0.05, turn)
    for k in range(5):
        a = math.pi / 2 + math.tau * k / 5 + turn
        q = lambda b, r__: (r__ * math.cos(b), r__ * math.sin(b), 0.0)
        gem(p, role, m, [(0, 0, high), (0, 0, -high * 0.5), q(a, r_), q(a - math.pi / 5, r_ * inner), q(a + math.pi / 5, r_ * inner)], 0.0)


def cube(p, m, size, role="shell", heart=None, soft=0.14):
    """Um cubo de cantos redondos; com `heart`, cada face tem um quadrado aceso."""
    slab(p, role, m, (size, size, size), size * soft)
    if heart:
        for k in range(3):
            slab(p, heart, m, tuple(size * (1.03 if j == k else 0.50) for j in range(3)), size * 0.02)


def pixel(p, m, size, role="glow"):
    """O mais pequeno: um cubo sem mais nada."""
    slab(p, role, m, (size, size, size), 0.0)


def noise(*seed):
    """Um acaso que é sempre o mesmo, de 0 a 1."""
    a = 0.0
    for k, s in enumerate(seed):
        a += (s + 1.7) * (12.9898 + 65.233 * k)
    return math.sin(a) * 43758.5453 % 1.0


# ======================================================================================
# Cabeça: a auréola, as estrelas e as barras do sinal
# ======================================================================================
HALO = Vector((0.0, 1.9060, 0.1650))
HALO_R, HALO_N = 0.2820, 12


def halo_frame():
    return facing(HALO, (0, 0.10, 1))                   # Z para trás


def halo(p):
    """A roda de quem carrega: doze cubos, do maior ao mais pequeno, num aro de luz."""
    m = halo_frame()
    mring(p, "glow", m @ FLAT, HALO_R, 0.0030, 60, 6)
    mring(p, "trim", m @ FLAT, HALO_R * 0.80, 0.0018, 48, 5)
    for k in range(HALO_N):
        t = k / (HALO_N - 1)
        q = m @ Matrix.Rotation(-math.tau * k / HALO_N, 4, "Z") @ T(0, HALO_R, 0) @ spin(45, "X") @ spin(20, "Y")
        size = lerp(0.0680, 0.0230, t ** 0.8)
        if k < 5:
            cube(p, q, size, "shell", "glow")
        elif k < 9:
            cube(p, q, size, "trim", "glow")
        else:
            pixel(p, q, size)


def goggles(p):
    """Os óculos da mota, em branco e luz, com a estrela ao meio."""
    OLD["goggles"](Dyed(p, dark="shell", metal="trim", hazard="glow", label="rust"))
    star(p, "hazard", facing((0, 1.9960, -0.1130), (0, 0.42, -0.90)), 0.0520, 0.0170, "shell")


ANT = (Vector((-0.1400, 1.9020, 0.0100)), Vector((-0.1700, 2.0300, 0.0560)), Vector((-0.1500, 2.1500, 0.0700)))


def ear(p, s):
    """O auscultador, e nele as barras do sinal: quatro, cada uma mais alta, deitadas para trás."""
    OLD["ear"](Dyed(p, trim="rust", label="rust"), s)
    c = Vector((s * be.EAR.x, be.EAR.y, be.EAR.z))
    for k in range(4):
        high = 0.0600 + 0.0460 * k
        m = frame(c + Vector((s * 0.0140, 0.0300 + 0.0040 * k, 0.0300 + 0.0330 * k)), Vector((s * 0.26, 1.0, 0.42)), (s, 0, 0)) @ T(0, high / 2, 0)
        slab(p, "shell", m, (0.0240, high, 0.0170), 0.0045)
        slab(p, "glow", sub(m, 0, high * 0.10, 0), (0.0110, high * 0.62, 0.0182), 0.0010)
    if s < 0:                                           # a estrela da antena
        tip = c + Vector((-0.0300, 0.2560, 0.0700))
        star(p, "hazard", facing(tip + Vector((0, 0.0060, 0)), (0, 0.05, -1)), 0.0460, 0.0140, "glow")


# ======================================================================================
# Tronco: o blusão da cor da noite, os circuitos e a estrela
# ======================================================================================
WIRES = (((0.0900, 1.5010), (0.1180, 1.5010), (0.1420, 1.5330), (0.1420, 1.5920)), ((0.0960, 1.4600), (0.1560, 1.4600), (0.1760, 1.4360), (0.2120, 1.4360)),
         ((0.0820, 1.4240), (0.1120, 1.3900), (0.1760, 1.3900)), ((0.0560, 1.3980), (0.0560, 1.3560), (0.0860, 1.3220), (0.0860, 1.2760)))


def torso(p):
    OLD["torso"](Dyed(p, trim="rust", rust="label", metal="trim"))
    for s in (-1, 1):
        for way in WIRES:
            pts = []
            for a, b in zip(way, way[1:]):
                pts += [(lerp(a[0], b[0], k / 3), lerp(a[1], b[1], k / 3)) for k in range(3)]
            pts.append(way[-1])
            hose(p, [chest(s * x, y, 0.0130) for x, y in pts], 0.0028, "glow", 6)
            x, y = way[-1]
            slab(p, "glow", facing(chest(s * x, y, 0.0130), TRUNK.normal(be.side_angle(TRUNK, x, y) if s > 0 else 180 - be.side_angle(TRUNK, x, y), y)), (0.0130, 0.0130, 0.0070), 0.0012)


def core(p):
    """O núcleo: uma estrela de cinco pontas num caixilho branco."""
    p = plain(p)
    m = facing(TRUNK.point(-90, CORE, 0.0100), TRUNK.normal(-90, CORE))
    lathe(p, "shell", m @ FLAT, [(0.0800, -0.0200), (0.0830, 0.0000), (0.0780, 0.0090), (0.0700, 0.0100), (0.0680, 0.0020)], 46)
    mring(p, "trim", sub(m, 0, 0, 0.0100) @ FLAT, 0.0740, 0.0028, 46, 6)
    lathe(p, "screen", m @ FLAT, [(0.0690, 0.0030), (0.0, 0.0050)], 40)
    star(p, "glow", sub(m, 0, 0, 0.0080), 0.0640, 0.0200)


def hood(p):
    OLD["hood"](Dyed(p, metal="trim"))


# ======================================================================================
# Costas: os propulsores e as asas de píxeis
# ======================================================================================
POD = Vector((0.1780, 1.5180, 0.2540))


def pod_frame(s):
    return frame(Vector((s * POD.x, POD.y, POD.z)), Vector((s * 0.62, 0.66, 0.42)), (0, 0, 1))              # Y para onde sopra


def backpack(p):
    OLD["backpack"](Dyed(p, trim="rust", hazard="glow", metal="trim", label="dark"))


def jet(p, s):
    """Um propulsor quadrado, aberto para cima e para fora: é dele que sai a asa."""
    p = plain(p)
    m = pod_frame(s)
    a, b = Vector((s * 0.0900, 1.4700, 0.2200)), at(m, 0, -0.0500, 0)
    stem(p, "metal", [a, a.lerp(b, 0.5) + Vector((0, 0.0080, 0.0060)), b], 0.0170, 0.0150, 14)
    slab(p, "shell", m, (0.1100, 0.1150, 0.1100), 0.0170)
    slab(p, "label", sub(m, 0, -0.0600, 0), (0.0800, 0.0260, 0.0800), 0.0080)
    for k in range(4):
        q = m @ spin(90 * k, "Y")
        slab(p, "glow", sub(q, 0, -0.0060, 0.0550), (0.0120, 0.0800, 0.0030), 0.0008)
        slab(p, "trim", sub(q, 0.0420, 0.0480, 0.0420), (0.0320, 0.0320, 0.0320), 0.0060)
    slab(p, "dark", sub(m, 0, 0.0560, 0), (0.0860, 0.0060, 0.0860), 0.0010)


def jet_mouth(s):
    """Onde roda a estrela do propulsor (Y para fora)."""
    return sub(pod_frame(s), 0, 0.0640, 0)


jet_frame = jet_mouth                                   # (é por aqui que o jogo sabe onde a pôr a rodar)


def fan_jet(p, s):
    star(p, "glow", jet_mouth(s) @ Matrix.Rotation(-math.pi / 2, 4, "X"), 0.0420, 0.0150)


def fan_mid(p):
    """Ao meio das costas, um cubo de luz a rodar sobre um canto."""
    m = facing(be.FAN + Vector((0, 0, 0.0420)), (0, 0.06, 1)) @ spin(45, "X") @ spin(35.26, "Y")
    cube(p, m, 0.0520, "shell", "glow")


# As penas: (graus, 0 = para fora e 90 = para cima; quantos cubos; o lado do primeiro; quanto curva por cubo).
FEATHERS = ((74, 8, 0.0780, -5.0), (47, 8, 0.0800, -4.0), (20, 7, 0.0720, -3.0), (-8, 5, 0.0600, -2.0))
SWEEP = 27.0                                            # graus a que a asa foge para trás


def wing_frame(s):
    b = math.radians(SWEEP)
    x, y = Vector((s * math.cos(b), 0, math.sin(b))), Vector((0, 1, 0))
    m = Matrix((x, y, Vector((s * math.sin(b), 0, -math.cos(b))))).transposed().to_4x4()
    m.translation = at(pod_frame(s), 0, 0.0400, 0)
    return m


def feather_root(k, s):
    deg = math.radians(FEATHERS[k][0])
    return at(wing_frame(s), math.cos(deg) * 0.0900, math.sin(deg) * 0.0900, 0)


def feather(p, k, s):
    """Uma pena da asa `k`: cubos cada vez mais pequenos e mais soltos, de brancos a só luz."""
    deg, count, size, bend = FEATHERS[k]
    M = wing_frame(s)
    a = math.radians(deg)
    x, y = math.cos(a) * 0.0900, math.sin(a) * 0.0900
    for n in range(count):
        big = size * (1.0 - 0.105 * n)
        q = M @ T(x, y, (noise(k, n) - 0.5) * 0.016 * n) @ spin(math.degrees(a)) @ spin(45.0 if n % 2 else 0.0, "X")
        if n < 3:
            cube(p, q, big, "shell", "glow")
        elif n < 5:
            cube(p, q, big, "rust" if n == 3 else "trim", "glow")
        else:
            pixel(p, q, big)
        a += math.radians(bend)
        step = big * 0.5 + size * (1.0 - 0.105 * (n + 1)) * 0.5 + 0.0070 + 0.0050 * n
        x, y = x + math.cos(a) * step, y + math.sin(a) * step


# ---- as abas ----
TAIL = ((1.2380, 0.0660, 0.1080, 0.1240), (1.1500, 0.0800, 0.1500, 0.1360), (1.0400, 0.1000, 0.1920, 0.1420), (0.9400, 0.1200, 0.2300, 0.1440))
CELL = 0.0350                                           # o lado de um quadradinho da aba


def tail(p, s):
    """Uma aba do blusão: pano até ao joelho e, daí para baixo, quadrados que se vão soltando."""
    out = Vector((s * 0.34, 0, 1)).normalized()
    wide = Vector((s * out.z, 0, -abs(out.x)))
    rows = lambda grow, thick: [
        [Vector((s * x, y, z)) + wide * (u * (w / 2 + grow)) + out * (h + 0.0160 * (1 - u * u)) for u, h in ((-1, 0.0), (-0.5, thick), (0, thick), (0.5, thick), (1, 0.0), (0.5, -thick), (0, -thick), (-0.5, -thick))]
        for y, x, z, w in TAIL]
    loft(p, "glow", ID, rows(0.0040, 0.0014))
    loft(p, "label", ID, rows(-0.0010, 0.0055))
    hose(p, [Vector((s * x, y, z)) + out * 0.0230 for y, x, z, _w in TAIL], 0.0034, "trim", 6)
    y0, x0, z0, _w = TAIL[-1]
    for r in range(13):
        t = r / 12
        y = y0 - 0.0160 - CELL * r * 0.98
        loose = max(0.0, t - 0.30) / 0.70
        for c in range(4):
            if noise(r, c, s) < loose * 0.62:
                continue
            u = (c - 1.5) * CELL * (1.0 + 0.35 * loose)
            size = CELL * lerp(1.0, 0.42, loose) * (0.90 + 0.20 * noise(c, r))
            pos = Vector((s * (x0 + 0.0560 * t), y, z0 + 0.1400 * t + 0.0500 * t * t)) + wide * u + out * (0.0100 + loose * 0.0500 * (noise(r, c, 3) - 0.3))
            m = frame(pos, Vector((-s * 0.12, 1.0, -0.36 - 0.2 * t)), out) @ spin(60 * loose * (noise(c, r, 5) - 0.5), "Z")
            role = ("label" if t < 0.16 else "rust" if t < 0.42 else "trim" if t < 0.68 else "glow") if noise(r, c, 7) > 0.22 else ("rust" if t < 0.3 else "trim" if t < 0.6 else "shell")
            slab(p, role, m, (size, size, lerp(0.0100, size, loose)), 0.0)


# ======================================================================================
# Ombros e braços
# ======================================================================================
def magic(p, m, size, gap=0.10):
    """Um cubo mágico aberto: oito cantos brancos à volta da luz."""
    w = [v * 0.5 for v in size]
    slab(p, "glow", m, tuple(v * 0.86 for v in size), 0.0060)
    for x in (-1, 1):
        for y in (-1, 1):
            for z in (-1, 1):
                q = m @ T(x * w[0] * (0.5 + gap / 2), y * w[1] * (0.5 + gap / 2), z * w[2] * (0.5 + gap / 2))
                slab(p, "rust" if (x, y) == (1, 1) else "shell", q, tuple(v * (1 - gap) for v in w), min(w) * 0.16)


def shoulder(p, side):
    OLD["shoulder"](Dyed(p, trim="rust", hazard="glow", team="glow"), side)
    M = T(SHOULDER.x * side, SHOULDER.y, SHOULDER.z) @ (ID if side > 0 else S)
    m = M @ T(0.0560, 0.0620, 0.0) @ spin(-17)
    magic(p, m, (0.1360, 0.1260, 0.2060))
    star(p, "hazard", m @ T(0.0740, 0.0, 0.0) @ spin(90, "Y"), 0.0420, 0.0140, "shell")
    for x, y, z, size in ((0.0300, 0.1010, -0.0680, 0.0300), (0.0060, 0.1160, 0.0040, 0.0400), (0.0360, 0.1000, 0.0700, 0.0240)):
        cube(p, m @ T(x, y, z) @ spin(30, "Y") @ spin(20, "X"), size, "trim" if size < 0.026 else "shell", "glow")


def upper_arm(p, side):
    OLD["upper_arm"](Dyed(p, rust="label"), side)
    F = limb(SHOULDER, ELBOW, side)
    hoop(p, "glow", F, be.UPPER, -0.1460, -0.1380, 0.0046, 0.0100, 0.0014, 40)


def leaf(p, F, k):
    """Uma chapa do antebraço: branca, com a luz ao meio e um bloco no punho."""
    OLD["leaf"](Dyed(p, trim="glow"), F, k)
    c = be.LEAVES[k]
    m = F @ facing(FORE.point(c, -0.2240, 0.0090), FORE.normal(c, -0.2240))
    slab(p, "rust", m, (0.0600, 0.0560, 0.0200), 0.0060)
    slab(p, "glow", sub(m, 0, 0, 0.0070), (0.0220, 0.0220, 0.0120), 0.0020)


def forearm(model, side, sfx):
    OLD["forearm"](Repainted(model, rust="label", label="rust"), side, sfx)


def coil(p, m):
    """Uma bobina: seis cubos em roda, presos por dois aros."""
    r_ = 0.0360
    for v in (-0.0060, 0.0060):
        mring(p, "metal", sub(m, 0, v, 0), r_ - 0.0050, 0.0024, 30, 6)
    mring(p, "glow", m, r_ - 0.0030, 0.0036, 30, 6)
    for k in range(6):
        slab(p, "rust" if k % 2 else "shell", m @ Matrix.Rotation(math.tau * k / 6, 4, "Y") @ T(r_ + 0.0020, 0, 0), (0.0170, 0.0210, 0.0190), 0.0030)


def cannon(model, side, sfx):
    OLD["cannon"](Repainted(model, metal="shell", hazard="glow", dark="label"), side, sfx)


# ======================================================================================
# Bacia e pernas
# ======================================================================================
def belongings(p):
    """Dois dados, um de cada lado do cinto, com os pontos acesos."""
    pips = {0: ((0, 0),), 1: ((-1, -1), (1, 1)), 2: ((-1, -1), (0, 0), (1, 1))}
    for s in (-1, 1):
        m = facing((s * 0.0900, 1.0360, -0.0960), (s * 0.62, 0, -0.80)) @ spin(12 * s)
        size = 0.0560
        slab(p, "shell", m, (size, size, size), 0.0090)
        for f, q in enumerate((ID, spin(90, "Y"), spin(-90, "Y"))):
            for a, b in pips[f if s > 0 else (f + 1) % 3]:
                mtube(p, "glow", m @ q @ T(a * 0.0145, b * 0.0145, size / 2) @ FLAT, 0.0062, 0.0030, 10)


def pelvis(p):
    OLD["pelvis"](Dyed(p, label="rust"))
    star(p, "hazard", facing((0, 1.0890, -0.1180), (0, 0, -1)), 0.0340, 0.0110, "shell")


def socket(p, s):
    OLD["socket"](p, s)
    m = facing(Vector((s * (HIP.x + be.DIAL), HIP.y, HIP.z)), (s, 0, 0))
    star(p, "glow", sub(m, 0, 0, 0.0050), 0.0320, 0.0100)


def thigh(p, side):
    OLD["thigh"](Dyed(p, rust="label", trim="rust"), side)


def knee(p, F):
    OLD["knee"](Dyed(p, trim="rust"), F)
    star(p, "hazard", F @ facing((0, -0.0090, -0.0800), (0, 0, -1)), 0.0300, 0.0110, "shell")


def foot(p, side):
    """As botas, e à volta do tornozelo os cubos em que ele se apoia no ar."""
    OLD["foot"](Dyed(p, trim="rust", hazard="glow", rust="label"), side)
    F = be.foot_frame(side)
    for x, y, z, size in ((0.0980, 0.0560, 0.0200, 0.0420), (0.0760, 0.0980, 0.0860, 0.0300), (0.0880, 0.0200, 0.0900, 0.0200), (0.0860, 0.1040, -0.0440, 0.0220)):
        cube(p, F @ T(x, y, z) @ spin(35, "Y") @ spin(28, "X"), size, "shell" if size > 0.025 else "trim", "glow")


def toe(p, side):
    OLD["toe"](Dyed(p, trim="rust"), side)


# ======================================================================================
# O modelo inteiro
# ======================================================================================
FINS = 5                                                # as aletas da boca do canhão: uma estrela
CHANGED = ("goggles", "ear", "torso", "core", "hood", "backpack", "jet", "jet_frame", "fan_mid", "fan_jet", "shoulder", "upper_arm", "leaf", "forearm", "coil", "cannon", "pelvis", "belongings", "socket", "thigh",
           "knee", "foot", "toe", "FINS")
WITHOUT = ("plans", "compass", "winglet", "pocket", "sleeve_pocket", "straps", "computer")


@contextmanager
def dressed():
    """O BIT novo com as peças e as medidas desta versão no lugar das de antes."""
    saved = {name: getattr(be, name) for name in CHANGED + WITHOUT}
    for name in CHANGED:
        setattr(be, name, globals()[name])
    for name in WITHOUT:
        setattr(be, name, nothing)
    try:
        yield be
    finally:
        for name, value in saved.items():
            setattr(be, name, value)


def build_body(model, face_role="face"):
    with dressed():
        OLD["build_body"](model, face_role)
    halo(model.part("aureola", "cabeca"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        tail(model.part("aba" + sfx, "peito"), side)
        for k in range(len(FEATHERS)):
            feather(model.part(f"pena{k}{sfx}", "peito"), k, side)


def bones():
    return be.bones()


def arm_motion(t, side=1, pose="solta", fire=0.0):
    with dressed():
        return OLD["arm_motion"](t, side, pose, fire)


GUARD = {"look": (0.0, 1.16, 0.0), "dist": 7.9, "frame": (1200, 1080)}


def acao(outdir):
    with dressed():
        be.acao(outdir, sys.modules[__name__])


COMMANDS = {"acao": acao}
ARM_LOOK, ARM_FAR = 1.15, 12.0
CLOSE_UPS = be.CLOSE_UPS

if __name__ == "__main__":
    cena.run(sys.modules[__name__])
