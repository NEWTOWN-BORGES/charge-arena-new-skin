"""O mapa do MATA-MATA, todo em natureza, com as peças do Nature Kit da Kenney (CC0; kenney_parts.py):
pedras e rochedos, árvores, arbustos, flores, cogumelos, troncos e fogueiras, nas cores do jogo.
Pedido depois de jogar: "o covil dos bichos parece prédios" e "não quero carros e prédios,
urbanismos": nada de paredes blindadas, candeeiros, caixotes ou sucata.

A planta é a de brawl_layout.py: 60×60 ladrilhos de 2 m (120×120 m).
- Paredes divisórias: montes de pedras de vários tamanhos (à volta dos covis, a toca de rocha escura
  dos bichos).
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

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Matrix, Vector, noise  # noqa: E402

import brawl_layout as L  # noqa: E402
import kenney_parts as K  # noqa: E402
import siege_islands as si  # noqa: E402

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
PAINTED = ("kenney", "kdeco")   # as peças da Kenney: a cor vem dos vértices (kdeco: miudezas, sem sombra)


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

    def paint(self, group, bm, matrix):
        """Uma peça da Kenney (com a cor nos vértices): junta-se às do mesmo grupo e bocado."""
        self.add(group, bm, matrix)


def solid(c, center, size, yaw=0.0):
    c.solid(si.box_bm(center, size, Matrix.Rotation(yaw, 3, "Y")))


def guard(c, center, size, yaw=0.0):
    c.guard.append(si.box_bm(center, size, Matrix.Rotation(yaw, 3, "Y")))


# ---------------------------------------------------------------- as peças da Kenney (Nature Kit)
# As listas das peças (nomes dos modelos em tools/blender/assets/kenney/nature).
TREES = ["tree_default", "tree_oak", "tree_fat", "tree_simple", "tree_plateau", "tree_cone", "tree_tall",
         "tree_pineRoundA", "tree_pineRoundC", "tree_pineRoundE", "tree_pineTallA_detailed", "tree_pineTallC_detailed"]
FALL_TREES = ["tree_default_fall", "tree_oak_fall", "tree_fat_fall", "tree_plateau_fall"]
BUSHES = ["plant_bushLarge", "plant_bushLarge", "plant_bushLarge", "plant_bushDetailed", "plant_bush"]
FLOWERS = ["flower_redA", "flower_purpleA", "flower_yellowA"]
MUSHROOMS = ["mushroom_red", "mushroom_tan", "mushroom_red", "mushroom_redGroup"]
BIG_STONES = ["stone_largeA", "stone_largeB", "stone_largeC", "stone_largeD", "stone_largeE", "stone_largeF"]
SMALL_STONES = ["stone_smallA", "stone_smallB", "stone_smallC", "stone_smallFlatA", "stone_smallFlatB"]
# Os muros são montes de pedras de vários tamanhos (pedido: "tira os blocos, deixa só as pedras com
# vários tamanhos"): pedregulhos largos, rochas altas com musgo no topo e pedras pequenas ao pé.
BOULDERS = ["stone_largeD", "stone_largeF", "stone_tallE", "stone_tallE", "stone_tallE"]
SPIRES = ["rock_tallC", "rock_tallD", "rock_tallI", "rock_tallJ", "rock_tallE"]
PEBBLES = ["stone_smallA", "stone_smallB", "stone_smallC"]
# As cores da rocha (a parte "dirt" dos rochedos do pack; a "grass" é o musgo por cima):
GREY = {"dirt": "8d9098", "dirtDark": "767980", "_defaultMat": "8d9098", "stone": "8d9098", "stoneDark": "6d7078"}
DEN = {"dirt": "6a5646", "dirtDark": "54443a", "grass": "4a6b3a", "_defaultMat": "6a5646",       # a rocha da toca
       "stone": "6a5646", "stoneDark": "54443a"}
WARM = {"stone": "958f80", "stoneDark": "736d60", "_defaultMat": "958f80", "dirt": "958f80", "dirtDark": "7d786b"}      # a pedra dos fossos


SIMPLE_TREES = ["tree_fat", "tree_simple", "tree_tall", "tree_fat_darkh", "tree_simple_dark", "tree_tall_dark"]


def tree(c, x, y, z, rng, scale, fall=0.1, simple=False):
    """Uma árvore do Nature Kit (carvalhos, pinheiros, bétulas...), de vez em quando de outono.
    `simple`: só as de poucas faces (a fila de trás da mata)."""
    if simple:
        name = rng.choice(["tree_fat_fall", "tree_simple_fall"]) if rng.random() < fall else rng.choice(SIMPLE_TREES)
    else:
        name = rng.choice(FALL_TREES) if rng.random() < fall else rng.choice(TREES)
    K.place(c, name, (x, y, z), rng.uniform(0, math.tau), scale * rng.uniform(0.9, 1.1), tint=rng.randrange(5))


def bush(c, x, y, z, rng, width, height, k, group="kenney"):
    """Um arbusto do Nature Kit no verde dos arbustos do jogo (`k`: LEAVES)."""
    name = rng.choice(BUSHES)
    s = K.fit(name, width=width)
    lo, hi = K.extent(name)
    sy = height / max(hi.y - lo.y, 1e-4)
    K.place(c, name, (x, y, z), rng.uniform(0, math.tau), (s, sy, s), colors={"grass": LEAVES[k][0]}, group=group)


def flower(c, x, y, z, rng, scale):
    K.place(c, rng.choice(FLOWERS), (x, y, z), rng.uniform(0, math.tau), scale, tint=rng.randrange(5), group="kdeco")


def blossom(c, x, y, z, rng, radius=0.17):
    """Uma flor por cima de um arbusto (uma bolinha colorida: vê-se bem de cima e pesa pouco)."""
    K.dot(c, (x, y, z), radius, rng.choice(BLOSSOM))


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
            return "den"
    for o in L.OBJECTIVES:
        if math.hypot(i - o["c"][0], j - o["c"][1]) <= o["r"] + 5.0:
            return "warm"
    return "cliff"


def rock_pile(c, x, z, rng, colors, den=False, leaves=0):
    """Um monte de pedras de vários tamanhos num ladrilho de muro (2×2 m): um pedregulho largo que
    tapa o chão e encosta aos vizinhos; quase sempre uma rocha alta com musgo no topo; às vezes
    pedras pequenas ao pé; e, fora da toca, um arbusto ou erva ao pé. `den`: a toca dos bichos
    (rocha mais alta, cogumelos ao pé)."""
    name = rng.choice(BOULDERS)
    lo, hi = K.extent(name)
    s = rng.uniform(2.3, 2.9) / max(hi.x - lo.x, hi.z - lo.z)
    h = rng.uniform(1.3, 2.2) + (0.3 if den else 0.0)
    K.place(c, name, (x + rng.uniform(-0.2, 0.2), -0.12, z + rng.uniform(-0.2, 0.2)), rng.uniform(0, math.tau),
            (s, h / (hi.y - lo.y), s), tint=rng.randrange(5), colors=colors)
    if den or rng.random() < 0.6:
        name = rng.choice(SPIRES)
        lo, hi = K.extent(name)
        s = rng.uniform(1.2, 1.9) / max(hi.x - lo.x, hi.z - lo.z)
        tall = rng.uniform(2.2, 3.0) + (0.5 if den else 0.0)
        a, r = rng.uniform(0, math.tau), rng.uniform(0.0, 0.5)
        K.place(c, name, (x + math.cos(a) * r, -0.05, z + math.sin(a) * r), rng.uniform(0, math.tau),
                (s, tall / (hi.y - lo.y), s), tint=rng.randrange(5), colors=colors)
    for _ in range(rng.choice((0, 1, 1, 2))):
        a = rng.uniform(0, math.tau)
        K.place(c, rng.choice(PEBBLES), (x + math.cos(a) * 1.1, -0.03, z + math.sin(a) * 1.1), rng.uniform(0, math.tau),
                rng.uniform(2.0, 3.4), colors=colors)
    roll = rng.random()
    a = rng.uniform(0, math.tau)
    bx, bz = x + math.cos(a) * 0.95, z + math.sin(a) * 0.95
    if den:
        if roll < 0.3:
            K.place(c, rng.choice(MUSHROOMS), (bx, -0.02, bz), rng.uniform(0, math.tau), rng.uniform(2.6, 3.4), group="kdeco")
    elif roll < 0.25:
        bush(c, bx, -0.02, bz, rng, rng.uniform(0.9, 1.2), rng.uniform(0.7, 0.95), leaves)
        if rng.random() < 0.4:
            blossom(c, bx, 0.75, bz, rng)
    elif roll < 0.42:
        K.place(c, "grass_leafs", (bx, -0.02, bz), rng.uniform(0, math.tau), rng.uniform(4.0, 5.5), tint=rng.randrange(5), group="kdeco")


def cliff_run(c, run, seed, style):
    """Um muro: um monte de pedras de vários tamanhos em cada ladrilho (sem blocos).
    - "warm": junto aos fossos dos barões, pedra mais quente;
    - "den": à volta dos covis, a toca dos bichos (rocha castanha-escura, mais alta)."""
    rng = random.Random(seed)
    den = style == "den"
    colors = DEN if den else (WARM if style == "warm" else GREY)
    for (i, j) in run:
        x, z = L.world(i, j)
        rock_pile(c, x, z, rng, colors, den, (i + j) % len(LEAVES))


def walls(c, p, camps):
    count = {"cliff": 0, "warm": 0, "den": 0}
    for n, run in enumerate(runs(p, L.WALL)):
        style = wall_style(run, camps)
        count[style] += len(run)
        cliff_run(c, run, 100 + n, style)
        for (i, j) in run:
            x, z = L.world(i, j)
            solid(c, (x, WALL_H * 0.5, z), (2.0, WALL_H + 0.2, 2.0))
    return count


# ---------------------------------------------------------------- arbustos, árvores, decoração
def bushes(c, p):
    """Os arbustos que escondem um robô: arbustos grandes do Nature Kit, num verde mais escuro do
    que a relva (vê-se de cima onde são), com flores por cima."""
    n = 0
    for j in range(L.N):
        for i in range(L.N):
            if p.g[j][i] != L.BUSH:
                continue
            x, z = L.world(i, j)
            rng = random.Random(i * 131 + j)
            k = ((i // 5) + (j // 5)) % len(LEAVES)
            bush(c, x + rng.uniform(-0.2, 0.2), 0.0, z + rng.uniform(-0.2, 0.2), rng, rng.uniform(2.4, 2.8), rng.uniform(1.8, 2.1), k)
            for _ in range(rng.randint(0, 1)):
                a = rng.uniform(0, math.tau)
                rr = rng.uniform(0.3, 0.8)
                blossom(c, x + math.cos(a) * rr, rng.uniform(1.55, 1.9), z + math.sin(a) * rr, rng)
            n += 1
    return n


def border_forest(c):
    """A mata à volta: duas filas de árvores do Nature Kit (a de trás maior) e pedregulhos rente à
    vedação, por fora."""
    rng = random.Random(77)
    n = 0
    for side in range(4):
        t = -HALF - 4.0
        while t < HALF + 4.0:
            for depth, scale, simple in ((HALF + 3.2, 4.6, False), (HALF + 8.2, 5.6, True)):
                d = depth + rng.uniform(-1.0, 1.0)
                u = t + rng.uniform(-1.2, 1.2)
                x, z = [(u, -d), (d, u), (u, d), (-d, u)][side]
                tree(c, x, float(ground_height(x, z)) - 0.1, z, rng, scale, simple=simple)
                n += 1
            t += rng.uniform(4.4, 5.6)
    for _ in range(70):
        side = rng.randrange(4)
        u = rng.uniform(-HALF + 3, HALF - 3)
        d = HALF + rng.uniform(0.6, 1.8)
        x, z = [(u, -d), (d, u), (u, d), (-d, u)][side]
        K.place(c, rng.choice(BIG_STONES), (x, -0.05, z), rng.uniform(0, math.tau), rng.uniform(1.8, 2.8))
        n += 1
    return n


def inner_trees(c, p):
    """Árvores em cima das paredes mais grossas (as massas de 2×2 ou mais), como na mata."""
    n = 0
    rng = random.Random(31)
    for j in range(1, L.N - 1):
        for i in range(1, L.N - 1):
            if all(p.g[j + dj][i + di] == L.WALL for di in (0, 1) for dj in (0, 1)) and (i + j) % 3 == 0:
                x, z = L.world(i + 0.5, j + 0.5)
                tree(c, x, 0.0, z, rng, 3.6, fall=0.15)
                n += 1
    return n


def scatter(c, p, free_test):
    """Erva, flores, cogumelos, pedrinhas e cepos no chão livre (só se veem)."""
    rng = random.Random(9)
    n = 0
    for _ in range(420):
        x, z = rng.uniform(-HALF + 2, HALF - 2), rng.uniform(-HALF + 2, HALF - 2)
        if not free_test(x, z):
            continue
        roll = rng.random()
        yaw = rng.uniform(0, math.tau)
        if roll < 0.42:
            K.place(c, rng.choice(["grass_leafs", "plant_flatShort", "grass_leafs"]), (x, -0.02, z), yaw, rng.uniform(3.5, 5.0),
                    tint=rng.randrange(5), group="kdeco")
        elif roll < 0.62:
            K.place(c, rng.choice(SMALL_STONES), (x, -0.04, z), yaw, rng.uniform(1.8, 3.0), group="kdeco")
        elif roll < 0.82:
            flower(c, x, -0.02, z, rng, rng.uniform(2.8, 3.6))
            for _f in range(rng.randint(1, 2)):
                blossom(c, x + rng.uniform(-0.5, 0.5), rng.uniform(0.2, 0.4), z + rng.uniform(-0.5, 0.5), rng, 0.12)
        elif roll < 0.93:
            K.place(c, rng.choice(MUSHROOMS), (x, -0.02, z), yaw, rng.uniform(2.6, 3.6), group="kdeco")
        else:
            K.place(c, rng.choice(["stump_round", "stump_old", "log"]), (x, -0.02, z), yaw, rng.uniform(2.4, 3.0), group="kdeco")
        n += 1
    return n


def banks(c, p):
    """A água: nenúfares nos lagos, juncos nas margens e pedras no leito do rio."""
    rng = random.Random(13)
    n = 0
    for _ in range(1400):
        x, z = rng.uniform(-HALF + 2, HALF - 2), rng.uniform(-HALF + 2, HALF - 2)
        r = float(L.river_sdf(np.array(x), np.array(z)))
        lk = float(lake_at(x, z))
        yaw = rng.uniform(0, math.tau)
        if lk < -1.4 and rng.random() < 0.5:
            K.place(c, rng.choice(["lily_large", "lily_small"]), (x, LAKE_WATER + 0.01, z), yaw, rng.uniform(3.5, 5.0),
                    tint=rng.randrange(5), group="kdeco")
        elif 0.5 < min(r, lk) < 1.5 and rng.random() < 0.25:
            if p.get(int((x + HALF) / L.TILE), int((z + HALF) / L.TILE)) != L.GROUND:
                continue
            K.place(c, rng.choice(["plant_flatTall", "grass_leafs", "plant_flatTall"]), (x, float(ground_height(x, z)) - 0.02, z), yaw,
                    rng.uniform(3.5, 4.8), tint=rng.randrange(5), group="kdeco")
        elif r < -0.4 and rng.random() < 0.12:
            K.place(c, rng.choice(BIG_STONES), (x, RIVER_BED + 0.02, z), yaw, rng.uniform(1.0, 1.5), group="kdeco")
        else:
            continue
        n += 1
    return n



# ---------------------------------------------------------------- fossos, nascimentos, covis
OBJ_ROLES = {"tita": ("hexseam_tita", "hex_tita", "core_tita"), "arauto": ("hexseam_arauto", "hex_arauto", "core_arauto"),
             "dragao": ("hexseam_dragao", "hex_dragao", "core_dragao")}


def pits(c, props):
    """Cada objetivo num anel de montes de pedras (as mesmas entradas e a mesma colisão), com pedras
    lisas no chão de relva, o núcleo e os anéis na cor do barão, e dois menires de cada lado das
    entradas, com a cor do barão ao pé."""
    for n, o in enumerate(L.OBJECTIVES):
        cx, cz = L.world(*o["c"])
        rng = random.Random(600 + n)
        seam, floor, core = OBJ_ROLES[o["id"]]
        floor_r = (o["r"] + 0.25) * L.TILE
        for _ in range(int(floor_r * 3)):
            a, rr = rng.uniform(0, math.tau), rng.uniform(3.6, floor_r - 0.6)
            K.place(c, rng.choice(["stone_smallFlatA", "stone_smallFlatB", "stone_smallFlatC"]),
                    (cx + math.cos(a) * rr, 0.02, cz + math.sin(a) * rr), rng.uniform(0, math.tau), rng.uniform(2.5, 3.5),
                    colors=WARM, group="kdeco")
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
            rock_pile(c, x, z, rng, WARM, False, k % len(LEAVES))
            solid(c, (x, WALL_H * 0.5, z), (seg, WALL_H + 0.2, 1.1), yaw)
        for d in o["doors"]:
            for s in (-1, 1):
                a = math.radians(d + s * (L.DOOR_HALF + 7.0))
                x, z = cx + math.cos(a) * (ring_r + 0.2), cz + math.sin(a) * (ring_r + 0.2)
                K.place(c, "stone_tallG", (x, 0.0, z), -a, 3.0, colors=WARM)
                disc(c, core, x, z, 0.85, 0.05, 16)
                solid(c, (x, 1.15, z), (1.2, 2.3, 1.2), -a)
        disc(c, core, cx, cz, 1.6, 0.09, 28)
        ring_ribbon(c, core, cx, cz, 3.0, 3.25, 0.08, 40)
        ring_ribbon(c, seam, cx, cz, floor_r - 0.25, floor_r + 0.05, 0.07, 56)


def spawns(c, spots):
    """Cada nascimento num círculo de pedras lisas."""
    for n, (x, z) in enumerate(spots):
        K.place(c, "path_stoneCircle", (x, 0.02, z), n * 0.7, (5.0, 2.0, 5.0), group="kdeco")


def camps(c, props, camp_list):
    """O covil de cada monstrinho, no meio da toca de rocha: o buraco de onde ele sai (a brilhar)
    num anel de pedras, um tronco caído, um pedregulho e um cepo (estes travam), a fogueira de
    pedras e cogumelos à volta."""
    for n, cp in enumerate(camp_list):
        x, z = cp["at"]
        rng = random.Random(40 + n)
        disc(c, "core_lair", x, z, 0.9, 0.06, 18)
        disc(c, "stone_dark", x, z, 1.15, 0.045, 18)
        for k in range(8):
            a = k * math.tau / 8 + rng.uniform(-0.15, 0.15)
            K.place(c, rng.choice(SMALL_STONES), (x + math.cos(a) * 1.3, -0.02, z + math.sin(a) * 1.3), rng.uniform(0, math.tau),
                    rng.uniform(2.0, 2.6), colors=DEN, group="kdeco")
        base = rng.uniform(0, math.tau)
        for k, (name, s) in enumerate((("log_large", 2.2), (rng.choice(BIG_STONES), 2.3), ("stump_oldTall", 3.0))):
            a = base + k * math.tau / 3 + rng.uniform(-0.3, 0.3)
            r = rng.uniform(2.6, 3.4)
            yaw = rng.uniform(0, math.tau)
            centre, size = K.place(c, name, (x + math.cos(a) * r, -0.02, z + math.sin(a) * r), yaw, s,
                                   colors=DEN if name.startswith("stone") else None)
            solid(c, centre, (size.x * 0.9, size.y, size.z * 0.9), yaw)
        a = base + math.tau / 6
        fx, fz = x + math.cos(a) * 3.9, z + math.sin(a) * 3.9
        K.place(c, "campfire_stones", (fx, 0.0, fz), rng.uniform(0, math.tau), 3.0, group="kdeco")
        K.place(c, "campfire_logs", (fx, 0.12, fz), rng.uniform(0, math.tau), 3.0, group="kdeco")
        for k in range(3):
            a = rng.uniform(0, math.tau)
            r = rng.uniform(1.8, 4.2)
            K.place(c, rng.choice(MUSHROOMS), (x + math.cos(a) * r, -0.02, z + math.sin(a) * r), rng.uniform(0, math.tau),
                    rng.uniform(3.0, 4.0), group="kdeco")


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


def vertex_material(name, roughness):
    """Um material que pinta com a cor dos vértices (camada "Color"): o terreno e as peças da Kenney."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    node = nodes.new("ShaderNodeVertexColor")
    node.layer_name = "Color"
    mat.node_tree.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def make_objects(c, terrain_objects):
    col = bpy.data.collections.new("MataMata")
    bpy.context.scene.collection.children.link(col)
    painted = {}
    for (role, k), bm in c.meshes.items():
        me = bpy.data.meshes.new("%s_c%d" % (role, k))
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        bm.to_mesh(me)
        if role in PAINTED:
            if role not in painted:
                painted[role] = vertex_material(role, 0.9)
            me.materials.append(painted[role])
            col.objects.link(bpy.data.objects.new("brawl_%s_c%d" % (role, k), me))
            continue
        me.materials.append(material(role))
        smooth = role.startswith(SMOOTH)
        for poly in me.polygons:
            poly.use_smooth = smooth
        col.objects.link(bpy.data.objects.new("brawl_%s_c%d" % (role, k), me))
    ground_mat = vertex_material("terreno", 0.95)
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


def kit_props(c, p, lay, props):
    """A cobertura da planta em natureza (trava como os caixotes, os barris e os pneus de antes):
    menires e pedregulhos, cepos grandes e troncos caídos; e, ao longo das trilhas, fogueiras de
    pedras e tufos de flores (no lugar dos candeeiros)."""
    rng = random.Random(5)
    for j in range(L.N):
        for i in range(L.N):
            ch = p.g[j][i]
            if ch not in (L.CRATE, L.BARREL, L.TYRE):
                continue
            x, z = L.world(i, j)
            yaw = math.radians(rng.choice([0, 90, 180, 270]) + rng.uniform(-8, 8))
            if ch == L.CRATE:
                name = rng.choice(["stone_tallA", "stone_tallB", "stone_tallC"])
                scale = K.fit(name, width=1.7)
            elif ch == L.BARREL:
                name = rng.choice(["stump_roundDetailed", "stump_squareDetailedWide", "log_stack"])
                s = K.fit(name, width=1.6)
                scale = (s, s * 1.6 if name.startswith("stump") else s * 1.3, s)
            else:
                name = "log_large"
                scale = K.fit(name, width=1.9)
            centre, size = K.place(c, name, (x, -0.02, z), yaw, scale, tint=rng.randrange(5))
            solid(c, centre, (min(size.x, 1.9) * 0.9, max(size.y, 1.0), min(size.z, 1.9) * 0.9), yaw)
    n = 0
    for line in lay["trails"]:
        for k in range(2, len(line) - 1, 5):
            (ax, az), (bx, bz) = line[k], line[k + 1]
            d = Vector((bx - ax, bz - az))
            if d.length < 0.1:
                continue
            side = Vector((-d.y, d.x)).normalized() * 1.7
            x, z = ax + side.x, az + side.y
            i, j = int((x + HALF) / L.TILE), int((z + HALF) / L.TILE)
            if p.get(i, j) != L.GROUND:
                continue
            if n % 3 == 0:
                K.place(c, "campfire_stones", (x, 0.0, z), rng.uniform(0, math.tau), 2.6, group="kdeco")
                K.place(c, "campfire_logs", (x, 0.1, z), rng.uniform(0, math.tau), 2.6, group="kdeco")
            else:
                flower(c, x, -0.02, z, rng, rng.uniform(2.8, 3.6))
                for _f in range(3):
                    blossom(c, x + rng.uniform(-0.6, 0.6), rng.uniform(0.2, 0.4), z + rng.uniform(-0.6, 0.6), rng, 0.12)
                K.place(c, rng.choice(SMALL_STONES), (x, -0.03, z), rng.uniform(0, math.tau), 2.4, group="kdeco")
            n += 1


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
    kit_props(c, p, lay, props)
    ns = scatter(c, p, free_ground(p)) + banks(c, p)
    c.meshes = {k: v for k, v in c.meshes.items() if k[0] != "hazard"}
    make_objects(c, t_objs)
    si.export(OUTPUT)
    write_layout(lay, p)
    write_props(props)
    faces = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH" and not o.name.endswith("-colonly"))
    print("exportado", OUTPUT.name, "| faces", faces, "| paredes", count, "| arbustos", nb, "| árvores e rochas da beira", nt,
          "| decoração", ns, "| peças do kit", len(props))
    heavy = sorted(K.STATS.items(), key=lambda kv: -kv[1][1])[:16]
    print("peças da Kenney: %d faces;" % sum(v[1] for v in K.STATS.values()), "as que mais pesam:", ", ".join("%s ×%d = %d faces" % (k, v[0], v[1]) for k, v in heavy))


if __name__ == "__main__":
    main()
