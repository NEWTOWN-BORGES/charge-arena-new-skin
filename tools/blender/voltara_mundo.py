"""Voltara: o mundo à volta da ilha, para o mapa 3D do jogo (art/voltara/mundo.glb).

No jogo, a maquete do mapa acabava num corte de terra e num vazio escuro. Este anel encosta à
borda do terreno do mapa e vai até 5 km:
  - a norte, as montanhas continuam em serras que se perdem na neblina;
  - a leste e a oeste, a terra desce até uma costa nova, com as estradas que saem do mapa a
    seguir até duas aldeias;
  - a sul, leste e oeste, o mar até ao horizonte, com ilhas, barcos parados e um farol.

A borda vem do próprio art/voltara/mapa.glb (o terreno já simplificado, com a luz cozida): a
primeira fila do anel são os vértices da borda do mapa, por isso o anel fecha com o mapa sem
frestas e com as mesmas cores. Tudo leve e sem sombras: a cor do material e o sol pela
inclinação da face (como os pisos do mapa, voltara_jogo.flatten_floors), com o mesmo fator de
luz do terreno. O relevo perto do mapa é a mesma fórmula do terreno do mapa
(voltara_mapa.Terrain.build), com a costa prolongada para leste e para oeste.

Corre com o mapa (voltara_mapa.py -- jogo 32) ou sozinho (voltara_mapa.py -- jogo 32 mundo).
"""
import json
import math
import struct
from pathlib import Path

import bpy
import numpy as np

import voltara_layout as L

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art" / "voltara"
HALF = L.HALF
EDGE = 5000.0
# O mar do mapa acaba a 6 cm da borda (voltara_mapa.build_water); o mar de fora começa aí.
SEA_EDGE = HALF - 0.06
# O fator de luz do terreno do mapa (voltara_jogo.flatten_floors, "[pisos] terreno"): o jogo
# passa o da exportação; sozinho, usa o da última.
LIGHT_K = 2.98
SUN_TO = np.array((-0.372, -0.644, 0.669))
AMBIENT, DIRECT = 0.42, 0.58
BAKE_RANGE = 2.0
# A costa nova, de cada lado da costa do mapa (de oeste para leste, como L.COAST).
COAST_WEST = [(-5300, 990), (-4300, 930), (-3400, 870), (-2600, 800), (-1980, 670), (-1580, 480),
              (-1330, 250), (-1180, 30), (-1030, -160), (-880, -285)]
COAST_EAST = [(860, -228), (1010, -140), (1150, 40), (1290, 285), (1490, 475), (1860, 615),
              (2560, 755), (3420, 840), (4300, 905), (5300, 965)]
# Colinas novas nas terras de leste e de oeste: (x, y, altura, raio).
WORLD_HILLS = [(870, 70, 36, 150), (1060, 330, 58, 170), (-880, 60, 40, 160), (-1130, 300, 62, 180),
               (-760, -170, 16, 90), (760, -120, 14, 80)]
# As ilhas: (x, y, raio, altura, semente). A primeira leva o farol.
ISLANDS = [(-260, -1180, 120, 30, 1), (430, -1010, 85, 18, 2), (1180, -660, 160, 46, 3),
           (-1230, -820, 140, 38, 4), (1700, -170, 115, 30, 5), (-1760, -260, 125, 28, 6),
           (720, -1950, 230, 72, 7), (-920, -2350, 190, 56, 8)]
# As estradas que saem do mapa seguem até às aldeias (o nome em L.ROADS e o caminho de fora).
ROADS_OUT = [
    ("Marginal", [(600, -200), (680, -196), (760, -180), (840, -150), (905, -95), (950, -20)]),
    ("Avenida do Porto", [(600, 15), (680, 18), (760, 14), (840, 8), (905, 0), (950, -20)]),
    ("Avenida do Rio", [(-600, 100), (-680, 104), (-760, 112), (-840, 128), (-910, 150), (-960, 170)]),
]
VILLAGES = [(985, -35, 95, 11), (-995, 185, 90, 12)]  # (x, y, raio, semente)
RING_TRIS = 45000
NEAR_TREES, FAR_TREES = 1200, 2800
BOATS = [(760, -430, 0.6, "c0392b"), (905, -560, 2.2, "2e6fb7"), (640, -700, 1.1, "f2efe6"),
         (1040, -830, 3.6, "2f8f5b"), (-330, -980, 4.4, "e2a33b"), (180, -1260, 0.3, "2e6fb7"),
         (-780, -620, 5.1, "c0392b"), (-1450, -480, 1.9, "f2efe6"), (1400, -360, 2.9, "e2a33b"),
         (300, -760, 3.3, "f2efe6")]

V = None  # o módulo voltara_mapa (o ruído e as curvas em numpy), dado em build()


# ======================================================================================
# A borda do mapa, lida do mapa.glb
# ======================================================================================
def read_glb(path):
    raw = Path(path).read_bytes()
    n = struct.unpack_from("<I", raw, 12)[0]
    js = json.loads(raw[20:20 + n])
    off = 20 + n
    size = struct.unpack_from("<I", raw, off)[0]
    return js, raw[off + 8:off + 8 + size]


def accessor(js, data, i):
    kinds = {5126: np.float32, 5125: np.uint32, 5123: np.uint16, 5121: np.uint8}
    comps = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
    a = js["accessors"][i]
    view = js["bufferViews"][a["bufferView"]]
    dt = kinds[a["componentType"]]
    start = view.get("byteOffset", 0) + a.get("byteOffset", 0)
    arr = np.frombuffer(data, dt, a["count"] * comps[a["type"]], start).reshape(a["count"], comps[a["type"]])
    if a.get("normalized"):
        arr = arr.astype(np.float32) / np.iinfo(dt).max
    return arr.astype(np.float64)


def components(n, tris):
    """As peças ligadas de uma malha (rótulo por vértice): no bloco, o terreno, as estradas, o
    corte e os prédios são peças à parte."""
    label = np.arange(n)
    while True:
        m = np.minimum(np.minimum(label[tris[:, 0]], label[tris[:, 1]]), label[tris[:, 2]])
        new = label.copy()
        for k in range(3):
            np.minimum.at(new, tris[:, k], m)
        new = new[new]
        if np.array_equal(new, label):
            return label
        label = new


def perimeter_u(x, y, s):
    """A posição à volta do quadrado de meio-lado s (0 a 1): sul para leste, leste para norte,
    norte para oeste, oeste para sul, a começar no canto de sudoeste."""
    e = 1e-3 * s
    u = np.where(np.abs(y + s) < e, (x + s) / (2 * s),
        np.where(np.abs(x - s) < e, 1 + (y + s) / (2 * s),
        np.where(np.abs(y - s) < e, 2 + (s - x) / (2 * s), 3 + (s - y) / (2 * s))))
    return np.mod(u / 4.0, 1.0)


def side_xy(u, s):
    """O ponto do quadrado de meio-lado s na posição u (o inverso de perimeter_u)."""
    q = np.mod(u, 1.0) * 4.0
    k = np.minimum(np.floor(q), 3)
    t = q - k
    x = np.select([k == 0, k == 1, k == 2], [-s + 2 * s * t, np.full_like(t, s), s - 2 * s * t], -np.full_like(t, s))
    y = np.select([k == 0, k == 1, k == 2], [np.full_like(t, -s), -s + 2 * s * t, np.full_like(t, s)], s - 2 * s * t)
    return x, y


def map_border(path):
    """A borda do terreno do mapa, à volta: u, x, y, z (Blender) e a cor cozida (RGBA, como no
    ficheiro). O terreno de cada bloco é a maior peça ligada que toca na borda."""
    js, data = read_glb(path)
    rows = []
    for mesh in js["meshes"]:
        if not mesh["name"].startswith("bloco_"):
            continue
        for prim in mesh["primitives"]:
            P = accessor(js, data, prim["attributes"]["POSITION"])
            C = accessor(js, data, prim["attributes"]["COLOR_0"])
            if C.shape[1] == 3:
                C = np.c_[C, np.zeros(len(C))]
            tris = accessor(js, data, prim["indices"]).astype(np.int64).reshape(-1, 3)
            side = np.abs(np.max(np.abs(P[:, [0, 2]]), 1) - HALF) < 0.01
            if not side.any():
                continue
            lab = components(len(P), tris)
            # A peça do terreno: a que tem mais triângulos entre as que tocam na borda.
            tri_lab = lab[tris[:, 0]]
            touching = np.unique(lab[side])
            counts = np.array([(tri_lab == c).sum() for c in touching])
            ground = touching[np.argmax(counts)]
            keep = side & (lab == ground)
            rows.append(np.c_[P[keep, 0], -P[keep, 2], P[keep, 1], C[keep]])
    B = np.concatenate(rows)
    u = perimeter_u(B[:, 0], B[:, 1], HALF)
    order = np.argsort(u)
    B, u = B[order], u[order]
    fresh = np.r_[True, np.diff(u) > 1e-6]
    B, u = B[fresh], u[fresh]
    return {"u": u, "x": B[:, 0], "y": B[:, 1], "z": B[:, 2], "c": B[:, 3:7]}


def border_at(border, u, key):
    """Um valor da borda (z ou a cor) na posição u, entre os vértices vizinhos (à volta)."""
    uu = np.r_[border["u"] - 1.0, border["u"], border["u"] + 1.0]
    vals = border[key]
    if vals.ndim == 1:
        return np.interp(u, uu, np.r_[vals, vals, vals])
    return np.stack([np.interp(u, uu, np.r_[vals[:, k], vals[:, k], vals[:, k]]) for k in range(vals.shape[1])], -1)


# ======================================================================================
# O relevo e as cores
# ======================================================================================
class Land:
    def __init__(self, border=None):
        self.coast = np.array(COAST_WEST + list(L.COAST) + COAST_EAST, float)
        self.sea_poly = [tuple(p) for p in self.coast] + [(5300, -5300), (-5300, -5300)]
        self.border = border
        self.peaks = [tuple(pk[1:]) for pk in L.PEAKS] + world_peaks()

    def ring_height(self, x, y):
        """A altura no anel: perto do mapa, acerta com a borda do terreno do mapa (o rio, as
        estradas e as zonas planas do mapa chegam à borda), e passa à fórmula em 110 m."""
        h, dco = self.height(x, y)
        if self.border is None:
            return h, dco
        s = np.maximum(np.maximum(np.abs(x), np.abs(y)), HALF)
        fade = 1.0 - V.smooth(0, 110, s - HALF)
        if np.any(fade > 0):
            u = perimeter_u(x * HALF / s, y * HALF / s, HALF)
            x0, y0 = side_xy(u, HALF)
            z0, _ = self.height(x0, y0)
            h = h + (border_at(self.border, u, "z") - z0) * fade
        return h, dco

    def coast_d(self, x, y):
        d, _, _ = V.poly_dist(x, y, self.coast)
        sea = V.inside_poly(x, y, self.sea_poly)
        return np.where(sea, -d, d)

    def height(self, x, y):
        """A fórmula do terreno do mapa (Terrain.build: terra, mar, colinas e montanhas), com a
        costa prolongada, mais as serras de fora a norte."""
        smooth = V.smooth
        dco = self.coast_d(x, y)
        out = outside(x, y)
        far = smooth(0, 600, out)
        n1 = V.fbm(x / 95.0, y / 95.0, 3)
        n2 = V.fbm(x / 23.0, y / 23.0, 9, 3)
        land = 0.6 + 4.0 * smooth(0, 60, dco) + 5.0 * smooth(40, 420, dco) + 4.0 * (n1 - 0.5) * smooth(10, 80, dco)
        depth = np.clip(0.4 + 0.075 * (-dco) + 6.0 * (n1 - 0.5) * smooth(15, 90, -dco) + 0.8 * (n2 - 0.5), 0.3, 30.0 + 28.0 * far)
        h = V.shore(np.where(dco >= 0, land, -depth), dco)
        for hill in list(L.HILLS) + [(None,) + w for w in WORLD_HILLS]:
            _, hx, hy, ha, hr = hill
            g = np.exp(-((x - hx) ** 2 + (y - hy) ** 2) / (hr * hr))
            h += ha * g * smooth(-6, 22, dco)
        # As montanhas são as do mapa (a mesma serra e picos do mesmo tamanho), a continuar
        # para norte, leste e oeste.
        mask = smooth(250, 470, y)
        r = V.ridged(x / 210.0, y / 210.0, 5)
        mount = mask * (25 + 135 * r ** 1.5)
        for px_, py_, pa, pr in self.peaks:
            g = np.exp(-((x - px_) ** 2 + (y - py_) ** 2) / (pr * pr))
            mount = np.maximum(mount, pa * g * (0.75 + 0.5 * r))
        h = h + mount * mountain_size(x, y) * smooth(-10, 40 + 200 * far, dco)
        return h, dco


# As serras de fora, em linha como a do mapa: a dele continua para os lados, e há mais atrás.
RANGES = [[(780, 550), (1500, 800)], [(-800, 510), (-1500, 760)],
          [(-2300, 1080), (-1100, 960), (0, 1040), (1100, 950), (2300, 1100)],
          [(-3000, 1600), (-1300, 1500), (200, 1610), (1600, 1500), (3000, 1640)],
          [(-3900, 2250), (-1800, 2150), (300, 2270), (2100, 2150), (3900, 2300)],
          [(-4700, 3000), (-1500, 2900), (1500, 3010), (4700, 2950)]]


def world_peaks():
    """Picos como os do mapa (L.PEAKS), a uns 200 m uns dos outros ao longo das serras."""
    rng = np.random.default_rng(23)
    peaks = []
    for line in RANGES:
        for x, y in V.resample(line, 205.0):
            peaks.append((x + rng.uniform(-40, 40), y + rng.uniform(-45, 45), rng.uniform(160, 235), rng.uniform(120, 165)))
    return peaks


def mountain_size(x, y):
    """As montanhas de fora a 80%: vistas mais de lado, parecem do tamanho das do mapa."""
    return 1.0 - 0.2 * V.smooth(60, 400, outside(x, y))


def outside(x, y):
    """A distância ao quadrado do mapa (0 dentro)."""
    return np.hypot(np.maximum(np.abs(x) - HALF, 0.0), np.maximum(np.abs(y) - HALF, 0.0))


def C(hexs):
    return np.array(V.hexc(hexs)[:3])


def ground_color(x, y, h, dco, slope):
    """A paleta do terreno do mapa (voltara_mapa.ground_colors), em linear, sem a cidade: as
    montanhas com a rocha, o prado alpino e a neve à mesma altura das do mapa."""
    smooth = V.smooth
    out = outside(x, y)
    n = V.fbm(x / 40.0, y / 40.0, 21, 4)
    n2 = V.fbm(x / 9.0, y / 9.0, 22, 3)
    col = C("6f8f3a") * (0.85 + 0.3 * n)[:, None]
    # A floresta do mapa continua (a mesma máscara); mais longe, matas soltas no sopé.
    patches = smooth(0.45, 0.58, V.fbm(x / 170.0, y / 170.0, 31, 3)) * smooth(200, 500, out) * (1 - smooth(55, 80, h))
    forest = np.maximum(V.forest_mask(x, y), patches) * smooth(2, 8, h)
    col = col * (1 - forest[:, None]) + (C("3d5a26") * (0.85 + 0.3 * n2)[:, None]) * forest[:, None]
    # Os campos a oeste do mapa continuam um pouco para lá da borda.
    fields = smooth(-330, -380, x) * smooth(-260, -230, y) * (1 - smooth(40, 80, y)) * (1 - smooth(150, 320, out))
    fx = np.floor((x * 0.87 + y * 0.5) / 46.0)
    fy = np.floor((-x * 0.5 + y * 0.87) / 30.0)
    pick = V._hash(fx, fy, 5)
    pal = np.array([C("c9b45a"), C("8fae4a"), C("6e8f35"), C("a87e4f"), C("d6c27a"), C("7ea24c")])
    fcol = pal[np.minimum((pick * len(pal)).astype(int), len(pal) - 1)]
    col = col * (1 - fields[:, None]) + fcol * fields[:, None]
    # Praia: só nas costas baixas (nas arribas fica a rocha).
    sand = smooth(-3, 2, dco) * (1 - smooth(20, 34, dco)) * (1 - smooth(10, 22, slope))
    col = col * (1 - sand[:, None]) + C("e3cf98") * sand[:, None]
    seab = smooth(0.5, -1.0, h)
    deep = smooth(-3, -22, h)
    sea_col = C("d8c690") * (1 - deep[:, None]) + C("6f8a6e") * deep[:, None]
    weed = ((n2 > 0.62) * deep * 0.35)[:, None]
    sea_col = sea_col * (1 - weed) + C("2f5a3a") * weed
    abyss = smooth(-24, -50, h)[:, None]
    sea_col = sea_col * (1 - abyss) + C("2a5a66") * abyss
    col = col * (1 - seab[:, None]) + sea_col * seab[:, None]
    rock = smooth(28, 42, slope) * (h > 3)
    col = col * (1 - rock[:, None]) + (C(V.ROCHA) * (0.85 + 0.3 * n2)[:, None]) * rock[:, None]
    alpine = smooth(60, 110, h) * (1 - rock)
    col = col * (1 - alpine[:, None]) + (C(V.PRADO) * (0.85 + 0.3 * n)[:, None]) * alpine[:, None]
    snow = smooth(L.SNOW_LINE - 12, L.SNOW_LINE + 10, h + 25 * (n - 0.5)) * (1 - smooth(38, 52, slope))
    col = col * (1 - snow[:, None]) + C("f2f5fa") * snow[:, None]
    return col


def shade(albedo, normal, k):
    """A luz dos pisos do mapa (sem sombras) e a codificação do mapa.glb (metade e sRGB)."""
    light = AMBIENT + DIRECT * np.clip(normal @ SUN_TO, 0.0, None)
    lin = np.clip(albedo * light[:, None] * k / BAKE_RANGE, 0.0, 1.0)
    return np.where(lin <= 0.0031308, 12.92 * lin, 1.055 * lin ** (1 / 2.4) - 0.055)


def vertex_normals(co, tris):
    fn = np.cross(co[tris[:, 1]] - co[tris[:, 0]], co[tris[:, 2]] - co[tris[:, 0]])
    vn = np.zeros_like(co)
    for k in range(3):
        np.add.at(vn, tris[:, k], fn)
    return vn / np.maximum(np.linalg.norm(vn, axis=1), 1e-9)[:, None]


def slope_deg(normal):
    return np.degrees(np.arccos(np.clip(normal[:, 2], -1.0, 1.0)))


# ======================================================================================
# O anel: pontos mais juntos onde há relevo, triangulados e simplificados como o mapa
# ======================================================================================
def spacing(land, x, y):
    """A distância pedida entre pontos: 8 m nas montanhas (o recorte), fina na costa e junto ao
    mapa, larga no mar alto."""
    out = outside(x, y)
    dco = land.coast_d(x, y)
    want = np.where(dco > 0, 26.0 * (1 + out / 900.0), 60.0 + 0.25 * out)
    want = np.minimum(want, 9.0 * (1 + out / 900.0) + 0.35 * np.abs(dco))
    want = np.minimum(want, 6.0 + 0.25 * out)
    high = (y > 330) & (dco > 30)
    return np.where(high, np.minimum(want, np.select([out < 1100, out < 2000, out < 3000], [8.0, 16.0, 32.0], 90.0)), want)


def ring_points(land):
    """Os centros das folhas de uma grelha que se divide até ao passo pedido."""
    rng = np.random.default_rng(5)
    c = 625.0
    a = np.arange(-EDGE + c / 2, EDGE, c)
    x, y = [g.reshape(-1) for g in np.meshgrid(a, a)]
    leaves = []
    while len(x):
        want = np.min([spacing(land, x + dx * c / 4, y + dy * c / 4) for dx in (-1, 1) for dy in (-1, 1)], 0)
        split = (want < c * 0.75) & (c > 9)
        inside = outside(x, y) <= 0
        leaf = ~split & ~inside
        j = rng.uniform(-0.22, 0.22, (2, leaf.sum())) * c
        leaves.append(np.c_[x[leaf] + j[0], y[leaf] + j[1]])
        x, y = x[split], y[split]
        x = np.concatenate([x + dx * c / 4 for dx in (-1, 1) for _ in (0, 1)])
        y = np.concatenate([y + dy * c / 4 for _ in (0, 1) for dy in (-1, 1)])
        c /= 2
    p = np.concatenate(leaves)
    p = p[outside(p[:, 0], p[:, 1]) > 3.0]
    e = np.arange(-EDGE, EDGE, 250.0)
    k = np.full_like(e, EDGE)
    return np.r_[p, np.c_[e, -k], np.c_[k, e], np.c_[-e, k], np.c_[-k, -e]]


def build_ring(land, border, k):
    from mathutils import Vector
    from mathutils.geometry import delaunay_2d_cdt
    import voltara_jogo
    nb = len(border["u"])
    bx, by = side_xy(border["u"], HALF)
    pts = np.r_[np.c_[bx, by], ring_points(land)]
    loop = [(i, (i + 1) % nb) for i in range(nb)]
    out = delaunay_2d_cdt([Vector(p) for p in pts.tolist()], loop, [], 0, 1e-3, False)
    xy = np.array([tuple(v) for v in out[0]])
    tris = np.array(out[2], np.int64)
    mid = xy[tris].mean(1)
    tris = tris[np.max(np.abs(mid), 1) > HALF]
    z, dco = land.ring_height(xy[:, 0], xy[:, 1])
    edge = outside(xy[:, 0], xy[:, 1]) < 0.01
    z[edge] = border_at(border, perimeter_u(xy[edge, 0], xy[edge, 1], HALF), "z")
    # As montanhas simplificam-se como o terreno do mapa (ficam as arestas); o resto não mexe
    # (peso 0), para as praias e os campos não virarem triângulos grandes.
    ob = blender_mesh("anel", np.c_[xy, z], tris)
    group = ob.vertex_groups.new(name="serra")
    rough = (z > 20) & (dco > 40) & (outside(xy[:, 0], xy[:, 1]) > 6) & (xy[:, 1] > 300)
    group.add(np.where(rough)[0].tolist(), 1.0, "REPLACE")
    keep = int((~rough[tris].any(1)).sum())
    mod = ob.modifiers.new("Decimate", "DECIMATE")
    mod.vertex_group = "serra"
    mod.ratio = min(1.0, max(RING_TRIS, keep + 15000) / len(tris))
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.modifier_apply(modifier=mod.name)
    voltara_jogo.clean(ob.data)
    me = ob.data
    me.calc_loop_triangles()
    co = np.zeros(len(me.vertices) * 3, np.float32)
    me.vertices.foreach_get("co", co)
    co = co.reshape(-1, 3).astype(float)
    tris2 = np.zeros(len(me.loop_triangles) * 3, np.int32)
    me.loop_triangles.foreach_get("vertices", tris2)
    print("[anel]", len(tris), "->", len(tris2) // 3, "triângulos;", keep, "fora das montanhas")
    tris = tris2.reshape(-1, 3).astype(np.int64)
    bpy.data.objects.remove(ob)
    fn = np.cross(co[tris[:, 1]] - co[tris[:, 0]], co[tris[:, 2]] - co[tris[:, 0]])
    flip = fn[:, 2] < 0
    tris[flip] = tris[flip][:, ::-1]
    # A cor e a inclinação vêm da fórmula (a 4 m), não dos triângulos: a luz mostra o recorte.
    x, y = co[:, 0], co[:, 1]
    gx = (land.ring_height(x + 4, y)[0] - land.ring_height(x - 4, y)[0]) / 8.0
    gy = (land.ring_height(x, y + 4)[0] - land.ring_height(x, y - 4)[0]) / 8.0
    normal = np.c_[-gx, -gy, np.ones_like(gx)]
    normal /= np.linalg.norm(normal, axis=1)[:, None]
    size = mountain_size(x, y)
    slope = np.degrees(np.arctan(np.hypot(gx, gy) / size))
    _, dco = land.height(x, y)
    albedo = ground_color(x, y, co[:, 2] / size, dco, slope)
    albedo *= (0.995 + 0.07 * (2 * V.fbm(x / 7.0, y / 7.0, 77, 2) - 1))[:, None]
    col = shade(albedo, normal, k)
    # Junto à borda, a cor do mapa (cozida), a passar devagar para a do anel.
    s = np.maximum(np.maximum(np.abs(x), np.abs(y)), HALF)
    u = perimeter_u(x * HALF / s, y * HALF / s, HALF)
    w = V.smooth(0, 45, s - HALF)[:, None]
    col = border_at(border, u, "c")[:, :3] * (1 - w) + col * w
    # A saia da borda: desce 10 m (tapa frestas com o mapa ao longe).
    sk = np.c_[bx, by, border["z"]]
    base = len(co)
    co = np.r_[co, sk, sk - (0, 0, 10.0)]
    col = np.r_[col, border["c"][:, :3], border["c"][:, :3]]
    st = []
    for a, b in loop:
        st += [(base + a, base + nb + a, base + b), (base + b, base + nb + a, base + nb + b)]
    return co, np.r_[tris, np.array(st, np.int64)], col


# ======================================================================================
# As árvores de fora: a floresta e os pinheiros do mapa continuam para lá da borda
# ======================================================================================
def outer_trees(land, widths):
    """As mesmas regras do mapa (voltara_mapa.nature), a rarear com a distância. Devolve as de
    perto (as árvores leves do mapa) e as de longe (cones na malha do mundo)."""
    rng = np.random.default_rng(3)
    lim = HALF + 1500.0
    n = int((2 * lim) ** 2 / 24.0)
    x, y = rng.uniform(-lim, lim, (2, n))
    out = outside(x, y)
    ok = (out > 3) & (rng.random(n) < np.maximum(np.clip(1 - out / 190.0, 0, 1), 0.22 * np.exp(-out / 550.0)))
    x, y, out = x[ok], y[ok], out[ok]
    h, dco = land.ring_height(x, y)
    he = h / mountain_size(x, y)
    r = rng.random((3, len(x)))
    pines = (he > 35) & (he < L.SNOW_LINE + 5) & (r[0] < 0.18)
    sel = ((h > 1.5) & (r[1] < V.forest_mask(x, y) * 0.9)) | ((he < L.SNOW_LINE - 10) & (r[2] < 0.05)) | pines
    sel &= (dco > 26) & (h > 1.5)
    for name, path in ROADS_OUT:
        sel &= V.poly_dist(x, y, np.array(path, float))[0] > widths.get(name, 10) * 0.5 + 5
    for cx, cy, radius, _ in VILLAGES:
        sel &= np.hypot(x - cx, y - cy) > radius + 6
    T = np.c_[x, y, h, rng.uniform(0, 6.3, len(x)), rng.uniform(0.7, 1.25, len(x)), pines | (y > 250), out][sel]
    near = T[(T[:, 6] < 150)]
    far = T[(T[:, 6] >= 150)]
    return near[rng.permutation(len(near))[:NEAR_TREES]], far[rng.permutation(len(far))[:FAR_TREES]]


def cone_trees(T):
    """Cones de cinco lados com a altura, a largura e as cores do pinheiro leve do mapa."""
    js, data = read_glb(OUT / "instancias.glb")
    prim = next(m for m in js["meshes"] if m["name"].split(".")[0] == "pinheiro_0")["primitives"][0]
    p = accessor(js, data, prim["attributes"]["POSITION"])
    c = accessor(js, data, prim["attributes"]["COLOR_0"])[:, :3]
    tall, wide = p[:, 1].max(), np.abs(p[:, [0, 2]]).max()
    top, low = c[p[:, 1] > tall * 0.55].mean(0), c[(p[:, 1] > tall * 0.2) & (p[:, 1] <= tall * 0.55)].mean(0)
    n = len(T)
    co = np.zeros((n, 6, 3))
    col = np.zeros((n, 6, 3))
    for i in range(5):
        a = T[:, 3] + i * 2 * math.pi / 5
        co[:, i] = np.c_[T[:, 0] + np.cos(a) * wide * T[:, 4], T[:, 1] + np.sin(a) * wide * T[:, 4], T[:, 2] - 1.5]
        sun = 0.85 + 0.3 * np.clip(np.cos(a) * SUN_TO[0] + np.sin(a) * SUN_TO[1], -1, 1)
        col[:, i] = low[None] * sun[:, None]
    co[:, 5] = np.c_[T[:, 0], T[:, 1], T[:, 2] + tall * T[:, 4]]
    col[:, 5] = top
    tris = np.array([(i, (i + 1) % 5, 5) for i in range(5)])[None] + np.arange(n)[:, None, None] * 6
    return co.reshape(-1, 3), tris.reshape(-1, 3), np.clip(col.reshape(-1, 3), 0, 1), np.zeros(n * 6)


def write_near_trees(T):
    path = OUT / "mapa.json"
    data = json.loads(path.read_text())
    lists = {"pinheiro": [], "arvore": []}
    for x, y, h, rot, size, pine, _ in T:
        lists["pinheiro" if pine else "arvore"].append([round(x, 2), round(h - 0.2, 2), round(-y, 2), round(rot, 3), round(size, 3)])
    data["instancias_fora"] = lists
    path.write_text(json.dumps(data, ensure_ascii=False, separators=(",", ":")))


# ======================================================================================
# Ilhas, farol, barcos, estradas e aldeias
# ======================================================================================
def build_island(land, cx, cy, R, top, seed, k):
    seg = 30
    rings = np.array([0.0, 0.16, 0.32, 0.47, 0.6, 0.72, 0.82, 0.9, 0.96, 1.01, 1.08, 1.25, 1.6, 2.3])
    th = np.linspace(0, 2 * math.pi, seg, endpoint=False)
    wob = 1.0 + 0.5 * (V.fbm(np.cos(th) * 1.6 + seed * 7.1, np.sin(th) * 1.6 + seed * 3.7, 50 + seed, 3) - 0.5)
    co = []
    for rho in rings:
        rr = R * rho * wob
        x = cx + rr * np.cos(th)
        y = cy + rr * np.sin(th)
        if rho <= 0.9:
            bump = 0.75 + 0.5 * V.fbm(x / 60.0, y / 60.0, 60 + seed, 3)
            z = 1.0 + top * (1.0 - (rho / 0.9) ** 2) ** 0.85 * bump
        else:
            z = np.interp(rho, [0.9, 0.96, 1.01, 1.08, 1.25, 1.6, 2.3], [1.0, 0.55, -0.4, -2.5, -9.0, -26.0, -75.0]) + 0 * x
        co.append(np.c_[x, y, z])
    co = np.concatenate(co)
    tris = []
    for r in range(len(rings) - 1):
        for i in range(seg):
            a = r * seg + i
            b = r * seg + (i + 1) % seg
            c = (r + 1) * seg + i
            d = (r + 1) * seg + (i + 1) % seg
            tris += [(a, c, b), (b, c, d)]
    tris = np.array(tris, np.int64)
    fn = np.cross(co[tris[:, 1]] - co[tris[:, 0]], co[tris[:, 2]] - co[tris[:, 0]])
    flip = fn[:, 2] < 0
    tris[flip] = tris[flip][:, ::-1]
    normal = vertex_normals(co, tris)
    dco = np.interp(np.hypot(co[:, 0] - cx, co[:, 1] - cy) / R, [0, 0.9, 1.0, 1.3, 2.5], [R, 0.1 * R, 0.0, -0.3 * R, -1.5 * R])
    albedo = ground_color(co[:, 0], co[:, 1], co[:, 2], dco, slope_deg(normal))
    return co, tris, shade(albedo, normal, k)


class Pieces:
    """Peças com as faces lisas (cada face com os seus vértices e a sua cor)."""

    def __init__(self, k):
        self.co, self.col, self.tris, self.kind = [], [], [], []
        self.k = k

    def face(self, pts, hexs, kind=0.0, glow=1.0):
        pts = np.array(pts, float)
        n = np.cross(pts[1] - pts[0], pts[2] - pts[0])
        if np.linalg.norm(n) < 1e-9:
            return
        n = n / np.linalg.norm(n)
        base = sum(len(c) for c in self.co)
        if kind >= 1.0:
            lin = np.clip(np.array(V.hexc(hexs)[:3]) * glow / BAKE_RANGE, 0, 1)
            c = np.where(lin <= 0.0031308, 12.92 * lin, 1.055 * lin ** (1 / 2.4) - 0.055)[None]
        else:
            c = shade(np.array(V.hexc(hexs)[:3])[None], n[None], self.k)
        self.co.append(pts)
        self.col.append(np.repeat(c, len(pts), 0))
        self.kind.append(np.full(len(pts), kind))
        for i in range(1, len(pts) - 1):
            self.tris.append((base, base + i, base + i + 1))

    def box(self, cx, cy, z0, sx, sy, sz, rot, hexs, top=None, kind=0.0):
        ca, sa = math.cos(rot), math.sin(rot)

        def p(dx, dy, z):
            return (cx + dx * ca - dy * sa, cy + dx * sa + dy * ca, z)
        hx, hy = sx / 2, sy / 2
        b = [p(-hx, -hy, z0), p(hx, -hy, z0), p(hx, hy, z0), p(-hx, hy, z0)]
        t = [p(-hx, -hy, z0 + sz), p(hx, -hy, z0 + sz), p(hx, hy, z0 + sz), p(-hx, hy, z0 + sz)]
        for i in range(4):
            j = (i + 1) % 4
            self.face([b[i], b[j], t[j], t[i]], hexs, kind)
        self.face(t, top or hexs, kind)

    def prism(self, ring_xy, z0, z1, hexs, top=None, kind=0.0, cap=True):
        b = [(x, y, z0) for x, y in ring_xy]
        t = [(x, y, z1) for x, y in ring_xy]
        n = len(ring_xy)
        for i in range(n):
            j = (i + 1) % n
            self.face([b[i], b[j], t[j], t[i]], hexs, kind)
        if cap:
            self.face(t, top or hexs, kind)

    def gable(self, cx, cy, z0, sx, sy, sz, rise, rot, wall, roof):
        self.box(cx, cy, z0, sx, sy, sz, rot, wall)
        ca, sa = math.cos(rot), math.sin(rot)

        def p(dx, dy, z):
            return (cx + dx * ca - dy * sa, cy + dx * sa + dy * ca, z)
        hx, hy, zt = sx / 2 + 0.5, sy / 2 + 0.5, z0 + sz
        self.face([p(-hx, -hy, zt), p(hx, -hy, zt), p(hx, 0, zt + rise), p(-hx, 0, zt + rise)], roof)
        self.face([p(hx, hy, zt), p(-hx, hy, zt), p(-hx, 0, zt + rise), p(hx, 0, zt + rise)], roof)
        self.face([p(hx - 0.5, -hy + 0.5, zt), p(hx - 0.5, hy - 0.5, zt), p(hx - 0.5, 0, zt + rise - 0.3)], wall)
        self.face([p(-hx + 0.5, hy - 0.5, zt), p(-hx + 0.5, -hy + 0.5, zt), p(-hx + 0.5, 0, zt + rise - 0.3)], wall)

    def arrays(self):
        co = np.concatenate(self.co)
        col = np.concatenate(self.col)
        return co, np.array(self.tris, np.int64), col, np.concatenate(self.kind)


def circle(cx, cy, r, n=12, phase=0.0):
    return [(cx + r * math.cos(phase + 2 * math.pi * i / n), cy + r * math.sin(phase + 2 * math.pi * i / n)) for i in range(n)]


def build_lighthouse(P, land, x, y):
    z, _ = land.height(np.array([x]), np.array([y]))
    z0 = float(z[0]) - 1.0
    bands = ["f2efe6", "c0392b", "f2efe6", "c0392b", "f2efe6"]
    h = 5.4
    for i, hexs in enumerate(bands):
        r0, r1 = 3.4 - 0.18 * i, 3.4 - 0.18 * (i + 1)
        ring0 = circle(x, y, r0)
        ring1 = circle(x, y, r1)
        za, zb = z0 + h * i, z0 + h * (i + 1)
        for a in range(12):
            b = (a + 1) % 12
            P.face([(*ring0[a], za), (*ring0[b], za), (*ring1[b], zb), (*ring1[a], zb)], hexs)
    zt = z0 + h * len(bands)
    P.prism(circle(x, y, 3.0), zt, zt + 0.6, "3b3f45", top="3b3f45")
    P.prism(circle(x, y, 1.9), zt + 0.6, zt + 3.0, "ffe7a0", kind=1.0, cap=False)
    tip = (x, y, zt + 5.2)
    ring = circle(x, y, 2.3)
    for a in range(12):
        b = (a + 1) % 12
        P.face([(*ring[a], zt + 3.0), (*ring[b], zt + 3.0), tip], "a8322a")
    P.gable(x + 9, y - 4, z0 + 0.5, 9, 6, 4.0, 2.6, 0.4, "f2efe6", "b5523b")


def build_boat(P, x, y, rot, hull):
    ca, sa = math.cos(rot), math.sin(rot)

    def p(dx, dy, z):
        return (x + dx * ca - dy * sa, y + dx * sa + dy * ca, z)
    L_, W = 22.0, 6.2
    outline = [(-L_ / 2, -W / 2), (L_ * 0.18, -W / 2), (L_ / 2, 0.0), (L_ * 0.18, W / 2), (-L_ / 2, W / 2)]
    low = [(-L_ / 2 + 1.0, -W / 2 + 0.9), (L_ * 0.15, -W / 2 + 0.9), (L_ / 2 - 2.0, 0.0), (L_ * 0.15, W / 2 - 0.9), (-L_ / 2 + 1.0, W / 2 - 0.9)]
    n = len(outline)
    for i in range(n):
        j = (i + 1) % n
        P.face([p(*low[i], -0.8), p(*low[j], -0.8), p(*outline[j], 1.8), p(*outline[i], 1.8)], hull)
    P.face([p(*o, 1.8) for o in outline], "b08a5c")
    P.box(*p(-3.0, 0.0, 0)[:2], 1.8, 7.0, 4.2, 3.2, rot, "f2efe6", top="d9dde2")
    P.box(*p(-3.0, 0.0, 0)[:2], 5.0, 0.6, 0.6, 5.5, rot, "3b3f45")


def build_road(P, land, name, path, width):
    pts = V.resample(path, 8.0)
    x, y = pts[:, 0], pts[:, 1]
    z, _ = land.ring_height(x, y)
    z = np.maximum(z, 0.4) + 0.3
    tx = np.gradient(x)
    ty = np.gradient(y)
    norm = np.hypot(tx, ty)
    nx, ny = -ty / norm, tx / norm
    hw = width / 2
    for i in range(len(pts) - 1):
        a0 = (x[i] + nx[i] * hw, y[i] + ny[i] * hw, z[i])
        a1 = (x[i] - nx[i] * hw, y[i] - ny[i] * hw, z[i])
        b0 = (x[i + 1] + nx[i + 1] * hw, y[i + 1] + ny[i + 1] * hw, z[i + 1])
        b1 = (x[i + 1] - nx[i + 1] * hw, y[i + 1] - ny[i + 1] * hw, z[i + 1])
        P.face([a1, b1, b0, a0], "4a4f55")


def build_village(P, land, cx, cy, radius, seed):
    rng = np.random.default_rng(seed)
    walls = ["f2efe6", "efe2c4", "e8d3a8", "f5f1e8"]
    roofs = ["b5523b", "c4673f", "9e4a35"]
    placed = []
    for _ in range(80):
        if len(placed) >= 14:
            break
        a = rng.uniform(0, 2 * math.pi)
        r = radius * math.sqrt(rng.uniform(0.05, 1.0))
        x, y = cx + r * math.cos(a), cy + r * math.sin(a)
        if any(math.hypot(x - px, y - py) < 17 for px, py in placed):
            continue
        z, dco = land.ring_height(np.array([x]), np.array([y]))
        if dco[0] < 12 or outside(np.array([x]), np.array([y]))[0] < 30:
            continue
        placed.append((x, y))
        sx, sy = rng.uniform(7, 11), rng.uniform(6, 8)
        P.gable(x, y, float(z[0]) - 0.5, sx, sy, rng.uniform(3.6, 5.2), rng.uniform(2.2, 3.0), rng.uniform(0, math.pi),
                walls[rng.integers(len(walls))], roofs[rng.integers(len(roofs))])
    return placed


# ======================================================================================
# A exportação
# ======================================================================================
def blender_mesh(name, co, tris, col=None):
    me = bpy.data.meshes.new(name)
    me.vertices.add(len(co))
    me.vertices.foreach_set("co", co.astype(np.float32).reshape(-1))
    me.loops.add(tris.size)
    me.loops.foreach_set("vertex_index", tris.astype(np.int32).reshape(-1))
    me.polygons.add(len(tris))
    me.polygons.foreach_set("loop_start", (np.arange(len(tris)) * 3).astype(np.int32))
    me.polygons.foreach_set("loop_total", np.full(len(tris), 3, np.int32))
    me.update(calc_edges=True)
    if col is not None:
        attr = me.color_attributes.new("luz", "FLOAT_COLOR", "POINT")
        attr.data.foreach_set("color", col.astype(np.float32).reshape(-1))
        me.color_attributes.active_color_name = "luz"
        me.color_attributes.render_color_index = me.color_attributes.active_color_index
    me.validate(clean_customdata=False)
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    return ob


def sea_plane():
    e, s = EDGE, SEA_EDGE
    co = np.array([(-e, -e, 0), (e, -e, 0), (e, -s, 0), (-e, -s, 0),
                   (-e, s, 0), (e, s, 0), (e, e, 0), (-e, e, 0),
                   (-s, -s, 0), (-s, s, 0), (s, -s, 0), (s, s, 0)], float)
    tris = np.array([(0, 1, 2), (0, 2, 3), (4, 5, 6), (4, 6, 7),
                     (3, 8, 9), (3, 9, 4), (10, 2, 5), (10, 5, 11)], np.int64)
    fn = np.cross(co[tris[:, 1]] - co[tris[:, 0]], co[tris[:, 2]] - co[tris[:, 0]])
    flip = fn[:, 2] < 0
    tris[flip] = tris[flip][:, ::-1]
    return co, tris


def build(voltara, k=None, log=print):
    global V
    V = voltara
    k = float(k or LIGHT_K)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    border = map_border(OUT / "mapa.glb")
    log("borda do mapa", len(border["u"]), "vértices")
    land = Land(border)
    co, tris, col = build_ring(land, border, k)
    kind = np.zeros(len(co))
    log("anel", len(co), "vértices", len(tris), "triângulos")
    parts = [(co, tris, col, kind)]
    for i, (cx, cy, R, top, seed) in enumerate(ISLANDS):
        c2, t2, k2 = build_island(land, cx, cy, R, top, seed, k)
        parts.append((c2, t2, k2, np.zeros(len(c2))))
    P = Pieces(k)
    lx, ly, lr = ISLANDS[0][0], ISLANDS[0][1], ISLANDS[0][2]
    build_lighthouse(P, IslandHeights(lx, ly, lr, ISLANDS[0][3], ISLANDS[0][4]), lx + lr * 0.25, ly - lr * 0.2)
    for x, y, rot, hull in BOATS:
        build_boat(P, x, y, rot, hull)
    widths = {r[0]: r[1] for r in L.ROADS}
    for name, path in ROADS_OUT:
        build_road(P, land, name, path, widths.get(name, 10))
    for cx, cy, radius, seed in VILLAGES:
        build_village(P, land, cx, cy, radius, seed)
    parts.append(P.arrays())
    near, away = outer_trees(land, widths)
    write_near_trees(near)
    parts.append(cone_trees(away))
    log("árvores de fora", len(near), "perto", len(away), "longe")
    allc, allt, allcol, allk = [], [], [], []
    base = 0
    for c2, t2, k2, kd in parts:
        allc.append(c2)
        allt.append(t2 + base)
        allcol.append(np.c_[k2, kd])
        base += len(c2)
    co = np.concatenate(allc)
    tris = np.concatenate(allt)
    col = np.concatenate(allcol)
    world = blender_mesh("mundo", co, tris, col)
    sc, st = sea_plane()
    sea = blender_mesh("mar_fora", sc, st)
    log("MUNDO", len(co), "vértices", len(tris), "triângulos", "(com ilhas, farol, barcos, estradas e aldeias)")
    bpy.ops.object.select_all(action="DESELECT")
    for ob in (world, sea):
        ob.select_set(True)
    bpy.context.view_layer.objects.active = world
    bpy.ops.export_scene.gltf(filepath=str(OUT / "mundo.glb"), export_yup=True, export_materials="NONE", export_apply=True,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_texcoords=False,
                              export_normals=False, use_selection=True)
    return {"triangulos": int(len(tris))}


class IslandHeights:
    """A altura do chão na ilha do farol (para assentar o farol na ilha e não no fundo do mar)."""

    def __init__(self, cx, cy, R, top, seed):
        self.cx, self.cy, self.R, self.top, self.seed = cx, cy, R, top, seed

    def height(self, x, y):
        rho = np.hypot(x - self.cx, y - self.cy) / self.R
        bump = 0.75 + 0.5 * V.fbm(x / 60.0, y / 60.0, 60 + self.seed, 3)
        return 1.0 + self.top * np.clip(1.0 - (rho / 0.9) ** 2, 0, 1) ** 0.85 * bump, None
