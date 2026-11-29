"""Mapa ESPAÇO do Castle Siege: o gémeo da Estação Orbital do jogo — duas naves-mãe, uma de cada
equipa, e entre elas um campo de asteroides (escala real: 1 unidade = 1 metro, Y para cima).

    python3 tools/blender/siege_space.py

Cada castelo assenta no convés de uma nave-mãe (casco branco com a risca da equipa a toda a volta,
torre de comando atrás do castelo, três motores acesos na popa, baterias nos flancos). Da proa e
dos dois flancos saem passadiços para o campo de asteroides: rochas irregulares, com crateras e
cristais a brilhar, cada uma à sua altura — em cima, o caminho alto até ao cume (o ponto mais
alto, com uma sonda de mineração); ao meio, a rocha da proa e o núcleo, onde caiu uma fragata
(sobe-se ao casco dela por rampas); em baixo, o caminho fundo, com destroços (um motor arrancado)
e uma nave pousada. Pontes de luz e passadiços, todos com o chão de vidro (vê-se o vazio por
baixo), ligam tudo, com pontes compridas de luz entre os caminhos. Asteroides grandes a flutuar entre os caminhos tapam a vista de longe.
Ao longe, a frota de cada equipa (outra nave-mãe); por baixo, mais asteroides.

Usa as peças de siege_islands.py (as pontes rentes ao chão, o rebordo e a guarda invisível nas
beiras, o afastamento da cobertura dos caminhos), com outras formas e outro traçado.

Escreve art/worlds/siege_espaco.glb e scripts/castle_siege/siege_space_props.gd (as peças do jogo
que ficam nos conveses e nos asteroides: candeeiros, contentores, barris e a nave pousada).
"""
import math
import random
import sys
from pathlib import Path

DETAIL = 0.5   # nature_parts lê isto (__main__.DETAIL)
sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector, noise  # noqa: E402

import siege_islands as si  # noqa: E402
import arena_kit as ak  # noqa: E402

OUTPUT = si.ROOT / "art" / "worlds" / "siege_espaco.glb"
PROPS_OUT = si.ROOT / "scripts" / "castle_siege" / "siege_space_props.gd"
I4 = Matrix.Identity(4)

# As cores da Estação Orbital (arena_theme.gd "orbita" e arena_space.gd).
SPACE_COLORS = {
    # as naves-mãe
    "deck_floor": "d2d2da", "hull_white": "eef0f6", "hull": "3a3f72", "bulwark": "f4f5fa",
    "team_blue": "3f8fe8", "team_red": "ff5c7a", "engine_blue": "3fd0ff", "engine_red": "ff7a3c",
    "window": "dffcff",
    # os asteroides
    "regolith": "9d96b8", "crater": "8b84aa", "crater_rim": "a9a2c6", "aster": "a9a3c2", "aster2": "7d7698",
    "aster_light": "d6d1ea", "aster_rim": "8a83a6", "crystal": "7fe6ff", "crystal2": "ff6fd8",
    # pontes, destroços e peças
    "grate": "8c94b4", "grate2": "a9b0cc", "frame": "262b45", "steel": "b7bfcf", "glow": "7fe6ff", "beacon": "ff5c7a",
    "energy": "6fe0f5", "energy2": "3fb8e0", "debris": "565b7a", "hazard": "ff8a3d", "scorch": "2a2840",
    "cargo": "ff8a3d", "deck": "4fc3e8", "deck2": "3fb0d6",
    "armour": "ffb04d", "armour_trim": "ff5c7a", "cushion": "ffe6bf",   # a blindagem do ringue
}
GLOW = {"glow": 1.4, "beacon": 1.6, "energy": 0.9, "energy2": 0.55, "engine_blue": 1.3, "engine_red": 1.3,
        "window": 1.3, "crystal": 1.1, "crystal2": 1.1}
SMOOTH = {"aster", "aster2", "aster_light", "aster_rim"}
METAL = {"steel", "grate", "grate2", "deck_floor", "hull", "hull_white", "frame", "debris"}
# Os papéis de siege_islands.py que mudam de nome no espaço (o resto passa como está).
RENAME = {"turf": "regolith", "earth": "aster", "rock": "aster", "rock2": "aster2", "crate": "cargo", "wood_dark": "frame"}

# ---------------------------------------------------------------- o traçado

# Lado azul [x, z, altura do chão, raio x, raio z]; o vermelho é o espelho em X ("~").
SIDE = {
    "nave": (-62.0, 0.0, 0.0, 23.0, 16.5),       # a nave-mãe (a forma é a do casco, SHIP)
    "proa": (-27.0, 0.0, 1.0, 7.0, 5.5),         # a rocha à frente da proa
    "norte_a": (-50.0, -31.0, 2.0, 8.0, 5.5),
    "norte_b": (-24.0, -30.0, 3.5, 7.5, 6.0),
    "sul_a": (-48.0, 30.0, -1.5, 7.5, 6.0),
    "sul_b": (-22.0, 27.0, -3.0, 7.0, 6.0),
}
MIDDLE = {
    "nucleo": (0.0, 0.0, 0.0, 15.5, 13.0),       # o asteroide do meio, com a fragata caída
    "cume": (0.0, -30.0, 4.5, 7.0, 6.5),         # o ponto mais alto
    "fundo": (0.0, 31.0, -2.0, 9.0, 7.5),        # o fundo, com a nave pousada
}
SIDE_LINKS = [("nave", "proa"), ("nave", "norte_a"), ("nave", "sul_a"), ("norte_a", "norte_b"), ("norte_b", "cume"),
              ("sul_a", "sul_b"), ("sul_b", "fundo"), ("proa", "nucleo"), ("proa", "norte_b"), ("proa", "sul_b")]
MIDDLE_LINKS = [("cume", "nucleo"), ("fundo", "nucleo")]
# O tipo de cada ponte (as outras são de luz).
LINK_STYLE = {("nave", "proa"): "gangway", ("nave", "norte_a"): "gangway", ("nave", "sul_a"): "gangway"}
# O casco da nave-mãe visto de cima (dx, dz a partir do centro do castelo; a proa para +X).
SHIP = [(-22.0, -12.5), (-18.5, -16.5), (6.0, -16.5), (16.0, -11.0), (23.0, -3.5),
        (23.0, 3.5), (16.0, 11.0), (6.0, 16.5), (-18.5, 16.5), (-22.0, 12.5)]
FRIGATE_TOP = 3.0
# Asteroides a flutuar entre os caminhos (tapam a vista; os tiros param neles): x, y, z, raio.
OCCLUDERS = [(-36.0, 3.0, -17.0, 4.2), (-36.0, 0.5, 16.5, 4.0), (-12.0, 5.0, -18.0, 3.8), (-9.5, 1.0, 19.5, 3.0)]


class SpaceCollector(si.Collector):
    """O Collector das ILHAS com os papéis do espaço (e uma troca à parte enquanto se faz o
    rebordo, que nas ILHAS é da cor da rocha)."""

    def __init__(self):
        super().__init__()
        self.override = {}

    def add(self, role, bm, matrix):
        super().add(self.override.get(role, RENAME.get(role, role)), bm, matrix)


class Xf:
    """Passa as peças com uma transformação (rodar, escalar e pôr no sítio)."""

    def __init__(self, target, m):
        self.target = target
        self.m = m

    def add(self, role, bm, matrix):
        self.target.add(role, bm, self.m @ matrix)


def box(p, role, centre, size, basis=None):
    p.add(role, si.box_bm(centre, size, basis), I4)


def cylinder(p, role, centre, axis, radius, length, segments=16):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments, radius1=radius, radius2=radius, depth=length)
    rot = Vector((0, 0, 1)).rotation_difference(Vector(axis).normalized()).to_matrix().to_4x4()
    p.add(role, bm, Matrix.Translation(Vector(centre)) @ rot)


def ball(p, role, centre, radius, segments=12):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segments, v_segments=segments // 2 + 1, radius=radius)
    p.add(role, bm, Matrix.Translation(Vector(centre)))


def fan(p, role, cx, y, cz, pts):
    """O topo plano (virado para cima) de um contorno."""
    bm = bmesh.new()
    centre = bm.verts.new((cx, y, cz))
    ring = [bm.verts.new((px, y, pz)) for px, pz in pts]
    n = len(ring)
    for i in range(n):
        bm.faces.new((centre, ring[(i + 1) % n], ring[i]))
    p.add(role, bm, I4)


def band(p, role, top, bottom):
    """A faixa (virada para fora) entre duas voltas de pontos 3D."""
    bm = bmesh.new()
    a = [bm.verts.new(v) for v in top]
    b = [bm.verts.new(v) for v in bottom]
    n = len(a)
    for i in range(n):
        bm.faces.new((a[i], a[(i + 1) % n], b[(i + 1) % n], b[i]))
    p.add(role, bm, I4)


def disc(p, role, x, y, z, r, segments=18):
    fan(p, role, x, y, z, [(x + math.cos(math.tau * i / segments) * r, z + math.sin(math.tau * i / segments) * r) for i in range(segments)])


def slab(c, pts, y):
    """A colisão do chão de uma plataforma: uma laje de 0,8 m por baixo do topo."""
    bm = bmesh.new()
    up = [bm.verts.new((px, y, pz)) for px, pz in pts]
    down = [bm.verts.new((px, y - 0.8, pz)) for px, pz in pts]
    n = len(pts)
    bm.faces.new(up[::-1])
    bm.faces.new(down)
    for i in range(n):
        bm.faces.new((up[i], up[(i + 1) % n], down[(i + 1) % n], down[i]))
    c.solid(bm)


def mirror(pts, cx=0.0):
    """O contorno espelhado em X (à volta de cx), na mesma volta (para as faces ficarem para fora)."""
    return [(2.0 * cx - x, z) for x, z in reversed(pts)]


# ---------------------------------------------------------------- as formas (contornos)

def ship_outline(cx, cz, s=1.0, k=1.0, n=72):
    pts = []
    for i in range(n):
        t = math.tau * i / n
        d = (math.cos(t), math.sin(t))
        r = si.ray_exit(SHIP, (0.0, 0.0), d)
        pts.append((cx + d[0] * r * k, cz + d[1] * r * k))
    return pts if s > 0 else mirror(pts, cx)


def rock_outline(cx, cz, rx, rz, seed, sym=False, n=48):
    """Contorno de asteroide: irregular e rodado à sua maneira. Os do meio (sym) são simétricos
    em X (o mapa é justo para as duas equipas)."""
    off = Vector((seed * 1.7, seed * 0.3, seed * 2.1))
    rot = 0.0 if sym else ((seed % 11) - 5) * 0.06
    pts = []
    for i in range(n):
        t = math.tau * i / n
        u = abs(math.cos(t)) if sym else math.cos(t)
        k = 1.0 + 0.15 * noise.noise(Vector((u * 1.2, math.sin(t) * 1.2, 0.5)) + off) + 0.05 * math.cos(2 * t + (0.0 if sym else seed))
        x, z = math.cos(t) * rx * k, math.sin(t) * rz * k
        pts.append((cx + x * math.cos(rot) - z * math.sin(rot), cz + x * math.sin(rot) + z * math.cos(rot)))
    return pts


SEEDS = {}


def outline(cx, cz, rx, rz, seed, n=44, wobble=0.07):
    name = SEEDS[seed]
    blue = name.rstrip("~")
    if name.endswith("~"):
        x, z, _, brx, brz = SIDE[blue]
        return mirror(outline(x, z, brx, brz, si.seed_of(blue)))
    if blue == "nave":
        return ship_outline(cx, cz)
    return rock_outline(cx, cz, rx, rz, seed, sym=blue in MIDDLE)


# ---------------------------------------------------------------- a nave-mãe

def mothership(c, cx, cz, y0, s, team, k=1.0, solid=True, pts=None):
    """A nave-mãe: convés plano (onde assenta o castelo), casco a descer até à quilha com a risca
    da equipa, três motores na popa, torre de comando atrás do castelo e baterias nos flancos."""
    pts = pts or ship_outline(cx, cz, s, k)
    engine = "engine_blue" if team == "team_blue" else "engine_red"
    fan(c, "deck_floor", cx, y0, cz, pts)
    profile = [(1.0, 0.0), (1.015, -0.7), (1.015, -1.5), (0.95, -2.6), (0.84, -4.4), (0.66, -6.3), (0.42, -7.9), (0.0, -8.7)]
    roles = ["hull_white", team, "hull_white", "hull", "hull", "hull", "hull"]
    rows = [[(cx + (px - cx) * sc, y0 + d * k, cz + (pz - cz) * sc) for px, pz in pts] for sc, d in profile]
    for j in range(len(rows) - 1):
        band(c, roles[j], rows[j], rows[j + 1])

    def X(dx):
        return cx + s * dx * k

    def Y(dy):
        return y0 + dy * k

    def Z(dz):
        return cz + dz * k
    # Os motores na popa (com o bocal aceso da cor da equipa).
    for dz, r in ((-7.5, 2.3), (0.0, 2.8), (7.5, 2.3)):
        cylinder(c, "hull_white", (X(-22.6), Y(-3.4), Z(dz)), (s, 0, 0), r * k, 6.4 * k)
        cylinder(c, team, (X(-20.6), Y(-3.4), Z(dz)), (s, 0, 0), r * 1.04 * k, 0.6 * k)
        cylinder(c, "frame", (X(-26.0), Y(-3.4), Z(dz)), (s, 0, 0), r * 0.9 * k, 0.6 * k)
        cylinder(c, engine, (X(-26.35), Y(-3.4), Z(dz)), (s, 0, 0), r * 0.72 * k, 0.2 * k)
    # Janelas acesas ao longo do casco (uma fila, na faixa branca de baixo).
    n = len(pts)
    for i in range(0, n, 2):
        a = Vector((cx + (pts[i][0] - cx) * 0.99, Y(-2.0), cz + (pts[i][1] - cz) * 0.99))
        nxt, prv = pts[(i + 1) % n], pts[i - 1]
        along = Vector((nxt[0] - prv[0], 0.0, nxt[1] - prv[1])).normalized()
        out = Vector((0, 1, 0)).cross(along)
        basis = Matrix((along, Vector((0, 1, 0)), along.cross(Vector((0, 1, 0))))).transposed()
        box(c, "window", a + out * 0.05, (1.0 * k, 0.35 * k, 0.14), basis)
    # A torre de comando, atrás do castelo: dois andares, janelas acesas viradas para a proa.
    box(c, "hull_white", (X(-17.0), Y(3.0), Z(0)), (7.6 * k, 6.0 * k, 9.0 * k))
    box(c, team, (X(-17.0), Y(6.05), Z(0)), (7.8 * k, 0.3 * k, 9.2 * k))
    box(c, "window", (X(-13.2), Y(4.3), Z(0)), (0.1 * k, 0.6 * k, 7.6 * k))
    box(c, "hull_white", (X(-16.8), Y(7.9), Z(0)), (5.6 * k, 3.4 * k, 7.0 * k))
    box(c, "window", (X(-14.0), Y(8.3), Z(0)), (0.1 * k, 0.8 * k, 6.2 * k))
    box(c, "frame", (X(-16.8), Y(9.75), Z(0)), (5.9 * k, 0.3 * k, 7.3 * k))
    for dz in (-2.6, 2.6):
        box(c, "steel", (X(-18.6), Y(11.3), Z(dz)), (0.14 * k, 2.8 * k, 0.14 * k))
        box(c, "beacon", (X(-18.6), Y(12.8), Z(dz)), (0.3 * k, 0.3 * k, 0.3 * k))
    # As baterias nos flancos, por baixo do convés (só se veem).
    for sz in (-1.0, 1.0):
        box(c, "hull", (X(-8.0), Y(-1.9), Z(sz * 19.0)), (14.0 * k, 1.6 * k, 5.5 * k))
        box(c, team, (X(-8.0), Y(-1.05), Z(sz * 19.0)), (14.2 * k, 0.16 * k, 5.6 * k))
        for dx in (-12.5, -3.5):
            ball(c, "hull_white", (X(dx), Y(-0.9), Z(sz * 19.6)), 1.25 * k)
            for bx in (-0.35, 0.35):
                box(c, "steel", (X(dx + bx), Y(-0.6), Z(sz * 21.4)), (0.22 * k, 0.22 * k, 3.0 * k))
    if not solid:
        return
    c.solid(si.box_bm((X(-17.0), Y(3.0), Z(0)), (7.6, 6.0, 9.0)))
    c.solid(si.box_bm((X(-16.8), Y(7.9), Z(0)), (5.6, 3.4, 7.0)))
    # Luzes de pista nas beiras do convés.
    for dx in range(-16, 15, 4):
        for sz in (-1.0, 1.0):
            box(c, "glow", (X(dx), Y(0.03), Z(sz * 15.2)), (0.5, 0.06, 0.25))


# ---------------------------------------------------------------- os asteroides

def asteroid(c, cx, cz, y, pts, seed):
    """Asteroide: chão de pó de rocha com crateras, os lados irregulares e tortos até um fundo
    redondo (não em bico, como as ilhas) e cristais a brilhar espetados nos lados."""
    rng = random.Random(seed)
    n = len(pts)
    fan(c, "regolith", cx, y, cz, pts)
    rx = max(abs(px - cx) for px, _ in pts)
    rz = max(abs(pz - cz) for _, pz in pts)
    depth = (rx + rz) * 0.6
    off = Vector((seed * 0.9, 1.3, seed * 0.4))
    drift = Vector((rng.uniform(-1, 1), 0.0, rng.uniform(-1, 1))) * (depth * 0.14)
    profile = [(1.0, 0.0), (1.04, -0.5), (1.0, -1.3), (0.95, -0.22), (0.86, -0.4), (0.74, -0.57), (0.58, -0.72), (0.4, -0.85), (0.2, -0.95), (0.0, -1.0)]
    rows = []
    for j, (scale, d) in enumerate(profile):
        yy = y + (d if j < 3 else d * depth)
        f = 0.0 if j < 3 else (j - 2) / (len(profile) - 3)
        row = []
        for i, (px, pz) in enumerate(pts):
            t = math.tau * i / n
            wob = 1.0 if j < 2 else 1.0 + 0.22 * noise.noise(Vector((math.cos(t) * 2.4, yy * 0.18, math.sin(t) * 2.4)) + off)
            row.append((cx + (px - cx) * scale * wob + drift.x * f, yy, cz + (pz - cz) * scale * wob + drift.z * f))
        rows.append(row)
    for j in range(len(rows) - 1):
        band(c, "aster_rim" if j < 2 else ("aster" if j < 6 else "aster2"), rows[j], rows[j + 1])
    # Cristais espetados nos lados, virados para fora.
    for _ in range(rng.randint(2, 4)):
        j = rng.choice([3, 4, 5])
        i = rng.randrange(n)
        p = Vector(rows[j][i])
        out = Vector((p.x - cx, 0.0, p.z - cz)).normalized()
        axis = (out * 0.85 + Vector((0.0, 0.3, 0.0))).normalized()
        m = Matrix.Translation(p - out * 0.3) @ Vector((0, 1, 0)).rotation_difference(axis).to_matrix().to_4x4() @ Matrix.Scale(2.0, 4)
        ak.crystal(Xf(c, m), (0, 0, 0), rng.uniform(0.8, 1.4), rng, "crystal" if rng.random() < 0.6 else "crystal2")
    # Crateras pequenas no chão (só se veem), sem se tocarem.
    holes = []
    for _ in range(rng.randint(1, 2)):
        for _ in range(30):
            a = rng.uniform(0.0, math.tau)
            f = rng.uniform(0.2, 0.6)
            qx, qz = cx + math.cos(a) * rx * f, cz + math.sin(a) * rz * f
            if si._inside(pts, qx, qz) and all(math.hypot(qx - hx, qz - hz) > 3.5 for hx, hz in holes):
                holes.append((qx, qz))
                r = rng.uniform(0.5, 1.1)
                disc(c, "crater_rim", qx, y + 0.012, qz, r * 1.2)
                disc(c, "crater", qx, y + 0.02, qz, r)
                break


def floater(c, at, r, seed, solid=False, subdivisions=2):
    """Um asteroide solto (a flutuar): uma bola amolgada, achatada à sua maneira, com cristais."""
    rng = random.Random(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdivisions, radius=r)
    off = Vector((seed * 0.37, seed * 0.11, seed * 0.73))
    squash = Vector((rng.uniform(0.95, 1.3), rng.uniform(0.7, 1.0), rng.uniform(0.95, 1.3)))
    for v in bm.verts:
        k = 1.0 + 0.28 * noise.noise(v.co * (1.1 / r) + off) + 0.1 * noise.noise(v.co * (2.7 / r) + off * 2.0)
        v.co = Vector((v.co.x * squash.x, v.co.y * squash.y, v.co.z * squash.z)) * k
    turn = Matrix.Rotation(rng.uniform(0, math.tau), 4, "Y") @ Matrix.Rotation(rng.uniform(-0.4, 0.4), 4, "X")
    c.add("aster" if seed % 2 == 0 else "aster2", bm, Matrix.Translation(Vector(at)) @ turn)
    top = Vector(at) + Vector((0.0, r * squash.y * 0.8, 0.0))
    ak.crystal(Xf(c, Matrix.Translation(top) @ Matrix.Scale(2.0, 4)), (0, 0, 0), r * 0.3, rng, "crystal" if seed % 3 else "crystal2")
    if solid:
        c.solid(si.box_bm(Vector(at), (r * 1.7 * squash.x, r * 1.6 * squash.y, r * 1.7 * squash.z)))
    return [(at[0] + math.cos(a) * r * 1.3, at[2] + math.sin(a) * r * 1.3) for a in [math.tau * i / 12 for i in range(12)]]


# ---------------------------------------------------------------- pontes

BRIDGE = {"style": "energy"}
# As pontes têm todas o chão de vidro do campo da Estação Orbital (placas hexagonais: vê-se o vazio
# por baixo); muda a viga das beiras: de metal nos passadiços das naves, acesa nas pontes de luz.
STYLES = {
    "gangway": {"beam": "hull", "post": "frame", "rail": "glow"},
    "energy": {"beam": "energy", "post": "frame", "rail": "glow"},
}


def glass_deck(c, a, b, width, ext_a, ext_b, beam):
    """O chão de uma ponte em vidro, como o campo da Estação Orbital do jogo (as placas
    hexagonais são do material, no jogo): a placa de vidro rente ao topo da colisão, duas vigas
    nas beiras e, ao longo delas, os dois tubos das beiras (no visual neon, acesos como os do
    ringue: ciano por dentro, rosa por fora)."""
    f, side, up, length = si.frame_from(a, b)
    basis = Matrix((side, up, f)).transposed()
    run = length + ext_a + ext_b
    centre = (a + b) * 0.5 + f * ((ext_b - ext_a) * 0.5)
    box(c, "glass", centre - up * 0.03, (width - 0.5, 0.06, run), basis)
    for s in (-1, 1):
        box(c, beam, centre + side * (width * 0.5 - 0.14) * s - up * 0.09, (0.28, 0.2, run), basis)
        box(c, "glass_edge", centre + side * (width * 0.5 - 0.31) * s + up * 0.012, (0.07, 0.05, run), basis)
        box(c, "glass_edge2", centre + side * (width * 0.5 - 0.12) * s + up * 0.03, (0.05, 0.05, run), basis)


def bridge(c, a, b, width=4.4, rails=True, ext_a=0.3, ext_b=0.3, solid_rails=True):
    """A ponte de siege_islands.py (a mesma colisão) com o chão de vidro e a moldura do estilo do
    momento: passadiço (das naves) ou ponte de luz (entre asteroides)."""
    st = STYLES[BRIDGE["style"]]
    a = Vector(a)
    b = Vector(b)
    f, side, up, length = si.frame_from(a, b)
    basis = Matrix((side, up, f)).transposed()
    mid = (a + b) * 0.5
    c.solid(si.box_bm(mid - up * 0.18 + f * ((ext_b - ext_a) * 0.5), (width, 0.36, length + ext_a + ext_b), basis))
    glass_deck(c, a, b, width, ext_a, ext_b, st["beam"])
    if not rails:
        return
    for s in (-1, 1):
        edge = side * (width * 0.5 - 0.08) * s
        posts = max(2, int(length / 2.2) + 1)
        for k in range(posts):
            box(c, st["post"], a + (b - a) * (k / (posts - 1)) + edge + up * 0.5, (0.16, 1.0, 0.16), basis)
        box(c, st["rail"], mid + edge + up * 1.0, (0.12, 0.12, length), basis)
        if solid_rails:
            c.solid(si.box_bm(mid + edge + up * 0.55, (0.2, 1.1, length), basis))


def style_of(a, b):
    key = (a.rstrip("~"), b.rstrip("~"))
    return LINK_STYLE.get(key, LINK_STYLE.get(key[::-1], "energy"))


# ---------------------------------------------------------------- cobertura e peças

TAKEN = []   # o que já está em cada sítio: (ponto a, ponto b, raio), no chão (x, z)


def taken(a, b, r):
    TAKEN.append((Vector(a), Vector(b), r))


def _near_taken(q, r):
    for a, b, rr in TAKEN:
        u = b - a
        t = 0.0 if u.length < 1e-4 else max(0.0, min(1.0, (q - a).dot(u) / u.length_squared))
        if (q - (a + u * t)).length < r + rr + 0.5:
            return True
    return False


_orig_wall = si.wall
_orig_crate = si.crate
_orig_rim = si.rim_and_guard
_orig_material = si.material
_orig_make = si.make_objects


def wall(c, a, b, height=1.2, thick=0.8, check=True):
    _orig_wall(c, a, b, height, thick, check)
    taken((a[0], a[2]), (b[0], b[2]), thick * 0.5 + 0.6)


def crate(c, at, size=1.2, yaw=0.0):
    _orig_crate(c, at, size, yaw)
    taken((at[0], at[2]), (at[0], at[2]), size * 0.75 + 0.5)


def walls_as(body, top):
    """De que são os muros a seguir (destroços nos asteroides)."""
    si.ROLE_STYLE["espaco"]["stone"] = body
    si.ROLE_STYLE["espaco"]["stone_dark"] = top


def boulder(c, x, y, z, size, seed):
    got = si._clear(x, z, size * 0.85)
    if got is None:
        return
    b = si.Bounds(c, Vector((got[0], y, got[1])))
    ak.blob_rock(si.Scaled(b, 1.9), "aster", "aster_light", (0, 0, 0), size * 0.6, random.Random(seed))
    lo, hi = b.lo, b.hi
    c.solid(si.box_bm((lo + hi) * 0.5, ((hi.x - lo.x) * 0.8, (hi.y - lo.y) * 0.9, (hi.z - lo.z) * 0.8)))
    taken((got[0], got[1]), (got[0], got[1]), max(hi.x - lo.x, hi.z - lo.z) * 0.5)


def crystal_cover(c, x, y, z, size, seed):
    """Um molho de cristais grandes (brilham; tapam e travam)."""
    got = si._clear(x, z, size * 0.9)
    if got is None:
        return
    rng = random.Random(seed)
    b = si.Bounds(c, Vector((got[0], y, got[1])))
    for k in range(2):
        ak.crystal(si.Scaled(b, 2.0), (rng.uniform(-0.2, 0.2) * size, 0, rng.uniform(-0.2, 0.2) * size), size, rng,
                   "crystal" if (seed + k) % 2 == 0 else "crystal2")
    lo, hi = b.lo, b.hi
    c.solid(si.box_bm((lo + hi) * 0.5, ((hi.x - lo.x) * 0.7, (hi.y - lo.y) * 0.85, (hi.z - lo.z) * 0.7)))
    taken((got[0], got[1]), (got[0], got[1]), max(hi.x - lo.x, hi.z - lo.z) * 0.45)


def nacelle(c, x, y, z, s):
    """Um motor arrancado de uma nave, caído de lado (tapa um robô agachado)."""
    got = si._clear(x, z, 2.7)
    if got is None:
        return
    at = Vector((got[0], y + 1.15, got[1]))
    axis = Vector((s, 0.0, 0.25)).normalized()
    cylinder(c, "hull_white", at, axis, 1.15, 5.0)
    cylinder(c, "hazard", at + axis * 1.2, axis, 1.2, 0.5)
    cylinder(c, "frame", at - axis * 2.6, axis, 1.05, 0.5)
    cylinder(c, "scorch", at - axis * 2.9, axis, 0.85, 0.2)
    basis = Matrix((axis.cross(Vector((0, 1, 0))).normalized(), Vector((0, 1, 0)), axis)).transposed()
    c.solid(si.box_bm(at, (2.3, 2.3, 5.0), basis))
    taken((at.x - axis.x * 2.5, at.z - axis.z * 2.5), (at.x + axis.x * 2.5, at.z + axis.z * 2.5), 1.2)


def rig(c, x, y, z):
    """A sonda de mineração no cume: quatro pernas, a plataforma, o motor e a broca acesa."""
    for sx in (-1, 1):
        for sz in (-1, 1):
            box(c, "steel", (x + sx * 1.1, y + 1.6, z + sz * 1.1), (0.25, 3.2, 0.25))
    box(c, "frame", (x, y + 3.3, z), (2.8, 0.25, 2.8))
    box(c, "hazard", (x, y + 3.48, z), (2.9, 0.1, 2.9))
    box(c, "hull_white", (x, y + 4.6, z), (1.5, 2.2, 1.5))
    box(c, "glow", (x, y + 1.0, z), (0.6, 2.0, 0.6))
    box(c, "steel", (x, y + 6.3, z), (0.15, 1.2, 0.15))
    box(c, "beacon", (x, y + 7.0, z), (0.3, 0.3, 0.3))
    c.solid(si.box_bm((x, y + 2.2, z), (2.6, 4.4, 2.6)))
    taken((x, z), (x, z), 1.5)


def frigate(c):
    """A fragata caída no núcleo, deitada ao comprido (em Z): o casco é chão alto (a 3 m), com
    uma rampa de cada lado (em X), uma torreta partida e a ponte de comando amolgada por cima, o
    nariz em cunha a norte e os motores a sul."""
    t = FRIGATE_TOP
    box(c, "hull_white", (0.0, t * 0.5 - 0.3, 0.0), (5.6, t + 0.6, 10.0))
    box(c, "hull", (0.0, 0.25, 0.0), (6.4, 1.3, 10.4))
    box(c, "hazard", (0.0, t - 0.35, 0.0), (5.7, 0.18, 10.1))
    for sx in (-1, 1):
        for zz, h in ((-2.5, 1.2), (1.5, 0.9), (3.8, 1.5)):
            box(c, "scorch", (sx * 2.82, t - 1.4, zz), (0.06, h, 1.6))
    # O nariz em cunha (mais baixo do que o convés).
    bm = bmesh.new()
    v = [bm.verts.new(p) for p in ((-2.8, -0.3, -5.0), (2.8, -0.3, -5.0), (2.8, t - 0.6, -5.0), (-2.8, t - 0.6, -5.0),
                                   (-0.6, -0.3, -7.2), (0.6, -0.3, -7.2), (0.6, 0.9, -7.2), (-0.6, 0.9, -7.2))]
    for face in ((0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)):
        bm.faces.new([v[i] for i in face])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    c.add("hull_white", bm, I4)
    c.solid(si.box_bm((0.0, 0.6, -6.0), (3.6, 1.8, 2.2)))
    # Os motores (um arrancado: é o que está caído no fundo).
    cylinder(c, "hull_white", (-1.5, 1.4, 5.9), (0, 0, 1), 1.1, 2.2)
    cylinder(c, "frame", (-1.5, 1.4, 7.05), (0, 0, 1), 0.95, 0.2)
    box(c, "scorch", (1.5, 1.4, 5.15), (2.0, 2.0, 0.3))
    c.solid(si.box_bm((-1.5, 1.4, 6.0), (2.2, 2.2, 2.2)))
    # O casco é chão: anda-se por cima.
    c.solid(si.box_bm((0.0, t * 0.5 - 0.3, 0.0), (5.6, t + 0.6, 10.0)))
    # Por cima: a torreta partida (a norte) e a ponte de comando amolgada (a sul): cobertura.
    box(c, "hull_white", (0.0, t + 0.5, -3.5), (1.6, 1.0, 1.6))
    box(c, "steel", (0.0, t + 0.8, -4.9), (0.25, 0.25, 1.8))
    box(c, "hull", (0.0, t + 0.7, 3.5), (2.6, 1.4, 1.8))
    box(c, "window", (0.0, t + 1.0, 2.58), (2.0, 0.35, 0.06))
    c.solid(si.box_bm((0.0, t + 0.5, -3.5), (1.6, 1.0, 1.6)))
    c.solid(si.box_bm((0.0, t + 0.7, 3.5), (2.6, 1.4, 1.8)))
    # As rampas (como as da mesa das ILHAS: acabam num patamar rente ao convés).
    BRIDGE["style"] = "gangway"
    for s in (-1, 1):
        low = Vector((-11.5 * s, 0.0, 0.0))
        out = Vector((-4.4 * s, t, 0.0))
        inner = Vector((-2.6 * s, t, 0.0))
        bridge(c, low, out, 3.6, ext_a=0.3, ext_b=0.0, solid_rails=False)
        bridge(c, out, inner, 3.6, ext_a=0.02, ext_b=0.0, rails=False)
    taken((-11.5, 0.0), (11.5, 0.0), 2.0)
    taken((0.0, -7.2), (0.0, 7.2), 3.4)


def pad(c, x, y, z, w, d):
    """Um bocado do convés ciano da Estação Orbital (chapas de 1 m alternadas): só se vê."""
    for i in range(int(w)):
        for j in range(int(d)):
            box(c, "deck" if (i + j) % 2 == 0 else "deck2", (x - w * 0.5 + i + 0.5, y + 0.015, z - d * 0.5 + j + 0.5), (0.96, 0.03, 0.96))
    for s in (-1, 1):
        box(c, "hazard", (x, y + 0.02, z + s * (d * 0.5 + 0.1)), (w + 0.4, 0.04, 0.2))
        box(c, "hazard", (x + s * (w * 0.5 + 0.1), y + 0.02, z), (0.2, 0.04, d + 0.4))


def _spot_ok(q, radius, along, yaw):
    """None se não cabe; senão (x, y, z) já afastado dos caminhos."""
    lay = si._LAY
    rot = Matrix.Rotation(math.radians(yaw), 3, "Y")
    tip = rot @ Vector((along * 0.5, 0, 0))
    pts = [q + Vector((tip.x, tip.z)) * f for f in (-1, 0, 1)] if along > 0 else [q]
    off = si._offset(pts, radius)
    if off is None:
        return None
    if any(_near_taken(pt + off, radius) for pt in pts):
        return None
    q = q + off
    best = min(lay.islands.items(), key=lambda kv: ((q.x - kv[1][0]) / kv[1][3]) ** 2 + ((q.y - kv[1][1]) / kv[1][4]) ** 2)
    return q.x, best[1][2], q.y


def spot(x, z, radius, along=0.0, yaw=0.0, pair=True):
    """Um sítio livre perto de (x, z) — e, com `pair`, o mesmo no lado vermelho (o espelho em X):
    fora dos caminhos, dentro da plataforma e longe do que lá está. Se não cabe, vai-se chegando
    ao centro da plataforma. Devolve [(x, y, z)] (ou dois, com `pair`), ou None."""
    lay = si._LAY
    best = min(lay.islands.items(), key=lambda kv: ((x - kv[1][0]) / kv[1][3]) ** 2 + ((z - kv[1][1]) / kv[1][4]) ** 2)
    cx, cz = best[1][0], best[1][1]
    for k in range(9):
        q = Vector((x, z)).lerp(Vector((cx, cz)), k * 0.06)
        a = _spot_ok(q, radius, along, yaw)
        if a is None:
            continue
        if not pair:
            return [a]
        b = _spot_ok(Vector((-q.x, q.y)), radius, along, -yaw)
        if b is not None and abs(a[1] - b[1]) < 0.01:
            return [a, b]
    return None


def ring_wall(c, x, z, yaw, length=3.2):
    """Um bocado da blindagem do ringue da Estação Orbital (laranja, almofada creme, remate
    rosa), dos dois lados: cobertura baixa (1,1 m)."""
    got = spot(x, z, 0.6, length, yaw)
    if got is None:
        print("sem sítio: blindagem", x, z)
        return 0
    for g, w in zip(got, (yaw, -yaw)):
        rot = Matrix.Rotation(math.radians(w), 3, "Y")
        at = Vector((g[0], g[1] + 0.55, g[2]))
        box(c, "armour", at, (length, 1.1, 0.7), rot)
        for s in (-1, 1):
            box(c, "cushion", at + rot @ Vector((0, 0.05, s * 0.37)), (length - 0.3, 0.34, 0.06), rot)
            box(c, "armour_trim", at + rot @ Vector((s * (length * 0.5 - 0.15), 0.0, 0)), (0.3, 1.16, 0.76), rot)
        box(c, "armour_trim", at + rot @ Vector((0, 0.6, 0)), (length + 0.1, 0.14, 0.78), rot)
        c.solid(si.box_bm(at, (length, 1.1, 0.7), rot))
        tip = rot @ Vector((length * 0.5, 0, 0))
        taken((g[0] - tip.x, g[2] - tip.z), (g[0] + tip.x, g[2] + tip.z), 0.4)
    return 2


PROPS = []


def prop(key, x, z, yaw, scale, paint, radius, pair=True):
    """Uma peça do jogo numa plataforma (e a sua gémea no lado vermelho), num sítio livre."""
    got = spot(x, z, radius, pair=pair)
    if got is None:
        print("sem sítio:", key, x, z)
        return 0
    for g, w in zip(got, (yaw, 180.0 - yaw)):
        PROPS.append([key, round(g[0], 2), round(g[1], 2), round(g[2], 2), round(w, 1), scale, paint])
        taken((g[0], g[2]), (g[0], g[2]), radius)
    return len(got)


def write_props(path):
    lines = ["extends RefCounted",
             "## Gerado por tools/blender/siege_space.py: as peças da Estação Orbital nos conveses e nos",
             "## asteroides do mapa ESPAÇO, já fora dos caminhos — [peça, x, y, z, rumo (graus), escala, pintura].",
             "const PROPS := ["]
    for e in PROPS:
        lines.append('\t["%s", %.2f, %.2f, %.2f, %.1f, %.2f, "%s"],' % tuple(e))
    lines.append("]")
    path.write_text("\n".join(lines) + "\n")


# ---------------------------------------------------------------- tudo

def rim_and_guard(c, guard, pts, y, mouths, cx, cz, role):
    c.override = {"rock2": role}
    _orig_rim(c, guard, pts, y, mouths, cx, cz)
    c.override = {}


def material(role):
    mat = _orig_material(role)
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    if role in GLOW:
        rgb = si.hex_rgb(si.COLORS[role])
        bsdf.inputs["Emission Color"].default_value = (rgb[0] ** 2.2, rgb[1] ** 2.2, rgb[2] ** 2.2, 1.0)
        bsdf.inputs["Emission Strength"].default_value = GLOW[role]
    elif role in METAL:
        bsdf.inputs["Roughness"].default_value = 0.55
        bsdf.inputs["Metallic"].default_value = 0.25
    return mat


def make_objects(c, guard):
    col = _orig_make(c, guard)
    for obj in col.objects:
        if obj.name[len("ilhas_"):] in SMOOTH:
            for poly in obj.data.polygons:
                poly.use_smooth = True
    return col


def build(c, guard):
    lay = si.Layout()
    si._LAY = lay
    for s in (1, -1):
        lay.corridors.append((Vector((-52.5 * s, 0.0)), Vector((-39.0 * s, 0.0)), 2.2))       # portão → proa
        for zz in (-1, 1):
            lay.corridors.append((Vector((-52.5 * s, 0.0)), Vector((-55.0 * s, 15.0 * zz)), 1.8))   # portão → flancos
        lay.corridors.append((Vector((-15.5 * s, 0.0)), Vector((-3.0 * s, 0.0)), 2.4))        # rampas da fragata
    for name, (x, z, y, rx, rz) in lay.islands.items():
        pts = lay.outlines[name]
        slab(c, pts, y)
        if name.rstrip("~") == "nave":
            mothership(c, x, z, y, 1.0 if x < 0 else -1.0, "team_blue" if x < 0 else "team_red", pts=pts)
            rim_and_guard(c, guard, pts, y, lay.mouths[name], x, z, "bulwark")
        else:
            asteroid(c, x, z, y, pts, si.seed_of(name))
            rim_and_guard(c, guard, pts, y, lay.mouths[name], x, z, "aster_rim")
    for a, b, ia, ib in lay.bridges:
        BRIDGE["style"] = style_of(ia, ib)
        si.span(c, guard, a, b, si.BRIDGE_WIDTH)
    frigate(c)
    shapes = []
    for k, (x, y, z, r) in enumerate(OCCLUDERS):
        for s in (1, -1):
            shapes.append(("flutua%d%s" % (k, "" if s > 0 else "~"), floater(c, (x * s, y, z), r, 600 + k * 2 + (s > 0), solid=True)))
    lay.check(shapes)
    # O convés das naves: o convés ciano e a blindagem do ringue à frente do portão, contentores.
    for s in (1, -1):
        pad(c, -48.5 * s, 0.0, 0.0, 7, 12)
    ring_wall(c, -49.5, -4.6, 90.0)
    ring_wall(c, -49.5, 4.6, 90.0)
    walls_as("debris", "hazard")
    for s in (1, -1):
        def P(x, y, z):
            return (x * s, y, z)
        crate(c, P(-45.5, 0.0, -7.5), 1.4, 0.2)
        crate(c, P(-45.5, 0.0, 7.5), 1.4, -0.2)
        crate(c, P(-67.5, 0.0, -13.0), 1.3, 0.1)
        crate(c, P(-67.5, 0.0, 13.0), 1.3, -0.1)
        # A rocha da proa.
        boulder(c, *P(-30.0, 1.0, -3.2), 1.6, 700 + s)
        crystal_cover(c, *P(-24.0, 1.0, 3.4), 1.3, 702 + s)
        wall(c, P(-30.5, 1.0, 2.6), P(-29.0, 1.0, 4.6), 1.2)
        # O caminho alto.
        boulder(c, *P(-53.5, 2.0, -33.0), 2.2, 710 + s)
        crystal_cover(c, *P(-46.0, 2.0, -33.5), 1.4, 712 + s)
        si.ruin(c, P(-50.5, 2.0, -27.8), P(-47.0, 2.0, -28.4), [2.4, 0.0, 2.8])
        boulder(c, *P(-21.0, 3.5, -33.5), 2.0, 720 + s)
        si.ruin(c, P(-27.5, 3.5, -33.5), P(-28.0, 3.5, -28.0), [2.6, 0.0, 2.2])
        crystal_cover(c, *P(-20.0, 3.5, -26.5), 1.2, 722 + s)
        # O caminho fundo.
        boulder(c, *P(-51.5, -1.5, 32.0), 2.0, 730 + s)
        crystal_cover(c, *P(-45.0, -1.5, 33.0), 1.3, 732 + s)
        crate(c, P(-48.5, -1.5, 26.5), 1.3, 0.4)
        nacelle(c, *P(-23.0, -3.0, 30.5), s)
        boulder(c, *P(-19.0, -3.0, 23.5), 1.6, 740 + s)
        # O núcleo, à volta da fragata; o fundo; o cume.
        for zz in (-1, 1):
            crystal_cover(c, *P(-9.5, 0.0, 7.5 * zz), 1.2, 750 + s + zz)
            boulder(c, *P(-12.0, 0.0, 4.2 * zz), 1.5, 760 + s + zz)
        si.ruin(c, P(-5.5, -2.0, 33.5), P(-3.5, -2.0, 36.0), [2.6, 2.2])
        crystal_cover(c, *P(-3.6, 4.5, -26.8), 1.1, 770 + s)
    rig(c, 0.0, 4.5, -33.0)
    # As peças do jogo (aos pares, nos dois lados).
    for x, z in [(-80.5, -13.5), (-80.5, 13.5), (-41.5, -5.0), (-41.5, 5.0), (-55.5, -29.0), (-53.5, 28.0),
                 (-29.5, -27.0), (-26.0, 23.5)]:
        prop("env_lamp", x, z, 0.0, 1.4, "lamp", 0.5)
    prop("prop_container", -74.0, -13.5, 0.0, 1.8, "container", 2.1)
    prop("prop_container", -74.0, 13.5, 0.0, 1.8, "container", 2.1)
    prop("prop_barrels", -58.5, -13.5, 90.0, 1.7, "barrels", 1.0)
    prop("prop_barrels", -58.5, 13.5, 90.0, 1.7, "barrels", 1.0)
    prop("env_shuttle", 0.0, 34.5, 90.0, 1.6, "shuttle", 3.0, pair=False)
    # Lá em baixo, asteroides soltos (só se veem); ao longe, a frota de cada equipa.
    rng = random.Random(7)
    for k in range(18):
        at = (rng.uniform(-90, 90), rng.uniform(-34, -14), rng.uniform(-52, 52))
        floater(c, at, rng.uniform(2.0, 6.0), 800 + k, subdivisions=1 if k % 2 else 2)
    mothership(c, -70.0, -150.0, 24.0, 1.0, "team_blue", k=1.5, solid=False)
    mothership(c, 90.0, 150.0, 14.0, -1.0, "team_red", k=1.5, solid=False)
    print("peças", len(PROPS))
    return lay


def main():
    si.STYLE = "espaco"
    si.COLORS.update(SPACE_COLORS)
    si.ROLE_STYLE["espaco"] = {"wood_dark": "hull", "wood": "grate", "path": "grate2", "stone": "debris",
                               "stone_dark": "hazard", "post": "frame", "rail": "glow"}
    si.SIDE, si.MIDDLE, si.SIDE_LINKS, si.MIDDLE_LINKS = SIDE, MIDDLE, SIDE_LINKS, MIDDLE_LINKS
    names = list(si.all_islands())
    SEEDS.update({si.seed_of(n): n for n in names})
    assert len(SEEDS) == len(names), "duas plataformas com a mesma semente"
    si.outline, si.bridge, si.wall, si.crate = outline, bridge, wall, crate
    si.material, si.make_objects = material, make_objects
    si.clear()
    c = SpaceCollector()
    guard = []
    build(c, guard)
    si.make_objects(c, guard)
    si.export(OUTPUT)
    write_props(PROPS_OUT)
    tris = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH" and not o.name.endswith("-colonly"))
    print("exportado", OUTPUT, "faces", tris)


if __name__ == "__main__":
    main()
