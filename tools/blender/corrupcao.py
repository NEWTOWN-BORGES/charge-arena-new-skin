"""O que é comum aos robôs corrompidos: o ECLIPSE apagou-lhes a memória, e vê-se.

Cada corrompido (corrompidos.py) é o robô novo com as suas funções trocadas por outras que fazem a peça de sempre e lhe
juntam coisas. O que se junta assenta na superfície de verdade: `Tee` guarda a geometria enquanto a peça se constrói, e
`Surface` acha nela, com um raio, o ponto e a normal onde uma racha, um cristal ou um espigão tocam.

O sinal de todos: o chip do ECLIPSE cravado na cabeça, um disco negro com um aro de néon, de onde saem as rachas.
"""
import math
import random
import sys
from contextlib import contextmanager
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402,F401
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.bvhtree import BVHTree  # noqa: E402

import bit_novo as bn  # noqa: E402
from batida_novo import facing  # noqa: E402
from broto_novo import lerp, skin, stem  # noqa: E402
from eclipse_novo import fang, splinter  # noqa: E402,F401
from faisca_novo import gem  # noqa: E402
from helio_novo import FLAT  # noqa: E402
from magnus_novo import slab  # noqa: E402
from mech_kit import at, frame, lathe, mring, sub  # noqa: E402

ID = Matrix.Identity(4)
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


class Dyed:
    """Uma peça com os papéis de cor trocados."""

    def __init__(self, p, **swap):
        self.p, self.swap = p, swap

    def add(self, role, bm, matrix):
        self.p.add(self.swap.get(role, role), bm, matrix)


class Tee:
    """Uma peça que, além de se construir, guarda os seus triângulos, no referencial do corpo. `but`: papéis a deixar de fora."""

    def __init__(self, p, but=("glow", "spark", "glass")):
        self.p, self.but, self.verts, self.faces = p, but, [], []

    def add(self, role, bm, matrix):
        if role not in self.but:
            n = len(self.verts)
            bm.verts.index_update()
            self.verts += [matrix @ v.co for v in bm.verts]
            self.faces += [[n + v.index for v in f.verts] for f in bm.faces]
        self.p.add(role, bm, matrix)


class Surface:
    """A superfície de uma peça já construída."""

    def __init__(self, tee):
        self.tree = BVHTree.FromPolygons(tee.verts, tee.faces) if tee.faces else None

    def hit(self, origin, d, far=3.0):
        """O primeiro ponto que o raio toca e a normal, virada para quem dispara; ou None."""
        if self.tree is None:
            return None
        origin, d = Vector(origin), Vector(d).normalized()
        q, n, _i, _d = self.tree.ray_cast(origin, d, far)
        if q is None:
            return None
        return q, (n if n.dot(d) < 0 else -n)

    def round(self, M, deg, y, reach=0.9):
        """À volta do Y de `M` (0 = +X, -90 = a frente), à altura `y`."""
        a = math.radians(deg)
        out = M.to_3x3() @ Vector((math.cos(a), 0, math.sin(a)))
        c = M @ Vector((0, y, 0))
        return self.hit(c + out * reach, -out, reach)

    def ahead(self, x, y, z=-1.2):
        """De frente."""
        return self.hit((x, y, z), Z)


# ======================================================================================
# Rachas de néon, cristais e espigões
# ======================================================================================
def zigzag(way, dice, bend, step):
    """Um caminho (deg, y) partido em ziguezagues, com um ponto a cada `step` metros."""
    out = [way[0]]
    for a, b in zip(way, way[1:]):
        dx, dy = (b[0] - a[0]), (b[1] - a[1])
        ln = math.hypot(dx * 0.0030, dy)                # (um grau são uns três milímetros)
        n = max(2, round(ln / step))
        for k in range(1, n + 1):
            j = (0.0 if k == n else (1 if k % 2 else -1) * bend * dice.uniform(0.35, 1.0))
            out.append((a[0] + dx * k / n + j * dy / max(ln, 1e-6) / 0.0030, a[1] + dy * k / n - j * dx * 0.0030 / max(ln, 1e-6)))
    return out


def crack(p, surf, M, way, seed=0, r0=0.0046, r1=0.0012, bend=0.010, step=0.022, role="glow", reach=0.9):
    """Uma racha acesa colada à superfície: `way` são pontos (graus, altura) à volta do Y de `M`. Onde a superfície dá um
    salto (entre duas chapas), parte-se."""
    dice = random.Random(seed)
    spots, runs = zigzag(way, dice, bend, step), [[]]
    fine = []
    for a, b in zip(spots, spots[1:]):
        fine += [(lerp(a[0], b[0], k / 3), lerp(a[1], b[1], k / 3)) for k in range(3)]
    fine.append(spots[-1])
    for i, (deg, y) in enumerate(fine):
        got = surf.round(M, deg, y, reach)
        if got is None:
            runs.append([])
            continue
        q = got[0] + got[1] * 0.0006
        if runs[-1] and (q - runs[-1][-1][0]).length > 0.026:
            runs.append([])
        runs[-1].append((q, i / len(fine)))
    for run in runs:
        if len(run) > 2:
            stem(p, role, [q for q, _t in run], lerp(r0, r1, run[0][1]), lerp(r0, r1, run[-1][1]), 5, 0.009)


def tree(p, surf, M, root, tips, seed=0, r0=0.0050, **more):
    """Rachas a sair todas do mesmo ponto."""
    for k, tip in enumerate(tips):
        crack(p, surf, M, [root, tip], seed + k, r0, **more)


def crystal(p, base, d, ln, r_, turn=0.0, body="hazard"):
    """Um cristal da singularidade, com o néon na raiz e numa aresta."""
    m = frame(base, d) @ Matrix.Rotation(turn, 4, "Y")
    ring = [(math.cos(math.tau * k / 5) * r_, math.sin(math.tau * k / 5) * r_) for k in range(5)]
    gem(p, body, m, [(x * 0.72, -0.02, z * 0.72) for x, z in ring] + [(x, ln * 0.42, z) for x, z in ring] + [(x * 0.16, ln, z * 0.10) for x, z in ring[:2]], 0.0)
    gem(p, "glow", m, [(x * 1.06, 0.004, z * 1.06) for x, z in ring] + [(x * 0.82, 0.018, z * 0.82) for x, z in ring] + [(x * 0.7, -0.010, z * 0.7) for x, z in ring], 0.0)
    a, b = ring[1]
    stem(p, "glow", [at(m, a * 0.90, ln * 0.06, b * 0.90), at(m, a * 1.02, ln * 0.42, b * 1.02), at(m, a * 0.24, ln * 0.97, b * 0.20)], 0.0022, 0.0010, 5)


def crystals(p, surf, M, spots, seed=0, size=1.0, body="hazard", reach=0.9):
    """Cristais a rebentar da superfície: `spots` são (graus, altura, comprimento)."""
    dice = random.Random(seed)
    for deg, y, ln in spots:
        got = surf.round(M, deg, y, reach)
        if got:
            d = (got[1] + Vector((dice.uniform(-0.35, 0.35), dice.uniform(-0.05, 0.6), dice.uniform(-0.35, 0.35)))).normalized()
            crystal(p, got[0], d, ln * size, ln * size * 0.17, dice.uniform(0, 1.2), body)


def spikes(p, surf, M, spots, role="metal", r_=0.013, lean=(0, 0.5, 0), reach=0.9):
    """Espigões: (graus, altura, comprimento)."""
    for deg, y, ln in spots:
        got = surf.round(M, deg, y, reach)
        if got:
            fang(p, role, got[0] - got[1] * 0.006, got[1] + Vector(lean), ln, r_, Y, 0.9)
            mring(p, "glow", frame(got[0], got[1] + Vector(lean)), r_ * 1.02, 0.0022, 16, 5)


# ======================================================================================
# O chip do ECLIPSE
# ======================================================================================
def chip(p, q, n, r_=0.034, up=Y):
    """O chip que lhes apagou a memória, cravado em `q`: o disco negro, o aro de néon e seis garras a entrar na chapa."""
    m = facing(q, n, up)
    lathe(p, "metal", m @ FLAT, [(r_ * 1.10, -0.0080), (r_ * 1.10, 0.0040), (r_ * 0.98, 0.0080), (r_ * 0.90, 0.0060)], 34)
    lathe(p, "rubber", m @ FLAT, [(r_ * 0.96, 0.0), (r_ * 0.92, 0.0072), (r_ * 0.40, 0.0092), (0.0, 0.0096)], 34)
    mring(p, "glow", sub(m, 0, 0, 0.0088) @ FLAT, r_ * 0.62, r_ * 0.085, 34, 8)
    R = m.to_3x3()
    for k in range(6):
        a = math.tau * k / 6 + 0.3
        d = Vector((math.cos(a), math.sin(a), 0))
        fang(p, "metal", m @ (d * r_ * 1.02 + Vector((0, 0, 0.0030))), R @ (d + Vector((0, 0, -0.42))), r_ * 0.62, r_ * 0.15, R @ Z, 0.7)


def wound(p, surf, M, deg, y, r_=0.034, seed=0, tips=None, lift=0.0, reach=0.9):
    """O chip cravado na cabeça e as rachas que dele saem."""
    got = surf.round(M, deg, y, reach)
    if got is None:
        return
    for k, (dd, dy) in enumerate(tips or ((-46, 0.050), (-30, -0.060), (34, 0.062), (52, -0.020), (8, 0.090))):
        ln = math.hypot(dd * 0.003, dy)
        a = r_ * 1.05 / ln
        crack(p, surf, M, [(deg + dd * a, y + dy * a), (deg + dd, y + dy)], seed + k, 0.0050, 0.0010, 0.008, 0.018, reach=reach)
    chip(p, got[0] + got[1] * lift, got[1], r_)


def plugged(p, a, b, sag=0.05, r_=0.006, role="rubber"):
    """Um cabo entre dois pontos, com um anel de néon em cada ponta."""
    a, b = Vector(a), Vector(b)
    pts = [a, a.lerp(b, 0.3) + Vector((0, -sag * 0.8, sag * 0.5)), a.lerp(b, 0.7) + Vector((0, -sag * 0.8, sag * 0.5)), b]
    bn.hose(p, pts, r_, role, 8)
    for q, d in ((a, pts[1] - a), (b, pts[2] - b)):
        mring(p, "glow", frame(q + d.normalized() * 0.012, d), r_ * 1.2, r_ * 0.42, 14, 6)


# ======================================================================================
# Olhos maus (só nos renders: no jogo desenha-os o shader)
# ======================================================================================
def evil_eye(p, surf, cx, cy, w, h, slant=26.0, side=1, role="glow", lift=0.0040, cut=0.55):
    """Um olho em meia-lua zangada: por cima corta-o uma pálpebra a cair para o meio da cara."""
    s = math.tan(math.radians(slant))

    def f(a, b):
        x = (a - 0.5) * w
        top = min(h * cut, h * 0.5) + s * x             # x cresce para fora
        low = -h * 0.5 * math.sqrt(max(0.0, 1 - (2 * a - 1) ** 2))
        top = max(low + 0.0008, min(top, h * 0.5 * math.sqrt(max(0.0, 1 - (2 * a - 1) ** 2)) + 0.0006))
        q = surf.ahead(side * (cx + x), cy + lerp(low, top, b))
        return (q[0] if q else Vector((side * (cx + x), cy, 0))) + Vector((0, 0, -lift))
    skin(p, role, ID, f, (0, 0, -1), 0.0030, 0.0005, 14, 4)


def slit(p, surf, pts, r0=0.0030, r1=0.0020, role="glow", lift=0.0040):
    """Um traço na cara, pelos pontos (x, y)."""
    got = [surf.ahead(x, y) for x, y in pts]
    stem(p, role, [g[0] + Vector((0, 0, -lift)) for g in got if g], r0, r1, 6, 0.006)


def fangs_row(p, surf, xs, y, ln, r_=0.006, role="glow", lift=0.0040):
    """Uma fila de dentes desenhados no ecrã, para cima e para baixo à vez."""
    for k, x in enumerate(xs):
        g = surf.ahead(x, y)
        if g:
            up = 1 if k % 2 else -1
            gem(p, role, T3(g[0] + Vector((0, 0, -lift))), [(-r_, 0, 0), (r_, 0, 0), (0, up * ln, 0), (-r_, 0, -0.002), (r_, 0, -0.002), (0, up * ln, -0.001)], 0.0)


def T3(v):
    return Matrix.Translation(v)


# ======================================================================================
# Trocar as funções de um robô
# ======================================================================================
def grown(old, extra, but=("glow", "spark", "glass")):
    """A peça de sempre, e depois `extra(p, superfície, *argumentos)`."""
    def build(p, *args, **kw):
        tee = Tee(p, but)
        old(tee, *args, **kw)
        extra(p, Surface(tee), *args)
    return build


class TeeModel:
    """Um modelo cujas peças guardam os triângulos: para as funções que fazem várias peças (antebraço, mão)."""

    def __init__(self, model):
        self.model, self.tees = model, {}

    def part(self, name, bone):
        if name not in self.tees:
            self.tees[name] = Tee(self.model.part(name, bone))
        return self.tees[name]


def limb(mod, name, a, b, extra):
    """Um membro com `extra(p, superfície, referencial, lado)` por cima; `a` e `b`: os nomes das juntas do modelo."""
    old = getattr(mod, name)

    def build(p, side):
        tee = Tee(p)
        old(tee, side)
        extra(p, Surface(tee), bn.limb(getattr(mod, a), getattr(mod, b), side), side)
    return build


def cap(mod, extra):
    """O ombro, com a superfície vista do meio dele (0 graus = para fora, dos dois lados)."""
    old = mod.shoulder

    def build(p, side):
        tee = Tee(p)
        old(tee, side)
        m = bn.T(*bn.mirror(mod.SHOULDER, side)) @ Matrix.Diagonal((side, 1, 1, 1))
        extra(p, Surface(tee), m, side)
    return build


def fore(mod, extra, piece="antebraco"):
    """O antebraço: `extra(p, superfície, referencial, lado)` na peça `piece`."""
    old = mod.forearm

    def build(model, side, sfx):
        tees = TeeModel(model)
        old(tees, side, sfx)
        tee = tees.tees[piece + sfx]
        extra(tee.p, Surface(tee), bn.limb(mod.ELBOW, mod.WRIST, side), side)
    return build


def neon(p, surf, M, way, r_=0.0034, role="glow", reach=0.9):
    """Uma fita de néon direita, colada à superfície."""
    crack(p, surf, M, way, 0, r_, r_, 0.0, 0.020, role, reach)


def ringed(p, surf, M, y, a=-180, b=180, r_=0.0034, role="glow"):
    """Um anel (ou um arco) de néon à volta do membro, à altura `y`."""
    n = max(4, round(abs(b - a) / 24))
    crack(p, surf, M, [(lerp(a, b, k / n), y) for k in range(n + 1)], 0, r_, r_, 0.0, 0.030, role)


def scratched(p, surf, x, y, size=0.05, seed=0, role="dark", ahead=True):
    """Riscos por cima de uma marca apagada, de frente (ou de costas)."""
    dice = random.Random(seed)
    for k in range(5):
        a = math.radians(dice.uniform(18, 52))
        c = Vector((x + dice.uniform(-0.3, 0.3) * size, y + dice.uniform(-0.3, 0.3) * size))
        pts = []
        for t in (-1, -0.5, 0, 0.5, 1):
            q = (c.x + math.cos(a) * t * size, c.y + math.sin(a) * t * size)
            got = surf.ahead(*q) if ahead else surf.hit((q[0], q[1], 1.2), -Z)
            if got:
                pts.append(got[0] + got[1] * 0.0004)
        if len(pts) > 2 and all((u - v).length < size for u, v in zip(pts, pts[1:])):
            stem(p, role, pts, 0.0008, 0.0030, 5, 0.01)


def menace(p, q, n, side, w, h, slant=24.0, role="glow", thick=0.0016, pupil=None):
    """Um olho mau, chato, em `q` a olhar para `n`: direito por cima, a cair para o meio da cara, e afiado por fora."""
    m = facing(q, n)
    s = math.tan(math.radians(slant))
    # `x` cresce para fora da cara: de frente, +X do referencial é a direita de quem olha.
    out = side * (1 if (m.to_3x3() @ X).x > 0 else -1)
    pts = [(-0.50, -0.02), (0.56, 0.0), (0.40, -0.34), (0.10, -0.50), (-0.24, -0.44), (-0.46, -0.24)]
    poly = [(out * x * w, y * h + (x * w * s if y > -0.1 else x * w * s * 0.35)) for x, y in pts]
    bn.prism(p, role, m, poly, thick, 0.0)
    if pupil:
        bn.prism(p, pupil, sub(m, 0, 0, thick), [(out * (0.02 + 0.07 * math.cos(a)) * w, (-0.20 + 0.17 * math.sin(a)) * h) for a in (math.tau * k / 14 for k in range(14))], thick, 0.0)


def grin(p, front, xs, y, h, lift, role="glow", droop=0.0, r_=0.0016):
    """Uma boca de dentes: um ziguezague de luz entre `xs[0]` e `xs[1]`, com `n` = xs[2] dentes; `droop` curva-a para baixo nos cantos."""
    a, b, n = xs
    pts = []
    for k in range(2 * n + 1):
        t = k / (2 * n)
        x = lerp(a, b, t)
        pts.append(front(x, y + (h * 0.5 if k % 2 else -h * 0.5) + droop * (2 * t - 1) ** 2, lift))
    for u, v in zip(pts, pts[1:]):
        bn.rod(p, role, u, v, r_, 6)


def neon_look(mats, colour, strength=1.0, base=None, extra=()):
    """O néon nos renders: a cor pura, que o AgX não lava. `extra`: (papel, cor, força) de outras luzes."""
    def put(role, rgb, k, dark=None):
        bsdf = mats[role].node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Base Color"].default_value = (*(dark or [c * 0.35 for c in rgb]), 1)
        bsdf.inputs["Emission Color"].default_value = (*rgb, 1)
        bsdf.inputs["Emission Strength"].default_value = k
    put("glow", colour, strength, base)
    for role, rgb, k in extra:
        put(role, rgb, k)


# Onde ficam as rachas e as fitas de cada membro: (graus, altura de 0 = a junta a 1 = a seguinte). Cada robô troca o que quiser.
WAYS = {
    "upper_arm": {"crack": [(-60, 0.26), (-20, 0.48), (-50, 0.76)]},
    "forearm": {"neon": [(0, 0.20), (0, 0.72)], "crack": [(-110, 0.18), (-70, 0.42), (-100, 0.70)]},
    "thigh": {"neon": [(-20, 0.22), (-12, 0.50), (-22, 0.72)], "crack": [(-110, 0.20), (-76, 0.40), (-104, 0.64)]},
    "shin": {"neon": [(-4, 0.20), (6, 0.48), (0, 0.76)], "crack": [(-70, 0.28), (-100, 0.50), (-78, 0.74)]},
}
JOINTS = {"upper_arm": ("SHOULDER", "ELBOW"), "forearm": ("ELBOW", "WRIST"), "thigh": ("HIP", "KNEE"), "shin": ("KNEE", "ANKLE")}


def scars(mod, seed=0, ways=None, r_=0.0042, more=None):
    """As rachas e o néon dos braços e das pernas de um robô: as funções a trocar. `more`: {nome: extra(p, superfície,
    referencial, lado)} para o que é só daquele robô."""
    ways, more, out = {**WAYS, **(ways or {})}, more or {}, {}
    for k, (name, (a, b)) in enumerate(JOINTS.items()):
        def extra(p, surf, m, side, name=name, a=a, b=b, k=k):
            ln, plan = (getattr(mod, a) - getattr(mod, b)).length, ways.get(name) or {}
            for i, (kind, way) in enumerate(plan.items()):
                pts = [(d, -t * ln) for d, t in way]
                if kind.startswith("neon"):
                    neon(p, surf, m, pts, r_)
                else:
                    crack(p, surf, m, pts, seed + 10 * k + i * 3 + side, r_ * 1.1)
            if name in more:
                more[name](p, surf, m, side)
        out[name] = fore(mod, extra) if name == "forearm" else limb(mod, name, a, b, extra)
    return out


def skull(p, m, size, role="glow", hole="rubber", thick=0.0030):
    """Uma caveira em chapa (`m`: Z para fora): o crânio, os olhos zangados, o nariz e os dentes."""
    top = [(0.50 * math.cos(a), 0.16 + 0.46 * math.sin(a)) for a in (math.radians(v) for v in range(-18, 199, 12))]
    jaw = [(-0.30, -0.10), (-0.28, -0.42), (-0.16, -0.50), (0.16, -0.50), (0.28, -0.42), (0.30, -0.10)]
    bn.prism(p, role, m, [(x * size, y * size) for x, y in top + jaw], thick, 0.0)
    over = sub(m, 0, 0, thick * 0.7)
    for s in (-1, 1):
        bn.prism(p, hole, over, [(s * x * size, y * size) for x, y in ((0.07, 0.00), (0.13, 0.16), (0.36, 0.24), (0.38, 0.02), (0.22, -0.08))], thick, 0.0)
    bn.prism(p, hole, over, [(x * size, y * size) for x, y in ((-0.06, -0.18), (0.06, -0.18), (0.0, -0.06))], thick, 0.0)
    for x in (-0.15, -0.05, 0.05, 0.15):
        bn.prism(p, hole, over, [(x * size + u * size, y * size) for u, y in ((-0.012, -0.50), (0.012, -0.50), (0.012, -0.29), (-0.012, -0.29))], thick, 0.0)


def chain(p, points, size=0.0130, role="metal", hot=0, thick=0.30):
    """Uma corrente de elos cruzados pelos pontos; de `hot` em `hot`, um elo aceso."""
    pts = [Vector(q) for q in points]
    ext = [2 * pts[0] - pts[1]] + pts + [2 * pts[-1] - pts[-2]]
    path = [bn._catmull(ext[i], ext[i + 1], ext[i + 2], ext[i + 3], k / 24) for i in range(len(pts) - 1) for k in range(24)] + [pts[-1]]
    walk, gone, want, n = path[0], 0.0, size * 0.7, 0
    for a, b in zip(path, path[1:]):
        ln = (b - a).length
        while gone + ln >= want and ln > 1e-9:
            q = a.lerp(b, (want - gone) / ln)
            d = (b - a).normalized()
            m = frame(q, d, Z if abs(d.z) < 0.8 else X) @ Matrix.Rotation(math.radians(90 * (n % 2) + 20), 4, "Y")
            # O elo: um aro esticado, deitado no plano (Y, X).
            mring(p, "glow" if hot and n % hot == 0 else role, m @ Matrix.Diagonal((0.72, 1.10, 1.0, 1.0)) @ Matrix.Rotation(math.radians(90), 4, "X"), size, size * thick, 12, 5)
            want += size * 1.42
            n += 1
        gone += ln
    del walk


def tentacle(p, points, r0, r1, role="rust", inner=(0, 0, -1), cups=0.030, seed=0):
    """Um tentáculo: o tubo a afinar e, por dentro da curva, duas filas de ventosas acesas."""
    pts = [Vector(q) for q in points]
    stem(p, role, pts, r0, r1, 14, 0.012)
    ext = [2 * pts[0] - pts[1]] + pts + [2 * pts[-1] - pts[-2]]
    path = [bn._catmull(ext[i], ext[i + 1], ext[i + 2], ext[i + 3], k / 20) for i in range(len(pts) - 1) for k in range(20)] + [pts[-1]]
    total = sum((b - a).length for a, b in zip(path, path[1:]))
    gone, want = 0.0, cups
    for a, b in zip(path, path[1:]):
        ln = (b - a).length
        if gone + ln >= want and want < total * 0.95:
            t = want / total
            r_ = lerp(r0, r1, t)
            d = (b - a).normalized()
            n = Vector(inner)
            n = (n - d * n.dot(d)).normalized()
            u = d.cross(n)
            for s in (-1, 1):
                out = (n + u * s * 0.55).normalized()
                q = a + out * r_ * 0.96
                mring(p, "glow", frame(q, out), r_ * 0.30, r_ * 0.11, 12, 5)
            want += cups * lerp(1.0, 0.45, t)
        gone += ln


def rags(p, role, points, down, width, lo, hi, seed=0, thick=0.0040, edge=None):
    """Uma bainha rasgada: tiras em bico penduradas pelos pontos (`down`: para onde caem), com o néon na ponta."""
    dice = random.Random(seed)
    down = Vector(down).normalized()
    for a, b in zip(points, points[1:]):
        a, b = Vector(a), Vector(b)
        ln = dice.uniform(lo, hi)
        n = (b - a).cross(down).normalized() * thick * 0.5
        tip = a.lerp(b, dice.uniform(0.25, 0.75)) + down * ln
        gem(p, role, ID, [a + n - down * 0.012, b + n - down * 0.012, a - n - down * 0.012, b - n - down * 0.012, tip + n * 0.4, tip - n * 0.4], 0.0)
        if edge:
            stem(p, edge, [a.lerp(tip, 0.45), tip], 0.0016, 0.0026, 5)


@contextmanager
def dressed(mod, patch):
    """O módulo de um robô com as funções e as medidas de `patch` no lugar das suas."""
    saved = {name: getattr(mod, name) for name in patch}
    for name, value in patch.items():
        setattr(mod, name, value)
    try:
        yield mod
    finally:
        for name, value in saved.items():
            setattr(mod, name, value)
