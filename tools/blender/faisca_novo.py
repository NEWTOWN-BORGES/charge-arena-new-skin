"""FAÍSCA nova: um caçador de tempestades, ninja, rápido como um relâmpago, com o esqueleto construído pelas regras
do BIT novo.

    python3 tools/blender/faisca_novo.py estudio <pasta> [vistas]     (e os outros comandos de robo_novo_cena.py)

Tudo nele corta o vento: as secções do corpo têm aresta à frente e acabam em fio atrás, como a asa de um falcão, e
cada peça termina numa ponta virada para trás. A cabeça é um capuz em gota com a cara numa fenda, a máscara branca
de bico, a placa de aço na testa, duas lâminas em raio a fazer de orelhas e o rabo de cavalo em forma de relâmpago;
ao pescoço, o lenço amarelo com duas pontas que são raios. Ao peito o quimono cruza-se sobre uma quilha azul, e a
tiracolo vão os três frascos onde guarda os relâmpagos que caçou. Os ombros são asas de três penas. A cintura é a
bobina de Tesla, de cobre à vista, e o mesmo fio enrola-lhe os braços e as canelas, como as ligaduras de um ninja.
Às costas, a estrela gigante de quatro lâminas, que chama os raios, e o para-raios embainhado. Saltam-lhe faíscas
entre as pontas (o papel "spark", que no jogo pisca).

As ancas são só dele: um tambor com uma mola em espiral, como a corda de um relógio, na ponta de um eixo com três
isoladores de porcelana.

A Besta de Relâmpagos: o antebraço é um canivete de borboleta. A mão fecha-se, a lâmina do meio dá meia volta
entre as duas guardas, e a besta que vinha dobrada junto ao cotovelo fica à frente: os braços abrem-se, as pontas
desdobram-se, o cano avança e entre as pontas salta a corda, que é um arco elétrico.

Coordenadas do Godot, como no kit: Y para cima, frente em -Z, direita do robô em +X.
"""
import math
import random
import sys
from contextlib import contextmanager
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import broto_novo as br  # noqa: E402
import batida_novo as bt  # noqa: E402  (a mão e a madeixa)
import robo_novo_cena as cena  # noqa: E402
from batida_novo import about, facing, lock  # noqa: E402
from bigorna_novo import mtube  # noqa: E402
from bit_novo import S, T, ball, bolt, dome, hose, limb, mirror  # noqa: E402
from broto_novo import Body, ease, lerp, on_body, oval, ring_tube, round_edge, shell, skin, solid, stem  # noqa: E402
from mech_kit import at, frame, lathe, mbox, mring, rod, sub  # noqa: E402
from orbita_novo import finish as glass_finish  # noqa: E402  (o vidro)

NAME = "FAISCA"
HEIGHT = 1.80
PALETTE = {
    "shell": "2560ea", "trim": "edf3fb", "dark": "1a2547", "metal": "bccadb", "rubber": "10172c", "screen": "060a16",
    "glow": "7ff4ff", "team": "72ddc6", "hazard": "ffc62e", "label": "f7f3e8", "rust": "d9824a", "glass": "e4f7ff", "spark": "3fd2ff",
}
FINISH = {"metal": (0.24, 0.95), "shell": (0.32, 0.0), "trim": (0.34, 0.0), "label": (0.20, 0.0), "hazard": (0.44, 0.0), "rust": (0.26, 0.92)}

HIP = Vector((0.106, 0.868, 0.012))
KNEE = Vector((0.114, 0.480, -0.020))
ANKLE = Vector((0.119, 0.106, 0.024))
SHOULDER = Vector((0.196, 1.322, 0.012))
ELBOW = Vector((0.250, 1.088, 0.042))
WRIST = Vector((0.286, 0.862, -0.014))
TOE_OUT = 8.0
HAND = 0.96
ID = Matrix.Identity(4)
LEG = {"hip": HIP, "knee": KNEE, "ankle": ANKLE, "toe_out": TOE_OUT}
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))

FLASH = ((0.10, 1.00), (-0.42, -0.08), (-0.06, -0.08), (-0.26, -1.00), (0.46, 0.16), (0.08, 0.16), (0.36, 1.00))      # o raio, de -1 a 1


def flash(p, role, m, size, thick=0.004, bevel=0.0006, flip=1.0):
    """O raio, a marca da FAÍSCA (`m`: Z para fora)."""
    poly = [(flip * x * size, y * size) for x, y in FLASH]
    bn.prism(p, role, m, poly if flip > 0 else poly[::-1], thick, bevel)


class Keel(Body):
    """Um `Body` com aresta: `nf` e `nb` são os expoentes da secção à frente e atrás (perto de 1, um fio de faca)."""

    def __init__(self, rows, nf=1.35, nb=1.8):
        super().__init__(rows, 2.0)
        self.nf, self.nb = nf, nb

    def flat(self, deg, y, lift=0.0):
        cx, cz, a, bf, bb = self.row(y)
        c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
        e, b = (2.0 / self.nf, bf) if s < 0 else (2.0 / self.nb, bb)
        return Vector((cx + math.copysign(abs(c) ** e, c) * max(1e-4, a + lift), y, cz + math.copysign(abs(s) ** e, s) * max(1e-4, b + lift)))


def rows_of(rows):
    """Linhas curtas (v, meia largura, frente, trás, w) para um `Body` ao longo de um membro."""
    return [(v, 0.0, w, a, bf, bb) for v, a, bf, bb, w in rows]


def flat_normal(lead, trail):
    """A normal do plano de uma lâmina: a raiz e a ponta."""
    return (Vector(lead[0]) - Vector(trail[0])).cross(Vector(lead[-1]) - Vector(trail[0])).normalized()


def blade(p, role, lead, trail, n, thick, ridge=0.42):
    """Uma lâmina: do fio da frente (`lead`) ao de trás (`trail`), com a nervura a meio e a grossura a morrer nos dois
    fios e na ponta. As listas têm o mesmo número de pontos e acabam no mesmo sítio."""
    n = flat_normal(lead, trail) if n is None else Vector(n).normalized()
    last = len(lead) - 1
    bm = bmesh.new()
    rows = []
    for k, (a, b) in enumerate(zip(lead, trail)):
        a, b = Vector(a), Vector(b)
        if k == last:
            rows.append([bm.verts.new(a.lerp(b, 0.5))] * 4)
            continue
        h = thick / 2 * (1 - 0.72 * (k / last) ** 1.6)
        m = a.lerp(b, ridge)
        rows.append([bm.verts.new(q) for q in (a, m + n * h, b, m - n * h)])
    for r0, r1 in zip(rows, rows[1:]):
        for k in range(4):
            face = [r0[k], r0[(k + 1) % 4], r1[(k + 1) % 4], r1[k]]
            uniq = list(dict.fromkeys(face))
            if len(uniq) > 2:
                bm.faces.new(uniq)
    bm.faces.new(rows[0])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


def edged(p, lead, trail, n, thick, face="shell", edge="hazard", inner=0.66, ridge=0.42):
    """Lâmina de duas cores: o fio (`edge`) à volta e a chapa (`face`) por cima, um pouco mais curta e mais grossa."""
    n = flat_normal(lead, trail) if n is None else n
    blade(p, edge, lead, trail, n, thick, ridge)
    mids = [Vector(a).lerp(Vector(b), ridge) for a, b in zip(lead, trail)]
    tip = mids[-1].lerp(mids[-2], 0.42)
    a = [m.lerp(Vector(q), inner) for q, m in zip(lead, mids)]
    b = [m.lerp(Vector(q), inner) for q, m in zip(trail, mids)]
    a[-1] = b[-1] = tip
    blade(p, face, a, b, n, thick * 1.45, ridge)


def on(F, *points):
    """Pontos de um referencial em coordenadas do corpo."""
    return [(F @ Vector(q).to_4d()).to_3d() for q in points]


def jag(a, b, amp, n, seed, plane=None):
    """O caminho de uma faísca de `a` a `b`: aos ziguezagues, sempre diferente (`seed`)."""
    dice = random.Random(seed)
    a, b = Vector(a), Vector(b)
    d = (b - a).normalized()
    u = Vector(plane) if plane is not None else d.orthogonal()
    u = (u - d * u.dot(d)).normalized()
    w = d.cross(u)
    out = [a]
    for k in range(1, n):
        x = (k + dice.uniform(-0.28, 0.28)) / n
        swing = (1 if k % 2 else -1) * dice.uniform(0.55, 1.0) * amp * math.sin(math.pi * min(0.86, max(0.14, x))) ** 0.5
        out.append(a.lerp(b, x) + u * swing + w * dice.uniform(-0.45, 0.45) * amp)
    return out + [b]


def spark(p, a, b, amp, n=6, seed=1, r_=0.0026, plane=None, twigs=1, role="spark"):
    """Um raio a saltar de `a` para `b`, com raminhos."""
    pts = jag(a, b, amp, n, seed, plane)
    ring_path(p, role, pts, r_, 5, r_ * 0.55)
    dice = random.Random(seed * 7 + 3)
    for _ in range(twigs):
        k = dice.randrange(1, len(pts) - 1)
        d = (pts[k] - pts[k - 1]).normalized() * amp * dice.uniform(1.4, 2.2)
        side = Vector((dice.uniform(-1, 1), dice.uniform(-1, 1), dice.uniform(-1, 1))) * amp * 0.9
        ring_path(p, role, jag(pts[k], pts[k] + d + side, amp * 0.35, 3, seed + 11), r_ * 0.7, 4, r_ * 0.2)


def vein(p, F, body, spots, r_=0.0030, role="glow", lift=0.0012):
    """Um raio gravado numa chapa: uma linha quebrada sobre a superfície (graus, altura)."""
    pts = [(F @ body.point(d, y, lift).to_4d()).to_3d() for d, y in spots]
    ring_path(p, role, pts, r_, 5, r_ * 0.45)


def finish(mats):
    """Nos renders: o vidro dos frascos e as faíscas, que brilham mais do que o resto."""
    glass_finish(mats)
    bsdf = mats["spark"].node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Emission Color"].default_value = (0.08, 0.62, 1.0, 1)
    bsdf.inputs["Emission Strength"].default_value = 3.2


def winding(p, role, F, body, v0, v1, turns, r_, sides=7, lift=0.0, per=26):
    """Fio enrolado à volta de um segmento, volta a volta encostada (a ligadura de cobre)."""
    n = bn._lod(per, 12) * turns
    pts = [(F @ body.point(360.0 * turns * k / n, lerp(v0, v1, k / n), lift).to_4d()).to_3d() for k in range(n + 1)]
    ring_path(p, role, pts, r_, sides)


def ring_path(p, role, pts, r_, sides, r1=None):
    """Tubo por pontos já seguidos, sem os alisar (enrolamentos e raios); pode afinar até `r1`."""
    sides = bn._lod(sides, 4)
    bm = bmesh.new()
    rings, normal = [], None
    for i, c in enumerate(pts):
        t = (pts[min(len(pts) - 1, i + 1)] - pts[max(0, i - 1)]).normalized()
        normal = t.orthogonal().normalized() if normal is None else (normal - t * normal.dot(t)).normalized()
        side = t.cross(normal)
        rad = r_ if r1 is None else lerp(r_, r1, i / (len(pts) - 1))
        rings.append([bm.verts.new(c + (normal * math.cos(a) + side * math.sin(a)) * rad) for a in (math.tau * k / sides for k in range(sides))])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


def porcelain(p, m, r_, skirts=3, gap=0.0110, role="label"):
    """Um isolador de alta tensão: saias de porcelana umas atrás das outras, ao longo do Y de `m`."""
    prof = [(r_ * 0.55, 0.0)]
    for k in range(skirts):
        y = k * gap
        prof += [(r_ * 0.60, y), (r_ * 0.97, y + gap * 0.14), (r_, y + gap * 0.34), (r_ * 0.94, y + gap * 0.52), (r_ * 0.60, y + gap * 0.78)]
    prof += [(r_ * 0.55, skirts * gap), (0.0, skirts * gap)]
    lathe(p, role, m, [(0.0, 0.0)] + prof, bn._lod(30, 14))


# ======================================================================================
# Bacia, ancas e cintura
# ======================================================================================
def pelvis(p):
    """A bacia estreita, o eixo com os isoladores de porcelana e, à frente e atrás, as abas do cinto."""
    mbox(p, "dark", T(0, 0.880, 0.012), (0.080, 0.086, 0.088), 0.022, 3)
    for z, sgn in ((-0.040, -1), (0.062, 1)):
        f = lambda x, y, z=z, sgn=sgn: Vector((0.046 * x * (1 - 0.42 * max(0.0, -y)), 0.880 + 0.050 * y, z + sgn * 0.014 * (1 - x * x)))
        oval(p, "shell", ID, f, (0, 0, sgn), round_edge(3.0), 0.010, 0.0040, 34, 5)
    for s in (-1, 1):
        m = frame((s * 0.0370, HIP.y, HIP.z), (s, 0, 0))
        mtube(p, "metal", sub(m, 0, 0.0010, 0), 0.0290, 0.0080, 28, bevel=0.002)
        porcelain(p, sub(m, 0, 0.0040, 0), 0.0350, 3, 0.0120)
        rod(p, "metal", at(m, 0, 0.030, 0), at(m, 0, 0.0900, 0), 0.0130, 18)
    belt(p)


def belt(p):
    """O cinto de corda amarela com a fivela do raio, e a aba comprida de pano à frente."""
    body = Body([(0.9100, 0, 0.012, 0.0660, 0.0600, 0.0620), (0.9400, 0, 0.012, 0.0690, 0.0630, 0.0640), (0.9600, 0, 0.012, 0.0670, 0.0610, 0.0620)], 2.2)
    for a, b in ((-179.4, -0.6), (0.6, 179.4)):
        shell(p, "trim", ID, body, (a, b), (0.9130, 0.9570), 0.0, 0.010, 0.0034, 20, 4)
    ring_tube(p, "hazard", [body.point(d, 0.9350, 0.0030) for d in range(0, 360, 10)], 0.0064, 8)
    # A aba da frente: uma flâmula branca debruada, a acabar em bico, com o raio amarelo.
    edge_ = lambda u: 0.7300 + 0.0560 * abs(2 * u - 1)
    flap = lambda u, v: Vector((lerp(-1, 1, u) * lerp(0.0430, 0.0290, v), lerp(edge_(u), 0.9200, v), -0.0660 - 0.0130 * math.sin(math.pi * v) - 0.0200 * (1 - v) ** 2 - 0.0060 * (1 - abs(2 * u - 1))))
    skin(p, "trim", ID, flap, Vector((0, 0.85, 0)), 0.0070, 0.0022, 6, 10)
    for s in (0, 1):
        ring_path(p, "shell", [flap(lerp(0.5, 0.03 + 0.94 * s, k / 4), 0.02) + Vector((0, 0, -0.0010)) for k in range(5)] + [flap(0.03 + 0.94 * s, v) + Vector((0, 0, -0.0010)) for v in (0.25, 0.5, 0.75, 0.96)], 0.0028, 6)
    flash(p, "hazard", facing(flap(0.5, 0.46) + Vector((0, 0, -0.0020)), (0, 0.05, -1)), 0.0400, 0.0060)
    q = Vector((0, 0.9350, -0.0560))
    m = facing(q, (0, 0, -1))
    a = m @ Matrix.Rotation(math.radians(90), 4, "X")
    mtube(p, "metal", a, 0.0270, 0.0120, 32, bevel=0.003)
    mtube(p, "dark", sub(a, 0, 0.0050, 0), 0.0215, 0.0050, 30)
    flash(p, "glow", sub(m, 0, 0, 0.0084), 0.0165, 0.0030, 0.0004)
    # O nó, atrás à esquerda, com as duas pontas da corda.
    k = body.point(118, 0.9350, 0.0080)
    ball(p, "hazard", k, 0.0150, 16)
    for dx, long_ in ((-0.018, 0.110), (0.014, 0.085)):
        hose(p, [k, k + Vector((dx * 0.7, -long_ * 0.45, 0.018)), k + Vector((dx * 1.4, -long_, 0.012))], 0.0050, "hazard", 7)
        mtube(p, "rust", frame(k + Vector((dx * 1.4, -long_, 0.012)), (0, 1, 0)), 0.0066, 0.012, 10)


COIL = Body([(0.9560, 0, 0.0130, 0.0620, 0.0570, 0.0570), (0.9900, 0, 0.0130, 0.0610, 0.0560, 0.0560), (1.0300, 0, 0.0120, 0.0650, 0.0600, 0.0600)], 2.05)


def waist(p):
    """A cintura é o enrolamento da bobina de Tesla, com o toro polido em cima."""
    solid(p, "dark", ID, COIL, lift=-0.0040, nu=30, nv=4)
    winding(p, "rust", ID, COIL, 0.9620, 1.0180, 8, 0.0040, 6, -0.0004, 34)
    mring(p, "metal", T(0, 1.0280, 0.0120), 0.0680, 0.0110, 44, 10)
    mring(p, "glow", T(0, 1.0410, 0.0120), 0.0680, 0.0024, 44, 6)


# ======================================================================================
# Tronco: o quimono cruzado, a tiracolo dos frascos e as costas
# ======================================================================================
CHEST = Keel([(1.0360, 0, 0.0120, 0.0700, 0.0660, 0.0620), (1.0600, 0, 0.0100, 0.0780, 0.0760, 0.0680), (1.1200, 0, 0.0050, 0.0980, 0.0980, 0.0790), (1.1900, 0, -0.0020, 0.1260, 0.1220, 0.0910),
              (1.2600, 0, -0.0040, 0.1480, 0.1360, 0.0970), (1.3200, 0, 0.0010, 0.1520, 0.1220, 0.0930), (1.3620, 0, 0.0080, 0.1260, 0.0960, 0.0810), (1.3880, 0, 0.0120, 0.0880, 0.0720, 0.0670), (1.4060, 0, 0.0130, 0.0560, 0.0560, 0.0550)], 1.45, 2.2)


def breast(d):
    """A linha de baixo do peitoral: um bico ao meio, à frente e atrás, a subir para os lados."""
    away = min(abs(((d + 90 + 180) % 360) - 180), abs(((d - 90 + 180) % 360) - 180))
    return 1.1700 + 0.0640 * min(1.0, away / 72.0)


def across(d0, y0, d1, y1, lift=0.0):
    """Uma linha sobre o peito, de um ponto a outro, a contornar o corpo."""
    return lambda u: CHEST.point(lerp(d0, d1, u), lerp(y0, y1, u), lift)


def lapel(p, s, lift):
    """Uma banda do quimono: vem do pescoço, cruza ao peito e mete-se no cinto do outro lado."""
    line = lambda u, w: CHEST.point(-90 + s * (lerp(38, -36, u) + w * lerp(16, 9.5, u)), lerp(1.3900, 1.0480, u ** 0.92) + w * 0.0100, lift)
    skin(p, "trim", ID, lambda u, v: line(v, lerp(-0.5, 0.5, u)), Vector((0, 1.22, 0)), 0.0070, 0.0024, 4, 18)
    for w in (-0.5, 0.5):
        hose(p, [line(lerp(0.01, 0.99, k / 10), w * 0.94) for k in range(11)], 0.0024, "hazard", 5)


def torso(p):
    """A quilha azul do peito e, por baixo, três lâminas em bico que se dobram com a barriga; por cima cruza-se o quimono."""
    solid(p, "dark", ID, CHEST, lift=-0.0070, nu=44, nv=16)
    for a, b in ((-179.5, -90.0), (-90.0, -0.5), (0.5, 90.0), (90.0, 179.5)):
        shell(p, "shell", ID, CHEST, (a, b), (breast, 1.3960), 0.0, 0.008, 0.0022, 14, 11)
        for k in range(3):
            low = lambda d, k=k: breast(d) - 0.0070 - 0.0460 * (k + 1)
            high = lambda d, k=k: breast(d) - 0.0070 - 0.0460 * k
            f = lambda u, v, a=a, b=b, low=low, high=high: CHEST.point(lerp(a, b, u), max(1.0370, lerp(low(lerp(a, b, u)), high(lerp(a, b, u)), v)), 0.0070 * (1 - v) - 0.0020)
            skin(p, "shell", ID, f, Vector((0, 1.1200 - 0.03 * k, 0)), 0.0070, 0.0020, 12, 3)
        ring_path(p, "hazard", [CHEST.point(lerp(a, b, k / 12), breast(lerp(a, b, k / 12)) - 0.0020, 0.0016) for k in range(13)], 0.0032, 6)
    lapel(p, -1, 0.0080)
    lapel(p, 1, 0.0140)
    bandolier(p)
    for s in (-1, 1):       # o encaixe dos braços
        m = frame((s * 0.1400, 1.3180, 0.0080), (s, -0.10, 0))
        mtube(p, "dark", m, 0.0440, 0.036, 30, bevel=0.004)
        mring(p, "metal", sub(m, 0, 0.0100, 0), 0.0440, 0.0060, 34, 8)
        # As guelras: duas lâminas por baixo do braço, que deixam passar o vento.
        for k in range(2):
            y = 1.1900 - 0.0480 * k
            a0, a1 = CHEST.point(0, y, -0.0040), CHEST.point(0, y - 0.0420, -0.0040)
            lead = [a0 + Vector((0, 0, -0.0300)), a0 + Vector((0.0230, -0.0060, 0.0250)), a0 + Vector((0.0260, -0.0040, 0.1080 - 0.018 * k))]
            trail = [a1 + Vector((0, 0, 0.0200)), a1 + Vector((0.0150, 0.0100, 0.0500)), lead[-1]]
            flip_ = lambda q, s=s: Vector((q.x * s, q.y, q.z))
            edged(p, [flip_(q) for q in lead], [flip_(q) for q in trail], (s, 0.1, -0.3), 0.0110, "shell", "trim")
    # Os raios gravados no peito, um de cada lado da quilha.
    vein(p, ID, CHEST, ((-46, 1.2300), (-58, 1.2560), (-44, 1.2660), (-60, 1.2960), (-48, 1.3040), (-54, 1.3300)), 0.0034)
    vein(p, ID, CHEST, ((-134, 1.2300), (-122, 1.2560), (-136, 1.2660), (-120, 1.2960), (-132, 1.3040), (-126, 1.3300)), 0.0034)


def bandolier(p):
    """A tiracolo, do ombro direito à anca esquerda, com os três frascos dos relâmpagos caçados."""
    path = across(-90 + 66, 1.3560, -90 - 62, 1.0800, 0.0200)
    pts = [path(k / 14) for k in range(15)]
    ns = [CHEST.normal(-90 + lerp(66, -62, k / 14), lerp(1.3560, 1.0800, k / 14)) for k in range(15)]
    br.band(p, "dark", pts, ns, 0.0340, 0.0060)
    y_at = lambda u: lerp(1.3560, 1.0800, u) + 0.030 * math.sin(math.pi * u)
    behind = [CHEST.point(lerp(-24, 208, k / 14), y_at(k / 14), lerp(0.0200, 0.0120, min(1.0, k / 4))) for k in range(15)]
    br.band(p, "dark", behind, [CHEST.normal(lerp(-24, 208, k / 14), y_at(k / 14)) for k in range(15)], 0.0300, 0.0050)
    for k, u in enumerate((0.35, 0.55, 0.75)):
        q, n = path(u), CHEST.normal(-90 + lerp(66, -62, u), lerp(1.3560, 1.0800, u))
        along = (path(u + 0.05) - path(u - 0.05)).normalized()
        up = n.cross(along)
        jar(p, frame(q + n * 0.0250, up if up.y > 0 else -up, n) @ Matrix.Scale(1.26, 4), k)


def jar(p, m, k=0):
    """Um frasco com um relâmpago lá dentro: copo de cobre, vidro com três arames e a tampa (`m`: Y para cima, Z para fora)."""
    mbox(p, "metal", sub(m, 0, -0.0060, -0.0140), (0.0260, 0.0180, 0.0100), 0.0030, 1)
    lathe(p, "rust", m, [(0.0, -0.0360), (0.0140, -0.0360), (0.0180, -0.0320), (0.0184, -0.0200), (0.0166, -0.0190), (0.0, -0.0240)], bn._lod(26, 12))
    mtube(p, "glow", sub(m, 0, -0.0215, 0), 0.0130, 0.0030, 22)
    lathe(p, "glass", m, [(0.0168, -0.0230), (0.0172, 0.0160), (0.0140, 0.0250), (0.0110, 0.0290)], bn._lod(26, 12))
    lathe(p, "rust", m, [(0.0100, 0.0250), (0.0150, 0.0250), (0.0154, 0.0340), (0.0110, 0.0380), (0.0, 0.0390)], bn._lod(26, 12))
    ball(p, "metal", at(m, 0, 0.0430, 0), 0.0056, 12)
    for i in range(3):
        a = math.radians(90 + 60 * (i * 2 - 2) + 60)
        c, s = math.cos(a), math.sin(a)
        ring_path(p, "metal", [at(m, 0.0180 * c, -0.0200, 0.0180 * s), at(m, 0.0182 * c, 0.0150, 0.0182 * s), at(m, 0.0146 * c, 0.0270, 0.0146 * s)], 0.0012, 5)
    flash(p, "spark" if k != 1 else "hazard", sub(m, 0, 0.0020, 0), 0.0200, 0.0080, 0.0004, 1.0 if k % 2 == 0 else -1.0)


STAR = Vector((0, 1.1960, 0.1860))
STAR_R = 0.3250
STAR_TURN = 45.0


def star_frame():
    """O referencial da estrela: Y local para trás (o eixo), Z local para cima."""
    return frame(STAR, (0, 0.05, 1), (0, 1, 0))


def back(p):
    """O suporte da estrela, com o isolador, e o para-raios embainhado de través."""
    c = Vector((0, STAR.y, 0))
    mbox(p, "dark", T(0, c.y, 0.1100), (0.1240, 0.1800, 0.0480), 0.0180, 3)
    mbox(p, "metal", T(0, c.y, 0.1330), (0.0860, 0.1240, 0.0120), 0.0050, 2)
    m = star_frame()
    porcelain(p, sub(m, 0, -0.0480, 0), 0.0350, 3, 0.0120)
    for s in (-1, 1):
        mbox(p, "rust", T(s * 0.0500, c.y, 0.1350), (0.0140, 0.0800, 0.0140), 0.0040, 2)
    sheath(p)


BLADE = ((-0.0340, 0.0500), (-0.0620, 0.1020), (-0.0700, 0.1500), (-0.0330, 0.1440), (-0.0480, 0.2060), (-0.0130, 0.1900), (0.0060, STAR_R), (0.0400, 0.2060), (0.0540, 0.1420), (0.0420, 0.0500))
CORE = ((-0.0230, 0.0560), (-0.0470, 0.1040), (-0.0540, 0.1330), (-0.0180, 0.1270), (-0.0330, 0.1850), (0.0000, 0.1700), (0.0080, 0.2600), (0.0270, 0.1980), (0.0400, 0.1390), (0.0300, 0.0560))


def star(p):
    """A estrela gigante: quatro lâminas de fio amarelo à volta do cubo aceso; no jogo gira quando chama a TROVOADA."""
    m = star_frame()
    for k in range(4):
        q = m @ Matrix.Rotation(math.radians(STAR_TURN + 90 * k), 4, "Y") @ Matrix.Rotation(math.radians(-90), 4, "X")
        # `q`: Y ao longo da lâmina, X de través, Z para trás.
        bn.prism(p, "hazard", q, BLADE, 0.0120, 0.0056)
        bn.prism(p, "dark", q, CORE, 0.0170, 0.0018)
        for z in (-0.0088, 0.0088):
            hose(p, [at(q, x, y, z) for x, y in ((0.0060, 0.0680), (-0.0060, 0.1180), (0.0130, 0.1240), (0.0060, 0.1840))], 0.0030, "glow", 6, 0.06)
    mtube(p, "dark", m, 0.0620, 0.0240, 44, bevel=0.004)
    mring(p, "rust", m, 0.0630, 0.0072, 46, 9)
    mtube(p, "label", sub(m, 0, 0.0110, 0), 0.0440, 0.0140, 38, bevel=0.004)
    mring(p, "glow", sub(m, 0, 0.0176, 0), 0.0330, 0.0034, 36, 6)
    dome(p, "rust", sub(m, 0, 0.0170, 0), 0.0240, 0.0120, 26)


ROD_A, ROD_B = Vector((-0.1500, 1.0100, 0.1180)), Vector((0.1720, 1.0760, 0.1180))


def sheath(p):
    """O para-raios que espeta no chão para chamar a trovoada: a bainha escura com cintas de cobre e o punho de porcelana."""
    d = ROD_B - ROD_A
    m = frame(ROD_A.lerp(ROD_B, 0.5), d, (0, 0, 1))
    ln = d.length
    for v, r_ in ((-0.5, 0.0170), (0.12, 0.0170)):
        mtube(p, "rust", sub(m, 0, v * ln + 0.0060, 0), r_, 0.0120, 22, bevel=0.002)
    mtube(p, "dark", sub(m, 0, -0.19 * ln, 0), 0.0145, 0.62 * ln, 20)
    mtube(p, "rust", sub(m, 0, -0.20 * ln, 0), 0.0162, 0.0090, 20, bevel=0.0016)
    mtube(p, "metal", sub(m, 0, 0.165 * ln, 0), 0.0230, 0.0070, 26, bevel=0.002)
    porcelain(p, sub(m, 0, 0.180 * ln, 0), 0.0165, 6, 0.0125)
    a = at(m, 0, 0.180 * ln + 0.0750, 0)
    rod(p, "metal", a, a + d.normalized() * 0.022, 0.0060, 12)
    ball(p, "metal", a + d.normalized() * 0.026, 0.0110, 18)
    for v in (-0.36, 0.02):
        mbox(p, "metal", sub(m, 0, v * ln, -0.0160), (0.0240, 0.0120, 0.0200), 0.0030, 1)


# ======================================================================================
# Lenço e pescoço
# ======================================================================================
def neck(p):
    rod(p, "dark", (0, 1.3950, 0.0140), (0, 1.4800, -0.0020), 0.0300, 24)
    for k in range(3):
        mring(p, "metal", frame(Vector((0, 1.4360 + 0.0130 * k, 0.0060 - 0.0024 * k)), (0, 1, -0.19)), 0.0300, 0.0036, 26, 6)


KNOT = Vector((-0.0560, 1.4100, 0.0740))


def scarf(p):
    """O lenço amarelo: duas voltas de pano vincado ao pescoço e duas pontas compridas que são raios a voar para trás."""
    for y, z, a, bf, bb, r_, tilt, turn in ((1.3980, 0.0110, 0.0820, 0.0860, 0.0760, 0.0240, 0.12, 0), (1.4240, 0.0050, 0.0600, 0.0680, 0.0580, 0.0210, -0.14, 60)):
        pts = []
        for d in range(0, 360, 12):
            c, s = math.cos(math.radians(d)), math.sin(math.radians(d))
            front_ = 1.0 + 0.12 * max(0.0, -s) ** 6           # o bico do lenço, à frente
            pts.append(Vector((a * c, y + a * tilt * math.cos(math.radians(d + turn)) - 0.0100 * max(0.0, -s) ** 6, z + (bf if s < 0 else bb) * s * front_)))
        loop_strap(p, "hazard", pts, r_)
    lathe(p, "hazard", T(0, 0, 0.0070), [(0.0700, 1.3960), (0.0560, 1.4260), (0.0330, 1.4360), (0.0310, 1.4200)], bn._lod(30, 14))
    ball(p, "hazard", KNOT, 0.0220, 20)
    streamer(p, Vector((-0.30, 0.06, 0.95)), Vector((0.62, 0.78, 0.14)), 0.5400, 0.0390)
    streamer(p, Vector((-0.10, -0.26, 0.96)), Vector((0.40, 0.88, 0.26)), 0.4000, 0.0330)


ZIG = ((0.00, 0.0, 0.70), (0.24, 0.52, 0.92), (0.285, -0.34, 1.0), (0.55, 0.50, 0.86), (0.595, -0.30, 0.80), (1.00, 0.30, 0.0))     # (ao comprido, desvio, largura)


def streamer(p, along, across_, length, half):
    """Uma ponta do lenço: a fita dobra-se em ziguezague, como um raio, e acaba em bico."""
    along = Vector(along).normalized()
    across_ = Vector(across_)
    across_ = (across_ - along * across_.dot(along)).normalized()
    n = along.cross(across_)
    lead, trail = [], []
    for s, off, w in ZIG:
        c = KNOT + along * (s * length) + across_ * (off * half)
        lead.append(c + across_ * half * w)
        trail.append(c - across_ * half * w)
    blade(p, "hazard", lead, trail, n, 0.0120, 0.5)
    mids = [a.lerp(b, 0.5) for a, b in zip(lead, trail)]
    ring_path(p, "trim", [m + n * 0.0064 for m in mids[:-1]] + [mids[-1].lerp(mids[-2], 0.3)], 0.0026, 5, 0.0010)


def loop_strap(p, role, pts, r_):
    """Uma volta do lenço: pano vincado, com uma aresta por fora."""
    n = len(pts)
    mid = sum(pts, Vector()) / n
    bm = bmesh.new()
    rings = []
    for c in pts:
        out = Vector((c.x - mid.x, 0, c.z - mid.z)).normalized()
        rings.append([bm.verts.new(c + out * (x * r_) + Y * (y * r_)) for x, y in ((0.95, -0.10), (0.42, 0.74), (-0.40, 0.92), (-0.70, 0.0), (-0.40, -0.92), (0.48, -0.80))])
    for i in range(n):
        a, b = rings[i], rings[(i + 1) % n]
        for k in range(6):
            bm.faces.new((a[k], a[(k + 1) % 6], b[(k + 1) % 6], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


# ======================================================================================
# Cabeça: o capuz, a fenda, a máscara e o relâmpago
# ======================================================================================
SKULL = Keel([(1.4440, 0, -0.0360, 0.0120, 0.0300, 0.0180), (1.4580, 0, -0.0280, 0.0420, 0.0660, 0.0440), (1.4860, 0, -0.0170, 0.0760, 0.0960, 0.0800), (1.5240, 0, -0.0080, 0.0970, 0.1080, 0.1040),
              (1.5700, 0, -0.0020, 0.1060, 0.1100, 0.1300), (1.6140, 0, 0.0020, 0.1050, 0.1060, 0.1660), (1.6500, 0, 0.0060, 0.0920, 0.0950, 0.1960), (1.6780, 0, 0.0120, 0.0690, 0.0740, 0.1960),
              (1.6960, 0, 0.0220, 0.0410, 0.0480, 0.1700), (1.7060, 0, 0.0400, 0.0140, 0.0200, 0.1200)], 1.95, 1.42)
FACE_Y, FACE_W, FACE_H = 1.5680, 0.1960, 0.0960
MID = Vector((0, 1.5700, 0.0))


def front(x, y, lift=0.0):
    """A frente da cabeça em (x, y)."""
    _cx, cz, a, bf, _bb = SKULL.row(y)
    q = Vector((x, y, cz - bf * max(0.0, 1 - min(1.0, abs(x) / a) ** SKULL.nf) ** (1 / SKULL.nf)))
    return q + (q - MID).normalized() * lift if lift else q


def brow(x):
    """O fio de cima da fenda (de -1 a 1): carregado ao meio, a subir para os cantos."""
    return 0.36 + 0.60 * abs(x) ** 1.25


def cheek(x):
    """O fio de baixo: encontra o de cima nos cantos, em bico."""
    return -0.60 + 1.56 * abs(x) ** 2.5


def slit(grow=0.0, count=72):
    """O contorno da fenda: dois cortes que se juntam em ponta, a subir para trás."""
    half = count // 2
    out = []
    for k in range(count):
        u = k / half
        x = 1 - 2 * u if u <= 1 else -1 + 2 * (u - 1)
        x = math.copysign(1 - (1 - abs(x)) ** 1.5 if abs(x) < 1 else 1.0, x) if abs(x) > 0.55 else x * (1 - 0.45 ** 1.5) / 0.55
        y = brow(x) if u <= 1 else cheek(x)
        out.append((x * (FACE_W / 2 + grow), FACE_Y + y * FACE_H / 2 + (grow if u <= 1 else -grow) * (1 - 0.7 * abs(x) ** 6)))
    return out


def screen(p, role="face"):
    pts = slit()
    n, rings = len(pts), 5
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    where, rows = {}, []
    for j in range(rings):
        k = 1 - j / rings
        row = []
        for x, y in pts:
            q = (x * k, FACE_Y + (y - FACE_Y) * k)
            v = bm.verts.new(front(q[0], q[1], 0.0020 + 0.0020 * (1 - k * k)))
            where[v] = q
            row.append(v)
        rows.append(row)
    mid = bm.verts.new(front(0, FACE_Y, 0.0040))
    where[mid] = (0.0, FACE_Y)
    for a, b in zip(rows, rows[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]))
    for k in range(n):
        bm.faces.new((rows[-1][k], rows[-1][(k + 1) % n], mid))
    for f in bm.faces:
        for loop in f.loops:
            x, y = where[loop.vert]
            loop[uv].uv = (0.5 - x / FACE_W, 0.5 + (y - FACE_Y) / FACE_H)
    bm.normal_update()
    bm.faces.ensure_lookup_table()
    if bm.faces[0].normal.z > 0:
        bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


EYE = ((-0.0210, -0.0070), (-0.0050, -0.0130), (0.0150, -0.0105), (0.0260, 0.0040), (0.0350, 0.0230), (0.0080, 0.0110), (-0.0190, 0.0000))


def preview_face(p):
    """Só para os renders: os olhos rasgados, de quem já viu o raio antes do trovão (no jogo é o shader)."""
    for s in (-1, 1):
        cx, cy = s * 0.0430, FACE_Y - 0.0010
        pts = [front(cx + s * x, cy + y, 0.0050) for x, y in EYE]
        inner = [front(cx + s * x, cy + y, 0.0020) for x, y in EYE]
        bm = bmesh.new()
        top, low = [bm.verts.new(q) for q in pts], [bm.verts.new(q) for q in inner]
        bm.faces.new(top)
        for k in range(len(top)):
            i = (k + 1) % len(top)
            bm.faces.new((top[k], top[i], low[i], low[k]))
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        bm.normal_update()
        p.add("glow", bm, ID)


def mask(p):
    """A máscara branca: um bico afiado do nariz ao queixo, com duas ranhuras em raio de cada lado."""
    def f(u, v):
        x = 2 * u - 1
        top, low = FACE_Y + cheek(abs(x) * 0.97) * FACE_H / 2 - 0.0085, lerp(1.4540, 1.5720, abs(x) ** 1.7)
        yy = lerp(min(low, top - 0.004), top, v)
        q = front(x * 0.0960, yy, 0.0050)
        return q + Vector((0, 0, -max(0.0, 1 - abs(x) / 0.42) * (0.0110 + 0.0090 * v)))
    for a, b in ((0.0, 0.5), (0.5, 1.0)):
        skin(p, "trim", ID, lambda u, v, a=a, b=b: f(lerp(a, b, u), v), MID, 0.0090, 0.0022, 13, 7)
    for s in (-1, 1):
        for k in range(2):
            zig = [f(0.5 + s * u, v) + Vector((0, 0, -0.0010)) for u, v in ((0.200 + 0.030 * k, 0.40 - 0.20 * k), (0.262 + 0.030 * k, 0.56 - 0.18 * k), (0.270 + 0.030 * k, 0.40 - 0.18 * k), (0.355 + 0.020 * k, 0.62 - 0.16 * k))]
            ring_path(p, "dark", zig, 0.0034, 5, 0.0014)


TAIL_AT = Vector((0, 1.6660, 0.2020))       # a ponta do capuz, onde o rabo de cavalo se prende


def tail(p):
    """O rabo de cavalo: um relâmpago amarelo debruado a cobre, preso por um anel na ponta do capuz, a voar para trás."""
    m = frame(TAIL_AT, (0, 0.24, 0.97), (1, 0, 0))
    mtube(p, "dark", sub(m, 0, -0.0140, 0), 0.0220, 0.0300, 24, bevel=0.004)
    mring(p, "rust", sub(m, 0, 0.0040, 0), 0.0220, 0.0070, 28, 8)
    along = Vector((-0.20, 0.36, 0.91)).normalized()            # para trás, um pouco para a esquerda e para cima
    up = (Y - along * along.y).normalized()
    up = (up + Vector((0.46, 0, 0))).normalized()                # deitado de lado, para se ver também de costas
    m = frame(TAIL_AT + along * 0.1620 + Vector((0, 0.0060, 0)), -along, up.cross(along))
    flash(p, "rust", m, 0.1900, 0.0220, 0.0080)
    flash(p, "hazard", sub(m, 0.0020, 0.0060, 0), 0.1580, 0.0320, 0.0100)


def ears(p):
    """As orelhas: duas lâminas em raio que saem das têmporas e varrem para trás e para cima."""
    for s in (-1, 1):
        q = lambda x, y, z, s=s: Vector((s * x, y, z))
        lead = [q(0.1120, 1.5400, -0.0300), q(0.1360, 1.6080, 0.0000), q(0.1530, 1.6680, 0.0400), q(0.1600, 1.6900, 0.0520), q(0.1880, 1.7840, 0.1360)]
        trail = [q(0.0940, 1.5180, 0.0360), q(0.1040, 1.5800, 0.0780), q(0.1080, 1.6260, 0.1060), q(0.1180, 1.6300, 0.0760), lead[-1]]
        n = flat_normal(lead, trail)
        edged(p, lead, trail, n if n.x * s > 0 else -n, 0.0180, "trim", "hazard", 0.62)
        m = frame(q(0.1080, 1.5420, 0.0060), (s, 0, 0), Y)
        mtube(p, "rust", m, 0.0210, 0.0150, 28, bevel=0.003)
        mtube(p, "metal", sub(m, 0, 0.0080, 0), 0.0140, 0.0080, 24, bevel=0.002)
        mtube(p, "glow", sub(m, 0, 0.0124, 0), 0.0072, 0.0020, 18)


def crest(p):
    """A crista: uma lâmina de aço ao meio do capuz, da testa à ponta de trás."""
    lead = [Vector((0, 1.6560, -0.0820)), Vector((0, 1.7080, -0.0260)), Vector((0, 1.7300, 0.0560)), Vector((0, 1.7300, 0.1300)), Vector((0, 1.7120, 0.2300))]
    trail = [Vector((0, 1.6300, -0.0800)), Vector((0, 1.6800, -0.0200)), Vector((0, 1.6900, 0.0600)), Vector((0, 1.6800, 0.1400)), lead[-1]]
    edged(p, lead, trail, (1, 0, 0), 0.0150, "shell", "trim", 0.60)


def headband(p):
    """A fita da testa, amarela, com a placa de aço em bico e o raio; atrás, o nó e as duas pontas afiadas."""
    y_at = lambda d: 1.6280 + 0.0140 * math.sin(math.radians(d))        # um pouco mais alta atrás
    for a, b in ((-179.0, -90.0), (-90.0, -1.0), (1.0, 90.0), (90.0, 179.0)):
        skin(p, "hazard", ID, lambda u, v, a=a, b=b: SKULL.point(lerp(a, b, u), y_at(lerp(a, b, u)) + 0.0125 * (2 * v - 1), 0.0040), MID, 0.0060, 0.0018, 14, 2)

    def plate(u, v):
        x = abs(2 * u - 1)
        low, high = lerp(1.5990, 1.6300, x ** 0.9), lerp(1.6680, 1.6450, x ** 0.8)
        return SKULL.point(-90 + 52 * (2 * u - 1), lerp(low, high, v), 0.0100 + 0.0050 * (1 - x))
    for a, b in ((0.0, 0.5), (0.5, 1.0)):
        skin(p, "metal", ID, lambda u, v, a=a, b=b: plate(lerp(a, b, u), v), MID, 0.0080, 0.0022, 9, 4)
    q = plate(0.5, 0.52)
    flash(p, "shell", facing(q + Vector((0, 0, -0.0010)), (0, 0.30, -1)), 0.0250, 0.0070)
    k = SKULL.point(90, 1.6200, 0.0000) + Vector((0, 0, 0.0040))
    ball(p, "hazard", k, 0.0150, 16)
    for dx, dy, long_ in ((-0.0520, -0.0560, 0.1500), (0.0140, -0.0900, 0.1240)):
        tip = k + Vector((dx, dy, long_))
        blade(p, "hazard", [k + Vector((0, 0.0100, 0)), k + Vector((dx * 0.5, dy * 0.34 + 0.0160, long_ * 0.55)), tip], [k + Vector((0, -0.0100, 0)), k + Vector((dx * 0.5, dy * 0.34 - 0.0130, long_ * 0.50)), tip], (1, 0.2, 0.3), 0.0090, 0.5)


def head(p, face_role="face"):
    solid(p, "shell", ID, SKULL, nu=56, nv=24)
    if face_role == "face":
        preview_face(p)
    screen(p, face_role)
    ring_tube(p, "dark", [front(x, y, 0.0022) for x, y in slit(0.0030)], 0.0048, 8)
    ring_tube(p, "shell", [front(x, y, 0.0004) for x, y in slit(0.0095)], 0.0056, 8)
    mask(p)
    headband(p)
    crest(p)
    ears(p)
    tail(p)
    # A nuca: três guelras acesas de cada lado, a apontar para trás.
    for s in (-1, 1):
        for k in range(3):
            vein(p, ID, SKULL, [(90 - s * d, 1.5760 - 0.0240 * k - y) for d, y in ((58, 0.0), (44, 0.0080), (46, 0.0010), (28, 0.0110))], 0.0036, "glow" if k == 1 else "dark")


# ======================================================================================
# Ombros e braços
# ======================================================================================
SLEEVE = Keel(rows_of([(-0.2060, 0.0310, 0.0350, 0.0400, 0), (-0.1600, 0.0350, 0.0420, 0.0480, 0), (-0.1000, 0.0380, 0.0470, 0.0540, 0), (-0.0400, 0.0370, 0.0450, 0.0500, 0), (-0.0200, 0.0320, 0.0380, 0.0420, 0)]), 1.7, 1.45)


FEATHERS = (       # as penas do ombro direito: (raiz de cima, raiz de baixo, ponta)
    ((0.2060, 1.3960, -0.0420), (0.2460, 1.3340, -0.0380), (0.3560, 1.4000, 0.1700)),
    ((0.2400, 1.3520, -0.0440), (0.2580, 1.2920, -0.0360), (0.3560, 1.3080, 0.1640)),
    ((0.2500, 1.3080, -0.0400), (0.2500, 1.2480, -0.0260), (0.3300, 1.2220, 0.1460)),
)
CAP = Keel([(1.2940, 0.2120, 0.0060, 0.0480, 0.0540, 0.0600), (1.3160, 0.2090, 0.0060, 0.0580, 0.0610, 0.0680), (1.3520, 0.2000, 0.0060, 0.0580, 0.0600, 0.0660), (1.3820, 0.1880, 0.0080, 0.0400, 0.0420, 0.0480), (1.3980, 0.1790, 0.0120, 0.0100, 0.0120, 0.0160)], 1.32, 1.32)


def shoulder(p, side):
    """O ombro: uma concha de arestas e, por fora, uma asa de três penas afiadas a varrer para trás."""
    flip_ = lambda q: Vector((q[0] * side, q[1], q[2]))
    F = limb(SHOULDER, ELBOW, side)
    ball(p, "dark", at(F, 0, 0, 0), 0.0440, 24)
    M = ID if side > 0 else S
    solid(p, "shell", M, CAP, nu=32, nv=9)
    ring_path(p, "hazard", on(M, *[CAP.point(d, 1.2960, 0.0010) for d in range(0, 361, 10)]), 0.0032, 6)
    for k, (a, b, tip) in enumerate(FEATHERS):
        a, b, tip = Vector(a), Vector(b), Vector(tip)
        n = flat_normal((a, tip), (b, tip))
        n = n if n.x > 0 else -n
        lead = [a, a.lerp(tip, 0.34) + Vector((0, 0.0110, 0)) + n * 0.0080, a.lerp(tip, 0.70) + Vector((0, 0.0080, 0)) + n * 0.0060, tip]
        trail = [b, b.lerp(tip, 0.46) + Vector((0, -0.0040, 0)) + n * 0.0080, b.lerp(tip, 0.58) + Vector((0, 0.0100, 0)) + n * 0.0060, tip]
        edged(p, [flip_(q) for q in lead], [flip_(q) for q in trail], flip_(n), 0.0210, "shell" if k != 1 else "trim", "hazard", 0.68)
    a, b, tip = (Vector(q) for q in FEATHERS[0])
    n = flat_normal((a, tip), (b, tip))
    n = n if n.x > 0 else -n
    m = a.lerp(b, 0.44).lerp(tip, 0.24) + n * 0.0215
    flash(p, "glow", frame(flip_(m), flip_((a - tip).normalized()), flip_(n)), 0.0270, 0.0050)


def upper_arm(p, side):
    F = limb(SHOULDER, ELBOW, side)
    ln = (SHOULDER - ELBOW).length
    ball(p, "dark", at(F, 0, 0, 0), 0.0360, 20)
    rod(p, "dark", at(F, 0, -0.010, 0), at(F, 0, -ln + 0.018, 0), 0.0230, 18)
    solid(p, "dark", F, SLEEVE, nu=30, nv=12)
    winding(p, "rust", F, SLEEVE, -0.1420, -0.1830, 6, 0.0036, 6, 0.0006, 24)
    for v in (-0.1350, -0.1900):
        ring_tube(p, "label", [(F @ SLEEVE.point(d, v, 0.0006).to_4d()).to_3d() for d in range(0, 360, 12)], 0.0046, 7)
    vein(p, F, SLEEVE, ((-24, -0.1220), (8, -0.1060), (-14, -0.0980), (14, -0.0780), (-6, -0.0720), (6, -0.0540)), 0.0030)


def elbow(p, F):
    R = F.to_3x3()
    mtube(p, "dark", sub(F, 0, 0, 0, rot=(0, 0, 90)), 0.0290, 0.050, 26, bevel=0.004)
    for s in (-1, 1):
        f = frame(at(F, s * 0.0270, 0, 0), R @ (X * s))
        mtube(p, "metal", f, 0.0260, 0.0080, 26, bevel=0.002)
        mtube(p, "rust", sub(f, 0, 0.0052, 0), 0.0170, 0.0050, 22, bevel=0.0016)
        mtube(p, "glow", sub(f, 0, 0.0082, 0), 0.0070, 0.0020, 16)
    # O esporão do cotovelo, virado para trás.
    lead = on(F, (0, 0.0100, 0.0220), (0, 0.0480, 0.0480), (0, 0.0860, 0.0920))
    trail = on(F, (0, -0.0340, 0.0240), (0, 0.0100, 0.0560), (0, 0.0860, 0.0920))
    edged(p, lead, trail, R @ X, 0.0240, "shell", "hazard", 0.62)


CUFF = Keel(rows_of([(-0.2180, 0.0320, 0.0370, 0.0380, 0), (-0.1700, 0.0360, 0.0430, 0.0440, 0), (-0.1000, 0.0380, 0.0450, 0.0470, 0), (-0.0340, 0.0330, 0.0390, 0.0400, 0)]), 1.7, 1.6)


def left_forearm(p, F):
    """O braço esquerdo: o cobre enrolado como uma ligadura, a chapa azul por fora e o radar das trovoadas no pulso."""
    R = F.to_3x3()
    rod(p, "dark", at(F, 0, -0.012, 0), at(F, 0, -0.226, 0), 0.0230, 18)
    solid(p, "dark", F, CUFF, lift=-0.0030, nu=28, nv=8)
    winding(p, "rust", F, CUFF, -0.0480, -0.2040, 19, 0.0043, 6, -0.0010, 22)
    for v in (-0.0400, -0.2110):
        ring_tube(p, "label", [(F @ CUFF.point(d, v, 0.0020).to_4d()).to_3d() for d in range(0, 360, 12)], 0.0054, 8)
    for k in range(3):          # as três lâminas do punho, viradas para o cotovelo
        v = -0.1720 + 0.0470 * k
        tip = (0.0300, v + 0.0900, 0.0960 - 0.006 * k)
        edged(p, on(F, (0.0220, v + 0.0220, 0.0260), (0.0270, v + 0.0560, 0.0560), tip), on(F, (0.0220, v - 0.0280, 0.0260), (0.0270, v + 0.0100, 0.0620), tip), R @ Vector((1, 0, -0.25)), 0.0120, "trim", "hazard", 0.60)
    plate = lambda u, v: CUFF.point(lerp(-46, 46, u) * (1 - 0.40 * v ** 2), lerp(-0.2160 + 0.0300 * abs(2 * u - 1), 0.0060 - 0.0460 * abs(2 * u - 1), v), 0.0080 + 0.0050 * (1 - abs(2 * u - 1)))
    skin(p, "shell", F, plate, Vector((0, -0.12, 0)), 0.0070, 0.0030, 10, 10)
    for u in (0.03, 0.97):
        ring_path(p, "trim", [(F @ (plate(u, v) + Vector((0.0004, 0, 0))).to_4d()).to_3d() for v in (0.02, 0.25, 0.5, 0.75, 0.98)], 0.0026, 6)
    ring_path(p, "glow", on(F, *[plate(u, v) + Vector((0.0012, 0, 0)) for u, v in ((0.50, 0.46), (0.36, 0.58), (0.60, 0.62), (0.44, 0.76), (0.56, 0.79), (0.50, 0.92))]), 0.0030, 5, 0.0014)
    q = (F @ (plate(0.5, 0.24) + Vector((0.0010, 0, 0))).to_4d()).to_3d()
    m = frame(q, R @ X, R @ Y)
    mtube(p, "metal", m, 0.0215, 0.0100, 30, bevel=0.0024)
    mtube(p, "screen", sub(m, 0, 0.0042, 0), 0.0175, 0.0030, 28)
    for r_ in (0.0070, 0.0130):
        mring(p, "glow", sub(m, 0, 0.0060, 0), r_, 0.0007, 26, 4)
    rod(p, "glow", at(m, 0, 0.0062, 0), at(m, 0.0110, 0.0062, 0.0110), 0.0011, 5)
    ball(p, "hazard", at(m, -0.0080, 0.0064, 0.0050), 0.0026, 8)


# ---- o antebraço direito: a Besta de Relâmpagos ----
# No referencial do antebraço (u para fora, v para o cotovelo, w para trás; com a arma em frente, w fica para
# baixo). `arm_motion(t)` leva da mão (0) à besta (1).
LN = (ELBOW - WRIST).length
PIVOT_V = -LN + 0.0440              # o eixo da lâmina do meio
GAP = 0.0330                        # meia folga entre as guardas
HEAD = 0.1420                       # do eixo à ponta da besta recolhida
LIMB_AT = Vector((0.0150, 0.1240, 0.0230))      # a charneira de um braço da besta (u, ao longo, para cima)
LIMB, TIP = 0.1120, 0.1020
LIMB_OPEN, TIP_OPEN = 66.0, 206.0
NOSE = 0.0560                       # quanto o cano avança


def flip(deg):
    """A lâmina do meio a rodar no eixo das guardas (referencial do antebraço)."""
    return about((0, PIVOT_V, 0), Matrix.Rotation(math.radians(deg), 4, "X"))


# O referencial da besta, já virada para a frente: X para fora, Y para trás ao longo do braço (a frente é -Y) e Z
# para baixo. As peças desenham-se assim e guardam-se viradas ao contrário.
STOW = flip(180.0).inverted()


def bow_frame(F):
    """O referencial onde se desenha a besta: a frente em +Y a partir do eixo, com o Z para cima, recolhida."""
    return F @ STOW @ T(0, PIVOT_V, 0) @ Matrix.Rotation(math.radians(180), 4, "X")


def forearm(model, side, sfx):
    F = limb(ELBOW, WRIST, side)
    p = model.part("antebraco" + sfx, "antebraco" + sfx)
    elbow(p, F)
    if side < 0:
        left_forearm(p, F)
        return
    R = F.to_3x3()
    mbox(p, "dark", sub(F, 0, -0.0230, 0), (0.0560, 0.0220, 0.0440), 0.0080, 2)
    for s in (-1, 1):           # as duas guardas do canivete: lâminas com um bico para a frente e outro para trás do cotovelo
        m = frame(at(F, s * (GAP + 0.0060), 0, 0), R @ Y, R @ (X * s))
        rail = [(-0.0220, -0.0100), (-0.0300, -0.0600), (-0.0270, -0.1500), (-0.0160, -0.2060), (0.0040, -0.2620), (0.0180, -0.2060), (0.0300, -0.1660), (0.0220, -0.1500), (0.0330, -0.0860), (0.0400, -0.0200), (0.0800, 0.0780), (0.0200, 0.0130)]
        face = [(-0.0140, -0.0220), (-0.0205, -0.0640), (-0.0185, -0.1440), (0.0010, -0.1580), (0.0150, -0.1440), (0.0240, -0.0840), (0.0310, -0.0100), (0.0460, 0.0260), (0.0140, 0.0010)]
        rail, face = [(-s * x, y) for x, y in rail], [(-s * x, y) for x, y in face]
        bn.prism(p, "hazard", m, rail, 0.0100, 0.0044)
        bn.prism(p, "shell", sub(m, 0, 0, 0.0030), face, 0.0110, 0.0024)
        ring_path(p, "glow", [at(m, -s * x, y, 0.0090) for x, y in ((0.0000, -0.1360), (-0.0080, -0.1080), (0.0060, -0.1020), (-0.0040, -0.0640), (0.0100, -0.0580), (0.0120, -0.0180), (0.0320, 0.0120))], 0.0032, 5, 0.0014)
        ax = frame(at(m, 0, PIVOT_V, 0.0040), R @ (X * s))
        mtube(p, "rust", sub(ax, 0, 0.0024, 0), 0.0190, 0.0090, 30, bevel=0.002)
        mtube(p, "metal", sub(ax, 0, 0.0070, 0), 0.0120, 0.0060, 24, bevel=0.0016)
        mtube(p, "glow", sub(ax, 0, 0.0104, 0), 0.0060, 0.0018, 16)
    for w in (-0.0210, 0.0210):
        rod(p, "metal", at(F, -GAP, -0.0320, w), at(F, GAP, -0.0320, w), 0.0054, 12)


def crossbow(model, side, sfx):
    """As peças que se mexem: a lâmina do meio com a coronha, os braços, as pontas, o cano, a seta e a corda."""
    if side < 0:
        return
    F = limb(ELBOW, WRIST, side)
    bone = "antebraco" + sfx
    part = lambda name: model.part(name + sfx, bone)
    B = bow_frame(F)
    R = B.to_3x3()
    p = part("lamina")
    ax = frame(at(B, 0, 0, 0), R @ X)
    mtube(p, "dark", ax, 0.0170, 2 * GAP - 0.0030, 26, bevel=0.003)
    mtube(p, "rust", ax, 0.0192, 0.0240, 26, bevel=0.002)
    mbox(p, "dark", sub(B, 0, -0.0240, 0), (0.0360, 0.0260, 0.0360), 0.0080, 2)            # o punho, onde a mão assenta
    mbox(p, "dark", sub(B, 0, 0.0660, 0), (0.0420, 0.1180, 0.0260), 0.0070, 2)
    mbox(p, "shell", sub(B, 0, 0.0640, -0.0110), (0.0480, 0.1080, 0.0150), 0.0060, 2)
    for k in range(3):
        mbox(p, "glow", sub(B, 0, 0.0360 + 0.0260 * k, -0.0186), (0.0220 - 0.0040 * k, 0.0060, 0.0016), 0.0005, 1)
    mbox(p, "metal", sub(B, 0, 0.0660, 0.0140), (0.0100, 0.1160, 0.0060), 0.0020, 1)        # a calha da seta
    for s in (-1, 1):
        mtube(p, "metal", frame(at(B, s * LIMB_AT.x, LIMB_AT.y, 0.0190), R @ Z), 0.0110, 0.0160, 20, bevel=0.002)
        mtube(p, "glow", frame(at(B, s * LIMB_AT.x, LIMB_AT.y, 0.0300), R @ Z), 0.0050, 0.0014, 14)
    for i, s in enumerate((1, -1)):
        arm_blade(part(f"arco{i}"), B, s)
        tip_blade(part(f"ponta{i}"), B, s)
    p = part("cano")
    nose(p, B)
    p = part("seta")
    arrow(p, B)
    p = part("corda")
    string(p, B)


def arm_blade(p, B, s):
    """Um braço da besta, recolhido para trás ao longo da coronha."""
    q = sub(B, s * LIMB_AT.x, LIMB_AT.y, LIMB_AT.z)
    poly = [(0.0120, 0.0080), (0.0145, -0.0300), (0.0130, -0.0760), (0.0090, -LIMB - 0.0080), (-0.0080, -LIMB - 0.0080), (-0.0110, -0.0900), (-0.0060, -0.0860), (-0.0110, -0.0480), (-0.0110, 0.0080)]
    poly = [(s * x, y) for x, y in poly]
    bn.prism(p, "trim", q, poly if s > 0 else poly[::-1], 0.0070, 0.0020)
    face = [(0.0080, -0.0100), (0.0100, -0.0320), (0.0085, -0.0740), (0.0050, -0.0980), (-0.0040, -0.0960), (-0.0050, -0.0140)]
    face = [(s * x, y) for x, y in face]
    bn.prism(p, "shell", sub(q, 0, 0, 0.0020), face if s > 0 else face[::-1], 0.0060, 0.0012)
    mtube(p, "rust", frame(at(q, 0, -LIMB, 0.0), B.to_3x3() @ Z), 0.0080, 0.0130, 18, bevel=0.0016)


def tip_blade(p, B, s):
    """A ponta que se desdobra, com o isolador e a bola de onde salta a corda."""
    q = sub(B, s * LIMB_AT.x, LIMB_AT.y - LIMB, LIMB_AT.z - 0.0064)
    poly = [(0.0120, -0.0070), (0.0140, 0.0260), (0.0100, 0.0640), (0.0030, TIP), (-0.0050, TIP - 0.0060), (-0.0100, 0.0560), (-0.0050, 0.0520), (-0.0110, 0.0200), (-0.0100, -0.0070)]
    poly = [(s * x, y) for x, y in poly]
    bn.prism(p, "trim", q, poly[::-1] if s > 0 else poly, 0.0056, 0.0016)
    c = at(q, -s * 0.0010, TIP - 0.0030, 0)
    ball(p, "rust", c, 0.0074, 14)
    ball(p, "glow", at(q, -s * 0.0010, TIP + 0.0050, 0), 0.0050, 12)


def nose(p, B):
    """O cano: três anéis de bobina, cada um mais pequeno, e a boca acesa."""
    m = sub(B, 0, 0.1160, 0.0010)
    mtube(p, "metal", sub(m, 0, -0.0220, 0), 0.0112, 0.0960, 22, bevel=0.002)          # comprido, para não se soltar da coronha
    for k, (y, r_) in enumerate(((0.0040, 0.0190), (0.0140, 0.0175), (0.0230, 0.0160))):
        mring(p, "rust" if k != 1 else "label", sub(m, 0, y, 0), r_ - 0.0030, 0.0046, 28, 8)
    lathe(p, "metal", m, [(0.0070, 0.0250), (0.0140, 0.0250), (0.0120, 0.0330), (0.0080, 0.0330), (0.0070, 0.0290), (0.0070, 0.0250)], 24)
    mtube(p, "glow", sub(m, 0, 0.0270, 0), 0.0072, 0.0020, 18)


def arrow(p, B):
    """A seta de luz, na calha."""
    m = sub(B, 0, 0, 0.0250)
    zig = [(0.0, 0.0050), (0.0050, 0.0300), (-0.0050, 0.0480), (0.0040, 0.0760), (-0.0040, 0.0960), (0.0, 0.1360)]
    hose(p, [at(m, x, y, 0) for x, y in zig], 0.0030, "glow", 6, 0.05)
    bn.prism(p, "glow", m, [(-0.0100, 0.1320), (0.0100, 0.1320), (0.0, 0.1700)], 0.0050, 0.0008)


def limb_turn(s, opened, unfolded):
    """Onde ficam o braço e a ponta do lado `s`, no referencial da besta."""
    a = about((s * LIMB_AT.x, LIMB_AT.y, 0), Matrix.Rotation(math.radians(s * LIMB_OPEN * opened), 4, "Z"))
    b = a @ about((s * LIMB_AT.x, LIMB_AT.y - LIMB, 0), Matrix.Rotation(math.radians(-s * TIP_OPEN * unfolded), 4, "Z"))
    return a, b


def string(p, B):
    """A corda: um arco elétrico da ponta de cada braço até à noz, atrás da seta."""
    nock = Vector((0, 0.0040, 0.0250))
    for s in (-1, 1):
        _a, b = limb_turn(s, 1.0, 1.0)
        tip = b @ Vector((s * LIMB_AT.x - s * 0.0010, LIMB_AT.y - LIMB + TIP + 0.0050, LIMB_AT.z - 0.0064))
        side = (tip - nock).normalized().cross(Z)
        pts = [nock.lerp(tip, k / 6) + side * (0.0050 * (1 if k % 2 else -1) if 0 < k < 6 else 0.0) for k in range(7)]
        ring_path(p, "glow", [at(B, *q) for q in pts], 0.0030, 6)


# ---- as mãos ----
PRONATION = 24.0


def hand_frame(side, pronation=PRONATION):
    return limb(WRIST, WRIST - (ELBOW - WRIST), side) @ Matrix.Rotation(math.radians(pronation), 4, "Y") @ Matrix.Scale(HAND, 4)


def hand_rest(side, pose="solta"):
    return bt.hand_shape(hand_frame(side), bt.POSES[pose])


def phalanx(p, m, length, width, height, last):
    """Um gomo de luva escura, com a chapa azul nas costas e a ponta branca."""
    mtube(p, "metal", sub(m, rot=(90, 0, 0)), height * 0.36, width * 1.02, 12)
    c = sub(m, 0, -length / 2, 0)
    mbox(p, "dark", c, (height * 0.96, length * 0.98, width * 0.96), 0.0066 if last else 0.0052, 3)
    mbox(p, "trim" if last else "shell", sub(c, height * 0.32, 0.0, 0), (height * 0.46, length * 0.72, width * 0.86), 0.0044, 2)


def hand(model, side, sfx, pose="solta"):
    """A luva do ninja: escura, com chapas azuis, o punho de cobre e o raio nas costas da mão."""
    bone = "mao" + sfx
    rest = hand_rest(side, pose)
    H = rest["palma"]
    p = model.part("palma" + sfx, bone)
    mtube(p, "dark", sub(H, 0, 0.0020, 0), 0.0200, 0.034, 20, bevel=0.003)
    mring(p, "rust", sub(H, 0, -0.0070, 0), 0.0200, 0.0044, 26, 7)
    palm = sub(H, 0, -0.056, 0)
    mbox(p, "dark", palm, (0.0340, 0.0740, 0.0820), 0.0120, 3)
    mbox(p, "shell", sub(palm, 0.0150, 0.0030, 0), (0.0120, 0.0560, 0.0720), 0.0056, 2)
    flash(p, "hazard", frame(at(palm, 0.0218, 0.0030, 0), H.to_3x3() @ Y, H.to_3x3() @ X), 0.0200, 0.0030)
    for i, lengths in enumerate(br.DIGITS):
        for k, length in enumerate(lengths):
            phalanx(model.part(f"dedo{i}{k}{sfx}", bone), rest[f"dedo{i}{k}"], length, 0.0180, 0.0176, k == 2)
    p = model.part("polegar0" + sfx, bone)
    mbox(p, "dark", sub(rest["polegar0"], 0, -0.015, 0), (0.0186, 0.034, 0.0206), 0.0072, 3)
    for k, length in enumerate(br.THUMB):
        phalanx(model.part(f"polegar{k + 1}{sfx}", bone), rest[f"polegar{k + 1}"], length, 0.0192, 0.0182, k == 1)


# Os instantes da transformação (0 = mão, 1 = besta).
FIST_AT, FLIP_AT = (0.0, 0.14), (0.16, 0.46)
LIMBS_AT, TIPS_AT, NOSE_AT = (0.46, 0.68), (0.58, 0.80), (0.66, 0.86)
SPARK_AT = 0.86                     # quando saltam a seta e a corda
SHOW = {"seta": SPARK_AT, "corda": SPARK_AT}


def arm_motion(t, side=1, pose="solta", fire=0.0):
    """A transformação do braço direito: {peça: deslocação}, em coordenadas do corpo em repouso."""
    F = limb(ELBOW, WRIST, side)
    Fi = F.inverted()
    fist = ease(t, *FIST_AT)
    turn = flip(180.0 * ease(t, *FLIP_AT, 0.10))
    B = bow_frame(F)
    Bi = B.inverted()
    M = F @ turn @ Fi               # tudo o que vai na lâmina
    out = {"lamina": M}
    for i, s in enumerate((1, -1)):
        a, b = limb_turn(s, ease(t, *LIMBS_AT, 0.08) - 0.10 * fire, ease(t, *TIPS_AT, 0.08))
        out[f"arco{i}"], out[f"ponta{i}"] = M @ B @ a @ Bi, M @ B @ b @ Bi
    out["cano"] = M @ B @ T(0, NOSE * ease(t, *NOSE_AT) - 0.020 * fire, 0) @ Bi
    out["seta"], out["corda"] = M, M
    H = F @ turn @ T(0, -LN, 0) @ Matrix.Rotation(math.radians(lerp(PRONATION, 0.0, fist)), 4, "Y") @ Matrix.Scale(HAND, 4)
    now, rest = bt.hand_shape(H, bt.mix_pose(pose, "punho", fist)), hand_rest(side)
    for name in rest:
        out[name] = now[name] @ rest[name].inverted()
    return out


# ======================================================================================
# Pernas
# ======================================================================================
DRUM_R = 0.0540
THIGH = Keel(rows_of([(-0.3560, 0.0360, 0.0430, 0.0420, 0), (-0.3100, 0.0420, 0.0540, 0.0500, 0), (-0.2300, 0.0500, 0.0680, 0.0600, -0.003), (-0.1400, 0.0530, 0.0720, 0.0640, -0.004), (-0.0850, 0.0490, 0.0640, 0.0580, -0.002), (-0.0560, 0.0380, 0.0460, 0.0440, 0)]), 1.42, 1.75)
SHIN = Keel(rows_of([(-0.3300, 0.0260, 0.0300, 0.0290, 0.002), (-0.2800, 0.0300, 0.0360, 0.0340, 0.004), (-0.2000, 0.0370, 0.0440, 0.0410, 0.008), (-0.1200, 0.0410, 0.0480, 0.0440, 0.010), (-0.0600, 0.0380, 0.0440, 0.0410, 0.006), (-0.0400, 0.0330, 0.0380, 0.0360, 0.003)]), 1.42, 1.9)


def spring_hip(p, F, side):
    """A anca: o tambor de aço com a mola em espiral de cobre, à vista por fora, e o cubo aceso."""
    R = F.to_3x3()
    out = Vector((side, 0.0, -0.20)).normalized()
    m = frame(at(F, 0.0, 0, 0), out)
    lathe(p, "metal", m, [(0.0, -0.0190), (DRUM_R - 0.004, -0.0190), (DRUM_R, -0.0150), (DRUM_R, 0.0180), (DRUM_R - 0.0050, 0.0200), (DRUM_R - 0.0070, 0.0180), (DRUM_R - 0.0070, 0.0060), (0.0, 0.0060)], bn._lod(48, 20))
    mring(p, "shell", m, DRUM_R, 0.0060, 50, 9)
    mtube(p, "dark", sub(m, 0, 0.0070, 0), DRUM_R - 0.0075, 0.0024, 40)
    pts = []
    turns, n = 3.25, bn._lod(96, 44)
    for k in range(n + 1):
        a, r_ = math.tau * turns * k / n, lerp(0.0120, DRUM_R - 0.0110, k / n)
        pts.append(at(m, r_ * math.cos(a), 0.0125, r_ * math.sin(a)))
    ring_path(p, "rust", pts, 0.0033, 6)
    mtube(p, "metal", sub(m, 0, 0.0130, 0), 0.0135, 0.0150, 24, bevel=0.003)
    mtube(p, "glow", sub(m, 0, 0.0212, 0), 0.0075, 0.0022, 18)
    # O esporão da anca: a lâmina que corta o ar por trás do tambor.
    tip = (0.0180, 0.0560, 0.1460)
    edged(p, on(F, (0.0060, 0.0500, 0.0300), (0.0140, 0.0560, 0.0860), tip), on(F, (0.0060, -0.0220, 0.0540), (0.0140, 0.0200, 0.0880), tip), R @ X, 0.0140, "shell", "hazard", 0.64)


def thigh(p, side):
    """A coxa: por baixo do tambor, o calção escuro de pano, a chapa azul à frente e, na direita, o coldre dos punhais."""
    F = limb(HIP, KNEE, side)
    ln = (HIP - KNEE).length
    R = F.to_3x3()
    spring_hip(p, F, side)
    # O berço do tambor: uma meia-lua que o abraça por baixo e entra na coxa.
    cup = lambda u, v: Vector((lerp(-0.0230, 0.0230, v), 0, 0)) + Vector((0, math.sin(math.radians(lerp(-168, -12, u))), math.cos(math.radians(lerp(-168, -12, u))))) * (DRUM_R + 0.0170)
    skin(p, "trim", F, cup, Vector((0, 0, 0)), 0.0090, 0.0030, 18, 3)
    mbox(p, "metal", sub(F, 0, -0.0800, 0), (0.0420, 0.0300, 0.0460), 0.0100, 3)
    solid(p, "dark", F, THIGH, nu=36, nv=26)
    def plate(u, v):
        x = abs(2 * u - 1)
        return THIGH.point(-90 + 62 * (2 * u - 1) * (0.42 + 0.58 * math.sin(math.pi * min(1.0, 0.16 + 0.62 * v)) ** 0.8), lerp(-0.3420 + 0.0640 * x, -0.0820 - 0.0300 * x, v), 0.0060 + 0.0040 * (1 - x))
    for a, b in ((0.0, 0.5), (0.5, 1.0)):          # duas faces com a aresta ao meio
        skin(p, "shell", F, lambda u, v, a=a, b=b: plate(lerp(a, b, u), v), Vector((0, -0.2, 0)), 0.0080, 0.0022, 8, 12)
    ring_path(p, "trim", on(F, *[plate(0.5, k / 10) + Vector((0, 0, -0.0010)) for k in range(11)]), 0.0032, 5)
    for u0 in (0.72, 0.28):
        z_ = 1 if u0 > 0.5 else -1
        ring_path(p, "glow", on(F, *[plate(u0 + z_ * du, v) + Vector((z_ * 0.0010, 0, -0.0010)) for du, v in ((0.02, 0.24), (0.12, 0.40), (0.00, 0.45), (0.12, 0.62), (0.02, 0.66), (0.10, 0.84))]), 0.0032, 5, 0.0014)
    # A barbatana de trás, junto ao joelho.
    tip = (0.0240, -0.1500, 0.1160)
    edged(p, on(F, (0.0160, -0.1760, 0.0520), (0.0220, -0.1600, 0.0800), tip), on(F, (0.0160, -0.2900, 0.0440), (0.0220, -0.2200, 0.0720), tip), R @ Vector((1, 0, -0.2)), 0.0140, "shell", "hazard", 0.64)
    for v in (-0.1220, -0.2620):          # as ligaduras que prendem a chapa
        pts = [(F @ THIGH.point(d, v + 0.004 * math.sin(math.radians(d)), 0.0010).to_4d()).to_3d() for d in range(-24, 212, 14)]
        ns = [(R @ THIGH.normal(d, v)).normalized() for d in range(-24, 212, 14)]
        br.band(p, "label", pts, ns, 0.0170, 0.0034)
    if side > 0:
        q, n = on_body(F, THIGH, 4, -0.1960, 0.0060)
        m = frame(q, R @ Y, n)
        mbox(p, "metal", m, (0.0620, 0.0560, 0.0140), 0.0040, 2)
        for k in range(3):
            c = sub(m, -0.0190 + 0.0190 * k, 0.0260, 0.0030)
            rod(p, "label", at(c, 0, 0, 0), at(c, 0, 0.0420, 0), 0.0050, 10)
            mring(p, "metal", frame(at(c, 0, 0.0490, 0), n), 0.0072, 0.0020, 18, 6)
            bn.prism(p, "trim", sub(c, 0, -0.0580, 0.0030), [(-0.0070, 0.0100), (0.0070, 0.0100), (0.0, -0.0230)], 0.0050, 0.0012)
    for u in (-0.0290, 0.0290):
        mbox(p, "metal", sub(F, u, -ln + 0.016, 0), (0.0110, 0.060, 0.0440), 0.0050, 3)


def shin(p, side):
    """A canela: o joelho de disco com a chapa em bico, o cobre enrolado e, atrás, a lâmina de corrida."""
    F = limb(KNEE, ANKLE, side)
    ln = (KNEE - ANKLE).length
    R = F.to_3x3()
    mtube(p, "dark", sub(F, 0, 0, 0, rot=(0, 0, 90)), 0.0320, 0.046, 28, bevel=0.004)
    for s in (-1, 1):
        f = frame(at(F, s * 0.0360, 0, 0), R @ (X * s))
        mtube(p, "rust", f, 0.0240, 0.0080, 26, bevel=0.002)
        mtube(p, "glow", sub(f, 0, 0.0046, 0), 0.0080, 0.0018, 16)
    # A joelheira: um bico que sobe à frente da coxa, de arestas vivas.
    peak = [(0, 0.0980, -0.0680), (-0.0370, 0.0100, -0.0330), (0.0370, 0.0100, -0.0330), (0, -0.0640, -0.0520), (0, 0.0060, -0.0760), (-0.0240, -0.0300, -0.0340), (0.0240, -0.0300, -0.0340), (0, 0.0500, -0.0400), (0, -0.0300, -0.0300)]
    bn.hull(p, "hazard", F, peak)
    bn.hull(p, "shell", F, [(x * 0.80, 0.0060 + (y - 0.0060) * 0.80, z - 0.0052) for x, y, z in peak])
    solid(p, "dark", F, SHIN, lift=-0.0020, nu=30, nv=14)
    winding(p, "rust", F, SHIN, -0.1080, -0.2880, 20, 0.0046, 6, 0.0, 24)
    for v in (-0.1000, -0.2960):
        ring_tube(p, "label", [(F @ SHIN.point(d, v, 0.0030).to_4d()).to_3d() for d in range(0, 360, 12)], 0.0056, 8)

    def guard(u, v):
        x = abs(2 * u - 1)
        return SHIN.point(-90 + 46 * (2 * u - 1) * (0.55 + 0.45 * v), lerp(-0.3240 + 0.0560 * x, -0.0560 - 0.0240 * x, v), 0.0090 + 0.0050 * (1 - x))
    for a, b in ((0.0, 0.5), (0.5, 1.0)):
        skin(p, "shell", F, lambda u, v, a=a, b=b: guard(lerp(a, b, u), v), Vector((0, -0.17, 0)), 0.0080, 0.0022, 7, 12)
    # O fio da canela: uma lâmina amarela ao longo da quilha, de quem corta o vento a correr.
    keel = [guard(0.5, k / 8) for k in range(9)]
    edge_ = [q + Vector((0, 0, -0.0130 * math.sin(math.pi * (0.10 + 0.80 * k / 8)))) for k, q in enumerate(keel)]
    blade(p, "hazard", on(F, *edge_[::-1]), on(F, *[q + Vector((0, 0, 0.0100)) for q in keel[::-1]]), R @ X, 0.0080, 0.6)
    for u0 in (0.76, 0.24):
        z_ = 1 if u0 > 0.5 else -1
        ring_path(p, "glow", on(F, *[guard(u0 + z_ * du, v) + Vector((z_ * 0.0010, 0, -0.0010)) for du, v in ((0.00, 0.20), (0.10, 0.38), (-0.02, 0.43), (0.10, 0.62), (0.00, 0.66), (0.08, 0.86))]), 0.0028, 5, 0.0012)
    # A lâmina de corrida: uma mola de aço, do joelho ao calcanhar, a fazer a barriga da perna.
    pts = [Vector((0, -0.0330, 0.0360)), Vector((0, -0.0900, 0.0700)), Vector((0, -0.1500, 0.0800)), Vector((0, -0.2200, 0.0660)), Vector((0, -0.2900, 0.0420)), Vector((0, -ln + 0.0200, 0.0300))]
    ns = [Vector((0, 0.5, 1)), Vector((0, 0.2, 1)), Vector((0, 0, 1)), Vector((0, -0.2, 1)), Vector((0, -0.3, 1)), Vector((0, -0.1, 1))]
    fine = [(F @ v_.to_4d()).to_3d() for v_ in pts]
    lock(p, "metal", fine, [R @ n for n in ns], 0.0400, 0.0070, 0.62, 8)
    # Os dois esporões da barriga da perna, para trás e para cima.
    for v, k in ((-0.1080, 1.0), (-0.1860, 0.78)):
        tip = (0, v + 0.0560 * k, 0.0800 + 0.0920 * k)
        edged(p, on(F, (0, v + 0.0240, 0.0720), (0, v + 0.0330 * k, 0.0720 + 0.0440 * k), tip), on(F, (0, v - 0.0500, 0.0700), (0, v - 0.0060, 0.0720 + 0.0400 * k), tip), R @ X, 0.0150, "shell", "hazard", 0.62)
    mtube(p, "metal", sub(F, 0, -ln + 0.0280, 0), 0.0215, 0.056, 22, bevel=0.003)


G = -ANKLE.y
SOLE_V = G + 0.026
TOE_HINGE = (G + 0.034, -0.0960)


class Shoe:
    """Uma peça de calçado: secções (w, meio, meia largura, altura acima da sola)."""

    def __init__(self, rows, n=2.4):
        self.rows, self.n = rows, n
        self.ws = [r[0] for r in rows]

    def at(self, w):
        return [br._hermite(self.ws, [r[k] for r in self.rows], w) for k in (1, 2, 3)]

    def point(self, deg, w, lift=0.0):
        def raw(d, ww):
            c0, a, h = self.at(ww)
            c, s = math.cos(math.radians(d)), math.sin(math.radians(d))
            e = 2 / self.n
            return Vector((c0 + math.copysign(abs(c) ** e, c) * a, SOLE_V + max(0.0, s) ** e * h, ww))
        q = raw(deg, w)
        if not lift:
            return q
        n = (raw(deg + 1, w) - raw(deg - 1, w)).cross(raw(deg, min(self.ws[-1], w + 0.002)) - raw(deg, max(self.ws[0], w - 0.002)))
        c = Vector((self.at(w)[0], SOLE_V, w))
        if n.length < 1e-14:
            n = q - c + Vector((0, 1e-4, 0))
        n = n if n.dot(q - c) > 0 else -n
        return q + n.normalized() * lift

    def part(self, p, role, F, w0, w1, lift=0.0, thick=0.008, cut=0.0030, degs=(1, 179), nu=18, nv=10):
        mid = (w0 + w1) / 2
        skin(p, role, F, lambda s, t: self.point(lerp(degs[0], degs[1], s), lerp(w0, w1, t), lift), Vector((self.at(mid)[0], SOLE_V - 0.004, mid)), thick, cut, nu, nv)

    def sole(self, p, role, F, w0, w1, v0, v1, grow=0.004, cut=0.004, n=14):
        """A sola, um pouco maior do que a peça, de arestas quebradas."""
        ws = [lerp(w0, w1, k / n) for k in range(n + 1)]
        poly = [(self.at(w)[0] + self.at(w)[1] + grow, w) for w in ws] + [(self.at(w)[0] - self.at(w)[1] - grow, w) for w in reversed(ws)]
        mid = Vector((sum(q[0] for q in poly) / len(poly), sum(q[1] for q in poly) / len(poly)))
        bm = bmesh.new()
        rows = []
        for v, inset in ((v0, cut), (v0 + cut, 0.0), (v1 - cut * 0.6, 0.0), (v1, cut * 0.6)):
            row = []
            for u, w in poly:
                d = Vector((u, w)) - mid
                k = 1 - inset / max(0.02, d.length)
                row.append(bm.verts.new((mid.x + d.x * k, v, mid.y + d.y * k)))
            rows.append(row)
        m = len(poly)
        for a, b in zip(rows, rows[1:]):
            for k in range(m):
                bm.faces.new((a[k], a[(k + 1) % m], b[(k + 1) % m], b[k]))
        bm.faces.new(rows[0])
        bm.faces.new(rows[-1])
        bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-5)
        bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
        p.add(role, bm, F)


HEEL = Shoe(n=1.8, rows=[(-0.0960, 0.0, 0.0480, 0.0480), (-0.0600, 0.0, 0.0440, 0.0620), (-0.0200, 0.0, 0.0400, 0.0780), (0.0200, 0.0, 0.0390, 0.0800), (0.0500, 0.0, 0.0400, 0.0660), (0.0720, 0.0, 0.0340, 0.0460), (0.0830, 0.0, 0.0200, 0.0220), (0.0880, 0.0, 0.0020, 0.0030)])
# O pé tabi: o dedo grande (do lado de dentro) à parte dos outros.
BIG = Shoe(n=1.55, rows=[(-0.2340, -0.0330, 0.0012, 0.0016), (-0.2200, -0.0332, 0.0070, 0.0110), (-0.1980, -0.0334, 0.0140, 0.0240), (-0.1700, -0.0325, 0.0186, 0.0370), (-0.1350, -0.0300, 0.0200, 0.0450), (-0.0960, -0.0270, 0.0215, 0.0520)])
REST = Shoe(n=1.55, rows=[(-0.2160, 0.0200, 0.0012, 0.0016), (-0.2020, 0.0215, 0.0090, 0.0120), (-0.1800, 0.0240, 0.0190, 0.0250), (-0.1540, 0.0250, 0.0265, 0.0370), (-0.1240, 0.0235, 0.0290, 0.0450), (-0.0960, 0.0205, 0.0280, 0.0520)])


def foot(p, side):
    """O pé tabi: pano escuro, a chapa azul por cima, a presilha branca e a sola de borracha fina."""
    F = bn.foot_frame(side, LEG)
    hv, hw = TOE_HINGE
    HEEL.sole(p, "rubber", F, hw + 0.002, 0.0880, G, G + 0.012)
    HEEL.sole(p, "hazard", F, hw + 0.002, 0.0880, G + 0.0125, G + 0.0185, 0.0040, 0.002)
    HEEL.sole(p, "rubber", F, hw + 0.002, 0.0880, G + 0.0185, SOLE_V + 0.003, 0.0026, 0.003)
    bn.hull(p, "dark", F, [HEEL.point(d, w, -0.006) for w in (hw + 0.010, -0.034, 0.0, 0.034, 0.066) for d in (2, 40, 90, 140, 178)])
    HEEL.part(p, "dark", F, hw + 0.0025, 0.0876, 0.0, 0.008, 0.0030, nv=14)
    HEEL.part(p, "shell", F, hw + 0.0060, -0.0220, 0.0040, 0.007, 0.0028, (38, 142), 12, 7)
    HEEL.part(p, "shell", F, 0.0360, 0.0820, 0.0040, 0.007, 0.0028, (24, 156), 14, 6)
    for w in (-0.0120, 0.0060):
        hose(p, [(F @ HEEL.point(d, w + 0.010 * math.sin(math.radians(d)), 0.0010).to_4d()).to_3d() for d in range(6, 176, 13)], 0.0044, "label", 7)
    R = F.to_3x3()
    tip = (0, G + 0.1060, 0.1660)               # o esporão do calcanhar
    edged(p, on(F, (0, G + 0.0840, 0.0600), (0, G + 0.0900, 0.1100), tip), on(F, (0, G + 0.0320, 0.0800), (0, G + 0.0560, 0.1120), tip), R @ X, 0.0160, "shell", "hazard", 0.62)
    ax = sub(F, 0, 0, 0, rot=(0, 0, 90))
    mtube(p, "dark", ax, 0.0240, 0.058, 24, bevel=0.003)
    for s in (-1, 1):
        f = frame(at(F, s * 0.0330, 0, 0), F.to_3x3() @ (X * s))
        mtube(p, "rust", f, 0.0190, 0.0070, 22, bevel=0.002)
        mtube(p, "metal", sub(f, 0, 0.0046, 0), 0.0100, 0.0040, 16, bevel=0.001)


def toe(p, side):
    F = bn.foot_frame(side, LEG)
    hv, hw = TOE_HINGE
    for shoe in (BIG, REST):
        tip = shoe.ws[0]
        shoe.sole(p, "rubber", F, tip, hw - 0.002, G, G + 0.012, 0.0024)
        shoe.sole(p, "hazard", F, tip, hw - 0.002, G + 0.0125, G + 0.0185, 0.0026, 0.002)
        shoe.sole(p, "rubber", F, tip, hw - 0.002, G + 0.0185, SOLE_V + 0.003, 0.0014, 0.003)
        shoe.part(p, "dark", F, tip + 0.0004, hw - 0.0024, 0.0, 0.008, 0.0028, nu=16, nv=10)
        shoe.part(p, "shell", F, tip + 0.0100, tip + 0.0760, 0.0034, 0.006, 0.0020, (22, 158), 12, 8)
    mtube(p, "metal", sub(F, 0, hv, hw, rot=(0, 0, 90)), 0.0062, 0.094, 14)


# ======================================================================================
# As faíscas que lhe saltam do corpo (no jogo piscam)
# ======================================================================================
def star_point(k, r_, x=0.0, z=0.0):
    m = star_frame() @ Matrix.Rotation(math.radians(STAR_TURN + 90 * k), 4, "Y") @ Matrix.Rotation(math.radians(-90), 4, "X")
    return at(m, x, r_, z)


def storm(p):
    """À volta da estrela e entre as asas dos ombros."""
    for k in range(4):
        spark(p, star_point(k, 0.2060, -0.0400), star_point(k + 1, 0.1900, 0.0400), 0.0230, 7, 21 + k, 0.0030, star_frame().to_3x3() @ Y, 1)
    for s in (-1, 1):
        tip = Vector((s * FEATHERS[0][2][0], FEATHERS[0][2][1], FEATHERS[0][2][2]))
        near = min((star_point(k, STAR_R) for k in range(4)), key=lambda q: (q - tip).length)
        spark(p, tip, near, 0.0170, 5, 40 + s, 0.0026)


def arm_sparks(p, side):
    """A subir pelo cobre do braço esquerdo."""
    F = limb(ELBOW, WRIST, side)
    q = lambda d, v, lift: (F @ CUFF.point(d, v, lift).to_4d()).to_3d()
    spark(p, q(-70, -0.2080, 0.0060), q(-96, -0.0440, 0.0060), 0.0130, 6, 61, 0.0024, F.to_3x3() @ -Z)
    spark(p, q(128, -0.2080, 0.0060), q(100, -0.0440, 0.0060), 0.0130, 6, 65, 0.0024, F.to_3x3() @ Z)


def leg_sparks(p, side):
    """Nas canelas, entre os isoladores."""
    F = limb(KNEE, ANKLE, side)
    q = lambda d, v, lift: (F @ SHIN.point(d, v, lift).to_4d()).to_3d()
    spark(p, q(4, -0.2940, 0.0070), q(-14, -0.1020, 0.0070), 0.0140, 7, 71 + side, 0.0026, F.to_3x3() @ X)
    spark(p, q(172, -0.2940, 0.0070), q(192, -0.1020, 0.0070), 0.0130, 7, 77 + side, 0.0022, F.to_3x3() @ -X, 0)


# ======================================================================================
# O modelo inteiro
# ======================================================================================
def build_body(model, face_role="face"):
    head(model.part("cabeca", "cabeca"), face_role)
    neck(model.part("pescoco", "pescoco"))
    scarf(model.part("lenco", "peito"))
    torso(model.part("peito", "peito"))
    back(model.part("costas", "peito"))
    star(model.part("estrela", "peito"))
    waist(model.part("cintura", "bacia"))
    pelvis(model.part("bacia", "bacia"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        shoulder(model.part("ombro" + sfx, "peito"), side)
        upper_arm(model.part("braco" + sfx, "braco" + sfx), side)
        forearm(model, side, sfx)
        crossbow(model, side, sfx)
        hand(model, side, sfx)
        thigh(model.part("coxa" + sfx, "coxa" + sfx), side)
        shin(model.part("canela" + sfx, "canela" + sfx), side)
        foot(model.part("pe" + sfx, "pe" + sfx), side)
        toe(model.part("dedos" + sfx, "dedos" + sfx), side)
        leg_sparks(model.part("raio" + sfx, "canela" + sfx), side)
    storm(model.part("trovoada", "peito"))
    arm_sparks(model.part("raio_braco", "antebraco.L"), -1)


def bones():
    out = [
        ("bacia", None, Vector((0, HIP.y, 0.012)), Vector((0, 1.030, 0.012))),
        ("peito", "bacia", Vector((0, 1.030, 0.012)), Vector((0, 1.395, 0.014))),
        ("pescoco", "peito", Vector((0, 1.395, 0.014)), Vector((0, 1.480, -0.002))),
        ("cabeca", "pescoco", Vector((0, 1.480, -0.002)), Vector((0, 1.706, 0.0))),
    ]
    for side, sfx in ((1, ".R"), (-1, ".L")):
        sh, el, wr = mirror(SHOULDER, side), mirror(ELBOW, side), mirror(WRIST, side)
        hp, kn, an = mirror(HIP, side), mirror(KNEE, side), mirror(ANKLE, side)
        fm = bn.foot_frame(side, LEG)
        hinge = at(fm, 0, *TOE_HINGE)
        out += [("braco" + sfx, "peito", sh, el), ("antebraco" + sfx, "braco" + sfx, el, wr),
                ("mao" + sfx, "antebraco" + sfx, wr, wr + (wr - el).normalized() * 0.14),
                ("coxa" + sfx, "bacia", hp, kn), ("canela" + sfx, "coxa" + sfx, kn, an),
                ("pe" + sfx, "canela" + sfx, an, hinge), ("dedos" + sfx, "pe" + sfx, hinge, at(fm, 0, G + 0.04, -0.205))]
    return out


def acao(outdir):
    """Um render em corrida, com a besta apontada."""
    out = cena.folder(outdir)
    objs, arm, _mats = cena.scene(sys.modules[__name__])
    br.apply_motion(objs, arm_motion(1.0), ".R")
    cena.reveal(sys.modules[__name__], objs, 1.0)
    drop = Vector((0, -0.1500, -0.0200))
    rots = {"bacia": [((1, 0, 0), -16)], "peito": [((1, 0, 0), -12), ((0, 1, 0), 16)], "cabeca": [((1, 0, 0), 20), ((0, 1, 0), -14)]}
    posed = bn.pose(arm, rots, offset=drop)
    aims = {}
    for side, sfx, ankle, pole, sole_ in ((-1, ".L", Vector((-0.120, 0.1080, -0.3300)), Vector((-0.2, 0.2, -1)), Vector((0, -0.40, -1))),
                                          (1, ".R", Vector((0.130, 0.2000, 0.4600)), Vector((0.2, -0.2, -1)), Vector((0.1, -1.0, -0.62)))):
        hip = bn.b2g(posed["coxa" + sfx].translation)
        knee = bn.two_bone(hip, ankle, (HIP - KNEE).length, (KNEE - ANKLE).length, pole)
        aims["coxa" + sfx], aims["canela" + sfx] = knee - hip, ankle - knee
        aims["pe" + sfx], aims["dedos" + sfx] = sole_, Vector((0, 0, -1))
    aims["braco.R"], aims["antebraco.R"] = Vector((0.42, -0.62, -0.62)), Vector((-0.10, 0.10, -1.0))
    aims["braco.L"], aims["antebraco.L"] = Vector((-0.52, -0.50, 0.66)), Vector((-0.24, -0.10, 0.96))
    aims["mao.L"] = Vector((-0.20, -0.20, 0.95))
    bn.pose(arm, rots, aims, offset=drop)
    cam = br.stage(1300, 1200)
    bn.aim(cam, (0.0, 0.8200, 0.0200), (0.66, 0.30, -0.70), dist=5.6)
    bn.shot(out / "acao.png")


COMMANDS = {"acao": acao}
ARM_LOOK = 1.00                 # o meio da imagem de `braco`
ARM_PIECES = ("antebraco", "lamina", "arco", "ponta", "cano", "seta", "corda", "palma", "dedo", "polegar")
CLOSE_UPS = (
    ("cara", (0.0, 1.570, -0.02), (-0.36, 0.05, -0.93), 1.70), ("frente", (0.0, 1.570, -0.02), (0.0, 0.02, -1.0), 1.70),
    ("nuca", (0.0, 1.520, 0.12), (0.72, 0.16, 0.68), 2.60), ("perfil", (0.0, 1.480, 0.10), (-1.0, 0.03, -0.06), 2.60), ("peito", (0.0, 1.200, 0.0), (-0.30, 0.10, -0.94), 2.10),
    ("ancas", (0.0, 0.880, 0.0), (-0.66, 0.06, -0.76), 1.80), ("costas", (0.0, 1.200, 0.10), (0.50, 0.18, 0.85), 2.90),
    ("maod", (0.290, 0.860, -0.02), (0.44, 0.05, -0.90), 1.70), ("maoe", (-0.280, 0.880, -0.02), (-0.80, 0.06, -0.60), 1.70), ("perna", (-0.118, 0.290, 0.0), (-0.70, 0.08, -0.72), 2.20),
)

if __name__ == "__main__":
    cena.run(sys.modules[__name__])
