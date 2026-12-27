"""O AGENTE de trânsito de Voltara, ao nível dos robôs de agora: largo, de botas altas, colete com faixas refletoras,
capacete de mota com o xadrez da polícia, pala azul e o pirilampo em cima. Autoridade na postura, bondade na cabeça.

Só para a BD (não se joga com ele). Coordenadas do Godot: Y para cima, frente em -Z, a direita dele em +X.
"""
import math
import os
import sys
from pathlib import Path

sys.path.insert(0, os.environ.get("MODELOS", str(Path(__file__).resolve().parents[1] / "blender")))
import bmesh  # noqa: E402
import bpy  # noqa: E402
from mathutils import Matrix, Vector  # noqa: E402

import batida_novo as bt  # noqa: E402
import bit_estudante as be  # noqa: E402
import bit_novo as bn  # noqa: E402
import broto_novo as br  # noqa: E402
import robot_kit as rk  # noqa: E402
from bit_novo import S, T, bolt, hose, limb, mirror  # noqa: E402
from broto_novo import Body, lerp, round_edge, shell, skin, solid  # noqa: E402
from batida_novo import facing  # noqa: E402
from faisca_novo import both, gem  # noqa: E402
from helio_novo import ram  # noqa: E402
from magnus_novo import hoop, mirrored, slab  # noqa: E402
from mech_kit import at, frame, lathe, mring, mtube, plane, sub  # noqa: E402

NAME = "AGENTE"
HEIGHT = 1.98
PALETTE = {
    "shell": "f2ede2", "trim": "2c62e0", "dark": "20283a", "metal": "aab6c6", "rubber": "0f121a", "screen": "05070a",
    "glow": "9fdcff", "hazard": "ffd640", "label": "1c3a8c", "rust": "c9d3e0", "siren": "ff2a34", "azul": "3a7bff",
}
HIP = Vector((0.142, 0.940, 0.006))
KNEE = Vector((0.166, 0.535, -0.016))
ANKLE = Vector((0.182, 0.142, 0.030))
SHOULDER = Vector((0.372, 1.452, 0.016))
ELBOW = Vector((0.438, 1.150, 0.046))
WRIST = Vector((0.474, 0.850, -0.012))
TOE_OUT = 11.0
HAND = 1.42
ID = Matrix.Identity(4)
LEG = {"hip": HIP, "knee": KNEE, "ankle": ANKLE, "toe_out": TOE_OUT}
X, Y, Z = Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))


def letras(p, role, texto, m, alto=0.05, fundo=0.004):
    """Letras em relevo: `m` tem o Z para fora, o X para a direita de quem lê e o Y para cima."""
    c = bpy.data.curves.new("letras", "FONT")
    c.body, c.size, c.extrude, c.align_x, c.align_y = texto, alto * 1.4, fundo, "CENTER", "CENTER"
    c.space_character = 1.12
    c.offset = alto * 0.035
    ob = bpy.data.objects.new("letras", c)
    bpy.context.collection.objects.link(ob)
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(ob)
    bm = bmesh.new()
    bm.from_mesh(me)
    p.add(role, bm, m)


def de_pe(centro, fora, cima=(0, 1, 0)):
    """Referencial de leitura: Z para fora, Y para cima."""
    z = Vector(fora).normalized()
    y = (Vector(cima) - z * z.dot(Vector(cima))).normalized()
    x = y.cross(z)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = Vector(centro)
    return m


# ---------------------------------------------------------------------------------------------------------------------
# Cabeça
# ---------------------------------------------------------------------------------------------------------------------
SKULL = Body([
    (1.5980, 0, -0.0060, 0.0700, 0.0860, 0.0800), (1.6260, 0, -0.0080, 0.1120, 0.1220, 0.1160), (1.6800, 0, -0.0080, 0.1420, 0.1480, 0.1460),
    (1.7500, 0, -0.0060, 0.1560, 0.1560, 0.1600), (1.8100, 0, -0.0020, 0.1500, 0.1440, 0.1560), (1.8560, 0, 0.0020, 0.1220, 0.1160, 0.1300),
    (1.8840, 0, 0.0040, 0.0760, 0.0720, 0.0820), (1.8940, 0, 0.0040, 0.0320, 0.0300, 0.0340)], 2.7)
FACE_Y, FACE_W, FACE_H = 1.7060, 0.2440, 0.1360


def front(x, y, lift=0.0):
    return be.ahead(SKULL, x, y, lift)


def face_edge(a, grow=0.0):
    ex, ey = round_edge(4.2)(a)
    return ex * (FACE_W / 2 + grow) * lerp(0.80, 1.0, min(1.0, (ey + 1) / 1.35)), FACE_Y + ey * (FACE_H / 2 + grow)


def visor(p, role):
    segs, rings = 52, 5
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    grid = [[bm.verts.new(front(face_edge(math.tau * i / segs)[0] * j / rings, lerp(FACE_Y, face_edge(math.tau * i / segs)[1], j / rings), 0.0040)) for i in range(segs)] for j in range(1, rings + 1)]
    mid = bm.verts.new(front(0.0, FACE_Y, 0.0040))
    faces = [bm.faces.new((mid, grid[0][i], grid[0][(i + 1) % segs])) for i in range(segs)]
    faces += [bm.faces.new((a[i], b[i], b[(i + 1) % segs], a[(i + 1) % segs])) for a, b in zip(grid, grid[1:]) for i in range(segs)]
    for f in faces:
        for loop in f.loops:
            c = loop.vert.co
            loop[uv].uv = (0.5 - c.x / FACE_W, 0.5 + (c.y - FACE_Y) / FACE_H)
    bm.normal_update()
    if faces[0].normal.z > 0:
        bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


def bezel(p, role, prof, segs=52):
    bm = bmesh.new()
    rows = [[bm.verts.new(front(*face_edge(math.tau * i / segs, g), h)) for g, h in prof] for i in range(segs)]
    for i in range(segs):
        a, b = rows[i], rows[(i + 1) % segs]
        for k in range(len(prof)):
            j = (k + 1) % len(prof)
            bm.faces.new((a[k], a[j], b[j], b[k]))
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    p.add(role, bm, ID)


def head(p, face_role):
    solid(p, "dark", ID, SKULL, lift=-0.0070, nu=44, nv=16)
    visor(p, face_role)
    bezel(p, "dark", [(0.0130, -0.0060), (0.0140, 0.0080), (0.0090, 0.0150), (0.0020, 0.0130), (-0.0010, 0.0030), (-0.0010, -0.0060)])
    # O casco azul em cima, a faixa de xadrez e a face clara em baixo.
    shell(p, "trim", ID, SKULL, (-180, 180), (1.8130, 1.8930), 0.0060, 0.0160, 0.0050, 56, 9)
    n = 28
    for k in range(n):
        d0 = 360.0 * k / n
        for j in range(2):
            shell(p, "shell" if (k + j) % 2 else "label", ID, SKULL, (d0 + 0.3, d0 + 360.0 / n - 0.3), (1.7830 + 0.0145 * j, 1.7970 + 0.0145 * j), 0.0070, 0.0120, 0.0008, 3, 2)
    shell(p, "shell", ID, SKULL, (-52, 232), (lambda d: 1.6400 if -20 < d < 200 else 1.6200, 1.7800), 0.0050, 0.0140, 0.0050, 40, 8)
    shell(p, "shell", ID, SKULL, (-136, -44), (1.5990, lambda d: 1.6260 - 0.0040 * math.cos(math.radians((d + 90) * 3))), 0.0100, 0.0180, 0.0050, 18, 5)       # o queixo
    # A pala: sai por cima dos olhos e desce um nada.
    def pala(u, v):
        d = lerp(-158, -22, u)
        q = SKULL.point(d, 1.7830, 0.0060)
        f = Vector((q.x, 0, q.z + 0.006)).normalized()
        k = math.sin(math.pi * u) ** 0.7
        return q + f * (0.0780 * v * k) + Vector((0, 0.0060 - 0.0260 * v * k - 0.0040 * (1 - v), 0))
    skin(p, "trim", ID, pala, Vector((0, 1.70, -0.10)), 0.0090, 0.0030, 26, 6)
    skin(p, "label", ID, lambda u, v: pala(u, v * 0.96) + Vector((0, -0.0100, 0)), Vector((0, 1.60, -0.10)), 0.0040, 0.0010, 24, 4)
    # O distintivo por cima da pala: a chapa e o triângulo aceso.
    m = facing(SKULL.point(-90, 1.8420, 0.0070), SKULL.normal(-90, 1.8420))
    gem(p, "metal", m, [(0, 0.0360, 0.0040), (0.0340, 0.0200, 0.0040), (0.0300, -0.0160, 0.0040), (0, -0.0380, 0.0040), (-0.0300, -0.0160, 0.0040), (-0.0340, 0.0200, 0.0040), (0, 0, 0.0100), (0.0200, 0.0080, -0.0060), (-0.0200, 0.0080, -0.0060)], 0.0016)
    gem(p, "glow", m, [(0.0170, 0.0120, 0.0095), (-0.0170, 0.0120, 0.0095), (0, -0.0180, 0.0095), (0.0170, 0.0120, 0.0040), (-0.0170, 0.0120, 0.0040), (0, -0.0180, 0.0040)], 0.0)
    # O pirilampo.
    c = T(0, 1.8900, 0.0040)
    lathe(p, "metal", c, [(0.0620, -0.0100), (0.0620, 0.0060), (0.0540, 0.0140), (0.0480, 0.0160)], 34)
    mring(p, "rubber", sub(c, 0, 0.0170, 0), 0.0470, 0.0050, 34, 8)
    lathe(p, "siren", c, [(0.0440, 0.0180), (0.0440, 0.0660), (0.0400, 0.0820), (0.0280, 0.0930), (0.0120, 0.0970), (0.0, 0.0975)], 34)
    for k in range(5):
        mring(p, "siren", sub(c, 0, 0.0260 + 0.0100 * k, 0), 0.0444, 0.0016, 34, 5)
    for a in (0, 120, 240):
        q = c @ Matrix.Rotation(math.radians(a), 4, "Y")
        slab(p, "metal", q @ T(0.0480, 0.0420, 0), (0.0050, 0.0560, 0.0070), 0.0016)
    for s in (1, -1):
        q = frame(Vector((s * 0.1540, 1.7060, 0.0140)), (s, 0, 0), (0, 0, -1))
        mtube(p, "dark", q, 0.0460, 0.0260, 30, bevel=0.005)
        lathe(p, "trim", q, [(0.0420, 0.0080), (0.0420, 0.0200), (0.0340, 0.0250), (0.0, 0.0260)], 30)
        mring(p, "metal", sub(q, 0, 0.0230, 0), 0.0250, 0.0030, 28, 6)
        if s > 0:                                           # o microfone, da orelha à boca
            hose(p, [Vector((0.166, 1.690, -0.020)), Vector((0.176, 1.650, -0.080)), Vector((0.140, 1.620, -0.150)), Vector((0.080, 1.612, -0.186))], 0.0055, "rubber", 8)
            bn.ball(p, "dark", (0.074, 1.612, -0.188), 0.0150, 14)
    hoop(p, "rust", ID, SKULL, 1.8090, 1.8150, 0.0090, 0.0140, 0.0020, 56)


def neck(p):
    lathe(p, "dark", T(0, 1.560, 0.004), [(0.0760, -0.0600), (0.0700, -0.0200), (0.0700, 0.0300), (0.0800, 0.0560)], 30, cap_top=True)
    for k in range(4):
        mring(p, "rubber", T(0, 1.5360 + 0.0170 * k, 0.0040), 0.0720, 0.0075, 30, 8)


# ---------------------------------------------------------------------------------------------------------------------
# Tronco
# ---------------------------------------------------------------------------------------------------------------------
TRUNK = Body([
    (1.0180, 0, 0.0060, 0.1420, 0.1060, 0.1000), (1.0900, 0, 0.0050, 0.1500, 0.1160, 0.1080), (1.1900, 0, 0.0020, 0.1900, 0.1440, 0.1320),
    (1.3000, 0, -0.0020, 0.2360, 0.1780, 0.1560), (1.4000, 0, 0.0, 0.2560, 0.1840, 0.1660), (1.4800, 0, 0.0040, 0.2320, 0.1540, 0.1540),
    (1.5300, 0, 0.0060, 0.1600, 0.1160, 0.1240), (1.5500, 0, 0.0060, 0.1000, 0.0840, 0.0900)], 2.9)


def chest(x, y, lift=0.0):
    return be.ahead(TRUNK, x, y, lift)


def torso(p):
    solid(p, "dark", ID, TRUNK, lift=-0.0080, nu=44, nv=16)
    # O colete azul-escuro, a camisa clara de lado e as costas.
    for a, b in ((-162, -93), (-87, -18)):
        shell(p, "label", ID, TRUNK, (a, b), (1.0900, 1.5150), 0.0060, 0.0170, 0.0060, 16, 14)
    shell(p, "label", ID, TRUNK, (22, 158), (1.0900, 1.5150), 0.0060, 0.0170, 0.0060, 28, 14)
    for a, b in ((-16, 20), (160, 196)):
        shell(p, "shell", ID, TRUNK, (a, b), (1.1300, 1.3600), 0.0, 0.0140, 0.0050, 8, 8)
    # Faixas refletoras: uma à volta e duas por cima dos ombros, cada uma amarela com o meio prateado.
    for y0, y1, papel, lift in ((1.1500, 1.2060, "hazard", 0.0100), (1.1690, 1.1870, "rust", 0.0126)):
        hoop(p, papel, ID, TRUNK, y0, y1, lift, 0.0080, 0.0020, 64)
    for s in (1, -1):
        for w, papel, lift in ((0.0540, "hazard", 0.0105), (0.0180, "rust", 0.0130)):
            skin(p, papel, ID, lambda u, v, s=s, w=w, lift=lift: chest(s * (lerp(0.150, 0.118, v) + (u - 0.5) * w), lerp(1.2120, 1.5050, v), lift), Vector((0, 1.36, 0.02)), 0.0060, 0.0016, 4, 14)
    # O distintivo grande: o escudo de aço, o fundo azul e o triângulo aceso.
    m = facing(chest(0, 1.3700, 0.0100), (0, 0.12, -1))
    gem(p, "metal", m, [(0, 0.0860, 0.0060), (0.0800, 0.0560, 0.0060), (0.0760, -0.0200, 0.0060), (0, -0.0900, 0.0060), (-0.0760, -0.0200, 0.0060), (-0.0800, 0.0560, 0.0060), (0.0600, 0.0400, -0.0160), (-0.0600, 0.0400, -0.0160), (0, -0.0600, -0.0160)], 0.0030)
    gem(p, "trim", m, [(0, 0.0700, 0.0120), (0.0660, 0.0450, 0.0120), (0.0620, -0.0160, 0.0120), (0, -0.0740, 0.0120), (-0.0620, -0.0160, 0.0120), (-0.0660, 0.0450, 0.0120), (0, 0, 0.0040)], 0.0020)
    gem(p, "glow", m, [(0.0400, 0.0300, 0.0180), (-0.0400, 0.0300, 0.0180), (0, -0.0420, 0.0180), (0.0400, 0.0300, 0.0100), (-0.0400, 0.0300, 0.0100), (0, -0.0420, 0.0100)], 0.0)
    # O nome nas costas.
    letras(p, "shell", "POLÍCIA", de_pe(TRUNK.point(90, 1.3700, 0.0080), (0, 0.04, 1)), 0.0560, 0.0050)
    for y in (1.2400, 1.4700):                              # o fecho
        slab(p, "metal", facing(chest(0, y, 0.0080), (0, 0.1, -1)), (0.0180, 0.0300, 0.0080), 0.0024)
    # Colarinho.
    ring = Body([(1.5220, 0, 0.0060, 0.1240, 0.1040, 0.1080), (1.5760, 0, 0.0080, 0.1080, 0.0960, 0.1060)], 2.4)
    shell(p, "trim", ID, ring, (-76, 256), (1.5200, lambda d: 1.5760 - 0.0140 * max(0.0, -math.sin(math.radians(d)))), 0.0, 0.0140, 0.0050, 40, 4)
    # O rádio no ombro esquerdo, com o fio enrolado.
    r = facing(chest(-0.1560, 1.4180, 0.0220), (-0.25, 0.15, -1))
    slab(p, "rubber", r, (0.0540, 0.0820, 0.0280), 0.0070)
    slab(p, "metal", sub(r, 0, 0.0160, 0.0150), (0.0360, 0.0300, 0.0040), 0.0020)
    slab(p, "hazard", sub(r, 0.0100, -0.0220, 0.0150), (0.0120, 0.0100, 0.0050), 0.0016)
    mtube(p, "rubber", sub(r, -0.0160, 0.0700, 0), 0.0060, 0.0640, 12)
    hose(p, [at(r, 0.0040, -0.0420, 0.0040)] + [at(r, 0.0040 + 0.0110 * math.cos(k * 1.9), -0.0520 - 0.0110 * k, 0.0040 + 0.0110 * math.sin(k * 1.9)) for k in range(14)] + [Vector((-0.150, 1.200, -0.140))], 0.0040, "rubber", 7)
    # Mochila de serviço baixa, com duas luzes.
    gem(p, "dark", ID, both([(0.1300, 1.4700, 0.1500), (0.1500, 1.2300, 0.1300), (0.1200, 1.2200, 0.2200), (0.1040, 1.4600, 0.2150), (0.1200, 1.3400, 0.2300)]), 0.0120) if False else None
    for s in (1, -1):
        q = facing(TRUNK.point(90 - s * 52, 1.4600, 0.0100), TRUNK.normal(90 - s * 52, 1.4600))
        slab(p, "azul", q, (0.0520, 0.0200, 0.0120), 0.0040)


def waist(p):
    for k in range(4):
        b = Body([(1.0060, 0, 0.0060, 0.1360, 0.1020, 0.0980), (1.0900, 0, 0.0040, 0.1460, 0.1120, 0.1060)], 2.8)
        hoop(p, "rubber" if k % 2 else "dark", ID, b, 1.0100 + 0.0200 * k, 1.0280 + 0.0200 * k, 0.0, 0.0140, 0.0050, 46)


PELV = Body([(1.0160, 0, 0.0060, 0.1420, 0.1120, 0.1080), (0.9700, 0, 0.0060, 0.1480, 0.1180, 0.1160), (0.9100, 0, 0.0060, 0.1280, 0.1100, 0.1120), (0.8500, 0, 0.0060, 0.0820, 0.0820, 0.0880), (0.8200, 0, 0.0060, 0.0400, 0.0480, 0.0520)], 2.8)


def pelvis(p):
    solid(p, "dark", ID, PELV, lift=-0.0040, nu=40, nv=10)
    drop = lambda d: 0.8480 + 0.0700 * min(1.0, abs(abs(d) - 90) / 46) ** 1.5
    for a, b in ((-140, -40), (40, 140)):
        shell(p, "label", ID, PELV, (a, b), (drop, 0.9760), 0.0060, 0.0160, 0.0050, 18, 8)
    # O cinto: a fivela, as algemas, a lanterna e as bolsas.
    hoop(p, "rubber", ID, PELV, 0.9740, 1.0240, 0.0120, 0.0240, 0.0050, 56)
    b = facing((0, 0.9990, -0.1290), (0, 0, -1))
    slab(p, "metal", b, (0.0780, 0.0560, 0.0140), 0.0060)
    slab(p, "trim", sub(b, 0, 0, 0.0060), (0.0560, 0.0360, 0.0080), 0.0040)
    for d, w, papel in ((-42, 0.0560, "dark"), (-138, 0.0560, "dark"), (24, 0.0700, "dark"), (156, 0.0600, "dark"), (68, 0.0600, "dark"), (112, 0.0600, "dark")):
        q = facing(PELV.point(d, 0.9860, 0.0260), PELV.normal(d, 0.9990))
        slab(p, papel, q, (w, 0.0760, 0.0360), 0.0080)
        slab(p, "rubber", sub(q, 0, 0.0220, 0.0060), (w * 1.04, 0.0340, 0.0320), 0.0070)
        bolt(p, at(q, 0, 0.0120, 0.0230), q.to_3x3() @ Z, 0.0060, washer=False)
    for k, d in enumerate((-20, -14)):                      # algemas
        q = frame(PELV.point(d, 0.9420, 0.0360), PELV.normal(d, 0.9420))
        mring(p, "metal", sub(q, 0, 0.0040 * k, 0.0180 * k), 0.0270, 0.0052, 26, 8)
    q = frame(PELV.point(198, 0.9300, 0.0420), (0, 1, 0.1))
    mtube(p, "metal", q, 0.0150, 0.1100, 18, bevel=0.003)
    mtube(p, "dark", sub(q, 0, 0.0640, 0), 0.0220, 0.0360, 18, bevel=0.004)
    # As ancas dele: um munhão largo com a guarda azul, em escudo, por fora.
    for s in (1, -1):
        c = mirror(HIP, s)
        q = frame(c + Vector((s * 0.0100, 0, 0)), (s, 0, 0), (0, 0, -1))
        mtube(p, "metal", q, 0.0540, 0.0700, 30, bevel=0.006)
        mring(p, "rubber", sub(q, 0, 0.0300, 0), 0.0520, 0.0070, 30, 8)


# ---------------------------------------------------------------------------------------------------------------------
# Braços
# ---------------------------------------------------------------------------------------------------------------------
PAULDRON = Body([(-0.1200, 0.0200, 0, 0.0920, 0.1080, 0.1080), (-0.0700, 0.0180, 0, 0.1180, 0.1320, 0.1320), (0.0, 0.0100, 0, 0.1260, 0.1400, 0.1400), (0.0600, 0.0, 0, 0.1020, 0.1160, 0.1160), (0.0960, -0.0060, 0, 0.0600, 0.0700, 0.0700), (0.1080, -0.0080, 0, 0.0240, 0.0280, 0.0280)], 2.2)


def shoulder(p, side):
    c = mirror(SHOULDER, side)
    M = T(*c) @ (S if side < 0 else ID)
    mtube(p, "dark", frame(c + Vector((-side * 0.0800, 0, 0)), (side, 0, 0)), 0.0760, 0.1500, 28, bevel=0.008)
    solid(p, "dark", M, PAULDRON, -0.0700, 0.1040, lift=-0.0100, nu=36, nv=8)
    shell(p, "trim", M, PAULDRON, (-140, 140), (lambda d: -0.0800 - 0.0300 * math.cos(math.radians(d)), 0.1060), 0.0, 0.0200, 0.0070, 40, 12)
    hoop_m = lambda y: [M @ PAULDRON.point(d, y - 0.0300 * math.cos(math.radians(d)), 0.0030) for d in range(-138, 139, 12)]
    hose(p, hoop_m(-0.0560), 0.0065, "shell", 8)
    # A luz de serviço no ombro e a divisa.
    q = M @ facing(PAULDRON.point(0, 0.0300, 0.0), PAULDRON.normal(0, 0.0300))
    slab(p, "dark", q, (0.1160, 0.0420, 0.0160), 0.0060)
    slab(p, "azul", sub(q, 0, 0, 0.0060), (0.0960, 0.0260, 0.0120), 0.0050)
    q = M @ facing(PAULDRON.point(-58, -0.0240, 0.0), PAULDRON.normal(-58, -0.0240))
    for k in range(2):
        gem(p, "hazard", sub(q, 0, 0.0160 - 0.0240 * k, 0.0010), [(-0.0300, 0.0100, 0), (0, -0.0080, 0), (0.0300, 0.0100, 0), (0.0300, 0.0000, 0), (0, -0.0180, 0), (-0.0300, 0.0000, 0), (0, -0.0120, 0.0040), (0.0200, -0.0010, 0.0040), (-0.0200, -0.0010, 0.0040)], 0.0)


UPPER = Body([(-0.2700, 0, 0, 0.0600, 0.0640, 0.0640), (-0.1800, 0, 0, 0.0720, 0.0780, 0.0780), (-0.0800, 0, 0, 0.0740, 0.0800, 0.0800)], 2.5)
FORE = Body([(-0.2820, 0, 0, 0.0620, 0.0660, 0.0660), (-0.2300, 0, 0, 0.0740, 0.0780, 0.0780), (-0.1300, 0, 0, 0.0840, 0.0900, 0.0900), (-0.0600, 0, 0, 0.0700, 0.0760, 0.0760)], 2.7)


def upper_arm(p, side):
    F = limb(SHOULDER, ELBOW, side)
    solid(p, "dark", F, UPPER, lift=-0.0100, nu=28, nv=8)
    shell(p, "shell", F, UPPER, (-150, 100), (-0.2400, -0.0900), 0.0, 0.0160, 0.0060, 22, 8)
    hoop(p, "hazard", F, UPPER, -0.2060, -0.1740, 0.0030, 0.0090, 0.0020, 40)
    hoop(p, "rust", F, UPPER, -0.1960, -0.1840, 0.0054, 0.0090, 0.0010, 40)


def forearm(p, side):
    F = limb(ELBOW, WRIST, side)
    mtube(p, "metal", sub(F, rot=(0, 0, 90)), 0.0520, 0.1240, 28, bevel=0.006)
    for s in (1, -1):
        mtube(p, "trim", sub(F, s * 0.0640, 0, 0, rot=(0, 0, 90)), 0.0400, 0.0160, 26, bevel=0.004)
    solid(p, "dark", F, FORE, lift=-0.0100, nu=30, nv=8)
    for a, b in ((-172, -96), (-84, 2), (14, 84), (96, 172)):
        shell(p, "shell", F, FORE, (a, b), (-0.2640, -0.0700), 0.0, 0.0180, 0.0070, 12, 8)
    hoop(p, "trim", F, FORE, -0.2820, -0.2500, 0.0050, 0.0200, 0.0050, 40)
    hoop(p, "trim", F, FORE, -0.0860, -0.0660, 0.0070, 0.0180, 0.0040, 40)
    if side < 0:                                            # o computador das multas
        q = F @ facing(FORE.point(-40, -0.1650, 0.0100), FORE.normal(-40, -0.1650))
        slab(p, "dark", q, (0.0860, 0.1100, 0.0200), 0.0080)
        slab(p, "glow", sub(q, 0, 0.0080, 0.0080), (0.0660, 0.0720, 0.0080), 0.0030)


def hand_frame(side, pronation=34.0):
    F = limb(ELBOW, WRIST, side)
    return F @ T(0, -(ELBOW - WRIST).length, 0) @ Matrix.Rotation(math.radians(pronation), 4, "Y") @ Matrix.Scale(HAND, 4)


def hand_rest(side, pose="solta"):
    return bt.hand_shape(hand_frame(side), bt.POSES[pose])


def hand(model, side, sfx):
    """As mãos do BIT, maiores e de luva branca."""
    provisorio = bn.Model()
    be.hand(provisorio, side, sfx)
    M = rk.CONVERT @ hand_frame(side) @ be.hand_frame(side).inverted() @ rk.CONVERT.inverted()
    troca = {"label": "dark", "trim": "shell", "shell": "shell"}
    for nome, osso, parte in provisorio.pieces:
        nova = model.part(nome, osso)
        for papel, me in parte.meshes.items():
            me.transform(M)
            alvo = troca.get(papel, papel)
            if alvo in nova.meshes:
                bm = bmesh.new()
                bm.from_mesh(nova.meshes[alvo])
                bm.from_mesh(me)
                bm.to_mesh(nova.meshes[alvo])
            else:
                nova.meshes[alvo] = me


# ---------------------------------------------------------------------------------------------------------------------
# Pernas
# ---------------------------------------------------------------------------------------------------------------------
THIGH = Body([(-0.3500, 0, 0, 0.0780, 0.0840, 0.0820), (-0.2600, 0, 0, 0.0900, 0.0980, 0.0940), (-0.1400, 0, 0, 0.1020, 0.1100, 0.1060), (-0.0600, 0, 0, 0.0920, 0.1020, 0.0980)], 2.6)
SHIN = Body([(-0.3700, 0, 0.004, 0.0740, 0.0800, 0.0800), (-0.2900, 0, 0.006, 0.0800, 0.0840, 0.0900), (-0.1700, 0, 0.010, 0.0940, 0.0960, 0.1100), (-0.0700, 0, 0.006, 0.0980, 0.1040, 0.1080), (-0.0400, 0, 0.004, 0.0900, 0.0980, 0.1000)], 2.6)


def thigh(p, side):
    F = limb(HIP, KNEE, side)
    ln = (HIP - KNEE).length
    solid(p, "dark", F, THIGH, lift=-0.0100, nu=32, nv=9)
    low = lambda d: -0.3340 + 0.0200 * abs(math.cos(math.radians(d)))
    shell(p, "label", F, THIGH, (-178, 178), (low, -0.0700), 0.0, 0.0160, 0.0050, 42, 10)
    shell(p, "shell", F, THIGH, (-138, -42), (lambda d: -0.3080 - 0.0200 * math.cos(math.radians((d + 90) * 2)), -0.0900), 0.0110, 0.0140, 0.0060, 16, 9)
    # A risca refletora de lado.
    skin(p, "hazard", F, lambda u, v: THIGH.point(lerp(-11, 11, u), lerp(-0.3100, -0.0740, v), 0.0030), Vector((0, -0.2, 0)), 0.0060, 0.0016, 4, 10)
    skin(p, "rust", F, lambda u, v: THIGH.point(lerp(-3.4, 3.4, u), lerp(-0.3100, -0.0740, v), 0.0050), Vector((0, -0.2, 0)), 0.0050, 0.0008, 2, 10)
    # A guarda da anca, em escudo.
    q = F @ facing(THIGH.point(0, -0.0480, 0.0260), (1, 0.1, 0))
    gem(p, "trim", q, [(-0.0560, 0.0620, 0), (0.0560, 0.0620, 0), (0.0640, 0.0100, 0), (0, -0.0760, 0), (-0.0640, 0.0100, 0), (0, 0.0100, 0.0200), (0.0300, 0.0440, 0.0140), (-0.0300, 0.0440, 0.0140), (0.0400, 0, -0.0140), (-0.0400, 0, -0.0140)], 0.0040)
    bolt(p, at(q, 0, 0.0140, 0.0200), q.to_3x3() @ Z, 0.0110)
    ram(p, at(F, 0.0, -0.1700, 0.1080), at(F, 0, -ln + 0.0200, 0.0800), 0.0160, 0.42, "dark")


def shin(p, side):
    F = limb(KNEE, ANKLE, side)
    R = F.to_3x3()
    mtube(p, "metal", sub(F, rot=(0, 0, 90)), 0.0600, 0.1560, 28, bevel=0.008)
    for s in (1, -1):
        mtube(p, "trim", sub(F, s * 0.0800, 0, 0, rot=(0, 0, 90)), 0.0420, 0.0160, 26, bevel=0.004)
    gem(p, "trim", F, both([(0.0520, 0.0660, -0.0800), (0.0760, 0.0200, -0.0720), (0.0740, -0.0420, -0.0780), (0.0400, -0.0820, -0.0940), (0.0360, 0.0500, -0.1120), (0.0480, 0.0060, -0.1240), (0.0420, -0.0440, -0.1200), (0.0560, 0.0, -0.0560)]), 0.0070)
    # A bota alta: o cano preto, a caneleira clara, as correias e a dobra de cima.
    solid(p, "rubber", F, SHIN, lift=-0.0020, nu=36, nv=10)
    shell(p, "shell", F, SHIN, (-150, -30), (lambda d: -0.3500 + 0.0200 * abs(math.cos(math.radians(d))), lambda d: -0.0900 + 0.0240 * abs(math.cos(math.radians(d)))), 0.0080, 0.0200, 0.0080, 18, 10)
    skin(p, "trim", F, lambda u, v: SHIN.point(-90 + lerp(-9, 9, u), lerp(-0.3300, -0.1100, v), 0.0160), Vector((0, -0.2, 0)), 0.0080, 0.0030, 4, 8)
    hoop(p, "dark", F, SHIN, -0.0760, -0.0440, 0.0060, 0.0200, 0.0060, 44)
    for y in (-0.1500, -0.2500):
        hoop(p, "dark", F, SHIN, y - 0.0130, y + 0.0130, 0.0050, 0.0120, 0.0030, 44)
        q = F @ facing(SHIN.point(-4, y, 0.0070), SHIN.normal(-4, y))
        slab(p, "metal", q, (0.0320, 0.0380, 0.0100), 0.0040)
        slab(p, "dark", sub(q, 0, 0, 0.0030), (0.0180, 0.0220, 0.0090), 0.0024)
    assert R is not None


GROUND = -ANKLE.y
TOE_HINGE = (GROUND + 0.0420, -0.1160)


def foot_frame(side):
    return bn.foot_frame(side, LEG)


def _bota(z):
    """Meia largura e altura do peito da bota ao longo do pé (z negativo = frente)."""
    w = 0.0820 + 0.0100 * max(0.0, min(1.0, -z / 0.12)) - 0.0520 * max(0.0, (-z - 0.170) / 0.075) ** 2.2
    h = 0.1160 - 0.0560 * max(0.0, min(1.0, (-z - 0.010) / 0.200)) ** 0.9
    return max(0.012, w), h


def _peito(u, z, lift=0.0):
    w, h = _bota(z)
    a = math.pi * u
    return Vector((math.copysign(abs(math.cos(a)) ** 0.72, math.cos(a)) * (w + lift), GROUND + 0.0360 + abs(math.sin(a)) ** 0.72 * (h - 0.0360 + lift), z))


def sola(p, F, z0, z1):
    pts = []
    for k in range(9):
        z = lerp(z0, z1, k / 8)
        w = _bota(z)[0] + 0.0080
        pts += [(w, z), (-w, z)]
    for y0, y1, papel, g in ((GROUND, GROUND + 0.0260, "rubber", 0.0), (GROUND + 0.0260, GROUND + 0.0380, "dark", -0.0040)):
        gem(p, papel, F, [(x + math.copysign(g, x), y, z) for x, z in pts for y in (y0, y1)], 0.0040)
    n = max(2, int(abs(z1 - z0) / 0.034))
    for k in range(n):
        z = lerp(z0, z1, (k + 0.5) / n)
        w = _bota(z)[0] + 0.0110
        slab(p, "rubber", F @ T(0, GROUND + 0.0100, z), (w * 2, 0.0200, 0.0180), 0.0030)


def foot(p, side):
    F = foot_frame(side)
    tornozelo(p, F)
    sola(p, F, TOE_HINGE[1] + 0.0040, 0.1000)
    skin(p, "rubber", F, lambda u, v: _peito(u, lerp(TOE_HINGE[1] + 0.0040, 0.0960, v)), Vector((0, GROUND + 0.03, 0)), 0.0140, 0.0050, 22, 12)
    skin(p, "shell", F, lambda u, v: _peito(lerp(0.02, 0.98, u), lerp(0.0420, 0.0980, v), 0.0060), Vector((0, GROUND + 0.03, 0.06)), 0.0120, 0.0050, 22, 5)
    skin(p, "trim", F, lambda u, v: _peito(lerp(0.30, 0.70, u), lerp(TOE_HINGE[1] + 0.0100, -0.0500, v), 0.0060), Vector((0, GROUND + 0.03, -0.08)), 0.0100, 0.0040, 10, 5)
    for z in (-0.0300, 0.0100):
        skin(p, "dark", F, lambda u, v, z=z: _peito(lerp(0.0, 1.0, u), z + 0.0200 * v, 0.0060), Vector((0, GROUND + 0.03, z)), 0.0080, 0.0030, 22, 2)
    gem(p, "metal", F, [(0, GROUND + 0.0560, 0.1040), (0.0360, GROUND + 0.0420, 0.1000), (-0.0360, GROUND + 0.0420, 0.1000), (0.0300, GROUND + 0.0860, 0.1000), (-0.0300, GROUND + 0.0860, 0.1000), (0, GROUND + 0.0640, 0.1160)], 0.0030)


def tornozelo(p, F):
    """O cano da bota por cima do pé, para não haver vão até à canela."""
    b = Body([(GROUND + 0.0800, 0, 0.0200, 0.0800, 0.0900, 0.0800), (-0.0200, 0, 0.0100, 0.0760, 0.0840, 0.0800), (0.0360, 0, 0.0040, 0.0740, 0.0800, 0.0820)], 2.5)
    solid(p, "rubber", F, b, nu=32, nv=6)
    hoop(p, "dark", F, b, -0.0260, 0.0020, 0.0030, 0.0120, 0.0040, 40)


def toe(p, side):
    F = foot_frame(side)
    sola(p, F, -0.2380, TOE_HINGE[1] - 0.0020)
    skin(p, "shell", F, lambda u, v: _peito(u, lerp(-0.2420, TOE_HINGE[1] - 0.0020, v)), Vector((0, GROUND + 0.03, -0.16)), 0.0140, 0.0050, 24, 8)
    skin(p, "trim", F, lambda u, v: _peito(lerp(0.36, 0.64, u), lerp(-0.2100, TOE_HINGE[1] - 0.0060, v), 0.0050), Vector((0, GROUND + 0.03, -0.16)), 0.0080, 0.0030, 8, 6)


# ---------------------------------------------------------------------------------------------------------------------
def build_body(model, face_role="face"):
    head(model.part("cabeca", "cabeca"), face_role)
    neck(model.part("pescoco", "pescoco"))
    torso(model.part("peito", "peito"))
    waist(model.part("cintura", "bacia"))
    pelvis(model.part("bacia", "bacia"))
    for side, sfx in ((1, ".R"), (-1, ".L")):
        shoulder(model.part("ombro" + sfx, "peito"), side)
        upper_arm(model.part("braco" + sfx, "braco" + sfx), side)
        forearm(model.part("antebraco" + sfx, "antebraco" + sfx), side)
        hand(model, side, sfx)
        thigh(model.part("coxa" + sfx, "coxa" + sfx), side)
        shin(model.part("canela" + sfx, "canela" + sfx), side)
        foot(model.part("pe" + sfx, "pe" + sfx), side)
        toe(model.part("dedos" + sfx, "dedos" + sfx), side)


def bones():
    out = [
        ("bacia", None, Vector((0, HIP.y, 0.0100)), Vector((0, 1.0400, 0.0100))),
        ("peito", "bacia", Vector((0, 1.0400, 0.0100)), Vector((0, 1.5000, 0.0))),
        ("pescoco", "peito", Vector((0, 1.5100, 0.0060)), Vector((0, 1.6000, 0.0))),
        ("cabeca", "pescoco", Vector((0, 1.6000, 0.0)), Vector((0, 1.8800, 0.0))),
    ]
    for side, sfx in ((1, ".R"), (-1, ".L")):
        sh, el, wr = mirror(SHOULDER, side), mirror(ELBOW, side), mirror(WRIST, side)
        hp, kn, an = mirror(HIP, side), mirror(KNEE, side), mirror(ANKLE, side)
        fm = foot_frame(side)
        hinge = at(fm, 0, *TOE_HINGE)
        out += [("braco" + sfx, "peito", sh, el), ("antebraco" + sfx, "braco" + sfx, el, wr),
                ("mao" + sfx, "antebraco" + sfx, wr, wr + (wr - el).normalized() * 0.20),
                ("coxa" + sfx, "bacia", hp, kn), ("canela" + sfx, "coxa" + sfx, kn, an),
                ("pe" + sfx, "canela" + sfx, an, hinge), ("dedos" + sfx, "pe" + sfx, hinge, at(fm, 0, TOE_HINGE[0] - 0.01, -0.2400))]
    return out


assert mirrored and lerp and br and plane
