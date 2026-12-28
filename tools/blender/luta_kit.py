"""O estojo de modelar os objetos da LUTA (luta_pecas.py): malhas pintadas como as peças dos robôs, com as arestas vivas, os bordos
gastos e a sombra de contacto cozida. Medidas do jogo: Y para cima, a frente em -Z, metros.
"""
import json
import math
import struct
import sys
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import bit_novo as bn  # noqa: E402
import robot_kit as rk  # noqa: E402
from luta_flora import bezier, unit  # noqa: E402
from mech_kit import at, frame, lathe, mbox, mring, mtube, sub  # noqa: E402

TAU = math.tau
I = Matrix.Identity(4)
NOSE = Matrix(((1, 0, 0, 0), (0, 0, 1, 0), (0, -1, 0, 0), (0, 0, 0, 1)))      # o que voa: o Y de cada peça para a frente do jogo, o Z para cima

# O acabamento, como no sombreador dos robôs (robot_paint.gdshader).
MATE, ESCURO, METAL, TINTA, FERRUGEM, LUZ = 0.45, 0.5, 0.75, 0.25, 0.295, 1.0
EDGE = {MATE: 1.16, ESCURO: 1.55, METAL: 1.14, TINTA: 1.14, FERRUGEM: 1.22, LUZ: 1.0}
# nome: (cor, acabamento, papel). O papel é a cor do próprio robô, trocada no jogo: 1 casca, 2 friso, 3 chassis, 4 metal, 5 luz.
CORES = {
    "shell": ("efe5d4", TINTA, 1), "trim": ("e2792b", TINTA, 2), "dark": ("2a2d33", ESCURO, 3), "metal": ("a9afb6", METAL, 4), "glow": ("ffb347", LUZ, 5),
    "oak1": ("a0693a", MATE), "oak2": ("8f5b33", MATE), "oak3": ("b27a47", MATE), "oak4": ("7f5230", MATE), "grain": ("d3a76b", MATE),
    "iron": ("3d434d", ESCURO), "iron2": ("565d69", ESCURO), "steel": ("8d96a3", METAL), "bright": ("cdd4dc", METAL), "brass": ("e3ab3c", METAL), "copper": ("cf7a48", METAL),
    "gold": ("ffc61a", TINTA), "goldm": ("ffc94a", METAL), "black": ("1b1d22", MATE), "rubber": ("23262b", MATE), "hazard": ("f2c230", TINTA), "label": ("f4f1e8", TINTA),
    "rope1": ("d0ab72", MATE), "rope2": ("b88f58", MATE), "bone": ("efe6d2", TINTA), "cloth": ("2b3558", MATE), "tape": ("e9b44c", MATE), "leather": ("5d3a24", MATE),
    "rust1": ("8a4a2a", FERRUGEM), "rust2": ("a9602f", FERRUGEM), "rust3": ("5e3422", FERRUGEM), "old_blue": ("4f7f98", TINTA), "old_red": ("b9452f", TINTA),
    "old_yellow": ("d79b2b", TINTA), "old_cream": ("d6cbb2", TINTA), "ember": ("ff7a1f", LUZ), "hot": ("ffb347", LUZ), "white_hot": ("ffe7b0", LUZ), "volt": ("7fe6ff", LUZ),
    "violet": ("b79bff", LUZ), "pink": ("ff5cc0", LUZ), "sun": ("ffd84a", LUZ),
    "obs1": ("382a52", METAL), "obs2": ("4b3a6b", METAL),
    "rock1": ("5d5168", MATE), "rock2": ("73677f", MATE), "rock3": ("473d53", MATE), "moon1": ("cbc6d6", MATE), "moon2": ("9d97b0", MATE), "moon3": ("7f7894", MATE),
    "stone1": ("d9cfba", MATE), "stone2": ("c2b7a1", MATE), "stone3": ("a99e89", MATE), "mosaic1": ("2f6f9a", TINTA), "mosaic2": ("e0a63c", TINTA),
    "deck1": ("c58d52", MATE), "deck2": ("b27842", MATE), "deck3": ("d29c60", MATE), "split": ("ecc98e", MATE), "under": ("8c6440", MATE),
}
GRAIN = {"oak": (0.16, (9, 1.6, 9)), "deck": (0.15, (14, 14, 1.3)), "stone": (0.12, (7, 7, 7)), "rock": (0.22, (6, 6, 6)), "moon": (0.10, (9, 9, 9)), "rust": (0.24, (12, 12, 12)),
         "iron": (0.12, (8, 8, 8)), "old": (0.10, (6, 6, 6)), "split": (0.18, (20, 20, 3)), "grain": (0.2, (20, 20, 20)), "rope": (0.14, (30, 30, 30)), "under": (0.15, (8, 8, 8))}

_R = np.random.default_rng(7).random(4096)


def lin(code):
    c = np.array([int(code[i:i + 2], 16) / 255 for i in (0, 2, 4)])
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def noise(P, f=1.0, octaves=2):
    """Ruído de valor, 0..1."""
    P = np.asarray(P, float) * f
    out, amp, total = 0.0, 1.0, 0.0
    for o in range(octaves):
        i = np.floor(P).astype(np.int64)
        u = P - i
        u = u * u * (3 - 2 * u)
        h = lambda x, y, z: _R[((i[..., 0] + x) * 73 + (i[..., 1] + y) * 179 + (i[..., 2] + z) * 283 + o * 911) % 4096]
        x0 = [h(0, y, z) * (1 - u[..., 0]) + h(1, y, z) * u[..., 0] for z in (0, 1) for y in (0, 1)]
        y0 = [x0[2 * z] * (1 - u[..., 1]) + x0[2 * z + 1] * u[..., 1] for z in (0, 1)]
        out = out + amp * (y0[0] * (1 - u[..., 2]) + y0[1] * u[..., 2])
        total += amp
        amp *= 0.5
        P = P * 2.03 + 11.7
    return out / total


def welded(V, F):
    _, first, back = np.unique(np.round(V / 1e-6).astype(np.int64), axis=0, return_index=True, return_inverse=True)
    return V[first], back.ravel()[F]


def quads(rows, cols, wrap=False, closed=False):
    """As faces de uma grelha (linhas, colunas); `wrap` fecha as colunas, `closed` fecha as linhas."""
    i = np.arange(rows * cols).reshape(rows, cols)
    if wrap:
        i = np.c_[i, i[:, :1]]
    if closed:
        i = np.r_[i, i[:1]]
    a, b, c, d = i[:-1, :-1].ravel(), i[:-1, 1:].ravel(), i[1:, 1:].ravel(), i[1:, :-1].ravel()
    return np.concatenate([np.stack([a, b, c], 1), np.stack([a, c, d], 1)])


def split(V, F, times=1):
    """Cada triângulo em quatro."""
    for _ in range(times):
        e = np.sort(np.concatenate([F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]), 1)
        u, back = np.unique(e, axis=0, return_inverse=True)
        back = back.ravel().reshape(3, -1).T + len(V)
        V = np.r_[V, (V[u[:, 0]] + V[u[:, 1]]) / 2]
        a, b, c = F.T
        x, y, z = back.T
        F = np.concatenate([np.stack(t, 1) for t in ((a, x, z), (b, y, x), (c, z, y), (x, y, z))])
    return V, F


class Piece(rk.Part):
    """Uma malha só, pintada. Serve às funções de mech_kit e de bit_novo, que lhe juntam peças com add(papel, bmesh, matriz)."""

    def __init__(self, name, seed=1, size=1.0, sharp=40.0, **alias):
        super().__init__(name)
        self.name, self.size, self.sharp, self.alias = name, size, sharp, alias
        self.dice = np.random.default_rng(seed)
        self.parts, self.count, self.tone, self.fine = [], 0, 1.0, size * 0.022
        self.put = None                    # uma matriz a mais, para montar um conjunto noutro sítio

    def add(self, role, bm, matrix):
        bmesh.ops.triangulate(bm, faces=list(bm.faces))
        bm.verts.index_update()
        V = np.array([v.co[:] for v in bm.verts], float).reshape(-1, 3)
        F = np.array([[v.index for v in f.verts] for f in bm.faces], int).reshape(-1, 3)
        bm.free()
        self.solid(role, V, F, matrix)

    def solid(self, role, V, F, m=None, pick=None, sharp=None, tone=None):
        """Junta faces. `role` pode ser uma lista, e `pick` diz qual é o de cada face."""
        V, F = welded(np.asarray(V, float).reshape(-1, 3), np.asarray(F, int).reshape(-1, 3))
        for w in (m, self.put):
            if w is not None:
                M = np.array(w)
                V = V @ M[:3, :3].T + M[:3, 3]
                if np.linalg.det(M[:3, :3]) < 0:
                    F = F[:, ::-1]
        roles = [role] if isinstance(role, str) else list(role)
        pick = np.zeros(len(F), int) if pick is None else np.asarray(pick, int)
        a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
        fn = np.cross(b - a, c - a)
        area = np.linalg.norm(fn, axis=1)
        good = area > 1e-10
        F, fn, area, pick = F[good], fn[good] / area[good, None], area[good], pick[good]
        a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
        edges = np.stack([b - a, c - b, a - c], 1)
        long_ = np.linalg.norm(edges, axis=2)
        dirs = edges / np.maximum(long_[..., None], 1e-12)
        angle = np.arccos(np.clip(np.stack([-(dirs[:, 0] * dirs[:, 2]).sum(1), -(dirs[:, 1] * dirs[:, 0]).sum(1), -(dirs[:, 2] * dirs[:, 1]).sum(1)], 1), -1, 1))
        # A normal de cada canto: as faces vizinhas que não fazem aresta viva com a dele.
        order = np.argsort(F.ravel(), kind="stable")
        cv, cf = F.ravel()[order], np.repeat(np.arange(len(F)), 3)[order]
        w = (angle * area[:, None]).ravel()[order]
        start = np.r_[0, np.flatnonzero(np.diff(cv)) + 1]
        many = np.diff(np.r_[start, len(cv)])
        mine, first = np.repeat(many, many), np.repeat(start, many)
        i = np.repeat(np.arange(len(cv)), mine)
        j = first[i] + np.arange(len(i)) - np.repeat(np.r_[0, np.cumsum(mine)[:-1]], mine)
        near = (fn[cf[i]] * fn[cf[j]]).sum(1) > math.cos(math.radians(sharp or self.sharp))
        i, j = i[near], j[near]
        n = np.stack([np.bincount(i, fn[cf[j], k] * w[j], len(cv)) for k in range(3)], 1)
        n = unit(n)
        # Os bordos: tiras estreitas que saem para fora ficam mais claras, do uso.
        mid = (a + b + c) / 3
        heavy = np.maximum(np.bincount(cv, w, len(V)), 1e-12)
        centre = np.stack([np.bincount(cv, mid[cf, k] * w, len(V)) for k in range(3)], 1) / heavy[:, None]
        mean = unit(np.stack([np.bincount(cv, fn[cf, k] * w, len(V)) for k in range(3)], 1))
        out = ((V - centre) * mean).sum(1)
        high = area / np.maximum(long_.max(1), 1e-12)
        worn = (high < self.fine) & (out[F].min(1) > 0.10 * high)
        # Um vértice por canto diferente (sítio, normal, tinta).
        paint = pick * 2 + worn
        key = np.c_[cv, np.round(n * 500).astype(np.int64), paint[cf]]
        _, one, back = np.unique(key, axis=0, return_index=True, return_inverse=True)
        tris = np.empty(len(cv), int)
        tris[order] = back.ravel()
        tris = tris.reshape(-1, 3)
        v, n, which, edge = V[cv[one]], n[one], pick[cf[one]], worn[cf[one]]
        rgb, finish, slot = np.empty((len(v), 3)), np.empty(len(v)), np.zeros(len(v))
        shade = np.full(len(v), self.tone if tone is None else tone)
        for k, name in enumerate(roles):
            name = self.alias.get(name, name)
            entry = CORES[name]
            here = which == k
            rgb[here], finish[here], slot[here] = lin(entry[0]), entry[1], entry[2] if len(entry) > 2 else 0
            shade[here & edge] *= EDGE[entry[1]]
            rough = GRAIN.get(name.rstrip("0123456789").split("_")[0])
            if rough:
                shade[here] *= 1 + rough[0] * 2 * (noise(v[here] * rough[1] / self.size + self.dice.random(3) * 9, 1.0) - 0.5)
        self.parts.append((v, n, np.clip(rgb * shade[:, None], 0, 1), finish, slot, shade, tris + self.count))
        self.count += len(v)


# ---- formas

def circle(k, r=1.0, turn=0.0):
    a = np.arange(k) / k * TAU + turn
    return np.stack([np.cos(a), np.sin(a)], 1) * r


def rect(w, h, cut):
    a, b = w / 2, h / 2
    return np.array([(a - cut, -b), (a, -b + cut), (a, b - cut), (a - cut, b), (-a + cut, b), (-a, b - cut), (-a, -b + cut), (-a + cut, -b)], float)


def ring_of(a, b, n, k, turn=0.0):
    """Um anel deitado: retângulo de cantos redondos (n grande) ou elipse (n = 2)."""
    t = np.arange(k) / k * TAU + turn
    c, s = np.cos(t), np.sin(t)
    r = (np.abs(c) ** n + np.abs(s) ** n) ** (-1 / n)
    return np.stack([a * r * c, b * r * s], 1)


def outwards(V, F):
    a, b, c = V[F[:, 0]], V[F[:, 1]], V[F[:, 2]]
    return F if (a * np.cross(b, c)).sum() > 0 else F[:, ::-1]


def loft(p, role, rings, m=None, caps=True, closed=False, pick=None, sharp=None, tone=None):
    """Um sólido por anéis (linhas, pontos, xyz)."""
    R = np.asarray(rings, float)
    rows, cols = R.shape[:2]
    V, F = R.reshape(-1, 3), quads(rows, cols, True, closed)
    kinds = None if pick is None else np.tile(np.asarray(pick)[:rows if closed else rows - 1].repeat(cols), 2)
    if caps and not closed:
        V = np.r_[V, [R[0].mean(0), R[-1].mean(0)]]
        k = np.arange(cols)
        q = np.roll(k, -1)
        F = np.r_[F, np.stack([q, k, np.full(cols, rows * cols)], 1), np.stack([k, q, np.full(cols, rows * cols + 1)], 1) + [(rows - 1) * cols, (rows - 1) * cols, 0]]
        if kinds is not None:
            kinds = np.r_[kinds, np.full(cols, pick[0]), np.full(cols, pick[rows - 2])]
    p.solid(role, V, outwards(V, F), m, kinds, sharp, tone)


def drag(p, role, points, shape, scale=1.0, turn=0.0, closed=False, front=(0.02, 1.0, 0.013), m=None, sharp=None, tone=None):
    """Arrasta o contorno `shape` pelos pontos; `scale` e `turn` (torção) podem mudar ao longo do caminho."""
    P = np.asarray(points, float)
    n = len(P)
    t = unit(np.roll(P, -1, 0) - np.roll(P, 1, 0)) if closed else unit(np.gradient(P, axis=0))
    a = np.empty_like(P)
    side = np.asarray(front, float)
    if np.linalg.norm(np.cross(side, t[0])) < 0.05 * np.linalg.norm(side):
        side = side[[1, 2, 0]]
    for k in range(n):
        side = unit(side - t[k] * side.dot(t[k]))
        a[k] = side
    b = np.cross(t, a)
    turn = np.broadcast_to(np.asarray(turn, float), (n,)).copy()
    if closed:       # o que a moldura rodou numa volta reparte-se pelo caminho todo
        last = unit(a[-1] - t[0] * a[-1].dot(t[0]))
        turn -= math.atan2(last.dot(b[0]), last.dot(a[0])) * np.arange(n) / n
    s = np.asarray(scale, float)
    s = np.broadcast_to(s[:, None] if s.ndim == 1 else s, (n, 2)) if s.ndim else np.full((n, 2), float(s))
    c, z = np.cos(turn)[:, None], np.sin(turn)[:, None]
    x, y = shape[:, 0] * s[:, :1], shape[:, 1] * s[:, 1:]
    rings = P[:, None] + a[:, None] * (x * c - y * z)[..., None] + b[:, None] * (x * z + y * c)[..., None]
    loft(p, role, rings, m, not closed, closed, None, sharp, tone)


def curve(points, n):
    return bezier(points, n)


def rope(p, points, r, roles=("rope1", "rope2", "rope1"), sides=5, pitch=7.0, m=None):
    """Corda de três cordões torcidos."""
    P = np.asarray(points, float)
    long_ = np.r_[0, np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))]
    t = unit(np.gradient(P, axis=0))
    side, A = np.array([0.02, 1.0, 0.013]), np.empty_like(P)
    for k in range(len(P)):
        side = unit(side - t[k] * side.dot(t[k]))
        A[k] = side
    B = np.cross(t, A)
    for k, role in enumerate(roles):
        w = (long_ / (pitch * r) + k / len(roles)) * TAU
        drag(p, role, P + (A * np.cos(w)[:, None] + B * np.sin(w)[:, None]) * r * 0.50, circle(sides, r * 0.60), m=m, sharp=80)


def rivet(p, role, pos, n, r, sides=8):
    lathe(p, role, frame(pos, n), [(r, -r * 0.15), (r * 0.94, r * 0.25), (r * 0.62, r * 0.52), (0.0, r * 0.62)], sides)


def nut(p, role, pos, n, r, stud="bright"):
    """Porca sextavada com a ponta do parafuso."""
    f = frame(pos, n)
    mtube(p, role, sub(f, 0, r * 0.28, 0), r, r * 0.56, 6, bevel=r * 0.09)
    mtube(p, stud, sub(f, 0, r * 0.66, 0), r * 0.48, r * 0.34, 8, bevel=r * 0.08)


def blob(p, role, centre, half, turn=(0, 0, 0), detail=14):
    p.ball(role, centre, tuple(2 * h for h in half), turn, detail)


def ball_mesh(level):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=level, radius=1.0)
    V = np.array([v.co[:] for v in bm.verts], float)
    F = np.array([[v.index for v in f.verts] for f in bm.faces], int)
    bm.free()
    return unit(V), F


def cells(seeds):
    """Os gomos de uma esfera à volta de cada semente (Voronoi): para cada uma, os cantos por ordem."""
    bm = bmesh.new()
    for q in seeds:
        bm.verts.new(Vector(q))
    bmesh.ops.convex_hull(bm, input=list(bm.verts))
    bmesh.ops.triangulate(bm, faces=list(bm.faces))
    bm.verts.index_update()
    out = []
    bm.faces.index_update()
    corner = []
    for f in bm.faces:
        a, b, c = (np.array(v.co) for v in f.verts)
        n = unit(np.cross(b - a, c - a))
        corner.append(n if n.dot(a) > 0 else -n)
    for v in bm.verts:
        q = np.array([corner[f.index] for f in v.link_faces])
        z = unit(np.array(v.co))
        x = unit(np.cross(z, [0.31, 0.17, 0.93]))
        y = np.cross(z, x)
        out.append((z, q[np.argsort(np.arctan2(q @ y, q @ x))]))
    bm.free()
    return out


def prism(p, role, m, poly, depth, cut=0.0, sharp=None):
    bn.prism(p, role, m, [tuple(q) for q in poly], depth, cut)


def crag(p, role, centre, size, squash=(1, 0.75, 1), cuts=12, level=3):
    """Uma pedra: bola cortada por planos, com as arestas quebradas."""
    V, F = ball_mesh(level)
    planes = unit(p.dice.normal(size=(cuts, 3)))
    away = p.dice.uniform(0.60, 0.98, cuts)
    dot = V @ planes.T
    r = np.minimum(np.where(dot > 0.05, away / np.maximum(dot, 0.05), 9).min(1), 1.18)
    V = V * r[:, None] * np.asarray(squash) * size
    a = p.dice.uniform(0, TAU, 3)
    M = Matrix.Translation(centre) @ Matrix.Rotation(a[0], 4, "Y") @ Matrix.Rotation(a[1] * 0.12, 4, "X")
    p.solid(role, V, F, M, sharp=24)


# ---- a luz e o ficheiro

def bake(pieces, samples=64, reach=0.24):
    """A sombra de contacto, cozida nos vértices pelo Cycles."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.world = bpy.data.worlds.new("World")
    for p in pieces:
        scene.world.light_settings.distance = reach * p.size
        v, tris = np.concatenate([q[0] for q in p.parts]), np.concatenate([q[6] for q in p.parts])
        me = bpy.data.meshes.new(p.name)
        me.from_pydata(v[:, [0, 2, 1]] * [1, -1, 1], [], tris.tolist())
        me.update()
        o = bpy.data.objects.new(p.name, me)
        bpy.context.collection.objects.link(o)
        me.color_attributes.active_color = me.color_attributes.new("ao", "FLOAT_COLOR", "POINT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.bake(type="AO", target="VERTEX_COLORS")
        ao = np.empty(len(v) * 4, np.float32)
        me.color_attributes["ao"].data.foreach_get("color", ao)
        p.ao = np.clip(ao[0::4], 0, 1)
        bpy.data.objects.remove(o)


def write(pieces, path, maker):
    blob_, views, accessors, meshes, nodes = bytearray(), [], [], [], []

    def put(data, kind, code, target, norm=False, bounds=False):
        while len(blob_) % 4:
            blob_.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob_), "byteLength": data.nbytes, "target": target})
        blob_.extend(data.tobytes())
        a = {"bufferView": len(views) - 1, "componentType": code, "count": len(data), "type": kind}
        if norm:
            a["normalized"] = True
        if bounds:
            a["min"], a["max"] = data.min(0).tolist(), data.max(0).tolist()
        accessors.append(a)
        return len(accessors) - 1
    f = lambda x: np.ascontiguousarray(x, np.float32)
    for p in pieces:
        v, n, rgb, finish, slot, shade, tris = (np.concatenate([q[k] for q in p.parts]) for k in range(7))
        ao = getattr(p, "ao", np.ones(len(v)))
        where = {"POSITION": put(f(v), "VEC3", 5126, 34962, bounds=True), "NORMAL": put(f(n), "VEC3", 5126, 34962), "TEXCOORD_0": put(f(np.c_[slot, shade]), "VEC2", 5126, 34962),
                 "TEXCOORD_1": put(f(np.c_[ao, np.ones(len(v))]), "VEC2", 5126, 34962), "COLOR_0": put((np.c_[rgb, finish] * 65535 + 0.5).astype(np.uint16), "VEC4", 5123, 34962, True)}
        meshes.append({"name": p.name, "primitives": [{"attributes": where, "indices": put(tris.astype(np.uint32).ravel(), "SCALAR", 5125, 34963), "material": 0}]})
        nodes.append({"name": p.name, "mesh": len(meshes) - 1})
        print(f"{p.name:16s} {len(v):6d} vértices {len(tris):6d} triângulos")
    while len(blob_) % 4:
        blob_.append(0)
    doc = {"asset": {"version": "2.0", "generator": maker}, "scene": 0, "scenes": [{"nodes": list(range(len(nodes)))}], "nodes": nodes, "meshes": meshes, "accessors": accessors,
           "bufferViews": views, "buffers": [{"byteLength": len(blob_)}], "materials": [{"name": "peca"}]}
    text = json.dumps(doc, separators=(",", ":")).encode()
    text += b" " * (-len(text) % 4)
    path.write_bytes(struct.pack("<III", 0x46546C67, 2, 28 + len(text) + len(blob_)) + struct.pack("<II", len(text), 0x4E4F534A) + text + struct.pack("<II", len(blob_), 0x004E4942) + bytes(blob_))
    print(path, path.stat().st_size // 1024, "KB")
