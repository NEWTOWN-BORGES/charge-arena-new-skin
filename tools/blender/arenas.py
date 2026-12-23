"""As arenas da história, cada uma no mundo do seu chefe, à volta do campo do jogo.

    python3 tools/blender/arenas.py -- <mapa> prova <saida.png> [rasteiro]   uma imagem de prova, da câmara da partida
    python3 tools/blender/arenas.py -- <mapa> [amostras] [lado]              coze e exporta (art/arenas/<mapa>.glb e .jpg)
    python3 tools/blender/arenas.py -- <mapa> chao                           só a luz do chão do campo (<mapa>_chao.jpg)

Como nos cenários do hangar (cenario_kit.py): modela-se, a luz do Cycles coze-se numa imagem e o jogo desenha sem luz. O campo
(contorno, obstáculos, câmara) vem do próprio jogo, em arenas.json (tools/export_arena_layout.gd). O chão do campo é do jogo:
aqui só está para a luz. Espaço: x do jogo; y para o fundo (o lado do rival); z para cima.

Mapas: estufa"""
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.geometry import intersect_line_line_2d, intersect_point_line  # noqa: E402,F401
import cenario_kit as K  # noqa: E402
from cenario_kit import aco, ball, box, cyl, lathe, latao, madeira, mat, place, prism, sheet, sky, sun, tinta, torus, tube  # noqa: E402,F401
from cenarios import ripa, vaso, verdes  # noqa: E402

LAYOUT = json.loads((Path(__file__).resolve().parent / "arenas.json").read_text())
OUT = K.ROOT / "art" / "arenas"
R = K.RNG
PI = math.pi
ARENAS = {}
CIANO, CORAL = "#28c8ff", "#ff4a3a"


def arena(fn):
    ARENAS[fn.__name__] = fn
    return fn


class Campo:
    """O campo de um mapa: o contorno no sentido dos ponteiros (para fora = à esquerda de quem anda) e o que se mede dele."""

    def __init__(self, name):
        d = LAYOUT[name]
        pts = [Vector((x, -z)) for x, z in d["contorno"]]
        area = sum(a.x * b.y - b.x * a.y for a, b in zip(pts, pts[1:] + pts[:1]))
        self.rim = pts if area < 0 else pts[::-1]
        c = d["camara"]
        self.eye = Vector((c["em"][0], -c["em"][2], c["em"][1]))
        self.way = Vector((c["para"][0], -c["para"][2], c["para"][1]))
        self.fov = c["fov"]

    def edges(self, pts=None):
        pts = pts or self.rim
        return list(zip(pts, pts[1:] + pts[:1]))

    def grow(self, d):
        """O contorno `d` para fora, com os cantos em esquadria."""
        out = []
        n = len(self.rim)
        for i in range(n):
            a, b, c = self.rim[i - 1], self.rim[i], self.rim[(i + 1) % n]
            u, v = (b - a).normalized(), (c - b).normalized()
            nu, nv = Vector((-u.y, u.x)), Vector((-v.y, v.x))
            m = (nu + nv).normalized()
            out.append(b + m * (d / max(0.35, m.dot(nu))))
        return out

    def away(self, p):
        """A que distância do contorno está `p` (negativa dentro do campo)."""
        p = Vector(p[:2])
        best = 1e9
        inside = False
        for a, b in self.edges():
            q, t = intersect_point_line(p, a, b)
            q = a if t < 0 else b if t > 1 else q
            best = min(best, (p - q).length)
            if (a.y > p.y) != (b.y > p.y) and p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x:
                inside = not inside
        return -best if inside else best

    def panels(self, step):
        """O contorno aos troços de mais ou menos `step`: (matriz com X ao longo, Y para fora e Z para cima, comprimento, lado)."""
        for a, b in self.edges():
            d = b - a
            n = max(1, round(d.length / step))
            u = d.normalized()
            for k in range(n):
                q = a + d * ((k + 0.5) / n)
                m = Matrix(((u.x, -u.y, 0, q.x), (u.y, u.x, 0, q.y), (0, 0, 1, 0), (0, 0, 0, 1)))
                yield m, d.length / n, 1 if q.y > 0 else -1


def faixa(inner, outer, z, m, **k):
    """O chão entre dois contornos."""
    bm = bmesh.new()
    n = len(inner)
    a = [bm.verts.new((p.x, p.y, z)) for p in inner]
    b = [bm.verts.new((p.x, p.y, z)) for p in outer]
    for i in range(n):
        j = (i + 1) % n
        f = bm.faces.new((a[i], a[j], b[j], b[i]))
        f.normal_update()
        if f.normal.z < 0:
            f.normal_flip()
    return K.from_bm(bm, m, k.pop("group", "fixo"), k.pop("pri", 1.0), 0.0, None, None)


def terreno(outline, holes, z, m, pri=0.5):
    """Um chão com buracos."""
    bm = bmesh.new()
    loops = []
    for ring in [outline] + holes:
        vs = [bm.verts.new((p[0], p[1], z)) for p in ring]
        loops += [bm.edges.new((vs[i], vs[(i + 1) % len(vs)])) for i in range(len(vs))]
    bmesh.ops.triangle_fill(bm, edges=loops, use_beauty=True, use_dissolve=False)
    for f in bm.faces:
        f.normal_update()
        if f.normal.z < 0:
            f.normal_flip()
    return K.from_bm(bm, m, "fixo", pri, 0.0, None, None)


def lajedo(name, c1, c2, joint, scale=0.9, gap=0.05, rough=0.8, edge=0.55):
    """Um chão de pedras soltas: cada uma com o seu tom, com musgo ou areia nas juntas."""
    if name in K._MATS:
        return K._MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    N, L = m.node_tree.nodes, m.node_tree.links
    bsdf = N["Principled BSDF"]
    geo = N.new("ShaderNodeNewGeometry")
    warp = N.new("ShaderNodeTexNoise")
    warp.inputs["Scale"].default_value = 2.2
    L.new(geo.outputs["Position"], warp.inputs["Vector"])
    push = N.new("ShaderNodeMixRGB")
    push.blend_type = "LINEAR_LIGHT"
    push.inputs[0].default_value = 0.035
    L.new(geo.outputs["Position"], push.inputs[1])
    L.new(warp.outputs["Color"], push.inputs[2])

    def vor(feature):
        v = N.new("ShaderNodeTexVoronoi")
        v.feature = feature
        v.inputs["Scale"].default_value = 1.0 / scale
        v.inputs["Randomness"].default_value = 0.82
        L.new(push.outputs[0], v.inputs["Vector"])
        return v

    def rng(sock, a, b, c=0.0, d=1.0):
        r = N.new("ShaderNodeMapRange")
        r.interpolation_type = "SMOOTHSTEP"
        for k, x in zip(("From Min", "From Max", "To Min", "To Max"), (a, b, c, d)):
            r.inputs[k].default_value = x
        L.new(sock, r.inputs["Value"])
        return r.outputs["Result"]

    def mix(f, a, b, kind="MIX"):
        x = N.new("ShaderNodeMixRGB")
        x.blend_type = kind
        for s, v in ((x.inputs[0], f), (x.inputs[1], a), (x.inputs[2], b)):
            if isinstance(v, bpy.types.NodeSocket):
                L.new(v, s)
            elif isinstance(v, (int, float)):
                s.default_value = v
            else:
                s.default_value = (*K.rgb(v), 1.0)
        return x.outputs[0]

    cell, side = vor("F1"), vor("DISTANCE_TO_EDGE")
    sep = N.new("ShaderNodeSeparateColor")
    L.new(cell.outputs["Color"], sep.inputs[0])
    fine = N.new("ShaderNodeTexNoise")
    fine.inputs["Scale"].default_value = 7.0
    fine.inputs["Detail"].default_value = 7.0
    L.new(geo.outputs["Position"], fine.inputs["Vector"])
    stone = mix(sep.outputs[0], c1, c2)
    stone = mix(rng(fine.outputs["Fac"], 0.35, 0.70, 0.0, 0.35), stone, "#ffffff", "SOFT_LIGHT")
    moss = mix(rng(fine.outputs["Fac"], 0.4, 0.62), joint, "#2c3a1c")
    crack = N.new("ShaderNodeMath")
    crack.operation = "MULTIPLY_ADD"
    L.new(fine.outputs["Fac"], crack.inputs[0])
    crack.inputs[1].default_value = -edge * gap
    L.new(side.outputs["Distance"], crack.inputs[2])
    on = rng(crack.outputs[0], gap * 0.25, gap * 1.0)
    L.new(mix(on, moss, stone), bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    b = N.new("ShaderNodeBump")
    b.inputs["Strength"].default_value = 0.55
    b.inputs["Distance"].default_value = 0.05
    L.new(on, b.inputs["Height"])
    L.new(b.outputs["Normal"], bsdf.inputs["Normal"])
    K._MATS[name] = m
    return m


def folha(base, yaw, ln, w, m, rise=0.9, droop=1.0, fold=0.25, nv=4, group="folhas", pri=1.0, sway=0.6, tip=1.0):
    """Uma folha de duas metades, dobrada na nervura: a esta distância chega, e custa um terço da dos cenários do hangar."""
    d = Vector((math.cos(yaw), math.sin(yaw), 0))
    side = Vector((-d.y, d.x, 0))
    b = Vector(base)

    def f(u, v):
        q = b + d * (ln * v * (1 - 0.18 * v)) + Vector((0, 0, ln * (rise * v - droop * v * v)))
        ww = w * (math.sin(PI * min(v ** 0.75, 1.0) * 0.98 + 0.03)) ** tip
        k = (u - 0.5) * 2
        return tuple(q + side * k * ww * 0.5 + Vector((0, 0, abs(k) * ww * fold)))
    return sheet(f, 2, nv, m, group=group, pri=pri, sway=sway)


def flor(at, r, m, heart, n=5):
    """Uma flor vista de cima: as pétalas numa estrela e o miolo."""
    bm = bmesh.new()
    c = bm.verts.new(Vector(at) - Vector((0, 0, r * 0.12)))
    a0 = R.uniform(0, math.tau)
    ring = [bm.verts.new(Vector(at) + Vector((math.cos(a0 + k * PI / n), math.sin(a0 + k * PI / n), 0)) * (r if k % 2 else r * 0.42) + Vector((0, 0, r * (0.30 if k % 2 else 0.02)))) for k in range(2 * n)]
    for k in range(2 * n):
        bm.faces.new((c, ring[k], ring[(k + 1) % (2 * n)]))
    K.from_bm(bm, m, "folhas", 1.2, 0.4, None, None)
    K.PARTS[-1][0].data["folha"] = True
    lathe([(0.0, r * 0.10), (r * 0.24, 0.0)][::-1], at, heart, 6, group="folhas")


def roseta(at, n, ln, w, m, rise=1.0, droop=1.0, nv=4, pri=1.0, sway=0.6, arc=(0, math.tau), fold=0.3, tip=1.0, jitter=0.3):
    for k in range(n):
        yaw = arc[0] + (arc[1] - arc[0]) * (k + R.uniform(-jitter, jitter)) / n
        folha(at, yaw, ln * R.uniform(0.75, 1.1), w * R.uniform(0.85, 1.1), m[k % len(m)] if isinstance(m, list) else m, rise=rise * R.uniform(0.85, 1.15), droop=droop * R.uniform(0.85, 1.15),
              fold=fold, nv=nv, group="folhas", pri=pri, sway=sway, tip=tip)


# ================================================================================================
# BROTO: a estufa de palmeiras, com o campo no pátio
# ================================================================================================
@arena
def estufa(c):
    sky("#9ccdf0", "#dcefd6", 0.80)
    sun((-0.36, -0.50, 0.86), "#ffedc6", 5.2, 0.03)
    greens = verdes()
    deep = [greens[0], greens[2]]
    light = [greens[1], greens[3]]
    stem = mat("caule", "#6a8a44", "#4a5f2c", rough=0.7)
    trunk = mat("tronco", "#8a6a48", "#5a4128", rough=0.9, noise=9, bump=0.5, bump_scale=30)
    soil = mat("terra", "#5a3d29", "#38241a", rough=0.95, noise=3, spots=("#5f8f3c", 1.3, 0.55))
    grass = mat("relvado", "#6fae48", "#4c8a38", rough=0.95, noise=2.2, tint=0.05, spots=("#8cc457", 5.0, 0.42))
    stone = mat("pedra", "#d9d2c0", "#b3aa96", rough=0.8, noise=4, tint=0.12, bump=0.2, bump_scale=30, edge=0.4, grime=0.35, grime_color=(0.05, 0.07, 0.03))
    paving = lajedo("lajedo", "#d9cbb0", "#b7a488", "#98a068", 0.66, 0.045)
    white = tinta("ferro_branco", "#f3f7f2", "#d9e6de", edge_color="#b9a88a", grime=0.35)
    wood = madeira("ripa_mel", "#c98d52", "#94602f", grain="x", tint=0.16, grime=0.25)
    brass = latao("latao", "#e0a844", rough=0.3)
    copper = mat("cobre", "#e08f58", "#a85f34", rough=0.3, metal=0.85, noise=6, edge=0.4, grime=0.25)
    clay = mat("barro", "#d8754a", "#a9512f", rough=0.8, noise=7, tint=0.15, grime=0.3, edge=0.4)
    pane = mat("vidro_caiado", "#cfeee4", "#9fd6cb", rough=0.4, noise=1.4, tint=0.22, emit=0.55)
    water = mat("agua", "#2f9aa0", "#1c6f80", rough=0.08, noise=1.5, tint=0.0, emit=0.12)
    blue = tinta("azul_broto", "#2f8f86", "#1f6a66")
    petals = [mat("petala%d" % k, a, b, rough=0.6, noise=8, tint=0.1) for k, (a, b) in enumerate([("#ff6fa5", "#e8447c"), ("#ffffff", "#f6dfe8"), ("#ffb63a", "#f58a22"), ("#b98cff", "#8a5be0")])]
    heart = mat("miolo", "#ffd84a", "#e59a1c", rough=0.7)
    team = {1: mat("luz_coral", "#ff2a1c", emit=1.15, tint=0.0), -1: mat("luz_ciano", "#08a8ff", emit=1.15, tint=0.0)}

    def flores(x, y, z, n, m, spread, size=0.10):
        for _ in range(n):
            px, py, pz = x + R.uniform(-spread, spread), y + R.uniform(-spread, spread) * 0.8, z + R.uniform(-0.04, 0.10)
            flor((px, py, pz), size * 1.05, m, heart)

    def fetos(x, y, z, ln, m, n=10):
        roseta((x, y, z), n, ln, ln * 0.20, m, rise=1.15, droop=1.05, nv=4, tip=0.8)

    def bananeira(x, y, h, ln, m, n=8):
        tube([(x, y, 0), (x + R.uniform(-0.08, 0.08), y, h * 0.6), (x, y, h)], 0.13, stem, seg=8, r_end=0.08, steps=3)
        roseta((x, y, h * 0.92), n, ln, ln * 0.33, m, rise=1.35, droop=1.25, nv=7, sway=0.9)

    def palmeira(x, y, h, ln, m, n=10):
        way = [(x, y, 0), (x + 0.12 * h * 0.3, y, h * 0.5), (x + 0.05, y, h)]
        tube(way, 0.17, trunk, seg=9, r_end=0.11, steps=4)
        for k in range(int(h / 0.45)):
            t = (k + 0.5) / (h / 0.45)
            torus(0.165 - 0.05 * t, 0.018, (x + 0.05 + 0.12 * math.sin(PI * t) * h * 0.12, y, h * t), trunk, seg=7, side=3)
        top = Vector((x + 0.05, y, h))
        for k in range(n):
            yaw, l = math.tau * k / n + R.uniform(-0.2, 0.2), ln * R.uniform(0.85, 1.1)
            rise, drop = R.uniform(0.75, 1.15), R.uniform(1.15, 1.5)
            d = Vector((math.cos(yaw), math.sin(yaw), 0))
            side = Vector((-d.y, d.x, 0))

            def spine(v):
                return top + d * (l * v * (1 - 0.15 * v)) + Vector((0, 0, l * (rise * v - drop * v * v)))
            bm = bmesh.new()
            for i in range(1, 12):
                v = 0.10 + 0.9 * i / 11.5
                q, fwd = spine(v), (spine(min(1.0, v + 0.04)) - spine(v)).normalized()
                size = l * 0.40 * math.sin(PI * min(1.0, 0.12 + v * 0.86)) ** 0.7
                for s_ in (-1, 1):
                    out = (side * s_ + fwd * 0.55 + Vector((0, 0, -0.30))).normalized()
                    a, b1, t_, b2 = (bm.verts.new(p) for p in (q, q + out * size * 0.5 + fwd * l * 0.034, q + out * size - Vector((0, 0, size * 0.12)), q + out * size * 0.5 - fwd * l * 0.026))
                    bm.faces.new((a, b2, t_, b1))
            K.from_bm(bm, m[k % len(m)], "folhas", 1.0, 0.8, None, None).get("folha")
            K.PARTS[-1][0].data["folha"] = True

    def bola(x, y, z, r, m):
        """Um buxo podado em bola: o miolo e folhinhas à volta."""
        ball(r * 0.94, (x, y, z), deep[1], seg=9)
        bm = bmesh.new()
        for _ in range(int(105 * r)):
            a, h = R.uniform(0, math.tau), R.uniform(-0.25, 1.0)
            d = Vector((math.cos(a) * math.sqrt(1 - h * h), math.sin(a) * math.sqrt(1 - h * h), h))
            p = Vector((x, y, z)) + d * r * R.uniform(0.93, 1.05)
            u = d.cross(Vector((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-1, 1)))).normalized()
            w = d.cross(u)
            s_ = R.uniform(0.07, 0.12)
            bm.faces.new([bm.verts.new(p + u * s_ * i + w * s_ * 0.55 * j + d * k_ * s_ * 0.5) for i, j, k_ in ((-1, 0, 0), (0, -1, 0.3), (1, 0, 0.6), (0, 1, 0.3))])
        K.from_bm(bm, m, "folhas", 1.0, 0.25, None, None)
        K.PARTS[-1][0].data["folha"] = True

    def canto(x, y, s, h, m):
        """Um vaso de barro grande com um buxo."""
        vaso((x, y, 0.02), s, h, clay, soil)
        bola(x, y, h + s * 0.75, s * 0.98, m)

    # --- a borda do campo: floreiras de ripas brancas, com o corrimão de madeira e a luz de cada equipa -------------------------
    for k, (m, ln, side) in enumerate(c.panels(1.25)):
        box((ln, 0.66, 0.16), (0, 0.33, 0.08), stone, bevel=0, at=m)
        box((ln - 0.03, 0.09, 0.50), (0, 0.055, 0.40), white, bevel=0, at=m, pri=1.2)
        box((ln - 0.26, 0.03, 0.27), (0, 0.012, 0.36), blue, bevel=0, at=m, pri=1.2)
        box((ln - 0.02, 0.24, 0.10), (0, 0.10, 0.70), wood, bevel=0.03, seg=1, at=m, pri=1.3)
        box((ln - 0.16, 0.025, 0.045), (0, -0.008, 0.585), team[side], bevel=0, at=m)
        box((ln, 0.36, 0.05), (0, 0.38, 0.56), soil, bevel=0, at=m)
        box((ln - 0.03, 0.08, 0.52), (0, 0.61, 0.40), white, bevel=0, at=m)
        box((0.10, 0.70, 0.60), (ln / 2, 0.33, 0.40), white, bevel=0, at=m)
        for q in range(3):
            p = m @ Vector((ln * (-0.33 + 0.33 * q) + R.uniform(-0.06, 0.06), 0.40, 0.58))
            kind = (k * 3 + q * 5 + int(R.random() * 2)) % 7
            if kind in (0, 3):
                roseta(p, 9, 0.30, 0.17, light if kind else deep, rise=0.9, droop=0.6, nv=3, tip=0.7)
            elif kind in (1, 5):
                fetos(p.x, p.y, p.z, 0.50, deep if kind == 1 else light, 9)
            elif kind == 2:
                roseta(p, 6, 0.24, 0.12, deep, rise=0.8, droop=0.6, nv=2)
                flores(p.x, p.y, p.z + 0.18, 4, petals[(k // 3) % 4], 0.13, 0.11)
            else:
                bola(p.x, p.y, p.z + 0.10, 0.23, light[q % 2])
    for p in c.rim:
        away = Vector((p.x, p.y)).normalized() * 0.30
        side = 1 if p.y > 0 else -1
        q = (p.x + away.x, p.y + away.y, 0)
        lathe([(0.0, 0.0), (0.27, 0.0), (0.27, 0.14), (0.20, 0.20), (0.16, 0.28), (0.15, 0.84), (0.22, 0.90), (0.22, 0.98), (0.11, 1.02), (0.0, 1.02)], q, white, 14, pri=1.2)
        torus(0.165, 0.03, (q[0], q[1], 0.55), brass, seg=16, side=6)
        ball(0.155, (q[0], q[1], 1.15), team[side], seg=14, pri=1.2)
        lathe([(0.11, 1.0), (0.13, 1.03), (0.10, 1.07)], q, brass, 14)
    # --- o caminho à volta, com lancil, e os canteiros -----------------------------------------------------------------------------
    faixa(c.grow(0.60), c.grow(2.05), 0.0, paving, pri=1.0)
    terreno([(-3.2, 12.9), (3.2, 12.9), (3.2, 19.0), (-3.2, 19.0)], [], 0.012, paving, 0.9)
    terreno([(-2.6, -19.5), (2.6, -19.5), (2.6, -12.9), (-2.6, -12.9)], [], 0.012, paving, 0.8)
    terreno([(-14, -24), (14, -24), (14, 24), (-14, 24)], [[tuple(p) for p in c.grow(1.9)]], -0.02, grass, 0.42)
    ring = c.grow(2.10)
    for a, b in c.edges(ring):
        d = b - a
        n = max(1, round(d.length / 0.62))
        for i in range(n):
            q = a + d * ((i + 0.5) / n)
            if abs(q.x) < 3.2 and q.y > 12.5 or abs(q.x) < 2.6 and q.y < -12.5:
                continue
            box((d.length / n - 0.03, 0.17, 0.20), (q.x, q.y, 0.07), stone, rot=(0, 0, math.atan2(d.y, d.x) + R.uniform(-0.04, 0.04)), bevel=0)
    for (x0, y0, x1, y1) in ((-3.3, 13.0, -3.3, 18.6), (3.3, 13.0, 3.3, 18.6), (-2.7, -19.0, -2.7, -13.0), (2.7, -19.0, 2.7, -13.0)):
        for i in range(10):
            t = (i + 0.5) / 10
            box((0.17, abs(y1 - y0) / 10 - 0.03, 0.20), (x0, y0 + (y1 - y0) * t, 0.07), stone, bevel=0)
    # Terra remexida por baixo das plantas, dos dois lados do fundo.
    for s_ in (-1, 1):
        terreno([(s_ * 3.45, 13.2), (s_ * 5.2, 13.4), (s_ * 8.6, 7.6), (s_ * 11.2, 8.6), (s_ * 11.2, 18.6), (s_ * 3.45, 18.6)][::s_], [], 0.004, soil, 0.6)
    # --- ao fundo, a estufa: o muro, os vidros, o arco grande e o telhado inclinado -------------------------------------------------
    fy = 19.0
    box((24.0, 0.5, 0.9), (0, fy + 0.1, 0.45), stone, bevel=0.04, seg=1, pri=0.9)
    box((24.0, 0.62, 0.10), (0, fy + 0.08, 0.93), white, bevel=0.03, seg=1)
    arch, zc = 3.3, 3.3
    for ix in range(-6, 6):
        for iz in range(4):
            x, z = ix * 2.0 + 1.0, 1.0 + 0.55 + iz * 1.05
            if abs(x) < arch + 0.2:
                continue
            for h in (-0.5, 0.5):
                box((0.93, 0.02, 0.98), (x + h, fy + 0.08, z), pane, bevel=0, pri=0.8)
    for ix in range(-6, 7):
        x = ix * 2.0
        if abs(x) >= arch - 0.1:
            tube([(x, fy, 0.9), (x, fy, 5.35)], 0.085, white, seg=8, steps=1)
            ball(0.15, (x, fy, 5.52), brass, seg=10)
        if abs(x + 1.0) >= arch + 0.1 and ix < 6:
            tube([(x + 1.0, fy + 0.03, 0.95), (x + 1.0, fy + 0.03, 5.2)], 0.035, white, seg=6, steps=1)
            tube([(x + 1.0 - 0.95 * math.cos(PI * i / 10), fy, 4.35 + 0.8 * math.sin(PI * i / 10)) for i in range(11)], 0.04, white, seg=6, steps=1)
    for s_ in (-1, 1):
        for z in (2.05, 3.1, 4.15):
            tube([(s_ * arch, fy + 0.02, z), (s_ * 12, fy + 0.02, z)], 0.032, white, seg=6, steps=1)
        box((12 - arch, 0.34, 0.20), (s_ * (12 + arch) / 2, fy, 5.25), white, bevel=0.05, seg=1)
    # O arco: a porta em baixo e o leque de vidro em cima.
    for k in range(12):
        a0, a1 = PI * k / 12, PI * (k + 1) / 12

        def gomo(u, v, a0=a0, a1=a1):
            a, r = a0 + (a1 - a0) * (0.04 + 0.92 * u), arch * (0.36 + 0.62 * v)
            return (r * math.cos(a), fy + 0.06, zc + r * math.sin(a))
        sheet(gomo, 2, 2, pane, group="folhas")
    for k in range(13):
        a = PI * k / 12
        tube([(0.34 * arch * math.cos(a), fy, zc + 0.34 * arch * math.sin(a)), (arch * math.cos(a), fy, zc + arch * math.sin(a))], 0.035, white, seg=6, steps=1)
    for r, w in ((arch, 0.12), (arch * 0.68, 0.04), (arch * 0.35, 0.06), (arch + 0.28, 0.06)):
        tube([(r * math.cos(PI * i / 24), fy - 0.02, zc + r * math.sin(PI * i / 24)) for i in range(25)], w, white, seg=8, steps=1)
    sheet(lambda u, v: (arch * 0.34 * v * math.cos(PI * u), fy + 0.06, zc + arch * 0.34 * v * math.sin(PI * u)), 12, 2, mat("sol_vidro", "#ffd36a", "#ffb43a", emit=1.1, tint=0), group="folhas")
    for ix in range(-3, 3):
        for iz in range(2):
            box((1.02, 0.02, 1.08), (ix * 1.1 + 0.55, fy + 0.06, 1.55 + iz * 1.16), pane, bevel=0)
    for ix in range(-3, 4):
        tube([(ix * 1.1, fy, 0.9), (ix * 1.1, fy, zc)], 0.05 if ix % 2 else 0.075, white, seg=6, steps=1)
    for z in (2.12, zc):
        tube([(-arch, fy, z), (arch, fy, z)], 0.055, white, seg=6, steps=1)
    # A abóbada de vidro por trás do arco, com as costelas de ferro.
    for i in range(3):
        for k in range(12):
            a0, a1 = PI * k / 12, PI * (k + 1) / 12
            y0 = fy + 0.25 + i * 1.7
            sheet(lambda u, v, a0=a0, a1=a1, y0=y0: (arch * math.cos(a0 + (a1 - a0) * (0.04 + 0.92 * u)), y0 + 1.62 * v, zc + arch * math.sin(a0 + (a1 - a0) * (0.04 + 0.92 * u))), 1, 1, pane, pri=0.8, group="folhas")
        tube([((arch + 0.03) * math.cos(PI * q / 24), fy + 0.2 + (i + 1) * 1.7, zc + (arch + 0.03) * math.sin(PI * q / 24)) for q in range(25)], 0.06, white, seg=6, steps=1, pri=0.8)
    for k in range(1, 12):
        a = PI * k / 12
        tube([((arch + 0.02) * math.cos(a), fy + 0.2, zc + (arch + 0.02) * math.sin(a)), ((arch + 0.02) * math.cos(a), fy + 5.3, zc + (arch + 0.02) * math.sin(a))], 0.035, white, seg=6, steps=1, pri=0.8)
    # O telhado de vidro, a subir para trás.
    for s_ in (-1, 1):
        for ix in range(8):
            x = s_ * (arch + 0.55 + ix * 1.1)
            for k in range(3):
                y0, y1 = fy + 0.2 + k * 1.6, fy + 0.2 + (k + 1) * 1.6
                z0, z1 = 5.4 + 3.9 * math.sin(k / 3 * PI / 2), 5.4 + 3.9 * math.sin((k + 1) / 3 * PI / 2)
                sheet(lambda u, v, x=x, y0=y0, y1=y1, z0=z0, z1=z1: (x - 0.5 + u, y0 + (y1 - y0) * v * 0.97, z0 + (z1 - z0) * v * 0.97), 1, 1, pane, pri=0.7, group="folhas")
            tube([(x + s_ * 0.55, fy + 0.2 + i * 0.6, 5.42 + 3.9 * math.sin(i / 8 * PI / 2)) for i in range(9)], 0.045, white, seg=6, steps=1, pri=0.7)
    # Os lados: um muro baixo com vidros (de lado, vê-se por cima).
    for s_ in (-1, 1):
        box((0.4, 34.0, 0.8), (s_ * 12.0, 2.0, 0.4), stone, bevel=0.03, seg=1, pri=0.5)
        for k in range(17):
            y = -14.0 + k * 2.0
            box((0.02, 1.88, 2.7), (s_ * 12.02, y, 2.2), pane, bevel=0, pri=0.45)
            tube([(s_ * 11.95, y + 1.0, 0.8), (s_ * 11.95, y + 1.0, 3.7)], 0.06, white, seg=6, steps=1, pri=0.5)
        box((0.24, 34.0, 0.14), (s_ * 11.98, 2.0, 3.65), white, bevel=0.03, seg=1, pri=0.5)
    # --- o lago redondo, atrás da baliza do rival -----------------------------------------------------------------------------------
    lx, ly = 0.0, 15.7
    lathe([(1.42, 0.0), (1.80, 0.0), (1.84, 0.34), (1.92, 0.42), (1.92, 0.52), (1.50, 0.52), (1.46, 0.44), (1.42, 0.30)], (lx, ly, 0), stone, 40, pri=1.2)
    lathe([(0.0, 0.36), (1.48, 0.36)], (lx, ly, 0), water, 40)
    lathe([(0.0, 0.3), (0.34, 0.3), (0.26, 0.55), (0.16, 0.7), (0.16, 1.05), (0.62, 1.32), (0.70, 1.42), (0.60, 1.42), (0.0, 1.34)], (lx, ly, 0), stone, 26, pri=1.2)
    lathe([(0.0, 1.38), (0.58, 1.385)], (lx, ly, 0), water, 24)
    for k in range(9):
        a, rr = k * 2.4, R.uniform(0.75, 1.25)
        sheet(lambda u, v, a=a, rr=rr: (lx + rr * math.cos(a) + 0.20 * v * math.cos(u * 5.7 + a), ly + rr * math.sin(a) + 0.20 * v * math.sin(u * 5.7 + a), 0.375), 9, 1, light[k % 2], group="folhas", sway=0.1)
        if k % 3 == 0:
            flores(lx + rr * math.cos(a), ly + rr * math.sin(a), 0.42, 1, petals[0], 0.0, 0.14)
    # --- as plantas grandes do fundo, dos dois lados -------------------------------------------------------------------------------------
    for (x, y, h, ln, kind) in ((-4.6, 17.4, 4.2, 2.3, "p"), (4.7, 17.2, 4.6, 2.4, "p"), (-9.6, 16.4, 4.8, 2.5, "p"), (9.7, 15.8, 4.3, 2.4, "p"), (-7.2, 17.6, 1.9, 2.3, "b"), (7.3, 17.7, 2.0, 2.3, "b"),
                                 (-8.6, 13.8, 1.6, 2.1, "b"), (8.7, 13.4, 1.7, 2.1, "b"), (-10.6, 10.6, 3.6, 2.2, "p"), (10.7, 10.2, 3.9, 2.2, "p"), (-6.0, 14.9, 1.1, 1.7, "b"), (6.1, 14.8, 1.2, 1.7, "b"),
                                 (-10.2, 3.4, 1.7, 2.0, "b"), (10.3, 2.6, 1.7, 2.0, "b"), (-10.2, -4.6, 1.6, 2.0, "b"), (10.2, -5.2, 1.6, 2.0, "b"), (-7.4, -13.6, 1.5, 2.1, "b"), (7.5, -13.8, 1.5, 2.1, "b")):
        x, y = x + R.uniform(-0.15, 0.15), y + R.uniform(-0.15, 0.15)
        (palmeira if kind == "p" else bananeira)(x, y, h, ln, light if (x + y) % 2 > 1 else deep)
    # O meio e o baixo dos canteiros: fetos, buxos e flores, sem tocar no caminho.
    done = []
    tries = 0
    while len(done) < 118 and tries < 6000:
        tries += 1
        x, y = R.uniform(-11.2, 11.2), R.uniform(-17.5, 18.2)
        if (y < -15.5 and abs(x) > 8.0) or c.away((x, y)) < 2.65 or (abs(x) < 3.9 and y > 12.0) or (abs(x) < 3.3 and y < -12.0) or any((x - a) ** 2 + (y - b) ** 2 < 0.95 ** 2 for a, b in done):
            continue
        far = abs(x) > 8.6 and y < 8
        if far and R.random() < 0.6:
            continue
        done.append((x, y))
        kind = R.random()
        if kind < 0.42:
            fetos(x, y, 0.02, R.uniform(0.85, 1.25), deep if R.random() < 0.55 else light, 11)
        elif kind < 0.62:
            bola(x, y, 0.30, R.uniform(0.34, 0.52), light[len(done) % 2])
        elif kind < 0.86:
            roseta((x, y, 0.02), 9, 0.55, 0.22, light, rise=1.0, droop=0.8, nv=3)
            flores(x, y, 0.42, 9, petals[len(done) % 4], 0.38, 0.15)
        else:
            roseta((x, y, 0.02), 10, 0.95, 0.30, deep, rise=1.3, droop=1.0, nv=5)
    # --- os pormenores junto ao campo: vasos, a bancada das sementeiras e o depósito de cobre da rega -----------------------------------
    for (x, y) in ((-3.75, 13.6), (3.75, 13.6), (-3.75, 18.0), (3.75, 18.0), (-3.2, -13.4), (3.2, -13.4)):
        canto(x, y, 0.42, 0.62, light[0])
    bx = -6.95
    for k in range(5):
        box((0.17, 2.6, 0.05), (bx - 0.36 + k * 0.18, 0, 0.74), wood, bevel=0.01, seg=1)
    for y in (-1.15, 1.15):
        for x in (-0.36, 0.36):
            box((0.10, 0.10, 0.72), (bx + x, y, 0.36), wood, bevel=0.01, seg=1)
    for k in range(6):
        y = -1.05 + k * 0.42
        vaso((bx + (0.17 if k % 2 else -0.17), y, 0.77), 0.15, 0.22, clay if k % 3 else blue, soil, pri=1.2)
        roseta((bx + (0.17 if k % 2 else -0.17), y, 0.96), 7, 0.30, 0.13, light if k % 2 else deep, rise=1.2, droop=0.9, nv=3)
    tx, ty = 7.0, 0.1
    lathe([(0.0, 0.0), (0.62, 0.0), (0.62, 0.10), (0.52, 0.16), (0.52, 1.30), (0.58, 1.34), (0.58, 1.42), (0.40, 1.62), (0.14, 1.70), (0.0, 1.70)], (tx, ty, 0), copper, 26, pri=1.2)
    for z in (0.45, 0.95):
        torus(0.53, 0.03, (tx, ty, z), brass, seg=26, side=6)
    cyl(0.17, 0.05, (tx - 0.52, ty, 0.72), white, rot=(0, -PI / 2, 0), seg=18)
    tube([(tx, ty + 0.5, 0.35), (tx, ty + 1.1, 0.30), (tx, ty + 1.25, 0.12), (tx, ty + 3.2, 0.08)], 0.055, copper, seg=8)
    tube([(tx, ty - 0.5, 0.35), (tx, ty - 1.1, 0.30), (tx, ty - 1.25, 0.12), (tx, ty - 3.2, 0.08)], 0.055, copper, seg=8)
    torus(0.15, 0.022, (tx, ty + 1.15, 0.52), team[1] if False else brass, seg=16, side=6)
    # Cá em baixo: o carrinho de mão cheio de flores e os caixotes, um de cada lado do caminho.
    m = place((-4.5, -14.3, 0.0), (0, 0, 0.5))
    for s_ in (-1, 1):
        ripa_ = [(s_ * 0.34, -1.05, 0.62), (s_ * 0.30, 0.1, 0.40), (s_ * 0.10, 0.95, 0.24)]
        tube(ripa_, 0.035, wood, seg=6, steps=1, at=m)
        box((0.05, 0.05, 0.42), (s_ * 0.33, -0.42, 0.21), wood, bevel=0, at=m)
    prism([(-0.42, -0.55), (0.42, -0.55), (0.50, 0.48), (-0.50, 0.48)], 0.40, (0, 0, 0.46), blue, bevel=0.03, at=m)
    box((0.74, 0.86, 0.05), (0, -0.04, 0.87), soil, bevel=0, at=m)
    torus(0.24, 0.055, (0, 1.0, 0.25), mat("borracha", "#33312f", rough=0.8), rot=(0, PI / 2, 0), seg=20, side=8, at=m)
    q = m @ Vector((0, 0, 0.92))
    roseta(q, 8, 0.45, 0.20, light, rise=1.0, droop=0.8, nv=3)
    flores(q.x, q.y, q.z + 0.22, 12, petals[0], 0.34, 0.16)
    for (x, y, z, a) in ((4.35, -14.2, 0.0, 0.2), (5.05, -13.9, 0.0, -0.3), (4.65, -14.05, 0.46, 0.5)):
        m = place((x, y, z), (0, 0, a))
        for k in range(3):
            for s_ in (-1, 1):
                box((0.72, 0.035, 0.12), (0, s_ * 0.24, 0.07 + k * 0.15), wood, bevel=0, at=m)
                box((0.035, 0.50, 0.12), (s_ * 0.35, 0, 0.07 + k * 0.15), wood, bevel=0, at=m)
        box((0.66, 0.44, 0.05), (0, 0, 0.34), soil, bevel=0, at=m)
        for q in range(2):
            roseta(m @ Vector((-0.16 + 0.32 * q, 0, 0.36)), 8, 0.27, 0.16, light if q else deep, rise=0.95, droop=0.6, nv=3, tip=0.7)
    # Candeeiros de ferro no caminho do fundo.
    for x in (-2.75, 2.75):
        lathe([(0.0, 0.0), (0.16, 0.0), (0.14, 0.12), (0.05, 0.22), (0.045, 2.0), (0.10, 2.06), (0.0, 2.08)], (x, 14.0, 0), white, 12)
        ball(0.20, (x, 14.0, 2.26), mat("luz_quente", "#fff0c0", emit=1.6, tint=0), seg=14)
        torus(0.13, 0.03, (x, 14.0, 2.08), brass, seg=14, side=6)


# ------------------------------------------------------------------------------------------------
def campo_de_prova(c):
    """O chão do campo (é do jogo): só para a luz e para a prova."""
    me = bpy.data.meshes.new("campo")
    me.from_pydata([(p.x, p.y, 0.0) for p in c.rim], [], [list(range(len(c.rim)))[::-1]])
    o = bpy.data.objects.new("campo", me)
    bpy.context.scene.collection.objects.link(o)
    m = bpy.data.materials.new("campo")
    m.use_nodes = True
    m.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*K.rgb("#274a45"), 1)
    m.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = 0.35
    me.materials.append(m)
    return o


CHAO = (-8.0, -12.0, 16.0, 24.0)          # o retângulo do chão do campo na imagem da luz: x, y, largura, altura


def cozer_chao(name, c):
    """A luz que chega ao chão do campo (o encosto da borda, as cores que refletem nele), para o jogo a multiplicar no chão dele."""
    import numpy as np
    import subprocess
    sc = bpy.context.scene
    o = bpy.data.objects["campo"]
    uv = o.data.uv_layers.new(name="UVMap")
    for loop in o.data.loops:
        p = o.data.vertices[loop.vertex_index].co
        uv.data[loop.index].uv = ((p.x - CHAO[0]) / CHAO[2], (p.y - CHAO[1]) / CHAO[3])
    m = o.data.materials[0]
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (0.8, 0.8, 0.8, 1)
    b.inputs["Roughness"].default_value = 1.0
    b.inputs["Specular IOR Level"].default_value = 0.0
    side = 512
    img = bpy.data.images.new("chao", side, side, float_buffer=True)
    img.colorspace_settings.name = "Non-Color"
    t = m.node_tree.nodes.new("ShaderNodeTexImage")
    t.image = img
    m.node_tree.nodes.active = t
    bpy.ops.object.select_all(action="DESELECT")
    o.hide_render = False
    o.select_set(True)
    bpy.context.view_layer.objects.active = o
    sc.cycles.samples = 48
    sc.render.bake.margin = 24
    bpy.ops.object.bake(type="COMBINED")
    light = K._denoise(img, side)
    grey = light @ np.array([0.2126, 0.7152, 0.0722], np.float32)
    inside = grey > 1e-4
    ref = float(np.median(grey[inside]))
    tint = np.median(light[inside], axis=0) / ref
    ratio = np.clip(light / (ref * tint) / 1.25, 0.0, 1.0)
    enc = (ratio[::-1] * 255.0 + 0.5).astype(np.uint8)
    raw = K.QA / "chao.ppm"
    raw.write_bytes(b"P6\n%d %d\n255\n" % (side, side) + enc.tobytes())
    subprocess.run(["convert", str(raw), "-quality", "90", str(OUT / ("%s_chao.jpg" % name))], check=True)
    raw.unlink()
    K.log("CHAO", (OUT / ("%s_chao.jpg" % name)).stat().st_size // 1024, "KB")


def camera(c, low=False):
    sc = bpy.context.scene
    cam = bpy.data.cameras.new("cam")
    cam.sensor_fit = "VERTICAL"
    cam.angle = math.radians(60 if low else c.fov)
    cam.clip_end = 400
    o = bpy.data.objects.new("cam", cam)
    sc.collection.objects.link(o)
    o.location = Vector((0.8, -13.5, 3.6)) if low else c.eye
    o.rotation_euler = (Vector((0, 1, -0.14)) if low else c.way).to_track_quat("-Z", "Y").to_euler()
    sc.camera = o
    sc.render.resolution_x, sc.render.resolution_y = 432, 936


def olhos(c):
    """De onde se pode ver a arena: a partida (primeiro), a câmara a rodar e por trás do robô."""
    far = c.eye.length
    out = [c.eye.copy()]
    for yaw in (-1.0, -0.6, -0.3, 0.3, 0.6, 1.0):
        out.append(Matrix.Rotation(yaw, 3, "Z") @ c.eye)
    for y in (-9.0, -4.0, 1.0):
        for x in (-3.0, 3.0):
            out.append(Vector((x, y, 3.2)))
    return out, far


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if not args or args[0] not in ARENAS:
        print(__doc__)
        return
    name = args[0]
    K.reset()
    c = Campo(name)
    ARENAS[name](c)
    campo_de_prova(c)
    tris = sum(sum(len(f.vertices) - 2 for f in p[0].data.polygons) for p in K.PARTS)
    K.log("arena", name, len(K.PARTS), "formas", tris, "triângulos")
    camera(c, "rasteiro" in args)
    if len(args) > 1 and args[1] == "prova":
        K.prova(args[2], 14)
    elif len(args) > 1 and args[1] == "chao":
        cozer_chao(name, c)
    else:
        nums = [int(a) for a in args[1:] if a.isdigit()]
        eyes, far = olhos(c)
        K.bake(name, 1.0, nums[0] if nums else 16, nums[1] if len(nums) > 1 else 2048, eyes=eyes, ref=far, out=OUT)
        cozer_chao(name, c)


if __name__ == "__main__":
    main()
