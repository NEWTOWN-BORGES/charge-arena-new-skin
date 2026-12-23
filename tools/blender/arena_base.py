"""O que todas as arenas da história têm em comum (tools/blender/arenas.py): o campo do jogo, a borda, os chãos e as peças."""
import json
import math
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import bpy  # noqa: E402
import bmesh  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402
from mathutils.geometry import intersect_point_line  # noqa: E402
import cenario_kit as K  # noqa: E402
from cenario_kit import aco, ball, box, cyl, gear, lathe, latao, madeira, mat, place, prism, sheet, sky, sun, tinta, torus, tube  # noqa: E402,F401
from cenarios import ripa, vaso, verdes  # noqa: E402,F401

LAYOUT = json.loads((Path(__file__).resolve().parent / "arenas.json").read_text())
OUT = K.ROOT / "art" / "arenas"
R = K.RNG
PI = math.pi
ARENAS = {}
CIANO, CORAL = "#28c8ff", "#ff4a3a"


def arena(fn):
    ARENAS[fn.__name__] = fn
    return fn


FACE = 0.26                               # metade da parede do jogo (arena_rules.gd, PERIMETER_RADIUS), para dentro do contorno
DA_BORDA = set()                          # as peças que são da borda e do chão: podem encostar ao campo


def _da_borda(fn):
    def dentro(*a, **k):
        n = len(K.PARTS)
        out = fn(*a, **k)
        DA_BORDA.update(range(n, len(K.PARTS)))
        return out
    return dentro


class Campo:
    """O campo de um mapa: o contorno no sentido dos ponteiros (para fora = à esquerda de quem anda) e o que se mede dele."""

    def __init__(self, name):
        d = LAYOUT[name]
        pts = [Vector((x, -z)) for x, z in d["contorno"]]
        area = sum(a.x * b.y - b.x * a.y for a, b in zip(pts, pts[1:] + pts[:1]))
        self.rim = pts if area < 0 else pts[::-1]
        # A face da borda fica onde a bola faz tabela: o contorno do jogo é o meio da parede.
        self.rim = self.grow(-FACE)
        self.pads = [Vector((x, -z)) for x, z in d.get("aceleradores", [])]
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

    def pad(self, p):
        """Se o acelerador do jogo tapa a borda neste sítio."""
        return any((Vector(p[:2]) - q).length < 1.55 for q in self.pads)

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


@_da_borda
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


@_da_borda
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


# ------------------------------------------------------------------------------------------------
# Chãos de peças iguais, a borda, os postes e as coisas que aparecem em muitas
# ------------------------------------------------------------------------------------------------
def ladrilho(name, c1, c2, junta, w=1.0, h=1.0, gap=0.03, turn=0.0, offset=0.5, rough=0.7, metal=0.0, bump=0.5, sujo=0.25, veio=0.0):
    """Um chão de peças iguais (tábuas, chapas, lajes): cada uma no seu tom; `veio` = o risco da madeira ao comprido."""
    if name in K._MATS:
        return K._MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    N, L = m.node_tree.nodes, m.node_tree.links
    bsdf = N["Principled BSDF"]
    geo = N.new("ShaderNodeNewGeometry")
    rot = N.new("ShaderNodeMapping")
    rot.inputs["Rotation"].default_value = (0, 0, turn)
    L.new(geo.outputs["Position"], rot.inputs["Vector"])
    b = N.new("ShaderNodeTexBrick")
    b.offset = offset
    for key, v in (("Color1", (*K.rgb(c1), 1)), ("Color2", (*K.rgb(c2), 1)), ("Mortar", (*K.rgb(junta), 1)), ("Scale", 1.0), ("Mortar Size", gap / 2), ("Mortar Smooth", 0.3), ("Brick Width", w), ("Row Height", h)):
        b.inputs[key].default_value = v
    L.new(rot.outputs[0], b.inputs["Vector"])
    n = N.new("ShaderNodeTexNoise")
    n.inputs["Detail"].default_value = 6.0
    stretch = N.new("ShaderNodeMapping")
    stretch.inputs["Scale"].default_value = (1.2, 16.0, 1.0) if veio else (1.6, 1.6, 1.6)
    L.new(rot.outputs[0], stretch.inputs["Vector"])
    L.new(stretch.outputs[0], n.inputs["Vector"])
    k = N.new("ShaderNodeMapRange")
    for key, v in zip(("From Min", "From Max", "To Min", "To Max"), (0.3, 0.72, 1.0 - max(sujo, veio), 1.12)):
        k.inputs[key].default_value = v
    L.new(n.outputs["Fac"], k.inputs["Value"])
    x = N.new("ShaderNodeHueSaturation")
    L.new(k.outputs["Result"], x.inputs["Value"])
    L.new(b.outputs["Color"], x.inputs["Color"])
    L.new(x.outputs[0], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if bump:
        up = N.new("ShaderNodeBump")
        up.inputs["Strength"].default_value = bump
        up.inputs["Distance"].default_value = 0.04
        up.invert = True
        L.new(b.outputs["Fac"], up.inputs["Height"])
        L.new(up.outputs["Normal"], bsdf.inputs["Normal"])
    K._MATS[name] = m
    return m


def luzes(forca=1.15):
    """A luz de cada equipa: ciano do lado de cá (-1), coral do lado do rival (1)."""
    return {1: mat("luz_coral", "#ff2a1c", emit=forca, tint=0.0), -1: mat("luz_ciano", "#08a8ff", emit=forca, tint=0.0)}


@_da_borda
def borda(c, step, base, painel, almofada, corrimao, luz, alto=0.70, fundo=0.62, topo=None, folga=0.26, tampa=None):
    """A borda do campo aos troços: soco, painel com almofada, o fio de luz da equipa e o corrimão. `topo(k, m, ln, side)` põe
    o resto, no referencial do troço (x ao longo, y para fora)."""
    for k, (m, ln, side) in enumerate(c.panels(step)):
        box((ln, fundo + 0.04, 0.16), (0, fundo / 2 + 0.02, 0.08), base, bevel=0, at=m)
        box((ln - 0.03, 0.09, alto - 0.16), (0, 0.055, alto / 2 + 0.06), painel, bevel=0, at=m, pri=1.2)
        if almofada:
            box((ln - folga, 0.03, alto - 0.43), (0, 0.012, alto / 2 + 0.01), almofada, bevel=0, at=m, pri=1.2)
        if tampa:
            box((ln - 0.02, fundo - 0.10, 0.08), (0, fundo / 2 + 0.05, alto - 0.10), tampa, bevel=0, at=m)
            box((ln - 0.02, 0.08, alto - 0.20), (0, fundo, alto / 2), tampa, bevel=0, at=m)
        box((ln - 0.02, 0.24, 0.10), (0, 0.10, alto), corrimao, bevel=0.03, seg=1, at=m, pri=1.3)
        box((ln - 0.16, 0.025, 0.045), (0, -0.008, alto - 0.115), luz[side], bevel=0, at=m)
        if topo and not c.pad(m.translation):
            topo(k, m, ln, side)


@_da_borda
def postes(c, fn, fora=0.30):
    """Um poste em cada canto do campo: fn(ponto, lado). Onde a parede só encurva não há canto."""
    n = len(c.rim)
    for i, p in enumerate(c.rim):
        a, b = p - c.rim[i - 1], c.rim[(i + 1) % n] - p
        if abs(a.angle(b)) < math.radians(12):
            continue
        q = Vector((p.x, p.y))
        q += q.normalized() * fora
        fn((q.x, q.y, 0.0), 1 if p.y > 0 else -1)


def lanterna(q, side, luz, corpo, aro, h=1.02, r=0.15):
    """O poste comum: um corpo torneado com o globo da equipa."""
    lathe([(0.0, 0.0), (0.27, 0.0), (0.27, 0.14), (0.20, 0.20), (0.17, 0.28), (0.16, h - 0.18), (0.22, h - 0.12), (0.22, h - 0.04), (0.11, h), (0.0, h)], q, corpo, 12, pri=1.2)
    torus(0.175, 0.03, (q[0], q[1], h * 0.54), aro, seg=14, side=5)
    ball(r, (q[0], q[1], h + r * 0.85), luz[side], seg=12, pri=1.2)


def lancil(c, d, m, alto=0.20, fora=None, passo=0.8, w=0.17):
    """Uma fiada de pedras a `d` do campo; `fora(x, y)` diz onde não há (as passagens)."""
    for a, b in c.edges(c.grow(d)):
        v = b - a
        n = max(1, round(v.length / passo))
        for i in range(n):
            q = a + v * ((i + 0.5) / n)
            if not (fora and fora(q.x, q.y)):
                box((v.length / n - 0.03, w, alto), (q.x, q.y, alto * 0.35), m, rot=(0, 0, math.atan2(v.y, v.x)), bevel=0)


def em_cima(c, folga=0.72):
    """As peças do cenário que ficaram em cima da borda ou dentro do campo: (sítio, distância ao campo), para as afastar."""
    out = []
    for i, part in enumerate(K.PARTS):
        if i in DA_BORDA:
            continue
        o = part[0]
        vs = [o.matrix_world @ v.co for v in o.data.vertices]
        low = [v for v in vs if 0.03 < v.z < 2.2]
        near = min((c.away(v) for v in low), default=9.0)
        if near < folga:
            q = sum(vs, Vector()) / len(vs)
            out.append((round(q.x, 1), round(q.y, 1), round(q.z, 1), round(near, 2)))
    return out


def rect(x0, y0, x1, y1, z, m, pri=0.8):
    return terreno([(x0, y0), (x1, y0), (x1, y1), (x0, y1)], [], z, m, pri)


def espalha(c, n, gap, perto, livre=None, x=(-11.0, 11.0), y=(-17.5, 18.5), feitos=None):
    """Até `n` sítios ao acaso, a mais de `perto` do campo e de `gap` uns dos outros; `livre(x, y)` recusa os que não servem."""
    done = feitos if feitos is not None else []
    out = []
    for _ in range(n * 50):
        if len(out) >= n:
            break
        a, b = R.uniform(*x), R.uniform(*y)
        if c.away((a, b)) < perto or (livre and not livre(a, b)) or any((a - p) ** 2 + (b - q) ** 2 < gap * gap for p, q in done):
            continue
        done.append((a, b))
        out.append((a, b))
    return out


def caixote(at, s, m, m2, turn=0.0, h=None):
    """Um caixote de tábuas com a moldura."""
    h = h or s
    t = place(at, (0, 0, turn))
    box((s * 0.94, s * 0.94, h * 0.96), (0, 0, h / 2), m, bevel=0, at=t)
    w = s * 0.12
    for a in (-1, 1):
        for b in (-1, 1):
            box((w, w, h), (a * (s - w) / 2, b * (s - w) / 2, h / 2), m2, bevel=0, at=t)
        for z in (w / 2, h - w / 2):
            box((s, w, w), (0, a * (s - w) / 2, z), m2, bevel=0, at=t)
            box((w, s, w), (a * (s - w) / 2, 0, z), m2, bevel=0, at=t)


def barril(at, r, h, m, aro, seg=12):
    lathe([(0.0, 0.0), (r * 0.82, 0.0), (r, h * 0.35), (r, h * 0.65), (r * 0.82, h), (r * 0.74, h), (r * 0.72, h * 0.95), (0.0, h * 0.95)], at, m, seg)
    for z in (0.16, 0.84):
        torus(r * 0.93, r * 0.06, (at[0], at[1], at[2] + h * z), aro, seg=seg, side=4)


def rocha(at, r, m, squash=(1, 1, 0.75), seg=8):
    ball(r, (at[0], at[1], at[2] + r * squash[2] * 0.35), m, scale=squash, rot=(R.uniform(-0.3, 0.3), R.uniform(-0.3, 0.3), R.random() * 6), seg=seg, rough=0.42)


def pilha(at, n, r, m, dz=0.8):
    """Uma pirâmide de bolas."""
    for k in range(n):
        for i in range(n - k):
            for j in range(n - k):
                ball(r, (at[0] + (i + k * 0.5 - (n - 1) / 2) * 2 * r, at[1] + (j + k * 0.5 - (n - 1) / 2) * 2 * r, at[2] + r + k * r * 1.45 * dz / 0.8), m, seg=8)


def pneu(at, r, m, rot=(0, 0, 0)):
    torus(r * 0.72, r * 0.28, at, m, rot=rot, seg=14, side=7)


def verga(a, b, r, m, n=8, cai=0.0, seg=5):
    """Um cabo ou uma viga de `a` a `b`, a fazer barriga `cai`."""
    a, b = Vector(a), Vector(b)
    tube([a.lerp(b, i / n) - Vector((0, 0, cai * math.sin(PI * i / n))) for i in range(n + 1)] if cai else [a, b], r, m, seg=seg, steps=1)
