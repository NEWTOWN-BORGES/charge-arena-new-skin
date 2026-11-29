"""Mapa ILHAS do Castle Siege: ilhas flutuantes no céu, em escala real (1 unidade = 1 metro,
Y para cima, como no Godot), ao estilo do diorama do jogo (nature_parts.py: relva, terra, rocha
em estratos a afunilar, árvores e pedregulhos ao estilo Ghibli, nuvens de cúmulo).

    python3 tools/blender/siege_islands.py [pasta_dos_renders]

Escreve art/worlds/siege_ilhas.glb (as malhas por material e, à parte, a colisão em objetos
"-colonly", que o Godot transforma em corpos estáticos) e, com uma pasta, renders de
pré-visualização (Cycles).

O mapa (azul em -X, vermelho em +X, tudo espelhado): duas ilhas-base onde assentam os castelos
de tijolos; uma ilha central com uma mesa alta a que se sobe por rampas; e três caminhos de
pontes e rampas — em cima, um caminho alto até ao poleiro mais alto do mapa e outro mais baixo
que se separam; ao meio, uma ilha intermédia; em baixo, um caminho alto e outro baixo que se
voltam a juntar antes do meio — com pontes em diagonal entre os caminhos. Em cada ilha há
pedregulhos, árvores, muros de pedra e caixotes para se esconder. As pontes têm o chão de vidro
(placas hexagonais, como o campo da Estação Orbital: vê-se o vazio por baixo) e guardas (não se cai delas por
engano); das ilhas cai-se.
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
import arena_kit as ak  # noqa: E402  (as peças da Ilha Jardim do jogo)

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "art" / "worlds" / "siege_ilhas.glb"
COLORS = {
    "turf": "6fbf5a", "grass": "86cf63", "earth": "8a5a3b", "rock": "767985", "rock2": "5a5d69",
    "dark": "4a3a2e", "leaf": "3f9b57", "leaf2": "5cb85c", "shell": "7c8088", "trim": "a7abb3",
    "label": "cfe7a8", "wood": "b07a45", "wood_dark": "6e4a2b", "stone": "b1a998", "stone_dark": "878070",
    "crate": "c49a5a", "cloud": "f4f6fb", "path": "d9c8a0",
}


# O estilo das peças: "natureza" (o diorama do jardim: FLORESTA) ou "jardim" (a Ilha Jardim do
# jogo, arena_kit.build_vivid: o mapa ILHAS é o seu gémeo). Muda os papéis de algumas peças.
STYLE = "natureza"
JARDIM_COLORS = {
    "turf": "5cc75a", "earth": "c9855a", "rock": "c9855a", "rock2": "a8674a",
    "leaf1": "7fd64e", "leaf2": "4fbf5c", "leaf3": "a6e05a", "trunk": "9a5e3c", "flower": "ffd23f",
    "crystal": "4fe3ff", "crystal2": "ff6fd8", "cloud": "ffffff",
    "track": "ff9a3c", "track_edge": "fff1d8", "deck": "a8674a",
    "wall": "fff4e2", "wall_top": "ff7a3c", "check1": "3fbfa0", "check2": "37ad91",
    "boulder": "b9a896", "boulder2": "8f7f70", "crate": "ffae3d",
}
ROLE_STYLE = {
    "jardim": {"wood_dark": "deck", "wood": "track", "path": "track_edge", "stone": "wall", "stone_dark": "wall_top",
               "post": "wall", "rail": "wall_top"},
    "natureza": {"post": "wood_dark", "rail": "wood"},
}


def R(role):
    return ROLE_STYLE.get(STYLE, {}).get(role, role)


class Scaled:
    """Passa as peças com uma escala (as da Ilha Jardim são à escala da arena)."""

    def __init__(self, target, k):
        self.target = target
        self.scale = Matrix.Scale(k, 4)

    def add(self, role, bm, matrix):
        self.target.add(role, bm, self.scale @ matrix)


def hex_rgb(value):
    return tuple(int(value[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


class Collector:
    """Junta as peças por papel (material): uma malha por material no fim."""

    def __init__(self):
        self.meshes = {}
        self.collision = []        # bmesh de colisão (já no sítio)

    def add(self, role, bm, matrix):
        bmesh.ops.transform(bm, matrix=matrix, verts=bm.verts)
        target = self.meshes.setdefault(role, bmesh.new())
        tmp = bpy.data.meshes.new("tmp")
        bm.to_mesh(tmp)
        target.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
        bm.free()

    def solid(self, bm):
        self.collision.append(bm)


class Bounds:
    """Uma peça vista à parte: guarda a caixa do que lá se põe (para a colisão) e passa ao mapa."""

    def __init__(self, target, offset):
        self.target = target
        self.offset = offset
        self.lo = Vector((1e9, 1e9, 1e9))
        self.hi = Vector((-1e9, -1e9, -1e9))

    def add(self, role, bm, matrix):
        bmesh.ops.transform(bm, matrix=Matrix.Translation(self.offset) @ matrix, verts=bm.verts)
        for v in bm.verts:
            self.lo = Vector(map(min, self.lo, v.co))
            self.hi = Vector(map(max, self.hi, v.co))
        self.target.add(role, bm, Matrix.Identity(4))


# ---------------------------------------------------------------- peças

def box_bm(center, size, basis=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    m = Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    if basis is not None:
        m = basis.to_4x4() @ m
    bmesh.ops.transform(bm, matrix=Matrix.Translation(Vector(center)) @ m, verts=bm.verts)
    if m.determinant() < 0.0:
        # Uma base "esquerda" vira as faces do avesso: no Godot não se viam de fora e a
        # colisão (de um só lado) não travava.
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return bm


def outline(cx, cz, rx, rz, seed, n=44, wobble=0.07):
    off = Vector((seed * 1.7, seed * 0.3, seed * 2.1))
    pts = []
    for i in range(n):
        t = math.tau * i / n
        k = 1.0 + wobble * noise.noise(Vector((math.cos(t) * 1.4, math.sin(t) * 1.4, 0.5)) + off)
        pts.append((cx + math.cos(t) * rx * k, cz + math.sin(t) * rz * k))
    return pts


def island(c, cx, cz, y, rx, rz, seed, depth=None):
    """Ilha flutuante de topo plano (a altura y) com bordo irregular, uma faixa de terra por baixo
    da relva e a rocha em estratos a afunilar até à ponta. A colisão é o topo (uma laje)."""
    pts = outline(cx, cz, rx, rz, seed)
    n = len(pts)
    depth = depth if depth is not None else (rx + rz) * 0.85
    # Relva (topo plano).
    bm = bmesh.new()
    centre = bm.verts.new((cx, y, cz))
    ring = [bm.verts.new((px, y, pz)) for px, pz in pts]
    for i in range(n):
        bm.faces.new((centre, ring[(i + 1) % n], ring[i]))
    c.add("turf", bm, Matrix.Identity(4))
    # Terra e rocha: anéis a encolher e a descer até à ponta.
    off = Vector((seed * 0.9, 1.3, seed * 0.4))
    profile = [(1.0, 0.0), (1.02, -0.45), (0.95, -1.1), (0.84, -0.3), (0.7, -0.5), (0.54, -0.65), (0.38, -0.8), (0.22, -0.92), (0.08, -0.99), (0.0, -1.0)]
    rows = []
    for j, (scale, d) in enumerate(profile):
        yy = y + (d if j < 3 else d * depth)
        row = []
        for i, (px, pz) in enumerate(pts):
            t = math.tau * i / n
            wob = 1.0 + (0.14 * noise.noise(Vector((math.cos(t) * 2.2, yy * 0.15, math.sin(t) * 2.2)) + off) if j > 2 else 0.0)
            row.append((cx + (px - cx) * scale * wob, yy, cz + (pz - cz) * scale * wob))
        rows.append(row)
    for j in range(len(rows) - 1):
        bm = bmesh.new()
        top = [bm.verts.new(v) for v in rows[j]]
        bottom = [bm.verts.new(v) for v in rows[j + 1]]
        for i in range(n):
            bm.faces.new((top[i], top[(i + 1) % n], bottom[(i + 1) % n], bottom[i]))
        c.add("earth" if j < 2 else ("rock" if j % 2 == 0 else "rock2"), bm, Matrix.Identity(4))
    # Colisão: a laje do topo (0,8 m de grosso).
    bm = bmesh.new()
    up = [bm.verts.new((px, y, pz)) for px, pz in pts]
    down = [bm.verts.new((px, y - 0.8, pz)) for px, pz in pts]
    bm.faces.new(up[::-1])
    bm.faces.new(down)
    for i in range(n):
        bm.faces.new((up[i], up[(i + 1) % n], down[(i + 1) % n], down[i]))
    c.solid(bm)
    return pts


def mesa(c, cx, cz, y0, y1, r, seed):
    """Uma mesa de rocha (um planalto alto) em cima de uma ilha, com a relva no topo."""
    pts = outline(cx, cz, r, r, seed, n=28, wobble=0.05)
    n = len(pts)
    bm = bmesh.new()
    centre = bm.verts.new((cx, y1, cz))
    ring = [bm.verts.new((px, y1, pz)) for px, pz in pts]
    for i in range(n):
        bm.faces.new((centre, ring[(i + 1) % n], ring[i]))
    c.add("turf", bm, Matrix.Identity(4))
    bm = bmesh.new()
    top = [bm.verts.new((px, y1, pz)) for px, pz in pts]
    bottom = [bm.verts.new((cx + (px - cx) * 1.08, y0, cz + (pz - cz) * 1.08)) for px, pz in pts]
    for i in range(n):
        bm.faces.new((top[i], top[(i + 1) % n], bottom[(i + 1) % n], bottom[i]))
    c.add("rock", bm, Matrix.Identity(4))
    bm = bmesh.new()
    up = [bm.verts.new((px, y1, pz)) for px, pz in pts]
    down = [bm.verts.new((cx + (px - cx) * 1.08, y0 - 0.2, cz + (pz - cz) * 1.08)) for px, pz in pts]
    bm.faces.new(up[::-1])
    bm.faces.new(down)
    for i in range(n):
        bm.faces.new((up[i], up[(i + 1) % n], down[(i + 1) % n], down[i]))
    c.solid(bm)


def frame_from(a, b):
    d = (b - a)
    f = d.normalized()
    side = f.cross(Vector((0, 1, 0)))
    if side.length < 1e-4:
        side = Vector((1, 0, 0))
    side.normalize()
    up = side.cross(f).normalized()
    return f, side, up, d.length


GLASS_BRIDGES = False   # o chão das pontes em vidro, com a moldura à volta (ILHAS e ESPAÇO)


def glass_deck(c, a, b, width, ext_a, ext_b, beam):
    """O chão de uma ponte em vidro, como o campo da Estação Orbital do jogo (as placas
    hexagonais são do material, no jogo): a placa de vidro rente ao topo da colisão, duas vigas
    nas beiras e, ao longo delas, os dois tubos das beiras (no visual neon, acesos como os do
    ringue: ciano por dentro, rosa por fora)."""
    f, side, up, length = frame_from(a, b)
    basis = Matrix((side, up, f)).transposed()
    run = length + ext_a + ext_b
    centre = (a + b) * 0.5 + f * ((ext_b - ext_a) * 0.5)
    c.add("glass", box_bm(centre - up * 0.03, (width - 0.5, 0.06, run), basis), Matrix.Identity(4))
    for s in (-1, 1):
        c.add(beam, box_bm(centre + side * (width * 0.5 - 0.14) * s - up * 0.09, (0.28, 0.2, run), basis), Matrix.Identity(4))
        c.add("glass_edge", box_bm(centre + side * (width * 0.5 - 0.31) * s + up * 0.012, (0.07, 0.05, run), basis), Matrix.Identity(4))
        c.add("glass_edge2", box_bm(centre + side * (width * 0.5 - 0.12) * s + up * 0.03, (0.05, 0.05, run), basis), Matrix.Identity(4))


def bridge(c, a, b, width=4.4, rails=True, ext_a=0.3, ext_b=0.3, solid_rails=True):
    """Ponte (ou rampa, se as pontas estão a alturas diferentes) de tábuas, com guardas. A laje
    passa `ext_a`/`ext_b` das pontas (para baixo do chão, na ponta de baixo de uma rampa; na de
    cima não, senão fazia degrau)."""
    a = Vector(a)
    b = Vector(b)
    f, side, up, length = frame_from(a, b)
    basis = Matrix((side, up, f)).transposed()
    mid = (a + b) * 0.5
    slab = mid - up * 0.18 + f * ((ext_b - ext_a) * 0.5)
    c.solid(box_bm(slab, (width, 0.36, length + ext_a + ext_b), basis))
    if GLASS_BRIDGES:
        glass_deck(c, a, b, width, ext_a, ext_b, R("wood_dark"))
    else:
        c.add(R("wood_dark"), box_bm(slab, (width, 0.36, length + ext_a + ext_b), basis), Matrix.Identity(4))
        # As tábuas por cima (alternadas), para se ver que é uma ponte.
        count = max(2, int(length / 0.7))
        for k in range(count):
            t = (k + 0.5) / count
            at = a + (b - a) * t + up * 0.02
            c.add(R("wood") if k % 2 == 0 else R("path"), box_bm(at, (width * 0.96, 0.06, length / count * 0.86), basis), Matrix.Identity(4))
    if rails:
        for s in (-1, 1):
            edge = side * (width * 0.5 - 0.08) * s
            posts = max(2, int(length / 2.2) + 1)
            for k in range(posts):
                at = a + (b - a) * (k / (posts - 1)) + edge + up * 0.5
                c.add(R("post"), box_bm(at, (0.16, 1.0, 0.16), basis), Matrix.Identity(4))
            rail_mid = mid + edge + up * 1.0
            c.add(R("rail"), box_bm(rail_mid, (0.12, 0.12, length), basis), Matrix.Identity(4))
            if solid_rails:
                c.solid(box_bm(mid + edge + up * 0.55, (0.2, 1.1, length), basis))


_LAY = None   # o traçado (para afastar a cobertura dos caminhos)


def _offset(points, radius):
    """Quanto mexer um objeto (dado por pontos no chão, cada um com `radius`) para sair dos
    caminhos das pontes, das rampas e dos portões. None se, mexido, já não cabe na ilha."""
    off = Vector((0.0, 0.0))
    if _LAY is None:
        return off
    for _ in range(8):
        worst = 0.0
        push = None
        for p0, p1, hw in _LAY.corridors:
            u = p1 - p0
            length = u.length
            u.normalize()
            for q0 in points:
                q = q0 + off
                t = max(0.0, min(length, (q - p0).dot(u)))
                near = p0 + u * t
                away = q - near
                deficit = hw + radius - away.length
                if deficit > worst:
                    worst = deficit
                    push = away.normalized() if away.length > 1e-4 else Vector((-u.y, u.x))
        if push is None:
            break
        off += push * (worst + 0.05)
    for q0 in points:
        q = q0 + off
        if not _LAY.on_island(q.x, q.y, 1.0):
            return None
    return off


def _clear(x, z, radius):
    off = _offset([Vector((x, z))], radius)
    return None if off is None else (x + off.x, z + off.y)


def wall(c, a, b, height=1.2, thick=0.8, check=True):
    """Muro de pedra (baixo: 1,2 m, para se agachar atrás; alto: 2,6 m)."""
    a = Vector(a)
    b = Vector(b)
    if check:
        off = _offset([Vector((a.x, a.z)).lerp(Vector((b.x, b.z)), k / 4.0) for k in range(5)], thick * 0.5 + 0.2)
        if off is None:
            return
        a += Vector((off.x, 0, off.y))
        b += Vector((off.x, 0, off.y))
    f, side, up, length = frame_from(a, Vector((b.x, a.y, b.z)))
    basis = Matrix((side, Vector((0, 1, 0)), f)).transposed()
    mid = (a + Vector((b.x, a.y, b.z))) * 0.5 + Vector((0, height * 0.5, 0))
    c.add(R("stone"), box_bm(mid, (thick, height, length), basis), Matrix.Identity(4))
    c.add(R("stone_dark"), box_bm(mid + Vector((0, height * 0.5 + 0.06, 0)), (thick + 0.12, 0.12 if STYLE != "jardim" else 0.3, length + 0.12), basis), Matrix.Identity(4))
    c.solid(box_bm(mid, (thick, height, length), basis))


def crate(c, at, size=1.2, yaw=0.0):
    got = _clear(at[0], at[2], size * 0.7)
    if got is None:
        return
    at = Vector((got[0], at[1], got[1])) + Vector((0, size * 0.5, 0))
    basis = Matrix.Rotation(yaw, 3, 'Y')
    c.add("crate", box_bm(at, (size, size, size), basis), Matrix.Identity(4))
    for s in (-1, 1):
        c.add("wood_dark", box_bm(at + basis @ Vector((0, 0, s * size * 0.5)), (size * 1.02, size * 0.16, 0.04), basis), Matrix.Identity(4))
    c.solid(box_bm(at, (size, size, size), basis))


def rock(c, at, size, seed):
    got = _clear(at[0], at[2], size * 0.85)
    if got is None:
        return
    at = (got[0], at[1], got[1])
    b = Bounds(c, Vector(at))
    if STYLE == "jardim":
        ak.blob_rock(Scaled(b, 1.9), "boulder", "boulder2", (0, 0, 0), size * 0.6, random.Random(seed))
    else:
        nat.boulder(b, seed, size)
    lo, hi = b.lo, b.hi
    centre = (lo + hi) * 0.5
    c.solid(box_bm(centre, ((hi.x - lo.x) * 0.8, (hi.y - lo.y) * 0.9, (hi.z - lo.z) * 0.8)))


def tree(c, at, size, seed, kind="broadleaf"):
    got = _clear(at[0], at[2], 0.7)
    if got is None:
        return
    at = (got[0], at[1], got[1])
    b = Bounds(c, Vector(at))
    if STYLE == "jardim":
        ak.tree(Scaled(b, 2.0), (0, 0, 0), size * 0.62, random.Random(seed))   # a árvore redonda da Ilha Jardim
    else:
        (nat.broadleaf if kind == "broadleaf" else nat.conifer)(b, seed, size)
    c.solid(box_bm(Vector(at) + Vector((0, 1.6, 0)), (0.7, 3.2, 0.7)))


def cloud(c, at, size, seed):
    b = Bounds(c, Vector(at))
    if STYLE == "jardim":
        ak.cloud(b, (0, 0, 0), size * 0.8)
    else:
        nat.cumulus(b, seed, size)


def crystals(c, at, size, seed):
    """Cristais da Ilha Jardim (ciano e rosa, brilham): só se veem."""
    rng = random.Random(seed)
    ak.crystal(Scaled(Bounds(c, Vector(at)), 2.0), (0, 0, 0), size, rng, "crystal" if rng.random() < 0.55 else "crystal2")


def bush_flowers(c, at, size, seed):
    """Arbusto da Ilha Jardim com a flor amarela."""
    ak.bush(Scaled(Bounds(c, Vector(at)), 2.0), (0, 0, 0), size, random.Random(seed))


def checker(c, x, y, z, w, d):
    """Um bocado do chão em xadrez verde-água do ringue da Ilha Jardim (só se vê)."""
    nx, nz = int(w), int(d)
    for i in range(nx):
        for j in range(nz):
            px = x - w * 0.5 + i + 0.5
            pz = z - d * 0.5 + j + 0.5
            c.add("check1" if (i + j) % 2 == 0 else "check2", box_bm((px, y + 0.015, pz), (1.0, 0.03, 1.0)), Matrix.Identity(4))


# ---------------------------------------------------------------- o mapa

# Ilhas do lado azul [x, z, altura do chão, raio x, raio z]; o lado vermelho é o espelho em X.
SIDE = {
    "base": (-62.0, 0.0, 0.0, 18.0, 16.5),
    "meio": (-32.0, 0.0, 1.5, 8.0, 7.5),
    "norte": (-39.0, -22.0, 0.0, 9.0, 7.5),
    "norte_alto": (-19.0, -29.0, 2.5, 7.5, 6.5),
    "norte_baixo": (-20.0, -13.0, -2.0, 6.5, 5.5),
    "sul": (-39.0, 22.0, 0.0, 9.0, 7.5),
    "sul_alto": (-19.0, 29.0, 2.5, 7.5, 6.5),
    "sul_baixo": (-20.0, 13.0, -2.0, 6.5, 5.5),
}
# As do meio (não se espelham).
MIDDLE = {
    "centro": (0.0, 0.0, 0.0, 14.0, 11.0),
    "poleiro": (0.0, -30.0, 4.5, 6.5, 6.0),
    "sul_centro": (0.0, 29.0, 0.5, 7.0, 6.0),
}
# Pontes (as do lado azul espelham-se; "~" = a do outro lado).
SIDE_LINKS = [
    ("base", "meio"), ("meio", "centro"), ("base", "norte"), ("base", "sul"), ("norte", "meio"), ("sul", "meio"),
    ("norte", "norte_alto"), ("norte_alto", "poleiro"), ("norte", "norte_baixo"), ("norte_baixo", "centro"),
    ("sul", "sul_alto"), ("sul_alto", "sul_centro"), ("sul", "sul_baixo"), ("sul_baixo", "centro"),
    ("sul_baixo", "sul_centro"),
]
MIDDLE_LINKS = [("poleiro", "centro"), ("sul_centro", "centro")]
BRIDGE_WIDTH = 4.4
MESA_TOP = 3.0          # o topo da mesa do centro
RIM_HEIGHT = 0.6        # o rebordo de pedra à volta de cada ilha (vê-se: dali não se passa)
GUARD_HEIGHT = 6.0      # a guarda invisível: trava os robôs (não os tiros) — mais alta do que muros e rochedos


def all_islands():
    out = {}
    for name, (x, z, y, rx, rz) in SIDE.items():
        out[name] = (x, z, y, rx, rz)
        out[name + "~"] = (-x, z, y, rx, rz)
    out.update(MIDDLE)
    return out


def all_links():
    out = []
    for a, b in SIDE_LINKS:
        out.append((a, b))
        out.append((a + "~", b if b in MIDDLE else b + "~"))
    out.extend(MIDDLE_LINKS)
    return out


def seed_of(name):
    return 10 + sum(ord(ch) * (k + 1) for k, ch in enumerate(name)) % 977


def _inside(pts, x, z):
    inside = False
    n = len(pts)
    for i in range(n):
        ax, az = pts[i]
        bx, bz = pts[(i + 1) % n]
        if (az > z) != (bz > z) and x < ax + (z - az) * (bx - ax) / (bz - az):
            inside = not inside
    return inside


def ray_exit(pts, origin, direction):
    """Onde o raio (2D) que sai de dentro do contorno o atravessa."""
    best = None
    ox, oz = origin
    dx, dz = direction
    n = len(pts)
    for i in range(n):
        ax, az = pts[i]
        bx, bz = pts[(i + 1) % n]
        ex, ez = bx - ax, bz - az
        den = dx * ez - dz * ex
        if abs(den) < 1e-9:
            continue
        t = ((ax - ox) * ez - (az - oz) * ex) / den
        u = ((ax - ox) * dz - (az - oz) * dx) / den
        if t > 0 and 0 <= u <= 1 and (best is None or t < best):
            best = t
    return best


class Layout:
    def __init__(self):
        self.islands = all_islands()
        self.outlines = {k: outline(v[0], v[1], v[3], v[4], seed_of(k)) for k, v in self.islands.items()}
        self.bridges = []        # (a3, b3, ilha a, ilha b): as pontas na beira de cada ilha
        self.corridors = []      # (p0, p1, meia largura): por onde se passa, sem nada no meio
        self.mouths = {k: [] for k in self.islands}   # [(ponto 2D da boca, direção para fora)]
        for a, b in all_links():
            xa, za, ya = self.islands[a][:3]
            xb, zb, yb = self.islands[b][:3]
            d = Vector((xb - xa, zb - za))
            dist = d.length
            d.normalize()
            ta = ray_exit(self.outlines[a], (xa, za), (d.x, d.y))
            tb = ray_exit(self.outlines[b], (xb, zb), (-d.x, -d.y))
            pa = Vector((xa, za)) + d * ta     # na beira de cada ilha (a ponte faz o resto)
            pb = Vector((xb, zb)) - d * tb
            self.bridges.append((Vector((pa.x, ya, pa.y)), Vector((pb.x, yb, pb.y)), a, b))
            self.corridors.append((pa - d * 3.0, pb + d * 3.0, BRIDGE_WIDTH * 0.5 + 0.5))
            self.mouths[a].append((Vector((xa, za)) + d * ta, d))
            self.mouths[b].append((Vector((xb, zb)) - d * tb, -d))
            gap = dist - ta - tb
            slope = math.degrees(math.atan2(abs(yb - ya), max(gap, 0.01)))
            flag = "  <-- ÍNGREME" if slope > 28 else ("  <-- CURTA" if gap < 2.5 else "")
            print("ponte %-14s -> %-14s vão %5.1f m  sobe %4.1f m  %4.1f°%s" % (a, b, gap, yb - ya, slope, flag))

    def on_island(self, x, z, margin):
        """O ponto (e à volta dele, a `margin`) está dentro de uma ilha?"""
        for name, pts in self.outlines.items():
            if all(_inside(pts, x + dx, z + dz) for dx, dz in ((0, 0), (margin, 0), (-margin, 0), (0, margin), (0, -margin))):
                return True
        return False

    def check(self, extra=()):
        """Ilhas (e pilares) sem ponte entre si não se podem tocar."""
        linked = {frozenset((a, b)) for a, b in all_links()}
        names = list(self.islands)
        shapes = [(k, self.outlines[k]) for k in names] + list(extra)
        # As pontes também (as duas beiras), menos com as ilhas que ligam.
        for a3, b3, ia, ib in self.bridges:
            f = Vector((b3.x - a3.x, b3.z - a3.z)).normalized()
            side = Vector((-f.y, f.x)) * (BRIDGE_WIDTH * 0.5)
            pts = []
            for k in range(13):
                t = 0.1 + 0.8 * k / 12
                m = Vector((a3.x, a3.z)).lerp(Vector((b3.x, b3.z)), t)
                pts += [(m + side).to_tuple(), (m - side).to_tuple()]
            name = "ponte %s-%s" % (ia, ib)
            linked |= {frozenset((name, ia)), frozenset((name, ib))}
            shapes.append((name, pts))
        for i in range(len(shapes)):
            for j in range(i + 1, len(shapes)):
                a, pa = shapes[i]
                b, pb = shapes[j]
                if frozenset((a, b)) in linked or (a.startswith("ponte") and b.startswith("ponte")):
                    continue
                gap = min(math.hypot(p[0] - q[0], p[1] - q[1]) for p in pa[::2] for q in pb[::2])
                if gap < 2.0:
                    print("PERTO: %s / %s a %.1f m" % (a, b, gap))


def rim_and_guard(c, guard, pts, y, mouths, cx, cz):
    """O rebordo de pedra (vê-se) e a guarda invisível (trava) à volta da ilha, com as bocas
    das pontes abertas."""
    n = len(pts)
    # Abre-se só por dentro da guarda da ponte (a 2,15 m do eixo): os troços do rebordo que
    # ficam a cruzar essa linha encostam à guarda da ponte e não deixam fresta para o vazio.
    half = BRIDGE_WIDTH * 0.5 - 0.1

    half = BRIDGE_WIDTH * 0.5 + 0.3   # o rebordo (só se vê) abre-se um pouco mais do que a ponte

    def in_mouth(px, pz):
        for m, d in mouths:
            rel = Vector((px - m.x, pz - m.y))
            along = rel.dot(d)
            side = abs(rel.x * d.y - rel.y * d.x)
            if side < half and -3.0 < along < 2.0:
                return True
        return False

    cut = BRIDGE_WIDTH * 0.5 + 0.05   # a guarda corta-se aqui: encosta à guarda da ponte

    def outside_parts(u, v):
        """Os bocados de u→v fora das bocas das pontes (|lado| < cut, -4 < ao longo < 2)."""
        parts = [(0.0, 1.0)]
        for m, d in mouths:
            def lat(p):
                r = p - m
                return r.x * d.y - r.y * d.x
            def lon(p):
                return (p - m).dot(d)
            la, lb = lat(u), lat(v)
            oa, ob = lon(u), lon(v)
            lo, hi = 0.0, 1.0
            for f0, f1, mn, mx in ((la, lb, -cut, cut), (oa, ob, -4.0, 2.0)):
                if abs(f1 - f0) < 1e-9:
                    if not (mn < f0 < mx):
                        lo, hi = 1.0, 0.0
                    continue
                t0 = (mn - f0) / (f1 - f0)
                t1 = (mx - f0) / (f1 - f0)
                lo = max(lo, min(t0, t1))
                hi = min(hi, max(t0, t1))
            if lo >= hi:
                continue
            new = []
            for a0, a1 in parts:
                if a1 <= lo or a0 >= hi:
                    new.append((a0, a1))
                    continue
                if a0 < lo:
                    new.append((a0, lo))
                if a1 > hi:
                    new.append((hi, a1))
            parts = new
        return [(u + (v - u) * a0, u + (v - u) * a1) for a0, a1 in parts if a1 - a0 > 0.02]

    open_v = [in_mouth(*pts[i]) for i in range(n)]
    heights = []
    for i in range(n):
        if open_v[i]:
            heights.append(0.0)
        elif open_v[i - 1] or open_v[(i + 1) % n]:
            heights.append(RIM_HEIGHT * 0.5)
        else:
            heights.append(RIM_HEIGHT * (1.0 + 0.25 * noise.noise(Vector((pts[i][0] * 0.4, y, pts[i][1] * 0.4)))))
    # O rebordo: uma tira com o lado de dentro inclinado e o topo arredondado por cima da beira.
    bm = bmesh.new()
    rows = []
    for i, (px, pz) in enumerate(pts):
        r = math.hypot(px - cx, pz - cz)
        k_in = max(0.0, 1.0 - 0.9 / max(r, 1.0))
        k_mid = max(0.0, 1.0 - 0.45 / max(r, 1.0))
        h = heights[i]
        rows.append([
            bm.verts.new((cx + (px - cx) * k_in, y + 0.02, cz + (pz - cz) * k_in)),
            bm.verts.new((cx + (px - cx) * k_mid, y + h, cz + (pz - cz) * k_mid)),
            bm.verts.new((px, y + h * 0.85, pz)),
            bm.verts.new((cx + (px - cx) * 1.03, y - 0.35, cz + (pz - cz) * 1.03)),
        ])
    for i in range(n):
        a = rows[i]
        b = rows[(i + 1) % n]
        for k in range(3):
            if heights[i] <= 0.0 and heights[(i + 1) % n] <= 0.0:
                continue
            bm.faces.new((a[k], b[k], b[k + 1], a[k + 1]))
    c.add("rock2", bm, Matrix.Identity(4))
    # A guarda: caixas ao longo da beira de dentro do rebordo, menos nas bocas das pontes.
    for i in range(n):
        j = (i + 1) % n
        (ax, az), (bx, bz) = pts[i], pts[j]
        ra = math.hypot(ax - cx, az - cz)
        rb = math.hypot(bx - cx, bz - cz)
        ka = 1.0 - 0.9 / max(ra, 1.0)
        kb = 1.0 - 0.9 / max(rb, 1.0)
        for u, v in outside_parts(Vector((cx + (ax - cx) * ka, cz + (az - cz) * ka)), Vector((cx + (bx - cx) * kb, cz + (bz - cz) * kb))):
            a = Vector((u.x, 0, u.y))
            b = Vector((v.x, 0, v.y))
            mid = (a + b) * 0.5 + Vector((0, y + GUARD_HEIGHT * 0.5 - 0.3, 0))
            f = (b - a)
            length = f.length + 0.3
            f.normalize()
            side = f.cross(Vector((0, 1, 0)))
            basis = Matrix((side, Vector((0, 1, 0)), f)).transposed()
            guard.append(box_bm(mid, (0.4, GUARD_HEIGHT + 0.6, length), basis))


LAND_IN = 1.3    # o patamar entra na ilha (rente ao chão)
LAND_OUT = 0.6   # e sai por cima do vazio, antes da rampa


def span(c, guard, ea, eb, width):
    """Ponte de beira a beira: um patamar plano em cada ponta, rente ao chão da ilha (não há
    degrau), e a rampa entre os dois. Na ponta de cima a rampa acaba certinha no patamar."""
    d = Vector((eb.x - ea.x, 0, eb.z - ea.z)).normalized()
    a_in, a_out = ea - d * LAND_IN, ea + d * LAND_OUT
    b_in, b_out = eb + d * LAND_IN, eb - d * LAND_OUT
    a_low = ea.y <= eb.y + 0.01
    b_low = eb.y <= ea.y + 0.01
    bridge(c, a_in, a_out, width, ext_a=0.0, ext_b=0.3 if a_low else 0.02)
    bridge(c, b_out, b_in, width, ext_a=0.3 if b_low else 0.02, ext_b=0.0)
    bridge(c, a_out, b_out, width, ext_a=0.3 if a_low else 0.0, ext_b=0.3 if b_low else 0.0)
    bridge_guard(guard, a_in, a_out, width)
    bridge_guard(guard, a_out, b_out, width)
    bridge_guard(guard, b_out, b_in, width)


def bridge_guard(guard, a, b, width):
    f, side, up, length = frame_from(a, b)
    basis = Matrix((side, up, f)).transposed()
    mid = (a + b) * 0.5
    for s in (-1, 1):
        at = mid + side * (width * 0.5 - 0.05) * s + up * (GUARD_HEIGHT * 0.5)
        guard.append(box_bm(at, (0.3, GUARD_HEIGHT, length + 3.0), basis))


def spire(c, x, z, y0, y1, r, seed):
    """Pilar de rocha a flutuar entre os caminhos (tapa a vista de longe), com relva e árvore em
    cima. Tem colisão (os tiros param nele)."""
    off = Vector((seed * 0.7, 0.2, seed * 1.3))
    sides = 16
    levels = 9
    rings = []
    for j in range(levels + 1):
        t = j / levels
        yy = y0 + (y1 - y0) * t
        rr = r * (0.22 + 0.78 * t ** 0.65)   # como as ilhas: largo em cima, em bico em baixo
        ring = []
        for i in range(sides):
            a = math.tau * i / sides
            k = 1.0 + 0.18 * noise.noise(Vector((math.cos(a) * 1.6, yy * 0.12, math.sin(a) * 1.6)) + off)
            ring.append((x + math.cos(a) * rr * k, yy, z + math.sin(a) * rr * k))
        rings.append(ring)
    for j in range(levels):
        bm = bmesh.new()
        lo = [bm.verts.new(v) for v in rings[j]]
        hi = [bm.verts.new(v) for v in rings[j + 1]]
        for i in range(sides):
            bm.faces.new((lo[i], hi[i], hi[(i + 1) % sides], lo[(i + 1) % sides]))
        c.add("rock" if j % 3 else "rock2", bm, Matrix.Identity(4))
    bm = bmesh.new()
    top = [bm.verts.new(v) for v in rings[-1]]
    centre = bm.verts.new((x, y1 + 0.1, z))
    for i in range(sides):
        bm.faces.new((centre, top[(i + 1) % sides], top[i]))
    c.add("turf", bm, Matrix.Identity(4))
    bm = bmesh.new()
    bottom = [bm.verts.new(v) for v in rings[0]]
    tip = bm.verts.new((x, y0 - r * 1.2, z))
    for i in range(sides):
        bm.faces.new((tip, bottom[i], bottom[(i + 1) % sides]))
    c.add("rock2", bm, Matrix.Identity(4))
    c.solid(box_bm((x, (y0 + y1) * 0.5, z), (r * 1.4, y1 - y0, r * 1.4)))
    b = Bounds(c, Vector((x, y1, z)))
    if STYLE == "jardim":
        crystals(c, (x + 0.6, y1, z - 0.4), 1.2, seed)
        ak.tree(Scaled(b, 2.0), (-0.4, 0, 0.3), 1.5, random.Random(seed))
    else:
        nat.conifer(b, seed, 2.6)
    return outline(x, z, r * 1.05, r * 1.05, seed, n=16, wobble=0.0)


def ruin(c, a, b, heights, thick=0.9):
    """Muro em ruína: troços de alturas diferentes (o mais alto tapa um robô de pé)."""
    a = Vector(a)
    b = Vector(b)
    off = _offset([Vector((a.x, a.z)).lerp(Vector((b.x, b.z)), k / 6.0) for k in range(7)], thick * 0.5 + 0.2)
    if off is None:
        return
    a += Vector((off.x, 0, off.y))
    b += Vector((off.x, 0, off.y))
    n = len(heights)
    for k, h in enumerate(heights):
        if h <= 0.0:
            continue
        p0 = a + (b - a) * (k / n)
        p1 = a + (b - a) * ((k + 1) / n)
        wall(c, p0, p1, h, thick, check=False)


def build(c, guard):
    global _LAY
    lay = Layout()
    _LAY = lay
    # Os corredores das rampas da mesa e dos portões dos castelos (para a base e as pontes dela).
    for s in (1, -1):
        lay.corridors.append((Vector((-13.5 * s, 0.0)), Vector((-4.5 * s, 0.0)), 2.4))
        lay.corridors.append((Vector((-53.5 * s, 0.0)), Vector((-43.0 * s, 0.0)), 2.0))
        for zz in (-1, 1):
            lay.corridors.append((Vector((-53.0 * s, 0.0)), Vector((-49.5 * s, 11.5 * zz)), 1.8))
    for name, (x, z, y, rx, rz) in lay.islands.items():
        island(c, x, z, y, rx, rz, seed_of(name))
        rim_and_guard(c, guard, lay.outlines[name], y, lay.mouths[name], x, z)
    for a, b, _, _ in lay.bridges:
        span(c, guard, a, b, BRIDGE_WIDTH)
    # A mesa ao meio (3 m), com uma rampa de cada lado que acaba num patamar rente ao topo. Cair
    # da mesa é cair no chão da ilha: as rampas não têm guarda (nem corrimão que prenda).
    mesa(c, 0.0, 0.0, 0.0, MESA_TOP, 4.5, 91)
    for s in (-1, 1):
        low = Vector((-12.0 * s, 0.0, 0.0))
        out = Vector((-5.2 * s, MESA_TOP, 0.0))
        inner = Vector((-3.0 * s, MESA_TOP, 0.0))
        bridge(c, low, out, 3.6, ext_a=0.3, ext_b=0.0, solid_rails=False)
        bridge(c, out, inner, 3.6, ext_a=0.02, ext_b=0.0, rails=False)
    # Pilares de rocha entre os caminhos: tapam a vista de um caminho para o outro.
    pillars = []
    for k, (x, z, y0, y1, r) in enumerate([
        (-8.0, -14.5, -10.0, 13.0, 2.6), (-8.0, 14.5, -10.0, 12.0, 2.6),
        (-55.0, -23.0, -12.0, 11.0, 2.8), (-55.0, 23.0, -12.0, 11.5, 2.8),
    ]):
        for side in (1, -1):
            pts = spire(c, x * side, z, y0, y1, r, 500 + 2 * k + (side > 0))
            pillars.append(("pilar%d%s" % (k, "" if side > 0 else "~"), pts))
    lay.check(pillars)
    # Cobertura e o que tapa a vista em cada ilha (lado azul; espelhado).
    for side in (1, -1):
        def P(x, y, z):
            return (x * side, y, z)
        # Base: muretes e caixotes à frente do castelo.
        wall(c, P(-48.0, 0.0, -6.5), P(-48.0, 0.0, -2.5), 1.2)
        wall(c, P(-48.0, 0.0, 2.5), P(-48.0, 0.0, 6.5), 1.2)
        crate(c, P(-50.0, 0.0, -11.0), 1.3, 0.3)
        crate(c, P(-50.0, 0.0, 11.0), 1.3, -0.3)
        rock(c, P(-47.0, 0.0, -11.5), 1.6, 200 + side)
        rock(c, P(-47.0, 0.0, 11.5), 1.6, 210 + side)
        # Ilha do meio: uma ruína alta atravessada no caminho (da base não se vê o centro).
        ruin(c, P(-31.0, 1.5, -4.2), P(-31.0, 1.5, 4.2), [2.2, 3.4, 0.0, 0.0, 3.4, 2.6])
        crate(c, P(-35.0, 1.5, 4.5), 1.2)
        crate(c, P(-27.5, 1.5, -4.5), 1.2, 0.6)
        # Norte: árvore grande e pedra alta; norte alto: rochedo e muro; norte baixo: ruína.
        tree(c, P(-41.0, 0.0, -24.5), 3.2, 230 + side)
        rock(c, P(-36.0, 0.0, -19.0), 2.6, 231 + side)
        wall(c, P(-43.0, 0.0, -18.0), P(-40.0, 0.0, -17.0), 1.2)
        rock(c, P(-20.5, 2.5, -27.5), 3.0, 232 + side)
        tree(c, P(-16.0, 2.5, -32.0), 2.8, 233 + side, "conifer")
        wall(c, P(-22.5, 2.5, -31.5), P(-22.0, 2.5, -26.0), 1.2)
        ruin(c, P(-22.0, -2.0, -12.0), P(-18.0, -2.0, -15.5), [2.8, 0.0, 3.2])
        crate(c, P(-17.5, -2.0, -11.0), 1.2, 0.4)
        # Sul (espelho do norte com outra cobertura).
        tree(c, P(-41.0, 0.0, 24.5), 3.2, 240 + side, "conifer")
        rock(c, P(-36.0, 0.0, 19.0), 2.6, 241 + side)
        wall(c, P(-43.0, 0.0, 18.0), P(-40.0, 0.0, 17.0), 1.2)
        rock(c, P(-20.5, 2.5, 27.5), 3.0, 242 + side)
        crate(c, P(-16.0, 2.5, 32.0), 1.3, 0.2)
        wall(c, P(-22.5, 2.5, 31.5), P(-22.0, 2.5, 26.0), 2.6)
        ruin(c, P(-22.0, -2.0, 12.0), P(-18.0, -2.0, 15.5), [3.2, 0.0, 2.8])
        tree(c, P(-17.0, -2.0, 11.0), 2.4, 243 + side)
        # Centro, à volta da mesa: muros em ruína nas diagonais.
        ruin(c, P(-9.0, 0.0, -5.5), P(-6.0, 0.0, -8.5), [2.6, 3.2])
        ruin(c, P(-9.0, 0.0, 5.5), P(-6.0, 0.0, 8.5), [3.2, 2.6])
        crate(c, P(-10.5, 0.0, 3.0), 1.2, 0.5)
        rock(c, P(-10.5, 0.0, -3.0), 1.5, 250 + side)
    # O poleiro e a ilha do sul ao meio.
    rock(c, (-2.5, 4.5, -32.0), 1.8, 260)
    rock(c, (2.5, 4.5, -32.0), 1.8, 261)
    tree(c, (0.0, 4.5, -33.5), 3.0, 262)
    ruin(c, (-3.5, 0.5, 29.0), (3.5, 0.5, 29.0), [2.4, 3.2, 2.4])
    tree(c, (-4.0, 0.5, 31.5), 2.6, 263, "conifer")
    tree(c, (4.0, 0.5, 31.5), 2.6, 264, "conifer")
    tree(c, (0.0, MESA_TOP, 1.6), 2.2, 265)
    if STYLE == "jardim":
        # Os elementos da Ilha Jardim: cristais e arbustos com flor em cada ilha (longe dos
        # caminhos) e bocados do chão em xadrez do ringue à frente dos castelos e no alto.
        rnd = random.Random(21)
        for name, (x, z, y, rx, rz) in lay.islands.items():
            for k in range(3 if rx > 7.5 else 2):
                got = None
                for _ in range(24):
                    ang = rnd.uniform(0, math.tau)
                    f = rnd.uniform(0.4, 0.68)
                    got = _clear(x + math.cos(ang) * rx * f, z + math.sin(ang) * rz * f, 1.2)
                    if got is not None:
                        break
                if got is None:
                    continue
                if k == 0:
                    crystals(c, (got[0], y, got[1]), rnd.uniform(0.9, 1.3), seed_of(name) + k)
                else:
                    bush_flowers(c, (got[0], y, got[1]), rnd.uniform(0.6, 0.9), seed_of(name) + k)
        for s in (1, -1):
            checker(c, -48.5 * s, 0.0, 0.0, 7, 12)
        checker(c, 0.0, 4.5, -30.0, 6, 6)
        checker(c, 0.0, 0.5, 29.0, 6, 5)
    # Nuvens por baixo e à volta (só se veem).
    rng = random.Random(7)
    for k in range(16):
        x = rng.uniform(-85, 85)
        z = rng.choice([-1, 1]) * rng.uniform(34, 58) if k % 2 == 0 else rng.uniform(-45, 45)
        y = rng.uniform(-28, -14)
        cloud(c, (x, y, z), rng.uniform(4.0, 7.5), 300 + k)
    return lay


# ---------------------------------------------------------------- cena, export e renders

def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(role):
    mat = bpy.data.materials.new(role)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    rgb = hex_rgb(COLORS.get(role, "aaaaaa"))
    bsdf.inputs["Base Color"].default_value = (rgb[0] ** 2.2, rgb[1] ** 2.2, rgb[2] ** 2.2, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.85
    if role in ("crystal", "crystal2"):
        bsdf.inputs["Emission Color"].default_value = (rgb[0] ** 2.2, rgb[1] ** 2.2, rgb[2] ** 2.2, 1.0)
        bsdf.inputs["Emission Strength"].default_value = 0.9
        bsdf.inputs["Roughness"].default_value = 0.25
    return mat


def make_objects(c, guard):
    col = bpy.data.collections.new("Ilhas")
    bpy.context.scene.collection.children.link(col)
    for role, bm in c.meshes.items():
        me = bpy.data.meshes.new(role)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0005)
        bm.to_mesh(me)
        me.materials.append(material(role))
        for poly in me.polygons:
            poly.use_smooth = role in ("leaf", "leaf2", "cloud", "rock", "rock2", "shell", "trim")
        obj = bpy.data.objects.new("ilhas_" + role, me)
        col.objects.link(obj)
    merged = bmesh.new()
    for bm in c.collision:
        tmp = bpy.data.meshes.new("tmp")
        bm.to_mesh(tmp)
        merged.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
    me = bpy.data.meshes.new("colisao")
    merged.to_mesh(me)
    obj = bpy.data.objects.new("colisao-colonly", me)
    obj.hide_render = True
    col.objects.link(obj)
    # A guarda das beiras (outra camada no jogo: trava os robôs, não os tiros).
    merged = bmesh.new()
    for bm in guard:
        tmp = bpy.data.meshes.new("tmp")
        bm.to_mesh(tmp)
        merged.from_mesh(tmp)
        bpy.data.meshes.remove(tmp)
    me = bpy.data.meshes.new("guarda")
    merged.to_mesh(me)
    obj = bpy.data.objects.new("guarda-colonly", me)
    obj.hide_render = True
    col.objects.link(obj)
    return col


def export(path):
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(path), export_format="GLB", export_yup=False,
                              export_apply=True, export_materials="EXPORT")


def look(cam, pos, target):
    pos = Vector(pos)
    f = (Vector(target) - pos).normalized()
    right = f.cross(Vector((0, 1, 0))).normalized()
    up = right.cross(f).normalized()
    m = Matrix((right, up, -f)).transposed().to_4x4()
    m.translation = pos
    cam.matrix_world = m


def render(folder, shots, samples=24):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    world = bpy.data.worlds.new("ceu")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (0.42, 0.62, 0.92, 1.0)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.9
    scene.world = world
    sun_data = bpy.data.lights.new("sol", "SUN")
    sun_data.energy = 3.2
    sun = bpy.data.objects.new("sol", sun_data)
    scene.collection.objects.link(sun)
    look(sun, (40, 80, 30), (0, 0, 0))
    cam_data = bpy.data.cameras.new("camara")
    cam_data.lens = 22
    cam_data.clip_end = 600
    cam = bpy.data.objects.new("camara", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    folder.mkdir(parents=True, exist_ok=True)
    for name, pos, target in shots:
        look(cam, pos, target)
        scene.render.filepath = str(folder / (name + ".png"))
        bpy.ops.render.render(write_still=True)
        print("render", scene.render.filepath)


if __name__ == "__main__":
    STYLE = "jardim"   # o mapa ILHAS é o gémeo da Ilha Jardim do jogo
    COLORS.update(JARDIM_COLORS)
    GLASS_BRIDGES = True   # pontes com o chão de vidro (como o chão da Estação Orbital)
    clear()
    c = Collector()
    guard = []
    build(c, guard)
    make_objects(c, guard)
    export(OUTPUT)
    tris = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH" and not o.name.endswith("-colonly"))
    print("exportado", OUTPUT, "faces", tris)
    if len(sys.argv) > 1:
        render(Path(sys.argv[1]), [
            ("ilhas-1-vista-geral", (0, 100, 92), (0, -8, 0)),
            ("ilhas-2-de-cima", (0, 150, 0.1), (0, 0, 0)),
            ("ilhas-3-base-azul", (-70, 6, 9), (-30, 1.5, -2)),
            ("ilhas-4-caminho-norte", (-42, 3.5, -18), (0, 5, -30)),
            ("ilhas-5-centro", (-24, 4.5, 10), (0, 3, 0)),
        ])
