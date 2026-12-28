"""A oficina dos cenários dos personagens (tools/blender/cenarios.py): materiais, formas, luz cozida numa imagem.

Cada cenário é um palco à volta do robô, visto de uma câmara quase parada (o hangar e o lobby). Modela-se com
estas formas, a luz do Cycles coze-se numa só imagem (a cor já iluminada, com o que o material tem de grão, veios,
desgaste e sujidade) e o jogo desenha tudo sem luz (shaders/cenario.gdshader), numa malha por peça que mexe.

Espaço do Blender: o robô está na origem, virado para a câmara (-Y); +X é a direita do ecrã, +Y vai para o fundo.
No jogo fica (x, z, -y).
"""
import json
import math
import random
import sys
import time
import warnings
from pathlib import Path

import bmesh
import bpy
import numpy as np
from bpy_extras import bmesh_utils
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

warnings.filterwarnings("ignore", category=DeprecationWarning)
ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "art" / "cenarios"
QA = ROOT / ".qa" / "cenarios"
RANGE = 2.0                      # a luz guarda-se a metade (cabe até ao dobro do branco)
CAM_BACK = 5.7                   # a câmara do hangar, mais ou menos
CAM_TILT = 0.10
_T0 = time.time()

PARTS = []                       # [objeto, peça, prioridade, abana]
PIVOTS = {"fixo": Vector((0, 0, 0))}
GIRA = set()                     # as peças que se veem de todos os lados
_MATS = {}
RNG = random.Random(3)


def log(*a):
    print("[%6.1fs]" % (time.time() - _T0), *a, flush=True)


# ------------------------------------------------------------------------------------------------
# Materiais
# ------------------------------------------------------------------------------------------------
def rgb(h):
    """'#rrggbb' (sRGB) em luz linear."""
    if not isinstance(h, str):
        return tuple(h)
    h = h.lstrip("#")
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def mat(name, base, base2=None, rough=0.6, metal=0.0, noise=5.0, tint=0.10, bump=0.0, bump_scale=40.0, grain=None,
        edge=0.0, edge_color=None, grime=0.0, grime_color=(0.02, 0.018, 0.015), emit=0.0, spots=None, sheen=0.0):
    """Um material com vida: duas cores misturadas por ruído (ou em veios, com `grain` = eixo local), um tom por peça,
    relevo, arestas gastas e sujidade nos cantos. `spots` = (cor, escala, quanto) põe manchas (musgo, ferrugem)."""
    if name in _MATS:
        return _MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    N, L = nt.nodes, nt.links
    bsdf = N["Principled BSDF"]
    at = N.new("ShaderNodeAttribute")
    at.attribute_name = "loc"
    coords = at.outputs["Vector"]
    base, base2 = rgb(base), rgb(base2 if base2 is not None else base)
    if base2 == base:
        base2 = tuple(c * 0.72 for c in base)

    def mapped(scale):
        k = N.new("ShaderNodeMapping")
        k.inputs["Scale"].default_value = scale
        L.new(coords, k.inputs["Vector"])
        return k.outputs["Vector"]

    def tex_noise(vec, scale, detail=5.0, dist=0.0, rough_=0.55):
        n = N.new("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Distortion"].default_value = dist
        n.inputs["Roughness"].default_value = rough_
        L.new(vec, n.inputs["Vector"])
        return n.outputs["Fac"]

    def ramp(fac, lo, hi):
        r = N.new("ShaderNodeMapRange")
        r.inputs["From Min"].default_value = lo
        r.inputs["From Max"].default_value = hi
        L.new(fac, r.inputs["Value"])
        return r.outputs["Result"]

    def mix(fac, a, b, blend="MIX"):
        x = N.new("ShaderNodeMix")
        x.data_type = "RGBA"
        x.blend_type = blend
        for sock, v in ((x.inputs[0], fac), (x.inputs[6], a), (x.inputs[7], b)):
            if isinstance(v, bpy.types.NodeSocket):
                L.new(v, sock)
            elif isinstance(v, (int, float)):
                sock.default_value = v
            else:
                sock.default_value = (*v[:3], 1.0)
        return x.outputs[2]

    height = None
    if grain:
        s = [22.0, 22.0, 22.0]
        s["xyz".index(grain)] = 1.3
        streak = tex_noise(mapped(s), 1.0, 7.0, 0.6, 0.62)
        s2 = [5.5, 5.5, 5.5]
        s2["xyz".index(grain)] = 0.5
        broad = tex_noise(mapped(s2), 1.0, 3.0, 1.2)
        color = mix(ramp(streak, 0.32, 0.70), base2, base)
        color = mix(ramp(broad, 0.35, 0.75), color, mix(0.5, color, tuple(c * 1.18 for c in base)))
        height = streak
    else:
        color = mix(ramp(tex_noise(coords, noise), 0.30, 0.72), base2, base)
    if spots:
        color = mix(ramp(tex_noise(coords, spots[1], 6.0, 0.4), 1.0 - spots[2], 1.0 - spots[2] + 0.12), color, rgb(spots[0]))
    # O tom de cada peça.
    tone = N.new("ShaderNodeAttribute")
    tone.attribute_name = "tom"
    hsv = N.new("ShaderNodeHueSaturation")
    k = N.new("ShaderNodeMapRange")
    k.inputs["To Min"].default_value = 1.0 - tint
    k.inputs["To Max"].default_value = 1.0 + tint
    L.new(tone.outputs["Fac"], k.inputs["Value"])
    L.new(k.outputs["Result"], hsv.inputs["Value"])
    L.new(color, hsv.inputs["Color"])
    color = hsv.outputs["Color"]
    if edge > 0.0:
        geo = N.new("ShaderNodeNewGeometry")
        bev = N.new("ShaderNodeBevel")
        bev.samples = 4
        bev.inputs["Radius"].default_value = 0.014
        dot = N.new("ShaderNodeVectorMath")
        dot.operation = "DOT_PRODUCT"
        L.new(geo.outputs["Normal"], dot.inputs[0])
        L.new(bev.outputs["Normal"], dot.inputs[1])
        worn = N.new("ShaderNodeMapRange")
        worn.inputs["From Min"].default_value = 0.995
        worn.inputs["From Max"].default_value = 0.88
        worn.inputs["To Max"].default_value = edge
        L.new(dot.outputs["Value"], worn.inputs["Value"])
        scratch = ramp(tex_noise(coords, 26.0, 4.0), 0.35, 0.62)
        both = N.new("ShaderNodeMath")
        both.operation = "MULTIPLY"
        L.new(worn.outputs["Result"], both.inputs[0])
        L.new(scratch, both.inputs[1])
        color = mix(both.outputs["Value"], color, rgb(edge_color) if edge_color else tuple(min(1.0, c * 1.9 + 0.06) for c in base))
    if grime > 0.0:
        ao = N.new("ShaderNodeAmbientOcclusion")
        ao.samples = 4
        ao.inputs["Distance"].default_value = 0.16
        dirt = N.new("ShaderNodeMapRange")
        dirt.inputs["From Min"].default_value = 0.85
        dirt.inputs["From Max"].default_value = 0.25
        dirt.inputs["To Max"].default_value = grime
        L.new(ao.outputs["AO"], dirt.inputs["Value"])
        color = mix(dirt.outputs["Result"], color, grime_color)
    L.new(color, bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if sheen:
        bsdf.inputs["Sheen Weight"].default_value = sheen
    if emit > 0.0:
        L.new(color, bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit
        m["luz"] = 1.0
    if bump > 0.0:
        b = N.new("ShaderNodeBump")
        b.inputs["Strength"].default_value = bump
        b.inputs["Distance"].default_value = 0.01
        L.new(height if height is not None else tex_noise(coords, bump_scale, 6.0), b.inputs["Height"])
        L.new(b.outputs["Normal"], bsdf.inputs["Normal"])
    _MATS[name] = m
    return m


# Os que se usam em quase todos.
def aco(name="aco", c="#9aa3ad", **k):
    return mat(name, c, rough=k.pop("rough", 0.32), metal=k.pop("metal", 0.9), noise=9, bump=0.08, bump_scale=70, edge=k.pop("edge", 0.5), grime=k.pop("grime", 0.5), **k)


def latao(name="latao", c="#d8a23c", **k):
    return mat(name, c, k.pop("c2", "#8a5a1c"), rough=k.pop("rough", 0.28), metal=0.95, noise=7, edge=k.pop("edge", 0.6), edge_color=k.pop("edge_color", "#ffe3a0"), grime=k.pop("grime", 0.55), **k)


def ferro(name="ferro", c="#3a3d44", **k):
    return mat(name, c, k.pop("c2", "#24262b"), rough=k.pop("rough", 0.5), metal=k.pop("metal", 0.7), noise=10, bump=0.18, bump_scale=60, edge=k.pop("edge", 0.55), edge_color=k.pop("edge_color", "#a9b0ba"), grime=k.pop("grime", 0.4), **k)


def tinta(name, c, c2=None, **k):
    """Metal pintado, com as arestas gastas."""
    return mat(name, c, c2, rough=k.pop("rough", 0.42), metal=0.0, noise=4, tint=0.06, edge=k.pop("edge", 0.55), edge_color=k.pop("edge_color", "#c9ced6"), grime=k.pop("grime", 0.45), bump=0.06, bump_scale=50, **k)


def madeira(name, c, c2, grain="y", **k):
    return mat(name, c, c2, rough=k.pop("rough", 0.62), grain=grain, tint=k.pop("tint", 0.20), bump=k.pop("bump", 0.30), edge=k.pop("edge", 0.35), grime=k.pop("grime", 0.7), **k)


# ------------------------------------------------------------------------------------------------
# Formas
# ------------------------------------------------------------------------------------------------
def _dress(me, m, group, pri, sway, matrix, smooth):
    """A malha ainda em coordenadas locais: guarda-as para as texturas, dá-lhe um tom e põe-na no sítio."""
    n = len(me.vertices)
    co = np.empty(n * 3, np.float32)
    me.vertices.foreach_get("co", co)
    shift = np.array([RNG.uniform(-40, 40) for _ in range(3)], np.float32)
    at = me.attributes.new("loc", "FLOAT_VECTOR", "POINT")
    at.data.foreach_set("vector", (co.reshape(-1, 3) + shift).ravel())
    tone = me.attributes.new("tom", "FLOAT", "POINT")
    tone.data.foreach_set("value", np.full(n, RNG.random(), np.float32))
    if smooth is not None:
        me.polygons.foreach_set("use_smooth", np.ones(len(me.polygons), bool))
        if smooth < 180:
            me.set_sharp_from_angle(angle=math.radians(smooth))
    me.transform(matrix)
    if matrix.determinant() < 0:
        me.flip_normals()
    me.materials.append(m)
    ob = bpy.data.objects.new(me.name, me)
    bpy.context.scene.collection.objects.link(ob)
    PARTS.append([ob, group, pri, sway])
    return ob


def place(loc=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
    s = scale if isinstance(scale, (tuple, list, Vector)) else (scale,) * 3
    r = Matrix.Rotation(rot[2], 4, "Z") @ Matrix.Rotation(rot[1], 4, "Y") @ Matrix.Rotation(rot[0], 4, "X")
    return Matrix.Translation(Vector(loc)) @ r @ Matrix.Diagonal((*s, 1.0))


def from_bm(bm, m, group="fixo", pri=1.0, sway=0.0, at=None, smooth=38, name="peca", pano=False, certo=False, eixo=False):
    """`certo`: as faces já vêm viradas para fora; `eixo`: é redonda à volta de Z, e é por aí que se sabe onde é fora."""
    me = bpy.data.meshes.new(name)
    if not certo:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # Uma casca aberta (um pano, uma cinta) não tem dentro nem fora: vê-se dos dois lados (_cull vira-a para a câmara).
    # 1 = um pano a sério; 0.6 = um tubo ou um torneado sem tampas, que visto a toda a volta tem o lado de fora.
    aberta = any(not e.is_manifold for e in bm.edges)
    if aberta and not pano:          # um disco (o vidro de uma vigia) também é um pano: só tem um lado
        pano = sum((f.normal * f.calc_area() for f in bm.faces), Vector()).length > 0.93 * sum(f.calc_area() for f in bm.faces)
    me["folha"] = (1.0 if pano else 0.6) if aberta else 0.0
    if aberta and eixo and sum((f.normal.x * f.calc_center_median().x + f.normal.y * f.calc_center_median().y) * f.calc_area() for f in bm.faces) < 0.0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    return _dress(me, m, group, pri, sway, at if at is not None else Matrix.Identity(4), smooth)


def box(size, loc, m, rot=(0, 0, 0), bevel=0.012, seg=2, group="fixo", pri=1.0, taper=None, sway=0.0, at=None):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        k = 1.0
        if taper and v.co.z > 0:
            k = taper
        v.co = Vector((v.co.x * size[0] * k, v.co.y * size[1] * k, v.co.z * size[2]))
    if bevel > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=min(bevel, min(size) * 0.45), segments=seg, profile=0.6, affect="EDGES")
    return from_bm(bm, m, group, pri, sway, (at or Matrix.Identity(4)) @ place(loc, rot))


def lathe(profile, loc, m, seg=32, rot=(0, 0, 0), group="fixo", pri=1.0, smooth=38, arc=1.0, sway=0.0, scale=1.0, at=None):
    """Uma forma de revolução: [(raio, z), ...] à volta de Z."""
    bm = bmesh.new()
    n = seg if arc >= 0.999 else seg + 1
    rings = []
    for r, z in profile:
        if r < 1e-5:
            rings.append([bm.verts.new((0, 0, z))])
        else:
            rings.append([bm.verts.new((r * math.cos(math.tau * arc * i / seg), r * math.sin(math.tau * arc * i / seg), z)) for i in range(n)])
    for a, b in zip(rings, rings[1:]):
        for i in range(seg):
            j = (i + 1) % n if arc >= 0.999 else i + 1
            quad = [a[i % len(a)], a[j % len(a)], b[j % len(b)], b[i % len(b)]]
            quad = list(dict.fromkeys(quad))
            if len(quad) >= 3:
                try:
                    bm.faces.new(quad)
                except ValueError:
                    pass
    return from_bm(bm, m, group, pri, sway, (at or Matrix.Identity(4)) @ place(loc, rot, scale), smooth, eixo=True)


def cyl(r, h, loc, m, rot=(0, 0, 0), r2=None, seg=24, bevel=0.008, group="fixo", pri=1.0, sway=0.0, at=None):
    """Cilindro ao longo de Z, centrado; r2 = raio de cima."""
    r2 = r if r2 is None else r2
    b = min(bevel, h * 0.3, max(min(r, r2) * 0.5, 1e-4))
    prof = [(0, -h / 2), (max(r - b, 0), -h / 2), (r, -h / 2 + b), (r2, h / 2 - b), (max(r2 - b, 0), h / 2), (0, h / 2)]
    return lathe(prof, loc, m, seg, rot, group, pri, sway=sway, at=at)


def ball(r, loc, m, scale=(1, 1, 1), rot=(0, 0, 0), seg=20, group="fixo", pri=1.0, rough=0.0, sway=0.0, at=None):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=max(6, seg // 2), radius=r)
    if rough > 0:
        off = Vector((RNG.random() * 50,) * 3)
        from mathutils import noise
        for v in bm.verts:
            v.co += v.co.normalized() * noise.noise(v.co * (1.4 / r) + off) * rough * r
    return from_bm(bm, m, group, pri, sway, (at or Matrix.Identity(4)) @ place(loc, rot, scale), 60 if rough == 0 else 50)


def smooth_path(pts, steps=6):
    """Catmull-Rom pelos pontos."""
    p = [Vector(q) for q in pts]
    if len(p) < 3 or steps <= 1:
        return p
    out = []
    for i in range(len(p) - 1):
        a, b, c, d = p[max(i - 1, 0)], p[i], p[i + 1], p[min(i + 2, len(p) - 1)]
        for k in range(steps):
            t = k / steps
            out.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(p[-1])
    return out


def tube(pts, r, m, seg=10, steps=6, closed=False, group="fixo", pri=1.0, r_end=None, sway=0.0, caps=True, at=None, twist=0.0, lobes=0):
    """Um tubo por uma linha; `lobes` e `twist` fazem dele uma corda torcida."""
    path = smooth_path(pts, steps)
    bm = bmesh.new()
    rings, up = [], None
    n = len(path)
    length = 0.0
    for i, p in enumerate(path):
        a, b = path[max(i - 1, 0)], path[min(i + 1, n - 1)]
        if closed:
            a, b = path[(i - 1) % n], path[(i + 1) % n]
        t = (b - a).normalized() if (b - a).length > 1e-9 else Vector((0, 0, 1))
        if up is None:
            up = t.orthogonal().normalized()
        up = (up - t * up.dot(t))
        up = up.normalized() if up.length > 1e-6 else t.orthogonal().normalized()
        side = t.cross(up)
        if i:
            length += (p - path[i - 1]).length
        rr = r if r_end is None else r + (r_end - r) * i / max(n - 1, 1)
        ring = []
        for k in range(seg):
            ang = math.tau * k / seg
            q = rr * (1.0 + (0.16 * math.cos(lobes * ang + length * twist) if lobes else 0.0))
            ring.append(bm.verts.new(p + (up * math.cos(ang) + side * math.sin(ang)) * q))
        rings.append(ring)
    m_ = len(rings)
    for i in range(m_ if closed else m_ - 1):
        a, b = rings[i], rings[(i + 1) % m_]
        for k in range(seg):
            bm.faces.new((a[k], a[(k + 1) % seg], b[(k + 1) % seg], b[k]))
    if caps and not closed:
        bm.faces.new(rings[0][::-1])
        bm.faces.new(rings[-1])
    return from_bm(bm, m, group, pri, sway, at, 50, certo=not caps and not closed)


def corda(pts, r, m, steps=8, **k):
    return tube(pts, r, m, seg=9, steps=steps, lobes=3, twist=2.2 / r * 0.35, **k)


def torus(r, w, loc, m, rot=(0, 0, 0), seg=40, side=10, group="fixo", pri=1.0, arc=1.0, sway=0.0, scale=1.0, at=None):
    n = max(3, int(seg * arc))
    if r > 0.22 and arc >= 0.999 and seg >= 24:          # às fatias: um anel inteiro deixava um buraco enorme na imagem
        for k in range(6):
            pts = [Vector((r * math.cos(math.tau * (k + i / (seg // 6)) / 6), r * math.sin(math.tau * (k + i / (seg // 6)) / 6), 0)) for i in range(seg // 6 + 1)]
            ob = tube(pts, w, m, seg=side, steps=1, caps=False, group=group, pri=pri, sway=sway, at=(at or Matrix.Identity(4)) @ place(loc, rot, scale))
        return ob
    pts = [Vector((r * math.cos(math.tau * arc * i / n), r * math.sin(math.tau * arc * i / n), 0)) for i in range(n if arc >= 0.999 else n + 1)]
    return tube(pts, w, m, seg=side, steps=1, closed=arc >= 0.999, group=group, pri=pri, sway=sway, at=(at or Matrix.Identity(4)) @ place(loc, rot, scale))


def sheet(fn, nu, nv, m, group="fixo", pri=1.0, thick=0.0, sway=0.0, at=None, smooth=60):
    """Uma superfície fn(u, v) -> (x, y, z), com u e v de 0 a 1 (velas, panos, terreno, folhas)."""
    bm = bmesh.new()
    g = [[bm.verts.new(fn(i / nu, j / nv)) for j in range(nv + 1)] for i in range(nu + 1)]
    for i in range(nu):
        for j in range(nv):
            bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
    if thick:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=thick)
    return from_bm(bm, m, group, pri, sway, at, smooth, pano=True)


def prism(outline, h, loc, m, rot=(0, 0, 0), bevel=0.006, group="fixo", pri=1.0, sway=0.0, at=None):
    """Um contorno 2D (x, y) com altura h em Z, centrado em z."""
    bm = bmesh.new()
    lo = [bm.verts.new((x, y, -h / 2)) for x, y in outline]
    hi = [bm.verts.new((x, y, h / 2)) for x, y in outline]
    n = len(outline)
    bm.faces.new(lo[::-1])
    bm.faces.new(hi)
    for i in range(n):
        bm.faces.new((lo[i], lo[(i + 1) % n], hi[(i + 1) % n], hi[i]))
    if bevel > 0:
        rim = [e for e in bm.edges if abs(e.verts[0].co.z - e.verts[1].co.z) < 1e-6]
        bmesh.ops.bevel(bm, geom=rim, offset=bevel, segments=2, profile=0.6, affect="EDGES")
    return from_bm(bm, m, group, pri, sway, (at or Matrix.Identity(4)) @ place(loc, rot))


def gear(r, teeth, h, loc, m, rot=(0, 0, 0), hole=0.25, spokes=0, group="fixo", pri=1.0, at=None):
    """Uma roda dentada, de eixo Z."""
    pts = []
    d = r * 0.16
    for i in range(teeth):
        for f, q in ((0.0, r - d), (0.22, r - d), (0.32, r), (0.60, r), (0.70, r - d)):
            a = math.tau * (i + f) / teeth
            pts.append((q * math.cos(a), q * math.sin(a)))
    bm = bmesh.new()
    inner = [(hole * r * math.cos(math.tau * i / len(pts)), hole * r * math.sin(math.tau * i / len(pts))) for i in range(len(pts))]
    rows = [[bm.verts.new((x, y, z)) for x, y in ring] for ring, z in ((pts, h / 2), (inner, h / 2), (inner, -h / 2), (pts, -h / 2))]
    n = len(pts)
    for a, b in ((0, 1), (1, 2), (2, 3), (3, 0)):
        for i in range(n):
            bm.faces.new((rows[a][i], rows[a][(i + 1) % n], rows[b][(i + 1) % n], rows[b][i]))
    ob = from_bm(bm, m, group, pri, 0.0, (at or Matrix.Identity(4)) @ place(loc, rot), 30)
    base = (at or Matrix.Identity(4)) @ place(loc, rot)
    if spokes:
        lathe([(r * 0.52, h * 0.5), (r * 0.56, h * 0.62), (r * 0.78, h * 0.62), (r * 0.82, h * 0.5)], (0, 0, 0), m, 40, group=group, pri=pri, at=base)
    return ob


def espelha():
    """A cena toda ao contrário: o que estava à esquerda passa para a direita (as peças, os eixos e as luzes)."""
    m = Matrix.Scale(-1.0, 4, Vector((1, 0, 0)))
    for ob, *_ in PARTS:
        ob.data.transform(m)
        ob.data.flip_normals()
    for k, q in PIVOTS.items():
        PIVOTS[k] = Vector((-q.x, q.y, q.z))
    for ob in bpy.context.scene.objects:
        if ob.type == "LIGHT":
            ob.matrix_world = m @ ob.matrix_basis @ m


def pivot(group, at, gira=False):
    """O eixo de uma peça que mexe; `gira` = dá a volta toda (fica com as costas também)."""
    PIVOTS[group] = Vector(at)
    if gira:
        GIRA.add(group)
    return group


# ------------------------------------------------------------------------------------------------
# A cena
# ------------------------------------------------------------------------------------------------
def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    PARTS.clear()
    PIVOTS.clear()
    GIRA.clear()
    PIVOTS["fixo"] = Vector((0, 0, 0))
    _MATS.clear()
    RNG.seed(3)
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"
    sc.cycles.max_bounces = 5
    sc.cycles.diffuse_bounces = 3
    sc.cycles.glossy_bounces = 2
    sc.cycles.transparent_max_bounces = 4
    sc.cycles.sample_clamp_indirect = 6.0
    sc.cycles.use_denoising = False
    sc.view_settings.view_transform = "AgX"
    sc.view_settings.look = "AgX - Medium High Contrast"
    sc.world = bpy.data.worlds.new("mundo")
    sc.world.use_nodes = True
    # Luz só de um lado: os planos de fundo que se põem a emitir não contam.


def sky(top, low, power=1.0):
    """O ambiente: uma cor em cima e outra em baixo."""
    nt = bpy.context.scene.world.node_tree
    bg = nt.nodes["Background"]
    co = nt.nodes.new("ShaderNodeTexCoord")
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    mr = nt.nodes.new("ShaderNodeMapRange")
    mr.inputs["From Min"].default_value = -0.35
    mr.inputs["From Max"].default_value = 0.7
    mx = nt.nodes.new("ShaderNodeMix")
    mx.data_type = "RGBA"
    mx.inputs[6].default_value = (*rgb(low), 1)
    mx.inputs[7].default_value = (*rgb(top), 1)
    nt.links.new(co.outputs["Generated"], sep.inputs[0])
    nt.links.new(sep.outputs["Z"], mr.inputs["Value"])
    nt.links.new(mr.outputs["Result"], mx.inputs[0])
    nt.links.new(mx.outputs[2], bg.inputs["Color"])
    bg.inputs["Strength"].default_value = power


def sun(direction, color, energy, soft=0.05):
    """O sol; `direction` = de onde vem."""
    l = bpy.data.lights.new("sol", "SUN")
    l.energy = energy
    l.color = rgb(color)
    l.angle = soft
    o = bpy.data.objects.new("sol", l)
    o.rotation_euler = Vector(direction).to_track_quat("Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(o)


def lamp(loc, color, power, size=0.3, to=None, wide=None):
    l = bpy.data.lights.new("luz", "AREA" if to is not None else "POINT")
    l.energy = power
    l.color = rgb(color)
    if to is not None:
        l.shape = "RECTANGLE"
        l.size = size
        l.size_y = wide or size
    else:
        l.shadow_soft_size = size
    o = bpy.data.objects.new("luz", l)
    o.location = loc
    if to is not None:
        o.rotation_euler = (Vector(loc) - Vector(to)).to_track_quat("Z", "Y").to_euler()
    bpy.context.scene.collection.objects.link(o)


def cam_at(yaw=0.0, tilt=CAM_TILT, back=CAM_BACK, focus=1.0):
    return Vector((math.sin(yaw) * math.cos(tilt) * back, -math.cos(yaw) * math.cos(tilt) * back, focus + math.sin(tilt) * back))


def camera(focus=1.0, back=CAM_BACK, tilt=CAM_TILT, wide=False):
    sc = bpy.context.scene
    c = bpy.data.cameras.new("cam")
    c.sensor_fit = "VERTICAL"
    c.angle = math.radians(30.0)
    o = bpy.data.objects.new("cam", c)
    sc.collection.objects.link(o)
    o.location = cam_at(0, tilt, back, focus)
    o.rotation_euler = (o.location - Vector((0, 0, focus))).to_track_quat("Z", "Y").to_euler()
    sc.camera = o
    sc.render.resolution_x, sc.render.resolution_y = (1040, 640) if wide else (432, 936)
    return o


def robot(skin, scale=1.0):
    """A miniatura do robô (tools/export_voltara_pieces.gd -- robos_novos), só para a prova."""
    path = ROOT / ".qa" / "voltara" / "robos" / ("%s_novo.glb" % skin)
    if not path.exists():
        return
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    m = bpy.data.materials.new("robo")
    m.use_nodes = True
    a = m.node_tree.nodes.new("ShaderNodeVertexColor")
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = 0.4
    m.node_tree.links.new(a.outputs[0], b.inputs["Base Color"])
    for o in set(bpy.data.objects) - before:
        if o.type == "MESH":
            o.data.materials.clear()
            o.data.materials.append(m)
            o.matrix_world = Matrix.Rotation(math.pi - 0.0, 4, "Z") @ Matrix.Scale(scale, 4) @ o.matrix_world


def prova(path, samples=24):
    sc = bpy.context.scene
    sc.cycles.samples = samples
    sc.cycles.use_denoising = True
    sc.render.image_settings.file_format = "PNG"
    sc.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    log("PROVA", path)


# ------------------------------------------------------------------------------------------------
# Cozer
# ------------------------------------------------------------------------------------------------
def _join():
    """Tudo numa malha, com a peça, a prioridade e o abanar de cada face em atributos."""
    names = sorted({p[1] for p in PARTS}, key=lambda n: (n != "fixo", n))
    for ob, group, pri, sway in PARTS:
        me = ob.data
        n = len(me.polygons)
        for key, value in (("peca", names.index(group)), ("prio", pri), ("abana", sway), ("acesa", float(me.materials[0].get("luz", 0.0))), ("folha", float(me.get("folha", 0.0)))):
            a = me.attributes.new(key, "FLOAT", "FACE")
            a.data.foreach_set("value", np.full(n, value, np.float32))
    bpy.ops.object.select_all(action="DESELECT")
    for ob, *_ in PARTS:
        ob.select_set(True)
    first = PARTS[0][0]
    bpy.context.view_layer.objects.active = first
    bpy.ops.object.join()
    return first, names


def _cull(ob, focus, names, eyes=None, fixas=(), volta=False):
    """Tira as faces que nenhuma vista do hangar (ou de `eyes`; a primeira é a principal) apanha: são texels para as que se veem."""
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.faces.ensure_lookup_table()
    front = eyes[0] if eyes else cam_at(0, CAM_TILT, CAM_BACK, focus)
    sheet_ = bm.faces.layers.float["folha"]
    for f in bm.faces:
        if f[sheet_] <= (0.8 if volta else 0.5):
            continue
        way = Vector((0, 0, 1)) if volta and abs(f.normal.z) > 0.55 else front - f.calc_center_median()          # uma folha deitada mostra o lado do sol
        if way.dot(f.normal) < 0.0:
            f.normal_flip()
    tree = BVHTree.FromBMesh(bm)
    eyes = eyes or [cam_at(y, t, b, focus) for y in (-0.16, 0.0, 0.16) for t, b in ((0.02, CAM_BACK), (0.10, CAM_BACK), (0.10, CAM_BACK * 1.5), (0.5, CAM_BACK), (1.0, CAM_BACK))]
    group = bm.faces.layers.float["peca"]
    whole = {names.index(g) for g in GIRA if g in names}
    prio = bm.faces.layers.float["prio"]
    if volta:
        gone = _tapadas(bm, tree, eyes, group, names, fixas)
        total = len(bm.faces)
        bmesh.ops.delete(bm, geom=gone, context="FACES")
        bm.to_mesh(ob.data)
        bm.free()
        log("faces", total, "->", total - len(gone))
        return
    gone = []
    for f in bm.faces:
        if int(f[group] + 0.5) in whole:          # as costas levam menos imagem, mas estão lá
            if (front - f.calc_center_median()).dot(f.normal) <= 0.0:
                f[prio] *= 0.55
            continue
        c = f.calc_center_median()
        spots = [c] + [c.lerp(v.co, 0.85) for v in f.verts[:4]]
        seen = False
        for eye in eyes:
            if (eye - c).dot(f.normal) <= 0.0:
                continue
            if f[group] > 0.5 and names[int(f[group] + 0.5)] not in fixas:          # o que mexe só perde as costas
                seen = True
                break
            for s in spots:
                way = eye - s
                hit = tree.ray_cast(s + f.normal * 0.0015, way.normalized(), way.length)
                if hit[0] is None:
                    seen = True
                    break
            if seen:
                break
        if not seen:
            gone.append(f)
    for turn in range(2):
        out = set(gone)
        gone = [f for f in gone if all(g in out for v in f.verts for g in v.link_faces)]
    total = len(bm.faces)
    bmesh.ops.delete(bm, geom=gone, context="FACES")
    bm.to_mesh(ob.data)
    bm.free()
    log("faces", total, "->", total - len(gone))


def _tapadas(bm, tree, eyes, group, names, fixas):
    """As faces das peças fixas que nenhum dos `eyes` apanha, uma a uma (sem deixar as costas de uma tábua só porque se vê a frente).
    Reparte-se por quatro processos: são milhões de raios."""
    import multiprocessing
    prio = bm.faces.layers.float["prio"]
    faces = [f for f in bm.faces if names[int(f[group] + 0.5)] in fixas and f[prio] > 0.2]          # abaixo disso são os forros, que só se veem pelas frinchas

    def vista(f):
        c = f.calc_center_median()
        olhos = [e for e in eyes if (e - c).dot(f.normal) > 0.0]
        v = [w.co for w in f.verts]
        spots = [c] + [c.lerp(w, 0.88) for w in v[:4]]
        mais = []
        if f.calc_area() > 0.02:          # uma tábua comprida pode ter o meio e as pontas tapados e ver-se entre eles: uma malha de pontos
            if len(v) == 4:
                nu = min(16, max(2, int(max((v[1] - v[0]).length, (v[2] - v[3]).length) / 0.20)))
                nv = min(16, max(2, int(max((v[3] - v[0]).length, (v[2] - v[1]).length) / 0.20)))
                mais = [v[0].lerp(v[1], a).lerp(v[3].lerp(v[2], a), b) for a in [(i + 0.5) / nu for i in range(nu)] for b in [(j + 0.5) / nv for j in range(nv)]]
            else:
                mais = [c.lerp(w, k) for w in v for k in (0.45, 0.92)]
        for lista in (spots, mais):
            for eye in olhos:
                for s in lista:
                    way = eye - s
                    if tree.ray_cast(s + f.normal * 0.0015, way.normalized(), way.length)[0] is None:
                        return True
        return False

    def parte(k, fila):
        fila.put([i for i in range(k, len(faces), 4) if not vista(faces[i])])
    casa = multiprocessing.get_context("fork")
    fila = casa.Queue()
    filhos = [casa.Process(target=parte, args=(k, fila)) for k in range(4)]
    for f in filhos:
        f.start()
    out = [faces[i] for _ in filhos for i in fila.get()]
    for f in filhos:
        f.join()
    return out


def _unwrap(ob, focus, margin, eye=None, ref=None):
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=0.0, area_weight=0.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.average_islands_scale()
    # Mais imagem para o que está perto e de frente para a câmara.
    bm = bmesh.from_edit_mesh(ob.data)
    uv = bm.loops.layers.uv.verify()
    prio = bm.faces.layers.float["prio"]
    eye = eye or cam_at(0, CAM_TILT, CAM_BACK, focus)
    ref = ref or CAM_BACK
    for island in bmesh_utils.bmesh_linked_uv_islands(bm, uv):
        area = sum(f.calc_area() for f in island) + 1e-9
        w = 0.0
        for f in island:
            c = f.calc_center_median()
            d = (eye - c).length
            face_on = max(0.35, abs((eye - c).normalized().dot(f.normal)))
            w += f.calc_area() * f[prio] * min(1.35, max(0.30, (ref / d) ** 1.1)) * face_on ** 0.6
        w /= area
        mid = Vector((0, 0))
        n = 0
        for f in island:
            for l in f.loops:
                mid += l[uv].uv
                n += 1
        mid /= max(n, 1)
        for f in island:
            for l in f.loops:
                l[uv].uv = mid + (l[uv].uv - mid) * w
    bmesh.update_edit_mesh(ob.data)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(rotate=True, margin=margin, margin_method="FRACTION", shape_method="CONCAVE")
    bpy.ops.object.mode_set(mode="OBJECT")


def _denoise(img, side):
    """O tira-grão do Cycles (OIDN), pelo compositor."""
    sc = bpy.context.scene
    ng = bpy.data.node_groups.new("limpa", "CompositorNodeTree")
    ng.interface.new_socket("Image", in_out="OUTPUT", socket_type="NodeSocketColor")
    a = ng.nodes.new("CompositorNodeImage")
    a.image = img
    d = ng.nodes.new("CompositorNodeDenoise")
    o = ng.nodes.new("NodeGroupOutput")
    ng.links.new(a.outputs[0], d.inputs[0])
    ng.links.new(d.outputs[0], o.inputs[0])
    sc.compositing_node_group = ng
    hidden = [x for x in sc.objects if x.type in ("MESH", "LIGHT")]
    for x in hidden:
        x.hide_render = True
    sc.cycles.samples = 1
    sc.cycles.use_denoising = False
    sc.render.resolution_x = sc.render.resolution_y = side
    sc.render.resolution_percentage = 100
    sc.render.use_compositing = True
    sc.render.compositor_device = "CPU"                    # há máquinas sem placa gráfica: aí o "GPU" deita tudo abaixo
    sc.render.image_settings.file_format = "OPEN_EXR"
    sc.render.image_settings.color_depth = "32"
    path = QA / "limpa.exr"
    sc.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    for x in hidden:
        x.hide_render = False
    sc.compositing_node_group = None
    out = bpy.data.images.load(str(path), check_existing=False)
    out.colorspace_settings.name = "Non-Color"
    px = np.empty(side * side * 4, np.float32)
    out.pixels.foreach_get(px)
    return px.reshape(side, side, 4)[:, :, :3]


def bake(name, focus=1.0, samples=16, side=2048, extra=None, eyes=None, ref=None, out=None, fixas=(), volta=False):
    """Junta, corta o que não se vê, abre os UV, coze a luz numa imagem e exporta uma malha por peça. `fixas` = as peças que não se
    mexem: também perdem o que fica tapado por outras. `volta`: o cenário vê-se a toda a volta, e não só da câmara principal."""
    global OUT
    OUT = out or OUT
    OUT.mkdir(parents=True, exist_ok=True)
    QA.mkdir(parents=True, exist_ok=True)
    sc = bpy.context.scene
    ob, names = _join()
    _cull(ob, focus, names, eyes, fixas, volta)
    _unwrap(ob, focus, 0.0016 * 2048 / side, eyes[0] if eyes else None, ref)
    log("UV", len(ob.data.polygons), "faces")
    img = bpy.data.images.new("luz", side, side, float_buffer=True)
    img.colorspace_settings.name = "Non-Color"
    for m in ob.data.materials:
        n = m.node_tree.nodes.new("ShaderNodeTexImage")
        n.image = img
        m.node_tree.nodes.active = n
    bpy.ops.object.select_all(action="DESELECT")
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob
    sc.cycles.samples = samples
    sc.cycles.use_denoising = False
    sc.render.bake.margin = 6
    sc.render.bake.margin_type = "EXTEND"
    sc.render.bake.view_from = "ACTIVE_CAMERA"
    bpy.ops.object.bake(type="COMBINED")
    log("COZIDO", side, samples)
    img.filepath_raw = str(QA / ("%s_cru.exr" % name))         # o que demorou horas fica guardado antes de se mexer nele
    img.file_format = "OPEN_EXR"
    img.save()
    light = _denoise(img, side)
    light = np.clip(light / RANGE, 0.0, 1.0)
    enc = np.where(light <= 0.0031308, light * 12.92, 1.055 * np.power(np.maximum(light, 1e-9), 1 / 2.4) - 0.055)
    enc = (enc[::-1] * 255.0 + 0.5).astype(np.uint8)
    sys.path.insert(0, str(Path(sys.argv[0]).resolve().parent))
    raw = QA / ("%s.ppm" % name)
    raw.write_bytes(b"P6\n%d %d\n255\n" % (side, side) + enc.tobytes())
    import subprocess
    subprocess.run(["convert", str(raw), "-sampling-factor", "4:4:4", "-quality", "92", str(OUT / ("%s.jpg" % name))], check=True)
    raw.unlink()
    export(ob, names, name)
    if extra:
        (OUT / ("%s.json" % name)).write_text(json.dumps(extra, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    log("GUARDADO", name, (OUT / ("%s.jpg" % name)).stat().st_size // 1024, "KB de imagem")


def export(ob, names, name):
    """Uma malha por peça, com a origem no seu eixo; nas cores dos vértices: R = luz própria, G = abana."""
    me = ob.data
    bm = bmesh.new()
    bm.from_mesh(me)
    uv = bm.loops.layers.uv.verify()
    peca, abana, acesa = (bm.faces.layers.float[k] for k in ("peca", "abana", "acesa"))
    made = []
    tris = 0
    for k, group in enumerate(names):
        part = bmesh.new()
        uv2 = part.loops.layers.uv.new("UVMap")
        col = part.loops.layers.color.new("Color")
        seen = {}
        at = PIVOTS.get(group, Vector((0, 0, 0)))
        for f in bm.faces:
            if int(f[peca] + 0.5) != k:
                continue
            verts = []
            for v in f.verts:
                key = v.index
                if key not in seen:
                    seen[key] = part.verts.new(v.co - at)
                verts.append(seen[key])
            try:
                g = part.faces.new(verts)
            except ValueError:
                continue
            for a, b in zip(f.loops, g.loops):
                b[uv2].uv = a[uv].uv
                b[col] = (f[acesa], f[abana], 0.0, 1.0)
        bmesh.ops.triangulate(part, faces=part.faces)
        mesh = bpy.data.meshes.new(group)
        part.to_mesh(mesh)
        part.free()
        mesh.color_attributes.active_color_index = 0
        mesh.color_attributes.render_color_index = 0
        tris += len(mesh.polygons)
        o = bpy.data.objects.new(group, mesh)
        o.location = at
        bpy.context.scene.collection.objects.link(o)
        made.append(o)
    bm.free()
    bpy.ops.object.select_all(action="DESELECT")
    for o in made:
        o.select_set(True)
    bpy.context.view_layer.objects.active = made[0]
    bpy.ops.export_scene.gltf(filepath=str(OUT / ("%s.glb" % name)), export_format="GLB", use_selection=True, export_yup=True, export_apply=True,
                              export_normals=False, export_materials="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False,
                              export_active_vertex_color_when_no_material=True, export_animations=False)
    log("MALHA", len(made), "peças", names, tris, "triângulos", (OUT / ("%s.glb" % name)).stat().st_size // 1024, "KB")
