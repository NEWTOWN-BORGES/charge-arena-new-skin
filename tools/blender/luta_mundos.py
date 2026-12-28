"""Os mundos que cada robô traz consigo quando se transforma na LUTA (scripts/fight/fight_world.gd): as coisas da borda, do chão e do céu.

    python3 tools/blender/luta_mundos.py ceu mar [--sem-luz]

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

METAL, AGUA, LACA, BACO, NUVEM, PAPEL, LUZ = 0.95, 0.87, 0.80, 0.65, 0.50, 0.35, 0.20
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


def foam(balls, faces):
    """Espuma: como `blob`, mas com a malha mais fina antes de aligeirar, porque as bolas são pequenas."""
    v, n, t = blob([(b[0] * 2.6, b[1] * 2.6, b[2] * 2.6, b[3] * 2.6) for b in balls], faces)
    v = v / 2.6
    # Com poucas faces a luz tem de correr macia de bola para bola: a normal é a das bolas mais próximas, e não a de cada face.
    c = np.array(balls, float)
    d = v[:, None] - c[None, :, :3]
    far = np.linalg.norm(d, axis=2) / c[None, :, 3]
    return v, unit((d / c[None, :, 3:] * np.exp(-1.6 * far ** 2)[:, :, None]).sum(1) + 0.02 * n), t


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



# ---- REI DOS MARES: o mar aberto ao meio, com ondas de pé à roda, ostras de pérola, medusas acesas, baleia, peixes e navios

DEEP, BLUE, TURQ, FOAM = lin("0f55bd"), lin("1273d6"), lin("5fe9f0"), lin("fbffff")
CORAL, ROSE, PEARL, NAVY = lin("ff6e5e"), lin("ff9fb4"), lin("fff4ea"), lin("0d2350")
ROYAL, KELP, ROCK = lin("1c5fdc"), lin("2fa07c"), lin("5b7fa8")


def through(P, n):
    """Uma linha que passa por todos os pontos (Catmull-Rom)."""
    P = np.asarray(P, float)
    Q = np.r_[[2 * P[0] - P[1]], P, [2 * P[-1] - P[-2]]]
    s = np.linspace(0, len(P) - 1, n)
    k = np.minimum(s.astype(int), len(P) - 2)
    t = (s - k)[:, None]
    a, b, c, d = Q[k], Q[k + 1], Q[k + 2], Q[k + 3]
    return 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3)


def drape(m, P, tint, finish, at=HOME, extra=None, side=1.0):
    """Uma folha de pontos (linhas, colunas, 3) com as normais tiradas dela mesma."""
    N = unit(np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0)) * side + 1e-12)
    sheet(m, P, N, tint, finish, at, extra)


def mix(a, b, k):
    k = np.clip(np.asarray(k, float), 0, 1)[..., None]
    return a * (1 - k) + b * k


def wave(m, wide, tall, seed, curl=1.0, claws=11, cols=27, faces=760, at=HOME):
    """Uma onda de pé, à maneira das gravuras: a barriga riscada, o lábio a cair para a frente (+Z) e garras de espuma."""
    rng = np.random.default_rng(seed)
    u = np.linspace(-1, 1, cols)
    ph = rng.uniform(0, TAU, 4)
    high = tall * (0.36 + 0.64 * np.cos(u * math.pi / 2) ** 1.15) * (1 + 0.05 * np.sin(u * 5 + ph[0]) + 0.035 * np.sin(u * 9 + ph[1]))
    over = curl * (1 - 0.75 * np.abs(u) ** 2.0)
    face = through([(0.66, -0.10), (0.30, 0.04), (0.04, 0.26), (-0.03, 0.52), (0.05, 0.76), (0.24, 0.93), (0.50, 0.95), (0.68, 0.80)], 15)
    back = through([(0.68, 0.80), (0.60, 1.02), (0.34, 1.12), (-0.02, 1.05), (-0.36, 0.78), (-0.66, 0.36), (-0.92, -0.10)], 10)
    lips = []
    for part, (prof, low, high_c) in enumerate(((face, 0.0, 1.0), (back, 0.0, 1.0))):
        n = len(prof)
        P = np.empty((n, cols, 3))
        for j in range(cols):
            hang = np.where(prof[:, 1] > 0.6, (prof[:, 1] - 0.6) / 0.4, 0.0) * np.clip(prof[:, 0], 0, 1)
            z = prof[:, 0] - hang * (1 - over[j]) * 0.75
            P[:, j] = np.stack([np.full(n, u[j] * wide) + 0.05 * tall * np.sin(prof[:, 1] * 4 + u[j] * 3 + ph[2]), prof[:, 1] * high[j], z * (0.55 * tall + 0.45 * high[j])], 1)
        v = np.linspace(0, 1, n)
        if part == 0:
            line = (0.5 + 0.5 * np.sin(u[None] * 15 + v[:, None] * 2.4 * np.sign(u[None] + 1e-6) + ph[3])) ** 5
            tint = mix(mix(DEEP, BLUE, v[:, None] * 1.9 + 0 * u[None]), TURQ, (v[:, None] - 0.42) * 1.5 + 0 * u[None])
            tint = mix(tint, lin("c8fbff"), line * (0.25 + 0.55 * v[:, None]))
            lips = P[-1].copy()
            drape(m, P, tint, AGUA, at, np.repeat(v[:, None], cols, 1))
        else:
            tint = mix(mix(TURQ, BLUE, v[:, None] * 2.6 + 0 * u[None]), DEEP, (v[:, None] - 0.30) * 1.5 + 0 * u[None])
            drape(m, P, tint, AGUA, at, np.repeat(1 - v[:, None] * 0.9, cols, 1))
    # A espuma: um colar no lábio, garras a cair dele e a saia do pé.
    balls = []
    for k in range(claws * 2):
        q = -0.94 + 1.88 * k / (claws * 2 - 1)
        i = np.interp(q, u, np.arange(cols))
        at_ = np.array([np.interp(i, np.arange(cols), lips[:, c]) for c in range(3)])
        big = tall * (0.078 + 0.060 * (1 - abs(q)) + rng.uniform(-0.012, 0.02))
        balls.append((at_[0], at_[1] + 0.05 * tall, at_[2] - 0.05 * tall, big))
        if k % 2 == 0:
            for s in range(1, 4):
                balls.append((at_[0] + rng.uniform(-0.03, 0.03) * tall, at_[1] - 0.060 * tall * s ** 1.15, at_[2] + (0.060 - 0.016 * s * s * 0.5) * tall, big * (0.72 - 0.15 * s)))
    for k in range(claws + 4):
        q = -0.95 + 1.9 * k / (claws + 3)
        h = np.interp(q, u, high)
        balls.append((q * wide, 0.0, 0.62 * (0.55 * tall + 0.45 * h) + rng.uniform(-0.03, 0.05) * tall, tall * rng.uniform(0.055, 0.10)))
    x, n, t = foam([(b[0] / tall, b[1] / tall, b[2] / tall, b[3] / tall) for b in balls], faces)
    x = x * tall
    m.put(x, n, t, mix(lin("a9e6f7"), FOAM, 0.35 + 0.65 * np.clip(n[:, 1] * 0.5 + 0.6, 0, 1)), NUVEM, at, extra=np.full(len(x), 0.15))
    for k in range(9):
        q = rng.uniform(-0.75, 0.75)
        p = [np.interp(q, u, lips[:, c]) for c in range(3)]
        ball(m, tall * rng.uniform(0.014, 0.032), FOAM, NUVEM, At((p[0], p[1] + tall * rng.uniform(0.10, 0.34), p[2] + tall * rng.uniform(-0.10, 0.22))).then(at), 6, 4)


def scallop(m, size, out, inn, at=HOME, ribs=11, cup=0.34):
    """Meia concha de vieira: leque de gomos, funda, com a dobradiça na origem e aberta para +Y; o lado de dentro olha para +Z."""
    a = np.linspace(-1.18, 1.18, ribs * 2 + 1)
    r = np.linspace(0.04, 1, 8)
    rib = np.where(np.arange(len(a)) % 2 == 0, 1.0, -1.0)
    edge = 1 + 0.035 * rib - 0.10 * (np.abs(a) / 1.18) ** 3
    P = np.empty((len(r), len(a), 3))
    for i, q in enumerate(r):
        d = q * edge
        P[i] = np.stack([np.sin(a) * d * 0.92, np.cos(a * 0.92) * d, -cup * np.sin(math.pi * min(q * 0.62 + 0.10, 1.0)) * (1 - 0.55 * (np.abs(a) / 1.18) ** 2) + 0.028 * rib * q + cup * 0.32], 1) * size
    band = 0.5 + 0.5 * np.sin(r * 16)
    tint = mix(out, lin("fff0e2"), (0.10 + 0.55 * (rib[None] > 0) * 0.6 + 0.25 * band[:, None]))
    drape(m, P, tint, LACA, at)
    drape(m, P + np.array([0, 0, 0.030 * size]), mix(inn, PEARL, r[:, None] * 0.7 + 0 * a[None]), LACA, at, None, -1.0)
    lathe(m, [(0.0, -0.05), (0.11, -0.03), (0.12, 0.03), (0.0, 0.06)], out, LACA, At((0, 0.02 * size, 0), rot(z=math.pi / 2), size).then(at), 10)


def twig(m, base, way, long_, thick, tint, deep, rng, finish=BACO, sides=6):
    """Um ramo de coral, com outros dentro."""
    way = unit(np.asarray(way, float))
    bend = unit(way + rng.uniform(-0.35, 0.35, 3) + [0, 0.25, 0])
    tip = np.asarray(base) + way * long_ * 0.55 + bend * long_ * 0.45
    tube(m, [base, np.asarray(base) + way * long_ * 0.5, tip], [thick, thick * 0.80, thick * 0.72 if deep else thick * 0.55], tint, finish, HOME, sides, True, 4)
    if deep:
        for k in range(2 if deep > 1 else 3):
            twig(m, np.asarray(base) + (tip - np.asarray(base)) * (0.62 + 0.36 * k), bend + rng.uniform(-0.95, 0.95, 3) * [1, 0.35, 1], long_ * rng.uniform(0.52, 0.72), thick * 0.70, tint * (1 + 0.10 * deep), deep - 1, rng, finish, max(sides - 1, 5))
    else:
        ball(m, thick * 0.78, mix(tint, PEARL, 0.55), finish, At(tip), 6, 4)


def boulder(m, size, tint, at=HOME, seed=1):
    v, n, t = blob([(0, 0, 0, 0.5), (0.34, -0.05, 0.10, 0.34), (-0.32, -0.06, 0.08, 0.36), (0.05, 0.10, -0.24, 0.32), (0.02, -0.08, 0.32, 0.30)], 150, seed)
    m.put(v, n, t, mix(tint * 0.75, tint * 1.25, 0.5 + 0.5 * n[:, 1]), BACO, At(size=size).then(at))


def trident(m, long_=2.0, at=HOME, thick=0.030):
    """O tridente de ouro: haste ao longo de Y, as pontas em cima."""
    lathe(m, [(0.0, 0.0), (thick * 1.7, 0.02), (thick * 1.0, 0.09), (thick, 0.12), (thick, long_ - 0.02), (0.0, long_)], GOLD, METAL, at, 10)
    for y in (0.16, long_ * 0.45, long_ * 0.52, long_ - 0.06):
        lathe(m, [(thick * 0.9, y - 0.022), (thick * 1.65, y - 0.012), (thick * 1.65, y + 0.012), (thick * 0.9, y + 0.022)], GOLD, METAL, at, 10)
    ball(m, thick * 2.3, TURQ, LUZ, At((0, long_ + 0.03, 0)).then(at), 10, 6)
    k = long_ * 0.5
    for s in (-1, 0, 1):
        if s:
            path = through([(0, long_ + 0.02, 0), (s * 0.13 * k, long_ + 0.03 * k, 0), (s * 0.20 * k, long_ + 0.16 * k, 0), (s * 0.17 * k, long_ + 0.36 * k, 0), (s * 0.185 * k, long_ + 0.50 * k, 0)], 9)
        else:
            path = np.array([(0, long_ + 0.02, 0), (0, long_ + 0.30 * k, 0), (0, long_ + 0.52 * k, 0)])
        tube(m, path, [thick * 1.15, thick * 1.05, thick * 0.85], GOLD, METAL, at, 7, True)
        tip = path[-1]
        P = np.array([(-0.075, -0.03), (-0.02, 0.0), (0.0, -0.02), (0.02, 0.0), (0.075, -0.03), (0.0, 0.26)]) * k * (1.0 if s else 1.25)
        prism(m, P, thick * 1.1, GOLD, METAL, At(tip).then(at), thick * 0.3)


def rudder(m, r, at=HOME, thick=0.05, sides=28, tone=None):
    """A roda do leme: aro, oito raios com pegas e cubo. Olha para +Z."""
    tone = GOLD if tone is None else tone
    a = np.linspace(0, TAU, sides + 1)
    for q, w in ((r, thick), (r * 0.52, thick * 0.6)):
        tube(m, np.stack([np.cos(a) * q, np.sin(a) * q, 0 * a], 1), w, tone, METAL, at, 7, False)
    for k in range(8):
        b = TAU * k / 8
        d = np.array([math.cos(b), math.sin(b), 0])
        tube(m, [d * r * 0.10, d * r * 0.6, d * r * 1.02], [thick * 0.5, thick * 0.62, thick * 0.5], tone, METAL, at, 6)
        tube(m, [d * r * 1.05, d * r * 1.22, d * r * 1.40], [thick * 0.45, thick * 0.78, thick * 0.40], WOOD, LACA, at, 6)
    lathe(m, [(0.0, -0.09 * r), (0.20 * r, -0.07 * r), (0.22 * r, 0.05 * r), (0.10 * r, 0.13 * r), (0.0, 0.15 * r)], tone, METAL, At(turn=rot(x=math.pi / 2)).then(at), 14)


def whale(m, at=HOME, fine=1.0):
    """A baleia do rei: um metro de ponta a ponta, focinho para +Z, com coroa de ouro."""
    rows, cols = int(22 * fine), int(18 * fine)
    t = np.linspace(0, 1, rows)
    z = 0.50 - t
    w = np.interp(t, [0, .03, .10, .24, .42, .62, .80, .92, 1], [.02, .075, .118, .150, .152, .108, .052, .026, .018])
    h = np.interp(t, [0, .03, .10, .24, .42, .62, .80, .92, 1], [.02, .060, .100, .138, .142, .104, .056, .034, .020])
    y = np.interp(t, [0, .10, .3, .62, .85, 1], [-.02, -.012, 0, .012, .034, .050])
    a = np.linspace(-math.pi, math.pi, cols + 1)                  # 0 = o dorso
    P = np.stack([np.stack([np.sin(a) * w[i] * (1 + 0.05 * np.cos(a) ** 2), y[i] + np.cos(a) * h[i] * np.where(np.cos(a) < 0, 1.08 if t[i] < .5 else 0.9, 1.0), np.full(cols + 1, z[i])], 1) for i in range(rows)])
    under = np.clip((-np.cos(a) - 0.12) * 2.4, 0, 1)
    ribs = 0.86 + 0.14 * np.sign(np.sin(a * 13))
    tint = np.stack([mix(mix(lin("2f7ff0"), NAVY, np.clip(t[i] * 1.15, 0, 1) * 0.55 + 0 * a), PEARL * ribs[:, None] if t[i] < .56 else PEARL, under * (1.0 if t[i] < .70 else 0.6)) for i in range(rows)])
    drape(m, P, tint, LACA, at)
    lathe(m, [(0.0, 0.0), (0.014, 0.004), (0.010, 0.012), (0.0, 0.014)], NAVY, LACA, At((0, y[4] + h[4] * 0.98, 0.31)).then(at), 8)
    for s in (-1, 1):
        # A linha da boca, o olho, a barbatana e meia cauda.
        q = np.linspace(0, 1, 9)
        mouth = np.stack([s * np.interp(q * 0.26, t, w) * 0.99, np.interp(q * 0.26, t, y) - 0.028 - 0.030 * np.sin(q * 2.8), 0.497 - q * 0.26], 1)
        tube(m, mouth, 0.0042, NAVY, LACA, at, 5)
        ball(m, 0.0135, FOAM, LACA, At((s * 0.126, -0.012, 0.300)).then(at), 8, 5)
        ball(m, 0.0095, NAVY, LACA, At((s * 0.134, -0.012, 0.304)).then(at), 8, 5)
        for path, wid in ((through([(s * .115, -.055, .17), (s * .20, -.11, .11), (s * .27, -.15, .02), (s * .29, -.16, -.06)], 9), [.050, .046, .034, .006]),
                          (through([(0, .050, -.47), (s * .07, .060, -.505), (s * .14, .072, -.545), (s * .20, .085, -.585)], 9), [.040, .056, .040, .004])):
            tube(m, path, wid, mix(lin("2f7ff0"), NAVY, 0.45), LACA, at, 8, True, 9, None, 0.20)
    tube(m, through([(0, .125, -.16), (0, .165, -.215), (0, .175, -.265)], 6), [.030, .018, .003], mix(lin("2f7ff0"), NAVY, 0.55), LACA, at, 7, True, 6, None, 0.35)
    crown = At((0, 0.118, 0.235), rot(x=-0.10)).then(at)
    lathe(m, [(0.050, 0.0), (0.056, 0.004), (0.056, 0.022), (0.050, 0.026)], GOLD, METAL, crown, 14)
    for k in range(5):
        b = TAU * k / 5
        prism(m, np.array([(-0.015, 0), (0.015, 0), (0.0, 0.050)]), 0.008, GOLD, METAL, At((math.sin(b) * 0.053, 0.022, math.cos(b) * 0.053), rot(y=b)).then(crown), 0.002)
        ball(m, 0.008, CORAL, LUZ, At((math.sin(b) * 0.053, 0.074, math.cos(b) * 0.053)).then(crown), 6, 4)


def fish(m, tones, at=HOME, tall=0.30):
    """Um peixe de recife: um metro de ponta a ponta, focinho para +Z."""
    t = np.linspace(0, 1, 11)
    z = 0.46 - t * 0.74
    h = tall * np.sin(math.pi * np.clip(t * 0.93 + 0.03, 0, 1)) ** 0.75
    w = h * 0.36
    a = np.linspace(-math.pi, math.pi, 11)
    P = np.stack([np.stack([np.sin(a) * w[i], np.cos(a) * h[i], np.full(11, z[i])], 1) for i in range(11)])
    bars = (np.sin(t * 15) > 0.25).astype(float)
    tint = np.stack([mix(np.tile(tones[0], (11, 1)), tones[1], np.full(11, bars[i])) for i in range(11)])
    tint = mix(tint, PEARL, np.clip(-np.cos(a) * 0.9 - 0.2, 0, 1)[None] + 0 * t[:, None])
    drape(m, P, tint, LACA, at)
    for q in ([(0.0, 0.05), (0.26, 0.30), (0.20, 0.02), (0.26, -0.30), (0.0, -0.05)],):
        prism(m, q, 0.02, tones[2], LACA, At((0, 0, -0.26), rot(y=math.pi / 2)).then(at))
    prism(m, [(-0.24, 0.0), (0.16, 0.0), (0.10, 0.10), (-0.16, 0.17)], 0.018, tones[2], LACA, At((0, tall * 0.88, 0.06), rot(y=math.pi / 2) @ rot(z=0.0)).then(at))
    for s in (-1, 1):
        ball(m, 0.036, FOAM, LACA, At((s * 0.066, 0.050, 0.315)).then(at), 7, 4)
        ball(m, 0.022, NAVY, LACA, At((s * 0.088, 0.052, 0.325)).then(at), 6, 4)


def sail(m, foot, high, wide, tones, at=HOME, belly=0.22, ribs=7):
    """Uma vela em leque, como as das costas dele: panos entre varas de ouro que saem todas do pé. Enche para +Z."""
    a = np.linspace(-0.62, 0.62, ribs * 2 - 1)
    r = np.linspace(0.10, 1, 7)
    P = np.empty((len(r), len(a), 3))
    for i, q in enumerate(r):
        scoop = 1 - 0.055 * (np.arange(len(a)) % 2)
        P[i] = np.stack([np.sin(a) * q * wide * scoop, foot + np.cos(a * 0.92) * q * high * scoop, belly * math.sin(math.pi * q * 0.62) * (0.55 + 0.45 * (np.arange(len(a)) % 2)) * np.ones(len(a))], 1)
    band = np.zeros((len(r), len(a)))
    band[5:] = 1.0
    tint = mix(np.broadcast_to(tones[0], (len(r), len(a), 3)), tones[1], band)
    tint = mix(tint, tones[2], np.isin(np.arange(len(r)), [3])[:, None] * 0.9 + 0 * a[None])
    drape(m, P, tint, PAPEL, at, None, 1.0)
    drape(m, P - [0, 0, 0.012], tint * 0.92, PAPEL, at, None, -1.0)
    for j in range(0, len(a), 2):
        tube(m, P[:, j] + [0, 0, 0.004], [0.016, 0.013, 0.008], GOLD, METAL, at, 5)
        ball(m, 0.022, GOLD, METAL, At(P[-1, j]).then(at), 6, 4)


def ship(m, at=HOME, fine=1.0):
    """O navio que ele sempre quis: casco azul e ouro, três mastros de velas em leque, tridente na proa. Proa para +Z; a linha de água em Y=0."""
    n = int(23 * fine)
    t = np.linspace(0, 1, n)                                       # popa -> proa
    z = -1.55 + 3.1 * t
    beam = np.interp(t, [0, .06, .22, .5, .76, .90, .97, 1], [.30, .40, .47, .50, .42, .24, .09, .012])
    keel = np.interp(t, [0, .10, .30, .75, .92, 1], [-.12, -.26, -.32, -.30, -.12, .20])
    top = np.interp(t, [0, .14, .30, .34, .60, .80, .84, 1], [.96, .90, .84, .60, .56, .62, .76, .92])
    s = np.array([0, .16, .34, .52, .68, .74, .80, .92, 1.0])       # da quilha à amurada
    out = np.array([0, .52, .84, .98, 1.03, 1.06, 1.04, 1.0, .98])
    up = s ** 1.25
    tones = [NAVY, NAVY, NAVY * 1.4, ROYAL * .8, ROYAL, GOLD, GOLD, ROYAL * 1.1, GOLD]
    for q in (-1, 1):
        P = np.stack([np.stack([q * beam * o, keel + (top - keel) * u_, z], 1) for o, u_ in zip(out, up)])
        N = unit(np.cross(np.gradient(P, axis=1), np.gradient(P, axis=0)) * q + 1e-12)
        for lo, hi, fin in ((0, 5, LACA), (4, 7, METAL), (6, 8, LACA), (7, 9, METAL)):
            tint = np.stack([np.tile(tones[k] * (0.94 + 0.10 * (k % 2)), (n, 1)) for k in range(lo, hi)])
            if fin == METAL:
                tint = np.tile(GOLD, (hi - lo, n, 1))
            sheet(m, P[lo:hi], N[lo:hi], tint, fin, at)
        # As portinholas com os canhões de ouro.
        for k in range(5):
            c = .30 + .108 * k
            zz, b = -1.55 + 3.1 * c, np.interp(c, t, beam)
            y = np.interp(c, t, keel) + (np.interp(c, t, top) - np.interp(c, t, keel)) * 0.50
            here = At((q * b * 1.0, y, zz), rot(y=q * math.pi / 2)).then(at)
            box(m, (0.17, 0.16, 0.05), GOLD, METAL, here, 0.012)
            box(m, (0.12, 0.11, 0.06), INK, LACA, here, 0.01)
            lathe(m, [(0.0, 0.0), (0.040, 0.0), (0.034, 0.14), (0.046, 0.15), (0.046, 0.18), (0.024, 0.18), (0.0, 0.15)], GOLD, METAL, At(turn=rot(x=math.pi / 2)).then(here), 9)
        # A onda de ouro pintada na proa.
        a = np.linspace(0, 1, 16)
        c = .97 - .22 * a
        rr = 0.10 * (1 - a * 0.2)
        P2 = np.stack([q * (np.interp(c, t, beam) * 1.02 + .012), np.interp(c, t, keel) * .35 + np.interp(c, t, top) * .62 + 0.05 * np.sin(a * 14), -1.55 + 3.1 * c], 1)
        tube(m, P2, [.012, .024, .012], GOLD, METAL, at, 5)
    # O convés, a popa com as janelas acesas e a varanda.
    deck = np.stack([np.stack([q * beam * .96, top - .10, z], 1) for q in np.linspace(-1, 1, 5)])
    drape(m, deck, np.tile(lin("b97a45") * np.array([.92, 1.05, .92, 1.05, .92])[:, None, None], (1, n, 1)), BACO, at, None, 1.0 if np.cross(deck[1, 0] - deck[0, 0], deck[0, 1] - deck[0, 0])[1] < 0 else -1.0)
    prism(m, [(-.30, .0), (.30, .0), (.36, .52), (.30, .98), (0, 1.12), (-.30, .98), (-.36, .52)], 0.06, ROYAL, LACA, At((0, -.08, -1.56)).then(at), 0.015)
    for y, w, k in ((.30, .24, 3), (.60, .27, 4)):
        for j in range(k):
            x = (j - (k - 1) / 2) * (2 * w / k)
            box(m, (2 * w / k - .035, .17, .03), lin("ffe08a"), PAPEL, At((x, y, -1.595)).then(at), .01)
        box(m, (2 * w + .14, .035, .07), GOLD, METAL, At((0, y - .12, -1.60)).then(at), .01)
    rudder(m, .13, At((0, .87, -1.62)).then(at), .016, 14)
    for q in (-1, 1):
        lathe(m, [(0, 0), (.035, .01), (.05, .07), (.045, .13), (.02, .16), (0, .19)], lin("ffe9a8"), LUZ, At((q * .30, 1.0, -1.56)).then(at), 8)
        lathe(m, [(.05, .0), (.055, .012), (.0, .02)], GOLD, METAL, At((q * .30, .98, -1.56)).then(at), 8)
    # A proa: gurupés, o tridente e a crista de espuma que a segue.
    tube(m, [(0, .80, 1.42), (0, 1.02, 1.80), (0, 1.20, 2.16)], [.045, .036, .020], WOOD, LACA, at, 7)
    trident(m, .62, At((0, .50, 1.50), rot(x=1.02)).then(at), .026)
    for zz, h, wid, f in ((-.98, 1.75, .74, .92), (.02, 2.45, 1.02, .70), (.98, 1.90, .80, .80)):
        tube(m, [(0, f - .10, zz), (0, f + h * .55, zz), (0, f + h * 1.12, zz)], [.050, .040, .018], WOOD, LACA, at, 8)
        lathe(m, [(.045, 0), (.085, .012), (.085, .05), (.045, .06)], GOLD, METAL, At((0, f + .10, zz)).then(at), 10)
        sail(m, f + .08, h, wid, (PEARL, ROYAL * 1.25, CORAL), At((0, 0, zz + .05)).then(at), .30)
        P = np.stack([np.linspace(0, .46, 7), f + h * 1.10 - .02 * np.arange(7) + .035 * np.sin(np.arange(7) * 1.3), np.full(7, zz)], 1)
        w2 = np.linspace(.085, .012, 7)
        F = np.stack([P + np.c_[0 * w2, w2, 0 * w2], P - np.c_[0 * w2, w2, 0 * w2]])
        m.sway = 0.5
        drape(m, F, CORAL, PAPEL, At((0, 0, zz), rot(y=math.pi / 2)).then(At((0, 0, 0))).then(at) if False else At((0, 0, 0)).then(at))
        m.sway = 0.0
        ball(m, .034, GOLD, METAL, At((0, f + h * 1.14, zz)).then(at), 8, 5)
    # A espuma à volta da linha de água: uma saia que se levanta à proa, onde ele corta o mar.
    c = np.linspace(0, 1, int(28 * fine))
    hull = np.stack([np.interp(c, t, beam), -1.55 + 3.1 * c], 1)
    loop = np.concatenate([hull, hull[::-1] * np.array([-1, 1]), hull[:1]])
    bow = np.concatenate([c, c[::-1], c[:1]])
    d = np.gradient(loop, axis=0)
    way = unit(np.stack([d[:, 1], -d[:, 0]], 1) + 1e-9)
    rise = np.exp(-((bow - 1) / .11) ** 2)
    n = np.arange(len(loop))
    frill = 1 + .22 * np.sin(n * 1.9) + .16 * np.sin(n * 0.83 + 1)
    P = []
    for w, y, up in ((-.03, .10, .17), (.04, .115, .20), (.10, .085, .15), (.16, .03, .05), (.22, -.05, .0)):
        o = loop + way * (w * frill * (1 + 1.1 * rise))[:, None]
        P.append(np.stack([o[:, 0], y * frill + up * rise, o[:, 1]], 1))
    P = np.stack(P)
    k = np.linspace(0, 1, 5)[:, None] ** 2
    drape(m, P, mix(np.broadcast_to(FOAM, P.shape), lin("8fdcf4"), k * .8 + 0 * n[None]), NUVEM, at, np.full(P.shape[:2], .1))

def mar():
    out = []
    # As ondas de pé, três feitios.
    for k, (wide, tall, curl, claws, cols, faces) in enumerate(((1.35, 1.30, 1.0, 11, 27, 720), (1.05, 1.05, 0.85, 9, 23, 600), (1.75, 1.10, 1.15, 13, 31, 820))):
        m = Thing("onda%d" % k, 40 + k)
        wave(m, wide, tall, 41 + k, curl, claws, cols, faces)
        out.append(m.settle(spread=0.55))
    # A ostra de rei: abre-se e a pérola bate com a música.
    m = Thing("ostra0", 50)
    boulder(m, (0.95, 0.36, 0.75), ROCK, At((0, 0.02, 0)), 3)
    scallop(m, 0.86, CORAL, ROSE, At((0, 0.30, -0.24), rot(x=0.30)), 11)
    scallop(m, 0.82, CORAL, ROSE, At((0, 0.26, -0.24), rot(x=-1.24) @ rot(y=math.pi), (1, 1, 1)), 11, 0.26)
    ball(m, 0.215, lin("fff6e2"), LUZ, At((0, 0.47, 0.10)), 18, 11)
    rng = np.random.default_rng(5)
    for q in (-1, 1):
        for k in range(2):
            twig(m, (q * (0.62 + 0.10 * k), 0.02, 0.10 - 0.30 * k), (q * 0.5, 1, 0.1), 0.34 - 0.06 * k, 0.050, (KELP if k else lin("ffb04a")), 1, rng, sides=5)
    tube(m, through([(-0.62, 0.05, 0.42), (-0.3, 0.02, 0.58), (0.1, 0.02, 0.62), (0.5, 0.04, 0.50)], 9), 0.018, GOLD, METAL, HOME, 5)
    out.append(m.settle(spread=0.6))
    # O arco: duas colunas torcidas de ouro e pérola, coral a trepar, a roda do leme ao meio e o tridente no cimo.
    m = Thing("arco0", 51)
    rng = np.random.default_rng(6)
    for q in (-1, 1):
        a = np.linspace(0, TAU, 19)
        y = np.linspace(0.25, 2.85, 22)
        r = 0.165 * (1 + 0.16 * np.cos(3 * (a[None] + q * y[:, None] * 2.1)))
        P = np.stack([np.sin(a)[None] * r + q * 1.42, np.repeat(y[:, None], 19, 1), np.cos(a)[None] * r], 2)
        N = unit(np.stack([np.broadcast_to(np.sin(a), r.shape), np.zeros_like(r), np.broadcast_to(np.cos(a), r.shape)], 2) + 0.45 * np.stack([np.cos(a)[None] * np.sin(3 * (a[None] + q * y[:, None] * 2.1)), 0 * r, -np.sin(a)[None] * np.sin(3 * (a[None] + q * y[:, None] * 2.1))], 2))
        sheet(m, P, N, mix(ROYAL, PEARL, (np.cos(3 * (a[None] + q * y[:, None] * 2.1)) * .5 + .5) ** 0.7), LACA)
        side = At((q * 1.42, 0, 0))
        for yy in (0.24, 2.86):
            lathe(m, [(0.15, yy - 0.07), (0.25, yy - 0.05), (0.25, yy + 0.05), (0.15, yy + 0.07)], GOLD, METAL, side, 16, 0.02)
        boulder(m, (0.80, 0.42, 0.72), ROCK, At((q * 1.46, 0.05, 0)), 4)
        scallop(m, 0.52, CORAL, ROSE, At((q * 1.42, 2.92, 0.02), rot(x=0.05)), 9, 0.25)
        for k in range(4):
            twig(m, (q * 0.15 * (-1) ** k, 0.16 + 0.34 * k, 0.10 - 0.05 * k), (q * 0.6 * (-1) ** k, 0.8, 0.4), 0.46 - 0.05 * k, 0.055, [CORAL, lin("ffb04a"), ROSE, KELP][k], 2 if k < 2 else 1, rng, sides=5)
    s = np.linspace(0, math.pi, 25)
    tube(m, np.stack([np.cos(s) * 1.42, 3.02 + np.sin(s) * 0.62, 0 * s], 1), [0.085, 0.105, 0.120, 0.105, 0.085], GOLD, METAL, HOME, 9)
    b = np.linspace(0, TAU * 7, 57)
    c = np.linspace(0, math.pi, 57)
    for k in range(2):
        tube(m, np.stack([np.cos(c) * (1.42 + 0.115 * np.cos(b + math.pi * k)), 3.02 + np.sin(c) * (0.62 + 0.115 * np.cos(b + math.pi * k)), 0.115 * np.sin(b + math.pi * k)], 1), 0.038, CORAL if k else PEARL, LACA, HOME, 5, True, 57)
    rudder(m, 0.33, At((0, 3.52, 0.06)), 0.045)
    trident(m, 0.62, At((0, 3.86, 0)), 0.045)
    for k in range(9):
        x = -1.12 + 0.28 * k
        yy = 3.02 + 0.62 * math.sqrt(max(1 - (x / 1.42) ** 2, 0)) - 0.14
        for j in range(2 + (k % 2)):
            ball(m, 0.045 - 0.006 * j, PEARL, LUZ if j == 1 + (k % 2) else LACA, At((x, yy - 0.13 * (j + 1), 0)), 7, 5)
        tube(m, [(x, yy, 0), (x, yy - 0.13 * (2 + k % 2), 0)], 0.008, GOLD, METAL, HOME, 4, False)
    out.append(m.settle(spread=0.75))
    # A medusa acesa.
    m = Thing("medusa0", 52)
    th = np.linspace(0, 1, 9)
    prof = np.stack([0.34 * np.sin(th * math.pi * 0.56) ** 0.8, 0.30 * np.cos(th * math.pi * 0.56) + 0.02], 1)[::-1]
    lathe(m, prof, 0, PAPEL, HOME, 18, tints=mix(lin("ff86c8"), lin("b8f4ff"), np.linspace(0, 1, 9)))
    lathe(m, prof[:-1] * [0.93, 0.80], 0, PAPEL, HOME, 14, tints=mix(lin("ffd0ea"), lin("ff9ad0"), np.linspace(0, 1, 8)))
    ball(m, 0.10, lin("fff2c0"), LUZ, At((0, 0.10, 0)), 10, 6)
    m.sway = 1.0
    for k in range(8):
        a = TAU * k / 8
        r0 = 0.30
        path = through([(math.cos(a) * r0, 0.0, math.sin(a) * r0), (math.cos(a + .2) * r0 * .95, -.22, math.sin(a + .2) * r0 * .95), (math.cos(a) * r0 * 1.1, -.46, math.sin(a) * r0 * 1.1), (math.cos(a + .3) * r0 * .9, -.72 - .10 * (k % 2), math.sin(a + .3) * r0 * .9)], 8)
        m.sway = 1.4
        tube(m, path, [0.014, 0.011, 0.004], lin("ffa8d8"), PAPEL, HOME, 4)
    for k in range(4):
        a = TAU * k / 4 + .4
        path = through([(math.cos(a) * .08, .04, math.sin(a) * .08), (math.cos(a) * .13, -.20, math.sin(a) * .13), (math.cos(a + .5) * .07, -.42, math.sin(a + .5) * .07), (math.cos(a) * .10, -.60, math.sin(a) * .10)], 8)
        tube(m, path, [0.040, 0.050, 0.030, 0.006], lin("fff0fa"), PAPEL, HOME, 5)
    m.sway = 0.0
    out.append(m.settle((0, 0, 0), 0.1))
    # A baleia, os peixes e o navio.
    m = Thing("baleia0", 53)
    whale(m, HOME, 1.35)
    out.append(m.settle((0, 0, 0), 0.05))
    for k, tones in enumerate(((lin("ff8a3a"), PEARL, lin("ffd24a")), (lin("2fd4f0"), lin("ffe25a"), ROYAL))):
        m = Thing("peixe%d" % k, 54 + k)
        fish(m, tones, HOME, 0.24 if k else 0.20)
        out.append(m.settle((0, 0, 0), 0.05))
    m = Thing("navio0", 56)
    ship(m)
    out.append(m.settle(spread=0.6))
    # O chão: concha, estrela, coral pequeno e pérola.
    m = Thing("concha0", 57)
    scallop(m, 0.20, lin("ffb48a"), PEARL, At((0, 0.03, -0.08), rot(x=-1.15)), 7, 0.30)
    ball(m, 0.036, lin("fff6e2"), LUZ, At((0, 0.055, 0.13)), 8, 5)
    out.append(m.settle(spread=0.2))
    m = Thing("estrela0", 58)
    for k in range(5):
        a = TAU * k / 5
        tube(m, [(0, 0.03, 0), (math.sin(a) * 0.09, 0.034, math.cos(a) * 0.09), (math.sin(a + .15) * 0.18, 0.016, math.cos(a + .15) * 0.18)], [0.046, 0.038, 0.012], CORAL, BACO, HOME, 7, True, 4, None, 0.6)
        for q in range(3):
            ball(m, 0.009, PEARL, BACO, At((math.sin(a) * (0.045 + 0.045 * q), 0.060 - 0.010 * q, math.cos(a) * (0.045 + 0.045 * q))), 5, 3)
    out.append(m.settle(spread=0.2))
    m = Thing("coral0", 59)
    rng = np.random.default_rng(12)
    boulder(m, (0.34, 0.14, 0.30), ROCK, HOME, 5)
    for k in range(3):
        a = TAU * k / 3
        twig(m, (math.sin(a) * .06, .05, math.cos(a) * .06), (math.sin(a) * .5, 1, math.cos(a) * .5), .24, .030, [CORAL, ROSE, lin("ffb04a")][k], 2, rng, sides=5)
    out.append(m.settle(spread=0.5))
    # As armas do rei: o tridente solto e a tromba de água.
    m = Thing("tridente0", 60)
    trident(m, 2.2)
    out.append(m.settle((0, 1.2, 0), 0.1))
    m = Thing("tromba0", 61)
    a = np.linspace(0, TAU, 33)
    s = np.linspace(0, 0.85, 30)[:, None]           # sobe, abre-se no cimo e cai para fora em dedos de água, como um repuxo
    over = np.clip((s - 0.76) / 0.24, 0, 1)
    y = np.where(s < 0.76, s / 0.76, 1.0 + 0.10 * np.sin(over * math.pi) - 0.20 * over ** 2)
    turn = a[None] - np.minimum(s / 0.76, 1.2) * 7.5
    r = (0.19 + 0.16 * (1 - np.minimum(s / 0.76, 1)) ** 5 + 0.10 * np.minimum(s / 0.76, 1) ** 2.2 + 0.24 * over) * (1 + (0.12 + 0.10 * over) * np.sin(4 * turn) + 0.05 * np.sin(9 * turn + 1))
    P = np.stack([np.sin(a)[None] * r, np.repeat(y, 33, 1) - 0.07 * over * (0.5 + 0.5 * np.sin(4 * turn + 0.6)), np.cos(a)[None] * r], 2)
    line = np.clip((0.5 + 0.5 * np.sin(4 * turn)) ** 2 * 0.80 + over * 0.85, 0, 1)
    drape(m, P, mix(mix(np.broadcast_to(BLUE, P.shape), TURQ, 0.25 + 0.55 * np.minimum(s / 0.76, 1) + 0 * a[None]), FOAM, line), AGUA, HOME, np.repeat(np.clip(y, 0, 1), 33, 1), 1.0)
    rng = np.random.default_rng(4)
    for k in range(22):
        q = (k + rng.uniform(-.3, .3)) * TAU / 22
        h = (0.55, 1.0, 0.70, 0.85)[k % 4] * rng.uniform(0.85, 1.15)
        way = [(0.32, 1.00), (0.40, 1.09), (0.42 + 0.14 * h, 1.12), (0.44 + 0.26 * h, 1.08 - 0.10 * h), (0.46 + 0.33 * h, 1.00 - 0.30 * h)]
        path = np.array([(math.sin(q) * d, y_, math.cos(q) * d) for d, y_ in way])
        e = np.repeat(np.linspace(0, 1, 8)[:, None], 7, 1)
        tube(m, path, [0.058, 0.050, 0.036, 0.024, 0.012], mix(np.broadcast_to(TURQ, (8, 7, 3)), FOAM, np.clip(e * 0.9 + 0.25, 0, 1)), AGUA, HOME, 6, False, 8, np.clip(1 - e, 0, 1))
        ball(m, 0.022, FOAM, NUVEM, At(tuple(path[-1] + (0, -0.05, 0))), 6, 5)
    out.append(m.settle(spread=0.8))
    # A água que se levanta onde alguma coisa bate: uma coroa de bicos, com gotas a soltarem-se deles.
    m = Thing("espuma0", 62)
    rng = np.random.default_rng(9)
    a = np.linspace(0, TAU, 61)
    v = np.linspace(0, 1, 6)[:, None]
    lip = 0.13 + 0.035 * np.sin(11 * a) + 0.02 * np.sin(5 * a + 1)
    r = 0.42 + 0.17 * v ** 1.6 + 0.015 * np.sin(7 * a[None])
    P = np.stack([np.sin(a)[None] * r, lip[None] * v ** 0.8 - 0.02, np.cos(a)[None] * r], 2)
    drape(m, P, mix(np.broadcast_to(TURQ, P.shape), FOAM, np.clip(v * 1.6 - 0.45 + 0 * a[None], 0, 1)), AGUA, HOME, np.repeat(v, 61, 1), 1.0)
    for k in range(24):
        # Um dedo de água: nasce grosso na beira, sobe, dobra para fora e acaba numa gota.
        q = (k + rng.uniform(-.28, .28)) * TAU / 24
        h = (0.20, 0.44, 0.28, 0.34)[k % 4] * rng.uniform(0.85, 1.2)
        fat = 0.036 + 0.05 * h
        way = [(0.52, 0.02), (0.575, 0.12 + 0.30 * h), (0.61 + 0.16 * h, 0.12 + 0.72 * h), (0.64 + 0.48 * h, 0.12 + 0.96 * h), (0.66 + 0.78 * h, 0.12 + 0.98 * h)]
        path = np.array([(math.sin(q) * d, y, math.cos(q) * d) for d, y in way])
        s = np.repeat(np.linspace(0, 1, 8)[:, None], 7, 1)
        tube(m, path, [fat, fat * 0.80, fat * 0.50, fat * 0.30, fat * 0.16], mix(np.broadcast_to(TURQ, (8, 7, 3)), FOAM, np.clip(s * 1.5 - 0.30, 0, 1)), AGUA, HOME, 6, False, 8, s)
        ball(m, fat * 0.40, FOAM, NUVEM, At(tuple(path[-1])), 7, 5)
        if k % 2:
            d = way[-1][0] + rng.uniform(0.04, 0.16)
            ball(m, rng.uniform(0.014, 0.030), FOAM, NUVEM, At((math.sin(q) * d, way[-1][1] + rng.uniform(-0.05, 0.10), math.cos(q) * d)), 6, 5)
    out.append(m.settle(spread=0.8))
    return out


WORLDS = {"ceu": ceu, "mar": mar}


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
