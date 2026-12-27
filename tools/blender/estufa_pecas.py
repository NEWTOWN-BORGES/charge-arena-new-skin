"""As peças da ESTUFA VIVA (tools/blender/estufa_viva.py): as da arena da Estufa (arenas.py), refeitas para se verem de perto.

Cada peça faz-se na origem, com a frente para -y e z para cima. O que se repete dentro da mesma peça (as folhas de uma palmeira)
só tem imagem própria nas primeiras: as outras são cópias que a reaproveitam (`copia`), e assim a imagem chega para tudo."""
import contextlib
import math
from types import SimpleNamespace

import bpy
import bmesh
from mathutils import Matrix, Vector
import arena_base as A
import cenario_kit as K
from cenario_kit import ball, box, cyl, lathe, latao, madeira, mat, place, prism, sheet, tinta, torus, tube
from cenarios import ripa, vaso

PI = math.pi
TAU = math.tau
R = K.RNG
PECAS = {}                                  # nome -> {"partes": [objetos], "copias": [(objeto, matriz)]}
FAZ = {}
_copias = []


def peca(name):
    def de(fn):
        FAZ[name] = fn
        return fn
    return de


@contextlib.contextmanager
def prioridade(p):
    n = len(K.PARTS)
    yield
    for q in K.PARTS[n:]:
        q[2] *= p


def ultimas(n):
    return [p[0] for p in K.PARTS[n:]]


def copia(obs, m):
    """Repete peças já feitas noutro sítio, com a mesma imagem."""
    for o in obs:
        _copias.append((o, m.copy()))


def roda(yaw, at=(0, 0, 0), s=1.0, tomba=0.0):
    """Volta à roda do eixo z que passa em `at`."""
    p = Vector(at)
    return Matrix.Translation(p) @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Rotation(tomba, 4, "Y") @ Matrix.Scale(s, 4) @ Matrix.Translation(-p)


# ------------------------------------------------------------------------------------------------
# Materiais: os da arena, e folhas com nervuras
# ------------------------------------------------------------------------------------------------
def mat_folha(name, c1, c2, veia, n=9.0, forca=0.5, rough=0.45):
    """Uma folha com a nervura do meio, as dos lados e a borda mais escura (usa o atributo "uvf" da folha)."""
    if name in K._MATS:
        return K._MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    N, L = m.node_tree.nodes, m.node_tree.links
    b = N["Principled BSDF"]

    def node(kind, **v):
        q = N.new(kind)
        for k, x in v.items():
            setattr(q, k, x)
        return q

    def math_(op, a, c=None, e=None):
        q = node("ShaderNodeMath", operation=op)
        for s, v in zip(q.inputs, (a, c, e)):
            if v is None:
                continue
            if isinstance(v, bpy.types.NodeSocket):
                L.new(v, s)
            else:
                s.default_value = v
        return q.outputs[0]

    def mix(f, a, c):
        q = node("ShaderNodeMix", data_type="RGBA")
        for s, v in ((q.inputs[0], f), (q.inputs[6], a), (q.inputs[7], c)):
            if isinstance(v, bpy.types.NodeSocket):
                L.new(v, s)
            elif isinstance(v, (int, float)):
                s.default_value = v
            else:
                s.default_value = (*v[:3], 1)
        return q.outputs[2]

    def smooth(v, lo, hi):
        q = node("ShaderNodeMapRange", interpolation_type="SMOOTHSTEP")
        q.inputs["From Min"].default_value, q.inputs["From Max"].default_value = lo, hi
        L.new(v, q.inputs["Value"])
        return q.outputs["Result"]
    at = node("ShaderNodeAttribute", attribute_name="uvf")
    sep = node("ShaderNodeSeparateXYZ")
    L.new(at.outputs["Vector"], sep.inputs[0])
    u, v = sep.outputs[0], sep.outputs[1]
    d = math_("ABSOLUTE", math_("SUBTRACT", u, 0.5))
    geo = node("ShaderNodeNewGeometry")
    noise = node("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 3.5
    noise.inputs["Detail"].default_value = 4.0
    L.new(geo.outputs["Position"], noise.inputs["Vector"])
    col = mix(smooth(noise.outputs["Fac"], 0.32, 0.70), K.rgb(c2), K.rgb(c1))
    side = math_("SINE", math_("MULTIPLY", math_("SUBTRACT", math_("MULTIPLY", v, n), math_("MULTIPLY", d, n * 0.55)), TAU))
    col = mix(math_("MULTIPLY", smooth(side, 0.55, 1.0), forca * 0.55), col, K.rgb(veia))
    col = mix(math_("MULTIPLY", smooth(d, 0.36, 0.52), 0.35), col, tuple(c * 0.55 for c in K.rgb(c2)))
    col = mix(math_("MULTIPLY", math_("SUBTRACT", 1.0, smooth(d, 0.018, 0.055)), 0.35 + forca), col, K.rgb(veia))
    tone = node("ShaderNodeAttribute", attribute_name="tom")
    hsv = node("ShaderNodeHueSaturation")
    k = node("ShaderNodeMapRange")
    k.inputs["To Min"].default_value, k.inputs["To Max"].default_value = 0.84, 1.18
    L.new(tone.outputs["Fac"], k.inputs["Value"])
    L.new(k.outputs["Result"], hsv.inputs["Value"])
    L.new(col, hsv.inputs["Color"])
    L.new(hsv.outputs["Color"], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    b.inputs["Sheen Weight"].default_value = 0.15
    K._MATS[name] = m
    return m


def mat_silhar(name, c1, c2, junta, w=0.5, h=0.25, gap=0.016, rough=0.85):
    """Pedra aparelhada em fiadas, para paredes ao alto: conta-se por x + y e por z, e por isso os módulos encaixam uns nos outros."""
    if name in K._MATS:
        return K._MATS[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    N, L = m.node_tree.nodes, m.node_tree.links
    b = N["Principled BSDF"]
    geo = N.new("ShaderNodeNewGeometry")
    sep = N.new("ShaderNodeSeparateXYZ")
    L.new(geo.outputs["Position"], sep.inputs[0])
    add = N.new("ShaderNodeMath")
    L.new(sep.outputs[0], add.inputs[0])
    L.new(sep.outputs[1], add.inputs[1])
    com = N.new("ShaderNodeCombineXYZ")
    L.new(add.outputs[0], com.inputs[0])
    L.new(sep.outputs[2], com.inputs[1])
    br = N.new("ShaderNodeTexBrick")
    br.inputs["Scale"].default_value = 1.0
    br.inputs["Brick Width"].default_value = w
    br.inputs["Row Height"].default_value = h
    br.inputs["Mortar Size"].default_value = gap
    br.inputs["Mortar Smooth"].default_value = 0.4
    br.inputs["Bias"].default_value = 0.0
    br.inputs["Color1"].default_value = (*K.rgb(c1), 1)
    br.inputs["Color2"].default_value = (*K.rgb(c2), 1)
    br.inputs["Mortar"].default_value = (*K.rgb(junta), 1)
    L.new(com.outputs[0], br.inputs["Vector"])
    no = N.new("ShaderNodeTexNoise")
    no.inputs["Scale"].default_value = 5.0
    no.inputs["Detail"].default_value = 7.0
    L.new(geo.outputs["Position"], no.inputs["Vector"])
    k = N.new("ShaderNodeMapRange")
    k.inputs["From Min"].default_value, k.inputs["From Max"].default_value = 0.3, 0.7
    k.inputs["To Min"].default_value, k.inputs["To Max"].default_value = 0.84, 1.12
    L.new(no.outputs["Fac"], k.inputs["Value"])
    hsv = N.new("ShaderNodeHueSaturation")
    L.new(k.outputs["Result"], hsv.inputs["Value"])
    L.new(br.outputs["Color"], hsv.inputs["Color"])
    # O musgo sobe do chão.
    mo = N.new("ShaderNodeMix")
    mo.data_type = "RGBA"
    lo = N.new("ShaderNodeMapRange")
    lo.interpolation_type = "SMOOTHSTEP"
    lo.inputs["From Min"].default_value, lo.inputs["From Max"].default_value = 0.42, 0.62
    lo.inputs["To Max"].default_value = 0.5
    L.new(no.outputs["Fac"], lo.inputs["Value"])
    al = N.new("ShaderNodeMapRange")
    al.inputs["From Min"].default_value, al.inputs["From Max"].default_value = 0.55, 0.0
    L.new(sep.outputs[2], al.inputs["Value"])
    mu = N.new("ShaderNodeMath")
    mu.operation = "MULTIPLY"
    L.new(lo.outputs["Result"], mu.inputs[0])
    L.new(al.outputs["Result"], mu.inputs[1])
    L.new(mu.outputs[0], mo.inputs[0])
    L.new(hsv.outputs["Color"], mo.inputs[6])
    mo.inputs[7].default_value = (*K.rgb("#7f9a5a"), 1)
    L.new(mo.outputs[2], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = rough
    bu = N.new("ShaderNodeBump")
    bu.inputs["Strength"].default_value = 0.6
    bu.inputs["Distance"].default_value = 0.02
    bu.invert = True
    L.new(br.outputs["Fac"], bu.inputs["Height"])
    L.new(bu.outputs["Normal"], b.inputs["Normal"])
    K._MATS[name] = m
    return m


def desenho(m, tipo):
    """Marca um material grande: o desenho dele (juntas, tábuas, ladrilhos) faz-se no jogo, sempre nítido."""
    m["tipo"] = tipo
    return m


def materiais():
    M = SimpleNamespace()
    M.palma = [mat_folha("palma%d" % k, a, b, v, 2.0, 0.35) for k, (a, b, v) in enumerate((("#459a4a", "#256a36", "#6fb455"), ("#76bb4c", "#468c3a", "#a9d468")))]
    M.feto = [mat_folha("feto%d" % k, a, b, v, 2.0, 0.35) for k, (a, b, v) in enumerate((("#37934e", "#206439", "#66b257"), ("#82c44c", "#4d9238", "#b4dc72")))]
    M.banana = [mat_folha("banana%d" % k, a, b, v, 13.0, 0.55) for k, (a, b, v) in enumerate((("#4fa550", "#2a7440", "#b9dc78"), ("#86c550", "#4c9440", "#dcef9a")))]
    M.roseta = [mat_folha("roseta%d" % k, a, b, v, 6.0, 0.4) for k, (a, b, v) in enumerate((("#2f8464", "#1a5743", "#86c79a"), ("#a3cf5a", "#6ca53c", "#e4f2a4"), ("#58b06a", "#2f7a48", "#b7e29a")))]
    M.nenufar = mat_folha("nenufar", "#6fb84a", "#3f8f42", "#c6e68a", 7.0, 0.55)
    M.sebe = [mat("sebe%d" % k, a, b, rough=0.55, noise=6, tint=0.24, sheen=0.2) for k, (a, b) in enumerate((("#4fa04a", "#2c6d34"), ("#7cbf4c", "#4a8f38"), ("#2f8464", "#1a5743")))]
    M.miolo_sebe = mat("miolo_sebe", "#2a6238", "#1c4a2a", rough=0.9, noise=5, bump=0.5, bump_scale=14)
    M.caule = mat("caule", "#7a9a4c", "#4f6a30", rough=0.7, noise=12)
    M.tronco = mat("tronco", "#94724e", "#5e4329", rough=0.9, noise=9, bump=0.6, bump_scale=30, tint=0.08)
    M.terra = mat("terra", "#5a3d29", "#38241a", rough=0.95, noise=3, spots=("#5f8f3c", 1.3, 0.42), bump=0.4, bump_scale=18)
    M.pedra = mat("pedra", "#d9d2c0", "#b3aa96", rough=0.8, noise=4, tint=0.10, bump=0.2, bump_scale=30, edge=0.4, grime=0.35, grime_color=(0.05, 0.07, 0.03))
    M.muro = desenho(mat_silhar("muro_pedra", "#d2c8b1", "#ccc1a9", "#cbc0a8"), 1)
    M.parede_mel = desenho(mat("parede_mel", "#dcb984", "#c9a06a", rough=0.7, noise=2.2, tint=0.03, grime=0.3), 2)
    M.parede_azul = desenho(mat("parede_azul", "#3f9d93", "#2f8078", rough=0.6, noise=2.0, tint=0.03, grime=0.3), 2)
    M.tijoleira = desenho(mat("tijoleira_lisa", "#cf8a63", "#bb7450", rough=0.7, noise=1.6, tint=0.0, grime=0.25), 3)
    M.tabua = desenho(mat("tabua_lisa", "#cf9c62", "#b98350", rough=0.7, noise=1.4, tint=0.0, grime=0.25), 4)
    M.tijolo = desenho(mat("tijolo_liso", "#b87459", "#a05f47", rough=0.8, noise=1.6, tint=0.0, grime=0.3), 5)
    M.chapa = desenho(mat("chapa_lisa", "#98a1a0", "#848e8e", rough=0.5, noise=1.4, tint=0.0, grime=0.3), 6)
    M.branco = tinta("ferro_branco", "#f3f7f2", "#d9e6de", edge_color="#b9a88a", grime=0.35)
    M.mel = madeira("ripa_mel", "#c98d52", "#94602f", grain="x", tint=0.16, grime=0.25)
    M.mel_y = madeira("ripa_mel_y", "#c98d52", "#94602f", grain="y", tint=0.16, grime=0.25)
    M.mel_z = madeira("ripa_mel_z", "#c98d52", "#94602f", grain="z", tint=0.16, grime=0.25)
    M.latao = latao("latao", "#e0a844", rough=0.3)
    M.cobre = mat("cobre", "#e08f58", "#a85f34", rough=0.3, metal=0.85, noise=6, edge=0.4, grime=0.25)
    M.barro = mat("barro", "#d8754a", "#a9512f", rough=0.8, noise=7, tint=0.15, grime=0.3, edge=0.4)
    M.vidro = mat("vidro_caiado", "#cfeee4", "#9fd6cb", rough=0.4, noise=1.4, tint=0.14, emit=0.55)
    M.agua = mat("agua", "#2f9aa0", "#1c6f80", rough=0.08, noise=1.5, tint=0.0, emit=0.12)
    M.azul = tinta("azul_broto", "#2f8f86", "#1f6a66")
    M.petalas = [mat("petala%d" % k, a, b, rough=0.6, noise=8, tint=0.1) for k, (a, b) in enumerate([("#ff6fa5", "#e8447c"), ("#ffffff", "#f6dfe8"), ("#ffb63a", "#f58a22"), ("#b98cff", "#8a5be0")])]
    M.miolo = mat("miolo", "#ffd84a", "#e59a1c", rough=0.7)
    M.luz = mat("luz_quente", "#fff0c0", emit=1.6, tint=0)
    M.sol = mat("sol_vidro", "#ffd36a", "#ffb43a", emit=1.1, tint=0)
    M.borracha = mat("borracha", "#33312f", rough=0.8)
    M.corda = mat("corda", "#d8bd8a", "#a88a58", rough=0.9, noise=22)
    M.saco = mat("serapilheira", "#d6bd8c", "#a98d5c", rough=0.95, noise=14, bump=0.5, bump_scale=80, grime=0.3)
    M.escuro = mat("escuro", "#2f3a38", "#1f2826", rough=0.6, noise=6)
    M.ferro = mat("ferro_ferramenta", "#8d979c", "#5f696e", rough=0.4, metal=0.7, noise=9, edge=0.5, grime=0.3)
    return M


# ------------------------------------------------------------------------------------------------
# Folhas
# ------------------------------------------------------------------------------------------------
def _uvf(ob, vals):
    a = ob.data.attributes.new("uvf", "FLOAT_VECTOR", "POINT")
    a.data.foreach_set("vector", [c for v in vals for c in (v[0], v[1], 0.0)])


def folha(base, yaw, ln, w, m, rise=0.9, droop=1.0, fold=0.25, nv=5, nu=2, sway=0.6, tip=1.0, rasga=0.0):
    """Uma folha inteira, dobrada na nervura, com (u, v) para o material a desenhar."""
    d = Vector((math.cos(yaw), math.sin(yaw), 0))
    side = Vector((-d.y, d.x, 0))
    b = Vector(base)
    bm = bmesh.new()
    grid, uv = [], []
    for i in range(nu + 1):
        row = []
        for j in range(nv + 1):
            u, v = i / nu, j / nv
            q = b + d * (ln * v * (1 - 0.18 * v)) + Vector((0, 0, ln * (rise * v - droop * v * v)))
            ww = w * max(0.02, math.sin(PI * min(v ** 0.75, 1.0) * 0.98 + 0.03)) ** tip
            k = (u - 0.5) * 2
            off = R.uniform(-rasga, rasga) * ln if abs(k) > 0.9 and 0 < j < nv else 0.0
            row.append(bm.verts.new(q + side * k * ww * 0.5 + d * off + Vector((0, 0, abs(k) * ww * fold))))
            uv.append((u, v))
        grid.append(row)
    for i in range(nu):
        for j in range(nv):
            bm.faces.new((grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], grid[i][j + 1]))
    ob = K.from_bm(bm, m, "folhas", 1.0, sway, None, 80)
    ob.data["folha"] = True
    _uvf(ob, uv)
    return ob


def fronde(top, yaw, ln, m, rise=1.0, drop=1.3, pares=11, larg=0.40, avanca=0.55, cai=0.30, sway=0.8, talo=0.012, cheia=0.52):
    """Uma folha de palmeira ou de feto: a nervura e os folíolos aos pares."""
    top = Vector(top)
    d = Vector((math.cos(yaw), math.sin(yaw), 0))
    side = Vector((-d.y, d.x, 0))

    def spine(v):
        return top + d * (ln * v * (1 - 0.15 * v)) + Vector((0, 0, ln * (rise * v - drop * v * v)))
    bm = bmesh.new()
    uv = []

    def vert(p, u, v):
        uv.append((u, v))
        return bm.verts.new(p)
    last = None
    for i in range(pares + 1):
        v = i / pares
        q = spine(v)
        t = ln * talo * (1.25 - v)
        a, b = vert(q + side * t, 0.5, v), vert(q - side * t, 0.5, v)
        if last:
            bm.faces.new((last[0], a, b, last[1]))
        last = (a, b)
    for i in range(1, pares + 1):
        v = 0.08 + 0.92 * i / (pares + 0.4)
        q, fwd = spine(v), (spine(min(1.0, v + 0.04)) - spine(v)).normalized()
        size = ln * larg * math.sin(PI * min(1.0, 0.12 + v * 0.86)) ** 0.7
        fat = ln * cheia / pares
        for s in (-1, 1):
            out = (side * s + fwd * avanca + Vector((0, 0, -cai))).normalized()
            tipp = q + out * size - Vector((0, 0, size * 0.14))
            a = vert(q, 0.5, 0.0)
            b1 = vert(q + out * size * 0.45 + fwd * fat - Vector((0, 0, fat * 0.30)), 0.12, 0.5)
            b2 = vert(q + out * size * 0.45 - fwd * fat * 0.8 - Vector((0, 0, fat * 0.30)), 0.88, 0.5)
            t_ = vert(tipp, 0.5, 1.0)
            bm.faces.new((a, b2, t_))
            bm.faces.new((a, t_, b1))
    ob = K.from_bm(bm, m, "folhas", 1.0, sway, None, None)
    ob.data["folha"] = True
    _uvf(ob, uv)
    return ob


def coroa(at, n, unicas, faz, jitter=0.18, escala=(0.86, 1.10)):
    """`n` folhas à roda de `at`: as primeiras `unicas` fazem-se, as outras são cópias rodadas."""
    made = []
    for k in range(n):
        yaw = TAU * k / n + R.uniform(-jitter, jitter)
        if k < unicas:
            i = len(K.PARTS)
            faz(yaw, k)
            made.append((yaw, ultimas(i)))
        else:
            y0, obs = made[k % unicas]
            copia(obs, roda(yaw - y0, at, R.uniform(*escala), R.uniform(-0.06, 0.10)))


def vasinho(at, r, h, m, soil, seg=11):
    """Um vaso pequeno, com menos lados."""
    lathe([(r * 0.66, 0.0), (r * 0.94, h * 0.78), (r * 1.08, h * 0.80), (r * 1.08, h), (r * 0.92, h), (r * 0.88, h * 0.88)], at, m, seg)
    lathe([(0.0, h * 0.90), (r * 0.90, h * 0.88)], at, soil, seg)


def flor(at, r, m, M, n=5):
    """Uma flor: as pétalas numa estrela e o miolo."""
    bm = bmesh.new()
    at = Vector(at)
    c = bm.verts.new(at - Vector((0, 0, r * 0.12)))
    a0 = R.uniform(0, TAU)
    ring = [bm.verts.new(at + Vector((math.cos(a0 + k * PI / n), math.sin(a0 + k * PI / n), 0)) * (r if k % 2 else r * 0.42) + Vector((0, 0, r * (0.30 if k % 2 else 0.02)))) for k in range(2 * n)]
    for k in range(2 * n):
        bm.faces.new((c, ring[k], ring[(k + 1) % (2 * n)]))
    K.from_bm(bm, m, "folhas", 1.3, 0.5, None, None).data["folha"] = True
    lathe([(0.0, r * 0.10), (r * 0.24, 0.0)][::-1], at, M.miolo, 6, group="folhas", sway=0.5)


def ramo_flores(at, n, r, spread, m, M, alto=0.10, unicas=4):
    """Um molho de flores com os pés."""
    made = []
    for k in range(n):
        a, d = R.uniform(0, TAU), spread * math.sqrt(R.random())
        p = Vector(at) + Vector((math.cos(a) * d, math.sin(a) * d, R.uniform(-alto, alto)))
        if k < unicas:
            i = len(K.PARTS)
            flor(p, r, m, M)
            made.append((p, ultimas(i)))
        else:
            q, obs = made[k % unicas]
            copia(obs, Matrix.Translation(p) @ Matrix.Rotation(R.uniform(0, TAU), 4, "Z") @ Matrix.Rotation(R.uniform(-0.5, 0.5), 4, "X") @ Matrix.Scale(R.uniform(0.75, 1.15), 4) @ Matrix.Translation(-q))


def folhinhas(pontos, m, size=(0.09, 0.15), sway=0.3):
    """Folhas pequenas deitadas numa superfície: pontos = [(sítio, para fora)]."""
    bm = bmesh.new()
    for p, d in pontos:
        p, d = Vector(p), Vector(d).normalized()
        u = d.cross(Vector((R.uniform(-1, 1), R.uniform(-1, 1), R.uniform(-1, 1)))).normalized()
        u = (u + Vector((0, 0, 0.35)) + d * R.uniform(0.15, 0.7)).normalized()
        w = d.cross(u).normalized()
        s = R.uniform(*size)
        a, b, c, e = (bm.verts.new(p + q) for q in (-u * s * 0.5, w * s * 0.38 + d * s * 0.17, u * s * 0.62 - d * s * 0.03, -w * s * 0.38 + d * s * 0.17))
        bm.faces.new((a, c, b))
        bm.faces.new((a, e, c))
    ob = K.from_bm(bm, m, "folhas", 1.0, sway, None, None)
    ob.data["folha"] = True
    return ob


def bola(at, r, M, m, densidade=230):
    """Um buxo podado em bola: um miolo escuro e um oitavo de casca com folhas, repetido à volta."""
    at = Vector(at)
    ball(r * 0.93, at, M.miolo_sebe, seg=12, sway=0.0)
    i = len(K.PARTS)
    pts = []
    n = int(densidade * r * r)
    for _ in range(n):
        a, h = R.uniform(0, TAU / 4), R.uniform(-0.55, 1.0)
        c = math.sqrt(1 - h * h)
        d = Vector((math.cos(a) * c, math.sin(a) * c, h))
        pts.append((at + d * r * R.uniform(0.92, 1.03), d))
    folhinhas(pts, m, (0.10, 0.17) if r > 0.4 else (0.07, 0.11), 0.25)
    obs = ultimas(i)
    for k in range(1, 4):
        copia(obs, roda(TAU * k / 4, at))


# ------------------------------------------------------------------------------------------------
# As plantas
# ------------------------------------------------------------------------------------------------
def _palma(M, h, ln, n, m, curva, grossa=0.17, unicas=3, cocos=False):
    way = [Vector((0, 0, -0.1)), Vector((curva * 0.35, 0, h * 0.35)), Vector((curva * 0.8, 0, h * 0.7)), Vector((curva, 0, h))]
    tube(way, grossa, M.tronco, seg=10, r_end=grossa * 0.62, steps=4, pri=0.8)
    lathe([(grossa * 1.75, 0.0), (grossa * 1.45, 0.12), (grossa * 1.05, 0.34)], (0, 0, 0), M.tronco, 12)
    for k in range(int(h / 0.36)):
        t = (k + 0.9) / (h / 0.36)
        if t > 0.97:
            break
        x = curva * (t ** 1.15)
        torus(grossa * (1.0 - 0.36 * t), 0.022, (x, 0, h * t), M.tronco, seg=9, side=4, pri=0.6)
    top = Vector((curva, 0, h))
    # O olho: folhas novas de pé e as bainhas.
    lathe([(grossa * 0.70, -0.35), (grossa * 1.05, -0.05), (grossa * 0.8, 0.25), (0.02, 0.55)], top, M.caule, 9)
    coroa(top, n, unicas, lambda yaw, k: fronde(top + Vector((0, 0, 0.05)), yaw, ln * R.uniform(0.92, 1.06), m, rise=(0.95, 0.70, 1.15)[k % 3], drop=(1.35, 1.25, 1.42)[k % 3], pares=13, larg=0.36))
    copia([_primeira_folha()], roda(0.6, top, 0.62, -0.75))
    copia([_primeira_folha()], roda(2.9, top, 0.58, -0.80))
    copia([_primeira_folha()], roda(4.7, top, 0.60, -0.70))
    if cocos:
        for k in range(5):
            a = TAU * k / 5
            ball(0.13, top + Vector((math.cos(a) * 0.2, math.sin(a) * 0.2, -0.18)), M.mel, seg=9, pri=0.6)


def _primeira_folha():
    return next(p[0] for p in reversed(K.PARTS) if p[0].data.get("folha"))


@peca("palma_a")
def _(M):
    _palma(M, 4.6, 2.5, 11, M.palma[1], 0.35, 0.16)


@peca("palma_b")
def _(M):
    _palma(M, 6.6, 3.0, 12, M.palma[0], 0.7, 0.19, cocos=True)


@peca("palma_c")
def _(M):
    _palma(M, 9.2, 3.5, 13, M.palma[0], 0.3, 0.23)


@peca("palma_mae")
def _(M):
    """A palmeira-mãe da rotunda: vai do canteiro até à cúpula."""
    h = 13.6
    lathe([(1.55, -0.1), (1.30, 0.12), (0.92, 0.55), (0.70, 1.3), (0.60, 2.6)], (0, 0, 0), M.tronco, 22, pri=1.2)
    tube([(0, 0, 2.4), (0.10, 0, h * 0.45), (0.06, 0, h * 0.75), (0, 0, h)], 0.61, M.tronco, seg=18, r_end=0.40, steps=5, pri=0.6)
    for k in range(9):
        a = TAU * k / 9 + 0.2
        d = Vector((math.cos(a), math.sin(a), 0))
        tube([d * 0.62 + Vector((0, 0, 1.7)), d * 0.98 + Vector((0, 0, 0.75)), d * 1.65 + Vector((0, 0, 0.12)), d * 2.25 + Vector((0, 0, -0.12))], 0.20, M.tronco, seg=8, r_end=0.06, steps=3)
    for k in range(26):
        t = 2.7 + k * 0.415
        torus(0.61 - 0.20 * (t - 2.4) / (h - 2.4), 0.05, (0.08 * math.sin(t * 0.3), 0, t), M.tronco, seg=18, side=4, pri=0.45)
    top = Vector((0, 0, h))
    lathe([(0.40, -0.7), (0.66, -0.1), (0.52, 0.5), (0.05, 1.2)], top, M.caule, 12)
    coroa(top + Vector((0, 0, 0.1)), 15, 3, lambda yaw, k: fronde(top + Vector((0, 0, 0.1)), yaw, (5.4, 5.0, 4.6)[k], M.palma[0], rise=(0.72, 0.42, 1.05)[k], drop=(1.15, 1.02, 1.28)[k], pares=17, larg=0.31, sway=1.0), jitter=0.10)
    copia([_primeira_folha()], roda(0.9, top, 0.72, -0.55))
    copia([_primeira_folha()], roda(3.1, top, 0.70, -0.60))
    copia([_primeira_folha()], roda(5.0, top, 0.74, -0.50))
    for k in range(9):
        a = TAU * k / 9
        ball(0.21, top + Vector((math.cos(a) * 0.55, math.sin(a) * 0.55, -0.45 - 0.15 * (k % 2))), M.mel, seg=9, pri=0.6)


def _banana(M, h, ln, n, m):
    tube([(0, 0, -0.05), (0.04, 0, h * 0.5), (0, 0, h)], 0.16, M.caule, seg=10, r_end=0.09, steps=4)
    for k in range(3):
        a = TAU * k / 3
        sheet(lambda u, v, a=a: (math.cos(a + (u - 0.5) * 1.8) * (0.17 - 0.07 * v), math.sin(a + (u - 0.5) * 1.8) * (0.17 - 0.07 * v), h * (0.1 + 0.3 * k + 0.45 * v)), 3, 2, M.caule, pri=0.7)
    top = Vector((0, 0, h * 0.93))
    coroa(top, n, 3, lambda yaw, k: folha(top, yaw, ln * R.uniform(0.9, 1.05), ln * 0.33, m, rise=(1.30, 1.05, 1.5)[k], droop=(1.15, 1.10, 1.2)[k], nv=8, nu=4, sway=1.0, rasga=0.012, fold=0.20), jitter=0.22)


@peca("banana_a")
def _(M):
    _banana(M, 1.5, 2.1, 8, M.banana[0])


@peca("banana_b")
def _(M):
    _banana(M, 2.6, 2.7, 9, M.banana[1])


@peca("feto_a")
def _(M):
    coroa((0, 0, 0.02), 11, 3, lambda yaw, k: fronde((0, 0, 0.02), yaw, R.uniform(1.0, 1.15), M.feto[0], rise=(1.35, 1.05, 1.75)[k], drop=(1.15, 1.05, 1.25)[k], pares=9, larg=0.33, avanca=0.40, cai=0.12, sway=0.7, talo=0.010))


@peca("feto_b")
def _(M):
    coroa((0, 0, 0.02), 10, 3, lambda yaw, k: fronde((0, 0, 0.02), yaw, R.uniform(0.70, 0.82), M.feto[1], rise=(1.40, 1.10, 1.80)[k], drop=(1.15, 1.05, 1.25)[k], pares=8, larg=0.34, avanca=0.40, cai=0.12, sway=0.7, talo=0.010))


@peca("agave")
def _(M):
    coroa((0, 0, 0.0), 13, 3, lambda yaw, k: folha((0, 0, 0.02), yaw, (0.95, 0.78, 0.60)[k], 0.24, M.roseta[0], rise=(1.0, 1.35, 1.9)[k], droop=(0.75, 0.75, 0.6)[k], nv=5, sway=0.25, fold=0.35, tip=0.8))


def _flores(M, k):
    coroa((0, 0, 0.0), 10, 3, lambda yaw, i: folha((0, 0, 0.02), yaw, 0.50, 0.21, M.roseta[1 + k % 2], rise=(0.95, 1.2, 1.5)[i], droop=(0.8, 0.8, 0.7)[i], nv=4, sway=0.4, tip=0.8))
    ramo_flores((0, 0, 0.47), 15, 0.135, 0.38, M.petalas[k], M, 0.10)


for _k, _n in enumerate(("flores_rosa", "flores_brancas", "flores_laranja", "flores_lilas")):
    FAZ[_n] = lambda M, k=_k: _flores(M, k)


@peca("buxo")
def _(M):
    bola((0, 0, 0.42), 0.55, M, M.sebe[0], 250)


@peca("tufo")
def _(M):
    coroa((0, 0, 0), 9, 2, lambda yaw, k: folha((0, 0, 0), yaw, (0.34, 0.26)[k], 0.045, M.roseta[1], rise=(1.4, 2.1)[k], droop=(0.9, 0.7)[k], nv=3, nu=1, sway=0.6, tip=0.6), jitter=0.4)


@peca("nenufar")
def _(M):
    """A folha gigante do lago: um prato com a borda virada para cima e o corte até ao meio."""
    n, r = 30, 0.92
    bm = bmesh.new()
    uv = []
    rings = [(0.0, 0.0), (0.45, 0.004), (0.86, 0.0), (0.985, 0.03), (1.0, 0.115)]
    cols = []
    for k in range(n + 1):
        a = 0.10 + (TAU - 0.20) * k / n
        col = []
        for q, z in rings:
            col.append(bm.verts.new((math.cos(a) * r * q, math.sin(a) * r * q, z)))
            uv.append((0.06 + (k * 3 / n) % 1.0 * 0.88, q))
        cols.append(col)
    for a, b in zip(cols, cols[1:]):
        for i in range(len(rings) - 1):
            bm.faces.new((a[i], b[i], b[i + 1], a[i + 1])) if i else bm.faces.new((a[0], b[1], a[1]))
    ob = K.from_bm(bm, M.nenufar, "folhas", 1.4, 0.0, None, 50)
    ob.data["folha"] = True
    _uvf(ob, uv)


@peca("lotus")
def _(M):
    for ring, (n, ln, rise, m) in enumerate(((9, 0.30, 0.9, M.petalas[0]), (8, 0.27, 1.6, M.petalas[0]), (6, 0.22, 2.4, M.petalas[1]))):
        coroa((0, 0, 0.02), n, 1, lambda yaw, k, ln=ln, rise=rise, m=m: folha((0, 0, 0.02), yaw, ln, 0.12, m, rise=rise, droop=0.35, nv=3, sway=0.1, fold=0.3, tip=0.8), jitter=0.1)
    ball(0.055, (0, 0, 0.12), M.miolo, seg=8)


# ------------------------------------------------------------------------------------------------
# O palácio
# ------------------------------------------------------------------------------------------------
def chapa(x0, x1, z0, z1, y, m, pri=1.0, dentro=0.0):
    """Um vidro: um só plano, virado para -y."""
    bm = bmesh.new()
    v = [bm.verts.new(p) for p in ((x0 + dentro, y, z0 + dentro), (x1 - dentro, y, z0 + dentro), (x1 - dentro, y, z1 - dentro), (x0 + dentro, y, z1 - dentro))]
    bm.faces.new(v)
    ob = K.from_bm(bm, m, "fixo", pri, 0.0, None, None)
    if ob.data.polygons[0].normal.y > 0:
        ob.data.flip_normals()
    ob.data["folha"] = False
    return ob


def arcozinho(cx, z, r, y, w, m, n=10, seg=6, pri=1.0, a0=0.0, a1=PI):
    tube([(cx - r * math.cos(a0 + (a1 - a0) * i / n), y, z + r * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)], w, m, seg=seg, steps=1, pri=pri)


@peca("fachada")
def _(M):
    """3 m da parede do palácio: o muro de pedra, os vidros, o ferro branco e a coluna (à esquerda)."""
    w, z0, dz, rows = 3.0, 1.32, 1.04, 7
    box((w, 0.55, 1.22), (0, 0.18, 0.61), M.muro, bevel=0)
    box((w, 0.72, 0.13), (0, 0.13, 1.255), M.branco, bevel=0.02, seg=1)
    box((w, 0.60, 0.16), (0, 0.15, 0.08), M.pedra, bevel=0.02, seg=1)
    for i in range(3):
        for j in range(rows):
            chapa(-1.5 + i, -0.5 + i, z0 + j * dz, z0 + (j + 1) * dz, 0.10, M.vidro, 0.5, 0.02)
    for x in (-0.5, 0.5):
        box((0.06, 0.10, rows * dz), (x, 0.06, z0 + rows * dz / 2), M.branco, bevel=0, pri=0.8)
    for j in range(1, rows):
        box((w, 0.07, 0.045), (0, 0.07, z0 + j * dz), M.branco, bevel=0, pri=0.8)
    for i in range(3):
        arcozinho(-1 + i, z0 + (rows - 1) * dz + 0.42, 0.47, 0.05, 0.028, M.branco, 8, 5, 0.6)
    top = z0 + rows * dz
    box((w, 0.40, 0.26), (0, 0.02, top + 0.13), M.branco, bevel=0.02, seg=1, pri=0.6)
    box((w, 0.50, 0.07), (0, -0.02, top + 0.29), M.branco, bevel=0.01, seg=1, pri=0.6)
    x = -1.5
    lathe([(0.0, 0.0), (0.24, 0.0), (0.24, 0.10), (0.17, 0.20), (0.14, 0.34), (0.115, 0.42), (0.115, top - 1.9), (0.15, top - 1.84), (0.15, top - 1.76), (0.11, top - 1.70), (0.11, top - 1.50), (0.21, top - 1.33)], (x, -0.02, 1.32), M.branco, 12)
    torus(0.125, 0.028, (x, -0.02, 1.80), M.latao, seg=12, side=5)
    torus(0.125, 0.028, (x, -0.02, 3.4), M.latao, seg=12, side=5, pri=0.7)
    for s in (-1, 1):
        tube([(x, -0.02, top - 1.35), (x + s * 0.22, -0.02, top - 0.75), (x + s * 0.62, -0.02, top - 0.25), (x + s * 1.1, -0.02, top)], 0.045, M.branco, seg=6, steps=3, pri=0.6)
    ball(0.15, (x, -0.06, top + 0.50), M.latao, seg=10, pri=0.6)


@peca("arco")
def _(M):
    """O grande arco da arena: a porta de vidro, o leque e o sol. Ocupa 12 m da parede."""
    w, top, r, zc, y = 12.0, 8.60, 5.35, 3.05, 0.06
    box((w, 0.55, 1.22), (0, 0.18, 0.61), M.muro, bevel=0, pri=0.8)
    box((w, 0.72, 0.13), (0, 0.13, 1.255), M.branco, bevel=0.02, seg=1)
    box((w, 0.60, 0.16), (0, 0.15, 0.08), M.pedra, bevel=0.02, seg=1)
    with prioridade(0.55):
        # Os cantos, por trás do arco.
        for i in range(12):
            for j in range(7):
                cx, cz = -5.5 + i, 1.32 + (j + 0.5) * 1.04
                if math.hypot(cx, max(0.0, cz - zc)) < r - 0.9:
                    continue
                chapa(cx - 0.5, cx + 0.5, cz - 0.52, cz + 0.52, 0.14, M.vidro, 1.0, 0.02)
        for i in range(1, 12):
            x = -6 + i
            z = zc + math.sqrt(max(0.0, r * r - x * x)) if abs(x) < r else 1.32
            if top - z > 0.2:
                box((0.05, 0.06, top - z), (x, 0.11, (top + z) / 2), M.branco, bevel=0)
        for j in range(1, 7):
            z = 1.32 + j * 1.04
            xx = math.sqrt(max(0.0, r * r - max(0.0, z - zc) ** 2))
            for s in (-1, 1):
                if 6 - xx > 0.2:
                    box((6 - xx, 0.05, 0.04), (s * (6 + xx) / 2, 0.11, z), M.branco, bevel=0)
        # O leque.
        for k in range(12):
            a0, a1 = PI * k / 12, PI * (k + 1) / 12
            for q0, q1 in ((0.36, 0.67), (0.69, 0.975)):
                sheet(lambda u, v, a0=a0, a1=a1, q0=q0, q1=q1: ((r * (q0 + (q1 - q0) * v)) * math.cos(a0 + (a1 - a0) * (0.05 + 0.9 * u)), y, zc + (r * (q0 + (q1 - q0) * v)) * math.sin(a0 + (a1 - a0) * (0.05 + 0.9 * u))), 2, 1, M.vidro)
        sheet(lambda u, v: (r * 0.34 * v * math.cos(PI * u), y, zc + r * 0.34 * v * math.sin(PI * u)), 14, 1, M.sol)
        # A porta.
        for i in range(8):
            x0 = -r + 2 * r * i / 8
            for j in range(2):
                chapa(x0, x0 + 2 * r / 8, 1.32 + j * (zc - 1.32) / 2, 1.32 + (j + 1) * (zc - 1.32) / 2, y, M.vidro, 1.0, 0.03)
    for k in range(13):
        a = PI * k / 12
        tube([(0.35 * r * math.cos(a), y - 0.05, zc + 0.35 * r * math.sin(a)), (r * math.cos(a), y - 0.05, zc + r * math.sin(a))], 0.045, M.branco, seg=6, steps=1, pri=0.6)
    for q, t in ((r, 0.17), (r * 0.68, 0.055), (r * 0.35, 0.085), (r + 0.34, 0.07)):
        tube([(q * math.cos(PI * i / 28), y - 0.08, zc + q * math.sin(PI * i / 28)) for i in range(29)], t, M.branco, seg=8, steps=1, pri=0.7)
    for i in range(9):
        x = -r + 2 * r * i / 8
        tube([(x, y - 0.05, 1.3), (x, y - 0.05, zc)], 0.055 if i % 2 else 0.085, M.branco, seg=6, steps=1, pri=0.7)
    for z in ((1.32 + zc) / 2, zc):
        tube([(-r, y - 0.05, z), (r, y - 0.05, z)], 0.065, M.branco, seg=6, steps=1, pri=0.7)
    for k in range(9):
        a = PI * (k + 0.5) / 9
        ball(0.10, ((r + 0.17) * math.cos(a), y - 0.12, zc + (r + 0.17) * math.sin(a)), M.latao, seg=8, pri=0.6)
    box((w, 0.40, 0.26), (0, 0.02, top + 0.13), M.branco, bevel=0.02, seg=1, pri=0.5)
    box((w, 0.50, 0.07), (0, -0.02, top + 0.29), M.branco, bevel=0.01, seg=1, pri=0.5)
    for s in (-1, 1):
        lathe([(0.0, 0.0), (0.30, 0.0), (0.30, 0.12), (0.21, 0.24), (0.17, 0.40), (0.15, 0.5), (0.15, 5.2), (0.20, 5.3), (0.14, 5.4), (0.14, 6.9), (0.26, 7.2), (0.26, 7.35)], (s * 5.86, -0.08, 1.32), M.branco, 14, pri=0.8)
        torus(0.16, 0.035, (s * 5.86, -0.08, 2.0), M.latao, seg=14, side=5)
        ball(0.20, (s * 5.86, -0.10, 9.15), M.latao, seg=12, pri=0.6)


def _vidraca(M, hera):
    w, z0 = 2.0, 0.95
    box((w, 0.40, 0.84), (0, 0.10, 0.42), M.muro, bevel=0)
    box((w, 0.54, 0.11), (0, 0.08, 0.895), M.branco, bevel=0.02, seg=1)
    r, zc = 0.94, 3.22
    for i in range(2):
        for j in range(2):
            chapa(-1 + i, i, z0 + j * 1.13, z0 + (j + 1) * 1.13, 0.06, M.vidro, 0.8, 0.025)
    chapa(-1, 1, zc, 4.26, 0.09, M.vidro, 0.6, 0.02)
    for k in range(6):
        a0, a1 = PI * k / 6, PI * (k + 1) / 6
        sheet(lambda u, v, a0=a0, a1=a1: (r * (0.33 + 0.65 * v) * math.cos(a0 + (a1 - a0) * (0.06 + 0.88 * u)), 0.05, zc + r * (0.33 + 0.65 * v) * math.sin(a0 + (a1 - a0) * (0.06 + 0.88 * u))), 2, 1, M.vidro, pri=0.8)
        tube([(0.33 * r * math.cos(a1), 0.03, zc + 0.33 * r * math.sin(a1)), (r * math.cos(a1), 0.03, zc + r * math.sin(a1))], 0.02, M.branco, seg=5, steps=1)
    sheet(lambda u, v: (r * 0.31 * v * math.cos(PI * u), 0.05, zc + r * 0.31 * v * math.sin(PI * u)), 8, 1, M.sol)
    arcozinho(0, zc, r, 0.02, 0.042, M.branco, 14, 6)
    arcozinho(0, zc, r * 0.33, 0.02, 0.028, M.branco, 8, 5)
    box((0.05, 0.08, 2.27), (0, 0.03, z0 + 1.135), M.branco, bevel=0)
    for z in (z0 + 1.13, zc):
        box((w, 0.07, 0.055), (0, 0.03, z), M.branco, bevel=0)
    box((w, 0.26, 0.14), (0, 0.04, 4.33), M.branco, bevel=0.02, seg=1)
    box((w, 0.34, 0.06), (0, 0.04, 4.43), M.mel, bevel=0.015, seg=1)
    lathe([(0.0, 0.0), (0.15, 0.0), (0.15, 0.08), (0.085, 0.18), (0.07, 0.30), (0.07, 2.9), (0.11, 2.98), (0.07, 3.06), (0.07, 3.36), (0.12, 3.46)], (-1.0, -0.02, 0.95), M.branco, 10)
    torus(0.078, 0.02, (-1.0, -0.02, 1.42), M.latao, seg=10, side=5)
    ball(0.10, (-1.0, 0.0, 4.56), M.latao, seg=9)
    if hera:
        pts = []
        for _ in range(300):
            t = R.random()
            x = -1.0 + 2.0 * (t ** 1.5) if R.random() < 0.6 else 1.0 - 0.7 * R.random() ** 1.6
            z = 0.7 + 3.7 * R.random() ** (0.8 if x < -0.3 else 1.7)
            if math.sin(x * 4.1 + z * 2.3) + math.cos(z * 3.7 - x * 1.9) < -0.35:
                continue
            pts.append(((x, 0.0 - R.uniform(0.0, 0.10), z), (R.uniform(-0.3, 0.3), -1, 0.1)))
        folhinhas(pts, M.sebe[0], (0.12, 0.20), 0.3)
        for _ in range(9):
            flor((R.uniform(-0.9, 0.2), -0.13, R.uniform(1.4, 4.0)), 0.075, M.petalas[1], M)


@peca("vidraca_a")
def _(M):
    _vidraca(M, False)


@peca("vidraca_b")
def _(M):
    _vidraca(M, True)


def _sebe(M, v):
    """2 m de murete de pedra com a sebe por cima."""
    w = 2.0
    box((w, 0.50, 0.92), (0, 0.16, 0.46), M.muro, bevel=0)
    box((w, 0.64, 0.12), (0, 0.13, 0.98), M.pedra, bevel=0.03, seg=1)
    box((w, 0.9, 2.05), (0, 0.72, 2.0), M.miolo_sebe, bevel=0)
    m = M.sebe[(0, 1)[v]]
    i = len(K.PARTS)
    pts = []
    for _ in range(128):
        x, z = R.uniform(0, 1.0), R.uniform(1.0, 2.05)
        pts.append(((x - 1.0, 0.27 - R.uniform(0, 0.10) - 0.05 * math.sin(x * TAU) * math.sin(z * 5), z), (R.uniform(-0.4, 0.4), -1, 0.25)))
    folhinhas(pts, m, (0.15, 0.235), 0.3)
    obs = ultimas(i)
    copia(obs, place((1.0, 0, 0)))
    copia(obs, place((-0.0, 0.0, 1.02)) @ place((-1.0, 0, 0)) @ Matrix.Diagonal((-1, 1, 1, 1)))
    copia(obs, place((1.0, 0.0, 1.02)) @ place((-1.0, 0, 0)) @ Matrix.Diagonal((-1, 1, 1, 1)))
    i = len(K.PARTS)
    pts = [((R.uniform(-1.0, 0.0), R.uniform(0.2, 1.1), 3.05 + R.uniform(-0.05, 0.10)), (R.uniform(-0.3, 0.3), R.uniform(-0.4, 0.2), 1)) for _ in range(84)]
    folhinhas(pts, m, (0.16, 0.26), 0.4)
    copia(ultimas(i), place((1.0, 0, 0)))
    if v:
        for _ in range(16):
            flor((R.uniform(-0.95, 0.95), 0.12, R.uniform(1.25, 3.0)), R.uniform(0.07, 0.10), M.petalas[(0, 1)[R.random() < 0.35]], M)


@peca("sebe_a")
def _(M):
    _sebe(M, 0)


@peca("sebe_b")
def _(M):
    _sebe(M, 1)


@peca("coluna")
def _(M):
    """As colunas da rotunda, que seguram a cúpula, com trepadeira ao pé."""
    top = 13.2
    lathe([(0.0, 0.0), (0.46, 0.0), (0.46, 0.22), (0.38, 0.30), (0.38, 0.55), (0.30, 0.66)], (0, 0, 0), M.pedra, 16, pri=1.2)
    lathe([(0.27, 0.64), (0.27, 0.74), (0.19, 0.90), (0.165, 1.1), (0.165, 3.0), (0.21, 3.07), (0.21, 3.17), (0.155, 3.25)], (0, 0, 0), M.branco, 14, pri=1.1)
    lathe([(0.155, 3.25), (0.14, top - 2.6), (0.22, top - 2.45), (0.22, top - 2.3), (0.15, top - 2.2), (0.15, top - 0.5), (0.34, top - 0.12), (0.34, top)], (0, 0, 0), M.branco, 12, pri=0.35)
    torus(0.185, 0.032, (0, 0, 1.0), M.latao, seg=14, side=6)
    torus(0.225, 0.03, (0, 0, 3.12), M.latao, seg=14, side=6)
    for k in range(4):
        a = TAU * k / 4
        d = Vector((math.cos(a), math.sin(a), 0))
        tube([Vector((0, 0, top - 2.3)) + d * 0.15, Vector((0, 0, top - 1.2)) + d * 0.45, Vector((0, 0, top - 0.4)) + d * 1.1, Vector((0, 0, top - 0.05)) + d * 2.0], 0.05, M.branco, seg=6, steps=3, pri=0.3)
    i = len(K.PARTS)
    pts = []
    for _ in range(170):
        t = R.random() ** 1.3
        a = t * 9.0 + R.uniform(-0.5, 0.5)
        z = 0.55 + t * 3.1
        d = Vector((math.cos(a), math.sin(a), 0))
        pts.append((d * R.uniform(0.18, 0.27) + Vector((0, 0, z)), d + Vector((0, 0, 0.2))))
    folhinhas(pts, M.sebe[1], (0.12, 0.20), 0.3)
    copia(ultimas(i), roda(PI))
    for _ in range(9):
        t, a = R.random(), R.uniform(0, TAU)
        flor((0.29 * math.cos(a), 0.29 * math.sin(a), 0.8 + 2.6 * t), 0.08, M.petalas[0], M)


@peca("pergola")
def _(M):
    """Um arco de ferro com trepadeira e flores, por cima das passagens (6 m de vão, ao longo de x)."""
    r, zc = 3.0, 0.75
    for y in (-0.45, 0.45):
        tube([(-r, y, 0.0), (-r, y, zc)] + [(-r * math.cos(PI * i / 16), y, zc + (r - 0.15) * math.sin(PI * i / 16)) for i in range(1, 16)] + [(r, y, zc), (r, y, 0.0)], 0.055, M.branco, seg=7, steps=1)
    for i in range(17):
        a = PI * i / 16
        p = Vector((-r * math.cos(a), 0, zc + (r - 0.15) * math.sin(a)))
        tube([p + Vector((0, -0.5, 0)), p + Vector((0, 0.5, 0))], 0.028, M.branco, seg=5, steps=1, pri=0.7)
    for s in (-1, 1):
        for y in (-0.45, 0.45):
            lathe([(0.0, 0.0), (0.16, 0.0), (0.16, 0.18), (0.08, 0.28)], (s * r, y, 0), M.pedra, 10)
    i = len(K.PARTS)
    pts = []
    for _ in range(260):
        a = PI * R.random() * 0.5
        q = Vector((-math.cos(a), 0, math.sin(a)))
        p = Vector((-r * math.cos(a), R.uniform(-0.62, 0.62), zc + (r - 0.15) * math.sin(a)))
        pts.append((p + q * R.uniform(-0.18, 0.22), q + Vector((0, R.uniform(-0.6, 0.6), 0.2))))
    folhinhas(pts, M.sebe[0], (0.15, 0.25), 0.4)
    copia(ultimas(i), Matrix.Rotation(PI, 4, "Z"))
    for k in range(20):
        a = PI * (0.08 + 0.84 * R.random())
        flor((-(r - 0.22) * math.cos(a), R.uniform(-0.6, 0.6), zc + (r - 0.40) * math.sin(a)), R.uniform(0.08, 0.12), M.petalas[3 if k % 3 else 1], M)


@peca("grade")
def _(M):
    """2 m de grade de ferro branco com corrimão de madeira."""
    box((2.0, 0.10, 0.06), (0, 0, 0.09), M.branco, bevel=0)
    box((2.0, 0.07, 0.05), (0, 0, 0.88), M.branco, bevel=0)
    box((2.0, 0.15, 0.07), (0, 0, 0.99), M.mel, bevel=0.02, seg=1)
    for k in range(10):
        x = -0.9 + k * 0.2
        tube([(x, 0, 0.1), (x, 0, 0.88)], 0.016, M.branco, seg=5, steps=1)
    for k in range(5):
        torus(0.085, 0.012, (-0.8 + 0.4 * k, 0, 0.48), M.latao if k % 2 else M.branco, rot=(PI / 2, 0, 0), seg=12, side=4)
    lathe([(0.0, 0.0), (0.11, 0.0), (0.11, 0.08), (0.06, 0.16), (0.055, 0.95), (0.09, 1.02), (0.09, 1.08), (0.0, 1.10)], (-1.0, 0, 0), M.branco, 10)
    ball(0.085, (-1.0, 0, 1.17), M.latao, seg=10)


@peca("pilar")
def _(M):
    """O pilar com globo da borda da arena."""
    lathe([(0.0, 0.0), (0.40, 0.0), (0.40, 0.20), (0.30, 0.29), (0.24, 0.41), (0.225, 1.12), (0.33, 1.22), (0.33, 1.34), (0.16, 1.40), (0.0, 1.40)], (0, 0, 0), M.branco, 16)
    torus(0.245, 0.04, (0, 0, 0.76), M.latao, seg=16, side=6)
    lathe([(0.16, 1.38), (0.19, 1.43), (0.15, 1.48)], (0, 0, 0), M.latao, 14)
    ball(0.225, (0, 0, 1.62), M.luz, seg=14)


# ------------------------------------------------------------------------------------------------
# As coisas do jardineiro
# ------------------------------------------------------------------------------------------------
def _floreira(M, v):
    """A borda da arena em grande: a caixa branca com almofadas azuis, a madeira por cima e a risca de luz."""
    L_, W, H = 2.0, 0.95, 1.10
    box((L_, W, 0.16), (0, 0, 0.08), M.pedra, bevel=0.02, seg=1)
    box((L_ - 0.10, W - 0.12, 0.84), (0, 0, 0.56), M.branco, bevel=0)
    for s in (-1, 1):
        for k in (-1, 1):
            box((0.13, 0.13, 0.86), (k * (L_ / 2 - 0.075), s * (W / 2 - 0.075), 0.58), M.branco, bevel=0.015, seg=1)
        for k in range(2):
            x = -0.45 + 0.9 * k
            box((0.74, 0.03, 0.46), (x, s * (W / 2 - 0.062), 0.50), M.azul, bevel=0.012, seg=1, pri=1.2)
            for q in range(4):
                box((0.06, 0.02, 0.40), (x - 0.255 + 0.17 * q, s * (W / 2 - 0.045), 0.50), M.branco, bevel=0)
        box((L_ - 0.24, 0.025, 0.05), (0, s * (W / 2 - 0.05), 0.90), M.luz, bevel=0)
        box((L_ + 0.04, 0.22, 0.10), (0, s * (W / 2 - 0.08), 1.04), M.mel, bevel=0.03, seg=1, pri=1.3)
        box((0.22, W - 0.24, 0.10), (s * (L_ / 2 - 0.09), 0, 1.035), M.mel_y, bevel=0.03, seg=1, pri=1.2)
        box((0.03, 0.56, 0.46), (s * (L_ / 2 - 0.062), 0, 0.50), M.azul, bevel=0.012, seg=1)
    box((L_ - 0.3, W - 0.3, 0.05), (0, 0, 1.0), M.terra, bevel=0)
    for k in range(5):
        x, y = -0.72 + 0.36 * k, R.uniform(-0.08, 0.08)
        kind = (k + v * 2) % 4
        i = len(K.PARTS)
        if kind == 0:
            coroa((x, y, 1.02), 8, 2, lambda yaw, q: fronde((x, y, 1.02), yaw, 0.42, M.feto[1], rise=(1.0, 1.3)[q], drop=1.0, pares=7, larg=0.30, avanca=0.4, cai=0.1, talo=0.012))
        elif kind == 1:
            coroa((x, y, 1.02), 7, 2, lambda yaw, q: folha((x, y, 1.02), yaw, 0.26, 0.13, M.roseta[2], rise=(0.9, 1.4)[q], droop=0.7, nv=3, tip=0.8))
            ramo_flores((x, y, 1.24), 5, 0.085, 0.14, M.petalas[(v + k) % 4], M, 0.05, 3)
        elif kind == 2:
            bola((x, y, 1.13), 0.19, M, M.sebe[1], 760)
        else:
            coroa((x, y, 1.02), 8, 2, lambda yaw, q: folha((x, y, 1.02), yaw, 0.32, 0.15, M.roseta[(0, 1)[v % 2]], rise=(0.9, 1.5)[q], droop=0.65, nv=3, tip=0.8))


@peca("floreira")
def _(M):
    _floreira(M, 0)


@peca("floreira_b")
def _(M):
    _floreira(M, 1)


@peca("vaso_buxo")
def _(M):
    vaso((0, 0, 0), 0.70, 0.82, M.barro, M.terra)
    torus(0.735, 0.03, (0, 0, 0.70), M.barro, seg=26, side=6)
    bola((0, 0, 1.36), 0.70, M, M.sebe[0], 260)


@peca("vaso_flor")
def _(M):
    vaso((0, 0, 0), 0.40, 0.56, M.azul, M.terra)
    coroa((0, 0, 0.52), 10, 3, lambda yaw, k: folha((0, 0, 0.52), yaw, 0.62, 0.22, M.roseta[2], rise=(1.0, 1.3, 1.7)[k], droop=(0.9, 0.8, 0.7)[k], nv=4, tip=0.8))
    ramo_flores((0, 0, 1.0), 9, 0.11, 0.30, M.petalas[2], M, 0.10)


@peca("vaso_palma")
def _(M):
    """A palmeira na caixa das laranjarias: tábuas azuis, cantos brancos com pinhas de latão."""
    w, h = 1.22, 1.06
    box((w - 0.08, w - 0.08, h - 0.10), (0, 0, h / 2 + 0.10), M.azul, bevel=0)
    for a in (-1, 1):
        for b in (-1, 1):
            box((0.15, 0.15, h + 0.16), (a * (w / 2 - 0.05), b * (w / 2 - 0.05), (h + 0.16) / 2), M.branco, bevel=0.015, seg=1)
            lathe([(0.0, 0.0), (0.07, 0.0), (0.09, 0.05), (0.05, 0.09), (0.085, 0.16), (0.05, 0.24), (0.0, 0.28)], (a * (w / 2 - 0.05), b * (w / 2 - 0.05), h + 0.15), M.latao, 10)
    for k in range(4):
        t = Matrix.Rotation(TAU * k / 4, 4, "Z")
        for z, q in ((0.20, 0.11), (h, 0.12)):
            box((w - 0.16, 0.05, q), (0, -w / 2 + 0.03, z), M.branco, bevel=0.01, seg=1, at=t)
        for q in range(5):
            box((0.026, 0.02, h - 0.34), (-0.36 + 0.18 * q, -w / 2 + 0.035, h / 2 + 0.09), M.branco, bevel=0, at=t)
        torus(0.10, 0.014, (0, -w / 2 - 0.012, h * 0.62), M.latao, rot=(PI / 2, 0, 0), seg=16, side=5, at=t)
    box((w - 0.14, w - 0.14, 0.05), (0, 0, h + 0.03), M.terra, bevel=0)
    top = Vector((0.05, 0, 3.15))
    tube([(0, 0, h), (0.02, 0, 2.1), tuple(top)], 0.135, M.tronco, seg=10, r_end=0.095, steps=4)
    for k in range(6):
        torus(0.135 - 0.006 * k, 0.018, (0.008 * k, 0, h + 0.22 + 0.31 * k), M.tronco, seg=9, side=4, pri=0.6)
    lathe([(0.09, -0.22), (0.14, -0.03), (0.10, 0.16), (0.01, 0.34)], top, M.caule, 9)
    coroa(top, 10, 3, lambda yaw, k: fronde(top + Vector((0, 0, 0.04)), yaw, 1.75, M.palma[1], rise=(0.95, 0.65, 1.2)[k], drop=(1.35, 1.2, 1.42)[k], pares=11, larg=0.36))
    copia([_primeira_folha()], roda(0.6, top, 0.6, -0.8))
    copia([_primeira_folha()], roda(3.4, top, 0.6, -0.8))
    for k in range(4):
        a = TAU * (k + 0.5) / 4
        p = (0.38 * math.cos(a), 0.38 * math.sin(a), h + 0.05)
        coroa(p, 7, 2, lambda yaw, q, p=p: fronde(p, yaw, 0.42, M.feto[1], rise=(0.9, 1.2)[q], drop=1.25, pares=6, larg=0.30, avanca=0.4, cai=0.1, talo=0.012))


@peca("placa")
def _(M):
    """A seta que diz para onde é cada local (aponta para +x)."""
    lathe([(0.0, 0.0), (0.17, 0.0), (0.17, 0.08), (0.08, 0.20), (0.055, 0.34), (0.05, 2.0), (0.08, 2.06), (0.05, 2.12), (0.05, 2.66), (0.09, 2.70), (0.0, 2.72)], (0, 0, 0), M.branco, 10)
    ball(0.085, (0, 0, 2.79), M.latao, seg=10)
    torus(0.062, 0.018, (0, 0, 0.5), M.latao, seg=10, side=5)
    for y, m, e in ((0.0, M.branco, 0.045), (0.0, M.azul, 0.0)):
        t = 0.055 if e else 0.085
        prism([(-0.55 - e, -0.21 - e), (0.40, -0.21 - e), (0.74 + e * 1.6, 0.0), (0.40, 0.21 + e), (-0.55 - e, 0.21 + e)], t, (0, 0, 2.36), m, rot=(PI / 2, 0, 0), bevel=0.008)


@peca("candeeiro")
def _(M):
    lathe([(0.0, 0.0), (0.24, 0.0), (0.24, 0.09), (0.18, 0.18), (0.13, 0.42), (0.075, 0.52), (0.065, 2.72), (0.10, 2.78), (0.10, 2.86), (0.05, 2.92), (0.05, 3.02), (0.13, 3.10)], (0, 0, 0), M.branco, 12)
    torus(0.085, 0.022, (0, 0, 0.62), M.latao, seg=12, side=6)
    torus(0.13, 0.03, (0, 0, 3.12), M.latao, seg=14, side=6)
    ball(0.23, (0, 0, 3.33), M.luz, seg=14)
    lathe([(0.10, 3.53), (0.05, 3.60), (0.02, 3.72), (0.0, 3.73)], (0, 0, 0), M.latao, 10)
    tube([(-0.36, 0, 2.66), (0.36, 0, 2.66)], 0.022, M.branco, seg=6, steps=1)
    for s in (-1, 1):
        ball(0.04, (s * 0.37, 0, 2.66), M.latao, seg=8)
        x = s * 0.30
        lathe([(0.0, 1.98), (0.09, 2.0), (0.15, 2.10), (0.16, 2.16), (0.0, 2.14)], (x, 0, 0), M.barro, 10)
        for k in range(3):
            a = TAU * k / 3
            tube([(x + 0.14 * math.cos(a), 0.14 * math.sin(a), 2.15), (x, 0, 2.64)], 0.006, M.latao, seg=4, steps=1)
        i = len(K.PARTS)
        ramo_flores((x, 0, 2.24), 5, 0.075, 0.13, M.petalas[0 if s > 0 else 3], M, 0.05, 2)
        coroa((x, 0, 2.14), 8, 2, lambda yaw, k: folha((x, 0, 2.14), yaw, 0.27, 0.10, M.roseta[1], rise=(0.7, 0.4)[k], droop=1.3, nv=3, tip=0.8))


@peca("deposito")
def _(M):
    """O depósito de cobre da rega, em grande."""
    lathe([(0.0, 0.0), (1.42, 0.0), (1.42, 0.20), (1.34, 0.26), (0.0, 0.26)], (0, 0, 0), M.pedra, 28)
    lathe([(1.22, 0.26), (1.22, 0.42), (1.06, 0.50), (1.06, 2.58), (1.18, 2.66), (1.18, 2.80), (0.84, 3.14), (0.32, 3.32), (0.0, 3.34)], (0, 0, 0), M.cobre, 34, pri=1.1)
    for z in (0.95, 1.85):
        torus(1.075, 0.05, (0, 0, z), M.latao, seg=34, side=6)
    for k in range(20):
        a = TAU * k / 20
        ball(0.028, (1.13 * math.cos(a), 1.13 * math.sin(a), 0.95), M.latao, seg=6)
        ball(0.028, (1.13 * math.cos(a), 1.13 * math.sin(a), 1.85), M.latao, seg=6)
    for k in range(10):
        a = TAU * (k + 0.5) / 10
        tube([(1.065 * math.cos(a), 1.065 * math.sin(a), 0.5), (1.065 * math.cos(a), 1.065 * math.sin(a), 2.58)], 0.016, M.cobre, seg=5, steps=1)
    lathe([(0.0, 3.30), (0.16, 3.30), (0.16, 3.52), (0.22, 3.56), (0.22, 3.62), (0.0, 3.66)], (0, 0, 0), M.latao, 14)
    # A torneira grande, o relógio da pressão e os canos.
    cyl(0.20, 0.10, (0, -1.10, 1.42), M.branco, rot=(PI / 2, 0, 0), seg=20)
    torus(0.205, 0.028, (0, -1.15, 1.42), M.latao, rot=(PI / 2, 0, 0), seg=20, side=6)
    box((0.02, 0.012, 0.15), (0.03, -1.165, 1.48), M.escuro, rot=(0, 0.5, 0), bevel=0)
    tube([(0, -1.0, 0.72), (0, -1.32, 0.72), (0, -1.38, 0.62), (0, -1.38, 0.34)], 0.075, M.cobre, seg=9, steps=3)
    torus(0.15, 0.024, (0, -1.24, 0.98), M.azul, seg=16, side=6)
    for k in range(3):
        a = TAU * k / 3
        tube([(0, -1.24, 0.98), (0.15 * math.cos(a), -1.24 + 0.15 * math.sin(a), 0.98)], 0.014, M.azul, seg=5, steps=1)
    tube([(0, -1.24, 0.75), (0, -1.24, 0.98)], 0.022, M.latao, seg=6, steps=1)
    for s in (-1, 1):
        tube([(s * 1.0, 0, 0.62), (s * 1.34, 0, 0.62), (s * 1.46, 0, 0.50), (s * 1.46, 0, 0.02)], 0.09, M.cobre, seg=9, steps=3)
        torus(0.115, 0.03, (s * 1.24, 0, 0.62), M.latao, rot=(0, PI / 2, 0), seg=14, side=6)
    for s in (-0.22, 0.22):
        tube([(s, 1.13, 0.28), (s, 1.20, 0.6), (s, 1.20, 2.75), (s, 0.95, 3.02)], 0.026, M.branco, seg=6, steps=2)
    for k in range(8):
        tube([(-0.22, 1.20, 0.55 + 0.29 * k), (0.22, 1.20, 0.55 + 0.29 * k)], 0.02, M.branco, seg=5, steps=1)


@peca("bancada")
def _(M):
    """A bancada das sementeiras, com caixas por baixo e vasinhos em cima."""
    for k in range(6):
        box((3.0, 0.165, 0.05), (0, -0.45 + 0.18 * k, 0.90), M.mel, bevel=0.01, seg=1)
    box((3.0, 0.05, 0.12), (0, -0.52, 0.83), M.branco, bevel=0)
    box((3.0, 0.05, 0.12), (0, 0.52, 0.83), M.branco, bevel=0)
    for x in (-1.4, 0.0, 1.4):
        for y in (-0.46, 0.46):
            box((0.10, 0.10, 0.88), (x, y, 0.44), M.branco, bevel=0.01, seg=1)
    box((2.9, 0.96, 0.05), (0, 0, 0.16), M.mel, bevel=0.01, seg=1)
    for k in range(4):
        x = -1.05 + 0.70 * k
        for z in range(3):
            for s in (-1, 1):
                box((0.60, 0.03, 0.15), (x, s * 0.40, 0.28 + 0.18 * z), M.mel, bevel=0)
        box((0.58, 0.76, 0.5), (x, 0, 0.44), M.terra if k % 2 else M.escuro, bevel=0, pri=0.4)
    for k in range(9):
        x, y = -1.28 + 0.32 * k, (0.20 if k % 2 else -0.20)
        vasinho((x, y, 0.925), 0.135, 0.20, M.barro if k % 3 else M.azul, M.terra)
        i = len(K.PARTS)
        coroa((x, y, 1.10), 7, 2, lambda yaw, q: folha((x, y, 1.10), yaw, 0.26, 0.10, M.roseta[(k % 2) + 1], rise=(1.1, 1.7)[q], droop=0.8, nv=3, tip=0.8))
        if k % 3 == 1:
            flor((x, y, 1.36), 0.075, M.petalas[k % 4], M)


@peca("carrinho")
def _(M):
    """O carrinho de mão cheio de flores."""
    s = 1.35
    at = Matrix.Scale(s, 4)
    for q in (-1, 1):
        tube([(q * 0.34, -1.05, 0.62), (q * 0.30, 0.1, 0.40), (q * 0.10, 0.95, 0.24)], 0.035, M.mel_y, seg=7, steps=1, at=at)
        box((0.05, 0.05, 0.42), (q * 0.33, -0.42, 0.21), M.mel_z, bevel=0, at=at)
        cyl(0.042, 0.16, (q * 0.335, -1.0, 0.615), M.borracha, rot=(PI / 2 - 0.18, 0, 0), seg=10, at=at)
    prism([(-0.42, -0.55), (0.42, -0.55), (0.50, 0.48), (-0.50, 0.48)], 0.40, (0, 0, 0.46), M.azul, bevel=0.03, at=at)
    box((0.78, 0.92, 0.05), (0, -0.04, 0.655), M.terra, bevel=0, at=at)
    torus(0.24, 0.055, (0, 1.0, 0.25), M.borracha, rot=(0, PI / 2, 0), seg=20, side=8, at=at)
    cyl(0.19, 0.04, (0, 1.0, 0.25), M.branco, rot=(0, PI / 2, 0), seg=16, at=at)
    q = Vector((0, 0, 0.65 * s))
    coroa(q, 11, 3, lambda yaw, k: folha(q, yaw, 0.62, 0.25, M.roseta[2], rise=(1.0, 1.3, 1.6)[k], droop=0.8, nv=4))
    ramo_flores(q + Vector((0, 0, 0.30)), 16, 0.14, 0.46, M.petalas[0], M, 0.08)
    ramo_flores(q + Vector((0, 0, 0.22)), 7, 0.12, 0.55, M.petalas[1], M, 0.06, 2)


def _caixote(M, s, aberto):
    t = 0.05
    box((s - 0.06, s - 0.06, s - (0.22 if aberto else 0.06)), (0, 0, (s - (0.2 if aberto else 0.0)) / 2), M.terra if aberto else M.escuro, bevel=0, pri=0.5)
    n = 5
    for k in range(n):
        z = (k + 0.5) * s / n
        for q in (-1, 1):
            box((s, t, s / n - 0.03), (0, q * (s / 2 - t / 2), z), M.mel, bevel=0.008, seg=1)
            box((t, s - 2 * t, s / n - 0.03), (q * (s / 2 - t / 2), 0, z), M.mel_y, bevel=0.008, seg=1)
        if not aberto:
            box((s, s / n - 0.03, t), (0, -s / 2 + z, s - t / 2 + 0.012), M.mel, bevel=0.008, seg=1)
    for a in (-1, 1):
        for b in (-1, 1):
            box((0.12, 0.12, s + 0.02), (a * (s / 2 - 0.045), b * (s / 2 - 0.045), s / 2), M.mel_z, bevel=0.012, seg=1)
    if not aberto:
        for q in (-1, 1):
            cyl(0.25 * s, 0.012, (0, q * (s / 2 + 0.006), s * 0.52), M.azul, rot=(PI / 2, 0, 0), seg=22, bevel=0)
            for k in (-1, 1):
                sheet(lambda u, v, q=q, k=k: (k * 0.17 * s * math.sin(PI * v) * u, q * (s / 2 + 0.016), s * (0.36 + 0.32 * v)), 1, 6, M.branco)


@peca("caixote")
def _(M):
    _caixote(M, 1.15, False)


@peca("caixote2")
def _(M):
    _caixote(M, 0.90, True)
    for x, y in ((-0.2, -0.18), (0.2, 0.16), (-0.18, 0.2), (0.2, -0.2)):
        i = len(K.PARTS)
        coroa((x, y, 0.72), 8, 2, lambda yaw, q: folha((x, y, 0.72), yaw, 0.36, 0.15, M.roseta[1 if x > 0 else 2], rise=(1.0, 1.7)[q], droop=0.7, nv=3, tip=0.8))


@peca("banco")
def _(M):
    for x in (-0.95, 0.95):
        tube([(x, -0.26, 0.0), (x, -0.24, 0.42), (x, 0.22, 0.44), (x, 0.30, 0.95)], 0.032, M.branco, seg=7, steps=3)
        tube([(x, 0.26, 0.0), (x, 0.20, 0.44)], 0.032, M.branco, seg=7, steps=1)
        tube([(x, -0.26, 0.42), (x, -0.28, 0.66), (x, 0.24, 0.70)], 0.028, M.branco, seg=7, steps=3)
        torus(0.10, 0.014, (x, 0.0, 0.55), M.latao, rot=(0, PI / 2, 0), seg=14, side=5)
    for k in range(4):
        box((2.1, 0.115, 0.045), (0, -0.22 + 0.135 * k, 0.465), M.mel, bevel=0.012, seg=1)
    for k in range(3):
        box((2.1, 0.035, 0.115), (0, 0.235 + 0.02 * k, 0.60 + 0.14 * k), M.mel, rot=(-0.14, 0, 0), bevel=0.01, seg=1)


@peca("regador")
def _(M):
    lathe([(0.0, 0.0), (0.21, 0.0), (0.21, 0.04), (0.19, 0.06), (0.17, 0.40), (0.19, 0.42), (0.16, 0.44), (0.0, 0.42)], (0, 0, 0), M.cobre, 20)
    tube([(0.16, 0, 0.12), (0.36, 0, 0.26), (0.52, 0, 0.50)], 0.03, M.cobre, seg=8, steps=3)
    lathe([(0.03, 0.0), (0.09, 0.07), (0.0, 0.08)], (0.52, 0, 0.50), M.latao, 12, rot=(0, 0.75, 0))
    tube([(-0.17, 0, 0.10), (-0.33, 0, 0.26), (-0.26, 0, 0.46), (-0.05, 0, 0.56), (0.10, 0, 0.44)], 0.018, M.latao, seg=7, steps=4)


@peca("cesto")
def _(M):
    """Um cesto suspenso com fetos e flores a cair."""
    lathe([(0.0, 0.0), (0.20, 0.03), (0.33, 0.16), (0.38, 0.30), (0.34, 0.31), (0.0, 0.27)], (0, 0, 0), M.miolo_sebe, 16)
    torus(0.375, 0.022, (0, 0, 0.30), M.latao, seg=20, side=5)
    for k in range(3):
        a = TAU * k / 3
        tube([(0.37 * math.cos(a), 0.37 * math.sin(a), 0.30), (0, 0, 1.25)], 0.010, M.latao, seg=4, steps=1)
    tube([(0, 0, 1.22), (0, 0, 5.0)], 0.010, M.branco, seg=4, steps=1, pri=0.3)
    coroa((0, 0, 0.28), 12, 3, lambda yaw, k: fronde((0, 0, 0.28), yaw, 0.92, M.feto[1], rise=(0.55, 0.35, 0.8)[k], drop=(1.35, 1.25, 1.4)[k], pares=8, larg=0.26, avanca=0.4, cai=0.2, talo=0.010, sway=1.0))
    ramo_flores((0, 0, 0.42), 9, 0.10, 0.30, M.petalas[0], M, 0.08, 3)


@peca("lancil")
def _(M):
    box((0.62, 0.17, 0.24), (0, 0, 0.0), M.pedra, bevel=0.03, seg=1)


@peca("roda_a")
def _(M):
    """Uma roda dentada das máquinas (gira à roda de y)."""
    K.gear(0.95, 18, 0.14, (0, 0, 0), M.cobre, rot=(PI / 2, 0, 0), hole=0.16, spokes=6)
    cyl(0.17, 0.26, (0, 0, 0), M.latao, rot=(PI / 2, 0, 0), seg=16)


@peca("roda_b")
def _(M):
    K.gear(0.56, 11, 0.14, (0, 0, 0), M.latao, rot=(PI / 2, 0, 0), hole=0.12, spokes=5)
    cyl(0.11, 0.24, (0, 0, 0), M.cobre, rot=(PI / 2, 0, 0), seg=14)


@peca("sebe_fim")
def _(M):
    """A ponta de uma sebe, onde ela acaba num canto: folhas que tapam o topo do miolo."""
    i = len(K.PARTS)
    pts = []
    for _ in range(76):
        x, z = R.uniform(0.0, 0.56), R.uniform(1.0, 2.05)
        fora = max(0.0, (x - 0.32) / 0.24)
        pts.append(((x, -0.02 - R.uniform(0.0, 0.09) + 0.10 * fora, z), (R.uniform(-0.3, 0.3) + 1.1 * fora, -1, 0.25)))
    folhinhas(pts, M.sebe[0], (0.15, 0.235), 0.3)
    obs = ultimas(i)
    vira = Matrix.Diagonal((-1, 1, 1, 1))
    copia(obs, vira)
    copia(obs, place((0, 0, 1.02)))
    copia(obs, place((0, 0, 1.02)) @ vira)
    folhinhas([((R.uniform(-0.52, 0.52), R.uniform(-0.08, 0.30), 3.05 + R.uniform(-0.05, 0.09)), (R.uniform(-0.3, 0.3), -0.45, 1)) for _ in range(34)], M.sebe[0], (0.16, 0.26), 0.4)


@peca("sebe_tras")
def _(M):
    """As costas de uma sebe (2 m), para onde se veem do aviário e da casa das borboletas."""
    i = len(K.PARTS)
    pts = []
    for _ in range(34):
        x, z = R.uniform(-1.0, 0.0), R.uniform(0.95, 2.05)
        pts.append(((x, -0.01 - R.uniform(0.0, 0.08), z), (R.uniform(-0.4, 0.4), -1, 0.25)))
    folhinhas(pts, M.sebe[0], (0.24, 0.36), 0.3)
    obs = ultimas(i)
    copia(obs, place((1.0, 0, 0)))
    copia(obs, place((-1.0, 0, 1.02)) @ Matrix.Diagonal((-1, 1, 1, 1)))
    copia(obs, place((0.0, 0, 1.02)) @ Matrix.Diagonal((-1, 1, 1, 1)))


def _canto(M, bola):
    """O pilarete de pedra dos cantos dos canteiros."""
    lathe([(0.0, 0.0), (0.25, 0.0), (0.25, 0.10), (0.205, 0.15), (0.205, 0.90), (0.28, 0.94), (0.28, 1.05), (0.20, 1.09), (0.0, 1.09)], (0, 0, 0), M.pedra, 8)
    if bola:
        lathe([(0.12, 1.08), (0.07, 1.13), (0.07, 1.17)], (0, 0, 0), M.pedra, 8)
        ball(0.19, (0, 0, 1.34), M.pedra, seg=12)


@peca("canto")
def _(M):
    _canto(M, True)


@peca("canto_liso")
def _(M):
    _canto(M, False)


def faz(M, nomes=None):
    """Faz as peças pedidas (ou todas): cada uma fica numa só malha, com as cópias à parte."""
    for name, fn in FAZ.items():
        if nomes and name not in nomes:
            continue
        i = len(K.PARTS)
        _copias.clear()
        fn(M)
        PECAS[name] = {"partes": K.PARTS[i:], "copias": list(_copias)}
        del K.PARTS[i:]
    return PECAS
