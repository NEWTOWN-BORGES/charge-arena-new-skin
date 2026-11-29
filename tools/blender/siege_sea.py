"""Mapa SUBMARINA do Castle Siege: o gémeo da Base Submarina do jogo, no fundo do mar, em escala
real (1 unidade = 1 metro, Y para cima), mais compacto (2 contra 2: encontram-se mais).

    python3 tools/blender/siege_sea.py

Escreve art/worlds/siege_submarina.glb (o fundo de areia e os recifes, numa malha com a cor nos
vértices; a colisão e a guarda das bordas em objetos "-colonly") e
scripts/castle_siege/siege_sea_props.gd (onde ficam as peças da Base Submarina, que o jogo monta
com as peças e as cores da arena original: algas, corais, bolhas, cardumes, o submarino, as
cúpulas, o sonar, a âncora, a carga afundada, os holofotes).

O mapa (azul em -X, vermelho em +X, espelhado): cada castelo num convés amarelo com a orla às
riscas; três trilhos de areia separados por paredões de recife (turquesa) com passagens — o de
cima por um bosque de algas altas (escondem; o submarino paira por cima), o do meio em areia
aberta até às cúpulas do centro, o de baixo por um recife de corais com a âncora e a carga
afundada. As bordas sobem em recife e têm uma guarda invisível.
"""
import math
import random
import sys
from pathlib import Path

DETAIL = 0.5
sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector, noise  # noqa: E402

import siege_islands as si  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "art" / "worlds" / "siege_submarina.glb"
PROPS = ROOT / "scripts" / "castle_siege" / "siege_sea_props.gd"
HALF_X, HALF_Z = 70.0, 42.0
PLAY_X, PLAY_Z = 64.0, 36.0
CASTLE_X = 48.0
PLAZA = 15.0
STEP = 1.25

# As cores da Base Submarina do jogo (arena_theme.gd: oceano).
si.COLORS.update({
    "armour_s": "ff8f70", "trim_s": "ffd23f", "cushion_s": "ffd9cc",
})

LANES = [
    [(-38, -6), (-30, -20), (-14, -23), (0, -22)],      # cima: o bosque de algas
    [(-36, 0), (-18, 2), (0, 0)],                        # meio: areia aberta até às cúpulas
    [(-38, 6), (-30, 20), (-14, 23), (0, 22)],           # baixo: o recife de corais
]
LINKS = [
    [(-22, -21), (-20, -10), (-18, 2)],                  # passagens nos paredões
    [(-22, 21), (-20, 10), (-18, 2)],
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


def ridge(x, z):
    """Os paredões de recife entre os trilhos (z ≈ ±11,5), de |x| 7 a 38."""
    ax, az = abs(x), abs(z)
    band = max(0.0, 1.0 - abs(az - 11.5) / 3.4)
    along = smooth(6.0, 10.0, ax) * (1.0 - smooth(34.0, 40.0, ax))
    return 5.2 * band ** 0.7 * along


def height(x, z):
    ax = abs(x)
    dunes = 0.9 * noise.fractal(Vector((x * 0.05, z * 0.05, 9.1)), 0.5, 2.0, 3)
    h = dunes + ridge(x, z)
    h += 1.4 * bump(ax, z, 26, 27, 8)                     # a prateleira dos corais (baixo)
    h += 7.0 * smooth(PLAY_Z - 3, HALF_Z, abs(z)) + 7.0 * smooth(PLAY_X - 3, HALF_X, ax)   # bordas de recife
    d = path_distance(x, z)
    gentle = 0.3 * dunes
    h = gentle + (h - gentle) * smooth(2.2, 5.5, d)         # os trilhos: só dunas suaves
    h *= smooth(PLAZA, PLAZA + 6.0, math.hypot(ax - CASTLE_X, z))   # o convés do castelo: plano
    return h


def _lin(hexcode):
    return tuple(v ** 2.2 for v in si.hex_rgb(hexcode))


def _mix(a, b, t):
    return tuple(a[k] + (b[k] - a[k]) * t for k in range(3))


TERRAIN = {}


def terrain(c, guard):
    nx = int(HALF_X * 2 / STEP) + 1
    nz = int(HALF_Z * 2 / STEP) + 1
    xs = [-HALF_X + i * STEP for i in range(nx)]
    zs = [-HALF_Z + j * STEP for j in range(nz)]
    hs = [[height(x, z) for x in xs] for z in zs]
    sand, sand2, trail = _lin("f3c979"), _lin("edbd68"), _lin("f7dba0")
    shelf, shelf_dark = _lin("2ea6c4"), _lin("1f7f9a")
    deck, panel, hazard, dark = _lin("ffd36b"), _lin("ff8a3d"), _lin("f2c230"), _lin("36404f")
    verts, cols = [], []
    for j in range(nz):
        for i in range(nx):
            x, z, y = xs[i], zs[j], hs[j][i]
            n = 0.5 + 0.5 * noise.noise(Vector((x * 0.13, z * 0.13, 2.3)))
            col = _mix(sand, sand2, n)
            col = _mix(col, trail, 0.6 * (1.0 - smooth(1.4, 2.8, path_distance(x, z))))
            gx = (hs[j][min(i + 1, nx - 1)] - hs[j][max(i - 1, 0)]) / (2 * STEP)
            gz = (hs[min(j + 1, nz - 1)][i] - hs[max(j - 1, 0)][i]) / (2 * STEP)
            rocky = max(smooth(0.5, 0.9, math.hypot(gx, gz)), smooth(2.0, 3.5, y))
            col = _mix(col, _mix(shelf, shelf_dark, n), rocky)
            # O convés de cada castelo (amarelo, painéis laranja) com a orla às riscas.
            r = math.hypot(abs(x) - CASTLE_X, z)
            if r < PLAZA - 2.0:
                col = panel if (int((x + 100) / 3.0) + int((z + 100) / 3.0)) % 5 == 0 else deck
            elif r < PLAZA - 0.8:
                ang = math.atan2(z, abs(x) - CASTLE_X)
                col = hazard if int((ang + math.pi) / (math.tau / 48)) % 2 == 0 else dark
            verts.append((x, y, z))
            cols.append(col)
    faces = []
    col = bmesh.new()
    bv = [col.verts.new(v) for v in verts]
    for j in range(nz - 1):
        for i in range(nx - 1):
            a, b, cc, d = j * nx + i, j * nx + i + 1, (j + 1) * nx + i + 1, (j + 1) * nx + i
            faces.append((a, d, cc, b))
            col.faces.new((bv[a], bv[d], bv[cc], bv[b]))
    TERRAIN.update({"verts": verts, "faces": faces, "cols": cols})
    c.solid(col)
    for (a, b) in [((-PLAY_X, -PLAY_Z), (PLAY_X, -PLAY_Z)), ((PLAY_X, -PLAY_Z), (PLAY_X, PLAY_Z)),
                   ((PLAY_X, PLAY_Z), (-PLAY_X, PLAY_Z)), ((-PLAY_X, PLAY_Z), (-PLAY_X, -PLAY_Z))]:
        pa, pb = Vector((a[0], 0, a[1])), Vector((b[0], 0, b[1]))
        f = (pb - pa)
        length = f.length
        f.normalize()
        side = f.cross(Vector((0, 1, 0)))
        basis = Matrix((side, Vector((0, 1, 0)), f)).transposed()
        guard.append(si.box_bm((pa + pb) * 0.5 + Vector((0, 4.0, 0)), (0.6, 16.0, length + 1.0), basis))


def terrain_object():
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
    me.materials.append(mat)
    obj = bpy.data.objects.new("submarina_terreno", me)
    bpy.data.collections["Ilhas"].objects.link(obj)


def ring_wall(c, x, z, yaw, length=3.2):
    """Um bocado da parede do ringue da Base Submarina (coral, faixa creme, remate amarelo)."""
    y = height(x, z)
    rot = Matrix.Rotation(math.radians(yaw), 3, "Y")
    at = Vector((x, y + 0.55, z))
    c.add("armour_s", si.box_bm(at, (length, 1.1, 0.7), rot), Matrix.Identity(4))
    for s in (-1, 1):
        c.add("cushion_s", si.box_bm(at + rot @ Vector((0, 0.05, 0.37 * s)), (length - 0.3, 0.34, 0.06), rot), Matrix.Identity(4))
        c.add("trim_s", si.box_bm(at + rot @ Vector((s * (length * 0.5 - 0.15), 0.0, 0)), (0.3, 1.16, 0.76), rot), Matrix.Identity(4))
    c.add("trim_s", si.box_bm(at + rot @ Vector((0, 0.6, 0)), (length + 0.1, 0.14, 0.78), rot), Matrix.Identity(4))
    c.solid(si.box_bm(at, (length, 1.1, 0.7), rot))


# ---------------------------------------------------------------- as peças da Base Submarina

def props():
    """Onde ficam as peças do jogo (lado azul; espelhadas, menos as do eixo)."""
    rng = random.Random(17)
    out = []

    def put(key, x, z, yaw, scale, paint, mirror=True, lift=0.0):
        for s in ((1, -1) if mirror else (1,)):
            out.append((key, x * s, height(x * s, z) + lift, z, yaw if s > 0 else -yaw, scale, paint))

    # Bosque de algas no trilho de cima (e algumas nos paredões): altas, escondem.
    kelp = []
    for _ in range(4000):
        x, z = rng.uniform(-42, -4), rng.uniform(-34, -14)
        if path_distance(x, z) < 2.6 or any((x - kx) ** 2 + (z - kz) ** 2 < 4.0 for kx, kz in kelp):
            continue
        kelp.append((x, z))
        if len(kelp) >= 70:
            break
    for k, (x, z) in enumerate(kelp):
        put("env_kelp_%d" % (k % 2), x, z, rng.uniform(0, 360), rng.uniform(2.6, 3.6), "kelp_%d" % (k % 3))
    # Corais no recife do trilho de baixo (cobertura baixa e cor).
    corals = []
    for _ in range(3000):
        x, z = rng.uniform(-40, -6), rng.uniform(14, 34)
        if path_distance(x, z) < 3.0 or any((x - cx) ** 2 + (z - cz) ** 2 < 9.0 for cx, cz in corals):
            continue
        corals.append((x, z))
        if len(corals) >= 22:
            break
    for k, (x, z) in enumerate(corals):
        key = "env_coral_fan_%d" % (k % 2) if k % 4 == 0 else "env_coral_tubes_%d" % (k % 2)
        put(key, x, z, rng.uniform(0, 360), rng.uniform(1.8, 2.6), "coral_%d" % (k % 4))
    # Bolhas a subir dos paredões e das bordas.
    for x, z in [(-30, -11.5), (-12, 11.5), (-40, -30), (-26, 32), (-56, -20)]:
        put("env_bubbles_%d" % (int(abs(x)) % 2), x, z, 0.0, 2.6, "bubbles")
    # Cardumes a nadar (o jogo põe-nos a andar à volta).
    for k, (x, y, z) in enumerate([(-24, 6.0, -24), (-26, 5.0, 22), (-40, 6.5, 0)]):
        out.append(("env_school_%d" % (k % 2), x, y, z, 0.0, 2.2, "school_%d" % k))
        out.append(("env_school_%d" % ((k + 1) % 2), -x, y, z, 180.0, 2.2, "school_%d" % ((k + 1) % 4)))
    out.append(("env_school_0", 0.0, 7.0, 0.0, 0.0, 2.4, "school_3"))
    # O submarino a pairar por cima das algas (ao meio, não se espelha).
    out.append(("env_submarine", 0.0, 9.0, -24.0, 90.0, 3.2, "submarine"))
    # As cúpulas do centro, com o sonar e os tubos.
    out.append(("env_habitat", 0.0, height(0.0, -7.0), -7.0, 90.0, 2.2, "habitat"))
    out.append(("env_habitat", 0.0, height(0.0, 7.5), 7.5, -90.0, 2.0, "habitat"))
    put("env_sonar", -11.0, -6.0, 0.0, 2.6, "sonar")
    put("env_pipes", -7.0, 10.0, 90.0, 2.4, "pipes")
    # A âncora e a carga afundada no trilho de baixo; caixotes e barris nos conveses.
    put("env_anchor", -27.0, 29.5, 30.0, 3.0, "anchor")
    put("prop_container", -18.0, 27.5, 15.0, 2.5, "container_yellow")
    put("prop_container", -34.0, 16.5, -40.0, 2.5, "container_orange")
    put("prop_crates", -38.0, -9.5, 0.0, 1.6, "crates")
    put("prop_barrels", -38.0, 9.5, 0.0, 1.7, "barrels")
    # Holofotes nas saídas dos conveses e pedras soltas.
    put("env_lamp", -34.0, -4.0, 0.0, 2.2, "lamp")
    put("env_lamp", -34.0, 4.0, 0.0, 2.2, "lamp")
    for k, (x, z) in enumerate([(-28, -3.5), (-14, 4.5), (-46, -24), (-46, 24), (-8, -30), (-8, 30)]):
        put("env_rock_%d" % (k % 3), x, z, rng.uniform(0, 360), 2.4, "rock")
    return out


def write_props(rows):
    lines = ['\t["%s", %.2f, %.2f, %.2f, %.1f, %.2f, "%s"],' % r for r in rows]
    PROPS.write_text("extends RefCounted\n## Gerado por tools/blender/siege_sea.py: as peças da Base Submarina no mapa SUBMARINA\n"
                     "## [peça, x, y, z, rumo (graus), escala, pintura].\nconst PROPS := [\n" + "\n".join(lines) + "\n]\n", encoding="utf-8")


def build(c, guard):
    terrain(c, guard)
    for s in (1, -1):
        for x, z, yaw in [(-31.0, -3.8, 90.0), (-24.0, 6.0, 0.0), (-10.0, -18.5, 0.0), (-10.0, 18.5, 0.0), (-40.0, -14.0, 40.0), (-40.0, 14.0, -40.0)]:
            ring_wall(c, x * s, z, yaw if s > 0 else -yaw)


def lane_heights():
    for line in LANES:
        print("rota", [(x, round(height(x, z), 1), z) for x, z in line])


if __name__ == "__main__":
    si.clear()
    c = si.Collector()
    guard = []
    build(c, guard)
    si.make_objects(c, guard)
    terrain_object()
    si.export(OUTPUT)
    rows = props()
    write_props(rows)
    print("exportado", OUTPUT, "peças", len(rows))
    lane_heights()
