"""Os mundos que cada robô traz consigo quando se transforma na LUTA (scripts/fight/fight_world.gd): as coisas da borda, do chão e do céu.

    python3 tools/blender/luta_mundos.py ceu [--sem-luz]

Escreve art/fight/mundo_<nome>.glb, no mesmo formato das plantas (luta_flora.py): COLOR = tinta (linear) e o acabamento em A,
TEXCOORD_1 = (sombra de contacto, quanto baloiça), TEXCOORD_2 e 3 = o miolo para onde a peça encolhe e a altura em que nasce. Quem as
pinta e faz crescer é shaders/fight_mundo.gdshader. Medidas do jogo: Y para cima, +Z para a frente, metros.
"""
import math
import sys
import time

import numpy as np

import luta_flora as lf
from luta_flora import Plant, Way, bezier, lin, unit

METAL, LACA, BACO, NUVEM, PAPEL, LUZ = 0.95, 0.80, 0.65, 0.50, 0.35, 0.20
UV0 = (lf.R_BARK[0] + 0.02, 0.0)
TAU = 2 * math.pi


# ---- as ferramentas

def rot(x=0.0, y=0.0, z=0.0):
    cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    return np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]]) @ np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]) @ np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])


class At:
    """Onde e como fica uma peça: roda, cresce e muda de sítio. As peças fazem-se na origem."""

    def __init__(self, at=(0, 0, 0), turn=None, size=1.0):
        self.at, self.turn = np.asarray(at, float), np.eye(3) if turn is None else np.asarray(turn, float)
        self.size = np.broadcast_to(np.asarray(size, float), (3,)).copy()

    def __call__(self, v):
        return (np.asarray(v, float) * self.size) @ self.turn.T + self.at

    def n(self, n):
        return unit((np.asarray(n, float) / self.size) @ self.turn.T)

    def then(self, other):
        out = At()
        out.at, out.turn, out.size = other(self.at), other.turn @ self.turn, self.size * other.size
        return out


HOME = At()


class Thing(Plant):
    """Uma malha do mundo. `grow` = (de, até) em altura: quando nasce cada vértice; `heart` = para onde encolhe."""

    def __init__(self, name, seed=1):
        super().__init__(name, seed)
        self.s0, self.s1, self.y0, self.y1 = 0.0, 0.8, 0.0, 1.0
        self.sway = 0.0

    def put(self, v, n, tris, tint, finish, at=HOME, extra=None):
        v, n = at(v), at.n(n)
        self.add(v, n, UV0, tint, finish, (0, 0, 0), 0.0, tris, self.sway if extra is None else extra)

    def settle(self, heart=None, spread=0.8):
        """No fim: cada vértice nasce conforme a sua altura e sai do pé (ou do `heart`)."""
        v = np.concatenate([p[0] for p in self.parts])
        lo, hi = v[:, 1].min(), v[:, 1].max()
        for k, p in enumerate(self.parts):
            p = list(p)
            p[5][:] = heart if heart is not None else (0.0, lo, 0.0)
            p[6][:] = spread * (p[0][:, 1] - lo) / max(hi - lo, 1e-6)
            self.parts[k] = tuple(p)
        return self


def soft_normals(P, wrap):
    """Normais pesadas pelo comprimento dos troços: as faces grandes ficam direitas e só as quinas arredondam. P = pontos 2D."""
    P = np.asarray(P, float)
    d = np.diff(np.r_[P, P[:1]] if wrap else P, axis=0)
    long_ = np.linalg.norm(d, axis=1, keepdims=True)
    m = np.stack([d[:, 1], -d[:, 0]], 1) / np.maximum(long_, 1e-9) * long_ ** 1.5
    if wrap:
        return unit(m + np.roll(m, 1, 0))
    out = np.zeros_like(P)
    out[:-1] += m
    out[1:] += m
    return unit(out)


def rounded(P, r, wrap=False, steps=2):
    """Corta as quinas de uma linha 2D com um arco pequeno."""
    P = [np.asarray(p, float) for p in P]
    out = []
    n = len(P)
    for k in range(n):
        if not wrap and k in (0, n - 1):
            out.append(P[k])
            continue
        a, b, c = P[(k - 1) % n], P[k], P[(k + 1) % n]
        la, lc = np.linalg.norm(a - b), np.linalg.norm(c - b)
        ua, uc = (a - b) / max(la, 1e-9), (c - b) / max(lc, 1e-9)
        if ua.dot(uc) < -0.985:
            out.append(b)
            continue
        cut = min(r, la * 0.45, lc * 0.45)
        for t in np.linspace(0, 1, steps + 1):
            out.append((b + ua * cut) * (1 - t) ** 2 + b * 2 * t * (1 - t) + (b + uc * cut) * t ** 2)
    return np.array(out)


def lathe(m, prof, tint, finish, at=HOME, sides=20, r=0.0, tints=None, extra=None):
    """Uma peça de torno à volta do eixo Y; `prof` = [(raio, altura)] de baixo para cima; `r` arredonda as quinas."""
    prof = rounded(prof, r) if r > 0 else np.asarray(prof, float)
    n2 = soft_normals(prof, False)
    a = np.linspace(0, TAU, sides + 1)
    ring = np.stack([np.sin(a), np.zeros_like(a), np.cos(a)], 1)
    P = ring[None] * prof[:, None, :1] + np.array([0, 1, 0]) * prof[:, None, 1:]
    N = ring[None] * n2[:, None, :1] + np.array([0, 1, 0]) * n2[:, None, 1:]
    sheet(m, P, N, tint if tints is None else np.asarray(tints)[:, None, :], finish, at, extra)


def sheet(m, P, N, tint, finish, at=HOME, extra=None):
    rows, cols = P.shape[:2]
    i = np.arange(rows * cols).reshape(rows, cols)
    a, b, c, d = i[:-1, :-1].ravel(), i[:-1, 1:].ravel(), i[1:, 1:].ravel(), i[1:, :-1].ravel()
    tris = np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)])
    tint = np.broadcast_to(tint, (rows, cols, 3)).reshape(-1, 3)
    if extra is not None:
        extra = np.broadcast_to(extra, (rows, cols)).reshape(-1)
    m.put(P.reshape(-1, 3), N.reshape(-1, 3), tris, tint, finish, at, extra)


def box(m, size, tint, finish, at=HOME, bevel=0.02):
    """Um bloco de quinas boleadas."""
    h = np.asarray(size, float) / 2
    b = min(bevel, h.min() * 0.9)
    v, n, t = [], [], []
    where = {}
    for sx in (-1, 1):
        for sy in (-1, 1):
            for sz in (-1, 1):
                for ax in range(3):
                    p = np.array([sx, sy, sz]) * (h - b)
                    p[ax] = (sx, sy, sz)[ax] * h[ax]
                    q = np.zeros(3)
                    q[ax] = (sx, sy, sz)[ax]
                    where[(sx, sy, sz, ax)] = len(v)
                    v.append(p)
                    n.append(q)
                t.append([where[(sx, sy, sz, k)] for k in range(3)])
    for ax in range(3):
        o = [k for k in range(3) if k != ax]
        for s in (-1, 1):
            ids = []
            for u, w in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                c = [0, 0, 0]
                c[ax], c[o[0]], c[o[1]] = s, u, w
                ids.append(where[(*c, ax)])
            t += [[ids[0], ids[1], ids[2]], [ids[0], ids[2], ids[3]]]
        for u in (-1, 1):
            for w in (-1, 1):
                a, c = [0, 0, 0], [0, 0, 0]
                a[ax], c[ax] = -1, 1
                a[o[0]] = c[o[0]] = u
                a[o[1]] = c[o[1]] = w
                q = [where[(*a, o[0])], where[(*c, o[0])], where[(*c, o[1])], where[(*a, o[1])]]
                t += [[q[0], q[1], q[2]], [q[0], q[2], q[3]]]
    m.put(v, n, t, tint, finish, at)


def ears(P):
    """Triângulos de um polígono qualquer (sem buracos)."""
    P = np.asarray(P, float)
    ids = list(range(len(P)))
    area = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    if sum(P[k][0] * P[(k + 1) % len(P)][1] - P[(k + 1) % len(P)][0] * P[k][1] for k in range(len(P))) < 0:
        ids.reverse()
    out = []
    guard = 0
    while len(ids) > 3 and guard < 4000:
        guard += 1
        for k in range(len(ids)):
            a, b, c = ids[k - 1], ids[k], ids[(k + 1) % len(ids)]
            if area(P[a], P[b], P[c]) <= 1e-12:
                continue
            if any(area(P[a], P[b], P[q]) >= 0 and area(P[b], P[c], P[q]) >= 0 and area(P[c], P[a], P[q]) >= 0 for q in ids if q not in (a, b, c)):
                continue
            out.append([a, b, c])
            ids.pop(k)
            break
        else:
            break
    if len(ids) == 3:
        out.append(ids)
    return out


def prism(m, P, thick, tint, finish, at=HOME, bevel=0.0, side=None):
    """Um desenho plano (x, y) com espessura em z, de quinas boleadas à frente e atrás."""
    P = np.asarray(P, float)
    n2 = soft_normals(P, True)
    turn = sum(P[k][0] * P[(k + 1) % len(P)][1] - P[(k + 1) % len(P)][0] * P[k][1] for k in range(len(P)))
    if turn < 0:
        n2 = -n2
    inner = P - n2 * bevel
    t = np.array(ears(P))
    for s in (1, -1):
        m.put(np.c_[inner, np.full(len(P), s * thick / 2)], np.tile([0, 0, s], (len(P), 1)), t.copy(), tint, finish, at)
    rows = [(P, -thick / 2 + bevel, 0.0), (P, thick / 2 - bevel, 0.0)]
    if bevel > 0:
        rows = [(inner, -thick / 2, -0.75)] + rows + [(inner, thick / 2, 0.75)]
    k = np.r_[np.arange(len(P)), 0]
    V = np.stack([np.c_[r[0][k], np.full(len(k), r[1])] for r in rows])
    N = np.stack([np.c_[n2[k] * (1 - abs(r[2]) * 0.4), np.full(len(k), r[2])] for r in rows])
    sheet(m, V, unit(N), tint if side is None else side, finish, at)


def tube(m, path, radius, tint, finish, at=HOME, sides=7, caps=True, fine=None, extra=None, flat=1.0):
    """Um tubo ao longo de um caminho; `radius` pode ser uma lista (da ponta de baixo à de cima)."""
    path = np.asarray(path, float)
    n = fine or len(path)
    way = path if isinstance(path, Way) else Way(path, max(n * 4, 24))
    s = np.linspace(0, 1, n)
    r = np.interp(s, np.linspace(0, 1, len(np.atleast_1d(radius))), np.atleast_1d(radius))
    a = np.linspace(0, TAU, sides + 1)
    ax, bx = way._pick(way.a, s), way._pick(way.b, s)
    ring = unit(ax)[:, None] * np.cos(a)[None, :, None] + unit(bx)[:, None] * np.sin(a)[None, :, None] * flat
    P = way.at(s)[:, None] + ring * r[:, None, None]
    sheet(m, P, ring, tint, finish, at, extra)
    if caps:
        for e, sgn in ((0, -1), (-1, 1)):
            c = way.at(np.array([s[e]]))[0]
            v = np.r_[[c + way.dir(np.array([s[e]]))[0] * sgn * r[e] * 0.5], P[e][:-1]]
            t = [[0, k + 1, (k + 1) % sides + 1] for k in range(sides)]
            m.put(v, unit(v - c + way.dir(np.array([s[e]]))[0] * sgn * r[e] * 0.4), t, tint, finish, at)


def ball(m, r, tint, finish, at=HOME, sides=12, rings=7):
    q = np.linspace(-math.pi / 2, math.pi / 2, rings)
    lathe(m, np.stack([np.cos(q) * r, np.sin(q) * r], 1), tint, finish, at, sides)


_ready = False


def blob(balls, faces, seed=1):
    """Uma nuvem: bolas que se fundem umas nas outras (metabolas do Blender), aligeirada até `faces` triângulos."""
    import bpy
    global _ready
    if not _ready:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        _ready = True
    meta = bpy.data.metaballs.new("nuvem")
    meta.resolution = 0.075
    meta.threshold = 0.35
    for x, y, z, r in balls:
        e = meta.elements.new()
        e.co = (x, -z, y)
        e.radius = r * 1.45
    o = bpy.data.objects.new("nuvem", meta)
    bpy.context.collection.objects.link(o)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(o)
    o = bpy.data.objects.new("nuvem_malha", me)
    bpy.context.collection.objects.link(o)
    me.calc_loop_triangles()
    dec = o.modifiers.new("d", "DECIMATE")
    dec.ratio = min(1.0, faces / max(len(me.loop_triangles), 1))
    bpy.context.view_layer.update()
    me2 = bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    me2.calc_loop_triangles()
    v = np.array([x.co for x in me2.vertices])[:, [0, 2, 1]] * [1, 1, -1]
    n = np.array([x.normal for x in me2.vertices])[:, [0, 2, 1]] * [1, 1, -1]
    t = np.array([list(x.vertices) for x in me2.loop_triangles])
    bpy.data.objects.remove(o)
    return v, n, t


def shade_up(v, low, high, y0, y1, power=1.0):
    k = np.clip((v[:, 1] - y0) / max(y1 - y0, 1e-6), 0, 1)[:, None] ** power
    return low * (1 - k) + high * k


# ---- FAÍSCA CELESTE: o céu por cima das nuvens, com tambores de trovão, portais, lanternas e pagodes ao longe

IVORY, GOLD, RED, INK = lin("f7f2e4"), lin("ffc94a"), lin("c8372b"), lin("1b2450")
CREAM, WOOD, TEAL = lin("f6e6bf"), lin("7a3524"), lin("2f7f97")
SKY_LOW, SKY_HIGH = lin("9cc6ee"), lin("fffdf6")


def comma(size, turn, bend=112.0, steps=10):
    out, inn, head = [], [], []
    for k in range(steps + 1):
        t = k / steps
        a = turn + math.radians(bend) * t
        w = 0.27 * size * (1 - t) ** 0.75 + 0.004 * size
        c = 0.54 * size + 0.34 * size * t
        out.append(((c + w) * math.cos(a), (c + w) * math.sin(a)))
        inn.append(((c - w) * math.cos(a), (c - w) * math.sin(a)))
    for k in range(1, 5):
        b = turn + math.pi + math.pi * k / 5
        head.append((0.54 * size * math.cos(turn) + 0.27 * size * math.cos(b), 0.54 * size * math.sin(turn) + 0.27 * size * math.sin(b)))
    return out + inn[::-1] + head


def drum(m, at=HOME, sides=26, studs=18):
    """O tambor grande: pipa de laca vermelha, aros de ouro, pregos e pele com as três vírgulas do trovão. A pele olha para +Z."""
    lie = At(turn=rot(x=math.pi / 2)).then(at)
    lathe(m, [(0.44, -0.33), (0.52, -0.27), (0.575, -0.12), (0.59, 0.0), (0.575, 0.12), (0.52, 0.27), (0.44, 0.33)], RED, LACA, lie, sides, 0.02)
    for s in (-1, 1):
        lathe(m, [(0.40, s * 0.335), (0.515, s * 0.335), (0.545, s * 0.29), (0.545, s * 0.235), (0.50, s * 0.225)][::s], GOLD, METAL, lie, sides, 0.012)
        q = np.linspace(0, 1, 5)
        lathe(m, np.stack([0.47 * (1 - q), s * (0.335 + 0.045 * np.sin(q * math.pi / 2))], 1)[::s], CREAM, PAPEL, lie, sides)
    for k in range(studs):
        a = TAU * k / studs
        ball(m, 0.026, GOLD, METAL, At((0.507 * math.cos(a), 0.507 * math.sin(a), 0.318), size=(1, 1, 0.8)).then(at), 6, 4)
    for k in range(3):
        prism(m, comma(0.36, math.pi / 2 + TAU * k / 3), 0.016, INK, LACA, At((0, 0, 0.368)).then(at))
    for s in (-1, 1):
        # As argolas de lado.
        a = np.linspace(0, TAU, 13)
        tube(m, np.stack([np.zeros(13), np.cos(a) * 0.085, np.sin(a) * 0.085], 1), 0.018, GOLD, METAL, At((s * 0.625, 0, 0)).then(at), 6, False)
        ball(m, 0.045, GOLD, METAL, At((s * 0.585, 0.06, 0)).then(at), 8, 5)


def flame(size, lean=1.0):
    """Uma chama do anel: base larga, ponta enrolada para o lado `lean`."""
    P = bezier([(-0.17, 0), (-0.20, 0.16), (-0.12, 0.34), (-0.10, 0.50), (-0.24, 0.62)], 9)
    Q = bezier([(-0.24, 0.62), (0.02, 0.56), (0.15, 0.38), (0.19, 0.18), (0.16, 0)], 8)
    return np.r_[P, Q[1:]] * size * [-lean, 1]


def cloud(m, seed, wide, tall, many, faces, at=HOME, curls=0):
    rng = np.random.default_rng(seed)
    balls = []
    for k in range(many):
        x = (k / max(many - 1, 1) * 2 - 1) * wide * 0.72
        high = tall * (1 - (x / wide) ** 2)
        balls.append((x + rng.uniform(-0.1, 0.1) * wide, high * rng.uniform(0.18, 0.45), rng.uniform(-0.28, 0.28) * wide, rng.uniform(0.30, 0.42) * wide * (1 - 0.5 * abs(x / wide) ** 1.5)))
    for k in range(many):
        x = rng.uniform(-0.5, 0.5) * wide
        balls.append((x, tall * (0.55 + 0.35 * rng.uniform()) * (1 - (x / wide) ** 2), rng.uniform(-0.2, 0.2) * wide, rng.uniform(0.20, 0.30) * wide))
    v, n, t = blob(balls, faces)
    v[:, 1] = np.where(v[:, 1] < 0, v[:, 1] * 0.45, v[:, 1])
    m.put(v, n, t, shade_up(v, SKY_LOW, SKY_HIGH, -0.1 * tall, tall * 0.75, 0.8), NUVEM, at, extra=np.clip(v[:, 1] / tall, 0, 1) * 0.35)
    for k in range(curls):
        # Os caracóis de ouro das nuvens pintadas: um fio que se enrola na barriga da nuvem.
        c = np.array([(k / max(curls - 1, 1) - 0.5) * wide * 1.0 if curls > 1 else 0.1 * wide, tall * (0.34 + 0.2 * (k % 2)), 0.0])
        s = np.linspace(0, 1, 26)
        a = 0.6 + s * TAU * 1.55
        r = wide * 0.235 * (1 - 0.80 * s)
        side = -1 if k % 2 else 1
        P = np.stack([c[0] + side * np.cos(a) * r, c[1] + np.sin(a) * r, np.zeros(26)], 1)
        for i, p in enumerate(P):
            near = np.linalg.norm(v[:, :2] - p[:2], axis=1) < 0.16 * wide
            P[i, 2] = v[near, 2].max() if near.any() else 0.2 * wide
        P[:, 2] = np.convolve(np.pad(P[:, 2], 2, "edge"), np.ones(5) / 5, "valid") + 0.02 * wide
        tube(m, P, [0.010 * wide, 0.024 * wide, 0.024 * wide, 0.028 * wide], GOLD, METAL, at, 6)


def shide(m, at, long_=0.42, wide=0.075):
    """O papel dobrado em ziguezague que pende das cordas."""
    P, x = [], 0.0
    for k in range(4):
        y = -long_ * k / 4
        x = 0.5 * wide * (1 if k % 2 else -1)
        P.append([(x - wide * 0.6, y + 0.02), (x + wide * 0.6, y + 0.02), (x + wide * 0.6, y - long_ / 4), (x - wide * 0.6, y - long_ / 4)])
    for k, q in enumerate(P):
        prism(m, q, 0.006, IVORY, BACO, At((0, 0, 0.008 * (k % 2))).then(at))


def ceu():
    out = []
    # Os tambores de trovão da borda: cada um na sua nuvem, com o anel de chamas de ouro.
    m = Thing("taiko0", 3)
    drum(m, At((0, 1.12, 0)))
    for k in range(9):
        a = math.pi * (-0.16 + 1.32 * k / 8)
        mir = -1.0 if k < 4 else 1.0
        prism(m, flame(0.62 if k % 2 == 0 else 0.46, mir), 0.045, GOLD, METAL, At((0.60 * math.cos(a), 1.12 + 0.60 * math.sin(a), -0.10), rot(z=a - math.pi / 2)), 0.012)
    arc = np.linspace(-0.20 * math.pi, 1.20 * math.pi, 26)
    tube(m, np.stack([np.cos(arc) * 0.645, 1.12 + np.sin(arc) * 0.645, np.full(26, -0.10)], 1), 0.032, GOLD, METAL, HOME, 7)
    for s in (-1, 1):
        box(m, (0.13, 0.80, 0.16), INK, LACA, At((s * 0.42, 0.42, -0.02), rot(z=s * 0.34)), 0.02)
        box(m, (0.17, 0.07, 0.20), GOLD, METAL, At((s * 0.36, 0.60, -0.02), rot(z=s * 0.34)), 0.015)
    cloud(m, 5, 1.05, 0.42, 6, 620, At((0, 0.0, 0.0)), 2)
    out.append(m.settle(spread=0.7))
    # O tambor solto: o do golpe, o da defesa.
    m = Thing("tambor0", 4)
    drum(m, sides=20, studs=12)
    out.append(m.settle((0, 0, 0), 0.05))
    # O portal: laca vermelha, traves arqueadas, corda de palha com papéis e a placa do raio.
    m = Thing("portal0", 6)
    for s in (-1, 1):
        lean = At((s * 1.32, 0, 0), rot(z=s * 0.045))
        lathe(m, [(0.0, -0.4), (0.21, -0.4), (0.21, 0.30), (0.16, 0.34), (0.145, 3.05), (0.0, 3.05)], RED, LACA, lean, 16, 0.02)
        lathe(m, [(0.17, -0.3), (0.225, -0.3), (0.225, 0.34), (0.165, 0.36)], INK, LACA, lean, 16, 0.02)
        for y in (0.42, 2.10, 2.92):
            lathe(m, [(0.14, y - 0.045), (0.185, y - 0.045), (0.185, y + 0.045), (0.14, y + 0.045)], GOLD, METAL, lean, 16, 0.014)
    x = np.linspace(-1, 1, 15)
    for wide, h, deep, y, bend, tint, finish in ((1.98, 0.20, 0.34, 3.20, 0.16, RED, LACA), (2.16, 0.13, 0.46, 3.37, 0.20, INK, LACA), (2.18, 0.05, 0.50, 3.455, 0.20, GOLD, METAL)):
        sec = rounded([(-deep / 2, -h / 2), (deep / 2, -h / 2), (deep / 2, h / 2), (-deep / 2, h / 2)], 0.02, True, 1)
        ns = -soft_normals(sec, True)
        k = np.r_[np.arange(len(sec)), 0]
        P = np.stack([np.stack([np.full(len(k), a * wide), y + bend * a * a * abs(a) + sec[k, 1], sec[k, 0]], 1) for a in x])
        N = np.stack([np.stack([np.zeros(len(k)), -ns[k, 1], -ns[k, 0]], 1) for a in x])
        sheet(m, P, N, tint, finish)
        for a, e in ((x[0], 0), (x[-1], -1)):
            v = np.r_[P[e][:-1]]
            m.put(v, np.tile([np.sign(a), 0, 0], (len(v), 1)), [[0, q, q + 1] for q in range(1, len(v) - 1)], GOLD, METAL)
    box(m, (3.30, 0.20, 0.17), RED, LACA, At((0, 2.50, 0)), 0.02)
    for s in (-1, 1):
        box(m, (0.10, 0.26, 0.23), GOLD, METAL, At((s * 1.66, 2.50, 0)), 0.02)
    box(m, (0.52, 0.62, 0.10), INK, LACA, At((0, 2.86, 0.10)), 0.02)
    for q in ((0.58, 0.06, 0.13, 0, 3.16), (0.58, 0.06, 0.13, 0, 2.56), (0.06, 0.60, 0.13, -0.27, 2.86), (0.06, 0.60, 0.13, 0.27, 2.86)):
        box(m, q[:3], GOLD, METAL, At((q[3], q[4], 0.11)), 0.015)
    prism(m, np.array([(0.05, 0.24), (-0.13, -0.02), (-0.02, -0.02), (-0.07, -0.24), (0.13, 0.05), (0.02, 0.05), (0.12, 0.24)]), 0.03, GOLD, LUZ, At((0, 2.86, 0.165)))
    k = np.linspace(-1, 1, 21)
    core = np.stack([k * 1.24, 2.30 - 0.30 * (1 - k ** 2), np.full(21, 0.16)], 1)
    a = np.linspace(0, TAU * 5.5, 21)
    for q in range(3):
        fat_ = 0.034 + 0.030 * (1 - np.abs(k))
        path = core + np.stack([np.zeros(21), np.cos(a + TAU * q / 3) * fat_, np.sin(a + TAU * q / 3) * fat_], 1)
        tube(m, path, [0.030, 0.062, 0.030], lin("e8cf8a"), BACO, HOME, 6, fine=41)
    for q in (-0.78, -0.26, 0.26, 0.78):
        shide(m, At((q * 1.24, 2.30 - 0.30 * (1 - q * q) - 0.08, 0.17)))
    cloud(m, 8, 0.80, 0.34, 5, 260, At((-1.36, -0.32, 0.05)))
    cloud(m, 9, 0.80, 0.34, 5, 260, At((1.36, -0.32, 0.05)))
    out.append(m.settle(spread=0.8))
    # A lanterna de papel, com a borla.
    m = Thing("lanterna0", 7)
    y = np.linspace(-1, 1, 21)
    r = 0.25 * np.sqrt(np.clip(1 - (y * 0.86) ** 2, 0, 1)) * (1 - 0.05 * (np.arange(21) % 2))
    lathe(m, np.stack([r, y * 0.27], 1), 0, PAPEL, HOME, 16, tints=[lin("ffe6a6") * (0.75 + 0.25 * (1 - abs(q))) if abs(q) > 0.28 else lin("ff9a4a") for q in y])
    for s in (-1, 1):
        lathe(m, [(0.0, s * 0.265), (0.135, s * 0.265), (0.145, s * 0.30), (0.12, s * 0.33), (0.0, s * 0.33)][::s], INK, LACA, HOME, 14, 0.01)
        lathe(m, [(0.12, s * 0.285), (0.155, s * 0.285), (0.155, s * 0.305), (0.12, s * 0.305)][::s], GOLD, METAL, HOME, 14)
    m.sway = 0.6
    tube(m, [(0, -0.33, 0), (0, -0.42, 0)], 0.012, GOLD, METAL, HOME, 6)
    ball(m, 0.035, GOLD, METAL, At((0, -0.44, 0)), 8, 5)
    lathe(m, [(0.0, -0.74), (0.050, -0.74), (0.036, -0.60), (0.022, -0.47), (0.0, -0.45)], RED, BACO, HOME, 10)
    m.sway = 0.0
    a = np.linspace(0, math.pi, 9)
    tube(m, np.stack([np.cos(a) * 0.10, 0.33 + np.sin(a) * 0.12, np.zeros(9)], 1), 0.010, GOLD, METAL, HOME, 6)
    out.append(m.settle((0, 0, 0), 0.1))
    # O pagode ao longe, na sua nuvem.
    m = Thing("pagode0", 8)
    y0 = 0.42
    for k in range(4):
        w = 0.92 - 0.165 * k
        h = 0.52 - 0.05 * k
        box(m, (w, h, w), IVORY, BACO, At((0, y0 + h / 2, 0)), 0.02)
        for sx in (-1, 1):
            for sz in (-1, 1):
                box(m, (0.075, h + 0.02, 0.075), RED, LACA, At((sx * w / 2, y0 + h / 2, sz * w / 2)), 0.015)
        for q in range(4):
            box(m, (w * 0.34, h * 0.62, 0.03), lin("ffd98a"), PAPEL, At((0, 0, w / 2), None).then(At((0, y0 + h * 0.42, 0), rot(y=q * math.pi / 2))), 0.01)
        # O telhado: quatro águas de telha azul, com os cantos a subir.
        g, rows = np.linspace(-1, 1, 9), np.linspace(0, 1, 6)
        big, small, rise = w * 0.98, w * 0.30, 0.34
        for q in range(4):
            P = np.empty((6, 9, 3))
            for i, t in enumerate(rows):
                half = big * (1 - t) + small * t
                up = rise * (t ** 1.7) + 0.17 * (1 - t) ** 2.2 * np.abs(g) ** 3.2
                P[i] = np.stack([g * half, up, np.full(9, half)], 1)
            N = unit(np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0)))
            N *= np.sign(N[..., 1:2] + 1e-9)
            here = At((0, y0 + h, 0), rot(y=q * math.pi / 2))
            sheet(m, P, N, TEAL[None, None] * (0.80 + 0.35 * (np.arange(9) % 2))[None, :, None], LACA, here)
            sheet(m, P[:1].repeat(2, 0) - np.array([0, 1, 0]) * np.array([0.0, 0.055])[:, None, None], np.tile([0.0, 0.0, 1.0], (2, 9, 1)), GOLD, METAL, here)
            sheet(m, P - [0, 0.055, 0], -N, IVORY * 0.8, BACO, here)
        y0 += h + rise - 0.06
    lathe(m, [(0.0, y0), (0.14, y0), (0.10, y0 + 0.08), (0.03, y0 + 0.12), (0.025, y0 + 0.95), (0.0, y0 + 1.05)], GOLD, METAL, HOME, 10)
    for k in range(5):
        lathe(m, [(0.03, y0 + 0.20 + 0.13 * k), (0.115 - 0.014 * k, y0 + 0.215 + 0.13 * k), (0.03, y0 + 0.23 + 0.13 * k)], GOLD, METAL, HOME, 12)
    cloud(m, 12, 1.55, 0.62, 7, 700, HOME, 2)
    out.append(m.settle(spread=0.6))
    # As nuvens da borda, três feitios, e os tufos rentes ao chão.
    for k, (wide, tall, many, curls) in enumerate(((1.35, 0.95, 7, 0), (1.0, 0.72, 6, 2), (1.7, 0.80, 8, 3))):
        m = Thing("nuvem%d" % k, 20 + k)
        cloud(m, 20 + k, wide, tall, many, 760, HOME, curls)
        out.append(m.settle(spread=0.5))
    m = Thing("tufo0", 30)
    cloud(m, 31, 0.62, 0.30, 4, 150)
    out.append(m.settle(spread=0.2))
    # O raio de ouro que paira.
    m = Thing("raio0", 31)
    prism(m, np.array([(0.16, 0.72), (-0.30, -0.02), (-0.05, -0.02), (-0.17, -0.72), (0.31, 0.12), (0.05, 0.12), (0.36, 0.72)]), 0.10, GOLD, LUZ, HOME, 0.03)
    out.append(m.settle((0, 0, 0), 0.1))
    return out


WORLDS = {"ceu": ceu}


def main():
    names = [a for a in sys.argv[1:] if not a.startswith("--")] or list(WORLDS)
    for name in names:
        began = time.time()
        things = WORLDS[name]()
        if "--sem-luz" not in sys.argv:
            lf.bake(things, 40, 0.5)
        lf.write(things, lf.ROOT / "art" / "fight" / f"mundo_{name}.glb")
        print(name, "em", round(time.time() - began, 1), "s")


if __name__ == "__main__":
    main()
