"""O mapa do MATA-MATA, feito com as peças dos nossos mapas em versão low-poly.

As peças vêm de:
- a natureza da FLORESTA (nature_parts.py): árvores, arbustos, pedregulhos e erva;
- os muros de pedra em ruína das ILHAS (siege_islands.py);
- a parede blindada e o chão hexagonal do ringue (como no anel da FLORESTA).

Os caixotes, os barris, a sucata, os candeeiros e as torres são as peças do kit do jogo: o Godot
põe-nas com as cores do jogo (scripts/brawl/brawl_props.gd, escrito aqui).

A planta é a de brawl_layout.py: 60×60 ladrilhos de 2 m (120×120 m).
- Paredes divisórias (rocha, ruína ou parede blindada).
- Arbustos altos (escondem um robô).
- Lagos fundos (não se entra; os tiros passam por cima).
- O rio raso na diagonal (passa-se a vau), com os três fossos dos objetivos.
- Cinco covis, dez nascimentos, e a mata à volta a fechar o mapa.

    python3 tools/blender/brawl_scrapyard.py

Escreve:
- art/worlds/brawl_scrapyard.glb:
  - as malhas por material e por bocado do mapa (3×3: o telemóvel só desenha o que a câmara vê);
  - o terreno com a cor nos vértices;
  - a colisão "colisao-colonly";
  - a guarda "guarda-colonly" (trava os robôs, não os tiros);
- art/worlds/brawl_scrapyard.json;
- scripts/brawl/brawl_props.gd.

Tudo em metros do Godot, com Y para cima.
"""
import json
import math
import random
import sys
from pathlib import Path

DETAIL = 0.5   # nature_parts lê isto (__main__.DETAIL): as peças em meia definição (low-poly)
sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector, noise  # noqa: E402

import brawl_layout as L  # noqa: E402
import nature_parts as nat  # noqa: E402
import siege_islands as si  # noqa: E402
from mech_parts import T  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "art" / "worlds" / "brawl_scrapyard.glb"
LAYOUT_JSON = ROOT / "art" / "worlds" / "brawl_scrapyard.json"
PROPS_GD = ROOT / "scripts" / "brawl" / "brawl_props.gd"

HALF = L.HALF                 # 60 m: o mapa jogável vai de -60 a 60
PAD = 13.0                    # a mata para lá da vedação
STEP = 1.25                   # a grelha do terreno (m)
CHUNKS = 3                    # bocados por lado (para o telemóvel cortar o que não se vê)
RIVER_BED, RIVER_WATER = -0.45, -0.12
LAKE_BED, LAKE_WATER = -1.5, -0.38
WALL_H = 2.3                  # as paredes tapam um robô (e os tiros)

si.COLORS.update({
    "turf": "5fae4c", "path": "c9a979", "sand": "b9a27a", "water": "3f8fd0", "moss": "4d8a3c",
    "rock": "7d808a", "rock2": "a2a5ad", "dark": "5a4030", "leaf": "3a8f4c", "leaf2": "57ad52", "trim": "7d6741",
    "stone": "b1a998", "stone_dark": "878070", "grass": "6fb55a",
    "armour": "3fc6a6", "armour_trim": "ff7a3c", "cushion": "c8f3e4", "hexfloor": "27467f", "hexseam": "6f93d6",
    "hex_tita": "5a1f2c", "hexseam_tita": "ff6b7d", "hex_arauto": "5e4312", "hexseam_arauto": "ffc24a",
    "hex_dragao": "12464f", "hexseam_dragao": "5ff0ff",
    "core_tita": "ff4d6d", "core_arauto": "ffb020", "core_dragao": "4fe3ff", "core_lair": "9dff5a",
})
GLOW = {"core_tita": 2.4, "core_arauto": 2.4, "core_dragao": 2.4, "core_lair": 1.6}
# As folhas das árvores e dos arbustos à volta do ringue do jogo (as da FLORESTA) e as flores.
# Os arbustos num verde mais escuro e azulado do que a relva (antes eram quase da cor dela e não se
# viam de cima: "o mapa tem muito descampado").
LEAVES = [("2f6b3a", "4f9a55"), ("2a6440", "4a9160"), ("33703a", "56a05a"), ("2d6a46", "4f9668")]
BLOSSOM = ["ff6fa8", "ffd84a", "ffffff", "b58cff", "ff8a3d"]
for _k, (_a, _b) in enumerate(LEAVES):
    si.COLORS["leaf_%d" % _k] = _a
    si.COLORS["leaf2_%d" % _k] = _b
for _k, _c in enumerate(BLOSSOM):
    si.COLORS["blossom_%d" % _k] = _c
SMOOTH = ("leaf", "leaf2", "grass", "blossom")


def _lin(hexcode):
    r, g, b = si.hex_rgb(hexcode)
    return np.array([r ** 2.2, g ** 2.2, b ** 2.2])


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / (e1 - e0), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


# ---------------------------------------------------------------- juntar as peças
def chunk_of(x, z):
    k = int(np.clip((x + HALF) / (2 * HALF) * CHUNKS, 0, CHUNKS - 1))
    m = int(np.clip((z + HALF) / (2 * HALF) * CHUNKS, 0, CHUNKS - 1))
    return m * CHUNKS + k


class Chunks(si.Collector):
    """Junta as peças por papel e pelo bocado do mapa onde ficam."""

    def __init__(self):
        super().__init__()
        self.guard = []

    def add(self, role, bm, matrix):
        bmesh.ops.transform(bm, matrix=matrix, verts=bm.verts)
        if not bm.verts:
            bm.free()
            return
        xs = [v.co.x for v in bm.verts]
        zs = [v.co.z for v in bm.verts]
        key = (role, chunk_of((min(xs) + max(xs)) * 0.5, (min(zs) + max(zs)) * 0.5))
        target = self.meshes.setdefault(key, bmesh.new())
        tmp = bpy.data.meshes.new("tmp")
        bm.to_mesh(tmp)
        target.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
        bm.free()


class Tinted:
    """Passa as folhas na paleta `k` do jogo (e as flores numa das cores das flores)."""

    def __init__(self, target, k, blossom=None):
        self.target = target
        self.k = k
        self.blossom = blossom

    def add(self, role, bm, matrix):
        if role in ("leaf", "leaf2"):
            role = "%s_%d" % (role, self.k)
        elif role == "hazard":
            role = "blossom_%d" % (self.blossom if self.blossom is not None else self.k % len(BLOSSOM))
        self.target.add(role, bm, matrix)


def at(c, x, y, z):
    return si.Bounds(c, Vector((x, y, z)))


def box(c, role, center, size, yaw=0.0):
    c.add(role, si.box_bm(center, size, Matrix.Rotation(yaw, 3, "Y")), Matrix.Identity(4))


def solid(c, center, size, yaw=0.0):
    c.solid(si.box_bm(center, size, Matrix.Rotation(yaw, 3, "Y")))


def guard(c, center, size, yaw=0.0):
    c.guard.append(si.box_bm(center, size, Matrix.Rotation(yaw, 3, "Y")))


# ---------------------------------------------------------------- as peças em low-poly
def low_rock(p, seed, size, height=1.0, top="rock2"):
    """O pedregulho da FLORESTA em low-poly: uma icosfera de 80 faces, partida pelo ruído, com o
    topo gasto num tom mais claro (facetada: lê-se bem de cima)."""
    rng = random.Random(seed)
    off = nat._offset(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1.0)
    sx, sz = rng.uniform(0.9, 1.15), rng.uniform(0.85, 1.1)
    for v in bm.verts:
        n = v.co.normalized()
        rr = 1.0 + 0.2 * noise.noise(n * 1.4 + off) + 0.08 * (1.0 - abs(noise.noise(n * 2.4 + off)))
        v.co = Vector((n.x * sx, n.y * height, n.z * sz)) * size * rr
        if v.co.y < -0.12 * size:
            v.co.y = -0.12 * size
    bm.normal_update()
    cap = bm.copy()
    keep_top = [f.normal.y > 0.62 for f in bm.faces]
    bmesh.ops.delete(cap, geom=[f for f, k in zip(cap.faces, keep_top) if not k], context="FACES")
    bmesh.ops.delete(bm, geom=[f for f, k in zip(bm.faces, keep_top) if k], context="FACES")
    p.add("rock", bm, T(0, 0.12 * size, 0))
    p.add(top, cap, T(0, 0.12 * size, 0))


def low_tree(p, seed, size, kind="broadleaf"):
    """As árvores da FLORESTA em low-poly: tronco de 6 lados e uma copa de poucos tufos."""
    rng = random.Random(seed)
    s = size
    if kind == "broadleaf":
        top = Vector((rng.uniform(-0.08, 0.08) * s, 1.0 * s, rng.uniform(-0.08, 0.08) * s))
        nat.limb(p, "trim", [(0, 0, 0), (0.03 * s, 0.45 * s, 0.0), top], 0.12 * s, 0.07 * s, 6, seed, bark=0.12)
        nat._crown(p, seed + 100, top + Vector((0, 0.6 * s, 0)), (0.95 * s, 0.68 * s, 0.95 * s), 5, 0.55 * s)
    else:
        nat.limb(p, "trim", [(0, 0, 0), (0, 0.35 * s, 0), (0, 0.6 * s, 0)], 0.09 * s, 0.05 * s, 6, seed)
        for k in range(5):
            t = (k + 0.5) / 5.0
            y = 0.45 * s + t * 1.75 * s
            r = (1.0 - t) ** 0.9 * 0.55 * s + 0.12 * s
            nat.blob(p, "leaf" if k % 2 == 0 else "leaf2", (rng.uniform(-0.06, 0.06) * s, y, rng.uniform(-0.06, 0.06) * s),
                     r * 1.15, seed + k * 5, squash=0.72, lobes=0.14, clumps=0.04, detail=2)


def low_bush(p, seed, size, flowers=2):
    """O arbusto da FLORESTA em low-poly: uma massa fofa (que esconde um robô) e umas flores."""
    rng = random.Random(seed)
    nat.blob(p, "leaf", (0, 0.82 * size, 0), 1.08 * size, seed, squash=0.82, lobes=0.2, clumps=0.06, detail=2, flat_base=0.7)
    if rng.random() < 0.6:
        a = rng.uniform(0, math.tau)
        nat.blob(p, "leaf2", (math.cos(a) * 0.45 * size, 1.25 * size, math.sin(a) * 0.45 * size), 0.6 * size, seed + 3,
                 squash=0.85, lobes=0.18, clumps=0.05, detail=2)
    for k in range(flowers):
        a = rng.uniform(0, math.tau)
        rr = rng.uniform(0.35, 0.8) * size
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.09 * size)
        p.add("hazard", bm, T(math.cos(a) * rr, rng.uniform(1.25, 1.6) * size, math.sin(a) * rr))


def grass(c, x, z, seed, size=1.0):
    nat.grass_tuft(at(c, x, 0.0, z), seed, size)


def hex_pad(c, x, z, radius, roles=("hexseam", "hexfloor"), size=0.9, y=0.04):
    """Um bocado do campo do ringue (hexágonos com as juntas claras), como no anel da FLORESTA."""
    w = math.sqrt(3) * size
    reach = int(radius / size) + 2
    for q in range(-reach, reach + 1):
        for r in range(-reach, reach + 1):
            cx = x + w * (q + r * 0.5)
            cz = z + 1.5 * size * r
            if math.hypot(cx - x, cz - z) > radius:
                continue
            for role, k, dy in ((roles[0], 1.0, 0.0), (roles[1], 0.86, 0.012)):
                bm = bmesh.new()
                centre = bm.verts.new((cx, y + dy, cz))
                ring = [bm.verts.new((cx + math.cos(math.pi / 6 + i * math.pi / 3) * size * k, y + dy,
                                      cz + math.sin(math.pi / 6 + i * math.pi / 3) * size * k)) for i in range(6)]
                for i in range(6):
                    bm.faces.new((centre, ring[(i + 1) % 6], ring[i]))
                c.add(role, bm, Matrix.Identity(4))


def ring_ribbon(c, role, x, z, r_in, r_out, y, segments=40):
    bm = bmesh.new()
    angles = [k * math.tau / segments for k in range(segments)]
    inner = [bm.verts.new((x + math.cos(a) * r_in, y, z + math.sin(a) * r_in)) for a in angles]
    outer = [bm.verts.new((x + math.cos(a) * r_out, y, z + math.sin(a) * r_out)) for a in angles]
    for k in range(segments):
        bm.faces.new((inner[k], inner[(k + 1) % segments], outer[(k + 1) % segments], outer[k]))
    c.add(role, bm, Matrix.Identity(4))


def disc(c, role, x, z, radius, y, segments=24):
    bm = bmesh.new()
    centre = bm.verts.new((x, y, z))
    ring = [bm.verts.new((x + math.cos(a) * radius, y, z + math.sin(a) * radius)) for a in (k * math.tau / segments for k in range(segments))]
    for k in range(segments):
        bm.faces.new((centre, ring[(k + 1) % segments], ring[k]))
    c.add(role, bm, Matrix.Identity(4))


# ---------------------------------------------------------------- paredes
def runs(p, ch):
    """As paredes em troços retos: primeiro os da mesma linha, depois os da mesma coluna."""
    tiles = {(i, j) for j in range(L.N) for i in range(L.N) if p.g[j][i] == ch}
    used = set()
    out = []
    for j in range(L.N):
        i = 0
        while i < L.N:
            if (i, j) in tiles:
                k = i
                while (k + 1, j) in tiles:
                    k += 1
                if k > i:
                    out.append([(a, j) for a in range(i, k + 1)])
                    used.update((a, j) for a in range(i, k + 1))
                i = k + 1
            else:
                i += 1
    for i in range(L.N):
        j = 0
        while j < L.N:
            if (i, j) in tiles and (i, j) not in used:
                k = j
                while (i, k + 1) in tiles and (i, k + 1) not in used:
                    k += 1
                out.append([(i, b) for b in range(j, k + 1)])
                used.update((i, b) for b in range(j, k + 1))
                j = k + 1
            else:
                j += 1
    return out


def wall_style(run, camps):
    i, j = run[len(run) // 2]
    for _, (ci, cj) in camps:
        if abs(i - ci) <= 6 and abs(j - cj) <= 5:
            return "arena"
    for o in L.OBJECTIVES:
        if math.hypot(i - o["c"][0], j - o["c"][1]) <= o["r"] + 5.0:
            return "ruin"
    return "rock" if (i * 7 + j * 13) % 10 < 6 else "ruin"


def rock_run(c, run, seed):
    rng = random.Random(seed)
    for (i, j) in run:
        x, z = L.world(i, j)
        for k in range(2):
            ox, oz = rng.uniform(-0.45, 0.45), rng.uniform(-0.45, 0.45)
            low_rock(at(c, x + ox, 0.0, z + oz), seed * 31 + i * 7 + j * 3 + k, rng.uniform(1.0, 1.18), height=rng.uniform(1.05, 1.25))
        if rng.random() < 0.25:
            low_bush(Tinted(at(c, x + rng.uniform(-0.5, 0.5), 1.3, z + rng.uniform(-0.5, 0.5)), (i + j) % len(LEAVES)), seed + i, 0.55, flowers=1)


def ruin_run(c, run, seed):
    """O muro de pedra das ILHAS, em ruína: blocos de alturas diferentes com o remate escuro,
    cascalho caído ao pé e, aqui e ali, hera."""
    rng = random.Random(seed)
    horizontal = len(run) > 1 and run[0][1] == run[1][1]
    yaw = 0.0 if horizontal else math.pi * 0.5
    for (i, j) in run:
        x, z = L.world(i, j)
        h = rng.uniform(WALL_H - 0.25, WALL_H + 0.2)
        box(c, "stone", (x, h * 0.5, z), (2.02, h, 1.5), yaw)
        if rng.random() < 0.82:
            box(c, "stone_dark", (x, h + 0.07, z), (2.1, 0.14, 1.62), yaw)
        else:
            # Um bocado partido em cima.
            box(c, "stone", (x + rng.uniform(-0.4, 0.4), h + 0.25, z), (0.8, 0.5, 1.3), yaw + rng.uniform(-0.2, 0.2))
        for _ in range(rng.randint(1, 3)):
            side = rng.choice([-1, 1])
            off = Matrix.Rotation(yaw, 3, "Y") @ Vector((rng.uniform(-0.8, 0.8), 0, side * rng.uniform(0.95, 1.25)))
            s = rng.uniform(0.25, 0.45)
            box(c, "stone_dark", (x + off.x, s * 0.45, z + off.z), (s, s * 0.9, s * 1.1), rng.uniform(0, 3))
        if rng.random() < 0.22:
            side = rng.choice([-1, 1])
            off = Matrix.Rotation(yaw, 3, "Y") @ Vector((rng.uniform(-0.5, 0.5), 0, side * 0.8))
            nat.blob(Tinted(c, (i + j) % len(LEAVES)), "leaf", (x + off.x, h * 0.6, z + off.z), 0.55, seed + i * 3 + j,
                     squash=1.3, lobes=0.25, clumps=0.08, detail=2)


def arena_run(c, run, seed):
    """A parede blindada do ringue (verde-água, faixas creme, remate laranja), alta: o covil
    dos monstrinhos foi feito com bocados do ringue."""
    horizontal = len(run) > 1 and run[0][1] == run[1][1]
    yaw = 0.0 if horizontal else math.pi * 0.5
    a = Vector(L.world(*run[0]))
    b = Vector(L.world(*run[-1]))
    mid = (a + b) * 0.5
    length = (b - a).length + 2.0
    x, z = mid.x, mid.y
    box(c, "armour", (x, WALL_H * 0.5, z), (length, WALL_H, 1.1), yaw)
    for y in (0.75, 1.55):
        for s in (-1, 1):
            off = Matrix.Rotation(yaw, 3, "Y") @ Vector((0, 0, s * 0.57))
            box(c, "cushion", (x + off.x, y, z + off.z), (length - 0.3, 0.34, 0.06), yaw)
    box(c, "armour_trim", (x, WALL_H + 0.08, z), (length + 0.1, 0.16, 1.22), yaw)
    for k in range(len(run) + 1):
        t = -length * 0.5 + 0.15 + k * (length - 0.3) / max(len(run), 1)
        off = Matrix.Rotation(yaw, 3, "Y") @ Vector((t, 0, 0))
        box(c, "armour_trim", (x + off.x, WALL_H * 0.5, z + off.z), (0.3, WALL_H + 0.06, 1.18), yaw)


def walls(c, p, camps):
    count = {"rock": 0, "ruin": 0, "arena": 0}
    for n, run in enumerate(runs(p, L.WALL)):
        style = wall_style(run, camps)
        count[style] += len(run)
        {"rock": rock_run, "ruin": ruin_run, "arena": arena_run}[style](c, run, 100 + n)
        for (i, j) in run:
            x, z = L.world(i, j)
            solid(c, (x, WALL_H * 0.5, z), (2.0, WALL_H + 0.2, 2.0))
    return count


# ---------------------------------------------------------------- arbustos, árvores, decoração
def bushes(c, p):
    n = 0
    for j in range(L.N):
        for i in range(L.N):
            if p.g[j][i] != L.BUSH:
                continue
            x, z = L.world(i, j)
            rng = random.Random(i * 131 + j)
            k = ((i // 5) + (j // 5)) % len(LEAVES)
            low_bush(Tinted(at(c, x + rng.uniform(-0.2, 0.2), 0.0, z + rng.uniform(-0.2, 0.2)), k, rng.randrange(len(BLOSSOM))),
                     i * 1000 + j, rng.uniform(1.12, 1.26), flowers=rng.randint(1, 3))
            n += 1
    return n


def border_forest(c):
    """A mata à volta: uma fila de árvores rente à vedação e, por trás, outra de árvores maiores."""
    rng = random.Random(77)
    n = 0
    for side in range(4):
        t = -HALF - 4.0
        while t < HALF + 4.0:
            for depth, kind_p in ((HALF + 3.2, 0.5), (HALF + 8.5, 0.35)):
                d = depth + rng.uniform(-1.0, 1.0)
                u = t + rng.uniform(-1.2, 1.2)
                x, z = [(u, -d), (d, u), (u, d), (-d, u)][side]
                kind = "broadleaf" if rng.random() < kind_p + 0.2 else "conifer"
                size = rng.uniform(2.4, 3.2) if depth < HALF + 5 else rng.uniform(3.0, 3.8)
                low_tree(Tinted(at(c, x, float(ground_height(x, z)) - 0.1, z), rng.randrange(len(LEAVES))), 500 + n, size, kind)
                n += 1
            t += rng.uniform(5.0, 6.5)
    # Pedregulhos rente à vedação, por fora (a beira não fica lisa).
    for _ in range(70):
        side = rng.randrange(4)
        u = rng.uniform(-HALF + 3, HALF - 3)
        d = HALF + rng.uniform(0.6, 1.8)
        x, z = [(u, -d), (d, u), (u, d), (-d, u)][side]
        low_rock(at(c, x, 0.0, z), 900 + n, rng.uniform(0.7, 1.2))
        n += 1
    return n


def inner_trees(c, p):
    """Árvores em cima das paredes mais grossas (as massas de 2×2 ou mais), como na mata."""
    n = 0
    for j in range(1, L.N - 1):
        for i in range(1, L.N - 1):
            if all(p.g[j + dj][i + di] == L.WALL for di in (0, 1) for dj in (0, 1)) and (i + j) % 3 == 0:
                x, z = L.world(i + 0.5, j + 0.5)
                low_tree(Tinted(at(c, x, WALL_H - 0.4, z), (i + j) % len(LEAVES)), 700 + n, 1.6, "broadleaf" if n % 2 else "conifer")
                n += 1
    return n


def scatter(c, p, free_test):
    """Erva, flores e pedrinhas no chão livre (só se veem)."""
    rng = random.Random(9)
    n = 0
    for _ in range(900):
        x, z = rng.uniform(-HALF + 2, HALF - 2), rng.uniform(-HALF + 2, HALF - 2)
        if not free_test(x, z):
            continue
        roll = rng.random()
        if roll < 0.55:
            grass(c, x, z, 2000 + n, rng.uniform(1.4, 2.2))
        elif roll < 0.8:
            low_rock(at(c, x, -0.05, z), 3000 + n, rng.uniform(0.18, 0.35))
        else:
            k = rng.randrange(len(BLOSSOM))
            for f in range(3):
                dx, dz = rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3)
                h = rng.uniform(0.3, 0.5)
                box(c, "grass", (x + dx, h * 0.5, z + dz), (0.04, h, 0.04))
                bm = bmesh.new()
                bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.08)
                c.add("blossom_%d" % k, bm, T(x + dx, h, z + dz))
        n += 1
    return n


# ---------------------------------------------------------------- fossos, nascimentos, covis
OBJ_ROLES = {"tita": ("hexseam_tita", "hex_tita", "core_tita"), "arauto": ("hexseam_arauto", "hex_arauto", "core_arauto"),
             "dragao": ("hexseam_dragao", "hex_dragao", "core_dragao")}


def pits(c, props):
    """Cada objetivo num ringue pequeno: o chão de hexágonos (com a cor dele), a parede blindada
    em roda com as entradas, uma torre de luz de cada lado das entradas e o núcleo a brilhar."""
    for o in L.OBJECTIVES:
        cx, cz = L.world(*o["c"])
        seam, floor, core = OBJ_ROLES[o["id"]]
        floor_r = (o["r"] + 0.25) * L.TILE
        hex_pad(c, cx, cz, floor_r, (seam, floor), size=0.95, y=0.03)
        ring_r = (o["r"] + 0.55) * L.TILE
        segments = int(math.tau * ring_r / 2.4)
        for k in range(segments):
            a = k * math.tau / segments
            deg = math.degrees(a)
            if any(abs((deg - d + 180.0) % 360.0 - 180.0) <= L.DOOR_HALF + 4.0 for d in o["doors"]):
                continue
            x, z = cx + math.cos(a) * ring_r, cz + math.sin(a) * ring_r
            yaw = -a + math.pi * 0.5
            seg = math.tau * ring_r / segments + 0.12
            box(c, "armour", (x, WALL_H * 0.5, z), (seg, WALL_H, 1.0), yaw)
            for y in (0.75, 1.55):
                box(c, "cushion", (x - math.cos(a) * 0.52, y, z - math.sin(a) * 0.52), (seg - 0.25, 0.34, 0.06), yaw)
            box(c, "armour_trim", (x, WALL_H + 0.08, z), (seg + 0.05, 0.16, 1.12), yaw)
            solid(c, (x, WALL_H * 0.5, z), (seg, WALL_H + 0.2, 1.1), yaw)
        for d in o["doors"]:
            for s in (-1, 1):
                a = math.radians(d + s * (L.DOOR_HALF + 7.0))
                x, z = cx + math.cos(a) * (ring_r + 0.2), cz + math.sin(a) * (ring_r + 0.2)
                props.append(["arena_pylon", x, 0.0, z, math.degrees(-a) - 90.0, 2.2, "pylon_" + o["id"], True])
        disc(c, core, cx, cz, 1.6, 0.09, 28)
        ring_ribbon(c, core, cx, cz, 3.0, 3.25, 0.08, 40)
        ring_ribbon(c, seam, cx, cz, floor_r - 0.25, floor_r + 0.05, 0.07, 56)


def spawns(c, spots):
    for (x, z) in spots:
        hex_pad(c, x, z, 2.4, ("hexseam", "hexfloor"), size=0.8, y=0.03)


def camps(c, props, camp_list):
    """O covil de cada monstrinho: montes de sucata, barris, um candeeiro e o buraco de onde ele
    sai (a brilhar)."""
    for n, cp in enumerate(camp_list):
        x, z = cp["at"]
        rng = random.Random(40 + n)
        disc(c, "core_lair", x, z, 0.9, 0.06, 18)
        ring_ribbon(c, "stone_dark", x, z, 0.9, 1.25, 0.05, 18)
        for k in range(3):
            a = rng.uniform(0, math.tau)
            r = rng.uniform(2.6, 3.4)
            props.append(["prop_scrap_a" if k % 2 else "prop_scrap_b", x + math.cos(a) * r, 0.0, z + math.sin(a) * r,
                          rng.uniform(0, 360), rng.uniform(1.1, 1.4), "scrap", True])
        a = rng.uniform(0, math.tau)
        props.append(["prop_barrels", x + math.cos(a) * 3.8, 0.0, z + math.sin(a) * 3.8, rng.uniform(0, 360), 1.0, "barrels", True])
        props.append(["env_lamp", x + 2.2, 0.0, z - 2.2, rng.uniform(0, 360), 1.4, "lamp", False])


# ---------------------------------------------------------------- o terreno e a água
LAKE = None   # (grelha, n)


def lake_at(x, z):
    f, n = LAKE
    x = np.asarray(x, dtype=float)
    z = np.asarray(z, dtype=float)
    gx = np.clip((x + HALF) / L.FIELD_STEP, 0, n - 1.001)
    gz = np.clip((z + HALF) / L.FIELD_STEP, 0, n - 1.001)
    x0, z0 = np.floor(gx).astype(int), np.floor(gz).astype(int)
    tx, tz = gx - x0, gz - z0
    v00, v10 = f[z0, x0], f[z0, x0 + 1]
    v01, v11 = f[z0 + 1, x0], f[z0 + 1, x0 + 1]
    inside = (np.abs(x) <= HALF) & (np.abs(z) <= HALF)
    return np.where(inside, (v00 * (1 - tx) + v10 * tx) * (1 - tz) + (v01 * (1 - tx) + v11 * tx) * tz, 50.0)


def ground_height(x, z):
    x = np.asarray(x, dtype=float)
    z = np.asarray(z, dtype=float)
    h = np.zeros_like(x)
    r = L.river_sdf(x, z)
    h = np.minimum(h, RIVER_BED * smoothstep(0.9, -1.3, r))
    lk = lake_at(x, z)
    h = np.minimum(h, LAKE_BED * smoothstep(0.6, -1.5, lk))
    out = np.maximum(np.abs(x), np.abs(z)) - HALF
    return h + np.clip(out, 0.0, None) * 0.1


def trail_distance(x, z, trails):
    d = np.full(x.shape, 1e9)
    for line in trails:
        for (ax, az), (bx, bz) in zip(line, line[1:]):
            vx, vz = bx - ax, bz - az
            ll = vx * vx + vz * vz
            if ll < 1e-6:
                continue
            t = np.clip(((x - ax) * vx + (z - az) * vz) / ll, 0.0, 1.0)
            d = np.minimum(d, np.hypot(x - ax - vx * t, z - az - vz * t))
    return d


def field_from_tiles(p, chars):
    """A distância (m) de cada ponto da grelha fina a um ladrilho de `chars`."""
    n = int(round(2 * HALF / L.FIELD_STEP)) + 1
    xs = -HALF + np.arange(n) * L.FIELD_STEP
    ii = np.clip(((xs + HALF) / L.TILE).astype(int), 0, L.N - 1)
    tiles = np.array([[p.get(i, j) in chars for i in range(L.N)] for j in range(L.N)])
    mask = tiles[ii[:, None], ii[None, :]]
    return L._edt(mask) * L.FIELD_STEP


def sample(field, x, z):
    n = field.shape[0]
    gx = np.clip(np.round((x + HALF) / L.FIELD_STEP).astype(int), 0, n - 1)
    gz = np.clip(np.round((z + HALF) / L.FIELD_STEP).astype(int), 0, n - 1)
    inside = (np.abs(x) <= HALF) & (np.abs(z) <= HALF)
    return np.where(inside, field[gz, gx], 50.0)


def terrain(c, lay, p):
    """O chão com a cor nos vértices: a relva (dois verdes), as trilhas de terra batida, a areia
    à beira da água, o leito do rio e dos lagos, a terra dos covis e a sombra ao pé das paredes e
    dos arbustos. Fica em bocados (3×3) e também é a colisão do chão."""
    span = HALF + PAD
    count = int(round(2 * span / STEP)) + 1
    xs = -span + np.arange(count) * STEP
    X, Z = np.meshgrid(xs, xs)
    H = ground_height(X, Z)
    r = L.river_sdf(X, Z)
    lk = lake_at(X, Z)
    wall_d = sample(field_from_tiles(p, (L.WALL,)), X, Z)
    bush_d = sample(field_from_tiles(p, (L.BUSH,)), X, Z)
    trail_d = trail_distance(X, Z, lay["trails"])
    nz = np.vectorize(lambda a, b: noise.noise(Vector((a * 0.06, b * 0.06, 0.3))))(X, Z)
    nz2 = np.vectorize(lambda a, b: noise.noise(Vector((a * 0.22, b * 0.22, 4.1))))(X, Z)

    def mix(colr, hexcode, t):
        return colr * (1 - t)[..., None] + _lin(hexcode)[None, None, :] * t[..., None]

    t = smoothstep(-0.4, 0.5, nz)
    col = _lin("5fae4c")[None, None, :] * (1 - t)[..., None] + _lin("7cc25a")[None, None, :] * t[..., None]
    col = col * (0.94 + 0.08 * nz2)[..., None]
    # As trilhas de terra batida (com a beira esbatida e a erva a invadir).
    col = mix(col, "c9a979", smoothstep(1.7 + 0.4 * nz2, 0.8, trail_d))
    # A terra dos covis e o chão gasto à volta dos nascimentos.
    for cp in lay["camps"]:
        col = mix(col, "9c7a55", smoothstep(6.0 + 0.8 * nz2, 3.5, np.hypot(X - cp["at"][0], Z - cp["at"][1])))
    for sx, sz in lay["spawns"]:
        col = mix(col, "b8a888", smoothstep(4.2, 2.6, np.hypot(X - sx, Z - sz)))
    # A areia à beira da água, o leito do rio e o fundo dos lagos.
    col = mix(col, "c2ab80", smoothstep(1.9, 0.4, np.minimum(r, lk)))
    col = mix(col, "8a7d5e", smoothstep(0.2, -1.0, r))
    col = mix(col, "3d5a52", smoothstep(0.1, -1.0, lk))
    # A sombra ao pé das paredes e debaixo dos arbustos (oclusão feita à mão).
    shade = 1.0 - 0.4 * smoothstep(1.4, 0.0, wall_d) - 0.32 * smoothstep(0.9, -0.3, bush_d)
    col = col * shade[..., None]
    # Fora da vedação: o chão da mata, mais escuro.
    col = col * (1 - 0.35 * smoothstep(0.0, 3.0, np.maximum(np.abs(X), np.abs(Z)) - HALF))[..., None]
    objects = []
    step = (count - 1) // CHUNKS
    for m in range(CHUNKS):
        for k in range(CHUNKS):
            j0, j1 = m * step, ((m + 1) * step if m < CHUNKS - 1 else count - 1)
            i0, i1 = k * step, ((k + 1) * step if k < CHUNKS - 1 else count - 1)
            vs, cs, faces, index = [], [], [], {}
            for j in range(j0, j1 + 1):
                for i in range(i0, i1 + 1):
                    index[(i, j)] = len(vs)
                    vs.append((float(X[j, i]), float(H[j, i]), float(Z[j, i])))
                    cs.append(tuple(float(v) for v in col[j, i]))
            for j in range(j0, j1):
                for i in range(i0, i1):
                    faces.append((index[(i, j)], index[(i, j + 1)], index[(i + 1, j + 1)], index[(i + 1, j)]))
            objects.append((m * CHUNKS + k, vs, cs, faces))
            # A colisão do chão (a mesma malha).
            bm = bmesh.new()
            bv = [bm.verts.new(v) for v in vs]
            for f in faces:
                bm.faces.new([bv[q] for q in f])
            c.solid(bm)
    return objects


def water(c):
    """A água: o rio raso (passa-se a vau) e os lagos (fundos). Quadrados de 1 m onde há água: a
    beira fica por baixo da margem do terreno, que desenha a linha da água."""
    rng = np.arange(-HALF, HALF, 1.0) + 0.5
    X, Z = np.meshgrid(rng, rng)
    r = L.river_sdf(X, Z)
    lk = lake_at(X, Z)
    for role, mask, y in (("water", r < 0.9, RIVER_WATER), ("lake", lk < 0.7, LAKE_WATER)):
        by_chunk = {}
        for (x, z) in zip(X[mask], Z[mask]):
            by_chunk.setdefault(chunk_of(x, z), []).append((float(x), float(z)))
        for k, group in by_chunk.items():
            bm = bmesh.new()
            for (x, z) in group:
                vs = [bm.verts.new((x - 0.5, y, z - 0.5)), bm.verts.new((x - 0.5, y, z + 0.5)),
                      bm.verts.new((x + 0.5, y, z + 0.5)), bm.verts.new((x + 0.5, y, z - 0.5))]
                bm.faces.new(vs)
            bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.01)
            bmesh.ops.dissolve_limit(bm, angle_limit=0.01, verts=bm.verts, edges=bm.edges)
            target = c.meshes.setdefault((role, k), bmesh.new())
            tmp = bpy.data.meshes.new("tmp")
            bm.to_mesh(tmp)
            target.from_mesh(tmp)
            bpy.data.meshes.remove(tmp)
            bm.free()
    # A guarda dos lagos: trava os robôs à beira (os tiros passam).
    for (x, z) in zip(X[lk < 0.35], Z[lk < 0.35]):
        guard(c, (float(x), 1.0, float(z)), (1.0, 4.0, 1.0))


def fence(c):
    """A vedação do mapa: a guarda e uma parede invisível alta (nem os tiros saem)."""
    for (x, z, sx, sz) in ((0, -HALF + 1.0, 2 * HALF, 1.0), (0, HALF - 1.0, 2 * HALF, 1.0),
                           (-HALF + 1.0, 0, 1.0, 2 * HALF), (HALF - 1.0, 0, 1.0, 2 * HALF)):
        guard(c, (x, 3.0, z), (sx, 8.0, sz))
        solid(c, (x, 3.0, z), (sx, 8.0, sz))


# ---------------------------------------------------------------- objetos, peças do kit, exportar
_MATS = {}


def material(role):
    if role not in _MATS:
        mat = si.material(role)
        bsdf = mat.node_tree.nodes.get("Principled BSDF")
        if role in GLOW:
            rgb = si.hex_rgb(si.COLORS[role])
            bsdf.inputs["Emission Color"].default_value = (rgb[0] ** 2.2, rgb[1] ** 2.2, rgb[2] ** 2.2, 1.0)
            bsdf.inputs["Emission Strength"].default_value = GLOW[role]
        _MATS[role] = mat
    return _MATS[role]


def make_objects(c, terrain_objects):
    col = bpy.data.collections.new("MataMata")
    bpy.context.scene.collection.children.link(col)
    for (role, k), bm in c.meshes.items():
        me = bpy.data.meshes.new("%s_c%d" % (role, k))
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        bm.to_mesh(me)
        me.materials.append(material(role))
        smooth = role.startswith(SMOOTH)
        for poly in me.polygons:
            poly.use_smooth = smooth
        col.objects.link(bpy.data.objects.new("brawl_%s_c%d" % (role, k), me))
    ground_mat = bpy.data.materials.new("terreno")
    ground_mat.use_nodes = True
    nodes = ground_mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    node = nodes.new("ShaderNodeVertexColor")
    node.layer_name = "Color"
    ground_mat.node_tree.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.95
    for k, vs, cs, faces in terrain_objects:
        me = bpy.data.meshes.new("terreno_c%d" % k)
        me.from_pydata(vs, [], faces)
        attr = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        for q, colr in enumerate(cs):
            attr.data[q].color = (colr[0], colr[1], colr[2], 1.0)
        me.color_attributes.active_color = attr
        me.materials.append(ground_mat)
        col.objects.link(bpy.data.objects.new("brawl_terreno_c%d" % k, me))
    for name, parts in (("colisao-colonly", c.collision), ("guarda-colonly", c.guard)):
        merged = bmesh.new()
        for bm in parts:
            tmp = bpy.data.meshes.new("tmp")
            bm.to_mesh(tmp)
            merged.from_mesh(tmp)
            bpy.data.meshes.remove(tmp)
        me = bpy.data.meshes.new(name)
        merged.to_mesh(me)
        obj = bpy.data.objects.new(name, me)
        obj.hide_render = True
        col.objects.link(obj)


def kit_props(p, lay, props):
    """Os caixotes, os barris e a sucata da planta, e candeeiros ao longo das trilhas."""
    rng = random.Random(5)
    keys = {L.CRATE: ("prop_crates", "crates"), L.BARREL: ("prop_barrels", "barrels"), L.TYRE: ("prop_scrap_b", "scrap")}
    for j in range(L.N):
        for i in range(L.N):
            ch = p.g[j][i]
            if ch in keys:
                x, z = L.world(i, j)
                key, paint = keys[ch]
                props.append([key, x, 0.0, z, rng.choice([0, 90, 180, 270]) + rng.uniform(-8, 8), 1.0, paint, True])
    for line in lay["trails"]:
        for k in range(2, len(line) - 1, 5):
            (ax, az), (bx, bz) = line[k], line[k + 1]
            d = Vector((bx - ax, bz - az))
            if d.length < 0.1:
                continue
            side = Vector((-d.y, d.x)).normalized() * 1.7
            x, z = ax + side.x, az + side.y
            i, j = int((x + HALF) / L.TILE), int((z + HALF) / L.TILE)
            if p.get(i, j) == L.GROUND:
                props.append(["env_lamp", x, 0.0, z, rng.uniform(0, 360), 1.3, "lamp", False])


def write_props(props):
    rows = ['\t["%s", %.2f, %.2f, %.2f, %.1f, %.2f, "%s", %s],' % (k, x, y, z, yaw, s, paint, "true" if hard else "false")
            for (k, x, y, z, yaw, s, paint, hard) in props]
    PROPS_GD.write_text("extends RefCounted\n## Gerado por tools/blender/brawl_scrapyard.py: as peças do kit do jogo no mapa do\n"
                        "## MATA-MATA [peça, x, y, z, rumo (graus), escala, pintura, trava (colisão)].\nconst PROPS := [\n"
                        + "\n".join(rows) + "\n]\n", encoding="utf-8")


def write_layout(lay, p):
    data = {
        "half": HALF, "tile": L.TILE,
        "spawns": lay["spawns"], "trails": lay["trails"], "camps": lay["camps"], "objectives": lay["objectives"],
        "bushes": ["".join("B" if p.g[j][i] == L.BUSH else "." for i in range(L.N)) for j in range(L.N)],
    }
    LAYOUT_JSON.write_text(json.dumps(data, ensure_ascii=False, indent=1), encoding="utf-8")


def free_ground(p):
    def test(x, z):
        i, j = int((x + HALF) / L.TILE), int((z + HALF) / L.TILE)
        if p.get(i, j) != L.GROUND:
            return False
        return float(L.river_sdf(np.array(x), np.array(z))) > 1.5 and float(lake_at(x, z)) > 1.5
    return test


def main():
    global LAKE
    si.clear()
    lay = L.layout()
    p = lay["plan"]
    LAKE = L.lake_field(p)
    c = Chunks()
    props = []
    t_objs = terrain(c, lay, p)
    water(c)
    fence(c)
    count = walls(c, p, [(cp["id"], tuple(cp["tile"])) for cp in lay["camps"]])
    nb = bushes(c, p)
    nt = border_forest(c) + inner_trees(c, p)
    pits(c, props)
    spawns(c, [tuple(s) for s in lay["spawns"]])
    camps(c, props, lay["camps"])
    kit_props(p, lay, props)
    ns = scatter(c, p, free_ground(p))
    c.meshes = {k: v for k, v in c.meshes.items() if k[0] != "hazard"}
    make_objects(c, t_objs)
    si.export(OUTPUT)
    write_layout(lay, p)
    write_props(props)
    faces = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH" and not o.name.endswith("-colonly"))
    print("exportado", OUTPUT.name, "| faces", faces, "| paredes", count, "| arbustos", nb, "| árvores e rochas da beira", nt,
          "| decoração", ns, "| peças do kit", len(props))


if __name__ == "__main__":
    main()
