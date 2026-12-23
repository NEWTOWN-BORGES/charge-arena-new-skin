"""Os emblemas da RANQUEADA, em peças que o jogo desmonta e volta a montar (scripts/ui/rank_emblem.gd).

    python3 tools/blender/rank_emblems.py <pasta> [escalão…]        # um PNG de 640x640 por peça, com fundo transparente
    python3 tools/art/rank_atlas.py <pasta>                         # recorta, junta e escreve art/ui/ranked/

Cada emblema tem as mesmas casas, da mais funda à mais alta: raios, roda, penas (só as do lado esquerdo: o direito é o espelho
delas), espigão, coroa, escudo, gema e visor. É por terem as mesmas casas que um se transforma no outro peça a peça. Cada
peça é desenhada sozinha, mas com a sombra das que lhe ficam por cima.
"""
import math
import os
import sys
from pathlib import Path

import bpy
import bmesh  # (só depois do bpy, que é quem o traz)
from mathutils import Matrix, Vector

LADO, CAMPO = 640, 3.0
ORDEM = "raios roda penas espigao coroa escudo gema visor".split()


def cor(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


# ---------------------------------------------------------------------------------------------------- matéria
def materia(nome, base, metal=1.0, rug=0.25, brilho=0.0, luz=None, verniz=0.0, gasto=0.0, ferrugem=None):
    m = bpy.data.materials.new(nome)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    p = n["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*base, 1)
    p.inputs["Metallic"].default_value = metal
    p.inputs["Roughness"].default_value = rug
    p.inputs["Coat Weight"].default_value = verniz
    p.inputs["Coat Roughness"].default_value = 0.06
    if brilho > 0:
        p.inputs["Emission Color"].default_value = (*(luz or base), 1)
        p.inputs["Emission Strength"].default_value = brilho
    if gasto > 0:
        # Riscos e dedadas: a rugosidade varia e a superfície ondula um nada.
        ru = n.new("ShaderNodeTexNoise")
        ru.inputs["Scale"].default_value = 9.0
        ru.inputs["Detail"].default_value = 8.0
        faixa = n.new("ShaderNodeMapRange")
        faixa.inputs["To Min"].default_value = max(0.05, rug - gasto * 0.4)
        faixa.inputs["To Max"].default_value = min(1.0, rug + gasto * 0.8)
        l.new(ru.outputs["Fac"], faixa.inputs["Value"])
        l.new(faixa.outputs["Result"], p.inputs["Roughness"])
        alto = n.new("ShaderNodeBump")
        alto.inputs["Strength"].default_value = gasto * 0.30 if ferrugem else gasto * 0.10
        alto.inputs["Distance"].default_value = 0.02
        l.new(ru.outputs["Fac"], alto.inputs["Height"])
        l.new(alto.outputs["Normal"], p.inputs["Normal"])
        if ferrugem:
            manchas = n.new("ShaderNodeTexNoise")
            manchas.inputs["Scale"].default_value = 2.6
            manchas.inputs["Detail"].default_value = 10.0
            manchas.inputs["Roughness"].default_value = 0.72
            corte = n.new("ShaderNodeMapRange")
            corte.inputs["From Min"].default_value = 0.50
            corte.inputs["From Max"].default_value = 0.60
            l.new(manchas.outputs["Fac"], corte.inputs["Value"])
            mistura = n.new("ShaderNodeMix")
            mistura.data_type = "RGBA"
            mistura.inputs[6].default_value = (*base, 1)
            mistura.inputs[7].default_value = (*ferrugem, 1)
            l.new(corte.outputs["Result"], mistura.inputs[0])
            l.new(mistura.outputs[2], p.inputs["Base Color"])
            inv = n.new("ShaderNodeMath")
            inv.operation = "SUBTRACT"
            inv.inputs[0].default_value = metal
            l.new(corte.outputs["Result"], inv.inputs[1])
            l.new(inv.outputs[0], p.inputs["Metallic"])
    return m


def cristal(nome, base, luz, forca=0.55):
    """Pedra lapidada: a cor vem de dentro e as faces apanham as luzes do estúdio."""
    m = materia(nome, base, 0.0, 0.03, forca, luz, 1.0)
    n, l = m.node_tree.nodes, m.node_tree.links
    p = n["Principled BSDF"]
    p.inputs["Specular IOR Level"].default_value = 1.0
    olha = n.new("ShaderNodeLayerWeight")
    olha.inputs["Blend"].default_value = 0.35
    conta = n.new("ShaderNodeMapRange")
    conta.inputs["To Min"].default_value = forca * 1.5
    conta.inputs["To Max"].default_value = forca * 0.15
    l.new(olha.outputs["Facing"], conta.inputs["Value"])
    l.new(conta.outputs["Result"], p.inputs["Emission Strength"])
    return m


# ------------------------------------------------------------------------------------------------------ formas
PECAS = []


def poe(nome, malha, mat, casa, bisel=0.010, liso=False):
    o = bpy.data.objects.new(nome, malha)
    bpy.context.collection.objects.link(o)
    o.data.materials.append(mat)
    if bisel > 0:
        b = o.modifiers.new("bisel", "BEVEL")
        b.width, b.segments, b.limit_method, b.angle_limit = bisel, 3, "ANGLE", math.radians(18)
        b.harden_normals = False
    for f in o.data.polygons:
        f.use_smooth = liso
    o["casa"] = casa
    PECAS.append(o)
    return o


def sobe(nome, niveis, mat, casa, bisel=0.010, tampa=True, fundo=True):
    """Uma forma por andares: cada andar é a lista dos pontos (x, y, z), sempre com o mesmo número deles."""
    bm = bmesh.new()
    vs = [[bm.verts.new(p) for p in nivel] for nivel in niveis]
    n = len(niveis[0])
    for a, b in zip(vs, vs[1:]):
        for k in range(n):
            q = [a[k], a[(k + 1) % n], b[(k + 1) % n], b[k]]
            try:
                bm.faces.new(q)
            except ValueError:
                pass
    if fundo:
        bm.faces.new(list(reversed(vs[0])))
    if tampa:
        bm.faces.new(vs[-1])
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0015)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(nome)
    bm.to_mesh(me)
    bm.free()
    return poe(nome, me, mat, casa, bisel)


def espelha(direita):
    """O contorno inteiro a partir do lado direito, do cimo (x = 0) ao fundo (x = 0)."""
    return list(reversed(direita)) + [(-x, y) for x, y in direita[1:-1]]


def encolhe(pts, f, z, eixo=0.0, fy=None):
    fy = f if fy is None else fy
    return [(x * f, eixo + (y - eixo) * fy, z) for x, y in pts]


def bola(nome, c, r, mat, casa, achata=1.0):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=28, ring_count=16, radius=r, location=c)
    o = bpy.context.object
    o.scale.z = achata
    o.name = nome
    o.data.materials.append(mat)
    for f in o.data.polygons:
        f.use_smooth = True
    o["casa"] = casa
    PECAS.append(o)
    return o


def parafuso(x, y, z, r, mat, casa="escudo"):
    pts = [(x + math.cos(a) * r, y + math.sin(a) * r) for a in [math.tau * k / 6 + 0.3 for k in range(6)]]
    sobe("parafuso", [[(a, b, z - 0.03) for a, b in pts], [(a, b, z + 0.022) for a, b in pts],
                      [(x + (a - x) * 0.72, y + (b - y) * 0.72, z + 0.040) for a, b in pts]], mat, casa, 0.004)


def roda(r0, r1, dentes, alto, z, mat, casa="roda", c=(0, -0.05), larg=0.5):
    """Uma coroa dentada."""
    pts = []
    for k in range(dentes):
        a, p = math.tau * k / dentes + math.pi / 2, math.tau / dentes
        for f, r in ((-0.5, r1), (-larg / 2, r1), (-larg / 2 * 0.72, r1 + alto), (larg / 2 * 0.72, r1 + alto), (larg / 2, r1)):
            pts.append((c[0] + math.cos(a + f * p) * r, c[1] + math.sin(a + f * p) * r))
    e = lambda f, zz: [(c[0] + (x - c[0]) * f, c[1] + (y - c[1]) * f, zz) for x, y in pts]
    dentro = []
    for x, y in pts:
        a = math.atan2(y - c[1], x - c[0])
        dentro.append((c[0] + math.cos(a) * r0, c[1] + math.sin(a) * r0))
    sobe("roda", [e(1, z - 0.05), e(1, z + 0.015), e(0.965, z + 0.045), [(x, y, z + 0.045) for x, y in dentro], [(x, y, z - 0.03) for x, y in dentro]], mat, casa, 0.007)


def lamina(raiz, ang, comp, larg, z, mat, casa, fio=None, curva=0.0, bico=1.0, crista=0.060, base=0.55):
    """Uma pena: uma lâmina com a crista ao meio, e um fio de luz por ela acima."""
    d, n = Vector((math.cos(ang), math.sin(ang))), Vector((-math.sin(ang), math.cos(ang)))
    P = lambda u, v, zz: (raiz[0] + d.x * u + n.x * (v + curva * (u / comp) ** 2 * comp), raiz[1] + d.y * u + n.y * (v + curva * (u / comp) ** 2 * comp), zz)
    fora = [(0.0, -base * 0.5), (0.28, -0.46), (0.56, -0.48), (0.82, -0.32), (1.0, 0.20 * bico), (0.80, 0.34), (0.52, 0.46), (0.22, 0.42), (0.0, base * 0.5)]
    alto = [(0.02, 0.0), (0.28, 0.0), (0.56, 0.0), (0.80, 0.03 * bico), (0.975, 0.17 * bico), (0.79, 0.03 * bico), (0.52, 0.0), (0.22, 0.0), (0.02, 0.0)]
    baixo = [P(u * comp, v * larg, z) for u, v in fora]
    sobe("pena", [[(x, y, z - 0.035) for x, y, _ in baixo], baixo, [P(u * comp * 0.985, v * larg * 0.90, z + 0.016) for u, v in fora],
                  [P(u * comp, v * larg, z + crista) for u, v in alto]], mat, casa, 0.006, tampa=False)
    if fio:
        tira = [(0.10, -0.055), (0.60, -0.05), (0.80, 0.02), (0.60, 0.05), (0.10, 0.055)]
        topo = lambda h: [P(u * comp, v * larg + larg * 0.02, z + crista * (0.98 if u < 0.7 else 0.86) + h) for u, v in tira]
        sobe("fio", [topo(-0.02), topo(0.012)], fio, casa, 0.002)


def gema(c, rx, ry, z, mat, casa="gema", lados=8, fundo=0.05, alto=0.14, roda_=0.0):
    el = lambda f, zz, g=0.0: [(c[0] + math.cos(math.tau * k / lados + math.pi / lados + roda_ + g) * rx * f, c[1] + math.sin(math.tau * k / lados + math.pi / lados + roda_ + g) * ry * f, zz) for k in range(lados)]
    sobe("gema", [el(0.90, z - fundo), el(1.0, z), el(0.80, z + alto * 0.62, math.pi / lados * 0.0), el(0.50, z + alto)], mat, casa, 0.004)


def aro(c, rx, ry, z, mat, casa, grosso=0.05, lados=48, alto=0.05):
    el = lambda f, zz: [(c[0] + math.cos(math.tau * k / lados) * (rx + f), c[1] + math.sin(math.tau * k / lados) * (ry + f), zz) for k in range(lados)]
    o = sobe("aro", [el(grosso, z - 0.04), el(grosso, z + alto * 0.5), el(grosso * 0.5, z + alto), el(0.0, z + alto * 0.5), el(0.0, z - 0.04)], mat, casa, 0.0, tampa=False, fundo=False)
    return o


def espigas(c, r, n, comp, larg, z, mat, casa, a0=0.0, a1=math.tau, alterna=1.0, crista=0.05):
    """Raios à volta de um centro, compridos e curtos à vez."""
    volta = abs(a1 - a0) >= math.tau - 0.01
    for k in range(n):
        a = a0 + (a1 - a0) * k / (n if volta else max(1, n - 1))
        L = comp * (1.0 if k % 2 == 0 else alterna)
        d, m = Vector((math.cos(a), math.sin(a))), Vector((-math.sin(a), math.cos(a)))
        P = lambda u, v, zz: (c[0] + d.x * (r + u) + m.x * v, c[1] + d.y * (r + u) + m.y * v, zz)
        fora = [(0, -larg / 2), (L * 0.35, -larg / 2 * 0.86), (L, 0), (L * 0.35, larg / 2 * 0.86), (0, larg / 2)]
        alto = [(0, 0), (L * 0.35, 0), (L * 0.97, 0), (L * 0.35, 0), (0, 0)]
        sobe("raio", [[P(u, v, z - 0.03) for u, v in fora], [P(u, v, z) for u, v in fora], [P(u, v, z + crista) for u, v in alto]], mat, casa, 0.004, tampa=False)


# ----------------------------------------------------------------------------------------- as peças comuns
def escudo(direita, metal, chapa, friso, z=0.10, crista=0.17, cy=-0.05, beira=0.90, dentro=0.80, divisas=1, veio=None):
    """O escudo: a borda grossa, um rego fundo e a chapa em quilha, com as faces a apanharem luzes diferentes."""
    pts = espelha(direita)
    e = lambda f, zz: encolhe(pts, f, zz, cy)
    sobe("borda", [e(1.0, z - 0.10), e(1.0, z + 0.03), e(0.965, z + 0.085), e(beira + 0.015, z + 0.085), e(beira, z + 0.02)], metal, "escudo", 0.010)
    sobe("rego", [e(beira + 0.005, z - 0.02), e(beira + 0.002, z + 0.022)], veio or friso, "escudo", 0.0)
    base = [(x, y) for x, y in direita]
    meia = lambda f: [(x * f, cy + (y - cy) * f) for x, y in base]
    r0, r1, r2 = meia(beira - 0.040), meia(dentro), [(0.0, cy + (y - cy) * 0.50) for x, y in base]
    bm = bmesh.new()
    for s in (1, -1):
        for (A, za), (B, zb) in (((r0, z - 0.02), (r0, z + 0.045)), ((r0, z + 0.045), (r1, z + 0.085)), ((r1, z + 0.085), (r2, z + crista))):
            for k in range(len(base) - 1):
                p = [bm.verts.new((s * A[k][0], A[k][1], za)), bm.verts.new((s * A[k + 1][0], A[k + 1][1], za)), bm.verts.new((s * B[k + 1][0], B[k + 1][1], zb)), bm.verts.new((s * B[k][0], B[k][1], zb))]
                for tri in ((p[0], p[1], p[2]), (p[0], p[2], p[3])):
                    if (tri[1].co - tri[0].co).cross(tri[2].co - tri[0].co).length > 1e-7:
                        bm.faces.new(tri)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0015)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("chapa")
    bm.to_mesh(me)
    bm.free()
    poe("chapa", me, chapa, "escudo", 0.008)
    # As divisas: um V de Voltara por baixo da cara, mais um a cada patamar.
    for k in range(divisas):
        y, w = -0.30 - k * 0.155, 0.235 - k * 0.045
        q = [(-w, y + 0.10), (-w, y + 0.03), (0, y - 0.10), (w, y + 0.03), (w, y + 0.10), (0, y - 0.03)]
        alto = lambda f, h: [(x * f, y + (yy - y) * f, z + h + crista * (1 - abs(x) * 1.5)) for x, yy in q]
        sobe("divisa", [alto(1, -0.05), alto(1, 0.035), alto(0.90, 0.055)], metal, "escudo", 0.006)


def visor(cy, w, h, z, casco, vidro, luz, olho=(0.115, 0.085), sep=0.135, tomba=0.0, apagado=None, forma="chato"):
    """A cara: um capacete escuro e dois olhos acesos."""
    def caixa(cx, c_y, a, b, corte, zz, tomb=0.0):
        p = [(-a + corte, -b), (a - corte, -b), (a, -b + corte), (a, b - corte), (a - corte, b), (-a + corte, b), (-a, b - corte), (-a, -b + corte)]
        return [(cx + x, c_y + y + x * tomb, zz) for x, y in p]
    sobe("casco", [caixa(0, cy, w, h, h * 0.55, z - 0.06), caixa(0, cy, w, h, h * 0.55, z + 0.03), caixa(0, cy, w * 0.94, h * 0.90, h * 0.50, z + 0.075), caixa(0, cy, w * 0.84, h * 0.74, h * 0.40, z + 0.075), caixa(0, cy, w * 0.82, h * 0.70, h * 0.38, z + 0.04)], casco, "visor", 0.007)
    sobe("vidro", [caixa(0, cy, w * 0.83, h * 0.72, h * 0.38, z), caixa(0, cy, w * 0.82, h * 0.70, h * 0.38, z + 0.048), caixa(0, cy, w * 0.62, h * 0.42, h * 0.26, z + 0.066)], vidro, "visor", 0.004)
    for lado in (-1, 1):
        a, b = olho
        m = apagado if (apagado and lado > 0) else luz
        bb = b * (0.42 if apagado and lado > 0 else 1.0)
        sobe("olho", [caixa(lado * sep, cy, a, bb, min(a, bb) * 0.55, z + 0.05, -lado * tomba), caixa(lado * sep, cy, a * 0.94, bb * 0.92, min(a, bb) * 0.5, z + 0.085, -lado * tomba)], m, "visor", 0.004)


def coroa(cy, larg, alto, pontas, z, metal, bolinha=None, casa="coroa", arco=0.10):
    """Uma cinta curva e lâminas a abrir em leque, a do meio mais alta, com uma pedra em cada ponta."""
    n = 12
    cima = [(-larg + 2 * larg * k / n, cy + arco * (1 - (2 * k / n - 1) ** 2)) for k in range(n + 1)]
    faixa = cima + [(x * 0.96, y - 0.115) for x, y in reversed(cima)]
    fx = lambda f, zz: [(x * f, cy + (y - cy) * f, zz) for x, y in faixa]
    for k in range(pontas):
        f = 2 * k / (pontas - 1) - 1
        c = alto * (1.0 - 0.42 * abs(f) ** 1.3)
        x, y = f * larg * 0.86, cy + arco * (1 - f * f) - 0.03
        a = math.radians(90 - f * 24)
        lamina((x, y), a, c, larg * (1.05 if pontas < 5 else 1.45) / pontas * 1.25, z - 0.02 + 0.015 * (k % 2), metal, casa, bico=0.0, crista=0.075, base=0.95)
        if bolinha:
            bola("ponta", (x + math.cos(a) * (c + 0.02), y + math.sin(a) * (c + 0.02), z + 0.03), 0.050 if k != pontas // 2 else 0.068, bolinha, casa)
    sobe("cinta", [fx(1, z - 0.05), fx(1, z + 0.085), fx(0.95, z + 0.115)], metal, casa, 0.008)
    if bolinha:
        for k in range(1, 4):
            f = k / 2 - 1
            gema((f * larg * 0.95, cy + arco * (1 - f * f) - 0.055), 0.040, 0.040, z + 0.115, bolinha, casa, 4, alto=0.05)


def leque(n, raiz, a0, a1, c0, c1, larg, z, mat, fio=None, curva=0.0, bico=1.0, outra=None, crista=0.06):
    """As penas da asa esquerda, da de cima (0) à de baixo: cada uma é uma peça que se abre."""
    for k in range(n):
        f = k / max(1, n - 1)
        a = math.radians(180 - (a0 + (a1 - a0) * f))
        lamina(raiz, a, c0 + (c1 - c0) * f, larg * (1.0 - 0.16 * f), z + 0.030 * k, outra if (outra and k % 2) else mat, f"pena{k}", fio, -curva, -bico, crista)


# ------------------------------------------------------------------------------------------------ os escalões
def ferro():
    M = materia("ferro", cor("9aa3ae"), 0.9, 0.42, gasto=0.5, ferrugem=cor("a4562a"))
    C = materia("chapa", cor("596271"), 0.9, 0.38, gasto=0.4, ferrugem=cor("8c4a26"))
    F = materia("fundo", cor("15171b"), 0.5, 0.6)
    P = materia("paraf", cor("a4abb3"), 1.0, 0.3, gasto=0.2)
    pts = [(0.03, 0.80), (0.52, 0.70), (0.70, 0.24), (0.62, -0.34), (0.26, -0.80), (-0.10, -0.86), (-0.50, -0.60), (-0.72, -0.10), (-0.60, 0.50), (-0.30, 0.72)][::-1]
    e = lambda f, zz: encolhe(pts, f, zz, -0.02)
    sobe("borda", [e(1, 0), e(1, 0.13), e(0.965, 0.185), e(0.90, 0.185), e(0.885, 0.12)], M, "escudo", 0.012)
    sobe("rego", [e(0.89, 0.08), e(0.888, 0.122)], F, "escudo", 0)
    sobe("chapa", [e(0.85, 0.08), e(0.85, 0.145), e(0.78, 0.185), [(x * 0.30, y * 0.30 - 0.02, 0.215) for x, y in pts]], C, "escudo", 0.010)
    # Remendos aparafusados e uma costura de solda.
    for cx, cy, a, b, t in ((-0.34, 0.44, 0.15, 0.10, 0.3), (0.36, -0.40, 0.13, 0.12, -0.4), (0.33, 0.47, 0.10, 0.09, 0.9)):
        q = [(cx + (x * math.cos(t) - y * math.sin(t)), cy + (x * math.sin(t) + y * math.cos(t))) for x, y in ((-a, -b), (a, -b * 0.9), (a * 0.9, b), (-a * 0.8, b * 0.9))]
        sobe("remendo", [[(x, y, 0.15) for x, y in q], [(x, y, 0.235) for x, y in q]], M, "escudo", 0.008)
        for x, y in q:
            parafuso(cx + (x - cx) * 0.62, cy + (y - cy) * 0.62, 0.235, 0.022, P)
    for k in range(9):
        bola("solda", (-0.50 + k * 0.052, -0.32 - k * 0.038, 0.195), 0.026, P, "escudo", 0.6)
    for x, y in ((0.50, 0.56), (0.55, -0.26), (0.05, -0.72), (-0.50, -0.38), (-0.52, 0.30)):
        parafuso(x, y, 0.185, 0.040, P)
    # A antena torta, no lugar da coroa.
    lamina((-0.16, 0.66), math.radians(112), 0.42, 0.07, 0.02, P, "coroa", crista=0.03)
    bola("ponta", (-0.32, 1.06, 0.03), 0.055, materia("luzinha", cor("ff7a4a"), 0, 0.4, 2.2, cor("ff5a2a")), "coroa")
    visor(0.05, 0.36, 0.19, 0.215, M, materia("vidro", cor("07090d"), 0.0, 0.12, verniz=1.0), materia("olho", cor("cfe4ff"), 0, 0.5, 2.6, cor("bcd8ff")),
          apagado=materia("fraco", cor("5a6a80"), 0, 0.5, 0.5, cor("8fb0d8")))


def bronze():
    M = materia("bronze", cor("d9894a"), 1.0, 0.27, gasto=0.25)
    B = materia("escuro", cor("8a4d24"), 1.0, 0.38, gasto=0.3)
    C = materia("chapa", cor("5a2c14"), 0.75, 0.30, gasto=0.2, verniz=0.6)
    F = materia("fundo", cor("1d0e07"), 0.4, 0.6)
    roda(0.60, 0.80, 12, 0.13, -0.04, B)
    escudo([(0, 0.66), (0.30, 0.74), (0.66, 0.70), (0.68, 0.10), (0.46, -0.48), (0, -0.90)], M, C, F)
    for x, y in ((0.56, 0.60), (0.60, 0.02), (0.30, -0.56), (-0.56, 0.60), (-0.60, 0.02), (-0.30, -0.56)):
        parafuso(x, y, 0.185, 0.045, M)
    visor(0.10, 0.37, 0.18, 0.25, M, materia("vidro", cor("0b0705"), 0, 0.1, verniz=1.0), materia("olho", cor("ffcf8a"), 0, 0.5, 3.0, cor("ffa445")))


def prata():
    M = materia("prata", cor("eaf0f8"), 1.0, 0.17, gasto=0.12)
    B = materia("aco", cor("8e9bb0"), 1.0, 0.28, gasto=0.2)
    C = materia("chapa", cor("3a4c6c"), 0.7, 0.22, gasto=0.12, verniz=0.8)
    F = materia("fundo", cor("0d131e"), 0.4, 0.5)
    roda(0.60, 0.80, 16, 0.11, -0.04, B)
    leque(2, (-0.40, 0.02), 26, -4, 1.02, 0.80, 0.23, -0.02, M, curva=0.10)
    escudo([(0, 0.88), (0.30, 0.64), (0.66, 0.72), (0.68, 0.12), (0.46, -0.46), (0, -0.96)], M, C, F)
    sobe("bico", [[(x, y, 0.10) for x, y in ((0, 1.06), (-0.11, 0.62), (0.11, 0.62))], [(x, y, 0.20) for x, y in ((0, 1.05), (-0.10, 0.63), (0.10, 0.63))], [(x, y, 0.27) for x, y in ((0, 0.94), (-0.004, 0.62), (0.004, 0.62))]], M, "coroa", 0.006)
    for x, y in ((0.55, 0.60), (-0.55, 0.60), (0.34, -0.54), (-0.34, -0.54)):
        parafuso(x, y, 0.185, 0.040, M)
    visor(0.08, 0.38, 0.18, 0.25, M, materia("vidro", cor("05080e"), 0, 0.08, verniz=1.0), materia("olho", cor("e2f1ff"), 0, 0.5, 3.4, cor("a8d6ff")), tomba=0.10)


def ouro():
    M = materia("ouro", cor("ffc84a"), 1.0, 0.18, gasto=0.12)
    B = materia("velho", cor("c8872a"), 1.0, 0.28, gasto=0.2)
    C = materia("chapa", cor("1b2440"), 0.55, 0.20, verniz=1.0)
    F = materia("fundo", cor("ffb52e"), 0.0, 0.5, 1.1, cor("ff9d1e"))
    roda(0.60, 0.82, 18, 0.11, -0.05, B)
    leque(4, (-0.38, -0.02), 48, -8, 1.16, 0.84, 0.22, -0.02, M, curva=0.10)
    escudo([(0, 0.70), (0.26, 0.80), (0.68, 0.64), (0.70, 0.08), (0.46, -0.50), (0, -0.98)], M, C, F, divisas=1)
    coroa(0.80, 0.34, 0.30, 3, 0.16, M, materia("rubi", cor("ff5a3c"), 0, 0.1, 0.8, cor("ff3a1c"), 1.0))
    for x, y in ((0.57, 0.50), (-0.57, 0.50), (0.35, -0.55), (-0.35, -0.55)):
        parafuso(x, y, 0.185, 0.040, M)
    visor(0.08, 0.39, 0.18, 0.25, M, materia("vidro", cor("0a0804"), 0, 0.08, verniz=1.0), materia("olho", cor("fff0b8"), 0, 0.5, 3.4, cor("ffcf4a")), tomba=0.16)


def platina():
    M = materia("platina", cor("dff3f3"), 1.0, 0.15, gasto=0.10)
    B = materia("fumo", cor("5f8a8f"), 1.0, 0.26, gasto=0.15)
    C = materia("chapa", cor("0a5a5c"), 0.5, 0.16, verniz=1.0)
    L = materia("luz", cor("4affea"), 0, 0.4, 3.0, cor("22e8d2"))
    roda(0.62, 0.83, 20, 0.10, -0.05, B)
    leque(4, (-0.38, -0.02), 56, -4, 1.24, 0.88, 0.23, -0.02, M, L, curva=0.12)
    sobe("espigao", [[(x, y, -0.03) for x, y in ((0, -1.24), (0.17, -0.82), (-0.17, -0.82))], [(x, y, 0.05) for x, y in ((0, -1.23), (0.16, -0.82), (-0.16, -0.82))], [(x, y, 0.11) for x, y in ((0, -1.12), (0.004, -0.8), (-0.004, -0.8))]], M, "espigao", 0.006)
    escudo([(0, 0.78), (0.36, 0.74), (0.72, 0.44), (0.68, -0.08), (0.40, -0.58), (0, -0.96)], M, C, L, veio=L, divisas=2)
    coroa(0.84, 0.36, 0.30, 3, 0.16, M, L)
    visor(0.06, 0.40, 0.18, 0.25, M, materia("vidro", cor("030b0c"), 0, 0.06, verniz=1.0), L, tomba=0.18)


def esmeralda():
    M = materia("ourobranco", cor("f3e3a8"), 1.0, 0.17, gasto=0.10)
    B = materia("bronzeverde", cor("7d8a4c"), 1.0, 0.28, gasto=0.15)
    G = cristal("esmeralda", cor("0fae5c"), cor("12d06a"), 0.50)
    C = materia("chapa", cor("06402a"), 0.45, 0.15, verniz=1.0)
    L = materia("luz", cor("5cff8e"), 0, 0.4, 2.2, cor("20e85c"))
    roda(0.62, 0.83, 20, 0.10, -0.05, B)
    leque(5, (-0.38, -0.02), 62, -6, 1.24, 0.86, 0.24, -0.03, G, crista=0.10, outra=M, curva=0.08)
    gema((0, -1.06), 0.13, 0.20, 0.04, G, "espigao", 6)
    escudo([(0, 0.76), (0.40, 0.76), (0.74, 0.36), (0.70, -0.12), (0.40, -0.60), (0, -0.94)], M, C, L, veio=L, divisas=2)
    coroa(0.82, 0.38, 0.32, 3, 0.14, M, G)
    gema((0, 0.47), 0.19, 0.17, 0.24, G, "gema", 8)
    aro((0, 0.47), 0.185, 0.165, 0.235, M, "gema", 0.045)
    visor(0.02, 0.40, 0.17, 0.25, M, materia("vidro", cor("030c07"), 0, 0.06, verniz=1.0), L, tomba=0.20)


def diamante():
    M = materia("gelo", cor("dcecff"), 1.0, 0.13, gasto=0.08)
    B = materia("azul", cor("5a7fc0"), 1.0, 0.24, gasto=0.12)
    G = cristal("diamante", cor("7fc0ff"), cor("5aa8ff"), 0.42)
    W = cristal("claro", cor("e4f4ff"), cor("a8d6ff"), 0.36)
    C = materia("chapa", cor("12306e"), 0.45, 0.13, verniz=1.0)
    L = materia("luz", cor("c8ecff"), 0, 0.4, 3.2, cor("6cc4ff"))
    roda(0.62, 0.82, 24, 0.09, -0.06, B)
    leque(5, (-0.38, -0.02), 66, -4, 1.30, 0.92, 0.26, -0.03, G, crista=0.12, outra=W)
    gema((0, -1.08), 0.14, 0.23, 0.04, W, "espigao", 6)
    escudo([(0, 0.70), (0.44, 0.70), (0.80, 0.26), (0.48, -0.40), (0, -0.98)], M, C, L, veio=L, divisas=2)
    for x, a, s in ((0, 90, 1.0), (-0.25, 108, 0.74), (0.25, 72, 0.74)):
        lamina((x, 0.62), math.radians(a), 0.58 * s, 0.22, 0.10, G if x else W, "coroa", crista=0.10, bico=0.3)
    gema((0, 0.44), 0.21, 0.19, 0.24, W, "gema", 8, alto=0.17)
    aro((0, 0.44), 0.205, 0.185, 0.235, M, "gema", 0.045)
    visor(-0.02, 0.41, 0.17, 0.25, M, materia("vidro", cor("030710"), 0, 0.05, verniz=1.0), L, tomba=0.22)


def mestre():
    M = materia("ourorosa", cor("ffd08a"), 1.0, 0.16, gasto=0.10)
    B = materia("roxo", cor("7a52c8"), 1.0, 0.20, gasto=0.12)
    G = cristal("ametista", cor("a04aff"), cor("9a3cff"), 0.55)
    C = materia("chapa", cor("2a0d5c"), 0.5, 0.13, verniz=1.0)
    L = materia("luz", cor("e2b8ff"), 0, 0.4, 3.0, cor("b45cff"))
    roda(0.64, 0.84, 24, 0.09, -0.07, M)
    # Uma órbita à volta de tudo, com dois astros.
    aro((0, -0.02), 1.02, 1.02, -0.11, B, "raios", 0.035, 72, 0.03)
    for a in (118, 298, 20, 200):
        bola("astro", (math.cos(math.radians(a)) * 1.035, -0.02 + math.sin(math.radians(a)) * 1.035, -0.08), 0.075 if a in (118, 298) else 0.045, G if a in (118, 298) else L, "raios")
    leque(5, (-0.38, -0.02), 68, -6, 1.26, 0.86, 0.24, -0.03, B, L, curva=0.14, outra=M)
    gema((0, -1.06), 0.13, 0.21, 0.04, G, "espigao", 6)
    escudo([(0, 0.80), (0.38, 0.72), (0.74, 0.42), (0.66, -0.12), (0.40, -0.58), (0, -0.94)], M, C, L, veio=L, divisas=3)
    coroa(0.82, 0.42, 0.36, 5, 0.14, M, G)
    gema((0, 0.46), 0.20, 0.18, 0.24, G, "gema", 8, alto=0.17)
    aro((0, 0.46), 0.195, 0.175, 0.235, M, "gema", 0.045)
    visor(0.0, 0.42, 0.17, 0.25, M, materia("vidro", cor("08030f"), 0, 0.05, verniz=1.0), L, tomba=0.24)


def grao_mestre():
    M = materia("negro", cor("5a5c6a"), 1.0, 0.18, gasto=0.12)
    R = materia("carmim", cor("d41f2e"), 1.0, 0.20, gasto=0.10)
    O = materia("ouro", cor("ffc25a"), 1.0, 0.17, gasto=0.10)
    G = cristal("rubi", cor("ff2a3c"), cor("ff1c30"), 0.60)
    C = materia("chapa", cor("5c0710"), 0.5, 0.13, verniz=1.0)
    L = materia("luz", cor("ffb0a0"), 0, 0.4, 3.2, cor("ff4a3a"))
    roda(0.62, 0.84, 14, 0.15, -0.07, M, larg=0.62)
    leque(6, (-0.36, -0.04), 74, -8, 1.32, 0.88, 0.25, -0.03, R, None, curva=0.22, outra=M, crista=0.08)
    sobe("espigao", [[(x, y, -0.03) for x, y in ((0, -1.32), (0.20, -0.80), (-0.20, -0.80))], [(x, y, 0.05) for x, y in ((0, -1.31), (0.19, -0.80), (-0.19, -0.80))], [(x, y, 0.13) for x, y in ((0, -1.18), (0.004, -0.8), (-0.004, -0.8))]], R, "espigao", 0.006)
    escudo([(0, 0.62), (0.30, 0.80), (0.72, 0.60), (0.70, 0.04), (0.50, -0.42), (0, -1.0)], O, C, L, veio=L, divisas=3)
    # Dois cornos em vez de coroa, e uma lâmina ao meio.
    for lado in (-1, 1):
        lamina((lado * 0.30, 0.62), math.radians(90 - lado * 16), 0.66, 0.20, 0.10, M, "coroa", curva=lado * 0.34, crista=0.09, bico=0.2)
        lamina((lado * 0.14, 0.70), math.radians(90 - lado * 6), 0.40, 0.15, 0.13, O, "coroa", curva=lado * 0.16, crista=0.07, bico=0.2)
    gema((0, 0.45), 0.20, 0.20, 0.24, G, "gema", 6, alto=0.18, roda_=math.pi / 6)
    aro((0, 0.45), 0.19, 0.19, 0.235, O, "gema", 0.045)
    visor(-0.03, 0.42, 0.17, 0.25, O, materia("vidro", cor("0d0304"), 0, 0.05, verniz=1.0), L, tomba=0.34)


def desafiante():
    O = materia("ouro", cor("ffd060"), 1.0, 0.15, gasto=0.08)
    A = materia("azul", cor("2f6cf0"), 1.0, 0.17, gasto=0.08)
    G = cristal("safira", cor("2a8cff"), cor("2a8cff"), 0.60)
    C = materia("chapa", cor("0b2a86"), 0.5, 0.12, verniz=1.0)
    L = materia("luz", cor("c4f0ff"), 0, 0.4, 3.4, cor("46c8ff"))
    espigas((0, -0.02), 0.86, 20, 0.42, 0.16, -0.12, O, "raios", math.pi / 2, math.pi / 2 + math.tau, 0.62)
    roda(0.64, 0.86, 24, 0.09, -0.07, A)
    leque(6, (-0.36, -0.02), 74, -10, 1.34, 0.88, 0.25, -0.03, O, L, outra=A, crista=0.07, curva=0.14)
    gema((0, -1.10), 0.14, 0.24, 0.04, G, "espigao", 6)
    escudo([(0, 0.76), (0.34, 0.80), (0.76, 0.48), (0.70, -0.06), (0.44, -0.54), (0, -1.0)], O, C, L, veio=L, divisas=3)
    coroa(0.82, 0.46, 0.42, 5, 0.14, O, G)
    gema((0, 0.46), 0.21, 0.19, 0.24, G, "gema", 8, alto=0.18)
    aro((0, 0.46), 0.205, 0.185, 0.235, O, "gema", 0.05)
    visor(-0.01, 0.43, 0.17, 0.25, O, materia("vidro", cor("030712"), 0, 0.05, verniz=1.0), L, tomba=0.26)


def soberano():
    O = materia("ouro", cor("ffd878"), 1.0, 0.13, gasto=0.06)
    W = materia("porcelana", cor("f7f4ec"), 0.0, 0.16, verniz=1.0)
    G = cristal("sol", cor("fff2c0"), cor("ffd98a"), 0.75)
    P = cristal("prisma", cor("9ae8ff"), cor("8ad8ff"), 0.55)
    C = materia("chapa", cor("fff6e2"), 0.25, 0.14, verniz=1.0)
    L = materia("luz", cor("fff4cc"), 0, 0.4, 3.0, cor("ffc94a"))
    espigas((0, 0.0), 0.88, 24, 0.50, 0.17, -0.14, O, "raios", math.pi / 2, math.pi / 2 + math.tau, 0.55, 0.06)
    aro((0, 0.0), 0.88, 0.88, -0.10, W, "raios", 0.075, 72, 0.05)
    roda(0.62, 0.80, 28, 0.08, -0.06, O)
    leque(7, (-0.36, -0.02), 76, -14, 1.40, 0.90, 0.25, -0.03, W, L, outra=O, crista=0.08, curva=0.14)
    gema((0, -1.14), 0.15, 0.27, 0.04, P, "espigao", 6)
    escudo([(0, 0.78), (0.36, 0.82), (0.78, 0.46), (0.74, -0.06), (0.46, -0.56), (0, -1.04)], O, C, L, veio=L, divisas=3)
    coroa(0.84, 0.50, 0.50, 7, 0.14, O, P)
    gema((0, 0.47), 0.23, 0.21, 0.24, G, "gema", 10, alto=0.20)
    aro((0, 0.47), 0.225, 0.205, 0.235, O, "gema", 0.055)
    visor(-0.01, 0.44, 0.17, 0.25, O, materia("vidro", cor("0c0903"), 0, 0.05, verniz=1.0), L, tomba=0.26)


ESCALOES = "ferro bronze prata ouro platina esmeralda diamante mestre grao_mestre desafiante soberano".split()


# ------------------------------------------------------------------------------------------------- o estúdio
def estudio():
    c = bpy.context.scene
    c.render.engine = "CYCLES"
    c.cycles.samples = 28
    c.cycles.use_denoising = True
    c.cycles.max_bounces = 5
    c.render.threads_mode, c.render.threads = "FIXED", 4
    c.render.resolution_x = c.render.resolution_y = LADO
    c.render.film_transparent = True
    c.render.image_settings.file_format, c.render.image_settings.color_mode = "PNG", "RGBA"
    c.view_settings.view_transform, c.view_settings.look, c.view_settings.exposure = "Standard", "None", 0.0
    cam = bpy.data.objects.new("cam", bpy.data.cameras.new("cam"))
    cam.data.type, cam.data.ortho_scale = "ORTHO", CAMPO
    cam.location = (0, 0, 9)
    c.collection.objects.link(cam)
    c.camera = cam
    w = bpy.data.worlds.new("estudio")
    c.world = w
    w.use_nodes = True
    n, l = w.node_tree.nodes, w.node_tree.links
    fundo = n["Background"]
    co, sep, rampa = n.new("ShaderNodeTexCoord"), n.new("ShaderNodeSeparateXYZ"), n.new("ShaderNodeValToRGB")
    conta = n.new("ShaderNodeMapRange")
    conta.inputs["From Min"].default_value, conta.inputs["From Max"].default_value = -1, 1
    l.new(co.outputs["Generated"], sep.inputs[0])
    l.new(sep.outputs["Y"], conta.inputs["Value"])
    l.new(conta.outputs["Result"], rampa.inputs["Fac"])
    l.new(rampa.outputs["Color"], fundo.inputs["Color"])
    e = rampa.color_ramp.elements
    e[0].position, e[0].color = 0.0, (0.035, 0.030, 0.045, 1)
    e[1].position, e[1].color = 1.0, (0.95, 1.0, 1.10, 1)
    for p, k in ((0.42, (0.10, 0.10, 0.13, 1)), (0.56, (0.34, 0.36, 0.42, 1))):
        x = e.new(p)
        x.color = k
    fundo.inputs["Strength"].default_value = 0.75
    # As caixas de luz que se veem refletidas no metal: a grande em cima à esquerda, uma tira à direita, um fio por baixo.
    for nome, p, tam, f, k in (("chave", (-4.2, 5.0, 5.2), (4.2, 2.6), 9.0, (1.0, 0.97, 0.92)), ("tira", (6.0, 1.2, 3.2), (0.9, 5.0), 9.0, (0.86, 0.93, 1.0)),
                               ("baixo", (0.6, -6.0, 3.0), (5.0, 0.7), 4.5, (1.0, 0.86, 0.74)), ("testa", (1.6, 3.2, 8.0), (1.6, 0.5), 7.0, (1, 1, 1))):
        bpy.ops.mesh.primitive_plane_add(size=1, location=p)
        o = bpy.context.object
        o.name = "luz_" + nome
        o.scale = (*tam, 1)
        o.rotation_euler = (Vector((0, 0, 0.1)) - Vector(p)).to_track_quat("Z", "Y").to_euler()
        m = bpy.data.materials.new(nome)
        m.use_nodes = True
        m.node_tree.nodes.clear()
        em, sai = m.node_tree.nodes.new("ShaderNodeEmission"), m.node_tree.nodes.new("ShaderNodeOutputMaterial")
        em.inputs["Color"].default_value, em.inputs["Strength"].default_value = (*k, 1), f
        m.node_tree.links.new(em.outputs[0], sai.inputs[0])
        o.data.materials.append(m)
        o.visible_camera = False


    # Uma face virada para a câmara só reflete o que está atrás dela: um cartão com faixas claras e escuras, enviesadas, é o que faz
    # o metal liso parecer metal polido.
    bpy.ops.mesh.primitive_plane_add(size=16, location=(0, 0, 14))
    o = bpy.context.object
    o.name = "luz_faixas"
    o.rotation_euler = (math.pi, 0, 0)
    m = bpy.data.materials.new("faixas")
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    n.clear()
    geo, mapa, onda, rampa = n.new("ShaderNodeNewGeometry"), n.new("ShaderNodeMapping"), n.new("ShaderNodeTexWave"), n.new("ShaderNodeValToRGB")
    mapa.inputs["Rotation"].default_value = (0, 0, math.radians(58))
    onda.inputs["Scale"].default_value, onda.inputs["Distortion"].default_value, onda.inputs["Detail"].default_value = 0.23, 1.6, 1.0
    onda.inputs["Phase Offset"].default_value = 0.9
    e = rampa.color_ramp.elements
    e[0].position, e[0].color = 0.12, (0.15, 0.155, 0.20, 1)
    e[1].position, e[1].color = 0.93, (2.6, 2.52, 2.40, 1)
    meio = e.new(0.62)
    meio.color = (0.95, 0.96, 1.02, 1)
    em, sai = n.new("ShaderNodeEmission"), n.new("ShaderNodeOutputMaterial")
    em.inputs["Strength"].default_value = 1.0
    l.new(geo.outputs["Position"], mapa.inputs["Vector"])
    l.new(mapa.outputs["Vector"], onda.inputs["Vector"])
    l.new(onda.outputs["Fac"], rampa.inputs["Fac"])
    l.new(rampa.outputs["Color"], em.inputs["Color"])
    l.new(em.outputs[0], sai.inputs[0])
    o.data.materials.append(m)
    o.visible_camera = False
    if os.environ.get("RAPIDO"):
        c.render.resolution_x = c.render.resolution_y = LADO // 2
        c.cycles.samples = 10


def main():
    pasta = Path(sys.argv[1])
    for nome in sys.argv[2:] or ESCALOES:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        PECAS.clear()
        estudio()
        globals()[nome]()
        (pasta / nome).mkdir(parents=True, exist_ok=True)
        casas = []
        for o in PECAS:
            if o["casa"] not in casas:
                casas.append(o["casa"])
        fila = [c for o in ORDEM for c in ([p for p in casas if p.startswith("pena")] if o == "penas" else [o]) if c in casas]
        for k, casa in enumerate(fila):
            acima = fila[k + 1:]
            for o in PECAS:
                eu = o["casa"] == casa
                o.hide_render = not (eu or o["casa"] in acima)
                o.visible_camera = eu
                o.visible_glossy = eu
                o.visible_diffuse = eu
            bpy.context.scene.render.filepath = str(pasta / nome / f"{k:02d}_{casa}.png")
            bpy.ops.render.render(write_still=True)
        print("EMBLEMA", nome, len(fila), flush=True)


if __name__ == "__main__":
    main()
