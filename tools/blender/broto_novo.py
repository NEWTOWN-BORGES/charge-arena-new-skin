"""BROTO novo: o jardineiro baixinho, com o esqueleto construído pelas regras do BIT novo.

    python3 tools/blender/broto_novo.py estudio <pasta>         # frente, lado e costas (Cycles)
    python3 tools/blender/broto_novo.py braco <pasta> [t...]    # o braço, passo a passo, da mão ao semeador
    python3 tools/blender/broto_novo.py animacao <pasta> [primeiro passo]   # os fotogramas do vídeo
    python3 tools/blender/broto_novo.py lento <pasta> [primeiro passo]      # só o braço, devagar, dos dois lados
    python3 tools/blender/broto_novo.py arma <pasta>            # o corpo inteiro com o semeador apontado
    python3 tools/blender/broto_novo.py caras <pasta>           # as seis expressões do visor
    python3 tools/blender/broto_novo.py perto <pasta> [nomes]   # grandes planos (PERTO_PX: lado)
    python3 tools/blender/broto_novo.py escala <pasta>          # BROTO de sempre, BROTO novo e BIT novo
    python3 tools/blender/broto_novo.py blend <saída.blend>

Do BIT novo (tools/blender/bit_novo.py) vem a construção, não o tamanho: a coluna que vista de lado
faz uma curva (as costas saem em cima, a barriga em baixo, a cintura recua), a bacia com as ancas,
a coxa com a fenda do varão, o joelho com eixo e joelheira, a canela com o mecanismo do tornozelo,
o pé em sola, peito do pé, calcanhar e dedos com charneira, e os fios com fichas, anilhas e
braçadeiras. O BROTO é baixinho e fofo: 1,46 m até ao topo da cabeça (o BIT tem 2,0 m), a cabeça
grande, as pernas curtas e tudo arredondado.

As ancas são só dele (cada robô tem as suas): um cálice de flor. Duas sépalas fazem as asas da
bacia, um botão fecha a frente e o sacro as costas; a articulação é uma rótula de bronze num
soquete com aro aparafusado, e o eixo acaba numa flor de cinco pétalas.

Coordenadas do Godot, como no kit: Y para cima, frente em -Z, direita do robô em +X.
"""
import math
import os
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import robot_kit as rk  # noqa: E402
import bit_novo as bn  # noqa: E402
from bit_novo import S, T, axle_end, ball, bolt, chbox, clamp, dome, finger, grommet, hose, limb, mirror, plug  # noqa: E402
from mech_kit import at, frame, lathe, mbox, mring, mtube, plane, rod, serial, sub  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]

PALETTE = {
    "shell": "74bd4c",    # verde da carcaça
    "trim": "f1ead2",     # creme dos frisos, das pétalas e das joelheiras
    "dark": "2d3a2c",     # verde-escuro da estrutura
    "metal": "b8935a",    # bronze dos eixos, anilhas e porcas
    "rubber": "1a1f18",   # solas, terra e vedantes
    "screen": "0b100c",   # o vidro do visor
    "glow": "d8ff8a",     # luzes
    "team": "72ddc6",     # as marcas da equipa
    "hazard": "c9693f",   # o barro do jarro
    "label": "4f9a3a",    # as folhas do jarro
}

# Juntas do lado direito, em repouso.
HIP = Vector((0.108, 0.508, 0.004))
KNEE = Vector((0.120, 0.316, -0.014))
ANKLE = Vector((0.129, 0.120, 0.018))
SHOULDER = Vector((0.228, 0.898, 0.020))
ELBOW = Vector((0.272, 0.718, 0.034))
WRIST = Vector((0.308, 0.534, -0.012))
TOE_OUT = 12.0
PRONATION = 45.0
HAND_SCALE = 1.0
GROUND_V = -ANKLE.y
ARM = {"shoulder": SHOULDER, "elbow": ELBOW, "wrist": WRIST}
LEG = {"hip": HIP, "knee": KNEE, "ankle": ANKLE, "toe_out": TOE_OUT}


# ======================================================================================
# Superfícies arredondadas
# ======================================================================================
def _hermite(xs, ys, x):
    """Curva suave pelos pontos (xs crescentes), sem ultrapassar os extremos."""
    if x <= xs[0]:
        return ys[0]
    if x >= xs[-1]:
        return ys[-1]
    k = next(i for i in range(len(xs) - 1) if x <= xs[i + 1])

    def slope(i):
        if i == 0 or i == len(xs) - 1:
            j = min(i, len(xs) - 2)
            return (ys[j + 1] - ys[j]) / (xs[j + 1] - xs[j])
        a = (ys[i] - ys[i - 1]) / (xs[i] - xs[i - 1])
        b = (ys[i + 1] - ys[i]) / (xs[i + 1] - xs[i])
        return 0.0 if a * b <= 0 else 2 * a * b / (a + b)
    h = xs[k + 1] - xs[k]
    t = (x - xs[k]) / h
    return ((2 * t ** 3 - 3 * t ** 2 + 1) * ys[k] + (t ** 3 - 2 * t ** 2 + t) * h * slope(k) +
            (-2 * t ** 3 + 3 * t ** 2) * ys[k + 1] + (t ** 3 - t ** 2) * h * slope(k + 1))


class Body:
    """Volume de secções arredondadas ao longo de Y. Cada linha é (y, cx, cz, meia largura, fundo à
    frente, fundo atrás); `n` é o expoente da secção (2 = elipse, mais alto = mais quadrada).
    Ângulos em graus: 0 = +X, -90 = frente, 90 = costas."""

    def __init__(self, rows, n=2.3):
        rows = sorted(rows)
        self.ys = [r[0] for r in rows]
        self.cols = [[r[k] for r in rows] for k in range(1, 6)]
        self.n = n

    def row(self, y):
        return [_hermite(self.ys, c, y) for c in self.cols]

    def flat(self, deg, y, lift=0.0):
        cx, cz, a, bf, bb = self.row(y)
        c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
        e = 2.0 / self.n
        b = bf if s < 0 else bb
        return Vector((cx + math.copysign(abs(c) ** e, c) * max(1e-4, a + lift), y,
                       cz + math.copysign(abs(s) ** e, s) * max(1e-4, b + lift)))

    def normal(self, deg, y):
        d = 0.4
        y0, y1 = max(self.ys[0], y - 0.002), min(self.ys[-1], y + 0.002)
        du = self.flat(deg + d, y) - self.flat(deg - d, y)
        dv = self.flat(deg, y1) - self.flat(deg, y0)
        nn = dv.cross(du)
        cx, cz = self.row(y)[:2]
        q = self.flat(deg, y) - Vector((cx, y, cz))
        if nn.length < 1e-12:
            nn = q
        return (nn if nn.dot(q) > 0 else -nn).normalized()

    def point(self, deg, y, lift=0.0):
        """Ponto da superfície, levantado `lift` ao longo da normal."""
        q = self.flat(deg, y)
        return q + self.normal(deg, y) * lift if lift else q


def solid(p, role, m, body, y0=None, y1=None, lift=0.0, nu=36, nv=14):
    """O volume inteiro, fechado em cima e em baixo."""
    y0 = body.ys[0] if y0 is None else y0
    y1 = body.ys[-1] if y1 is None else y1
    nu = bn._lod(nu, 12)
    bm = bmesh.new()
    rings = []
    for j in range(nv + 1):
        y = y0 + (y1 - y0) * j / nv
        rings.append([bm.verts.new(body.flat(360.0 * i / nu, y, lift)) for i in range(nu)])
    for a, b in zip(rings, rings[1:]):
        for i in range(nu):
            bm.faces.new((a[i], a[(i + 1) % nu], b[(i + 1) % nu], b[i]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, m)


def skin(p, role, m, f, out, thick=0.007, cut=0.0028, nu=12, nv=8):
    """Placa curva sobre a superfície f(s, t), s e t de 0 a 1: espessura para dentro e borda
    chanfrada a toda a volta. `out` é um ponto do lado de dentro (Vector) ou, com `out` tuplo, a
    direção para fora."""
    nu, nv = bn._lod(nu, 3), bn._lod(nv, 2)
    E = 1e-3

    def P(s, t):
        return Vector(f(min(1.0, max(0.0, s)), min(1.0, max(0.0, t))))

    def N(s, t):
        for pull in (0.0, 0.03, 0.12):
            a, b = s + (0.5 - s) * pull, t + (0.5 - t) * pull
            nn = (P(a + E, b) - P(a - E, b)).cross(P(a, b + E) - P(a, b - E))
            if nn.length > 1e-14:
                return nn.normalized()
        return Vector((0, 1, 0))
    mid = N(0.5, 0.5)
    ref = Vector(out) if isinstance(out, tuple) else P(0.5, 0.5) - out
    sign = 1.0 if mid.dot(ref) > 0 else -1.0

    def step(a, b):
        ln = (a - b).length / (2 * 0.02)
        return min(0.3, cut / ln) if ln > 1e-6 else 0.3
    cs = [step(P(0.52, j / nv), P(0.48, j / nv)) for j in range(nv + 1)]
    ct = [step(P(i / nu, 0.52), P(i / nu, 0.48)) for i in range(nu + 1)]
    bm = bmesh.new()
    top, rim, low = [], {}, []
    for j in range(nv + 1):
        rt, rl = [], []
        for i in range(nu + 1):
            s, t = i / nu, j / nv
            rt.append(bm.verts.new(P(cs[j] + (1 - 2 * cs[j]) * s, ct[i] + (1 - 2 * ct[i]) * t)))
            q, n = P(s, t), N(s, t) * sign
            rl.append(bm.verts.new(q - n * thick))
            if i in (0, nu) or j in (0, nv):
                rim[(i, j)] = bm.verts.new(q - n * cut)
        top.append(rt)
        low.append(rl)
    for j in range(nv):
        for i in range(nu):
            bm.faces.new((top[j][i], top[j][i + 1], top[j + 1][i + 1], top[j + 1][i]))
            bm.faces.new((low[j][i], low[j + 1][i], low[j + 1][i + 1], low[j][i + 1]))
    loop = [(i, 0) for i in range(nu)] + [(nu, j) for j in range(nv)] + \
           [(i, nv) for i in range(nu, 0, -1)] + [(0, j) for j in range(nv, 0, -1)]
    for a, b in zip(loop, loop[1:] + loop[:1]):
        bm.faces.new((top[a[1]][a[0]], rim[a], rim[b], top[b[1]][b[0]]))
        bm.faces.new((rim[a], low[a[1]][a[0]], low[b[1]][b[0]], rim[b]))
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-5)
    bmesh.ops.dissolve_degenerate(bm, dist=1e-6, edges=list(bm.edges))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, m)


def lerp(a, b, t):
    return a + (b - a) * t


def round_edge(n=2.4):
    """Contorno de superelipse: ângulo -> (x, y) entre -1 e 1."""
    e = 2.0 / n
    return lambda a: (math.copysign(abs(math.cos(a)) ** e, math.cos(a)), math.copysign(abs(math.sin(a)) ** e, math.sin(a)))


def drop_edge(a):
    """Contorno de gota, com o bico para cima."""
    x, y = math.cos(a), math.sin(a)
    return x * (0.94 - 0.42 * max(0.0, y) ** 1.6) * (1 - 0.55 * max(0.0, y) ** 3), y


def oval(p, role, m, f, out, edge=None, thick=0.007, cut=0.0028, segs=44, rings=6):
    """Placa sobre a superfície f(x, y) com um contorno redondo (`edge`), em anéis à volta do centro:
    as bordas ficam lisas. `out` como em `skin`."""
    edge = edge or round_edge()
    segs, rings = bn._lod(segs, 12), bn._lod(rings, 2)
    E = 1e-3
    P = lambda x, y: Vector(f(x, y))

    def N(x, y):
        return (P(x + E, y) - P(x - E, y)).cross(P(x, y + E) - P(x, y - E)).normalized()
    ref = Vector(out) if isinstance(out, tuple) else P(0, 0) - out
    sign = 1.0 if N(0, 0).dot(ref) > 0 else -1.0
    rim = [edge(k / segs * math.tau) for k in range(segs)]
    bm = bmesh.new()
    top = []
    for j in range(rings):
        row = []
        for x, y in rim:
            ln = max(1e-6, (P(x, y) - P(0, 0)).length)
            k = (1 - min(0.4, cut / ln)) * (1 - j / rings)
            row.append(bm.verts.new(P(x * k, y * k)))
        top.append(row)
    centre = bm.verts.new(P(0, 0))
    side_, low = [], []
    for x, y in rim:
        q, n = P(x, y), N(x * 0.98, y * 0.98) * sign
        side_.append(bm.verts.new(q - n * cut))
        low.append(bm.verts.new(q - n * thick))
    under = bm.verts.new(P(0, 0) - N(0, 0) * sign * thick)
    for k in range(segs):
        i = (k + 1) % segs
        for a, b in zip(top, top[1:]):
            bm.faces.new((a[k], a[i], b[i], b[k]))
        bm.faces.new((top[-1][k], top[-1][i], centre))
        bm.faces.new((top[0][k], side_[k], side_[i], top[0][i]))
        bm.faces.new((side_[k], low[k], low[i], side_[i]))
        bm.faces.new((low[k], under, low[i]))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, m)

def shell(p, role, m, body, deg, ys, lift=0.0, thick=0.007, cut=0.0028, nu=None, nv=8):
    """Placa da superfície de um `Body` entre dois ângulos; as alturas são números ou funções do
    ângulo (para juntas inclinadas)."""
    a0, a1 = deg
    lo, hi = ((y if callable(y) else (lambda d, k=y: k)) for y in ys)
    nu = nu or max(4, int(abs(a1 - a0) / 9))

    def f(s, t):
        d = lerp(a0, a1, s)
        return body.point(d, lerp(lo(d), hi(d), t), lift)
    mid = lerp(lo((a0 + a1) / 2), hi((a0 + a1) / 2), 0.5)
    cx, cz = body.row(mid)[:2]
    skin(p, role, m, f, Vector((cx, mid, cz)), thick, cut, nu, nv)


def seam(p, m, body, deg0, y0, deg1, y1, width=0.003, role="dark"):
    """Junta pintada na superfície de um `Body`, de um ponto a outro."""
    hose(p, [m @ body.point(lerp(deg0, deg1, k / 6), lerp(y0, y1, k / 6), -width * 0.22) for k in range(7)],
         width * 0.5, role, 6)


def on_body(m, body, deg, y, lift=0.0):
    """Ponto e normal (em coordenadas do corpo) de um `Body` desenhado no referencial `m`."""
    q = m @ body.point(deg, y, lift)
    return q, (m.to_3x3() @ body.normal(deg, y)).normalized()


def stem(p, role, points, r0, r1, sides=10, step=0.015):
    """Caule: tubo pelos pontos com o raio a afinar de r0 a r1."""
    pts = [Vector(q) for q in points]
    ext = [2 * pts[0] - pts[1]] + pts + [2 * pts[-1] - pts[-2]]
    path = []
    for i in range(1, len(ext) - 2):
        n = max(2, int(math.ceil((ext[i + 1] - ext[i]).length / step)))
        path += [bn._catmull(ext[i - 1], ext[i], ext[i + 1], ext[i + 2], k / n) for k in range(n)]
    path.append(pts[-1])
    sides = bn._lod(sides, 5)
    tan = [(path[min(len(path) - 1, i + 1)] - path[max(0, i - 1)]).normalized() for i in range(len(path))]
    normal = tan[0].orthogonal().normalized()
    bm = bmesh.new()
    rings = []
    for i, (c, t) in enumerate(zip(path, tan)):
        if i:
            normal = tan[i - 1].rotation_difference(t) @ normal
            normal = (normal - t * normal.dot(t)).normalized()
        side = t.cross(normal)
        r = lerp(r0, r1, i / (len(path) - 1))
        rings.append([bm.verts.new(c + (normal * math.cos(a) + side * math.sin(a)) * r)
                      for a in (k / sides * math.tau for k in range(sides))])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, Matrix.Identity(4))


def band(p, role, points, normals, width, thick=0.004):
    """Correia: fita lisa ao longo dos pontos, deitada nas normais dadas."""
    pts = [Vector(q) for q in points]
    bm = bmesh.new()
    rings = []
    for i, (c, n) in enumerate(zip(pts, normals)):
        t = (pts[min(len(pts) - 1, i + 1)] - pts[max(0, i - 1)]).normalized()
        n = Vector(n)
        n = (n - t * n.dot(t)).normalized()
        side = t.cross(n) * (width / 2)
        rings.append([bm.verts.new(q) for q in (c - side, c - side * 0.86 + n * thick, c + side * 0.86 + n * thick, c + side)])
    for a, b in zip(rings, rings[1:]):
        for k in range(4):
            bm.faces.new((a[k], a[(k + 1) % 4], b[(k + 1) % 4], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, Matrix.Identity(4))


def leaf(p, role, base, along, up, length, width, curl=40.0, fold=0.22, thick=0.005, vein="trim", veins=3,
         widest=0.42, sharp=1.0):
    """Folha a sério: sai de `base` na direção `along`, com a face de cima virada para `up`; a lâmina
    curva `curl` graus para baixo ao longo do comprimento, dobra-se na nervura e acaba em bico."""
    base, along, up = Vector(base), Vector(along).normalized(), Vector(up)
    up = (up - along * up.dot(along)).normalized()
    side = along.cross(up)
    steps = 24
    centre, tops = [base], [up]
    d, u = along.copy(), up.copy()
    turn = Matrix.Rotation(-math.radians(curl) / steps, 3, side)
    for _ in range(steps):
        d, u = turn @ d, turn @ u
        centre.append(centre[-1] + d * (length / steps))
        tops.append(u.copy())

    def spine(t):
        k = min(steps - 1, int(t * steps))
        f = t * steps - k
        return centre[k].lerp(centre[k + 1], f), tops[k].lerp(tops[k + 1], f).normalized()

    def half(t):
        # Larga a meio, estreita no pé e em bico na ponta.
        a = t / widest if t < widest else (1 - t) / (1 - widest)
        return width / 2 * max(0.0, math.sin(a * math.pi / 2)) ** (0.75 if t < widest else sharp)

    def f(s, t):
        c, n = spine(t)
        x = 2 * s - 1
        w = half(t)
        return c + side * (x * w) + n * (abs(x) ** 1.4 * w * fold)
    skin(p, role, Matrix.Identity(4), f, tuple(up), thick, min(0.0022, thick * 0.4), 10, 14)
    if vein:
        def rib(t, x=0.0):
            c, n = spine(t)
            w = half(t)
            return c + side * (x * w) + n * (abs(x) ** 1.4 * w * fold + 0.0004)
        stem(p, vein, [rib(t) for t in (0.0, 0.2, 0.45, 0.7, 0.93)], 0.0042 * width / 0.12 + 0.0012, 0.0012, 6)
        for k in range(veins):
            t0 = 0.2 + 0.5 * k / max(1, veins - 1) if veins > 1 else 0.35
            for x in (-1, 1):
                hose(p, [rib(t0), rib(t0 + 0.07, x * 0.36), rib(t0 + 0.17, x * 0.74)], 0.0014, vein, 6, 0.03)


def petals(p, role, m, count, r0, length, width, open_deg, cup=0.25, thick=0.0045, phase=0.0, round_tip=2.0):
    """Coroa de pétalas à volta do Y local de `m` (a sair para +Y). `open_deg`: 0 = fechadas, ao
    longo do eixo; 90 = abertas, no plano da flor."""
    for k in range(count):
        a = math.radians(phase + 360.0 * k / count)
        radial, tang, axis = Vector((math.cos(a), 0, math.sin(a))), Vector((-math.sin(a), 0, math.cos(a))), Vector((0, 1, 0))
        o = math.radians(open_deg)
        along = axis * math.cos(o) + radial * math.sin(o)
        up = axis * math.sin(o) - radial * math.cos(o)

        def f(s, t, radial=radial, tang=tang, along=along, up=up):
            x = 2 * s - 1
            t = 1 - (1 - t) ** 1.7
            w = width / 2 * max(0.02, math.sin(math.pi * (0.10 + 0.90 * t ** 1.25))) ** (1.1 / round_tip)
            return radial * r0 + along * (length * t) + tang * (x * w) + up * (cup * (x * x * w * 1.2 + length * 0.35 * t * t))
        skin(p, role, m, f, tuple(-up), thick, min(0.0018, thick * 0.4), 8, 9)


# ======================================================================================
# A coluna: a curva que se vê de lado
# ======================================================================================
# As costas da coluna, do sacro à nuca, em (y, z): saem em baixo (o sacro), recuam na cintura,
# voltam a sair no cimo do peito e entram outra vez na nuca, como num esqueleto de homem.
WAIST = [Vector((0, 0.592, 0.034)), Vector((0, 0.626, 0.006)), Vector((0, 0.668, -0.006)), Vector((0, 0.716, 0.012))]
NECK = [Vector((0, 0.970, 0.036)), Vector((0, 0.992, 0.020)), Vector((0, 1.020, -0.002))]

# O peito: a barriga sai à frente em baixo, as costas saem atrás em cima.
CHEST = Body([
    (0.702, 0, 0.004, 0.084, 0.088, 0.058),
    (0.714, 0, 0.000, 0.122, 0.128, 0.082),
    (0.740, 0, -0.006, 0.154, 0.158, 0.100),
    (0.776, 0, -0.007, 0.173, 0.168, 0.118),
    (0.824, 0, 0.000, 0.182, 0.156, 0.143),
    (0.872, 0, 0.009, 0.180, 0.134, 0.159),
    (0.914, 0, 0.018, 0.164, 0.108, 0.150),
    (0.946, 0, 0.027, 0.132, 0.080, 0.118),
    (0.964, 0, 0.032, 0.094, 0.055, 0.080),
    (0.972, 0, 0.034, 0.058, 0.036, 0.048)], 2.3)


def spine_at(points, t):
    """Ponto e direção (para cima) numa curva de quatro (ou três) pontos."""
    pts = [Vector(q) for q in points]
    ext = [2 * pts[0] - pts[1]] + pts + [2 * pts[-1] - pts[-2]]
    n = len(pts) - 1
    k = min(n - 1, int(t * n))
    f = t * n - k
    c = lambda x: bn._catmull(ext[k], ext[k + 1], ext[k + 2], ext[k + 3], x)
    return c(f), (c(min(1, f + 0.02)) - c(max(0, f - 0.02))).normalized()


def folded(p, role, points, radius, fold, folds, sides=26):
    """Fole ao longo de uma curva: os gomos seguem a coluna em vez de serem um tubo direito."""
    bm = bmesh.new()
    rings = []
    count = folds * bn._lod(8, 4)
    sides = bn._lod(sides, 12)
    for i in range(count + 1):
        t = i / count
        c, d = spine_at(points, t)
        m = frame(c, d)
        r = radius + fold * math.cos(t * folds * math.tau)
        rings.append([bm.verts.new((m @ Vector((r * math.cos(a), 0, r * math.sin(a), 1))).to_3d())
                      for a in (k / sides * math.tau for k in range(sides))])
    for a, b in zip(rings, rings[1:]):
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, Matrix.Identity(4))


def vertebra(p, q, up, size=1.0):
    """Uma vértebra: o corpo creme de arestas quebradas, a espinha em barbatana que sai para trás e
    desce um pouco, as duas asas escuras dos lados e os pinos de bronze. `q` é o ponto da pele das
    costas, `up` a direção da coluna. São elas que desenham a curva quando se vê o BROTO de lado."""
    k = size
    m = frame(q, up, front=(0, 0, -1))
    chbox(p, "trim", sub(m, 0, 0, -0.002 * k), (0.034 * k, 0.0215 * k, 0.016 * k), 0.0045 * k)
    fin = [(0.004, 0.0085), (0.004, -0.0095), (0.0265, -0.0145), (0.0285, -0.0075), (0.0170, 0.0060)]
    # O perfil da espinha está em (para trás, para cima): o prisma extrude na largura.
    side_ = m @ Matrix(((0, 0, 1, 0), (0, 1, 0, 0), (-1, 0, 0, 0), (0, 0, 0, 1)))
    bn.chprism(p, "trim", side_, [(z * k, y * k) for z, y in fin], 0.0125 * k, 0.0028 * k)
    for s in (-1, 1):
        wing = [(0.013, 0.0050), (0.013, -0.0060), (0.0340, -0.0015), (0.0340, 0.0050)]
        bn.chprism(p, "dark", sub(m, 0, 0, 0.004 * k), [(s * x * k, y * k) for x, y in wing], 0.0090 * k, 0.0018 * k)
        mtube(p, "metal", sub(m, s * 0.0300 * k, 0.0018 * k, 0.004 * k, rot=(90, 0, 0)), 0.0046 * k, 0.0125 * k, 12, bevel=0.0008)


# ======================================================================================
# Ancas: o cálice de flor
# ======================================================================================
# O recetáculo escuro, onde encaixam as pernas, e a taça de pétalas que nasce dele.
HULL = Body([
    (0.446, 0, 0.004, 0.024, 0.026, 0.030), (0.456, 0, 0.004, 0.046, 0.046, 0.052), (0.478, 0, 0.004, 0.066, 0.064, 0.070),
    (0.506, 0, 0.004, 0.080, 0.076, 0.084), (0.534, 0, 0.004, 0.098, 0.086, 0.096), (0.556, 0, 0.004, 0.112, 0.094, 0.104)], 2.3)
CUP = Body([
    (0.540, 0, 0.004, 0.106, 0.092, 0.104), (0.560, 0, 0.004, 0.131, 0.108, 0.120), (0.585, 0, 0.004, 0.147, 0.118, 0.130),
    (0.612, 0, 0.004, 0.156, 0.124, 0.136), (0.640, 0, 0.004, 0.163, 0.129, 0.140)], 2.15)


def sepal(p, role, m, centre, half, y0, y1, lift, flare, vein=None, thick=0.0085):
    """Uma pétala do cálice: nasce no aro de baixo, alarga e acaba em bico, a abrir para fora."""
    def f(s, t, up=0.0):
        x = 2 * s - 1
        w = 0.80 + 0.20 * math.sin(math.pi / 2 * t / 0.38) if t < 0.38 else max(0.0, math.cos((t - 0.38) / 0.62 * math.pi / 2)) ** 0.62
        return CUP.point(centre + x * half * w, lerp(y0, y1, t), lift + flare * t ** 2.6 + 0.004 * (1 - x * x) * math.sin(math.pi * t) + up)
    skin(p, role, m, f, Vector((0, (y0 + y1) / 2, 0.004)), thick, 0.0032, 14, 10)
    line = lambda q: [(m @ Vector((*f(a, b, 0.0002), 1))).to_3d() for a, b in q]
    if vein:
        stem(p, vein, line([(0.5, 0.04), (0.5, 0.34), (0.5, 0.64), (0.5, 0.93)]), 0.0040, 0.0014, 8)
        for x in (-1, 1):
            hose(p, line([(0.5, 0.14), (0.5 + 0.17 * x, 0.34), (0.5 + 0.30 * x, 0.58)]), 0.0015, vein, 6)
            hose(p, line([(0.5, 0.34), (0.5 + 0.17 * x, 0.52), (0.5 + 0.27 * x, 0.74)]), 0.0015, vein, 6)
    return f


def pelvis(p):
    """A bacia do BROTO, só dele: um cálice de flor. Em baixo o recetáculo escuro com as duas
    ancas, que são soquetes com aro de bronze aparafusado onde roda a rótula da coxa; por cima, a
    taça de pétalas em duas camadas (as grandes dos lados são as asas da bacia, a creme da frente
    traz a marca da equipa, a de trás é o sacro) de onde sai a cintura."""
    M = Matrix.Identity(4)
    solid(p, "dark", M, HULL, nu=40, nv=10)
    solid(p, "dark", M, CUP, 0.546, 0.600, -0.013, nu=40, nv=6)
    # O aro de bronze onde as pétalas estão presas.
    ring_tube(p, "metal", [CUP.point(10.0 * k, 0.545, 0.0030) for k in range(36)], 0.0052, 8)
    # O soquete da cintura, inclinado com a coluna.
    c, d = spine_at(WAIST, 0.0)
    top = frame(c, d)
    mtube(p, "dark", sub(top, 0, -0.010, 0), 0.078, 0.030, 30, radius2=0.068, bevel=0.004)
    mring(p, "metal", sub(top, 0, 0.004, 0), 0.0635, 0.0062, 30, 8)
    for k in range(6):
        a = math.radians(30 + 60 * k)
        bolt(p, at(top, 0.0690 * math.cos(a), 0.0055, 0.0690 * math.sin(a)), d, 0.0040, washer=False)
    # A camada de dentro (folhas mais escuras) e a de fora.
    for centre in (-44, -136, 46, 134):
        sepal(p, "label", M, centre, 25, 0.549, 0.628, -0.0040, 0.010)
    for side in (-1, 1):
        ms = M if side > 0 else S
        f = sepal(p, "shell", ms, 0, 43, 0.549, 0.650, 0.0040, 0.020, "trim")
        for x in (-1, 1):
            q = (ms @ Vector((*f(0.5 + 0.40 * x, 0.16), 1))).to_3d()
            bolt(p, q, (q - Vector((0, 0.555, 0.004))).normalized(), 0.0048)
        # A anca: soquete escuro virado para fora e um pouco para baixo, aro de bronze aparafusado.
        j = mirror(HIP, side)
        axis = Vector((side, -0.26, 0.0)).normalized()
        cup = frame(j - axis * 0.029, axis)
        mtube(p, "dark", sub(cup, 0, -0.014, 0), 0.040, 0.050, 28, radius2=0.0520, bevel=0.003)
        mring(p, "metal", sub(cup, 0, 0.0115, 0), 0.0490, 0.0064, 32, 8)
        mtube(p, "rubber", sub(cup, 0, 0.0125, 0), 0.0465, 0.004, 28)
        for k in range(8):
            a = math.radians(22.5 + 45 * k)
            bolt(p, at(cup, 0.0490 * math.cos(a), 0.0168, 0.0490 * math.sin(a)), axis, 0.0034, washer=False)
    f = sepal(p, "trim", M, -90, 31, 0.549, 0.634, 0.0050, 0.012)

    # A marca da equipa: uma gota na pétala da frente.
    mark = lambda x, y: f(0.5 + 0.115 * x, 0.44 + 0.25 * y, 0.0016)
    oval(p, "team", M, mark, Vector((0, 0.58, 0.004)), drop_edge, 0.0045, 0.0012, 36, 4)
    g = sepal(p, "trim", M, 90, 31, 0.549, 0.640, 0.0050, 0.008)
    for h in (f, g):
        for x in (-1, 1):
            q = h(0.5 + 0.36 * x, 0.16)
            bolt(p, q, (q - Vector((0, 0.555, 0.004))).normalized(), 0.0048)
    # A frente e as costas do recetáculo: a tampa de inspeção e o sacro, que começa a coluna.
    q, n = on_body(M, HULL, -90, 0.503, 0.0006)
    m = frame(q, n, front=(0, 1, 0))
    mtube(p, "trim", sub(m, 0, 0.0015, 0), 0.0165, 0.007, 24, bevel=0.002)
    mtube(p, "metal", sub(m, 0, 0.0055, 0), 0.0072, 0.004, 6)
    for y, k in ((0.486, 0.80), (0.514, 0.95)):
        q, n = on_body(M, HULL, 90, y, 0.004)
        vertebra(p, q, (HULL.point(90, y + 0.004) - HULL.point(90, y - 0.004)).normalized(), k)


# ======================================================================================
# Cintura, peito e pescoço
# ======================================================================================
def waist(p):
    """A cintura: um caule em gomos que segue a curva da coluna, duas vértebras lombares atrás e
    um fio-trepadeira de cada lado, com fichas nas pontas."""
    folded(p, "rubber", WAIST, 0.0500, 0.0056, 5)
    for t in (0.30, 0.74):
        c, d = spine_at(WAIST, t)
        back = (Vector((0, 0, 1)) - d * d.z).normalized()
        vertebra(p, c + back * 0.056, d, 1.05)
    for sgn in (-1, 1):
        top = plug(p, (sgn * 0.068, 0.713, -0.010), (0, -1, 0), 0.0048)
        low = plug(p, (sgn * 0.066, 0.594, 0.006), (0, 1, 0), 0.0048)
        hose(p, [top, (sgn * 0.073, 0.676, -0.022), (sgn * 0.075, 0.654, -0.025), (sgn * 0.073, 0.632, -0.017), low],
             0.0048, "label")


TUMMY = (0.771, 0.0625, 54.0)      # altura do meio, meia altura e meio ângulo


def tummy(x, y, lift=0.0):
    """A barriga: o painel creme oval, na frente do peito, em baixo."""
    return CHEST.point(-90 + x * TUMMY[2], TUMMY[0] + y * TUMMY[1], 0.0055 + lift)


CORE_Y = 0.880


def chest(p):
    """O tronco: costelas verdes arredondadas com a barriga creme à frente, a luz do peito com o
    rebento, as fendas das costelas, a coluna de vértebras nas costas e a gola."""
    M = Matrix.Identity(4)
    solid(p, "dark", M, CHEST, lift=-0.0085)
    cut = lambda d: 0.774 + 0.014 * math.sin(math.radians(d))      # a junta sobe de trás para a frente
    top = 0.948
    # Costelas de cima: frente em duas metades, ilhargas curtas (o ombro sai por cima) e costas.
    shell(p, "shell", M, CHEST, (-168, -90.5), (lambda d: cut(d) + 0.0016, top), nv=9)
    shell(p, "shell", M, CHEST, (-89.5, -12), (lambda d: cut(d) + 0.0016, top), nv=9)
    for a, b in ((-10.5, 14.5), (165.5, 190.5)):
        shell(p, "shell", M, CHEST, (a, b), (lambda d: cut(d) + 0.0016, 0.852), nv=5)
        shell(p, "dark", M, CHEST, (a, b), (0.854, top), -0.004, nv=5)
    shell(p, "shell", M, CHEST, (16, 80), (lambda d: cut(d) + 0.0016, top), nv=9)
    shell(p, "shell", M, CHEST, (100, 164), (lambda d: cut(d) + 0.0016, top), nv=9)
    # Costelas de baixo: a faixa que fecha a caixa, mais estreita.
    for a, b in ((-179, -91), (-89, -1), (1, 80), (100, 179)):
        shell(p, "shell", M, CHEST, (a, b), (0.7085, lambda d: cut(d) - 0.0016), nv=6)
    # A barriga e o «06».
    oval(p, "trim", M, tummy, Vector((0, 0.78, 0)), round_edge(2.7), 0.010, 0.0036, 60, 8)
    q = tummy(0, -0.10, 0.0006)
    n = (tummy(0, -0.10, 0.01) - tummy(0, -0.10, 0.0)).normalized()
    serial(p, plane(q, n, (-1, 0, 0)), "06", 0.036, "dark", 0.0016)
    for x, y in ((-0.80, 0.10), (0.80, 0.10), (-0.50, -0.74), (0.50, -0.74)):
        nn = (tummy(x, y, 0.01) - tummy(x, y, 0.0)).normalized()
        bolt(p, tummy(x, y), nn, 0.0046)
    # As fendas das costelas, dos lados, a descer para a frente.
    for side in (0, 1):
        for k in range(3):
            y = 0.794 + 0.018 * k
            a0, a1 = (-40, 6) if side == 0 else (-140, -186)
            pts = [CHEST.point(lerp(a0, a1, i / 5), y - 0.010 + 0.016 * i / 5, -0.0008) for i in range(6)]
            hose(p, pts, 0.0036, "dark", 6)
    # A luz do peito: flange de bronze com seis parafusos, aro aceso e, no miolo, o rebento aceso.
    q, n = on_body(M, CHEST, -90, CORE_Y)
    m = frame(q, n, front=(0, 1, 0))
    mtube(p, "metal", sub(m, 0, 0.003, 0), 0.041, 0.014, 32, bevel=0.003)
    mtube(p, "dark", sub(m, 0, 0.0105, 0), 0.0315, 0.003, 30)
    mring(p, "glow", sub(m, 0, 0.0118, 0), 0.0275, 0.0026, 30, 8)
    mtube(p, "screen", sub(m, 0, 0.0118, 0), 0.0245, 0.002, 28)
    for k in range(6):
        a = math.radians(30 + 60 * k)
        bolt(p, at(m, 0.0362 * math.cos(a), 0.0100, 0.0362 * math.sin(a)), n, 0.0030, washer=False)
    e = sub(m, 0, 0.0132, -0.004)
    mbox(p, "glow", sub(e, 0, 0, -0.005), (0.0028, 0.0014, 0.014), 0.0, 1)
    for s in (-1, 1):
        pts = [(0.0, 0.0), (0.0055, -0.0005), (0.0115, 0.0035), (0.0135, 0.0095), (0.0075, 0.0085), (0.0015, 0.0045)]
        bn.hull(p, "glow", e, [(s * u, w, 0.001 + v) for u, v in pts for w in (-0.0005, 0.0009)])
    # As vértebras das costas (as do meio ficam por baixo do suporte do jarro).
    for y in (0.728, 0.757, 0.786, 0.912, 0.940):
        q, n = on_body(M, CHEST, 90, y, 0.002)
        q2 = CHEST.point(90, y + 0.004, 0.002)
        vertebra(p, q, (q2 - q).normalized(), 1.05)
    # A gola: aro escuro inclinado para a nuca e o colar de bronze.
    c, d = spine_at(NECK, 0.0)
    g = frame(c, d)
    mtube(p, "dark", sub(g, 0, -0.004, 0), 0.068, 0.020, 28, radius2=0.058, bevel=0.004)
    mring(p, "metal", sub(g, 0, 0.007, 0), 0.053, 0.005, 28, 8)
    # Parafusos das costelas, à frente e atrás.
    for deg, y in ((-150, 0.920), (-30, 0.920), (-152, 0.802), (-28, 0.802), (30, 0.922), (150, 0.922), (34, 0.798), (146, 0.798)):
        q, n = on_body(M, CHEST, deg, y)
        bolt(p, q, n, 0.0050)


def neck(p):
    """O pescoço: curto, a sair da gola para a frente, em três anéis, com dois fios atrás."""
    folded(p, "rubber", NECK, 0.0370, 0.0042, 3, 22)
    c, d = spine_at(NECK, 1.0)
    mtube(p, "metal", frame(c - d * 0.003, d), 0.046, 0.009, 24, bevel=0.002)
    for sgn in (-1, 1):
        pts = []
        for t, r in ((0.06, 0.048), (0.35, 0.051), (0.65, 0.050), (0.92, 0.043)):
            c, d = spine_at(NECK, t)
            m = frame(c, d)
            a = math.radians(90 - 42 * sgn)
            pts.append(at(m, r * math.cos(a), 0, r * math.sin(a)))
        hose(p, pts, 0.0034, "label", step=0.01)


# ======================================================================================
# Cabeça: a mesma cápsula com folhas, com um visor novo
# ======================================================================================
HC = Vector((0.0, 1.232, -0.016))
HR, HCYL, HTOP, HLOW = 0.208, 0.064, 0.172, 0.150


def _head_rows():
    rows = []
    for k in range(0, 9):
        a = math.radians(90 - 90 * k / 8)
        rows.append((HC.y - HCYL - HLOW * math.sin(a), 0, HC.z, max(0.003, HR * math.cos(a)), max(0.003, HR * math.cos(a)), max(0.003, HR * math.cos(a))))
    rows.append((HC.y, 0, HC.z, HR + 0.0015, HR + 0.0015, HR + 0.0015))
    for k in range(0, 9):
        a = math.radians(90 * k / 8)
        rows.append((HC.y + HCYL + HTOP * math.sin(a), 0, HC.z, max(0.003, HR * math.cos(a)), max(0.003, HR * math.cos(a)), max(0.003, HR * math.cos(a))))
    return rows


class Head(Body):
    """A cápsula da cabeça, calculada (sem interpolar): meio cilindro com duas cúpulas."""

    def __init__(self):
        self.n = 2.0
        self.ys = [HC.y - HCYL - HLOW, HC.y + HCYL + HTOP]

    def row(self, y):
        d = y - HC.y
        if d > HCYL:
            k = math.sqrt(max(0.0, 1 - ((d - HCYL) / HTOP) ** 2))
        elif d < -HCYL:
            k = math.sqrt(max(0.0, 1 - ((-d - HCYL) / HLOW) ** 2))
        else:
            k = 1.0
        r = max(0.0015, HR * k)
        return [0.0, HC.z, r, r, r]


HEAD = Head()
VISOR_C = (0.0, HC.y - 0.012)


def visor_sdf(x, y):
    """O contorno do visor: duas lentes redondas fundidas por baixo num sorriso (menos = dentro)."""
    d1 = math.hypot(abs(x) - 0.060, y - 0.008) - 0.078
    ey = (y + 0.010 - 0.9 * x * x) / 0.070
    d2 = (math.hypot(x / 0.128, ey) - 1.0) * 0.070
    k = 0.030
    h = max(0.0, min(1.0, 0.5 + 0.5 * (d2 - d1) / k))
    return d2 + (d1 - d2) * h - k * h * (1 - h)


def visor_radius(deg):
    c, s = math.cos(math.radians(deg)), math.sin(math.radians(deg))
    lo, hi = 0.0, 0.2
    for _ in range(40):
        mid = (lo + hi) / 2
        if visor_sdf(c * mid, s * mid) < 0:
            lo = mid
        else:
            hi = mid
    return lo


def on_face(x, y, lift=0.0):
    """Ponto da frente da cabeça por cima de (x, y) do visor, levantado `lift`."""
    yy = VISOR_C[1] + y
    r = HEAD.row(yy)[2]
    xx = max(-r * 0.999, min(r * 0.999, x))
    q = Vector((xx, yy, HC.z - math.sqrt(max(0.0, r * r - xx * xx))))
    c = Vector((0, HC.y, HC.z))
    return q + (q - c).normalized() * lift


def visor(p, face_role="face"):
    """O visor simpático: vidro abaulado em forma de óculos que sorriem, com vedante escuro e
    moldura creme redonda. As UV são as do retângulo à volta (0-1), como nos ecrãs do kit."""
    n = 72
    edge = [visor_radius(360.0 * k / n) for k in range(n)]
    pts = [(edge[k] * math.cos(math.tau * k / n), edge[k] * math.sin(math.tau * k / n)) for k in range(n)]
    x0, x1 = min(q[0] for q in pts), max(q[0] for q in pts)
    y0, y1 = min(q[1] for q in pts), max(q[1] for q in pts)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    rings = []
    for j in range(8):
        f = 1.0 - j / 8
        rings.append([bm.verts.new(on_face(x * f, y * f, 0.0075 + 0.006 * (1 - f * f))) for x, y in pts])
    centre = bm.verts.new(on_face(0, 0, 0.0135))
    where = {}
    for ring, f in zip(rings, (1.0 - j / 8 for j in range(8))):
        for v, (x, y) in zip(ring, pts):
            where[v] = (x * f, y * f)
    where[centre] = (0.0, 0.0)
    faces = []
    for a, b in zip(rings, rings[1:]):
        for k in range(n):
            faces.append(bm.faces.new((a[k], a[(k + 1) % n], b[(k + 1) % n], b[k])))
    for k in range(n):
        faces.append(bm.faces.new((rings[-1][k], rings[-1][(k + 1) % n], centre)))
    for f in faces:
        for loop in f.loops:
            x, y = where[loop.vert]
            loop[uv].uv = (1.0 - (x - x0) / (x1 - x0), (y - y0) / (y1 - y0))
    bm.normal_update()
    if faces[0].normal.z > 0:
        bmesh.ops.reverse_faces(bm, faces=faces)
    p.add(face_role, bm, Matrix.Identity(4))
    loop = lambda k, lift: [on_face(x * k, y * k, lift) for x, y in pts]
    ring_tube(p, "rubber", loop(1.012, 0.0045), 0.0062, 8)
    ring_tube(p, "trim", loop(1.075, 0.0030), 0.0092, 10)
    return (x1 - x0, y1 - y0, (x0 + x1) / 2, (y0 + y1) / 2)


def ring_tube(p, role, pts, radius, sides=8):
    """Tubo fechado ao longo de um contorno."""
    n = len(pts)
    sides = bn._lod(sides, 5)
    c = sum(pts, Vector()) / n
    bm = bmesh.new()
    rings = []
    for i, q in enumerate(pts):
        t = (pts[(i + 1) % n] - pts[i - 1]).normalized()
        o = q - c
        o = (o - t * o.dot(t)).normalized()
        b = t.cross(o)
        rings.append([bm.verts.new(q + (o * math.cos(a) + b * math.sin(a)) * radius)
                      for a in (k / sides * math.tau for k in range(sides))])
    for i in range(n):
        a, b = rings[i], rings[(i + 1) % n]
        for k in range(sides):
            bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, Matrix.Identity(4))


def ear(p, side):
    """Uma folha-orelha com o seu pino (roda no cubo de bronze da cabeça)."""
    root = Vector((side * (HR + 0.034), HC.y + 0.040, HC.z + 0.006))
    along = Vector((side * 0.86, 0.50, 0.10)).normalized()
    ball(p, "metal", root - Vector((side * 0.004, 0, 0)), 0.0165, 16)
    stem(p, "trim", [root, root + along * 0.020, root + along * 0.045], 0.0085, 0.0062, 10)
    leaf(p, "shell", root + along * 0.022, along, (0.0, 0.10, -1.0), 0.300, 0.190, curl=20, fold=0.20, thick=0.0085, veins=4,
         widest=0.44, sharp=0.95)


def head(p, face_role="face"):
    M = Matrix.Identity(4)
    y0, y1 = HEAD.ys
    solid(p, "dark", M, HEAD, y0 + 0.004, y1 - 0.004, -0.008, nu=40, nv=22)
    band_y = HC.y + 0.076
    # O casco: a cúpula de cima em duas metades, o friso creme e a parte de baixo em três.
    for a, b in ((-89.6, 89.6), (90.4, 269.6)):
        shell(p, "shell", M, HEAD, (a, b), (band_y + 0.0085, y1 - 0.0015), nu=22, nv=12)
    for a, b in ((-179.5, -0.5), (0.5, 179.5)):
        shell(p, "trim", M, HEAD, (a, b), (band_y - 0.0070, band_y + 0.0070), 0.0032, 0.009, nu=24, nv=2)
    for a, b in ((-166, -14), (-13, 89.5), (90.5, 193)):
        shell(p, "shell", M, HEAD, (a, b), (y0 + 0.022, band_y - 0.0085), nu=20, nv=12)
    # O fundo da cabeça: a tampa creme onde entra o pescoço.
    c, d = spine_at(NECK, 1.0)
    mtube(p, "trim", T(0, y0 + 0.012, HC.z + 0.002), 0.072, 0.016, 28, radius2=0.088, bevel=0.003)
    visor(p, face_role)
    # As folhas-orelha: o cubo de bronze com parafusos, a cabeça do pino e a folha com nervuras.
    for side in (-1, 1):
        hub = frame((side * (HR + 0.004), HC.y + 0.040, HC.z + 0.006), (side, 0, 0))
        mtube(p, "dark", sub(hub, 0, -0.004, 0), 0.044, 0.016, 26, bevel=0.003)
        mtube(p, "metal", sub(hub, 0, 0.010, 0), 0.036, 0.018, 24, bevel=0.003)
        for k in range(5):
            a = math.radians(72 * k + 18)
            bolt(p, at(hub, 0.0275 * math.cos(a), 0.0190, 0.0275 * math.sin(a)), (side, 0, 0), 0.0036, washer=False)
    # O rebento: caule torto, duas folhinhas e o botão de luz.
    mtube(p, "dark", T(0, y1 + 0.004, HC.z), 0.032, 0.022, 20, bevel=0.003)
    mring(p, "metal", T(0, y1 + 0.013, HC.z), 0.027, 0.0038, 22, 8)
    tip = Vector((0.010, y1 + 0.108, HC.z - 0.004))
    stem(p, "label", [(0, y1 + 0.008, HC.z), (-0.006, y1 + 0.040, HC.z), (0.000, y1 + 0.075, HC.z - 0.002), tip], 0.0092, 0.0062, 12)
    for side in (-1, 1):
        leaf(p, "shell", tip + Vector((side * 0.004, -0.024, 0)), (side * 0.90, 0.46, 0.0), (0, 0.6, -0.8), 0.098, 0.058, curl=34, fold=0.25,
             thick=0.005, veins=2)
    ball(p, "glow", tip + Vector((0.002, 0.018, 0)), 0.0205, 16)
    # Sensores: a câmara pequena e o microfone, por cima da moldura; o fio da câmara entra no casco.
    q, n = on_body(M, HEAD, -90 - 40, band_y + 0.030)
    cam = frame(q, n)
    mtube(p, "metal", sub(cam, 0, 0.004, 0), 0.0195, 0.012, 20, bevel=0.002)
    mtube(p, "dark", sub(cam, 0, 0.012, 0), 0.0150, 0.010, 18, bevel=0.002)
    dome(p, "screen", sub(cam, 0, 0.0165, 0), 0.0118, 0.005, 16)
    q, n = on_body(M, HEAD, -90 + 40, band_y + 0.026)
    mic = frame(q, n)
    mtube(p, "metal", sub(mic, 0, 0.002, 0), 0.0110, 0.006, 16, bevel=0.0015)
    mtube(p, "glow", sub(mic, 0, 0.006, 0), 0.0062, 0.003, 12)
    # A marca da equipa no cimo, o «06» atrás e os parafusos do casco.
    crest = lambda x, y: on_face(0.040 * x, y1 - 0.028 - VISOR_C[1] + 0.0085 * y, 0.0024)
    oval(p, "team", M, crest, Vector((0, HC.y, HC.z)), round_edge(3.2), 0.004, 0.0012, 36, 3)
    q, n = on_body(M, HEAD, 90, HC.y - 0.020, 0.0004)
    serial(p, plane(q - Vector((0, 0, 0)), n, (1, 0, 0)), "06", 0.044, "trim", 0.0022)
    for deg in (-8, 28, 62, 118, 152, 188):
        q, n = on_body(M, HEAD, deg, HC.y - 0.075)
        bolt(p, q, n, 0.0050)
        q, n = on_body(M, HEAD, deg, band_y + 0.022)
        bolt(p, q, n, 0.0050)


# ======================================================================================
# O jarro de flores às costas
# ======================================================================================
POT = Vector((0.0, 0.722, 0.296))
POT_H = 0.196


def daisy(p, m, size, centre="glow", petal="trim"):
    """Malmequer: oito pétalas e o miolo aceso (`m`: Y para fora da flor)."""
    petals(p, petal, m, 8, 0.008 * size, 0.034 * size, 0.021 * size, 74, 0.12, 0.0035 * size, 11)
    dome(p, centre, sub(m, 0, 0.001 * size, 0), 0.0125 * size, 0.008 * size, 16)


def pot(p, plant):
    """O jarro de barro, preso por uma cinta a um suporte aparafusado nas costas, com terra
    (`plant` é a peça das folhas grandes e das três flores, que baloiça); as alças passam por cima
    dos ombros."""
    M = T(*POT) @ Matrix.Rotation(math.radians(8), 4, "X")
    H = POT_H
    lathe(p, "hazard", M, [(0.0, 0.0), (0.072, 0.0), (0.079, 0.004), (0.100, H - 0.050), (0.1005, H - 0.046)], 40)
    lathe(p, "hazard", M, [(0.1005, H - 0.052), (0.1150, H - 0.050), (0.1190, H - 0.043), (0.1215, H - 0.007), (0.1180, H), (0.1080, H),
                           (0.1050, H - 0.005), (0.1030, H - 0.034)], 40)
    dome(p, "rubber", sub(M, 0, H - 0.028, 0), 0.1045, 0.018, 32)
    # A cinta escura com o fecho de bronze, e o suporte creme com quatro parafusos.
    belt = Body([(0.060, 0, 0, 0.0874, 0.0874, 0.0874), (0.094, 0, 0, 0.0924, 0.0924, 0.0924)], 2.0)
    for a, b in ((-179.6, -0.4), (0.4, 179.6)):
        shell(p, "dark", M, belt, (a, b), (0.061, 0.093), 0.0048, 0.006, 0.0018, 24, 2)
    for deg in (58, 122):
        q, n = on_body(M, belt, deg, 0.077, 0.0048)
        bolt(p, q, n, 0.0060)
    q, n = on_body(M, belt, 90, 0.077, 0.0048)
    mbox(p, "metal", frame(q + n * 0.003, M.to_3x3() @ Vector((0, 1, 0)), front=-n), (0.034, 0.038, 0.007), 0.003, 2)
    back = CHEST.point(90, 0.850)
    mbox(p, "trim", T(0, 0.850, back.z + 0.010), (0.122, 0.104, 0.018), 0.008, 3)
    mbox(p, "dark", T(0, 0.838, back.z + 0.028), (0.072, 0.050, 0.036), 0.006, 2)
    for x in (-0.048, 0.048):
        for y in (0.810, 0.890):
            bolt(p, (x, y, back.z + 0.019), (0, 0, 1), 0.0062)
    # As folhas grandes. As duas de cima abrem-se de frente, dos lados da cabeça; as outras caem
    # para os lados e para trás.
    root = (M @ Vector((0, H - 0.014, 0, 1))).to_3d()
    big = []        # raiz (x, z), direção, face de cima, comprimento, largura, curva
    for k in (-1, 1):
        big += [((0.040 * k, -0.018), (0.86 * k, 0.80, -0.04), (-0.30 * k, 0.42, -1.0), 0.400, 0.158, 44),
                ((0.052 * k, 0.010), (0.98 * k, 0.40, 0.16), (0, 1.0, -0.25), 0.350, 0.142, 58),
                ((0.032 * k, 0.044), (0.62 * k, 0.72, 0.66), (0, 1.0, 0.35), 0.320, 0.138, 62)]
    big.append(((0.0, 0.050), (0.05, 0.94, 0.52), (0, 0.5, 1.0), 0.300, 0.132, 40))
    for (x, z), along, up, length, width, curl in big:
        a = Vector(along).normalized()
        start = root + Vector((x, 0, z))
        stem(plant, "label", [start, start + a * 0.03, start + a * 0.065], 0.0090, 0.0072, 10)
        leaf(plant, "label", start + a * 0.024, a, up, length, width, curl, 0.24, 0.0068, veins=5, widest=0.45)
    # As flores: três malmequeres de tamanhos diferentes.
    for (x, z), tip, size in (((0.018, -0.040), (0.196, 0.236, -0.006), 2.0), ((-0.022, -0.036), (-0.212, 0.196, 0.000), 1.7),
                              ((0.016, 0.052), (0.060, 0.215, 0.120), 1.7)):
        a = root + Vector((x, -0.004, z))
        b = root + Vector(tip)
        mid = a.lerp(b, 0.55) + Vector((-0.10 * tip[0], 0.040, 0))
        stem(plant, "label", [a, mid, b], 0.0056, 0.0044, 10)
        daisy(plant, frame(b, (b - mid).normalized() * 0.5 + (Vector((0, 0.15, -1.0)) if tip[2] < 0.05 else Vector((0.3, 0.5, 0.8)))), size)


def straps(p):
    """As alças do jarro, por cima dos ombros: correias escuras com fivelas de bronze."""
    for side in (-1, 1):
        pts, nrm = [], []

        def put(deg, y, lift=0.0040):
            q, n = on_body(Matrix.Identity(4), CHEST, deg, y, lift)
            pts.append(Vector((q.x * side, q.y, q.z)))
            nrm.append(Vector((n.x * side, n.y, n.z)))
        for k in range(7):
            put(lerp(-30, -46, k / 6), lerp(0.786, 0.932, k / 6))
        put(-50, 0.948)
        put(-54, 0.9605)
        # Por cima do ombro, entre a gola e a ombreira.
        for z in (-0.004, 0.024, 0.052):
            pts.append(Vector((side * 0.080, 0.9735 - 1.6 * (z - 0.024) ** 2, z)))
            nrm.append(Vector((0, 1, 0)))
        put(56, 0.958)
        for k in range(5):
            put(lerp(52, 62, k / 4), lerp(0.942, 0.878, k / 4))
        band(p, "dark", pts, nrm, 0.024, 0.0042)
        q, n = on_body(Matrix.Identity(4), CHEST, -36, 0.842, 0.0080)
        q.x, n.x = q.x * side, n.x * side
        up = (Vector((pts[4].x, pts[4].y, pts[4].z)) - Vector((pts[2].x, pts[2].y, pts[2].z))).normalized()
        m = frame(q, up, front=-n)
        for u, v, w, h in ((-0.0145, 0, 0.004, 0.026), (0.0145, 0, 0.004, 0.026), (0, 0.012, 0.031, 0.004), (0, -0.012, 0.031, 0.004)):
            mbox(p, "metal", sub(m, u, v, -0.001), (w, h, 0.005), 0.0015, 1)
        rod(p, "metal", at(m, -0.013, 0, -0.002), at(m, 0.013, 0, -0.002), 0.0016, 6)
        q, n = on_body(Matrix.Identity(4), CHEST, -30, 0.786, 0.0085)
        bolt(p, Vector((q.x * side, q.y, q.z)), Vector((n.x * side, n.y, n.z)), 0.0056)


# ======================================================================================
# Ombros e braços
# ======================================================================================
CAP = Body([
    (0.864, 0.232, 0.018, 0.064, 0.070, 0.070), (0.880, 0.233, 0.018, 0.071, 0.079, 0.079),
    (0.904, 0.232, 0.018, 0.070, 0.078, 0.078), (0.930, 0.228, 0.018, 0.058, 0.065, 0.065),
    (0.948, 0.223, 0.018, 0.038, 0.044, 0.044), (0.956, 0.220, 0.018, 0.014, 0.018, 0.018)], 2.15)


def shoulder(p, side):
    """Ombreira redonda, baixa, por cima do tambor do ombro: a cúpula verde, a borda creme e, no
    cimo, a marca da equipa."""
    M = Matrix.Identity(4) if side > 0 else S
    solid(p, "dark", M, CAP, 0.870, 0.952, -0.006, nu=28, nv=8)
    shell(p, "shell", M, CAP, (-90, 90), (0.8825, 0.9545), nu=18, nv=8)
    shell(p, "shell", M, CAP, (90.8, 269.2), (0.8825, 0.9545), nu=18, nv=8)
    for a, b in ((-179.6, -0.4), (0.4, 179.6)):
        shell(p, "trim", M, CAP, (a, b), (0.8655, 0.881), 0.0035, 0.008, 0.0028, 18, 2)
    q, n = on_body(M, CAP, 0, 0.952)
    top = frame(Vector((side * 0.220, 0.9555, 0.018)), (side * 0.10, 1, 0))
    mtube(p, "metal", sub(top, 0, 0.000, 0), 0.0215, 0.008, 24, bevel=0.002)
    mtube(p, "team", sub(top, 0, 0.0045, 0), 0.0155, 0.004, 22, bevel=0.0012)
    for deg in (-52, 0, 52):
        q, n = on_body(M, CAP, deg, 0.8732, 0.0036)
        bolt(p, q, n, 0.0038, washer=False)
    # O tambor do ombro, com os dois aros de bronze, encostado às costelas.
    drum = frame((side * 0.193, SHOULDER.y - 0.010, SHOULDER.z), (1, 0, 0))
    mtube(p, "dark", drum, 0.034, 0.066, 24, bevel=0.003)
    for u in (-0.018, 0.018):
        mtube(p, "metal", sub(drum, 0, u, 0), 0.0368, 0.0055, 24)


def upper_arm(p, side):
    """O braço aberto, como o do BIT: varão grosso, dois finos e pistão entre duas caixas escuras;
    a trepadeira (um fio verde com fichas) dá volta e meia ao varão e tem uma folhinha."""
    F = limb(SHOULDER, ELBOW, side)
    ln = (SHOULDER - ELBOW).length
    mbox(p, "dark", sub(F, 0.0, -0.028, 0.0), (0.046, 0.052, 0.058), 0.012, 3)
    mbox(p, "dark", sub(F, 0.0, -ln + 0.030, 0.0), (0.050, 0.034, 0.058), 0.010, 3)
    mtube(p, "metal", sub(F, 0.004, -ln / 2, 0.0), 0.0155, ln - 0.07, 16, bevel=0.002)
    for w in (-0.0225, 0.0225):
        mtube(p, "metal", sub(F, -0.004, -ln / 2, w), 0.0056, ln - 0.06, 10)
    for v in (-0.058, -ln + 0.051):
        mtube(p, "dark", sub(F, 0.004, v, 0.0), 0.0215, 0.012, 18, bevel=0.002)
        mtube(p, "metal", sub(F, 0.004, v - math.copysign(0.0075, v + ln / 2), 0.0), 0.0190, 0.003, 16)
    a0, a1, turns = -0.057, -ln + 0.050, 1.45
    pts = []
    for k in range(13):
        t = k / 12
        a = math.radians(-70 + 360 * turns * t)
        pts.append(at(F, 0.004 + 0.0285 * math.cos(a), lerp(a0, a1, t), 0.0285 * math.sin(a)))
    hose(p, pts, 0.0044, "label", 10, 0.008)
    for q, d in ((pts[0], pts[0] - pts[1]), (pts[-1], pts[-1] - pts[-2])):
        mtube(p, "metal", frame(q, d), 0.0068, 0.009, 12, bevel=0.001)
    out = (pts[6] - at(F, 0.004, lerp(a0, a1, 0.5), 0)).normalized()
    leaf(p, "label", pts[6] + out * 0.003, out + F.to_3x3() @ Vector((0, -0.8, 0)), F.to_3x3() @ Vector((0, 1, 0)) + out * 0.6, 0.044, 0.026,
         30, 0.2, 0.0026, veins=0)


FORE = Body([
    (-0.170, 0.002, 0.000, 0.0470, 0.0480, 0.0480), (-0.148, 0.004, 0.000, 0.0550, 0.0560, 0.0560),
    (-0.113, 0.006, 0.000, 0.0630, 0.0640, 0.0640), (-0.080, 0.006, 0.000, 0.0630, 0.0640, 0.0640),
    (-0.050, 0.005, 0.000, 0.0550, 0.0560, 0.0560), (-0.030, 0.003, 0.000, 0.0450, 0.0460, 0.0460)], 2.2)
CUFF_V = -0.168


# ======================================================================================
# O antebraço que se transforma: a mão de um lado do rotor, o cano do outro
# ======================================================================================
# Tudo no referencial do antebraço (u para fora, v para o cotovelo, w para trás). Em repouso o cano
# está dentro do antebraço, à vista pela janela, com a boca para o cotovelo. Para armar:
#   1. os dedos fecham o punho, o pulso endireita-se e as pétalas do pulso abrem;
#   2. as duas cascas afastam-se em calhas, cada uma com metade do anel das pétalas;
#   3. o rotor dá meia volta no eixo do pulso: a mão entra no antebraço e o cano sai;
#   4. as cascas fecham; o anel corre pelo cano até à boca, o cano estica-se e as pétalas abrem em
#      flor; o funil das sementes sobe da escotilha em três anéis.
# Desarmar é o mesmo ao contrário. `arm_motion(t)` dá a posição de cada peça (t: 0 = mão, 1 = arma).
LN = (ELBOW - WRIST).length
PIVOT = -0.183                  # o eixo do rotor
RING_V = -0.1680                # o anel das pétalas, no fim do antebraço
SLEEVE = (-0.170, -0.064)       # o cano de fora, em repouso (dentro do antebraço)
TUBE_OUT = 0.064                # quanto o cano de dentro se estica
RING_RUN = 0.166                # quanto o anel corre até à boca
PETALS = 8
PETAL_CLOSED, PETAL_FLOWER = 8.0, 74.0
HATCH_V = -0.092
FUNNEL = ((0.0120, 0.0190), (0.0190, 0.0275), (0.0275, 0.0375))      # raios (pé, boca) dos três anéis
DOORS = {"f": -1, "t": 1}       # a casca da frente (-w) e a de trás (+w)


def gear(p, role, m, radius, teeth, width):
    """Roda dentada no eixo Y local."""
    n = teeth * 4
    prof = []
    for k in range(n):
        r = radius if k % 4 in (1, 2) else radius * 0.80
        a = (k + (0.15 if k % 4 in (0, 2) else -0.15)) / n * math.tau
        prof.append((r * math.cos(a), r * math.sin(a)))
    bn.prism(p, role, sub(m, 0, 0, 0, rot=(90, 0, 0)), prof, width, 0.0006)


def forearm(model, side, sfx):
    """As peças fixas do antebraço, as duas cascas e o funil recolhido."""
    F = limb(ELBOW, WRIST, side)
    bone = "antebraco" + sfx
    # A base: o cotovelo, o bloco de cima com o friso e a forquilha que segura o rotor.
    p = model.part("antebraco" + sfx, bone)
    bn.elbow(p, F @ Matrix.Scale(0.80, 4))
    solid(p, "dark", F, FORE, -0.052, -0.030, -0.007, nu=28, nv=3)
    for a, b in ((-179.6, -0.4), (0.4, 179.6)):
        shell(p, "trim", F, FORE, (a, b), (-0.0350, -0.0290), 0.003, 0.010, 0.002, 18, 2)
    for w in (-1, 1):
        mbox(p, "dark", sub(F, 0, (PIVOT - 0.048) / 2, w * 0.0500), (0.018, -PIVOT - 0.036, 0.0066), 0.003, 2)
        mbox(p, "metal", sub(F, 0.0, -0.108, w * 0.0462), (0.0060, 0.092, 0.0022), 0.0008, 1)
        for u in (-0.0205, 0.0205):       # as hastes por onde as cascas correm
            for v in (-0.058, -0.150):
                mtube(p, "metal", sub(F, u, v, w * 0.034, rot=(90, 0, 0)), 0.0034, 0.030, 10)
        mtube(p, "metal", sub(F, 0, PIVOT, w * 0.0540, rot=(90, 0, 0)), 0.0125, 0.0050, 20, bevel=0.001)
        axle_end(p, sub(F, 0, PIVOT, w * 0.0562, rot=(90 * w, 0, 0)), 0.0072, 0.0104, tip=False)
    for key, w in DOORS.items():
        p = model.part(f"casca_{key}{sfx}", bone)
        edge = lambda a, b: (a, b) if w < 0 else (-b, -a)
        shell(p, "shell", F, FORE, edge(-122, -0.6), (-0.1630, -0.0365), nu=17, nv=10)
        for lo, hi in ((-0.0660, -0.0365), (-0.1630, -0.1390)):
            shell(p, "trim", F, FORE, edge(-179.4, -124), (lo, hi), nu=7, nv=3)
        # O forro escuro, com o pistão e o fio que vão com a casca.
        shell(p, "dark", F, FORE, edge(-119, -4), (-0.1600, -0.0395), -0.0078, 0.004, 0.001, 14, 6)
        x, z = -0.0215, w * 0.0480
        mtube(p, "dark", sub(F, x, -0.086, z), 0.0068, 0.040, 12, bevel=0.0012)
        mtube(p, "metal", sub(F, x, -0.124, z), 0.0042, 0.044, 10)
        for v, r in ((-0.0665, 0.0080), (-0.1065, 0.0076), (-0.1440, 0.0062)):
            mtube(p, "metal", sub(F, x, v, z), r, 0.0030, 12)
        for deg, v in ((-28, -0.052), (-28, -0.150)):
            q, n = on_body(F, FORE, deg if w < 0 else -deg, v)
            bolt(p, q, n, 0.0042)
        if w < 0:
            # A escotilha do funil e, ao lado, o friso com a luz de estado.
            q, n = on_body(F, FORE, -90, HATCH_V)
            lid = frame(q, n)
            mring(p, "metal", sub(lid, 0, 0.0004, 0), 0.0410, 0.0032, 34, 8)
            mtube(p, "dark", sub(lid, 0, -0.0045, 0), 0.0400, 0.0060, 32)
        else:
            for v0, v1, role, lift, k in ((-0.124, -0.066, "trim", 0.0020, 17), (-0.108, -0.082, "glow", 0.0032, 7)):
                shell(p, role, F, FORE, (48 - k, 48 + k), (v0, v1), lift, 0.005, 0.0016, 5, 3)
    q, n = on_body(F, FORE, -90, HATCH_V)
    lid = frame(q, n)
    for k, (r0, r1) in enumerate(FUNNEL):
        p = model.part(f"funil{k}{sfx}", bone)
        t = 0.0024
        lathe(p, "trim", sub(lid, 0, -0.0145 - 0.0004 * k, 0), [(r0, 0.0), (r1, 0.0205), (r1 + 0.0008, 0.0215), (r1 - t, 0.0218), (r0 - t, 0.0006)], 34)
        lathe(p, "trim", sub(lid, 0, -0.0145 - 0.0004 * k, 0), [(r0 - t, 0.0006), (r0, 0.0)], 34)
        if k == 0:      # as sementes, no fundo
            mtube(p, "dark", sub(lid, 0, -0.0125, 0), r0 - 0.001, 0.003, 22)
            for i in range(7):
                a = math.radians(60 * i)
                r = 0.0 if i == 6 else 0.0090
                ball(p, "glow", at(lid, r * math.cos(a), -0.0035, r * math.sin(a)), 0.0048, 10)
        if k == 2:
            mring(p, "metal", sub(lid, 0, 0.0072, 0), r1 - 0.0006, 0.0018, 34, 6)


def ring_halves(model, side, sfx):
    """O anel de bronze em duas metades, com as oito pétalas articuladas."""
    F = limb(ELBOW, WRIST, side)
    bone = "antebraco" + sfx
    for key, w in DOORS.items():
        p = model.part(f"anel_{key}{sfx}", bone)
        n = 14
        a0, a1 = (-179, -1) if w < 0 else (1, 179)
        outer = [(0.0505 * math.cos(math.radians(lerp(a0, a1, k / n))), 0.0505 * math.sin(math.radians(lerp(a0, a1, k / n)))) for k in range(n + 1)]
        inner = [(0.0345 * math.cos(math.radians(lerp(a1, a0, k / n))), 0.0345 * math.sin(math.radians(lerp(a1, a0, k / n)))) for k in range(n + 1)]
        # O polígono é (u, w); o prisma extrude em v.
        bn.prism(p, "metal", F @ T(0, RING_V, 0) @ Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, 1, 0, 0), (0, 0, 0, 1))), outer + inner, 0.0070, 0.0010)
        for k in range(4):
            a = math.radians(lerp(a0, a1, (k + 0.5) / 4))
            bolt(p, at(F, 0.0425 * math.cos(a), RING_V - 0.0036, 0.0425 * math.sin(a)), F.to_3x3() @ Vector((0, -1, 0)), 0.0030, washer=False)
    for k in range(PETALS):
        p = model.part(f"petala{k}{sfx}", bone)
        petal(p, F, k)


def petal_axes(k):
    a = math.radians(22.5 + 45 * k)
    R, A = Vector((math.cos(a), 0, math.sin(a))), Vector((0, -1, 0))
    return R, A, A.cross(R)


def petal(p, F, k):
    """Uma pétala do punho, na posição fechada (tulipa à volta do pulso), com a charneira."""
    R, A, side_ = petal_axes(k)
    o = math.radians(PETAL_CLOSED)
    along, up = A * math.cos(o) + R * math.sin(o), A * math.sin(o) - R * math.cos(o)
    root = Vector((0, RING_V - 0.0050, 0)) + R * 0.0460
    length, width = 0.050, 0.0400

    def f(s, t):
        x = 2 * s - 1
        t = 1 - (1 - t) ** 1.6
        w = width / 2 * max(0.02, math.sin(math.pi * (0.16 + 0.84 * t ** 1.5))) ** 0.50
        return root + along * (length * t) + side_ * (x * w) + up * (0.10 * (x * x * w + length * 0.30 * t * t))
    skin(p, "trim", F, f, tuple(-up), 0.0050, 0.0018, 10, 10)
    mtube(p, "metal", F @ frame(root, side_), 0.0036, 0.0205, 10)


def rotor(model, side, sfx):
    """O rotor do pulso: o eixo com as rodas dentadas, o cano de fora, o de dentro e o miolo."""
    F = limb(ELBOW, WRIST, side)
    bone = "antebraco" + sfx
    p = model.part("rotor" + sfx, bone)
    ax = sub(F, 0, PIVOT, 0, rot=(90, 0, 0))
    mtube(p, "dark", ax, 0.0215, 0.056, 24, bevel=0.003)
    mtube(p, "metal", ax, 0.0085, 0.094, 14)
    for w in (-1, 1):
        gear(p, "metal", sub(F, 0, PIVOT, w * 0.0355, rot=(90, 0, 0)), 0.0225, 12, 0.0065)
    v0, v1 = SLEEVE
    mid = (v0 + v1) / 2
    mtube(p, "shell", sub(F, 0, mid, 0), 0.0305, v1 - v0, 30, bevel=0.002)
    for v in (v0 + 0.022, v1 - 0.026):
        mtube(p, "trim", sub(F, 0, v, 0), 0.0328, 0.017, 30, bevel=0.0026)
        for s in (-1, 1):
            mtube(p, "metal", sub(F, 0, v + s * 0.0108, 0), 0.0322, 0.0026, 30)
    mtube(p, "metal", sub(F, 0, v1 - 0.004, 0), 0.0328, 0.009, 30, bevel=0.002)
    # O fio do cano, preso por braçadeiras.
    u = 0.0350
    R = F.to_3x3()
    hose(p, [at(F, 0.0290, v0 + 0.006, 0), at(F, u, v0 + 0.018, 0), at(F, u + 0.0012, mid, 0), at(F, u, v1 - 0.022, 0), at(F, 0.0290, v1 - 0.010, 0)],
         0.0030, "label", 8)
    clamp(p, at(F, u + 0.0012, mid, 0), R @ Vector((0, 1, 0)), R @ Vector((1, 0, 0)), 0.0030)
    p = model.part("cano" + sfx, bone)
    mtube(p, "dark", sub(F, 0, v1 - 0.050, 0), 0.0262, 0.092, 28, bevel=0.002)
    for v in (v1 - 0.030, v1 - 0.050):
        mtube(p, "metal", sub(F, 0, v, 0), 0.0276, 0.0050, 28, bevel=0.001)
    mtube(p, "metal", sub(F, 0, v1 + 0.0010, 0), 0.0300, 0.0110, 30, bevel=0.002)
    p = model.part("miolo" + sfx, bone)
    m = sub(F, 0, v1 + 0.0060, 0)
    mtube(p, "dark", m, 0.0265, 0.004, 28)
    mtube(p, "glow", sub(m, 0, 0.0025, 0), 0.0238, 0.0036, 28, bevel=0.0012)
    mtube(p, "screen", sub(m, 0, 0.0044, 0), 0.0145, 0.003, 24)
    for k in range(8):
        a = math.radians(45 * k + 22.5)
        ball(p, "metal", at(m, 0.0192 * math.cos(a), 0.0050, 0.0192 * math.sin(a)), 0.0026, 8)


HAND = {      # (dedos: três juntas; polegar: duas juntas; quanto o polegar roda para a palma)
    "solta": ((14, 24, 16), (14, 20), 0.0),
    "aberta": ((3, 6, 5), (4, 6), 0.0),
    "punho": ((84, 96, 62), (4, 8), 1.0),
}
DIGITS = ((0.034, 0.026, 0.021), (0.037, 0.028, 0.022), (0.035, 0.027, 0.021), (0.029, 0.022, 0.018))
THUMB = (0.027, 0.024)


def mix_pose(a, b, t):
    pa, pb = HAND[a], HAND[b]
    return (tuple(lerp(x, y, t) for x, y in zip(pa[0], pb[0])), tuple(lerp(x, y, t) for x, y in zip(pa[1], pb[1])), lerp(pa[2], pb[2], t))


def hand_frame(side, pronation=PRONATION):
    return limb(WRIST, WRIST - (ELBOW - WRIST), side) @ Matrix.Rotation(math.radians(pronation), 4, "Y") @ Matrix.Scale(HAND_SCALE, 4)


def hand_matrices(H, pose):
    """A posição de cada peça da mão (referencial `H` do pulso) numa pose: a palma, as três
    falanges de cada dedo e as três peças do polegar."""
    bends, thumb, tuck = pose
    palm = sub(H, 0, -0.056, 0)
    out = {"palma": H}
    for i, lengths in enumerate(DIGITS):
        cur = sub(palm, 0.001, -0.040 + (0.003 if i == 3 else 0.0), -0.0318 + i * 0.0212)
        for k, length in enumerate(lengths):
            cur = sub(cur, rot=(0, 0, -(bends[k] + (i * 3 if tuck < 0.5 else 0))))
            out[f"dedo{i}{k}"] = cur
            cur = sub(cur, 0, -length, 0)
    # No punho o polegar deita-se atravessado por cima dos dedos, sem passar a largura da palma.
    base = sub(palm, lerp(-0.006, -0.0285, tuck), 0.014, lerp(-0.040, -0.0345, tuck), rot=(lerp(-36, -86, tuck), 0, lerp(-22, 0, tuck)))
    out["polegar0"] = base
    cur = sub(base, 0, -0.030, 0)
    for k, length in enumerate(THUMB):
        cur = sub(cur, rot=(0, 0, -thumb[k]))
        out[f"polegar{k + 1}"] = cur
        cur = sub(cur, 0, -length, 0)
    return out


def phalanx(p, m, length, width, height, last):
    """Uma falange gordinha: pino de bronze, corpo escuro redondo e a placa creme nas costas."""
    mtube(p, "metal", sub(m, rot=(90, 0, 0)), height * 0.40, width * 1.06, 12)
    c = sub(m, 0, -length / 2, 0)
    mbox(p, "dark", c, (height, length * 0.92, width), 0.0074 if last else 0.0054, 3)
    if last:
        mbox(p, "trim", sub(c, height * 0.30, -length * 0.06, 0), (height * 0.55, length * 0.74, width * 0.90), 0.0060, 3)
    else:
        mbox(p, "trim", sub(c, height * 0.40, 0.0005, 0), (height * 0.42, length * 0.72, width * 0.92), 0.0036, 2)


def hand(model, side, sfx):
    """A mão de jardineiro: quatro dedos e o polegar a opor-se, a palma escura virada para dentro e
    as costas verdes com a nervura de folha. Cada falange é uma peça, para os dedos fecharem."""
    bone = "mao" + sfx
    rest = hand_matrices(hand_frame(side), HAND["solta"])
    H = rest["palma"]
    p = model.part("palma" + sfx, bone)
    mtube(p, "dark", sub(H, 0, 0.000, 0), 0.0235, 0.036, 20, bevel=0.003)
    mtube(p, "metal", sub(H, 0, -0.013, 0), 0.0270, 0.007, 22, bevel=0.0015)
    palm = sub(H, 0, -0.056, 0)
    mbox(p, "dark", palm, (0.036, 0.074, 0.088), 0.013, 3)
    back = sub(palm, 0.0165, 0.003, 0)
    mbox(p, "shell", back, (0.0150, 0.064, 0.080), 0.0070, 3)
    top = 0.0078
    hose(p, [at(back, top, 0.027, 0), at(back, top, 0.0, 0), at(back, top, -0.026, 0)], 0.0017, "trim", 6)
    for s in (-1, 1):
        for v in (0.008, -0.010):
            hose(p, [at(back, top, v + 0.004, s * 0.002), at(back, top, v - 0.004, s * 0.014), at(back, top - 0.0006, v - 0.015, s * 0.025)],
                 0.0013, "trim", 6)
        for v in (-0.022, 0.024):
            bolt(p, at(back, top - 0.0008, v, s * 0.030), back.to_3x3() @ Vector((1, 0, 0)), 0.0034, washer=False)
    mbox(p, "trim", sub(palm, 0.0140, -0.0385, 0), (0.0190, 0.0130, 0.0840), 0.0050, 3)
    for i, lengths in enumerate(DIGITS):
        for k, length in enumerate(lengths):
            phalanx(model.part(f"dedo{i}{k}{sfx}", bone), rest[f"dedo{i}{k}"], length, 0.0194, 0.0188, k == 2)
    p = model.part("polegar0" + sfx, bone)
    base = rest["polegar0"]
    mtube(p, "metal", sub(base, rot=(90, 0, 0)), 0.0132, 0.0220, 16, bevel=0.0015)
    mbox(p, "dark", sub(base, 0, -0.015, 0), (0.0185, 0.032, 0.0215), 0.007, 3)
    for k, length in enumerate(THUMB):
        phalanx(model.part(f"polegar{k + 1}{sfx}", bone), rest[f"polegar{k + 1}"], length, 0.0208, 0.0198, k == 1)


# ======================================================================================
# O movimento
# ======================================================================================
def ease(t, a, b, bounce=0.0):
    """Quanto da fase [a, b] já passou em `t`, com arranque e chegada suaves (e um ressalto)."""
    x = max(0.0, min(1.0, (t - a) / (b - a)))
    y = x * x * x * (x * (6 * x - 15) + 10)
    return y + bounce * math.sin(math.pi * x) * x * x * (1.0 if x > 0.55 else 0.0) if bounce else y


def arm_motion(t, side=1, pose="solta", fire=0.0):
    """A transformação do braço direito: {peça: deslocação}, em coordenadas do corpo em repouso.
    `t`: 0 = mão, 1 = semeador; `pose`: a mão de partida; `fire`: o coice do disparo (0 a 1)."""
    F = limb(ELBOW, WRIST, side)
    Fi = F.inverted()
    fist = ease(t, 0.00, 0.13)
    bloom = ease(t, 0.06, 0.20)
    apart = ease(t, 0.15, 0.30) - ease(t, 0.58, 0.72)
    turn = ease(t, 0.29, 0.60, 0.05)
    run = ease(t, 0.68, 0.86)
    flower = ease(t, 0.80, 0.94, 0.16)
    rise = [ease(t, 0.76 + 0.03 * k, 0.90 + 0.03 * k, 0.10) for k in range(3)]
    out = {}
    door = {}
    for key, w in DOORS.items():
        door[key] = (T(0, 0, w * 0.047 * apart) @ T(0, -0.040, 0) @ Matrix.Rotation(math.radians(-6.0 * w * apart), 4, "X") @ T(0, 0.040, 0))
        out["casca_" + key] = F @ door[key] @ Fi
    spin = T(0, PIVOT, 0) @ Matrix.Rotation(math.radians(-180.0 * turn), 4, "Z") @ T(0, -PIVOT, 0)
    kick = T(0, 0.018 * fire, 0)
    out["rotor"] = F @ kick @ spin @ Fi
    # O cano de dentro desliza no de fora (no referencial do rotor, para longe do eixo).
    slide = spin @ T(0, TUBE_OUT * run - 0.020 * fire, 0)
    out["cano"] = out["miolo"] = F @ kick @ slide @ Fi
    # As pétalas: abrem para deixar passar, encolhem enquanto correm e abrem em flor na boca.
    angle = lerp(PETAL_CLOSED, 82.0, bloom) - 46.0 * (ease(t, 0.66, 0.74)) + (PETAL_FLOWER - 36.0) * flower - 16.0 * fire
    ring = T(0, -RING_RUN * run, 0) @ T(0, 0.036 * fire, 0)
    for key in DOORS:
        out["anel_" + key] = F @ ring @ door[key] @ Fi
    for k in range(PETALS):
        R, A, side_ = petal_axes(k)
        root = Vector((0, RING_V - 0.0050, 0)) + R * 0.0460
        key = "t" if R.z > 0 else "f"
        hinge = T(*root) @ Matrix.Rotation(math.radians(angle - PETAL_CLOSED), 4, side_) @ T(*(-root))
        out[f"petala{k}"] = F @ ring @ door[key] @ hinge @ Fi
    n = (Fi.to_3x3() @ on_body(F, FORE, -90, HATCH_V)[1])
    n = Vector((n.x, n.y, n.z)).normalized()
    for k in range(3):
        lift = (0.0105, 0.0300, 0.0495)[k] * rise[k]
        out[f"funil{k}"] = F @ door["f"] @ T(*(n * lift)) @ Fi
    # A mão, no rotor: fecha, endireita o pulso e dá a volta para dentro do antebraço.
    H = F @ kick @ spin @ T(0, -LN, 0) @ Matrix.Rotation(math.radians(PRONATION * (1 - fist)), 4, "Y") @ Matrix.Scale(HAND_SCALE, 4)
    now = hand_matrices(H, mix_pose(pose, "punho", fist))
    rest = hand_matrices(hand_frame(side), HAND["solta"])
    for name in rest:
        out[name] = now[name] @ rest[name].inverted()
    return out


def apply_motion(objects, motion, sfx=".R"):
    """Põe as peças nos sítios de `arm_motion` (os objetos estão presos aos ossos, por isso a
    deslocação entra em coordenadas de repouso)."""
    C = rk.CONVERT
    Ci = C.inverted()
    for ob in objects:
        name = ob.name.split("__")[0]
        if name.endswith(sfx) and name[:-len(sfx)] in motion:
            ob.matrix_basis = C @ motion[name[:-len(sfx)]] @ Ci


# ======================================================================================
# Pernas e pés
# ======================================================================================
THIGH = Body([
    (-0.148, 0.000, -0.002, 0.0500, 0.0540, 0.0500), (-0.130, 0.001, -0.003, 0.0565, 0.0610, 0.0565),
    (-0.100, 0.002, -0.003, 0.0640, 0.0690, 0.0640), (-0.074, 0.002, -0.003, 0.0650, 0.0700, 0.0650),
    (-0.054, 0.002, -0.003, 0.0600, 0.0645, 0.0600), (-0.042, 0.002, -0.003, 0.0530, 0.0560, 0.0530)], 2.35)


def thigh(p, side):
    """A coxa: a rótula de bronze que encaixa no soquete da bacia, o colo escuro, o eixo com a flor
    de cinco pétalas por fora e a coxa verde, curta e cheia, com a fenda de dentro onde se veem o
    varão e o fio, como na do BIT."""
    F = limb(HIP, KNEE, side)
    ln = (HIP - KNEE).length
    # A rótula, o colo e o garfo que vai ao eixo de fora.
    ball(p, "metal", at(F, 0, 0, 0), 0.0405, 26)
    mtube(p, "dark", sub(F, 0.002, -0.036, 0), 0.0290, 0.034, 22, bevel=0.003)
    mbox(p, "dark", sub(F, 0.0480, -0.026, 0), (0.0130, 0.084, 0.050), 0.0060, 3)
    mtube(p, "dark", sub(F, 0.0565, 0, 0, rot=(0, 0, 90)), 0.0250, 0.0060, 26, bevel=0.0015)
    ax = sub(F, 0, 0, 0, rot=(0, 0, -90))      # Y local para fora
    mtube(p, "metal", sub(ax, 0, 0.042, 0), 0.0130, 0.042, 16)
    hub = sub(ax, 0, 0.0625, 0)
    mtube(p, "metal", hub, 0.0330, 0.008, 30, bevel=0.002)
    petals(p, "trim", sub(hub, 0, 0.0030, 0), 5, 0.0070, 0.0350, 0.0335, 84, 0.10, 0.0046, -90)
    mtube(p, "metal", sub(hub, 0, 0.0080, 0), 0.0125, 0.007, 22, bevel=0.0015)
    axle_end(p, sub(hub, 0, 0.0110, 0), 0.0072, 0.0106)
    # A coxa: casca verde com a fenda por dentro, o friso creme de cima e o núcleo escuro.
    solid(p, "dark", F, THIGH, lift=-0.0075, nu=30, nv=8)
    for a, b in ((-149, -46), (-45, 45), (46, 149)):
        shell(p, "shell", F, THIGH, (a, b), (-0.1430, -0.0570), nu=11, nv=8)
    for a, b in ((-149, -0.4), (0.4, 149)):
        shell(p, "trim", F, THIGH, (a, b), (-0.0555, -0.0455), 0.0030, 0.009, 0.0024, 15, 2)
    R = F.to_3x3()
    inward, down = R @ Vector((-1, 0, 0)), R @ Vector((0, -1, 0))
    rod(p, "metal", at(F, -0.0590, -0.056, -0.015), at(F, -0.0535, -0.138, -0.015), 0.0052, 10)
    u = lambda v: -THIGH.row(v)[2] + THIGH.row(v)[0] + 0.0068
    pts = [at(F, u(-0.058) + 0.006, -0.058, 0.013)] + [at(F, u(v) - 0.0040, v, 0.013) for v in (-0.073, -0.090, -0.107, -0.122)] + \
          [at(F, u(-0.136) + 0.006, -0.136, 0.013)]
    hose(p, pts, 0.0040, "label")
    for v in (-0.0635, -0.1305):
        grommet(p, at(F, u(v) + 0.0004, v, 0.013), inward, 0.0040)
    clamp(p, at(F, u(-0.097) - 0.0040, -0.097, 0.013), down, inward, 0.0040)
    for deg, v in ((-128, -0.070), (-66, -0.070), (66, -0.070), (128, -0.070), (-66, -0.130), (66, -0.130)):
        q, n = on_body(F, THIGH, deg, v)
        bolt(p, q, n, 0.0046)
    # O garfo do joelho.
    mbox(p, "dark", sub(F, 0.0, -0.152, 0.000), (0.082, 0.028, 0.070), 0.010, 3)
    for x in (-0.0515, 0.0515):
        mbox(p, "dark", sub(F, x, -ln + 0.020, 0.002), (0.0115, 0.068, 0.054), 0.0050, 3)


def knee(p, F):
    """O joelho: eixo com aros creme e tampas de bronze, e a joelheira de jardineiro, redonda e
    almofadada, com quatro parafusos."""
    ax = sub(F, 0, 0, 0, rot=(0, 0, 90))
    mtube(p, "dark", ax, 0.0360, 0.128, 28, bevel=0.003)
    for u in (-0.0630, 0.0630):
        mtube(p, "trim", sub(ax, 0, u, 0), 0.0375, 0.0085, 30, bevel=0.0018)
        mtube(p, "metal", sub(ax, 0, u * 1.085, 0), 0.0270, 0.0075, 26, bevel=0.0018)
    for s in (-1, 1):
        axle_end(p, sub(F, s * 0.0719, 0, 0, rot=(0, 0, -90 * s)), 0.0098, 0.0142)
    out = F.to_3x3() @ Vector((1, 0, 0))
    for k in range(4):
        a = math.radians(45 + 90 * k)
        bolt(p, at(F, 0.0721, 0.0196 * math.cos(a), 0.0196 * math.sin(a)), out, 0.0030, washer=False)

    # A almofada: um ovo achatado, mais cheio a meio.
    def pad(s, t):
        a = math.radians(lerp(-172, -8, s))
        y = lerp(-0.056, 0.054, t)
        k = max(0.0, 1 - abs(y + 0.001) ** 2.6 / 0.0590 ** 2.6) ** (1 / 2.6)
        return Vector((0.0550 * k * math.copysign(abs(math.cos(a)) ** 0.8, math.cos(a)), y,
                       -0.018 - 0.066 * k * abs(math.sin(a)) ** 0.8))
    skin(p, "trim", F, pad, Vector((0, 0, -0.010)), 0.012, 0.004, 16, 13)

    mbox(p, "dark", sub(F, 0, 0, -0.040), (0.086, 0.084, 0.052), 0.022, 3)
    cap = lambda x, y: pad(0.5 - 0.215 * x, 0.5 + 0.255 * y) + Vector((0, 0, -0.0042))
    oval(p, "shell", F, cap, Vector((0, 0, -0.010)), round_edge(2.5), 0.006, 0.0024, 36, 4)
    for s, t in ((0.24, 0.26), (0.76, 0.26), (0.24, 0.76), (0.76, 0.76)):
        q = pad(s, t)
        n = (F.to_3x3() @ (q - Vector((0, 0, -0.010)))).normalized()
        bolt(p, (F @ Vector((*q, 1))).to_3d(), n, 0.0042)


SHIN = Body([
    (-0.144, 0.000, 0.002, 0.0420, 0.0410, 0.0420), (-0.128, 0.001, 0.003, 0.0485, 0.0465, 0.0500),
    (-0.104, 0.002, 0.004, 0.0560, 0.0525, 0.0605), (-0.082, 0.003, 0.004, 0.0590, 0.0545, 0.0660),
    (-0.062, 0.003, 0.003, 0.0575, 0.0530, 0.0630), (-0.048, 0.002, 0.002, 0.0520, 0.0480, 0.0560)], 2.35)


def shin(p, side):
    """A canela: joelho, bota verde com a barriga da perna para trás e o canhão creme dobrado, a
    placa em folha por fora, o pistão por dentro, o fio atrás e, em baixo, o mecanismo do tornozelo
    à vista (cilindro de bronze, dois pistões e o tendão), como na do BIT."""
    F = limb(KNEE, ANKLE, side)
    ln = (KNEE - ANKLE).length
    knee(p, F)
    solid(p, "dark", F, SHIN, lift=-0.0075, nu=30, nv=8)
    for a, b in ((-178, -90.6), (-89.4, -2), (-1, 88), (92, 181)):
        shell(p, "shell", F, SHIN, (a, b), (-0.1385, -0.0640), nu=10, nv=8)
    for a, b in ((-179.6, -0.4), (0.4, 179.6)):
        shell(p, "trim", F, SHIN, (a, b), (-0.0680, -0.0510), 0.0060, 0.012, 0.0040, 21, 3)

    # A placa de fora: uma folha creme com nervura.
    def plate(s, t):
        x = 2 * s - 1
        w = 27 * math.sin(math.pi * (0.06 + 0.90 * t)) ** 0.7
        return SHIN.point(4 + x * w, lerp(-0.1355, -0.0740, t), 0.0048)
    skin(p, "trim", F, plate, Vector((0, -0.10, 0)), 0.007, 0.0026, 8, 10)
    rib = lambda s, t: (F @ Vector((*(plate(s, t) + Vector((0.0002, 0, 0))), 1))).to_3d()
    stem(p, "dark", [rib(0.5, t) for t in (0.05, 0.35, 0.65, 0.93)], 0.0022, 0.0012, 6)
    for x in (-1, 1):
        for t in (0.26, 0.54):
            hose(p, [rib(0.5, t), rib(0.5 + 0.17 * x, t + 0.10), rib(0.5 + 0.32 * x, t + 0.17)], 0.0011, "dark", 6)
    # O pistão de dentro, com casquilhos.
    a, b = at(F, -0.0575, -0.072, -0.022), at(F, -0.0470, -0.143, -0.018)
    rod(p, "dark", a, a.lerp(b, 0.52), 0.0084, 12)
    rod(p, "metal", a.lerp(b, 0.52), b, 0.0050, 10)
    for t, r in ((0.0, 0.0108), (0.52, 0.0094), (1.0, 0.0076)):
        mtube(p, "metal", frame(a.lerp(b, t), b - a), r, 0.0036, 12)
    # O fio das costas da canela, por anilhas de passagem e uma braçadeira.
    R = F.to_3x3()
    back, r = R @ Vector((0, 0, 1)), 0.0040
    face = lambda v: SHIN.row(v)[1] + SHIN.row(v)[4]
    hose(p, [at(F, 0.018, -0.074, face(-0.074) - 0.008)] + [at(F, 0.018, v, face(v) + r - 0.0006) for v in (-0.084, -0.098, -0.112, -0.124)] +
         [at(F, 0.018, -0.134, face(-0.134) - 0.008)], r, "label")
    for v in (-0.0785, -0.1290):
        grommet(p, at(F, 0.018, v, face(v) - 0.0010), back, r)
    clamp(p, at(F, 0.018, -0.105, face(-0.105) + r - 0.0006), at(F, 0.018, -0.115, face(-0.115)) - at(F, 0.018, -0.095, face(-0.095)), back, r)
    for deg, v in ((-128, -0.082), (-52, -0.082), (128, -0.082), (-132, -0.130), (-48, -0.130)):
        q, n = on_body(F, SHIN, deg, v)
        bolt(p, q, n, 0.0044)
    # O tornozelo: cilindro de bronze com dois anéis, dois pistões dos lados e o tendão atrás.
    mtube(p, "metal", sub(F, 0, -0.166, 0.002), 0.0240, 0.070, 22, bevel=0.002)
    for v in (-0.154, -0.178):
        mtube(p, "dark", sub(F, 0, v, 0.002), 0.0278, 0.0085, 22, bevel=0.0018)
    for u in (-0.0385, 0.0385):
        mtube(p, "dark", sub(F, u, -0.150, -0.002), 0.0106, 0.032, 12, bevel=0.0015)
        mtube(p, "metal", sub(F, u, -0.179, -0.002), 0.0062, 0.034, 10)
        mtube(p, "metal", sub(F, u, -0.1665, -0.002), 0.0116, 0.0028, 12)
    mtube(p, "dark", sub(F, 0, -0.142, 0.038), 0.0094, 0.040, 12, bevel=0.0015)
    mtube(p, "metal", sub(F, 0, -0.176, 0.039), 0.0056, 0.048, 10)
    return ln


def foot_frame(side):
    return bn.foot_frame(side, LEG)


TOE_HINGE = (-0.084, -0.100)      # (v, w) da charneira dos dedos
G = GROUND_V

# A bota ao longo do pé: (w, meia largura, altura do peito acima da sola).
BOOT = ((-0.2155, 0.0015, 0.0012), (-0.2140, 0.016, 0.011), (-0.208, 0.036, 0.024), (-0.193, 0.060, 0.040), (-0.167, 0.076, 0.053), (-0.135, 0.0810, 0.060),
        (-0.102, 0.0770, 0.065), (-0.066, 0.0680, 0.076), (-0.036, 0.0610, 0.087), (-0.024, 0.0595, 0.090), (0.018, 0.0585, 0.094),
        (0.046, 0.0610, 0.087), (0.074, 0.0565, 0.067), (0.091, 0.0460, 0.045), (0.101, 0.0280, 0.023), (0.1045, 0.0120, 0.010), (0.1060, 0.0015, 0.0012))
SOLE_V = G + 0.034


def boot(deg, w, lift=0.0):
    """Superfície da bota: `deg` de 0 (lado de fora) a 180 (de dentro) por cima do pé."""
    ws = [r[0] for r in BOOT]

    def raw(d, ww):
        a, h = _hermite(ws, [r[1] for r in BOOT], ww), _hermite(ws, [r[2] for r in BOOT], ww)
        c, s = math.cos(math.radians(d)), math.sin(math.radians(d))
        e = 2 / 2.5
        return Vector((math.copysign(abs(c) ** e, c) * a, SOLE_V + max(0.0, s) ** e * h, ww))
    q = raw(deg, w)
    if not lift:
        return q
    n = (raw(deg + 1, w) - raw(deg - 1, w)).cross(raw(deg, min(ws[-1], w + 0.002)) - raw(deg, max(ws[0], w - 0.002)))
    if n.length < 1e-14:
        n = Vector((0, 1, 0))
    c = Vector((0, SOLE_V, w))
    n = n if n.dot(q - c) > 0 else -n
    return q + n.normalized() * lift


def sole(p, F, w0, w1, v0, v1, role="rubber", grow=0.006, cut=0.005, lip=0.0):
    """Sola: a planta da bota entre `w0` e `w1`, um pouco maior, em prisma de arestas quebradas."""
    ws = [r[0] for r in BOOT]
    n = 14
    side_ = []
    for k in range(n + 1):
        w = lerp(w0, w1, k / n)
        side_.append((_hermite(ws, [r[1] for r in BOOT], w) + grow, w))
    ends = (grow if w0 <= ws[0] + 1e-6 else 0.0, grow if w1 >= ws[-1] - 1e-6 else 0.0)
    side_[0] = (side_[0][0], w0 - ends[0])
    side_[-1] = (side_[-1][0], w1 + ends[1])
    poly = [(u, w) for u, w in side_] + [(-u, w) for u, w in reversed(side_)]
    bm = bmesh.new()
    rows = []
    cx, cz = 0.0, (w0 + w1) / 2
    for v, k in ((v0, 1 - cut * 1.2 / 0.07), (v0 + cut, 1.0), (v1 - cut * 0.6, 1.0), (v1, 1 - cut * 0.6 / 0.07)):
        rows.append([bm.verts.new((cx + (u - cx) * k, v, w if (ends == (0.0, 0.0)) else cz + (w - cz) * (k if abs(w - cz) > 0.01 else 1.0)))
                     for u, w in poly])
    m = len(poly)
    for a, b in zip(rows, rows[1:]):
        for k in range(m):
            bm.faces.new((a[k], a[(k + 1) % m], b[(k + 1) % m], b[k]))
    bm.faces.new(rows[0])
    bm.faces.new(rows[-1])
    bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, F)


def boot_part(p, role, F, w0, w1, lift=0.0, thick=0.010, cut=0.0035, degs=(1, 179), nu=18, nv=10):
    skin(p, role, F, lambda s, t: boot(lerp(degs[0], degs[1], s), lerp(w0, w1, t), lift), Vector((0, SOLE_V, (w0 + w1) / 2)),
         thick, cut, nu, nv)


def foot(p, side):
    """A bota: sola de borracha (mais alta no calcanhar), o friso creme, o peito do pé com a pala
    por cima, o calcanhar redondo e, entre os dois, o tornozelo com os discos de bronze."""
    F = foot_frame(side)
    hv, hw = TOE_HINGE
    sole(p, F, hw + 0.002, 0.018, G, G + 0.026)
    sole(p, F, 0.0185, 0.106, G, G + 0.030)
    sole(p, F, hw + 0.002, 0.106, G + 0.0265, G + 0.0345, "trim", 0.0030, 0.002)
    # O miolo escuro da bota, à vista na abertura do tornozelo.
    ws = [r[0] for r in BOOT]
    bn.hull(p, "dark", F, [boot(d, w, -0.009) for w in (hw + 0.010, -0.034, 0.0, 0.030, 0.076) for d in (2, 40, 90, 140, 178)])
    boot_part(p, "shell", F, hw + 0.0025, -0.0260, nv=8)
    boot_part(p, "shell", F, 0.0200, 0.1058, nv=14)
    # A pala (creme, com nervura) por cima do peito do pé e a pega do calcanhar.
    def flap(s, t):
        x = 2 * s - 1
        w = 40 * math.sin(math.pi * (0.10 + 0.72 * t)) ** 0.8
        return boot(90 - x * w, lerp(hw + 0.008, -0.030, t), 0.0052)
    skin(p, "trim", F, flap, Vector((0, SOLE_V, -0.06)), 0.007, 0.0026, 10, 8)
    line = lambda s, t: (F @ Vector((*flap(s, t), 1))).to_3d()
    stem(p, "dark", [line(0.5, t) for t in (0.95, 0.65, 0.35, 0.06)], 0.0020, 0.0011, 6)
    for x in (-1, 1):
        hose(p, [line(0.5, 0.62), line(0.5 + 0.17 * x, 0.46), line(0.5 + 0.32 * x, 0.36)], 0.0011, "dark", 6)
    boot_part(p, "trim", F, 0.0590, 0.0840, 0.0032, 0.008, 0.0026, (62, 118), 8, 4)
    for d in (28, 152):
        for w in (-0.078, 0.036):
            q = boot(d, w)
            n = (boot(d, w, 0.01) - q).normalized()
            bolt(p, (F @ Vector((*q, 1))).to_3d(), F.to_3x3() @ n, 0.0044)
    # O tornozelo: a caixa, o eixo e os discos dos dois lados.
    mbox(p, "dark", sub(F, 0, -0.030, 0.000), (0.084, 0.062, 0.036), 0.009, 3)
    ax = sub(F, 0, 0, 0, rot=(0, 0, 90))
    mtube(p, "dark", ax, 0.0195, 0.120, 18)
    for u in (-0.0570, 0.0570):
        mtube(p, "trim", sub(ax, 0, u, 0), 0.0285, 0.0090, 24, bevel=0.0018)
        mtube(p, "metal", sub(ax, 0, u * 1.105, 0), 0.0222, 0.0055, 22, bevel=0.0015)
    for s in (-1, 1):
        axle_end(p, sub(F, s * 0.0657, 0, 0, rot=(0, 0, -90 * s)), 0.0076, 0.0108, tip=False)
    return F


def toe(p, side):
    """Os dedos: a biqueira redonda, com o friso, a sola e a charneira de bronze."""
    F = foot_frame(side)
    hv, hw = TOE_HINGE
    sole(p, F, -0.2155, hw - 0.002, G, G + 0.026)
    sole(p, F, -0.2155, hw - 0.002, G + 0.0265, G + 0.0345, "trim", 0.0030, 0.002)
    # A biqueira creme, como a de um ténis, com a costura em arco; atrás, a gáspea verde.
    arc = lambda d: -0.158 - 0.024 * (1 - math.sin(math.radians(d))) ** 1.2
    front = lambda s_, t: boot(lerp(1, 179, s_), lerp(-0.2153, arc(lerp(1, 179, s_)), 1 - (1 - t) ** 1.0), 0.0030)
    skin(p, "trim", F, front, Vector((0, SOLE_V, -0.17)), 0.010, 0.0030, 26, 12)
    rear = lambda s_, t: boot(lerp(1, 179, s_), lerp(arc(lerp(1, 179, s_)) + 0.0010, hw - 0.0020, t))
    skin(p, "shell", F, rear, Vector((0, SOLE_V, -0.13)), 0.010, 0.0030, 24, 7)
    for d in (30, 60, 90, 120, 150):
        w = arc(d) - 0.0085
        q = boot(d, w, 0.0030)
        n = (boot(d, w, 0.013) - q).normalized()
        bolt(p, (F @ Vector((*q, 1))).to_3d(), F.to_3x3() @ n, 0.0034, washer=False)
    mtube(p, "metal", sub(F, 0, hv + 0.004, hw, rot=(0, 0, 90)), 0.0068, 0.156, 14)
    for s in (-1, 1):
        axle_end(p, sub(F, s * 0.0775, hv + 0.004, hw, rot=(0, 0, -90 * s)), 0.0072, 0.0100, tip=False)


# ======================================================================================
# As expressões do visor
# ======================================================================================
MOODS = ("calmo", "contente", "zangado", "assustado", "triste", "determinado")
FACE_PX = (640, 384)
_EDGE = [(visor_radius(5.0 * k) * math.cos(math.radians(5.0 * k)), visor_radius(5.0 * k) * math.sin(math.radians(5.0 * k))) for k in range(72)]
VISOR = (max(q[0] for q in _EDGE) * 2, max(q[1] for q in _EDGE) - min(q[1] for q in _EDGE))
VISOR_MID = (max(q[1] for q in _EDGE) + min(q[1] for q in _EDGE)) / 2


def face_pixels(mood):
    """A cara do BROTO em campos de distância (metros do visor, x para a direita de quem vê): olhos
    grandes e redondos com brilho, sorriso e as bochechas coradas. RGBA, de baixo para cima."""
    import numpy as np
    w, h = FACE_PX
    sx, sy = VISOR
    X, Y = np.meshgrid((np.arange(w) + 0.5) / w * sx - sx / 2, (np.arange(h) + 0.5) / h * sy - sy / 2 + VISOR_MID)

    def seg(a, b, r):
        vx, vy = b[0] - a[0], b[1] - a[1]
        t = np.clip(((X - a[0]) * vx + (Y - a[1]) * vy) / (vx * vx + vy * vy), 0.0, 1.0)
        return np.hypot(X - a[0] - t * vx, Y - a[1] - t * vy) - r

    def oval(c, rx, ry):
        k = np.hypot((X - c[0]) / rx, (Y - c[1]) / ry)
        return (k - 1.0) * min(rx, ry)

    def arc(c, rad, a0, a1, r):
        ang = np.degrees(np.arctan2(Y - c[1], X - c[0])) % 360.0
        inside = ((ang - a0) % 360.0) <= ((a1 - a0) % 360.0)
        ends = [(c[0] + rad * math.cos(math.radians(a)), c[1] + rad * math.sin(math.radians(a))) for a in (a0, a1)]
        tip = np.minimum.reduce([np.hypot(X - e[0], Y - e[1]) for e in ends]) - r
        return np.where(inside, np.abs(np.hypot(X - c[0], Y - c[1]) - rad) - r, tip)
    d, holes = [], []
    ex, ey, cheeks = 0.060, 0.014, 0.55
    for s in (-1, 1):
        x = s * ex
        if mood == "calmo":
            d.append(oval((x, ey), 0.0205, 0.0285))
            holes += [oval((x + 0.0065, ey + 0.0110), 0.0068, 0.0078), oval((x - 0.0070, ey - 0.0125), 0.0032, 0.0036)]
        elif mood == "contente":
            d.append(arc((x, ey - 0.013), 0.0245, 18, 162, 0.0075))
        elif mood == "zangado":
            d.append(np.maximum(oval((x, ey - 0.006), 0.0215, 0.0245), (Y - (ey + 0.002)) * 0.9 - (X - x) * s * 0.42))
            d.append(seg((s * 0.034, ey + 0.013), (s * 0.083, ey + 0.035), 0.0052))
        elif mood == "assustado":
            d.append(np.abs(oval((x, ey), 0.0265, 0.0305)) - 0.0048)
            d.append(oval((x, ey), 0.0080, 0.0088))
        elif mood == "triste":
            d.append(oval((x, ey - 0.007), 0.0190, 0.0225))
            holes.append(oval((x + 0.0060, ey + 0.0015), 0.0060, 0.0066))
            d.append(seg((s * 0.036, ey + 0.034), (s * 0.082, ey + 0.021), 0.0048))
        elif mood == "determinado":
            d.append(np.maximum(oval((x, ey - 0.004), 0.0230, 0.0260), Y - (ey + 0.006)))
            holes.append(oval((x + 0.0065, ey - 0.005), 0.0058, 0.0062))
            d.append(seg((x - 0.026, ey + 0.0165), (x + 0.026, ey + 0.0165), 0.0046))
    if mood in ("calmo", "determinado"):
        d.append(arc((0.0, -0.0135), 0.0190, 208, 332, 0.0040))
    elif mood == "contente":
        d.append(np.maximum(oval((0.0, -0.0165), 0.0215, 0.0235), Y + 0.0165))
    elif mood == "assustado":
        d.append(np.abs(oval((0.0, -0.030), 0.0095, 0.0105)) - 0.0034)
    elif mood in ("triste", "zangado"):
        d.append(arc((0.0, -0.0440), 0.0160, 28, 152, 0.0040))
    if mood == "triste":
        d.append(np.minimum(oval((0.087, -0.028), 0.0058, 0.0066), seg((0.087, -0.028), (0.087, -0.0165), 0.0016)))
    if mood == "zangado":
        cheeks = 0.85
    dist = np.minimum.reduce(d)
    for hole in holes:
        dist = np.maximum(dist, -hole)
    core = np.clip(0.5 - dist / (sx / w), 0.0, 1.0)
    halo = np.exp(-np.maximum(dist, 0.0) / 0.0055) * 0.40
    glow = np.array([int("e2ff9e"[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    base = np.array((0.030, 0.046, 0.034))
    u = (X / sx + 0.5) + ((Y - VISOR_MID) / sy + 0.5) * 0.55
    streak = (((u > 0.62) & (u < 0.70)) | ((u > 0.74) & (u < 0.76))) * 0.045
    blush = np.maximum.reduce([np.exp(-np.maximum(oval((s * 0.099, -0.021), 0.0130, 0.0085), 0.0) / 0.0045) for s in (-1, 1)]) * cheeks
    out = np.ones((h, w, 4), dtype=np.float32)
    rgb = base + streak[..., None]
    rgb = rgb * (1 - blush[..., None]) + np.array((1.0, 0.50, 0.40)) * blush[..., None]
    light = np.maximum(core, halo * (1.0 - core))[..., None]
    out[..., :3] = np.clip(rgb * (1 - core[..., None]) + glow * light, 0.0, 1.0)
    return out


def face_image(mood):
    name = "cara_broto_" + mood
    img = bpy.data.images.get(name)
    if img is None:
        img = bpy.data.images.new(name, FACE_PX[0], FACE_PX[1], alpha=False)
        img.pixels.foreach_set(face_pixels(mood).ravel())
        img.pack()
    return img


def set_mood(mats, mood):
    for node in mats["face"].node_tree.nodes:
        if node.type == "TEX_IMAGE":
            node.image = face_image(mood)


# ======================================================================================
# O modelo inteiro
# ======================================================================================
def build_body(model):
    head(model.part("cabeca", "cabeca"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        ear(model.part("orelha" + sfx, "cabeca"), side)
    neck(model.part("pescoco", "pescoco"))
    p = model.part("peito", "peito")
    chest(p)
    straps(p)
    pot(model.part("jarro", "peito"), model.part("planta", "peito"))
    waist(model.part("cintura", "cintura"))
    pelvis(model.part("bacia", "bacia"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        shoulder(model.part("ombro" + sfx, "peito"), side)
        upper_arm(model.part("braco" + sfx, "braco" + sfx), side)
        forearm(model, side, sfx)
        ring_halves(model, side, sfx)
        rotor(model, side, sfx)
        hand(model, side, sfx)
        thigh(model.part("coxa" + sfx, "coxa" + sfx), side)
        shin(model.part("canela" + sfx, "canela" + sfx), side)
        foot(model.part("pe" + sfx, "pe" + sfx), side)
        toe(model.part("dedos" + sfx, "dedos" + sfx), side)


def hands(objects, right="solta", left="solta", gun=0.0, fire=0.0):
    """As mãos numa pose e o braço direito em mão (0), em semeador (1) ou a meio da transformação."""
    apply_motion(objects, arm_motion(gun, 1, right, fire), ".R")
    rest = hand_matrices(hand_frame(-1), HAND["solta"])
    now = hand_matrices(hand_frame(-1), HAND[left])
    apply_motion(objects, {k: now[k] @ rest[k].inverted() for k in rest}, ".L")


def bones():
    out = [
        ("bacia", None, Vector((0, 0.508, 0.004)), Vector((0, 0.592, 0.018))),
        ("cintura", "bacia", WAIST[0], WAIST[-1]),
        ("peito", "cintura", WAIST[-1], Vector((0, 0.968, 0.026))),
        ("pescoco", "peito", NECK[0], NECK[-1]),
        ("cabeca", "pescoco", NECK[-1], Vector((0, 1.462, 0.0))),
    ]
    for side, sfx in ((1, ".R"), (-1, ".L")):
        sh, el, wr = mirror(SHOULDER, side), mirror(ELBOW, side), mirror(WRIST, side)
        hp, kn, an = mirror(HIP, side), mirror(KNEE, side), mirror(ANKLE, side)
        fm = foot_frame(side)
        hinge = (fm @ Vector((0, TOE_HINGE[0], TOE_HINGE[1], 1))).to_3d()
        tip = (fm @ Vector((0, -0.09, -0.20, 1))).to_3d()
        out += [("braco" + sfx, "peito", sh, el), ("antebraco" + sfx, "braco" + sfx, el, wr),
                ("mao" + sfx, "antebraco" + sfx, wr, wr + (wr - el).normalized() * 0.15),
                ("coxa" + sfx, "bacia", hp, kn), ("canela" + sfx, "coxa" + sfx, kn, an),
                ("pe" + sfx, "canela" + sfx, an, hinge), ("dedos" + sfx, "pe" + sfx, hinge, tip)]
    return out


def build_scene(mood="calmo"):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    model = bn.Model()
    build_body(model)
    mats = bn.materials("estudio", mood, PALETTE)
    set_mood(mats, mood)
    # O barro é baço, o bronze é metal a sério e a folha tem um brilho ceroso.
    for role, rough, metal in (("hazard", 0.72, 0.0), ("metal", 0.32, 0.85), ("label", 0.38, 0.0), ("shell", 0.36, 0.0)):
        bsdf = mats[role].node_tree.nodes["Principled BSDF"]
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
    arm = bn.make_rig(bones())
    arm.name = arm.data.name = "BROTO_esqueleto"
    objs = bn.make_objects(model, mats, arm)
    return objs, arm, mats


# ======================================================================================
# Renders
# ======================================================================================
QUICK = os.environ.get("BROTO_RAPIDO")


def stage(width, height, samples=96, floor=True):
    scene = bpy.context.scene
    samples = int(os.environ.get("BROTO_AMOSTRAS", samples))
    if QUICK:
        width, height, samples = int(width * float(QUICK)), int(height * float(QUICK)), min(samples, 16)
    bn.cycles(width, height, samples, transparent=False)
    scene.cycles.use_denoising = True
    if hasattr(scene.cycles, "denoising_quality"):
        scene.cycles.denoising_quality = "FAST" if samples <= 24 else "BALANCED"
    scene.cycles.max_bounces, scene.cycles.diffuse_bounces, scene.cycles.glossy_bounces = 3, 2, 2
    scene.cycles.caustics_reflective = scene.cycles.caustics_refractive = False
    if os.environ.get("BROTO_FIOS"):      # vários processos ao mesmo tempo, cada um com os seus fios
        scene.render.threads_mode, scene.render.threads = "FIXED", int(os.environ["BROTO_FIOS"])
    scene.view_settings.look = "AgX - Medium High Contrast"
    bn.studio_world(0.60, (0.90, 0.91, 0.92))
    if floor:
        bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, 0))
        ob = bpy.context.active_object
        fm = bpy.data.materials.new("chao")
        fm.use_nodes = True
        fm.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (0.82, 0.83, 0.84, 1)
        ob.data.materials.append(fm)
        ob.is_shadow_catcher = True
    return bn.camera(lens=70)


SHOTS = {"frente": (0.0, 0.05, -1.0), "tres_quartos": (-0.60, 0.12, -0.80), "lado": (-1.0, 0.04, 0.0), "costas": (0.45, 0.16, 0.88)}


def estudio(outdir, names=()):
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    build_scene()
    cam = stage(900, 1200)
    for name, d in SHOTS.items():
        if not names or name in names:
            bn.aim(cam, (0, 0.790, 0.03), d, dist=5.9)
            bn.shot(out / f"estudio-{name}.png")


ARM_PIECES = ("antebraco.R", "casca_", "anel_", "petala", "rotor.R", "cano.R", "miolo.R", "funil", "palma.R", "dedo", "polegar")


def is_arm(name):
    """As peças do braço direito, do cotovelo para baixo."""
    return name.endswith(".R") and name.startswith(tuple(a[:-2] if a.endswith(".R") else a for a in ARM_PIECES)) and not name.startswith("dedos")


def braco(outdir, times=()):
    """O antebraço direito sozinho, passo a passo da mão ao semeador."""
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    objs, arm, mats = build_scene()
    cam = stage(520, 760, 64, floor=False)
    F = limb(ELBOW, WRIST, 1)
    bn.show(objs, is_arm)
    bn.aim(cam, at(F, 0, -0.170, 0), F.to_3x3() @ Vector((-0.42, 0.16, -0.90)), dist=1.95, up=F.to_3x3() @ Vector((0, 1, 0)))
    for t in [float(x) for x in times] or [0.0, 0.14, 0.24, 0.31, 0.40, 0.46, 0.58, 0.70, 0.80, 0.90, 1.0]:
        hands(objs, gun=t)
        bn.shot(out / f"braco-{int(round(t * 100)):03d}.png")


# ======================================================================================
# Poses e animação
# ======================================================================================
AIM = {     # o braço direito apontado em frente, com a escotilha do funil para cima
    "peito": [((0, 1, 0), 9)], "cabeca": [((0, 1, 0), -9)],
    "braco.R": [((1, 0, 0), 50), ((0, 0, 1), 5)], "antebraco.R": [((1, 0, 0), 32), ((0, 1, 0), 8)],
    "braco.L": [((1, 0, 0), -8), ((0, 0, 1), -5)], "antebraco.L": [((1, 0, 0), 22)],
}
WAVE = {    # a acenar com a mão direita
    "peito": [((0, 0, 1), -3)], "cabeca": [((0, 0, 1), 7)],
    "braco.R": [((1, 0, 0), 24), ((0, 0, 1), 34)], "antebraco.R": [((1, 0, 0), 16), ((0, 0, 1), 104)],
    "braco.L": [((0, 0, 1), -4)], "antebraco.L": [((1, 0, 0), 12)],
}


def blend(*parts):
    """Mistura de poses: [(pose, peso), ...] -> rotações para `bn.pose`."""
    out = {}
    for poses, k in parts:
        for bone, turns in poses.items():
            out.setdefault(bone, []).extend((axis, deg * k) for axis, deg in turns)
    return out


def body_pose(arm, rotations=None, drop=0.0, sway=0.0):
    """O corpo numa pose com os pés no chão: a bacia desce `drop` e desvia-se `sway`, e os joelhos
    dobram o que for preciso."""
    off = Vector((sway, -drop, 0.0))
    aims = {}
    for side, sfx in ((1, ".R"), (-1, ".L")):
        hip, ankle = mirror(HIP, side) + off, mirror(ANKLE, side)
        kn = bn.two_bone(hip, ankle, (HIP - KNEE).length, (KNEE - ANKLE).length, Vector((side * 0.12, 0.0, -1.0)))
        aims["coxa" + sfx], aims["canela" + sfx] = kn - hip, ankle - kn
        for name in ("pe", "dedos"):
            b = arm.data.bones[name + sfx]
            aims[name + sfx] = bn.b2g(b.tail_local - b.head_local)
    return bn.pose(arm, rotations or {}, aims, off)


def wiggle(objects, ears=0.0, plant=(0.0, 0.0)):
    """Abana as folhas-orelha (graus, para cima) e a planta do jarro (graus, à frente e de lado)."""
    C, Ci = rk.CONVERT, rk.CONVERT.inverted()
    root = Vector((0, 0.905, 0.310))
    for ob in objects:
        name = ob.name.split("__")[0]
        if name.startswith("orelha"):
            side = 1 if name.endswith(".R") else -1
            q = Vector((side * (HR + 0.034), HC.y + 0.040, HC.z + 0.006))
            ob.matrix_basis = C @ T(*q) @ Matrix.Rotation(math.radians(ears * side), 4, "Z") @ T(*(-q)) @ Ci
        elif name == "planta":
            r = Matrix.Rotation(math.radians(plant[0]), 4, "X") @ Matrix.Rotation(math.radians(plant[1]), 4, "Z")
            ob.matrix_basis = C @ T(*root) @ r @ T(*(-root)) @ Ci


def keys(t, *points):
    """Valor em `t` entre pontos (tempo, valor), com chegadas suaves."""
    if t <= points[0][0]:
        return points[0][1]
    for (a, x), (b, y) in zip(points, points[1:]):
        if t <= b:
            return lerp(x, y, ease(t, a, b))
    return points[-1][1]


FPS = 20
SECONDS = 9.0
SHOTS_AT = (4.75, 5.35)


def muzzle(arm):
    """A boca da arma e a direção do tiro, no mundo (Godot), na pose atual."""
    b = arm.data.bones["antebraco.R"]
    delta = arm.pose.bones["antebraco.R"].matrix @ b.matrix_local.inverted()
    F = limb(ELBOW, WRIST, 1)
    a = bn.b2g(delta @ bn.g2b(at(F, 0, PIVOT, 0)))
    q = bn.b2g(delta @ bn.g2b(at(F, 0, 2 * PIVOT - SLEEVE[1] - TUBE_OUT - 0.010, 0)))
    return q, (q - a).normalized()


def seeds(mats):
    """As sementes acesas e o pólen de cada tiro (escondidos até dispararem)."""
    made = []
    for shot_ in range(len(SHOTS_AT)):
        for k in range(9):
            me = bpy.data.meshes.new(f"semente{shot_}{k}")
            bm = bmesh.new()
            bmesh.ops.create_uvsphere(bm, u_segments=16, v_segments=10, radius=0.024 if k == 0 else 0.0065)
            bm.to_mesh(me)
            bm.free()
            for f in me.polygons:
                f.use_smooth = True
            me.materials.append(mats["miolo"])
            ob = bpy.data.objects.new(me.name, me)
            bpy.context.collection.objects.link(ob)
            made.append((shot_, k, ob))
    return made


def frame_at(t, objs, arm, mats, extra, cam):
    """Põe a cena no segundo `t` da animação."""
    raise_ = keys(t, (0.95, 0.0), (1.65, 1.0), (6.45, 1.0), (7.25, 0.0))
    wave = keys(t, (7.05, 0.0), (7.65, 1.0), (8.55, 1.0), (9.0, 0.0))
    gun = keys(t, (1.55, 0.0), (1.56, 0.0)) if t < 1.55 else 0.0
    if 1.55 <= t < 4.15:
        gun = (t - 1.55) / 2.6
    elif 4.15 <= t < 5.95:
        gun = 1.0
    elif 5.95 <= t < 7.35:
        gun = 1.0 - (t - 5.95) / 1.4
    fire, charge = 0.0, 0.0
    for a in SHOTS_AT:
        if 0.0 <= t - a < 0.42:
            x = t - a
            fire = max(fire, x / 0.05 if x < 0.05 else (1 - (x - 0.05) / 0.37) ** 2)
        if -0.30 <= t - a < 0.0:
            charge = max(charge, 1 + (t - a) / 0.30)
    look = keys(t, (1.30, 0.0), (1.75, 1.0), (4.05, 1.0), (4.45, 0.0), (5.95, 0.0), (6.25, 0.8), (7.1, 0.8), (7.4, 0.0))
    rots = blend((AIM, raise_), (WAVE, wave), ({"cabeca": [((0, 1, 0), -20), ((1, 0, 0), -9)]}, look))
    if wave:
        rots.setdefault("antebraco.R", []).append(((0, 0, 1), 15 * wave * math.sin((t - 7.4) * 11.0)))
    # O coice sobe pelo braço, pelo peito e chega à cabeça.
    rots.setdefault("braco.R", []).append(((1, 0, 0), 7.0 * fire))
    rots.setdefault("peito", []).append(((1, 0, 0), 2.6 * fire + 0.6 * math.sin(t * 2.2)))
    rots.setdefault("cabeca", []).append(((1, 0, 0), -3.5 * fire - 0.8 * math.sin(t * 2.2 + 0.6)))
    body_pose(arm, rots, 0.004 + 0.003 * math.sin(t * 2.2) + 0.010 * raise_ * (1 - wave) + 0.010 * fire, 0.006 * math.sin(t * 1.1))
    hands(objs, "aberta" if wave > 0.02 else "solta", "solta", max(0.0, min(1.0, gun)), fire)
    flap = 9.0 * math.sin(max(0.0, t - 0.35) * 16) * math.exp(-max(0.0, t - 0.35) * 5) * (t > 0.35)
    flap += sum(-15.0 * math.exp(-(t - a) * 6) * math.cos((t - a) * 24) for a in SHOTS_AT if t >= a) + 5.0 * wave * math.sin(t * 9)
    shake = sum(5.0 * math.exp(-(t - a) * 4) * math.cos((t - a) * 19) for a in SHOTS_AT if t >= a)
    wiggle(objs, flap, (shake + 1.0 * math.sin(t * 2.2), 1.4 * math.sin(t * 1.7) + 2.2 * wave * math.sin(t * 8)))
    mood = "calmo" if t < 1.35 else "determinado" if t < 5.95 else "contente"
    set_mood(mats, mood)
    mats["miolo"].node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 1.2 + 5.0 * charge + 9.0 * fire
    # As sementes.
    import random
    q, d = muzzle(arm)
    for shot_, k, ob in extra:
        x = t - SHOTS_AT[shot_] - 0.02
        rng = random.Random(shot_ * 100 + k)
        ob.hide_render = not (0.0 <= x < (0.62 if k == 0 else 0.40))
        if ob.hide_render:
            continue
        start = MUZZLE_AT.setdefault(shot_, (q, d))
        if k == 0:
            pos = start[0] + start[1] * (0.02 + 3.4 * x) + Vector((0, 0.10 * x - 0.9 * x * x, 0))
        else:
            v = start[1] * rng.uniform(0.5, 1.3) + Vector((rng.uniform(-0.5, 0.5), rng.uniform(-0.3, 0.6), rng.uniform(-0.3, 0.3)))
            pos = start[0] + v * x * (1 - 0.7 * x)
        ob.location = bn.g2b(pos)
        ob.scale = (1.0,) * 3 if k == 0 else (max(0.05, 1 - x / 0.40),) * 3
    # A câmara: aberta, encosta-se ao antebraço na transformação e volta a abrir para os tiros.
    near = keys(t, (1.25, 0.0), (1.95, 1.0), (4.15, 1.0), (4.65, 0.0))
    mid = keys(t, (4.15, 0.0), (4.65, 1.0), (6.1, 1.0), (7.0, 0.0))
    b = arm.data.bones["antebraco.R"]
    delta = arm.pose.bones["antebraco.R"].matrix @ b.matrix_local.inverted()
    fore = bn.b2g(delta @ bn.g2b(at(limb(ELBOW, WRIST, 1), 0, -0.185, 0)))
    wide = Vector((0, 0.800, 0.02))
    target = wide.lerp(Vector((0.05, 0.800, -0.20)), mid).lerp(fore.lerp(Vector((0.02, 1.02, -0.08)), 0.27), near)
    dist = lerp(lerp(5.7, 5.2, mid), 2.65, near)
    view = Vector((-0.60, 0.13, -0.80)).lerp(Vector((-0.74, 0.22, -0.62)), near)
    bn.aim(cam, target, view, dist=dist)


MUZZLE_AT = {}


def animacao(outdir, first=0, step=1, only=None):
    """Os fotogramas da animação (`first` e `step` dividem o trabalho por vários processos)."""
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    objs, arm, mats = build_scene()
    glow = mats["glow"].copy()
    glow.name = "miolo"
    mats["miolo"] = glow
    for ob in objs:
        if ob.name.startswith("miolo.R") and ob.data.materials[0] == mats["glow"]:
            ob.data.materials[0] = glow
    cam = stage(576, 720, 12)
    scene = bpy.context.scene
    scene.render.use_persistent_data = True
    extra = seeds(mats)
    # A boca no instante de cada tiro, para as sementes seguirem a direito.
    for i, a in enumerate(SHOTS_AT):
        frame_at(a, objs, arm, mats, extra, cam)
        MUZZLE_AT[i] = muzzle(arm)
    for n in only or range(first, int(FPS * SECONDS), step):
        path = out / f"f{n:04d}.png"
        if path.exists():
            continue
        frame_at(n / FPS, objs, arm, mats, extra, cam)
        bn.shot(path)


# O plano lento: só o braço, visto por fora e por dentro ao mesmo tempo.
SLOW_SECONDS = 6.4
SLOW_SHOT = 5.35
SLOW_VIEWS = {"a": ((0.86, 0.24, -0.46), (0.60, 0.34, -0.74)), "b": ((-0.80, 0.30, -0.50), (-0.52, 0.42, -0.76))}


def lento(outdir, first=0, step=1, only=None):
    """A transformação devagar e de perto: `a%04d.png` por fora e `b%04d.png` por dentro."""
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    objs, arm, mats = build_scene("determinado")
    glow = mats["glow"].copy()
    glow.name = "miolo"
    for ob in objs:
        if ob.name.startswith("miolo.R") and ob.data.materials[0] == mats["glow"]:
            ob.data.materials[0] = glow
    bn.show(objs, lambda n: is_arm(n) or n in ("braco.R", "ombro.R"))
    cam = stage(720, 450, 14, floor=False)
    bpy.context.scene.render.use_persistent_data = True
    body_pose(arm, blend((AIM, 1.0)), 0.014)
    b = arm.data.bones["antebraco.R"]
    delta = arm.pose.bones["antebraco.R"].matrix @ b.matrix_local.inverted()
    F = limb(ELBOW, WRIST, 1)
    spot = lambda v: bn.b2g(delta @ bn.g2b(at(F, 0, v, 0)))
    for n in only or range(first, int(FPS * SLOW_SECONDS), step):
        t = n / FPS
        x = t - SLOW_SHOT
        fire = 0.0 if x < 0 or x > 0.42 else x / 0.05 if x < 0.05 else (1 - (x - 0.05) / 0.37) ** 2
        charge = max(0.0, 1 + x / 0.35) if -0.35 <= x < 0 else 0.0
        hands(objs, "aberta" if t < 0.35 else "solta", gun=max(0.0, min(1.0, (t - 0.45) / 4.4)), fire=fire)
        glow.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = 1.2 + 5.0 * charge + 9.0 * fire
        k = ease(t, 0.3, SLOW_SECONDS - 0.4)
        for key, (d0, d1) in SLOW_VIEWS.items():
            path = out / f"{key}{n:04d}.png"
            if path.exists():
                continue
            bn.aim(cam, spot(lerp(-0.140, -0.185, k)) + Vector((0, 0.012, 0)), Vector(d0).lerp(Vector(d1), k), dist=lerp(1.06, 1.14, k))
            bn.shot(path)


# Grandes planos: (nome, alvo, direção de onde se olha, distância, braço em arma).
CLOSE_UPS = (
    ("cara", (0.0, 1.235, -0.10), (-0.30, 0.10, -0.95), 2.10, 0),
    ("tronco", (0.0, 0.800, 0.02), (-0.55, 0.14, -0.82), 1.90, 0),
    ("lado", (0.0, 0.760, 0.06), (-1.0, 0.06, 0.12), 2.30, 0),
    ("ancas", (0.0, 0.535, 0.0), (-0.42, 0.10, -0.90), 1.45, 0),
    ("anca_lado", (-0.12, 0.520, 0.0), (-0.88, 0.16, -0.44), 1.10, 0),
    ("coluna", (0.0, 0.690, 0.10), (0.62, 0.02, 0.80), 1.80, 0),
    ("jarro", (0.0, 0.900, 0.28), (0.38, 0.30, 0.88), 2.30, 0),
    ("ombro", (-0.24, 0.820, 0.02), (-0.72, 0.16, -0.68), 1.20, 0),
    ("mao", (-0.300, 0.520, -0.02), (-0.70, 0.10, -0.70), 1.15, 0),
    ("joelho", (-0.120, 0.300, 0.0), (-0.70, 0.12, -0.72), 1.20, 0),
    ("perna_dentro", (0.130, 0.330, 0.0), (-0.60, 0.10, 0.80), 1.30, 0),
    ("pe", (-0.150, 0.080, -0.04), (-0.66, 0.42, -0.72), 1.20, 0),
)


def perto(outdir, names=(), size=None):
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    objs, arm, mats = build_scene()
    size = size or int(os.environ.get("PERTO_PX", "900"))
    cam = stage(size, size, 64, floor=False)
    for name, target, d, dist, gun in CLOSE_UPS:
        if names and name not in names:
            continue
        # Nos planos de lado, o braço desse lado esconderia o que interessa.
        hidden = {"lado": ("L",), "ancas": (), "anca_lado": ("L",), "coluna": ("R",)}.get(name, ())
        for ob in objs:
            n = ob.name.split("__")[0]
            limb_ = n.startswith(("braco", "ombro", "palma", "polegar", "antebraco", "casca", "anel", "petala", "rotor", "cano", "miolo", "funil")) \
                or (n.startswith("dedo") and not n.startswith("dedos"))
            ob.hide_render = bool(limb_ and n[-1] in hidden)
        hands(objs, gun=gun)
        bn.aim(cam, target, d, dist=dist)
        bn.shot(out / f"perto-{name}.png")


def caras(outdir):
    """As seis expressões do visor, de frente."""
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    objs, arm, mats = build_scene()
    cam = stage(520, 470, 48, floor=False)
    flaps = {"calmo": 0, "contente": 12, "zangado": -10, "assustado": 20, "triste": -34, "determinado": 4}
    for mood in MOODS:
        set_mood(mats, mood)
        wiggle(objs, flaps[mood])
        bn.aim(cam, (0, 1.300, 0), (-0.10, 0.04, -1.0), dist=2.85)
        bn.shot(out / f"cara-{mood}.png")


def old_broto(p):
    """O BROTO de sempre (o do jogo), montado com as peças de mech_cast.py na escala do jogo."""
    import mech_kit as mk
    import mech_cast as mc
    if mk.HEADS is None:
        mk.HEADS = {}
    k = Matrix.Scale(0.92, 4)

    class Placed:
        """Uma peça vista através de uma matriz."""

        def __init__(self, m):
            self.m, self.zone = m, None

        def add(self, role, bm, matrix):
            p.add(role, bm, self.m @ matrix)

        def screen(self, at_, size, bulge=0.02, rot=(0, 0, 0)):
            chbox(self, "screen", T(*at_), (size[0], size[1], 0.006), 0.002)
            for s_ in (-1, 1):
                pts = [Vector((at_[0] + s_ * 0.055 + 0.026 * math.cos(math.radians(a)), at_[1] - 0.010 + 0.026 * math.sin(math.radians(a)), at_[2] - 0.006))
                       for a in range(20, 161, 20)]
                rings_ = [T(*q) for q in pts]
                for a, b in zip(rings_, rings_[1:]):
                    rod(self, "glow", a.translation, b.translation, 0.0062, 8)
    body = Placed(k)
    for fn in (mc.broto_head, mc.broto_torso, mc.broto_shoulders, mc.broto_forearm_left, mc.broto_forearm_right, mc.broto_gun):
        fn(body)
    for side in (-1, 1):
        mc.broto_leg(Placed(k @ T(side * mc.BROTO["hip"].x, mc.BROTO["hip"].y, 0)), side)


def escala(outdir):
    """O BROTO de sempre, o BROTO novo e o BIT novo lado a lado, à mesma escala."""
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    objs, arm, mats = build_scene()
    move = lambda obs, x: [setattr(o, "location", o.location + Vector((x, 0, 0))) for o in obs]
    old = bn.Model()
    old_broto(old.part("antigo", None))
    old_mats = bn.materials("estudio", "calmo", dict(PALETTE, shell="78bd57", metal="b89b6a", hazard="f2c230", label="1b1d21"))
    move(bn.make_objects(old, old_mats), 1.18)
    bit = bn.Model()
    bn.build_body(bit)
    bit_objs = bn.make_objects(bit, bn.materials("estudio", "calmo", bn.PALETTE))
    bn.set_state(bit_objs)
    move(bit_objs, -1.12)
    cam = stage(1500, 1000)
    bn.aim(cam, (0.02, 1.02, 0), (-0.16, 0.07, -0.98), dist=9.6)
    bn.shot(out / "escala.png")


def save_blend(path):
    """O modelo com o esqueleto e as peças do braço separadas, em repouso."""
    build_scene()
    bpy.ops.wm.save_as_mainfile(filepath=str(Path(path).resolve()), compress=True)
    print("BLEND", path)


def arma(outdir):
    """O BROTO inteiro com o semeador armado e apontado."""
    out = Path(outdir)
    out.mkdir(parents=True, exist_ok=True)
    objs, arm, mats = build_scene("determinado")
    cam = stage(900, 1200)
    body_pose(arm, blend((AIM, 1.0)), 0.014)
    hands(objs, gun=1.0)
    bn.aim(cam, (0.06, 0.800, -0.10), (-0.66, 0.13, -0.74), dist=5.7)
    bn.shot(out / "arma-corpo.png")
    q, d = muzzle(arm)
    bpy.context.scene.render.resolution_x, bpy.context.scene.render.resolution_y = (1100, 800) if not QUICK else (550, 400)
    bn.aim(cam, q - d * 0.20 + Vector((0, 0.03, 0)), (-0.72, 0.30, -0.62), dist=1.75)
    bn.shot(out / "arma-perto.png")


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    cmd = args[0] if args else ""
    if cmd == "estudio":
        estudio(args[1], args[2:])
    elif cmd == "braco":
        braco(args[1], args[2:])
    elif cmd == "animacao":
        animacao(args[1], int(args[2]) if len(args) > 2 else 0, int(args[3]) if len(args) > 3 else 1,
                 [int(x) for x in os.environ["BROTO_SO"].split()] if os.environ.get("BROTO_SO") else None)
    elif cmd == "lento":
        lento(args[1], int(args[2]) if len(args) > 2 else 0, int(args[3]) if len(args) > 3 else 1,
              [int(x) for x in os.environ["BROTO_SO"].split()] if os.environ.get("BROTO_SO") else None)
    elif cmd == "perto":
        perto(args[1], args[2:])
    elif cmd in ("caras", "escala", "arma"):
        {"caras": caras, "escala": escala, "arma": arma}[cmd](args[1])
    elif cmd == "blend":
        save_blend(args[1])
    else:
        raise SystemExit(__doc__)


if __name__ == "__main__":
    main()
