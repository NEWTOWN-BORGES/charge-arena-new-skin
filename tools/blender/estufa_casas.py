"""As casas da ESTUFA VIVA (tools/blender/estufa_viva.py), por fora e por dentro: SEMENTES, MÁQUINAS, FERRAMENTAS, VIVEIRO, o
aviário e a casa das borboletas. Todas têm dois ou três sítios por onde se entra, e as quatro primeiras um desnível com degraus."""
import math

import bmesh
import bpy
from mathutils import Matrix, Vector
import arena_base as A
import cenario_kit as K
import estufa_pecas as E
import estufa_planta as P
import fps_doca as D
from cenario_kit import ball, box, cyl, lamp, lathe, mat, place, prism, sheet, torus, tube
from cenarios import ripa, vaso

PI, TAU = math.pi, math.tau
V = M = None
R = K.RNG


def quad(pts, m, pri=1.0, para=None):
    """Uma chapa de uma só face; `para` = para onde essa face olha (do outro lado não se vê)."""
    bm = bmesh.new()
    bm.faces.new([bm.verts.new(p) for p in pts])
    ob = K.from_bm(bm, m, "fixo", pri, 0.0, None, None)
    ob.data["folha"] = False
    if para is not None and ob.data.polygons[0].normal.dot(Vector(para)) < 0:
        ob.data.flip_normals()
    return ob


def vidrinho(pts):
    """Um vidro das casas: no jogo é transparente (vai com o palácio, para shaders/tactic_vidrinho.gdshader); aqui só faz sombra."""
    quad(pts, M.vidro, 0.1)
    K.PARTS[-1][1] = "vidrinho"
    V.VIDRINHOS.append([Vector(p) for p in pts])


def placa(pts, esp, m, pri=1.0):
    """Uma chapa com espessura (para dentro da normal)."""
    bm = bmesh.new()
    f = bm.faces.new([bm.verts.new(p) for p in pts])
    bm.normal_update()
    g = bmesh.ops.extrude_face_region(bm, geom=[f])
    n = f.normal.copy()
    bmesh.ops.translate(bm, vec=-n * esp, verts=[v for v in g["geom"] if isinstance(v, bmesh.types.BMVert)])
    return K.from_bm(bm, m, "fixo", pri, 0.0, None, None)


def escada_x(x0, x1, y0, y1, z0, z1, m, nariz):
    """Degraus ao longo de x."""
    V.degraus("x", x0, x1, y0, y1, z0, z1, m, nariz, 0.17)
    for y, para in ((y0, -1), (y1, 1)):              # os lados da escada
        lo = min(z0, z1)
        pts = [(x0, y, lo), (x1, y, lo), (x1, y, z1), (x0, y, z0)] if z0 > lo and z1 > lo else [(x0, y, lo), (x1, y, lo), (x0, y, z0)] if z0 > z1 else [(x0, y, lo), (x1, y, lo), (x1, y, z1)]
        ob = quad(pts, M.muro)
        if ob.data.polygons[0].normal.y * para < 0:
            ob.data.flip_normals()
    V.rampa_x(x0, x1, y0, y1, z0, z1)


def vao(eixo, fixo, a, b, z0, z1, esp, fora, porta=True):
    """O aro branco de uma porta ou janela."""
    w = 0.16
    def cx(p, q, u, v, m=M.branco, e=0.10):
        c, s = ((p + q) / 2, (u + v) / 2), (abs(q - p), abs(v - u))
        if eixo == "x":
            box((s[0], esp + e, s[1]), (c[0], fixo, c[1]), m, bevel=0)
        else:
            box((esp + e, s[0], s[1]), (fixo, c[0], c[1]), m, bevel=0)
    cx(a - w, a + 0.03, z0, z1 - 0.03)
    cx(b - 0.03, b + w, z0, z1 - 0.03)
    cx(a - w - 0.06, b + w + 0.06, z1 - 0.03, z1 + w + 0.04, M.branco, 0.14)
    if not porta:
        cx(a - w - 0.10, b + w + 0.10, z0 - 0.12, z0, M.mel, 0.26)
        cx((a + b) / 2 - 0.025, (a + b) / 2 + 0.025, z0, z1 - 0.03, M.branco, -0.16)
        cx(a + 0.03, b - 0.03, (z0 + z1) / 2 - 0.02, (z0 + z1) / 2 + 0.02, M.branco, -0.18)


def paredes(nome, zt, m, som, ripas=None, base=0.55, z_porta=2.6, pedra=None):
    """As quatro paredes de uma casa, com os vãos da planta."""
    c = P.CASAS[nome]
    x0, x1, y0, y1 = c["r"]
    zo, ze = c["z"]
    e = 0.30
    lados = {"o": ("y", x0 + e / 2, y0, y1, zo, -1), "e": ("y", x1 - e / 2, y0, y1, ze, 1), "s": ("x", y0 + e / 2, x0, x1, None, -1), "n": ("x", y1 - e / 2, x0, x1, None, 1)}
    chao = min(zo, ze) - 0.4
    for lado, (eixo, fixo, a, b, z, fora) in lados.items():
        buracos = []
        for l, p, q in c["portas"]:
            if l == lado:
                zz = z if z is not None else (zo if (p + q) / 2 < (c["degraus"][0] + c["degraus"][1]) / 2 else ze)
                buracos.append((p, q, zz, zz + z_porta))
                vao(eixo, fixo, p, q, zz, zz + z_porta, e, fora)
                lx, ly = (fixo + fora * 0.45, (p + q) / 2) if eixo == "y" else ((p + q) / 2, fixo + fora * 0.45)
                d = {"o": (-1, 0), "e": (1, 0), "s": (0, -1), "n": (0, 1)}[lado]
                V.LETREIROS.append([nome, [lx, ly, zz + z_porta + 0.52], math.atan2(d[0], -d[1])])
                box((2.5, 0.09, 0.52), (lx - d[0] * 0.22, ly - d[1] * 0.22, zz + z_porta + 0.52), M.azul if m is not M.parede_azul else M.mel, rot=(0, 0, math.atan2(d[0], -d[1])), bevel=0.02, seg=1)
                box((2.62, 0.06, 0.64), (lx - d[0] * 0.27, ly - d[1] * 0.27, zz + z_porta + 0.52), M.branco, rot=(0, 0, math.atan2(d[0], -d[1])), bevel=0.02, seg=1)
        for l, p, q in c["janelas"]:
            if l == lado:
                buracos.append((p, q, z + 1.1, z + 2.35))
                vao(eixo, fixo, p, q, z + 1.1, z + 2.35, e, fora, False)
        D.parede(a, b, fixo, eixo, zt, buracos, e, m, som, ripas, fora, chao)
        # O soco de pedra, por fora e por dentro.
        if pedra:
            for s in (-1, 1):
                pos = fixo + s * (e / 2 + 0.03)
                zz = (z if z is not None else None)
                cortes = sorted([p for l, p, q in c["portas"] if l == lado] + [q for l, p, q in c["portas"] if l == lado])
                pts = [a] + cortes + [b]
                for p, q in zip(pts[::2], pts[1::2]):
                    if zz is None:
                        meio = c["degraus"][0 if zo > ze else 1]
                        segs = [(p, min(q, meio), zo), (max(p, meio), q, ze)] if p < meio < q else [(p, q, zo if (p + q) / 2 < meio else ze)]
                    else:
                        segs = [(p, q, zz)]
                    for u, v, h in segs:
                        if v - u > 0.05:
                            size, at = ((v - u, 0.10, base), ((u + v) / 2, pos, h + base / 2)) if eixo == "x" else ((0.10, v - u, base), (pos, (u + v) / 2, h + base / 2))
                            box(size, at, pedra, bevel=0, pri=0.8)
    for x in (x0, x1):
        for y in (y0, y1):
            box((0.36, 0.36, zt - chao), (x + (0.12 if x == x0 else -0.12), y + (0.12 if y == y0 else -0.12), (zt + chao) / 2), M.branco, bevel=0.02, seg=1)
    return x0, x1, y0, y1, zo, ze


def soalhos(nome, m_cima, m_baixo, guarda="grade"):
    c = P.CASAS[nome]
    x0, x1, y0, y1 = c["r"]
    zo, ze = c["z"]
    a, b, p, q = c["degraus"]
    edge = a if zo > ze else b                   # onde acaba o piso de cima
    for u, v, z, m in ((x0, edge, zo, m_cima if zo > ze else m_baixo), (edge, x1, ze, m_cima if ze > zo else m_baixo)):
        quad([(u, y0, z), (v, y0, z), (v, y1, z), (u, y1, z)], m, 1.1)
        V.solido(((u + v) / 2, (y0 + y1) / 2, z / 2 - 1.2), (v - u, y1 - y0, z + 2.4), "w")
    hi, lo = max(zo, ze), min(zo, ze)
    s = 1 if zo > ze else -1
    # A parede do desnível e a guarda.
    box((0.12, y1 - y0, hi - lo), (edge - s * 0.02, (y0 + y1) / 2, (hi + lo) / 2), M.muro, bevel=0)
    box((0.22, y1 - y0, 0.09), (edge, (y0 + y1) / 2, hi - 0.03), M.mel_y, bevel=0.01, seg=1)
    escada_x(a, b, p, q, zo, ze, M.mel_y, M.branco)
    for u, v in ((y0 + 0.3, p), (q, y1 - 0.3)):
        if v - u > 0.7:
            V.fila("grade", (edge - s * 0.08, u), (edge - s * 0.08, v), 2.0, (s, 0), hi, True)
    for y in (p, q):
        box((b - a + 0.1, 0.10, 0.12), ((a + b) / 2, y, (hi + lo) / 2 + 0.02), M.branco, rot=(0, math.atan2(zo - ze, b - a), 0), bevel=0)


def telhado(x0, x1, y0, y1, ze, zc, eixo, m, vidro, vigas=True, beiral=0.4):
    """Duas águas com a cumeeira ao longo de `eixo`, uma faixa de vidro no alto e as vigas à vista."""
    def pt(u, v, z):                             # u ao longo da cumeeira, v ao través
        return (u, v, z) if eixo == "x" else (v, u, z)
    a, b, c0, c1 = (x0, x1, y0, y1) if eixo == "x" else (y0, y1, x0, x1)
    mid = (c0 + c1) / 2
    for s, c in ((-1, c0), (1, c1)):
        k = beiral / abs(mid - c)
        lo, zl = c + s * beiral, ze - (zc - ze) * k
        t = 0.52                                 # onde começa o vidro
        v1, z1 = lo + (mid - lo) * t, zl + (zc - zl) * t
        ring = [pt(a - 0.35, lo, zl), pt(b + 0.35, lo, zl), pt(b + 0.35, v1, z1), pt(a - 0.35, v1, z1)]
        for off, olha in ((0.0, -1), (0.10, 1)):      # o forro, que se vê de dentro, e as telhas, que se veem de cima
            quad([(p[0], p[1], p[2] + off) for p in ring], m, 0.6, (0, 0, olha))
        n = max(2, round((b - a + 0.7) / 1.25))
        for i in range(n):
            u0, u1 = a - 0.35 + (b - a + 0.7) * i / n, a - 0.35 + (b - a + 0.7) * (i + 1) / n
            vidrinho([pt(u0 + 0.04, v1, z1 + 0.05), pt(u1 - 0.04, v1, z1 + 0.05), pt(u1 - 0.04, mid, zc + 0.05), pt(u0 + 0.04, mid, zc + 0.05)])
            ripa(pt(u0, v1, z1 + 0.05), pt(u0, mid, zc + 0.05), 0.07, 0.09, M.branco, pri=0.5)
        ripa(pt(a - 0.35, v1, z1 + 0.05), pt(b + 0.35, v1, z1 + 0.05), 0.12, 0.10, M.branco, pri=0.6)
        ripa(pt(a - 0.38, lo, zl + 0.05), pt(b + 0.38, lo, zl + 0.05), 0.10, 0.20, M.branco, pri=0.7)
        for e in (a - 0.36, b + 0.36):
            ripa(pt(e, lo, zl + 0.05), pt(e, mid, zc + 0.05), 0.10, 0.22, M.branco, pri=0.8)
    ripa(pt(a - 0.4, mid, zc + 0.10), pt(b + 0.4, mid, zc + 0.10), 0.20, 0.16, M.branco, pri=0.6)
    for e, s in ((a + 0.15, -1), (b - 0.15, 1)):
        placa([pt(e, c0, ze), pt(e, c1, ze), pt(e, mid, zc)], 0.02, m, 0.8)
        # O óculo da empena: o leque da arena.
        r = min(0.75, (zc - ze) * 0.36)
        z = ze + (zc - ze) * 0.30
        for ss in (-1, 1):
            q = e + ss * 0.06
            disc = [pt(q, mid + r * math.cos(PI * k / 10), z + r * math.sin(PI * k / 10)) for k in range(11)]
            quad(disc, vidro, 0.8, pt(ss, 0, 0))
            tube([pt(q, mid + r * math.cos(PI * k / 10), z + r * math.sin(PI * k / 10)) for k in range(11)] + [pt(q, mid + r, z)], 0.045, M.branco, seg=6, steps=1)
            for k in range(1, 5):
                a_ = PI * k / 5
                tube([pt(q, mid, z), pt(q, mid + r * math.cos(a_), z + r * math.sin(a_))], 0.022, M.branco, seg=5, steps=1)
    if vigas:
        n = max(1, round((b - a) / 3.6))
        for i in range(1, n):
            u = a + (b - a) * i / n
            ripa(pt(u, c0 + 0.1, ze - 0.05), pt(u, c1 - 0.1, ze - 0.05), 0.16, 0.20, M.mel, pri=0.6)
            ripa(pt(u, mid, ze), pt(u, mid, zc - 0.1), 0.13, 0.13, M.mel, pri=0.6)
            for s, c in ((-1, c0), (1, c1)):
                ripa(pt(u, mid, ze + 0.15), pt(u, (mid + c) / 2, (ze + zc) / 2 - 0.12), 0.10, 0.10, M.mel, pri=0.6)
    V.solido(((x0 + x1) / 2, (y0 + y1) / 2, zc + 0.3), (x1 - x0, y1 - y0, 0.5), "w")


def claraboia(x, y, z, w, d, forca):
    """A luz do dia por baixo de um telhado de vidro (o vidro é opaco para o Cycles)."""
    l = bpy.data.lights.new("claraboia", "AREA")
    l.shape, l.size, l.size_y = "RECTANGLE", w, d
    l.energy, l.color = forca, K.rgb("#f6fff2")
    o = bpy.data.objects.new("claraboia", l)
    o.location = (x, y, z)
    o.visible_camera = False
    bpy.context.scene.collection.objects.link(o)


def pendente(x, y, zt, z, forca=150):
    """Um candeeiro pendurado, com a sua luz."""
    tube([(x, y, z + 0.3), (x, y, zt)], 0.014, M.latao, seg=5, steps=1)
    lathe([(0.05, 0.36), (0.13, 0.30), (0.34, 0.10), (0.36, 0.05), (0.10, 0.26)], (x, y, z), M.azul, 18)
    ball(0.13, (x, y, z + 0.06), M.luz, seg=12)
    lamp((x, y, z - 0.18), "#ffe2ae", forca, 0.3)


def prateleira(x0, x1, y, z0, zs, fundo, para, coisas):
    """Uma estante encostada a uma parede ao longo de x; para = -1 virada a sul, 1 virada a norte."""
    yc = y + para * fundo / 2
    for x in (x0, x1):
        box((0.06, fundo, zs[-1] + 0.35), (x, yc, z0 + (zs[-1] + 0.35) / 2), M.branco, bevel=0)
    box((x1 - x0, 0.03, zs[-1] + 0.3), ((x0 + x1) / 2, y + para * 0.02, z0 + (zs[-1] + 0.3) / 2), M.mel, bevel=0)
    for z in zs:
        box((x1 - x0, fundo, 0.05), ((x0 + x1) / 2, yc, z0 + z), M.mel, bevel=0)
        n = int((x1 - x0) / 0.36)
        for k in range(n):
            coisas(x0 + (k + 0.5) * (x1 - x0) / n, yc + R.uniform(-0.05, 0.05), z0 + z + 0.025, k + int(z * 10))
    V.solido(((x0 + x1) / 2, yc, z0 + zs[-1] / 2 + 0.2), (x1 - x0, fundo, zs[-1] + 0.4), "w")


def frasco(x, y, z, k):
    r = 0.075 + 0.02 * (k % 2)
    lathe([(0.0, 0.0), (r, 0.0), (r, 0.17), (r * 0.75, 0.20), (r * 0.75, 0.22), (0.0, 0.22)], (x, y, z), M.vidro if k % 3 else M.azul, 10)
    cyl(r * 0.8, 0.04, (x, y, z + 0.235), M.latao, seg=10, bevel=0)
    if k % 3:
        cyl(r * 0.92, 0.10, (x, y, z + 0.055), (M.petalas[k % 4], M.miolo, M.terra, M.sebe[1])[k % 4], seg=10, bevel=0)


def vasinho(x, y, z, k):
    E.vasinho((x, y, z), 0.12, 0.17, M.barro if k % 3 else M.azul, M.terra, 9)
    if k % 4 != 1:
        E.coroa((x, y, z + 0.14), 7, 7, lambda yaw, q: E.folha((x, y, z + 0.14), yaw, 0.22, 0.09, M.roseta[k % 3], rise=1.2, droop=0.8, nv=2, tip=0.8))


def sacos(x, y, z, turn=0.0, n=5):
    at = place((x, y, z), (0, 0, turn))
    for k, (a, b, c, t) in enumerate(((-0.42, 0, 0.17, 0.1), (0.42, 0.05, 0.17, -0.1), (0.0, 0.1, 0.48, 0.0), (0.05, -0.55, 0.17, 1.5), (-0.2, -0.45, 0.46, 0.4))[:n]):
        bm = bmesh.new()
        bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=7, radius=1.0)
        for v in bm.verts:
            c0 = v.co
            v.co = Vector((math.copysign(abs(c0.x) ** 0.7, c0.x) * 0.44, math.copysign(abs(c0.y) ** 0.75, c0.y) * 0.29, c0.z * 0.18))
        K.from_bm(bm, M.saco, "fixo", 1.0, 0.0, at @ place((a, b, c), (0, 0, t)))
    V.solido((x, y, z + 0.33), (1.7, 1.15, 0.66), "w", turn)


def barril(x, y, z):
    lathe([(0.0, 0.0), (0.30, 0.0), (0.37, 0.25), (0.39, 0.45), (0.37, 0.65), (0.30, 0.90), (0.27, 0.90), (0.27, 0.86), (0.0, 0.86)], (x, y, z), M.mel_z, 18)
    for h, r in ((0.12, 0.345), (0.34, 0.392), (0.56, 0.392), (0.78, 0.345)):
        torus(r, 0.018, (x, y, z + h), M.ferro, seg=18, side=4)
    V.solido((x, y, z + 0.45), (0.68, 0.68, 0.9), "w")


# ------------------------------------------------------------------------------------------------
def sementes():
    """A casa das sementes: o armário das mil gavetas, o balcão com a balança, sacos e frascos."""
    zt, zc = 5.0, 7.3
    tijol, tabua = M.tijoleira, M.tabua
    x0, x1, y0, y1, zo, ze = paredes("sementes", zt, M.parede_mel, "w", None, 0.5, 2.6, M.pedra)
    soalhos("sementes", tabua, tijol)
    telhado(x0, x1, y0, y1, zt, zc, "x", M.parede_mel, M.vidro)
    # O armário das gavetas.
    a, b, y = -29.6, -23.0, y1 - 0.30
    w, h, d = b - a, 2.6, 0.55
    box((w, d, h), ((a + b) / 2, y - d / 2, h / 2), M.mel, bevel=0.02, seg=1)
    box((w + 0.12, d + 0.12, 0.10), ((a + b) / 2, y - d / 2, h + 0.05), M.branco, bevel=0.02, seg=1)
    nx, nz = 14, 7
    for i in range(nx):
        for j in range(nz):
            cx, cz = a + (i + 0.5) * w / nx, 0.22 + (j + 0.5) * (h - 0.32) / nz
            box((w / nx - 0.05, 0.04, (h - 0.32) / nz - 0.05), (cx, y - d - 0.005, cz), (M.azul if (i + j) % 5 == 0 else M.mel), bevel=0)
            ball(0.022, (cx, y - d - 0.045, cz - 0.03), M.latao, seg=6)
            box((0.14, 0.012, 0.07), (cx, y - d - 0.03, cz + 0.06), M.branco, bevel=0)
    V.solido(((a + b) / 2, y - d / 2, h / 2), (w, d, h), "w")
    for k in range(16):
        frasco(a + 0.25 + k * (w - 0.5) / 15, y - 0.28, h + 0.10, k)
    # O balcão, com a balança de latão.
    bx, by = -25.4, -16.2
    box((2.6, 0.85, 1.0), (bx, by, 0.5), M.azul, bevel=0.02, seg=1)
    box((2.8, 1.02, 0.08), (bx, by, 1.05), M.mel, bevel=0.02, seg=1, pri=1.3)
    for k in range(4):
        for s in (-1, 1):
            box((0.50, 0.03, 0.66), (bx - 0.96 + 0.64 * k, by + s * 0.435, 0.52), M.branco, bevel=0.01, seg=1)
    V.solido((bx, by, 0.54), (2.7, 0.95, 1.08), "w")
    lathe([(0.0, 0.0), (0.16, 0.0), (0.14, 0.05), (0.03, 0.09), (0.025, 0.5), (0.0, 0.52)], (bx - 0.7, by, 1.09), M.latao, 14)
    tube([(bx - 1.05, by, 1.57), (bx - 0.35, by, 1.52)], 0.018, M.latao, seg=6, steps=1)
    for s, z in ((-0.35, 1.30), (0.35, 1.25)):
        lathe([(0.0, -0.05), (0.12, -0.02), (0.15, 0.02)], (bx - 0.7 + s, by, z), M.latao, 14)
        for q in range(3):
            t = TAU * q / 3
            tube([(bx - 0.7 + s + 0.14 * math.cos(t), by + 0.14 * math.sin(t), z + 0.02), (bx - 0.7 + s, by, z + 0.28)], 0.005, M.latao, seg=4, steps=1)
    for k in range(4):
        frasco(bx + 0.1 + k * 0.28, by + 0.18, 1.09, k + 1)
        vaso((bx + 0.15 + k * 0.30, by - 0.22, 1.09), 0.09, 0.05, M.barro, (M.petalas[k], M.miolo)[k % 2])
    sacos(-23.4, -18.9, 0.0, 0.2)
    sacos(-29.3, -18.8, 0.0, 1.3, 4)
    barril(-28.2, -18.9, 0.0)
    # Em cima: estantes dos dois lados e a mesa de envasar.
    prateleira(-36.2, -31.2, y1 - 0.30, zo, (0.15, 0.75, 1.35, 1.95), 0.42, -1, lambda x, y, z, k: frasco(x, y, z, k) if (k // 7) % 2 else vasinho(x, y, z, k))
    prateleira(-36.2, -32.6, y0 + 0.30, zo, (0.15, 0.80, 1.45), 0.42, 1, vasinho)
    barril(-31.4, -19.0, zo)
    for k in range(11):
        x = -35.6 + k * 1.2
        yy = -14.0 + 1.6 * math.sin(k * 1.9)
        for q in range(9):
            t = TAU * q / 9
            ripa((x, yy, zt - 0.02), (x + 0.16 * math.cos(t), yy + 0.16 * math.sin(t), zt - 0.62), 0.05, 0.02, (M.petalas[k % 4], M.sebe[1], M.saco)[q % 3])
    claraboia(-29.5, -14.0, zt + 0.7, 12.0, 4.0, 880)
    pendente(-25.6, -13.4, zc - 0.5, 3.1)
    pendente(-33.8, -13.8, zc - 0.5, 4.3)


def maquinas():
    """A casa das máquinas: a cave das caldeiras de cobre, as rodas dentadas a girar, canos, válvulas e a fornalha."""
    zt, zc = 4.4, 6.8
    laje, tijol = M.chapa, M.tijolo
    x0, x1, y0, y1, zo, ze = paredes("maquinas", zt, M.muro, "b", None, 0.5, 2.6, None)
    soalhos("maquinas", laje, tijol)
    telhado(x0, x1, y0, y1, zt, zc, "x", M.cobre, M.vidro)
    # As duas caldeiras deitadas, com a porta da fornalha.
    for k, (cy, L) in enumerate(((-9.55, 5.2),)):
        cx, r, z = 33.4, 1.05, ze + 1.42
        prof = [(0.0, -L / 2 - 0.42), (r * 0.55, -L / 2 - 0.34), (r * 0.92, -L / 2 - 0.12), (r, -L / 2 + 0.10), (r, L / 2 - 0.10), (r * 0.92, L / 2 + 0.12), (r * 0.55, L / 2 + 0.34), (0.0, L / 2 + 0.42)]
        lathe(prof, (cx, cy, z), M.cobre, 30, rot=(0, PI / 2, 0), pri=1.2)
        for q in (-1.9, -0.65, 0.65, 1.9):
            torus(r + 0.02, 0.05, (cx + q, cy, z), M.latao, rot=(0, PI / 2, 0), seg=30, side=6)
        for q in (-1.6, 1.6):
            box((0.7, 1.7, 0.75), (cx + q, cy, ze + 0.36), M.pedra, bevel=0.03, seg=1)
        V.solido((cx, cy, ze + 1.25), (L + 0.6, 2.1, 2.5), "m")
        # O relógio e a válvula de cima.
        for q in (-0.9, 0.9):
            cyl(0.21, 0.10, (cx + q, cy - r * 0.80, z + r * 0.72), M.branco, rot=(PI / 2 - 0.7, 0, 0), seg=18)
            torus(0.21, 0.028, (cx + q, cy - r * 0.84, z + r * 0.76), M.latao, rot=(PI / 2 - 0.7, 0, 0), seg=18, side=5)
        tube([(cx + 1.6, cy, z + r), (cx + 1.6, cy, 3.4), (cx + 1.6, cy, zt + 3.4)], 0.24, M.cobre, seg=12, steps=1)
        tube([(cx - 1.9, cy, z + r), (cx - 1.9, cy, 2.6), (24.0, cy, 2.6), (22.9, cy, 2.6), (22.9, cy, 0.4)], 0.11, M.cobre, seg=9, steps=1)
    fx = 30.55
    lathe([(0.0, 0.0), (0.42, 0.0), (0.46, 0.05), (0.44, 0.10), (0.0, 0.10)], (fx - 0.02, -9.55, ze + 1.36), M.escuro, 18, rot=(0, -PI / 2, 0))
    cyl(0.30, 0.04, (fx - 0.12, -9.55, ze + 1.36), mat("brasa", "#ff9a3a", "#ff5a1a", emit=2.2, tint=0), rot=(0, PI / 2, 0), seg=16, bevel=0)
    for q in range(-2, 3):
        box((0.05, 0.04, 0.62), (fx - 0.16, -9.55 + q * 0.13, ze + 1.36), M.escuro, bevel=0)
    lamp((fx - 0.7, -9.7, ze + 1.3), "#ff8a3a", 90, 0.3)
    # A máquina das rodas, contra a parede do sul: as rodas giram no jogo (peças roda_a e roda_b).
    box((5.4, 0.9, 0.55), (33.0, y0 + 0.75, ze + 0.27), M.pedra, bevel=0.03, seg=1)
    box((4.9, 0.18, 2.9), (33.0, y0 + 0.40, ze + 1.95), M.azul, bevel=0.03, seg=1)
    for q in (-2.4, 0.0, 2.4):
        box((0.22, 0.34, 3.1), (33.0 + q, y0 + 0.50, ze + 2.0), M.branco, bevel=0.02, seg=1)
    V.solido((33.0, y0 + 0.75, ze + 1.7), (5.4, 0.95, 3.4), "m")
    for kind, x, z, s in (("roda_a", 31.75, ze + 1.55, 1.0), ("roda_b", 33.12, ze + 2.35, 1.0), ("roda_a", 34.35, ze + 1.45, 0.92), ("roda_b", 34.75, ze + 2.85, 0.85)):
        V.poe(kind, x, y0 + 0.72, z, 0.0, s, None, False)
    for x, z in ((31.75, 1.55), (33.12, 2.35), (34.35, 1.45), (34.75, 2.85)):
        cyl(0.07, 0.42, (x, y0 + 0.62, ze + z), M.latao, rot=(PI / 2, 0, 0), seg=10)
    # O bloco da bomba, no meio da cave, e o quadro das válvulas em cima.
    bx, by = 32.6, -14.3
    box((1.9, 1.1, 0.95), (bx, by, ze + 0.48), M.azul, bevel=0.04, seg=2)
    box((2.05, 1.25, 0.12), (bx, by, ze + 0.06), M.pedra, bevel=0.02, seg=1)
    lathe([(0.0, 0.0), (0.40, 0.0), (0.40, 0.10), (0.30, 0.16), (0.26, 0.42), (0.0, 0.46)], (bx - 0.4, by, ze + 0.95), M.cobre, 20)
    torus(0.24, 0.03, (bx - 0.4, by, ze + 1.52), M.latao, seg=18, side=6)
    tube([(bx - 0.4, by, ze + 1.38), (bx - 0.4, by, ze + 1.52)], 0.03, M.latao, seg=6, steps=1)
    tube([(bx + 0.55, by, ze + 0.9), (bx + 0.55, by, ze + 1.25), (bx + 1.3, by, ze + 1.25), (bx + 1.45, by, ze + 1.1), (bx + 1.45, by, ze + 0.02)], 0.10, M.cobre, seg=10, steps=3)
    V.solido((bx, by, ze + 0.62), (1.95, 1.15, 1.24), "m")
    for k in range(6):
        x = 22.8 + k * 0.62
        tube([(x, y1 - 0.42, zo + 0.2), (x, y1 - 0.42, 2.9 + 0.2 * (k % 2))], 0.055, M.cobre, seg=8, steps=1)
        zz = zo + (1.15 if k % 2 else 1.65)
        torus(0.17, 0.026, (x, y1 - 0.62, zz), (M.petalas[0] if k % 3 == 0 else M.azul), rot=(PI / 2, 0, 0), seg=16, side=5)
        for q in range(3):
            t = TAU * q / 3
            tube([(x, y1 - 0.62, zz), (x + 0.16 * math.cos(t), y1 - 0.62, zz + 0.16 * math.sin(t))], 0.014, M.latao, seg=4, steps=1)
        tube([(x, y1 - 0.62, zz), (x, y1 - 0.42, zz)], 0.022, M.latao, seg=6, steps=1)
    tube([(22.7, y1 - 0.42, 3.05), (26.2, y1 - 0.42, 3.05)], 0.08, M.cobre, seg=9, steps=1)
    V.solido((24.4, y1 - 0.45, 1.6), (3.9, 0.45, 3.2), "m")
    # A bancada da oficina e a lenha.
    box((2.4, 0.8, 0.10), (24.6, -16.9, 0.92), M.mel, bevel=0.02, seg=1, pri=1.2)
    box((2.2, 0.66, 0.86), (24.6, -16.9, 0.44), M.escuro, bevel=0.02, seg=1)
    for k in range(3):
        box((0.62, 0.03, 0.22), (23.86 + 0.74 * k, -16.55, 0.68), M.ferro, bevel=0.01, seg=1)
        ball(0.025, (23.86 + 0.74 * k, -16.52, 0.68), M.latao, seg=6)
    V.solido((24.6, -16.9, 0.48), (2.4, 0.8, 0.96), "w")
    K.gear(0.16, 9, 0.05, (24.2, -16.9, 1.0), M.latao, hole=0.05)
    K.gear(0.11, 8, 0.05, (24.5, -16.75, 1.0), M.cobre, hole=0.04)
    E.copia([], Matrix.Identity(4))
    for k in range(12):
        j, i = divmod(k, 5)
        cyl(0.11, 0.9, (29.0 + i * 0.23 - 0.1 * (j % 2), -18.9, zo * 0 + ze * 0 + 0.0 + (0.12 + 0.2 * j) + (ze if 29.0 > 27.4 else 0)), M.tronco, rot=(PI / 2, 0, 0), seg=9, bevel=0)
    V.solido((29.4, -18.9, ze + 0.32), (1.25, 0.9, 0.64), "w")
    barril(36.0, -12.0 + 1.6, ze) if False else None
    barril(36.1, -17.0, ze)
    claraboia(29.5, -14.0, zt + 0.7, 12.0, 4.0, 880)
    pendente(25.0, -13.2, zc - 0.5, 2.9)
    pendente(33.0, -13.4, zc - 0.5, 2.4, 200)


def ferramentas():
    """A casa das ferramentas: o painel com as alfaias, a bancada com o torno, vasos empilhados, mangueiras e o rolo da relva."""
    zt, zc = 4.3, 6.4
    tabua = M.tabua
    x0, x1, y0, y1, zo, ze = paredes("ferramentas", zt, M.parede_azul, "w", None, 0.45, 2.6, M.pedra)
    soalhos("ferramentas", tabua, tabua)
    telhado(x0, x1, y0, y1, zt, zc, "y", M.parede_mel, M.vidro)
    # O painel das alfaias (parede do norte, em baixo).
    a, b = x0 + 0.5, -19.3
    y = y1 - 0.34
    box((b - a, 0.05, 2.0), ((a + b) / 2, y, 1.75), M.mel, bevel=0.01, seg=1)
    for z in (2.55, 1.35):
        box((b - a, 0.07, 0.07), ((a + b) / 2, y - 0.05, z), M.branco, bevel=0)
    for k in range(9):
        x = a + 0.35 + k * (b - a - 0.7) / 8
        tube([(x, y - 0.12, 0.85), (x, y - 0.12, 2.35)], 0.022, M.mel_z, seg=6, steps=1)
        if k % 4 == 0:
            sheet(lambda u, v, x=x: (x + (u - 0.5) * 0.24 * (1 - 0.35 * v * v), y - 0.13 - 0.03 * math.sin(PI * u), 2.35 + 0.34 * v), 4, 3, M.ferro)
        elif k % 4 == 1:
            box((0.42, 0.04, 0.05), (x, y - 0.12, 2.37), M.ferro, bevel=0)
            for q in range(7):
                box((0.018, 0.12, 0.018), (x - 0.18 + 0.06 * q, y - 0.17, 2.36), M.ferro, bevel=0)
        elif k % 4 == 2:
            for q in range(4):
                tube([(x - 0.09 + 0.06 * q, y - 0.12, 2.36), (x - 0.10 + 0.066 * q, y - 0.12, 2.72)], 0.011, M.ferro, seg=5, steps=1)
            box((0.22, 0.03, 0.03), (x, y - 0.12, 2.36), M.ferro, bevel=0)
        else:
            box((0.22, 0.02, 0.18), (x + 0.04, y - 0.15, 2.38), M.ferro, rot=(0.6, 0, 0), bevel=0)
    # A bancada com o torno, no piso de cima.
    bx, by = -16.3, y1 - 0.75
    box((3.6, 0.85, 0.12), (bx, by, ze + 0.92), M.mel, bevel=0.02, seg=1, pri=1.3)
    for q in (-1.6, 1.6):
        box((0.14, 0.7, 0.86), (bx + q, by, ze + 0.43), M.branco, bevel=0.01, seg=1)
    box((3.1, 0.6, 0.06), (bx, by, ze + 0.25), M.mel, bevel=0)
    V.solido((bx, by, ze + 0.49), (3.6, 0.85, 0.98), "w")
    box((0.24, 0.30, 0.22), (bx + 1.2, by - 0.32, ze + 1.09), M.ferro, bevel=0.02, seg=1)
    tube([(bx + 1.2, by - 0.62, ze + 1.09), (bx + 1.2, by - 0.42, ze + 1.09)], 0.03, M.ferro, seg=6, steps=1)
    tube([(bx + 1.0, by - 0.62, ze + 1.09), (bx + 1.4, by - 0.62, ze + 1.09)], 0.014, M.ferro, seg=5, steps=1)
    for k in range(5):
        vaso((bx - 1.4 + 0.42 * k, by + 0.12, ze + 0.98), 0.14, 0.2, M.barro if k % 2 else M.azul, M.terra)
        vaso((bx - 1.4 + 0.42 * k, by + 0.05, ze + 0.31), 0.15, 0.24, M.barro)
    prateleira(-17.6, -14.5, y0 + 0.30, ze, (0.15, 0.80, 1.45), 0.42, 1, lambda x, y, z, k: vaso((x, y, z), 0.14, 0.2, M.barro if k % 3 else M.azul))
    # Vasos empilhados, o rolo da relva, a escada e as mangueiras.
    for i, (x, y) in enumerate(((-18.0, 25.2), (-15.0, 15.8), (x0 + 0.95, 26.0 - 9.9))):
        z = ze if x > -18.6 else zo
        for q in range(4 - i % 2):
            vaso((x, y, z + 0.24 * q), 0.30 - 0.01 * q, 0.40, M.barro)
        V.solido((x, y, z + 0.55), (0.66, 0.66, 1.1), "b")
    rx, ry = -23.0, 25.2
    cyl(0.42, 0.95, (rx, ry, 0.42), M.pedra, rot=(0, PI / 2, 0), seg=24, bevel=0.02)
    for s in (-1, 1):
        ripa((rx + s * 0.54, ry, 0.42), (rx + s * 0.40, ry - 1.05, 1.12), 0.05, 0.05, M.mel)
    tube([(rx - 0.42, ry - 1.05, 1.12), (rx + 0.42, ry - 1.05, 1.12)], 0.028, M.mel, seg=7, steps=1)
    V.solido((rx, ry - 0.2, 0.45), (1.1, 1.3, 0.9), "b")
    for s in (-0.23, 0.23):
        ripa((x0 + 0.45, 16.6 + s, 0.0), (x0 + 0.34, 16.6 + s, 3.3), 0.07, 0.05, M.mel)
    for k in range(9):
        ripa((x0 + 0.44 - 0.012 * k, 16.4, 0.3 + 0.34 * k), (x0 + 0.44 - 0.012 * k, 16.8, 0.3 + 0.34 * k), 0.05, 0.04, M.mel)
    for k, (yy, z) in enumerate(((24.6, 1.7), (25.8, 1.6))):
        for q in range(4):
            torus(0.34 - 0.012 * q, 0.03, (x1 - 0.40 - 0.05 * q, yy, ze + z), M.sebe[1] if k else M.azul, rot=(0, PI / 2, 0), seg=22, side=6)
    cx, cy = -21.8, 21.0
    V.poe("caixote", cx - 1.2, 25.3, 0.0, 0.2)
    V.poe("regador", -20.9, 26.0, 0.0, 1.0, 1.0, None, False)
    V.poe("regador", -15.0, 26.1, ze + 0.98, 2.4, 0.8, None, False)
    V.poe("caixote", -15.0, 19.4, ze, -0.15)
    claraboia(-19.5, 20.2, zt + 0.6, 4.0, 11.0, 950)
    pendente(-22.6, 19.6, zc - 0.5, 2.9)
    pendente(-16.2, 22.0, zc - 0.5, 3.5)


def viveiro():
    """O viveiro: uma estufa pequena de ferro branco dentro da grande, com bancadas de plantas e cestos pendurados."""
    c = P.CASAS["viveiro"]
    x0, x1, y0, y1 = c["r"]
    zo, ze = c["z"]
    zt = 4.2
    tijol = M.tijoleira
    paredes("viveiro", zt, M.vidro, "b", None, 0.9, 2.6, M.muro)
    soalhos("viveiro", tijol, tijol)
    # Os caixilhos por cima do vidro.
    for lado, fixo, a, b in (("y", x0 + 0.15, y0, y1), ("y", x1 - 0.15, y0, y1), ("x", y0 + 0.15, x0, x1), ("x", y1 - 0.15, x0, x1)):
        n = round((b - a) / 1.1)
        for k in range(n + 1):
            p = a + (b - a) * k / n
            livre = all(not (q0 - 0.1 < p < q1 + 0.1) for l, q0, q1 in c["portas"] + c["janelas"] if {"o": x0 + 0.15, "e": x1 - 0.15, "s": y0 + 0.15, "n": y1 - 0.15}[l] == fixo)
            z0 = 0.0 if livre else 3.7
            box(((0.36, 0.07, zt - z0) if lado == "y" else (0.07, 0.36, zt - z0)), ((fixo, p, (zt + z0) / 2) if lado == "y" else (p, fixo, (zt + z0) / 2)), M.branco, bevel=0)
        for z in (zt - 0.02, 3.72):
            box(((0.40, b - a, 0.10) if lado == "y" else (b - a, 0.40, 0.10)), ((fixo, (a + b) / 2, z) if lado == "y" else ((a + b) / 2, fixo, z)), M.branco, bevel=0)
    # A abóbada de vidro.
    mid, r, h = (x0 + x1) / 2, (x1 - x0) / 2, 2.3
    ny, na = 10, 12
    for i in range(ny):
        for k in range(na):
            a0, a1 = PI * k / na, PI * (k + 1) / na
            u0, u1 = y0 + (y1 - y0) * i / ny, y0 + (y1 - y0) * (i + 1) / ny
            vidrinho([(mid + r * math.cos(t), u, zt + h * math.sin(t)) for t, u in ((a0 + 0.012, u0 + 0.03), (a1 - 0.012, u0 + 0.03), (a1 - 0.012, u1 - 0.03), (a0 + 0.012, u1 - 0.03))])
    for i in range(ny + 1):
        u = y0 + (y1 - y0) * i / ny
        tube([(mid + r * math.cos(PI * k / na), u, zt + h * math.sin(PI * k / na)) for k in range(na + 1)], 0.05 if i % 2 else 0.075, M.branco, seg=6, steps=1, pri=0.5)
    for k in range(1, na):
        a = PI * k / na
        tube([(mid + r * math.cos(a), y0, zt + h * math.sin(a)), (mid + r * math.cos(a), y1, zt + h * math.sin(a))], 0.03, M.branco, seg=5, steps=1, pri=0.4)
    for u, s in ((y0 + 0.1, -1), (y1 - 0.1, 1)):
        for k in range(na):
            a0, a1 = PI * k / na, PI * (k + 1) / na
            vidrinho([(mid, u, zt), (mid + r * math.cos(a0), u, zt + h * math.sin(a0)), (mid + r * math.cos(a1), u, zt + h * math.sin(a1))])
            tube([(mid, u + s * 0.03, zt), (mid + r * math.cos(a1), u + s * 0.03, zt + h * math.sin(a1))], 0.028, M.branco, seg=5, steps=1)
    V.solido((mid, (y0 + y1) / 2, zt + h + 0.3), (x1 - x0, y1 - y0, 0.5), "b")
    # As bancadas, os cestos e os canteiros de cada lado.
    V.poe("bancada", 16.2, 25.8, zo, 0.0)
    V.poe("bancada", 23.0, 25.8, ze, 0.0)
    V.poe("bancada", 16.9, 15.0, zo, 0.0)
    for x, y, z in ((16.2, 17.6, zo), (16.6, 23.6, zo), (22.4, 16.4, ze), (22.4, 21.6, ze)):
        V.poe("cesto", x, y, z + 2.35, x, 0.85, None, False)
    for x, y, z, kind in ((14.8, 19.6, zo, "vaso_flor"), (24.2, 21.4, ze, "vaso_flor"), (21.4, 14.6, ze, "vaso_flor")):
        V.poe(kind, x, y, z, 0.4)
    V.poe("vaso_buxo", 21.6, 24.0, ze, 0.0, 0.8)
    for k in range(5):
        V.poe(("flores_rosa", "feto_b", "agave", "flores_lilas", "feto_a")[k], 21.4 + 0.72 * k, 26.4, ze, k, 0.7, None, False) if False else None
    tube([(mid, y0 + 0.4, zt + h - 0.35), (mid, y1 - 0.4, zt + h - 0.35)], 0.045, M.cobre, seg=8, steps=1)
    for k in range(6):
        y = y0 + 1.2 + k * 2.2
        lathe([(0.0, 0.0), (0.05, 0.02), (0.02, 0.09), (0.0, 0.10)], (mid, y, zt + h - 0.50), M.latao, 8)
    claraboia(mid, (y0 + y1) / 2, zt + 1.6, 8.0, 11.0, 800)


def _sala(nome, bars):
    """Uma sala octogonal: base de pedra, montantes de ferro branco e cúpula com lanterna. Portas a sul e a norte."""
    (cx, cy), r = P.SALAS[nome]
    pts = P.octogono((cx, cy), r)
    laje = A.lajedo("lajedo", "#d9cbb0", "#b7a488", "#98a068", 0.80, 0.045)
    zt = 4.0
    for i, (a, b) in enumerate(zip(pts, pts[1:] + pts[:1])):
        a, b = Vector(a), Vector(b)
        m = (a + b) / 2
        d = (b - a).normalized()
        n = Vector((m.x - cx, m.y - cy)).normalized()
        yaw = math.atan2(d.y, d.x)
        L = (b - a).length
        at = place((m.x, m.y, 0), (0, 0, yaw))
        s = -1 if (at.to_3x3() @ Vector((0, 1, 0))).to_2d().dot(n) > 0 else 1        # y local para dentro
        porta = abs(n.y) > 0.9
        spans = [(-L / 2, -1.45), (1.45, L / 2)] if porta else [(-L / 2, L / 2)]
        for p, q in spans:
            w, c = q - p, (p + q) / 2
            box((w, 0.40, 0.90), (c, 0, 0.45), M.muro, bevel=0, at=at)
            box((w, 0.54, 0.10), (c, 0, 0.95), M.branco, bevel=0.015, seg=1, at=at)
            wc = at @ Vector((c, 0, 0))
            V.solido((wc.x, wc.y, 0.25), (w, 0.40, 1.5), "b", yaw)
            V.solido((wc.x, wc.y, 2.95), (w, 0.30, 3.9), "m", yaw, 2)        # por entre as grades e pelo vidro vê-se e dispara-se
            k = max(1, round(w / (0.24 if bars else 1.0)))
            for j in range(k + (0 if bars else 1)):
                x = p + (j + (0.5 if bars else 0.0)) * w / k
                tube([(x, 0, 1.0), (x, 0, zt)], 0.020 if bars else 0.035, M.branco, seg=5, steps=1, at=at)
            if not bars:
                for j in range(k):
                    for z in range(3):
                        x_, z_ = p + j * w / k, 1.0 + z
                        vidrinho([at @ Vector(q_) for q_ in ((x_ + 0.03, 0, z_ + 0.03), (x_ + w / k - 0.03, 0, z_ + 0.03), (x_ + w / k - 0.03, 0, z_ + 0.97), (x_ + 0.03, 0, z_ + 0.97))])
            for z in (2.0, 3.0) if not bars else (1.7, 2.8):
                box((w, 0.05, 0.05), (c, 0, z), M.branco, bevel=0, at=at)
        if porta:
            for x in (-1.45, 1.45):
                box((0.18, 0.46, 2.75), (x, 0, 1.375), M.branco, bevel=0.02, seg=1, at=at)
            box((3.1, 0.46, 0.20), (0, 0, 2.80), M.branco, bevel=0.02, seg=1, at=at)
            tube([(-1.45 * math.cos(PI * k / 12), 0, 2.88 + 1.05 * math.sin(PI * k / 12)) for k in range(13)], 0.06, M.branco, seg=7, steps=1, at=at)
            for k in range(1, 6):
                a_ = PI * k / 6
                tube([(0.45 * math.cos(a_), 0, 2.88 + 0.34 * math.sin(a_)), (1.45 * math.cos(a_), 0, 2.88 + 1.05 * math.sin(a_))], 0.026, M.branco, seg=5, steps=1, at=at)
            V.solido((m.x, m.y, 4.2), (3.1, 0.4, 2.7), "m", yaw)
            V.LETREIROS.append([nome, [m.x + n.x * 0.40, m.y + n.y * 0.40, 3.30], math.atan2(n.x, -n.y)])
            box((2.3, 0.07, 0.46), (0, -s * 0.30, 3.30), M.azul, bevel=0.02, seg=1, at=at)
        else:
            tube([(-L / 2 + L * k / 12, 0, zt - 0.62 + 0.52 * math.sin(PI * k / 12)) for k in range(13)], 0.035, M.branco, seg=6, steps=1, at=at)
        box((L + 0.1, 0.34, 0.20), (0, 0, zt + 0.06), M.branco, bevel=0.02, seg=1, at=at)
        lathe([(0.0, 0.0), (0.24, 0.0), (0.24, 0.3), (0.13, 0.42), (0.11, 0.9), (0.10, zt - 0.3), (0.19, zt - 0.05), (0.19, zt + 0.2), (0.0, zt + 0.22)], (a.x, a.y, 0), M.branco, 10)
        ball(0.15, (a.x, a.y, zt + 0.36), M.latao, seg=10)
    q = r / math.cos(PI / 8)
    prof = [(math.cos(PI / 2 * k / 7) * q, zt + 0.12 + 3.0 * math.sin(PI / 2 * k / 7)) for k in range(7)] + [(0.55, zt + 3.12)]
    for i in range(8):
        for j in range(3 if bars else 1):
            a_ = PI / 8 + TAU * (i + j / (3 if bars else 1)) / 8
            f = 1.0 if j == 0 else math.cos(PI / 8) / math.cos(PI / 8 - PI / 4 * (j / 3))
            tube([(cx + p * f * math.cos(a_), cy + p * f * math.sin(a_), z) for p, z in prof], 0.055 if j == 0 else 0.022, M.branco, seg=6, steps=1, pri=0.6)
        if not bars:
            a0, a1 = PI / 8 + TAU * i / 8, PI / 8 + TAU * (i + 1) / 8
            for (p, z), (p2, z2) in zip(prof, prof[1:]):
                vidrinho([(cx + p * math.cos(a0), cy + p * math.sin(a0), z), (cx + p * math.cos(a1), cy + p * math.sin(a1), z), (cx + p2 * math.cos(a1), cy + p2 * math.sin(a1), z2), (cx + p2 * math.cos(a0), cy + p2 * math.sin(a0), z2)])
    for p, z in prof[1:]:
        tube([(cx + p * math.cos(PI / 8 + TAU * i / 8), cy + p * math.sin(PI / 8 + TAU * i / 8), z) for i in range(9)], 0.03, M.branco, seg=5, steps=1, pri=0.5)
    lathe([(0.55, 0.0), (0.55, 0.7), (0.72, 0.76), (0.50, 1.0), (0.12, 1.25), (0.0, 1.7)], (cx, cy, zt + 3.05), M.branco, 8)
    ball(0.13, (cx, cy, zt + 4.85), M.latao, seg=10)
    casco = P.octogono((cx, cy), r)
    V.casco(casco, zt + 3.2, zt + 3.7, "m")
    del laje
    return cx, cy, r, zt


def aviario():
    cx, cy, r, zt = _sala("aviario", True)
    # A árvore seca dos poleiros, num canteiro redondo.
    lathe([(1.05, 0.0), (1.30, 0.0), (1.30, 0.46), (1.38, 0.50), (1.38, 0.60), (1.02, 0.60), (1.02, 0.52)], (cx, cy, 0), M.pedra, 24)
    lathe([(0.0, 0.53), (1.04, 0.53)], (cx, cy, 0), M.terra, 20)
    V.casco(V.roda_pts((cx, cy), 1.34, 10), -0.2, 0.6)
    seco = mat("seco", "#a78a68", "#7a6048", rough=0.9, noise=9, bump=0.5, bump_scale=30)
    tube([(cx, cy, 0.4), (cx + 0.1, cy, 1.6), (cx - 0.05, cy + 0.05, 2.8), (cx + 0.05, cy, 4.4)], 0.24, seco, seg=10, r_end=0.10, steps=4)
    V.solido((cx, cy, 2.0), (0.42, 0.42, 3.6), "w")
    V.PULEIROS = []
    for k in range(7):
        a, z, L = k * 2.4, 1.75 + 0.38 * k, 2.2 - 0.18 * k
        e = Vector((cx + L * math.cos(a), cy + L * math.sin(a), z + 0.55))
        tube([(cx, cy, z), (cx + L * 0.5 * math.cos(a), cy + L * 0.5 * math.sin(a), z + 0.42), e], 0.085, seco, seg=7, r_end=0.04, steps=3)
        V.PULEIROS.append((e.x - 0.35 * math.cos(a), e.y - 0.35 * math.sin(a), e.z - 0.02, a))
    for k in range(3):
        a = 0.9 + k * 2.1
        x, y = cx + 3.3 * math.cos(a), cy + 3.3 * math.sin(a)
        torus(0.42, 0.035, (x, y, 3.0), M.latao, rot=(PI / 2, 0, a), seg=24, side=6)
        tube([(x, y, 3.42), (x, y, 6.0)], 0.012, M.branco, seg=4, steps=1)
        V.PULEIROS.append((x, y, 2.61, a))
    for k, i in enumerate((1, 3, 4, 6)):
        a = PI / 4 * i + PI / 8 * 0 + 0.05
        x, y = cx + (r - 0.45) * math.cos(a), cy + (r - 0.45) * math.sin(a)
        box((0.42, 0.42, 0.52), (x, y, 2.7), M.mel_z, rot=(0, 0, a), bevel=0.02, seg=1)
        box((0.58, 0.52, 0.05), (x, y, 2.99), M.azul, rot=(0, 0.12, a), bevel=0.01, seg=1)
        cyl(0.09, 0.05, (x - 0.21 * math.cos(a), y - 0.21 * math.sin(a), 2.76), M.escuro, rot=(0, PI / 2, a), seg=14, bevel=0)
    for k in range(8):
        a = k * TAU / 8
        V.poe(("feto_b", "flores_laranja", "agave", "flores_rosa")[k % 4], cx + 0.72 * math.cos(a), cy + 0.72 * math.sin(a), 0.52, a, 0.62, None, False)
    roda_verde(cx, cy, r)


def roda_verde(cx, cy, r):
    """As plantas do talhão encostadas à sala, do lado de fora."""
    for k in range(34):
        a = TAU * k / 34
        if abs(math.cos(a)) < 0.36:
            continue
        q = (r + 0.9 + 0.5 * (k % 2)) / max(math.cos((a + PI / 8) % (PI / 4) - PI / 8), 0.9)
        V.poe(("feto_a", "banana_a", "agave", "feto_a", "flores_lilas")[k % 5], cx + q * math.cos(a), cy + q * math.sin(a), 0.55, a * 3, 1.0 + 0.2 * (k % 3), None, False)


def borboletas():
    cx, cy, r, zt = _sala("borboletas", False)
    claraboia(cx, cy, zt + 2.2, 7.0, 7.0, 620)
    lathe([(1.45, 0.0), (1.75, 0.0), (1.75, 0.62), (1.84, 0.66), (1.84, 0.78), (1.42, 0.78), (1.42, 0.70)], (cx, cy, 0), M.pedra, 26)
    lathe([(0.0, 0.70), (1.44, 0.70)], (cx, cy, 0), M.terra, 22)
    V.casco(V.roda_pts((cx, cy), 1.80, 10), -0.2, 0.78)
    V.poe("banana_b", cx, cy, 0.68, 0.4, 0.95)
    for k in range(17):
        a = k * TAU / 17
        q = 1.12 if k % 2 else 0.72
        V.poe(("flores_rosa", "flores_laranja", "flores_lilas", "flores_brancas")[k % 4], cx + q * math.cos(a), cy + q * math.sin(a), 0.69, a, 0.85, None, False)
    # As mesas do néctar.
    for k in range(3):
        a = 0.5 + k * 2.2
        x, y = cx + 3.9 * math.cos(a), cy + 3.9 * math.sin(a)
        if abs(x - cx) < 1.7:
            x += 2.0
        lathe([(0.0, 0.0), (0.22, 0.0), (0.18, 0.06), (0.05, 0.12), (0.045, 0.95), (0.34, 1.0), (0.36, 1.05), (0.0, 1.04)], (x, y, 0), M.branco, 16)
        for q in range(5):
            t = q * TAU / 5
            lathe([(0.0, 0.0), (0.055, 0.01), (0.07, 0.04)], (x + 0.2 * math.cos(t), y + 0.2 * math.sin(t), 1.05), M.petalas[q % 4], 8)
        V.solido((x, y, 0.5), (0.35, 0.35, 1.0), "m")


def faz(v):
    global V, M
    V, M = v, v.M
    sementes()
    maquinas()
    ferramentas()
    viveiro()
    aviario()
    borboletas()
    K.log("casas feitas")
