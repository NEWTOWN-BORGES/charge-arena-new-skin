"""Mapa FLORESTA do Castle Siege: uma mata em chão firme, em escala real (1 unidade = 1 metro,
Y para cima, como no Godot), com as mesmas peças da natureza do jogo (nature_parts.py: árvores
largas, pinheiros, arbustos, pedregulhos e troncos, ao estilo do diorama do jardim).

    python3 tools/blender/siege_forest.py

Escreve art/worlds/siege_floresta.glb (as malhas por material e, à parte, a colisão e a guarda
das bordas em objetos "-colonly"). As peças de construção (pontes, muros, ruínas, caixotes, a
cobertura afastada dos caminhos) vêm do mapa ILHAS (siege_islands.py).

O mapa (azul em -X, vermelho em +X, tudo espelhado): cada castelo numa clareira plana; três
trilhos de terra até ao rio do meio — o de cima sobe uma colina, o do meio vai direito, o de
baixo desce a um vale — com atalhos entre eles; o rio (raso, passa-se a vau) tem uma ponte em
cada trilho. Entre os trilhos a mata é cerrada (não se vê ao longe: as equipas encontram-se
nos trilhos e nas pontes); ao lado dos trilhos há pedregulhos, troncos caídos e ruínas para
se esconder. As bordas sobem em encosta e têm uma guarda invisível.
"""
import math
import random
import sys
from pathlib import Path

DETAIL = 0.5   # nature_parts lê isto (__main__.DETAIL): árvores e pedras mais leves para o telemóvel
sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector, noise  # noqa: E402

import nature_parts as nat  # noqa: E402
import siege_islands as si  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "art" / "worlds" / "siege_floresta.glb"
HALF_X, HALF_Z = 84.0, 46.0       # o terreno (a parte jogável vai até ±78 × ±40)
PLAY_X, PLAY_Z = 78.0, 40.0
CASTLE_X = 62.0
CLEARING = 17.0                   # raio da clareira plana de cada castelo
RIVER = 4.0                       # o leito do rio: |x| < 4 (depois a margem sobe até 7)
BED = -1.3
WATER = -0.55
BANK = 0.3                        # a altura das margens nas pontes
STEP = 1.5                        # a grelha do terreno (m)

si.COLORS.update({
    "turf": "5fae4c", "path": "c9a979", "sand": "b9a27a", "water": "3f8fd0", "moss": "4d8a3c",
    "rock": "7d808a", "rock2": "5f636e", "dark": "5a4030", "leaf": "3a8f4c", "leaf2": "57ad52",
    "trim": "7d6741",   # a casca das árvores (a do jogo)
})
# As cores das folhas e das flores das árvores e arbustos à volta do ringue do jogo (arena_life.gd).
LEAVES = [("5f8f3e", "8ab25e"), ("4f7f3a", "7fa656"), ("6b8f35", "9ab65a"), ("587a34", "86a24e")]
BLOSSOM = ["ff6fa8", "ffd84a", "ffffff", "b58cff", "ff8a3d"]
for _k, (_a, _b) in enumerate(LEAVES):
    si.COLORS["leaf_%d" % _k] = _a
    si.COLORS["leaf2_%d" % _k] = _b
for _k, _c in enumerate(BLOSSOM):
    si.COLORS["blossom_%d" % _k] = _c
si.COLORS["stem"] = "4f8a36"
# As cores do ringue do Posto Terrestre (arena_theme.gd: terra): as paredes blindadas e o campo.
si.COLORS.update({"armour": "3fc6a6", "armour_trim": "ff7a3c", "cushion": "c8f3e4", "hexfloor": "27467f", "hexseam": "6f93d6"})


class Tinted:
    """Passa as peças ao mapa com as folhas (e as flores) na paleta `k` do jogo."""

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

    def solid(self, bm):
        self.target.solid(bm)

# Os trilhos do lado azul [x, z]; o vermelho é o espelho em X.
LANES = [
    [(-49, -6), (-41, -18), (-27, -27), (-13, -25), (0, -22)],   # cima: sobe a colina
    [(-47, 0), (-34, 2), (-21, -2), (-8, 0), (0, 0)],             # meio: direito ao rio
    [(-49, 6), (-41, 19), (-28, 29), (-13, 27), (0, 25)],         # baixo: desce ao vale
]
LINKS = [
    [(-34, 2), (-32, -12), (-27, -27)],                           # atalhos (bifurcações)
    [(-34, 2), (-32, 15), (-28, 29)],
    [(-13, -25), (-11, -12), (-8, 0)],
    [(-13, 27), (-11, 13), (-8, 0)],
]


def mirrored(lines):
    return lines + [[(-x, z) for x, z in line] for line in lines]


PATHS = mirrored(LANES + LINKS)
SEGMENTS = [(Vector(a), Vector(b)) for line in PATHS for a, b in zip(line, line[1:])]


def smooth(e0, e1, x):
    t = max(0.0, min(1.0, (x - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def bump(x, z, cx, cz, r):
    d = math.hypot(x - cx, z - cz) / r
    return max(0.0, 1.0 - d * d) ** 2


def path_distance(x, z):
    q = Vector((x, z))
    best = 1e9
    for a, b in SEGMENTS:
        u = b - a
        t = max(0.0, min(1.0, (q - a).dot(u) / u.length_squared))
        best = min(best, (q - (a + u * t)).length)
    return best


def broad(x, z):
    """O relevo largo (colinas e vales) — o que os trilhos seguem."""
    ax = abs(x)
    h = 3.4 * bump(ax, z, 27, -27, 15)        # a colina do trilho de cima
    h -= 1.6 * bump(ax, z, 28, 29, 13)        # o vale do trilho de baixo
    h += 2.6 * bump(ax, z, 22, -12, 9)        # lombas entre os trilhos (tapam a vista)
    h += 2.6 * bump(ax, z, 22, 13, 9)
    h += 1.8 * bump(ax, z, 46, -24, 12) + 1.8 * bump(ax, z, 46, 25, 12)
    h += 7.0 * smooth(PLAY_Z - 4, HALF_Z, abs(z)) + 7.0 * smooth(PLAY_X - 4, HALF_X, ax)   # as bordas sobem
    return h


def height(x, z):
    ax = abs(x)
    fine = 1.1 * noise.fractal(Vector((x * 0.06, z * 0.06, 3.7)), 0.5, 2.0, 3)
    h = broad(x, z) + fine * smooth(2.5, 7.0, path_distance(x, z))   # nos trilhos, só o relevo largo
    h *= smooth(CLEARING, CLEARING + 8.0, math.hypot(ax - CASTLE_X, z))   # clareira do castelo: plana
    # O rio: as margens descem a BANK e o leito a BED.
    h = BANK + (h - BANK) * smooth(7.0, 13.0, ax)
    if ax < 7.0:
        h = BED + (BANK - BED) * smooth(RIVER, 7.0, ax)
    return h


# ---------------------------------------------------------------- terreno

TERRAIN = {}   # a malha do terreno (pontos, faces, cores) — um só objeto com cor por vértice


def _mix(a, b, t):
    return tuple(a[k] + (b[k] - a[k]) * t for k in range(3))


def _lin(hexcode):
    return tuple(v ** 2.2 for v in si.hex_rgb(hexcode))


def terrain(c, guard):
    """O chão: uma só malha com a cor em cada vértice (relva, terra dos trilhos, areia do rio,
    rocha nas encostas, musgo no alto), com passagens suaves; a colisão é a mesma malha."""
    nx = int(HALF_X * 2 / STEP) + 1
    nz = int(HALF_Z * 2 / STEP) + 1
    xs = [-HALF_X + i * STEP for i in range(nx)]
    zs = [-HALF_Z + j * STEP for j in range(nz)]
    hs = [[height(x, z) for x in xs] for z in zs]
    # As cores do Posto Terrestre do jogo: relva lima, terra clara, arenito nas encostas.
    grass, grass2 = _lin("78cb4e"), _lin("86d65a")
    dirt, sand, rock, moss = _lin("e2bd7c"), _lin("d9c08e"), _lin("eaa566"), _lin("6fb848")
    verts, cols = [], []
    for j in range(nz):
        for i in range(nx):
            x, z, y = xs[i], zs[j], hs[j][i]
            n = 0.5 + 0.5 * noise.noise(Vector((x * 0.11, z * 0.11, 1.7)))
            col = _mix(grass, grass2, n)
            if y > 4.0:
                col = _mix(col, moss, smooth(4.0, 6.0, y))
            gx = (hs[j][min(i + 1, nx - 1)] - hs[j][max(i - 1, 0)]) / (2 * STEP)
            gz = (hs[min(j + 1, nz - 1)][i] - hs[max(j - 1, 0)][i]) / (2 * STEP)
            col = _mix(col, rock, smooth(0.55, 0.95, math.hypot(gx, gz)))
            col = _mix(col, dirt, 1.0 - smooth(1.6, 3.0, path_distance(x, z)))
            col = _mix(col, _mix(dirt, grass, 0.35), 1.0 - smooth(CLEARING - 6.0, CLEARING - 1.0, math.hypot(abs(x) - CASTLE_X, z)))
            col = _mix(col, sand, 1.0 - smooth(5.2, 7.0, abs(x)))
            verts.append((x, y, z))
            cols.append(col)
    faces = []
    col = bmesh.new()
    bv = [col.verts.new(v) for v in verts]
    for j in range(nz - 1):
        for i in range(nx - 1):
            a, b, cc, d = j * nx + i, j * nx + i + 1, (j + 1) * nx + i + 1, (j + 1) * nx + i
            faces.append((a, d, cc, b))   # normal para cima (Y)
            col.faces.new((bv[a], bv[d], bv[cc], bv[b]))
    TERRAIN.update({"verts": verts, "faces": faces, "cols": cols})
    c.solid(col)
    # A água do rio (só se vê: passa-se a vau).
    bm = bmesh.new()
    v = [bm.verts.new(p) for p in ((-5.6, WATER, -HALF_Z), (-5.6, WATER, HALF_Z), (5.6, WATER, HALF_Z), (5.6, WATER, -HALF_Z))]
    bm.faces.new(v)
    c.add("water", bm, Matrix.Identity(4))
    # A guarda das bordas (trava os robôs, não os tiros).
    for (a, b) in [((-PLAY_X, -PLAY_Z), (PLAY_X, -PLAY_Z)), ((PLAY_X, -PLAY_Z), (PLAY_X, PLAY_Z)),
                   ((PLAY_X, PLAY_Z), (-PLAY_X, PLAY_Z)), ((-PLAY_X, PLAY_Z), (-PLAY_X, -PLAY_Z))]:
        pa, pb = Vector((a[0], 0, a[1])), Vector((b[0], 0, b[1]))
        f = (pb - pa)
        length = f.length
        f.normalize()
        side = f.cross(Vector((0, 1, 0)))
        basis = Matrix((side, Vector((0, 1, 0)), f)).transposed()
        guard.append(si.box_bm((pa + pb) * 0.5 + Vector((0, 4.0, 0)), (0.6, 16.0, length + 1.0), basis))


# ---------------------------------------------------------------- o que se põe no chão

class ForestLayout:
    """O que a cobertura afastada dos caminhos precisa (si._offset): os corredores e o chão."""

    def __init__(self):
        self.corridors = []
        for line in PATHS:
            for a, b in zip(line, line[1:]):
                self.corridors.append((Vector(a), Vector(b), 2.6))
        for s in (1, -1):
            # as pontes e os portões dos castelos
            for z in (-22.0, 0.0, 25.0):
                self.corridors.append((Vector((-9.0 * s, z)), Vector((9.0 * s, z)), 3.2))
            self.corridors.append((Vector((-53.5 * s, 0.0)), Vector((-44.0 * s, 0.0)), 2.4))

    def on_island(self, x, z, margin):
        return abs(x) < PLAY_X - 3.0 - margin and abs(z) < PLAY_Z - 3.0 - margin and abs(x) > 7.5 + margin


def ground(x, z):
    return height(x, z)


def place_rock(c, x, z, size, seed):
    si.rock(c, (x, ground(x, z) - 0.1, z), size, seed)


def place_tree(c, x, z, size, seed, kind):
    si.tree(c, (x, ground(x, z) - 0.15, z), size, seed, kind)


def flowers(c, x, z, size, seed):
    """Tufo de flores (como os do jogo): hastes finas e três cabeças coloridas."""
    rng = random.Random(seed)
    y = ground(x, z)
    for k in range(3):
        dx, dz = rng.uniform(-0.3, 0.3) * size, rng.uniform(-0.3, 0.3) * size
        h = rng.uniform(0.28, 0.45) * size
        c.add("stem", si.box_bm((x + dx, y + h * 0.5, z + dz), (0.03 * size, h, 0.03 * size)), Matrix.Identity(4))
        bm = bmesh.new()
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.07 * size)
        bmesh.ops.translate(bm, vec=Vector((x + dx, y + h, z + dz)), verts=bm.verts)
        c.add("blossom_%d" % rng.randrange(len(BLOSSOM)), bm, Matrix.Identity(4))


def horizon(c):
    """As serras à volta, ao longe (como à volta do ringue), e umas nuvens altas."""
    for k, (x, z, yaw, size) in enumerate([(-60, -150, 0.0, 3.0), (60, -150, 0.0, 2.6), (-60, 150, math.pi, 2.6),
                                           (60, 150, math.pi, 3.0), (-175, 0, math.pi * 0.5, 3.2), (175, 0, -math.pi * 0.5, 3.2)]):
        b = si.Bounds(c, Vector((x, -6.0, z)))
        nat.mountain_range(_Turned(b, yaw), 40 + k, size)
    rng = random.Random(5)
    for k in range(9):
        si.cloud(c, (rng.uniform(-150, 150), rng.uniform(40, 60), rng.choice([-1, 1]) * rng.uniform(60, 140)), rng.uniform(6.0, 10.0), 70 + k)


class _Turned:
    """Roda as peças em torno de Y antes de as passar (para as serras olharem para o mapa)."""

    def __init__(self, target, yaw):
        self.target = target
        self.rot = Matrix.Rotation(yaw, 4, "Y")

    def add(self, role, bm, matrix):
        self.target.add(role, bm, self.rot @ matrix)


def place_shrub(c, x, z, size, seed):
    b = si.Bounds(c, Vector((x, ground(x, z) - 0.1, z)))
    nat.shrub(b, seed, size)


def log(c, x, z, yaw, length, seed):
    """Um tronco caído (cobertura baixa, ~0,9 m), deitado ao lado do trilho."""
    got = si._clear(x, z, length * 0.5)
    if got is None:
        return
    x, z = got
    d = Vector((math.sin(yaw), 0, math.cos(yaw))) * (length * 0.5)
    a = Vector((x, ground(x, z) + 0.45, z)) - d
    b = Vector((x, ground(x, z) + 0.5, z)) + d
    a.y = ground(a.x, a.z) + 0.45
    b.y = ground(b.x, b.z) + 0.45
    nat.limb(si.Bounds(c, Vector((0, 0, 0))), "dark", [a, a.lerp(b, 0.5) + Vector((0, 0.05, 0)), b], 0.5, 0.4, seed=seed)
    f = (b - a)
    basis = Matrix((f.normalized().cross(Vector((0, 1, 0))).normalized(), Vector((0, 1, 0)), f.normalized())).transposed()
    c.solid(si.box_bm((a + b) * 0.5, (0.9, 0.9, f.length), basis))


# Os elementos do Posto Terrestre do jogo (lado azul; o vermelho é o espelho): [peça, x, z,
# rumo (graus), escala, pintura]. O jogo monta-os com as peças e as cores do Posto Terrestre
# (siege_forest.gd); aqui só se escolhe o sítio e a altura e se tiram as árvores de lá.
OUTPOST = [
    # Parque solar ao lado do castelo (a sul) e, a norte, o hangar com os silos e os tubos.
    *[["env_solar", -69.0 + 4.6 * i, 24.0 + 3.6 * r, 180.0, 1.6, "solar"] for i in range(3) for r in range(2)],
    ["env_hangar", -68.0, -27.0, 0.0, 3.6, "hangar"],
    ["env_silo", -55.0, -29.5, 0.0, 3.0, "silo"],
    ["env_pipes", -55.5, -24.5, 0.0, 2.4, "pipes"],
    # O vento no alto: turbinas nas colinas; postes de alta tensão nas bordas.
    ["env_turbine", -35.0, -35.0, 0.0, 4.0, "turbine"],
    ["env_turbine", -19.0, -36.5, 20.0, 4.0, "turbine"],
    ["env_turbine", -45.0, 36.5, 160.0, 4.0, "turbine"],
    ["env_power", -74.5, -8.0, 90.0, 3.0, "power"],
    ["env_power", -74.5, 9.0, 90.0, 3.0, "power"],
    ["env_power", -30.0, 38.0, 0.0, 3.0, "power"],
    # Junto ao rio: o radar e o rover parado.
    ["env_radar", -18.5, -9.5, 45.0, 2.6, "radar"],
    ["env_rover", -15.0, 6.0, 90.0, 2.0, "rover"],
    # Cobertura nos trilhos: contentores, caixotes e barris.
    ["prop_container", -38.5, -7.0, 20.0, 2.5, "container_orange"],
    ["prop_container", -25.0, 8.5, -15.0, 2.5, "container_teal"],
    ["prop_container", -44.0, 13.5, 60.0, 2.5, "container_teal"],
    ["prop_crates", -51.0, -9.5, 0.0, 1.6, "crates"],
    ["prop_barrels", -51.0, 9.5, 0.0, 1.7, "barrels"],
    ["prop_crates", -21.0, -21.0, 30.0, 1.6, "crates"],
    ["prop_barrels", -20.5, 22.5, -20.0, 1.7, "barrels"],
    # Candeeiros nas saídas dos castelos e nas pontes.
    ["env_lamp", -46.0, -4.0, 0.0, 2.2, "lamp"],
    ["env_lamp", -46.0, 4.0, 0.0, 2.2, "lamp"],
    ["env_lamp", -9.0, -25.5, 0.0, 2.2, "lamp"],
    ["env_lamp", -9.0, 3.8, 0.0, 2.2, "lamp"],
    ["env_lamp", -9.0, 28.5, 0.0, 2.2, "lamp"],
]
RESERVED = [(-64.5, 25.8, 8.5), (-68.0, -27.0, 7.5), (-55.0, -27.5, 6.5), (-35.0, -35.0, 4.0), (-19.0, -36.5, 4.0),
            (-45.0, 36.5, 4.0), (-18.5, -9.5, 4.0), (-15.0, 6.0, 4.0), (-38.5, -7.0, 4.0), (-25.0, 8.5, 4.0), (-44.0, 13.5, 4.0)]


def reserved(x, z):
    return any(math.hypot(x - rx, z - rz) < r for rx, rz, r in RESERVED)


def ring_wall(c, x, z, yaw, length=3.2, tilt=0.0, sink=0.0):
    """Um bocado da parede blindada do ringue (verde-água, faixa creme, remate laranja), caído
    na mata: cobertura baixa (1,1 m) ao lado dos trilhos."""
    got = si._clear(x, z, length * 0.5 + 0.4)
    if got is None:
        return
    x, z = got
    y = ground(x, z) - sink
    rot = Matrix.Rotation(math.radians(yaw), 3, "Y") @ Matrix.Rotation(math.radians(tilt), 3, "X")
    at = Vector((x, y + 0.55, z))
    c.add("armour", si.box_bm(at, (length, 1.1, 0.7), rot), Matrix.Identity(4))
    c.add("cushion", si.box_bm(at + rot @ Vector((0, 0.05, 0.37)), (length - 0.3, 0.34, 0.06), rot), Matrix.Identity(4))
    c.add("cushion", si.box_bm(at + rot @ Vector((0, 0.05, -0.37)), (length - 0.3, 0.34, 0.06), rot), Matrix.Identity(4))
    c.add("armour_trim", si.box_bm(at + rot @ Vector((0, 0.6, 0)), (length + 0.1, 0.14, 0.78), rot), Matrix.Identity(4))
    for sx in (-1, 1):
        c.add("armour_trim", si.box_bm(at + rot @ Vector((sx * (length * 0.5 - 0.15), 0.0, 0)), (0.3, 1.16, 0.76), rot), Matrix.Identity(4))
    c.solid(si.box_bm(at, (length, 1.1, 0.7), rot))


def hex_pad(c, x, z, radius):
    """Um bocado do campo do ringue no chão (hexágonos azuis com as juntas claras): só se vê."""
    y = ground(x, z) + 0.03
    size = 0.9
    w = math.sqrt(3) * size
    for q in range(-6, 7):
        for r in range(-6, 7):
            cx = x + w * (q + r * 0.5)
            cz = z + 1.5 * size * r
            if math.hypot(cx - x, cz - z) > radius:
                continue
            for role, k, dy in (("hexseam", 1.0, 0.0), ("hexfloor", 0.86, 0.012)):
                bm = bmesh.new()
                centre = bm.verts.new((cx, y + dy, cz))
                ring = [bm.verts.new((cx + math.cos(math.pi / 6 + i * math.pi / 3) * size * k, y + dy,
                                      cz + math.sin(math.pi / 6 + i * math.pi / 3) * size * k)) for i in range(6)]
                for i in range(6):
                    bm.faces.new((centre, ring[(i + 1) % 6], ring[i]))
                c.add(role, bm, Matrix.Identity(4))


def ring_pieces(c):
    """Peças dos ringues espalhadas pela mata (lado azul; espelhadas)."""
    for s in (1, -1):
        for x, z, yaw, tilt, sink in [(-47.0, -9.5, 90.0, 0.0, 0.0), (-47.0, 9.5, 90.0, 0.0, 0.0),
                                       (-33.0, -18.0, 30.0, 0.0, 0.0), (-11.0, -18.5, 0.0, 6.0, 0.15),
                                       (-29.0, 4.5, 90.0, 0.0, 0.0), (-17.5, -4.5, 80.0, 0.0, 0.0),
                                       (-33.0, 21.0, -30.0, 0.0, 0.0), (-11.0, 19.0, 0.0, -8.0, 0.2),
                                       (-24.0, -15.0, 50.0, 12.0, 0.3), (-24.0, 16.0, -50.0, -10.0, 0.25)]:
            ring_wall(c, x * s, z, yaw if s > 0 else -yaw, tilt=tilt, sink=sink)
        hex_pad(c, -56.0 * s, -12.5, 3.6)
        hex_pad(c, -56.0 * s, 12.5, 3.6)
        hex_pad(c, -10.5 * s, 12.0, 2.6)


def write_props(path):
    """As peças do posto para o jogo (um script com a lista, que vai no APK)."""
    rows = []
    for key, x, z, yaw, scale, paint in OUTPOST:
        for s in (1, -1):
            rows.append('\t["%s", %.2f, %.2f, %.2f, %.1f, %.2f, "%s"],' % (key, x * s, height(x * s, z), z, yaw if s > 0 else -yaw, scale, paint))
    path.write_text("extends RefCounted\n## Gerado por tools/blender/siege_forest.py: as peças do Posto Terrestre no mapa FLORESTA\n"
                    "## [peça, x, y, z, rumo (graus), escala, pintura].\nconst PROPS := [\n" + "\n".join(rows) + "\n]\n", encoding="utf-8")


def forest(c):
    """A mata: árvores (espalhadas com distância mínima), arbustos à beira dos trilhos, pedras."""
    rng = random.Random(11)
    trees = []
    for _ in range(9000):
        x = rng.uniform(-PLAY_X + 1.0, -8.5)
        z = rng.uniform(-PLAY_Z + 1.0, PLAY_Z - 1.0)
        d = path_distance(x, z)
        if d < 5.0 or math.hypot(x + CASTLE_X, z) < CLEARING + 4.0 or abs(x) < 10.0 or reserved(x, z):
            continue
        gap = 6.0 if d > 10.0 else 7.5     # mais cerrada longe dos trilhos
        if any((x - tx) ** 2 + (z - tz) ** 2 < gap * gap for tx, tz, _ in trees):
            continue
        trees.append((x, z, d))
    for k, (x, z, d) in enumerate(trees):
        h = ground(x, z)
        kind = "conifer" if h > 2.2 or rng.random() < 0.6 else "broadleaf"   # o vale do Posto Terrestre tem muitos pinheiros
        size = rng.uniform(2.6, 3.6) if kind == "broadleaf" else rng.uniform(2.8, 3.8)
        for s in (1, -1):
            si.tree(Tinted(c, (k * 7 + (s > 0)) % len(LEAVES)), (x * s, h - 0.15, z), size, 600 + 2 * k + (s > 0), kind)
    # Arbustos à beira dos trilhos (escondem; não travam tiros nem robôs).
    bushes = 0
    for _ in range(1400):
        x = rng.uniform(-PLAY_X + 2.0, -8.5)
        z = rng.uniform(-PLAY_Z + 2.0, PLAY_Z - 2.0)
        d = path_distance(x, z)
        if not (3.4 < d < 5.5) or math.hypot(x + CASTLE_X, z) < CLEARING or reserved(x, z):
            continue
        if any((x - tx) ** 2 + (z - tz) ** 2 < 9.0 for tx, tz, _ in trees):
            continue
        for s in (1, -1):
            place_shrub(Tinted(c, (bushes + 2) % len(LEAVES), bushes % len(BLOSSOM)), x * s, z, rng.uniform(0.9, 1.4), 900 + bushes * 2 + (s > 0))
        bushes += 1
        if bushes >= 22:
            break
    # Tufos de flores na beira dos trilhos e nas clareiras (como à volta do ringue).
    tufts = 0
    for _ in range(3000):
        x = rng.uniform(-PLAY_X + 2.0, -8.0)
        z = rng.uniform(-PLAY_Z + 2.0, PLAY_Z - 2.0)
        d = path_distance(x, z)
        near_castle = math.hypot(x + CASTLE_X, z)
        if not (2.6 < d < 4.6 or CLEARING - 4.0 < near_castle < CLEARING + 2.0) or reserved(x, z):
            continue
        if any((x - tx) ** 2 + (z - tz) ** 2 < 4.0 for tx, tz, _ in trees):
            continue
        for s in (1, -1):
            flowers(c, x * s, z, 1.0 + rng.random() * 0.5, tufts * 2 + (s > 0))
        tufts += 1
        if tufts >= 40:
            break
    return len(trees) * 2, bushes * 2


def cover(c):
    """Cobertura ao lado dos trilhos (lado azul; espelhada): pedregulhos, troncos, ruínas."""
    for s in (1, -1):
        def X(x):
            return x * s
        # Saída da base: muretes e caixotes à frente do castelo.
        si.wall(c, (X(-49.0), 0.0, -6.0), (X(-49.0), 0.0, -2.6), 1.2)
        si.wall(c, (X(-49.0), 0.0, 2.6), (X(-49.0), 0.0, 6.0), 1.2)
        # Trilho de cima: pedregulho na subida, ruína no alto da colina, tronco na descida.
        place_rock(c, X(-40.0), -14.0, 1.8, 700 + s)
        si.ruin(c, (X(-29.0), ground(-29.0, -23.0), -23.0), (X(-24.0), ground(-24.0, -24.5), -24.5), [2.6, 3.2, 0.0, 2.4])
        log(c, X(-17.0), -21.5, 1.2, 5.0, 710 + s)
        place_rock(c, X(-8.0), -19.0, 1.6, 720 + s)
        # Trilho do meio: troncos e pedras alternados (avança-se aos saltos de abrigo em abrigo).
        log(c, X(-40.0), 4.5, 1.4, 4.5, 730 + s)
        place_rock(c, X(-28.0), -4.5, 1.7, 740 + s)
        si.ruin(c, (X(-15.0), ground(-15.0, 3.5), 3.5), (X(-15.0), ground(-15.0, 7.5), 7.5), [2.8, 2.2])
        log(c, X(-11.0), -4.0, 0.3, 4.0, 750 + s)
        # Trilho de baixo: o vale, com ruína e pedras.
        place_rock(c, X(-40.0), 14.0, 1.8, 760 + s)
        si.ruin(c, (X(-31.0), ground(-31.0, 33.0), 33.0), (X(-26.0), ground(-26.0, 33.5), 33.5), [3.0, 2.4, 3.2])
        log(c, X(-20.0), 31.0, 1.9, 5.0, 770 + s)
        place_rock(c, X(-8.0), 21.0, 1.6, 780 + s)
        # Atalhos.
        place_rock(c, X(-36.0), -8.0, 1.5, 790 + s)
        place_rock(c, X(-36.0), 9.0, 1.5, 800 + s)
        log(c, X(-15.0), -12.0, 0.2, 4.0, 810 + s)
        log(c, X(-15.0), 13.0, 2.9, 4.0, 820 + s)


def terrain_object():
    """O terreno como objeto à parte, com a cor nos vértices (o material lê-a)."""
    me = bpy.data.meshes.new("terreno")
    me.from_pydata(TERRAIN["verts"], [], TERRAIN["faces"])
    attr = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for k, colr in enumerate(TERRAIN["cols"]):
        attr.data[k].color = (colr[0], colr[1], colr[2], 1.0)
    me.color_attributes.active_color = attr
    mat = bpy.data.materials.new("terreno")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    bsdf = nodes.get("Principled BSDF")
    node = nodes.new("ShaderNodeVertexColor")
    node.layer_name = "Color"
    mat.node_tree.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.95
    me.materials.append(mat)
    obj = bpy.data.objects.new("floresta_terreno", me)
    bpy.data.collections["Ilhas"].objects.link(obj)


def bridges(c):
    """As pontes sobre o rio, uma em cada trilho (a do meio mais larga)."""
    for z, width in ((-22.0, 4.4), (0.0, 6.0), (25.0, 4.4)):
        si.bridge(c, (-7.6, BANK, z), (7.6, BANK, z), width, ext_a=0.6, ext_b=0.6)


def build(c, guard):
    si._LAY = ForestLayout()
    terrain(c, guard)
    bridges(c)
    cover(c)
    ring_pieces(c)
    horizon(c)
    return forest(c)


def lane_heights():
    """As alturas dos pontos dos trilhos (para as rotas dos bots no Godot)."""
    for line in LANES:
        print("rota", [(x, round(height(x, z), 1), z) for x, z in line])


if __name__ == "__main__":
    si.clear()
    c = si.Collector()
    guard = []
    trees, bushes = build(c, guard)
    c.meshes.pop("hazard", None)   # (as flores dos arbustos já vão nas cores "blossom_*")
    si.make_objects(c, guard)
    terrain_object()
    si.export(OUTPUT)
    faces = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH" and not o.name.endswith("-colonly"))
    print("exportado", OUTPUT, "faces", faces, "árvores", trees, "arbustos", bushes)
    write_props(ROOT / "scripts" / "castle_siege" / "siege_forest_props.gd")
    lane_heights()
