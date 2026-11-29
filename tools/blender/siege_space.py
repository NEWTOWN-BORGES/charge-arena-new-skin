"""Mapa ESPAÇO do Castle Siege: o gémeo da Estação Orbital do jogo, em órbita, em escala real
(1 unidade = 1 metro, Y para cima, como no Godot).

    python3 tools/blender/siege_space.py [pasta_dos_renders]

O traçado é o das ILHAS (siege_islands.py: as mesmas plataformas, pontes, guardas, rampas da
mesa e pilares, já provados para ninguém cair e para os bots andarem), vestido de estação: cada
plataforma é um convés de chapas claras assente num asteroide (a borda azul do casco com a risca
laranja e o rebordo branco), as pontes são passadiços de chapa com o corrimão ciano a brilhar,
os muros são barreiras brancas com o topo laranja, os caixotes são contentores, as árvores são
mastros de antenas com painéis solares e farol, os pilares são asteroides com um farol em cima e,
por baixo, flutuam asteroides. Bocados da blindagem do ringue da Estação Orbital (laranja, rosa
e creme) servem de cobertura e o convés ciano marca a frente dos castelos e os sítios altos.

As peças do jogo que ficam nas plataformas (candeeiros, radar, caixas, barris, contentores)
saem para scripts/castle_siege/siege_space_props.gd, já afastadas dos caminhos; o resto da
estação (a espinha de treliças com os painéis, os módulos, a nave, os satélites, o planeta com
anel e as estrelas) é posto pelo jogo (siege_space.gd).

Escreve art/worlds/siege_espaco.glb e, com uma pasta, renders de pré-visualização.
"""
import math
import random
import sys
from pathlib import Path

DETAIL = 0.5   # nature_parts lê isto (__main__.DETAIL)
sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import siege_islands as si  # noqa: E402
import arena_kit as ak  # noqa: E402

OUTPUT = si.ROOT / "art" / "worlds" / "siege_espaco.glb"
PROPS_OUT = si.ROOT / "scripts" / "castle_siege" / "siege_space_props.gd"
I4 = Matrix.Identity(4)

# As cores da Estação Orbital (arena_theme.gd "orbita" e arena_space.gd).
SPACE_COLORS = {
    "deck_floor": "d2d2da",                      # o convés (o chão claro da estação)
    "hull": "3a3f72",                            # a borda e o casco
    "stripe": "ff8a3d",                          # a risca laranja (deck_panel)
    "rim": "eef0f6",                             # o rebordo branco
    "aster": "a9a3c2", "aster2": "857e9f", "aster_light": "d6d1ea",   # os asteroides (as rochas do jogo)
    "grate": "8c94b4", "grate2": "a9b0cc",       # as chapas dos passadiços
    "frame": "262b45", "steel": "b7bfcf",        # a estrutura escura e o metal
    "glow": "7fe6ff", "beacon": "ff5c7a",        # o ciano que brilha e os faróis
    "block": "f4f5fa", "block_alt": "ff8a3d",    # as barreiras (block / block_alt)
    "cargo": "ff8a3d", "cells": "3558e0",        # os contentores e as células solares
    "deck": "4fc3e8", "deck2": "3fb0d6",         # o convés ciano
    "armour": "ffb04d", "armour_trim": "ff5c7a", "cushion": "ffe6bf",   # a blindagem do ringue
}
GLOW = {"glow": 1.4, "beacon": 1.6}
SMOOTH = {"aster", "aster2", "aster_light"}
METAL = {"steel", "grate", "grate2", "deck_floor", "hull", "frame"}
# Os papéis das ILHAS que mudam de nome no espaço (o resto passa como está).
RENAME = {"turf": "deck_floor", "earth": "hull", "rock": "aster", "rock2": "aster2", "crate": "cargo", "wood_dark": "frame"}


class SpaceCollector(si.Collector):
    """O Collector das ILHAS com os papéis do espaço (e uma troca à parte enquanto se faz o
    rebordo, que nas ILHAS é da cor da rocha)."""

    def __init__(self):
        super().__init__()
        self.override = {}

    def add(self, role, bm, matrix):
        super().add(self.override.get(role, RENAME.get(role, role)), bm, matrix)


def box(p, role, centre, size, basis=None):
    p.add(role, si.box_bm(centre, size, basis), I4)


# ---------------------------------------------------------------- as peças da estação

def mast(p, at, size, seed, solar=True):
    """Mastro de antenas (onde as ILHAS têm uma árvore): base escura com a risca laranja, torre
    de treliça, dois painéis solares lá em cima e o farol ciano com a antena. Devolve a altura."""
    rng = random.Random(seed)
    at = Vector(at)
    h = 2.2 + size * 0.6
    rot = Matrix.Rotation(rng.uniform(0.0, math.pi), 3, "Y")

    def put(role, centre, dims, basis=None):
        box(p, role, at + rot @ Vector(centre), dims, rot if basis is None else rot @ basis)
    put("frame", (0, 0.25, 0), (1.0, 0.5, 1.0))
    put("stripe", (0, 0.53, 0), (1.04, 0.07, 1.04))
    for sx in (-1, 1):
        for sz in (-1, 1):
            put("steel", (sx * 0.26, 0.5 + h * 0.5, sz * 0.26), (0.09, h, 0.09))
    levels = max(3, int(h / 0.95))
    for k in range(1, levels + 1):
        yy = 0.5 + h * k / levels
        for s in (-1, 1):
            put("steel", (s * 0.26, yy, 0), (0.06, 0.06, 0.6))
            put("steel", (0, yy, s * 0.26), (0.6, 0.06, 0.06))
    top = 0.5 + h
    if solar:
        tilt = Matrix.Rotation(math.radians(16), 3, "X")
        put("frame", (0, top - 0.4, 0), (0.8, 0.1, 0.1))
        for s in (-1, 1):
            put("frame", (s * 1.6, top - 0.4, 0), (2.5, 0.06, 1.3), tilt)
            put("cells", (s * 1.6, top - 0.36, 0), (2.36, 0.03, 1.16), tilt)
    put("glow", (0, top + 0.16, 0), (0.32, 0.32, 0.32))
    put("steel", (0, top + 0.75, 0), (0.05, 0.9, 0.05))
    put("beacon", (0, top + 1.24, 0), (0.15, 0.15, 0.15))
    return top + 0.3


class _Beacons:
    """Na ponta dos pilares (onde as ILHAS põem um pinheiro): um mastro com farol, sem painéis."""

    @staticmethod
    def conifer(b, seed, size):
        mast(b, (0, 0, 0), size * 0.7, seed, solar=False)


def tree(c, at, size, seed, kind="broadleaf"):
    got = si._clear(at[0], at[2], 0.7)
    if got is None:
        return
    x, y, z = got[0], at[1], got[1]
    taken((x, z), (x, z), 0.6)
    h = mast(c, (x, y, z), size, seed)
    # A torre trava (e os tiros param nela); os painéis lá em cima ficam por cima dos robôs.
    c.solid(si.box_bm(Vector((x, y + h * 0.5, z)), (0.9, h, 0.9)))


def rock(c, at, size, seed):
    got = si._clear(at[0], at[2], size * 0.85)
    if got is None:
        return
    b = si.Bounds(c, Vector((got[0], at[1], got[1])))
    ak.blob_rock(si.Scaled(b, 1.9), "aster", "aster_light", (0, 0, 0), size * 0.6, random.Random(seed))
    lo, hi = b.lo, b.hi
    taken((got[0], got[1]), (got[0], got[1]), max(hi.x - lo.x, hi.z - lo.z) * 0.5)
    c.solid(si.box_bm((lo + hi) * 0.5, ((hi.x - lo.x) * 0.8, (hi.y - lo.y) * 0.9, (hi.z - lo.z) * 0.8)))


def cloud(c, at, size, seed):
    """Por baixo das plataformas, em vez das nuvens: asteroides a flutuar (só se veem)."""
    rng = random.Random(seed)
    ak.blob_rock(si.Scaled(si.Bounds(c, Vector(at)), 1.9), "aster2", "aster", (0, 0, 0), size * 0.34, rng)
    off = Vector((rng.uniform(-1, 1) * size, rng.uniform(-0.5, 0.5) * size, rng.uniform(-1, 1) * size))
    ak.blob_rock(si.Scaled(si.Bounds(c, Vector(at) + off), 1.9), "aster", "aster_light", (0, 0, 0), size * rng.uniform(0.1, 0.16), rng)


_orig_wall = si.wall
_orig_crate = si.crate


def wall(c, a, b, height=1.2, thick=0.8, check=True):
    _orig_wall(c, a, b, height, thick, check)
    taken((a[0], a[2]), (b[0], b[2]), thick * 0.5 + 0.6)


def crate(c, at, size=1.2, yaw=0.0):
    _orig_crate(c, at, size, yaw)
    taken((at[0], at[2]), (at[0], at[2]), size * 0.75 + 0.5)


_orig_island = si.island
_orig_rim = si.rim_and_guard
_orig_material = si.material
_orig_make = si.make_objects


def island(c, cx, cz, y, rx, rz, seed, depth=None):
    """A plataforma das ILHAS (convés, borda do casco, asteroide por baixo) com a risca laranja
    a toda a volta da borda, por baixo do rebordo."""
    pts = _orig_island(c, cx, cz, y, rx, rz, seed, depth)
    n = len(pts)
    bm = bmesh.new()
    top = [bm.verts.new((cx + (px - cx) * 1.03, y - 0.4, cz + (pz - cz) * 1.03)) for px, pz in pts]
    bottom = [bm.verts.new((cx + (px - cx) * 1.03, y - 0.56, cz + (pz - cz) * 1.03)) for px, pz in pts]
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((top[i], top[j], bottom[j], bottom[i]))
    c.add("stripe", bm, I4)
    return pts


def rim_and_guard(c, guard, pts, y, mouths, cx, cz):
    c.override = {"rock2": "rim"}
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
        role = obj.name[len("ilhas_"):]
        if role in SMOOTH:
            for poly in obj.data.polygons:
                poly.use_smooth = True
    return col


def pad(c, x, y, z, w, d):
    """Um bocado do convés ciano da Estação Orbital (chapas de 1 m alternadas): só se vê."""
    nx, nz = int(w), int(d)
    for i in range(nx):
        for j in range(nz):
            px = x - w * 0.5 + i + 0.5
            pz = z - d * 0.5 + j + 0.5
            box(c, "deck" if (i + j) % 2 == 0 else "deck2", (px, y + 0.015, pz), (0.96, 0.03, 0.96))
    for s in (-1, 1):
        box(c, "stripe", (x, y + 0.02, z + s * (d * 0.5 + 0.1)), (w + 0.4, 0.04, 0.2))
        box(c, "stripe", (x + s * (w * 0.5 + 0.1), y + 0.02, z), (0.2, 0.04, d + 0.4))


TAKEN = []   # o que já está em cada plataforma: (ponto a, ponto b, raio), no chão (x, z)


def taken(a, b, r):
    TAKEN.append((Vector(a), Vector(b), r))


def _near_taken(q, r):
    for a, b, rr in TAKEN:
        u = b - a
        t = 0.0 if u.length < 1e-4 else max(0.0, min(1.0, (q - a).dot(u) / u.length_squared))
        if (q - (a + u * t)).length < r + rr + 0.5:
            return True
    return False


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
    if best[0] == "centro" and q.length < 4.5 + radius + 1.0:   # a mesa do centro
        return None
    return q.x, best[1][2], q.y


def spot(x, z, radius, along=0.0, yaw=0.0, pair=True):
    """Um sítio livre perto de (x, z) na plataforma mais próxima — e, com `pair`, o mesmo no
    lado vermelho (o espelho em X, como o resto do mapa): fora dos caminhos, dentro da
    plataforma, longe do que lá está e da mesa. Se não cabe, vai-se chegando ao centro da
    plataforma. Devolve [(x, y, z)] (ou dois, com `pair`), ou None."""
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
    rosa), dos dois lados: cobertura baixa (1,1 m). Fora dos caminhos e dentro da plataforma,
    ou não se põe."""
    got = spot(x, z, 0.6, length, yaw)
    if got is None:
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


# ---------------------------------------------------------------- as peças do jogo nas plataformas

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
             "## Gerado por tools/blender/siege_space.py: as peças da Estação Orbital nas plataformas do",
             "## mapa ESPAÇO, já fora dos caminhos — [peça, x, y, z, rumo (graus), escala, pintura].",
             "const PROPS := ["]
    for e in PROPS:
        lines.append('\t["%s", %.2f, %.2f, %.2f, %.1f, %.2f, "%s"],' % tuple(e))
    lines.append("]")
    path.write_text("\n".join(lines) + "\n")


def station(c, lay):
    """O que é só do espaço, por cima do traçado das ILHAS (lado azul, e o espelho no vermelho)."""
    walls = 0
    for s in (1, -1):
        pad(c, -48.5 * s, 0.0, 0.0, 7, 12)   # o convés ciano à frente de cada castelo
    # Bocados da blindagem do ringue, como cobertura baixa nas plataformas do lado.
    for x, z, yaw in [(-37.0, -25.5, 60.0), (-37.0, 25.5, -60.0), (-16.0, -26.0, 15.0), (-16.0, 26.0, -15.0),
                      (-34.5, -3.0, 90.0), (-21.0, -12.0, 40.0), (-21.0, 12.0, -40.0),
                      (-6.5, -7.5, 0.0), (-6.5, 7.5, 0.0)]:
        walls += ring_wall(c, x, z, yaw)
    # Candeeiros da estação nas beiras da base, das plataformas do lado e ao centro.
    for x, z in [(-52.0, -12.0), (-52.0, 12.0), (-72.0, -11.0), (-72.0, 11.0), (-42.0, -26.0), (-42.0, 26.0),
                 (-34.0, 5.5), (-19.0, -33.0), (-19.0, 33.0), (-9.5, -9.0), (-9.5, 9.0)]:
        prop("env_lamp", x, z, 0.0, 1.8, "lamp", 0.5)
    # Caixas, barris e contentores (cobertura a mais, com as cores da Estação Orbital).
    for key, x, z, yaw, scale, paint, r in [
            ("prop_crates", -41.5, -18.5, 20.0, 1.7, "crates", 1.2),
            ("prop_barrels", -41.5, 19.0, -30.0, 1.7, "barrels", 1.0),
            ("prop_container", -17.5, -15.0, 35.0, 1.8, "container", 2.1),
            ("prop_crates", -17.0, 15.0, -20.0, 1.7, "crates", 1.2),
            ("prop_barrels", -21.5, -31.0, 0.0, 1.7, "barrels", 1.0),
            ("prop_container", -57.0, -10.0, 90.0, 1.8, "container", 2.1),
            ("prop_barrels", -57.0, 10.0, 90.0, 1.7, "barrels", 1.0)]:
        prop(key, x, z, yaw, scale, paint, r)
    # No poleiro, o radar grande da estação; no sul, um contentor (são do meio: um só).
    prop("env_radar", 3.6, -33.0, 200.0, 2.0, "radar", 1.6, pair=False)
    prop("prop_container", 3.5, 31.5, 0.0, 1.8, "container", 2.1, pair=False)
    pad(c, 0.0, 4.5, -30.0, 6, 6)
    pad(c, 0.0, 0.5, 29.0, 6, 5)
    pad(c, 0.0, si.MESA_TOP, 0.0, 4, 4)
    # O que ficou perto de mais de outra coisa (para ver).
    for e in PROPS:
        q = Vector((e[1], e[3]))
        near = min(((q - (a + (b - a) * (0.0 if (b - a).length < 1e-4 else max(0.0, min(1.0, (q - a).dot(b - a) / (b - a).length_squared))))).length - rr
                    for a, b, rr in TAKEN if (a - q).length > 0.01 or (b - q).length > 0.01), default=99.0)
        if near < 1.0:
            print("perto:", e[0], e[1], e[3], round(near, 2))
    print("blindagens", walls)


# ---------------------------------------------------------------- tudo

def main():
    si.STYLE = "espaco"
    si.COLORS.update(SPACE_COLORS)
    si.ROLE_STYLE["espaco"] = {"wood_dark": "hull", "wood": "grate", "path": "grate2", "stone": "block",
                               "stone_dark": "block_alt", "post": "frame", "rail": "glow"}
    si.nat = _Beacons()
    si.tree, si.rock, si.cloud, si.island, si.wall, si.crate = tree, rock, cloud, island, wall, crate
    si.rim_and_guard, si.material, si.make_objects = rim_and_guard, material, make_objects
    si.clear()
    c = SpaceCollector()
    guard = []
    lay = si.build(c, guard)
    station(c, lay)
    si.make_objects(c, guard)
    si.export(OUTPUT)
    write_props(PROPS_OUT)

    tris = sum(len(o.data.polygons) for o in bpy.data.objects if o.type == "MESH" and not o.name.endswith("-colonly"))
    print("exportado", OUTPUT, "faces", tris, "peças", len(PROPS))
    if len(sys.argv) > 1:
        si.render(Path(sys.argv[1]), [
            ("espaco-1-vista-geral", (0, 100, 92), (0, -8, 0)),
            ("espaco-3-base-azul", (-70, 6, 9), (-30, 1.5, -2)),
            ("espaco-5-centro", (-24, 4.5, 10), (0, 3, 0)),
        ], samples=16)


if __name__ == "__main__":
    main()
